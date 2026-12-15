# Release Changelog

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Newest entries first. Release-level changes only; development detail lives elsewhere.

## After 1.03-alpha (not yet a release)

- Flow offload now holds at full rate. The driver attaches the data direction of a flow first and the other direction 100 ms later (`hw.xgs_octep.ft_stage_ms`), and puts a connection the NPU hands back at cut-in back in place (`hw.xgs_octep.ft_revive`). Tested on an XGS 2300, one TCP flow added by hand: fourteen runs with 99.7% or more of the packets forwarded by the NPU, iperf3 927 Mbit/s over 120 s with 2 retransmits (933 to 944 once on the NPU), also on a fresh clone and install and from a client on the LAN bridge. The hand-over itself costs between 1 and about 2,800 retransmits in its one or two seconds; the count varies and is not explained. Known limit: pf does not follow an offloaded connection and rejects its packets when it returns to the host or closes; `hw.xgs_octep.ft_pf_sloppy=1` (driver default 0, set by the install) makes the driver mark pf's states of that one connection sloppy, with no firewall rule changed; tested, also set from `/boot/loader.conf.local`, no state-mismatch through a close. It only acts on the kernel version the module was built for. The README also gives the same by hand with firewall rules.
- `install.sh` adds the three flow offload settings to `/boot/loader.conf.local` when they are missing (`--no-flow` leaves them out; an existing line, `hw.xgs_octep.ft="0"` for example, is kept). Flows are still handed to the NPU by hand. Tested on an XGS 2300: fresh clone, install, restart, flow offload on from the boot. `tests/scripts/pf-flow-trace.sh` (one-flow test) is in the repository and warns when flow offload is off.
- Status page: the offload gate reads ON whenever the fast path is on, shows whether the NPU's TCP sequence check is on, no longer counts the end of a flow as a stall, and its estimated Mbit/s no longer reads two to four times too high (new column for the highest value). The stall change is not yet tested on an appliance.
- The `octepN` ports attach to netmap. Traffic through netmap is not yet verified.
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
