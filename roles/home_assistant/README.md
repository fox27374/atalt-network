# home_assistant

Home Assistant OS as a KVM virtual machine on ataltpr06 (10.140.60.251, port 8123).

Run: `~/venv-ansible/bin/ansible-playbook home_assistant.yml`

The role creates the volume `ubuntu-vg/libvirt`, defines the VM and starts it. It never creates or changes the disk image: copy it to `/var/lib/libvirt/images/home-assistant.qcow2` first. On a rebuild, run the playbook once (it stops at the missing disk after mounting the volume), copy the image, then run it again. Without a saved image, use a new one from home-assistant.io and restore a Home Assistant backup in it.

- **The disk is not backed up by this repo.** Use the backup function of Home Assistant and keep the backups on another machine.
- **Network**: macvtap on the LAN interface. ataltpr06 and its pods cannot reach the VM and the VM cannot reach them; every other machine can. If they ever have to talk to each other, the host needs a bridge instead.
- **Address**: static, set inside Home Assistant OS.
- **Reboots**: a nightly reboot of ataltpr06 for security updates also restarts Home Assistant.
- Changed VM settings take effect after `sudo virsh shutdown home-assistant` and another playbook run.

Console: `sudo virsh console home-assistant` (leave with `Ctrl+]`).
