#!/bin/sh
set -eu
umask 077

export CLUSTER_CONFIG=$1
node_config=$2
output=${3:-}

# TOPF resolves patch directories and the secrets bundle beside its config.
config=$(mktemp .topf.XXXXXX.yaml)
trap 'rm -f "$config"' EXIT
rendered=$(mktemp -d "${TMPDIR:-/tmp}/topf-render.XXXXXX")
trap 'rm -f "$config"; rm -r "$rendered"' EXIT

yq 'load(strenv(CLUSTER_CONFIG)) as $cluster | {
  "clusterName": $cluster.CLUSTER_NAME,
  "clusterEndpoint": ("https://" + $cluster.TALOS_API_ADDRESS + ":6443"),
  "talosVersion": $cluster.TALOS_VERSION,
  "kubernetesVersion": $cluster.KUBERNETES_VERSION,
  "secretsPath": "talsecret.sops.yaml",
  "schematicId": "@schematic.yaml",
  "data": {
    "installDisk": $cluster.TALOS_INSTALL_DISK,
    "kubernetesVersion": $cluster.KUBERNETES_VERSION,
    "vip": $cluster.TALOS_API_ADDRESS,
    "prefix": $cluster.NETWORK_PREFIX_LENGTH,
    "gateway": $cluster.NETWORK_GATEWAY,
    "nameservers": [$cluster.NETWORK_NAMESERVER_PRIMARY, $cluster.NETWORK_NAMESERVER_SECONDARY]
  },
  "nodes": [
    to_entries[] | select(.value.NODE_ENABLED == true) | .key as $key | {
      "host": $cluster[$key + "_NAME"],
      "ip": $cluster[$key + "_ADDRESS"],
      "role": "control-plane",
      "data": {
        "mac": $cluster[$key + "_MAC_ADDRESS"],
        "storage": ($key != "NODE_3")
      }
    }
  ]
}' "$node_config" > "$config"

if ! yq -e '.nodes | length > 0' "$config" >/dev/null; then
  echo "Enable a Talos node in config/nodes.yaml." >&2
  exit 1
fi

if [ -z "$output" ]; then
  topf --topfconfig "$config" render --output "$rendered"
else
  topf --topfconfig "$config" --submit-to-factory render --output "$rendered"
fi

for machine_config in "$rendered"/*.yaml; do
  talosctl validate --config "$machine_config" --mode metal
done

[ -n "$output" ] || exit 0
topf --topfconfig "$config" talosconfig > "$rendered/talosconfig"
mkdir -p "$output"
mv "$rendered"/*.yaml "$rendered/talosconfig" "$output/"
