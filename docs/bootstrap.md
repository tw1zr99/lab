# Cluster bootstrap

This is the canonical runbook for rebuilding the production cluster from empty
Incus VMs. Commands run from the repository root unless stated otherwise.

Terraform provisions the VMs. After the VMs are running in Talos maintenance
mode, `task bootstrap` configures Talos,
bootstraps Kubernetes, installs Flux, and waits for GitOps convergence.

## 1. External prerequisites

The repository cannot configure these external dependencies:

- The enabled Incus members from `terraform/stacks/` are online.
- Each member has the configured storage pool and LAN bridge. On IncusOS,
  add the `instances` role to the LAN interface and retain its existing roles.
- The old VMs are off the LAN before the new VMs reuse their IPs and MACs.
- DHCP reserves the node MAC addresses and addresses from `config/cluster.yaml`
  for Talos maintenance mode.
- The configured Kubernetes API VIP is reserved.
- The configured MetalLB and Traefik service VIP is reserved.
- The configured LAN gateway permits node-to-node traffic, including
  TCP and UDP port `7946` for MetalLB speaker membership.
- The configured storage host resolves to the TrueNAS server and the NFS exports
  referenced by the Kubernetes manifests exist.
- The private `tw1zr-lab-volsync` B2 bucket exists in `eu-central-003`, and the
  bucket-scoped application key encrypted below `kubernetes/backups` remains
  valid.
- The Cloudflare token already encrypted in Git remains valid for DNS01
  certificate issuance.
- The workstation has the Age private identity matching `age.pub`. Without it,
  neither Talos secrets nor Kubernetes Secrets in this repository can decrypt.
- The Flux SSH key has write access to the configured Git repository.

For LAN access to the configured cluster domain and its subdomains, use one of
these network configurations:

- Configure split DNS so the apex and wildcard domains resolve to the configured
  ingress address on the LAN.
- Keep public DNS and configure router hairpin NAT plus TCP ports `80` and `443`
  forwarding to the configured ingress address.

External access always requires public DNS and router port forwarding to
the configured ingress address.

## 2. Workstation setup

Install these commands:

- Atmos `1.235.1`, Terraform `>= 1.9.0`, and the Incus CLI
- `talosctl` matching `TALOS_VERSION` in `config/cluster.yaml`
- [TOPF `v0.7.0`](https://github.com/postfinance/topf/releases/tag/v0.7.0)
- `mikefarah/yq` `v4`, `sops`, `age`, `kubectl`, `flux`, `go-task`, `git`, `curl`,
  and `direnv`

Create the ignored environment file and fill in the real values:

```sh
cp .envrc.example .envrc
direnv allow
task preflight
```

`SOPS_AGE_KEY` must contain the Age private identity directly.
`FLUX_SSH_KEY_PATH` must point to the SSH private key file. Never commit
`.envrc`, `kubeconfig`, rendered Talos machine configs, Terraform state, or a
saved Terraform plan.

Register the trusted Incus remote `lab:` on the workstation.
Terraform configuration and state are documented in
[terraform.md](terraform.md).

## 3. Validate the repository

Run all static checks before provisioning:

```sh
task validate
```

This initializes and validates Terraform, validates the TOPF-generated
configuration, and renders these actual Kustomize roots:

- `kubernetes/infrastructure/controllers`
- `kubernetes/infrastructure/configs`
- `kubernetes/apps`
- `kubernetes/backup-credentials`
- `kubernetes/backups`
- `kubernetes/recovery`

`kubernetes/clusters/production` is a Flux manifest directory, not a Kustomize
root, so do not run `kubectl kustomize` against that directory.

## 4. Provision the Talos VMs

Preview the changes for each enabled host:

```sh
task terraform:plan
```

Apply the initial two host configurations:

```sh
task terraform:apply HOST=atlas
task terraform:apply HOST=hades
```

The plan task downloads the Talos ISO for the configured release. Terraform imports it on each
target member and creates the configured VMs. Each empty VM falls back to the
ISO and enters maintenance mode with its reserved DHCP address.

Inspect the disks on the enabled nodes:

```sh
task talos:disks
```

The reported system disk must match `TALOS_INSTALL_DISK` in
`config/cluster.yaml`.

## 5. Bootstrap Talos and Flux

Run the complete software bootstrap:

```sh
task bootstrap
```

The task performs these operations in order:

1. Checks tools, the Age identity, and the Flux SSH key.
2. Reuses `talos/talsecret.sops.yaml`, or creates it once if absent.
3. Renders ignored machine configs under `talos/clusterconfig`.
4. Applies the machine configs with `--insecure` to maintenance-mode nodes.
5. Waits for installation and reboot, then bootstraps etcd exactly once.
6. Writes the repository-local `kubeconfig`.
7. Waits for Talos and Kubernetes health.
8. Creates Flux's in-cluster `sops-age` Secret.
9. Bootstraps Flux against the configured Git branch and path.
10. Reconciles Git and waits for every Flux Kustomization to become ready.
11. Verifies controllers, storage, MetalLB advertisement, and HTTPS ingress.

The default Flux and Kubernetes readiness timeout is 20 minutes. Override it
for a slow first image pull:

```sh
task bootstrap BOOTSTRAP_TIMEOUT=30m
```

Do not run `task bootstrap` against an existing configured cluster because its
Talos apply phase intentionally uses `--insecure` for first installation.

## 6. Verify the result

The bootstrap runs this automatically, but it can be repeated safely:

```sh
task cluster:verify
```

For additional inspection:

```sh
kubectl get nodes -o wide
flux get kustomizations --all-namespaces
flux get helmreleases --all-namespaces
kubectl get pods --all-namespaces
kubectl get pvc --all-namespaces
kubectl get servicel2statuses.metallb.io --all-namespaces
```

Expected results:

- All enabled nodes are `Ready`.
- Every Flux Kustomization and HelmRelease is `Ready`.
- PersistentVolumeClaims are `Bound`.
- A MetalLB `ServiceL2Status` assigns the Traefik service to one node.
- The direct VIP HTTPS check returns `HTTP/2 200` with a valid certificate.

The service VIP is not expected to answer ICMP ping. Test TCP/HTTPS instead.

## 7. Day-two operations

After changing Talos configuration, retain the existing encrypted secrets and
apply the declarative update without `--insecure`:

```sh
task config:render
task talos:genconfig
task talos:apply
task talos:kubeconfig  # required when the Kubernetes API endpoint changes
task cluster:verify
```

After pushing Kubernetes changes:

```sh
task kubernetes:validate
task flux:wait
task cluster:verify
```

List all available automation with:

```sh
task --list
```

## Recovery boundary

`task bootstrap` reproduces infrastructure and configuration but does not
restore application data. After VM or Longhorn data loss, use the guarded
`CONFIRM_RESTORE=restore-production RESTORE_AS_OF=<cutoff> task
bootstrap:restore` workflow from [backup-restore.md](backup-restore.md). A normal
bootstrap creates empty Longhorn PVCs.
