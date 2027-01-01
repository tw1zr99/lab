apiVersion: v1alpha1
kind: KubeAdmissionControlConfig
name: PodSecurity
configuration:
  exemptions:
    runtimeClasses:
      - qbittorrent-vpn
