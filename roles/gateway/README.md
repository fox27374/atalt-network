# gateway

Cilium Gateway API with cert-manager and external-dns for the LAN. Provides wildcard HTTPS termination at a reserved load balancer IP (10.140.60.100 by default). HTTP requests are redirected to HTTPS.

Run: `~/venv-ansible/bin/ansible-playbook gateway.yml`

## What it creates

- Namespace `gateway`
- Certificate `lan-wildcard-tls` (cert-manager, Let's Encrypt via Hetzner DNS-01)
- Secrets `cert-manager/hetzner-secret` and `external-dns/hetzner` from `vault_hetzner_dns_token`; external-dns restarts when the token changes.
- Gateway `lan-gateway` (Cilium GatewayClass)
  - HTTPS listener on port 443, hostname `*.lnxnet.org`, TLS termination
  - HTTP listener on port 80, redirects to HTTPS
- HTTPRoute `https-redirect` for the HTTP→HTTPS redirect
- CiliumL2AnnouncementPolicy for LB IP announcement

## Adding a workload route

To expose a service via the gateway, create an HTTPRoute in the service's namespace with:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: <service-name>
  namespace: <service-namespace>
  annotations:
    external-dns.alpha.kubernetes.io/ttl: "300"   # default is 86400
spec:
  parentRefs:
    - name: lan-gateway
      namespace: gateway
      sectionName: https
  hostnames:
    - <service-name>.lnxnet.org
  rules:
    - backendRefs:
        - name: <service-name>
          port: <port>
```

The gateway hostname in the HTTPRoute determines the DNS name external-dns will create (via the same LB IP).

LAN clients resolve through Blocky, which caches upstream answers for hours. Add the new name to `blocky_custom_dns` (roles/blocky/defaults/main.yml) and run `blocky.yml` so it answers `gateway_ip` directly.

## Notes

- Reserved address: LB IP 10.140.60.100 is pinned in the Cilium LB IPAM pool and cannot be used for other workloads.
- external-dns watches HTTPRoute hostnames on the `lan-gateway` and creates DNS records pointing to the gateway address.
- The wildcard HTTPRoute (`*.lnxnet.org`) is annotated to prevent external-dns from creating a catch-all record for it.
