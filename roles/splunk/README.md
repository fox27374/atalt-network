# Splunk (HEC target for otelcol)

Splunk Enterprise, free licence (`SPLUNK_LICENSE_URI=Free`, set at every pod start), as a single-replica k3s workload on `ataltpr06`
(ssh user `ansible`, host `10.140.60.248`). Receives otelcol events and metrics on HEC
`https://hec.lnxnet.org:8088/services/collector` (self-signed TLS, token auth).

Indexes (created from `files/10-config.yml`):
- `lnxnet_logs` (event), 30 days retention, 10 GB max
- `lnxnet_metrics` (metric), 30 days retention, 8 GB max

## Prerequisites

Vault variables (`group_vars/all/vault.yml`, see the repo README):
- `vault_splunk_admin_password`: Splunk admin password, set on first start
- `vault_splunk_hec_token`: HEC token, also used by otelcol

The role asserts both before touching the cluster.

## Deploy

Run on claude-rp01 (deployment host):

    cd ~/atalt-network && ~/venv-ansible/bin/ansible-playbook splunk.yml

The play applies the namespace, creates or updates Secret `splunk-secrets`, applies the
config and workload manifests, restarts the pod if the secret changed, waits for the
rollout and checks HEC health (`https://localhost:8088/services/collector/health`, 200).
Secret values are passed on stdin and `no_log` is set; they never appear in output.

## UI access

Access the web UI at **https://splunk.lnxnet.org** (LAN only via the gateway; free licence, no login required).
Dashboards do not refresh on their own: the free licence reports no user capabilities, so a `refresh` setting only
triggers an "Auto refresh is disabled" warning. Reload the page for new data.

Port-forward still works as a fallback:

    ssh -L 8000:localhost:8000 claude-tpr06 'kubectl -n splunk port-forward svc/splunk 8000:8000'

Then open http://localhost:8000.

## Dashboards (app `lnxnet_perf`)

Dashboard Studio app, LAN only, at https://splunk.lnxnet.org/app/lnxnet_perf:

- `fleet_overview`: all hosts, CPU/memory/worst disk/load with status colours (CPU 80/95 %, memory 85/95 %, disk 80/90 %). Click a row for `host_detail`.
- `host_detail`: time series for one host (dropdown). The host list is static in the input; add new hosts there.
- `wireguard_bird`: WireGuard peers (handshake age, traffic) and BIRD protocols (state, imported/exported routes) from dk-gate, ataltrp01 and atwatrp02. Metrics come from the exporters set up by `roles/base` `setup_netmon`.
- `dns_blocky`: Blocky rates, latency, top clients and domains (metrics plus `queryLog` events in `lnxnet_logs`).
- `ssh_security`: SSH logins, failed attempts, attacking IPs and countries, logins after 5 or more failures from the same IP, fail2ban bans. Parsing lives in the macros `ssh_auth` and `fail2ban_actions` (`default/macros.conf`). The host list is static, as in `host_detail`.

Files live in `files/apps/lnxnet_perf/`. The play turns them into ConfigMap `splunk-app-lnxnet-perf`
and an init container copies it into the pod at start (the image chowns `/opt/splunk`, which fails on a read-only mount). A content change rolls the pod, so a dashboard edit restarts Splunk once. Changes go through git, not the UI. A new file needs one
entry in `splunk_app_files` (defaults/main.yml): ConfigMap keys cannot contain `/`, that list maps key to path.
Dashboard JSON was generated and every search tested against Splunk; edit the XML directly from now on.

## Rollback

    ssh claude-tpr06 'kubectl -n splunk rollout undo deploy/splunk'

Data lives in PVC `splunk-var` (20Gi, local-path). Rolling back the Deployment does not delete it.
