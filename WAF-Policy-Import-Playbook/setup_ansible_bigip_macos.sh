#!/usr/bin/env bash
# setup_ansible_bigip_macos.sh
# Installs and configures Ansible plus the F5 BIG-IP collection (f5networks.f5_modules)
# and the Python dependencies needed for AWAF/ASM module support — macOS edition.
#
# Tested on macOS 13+ (Apple Silicon and Intel). Run as your normal user, not root.

set -euo pipefail

PYTHON_VERSION="${PYTHON_VERSION:-3.12}"
ANSIBLE_VENV="${ANSIBLE_VENV:-$HOME/.venvs/ansible-f5}"
F5_COLLECTION="f5networks.f5_modules"
F5_COLLECTION_VERSION="${F5_COLLECTION_VERSION:-}"

log() { printf '[setup] %s\n' "$*"; }
die() { printf '[setup][error] %s\n' "$*" >&2; exit 1; }

require_macos() {
  [ "$(uname -s)" = "Darwin" ] || die "This script only runs on macOS. Use the Linux version on other OSes."
}

ensure_xcode_clt() {
  if ! xcode-select -p >/dev/null 2>&1; then
    log "Installing Xcode Command Line Tools (a GUI prompt will appear) ..."
    xcode-select --install || true
    log "Re-run this script after the Command Line Tools installation completes."
    exit 0
  fi
}

ensure_homebrew() {
  if ! command -v brew >/dev/null 2>&1; then
    log "Homebrew not found — installing Homebrew"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
  command -v brew >/dev/null 2>&1 || die "Homebrew install appears to have failed."
}

install_brew_packages() {
  log "Installing/upgrading Homebrew packages: python@${PYTHON_VERSION}, git, curl, ca-certificates"
  brew update
  brew install "python@${PYTHON_VERSION}" git curl ca-certificates || true
  brew link --overwrite --force "python@${PYTHON_VERSION}" || true
}

resolve_python_bin() {
  local brew_prefix
  brew_prefix="$(brew --prefix "python@${PYTHON_VERSION}")"
  PYTHON_BIN="${brew_prefix}/bin/python${PYTHON_VERSION}"
  [ -x "${PYTHON_BIN}" ] || PYTHON_BIN="$(command -v "python${PYTHON_VERSION}" || command -v python3)"
  [ -x "${PYTHON_BIN}" ] || die "Could not locate a usable python3 binary."
  log "Using Python interpreter: ${PYTHON_BIN}"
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
  require_macos
  ensure_xcode_clt
  ensure_homebrew
  install_brew_packages
  resolve_python_bin
  create_venv
  install_python_deps
  install_f5_collection
  write_sample_inventory
  verify
  cat <<EOF

[setup] Done.

To use this environment in new terminals:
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

Tip: store the BIG-IP password with ansible-vault rather than passing it on the CLI.

EOF
}

main "$@"
