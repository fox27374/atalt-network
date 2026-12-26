# k3s

Single-node k3s on ataltpr06 with Helm, the Gateway API CRDs and Cilium (kube-proxy replacement, Gateway API, L2 announcements). The other charts are in `roles/gateway`.

Run: `~/venv-ansible/bin/ansible-playbook k3s.yml`

All versions are pinned in `defaults/main.yml`, and all downloads except the Cilium chart are checked against a checksum.

## On an existing cluster

The role installs what is missing and otherwise changes nothing:

- **k3s flags differ** from `k3s_server_args`: it stops. It never changes flags. The pod CIDR, service CIDR and cluster DNS cannot be changed on an existing cluster.
- **k3s version differs**: it stops, unless you pass `-e k3s_upgrade=true`.
- **Helm version differs**: it stops. Remove `/usr/local/bin/helm` to get the pinned version.
- **Gateway API CRDs**: applied when their `bundle-version` differs from `gateway_api_version`.
- **Cilium**: upgraded when `cilium_version` or the values differ. Pods lose the network for a short time.

## Upgrade k3s

1. Set `k3s_version`, `k3s_checksum` (from `sha256sum-amd64.txt` of the release) and `k3s_installer_checksum` (`install.sh` of the same tag). Go one minor version at a time.
2. Run `ansible-playbook k3s.yml -e k3s_upgrade=true`.

The role first saves an etcd snapshot in `/var/lib/rancher/k3s/server/db/snapshots`. It stays on ataltpr06 and is not backed up elsewhere.

Before a Cilium upgrade, check which Gateway API version the new release needs, and remove the leftover values `namespace` and `versioni`.

## Known difference

On the running cluster the CRDs `backendtlspolicies` and `listenersets` come from a Gateway API build between v1.4.1 and v1.5.0. A new cluster gets `backendtlspolicies` from v1.4.1 and no `listenersets`. Nothing uses either.
