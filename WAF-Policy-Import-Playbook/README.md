# WAF Policy Import Playbook

An Ansible playbook that imports an F5 BIG-IP **Advanced WAF (AWAF / ASM)** policy from a JSON export file and, optionally, attaches the imported policy to an LTM virtual server.

This folder contains:

- `install_awaf_policy.yml` — the playbook.
- `setup_ansible_bigip_macos.sh` — bootstrap script for macOS control nodes.
- `setup_ansible_bigip_linux.sh` — bootstrap script for Linux control nodes.
- `setup_ansible_bigip_windows.md` — setup guide for Windows users (via WSL2).
- `examples/example-policy.json` — a minimal generic AWAF policy export for testing.

---

## What the playbook does

1. Validates that all required variables are supplied.
2. Confirms the policy JSON file exists on the Ansible controller.
3. Imports the policy onto the BIG-IP using `f5networks.f5_modules.bigip_asm_policy_import`.
4. Activates / applies the policy using `f5networks.f5_modules.bigip_asm_policy_manage`.
5. **Optionally** attaches the policy to a virtual server using `f5networks.f5_modules.bigip_virtual_server` (only if `virtual_server` is provided).

All communication with the BIG-IP is performed over **iControl REST** (HTTPS / 443).

---

## Prerequisites

- A BIG-IP with the AWAF / ASM module **provisioned** and licensed.
- An administrative account on the BIG-IP that can manage ASM policies and (optionally) modify LTM virtual servers.
- Network reachability from the Ansible controller to the BIG-IP management interface on TCP/443.
- A working Ansible + `f5networks.f5_modules` collection environment (see setup scripts below).

---

## Quick start

```bash
# 1. Bootstrap your environment (pick the right script for your OS)
./setup_ansible_bigip_macos.sh        # macOS
# or
./setup_ansible_bigip_linux.sh        # Linux
# Windows users: see setup_ansible_bigip_windows.md

# 2. Activate the virtualenv created by the bootstrap script
source ~/.venvs/ansible-f5/bin/activate
export ANSIBLE_CONFIG="$HOME/ansible-f5/ansible.cfg"

# 3. Run the playbook (import only)
ansible-playbook install_awaf_policy.yml \
  -e bigip_host=bigip.example.com \
    -e bigip_user=admin \
      -e bigip_password='REPLACE_ME' \
        -e policy_name=my_awaf_policy \
          -e policy_file=$PWD/examples/example-policy.json

          # 4. Run the playbook (import + attach to a virtual server)
          ansible-playbook install_awaf_policy.yml \
            -e bigip_host=bigip.example.com \
              -e bigip_user=admin \
                -e bigip_password='REPLACE_ME' \
                  -e policy_name=my_awaf_policy \
                    -e policy_file=$PWD/examples/example-policy.json \
                      -e virtual_server=vs_app1_https \
                        -e partition=Common
                        ```

                        ---

                        ## Variables

                        ### Required

                        | Variable | Description |
                        |---|---|
                        | `bigip_host` | Management IP or FQDN of the BIG-IP. |
                        | `bigip_user` | Admin user with rights to manage ASM and (optionally) LTM. |
                        | `bigip_password` | Password for `bigip_user`. Use `ansible-vault` in real deployments. |
                        | `policy_name` | Name to assign to the policy on the BIG-IP. |
                        | `policy_file` | Absolute or relative path to the policy JSON export on the controller. |

                        ### Optional

                        | Variable | Default | Description |
                        |---|---|---|
                        | `virtual_server` | _(unset)_ | If set, the imported policy is attached to this LTM virtual. |
                        | `partition` | `Common` | BIG-IP administrative partition for the policy and virtual. |
                        | `validate_certs` | `false` | Whether to validate the BIG-IP management TLS certificate. |

                        ---

                        ## Securing the BIG-IP password

                        Do **not** pass production passwords on the command line. Use `ansible-vault`:

                        ```bash
                        ansible-vault create ~/ansible-f5/secrets.yml
                        # inside that file:
                        # bigip_password: "your-real-password"

                        ansible-playbook install_awaf_policy.yml \
                          -e @~/ansible-f5/secrets.yml \
                            -e bigip_host=bigip.example.com \
                              -e bigip_user=admin \
                                -e policy_name=my_awaf_policy \
                                  -e policy_file=$PWD/examples/example-policy.json \
                                    --ask-vault-pass
                                    ```

                                    ---

                                    ## Environment setup tips

                                    ### macOS

                                    Run `setup_ansible_bigip_macos.sh`. It will:

                                    - Ensure Xcode Command Line Tools and Homebrew are installed.
                                    - Install `python@3.12`.
                                    - Create a virtualenv at `~/.venvs/ansible-f5`.
                                    - Install `ansible`, `ansible-core`, `requests`, `netaddr`, `objectpath`, `f5-icontrol-rest`, and `paramiko`.
                                    - Install the `f5networks.f5_modules` collection.
                                    - Write a starter `~/ansible-f5/inventory.ini` and `~/ansible-f5/ansible.cfg`.

                                    ### Linux (Debian/Ubuntu and RHEL/Rocky/Alma)

                                    Run `setup_ansible_bigip_linux.sh` as a user with `sudo`. It installs OS-level Python and Git via `apt` or `dnf`/`yum`, then performs the same venv / pip / collection setup as the macOS script.

                                    ### Windows

                                    Ansible's control node is not officially supported on native Windows. The recommended path is **Windows Subsystem for Linux 2 (WSL2)** running Ubuntu, then running the Linux bootstrap script inside WSL. Full step-by-step instructions are in [`setup_ansible_bigip_windows.md`](./setup_ansible_bigip_windows.md).

                                    ---

                                    ## References

                                    Official F5 documentation:

                                    - **F5 BIG-IP Ansible Collections (landing page):** <https://clouddocs.f5.com/products/orchestration/ansible/devel/>
                                    - **F5 `f5_modules` collection (imperative, REST):** <https://clouddocs.f5.com/products/orchestration/ansible/devel/f5_modules/index.html>
                                    - **F5 `f5_bigip` collection (declarative, HTTPAPI):** <https://clouddocs.f5.com/products/orchestration/ansible/devel/f5_bigip/index.html>
                                    - **`bigip_asm_policy_import` module:** <https://clouddocs.f5.com/products/orchestration/ansible/devel/f5_modules/modules/bigip_asm_policy_import.html>
                                    - **`bigip_asm_policy_manage` module:** <https://clouddocs.f5.com/products/orchestration/ansible/devel/f5_modules/modules/bigip_asm_policy_manage.html>
                                    - **`bigip_virtual_server` module:** <https://clouddocs.f5.com/products/orchestration/ansible/devel/f5_modules/modules/bigip_virtual_server.html>
                                    - **Upstream source (GitHub):** <https://github.com/F5Networks/f5-ansible>

                                    Ansible documentation:

                                    - **Installing Ansible:** <https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html>
                                    - **Using collections:** <https://docs.ansible.com/ansible/latest/collections_guide/index.html>
                                    - **Ansible Vault:** <https://docs.ansible.com/ansible/latest/vault_guide/index.html>

                                    ---

                                    ## License / disclaimer

                                    This playbook is provided as-is for operational convenience. Test against a non-production BIG-IP before using it against critical infrastructure. The example policy under `examples/` is a generic skeleton and is **not** intended for production traffic.
                                    
