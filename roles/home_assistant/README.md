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

## Move the VM from ataltpr05

Do this before ataltpr05 is reinstalled: the reinstall destroys the disk. Never run both copies, they use the same IP address and MAC. Home Assistant is offline during the copy.

1. On ataltpr05, stop the VM and keep it off. Continue only when `domstate` says `shut off`:

        sudo virsh autostart --disable home-assistant
        sudo virsh shutdown home-assistant
        sudo virsh domstate home-assistant

2. On ataltpr05, check and copy the disk (13 GB). The two checksums must be equal:

        IMG=/var/lib/libvirt/images/haos_ova-18.3.qcow2
        sudo qemu-img check $IMG
        sudo cat $IMG | ssh 10.140.60.248 'cat > home-assistant.qcow2'
        sudo sha256sum $IMG
        ssh 10.140.60.248 sha256sum home-assistant.qcow2

3. On ataltpr06, put the disk in place:

        sudo install -o root -g root -m 0600 ~/home-assistant.qcow2 /var/lib/libvirt/images/home-assistant.qcow2

4. On rp01, start it: `~/venv-ansible/bin/ansible-playbook home_assistant.yml`. Then open http://10.140.60.251:8123 and check that devices and history are there.
5. On ataltpr06, delete the copy: `rm ~/home-assistant.qcow2`.

To go back before the reinstall: `sudo virsh shutdown home-assistant` on ataltpr06, then `sudo virsh start home-assistant` on ataltpr05.

ataltpr05 also has an older image, `/var/lib/libvirt/images/home_assistant.qcow2` (11 GB). It is in no backup. Copy it too if you still need it.
