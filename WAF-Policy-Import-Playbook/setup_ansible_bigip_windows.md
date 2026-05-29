# Setting up the Ansible control node on Windows

Ansible's control node is **not officially supported on native Windows**. The recommended
and supported approach is to run Ansible inside **Windows Subsystem for Linux 2 (WSL2)**
with an Ubuntu distribution, and then run `setup_ansible_bigip_linux.sh` from there.

This document walks you through the entire path.

---

## 1. Enable WSL2 and install Ubuntu

Open **PowerShell as Administrator** and run:

```powershell
wsl --install -d Ubuntu
```

This will:

- Enable the WSL and Virtual Machine Platform optional features.
- Download the Linux kernel update.
- Set WSL2 as the default version.
- Install Ubuntu and create a user account on first launch.

Reboot if prompted. After reboot, launch **Ubuntu** from the Start menu, set your
Linux username and password when prompted, and you'll land at a bash prompt.

Reference: <https://learn.microsoft.com/windows/wsl/install>

---

## 2. Update the WSL distro and install prerequisites

From the Ubuntu shell:

```bash
sudo apt-get update
sudo apt-get upgrade -y
sudo apt-get install -y git curl python3 python3-venv python3-pip ca-certificates
```

---

## 3. Clone this repository inside WSL

```bash
cd ~
git clone https://github.com/MarScope/WAF-Tools.git
cd WAF-Tools/WAF-Policy-Import-Playbook
```

> If your repo is private, authenticate with a GitHub Personal Access Token or use
> `gh auth login` from the [GitHub CLI](https://cli.github.com/) inside WSL.

---

## 4. Run the Linux bootstrap script

```bash
chmod +x setup_ansible_bigip_linux.sh
./setup_ansible_bigip_linux.sh
```

This installs Ansible into a virtualenv at `~/.venvs/ansible-f5` and writes a starter
`~/ansible-f5/inventory.ini` and `~/ansible-f5/ansible.cfg` inside your WSL home directory.

---

## 5. Run the playbook

```bash
source ~/.venvs/ansible-f5/bin/activate
export ANSIBLE_CONFIG="$HOME/ansible-f5/ansible.cfg"
cd ~/WAF-Tools/WAF-Policy-Import-Playbook

ansible-playbook install_awaf_policy.yml \
  -e bigip_host=bigip.example.com \
  -e bigip_user=admin \
  -e bigip_password='REPLACE_ME' \
  -e policy_name=my_awaf_policy \
  -e policy_file=$PWD/examples/example-policy.json
```

---

## Network notes (WSL2)

- WSL2 runs inside a lightweight VM. The BIG-IP management interface must be reachable
  from the WSL guest. If your BIG-IP is reachable from the Windows host, it is normally
  also reachable from WSL2 — outbound NAT is automatic.
- If you are on a corporate VPN, make sure your VPN client supports WSL2 (most modern
  clients do; some older clients require WSL1 or a `wsl --shutdown` after connecting).

---

## Why not use Ansible directly on Windows?

The Ansible community has explicitly chosen not to support Windows as a control node.
Running Ansible in WSL2 gives you a full Linux environment with all the Python tooling
the `f5networks.f5_modules` collection expects, and avoids fragile workarounds.

Reference: <https://docs.ansible.com/ansible/latest/os_guide/intro_windows.html#can-ansible-run-on-windows>

---

## Alternative: a remote Linux jumphost

If you cannot use WSL2 (for example, on a restricted corporate workstation), the next
best option is to SSH from Windows to a Linux jumphost and run the bootstrap script and
playbook from there. Any modern SSH client on Windows works:

- **OpenSSH** (built into Windows 10/11): `ssh user@jumphost.example.com`
- **PuTTY**: <https://www.putty.org/>
- **Windows Terminal + SSH**: <https://learn.microsoft.com/windows/terminal/>
