terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.50"
    }
  }
}

provider "proxmox" {
  endpoint   = "https://192.168.1.198:8006/api2/json"
  api_token  = var.proxmox_api_token
  insecure   = true
}

resource "proxmox_virtual_environment_vm" "kasm_gpu_vm" {
  node_name   = var.proxmox_node
  vm_id       = 901
  name        = "kasm-gpu-vm"
  description = "KASM Workspaces with AMD GPU Passthrough"
  
  # Clone from Ubuntu 22.04 template
  clone {
    vm_id = var.template_vm_id
  }
  
  # CRITICAL: Enforce UEFI and Q35 for reliable GPU passthrough
  # These settings ensure proper PCI-E topology regardless of template config
  bios    = "ovmf"
  machine = "q35"
  
  # Add EFI disk for UEFI boot, critical for passthrough
  efi_disk {
    datastore_id = var.boot_disk_datastore
    file_format  = "raw"
  }
  
  # CPU configuration
  cpu {
    cores   = var.vm_cores
    sockets = 1
    type    = "host"
  }
  
  # Memory configuration
  memory {
    dedicated = var.vm_memory
  }
  
  # Enable QEMU Guest Agent
  agent {
    enabled = true
  }
  
  # Network configuration
  network_device {
    bridge = var.network_bridge
  }
  
  # Cloud-init configuration
  initialization {
    datastore_id = var.boot_disk_datastore
    
    ip_config {
      ipv4 {
        address = "${var.vm_ip_address}/${var.vm_ip_netmask}"
        gateway = var.vm_gateway
      }
    }
    
    user_account {
      username = var.vm_username
      keys     = [file(var.ssh_public_key_path)]
    }
  }
  
  # Disk configuration
  disk {
    datastore_id = var.boot_disk_datastore
    file_format  = "raw"
    interface    = "scsi0"
    size         = var.boot_disk_size
  }
  
  # AMD GPU Passthrough - Primary GPU device
  hostpci {
    device  = "hostpci0"
    mapping = var.gpu_mapping_id
    pcie    = true
    rombar  = true
    xvga    = false
  }
  
  # AMD GPU Passthrough - Audio device (if applicable)
  # Comment out if your GPU doesn't have an audio component
  hostpci {
    device  = "hostpci1"
    mapping = var.gpu_audio_mapping_id
    pcie    = true
  }
  
  # Lifecycle configuration
  lifecycle {
    ignore_changes = [
      # Ignore cloud-init changes after initial creation
      initialization[0].user_account[0].keys,
    ]
  }
}
