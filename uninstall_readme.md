# Uninstall

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

`uninstall.sh` removes what `install.sh` put on the firewall.

> **Status:** tested on an XGS 2300: uninstall, boot, reinstall, reboot and a
> restore of the configuration from a pfSense backup gave a working firewall
> again. The configuration clean-up was run there as a dry run on a real
> configuration; it has not yet removed ports for real. Take a pfSense
> configuration backup first (Diagnostics > Backup & Restore).

## Before you start

- The `octepN` ports disappear once the driver is removed, so the script also
  takes them out of the pfSense configuration: see below.
- Use the serial console or the USB Ethernet adapter, not an `octepN` port.
- Take a configuration backup (Diagnostics > Backup & Restore).
- If WAN is on an `octepN` port it is taken out too, and the firewall has no
  internet connection afterwards until you assign a WAN again.

## Run

As root on the firewall, from the project folder:

    /bin/sh ./uninstall.sh

| Option | Effect |
|---|---|
| (none) | asks for confirmation, then removes the driver, boot settings and GUI pages, and takes the `octepN` ports out of the pfSense configuration |
| `--yes` | does not ask for confirmation |
| `--remove-all` | also deletes the test logs and captures |
| `--keep-config` | leaves the pfSense configuration alone |
| `--help` | prints the options |

Then reboot:

    /sbin/shutdown -r now

## What is removed

| Item | Action |
|---|---|
| `/boot/modules/xgs_octep.ko` | unloaded if possible, then deleted |
| `/boot/loader.conf.local` | only the `xgs_octep_load` and `hw.xgs_octep.*` lines; a dated copy of the file is kept beside it |
| `/usr/local/etc/rc.d/xgs_octep` | deleted |
| `/etc/rc.custom_boot_early` | deleted, if it is this project's boot guard |
| `/usr/local/etc/xgs_octep.path` | deleted |
| `/usr/local/www/xgs_octep_status.php` | deleted |
| `/usr/local/www/xgs_repo_update.php` | deleted |
| `/usr/local/www/xgs_lan_bridge.php`, `/usr/local/etc/xgs_lan_bridge.json` | deleted (the page and its kept settings) |
| running page captures | stopped |
| `/var/tmp/xgs-tests`, `/home/pcaps` | deleted only with `--remove-all` |

If the module is in use it stays loaded until the reboot; the script says so.

## The pfSense configuration

Once the driver is gone the `octepN` ports no longer exist, and pfSense stops at start-up to ask for interface assignment if any is still in its configuration. So the script also takes them out (`uninstall_config.php`), after copying the configuration to `/root/config.xml.xgs-uninstall-<date>`:

| Taken out of the configuration | |
| --- | --- |
| The LAN bridge made on the LAN bridge page | its interface `XGSLAN`, the member interfaces `XGSLANP<n>`, its DHCP server, its firewall rule, its bridge filter settings and its start-up command |
| Optional interfaces (OPTn) on `octepN` ports | with their DHCP servers and firewall rules |
| `octepN` ports in bridges you made yourself | the port is taken out; a bridge left with no member is removed with its interface |
| VLANs on `octepN` ports | with the interfaces on them |
| WAN or LAN on an `octepN` port | with its gateway, firewall rules and NAT rules (see below) |

WAN or LAN on an `octepN` port is taken out in the same way, with its gateway, its firewall rules and its NAT rules, as long as one interface on another port (the management port, for example) is left for pfSense to start with. The firewall then has no WAN until you assign one (Interfaces > Assignments). If no interface on another port would be left, WAN and LAN stay, the script says so, and pfSense will ask for the assignment on the console at the next start-up.

To see what would be taken out, without changing anything:

    /usr/local/bin/php -f uninstall_config.php octep --dry-run

To put the configuration back: Diagnostics > Backup & Restore > Config History, or restore the copy in `/root`.

## What is not removed

- Everything in the pfSense configuration that is not on an `octepN` port.
- Other lines in `/boot/loader.conf.local` (serial console and tuning lines).
- Packages you installed (`git`, `iperf3`, Shellcmd).
- A Shellcmd entry for `startup_scripts/startup.sh`: delete it in the GUI.
- The project folder.

## Install again

    /bin/sh ./install.sh

Reboot, then restore your configuration backup (Diagnostics > Backup & Restore > Restore Backup; pfSense reboots once more), or set WAN up again under Interfaces > Assignments and the LANs on the LAN bridge page.
