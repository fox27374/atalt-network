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

## Rebuild ataltpr05

ataltpr05 is the agent box: Claude Code and T3 Code run there as user `claude`, without sudo. `agent.yml` sets it up on Debian 13 and refuses other systems.

1. Move Home Assistant first (`roles/home_assistant/README.md`). The reinstall deletes everything on ataltpr05.
2. On ataltpr05, stop T3 Code so that its database is copied complete. This ends all agent sessions:

        sudo systemctl --user -M claude@ stop t3code

3. On rp01, refresh the backup (`/home`, `/etc`, `/root`) and check it. Continue only if this prints `exit=0` and `backup ok`:

        sudo /var/backups/ataltpr05/pull.sh
        sudo cat /var/backups/ataltpr05/status
        sudo zstd -t /var/backups/ataltpr05/data.tar.zst && echo backup ok

4. Install Debian 13 (amd64 netinst) with host name `ataltpr05`, domain `lnxnet.org` and user `dkofler`. Set the network up by hand with the static address 10.140.60.249. Leave the root password empty, so that `dkofler` gets sudo. Select only "SSH server" and "standard system utilities", no desktop.
5. On rp01, as `claude`, create the `ansible` user:

        ssh-keygen -R 10.140.60.249
        KEY=$(ssh-keygen -y -f ~/.ssh/id_atalt_ansible)
        ssh -t dkofler@10.140.60.249 "sudo sh -c 'apt-get install -y python3; useradd -m -s /bin/bash ansible; install -d -m 700 -o ansible -g ansible /home/ansible/.ssh; echo $KEY > /home/ansible/.ssh/authorized_keys; chown ansible: /home/ansible/.ssh/authorized_keys; chmod 600 /home/ansible/.ssh/authorized_keys; echo \"ansible ALL=(ALL) NOPASSWD:ALL\" > /etc/sudoers.d/ansible; chmod 440 /etc/sudoers.d/ansible'"

6. On rp01, deploy:

        cd ~/atalt-network && git pull --ff-only
        export PATH=~/venv-ansible/bin:$PATH
        ansible-galaxy collection install -r requirements.yml
        ansible-playbook install_base.yml --limit 10.140.60.249
        ansible-playbook firewall.yml --limit 10.140.60.249
        ansible-playbook agent.yml

    `agent.yml` creates a new SSH key for `claude`, authorizes it on rp01 and ataltpr06, and removes the key of the old installation there.

7. On rp01, restore projects, threads and Claude sessions. This replaces the new, empty T3 Code data:

        A="ssh -i ~/.ssh/id_atalt_ansible ansible@10.140.60.249"
        $A "sudo systemctl --user -M claude@ stop t3code && sudo rm -rf /home/claude/.t3/userdata"
        sudo zstd -dc /var/backups/ataltpr05/data.tar.zst | $A "sudo tar -xpf - -C / home/claude/.t3/userdata home/claude/.t3/worktrees home/claude/.claude/projects home/claude/.claude/plugins home/claude/work"
        $A "sudo systemctl --user -M claude@ start t3code"

8. On ataltpr05, log in again: `sudo -iu claude`, then `claude` (follow the login), `gh auth login` and `t3 pair`.
9. When everything works, delete the backup on rp01. It contains old credentials: `sudo rm -r /var/backups/ataltpr05`.

`roles/agent/files/claude` is the source of the global Claude instructions, agents and skills: change them here, a deploy overwrites them on the box. `settings.json` is only created if it is missing. The permission rules of the agent are left out of it on purpose: set them yourself on the box.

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

All hosts (`setup_unattended_upgrades: true` in group_vars/all) install security updates daily: `unattended-upgrades` on Debian and Ubuntu, `dnf-automatic` on RHEL. When an update needs it, Debian and Ubuntu hosts reboot at `unattended_upgrades_reboot_time` (local time, `timezone` in group_vars/all, default 04:00, staggered in host_vars). `install_base.yml` also removes unused packages and schedules that reboot for the next night if one is pending; cancel it with `shutdown -c`. A dk-gate reboot briefly interrupts all WireGuard tunnels. ataltpr05 reboots last, at 05:20, which interrupts running agent sessions.

    ansible-playbook install_base.yml --tags unattended_upgrades

Raspberry Pi kernel and firmware packages come from the Raspberry Pi archive, not Debian-Security, so they are not covered. `install_base.yml` upgrades them.
