variable "ssh_public_keys" {
  description = "SSH public keys allowed to log in as root on new containers (for Ansible)"
  type        = list(string)
}
