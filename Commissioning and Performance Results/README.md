# Commissioning and performance results

SPDX-License-Identifier: GPL-2.0

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Results of commissioning NPU flow offload in the `xgs_octep` driver on a Sophos XGS 2300 running pfSense CE 2.9.2 (kernel `kern.osreldate` 1600018), 15 December 2026. Host names and addresses are replaced with documentation values.

Test set-up: LAN client on `octep6`, iperf3 server on the WAN side behind `octep1`, through the firewall and outbound NAT. Neither port is in the LAN bridge. One TCP stream; the flow is handed to the NPU by hand 3 s into the transfer (`dev.xgs_octep.0.ft_add`).

## Acceleration and performance at a glance

| | Result |
| --- | --- |
| NPU flow offload (fast path), one TCP flow added by hand | **Pass.** 99.7% or more of the packets after the hand-over were forwarded by the NPU, in nineteen runs out of nineteen; a twentieth run with a second flow on the host path on purpose also held |
| Throughput through the firewall and NAT with the flow offloaded | **Pass:** 927 Mbit/s over 120 s (2 retransmits), 903 Mbit/s over 50 s (1 retransmit); both figures include the first 3 s on the host path |
| Long run | **Pass:** 120 s, every second 933 to 944 Mbit/s to the end, past the 45 s re-arm and the 60 s flow timeout |
| Hand-over at full rate | **Pass:** no connection handed back by the NPU at cut-in in any run |
| Hand-over at 20 Mbit/s | **Pass** |
| Fresh clone of the repository, `install.sh`, restart | **Pass:** flow offload on from the boot with nothing set by hand, 99.99% ([result](results/clone_bridge_1215_1630.txt)) |
| Flow from a client on the LAN bridge (first bridge port, address from the bridge's DHCP server) | **Pass:** 99.99%, both of pf's states marked, state-mismatch 0 after the close ([result](results/clone_bridge_1215_1630.txt)) |
| LAN bridge, clients on the other member ports | **Fault before the bridge build:** a client on Port 4 got its address but no traffic passed (the NPU port takes in only frames for its own address). **Pass with the bridge build:** clients on Ports 3, 4, 5, 6 and 8 reach the bridge and the server, and a flow was handed over from each at 99.99% ([result](results/bridge_ports_1215_1720.txt)) |
| Two flows at once, one on the NPU and one on the host path | **Pass:** 902 to 944 Mbit/s on the NPU and 577 to 755 Mbit/s to the appliance itself, together, for 60 s ([result](results/bridge_ports_1215_1720.txt)) |
| Retransmits at the hand-over | 1 to 2,766, all in the one or two seconds of the hand-over and none after it; the count varied from run to run with the same settings and is not explained. The transfer did not stall in any run |
| Throughput on the host path (flow not offloaded), same day | 729 Mbit/s over 70 s, 196 retransmits |
| MSI-X | **Pass:** 24 messages, 4 ring vectors hooked and counting |
| Offloaded connection returning to the host, or closing | **Fault with pf's normal state tracking:** pf does not follow an offloaded connection, so it rejects its packets (state-mismatch); the transfer itself completes. **Pass with `hw.xgs_octep.ft_pf_sloppy=1`** and pf's rules left strict: the driver marked the connection's two states sloppy, the connection closed while on the NPU, state-mismatch 0 before and after, in two runs ([result](results/pfsloppy_1215_1233.txt)); the setting also applies from `/boot/loader.conf.local` ([result](results/pfsloppy_boot_1215_1258.txt)). **Pass with sloppy state set by hand** on the LAN rule and on a floating pass-out rule ([result](results/sloppy_1215_1210.txt)) |
| Automatic offload of new connections, several at once (18 December) | **Pass:** 4, 8, 16 and 32 parallel TCP streams through NAT, every stream handed to the NPU by the driver itself; 99% of the packets forwarded by the NPU once handed over, 94 to 97% over 35 s when the streams start inside the window ([result](results/auto_multiflow_1218_2350.txt)). One run each at 8, 16 and 32 |
| Slot freed when its connection closes (18 December) | **Pass:** 4 of 4 and 16 of 16 slots freed after the streams ended |
| Not tested | Download direction, UDP, bridge Port 1 after the bridge build, automatic offload of connections without NAT, iperf3 rate and retransmits per stream in the automatic runs |

## Automatic offload, several connections, 18 December 2026

Test set-up: client on a LAN bridge port (`octep3`), iperf3 server on the WAN side behind `octep1`, through the firewall and outbound NAT, `iperf3 -P <streams>`. Nothing is added by hand: `hw.xgs_octep.ft_auto=1`. The check is `tests/scripts/pf-ft-multiflow-check.sh 35 7`, which reads the NPU's counters every 5 s for 35 s. All runs are in [one result file](results/auto_multiflow_1218_2350.txt).

| Build | What was added | Streams | Result |
| --- | --- | ---: | --- |
| before | Reply flow joined to an original by server address and port | 4 | Fail, 52%: three streams were joined to the same reply flow and translated port, and live slots were rotated out every 15 s |
| pairing | A pair through NAT is accepted only when pf's state joins its two directions (`hw.xgs_octep.ft_auto_pf_pair`); one flow per slot | 4 | Pass twice: 97% with the hand-over inside the window (first 5 s 53%, then 99%), 99% with the streams already handed over (219 of 4,749,348 packets to the host) |
| close | A slot is freed when its connection closes (`hw.xgs_octep.ft_close_release`) | 4 | Pass: 4 of 4 slots freed. **Fault seen once:** one stream was handed back by the NPU at the hand-over, stayed on the host path, and live slots were rotated out for it; 78%, iperf3 819 Mbit/s in total, 27 retransmits |
| replace | The slot of a connection that returns to the host path under new flow ids is replaced first | 4 | Pass, 99% (263 of 4,884,376 packets to the host). No hand-back happened in this or the later runs, so the change has not yet been seen to act |
| 8 slots | Eight connections at once | 8 | Pass, 97% (first 5 s 72%, then 99%) |
| 32 slots | 32 connections at once | 16 | Pass, 99% (streams already handed over); 16 of 16 slots freed after the end |
| 32 slots | | 32 | Pass, 94% (first 5 s 31%, then 99%); all 32 handed over in the first 10 s |

Notes:

- The share counts every packet the NPU received in the window. A connection to the appliance itself (an iperf3 server on the firewall's own bridge address, for example) can never be forwarded by the NPU and counts as host traffic; a second stream of that kind held the share at 67 to 68% in earlier runs of the same day, whatever the driver did.
- The first 5 s of a run that starts inside the window are the streams on the host path before the hand-over.
- The appliance ran with no IDS and with some pfSense tunables changed from their defaults by its owner, not by the install; they are recommended for best performance and listed in the main [README](../README.md) under "Recommended pfSense tunables"; `install.sh` now sets them.

## Summary by build

| Build | What was added | Test | Result |
| --- | --- | --- | --- |
| before | One flow programmed in a single step | iperf3 at full rate, hand-over at +3 s | Fail in about nine runs out of ten: the NPU forwarded 1,000 to 3,000 packets and handed the connection back ([result](results/before_1215_1036.txt)). Pass at 20 Mbit/s |
| revive | The driver puts a handed-back connection back in place (`hw.xgs_octep.ft_revive`) | Same | Fail: the NPU carried the flow for 5 s, then the traffic returned to the host, pf rejected it and the connection died. 170 Mbit/s over 50 s, 839 retransmits |
| staged | The direction that carries the data is attached first, the other 100 ms later (`hw.xgs_octep.ft_stage_ms`) | Same, eight runs in one boot, one of 120 s and one at 20 Mbit/s | Pass, all eight ([full rate](results/staged_full_1215_1120.txt), [120 s](results/staged_120s_1215_1128.txt)) |
| bridge | `hw.xgs_octep.bridge_fwd`: the driver opens the NPU port of each bridge member to all addresses and puts it in layer-2 mode | Clients on five bridge ports, one after the other; a port outside the bridge; two flows at once | Pass, all ([result](results/bridge_ports_1215_1720.txt)) |
| pf | `hw.xgs_octep.ft_pf_sloppy`: the driver marks pf's two states of the offloaded connection sloppy at the hand-over | pf's rules strict, four runs, two of them after a restart with the setting in `/boot/loader.conf.local`, connection left to close by itself | Pass, all four: 2 states marked each time. state-mismatch 0 after the close in runs 9 and 10 ([result](results/pfsloppy_1215_1233.txt)); 0 before run 11, not read after runs 11 and 12 ([result](results/pfsloppy_boot_1215_1258.txt)) |

## Details

### Runs on the staged and pf builds

| Run | Rate | Packets forwarded by the NPU after the hand-over | Share | iperf3 |
| --- | --- | ---: | ---: | --- |
| 1, first hand-over after start-up | full | 2,758,302 | 99.9% | 50 s, 903 Mbit/s, 1 retransmit |
| 2 | 20 Mbit/s | 59,647 | about 99.9% | not recorded |
| 3 | full | 2,754,449 | 99.99% | not recorded |
| 4 | full, 120 s | 2,785,673 | 99.9% | 120 s, 927 Mbit/s, 2 retransmits |
| 5 | full | 2,747,724 | 99.96% | not recorded |
| 6 | full | 2,764,253 | 99.96% | 40 s, 842 Mbit/s, 11 retransmits |
| 7 | full | 2,761,154 | 99.99% | not recorded |
| 8 | full | 2,775,259 | 99.7% | 50 s, 872 Mbit/s, 1 retransmit; flow taken off the NPU by hand about half-way |
| 9, pf build, first hand-over after start-up | full | 2,764,738 | 99.7% | 50 s, 877 Mbit/s, 905 retransmits, all in the second of the hand-over |
| 10, pf build | full | 2,771,200 | 99.99% | 50 s, 883 Mbit/s, 35 retransmits (33 in the second of the hand-over, 2 before it) |
| 11, pf build, after a restart with `ft_pf_sloppy` set in the loader file | full | 2,779,769 | 99.99% | 50 s, 903 Mbit/s, 1,842 retransmits, all in the second of the hand-over |
| 12, pf build, same boot | full | 2,807,230 | 99.99% | 50 s, 908 Mbit/s, 36 retransmits |
| 13, fresh clone and install, settings written by `install.sh` | full | 2,786,034 | 99.99% | 50 s, 873 Mbit/s, 2,766 retransmits over the two seconds of the hand-over |
| 14, same install, client on the LAN bridge (`octep0`) | full | 2,764,807 | 99.99% | 50 s, 853 Mbit/s, 1,877 retransmits, all in the second of the hand-over |
| 15, bridge build, client on bridge Port 4 (`octep3`) | full | 2,778,673 | 99.99% | 50 s, 804 Mbit/s, 52 retransmits |
| 16, bridge Port 3 (`octep2`) | full | 2,774,743 | 99.99% | 50 s, 747 Mbit/s, 1,019 retransmits; host path at about 370 Mbit/s for the 16 s before the hand-over |
| 17, bridge Port 6 (`octep5`) | full | 2,770,225 | 99.99% | not recorded |
| 18, bridge Port 5 (`octep4`) | full | 2,742,892 | 99.99% | 50 s, 869 Mbit/s, 1 retransmit |
| 19, bridge Port 8 (`octep7`) | full | 2,765,324 | 99.99% | 50 s, 908 Mbit/s, 1 retransmit |
| 20, Port 7 (`octep6`, outside the bridge), with a second transfer from bridge Port 6 to the appliance at the same time | full | 2,783,506 | not comparable: the host carried the second transfer | 60 s, 863 Mbit/s, 15 retransmits; second transfer 694 Mbit/s |

One more run between runs 10 and 11 passed by the script's tally; its output was not kept and it is not counted. Before run 13, three attempts on the fresh install were refused ("Operation not permitted") because the flow offload setting was not yet in the loader file; `install.sh` now writes it.

In run 13 the LAN rule on `octep6` was set to sloppy state in the firewall configuration, so the driver marked only the WAN-side state (1 marked); in run 14 the bridge's rule was strict and it marked both. state-mismatch was 0 after the close in both.

Runs 15 to 20 are on the bridge build, one boot, the client moved from port to port. One more run between runs 16 and 17 passed by the script's tally; its output was not kept and it is not counted. state-mismatch was 0 after each of runs 15 to 20.

The counts are over the 17 s of each trace that follow the hand-over. At full rate the NPU forwarded about 162,000 packets a second and the host saw about 4.

### Settings

`/boot/loader.conf.local`: `hw.xgs_octep.offload="1"`, `hw.xgs_octep.ft="1"`, `hw.xgs_octep.ft_delay_ms="100"`. Driver defaults: `ft_stage_ms` 100, `ft_revive` 1. Module `xgs_octep.ko` for runs 1 to 8: 100,976 bytes, sha256 `d8be10eeaf5efa6fe9f4d4af19d2349d446fd240ce2e4b7486fbed9bbc08df15`. Run 9: the same with `hw.xgs_octep.ft_pf_sloppy` added, 103,288 bytes, sha256 `4293e54f1d15dedb139e3244b7f9f56fee2c1afd8784cd317afece3e0ad7cb25`, with `ft_pf_sloppy=1` set at run time (runs 9 and 10) and as `hw.xgs_octep.ft_pf_sloppy="1"` in `/boot/loader.conf.local` (runs 11 and 12). Runs 15 to 20: the same with `hw.xgs_octep.bridge_fwd` added (default 1), 105,720 bytes, sha256 `8d399c95df1c2f7f0df69a7ad3acdba9338950e3aad88a7a92b8f60044545601`.

### Method

```
client:    iperf3 -B 192.0.2.4 -c 198.51.100.1 -t 60
appliance: sysctl dev.xgs_octep.0.ft_del=1
           sh tests/scripts/pf-flow-trace.sh 192.0.2.4 198.51.100.1 5201 20 3
```

The script samples the NPU's counters every second for 20 s, hands the flow over at +3 s and prints PASS when the NPU's forwarded count keeps rising to the end.

## Notes from commissioning

- What decided the old failure was the rate at the moment of hand-over: the same build passed at 20 Mbit/s and failed at full rate minutes apart. The TCP sequence check setting, the hold before the hand-over (`ft_delay_ms` 0, 100, 3500), the flow timeout, checksum settings and system tunables made no difference.
- pf and offloaded connections: with pf's normal state tracking, each close added 200 to 1,000 to pf's state-mismatch count and the connection's states stayed in pf's table as established. Sloppy state on the LAN rule alone was not enough (the WAN-side state is made by an outbound rule); with a floating pass-out rule as well the count did not move. In run 8 the flow was taken off the NPU by hand in mid-transfer; a close while the flow is still on the NPU was then run with the driver's own marking (run 9) and passed.
- One attempt found no flow to hand over because the transfer had not started when the hand-over was tried; it is not counted as a run.
- The status page counted the end of a transfer as a stall; it now counts a stall only when an offloaded flow's traffic is back on the host path.
- The status page's estimated Mbit/s read about twice the real rate on the NPU row and up to four times on the host row (every packet taken as a full frame, and the host row counted its packets twice). It now takes each packet as 783 bytes and counts the host packets once: in run 12 it read 1,038 Mbit/s at its highest against iperf3's 944.
- The host path has two speeds, about 370 and about 730 Mbit/s, for the same transfer on the same boot (runs 9, 10, 16, 17, 18 and 20 started in the slow one). It is there with and without the bridge build and is not explained. Once a flow is on the NPU it does not matter.
- One PC with two adapters on the bridge's subnet, cabled to two bridge ports, could not use the second address until the first adapter was switched off. That is the PC's networking, not the appliance; the two-flow test used two subnets instead.
- The status page keeps only the newest 4 `.pcap` files in `/home/pcaps`, including the trace script's captures.

## Results files

`results/` holds extracts of the trace script's output and of iperf3 on the client, with the same details removed.
