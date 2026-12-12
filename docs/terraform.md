# Atmos and Terraform

The stacks in `terraform/stacks/` correspond to Incus hosts. Each stack uses
the shared `incus-vm` component from `terraform/components/terraform/incus-vm/`.
The component manages the VM and its installer volume.
`terraform/stacks/_defaults.yaml` supplies the Talos ISO and boot settings.

`atlas` runs `talos-01`, and `hades` runs `talos-02`. `venus` is disabled until
it joins Incus. The provider uses the workstation's trusted remote `lab:`.

## Plan and apply

Run Task from the repository root:

```sh
task validate
task terraform:plan
task terraform:plan HOST=atlas
task terraform:apply HOST=atlas
```

The plan command shows a preview without saving a plan. Apply computes a new
plan and prompts for confirmation.

To run Atmos directly, prepare the installer first:

```sh
task terraform:incus:iso
cd terraform
atmos terraform plan talos-01 -s atlas
atmos terraform apply talos-01 -s atlas
```

For a single VM within a host, add `VM=talos-01` to a host-specific Task
command. Atmos CLI users can target `incus_instance.vm["talos-01"]` with
Terraform's `-target` flag. This also includes its installer volume dependency.
Use a full-host plan to review changes outside the selected VM.

## State and working files

Each host has a separate local state file under `terraform/.state/`. Keep these
files if you clean the working directories. If resources already exist,
restore their matching state or import the resources before applying.

Atmos places generated files under `terraform/.workdir/`. Task downloads the
installer into `terraform/.cache/`. Git ignores all three directories.

## Add `venus`

After `venus` joins Incus, verify its LAN bridge in `terraform/stacks/venus.yaml`.
Set `NODE_3.NODE_ENABLED` to `true` in `config/nodes.yaml`. Then provision the VM:

```sh
task terraform:plan HOST=venus
task terraform:apply HOST=venus
talosctl --nodes 192.168.5.122 get disks --insecure
task talos:apply NODE=talos-03 INSECURE=--insecure
task talos:health
```

Verify the install disk before applying the machine configuration. `talos-03`
joins with the existing Talos secrets. Bootstrap etcd only on the initial cluster.
