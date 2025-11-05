# Proxmox GPU Passthrough Setup for AMD GPUs

This guide covers the **prerequisite** Proxmox host configuration required before deploying KASM with GPU passthrough.

## Prerequisites

- Proxmox VE 8.x installed
- AMD GPU with IOMMU support
- CPU with virtualization extensions enabled in BIOS (AMD-V or Intel VT-x)
- IOMMU enabled in BIOS

## Step 1: Enable IOMMU in GRUB

Edit the GRUB configuration:

```bash
nano /etc/default/grub
```

Find the line starting with `GRUB_CMDLINE_LINUX_DEFAULT` and add IOMMU parameters:

**For AMD CPUs:**
```
GRUB_CMDLINE_LINUX_DEFAULT="quiet amd_iommu=on iommu=pt"
```

**For Intel CPUs:**
```
GRUB_CMDLINE_LINUX_DEFAULT="quiet intel_iommu=on iommu=pt"
```

Update GRUB:
```bash
update-grub
```

## Step 2: Load VFIO Kernel Modules

Edit `/etc/modules`:

```bash
nano /etc/modules
```

Add these lines:
```
vfio
vfio_iommu_type1
vfio_pci
vfio_virqfd
```

## Step 3: Blacklist GPU Drivers on Host

Create a blacklist file to prevent Proxmox from using the GPU:

```bash
nano /etc/modprobe.d/blacklist.conf
```

Add (for AMD GPUs):
```
blacklist amdgpu
blacklist radeon
```

For NVIDIA GPUs (if applicable):
```
blacklist nouveau
blacklist nvidia
```

## Step 4: Configure VFIO to Claim GPU

Find your GPU's vendor and device IDs:

```bash
lspci -nn | grep -iE 'vga|3d|display'
```

Example output:
```
01:00.0 VGA compatible controller [0300]: Advanced Micro Devices, Inc. [AMD/ATI] Navi 23 [1002:73ff]
01:00.1 Audio device [0403]: Advanced Micro Devices, Inc. [AMD/ATI] Navi 21/23 HDMI/DP Audio Controller [1002:ab28]
```

Note the IDs in brackets: `1002:73ff` and `1002:ab28`

Create VFIO configuration:

```bash
nano /etc/modprobe.d/vfio.conf
```

Add your device IDs:
```
options vfio-pci ids=1002:73ff,1002:ab28 disable_vga=1
```

## Step 5: Update initramfs

```bash
update-initramfs -u -k all
```

## Step 6: Reboot

```bash
reboot
```

## Step 7: Verify IOMMU is Working

After reboot, check IOMMU groups:

```bash
find /sys/kernel/iommu_groups/ -type l
```

You should see output showing IOMMU groups.

Verify GPU is bound to VFIO:

```bash
lspci -k | grep -A 3 -i vga
```

Look for `Kernel driver in use: vfio-pci`

## Step 8: Create Resource Mapping in Proxmox

1. Log into Proxmox web interface
2. Navigate to **Datacenter → Resource Mappings**
3. Click **Add** → **PCI Device**
4. Select your GPU device(s)
5. Give it an ID (e.g., `gpu0` for main GPU, `gpu1` for audio)
6. Click **Create**

**Important:** The mapping IDs you create here must match the `gpu_mapping_id` and `gpu_audio_mapping_id` variables in your Terraform configuration.

## Step 9: Create Ubuntu 22.04 Template

### Option A: Using Cloud Image (Recommended)

```bash
# Download Ubuntu 22.04 cloud image
wget https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img

# Create VM
qm create 9001 --name ubuntu-2204-template --memory 2048 --net0 virtio,bridge=vmbr0

# Import disk
qm importdisk 9001 jammy-server-cloudimg-amd64.img local-lvm

# Attach disk
qm set 9001 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9001-disk-0

# Add cloud-init drive
qm set 9001 --ide2 local-lvm:cloudinit

# Set boot disk
qm set 9001 --boot c --bootdisk scsi0

# Add serial console
qm set 9001 --serial0 socket --vga serial0

# Install qemu-guest-agent (required for Terraform)
# Boot the VM first, then:
ssh ubuntu@<VM-IP> 'sudo apt update && sudo apt install -y qemu-guest-agent'
qm set 9001 --agent enabled=1

# Convert to template
qm template 9001
```

### Option B: Manual Installation

1. Create new VM in Proxmox with ID 9001
2. Install Ubuntu Server 22.04
3. Install qemu-guest-agent: `sudo apt install qemu-guest-agent`
4. Enable agent: `qm set 9001 --agent enabled=1`
5. Shut down VM
6. Convert to template: `qm template 9001`

## Troubleshooting

### IOMMU Not Enabled
```bash
dmesg | grep -e IOMMU -e AMD-Vi -e Intel-VT
```
Should show IOMMU initialization messages.

### GPU Still Used by Host
```bash
lspci -k | grep -A 3 -i vga
```
If you see `amdgpu` or `radeon` as the driver, the blacklist didn't work. Double-check `/etc/modprobe.d/blacklist.conf`.

### VFIO Not Claiming GPU
```bash
dmesg | grep vfio
```
Check for errors. Ensure IDs in `/etc/modprobe.d/vfio.conf` match `lspci -nn` output exactly.

### VM Won't Start with hostpci
- Ensure IOMMU groups don't have other critical devices
- Check Proxmox logs: `journalctl -u pve-cluster`
- Verify resource mappings exist in Datacenter → Resource Mappings

## Additional Resources

- [Proxmox PCI Passthrough Documentation](https://pve.proxmox.com/wiki/PCI_Passthrough)
- [Proxmox VE PCI(e) Passthrough Guide](https://pve.proxmox.com/wiki/Pci_passthrough)
- [Level1Techs Proxmox GPU Passthrough Forums](https://forum.level1techs.com/)

---

**Once this setup is complete, you can proceed with the Terraform/Ansible deployment.**
