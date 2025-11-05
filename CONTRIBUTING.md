# Contributing to KASM Proxmox Deployment

Thank you for your interest in contributing! This document provides guidelines for contributing to this project.

## Table of Contents

- [Code of Conduct](#code-of-conduct)
- [How Can I Contribute?](#how-can-i-contribute)
- [Development Setup](#development-setup)
- [Pull Request Process](#pull-request-process)
- [Coding Standards](#coding-standards)
- [Testing](#testing)
- [Documentation](#documentation)

## Code of Conduct

This project follows a simple code of conduct:

- Be respectful and inclusive
- Focus on constructive feedback
- Help others learn and grow
- Maintain professional communication

## How Can I Contribute?

### Reporting Bugs

Before submitting a bug report:

1. Check existing [Issues](https://github.com/yourusername/kasm-proxmox-deployment/issues)
2. Run the validation script: `./scripts/verify-deployment.sh`
3. Check the [Troubleshooting Guide](docs/troubleshooting.md)

When submitting a bug report, include:

- Detailed description of the issue
- Steps to reproduce
- Expected vs actual behavior
- Environment details (Proxmox version, VM OS, GPU model)
- Output from validation script
- Relevant logs

**Template:**

```markdown
**Describe the bug**
A clear description of what the bug is.

**To Reproduce**
Steps to reproduce the behavior:
1. Run command '...'
2. See error '...'

**Expected behavior**
What you expected to happen.

**Environment:**
- Proxmox Version: [e.g., 8.1]
- Ubuntu Version: [e.g., 22.04]
- GPU: [e.g., AMD Radeon RX 6700 XT]
- KASM Version: [e.g., 1.18.0]

**Logs/Output:**
```
Paste relevant logs here
```
```

### Suggesting Enhancements

Enhancement suggestions are welcome! Please:

1. Check if the enhancement is already requested
2. Provide clear use case
3. Explain expected benefits
4. Consider implementation complexity

### Contributing Code

We welcome code contributions for:

- Bug fixes
- New features
- Performance improvements
- Documentation improvements
- Additional scripts/tools
- CI/CD enhancements

## Development Setup

### Prerequisites

- Git
- Terraform/OpenTofu 1.0+
- Ansible 2.9+
- Python 3.8+
- Access to Proxmox host (for testing)

### Setup Steps

1. **Fork the repository**

```bash
# Fork via GitHub UI, then clone
git clone https://github.com/YOUR-USERNAME/kasm-proxmox-deployment.git
cd kasm-proxmox-deployment
```

2. **Create a development branch**

```bash
git checkout -b feature/your-feature-name
```

3. **Install development dependencies**

```bash
# Python tools
pip install ansible ansible-lint yamllint

# Terraform tools
brew install terraform tflint  # macOS
# or
sudo apt install terraform  # Ubuntu
```

4. **Configure pre-commit hooks (optional but recommended)**

```bash
# Install pre-commit
pip install pre-commit

# Setup hooks
cat > .pre-commit-config.yaml << 'EOF'
repos:
  - repo: https://github.com/ansible/ansible-lint
    rev: v6.17.0
    hooks:
      - id: ansible-lint
        files: ansible/.*\.yml$
  
  - repo: https://github.com/pre-commit/mirrors-terraform-fmt
    rev: v1.3.0
    hooks:
      - id: terraform-fmt
  
  - repo: https://github.com/adrienverge/yamllint
    rev: v1.32.0
    hooks:
      - id: yamllint
        args: ['-c', '.yamllint']
EOF

pre-commit install
```

## Pull Request Process

### Before Submitting

1. **Test your changes**

```bash
# Validate Terraform
cd terraform
terraform fmt -recursive
terraform validate

# Validate Ansible
cd ../ansible
ansible-lint playbook.yml
ansible-playbook playbook.yml --syntax-check

# Run scripts
cd ../scripts
shellcheck *.sh
```

2. **Update documentation**

- Update relevant .md files
- Add comments to complex code
- Update CHANGELOG.md (if applicable)

3. **Commit your changes**

```bash
git add .
git commit -m "feat: Add feature X"
```

**Commit Message Guidelines:**

Use conventional commits format:

- `feat:` New feature
- `fix:` Bug fix
- `docs:` Documentation changes
- `style:` Code style changes (formatting, etc.)
- `refactor:` Code refactoring
- `test:` Adding/updating tests
- `chore:` Maintenance tasks

Examples:
```
feat: Add backup automation script
fix: Resolve GPU passthrough issue on AMD
docs: Update troubleshooting guide
refactor: Simplify Ansible playbook structure
```

### Submitting the PR

1. **Push to your fork**

```bash
git push origin feature/your-feature-name
```

2. **Create Pull Request**

- Go to the original repository
- Click "New Pull Request"
- Select your branch
- Fill out the PR template

**PR Template:**

```markdown
## Description
Brief description of changes

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Documentation update
- [ ] Performance improvement

## Testing
Describe testing performed:
- [ ] Terraform validate
- [ ] Ansible syntax check
- [ ] Manual testing on Proxmox
- [ ] Validation script passes

## Checklist
- [ ] Code follows project style guidelines
- [ ] Documentation updated
- [ ] All tests pass
- [ ] No sensitive data in commits

## Related Issues
Fixes #(issue number)
```

3. **Wait for Review**

- Maintainers will review within 1-2 weeks
- Address feedback promptly
- Keep discussions constructive

### After PR is Merged

1. **Delete your branch**

```bash
git branch -d feature/your-feature-name
git push origin --delete feature/your-feature-name
```

2. **Sync your fork**

```bash
git checkout main
git pull upstream main
git push origin main
```

## Coding Standards

### Terraform

- Use `terraform fmt` for formatting
- Variables in `variables.tf`, not inline
- Add descriptions to all variables
- Use meaningful resource names
- Add comments for complex logic

**Example:**

```hcl
# Good
variable "vm_cores" {
  description = "Number of CPU cores allocated to the VM"
  type        = number
  default     = 4
}

# Bad
variable "cores" {
  type    = number
  default = 4
}
```

### Ansible

- Use YAML best practices (2-space indentation)
- Name all tasks descriptively
- Use `no_log: true` for sensitive operations
- Group related tasks
- Add comments for complex logic

**Example:**

```yaml
# Good
- name: Install AMD ROCm drivers and tools
  apt:
    name:
      - rocm-dkms
      - rocm-smi
    state: present

# Bad
- apt: name=rocm-dkms state=present
```

### Bash Scripts

- Use `#!/bin/bash` shebang
- Enable strict mode: `set -e`
- Add usage/help text
- Use functions for complex logic
- Add comments
- Use meaningful variable names

**Example:**

```bash
#!/bin/bash
set -e

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly NC='\033[0m'

# Good function
backup_database() {
    local vm_ip="$1"
    local backup_dir="$2"
    
    echo -e "${GREEN}Backing up database...${NC}"
    # Implementation
}
```

### Documentation

- Use clear, concise language
- Include code examples
- Add screenshots for UI steps
- Keep line length reasonable (80-120 chars)
- Use proper Markdown formatting

## Testing

### Manual Testing Checklist

Before submitting PR, test:

- [ ] Terraform provisioning works
- [ ] Ansible playbook completes successfully
- [ ] Validation script passes all checks
- [ ] GPU acceleration works in KASM
- [ ] Backup/restore scripts function
- [ ] Documentation is accurate

### Automated Testing

CI/CD runs automatically on PR:

- Terraform validation
- Ansible lint
- Documentation checks
- Security scans

Ensure all checks pass before requesting review.

## Documentation

### When to Update Documentation

Update documentation when you:

- Add new features
- Change existing behavior
- Fix bugs affecting documented procedures
- Add new scripts or tools
- Modify configuration options

### Documentation Structure

- **README.md** - Project overview, quick start
- **SETUP.md** - Complete setup guide
- **QUICK_REFERENCE.md** - Command reference
- **docs/troubleshooting.md** - Problem solutions
- **docs/api-integration.md** - API usage
- **CONTRIBUTING.md** - This file

### Documentation Style

- Use active voice
- Be specific and detailed
- Include examples
- Test all commands before documenting
- Add troubleshooting tips

## Questions?

- **General Questions:** Open a [Discussion](https://github.com/yourusername/kasm-proxmox-deployment/discussions)
- **Bug Reports:** Open an [Issue](https://github.com/yourusername/kasm-proxmox-deployment/issues)
- **Feature Requests:** Open an [Issue](https://github.com/yourusername/kasm-proxmox-deployment/issues) with `enhancement` label

## Recognition

Contributors will be:

- Listed in CONTRIBUTORS.md
- Mentioned in release notes
- Given credit in relevant documentation

Thank you for contributing! 🎉
