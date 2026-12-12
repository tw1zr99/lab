# Cluster Configuration

`config/cluster.yaml` is the source of truth for non-secret cluster topology and
shared settings.

It defines:

- Cluster name, domain, platform versions, Helm chart versions, application
  image tags, API address, and Git source.
- Gateway, DNS, ingress address, trusted LAN, and network bridge.
- Talos release.
- External storage, router, and DNS endpoints.
- Talos node names, addresses, and MAC addresses.

`config/nodes.yaml` sets the boolean `NODE_ENABLED` for each node.
`terraform/stacks/` defines the Incus remote, storage pool, VM sizing, and
member placement. Atmos reads the shared Talos values from `config/cluster.yaml`.

## Consumers

Terraform reads `config/cluster.yaml` directly with `yamldecode`.

Talhelper loads it through its native `--env-file` support and substitutes the
values in `talos/talconfig.yaml`.

The Taskfile reads individual values with `yq` for Flux bootstrap, Talos
maintenance commands, and HTTPS verification.

`task config:render` generates
`kubernetes/clusters/production/cluster-vars.yaml` with `yq`.

Flux Kustomizations use `cluster-vars` for post-build substitution across
controllers, infrastructure configuration, and applications.

Flux's generated bootstrap manifest contains the controller image versions
selected by `FLUX_VERSION`; it is generated output rather than a separately
maintained version source.

Change deployed versions only in `config/cluster.yaml`. HelmRelease and
workload manifests reference the generated substitution variables and must not
hardcode chart versions or image tags.

## Commands

After changing `config/cluster.yaml`:

```sh
task config:render
task validate
```

`task config:check` verifies that the generated Flux ConfigMap matches the
canonical configuration.

## Credentials

Credentials and workstation-specific paths remain in the ignored `.envrc`.
`.envrc.example` documents the required variable names. Kubernetes and Talos
secret data remains SOPS-encrypted in Git, while `.envrc` supplies the Age
identity used to decrypt it.

See [Secret operations](secrets.md) for safe inspection, interactive editing,
validation, and reconciliation commands.
