# blocky

Blocky DNS ad-blocker as a podman Quadlet container (`blocky.service`), host network, for the LAN on `rpi` hosts. Replaced Technitium DNS.

Run: `ansible-playbook blocky.yml --tags blocky`

## Firewall

Port 53 tcp/udp is already in `host_vars` `firewall_host_rules`. Add `4000/tcp` there only if you change `blocky_http_bind` to a LAN address.

## History: Cutover from Technitium

Blocky has replaced Technitium DNS (`dns-server.service`) on all hosts. Technitium firewall rules (ports 5380, 53443) have been removed.
