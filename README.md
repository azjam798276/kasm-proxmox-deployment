# kasm-proxmox-deployment

Deploy KASM Workspaces on Proxmox with AMD GPU Graphics (Mesa 22.0 GA Only)

## Overview

This project provides a complete Infrastructure-as-Code solution for deploying KASM Workspaces on Proxmox with AMD GPU acceleration using Mesa 22.0 GA graphics stack. This configuration intentionally excludes ROCm (compute stack) to maintain a stable, graphics-only environment.

## Architecture

\`\`\`
┌─────────────────────────────┐
│ KASM Workspaces (Apps) │
└─────────────────────────────┘
│
┌─────────────────────────────┐
│ Mesa 22.0 RADV (Vulkan) │ ← Graphics only
│ Mesa 22.0 RadeonSI (GL) │
└─────────────────────────────┘
│
┌─────────────────────────────┐
│ AMD Vega iGPU (GFX9) │ ← Passed through from Proxmox
└─────────────────────────────┘
\`\`\`

## Features

- ✅ Mesa 22.0 GA (Ubuntu 22.04 default)
- ✅ Vulkan driver: RADV
- ✅ OpenGL driver: RadeonSI
- ✅ Hardware-accelerated video playback (VA-API/VDPAU)
- ✅ GPU passthrough for graphics workloads
- ✅ KASM Workspaces with GPU acceleration
- ❌ No ROCm (compute stack removed by design)

## Performance Expectations

### ✅ Adequate For:
- Desktop applications (browsers, office)
- Video playback (hardware accelerated)
- Older/less demanding games
- General GPU acceleration

### ⚠️ Limitations vs Mesa 24.x:
- Missing 2+ years of optimizations
- Known bugs in Mesa 22.x series (visual artifacts in some games)
- No ongoing development for GFX9/Vega (stale snapshot)
- 5-15% slower than Mesa 24.x in benchmarks

### ❌ Cannot Do (No ROCm):
- AI/ML inference (TensorFlow, PyTorch)
- GPU rendering (Blender Cycles)
- Video editing GPU acceleration (DaVinci Resolve)
- OpenCL compute workloads

## Quick Start

1. Clone repository:
   \`\`\`bash
   git clone https://github.com/yourusername/kasm-proxmox-deployment.git
   cd kasm-proxmox-deployment
   \`\`\`

2. Configure Proxmox GPU passthrough (see docs/proxmox-gpu-setup.md)

3. Configure Terraform:
   \`\`\`bash
   cd terraform
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your Proxmox details
   terraform init
   terraform apply
   \`\`\`

4. Configure Ansible:
   \`\`\`bash
   cd ../ansible
   cp inventory.example.yml inventory.yml
   # Edit inventory.yml with your VM details
   ansible-vault create host_vars/kasm_host.yml
   # Add kasm_admin_password and kasm_user_password
   \`\`\`

5. Deploy KASM:
   \`\`\`bash
   ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass
   \`\`\`

6. Verify deployment:
   \`\`\`bash
   cd ../scripts
   ./verify-deployment.sh
   \`\`\`

## Documentation

- [SETUP.md](SETUP.md) - Complete setup guide
- [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - Command reference
- [docs/proxmox-gpu-setup.md](docs/proxmox-gpu-setup.md) - GPU passthrough guide
- [docs/troubleshooting.md](docs/troubleshooting.md) - Common issues

## Architecture Decision: Mesa 22.0 GA Only

This project intentionally uses Mesa 22.0 GA (Ubuntu 22.04 default) without ROCm for the following reasons:

1. **Stability**: Mesa 22.0 GA is the default graphics stack in Ubuntu 22.04, providing maximum stability
2. **Simplicity**: Removing ROCm eliminates potential conflicts between graphics and compute stacks
3. **Predictability**: Using the default Ubuntu stack ensures predictable behavior and easier troubleshooting
4. **Adequacy**: For most KASM use cases (desktop applications, web browsing, video playback), Mesa 22.0 GA provides sufficient performance

If you later need compute capabilities (ROCm), see the "If You Later Want ROCm (Compute)" section in the documentation.

## Contributing

Please see [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
