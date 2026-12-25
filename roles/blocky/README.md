# blocky

Blocky DNS ad-blocker as a podman Quadlet container (`blocky.service`), host network, for the LAN on `rpi` hosts. Replaces Technitium (`dns-server.service`).

Run: `ansible-playbook blocky.yml --tags blocky`

## Firewall

Port 53 tcp/udp is already in `host_vars` `firewall_host_rules`. Add `4000/tcp` there only if you change `blocky_http_bind` to a LAN address.

## Cutover from Technitium

1. Trial on one host while Technitium keeps 53: set `blocky_dns_port: 5353` for `10.140.60.252` and run the playbook.
2. Test from a LAN client:
   - `dig @10.140.60.252 -p 5353 doubleclick.net` returns `0.0.0.0`
   - `dig @10.140.60.252 -p 5353 example.com` returns an address
3. Stop Technitium: `systemctl stop dns-server.service` (and disable it).
4. Reset `blocky_dns_port` to 53 and rerun the playbook.
5. Repeat for `10.140.60.253`.
