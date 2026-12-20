# Release Changelog

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Newest entries first. Release-level changes only; development detail lives elsewhere. Under each release the changes are grouped by the date they were made (day/month/year).

## After 1.03-alpha (not yet a release)

### 20/12/26

- The driver now sends each connection's TCP window scales to the NPU with the hand-over (`hw.xgs_octep.ft_tcp_win`, on by default). Single-stream tests on two clients: on one the hand-over had no retransmits in its first second (2 in the run, against 3 to 12 without); on the other the average speed rose (927 against 886 Mbit/s) with one hand-back fewer, but the hand-over itself had more retransmits. A stream the NPU hands back is taken up again by the driver.
- Two experimental settings, both off: `ft_auto_handshake` (hand over at the handshake) and `ft_tcp_win=2` (window numbers as well). Neither measured better; see the README table.
- `dev.xgs_octep.0.alloc` also shows `handshake=` and `tcp_sent=`.

### 19/12/26

- Added [Tunables_Used_For_Testing_And_High_Performance.md](Commissioning%20and%20Performance%20Results/Tunables_Used_For_Testing_And_High_Performance.md) to the results folder, with a copy in the new top folder `High Performance Tunables Used/`: the pfSense System Tunables and boot loader lines that were changed from standard on the test appliance, recommended for high performance and in use for the tests. They are set by hand; `install.sh` does not set them.

### 18/12/26

- Automatic flow offload (`hw.xgs_octep.ft_auto=1`, set by the install): the driver hands live TCP connections to the NPU by itself, up to 32 at once. A connection through NAT is only handed over when pf's own state joins its two directions (`hw.xgs_octep.ft_auto_pf_pair`, default 1); before, several connections to one server and port could be joined to the wrong reply. Tested on an XGS 2300 with 4, 8, 16 and 32 parallel iperf3 TCP streams through NAT: every stream handed over, 94 to 97% of the packets forwarded by the NPU over 35 s including the hand-over, 99% once handed over. A slot is freed when its connection closes (`hw.xgs_octep.ft_close_release`, default 1); tested, four slots freed after the streams ended. Known limits: 32 connections at once; connections without NAT are left on the host path (`hw.xgs_octep.ft_auto_nonat`, default 0, not yet tested).

### 15/12/26

- Flow offload now holds at full rate. The driver attaches the data direction of a flow first and the other direction 100 ms later (`hw.xgs_octep.ft_stage_ms`), and puts a connection the NPU hands back at cut-in back in place (`hw.xgs_octep.ft_revive`). Tested on an XGS 2300, one TCP flow added by hand: nineteen runs with 99.7% or more of the packets forwarded by the NPU, iperf3 927 Mbit/s over 120 s with 2 retransmits (933 to 944 once on the NPU), also on a fresh clone and install and from a client on the LAN bridge. The hand-over itself costs between 1 and about 2,800 retransmits in its one or two seconds; the count varies and is not explained. Known limit: pf does not follow an offloaded connection and rejects its packets when it returns to the host or closes; `hw.xgs_octep.ft_pf_sloppy=1` (driver default 0, set by the install) makes the driver mark pf's states of that one connection sloppy, with no firewall rule changed; tested, also set from `/boot/loader.conf.local`, no state-mismatch through a close. It only acts on the kernel version the module was built for. The README also gives the same by hand with firewall rules.
- LAN bridge: every ticked port now carries clients. The driver opens each bridge member port to the bridge's clients (`hw.xgs_octep.bridge_fwd`, default 1); before, only the first ticked port worked. It only acts on the kernel version the module was built for. Tested on an XGS 2300: clients on Ports 3, 4, 5, 6 and 8 reach the bridge and the internet, and a flow was handed to the NPU from each (99.99%); a port outside the bridge is unchanged; one flow on the NPU and a second on the host path ran together. Port 1 was not rerun after the change. The bridge and status pages show the fascia port names, and the status page shows an estimated rate for each port.
- `install.sh` adds the four flow offload settings, `hw.xgs_octep.ft_auto="1"` among them, to `/boot/loader.conf.local` when they are missing (`--no-flow` leaves them out; an existing line, `hw.xgs_octep.ft="0"` for example, is kept). Tested on an XGS 2300: fresh clone, install, restart, flow offload on from the boot. `tests/scripts/pf-flow-trace.sh` (one-flow test) is in the repository and warns when flow offload is off.
- Status page: the offload gate reads ON whenever the fast path is on, shows whether the NPU's TCP sequence check is on, no longer counts the end of a flow as a stall, and its estimated Mbit/s no longer reads two to four times too high (new column for the highest value). Each port row shows its fascia name, its use and an estimated rate. Used through the tests on an XGS 2300: no stall counted at the end of a flow, one counted when a flow was taken off the NPU by hand in mid-transfer.
- The `octepN` ports attach to netmap. Traffic through netmap is not yet verified.
- Updates page: new **Force update** button (`repo-update.sh --force`). When an update is blocked because files in the project folder were changed or added by hand, it sets them aside (git stash, nothing is deleted), then pulls and installs. Used on an XGS 2300 to clear a blocked update.

### 06/12/26

- `uninstall.sh` also takes the `octepN` ports out of the pfSense configuration (the LAN bridge, optional interfaces, WAN or LAN on an `octepN` port, with their DHCP servers, rules, gateways and NAT rules), after saving a copy in `/root`, so the firewall does not stop at the next boot. `--keep-config` leaves the configuration alone. Tested on an XGS 2300: a dry run on a real configuration listed the bridge, its members, WAN and their rules correctly; the uninstall, the boot after it, a reinstall, a reboot and a restore of the configuration from a pfSense backup then gave a working firewall again (LAN client to the internet, iperf3 686 Mbit/s with 0 retransmits). The clean-up has not yet been run for real on a configuration that still held the ports.
- Boot guard (`boot_guard/`, installed as `/etc/rc.custom_boot_early`): an assigned NPU port that is missing no longer stops the boot at the interface assignment prompt. Tested on an XGS 2300: installed, removed by the uninstall, installed again, and normal boots with every port present are unchanged; a boot with a port missing is not yet tested.
- LAN bridge page: keeps the last applied settings and offers them again when the bridge has been dropped from the configuration (the console menu's Assign Interfaces does that). Not yet tested on an appliance.
- `repo-update.sh` says plainly when files changed by hand block an update, and how to set them aside.

## 1.03-alpha

### 05/12/26

- Added the LAN bridge page (`lan_bridge/xgs_lan_bridge.php`, URL `/xgs_lan_bridge.php`): tick the NPU ports that share one LAN; it makes the bridge, its interface with an address (default `10.4.4.10/28`), the DHCP server and a firewall rule in the pfSense configuration, so they come back at every start-up. `install.sh` installs it.
- Tested on an XGS 2300 with pfSense CE 2.9.2: a client behind the first ticked port gets an address and reaches the internet, also after a reboot.
- Limit: only the first ticked port carries clients for now; the other member ports drop traffic addressed to the bridge until the driver can open them.
- Added `driver/offload-quick.sh`: a read-only check that prints host CPU, packets per second through the NPU and through the host, and a verdict. Flow offload is still not working; the check reports the host path.

### 04/12/26

- Added `uninstall.sh` and `uninstall_readme.md` in the top folder: removes the module, its loader lines, the boot hook and the GUI pages; `--remove-all` also deletes test logs and captures. Not yet run on an appliance.
- Added a GUI Updates page (`xgs_repo_update.php`) showing the installed release and how far behind origin it is.
- Added `repo-update.sh`, a git fetch/merge (fast-forward only) pull-and-install script the page runs on demand.
- Any fresh `git clone` of this repo already has both, with nothing extra to set up; the archive/`fetch` install method does not support the Updates page.
