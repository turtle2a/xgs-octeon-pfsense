# Release Changelog

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Newest entries first. Release-level changes only; development detail lives elsewhere.

## After 1.03-alpha (not yet a release)

- `uninstall.sh` also takes the `octepN` ports out of the pfSense configuration (the LAN bridge, optional interfaces, WAN or LAN on an `octepN` port, with their DHCP servers, rules, gateways and NAT rules), after saving a copy in `/root`, so the firewall does not stop at the next boot. `--keep-config` leaves the configuration alone. Tested on an XGS 2300: a dry run on a real configuration listed the bridge, its members, WAN and their rules correctly; the uninstall, the boot after it, a reinstall, a reboot and a restore of the configuration from a pfSense backup then gave a working firewall again (LAN client to the internet, iperf3 686 Mbit/s with 0 retransmits). The clean-up has not yet been run for real on a configuration that still held the ports.
- Boot guard (`boot_guard/`, installed as `/etc/rc.custom_boot_early`): an assigned NPU port that is missing no longer stops the boot at the interface assignment prompt. Tested on an XGS 2300: installed, removed by the uninstall, installed again, and normal boots with every port present are unchanged; a boot with a port missing is not yet tested.
- LAN bridge page: keeps the last applied settings and offers them again when the bridge has been dropped from the configuration (the console menu's Assign Interfaces does that). Not yet tested on an appliance.
- `repo-update.sh` says plainly when files changed by hand block an update, and how to set them aside.
- Updates page: new **Force update** button (`repo-update.sh --force`). When an update is blocked because files in the project folder were changed or added by hand, it sets them aside (git stash, nothing is deleted), then pulls and installs. Not yet tested on an appliance.

## 1.03-alpha

- Added the LAN bridge page (`lan_bridge/xgs_lan_bridge.php`, URL `/xgs_lan_bridge.php`): tick the NPU ports that share one LAN; it makes the bridge, its interface with an address (default `10.4.4.10/28`), the DHCP server and a firewall rule in the pfSense configuration, so they come back at every start-up. `install.sh` installs it.
- Tested on an XGS 2300 with pfSense CE 2.9.2: a client behind the first ticked port gets an address and reaches the internet, also after a reboot.
- Limit: only the first ticked port carries clients for now; the other member ports drop traffic addressed to the bridge until the driver can open them.
- Added `driver/offload-quick.sh`: a read-only check that prints host CPU, packets per second through the NPU and through the host, and a verdict. Flow offload is still not working; the check reports the host path.
- Added `uninstall.sh` and `uninstall_readme.md` in the top folder: removes the module, its loader lines, the boot hook and the GUI pages; `--remove-all` also deletes test logs and captures. Not yet run on an appliance.
- Added a GUI Updates page (`xgs_repo_update.php`) showing the installed release and how far behind origin it is.
- Added `repo-update.sh`, a git fetch/merge (fast-forward only) pull-and-install script the page runs on demand.
- Any fresh `git clone` of this repo already has both, with nothing extra to set up; the archive/`fetch` install method does not support the Updates page.
