# Proxmox homelab. Kept separate from ../cloud (AWS, Namecheap) so they don't share
# state or credentials.
#
# CI applies this on merge to main (.github/workflows/apply.yaml), but excludes
# the GitHub runner container: an apply that touched it could kill its own job.
# Apply changes to the runner from your own machine.
#
# Credentials: export PROXMOX_VE_API_TOKEN='root@pam!<token-id>=<secret>'

terraform {
  backend "s3" {
    bucket = "terraform-state-087886048731-us-east-1-an"
    key    = "proxmox"
    region = "us-east-1"
    # Laptop and CI can both apply now, so lock state while applying
    use_lockfile = true
  }

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.125.2"
    }
  }
}

provider "proxmox" {
  endpoint = "https://192.168.0.188:8006/"
  # Proxmox uses a self-signed certificate
  insecure = true
}

locals {
  node = "proxmox"
}
