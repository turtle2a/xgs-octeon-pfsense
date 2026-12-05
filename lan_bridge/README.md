<!-- SPDX-License-Identifier: GPL-2.0 -->
<!-- -->
<!-- 2026 turtle2a <354865938+turtle2a@users.noreply.github.com> -->
# XGS LAN bridge page

`xgs_lan_bridge.php` is a pfSense page (URL `/xgs_lan_bridge.php`, privilege
"Interfaces: XGS LAN bridge"). `install.sh` copies it to `/usr/local/www/`.

pfSense serves DHCP only on an interface that has an address, and each
hardware port would need its own subnet. This page puts the NPU ports you
choose into one bridge. The bridge has the address and the DHCP server, so a
client on any of those ports gets an address from the same LAN.

## Use

1. Open `https://<firewall>/xgs_lan_bridge.php`.
2. Tick the `octep` ports that go to clients. A port already used by
   another pfSense interface (the WAN, for example) is greyed out.
3. Set the bridge address (default `10.4.4.10/28`) and the DHCP range
   (default `10.4.4.1` to `10.4.4.9`), or untick the DHCP server.
4. Press **Apply**. It takes some seconds.

**Remove the bridge**, or Apply with no port ticked, takes out what the page
made and nothing else.

## What Apply writes

All of it goes into the pfSense configuration, so the firewall, NAT and the
DHCP server know the bridge and it is rebuilt at every start-up:

| Item | In pfSense |
| --- | --- |
| Each ticked port | interface `XGSLANP<n>`, enabled, no address |
| The bridge | Interfaces > Bridges, description "XGS LAN bridge" |
| The LAN | interface `XGSLAN` on the bridge, with the address |
| DHCP server | Services > DHCP Server > XGSLAN, with the range |
| Firewall rule | on XGSLAN: its clients to anywhere, "XGS LAN bridge: clients out" |
| Bridge address | the first ticked port's MAC, stored on XGSLAN and set again by a start-up command marked "XGS LAN bridge" |
| System tunables | `net.link.bridge.pfil_member=0`, `net.link.bridge.pfil_bridge=1` (filter on the bridge, not on each member), unless already set |

More settings (DNS servers, lease time, more rules) are on the usual pfSense
pages under the interface XGSLAN. Outbound NAT covers the bridge's subnet in
automatic mode; in manual mode add a rule yourself.

The configuration is copied to `/root/xgs-lan-bridge-config-<date>.xml`
before every change; the newest 5 are kept. The management port and the WAN
are never offered and never changed.

## Take care

- **For now only the first ticked port carries clients.** Plug the client, or
  the switch the clients are on, into the lowest-numbered ticked port. A
  front port takes in only traffic addressed to itself, so the page gives
  the bridge that port's address (and sets it again at each start-up). The
  other ticked ports are in the bridge but drop traffic addressed to it,
  until the driver can open them.
- Tick only ports that go to clients. Two ticked ports cabled to the same
  switch make a loop, and the page does not switch spanning tree on.
- A ticked port cabled to another network joins that network to the bridge,
  with its DHCP server.
- The driver reports every port as active, so the page cannot show which
  ports have a cable.
- The address must not overlap another interface's subnet; the page refuses
  it, and a DHCP range that is outside the subnet or holds the bridge's own
  address.

Status: under test.
