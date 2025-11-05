# KASM API Integration Guide

This guide covers programmatic management of KASM Workspaces using the REST API.

## Table of Contents

1. [API Overview](#api-overview)
2. [Authentication](#authentication)
3. [Common API Operations](#common-api-operations)
4. [Ansible Integration Examples](#ansible-integration-examples)
5. [Python SDK Examples](#python-sdk-examples)
6. [Automated User Management](#automated-user-management)
7. [Automated Workspace Configuration](#automated-workspace-configuration)
8. [Monitoring and Metrics](#monitoring-and-metrics)

---

## API Overview

### Base URL
```
https://192.168.1.201/api/public
```

### Authentication Methods

1. **API Key** (Recommended for automation)
2. **Username/Password** (For initial setup)

### API Documentation
- **Official Docs:** https://www.kasmweb.com/docs/latest/api.html
- **Interactive API Explorer:** `https://192.168.1.201/api/docs`

---

## Authentication

### Method 1: Get API Token with Username/Password

```bash
# Get auth token
curl -k -X POST 'https://192.168.1.201/api/public/login' \
  -H 'Content-Type: application/json' \
  -d '{
    "username": "admin@kasm.local",
    "password": "your-admin-password"
  }'

# Response:
# {
#   "token": "eyJ0eXAiOiJKV1QiLCJhbGc...",
#   "user": {...}
# }
```

### Method 2: Create API Key (Persistent)

1. Log into KASM UI
2. Navigate to: **Admin** → **API Keys**
3. Click **Create API Key**
4. Copy the key (you'll only see it once!)
5. Use in API calls:

```bash
curl -k 'https://192.168.1.201/api/public/get_kasms' \
  -H 'Authorization: Bearer YOUR-API-KEY'
```

### Store API Key Securely

```bash
# Option 1: Ansible Vault
ansible-vault create ansible/group_vars/kasm_servers/api_keys.yml

# Add:
# kasm_api_key: "your-api-key-here"

# Option 2: Environment Variable
export KASM_API_KEY="your-api-key-here"
```

---

## Common API Operations

### 1. List All Users

```bash
curl -k -X POST 'https://192.168.1.201/api/public/get_users' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{}'
```

### 2. Create User

```bash
curl -k -X POST 'https://192.168.1.201/api/public/create_user' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{
    "target_user": {
      "username": "newuser@kasm.local",
      "first_name": "New",
      "last_name": "User",
      "email": "newuser@example.com",
      "password": "SecurePassword123!",
      "disabled": false
    }
  }'
```

### 3. Update User Password

```bash
curl -k -X POST 'https://192.168.1.201/api/public/update_user' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{
    "target_user": {
      "user_id": "USER-UUID-HERE",
      "password": "NewPassword123!"
    }
  }'
```

### 4. List Workspaces (Images)

```bash
curl -k -X POST 'https://192.168.1.201/api/public/get_images' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{}'
```

### 5. Update Workspace Configuration

```bash
curl -k -X POST 'https://192.168.1.201/api/public/update_image' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{
    "target_image": {
      "image_id": "IMAGE-UUID-HERE",
      "docker_run_config": {
        "devices": ["/dev/dri:/dev/dri"]
      }
    }
  }'
```

### 6. Get Active Sessions

```bash
curl -k -X POST 'https://192.168.1.201/api/public/get_kasms' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{}'
```

### 7. Terminate Session

```bash
curl -k -X POST 'https://192.168.1.201/api/public/delete_kasm' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{
    "target_kasm": {
      "kasm_id": "KASM-SESSION-UUID"
    }
  }'
```

---

## Ansible Integration Examples

### Example 1: Automated User Creation Playbook

```yaml
---
# File: ansible/playbooks/create-kasm-users.yml
- name: Create KASM Users from CSV
  hosts: localhost
  gather_facts: no
  vars:
    kasm_api_url: "https://192.168.1.201/api/public"
    kasm_api_key: "{{ lookup('env', 'KASM_API_KEY') }}"
    users_csv: "users.csv"
  
  tasks:
    - name: Read users from CSV
      read_csv:
        path: "{{ users_csv }}"
      register: users_data
    
    - name: Create each user in KASM
      uri:
        url: "{{ kasm_api_url }}/create_user"
        method: POST
        headers:
          Authorization: "Bearer {{ kasm_api_key }}"
          Content-Type: "application/json"
        body_format: json
        body:
          target_user:
            username: "{{ item.email }}"
            first_name: "{{ item.first_name }}"
            last_name: "{{ item.last_name }}"
            email: "{{ item.email }}"
            password: "{{ item.temp_password }}"
            disabled: false
        validate_certs: no
        status_code: 200
      loop: "{{ users_data.list }}"
      no_log: true
    
    - name: Display results
      debug:
        msg: "Created {{ users_data.list | length }} users"
```

**users.csv:**
```csv
first_name,last_name,email,temp_password
John,Doe,john.doe@example.com,TempPass123!
Jane,Smith,jane.smith@example.com,TempPass456!
```

**Run:**
```bash
export KASM_API_KEY="your-api-key"
ansible-playbook ansible/playbooks/create-kasm-users.yml
```

---

### Example 2: Configure All Workspaces with GPU

```yaml
---
# File: ansible/playbooks/enable-gpu-all-workspaces.yml
- name: Enable GPU for All KASM Workspaces
  hosts: localhost
  gather_facts: no
  vars:
    kasm_api_url: "https://192.168.1.201/api/public"
    kasm_api_key: "{{ lookup('env', 'KASM_API_KEY') }}"
    gpu_config:
      devices:
        - "/dev/dri:/dev/dri"
  
  tasks:
    - name: Get list of all workspaces
      uri:
        url: "{{ kasm_api_url }}/get_images"
        method: POST
        headers:
          Authorization: "Bearer {{ kasm_api_key }}"
          Content-Type: "application/json"
        body_format: json
        body: {}
        validate_certs: no
        status_code: 200
      register: workspaces
    
    - name: Enable GPU for each workspace
      uri:
        url: "{{ kasm_api_url }}/update_image"
        method: POST
        headers:
          Authorization: "Bearer {{ kasm_api_key }}"
          Content-Type: "application/json"
        body_format: json
        body:
          target_image:
            image_id: "{{ item.image_id }}"
            docker_run_config: "{{ gpu_config }}"
        validate_certs: no
        status_code: 200
      loop: "{{ workspaces.json.images }}"
      when: item.enabled
    
    - name: Display results
      debug:
        msg: "GPU enabled for {{ workspaces.json.images | length }} workspaces"
```

---

### Example 3: Automated Password Rotation

```yaml
---
# File: ansible/playbooks/rotate-passwords.yml
- name: Rotate KASM Passwords
  hosts: localhost
  gather_facts: no
  vars:
    kasm_api_url: "https://192.168.1.201/api/public"
    kasm_api_key: "{{ lookup('env', 'KASM_API_KEY') }}"
  
  tasks:
    - name: Generate new admin password
      set_fact:
        new_admin_password: "{{ lookup('password', '/dev/null length=32 chars=ascii_letters,digits,punctuation') }}"
    
    - name: Get admin user ID
      uri:
        url: "{{ kasm_api_url }}/get_users"
        method: POST
        headers:
          Authorization: "Bearer {{ kasm_api_key }}"
        body_format: json
        body: {}
        validate_certs: no
      register: users
    
    - name: Find admin user
      set_fact:
        admin_user_id: "{{ item.user_id }}"
      loop: "{{ users.json.users }}"
      when: item.username == "admin@kasm.local"
    
    - name: Update admin password
      uri:
        url: "{{ kasm_api_url }}/update_user"
        method: POST
        headers:
          Authorization: "Bearer {{ kasm_api_key }}"
        body_format: json
        body:
          target_user:
            user_id: "{{ admin_user_id }}"
            password: "{{ new_admin_password }}"
        validate_certs: no
        status_code: 200
      no_log: true
    
    - name: Update vault file with new password
      lineinfile:
        path: "ansible/host_vars/192.168.1.201.yml"
        regexp: '^kasm_admin_password:'
        line: 'kasm_admin_password: "{{ new_admin_password }}"'
      delegate_to: localhost
    
    - name: Encrypt vault file
      command: ansible-vault encrypt ansible/host_vars/192.168.1.201.yml
      when: not (lookup('file', 'ansible/host_vars/192.168.1.201.yml') is search('$ANSIBLE_VAULT'))
```

---

## Python SDK Examples

### Setup

```bash
pip install requests
```

### Example: KASM API Client Class

```python
#!/usr/bin/env python3
# File: scripts/kasm_client.py

import requests
import json
from typing import Dict, List, Optional

class KasmClient:
    """Simple KASM API client"""
    
    def __init__(self, base_url: str, api_key: str, verify_ssl: bool = False):
        self.base_url = base_url.rstrip('/')
        self.api_key = api_key
        self.verify_ssl = verify_ssl
        self.session = requests.Session()
        self.session.headers.update({
            'Authorization': f'Bearer {api_key}',
            'Content-Type': 'application/json'
        })
    
    def _post(self, endpoint: str, data: Dict = None) -> Dict:
        """Make POST request to API"""
        url = f"{self.base_url}/{endpoint}"
        response = self.session.post(
            url,
            json=data or {},
            verify=self.verify_ssl
        )
        response.raise_for_status()
        return response.json()
    
    def list_users(self) -> List[Dict]:
        """Get all users"""
        result = self._post('get_users')
        return result.get('users', [])
    
    def create_user(self, username: str, password: str, 
                   first_name: str = '', last_name: str = '',
                   email: str = '') -> Dict:
        """Create new user"""
        return self._post('create_user', {
            'target_user': {
                'username': username,
                'password': password,
                'first_name': first_name,
                'last_name': last_name,
                'email': email or username,
                'disabled': False
            }
        })
    
    def update_user_password(self, user_id: str, new_password: str) -> Dict:
        """Update user password"""
        return self._post('update_user', {
            'target_user': {
                'user_id': user_id,
                'password': new_password
            }
        })
    
    def list_workspaces(self) -> List[Dict]:
        """Get all workspace images"""
        result = self._post('get_images')
        return result.get('images', [])
    
    def update_workspace_gpu(self, image_id: str) -> Dict:
        """Enable GPU for workspace"""
        return self._post('update_image', {
            'target_image': {
                'image_id': image_id,
                'docker_run_config': {
                    'devices': ['/dev/dri:/dev/dri']
                }
            }
        })
    
    def list_active_sessions(self) -> List[Dict]:
        """Get all active sessions"""
        result = self._post('get_kasms')
        return result.get('kasms', [])
    
    def terminate_session(self, kasm_id: str) -> Dict:
        """Terminate a session"""
        return self._post('delete_kasm', {
            'target_kasm': {
                'kasm_id': kasm_id
            }
        })

# Usage example
if __name__ == '__main__':
    import os
    
    api_key = os.environ.get('KASM_API_KEY')
    if not api_key:
        print("Set KASM_API_KEY environment variable")
        exit(1)
    
    client = KasmClient(
        base_url='https://192.168.1.201/api/public',
        api_key=api_key
    )
    
    # List all users
    users = client.list_users()
    print(f"Found {len(users)} users")
    
    # List active sessions
    sessions = client.list_active_sessions()
    print(f"Active sessions: {len(sessions)}")
```

---

### Example: Bulk User Import

```python
#!/usr/bin/env python3
# File: scripts/import_users.py

import csv
import sys
from kasm_client import KasmClient
import os

def import_users_from_csv(csv_file: str, api_key: str):
    """Import users from CSV file"""
    
    client = KasmClient(
        base_url='https://192.168.1.201/api/public',
        api_key=api_key
    )
    
    with open(csv_file, 'r') as f:
        reader = csv.DictReader(f)
        
        for row in reader:
            try:
                result = client.create_user(
                    username=row['email'],
                    password=row['temp_password'],
                    first_name=row['first_name'],
                    last_name=row['last_name'],
                    email=row['email']
                )
                print(f"✓ Created user: {row['email']}")
            except Exception as e:
                print(f"✗ Failed to create {row['email']}: {e}")

if __name__ == '__main__':
    if len(sys.argv) != 2:
        print("Usage: python import_users.py users.csv")
        sys.exit(1)
    
    api_key = os.environ.get('KASM_API_KEY')
    if not api_key:
        print("Set KASM_API_KEY environment variable")
        sys.exit(1)
    
    import_users_from_csv(sys.argv[1], api_key)
```

---

## Monitoring and Metrics

### Get System Stats

```bash
curl -k -X POST 'https://192.168.1.201/api/public/get_stats' \
  -H 'Authorization: Bearer YOUR-API-KEY' \
  -H 'Content-Type: application/json' \
  -d '{}'
```

### Monitor Active Sessions (Prometheus-style)

```python
#!/usr/bin/env python3
# File: scripts/kasm_metrics.py

from kasm_client import KasmClient
import os
import time

def collect_metrics():
    """Collect KASM metrics"""
    api_key = os.environ.get('KASM_API_KEY')
    client = KasmClient('https://192.168.1.201/api/public', api_key)
    
    users = client.list_users()
    sessions = client.list_active_sessions()
    workspaces = client.list_workspaces()
    
    metrics = {
        'kasm_users_total': len(users),
        'kasm_users_active': len([u for u in users if not u.get('disabled')]),
        'kasm_sessions_active': len(sessions),
        'kasm_workspaces_total': len(workspaces),
        'kasm_workspaces_enabled': len([w for w in workspaces if w.get('enabled')])
    }
    
    return metrics

if __name__ == '__main__':
    while True:
        metrics = collect_metrics()
        for key, value in metrics.items():
            print(f"{key} {value}")
        time.sleep(60)
```

---

## Security Best Practices

1. **Store API keys in Ansible Vault:**
   ```bash
   ansible-vault encrypt_string 'your-api-key' --name 'kasm_api_key'
   ```

2. **Use HTTPS only** (already default in our setup)

3. **Rotate API keys regularly:**
   - Create new key in UI
   - Update vault file
   - Delete old key

4. **Limit API key permissions:**
   - Create service accounts with limited roles
   - Don't use admin@kasm.local for automation

5. **Audit API usage:**
   - Check KASM audit logs regularly
   - Monitor for unexpected API calls

---

## Additional Resources

- **KASM API Docs:** https://www.kasmweb.com/docs/latest/developers/developer_api.html
- **Interactive API Explorer:** `https://your-kasm-ip/api/docs`
- **Example Scripts:** `scripts/` directory in this repository

---

**Need help?** Check the troubleshooting guide or open a GitHub issue.
