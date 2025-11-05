variable "proxmox_api_url" {
  description = "Proxmox API URL"
  type        = string
  default     = "https://proxmox.local:8006"
}

variable "proxmox_user" {
  description = "Proxmox API user (format: user@pam or user@pve)"
  type        = string
  default     = "root@pam"
}

variable "proxmox_password" {
  description = "Proxmox API password"
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip TLS verification for Proxmox API"
  type        = bool
  default     = true
}

variable "proxmox_node" {
  description = "Proxmox node name"
  type        = string
  default     = "proxmox"
}

variable "template_vm_id" {
  description = "VM ID of the Ubuntu 22.04 template"
  type        = number
  default     = 9001
}

variable "vm_cores" {
  description = "Number of CPU cores"
  type        = number
  default     = 4
}

variable "vm_memory" {
  description = "Memory in MB"
  type        = number
  default     = 8192
}

variable "vm_ip_address" {
  description = "Static IP address for the VM"
  type        = string
  default     = "192.168.1.201"
}

variable "vm_ip_netmask" {
  description = "Network mask bits (e.g., 24 for /24)"
  type        = number
  default     = 24
}

variable "vm_gateway" {
  description = "Default gateway"
  type        = string
  default     = "192.168.1.1"
}

variable "vm_username" {
  description = "Username for the VM"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "network_bridge" {
  description = "Network bridge on Proxmox"
  type        = string
  default     = "vmbr0"
}

variable "boot_disk_datastore" {
  description = "Datastore for boot disk"
  type        = string
  default     = "local-lvm"
}

variable "boot_disk_size" {
  description = "Boot disk size in GB"
  type        = number
  default     = 50
}

variable "gpu_mapping_id" {
  description = "Proxmox resource mapping ID for primary GPU (see Datacenter > Resource Mappings)"
  type        = string
  default     = "gpu0"
}

variable "gpu_audio_mapping_id" {
  description = "Proxmox resource mapping ID for GPU audio device"
  type        = string
  default     = "gpu1"
}
