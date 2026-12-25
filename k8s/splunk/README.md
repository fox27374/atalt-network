# Splunk (HEC target for otelcol)

Splunk Enterprise, free licence, as a single-replica k3s workload on `ataltpr06`
(ssh alias `claude-tpr06`). Receives otelcol events and metrics on HEC
`https://hec.lnxnet.org:8088/services/collector` (self-signed TLS, token auth).

Indexes (created from `10-config.yml`):
- `lnxnet_logs` (event), 30 days retention, 10 GB max
- `lnxnet_metrics` (metric), 30 days retention, 8 GB max

## Prerequisites

- `~/.config/claude-deploy/splunk-admin` on the machine running the deploy (mode 600, one line): Splunk admin password
- HEC token: read from the ansible vault (`vault_splunk_hec_token`) over `ssh claude-rp01`, the same variable otelcol uses. No local token file.

## Deploy

    scripts/splunk-deploy            # apply, create secret, wait for rollout, HEC smoke test
    scripts/splunk-deploy --dry-run  # server-side dry-run only

## UI access

The free licence has no login, so the web UI must stay unrouted (no Service of type
NodePort/LoadBalancer, no Route/Ingress). Reach it with a port-forward:

    ssh -L 8000:localhost:8000 claude-tpr06 'kubectl -n splunk port-forward svc/splunk 8000:8000'

Then open http://localhost:8000 on the Mac.

## Rollback

    ssh claude-tpr06 'kubectl -n splunk rollout undo deploy/splunk'

Data lives in PVC `splunk-var` (20Gi, local-path). Rolling back the Deployment does not delete it.
