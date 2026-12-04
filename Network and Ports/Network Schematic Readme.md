# Network schematic during installation (recommended)

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

See the [README](../README.md) for the requirements and the steps. The ports
are listed in [Port Layout](Port%20Layout.md).

```
  management PC ----+
                    |
              [ LAN switch ]         management network, not the internet
                    |
        +-----------+------------------------------+
        |  MGMT port (igb0)                        |
        |                                          |
        |  XGS appliance (OCTEON TX), pfSense CE   |
        |                                          |
        |  serial console ---- PC with a terminal  |
        |  faceplate ports (octepN): no role until |
        |  you assign them in pfSense              |
        +------------------------------------------+
```

- The appliance has no video output: install pfSense CE from the serial
  image, over the serial console.
- After the pfSense install only the MGMT port (`igb0`) works. Give it an
  address in the pfSense console menu and use it for the web interface, SSH
  and copying the project over. Recommended: set its address, gateway and DNS
  manually (fixed), so it works on a network without a DHCP server and stays reachable as a
  failsafe. Check that the web interface and SSH answer on it before going
  on.
- Connect the MGMT port to a switch on the network you use for management.
  Do not put it on a live internet (WAN) connection.
- The faceplate ports appear as `octepN` only after the driver is installed
  and the appliance has been rebooted. Connect a WAN only after you have
  assigned the port and set its firewall rules in pfSense.
