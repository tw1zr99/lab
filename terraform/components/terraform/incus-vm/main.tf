locals {
  nodes    = { for node in var.nodes : node.name => node if node.enabled }
  iso_name = trimsuffix(basename(var.installer.path), ".iso")
  iso_path = abspath(var.installer.path)
}

resource "incus_storage_volume" "installer" {
  for_each = local.nodes

  name        = "${local.iso_name}-${each.key}"
  pool        = var.storage_pool
  remote      = var.incus_remote
  target      = var.member
  source_file = local.iso_path

  lifecycle {
    precondition {
      condition     = fileexists(local.iso_path)
      error_message = "The installer ISO at ${var.installer.path} is missing."
    }
  }
}

resource "incus_instance" "vm" {
  for_each = local.nodes

  name     = each.key
  type     = "virtual-machine"
  remote   = var.incus_remote
  target   = var.member
  profiles = []

  config = merge(var.vm_config, {
    "limits.cpu"    = tostring(each.value.cpu)
    "limits.memory" = each.value.memory
  })

  device {
    name = "root"
    type = "disk"
    properties = {
      path            = "/"
      pool            = var.storage_pool
      size            = each.value.disk
      "io.bus"        = var.root_disk.bus
      "boot.priority" = tostring(var.root_disk.boot_priority)
    }
  }

  device {
    name = "installer"
    type = "disk"
    properties = {
      pool            = var.storage_pool
      source          = incus_storage_volume.installer[each.key].name
      "boot.priority" = tostring(var.installer.boot_priority)
    }
  }

  device {
    name = "eth0"
    type = "nic"
    properties = {
      nictype = "bridged"
      parent  = var.bridge
      hwaddr  = each.value.mac_address
    }
  }
}
