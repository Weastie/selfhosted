import {
  to = proxmox_virtual_environment_container.caddy
  id = "proxmox/101"
}

resource "proxmox_virtual_environment_container" "caddy" {
  node_name     = local.node
  vm_id         = 101
  unprivileged  = true
  start_on_boot = true

  features {
    nesting = true
  }

  cpu {
    architecture = "amd64"
    cores        = 1
  }

  console {
    enabled   = true
    tty_count = 2
    type      = "tty"
  }

  memory {
    dedicated = 1024
    swap      = 512
  }

  disk {
    datastore_id = "local-lvm"
    size         = 8
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.7-1_amd64.tar.zst"
    type             = "debian"
  }

  initialization {
    hostname = "caddy.weastie.com"

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }
  }

  network_interface {
    name        = "eth0"
    bridge      = "vmbr0"
    mac_address = "BC:24:11:62:F1:83"
    firewall    = true
  }

  lifecycle {
    prevent_destroy = true
    # Only used when creating; Proxmox doesn't report it back after import
    ignore_changes = [operating_system[0].template_file_id]
  }
}
