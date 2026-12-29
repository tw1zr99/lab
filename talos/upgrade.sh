#!/bin/sh
set -eu

export INCUS_HOST=$1
addresses=$2
node_names=$3

stacks=$(cd terraform && atmos describe stacks --format json)
target=$(printf '%s\n' "$stacks" | yq -p=json -r '
  [.[strenv(INCUS_HOST)].components.terraform[] |
    select(.metadata.type != "abstract" and .vars.member == strenv(INCUS_HOST)) |
    .vars.nodes[] | select(.enabled == true) | [.name, .ip_address]] |
  select(length == 1) | .[0] | @tsv
')
if [ -z "$target" ]; then
  echo "Expected exactly one enabled Talos VM for HOST=$INCUS_HOST." >&2
  exit 1
fi
read -r node address <<EOF
$target
EOF

if [ ! -f talos/talsecret.sops.yaml ]; then
  echo "The existing encrypted Talos secrets are required for an upgrade." >&2
  exit 1
fi

check_cluster() {
  # Names come from the enabled-node config; pass each as a separate argument.
  set -- $node_names
  kubectl wait --for=condition=Ready --timeout=2m nodes "$@"
  timeout 30s talosctl --endpoints "$addresses" --nodes "$addresses" etcd status
}

task talos:genconfig
image=$(yq -er 'select(.kind == "UnattendedInstallConfig") |
  .installer.image | select(. != null and . != "")' "talos/clusterconfig/$node.yaml")

check_cluster
printf 'Upgrading %s on %s to %s\n' "$node" "$INCUS_HOST" "$image"
talosctl --endpoints "$address" --nodes "$address" upgrade --image "$image" --wait
timeout 30s talosctl --endpoints "$address" --nodes "$address" get machinestatus -o yaml |
  yq -e '.spec.stage == "running" and .spec.status.ready' >/dev/null
check_cluster
