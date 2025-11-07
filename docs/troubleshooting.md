# Troubleshooting Guide

This guide covers common issues and their solutions, organized by deployment phase.

## Table of Contents

1. [Proxmox GPU Passthrough Issues](#proxmox-gpu-passthrough-issues)
2. [Terraform/VM Provisioning Issues](#terraformvm-provisioning-issues)
3. [Ansible Deployment Issues](#ansible-deployment-issues)
4. [KASM Service Issues](#kasm-service-issues)
5. [GPU Acceleration Issues](#gpu-acceleration-issues)
6. [Network and Connectivity Issues](#network-and-connectivity-issues)
7. [Performance Issues](#performance-issues)
8. [Emergency Recovery Procedures](#emergency-recovery-procedures)

---

## Proxmox GPU Passthrough Issues

### Issue: IOMMU Not Enabled

**Symptoms:**
```bash
$ dmesg | grep -i iommu
# No output or "IOMMU disabled"
```

**Causes:**
- IOMMU not enabled in BIOS
- Wrong kernel parameters in GRUB

**Solution:**

1. **Check BIOS:**
   - Reboot Proxmox host
   - Enter BIOS/UEFI
   - Enable: AMD-Vi (AMD) or VT-d (Intel)
   - Enable: Virtualization (AMD-V or VT-x)
   - Save and exit

2. **Fix GRUB:**
```bash
# Edit GRUB config
nano /etc/default/grub

# For AMD:
GRUB_CMDLINE_LINUX_DEFAULT="quiet amd_iommu=on iommu=pt"

# For Intel:
GRUB_CMDLINE_LINUX_DEFAULT="quiet intel_iommu=on iommu=pt"

# Update and reboot
update-grub
reboot
```

3. **Verify after reboot:**
```bash
dmesg | grep -i iommu
# Should show: "AMD-Vi: IOMMU enabled" or similar
```

---

### Issue: GPU Still Used by Host

**Symptoms:**
```bash
$ lspci -k | grep -A 3 -i vga
Kernel driver in use: amdgpu  # Should be vfio-pci
```

**Causes:**
- Host drivers not blacklisted
- VFIO not claiming GPU
- Wrong device IDs in vfio.conf

**Solution:**

1. **Verify device IDs:**
```bash
lspci -nn | grep -iE 'vga|3d|display'
# Note the IDs in brackets: [1002:73ff]
```

2. **Check blacklist:**
```bash
cat /etc/modprobe.d/blacklist.conf
# Should contain:
# blacklist amdgpu
# blacklist radeon
```

3. **Check VFIO config:**
```bash
cat /etc/modprobe.d/vfio.conf
# Should contain:
# options vfio-pci ids=1002:73ff,1002:ab28 disable_vga=1
```

4. **Force update:**
```bash
update-initramfs -u -k all
reboot
```

5. **Nuclear option (if still failing):**
```bash
# Add to GRUB cmdline
nano /etc/default/grub
# Add to existing line:
GRUB_CMDLINE_LINUX_DEFAULT="... vfio-pci.ids=1002:73ff,1002:ab28"

update-grub
reboot
```

---

### Issue: VM Won't Start with GPU

**Symptoms:**
```
TASK ERROR: start failed: QEMU exited with code 1
```

**Causes:**
- IOMMU groups mixed with critical devices
- ROM loading issues
- Conflicting PCI devices

**Diagnostic Commands:**
```bash
# Check IOMMU groups
for d in /sys/kernel/iommu_groups/*/devices/*; do 
    n=${d#*/iommu_groups/*}; n=${n%%/*}
    printf 'IOMMU Group %s ' "$n"
    lspci -nns "${d##*/}"
done | grep VGA

# Check VM config
qm config 901

# Check Proxmox logs
journalctl -u pve-cluster -f
```

**Solution:**

1. **Verify resource mappings exist:**
   - Proxmox UI → Datacenter → Resource Mappings
   - Ensure `gpu0` and `gpu1` exist and point to correct devices

2. **Try different machine type:**
```bash
# Edit Terraform main.tf
machine = "q35"  # or try "pc-q35-8.0"
```

3. **Disable ROM bar if causing issues:**
```hcl
# In main.tf hostpci block:
hostpci {
  device  = "hostpci0"
  mapping = var.gpu_mapping_id
  pcie    = true
  rombar  = false  # Try disabling
}
```

4. **Manually specify ROM files for GPU passthrough:**
   If the VM fails to start or the GPU is not detected correctly, you might need to manually specify the ROM files for your GPU devices. This is done using the `qm set` command on the Proxmox host.

   First, identify the PCI addresses of your GPU and its audio device (if applicable) using `lspci -nn | grep -iE 'vga|3d|display'`. For example, `0000:05:00.0` and `0000:05:00.1`.

   Then, use `qm set` to add the `romfile` parameter to your `hostpci` devices. You will need to provide the full path to your ROM files, which are typically located in `/usr/share/kvm/`.

   ```bash
   # For the primary GPU (e.g., 0000:05:00.0)
   sudo qm set 901 --hostpci0 mapping=gpu0,pcie=1,rombar=1,x-vga=1,romfile=vgabios-cezanne-uefi.bin

   # For the GPU audio device (e.g., 0000:05:00.1)
   sudo qm set 901 --hostpci1 mapping=gpu1,pcie=1,rombar=0,romfile=AMDGopDriver.rom
   ```
   **Note:**
   - Replace `901` with your VMID.
   - Replace `gpu0` and `gpu1` with your actual resource mapping IDs.
   - Replace `vgabios-cezanne-uefi.bin` and `AMDGopDriver.rom` with the correct ROM filenames for your specific GPU. These files often need to be extracted from your GPU's firmware or obtained from other sources.
   - `x-vga=1` is typically required for the primary display output.
   - After making these changes, you may need to restart the VM for them to take effect.


---

## Terraform/VM Provisioning Issues

### Issue: Terraform Can't Connect to Proxmox

**Symptoms:**
```
Error: error creating VM: timeout waiting for VM to be created
```

**Diagnostic:**
```bash
# Test API manually
curl -k https://your-proxmox:8006/api2/json/nodes

# Check firewall
telnet your-proxmox 8006
```

**Solution:**

1. **Verify credentials in terraform.tfvars:**
```hcl
proxmox_api_url = "https://192.168.1.100:8006"  # Correct IP?
proxmox_user    = "root@pam"  # Correct realm?
proxmox_password = "correct-password"
```

2. **Test API token (alternative):**
```bash
# On Proxmox, create API token
pveum user token add root@pam terraform --privsep=0

# Use token in main.tf:
provider "proxmox" {
  api_token = "root@pam!terraform=<TOKEN>"
}
```

---

### Issue: Template VM 9001 Not Found

**Symptoms:**
```
Error: template VM 9001 not found
```

**Solution:**

1. **Verify template exists:**
```bash
# On Proxmox host
qm list | grep 9001
```

2. **If missing, create it:**
```bash
# Follow docs/proxmox-gpu-setup.md section on template creation
# Or use different template:
# In terraform.tfvars:
template_vm_id = 100  # Use existing template
```

### Issue: 'Unsupported argument: size' in efi_disk block

**Symptoms:**
```
Error: Unsupported argument

  on main.tf line XX, in resource "proxmox_virtual_environment_vm" "kasm_gpu_vm":
  XX:     size         = "4M"

An argument named "size" is not expected here.
```

**Causes:**
- The `size` argument is not supported for the `efi_disk` block in the current version of the Proxmox Terraform provider. The provider automatically assigns a default size.

**Solution:**

1. **Remove the `size` argument from the `efi_disk` block in `main.tf`:**
   ```hcl
   # In main.tf, within the proxmox_virtual_environment_vm resource:
   efi_disk {
     datastore_id = var.boot_disk_datastore
     file_format  = "raw"
     # Remove the 'size' argument
   }
   ```

2. **Re-run `tofu apply`:**
   ```bash
   cd kasm-proxmox-deployment/terraform
   tofu apply --auto-approve
   ```
   This will destroy and recreate the VM with the corrected EFI disk configuration.

---

### Issue: Cloud-Init Not Working

**Symptoms:**
- Can't SSH to VM
- VM has wrong IP
- No user account created

**Diagnostic:**
```bash
# Check cloud-init status (from Proxmox console)
qm terminal 901
# Login as root (if possible)
cloud-init status --long
```

**Solution:**

1. **Ensure qemu-guest-agent installed in template:**
```bash
# Boot template VM 9001
qm start 9001
# SSH in and install:
sudo apt update && sudo apt install -y qemu-guest-agent
sudo systemctl enable qemu-guest-agent
sudo shutdown -h now
```

2. **Verify cloud-init drive:**
```bash
qm config 901 | grep ide2
# Should show cloudinit drive
```

3. **Manual IP configuration (workaround):**
```bash
# Access VM console
qm terminal 901
# Configure network manually:
sudo nano /etc/netplan/50-cloud-init.yaml
sudo netplan apply
```

---

## Ansible Deployment Issues

### Issue: Cannot Decrypt Vault File

**Symptoms:**
```
ERROR! Attempting to decrypt but no vault secrets found
```

**Solution:**

1. **Verify vault file is encrypted:**
```bash
head -n 1 ansible/host_vars/192.168.1.201.yml
# Should start with: $ANSIBLE_VAULT;1.1;AES256
```

2. **Use correct vault password:**
```bash
# Try viewing file
ansible-vault view ansible/host_vars/192.168.1.201.yml
# Enter correct password
```

3. **If password lost, recreate:**
```bash
# Remove old file
rm ansible/host_vars/192.168.1.201.yml

# Create new
ansible-vault create ansible/host_vars/192.168.1.201.yml
# Add passwords again
```

---

### Issue: ROCm Installation Fails

**Symptoms:**
```
TASK [Install AMD ROCm drivers] *************
fatal: [...]: FAILED! => {"msg": "No package matching 'rocm-dkms' is available"}
```

**Causes:**
- Repository not added correctly
- Wrong Ubuntu version
- GPG key issues

**Solution:**

1. **Verify Ubuntu version:**
```bash
ssh ubuntu@192.168.1.201 'lsb_release -a'
# Must be Ubuntu 22.04 (Jammy)
```

2. **Manually add repository:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
# Add GPG key
wget -q -O - https://repo.radeon.com/rocm/rocm.gpg.key | sudo apt-key add -

# Add repository
echo "deb [arch=amd64] https://repo.radeon.com/rocm/apt/6.0 ubuntu main" | \
  sudo tee /etc/apt/sources.list.d/rocm.list

# Update
sudo apt update
EOF
```

3. **Check available packages:**
```bash
ssh ubuntu@192.168.1.201 'apt-cache search rocm'
```

---

### Issue: KASM Installation Hangs

**Symptoms:**
- Ansible task "Run KASM installation" never completes
- No output for 10+ minutes

**Diagnostic:**
```bash
# In another terminal, SSH to VM
ssh ubuntu@192.168.1.201

# Check if installer is running
ps aux | grep install.sh

# Check disk space
df -h

# Check system logs
tail -f /var/log/syslog
```

**Solution:**

1. **Increase swap if low memory:**
```bash
# The playbook already sets --swap-size 8192
# But verify:
ssh ubuntu@192.168.1.201 'free -h'
```

2. **Kill stuck installer and retry:**
```bash
ssh ubuntu@192.168.1.201 'sudo killall install.sh'
# Re-run Ansible playbook
```

3. **Manual installation for debugging:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
cd /tmp/kasm_install/kasm_release
sudo bash install.sh \
  --accept-eula \
  --swap-size 8192 \
  --admin-password "TestPassword123" \
  --user-password "TestPassword123"
EOF
```

---

## KASM Service Issues

### Issue: KASM Containers Not Starting

**Symptoms:**
```bash
$ docker ps --filter "name=kasm_"
# No output or containers in "Restarting" state
```

**Diagnostic:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
# Check all containers
sudo docker ps -a | grep kasm_ 

# Check specific logs
sudo docker logs kasm_db
sudo docker logs kasm_api
sudo docker logs kasm_manager
sudo docker logs kasm_proxy

# Check docker daemon
sudo systemctl status docker
EOF
```

**Solution:**

1. **Restart all KASM services:**
```bash
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/stop'
sleep 5
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/start'
```

2. **Check database specifically:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
# Database should start first
sudo docker start kasm_db
sleep 10

# Then other services
sudo docker start kasm_api
sudo docker start kasm_manager
sudo docker start kasm_proxy
EOF
```

3. **Nuclear option - reinstall KASM:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
# Stop services
sudo /opt/kasm/bin/stop

# Backup database first!
sudo /opt/kasm/bin/utils/db_backup -f /tmp/kasm-backup.tar

# Remove installation
sudo rm -rf /opt/kasm

# Re-run Ansible playbook
EOF
```

---

### Issue: Cannot Access KASM Web Interface

**Symptoms:**
- Browser shows "Connection refused" or timeout
- `https://192.168.1.201/` doesn't load

**Diagnostic:**
```bash
# Check if port 443 is open
ssh ubuntu@192.168.1.201 'sudo netstat -tlnp | grep 443'

# Check proxy container
ssh ubuntu@192.168.1.201 'sudo docker logs kasm_proxy'

# Test locally on VM
ssh ubuntu@192.168.1.201 'curl -k https://localhost'
```

**Solution:**

1. **Check firewall:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
# Ubuntu firewall
sudo ufw status

# If enabled, allow HTTPS
sudo ufw allow 443/tcp
EOF
```

2. **Verify proxy container:**
```bash
ssh ubuntu@192.168.1.201 'sudo docker inspect kasm_proxy | grep IPAddress'
```

3. **Check certificate issues:**
```bash
# Regenerate self-signed cert
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
sudo /opt/kasm/bin/stop
cd /opt/kasm/current/certs
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout kasm_nginx.key -out kasm_nginx.crt \
  -subj "/CN=kasm.local"
sudo /opt/kasm/bin/start
EOF
```

---

## GPU Acceleration Issues

### Issue: GPU Not Visible in VM

**Symptoms:**
```bash
$ lspci | grep -i vga
# No output or only "Virtual" device
```

**Solution:**

1. **Verify on Proxmox host:**
```bash
# On Proxmox
qm config 901 | grep hostpci
# Should show hostpci0 and hostpci1 lines

# If missing, re-run Terraform
```

2. **Check VM is using Q35:**
```bash
qm config 901 | grep machine
# Should be: machine: q35
```

3. **Recreate VM:**
```bash
# Destroy and recreate with Terraform
cd terraform
tofu destroy
tofu apply
```

---

### Issue: rocm-smi Shows "Unable to detect ROCm"

**Symptoms:**
```bash
$ rocm-smi
Unable to detect ROCm version
```

**Causes:**
- ROCm drivers not loaded
- Incompatible GPU
- Kernel module issues

**Solution:**

1. **Check kernel modules:**
```bash
ssh ubuntu@192.168.1.201 'lsmod | grep amdgpu'
# Should show amdgpu module loaded
```

2. **Manually load modules:**
```bash
ssh ubuntu@192.168.1.201 'sudo modprobe amdgpu'
```

3. **Verify GPU firmware:**
```bash
ssh ubuntu@192.168.1.201 'dmesg | grep -i amdgpu'
# Look for firmware loading messages
```

4. **Reinstall ROCm:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
sudo apt remove --purge rocm-dkms rocm-smi
sudo apt autoremove
sudo apt update
sudo apt install -y rocm-dkms rocm-smi
sudo reboot
EOF
```

---

### Issue: Workspace Shows "llvmpipe" (Software Rendering)

**Symptoms:**
```bash
# Inside KASM workspace
$ glxinfo | grep "OpenGL renderer"
OpenGL renderer string: llvmpipe (LLVM 12.0.0, 256 bits)
```

**Causes:**
- DRI devices not passed to container
- Docker Run Config not set
- Permission issues

**Solution:**

1. **Verify DRI devices on VM:**
```bash
ssh ubuntu@192.168.1.201 'ls -la /dev/dri/'
# Should show card0, renderD128
```

2. **Check permissions:**
```bash
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
# ubuntu user should be in video and render groups
groups ubuntu
# If not:
sudo usermod -aG video,render ubuntu
EOF
```

3. **Configure workspace Docker Run Config:**
   - Log into KASM UI
   - Workspaces → Edit workspace
   - Docker Run Config Override (JSON):
   ```json
   {
     "devices": ["/dev/dri:/dev/dri"]
   }
   ```
   - Save and launch new session

4. **Verify in new workspace:**
```bash
glxinfo | grep "OpenGL renderer"
# Should show: "AMD Radeon ..." not llvmpipe
```

---

## Network and Connectivity Issues

### Issue: SSH Connection Refused

**Diagnostic:**
```bash
# Test SSH
ssh -v ubuntu@192.168.1.201

# Ping test
ping 192.168.1.201

# From Proxmox
qm terminal 901
# Can you see console?
```

**Solution:**

1. **Check VM is running:**
```bash
qm status 901
# Should be: running
```

2. **Check cloud-init (from console):**
```bash
# Access via Proxmox console
qm terminal 901
# Login as root (if possible)
systemctl status ssh
ip addr show
```

3. **Reset SSH key:**
```bash
# Remove old key
ssh-keygen -R 192.168.1.201

# Verify public key is correct
cat ~/.ssh/id_rsa.pub
```

---

## Performance Issues

### Issue: Slow Workspace Performance

**Solution:**

1. **Increase VM resources:**
```hcl
# In terraform.tfvars
vm_cores  = 8  # Increase from 4
vm_memory = 16384  # Increase from 8192
```

2. **Enable CPU host passthrough:**
Already in main.tf: `type = "host"`

3. **Use virtio drivers:**
Already configured in template

4. **Monitor resource usage:**
```bash
ssh ubuntu@192.168.1.201 'htop'
```

---

## Emergency Recovery Procedures

### Locked Out of KASM (Password Lost)

```bash
# Use emergency reset script
./scripts/reset-admin-password.sh 192.168.1.201 "NewPassword123!"
```

### KASM Database Corrupted

```bash
# Restore from backup
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
sudo /opt/kasm/bin/stop
sudo /opt/kasm/bin/utils/db_restore -f /path/to/backup.tar
sudo /opt/kasm/bin/start
EOF
```

### Complete System Recovery

```bash
# 1. Backup data
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/utils/db_backup -f /tmp/backup.tar'
scp ubuntu@192.168.1.201:/tmp/backup.tar ./emergency-backup.tar

# 2. Destroy VM
cd terraform
tofu destroy

# 3. Recreate from scratch
tofu apply

# 4. Redeploy KASM
cd ../ansible
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass

# 5. Restore data
scp ./emergency-backup.tar ubuntu@192.168.1.201:/tmp/
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/utils/db_restore -f /tmp/emergency-backup.tar'
```

---

## Getting Additional Help

### Useful Commands for Support Requests

```bash
# System information
ssh ubuntu@192.168.1.201 'bash -s' << 'EOF'
echo "=== System Info ==="
lsb_release -a
uname -a

echo "=== GPU Info ==="
lspci | grep -i vga
ls -la /dev/dri/

echo "=== ROCm Info ==="
rocm-smi

echo "=== Docker Info ==="
sudo docker ps -a

echo "=== KASM Logs ==="
sudo docker logs --tail 50 kasm_api
EOF

# Run validation
./scripts/verify-deployment.sh 192.168.1.201 > validation-report.txt
```

### Contact

- **GitHub Issues:** Include validation report and relevant logs
- **KASM Forums:** https://kasmweb.com/community
- **ROCm GitHub:** https://github.com/RadeonOpenCompute/ROCm

---

**Most issues can be resolved by:**
1. Running the validation script
2. Checking relevant logs
3. Consulting this guide
4. Following emergency recovery procedures

## VM Network Configuration Issues

### Manually Assigning IP to a Cloned VM

**Symptoms:**

*   A cloned VM does not get an IP address automatically.
*   The network interface inside the VM is in a `DOWN` state.

**Cause:**

The base template image is configured to not bring up the network interface automatically on boot. This is to prevent IP conflicts when cloning. The cloud-init process should handle the network configuration, but in some cases, it might fail or not be triggered correctly.

**Solution:**

These steps were performed on a cloned VM with ID `999`.

1.  **Check the network interface status:**
    Use `qm guest exec` to run `ip addr show` inside the VM. The output will show the network interface (e.g., `ens18`) in a `DOWN` state.

    ```bash
    ssh -t -o StrictHostKeyChecking=no rocm@192.168.1.198 "sudo qm guest exec 999 -- ip addr show"
    ```
    *Example Output:*
    ```json
    {
       "exitcode" : 0,
       "exited" : 1,
       "out-data" : "1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000\\n    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00\\n    inet 127.0.0.1/8 scope host lo\\n       valid_lft forever preferred_lft forever\\n    inet6 ::1/128 scope host \\n       valid_lft forever preferred_lft forever\\n2: ens18: <BROADCAST,MULTICAST> mtu 1500 qdisc noop state DOWN group default qlen 1000\\n    link/ether bc:24:11:bb:18:1d brd ff:ff:ff:ff:ff:ff\\n    altname enp0s18\\n"
    }
    ```

2.  **Bring the network interface up:**
    Use `qm guest exec` to run `ip link set <interface_name> up`.

    ```bash
    ssh -t -o StrictHostKeyChecking=no rocm@192.168.1.198 "sudo qm guest exec 999 -- ip link set ens18 up"
    ```

3.  **Request an IP address from DHCP:**
    Use `qm guest exec` to run `dhclient <interface_name>`.

    ```bash
    ssh -t -o StrictHostKeyChecking=no rocm@192.168.1.198 "sudo qm guest exec 999 -- dhclient ens18"
    ```

4.  **Verify the IP address:**
    Run `ip addr show` again to see the new IP address. The interface should now be `UP` and have an IPv4 address.

    ```bash
    ssh -t -o StrictHostKeyChecking=no rocm@192.168.1.198 "sudo qm guest exec 999 -- ip addr show ens18"
    ```
    *Example Output:*
    ```json
    {
       "exitcode" : 0,
       "exited" : 1,
       "out-data" : "2: ens18: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000\\n    link/ether bc:24:11:bb:18:1d brd ff:ff:ff:ff:ff:ff\\n    altname enp0s18\\n    inet 192.168.1.212/24 brd 192.168.1.255 scope global dynamic ens18\\n       valid_lft 86393sec preferred_lft 86393sec\\n    inet6 fe80::be24:11ff:febb:181d/64 scope link \\n       valid_lft forever preferred_lft forever\\n"
    }
    ```

### Firewall

Checking the Proxmox firewall is generally unnecessary as it is disabled by default. If you have not configured it, there is no need to check it.

### Network Configuration Issue in Golden Image

The `ens18` interface in a cloned VM from the golden image (VMID 9002) was initially in a `DOWN` state and did not obtain an IP address automatically. Manual intervention was required to bring up the interface and run `dhclient` to get an IP.

The `temp_create-golden-image.yml` playbook included a task to configure a static IP with netplan:

```yaml
    - name: Configure static IP with netplan
      command: >
        virt-customize -a {{ local_image_path }}
        --run-command 'echo "network:\n  version: 2\n  ethernets:\n    ens18:\n      dhcp4: no\n      addresses: [192.168.1.212/24]\n      gateway4: 192.168.1.1\n      nameservers:\n        addresses: [8.8.8.8]" > /etc/netplan/50-cloud-init.yaml'
      when: true
      register: netplan_config
      changed_when: "'Finishing off' in netplan_config.stdout"
```
However, the VM still required manual intervention to get an IP. This suggests that either the `virt-customize` command for netplan didn't apply correctly, or there's a conflict with cloud-init's network configuration. The playbook sets `dhcp4: no` and a static IP, but the VM ended up getting a DHCP address after `dhclient`.

