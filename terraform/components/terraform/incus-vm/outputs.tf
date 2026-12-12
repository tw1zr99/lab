output "vms" {
  description = "VM placement and network identities."
  value = {
    for name, node in local.nodes : name => {
      member      = var.member
      ip_address  = node.ip_address
      mac_address = node.mac_address
    }
  }
}
