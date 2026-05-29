# Bot Defense Profile Playbook

Ansible playbook that applies a complete F5 BIG-IP AWAF **Bot Defense profile**
to a target BIG-IP using the iControl REST API. Covers the main profile,
class-overrides, whitelist entries, ASM <-> Bot Defense binding, and optional
virtual server attachment.

> **Reference:** F5 K63394784 — *Managing ASM Bot Defense profile using REST API*
> <https://my.f5.com/manage/s/article/K63394784>

## Why REST (not AS3 or tmsh)?

The iControl REST API exposes every field in this configuration with full
fidelity. AS3's `Bot_Defense_Profile` class supports most settings but does
**not** expose custom `blocking-page` HTML, `captcha-response` text,
`honeypot-page` HTML, per-entry `whitelist` source-address / match-order, or
several mobile-detection toggles. `tmsh` is faithful but not idempotent. REST
gives us both fidelity and clean PATCH-based reapply.

## Files

| File | Purpose |
|------|---------|
| `apply_bot_defense_rest.yml` | Main playbook (auth → profile → sub-collections → ASM binding → VS attach → save) |
| `vars/bot_defense_vars.yml` | Source of truth: every profile field in REST camelCase |

## Prerequisites

- Ansible 2.14+ on a control host (Linux, macOS, or WSL2)
- Network reachability to BIG-IP management interface (TCP 443)
- BIG-IP account with `admin` or equivalent role
- ASM (AWAF) provisioned on the target BIG-IP
- TMOS 15.1+ recommended (matches API examples in K63394784)

No Python SDK dependencies — the playbook uses only `ansible.builtin.uri`.

## Usage

Run from inside the playbook folder, the same way as `install_awaf_policy.yml`:

```bash
cd /Users/c.marshall/ansible-f5/Bot-Defense-Profile-Playbook
source /Users/c.marshall/ansible-f5/.venv/bin/activate   # same venv used for the WAF playbook

ansible-playbook apply_bot_defense_rest.yml \
  -e bigip_host=botpot.protea.dev \
  -e bigip_user=admin \
  -e bigip_password='YourPassword' \
  -e @vars/bot_defense_vars.yml
```

Attach to a virtual server in the same run:

```bash
ansible-playbook apply_bot_defense_rest.yml \
  -e bigip_host=botpot.protea.dev \
  -e bigip_user=admin \
  -e bigip_password='YourPassword' \
  -e virtual_server=vs_WS1_https \
  -e @vars/bot_defense_vars.yml
```

> Note: extra-var name is `virtual_server` (same as the WAF playbook). The
> `vars/bot_defense_vars.yml` file's `virtual_server_name` key is also
> honored as a fallback if you prefer to keep it in vars.

### Recommended: use ansible-vault

```bash
ansible-vault create vars/credentials.yml
# add: bigip_password: 'YourPassword'

ansible-playbook apply_bot_defense_rest.yml \
  -e @vars/credentials.yml \
  -e @vars/bot_defense_vars.yml \
  -e bigip_host=botpot.protea.dev \
  -e bigip_user=admin \
  --ask-vault-pass
```

## Customizing the profile

All field values live in `vars/bot_defense_vars.yml`. Edit there, not in the
playbook. Keys map 1:1 to iControl REST JSON (camelCase) — see K63394784 for
the full key list returned by:

```
GET /mgmt/tm/security/bot-defense/profile/~Common~bot-defense
```

### Adding a whitelist entry

```yaml
bot_whitelist:
  - name: "my_api_endpoint"
    matchOrder: 4
    sourceAddress: "10.0.0.0/8"
    url: "/internal/api/*"
```

### Adding a class override

```yaml
bot_class_overrides:
  - name: "Trusted Bot"
    partition: "Common"
    mitigation:
      action: "alarm"
```

## Idempotency

- Main profile: GET first, then POST if absent, PATCH if present.
- Sub-collections: per-item GET-then-POST-or-PATCH loop. Items removed from
  the vars file are **not** deleted from BIG-IP automatically — remove them
  manually via TMUI or extend the playbook with a DELETE pass if desired.
- ASM binding: GET first, POST if absent. Idempotent.
- VS attachment: POST returns 409 if already attached — the playbook
  treats 409 as success.

## References

- K63394784 — Managing ASM Bot Defense profile using REST API:
  <https://my.f5.com/manage/s/article/K63394784>
- iControl REST User Guide:
  <https://clouddocs.f5.com/api/icontrol-rest/>
- F5 Ansible Collection (used in sibling playbook):
  <https://clouddocs.f5.com/products/orchestration/ansible/devel/>
- ansible-vault docs:
  <https://docs.ansible.com/ansible/latest/vault_guide/index.html>

## Caveats

- The `defaults-from /Common/bot-defense` parent must exist on the target
  BIG-IP (default factory object).
- The ASM access policy referenced by `asm_profile_binding_name` must
  already exist; this playbook creates the *binding*, not the access policy.
- Captcha/blocking/honeypot page HTML in `vars/bot_defense_vars.yml` is a
  starting point. Customize for your branding.
- Sub-collection updates may require a `tmsh load sys config` if you also
  edit the config file directly — avoid mixing edit methods.
