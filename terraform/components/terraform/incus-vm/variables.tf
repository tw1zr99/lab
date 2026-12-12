variable "incus_remote" {
  description = "Trusted Incus client remote for the cluster."
  type        = string
}

variable "storage_pool" {
  description = "Member-local Incus pool for the VM disks and installer volumes."
  type        = string
}

variable "installer" {
  description = "Installer ISO path and boot priority."
  type = object({
    path          = string
    boot_priority = number
  })
}

variable "root_disk" {
  description = "Root disk bus and boot priority."
  type = object({
    bus           = string
    boot_priority = number
  })
}

variable "vm_config" {
  description = "Additional Incus settings applied to the VMs on this host."
  type        = map(string)
  default     = {}
}

variable "member" {
  description = "Incus cluster member that hosts these VMs."
  type        = string
}

variable "bridge" {
  description = "LAN bridge on the target Incus member."
  type        = string
}

variable "nodes" {
  description = "VM identities and sizes on this host."
  type = list(object({
    name        = string
    enabled     = bool
    ip_address  = string
    mac_address = string
    cpu         = number
    memory      = string
    disk        = string
  }))
}
