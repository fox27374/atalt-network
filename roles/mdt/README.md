# mdt

gNMI telemetry collector from [fox27374/mdt](https://github.com/fox27374/mdt) on k3s, namespace `mdt`: gnmic (2 pods), consul, nats and gnmic-output (Prometheus endpoint `gnmic-output:9273` inside the cluster). The collector and monitor parts of that project are left out.

Run: `~/venv-ansible/bin/ansible-playbook mdt.yml`

- **Version**: the commit in `files/kustomization.yaml`. To update, change both refs and run the playbook.
- **Devices**: `vault_mdt_targets` in `group_vars/all/vault.yml`. Logins: the other `vault_mdt_*` variables there.
- **State**: none. Consul rebuilds its data from the targets.

Check: `kubectl -n mdt get pods` and `kubectl -n mdt logs deploy/gnmic`.
