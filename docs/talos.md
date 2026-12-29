# Talos

Declarative OS + Kubernetes for VMs distributed across the Incus
cluster, managed with
[TOPF](https://github.com/postfinance/topf) and `talosctl`. Git is the source of
truth; nothing is configured by hand on the nodes.

## Files

- `config/cluster.yaml` and `config/nodes.yaml` — topology, versions, and enabled nodes.
- `talos/render-config.sh` — generates a temporary TOPF config from those files.
- `talos/control-plane/` — machine patches, including the Longhorn mount.
- `talos/schematic.yaml` — extensions for the Talos Image Factory installer.
- `talos/talsecret.sops.yaml` — cluster PKI/secrets, **committed only SOPS-encrypted**.
- `talos/clusterconfig/` — rendered machine configs + `talosconfig`. Git-ignored
  (plaintext secrets); regenerate any time with `task talos:genconfig`.

## Before first apply

1. Create the enabled VMs with Terraform.
2. Reserve the configured MAC addresses as `.120`, `.121`, and `.122` in DHCP
   so the maintenance ISO is reachable before static machine config is applied.
3. Confirm `/dev/sda` with `talosctl -n <ip> get disks --insecure`.
4. Apply machine configuration and bootstrap Talos from the workstation.

## Requirements

- `talosctl` matching `TALOS_VERSION` in `config/cluster.yaml`
- [TOPF `v0.7.0`](https://github.com/postfinance/topf/releases/tag/v0.7.0) for Talos v1.15.0
- `go-task`, `sops`, and `age`
- The age private identity exported as `SOPS_AGE_KEY` from the ignored `.envrc`

## First bootstrap

The canonical start-to-finish procedure, including Terraform, networking, Flux,
and verification, is in [bootstrap.md](bootstrap.md). Once the VMs are in Talos
maintenance mode, run this from the repository root:

```sh
task bootstrap
```

`talos:secret` runs only when `talos/talsecret.sops.yaml` does not exist. It
generates the cluster PKI once and encrypts it with the age recipient in
`.sops.yaml`. Commit only the encrypted `talsecret.sops.yaml`; never commit the
generated `clusterconfig/` directory.

`talos:genconfig` uses TOPF to render and validate one machine config per
enabled node. It writes those configs and `talosconfig` under the ignored
`clusterconfig/` directory. The Talos phase applies those configurations with `--insecure`,
waits up to five minutes for the post-install reboot, bootstraps etcd once,
writes `kubeconfig` at the repository root, and waits for cluster health. The
remaining bootstrap phases install Flux, wait for GitOps convergence, and
verify the cluster.

To validate the machine configs without applying them or contacting the nodes:

```sh
task talos:validate
```

For later declarative machine-configuration changes, keep the existing
encrypted secrets and run:

```sh
task talos:genconfig
task talos:apply
```

Do not run `task talos:secret` to rotate credentials. Credential rotation needs
a separate, planned procedure.

## Storage decision (why this shape)

- Media stays on the configured NAS over NFS — never on local block.
- Application config/state lives on **Longhorn at replica 2**, so a
  single node loss fails over automatically (3 nodes = no spare rebuild target
  until the dead node returns, which is the accepted trade-off at this size).
- VolSync sends encrypted Restic backups to Backblaze B2 for disaster recovery.
