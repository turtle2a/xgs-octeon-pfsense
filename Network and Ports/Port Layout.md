# Port layout

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Port numbers are the numbers printed on the faceplate of the appliance.

## After the installation script

The installer adds the driver only. It assigns no roles and no addresses:
every `octepN` port is an unassigned interface until you set it up in
pfSense.

| Faceplate port | pfSense name | Role |
| --- | --- | --- |
| Port 1 | `octep0` | None until assigned |
| Port 2 | `octep1` | None until assigned |
| Port 3 | `octep2` | None until assigned |
| Port 4 | `octep3` | None until assigned |
| Port 5 | `octep4` | None until assigned |
| Port 6 | `octep5` | None until assigned |
| Port 7 | `octep6` | None until assigned |
| Port 8 | `octep7` | None until assigned |
| F1 (SFP) | `octep8` | Not tested |
| F2 (SFP) | `octep9` | Not tested |
| MGMT | `igb0` | Management, as set in the pfSense console menu |

- `octep10` and `octep11` also appear; they have no faceplate port listed
  here.
- Link state and media shown for `octepN` are fixed at present: the status
  always reads active.
- Flow offload is off by default.

## WAN port and the firewall

This project is for lab testing at present. Do not connect it to the
internet as your only protection.

- The installer adds no NAT, no firewall rules and no routing. These are
  yours to set in pfSense, as on any pfSense install.
- pfSense blocks incoming connections on a port assigned as WAN by default.
  A port assigned as LAN or as an extra interface follows the rules you give
  it: check them before connecting that port to the internet.
- Assign the WAN port and check its rules in the web interface before the
  WAN cable goes in.

## Where the network settings are

| What | Where |
| --- | --- |
| Port assignment (WAN, LAN, extra interfaces) | pfSense web interface, Interfaces > Assignments |
| Addresses and DHCP | pfSense web interface, Interfaces and Services > DHCP Server |
| NAT and firewall rules | pfSense web interface, Firewall |
| Driver start-up settings | `/boot/loader.conf.local` (see the README) |
| Port and driver status | `sysctl dev.xgs_octep.0.status`, `sysctl dev.xgs_octep.0.links` |

## After the optional scripts

There are no scripts that change port roles in this project. The offload
scripts in `driver/` (`offload-ctl.sh`, `offload-check.sh`) only switch and
check flow offload; they do not change the port layout.
