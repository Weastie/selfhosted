import {
  to = proxmox_virtual_environment_vm.debian
  id = "proxmox/100"
}

# Main Docker host. scsi1 is the 300G /data disk: never let tofu recreate this.
resource "proxmox_virtual_environment_vm" "debian" {
  node_name = local.node
  vm_id     = 100
  name      = "debian"
  on_boot   = true

  agent {
    enabled = true
  }

  cpu {
    type    = "host"
    sockets = 2
    cores   = 3
  }

  memory {
    dedicated = 20480
  }

  operating_system {
    type = "l26"
  }

  scsi_hardware = "virtio-scsi-single"
  boot_order    = ["scsi0", "ide2", "net0"]

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 20
    iothread     = true
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi1"
    size         = 300
    iothread     = true
  }

  cdrom {
    interface = "ide2"
    file_id   = "local:iso/debian-13.0.0-amd64-netinst.iso"
  }

  network_device {
    bridge      = "vmbr0"
    model       = "virtio"
    mac_address = "BC:24:11:AC:67:28"
    firewall    = true
  }

  lifecycle {
    prevent_destroy = true
  }
}
