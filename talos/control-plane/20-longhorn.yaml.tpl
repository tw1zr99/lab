---
# Talos 1.15 still requires the legacy kubelet config for extra mounts.
apiVersion: v1alpha1
kind: KubeletConfig
$patch: delete
---
machine:
  kubelet:
    image: {{ printf "ghcr.io/siderolabs/kubelet:%s" .Data.kubernetesVersion | quote }}
    defaultRuntimeSeccompProfileEnabled: true
    disableManifestsDirectory: true
    extraMounts:
      - destination: /var/lib/longhorn
        type: bind
        source: /var/lib/longhorn
        options:
          - bind
          - rshared
          - rw
