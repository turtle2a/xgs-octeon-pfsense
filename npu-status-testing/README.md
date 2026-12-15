# NPU status and testing page

`xgs_octep_status.php` is a pfSense page (URL `/xgs_octep_status.php`, privilege "Status: XGS NPU"). `install.sh` copies it to `/usr/local/www/` and writes the project path to `/usr/local/etc/xgs_octep.path`, so the page finds `driver/offload-test.sh` and `driver/offload-ctl.sh`.

Sections:

- **Coprocessor**: driver, PCI endpoint, NPU, ports, MSI-X messages and ring vectors hooked, AIM (a switch only; the driver has no moderation behind it yet), fast-path health, live offload gate (`fw_cfg`: ON when bit 0 is set, so `0x1` and `0x3`), whether the NPU's TCP sequence check is on (bit 1), offload-at-boot value, last error. Values come from `sysctl dev.xgs_octep.0.status`.
- **Facilities**: the BAR2 offset and size of each facility the NPU reports.
- **Diagnostics**: the user the page runs as and the raw `status` output, to see why values might be empty.
- **Testing**:
  - Pcap name and **Start pcap / Stop pcap** (top of the section): independent of the offload gate and of any test. A capture runs `tcpdump --immediate-mode -U -s 96` (tcp port 5201) on octep6 and octep1 into `/home/pcaps/NAME-octepN.pcap` (blank name = date-time; folder created automatically; only the newest 4 `.pcap` files in that folder are kept, whatever made them). Every capture stops by itself at the **pcap time limit** box (default 120 s, 5 to 600), with or without traffic (`timeout` around tcpdump), and has a 1,000,000 packet cap. For an iperf client, set the limit to at least the iperf seconds + 10 to cover the whole run. With a name entered, a capture also arms automatically on live ON, Start client, Local server and cutin, and stops on Stop iperf and live OFF. If a capture fails to start, the page message says why (log: `/var/tmp/xgs-tests/pcap-octepN.log`). The name and the iperf fields are remembered across reloads.
  1. Offload switches: live ON/OFF (`offload-ctl.sh`) and boot ON/OFF (`hw.xgs_octep.offload` in `/boot/loader.conf.local`, applies next boot).
  2. Tests: `boot`, `sysctl`, `cutin`, `plain` from `offload-test.sh`. All except `plain` refuse to run unless the gate is ON. Cut-in captures are written as `NAME-cutin-octepN.pcap` in the same folder, so they never overwrite the page captures.
  3. iperf3: client (source any cabled port or a custom IP, to a server, 1-300 s), a local one-shot server, and **Stop iperf**. Needs `iperf3` on the box. Box-originated traffic is not forwarded, so it is never offloaded; for a real offload test run iperf from a LAN host.
- **Live packet summary**: offloaded and not-offloaded packet counts, packets/s with per-row max and min, estimated Mbit/s and its maximum, which stays after the flow ends (a rough figure: the driver keeps no byte counters, so each packet is taken as 783 B, the average of a full frame and an ACK), refreshed every second, with a host-path row for each cabled port. A flow line shows the state now (IDLE, HOST, OFFLOADED or STALLED), whether a cut-in was seen, the stall count, the longest stall and the driver's own stall count (counted only while `dp_debug` is on). A stall is an offloaded flow whose traffic is back on the host path for 2 s or more. Quiet on both paths is the flow ending and is not counted, so a flow that dies outright also reads as ended. Values persist across reloads; **Reset counts** clears them.
- **Recent logs**: the newest 6 files from `/var/tmp/xgs-tests/`.

All inputs are validated (names, IP addresses, ranges) and POSTs carry the pfSense CSRF token. Status: under test.

## Handing a flow to the NPU

The page shows where the traffic goes; it does not hand flows over. With flow hand-over allowed at boot (`install.sh` sets `hw.xgs_octep.ft="1"` in `/boot/loader.conf.local`), start a TCP transfer through the firewall and then, as root:

    /sbin/sysctl dev.xgs_octep.0.ft_add=1     # hand the busiest running TCP flow to the NPU
    /sbin/sysctl dev.xgs_octep.0.ft_del=1     # take it back

The flow line on the page changes from HOST to OFFLOADED and the "Offloaded (NPU wire-to-wire)" row starts counting. "Operation not permitted" means `hw.xgs_octep.ft` is 0. `tests/scripts/pf-flow-trace.sh <client address> <server address>` does the hand-over and prints a PASS or FAIL verdict. Settings, pf and opt-out: "NPU flow offload (on at boot)" and "Flow offload and pf" in the main [README](../README.md).
