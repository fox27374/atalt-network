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
    vault_letsencrypt_email: <address>   # Let's Encrypt account, applied by gateway.yml

## Run

    ansible-playbook install_base.yml

## Rebuild ataltpr06

On a fresh Ubuntu 24.04 with the `ansible` user and its key, run from rp01 in this order:

    ansible-playbook install_base.yml --limit 10.140.60.248
    ansible-playbook firewall.yml --limit 10.140.60.248
    ansible-playbook k3s.yml
    ansible-playbook gateway.yml
    ansible-playbook splunk.yml
    ansible-playbook home_assistant.yml   # needs the disk image, see roles/home_assistant/README.md
    ansible-playbook mdt.yml

Splunk data and the etcd snapshots exist only on ataltpr06. They are not backed up, so a rebuild loses them. k3s upgrades: see `roles/k3s/README.md`.

## Checks

    ansible-lint
    ansible-playbook --syntax-check install_base.yml

## Firewall

`firewall.yml` applies the nftables input firewall from `roles/firewall` (table `inet atalt_filter`, other tables are not touched). Rules come from `firewall_base_rules` (group_vars/all), `firewall_group_rules` (group_vars/<group>.yml) and `firewall_host_rules` (host_vars/<host>.yml). Each apply arms a rollback timer (`firewall_rollback_seconds`) that restores the previous ruleset unless the host is still reachable afterwards.

Canary first, then everything:

    ansible-playbook firewall.yml --limit 10.140.60.252
    ansible-playbook firewall.yml

## SSH

dk-gate has SSH open to the internet. `setup_ssh` manages its whole `sshd_config`: only `ssh_users` may log in, `ansible` with its key only, the others also with a password (`password_auth: true`). `setup_fail2ban` bans an address for 1 h after 5 failed logins in 10 minutes, longer for repeat offenders (max 1 week). The LAN and the WireGuard network are never banned.

Check first, and keep a second SSH session open while applying:

    ansible-playbook install_base.yml --tags ssh,fail2ban --limit 172.20.254.254 --check --diff

Unban an address on dk-gate:

    sudo fail2ban-client unban <ip>

## Gateway

`gateway.yml` applies the shared Cilium Gateway `lan-gateway` (namespace `gateway`, 10.140.60.100, HTTPS on `*.lnxnet.org`, HTTP redirects to HTTPS) and its wildcard certificate. It also installs cert-manager, its Hetzner webhook and external-dns. Run `k3s.yml` first on a new cluster. See `roles/gateway/README.md`.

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

All hosts (`setup_unattended_upgrades: true` in group_vars/all) install security updates daily: `unattended-upgrades` on Debian and Ubuntu, `dnf-automatic` on RHEL. When an update needs it, Debian and Ubuntu hosts reboot at `unattended_upgrades_reboot_time` (local time, `timezone` in group_vars/all, default 04:00, staggered in host_vars). `install_base.yml` also removes unused packages and schedules that reboot for the next night if one is pending; cancel it with `shutdown -c`. A dk-gate reboot briefly interrupts all WireGuard tunnels. ataltpr05 never reboots by itself (`unattended_upgrades_reboot: false`): check it with `needs-restarting -r` and reboot by hand.

    ansible-playbook install_base.yml --tags unattended_upgrades

Raspberry Pi kernel and firmware packages come from the Raspberry Pi archive, not Debian-Security, so they are not covered. `install_base.yml` upgrades them.
