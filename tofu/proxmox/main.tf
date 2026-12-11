# Proxmox homelab. Kept separate from ../ (AWS, Namecheap) so they don't share
# state or credentials.
#
# Apply from your own machine only, not CI: the GitHub runner lives in here, and
# a CI apply that touched it would pull the floor out from under its own job.
#
# Credentials: export PROXMOX_VE_API_TOKEN='root@pam!<token-id>=<secret>'

terraform {
  backend "s3" {
    bucket = "terraform-state-087886048731-us-east-1-an"
    key    = "proxmox"
    region = "us-east-1"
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
