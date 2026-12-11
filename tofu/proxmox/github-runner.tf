# Self-hosted GitHub Actions runner. Configured by ansible/github-runner.yaml.
resource "proxmox_virtual_environment_container" "github_runner" {
  node_name     = local.node
  vm_id         = 102
  unprivileged  = true
  start_on_boot = true

  features {
    nesting = true
  }

  cpu {
    architecture = "amd64"
    cores        = 2
  }

  memory {
    dedicated = 2048
    swap      = 512
  }

  disk {
    datastore_id = "local-lvm"
    size         = 16
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.7-1_amd64.tar.zst"
    type             = "debian"
  }

  initialization {
    hostname = "github-runner"

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      keys = var.ssh_public_keys
    }
  }

  network_interface {
    name     = "eth0"
    bridge   = "vmbr0"
    firewall = true
  }

  lifecycle {
    prevent_destroy = true
  }
}

output "github_runner_ipv4" {
  value = proxmox_virtual_environment_container.github_runner.ipv4
}
