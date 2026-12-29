machine:
  certSANs:
    - {{ .Data.vip | quote }}
---
apiVersion: v1alpha1
kind: UnattendedInstallConfig
provisioning:
  diskSelector:
    match: {{ printf "disk.dev_path == %q" .Data.installDisk | quote }}
  wipe: false
---
apiVersion: v1alpha1
kind: KubeNodeConfig
taints:
  node-role.kubernetes.io/control-plane:
    $patch: delete
  {{- if not .Node.Data.storage }}
  lab.efym.net/control-plane-only: "true:NoSchedule"
  {{- end }}
{{- if .Node.Data.storage }}
labels:
  node.longhorn.io/create-default-disk: "true"
{{- end }}
---
apiVersion: v1alpha1
kind: KubeAPIServerConfig
certExtraSANs:
  - {{ .Data.vip | quote }}
---
apiVersion: v1alpha1
kind: HostnameConfig
auto: "off"
hostname: {{ .Node.Host | quote }}
---
apiVersion: v1alpha1
kind: ResolverConfig
nameservers:
  {{- range .Data.nameservers }}
  - address: {{ . | quote }}
  {{- end }}
---
apiVersion: v1alpha1
kind: LinkAliasConfig
name: ethSel0
selector:
  match: {{ printf "glob(%q, mac(link.hardware_addr))" .Node.Data.mac | quote }}
---
apiVersion: v1alpha1
kind: LinkConfig
name: ethSel0
addresses:
  - address: {{ printf "%s/%v" .Node.IP .Data.prefix | quote }}
routes:
  - gateway: {{ .Data.gateway | quote }}
---
apiVersion: v1alpha1
kind: Layer2VIPConfig
name: {{ .Data.vip | quote }}
link: ethSel0
