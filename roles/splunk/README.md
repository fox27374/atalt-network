# Splunk (HEC target for otelcol)

Splunk Enterprise, free licence, as a single-replica k3s workload on `ataltpr06`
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

The free licence has no login, so the web UI must stay unrouted (no Service of type
NodePort/LoadBalancer, no Route/Ingress). Reach it with a port-forward:

    ssh -L 8000:localhost:8000 claude-tpr06 'kubectl -n splunk port-forward svc/splunk 8000:8000'

Then open http://localhost:8000 on the Mac.

## Rollback

    ssh claude-tpr06 'kubectl -n splunk rollout undo deploy/splunk'

Data lives in PVC `splunk-var` (20Gi, local-path). Rolling back the Deployment does not delete it.
