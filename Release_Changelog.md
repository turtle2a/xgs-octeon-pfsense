# Release Changelog

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Newest entries first. Release-level changes only; development detail lives elsewhere.

## 1.03-alpha

- Added the LAN bridge page (`lan_bridge/xgs_lan_bridge.php`, URL `/xgs_lan_bridge.php`): tick the NPU ports that share one LAN; it makes the bridge, its interface with an address (default `10.4.4.10/28`), the DHCP server and a firewall rule in the pfSense configuration, so they come back at every start-up. `install.sh` installs it.
- Tested on an XGS 2300 with pfSense CE 2.9.2: a client behind the first ticked port gets an address and reaches the internet, also after a reboot.
- Limit: only the first ticked port carries clients for now; the other member ports drop traffic addressed to the bridge until the driver can open them.
- Added `driver/offload-quick.sh`: a read-only check that prints host CPU, packets per second through the NPU and through the host, and a verdict. Flow offload is still not working; the check reports the host path.
- Added `uninstall.sh` and `uninstall_readme.md` in the top folder: removes the module, its loader lines, the boot hook and the GUI pages; `--remove-all` also deletes test logs and captures. Not yet run on an appliance.
- Added a GUI Updates page (`xgs_repo_update.php`) showing the installed release and how far behind origin it is.
- Added `repo-update.sh`, a git fetch/merge (fast-forward only) pull-and-install script the page runs on demand.
- Any fresh `git clone` of this repo already has both, with nothing extra to set up; the archive/`fetch` install method does not support the Updates page.
