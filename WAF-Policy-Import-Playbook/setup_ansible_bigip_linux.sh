#!/usr/bin/env bash
# setup_ansible_bigip_linux.sh
# Installs and configures Ansible plus the F5 BIG-IP collection (f5networks.f5_modules)
# and the Python dependencies needed for AWAF/ASM module support.
# Supports Debian/Ubuntu and RHEL/Rocky/Alma. Run as a user with sudo.

set -euo pipefail

PYTHON_BIN="${PYTHON_BIN:-python3}"
ANSIBLE_VENV="${ANSIBLE_VENV:-$HOME/.venvs/ansible-f5}"
F5_COLLECTION="f5networks.f5_modules"
F5_COLLECTION_VERSION="${F5_COLLECTION_VERSION:-}"

log() { printf '[setup] %s\n' "$*"; }
die() { printf '[setup][error] %s\n' "$*" >&2; exit 1; }

install_os_packages() {
  if [ -f /etc/debian_version ]; then
    log "Detected Debian/Ubuntu — installing OS prerequisites"
    sudo apt-get update -y
    sudo apt-get install -y python3 python3-venv python3-pip git curl ca-certificates
  elif [ -f /etc/redhat-release ]; then
    log "Detected RHEL family — installing OS prerequisites"
    sudo dnf install -y python3 python3-pip git curl ca-certificates || \
      sudo yum install -y python3 python3-pip git curl ca-certificates
  else
    die "Unsupported OS family — please install python3, pip, and git manually."
  fi
}

create_venv() {
  log "Creating Python virtualenv at ${ANSIBLE_VENV}"
  mkdir -p "$(dirname "${ANSIBLE_VENV}")"
  if [ -d "${ANSIBLE_VENV}" ] && [ ! -x "${ANSIBLE_VENV}/bin/python" ]; then
    log "Removing incomplete venv at ${ANSIBLE_VENV}"
    rm -rf "${ANSIBLE_VENV}"
  fi
  "${PYTHON_BIN}" -m venv "${ANSIBLE_VENV}"
  # shellcheck disable=SC1091
  source "${ANSIBLE_VENV}/bin/activate"
  pip install --upgrade pip wheel setuptools
}

install_python_deps() {
  log "Installing Ansible and Python libraries required by f5_modules (REST transport)"
  pip install \
    "ansible-core>=2.15,<2.17" \
    "ansible>=8,<10" \
    "requests" \
    "netaddr" \
    "objectpath" \
    "f5-icontrol-rest" \
    "paramiko"
}

install_f5_collection() {
  if [ -n "${F5_COLLECTION_VERSION}" ]; then
    log "Installing ${F5_COLLECTION}:${F5_COLLECTION_VERSION}"
    ansible-galaxy collection install "${F5_COLLECTION}:${F5_COLLECTION_VERSION}" --upgrade
  else
    log "Installing latest ${F5_COLLECTION}"
    ansible-galaxy collection install "${F5_COLLECTION}" --upgrade
  fi
}

write_sample_inventory() {
  local inv_dir="${HOME}/ansible-f5"
  mkdir -p "${inv_dir}"
  cat > "${inv_dir}/inventory.ini" <<'EOF'
[bigip]
# bigip01 ansible_host=10.0.0.245

[bigip:vars]
ansible_connection=local
ansible_python_interpreter="{{ ansible_playbook_python }}"
EOF
  cat > "${inv_dir}/ansible.cfg" <<EOF
[defaults]
inventory = ${inv_dir}/inventory.ini
host_key_checking = False
retry_files_enabled = False
stdout_callback = yaml
collections_path = ~/.ansible/collections
EOF
  log "Wrote sample inventory + ansible.cfg under ${inv_dir}"
}

verify() {
  log "Verifying installation"
  ansible --version
  ansible-galaxy collection list "${F5_COLLECTION}" || true
  if ansible-doc -t module f5networks.f5_modules.bigip_asm_policy_import >/dev/null 2>&1; then
    log "bigip_asm_policy_import is available."
  else
    die "bigip_asm_policy_import not available — check collection install."
  fi
}

main() {
  install_os_packages
  create_venv
  install_python_deps
  install_f5_collection
  write_sample_inventory
  verify
  cat <<EOF

[setup] Done.

To use this environment in new shells:
    source "${ANSIBLE_VENV}/bin/activate"
    export ANSIBLE_CONFIG="\$HOME/ansible-f5/ansible.cfg"

Then run the playbook:
    ansible-playbook install_awaf_policy.yml \\
        -e bigip_host=10.0.0.245 \\
        -e bigip_user=admin \\
        -e bigip_password='REDACTED' \\
        -e policy_name=app1_awaf \\
        -e policy_file=/path/to/app1_awaf.json \\
        [-e virtual_server=vs_app1_https]

EOF
}

main "$@"
