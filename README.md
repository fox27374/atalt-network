# atalt-network

Ansible playbooks for the atalt hosts. The single role `roles/base` installs base packages and an OpenTelemetry Collector (otelcol-contrib) on every host. The collector sends host metrics and logs (journald, fail2ban) to Splunk HEC.

## Control host prerequisites

Install the required collections:

    ansible-galaxy collection install -r requirements.yml

Create the vault password file `~/.ansible/vault_pass` (never commit it):

    mkdir -p ~/.ansible
    (umask 077; openssl rand -base64 32 > ~/.ansible/vault_pass)

`ansible.cfg` reads this file automatically.

## Vault

The Splunk HEC token and admin password are not stored in the repo. Create the encrypted vault file:

    ansible-vault create group_vars/all/vault.yml

It must contain:

    vault_splunk_hec_token: <token>
    vault_splunk_admin_password: <password>
    vault_hetzner_dns_token: <token>   # Hetzner DNS API token, applied by gateway.yml

## Run

    ansible-playbook install_base.yml

## Checks

    ansible-lint
    ansible-playbook --syntax-check install_base.yml

## Firewall

`firewall.yml` applies the nftables input firewall from `roles/firewall` (table `inet atalt_filter`, other tables are not touched). Rules come from `firewall_base_rules` (group_vars/all), `firewall_group_rules` (group_vars/<group>.yml) and `firewall_host_rules` (host_vars/<host>.yml). Each apply arms a rollback timer (`firewall_rollback_seconds`) that restores the previous ruleset unless the host is still reachable afterwards.

Canary first, then everything:

    ansible-playbook firewall.yml --limit 10.140.60.252
    ansible-playbook firewall.yml

## Gateway

`gateway.yml` applies the shared Cilium Gateway `lan-gateway` (namespace `gateway`, 10.140.60.100, HTTPS on `*.lnxnet.org`, HTTP redirects to HTTPS) and its wildcard certificate. See `roles/gateway/README.md`.

Run from rp01:

    ~/venv-ansible/bin/ansible-playbook gateway.yml

Services add an HTTPRoute with parentRef pointing to `lan-gateway` in namespace `gateway`; external-dns watches these routes and creates DNS records.

## WireGuard and BIRD monitoring

Hosts with `setup_netmon: true` (dk-gate, ataltrp01, atwatrp02) run `prometheus-bird-exporter` and a textfile-only `prometheus-node-exporter` on loopback. `wg-textfile.timer` writes WireGuard peer metrics every 30 s. otel scrapes both (`otel_prometheus_scrapes` in host_vars) and ships them to `lnxnet_metrics`; the dashboard is `wireguard_bird` in app `lnxnet_perf`. `bird.log` rotates daily (3 kept).

    ansible-playbook install_base.yml --tags netmon,otel --limit <ip>

## BIRD

`bird.conf` on dk-gate (server template) and ataltrp01, atwatrp02 (client template) is managed by `roles/base/tasks/setup_bird.yml` (`setup_bird: true` in host_vars). Configs are checked with `bird -p -c` before they are written, and applied with `birdc configure`, which keeps BGP sessions up (a service restart would drop them; hold time is 6 s). Logging is info and above. Check first, dk-gate last:

    ansible-playbook install_base.yml --tags bird --limit <ip> --check --diff

## Security updates

Hosts with `setup_unattended_upgrades: true` (dk-gate) install Debian security updates daily and reboot at `unattended_upgrades_reboot_time` (default 04:00 local time) when an update needs it. A dk-gate reboot briefly interrupts all WireGuard tunnels.

    ansible-playbook install_base.yml --tags unattended_upgrades --limit 172.20.254.254
