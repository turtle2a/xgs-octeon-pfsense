# Uninstall

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

`uninstall.sh` removes what `install.sh` put on the firewall.

> **Status:** new script, checked off the appliance only. Not yet run on an
> XGS appliance. Take a pfSense configuration backup first.

## Before you start

- The `octepN` ports disappear once the driver is removed. Any pfSense
  interface assigned to an `octepN` port will be missing at the next boot.
- Use the serial console or the USB Ethernet adapter, not an `octepN` port.
- Take a configuration backup (Diagnostics > Backup & Restore).
- If you made a LAN bridge on the LAN bridge page, remove it there first
  (**Remove the bridge**). It is part of the pfSense configuration, which
  this script does not change.

## Run

As root on the firewall, from the project folder:

    /bin/sh ./uninstall.sh

| Option | Effect |
|---|---|
| (none) | asks for confirmation, then removes the driver, boot settings and GUI pages |
| `--yes` | does not ask for confirmation |
| `--remove-all` | also deletes the test logs and captures |
| `--help` | prints the options |

Then reboot:

    /sbin/shutdown -r now

## What is removed

| Item | Action |
|---|---|
| `/boot/modules/xgs_octep.ko` | unloaded if possible, then deleted |
| `/boot/loader.conf.local` | only the `xgs_octep_load` and `hw.xgs_octep.*` lines; a dated copy of the file is kept beside it |
| `/usr/local/etc/rc.d/xgs_octep` | deleted |
| `/usr/local/etc/xgs_octep.path` | deleted |
| `/usr/local/www/xgs_octep_status.php` | deleted |
| `/usr/local/www/xgs_repo_update.php` | deleted |
| `/usr/local/www/xgs_lan_bridge.php` | deleted (a bridge made with it stays in the pfSense configuration: remove it on the page first) |
| running page captures | stopped |
| `/var/tmp/xgs-tests`, `/home/pcaps` | deleted only with `--remove-all` |

If the module is in use it stays loaded until the reboot; the script says so.

## What is not removed

- The pfSense configuration, including interface assignments.
- Other lines in `/boot/loader.conf.local` (serial console and tuning lines).
- Packages you installed (`git`, `iperf3`, Shellcmd).
- A Shellcmd entry for `startup_scripts/startup.sh`: delete it in the GUI.
- The project folder.

## Install again

    /bin/sh ./install.sh
