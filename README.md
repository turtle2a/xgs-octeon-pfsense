# OCTEP pfSense CE Driver and Install Tools

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

This project contains the FreeBSD OCTEP driver source (`xgs_octep`), a prebuilt
module, installer, boot hook and clean-install instructions for running pfSense
CE on the tested OCTEON TX NPU appliance. It is not a complete pfSense image or
a general-purpose installer for every OCTEON or XGS appliance. The driver is
rewritten from our own Linux OCTEP driver
([xgs-octeon-linux](https://github.com/turtle2a/xgs-octeon-linux)).

The primary appliance is the XGS 2300 (PCI `177d:a300`): the install is tested
on it with pfSense CE 2.9.2 (FreeBSD 16.0-CURRENT, serial image). Other
appliances, pfSense versions or kernels need separate testing. The driver gives
pfSense the front ports as `octepN` interfaces. You still configure NAT,
firewall and routing yourself, as on any pfSense install (see TODO).

Project page: https://turtle2a.github.io/xgs-octeon-pfsense/

Keywords: Sophos XGS 2300, pfSense CE, OCTEON TX, OCTEP, FreeBSD NPU driver,
Cavium, Marvell, kernel module, network appliance.





##    NOTE:

        The Optional setup is to install pfsense from an iso boot onto a donor computer ,
        setup the addresses ,services and boot loader as per docs ,copy over the git clone 
        folder to /home dir on the donor install.Then remove the drive and place in the 
        appliance for booting off,this would also ensure a near latest version of 
        pfsense ce is installed prior to install of xgs-octeon-pfsense.

        See section ## Installation below for full install details .
        
##



## Hardware Compatibility

| Appliance or family | Status | Notes |
| --- | --- | --- |
| XGS 2300 | Install tested | pfSense CE 2.9.2 on the serial image. SFP cages and hardware flow offload are not verified. |
| XGS 2100, 3100, 3300 | Not yet verified | Expected to work (same NPU family) but untested with pfSense by the maintainer. |
| Other OCTEON TX appliances | Unverified candidates | The installer expects PCI vendor/device `177d:a300`; matching that ID alone does not establish firmware, port-map or full hardware compatibility. |
| XGS 136 | Not supported yet | Armada platform; needs a separate driver and hardware validation. |

The full list of appliances is in
[docs/compatible-appliances.md](docs/compatible-appliances.md) and the
[appliance tree](docs/appliance-tree.md), with one file per spec in
[appliances/](appliances/).

## Status

| Item | State |
|---|---|
| Boot, NPU handshake, port discovery | verified |
| `octep0..11` interfaces, RX, TX, ping, NAT | working (Port1 verified by capture) |
| Firmware offload gate on at boot (`offload=1 fw_cfg=0x3`) | on, verified |
| iperf through the firewall, no accel, 0 retries | OK (Task 5) |
| Flow offload / acceleration | **working, automatic**: the driver hands live TCP connections through NAT to the NPU by itself, up to 32 at once; 99% of the packets forwarded by the NPU once handed over, with 4, 8, 16 and 32 parallel streams ([results](Commissioning%20and%20Performance%20Results/README.md)). One flow added by hand: 933 to 944 Mbit/s once on the NPU (927 Mbit/s averaged over 120 s, hand-over included). Connections without NAT stay on the host path. See the pf note below |
| SFP cages / 10G ports | not tested (Task 7) |
| Real link state and media on `octepN` | not yet (media is fixed, status always active) |
| Status page `xgs_octep_status.php` | working: banners, flow indicators, pcap, iperf (Task 10; under test) |
| LAN bridge page `xgs_lan_bridge.php` | working: bridge, address, DHCP server and firewall rule, also after a reboot. Every ticked port carries clients (tested on Ports 3, 4, 5, 6 and 8 of an XGS 2300, with flow hand-over from each) |

### Flow offload and pf

pf does not see a connection's packets while the NPU forwards it, so with pf's normal state tracking it rejects them as out of sequence when the connection returns to the host or closes (`pfctl -si` counts them as state-mismatch). This only concerns flows that have been handed to the NPU.

**The default install turns automatic flow offload on from boot.** `install.sh` writes these four lines to `/boot/loader.conf.local`, and they are the settings the flow offload results in this repository were taken with:

    hw.xgs_octep.ft="1"
    hw.xgs_octep.ft_auto="1"
    hw.xgs_octep.ft_delay_ms="100"
    hw.xgs_octep.ft_pf_sloppy="1"

The install copies the file first and does not change a line that is already there; `install.sh --no-flow` leaves the four out. They take effect at the next boot. Until then `sysctl dev.xgs_octep.0.ft_add=1` answers "Operation not permitted", which means `hw.xgs_octep.ft` is 0; to turn them on without a reboot:

    sysctl hw.xgs_octep.ft=1 hw.xgs_octep.ft_delay_ms=100 hw.xgs_octep.ft_pf_sloppy=1

To test one flow: start a TCP transfer through the firewall, then `sh tests/scripts/pf-flow-trace.sh <client address> <server address>`.

`ft_pf_sloppy` deals with pf: at the hand-over the driver marks pf's two states of that one connection sloppy, as a rule's `keep state (sloppy)` would. No firewall rule is changed and other connections keep pf's normal checking. Tested on an XGS 2300: both states marked, the connection closed while on the NPU, no state-mismatch. It can also be set at run time (`sysctl hw.xgs_octep.ft_pf_sloppy=1`).

- **To opt out:** set the line to `hw.xgs_octep.ft_pf_sloppy="0"`, or `hw.xgs_octep.ft="0"` for no flow offload at all. Set it to 0 and do not delete it: the next `install.sh` or update adds a missing line again. pf then rejects the packets of an offloaded connection when it returns to the host or closes.
- **After a pfSense update:** the driver only touches pf on the kernel version it was built for (`kern.osreldate` 1600018). With another kernel it leaves pf alone and says so in `dmesg`, until the module is rebuilt.
- **Without the driver setting:** State type Sloppy on the LAN rule plus a Floating pass-out TCP rule (Quick, Sloppy) on the NPU ports does the same by hand, for all traffic those rules match.

## Vulnerabilities

Brief: the driver and install were reviewed for security. The findings are
documented but not all fixed yet (Task 8). Everything lives in the
[`vulnerabilities/`](vulnerabilities/) tree and
[issues/vulnerabilities.md](issues/vulnerabilities.md).

| Area | Where |
| --- | --- |
| Findings, mitigation options and risk register | [vulnerabilities/docs/vulnerability-mitigation.md](vulnerabilities/docs/vulnerability-mitigation.md) |
| Planned checks and test scripts | [vulnerabilities/scripts/](vulnerabilities/scripts/) |
| Review findings list | [issues/vulnerabilities.md](issues/vulnerabilities.md) |

## Boot Loader Configuration

The serial console settings and the loader tunables below go in
`/boot/loader.conf.local` (the used file is `boot_loader/loader.conf.local`).

### Serial console

The Sophos boot menu is only visible over serial, and both baud rates have to
be configured for it to show (TODO: confirm and write down the two rates).

Ports on the pfSense side are `/dev/cua*`. From another host, for example
`/dev/ttyUSB0` with PuTTY or `cu`.

`/boot/loader.conf.local` console lines used on the test box (see
`boot_loader/loader.conf.local`):

    console="comconsole"
    boot_multicons="NO"
    boot_serial="YES"

`console="comconsole,efi"` with `boot_multicons="YES"` repeats (triples) the
serial text, so the test box uses the serial console only.

### Loader tunables (`/boot/loader.conf.local`)

| Tunable | Default | Set by `install.sh` | Meaning |
|---|---|---|---|
| `xgs_octep_load="YES"` | off | yes | load the module at boot |
| `hw.xgs_octep.autostart` | 0 | `1` | arm rings and run the handshake as soon as the NPU is ready |
| `hw.xgs_octep.offload` | 1 | no | firmware offload gate on at boot (keep on) |
| `hw.xgs_octep.portup` | 1 | no | raise every NPU port |
| `hw.xgs_octep.ifaces` | 0 | `1` | create `octepN` interfaces and receive |
| `hw.xgs_octep.tx` | 0 | `1` | transmit from `octepN` |
| `hw.xgs_octep.ft` | 0 | `1` | allow handing TCP flows to the NPU (by the driver with `ft_auto`, or one by hand: `sysctl dev.xgs_octep.0.ft_add=1`, release with `ft_del=1`) |
| `hw.xgs_octep.ft_auto` | 0 | `1` | the driver hands live TCP connections to the NPU by itself, up to 32 at once, and frees a slot when its connection closes |
| `hw.xgs_octep.ft_auto_pf_pair` | 1 | no | a connection through NAT is handed over only when pf's state joins its two directions |
| `hw.xgs_octep.ft_close_release` | 1 | no | free a slot when its connection closes |
| `hw.xgs_octep.ft_auto_nonat` | 0 | no | also hand over connections without NAT (not yet tested) |
| `hw.xgs_octep.ft_stage_ms` | 100 | no | gap between attaching the data direction of a flow and the other direction (0: both at once) |
| `hw.xgs_octep.ft_revive` | 1 | no | put a connection the NPU hands back at cut-in back in place |
| `hw.xgs_octep.ft_delay_ms` | 3500 | `100` | hold before a hand-over starts (0: none; the tests used 100) |
| `hw.xgs_octep.ft_pf_sloppy` | 0 | `1` | mark pf's states of the offloaded connection sloppy; set to 1 with flow offload (see Flow offload and pf) |
| `hw.xgs_octep.bridge_fwd` | 1 | no | ports that are members of a bridge: 1 open them to the bridge's clients (layer-2 mode), 0 leave them closed (only the first port then carries clients), 2 and 3 other modes for testing |
| `net.isr.maxthreads` | 4 | `-1` | pfSense: one network dispatch thread per CPU |
| `net.isr.defaultqlimit` | 256 | `2048` | pfSense: length of each network dispatch queue |
| `net.inet.tcp.soreceive_stream` | 0 | `1` | pfSense: stream receive path for TCP sockets on the firewall |
| `net.inet.tcp.syncache.bucketlimit` | | `100` | pfSense: entries per bucket of the TCP SYN cache |
| `hw.amdiommu.enable` | 0 | no | AMD IOMMU driver (P1). Do not enable yet: with it on, the test box lost its SATA disk at boot (see CHANGELOG Task 11) |

**IOMMU recommendation:** leave `hw.amdiommu.enable` unset. The BIOS IOMMU setting (Advanced > NB Configuration > IOMMU on the XGS 2300) stays Enabled; the OS driver stays off. Setting the tunable to 1 made the test box lose its SATA disk at boot. This does not fix P1 (the NPU can still DMA anywhere in host RAM, as it already could); it only avoids that boot failure until the IOMMU is made to work with the NPU. If the box stops at `mountroot>`, power-cycle and either set `hw.amdiommu.enable="0"` at the loader prompt or remove the loader line.

**Performance settings:** the four `net.` lines above are pfSense settings, not driver settings. They were in use for all the tests in this repository and are set by the install for the highest performance under multi-user, multi-stream load. The install asks, tuned (recommended) or no-tune; with no-tune they are left out. A line that is already in the file is not changed. The install also sets the System Tunables listed under Recommended pfSense tunables below.

Boot holds until the `octepN` interfaces exist (up to 300 s), so pfSense does
not stop at the "assign interfaces" prompt. If it still does, go on after the
NPU is ready (1 to 3 minutes).

### Recommended pfSense tunables (used during high-load testing)

These settings are recommended for best performance. They were in use for the flow offload results in this repository, the high-load runs with up to 32 parallel streams among them, on an appliance with no IDS running. The driver works without them. The install asks each time at a terminal, **1) tuned** or **2) no-tune**; Enter keeps the last answer (tuned the first time). `install.sh --tuned` and `install.sh --no-tune` give the answer without the question. The Updates page offers the same two choices above its buttons, with the last answer selected; an update from the page uses the one selected, and **Apply performance settings** runs the install with it at once. Tuned sets them all: the System Tunables in the pfSense configuration and the four boot lines in `/boot/loader.conf.local`. One that is already set is kept. No-tune leaves them all out and takes the tuned values out again: any of the System Tunables and of the four boot lines below that has the value listed is removed, whoever set it, and one you gave another value stays. pfSense's own values then apply after a reboot, and the uninstall takes out the System Tunables it added (the four boot lines stay in `/boot/loader.conf.local`; delete them by hand if you do not want them). They act on traffic the host handles, which is a connection's first second or two before it is handed to the NPU, and any connection that is not offloaded.

**Back up the pfSense configuration before every install and every update** (Diagnostics > Backup & Restore). An install or an update sets these settings again when one is missing. **If you do not want them,** restore your backup after the install or update (Diagnostics > Backup & Restore > Restore), or install with `install.sh --no-tune`, or change them afterwards. The System Tunables are edited or deleted one by one under System > Advanced > System Tunables (the ones the install added carry the description "XGS performance"); the boot lines are edited or deleted in `/boot/loader.conf.local` and take effect at the next boot. The install saves a copy of `/boot/loader.conf.local` before it adds lines, and pfSense keeps the earlier configuration under Diagnostics > Backup & Restore > Config History.

System Tunables (shown under System > Advanced > System Tunables, with the description "XGS performance"):

| Tunable | Default | Used |
|---|---|---|
| `hw.intr_storm_threshold` | 0 | 1500 |
| `net.inet.ip.intr_queue_maxlen` | 1000 | 3096 |
| `kern.ipc.maxsockbuf` | 4262144 | 1100231784 |
| `kern.ipc.soacceptqueue` | 128 | 1408 |
| `net.inet.tcp.sendbuf_max` | 8388608 | 16777216 |
| `net.inet.tcp.recvbuf_max` | 8388608 | 16777216 |
| `net.inet.tcp.sendspace` | 65228 | 2097152 |
| `net.inet.tcp.recvspace` | 65228 | 4194304 |
| `net.inet.udp.recvspace` | 42080 | 12848576 |
| `kern.random.fortuna.minpoolsize` | 64 | 192 |
| `kern.random.harvest.mask` | 351 | 292 |

Set at boot, written to `/boot/loader.conf.local` by `install.sh` (left out with no-tune):

| Tunable | Default | Used |
|---|---|---|
| `net.isr.maxthreads` | 4 | -1 (one per CPU) |
| `net.isr.defaultqlimit` | 256 | 2048 |
| `net.inet.tcp.soreceive_stream` | 0 | 1 |
| `net.inet.tcp.syncache.bucketlimit` | | 100 |

The socket buffer sizes act on connections that end on the firewall itself, not on traffic passing through it; they are large, and every TCP socket on the firewall starts with them, so a firewall that also runs a proxy or many services may prefer `--no-tune` and its own values. Which of these settings matter for the results, and by how much, has not been measured one by one.

### Recovery

At the loader prompt, disable the data path and boot:

    set hw.xgs_octep.ifaces="0"
    set hw.xgs_octep.tx="0"
    set hw.amdiommu.enable="0"
    boot

Once the rings are armed the module cannot be unloaded (`kldunload` fails with
EBUSY) until the NPU is rebooted.

## Installation (in order)

##    NOTE:

        The Optional setup is to install pfsense from an iso boot onto a donor computer ,
        setup the addresses ,services and boot loader as per docs ,copy over the git clone 
        folder to /home dir on the donor install.Then remove the drive and place in the 
        appliance for booting off,this would also ensure a near latest version of 
        pfsense ce is installed prior to install of xgs-octeon-pfsense.
##


- Preparation for the admistration computer.

- Clone the project on your administration computer:

```sh
git clone https://github.com/turtle2a/xgs-octeon-pfsense.git
cd xgs-octeon-pfsense
```

- For preparation to ssh upload the /home directory on the appliance install.



1. Install pfSense CE from the serial image: [Install pfSense CE (serial image)](#install-pfsense-ce-serial-image)
   to the usb or boot drive.
   
2. Boot the appliance off the boot usb or drive you have imaged to ensuring you have a drive to install to that
   is attached to the appliance or its built in nvme or ssd. ( * NOTE - DEL enters the bios , Esc during boot gives boot options).
   
3. Finish the install of pfsense to the appliance drive as per prompts.
   
4. After boot check the igb0 or mgmgt lan adapter is configured with an ip address as per the pfsense menu (See pfsense Manual).
   dhcp on the lan will help.
   
5. Access the system via the web interface on the address set for igb0 or lan,this will be the only address at this point in the intall
   prior to the install completing.Go to /boot/loader.conf.local and follow the instructions below and in the docs ,make the changes.
   
6. Go to the admin and access control in the web interface , enable serial (alrady done in serial image)and ssh access.

7. Configure the boot loader: [Boot Loader Configuration](#boot-loader-configuration).
    
8. Copy the git clone from the admin pc to the pfsense firewall (below).
    
9. Install the driver as per docs and below, reboot, then verify: [Install and Verify](#install-and-verify).


*NOTE if doing via console -

Then copy the folder to the firewall (SSH must be enabled under System >
Advanced > Admin Access):

```sh
scp -r ../xgs-octeon-pfsense root@<firewall-ip>:/home/
```

Or clone on the firewall itself (needs internet access; `pkg install git` is
confirmed working, no extra repo setup needed on pfSense CE):

```sh
/usr/sbin/pkg install -y git
/usr/local/bin/git clone https://github.com/turtle2a/xgs-octeon-pfsense.git /home/xgs-octeon-pfsense
```

Or without git, download the archive on the firewall (the folder becomes
`/home/xgs-octeon-pfsense-main`):

```sh
/usr/bin/fetch -o /tmp/xo.tar.gz https://github.com/turtle2a/xgs-octeon-pfsense/archive/refs/heads/main.tar.gz
/usr/bin/tar -xzf /tmp/xo.tar.gz -C /home
```

Note: the GUI **Updates** page (`xgs_repo_update.php`, since v1.03-alpha) needs
a real git checkout to pull updates, so use one of the `git clone` methods
above, not the archive/`fetch` method, if you want to use it. Any fresh
`git clone` (admin PC or on-box) already has everything the Updates page
needs, with nothing extra to set up.

### Install pfSense CE (serial image)

The XGS 2300 has no video output, so install from the **serial** image.

1. Download the pfSense CE amd64 **serial memstick (USB)** image and its
   checksum from the pfSense CE download page. Verify the checksum.
2. Write the image to a USB stick. This erases the stick. The `dd` steps are
   for **Linux**. On Windows or macOS use an image writer (listed below).
   - Unpack it first if it is a `.gz`: `gunzip pfSense-CE-memstick-serial-*.img.gz`
   - Find the stick: `lsblk -o NAME,SIZE,MODEL,TRAN` (a USB stick shows
     `usb`, for example `/dev/sdb`). Check the size matches before you go on.
   - Unmount any mounted partitions: `umount /dev/sdb*`
   - Write it to the whole device, not a partition (`/dev/sdb`, not
     `/dev/sdb1`):
     `dd if=<image>.img of=/dev/<usb-drive> bs=1M conv=fsync status=progress`
     where `if=` is the input file (the unpacked pfSense serial image) and
     `of=` is the output (the whole USB stick from `lsblk`, for example
     `sdb`). Swapping them or choosing the wrong `of=` destroys data.
   - Run `sync`, then remove the stick.
   - A wrong `of=` can wipe your PC's disk. Never point it at the system drive.
   - Or use an image writer. Select the unpacked `.img`, pick the USB stick,
     and write:
     - Linux: GNOME Disks ("Restore Disk Image"), balenaEtcher, Raspberry Pi
       Imager ("Use custom").
     - Windows: Rufus (choose "DD Image" mode), balenaEtcher, Win32 Disk
       Imager, Raspberry Pi Imager ("Use custom").
     - macOS: balenaEtcher, Raspberry Pi Imager ("Use custom"), or `dd`:
       `diskutil unmountDisk /dev/diskN` then `dd ... of=/dev/rdiskN bs=1m`.
3. Plug the USB stick into the XGS and connect a serial cable (for example
   `/dev/ttyUSB0` on your PC, using PuTTY or `cu`). Power on and boot from the
   USB stick, not the internal disk (TODO: how to pick the USB boot device on
   the XGS).
4. The stick only runs the installer. Run it over serial and install pfSense
   onto the disk you will use permanently (the internal SSD, or another drive
   of your choice). Do not install onto the USB stick.
5. When the installer finishes, remove the USB stick and reboot. The XGS now
   boots from the permanent disk. Then go on with [Install and Verify](#install-and-verify).

### Hardware and image

- XGS 2300 (AMD Ryzen Embedded R1606G + OCTEON TX NPU).
- pfSense CE 2.9.2 (FreeBSD 16.0-CURRENT), installed from the **serial image**.
- The driver is built against the pfSense FreeBSD fork headers matching the
  installed kernel, never FreeBSD `main`.
- **Optional, install first:** the pfSense **Shellcmd** package
  (`pfSense-pkg-Shellcmd`, System > Package Manager > Available Packages) is
  needed before you can run `startup_scripts/startup.sh` at boot. See
  [Start-up commands](#start-up-commands-optional).

## Install and Verify

Run as root on the firewall, from this directory:

    /bin/sh ./install.sh

This installs `xgs_octep.ko` into `/boot/modules`, loads it, adds the loader
tunables below to `/boot/loader.conf.local`, installs the `rc.d` hook, and
copies the status page, the Updates page and the LAN bridge page.

Back up the pfSense configuration first (Diagnostics > Backup & Restore). The
install asks one question each time it is run at a terminal:

    pfSense performance settings (boot loader lines and System Tunables; see README):
      1) tuned    RECOMMENDED: best performance, as used for the high-load tests
      2) no-tune  pfSense's own settings; takes the tuned values out again (reboot afterwards)
      To get settings of your own back afterwards, restore your pfSense configuration backup.
    Choose 1 or 2 (Enter = 1, tuned, recommended):

**1, tuned, is the recommended choice** and what Enter gives the first time;
after that Enter keeps your last answer. The Updates page shows the same two
choices above its buttons. To answer without the question:

    /bin/sh ./install.sh --tuned
    /bin/sh ./install.sh --no-tune

What tuned sets is listed under [Recommended pfSense tunables](#recommended-pfsense-tunables-used-during-high-load-testing).

Update an installed module (upload the new file first, then):

    /sbin/sha256 driver/prebuilt/xgs_octep.ko
    /bin/sh driver/install.sh
    /sbin/sha256 /boot/modules/xgs_octep.ko
    /sbin/shutdown -r now

Both hashes must match. `kldload: can't load xgs_octep: module already loaded`
is expected when updating, since the old module is still loaded. Reboot to run
the new one. The NPU can take 1 to 3 minutes after boot to answer.

### Updating an existing install

Back up the pfSense configuration first (Diagnostics > Backup & Restore). An update reruns the install, which sets the recommended pfSense tunables again; restore your backup afterwards if you keep your own values.

The project folder on the firewall has to be a `git clone` (see Installation). As root, in that folder, one of:

    /bin/sh ./repo-update.sh            # pull, then install only if needed
    /bin/sh ./repo-update.sh --check    # report only

or by hand:

    /usr/local/bin/git pull
    /bin/sh ./install.sh

or open the **Updates** page, `https://<firewall>/xgs_repo_update.php`, and update from there. If the folder refuses to update because files were changed by hand, `repo-update.sh --force` sets those files aside (`git stash`, nothing is deleted) and then updates.

The update says whether a reboot is recommended. When the driver module has changed, the old module stays loaded until the reboot. `install.sh` adds the flow offload lines to `/boot/loader.conf.local` when they are missing and leaves existing ones alone; `uninstall.sh` removes them.

### Verify

Port tag to name: tags `33024 + 256n` (n = 0..9) are `octep0..9` (Port1..8,
F1, F2), tag `0` is `octep10`, tag `32768` is `octep11`. `octep0` is Port1.

Check:

    /sbin/sysctl dev.xgs_octep.0.status
    /sbin/sysctl dev.xgs_octep.0.links
    /sbin/ifconfig octep0

A healthy status line has `ready=1 dp=1 hs=1 rpc_ready=1 offload=1 fw_cfg=0x3
ports_up=12 ifaces=12 tx=1`, with `tx_drop=0 rx_err=0`.

`links` prints, per port, the link word and the switch counters (bytes and
unicast, broadcast and multicast frames). Use it to tell whether frames leave
or arrive at the switch port.

### LAN bridge: one LAN with DHCP on several ports

pfSense serves DHCP only on an interface that has an address, so a client
plugged into another NPU port gets no address. The LAN bridge page puts the
ports you choose into one bridge; the bridge has the address and the DHCP
server.

`install.sh` installs the page. On an existing install run
`/usr/local/bin/git pull` and `/bin/sh ./install.sh` in the project folder,
or copy only the page:

    /usr/bin/install -m 0644 lan_bridge/xgs_lan_bridge.php /usr/local/www/

1. Open `https://<firewall>/xgs_lan_bridge.php`.
2. Tick the `octep` ports that go to clients. A port another interface
   uses (the WAN, for example) is greyed out.
3. Keep or change the bridge address (default `10.4.4.10/28`) and the DHCP
   range (default `10.4.4.1` to `10.4.4.9`), and press **Apply**.

It writes the bridge, its interface (`XGSLAN`), the DHCP server and one
firewall rule into the pfSense configuration, so they are rebuilt at every
start-up. **Remove the bridge** takes them out again. The management port
and the WAN are not changed.

After Apply and after a reboot the ticked ports show in pfSense as
interfaces `XGSLANP<n>` and the bridge as `XGSLAN`; there is nothing to set
up in Interfaces > Assignments. Outbound NAT (in manual mode) and any
further firewall rules are yours to add, as on any pfSense install.

Every ticked port carries clients. Do not cable two ticked ports to the same
switch (a loop), and do not give one PC several adapters on the bridge's
subnet. Details and limits:
[lan_bridge/README.md](lan_bridge/README.md).

### Quick offload check

    /bin/sh driver/offload-quick.sh 30 3

Start iperf3 from a LAN client when it prints READY. It prints the host CPU
and the packets per second through the NPU and through the host for each
sample, then a verdict. It only reads counters. Today it reports the host
path: flow offload is not working yet (see Status).

### NPU flow offload (automatic from boot)

After `install.sh` and a reboot, the settings below are in place at every boot. A new TCP connection through NAT is forwarded by the host for its first second or two, then the driver hands it to the NPU:

| At boot | Set by | Check |
|---|---|---|
| The firmware offload gate is on | the driver (`hw.xgs_octep.offload` defaults to 1) | `/sbin/sysctl dev.xgs_octep.0.status` shows `offload=1 fw_cfg=0x3` |
| Automatic flow offload is on | `install.sh`, in `/boot/loader.conf.local` (`hw.xgs_octep.ft="1"`, `ft_auto="1"`, `ft_delay_ms="100"`, `ft_pf_sloppy="1"`) | `/sbin/sysctl hw.xgs_octep.ft hw.xgs_octep.ft_auto` shows 1 and 1; `/sbin/sysctl dev.xgs_octep.0.alloc` shows `conn_used=N` |

Up to 32 connections are on the NPU at once; a slot is freed when its connection closes. Connections without NAT, and UDP, stay on the host path. One flow can still be handed over and taken back by hand:

    /sbin/sysctl dev.xgs_octep.0.ft_add=1     # hand the busiest running TCP flow to the NPU
    /sbin/sysctl dev.xgs_octep.0.ft_del=1     # take it back

Once handed over, the NPU forwards the flow itself: 933 to 944 Mbit/s in iperf3 on an XGS 2300, with the host seeing a few packets a second ([results](Commissioning%20and%20Performance%20Results/README.md)). `/bin/sh driver/offload-check.sh` prints `OFFLOAD GATE: ON` or `OFF`.

To opt out: `hw.xgs_octep.ft="0"` in `/boot/loader.conf.local` turns flow hand-over off; `hw.xgs_octep.offload="0"` (or `sysctl dev.xgs_octep.0.offload=0` at run time) turns the gate off as well. See also "Flow offload and pf".

## Boot guard

pfSense stops at boot and asks for the interface assignment when an assigned interface is missing, and answering that drops the others. `install.sh` installs a small guard, `/etc/rc.custom_boot_early`, that makes an empty stand-in for an assigned `octepN` port that is not there (driver removed, drive started in another appliance), so pfSense boots normally and you set things up afterwards in the web interface. See [boot_guard/README.md](boot_guard/README.md).

## Uninstall

Run as root on the firewall, from this directory, using the serial console or
the USB Ethernet adapter (not an `octepN` port):

    /bin/sh ./uninstall.sh

It asks for confirmation, then removes the module, the `xgs_octep_load` and
`hw.xgs_octep.*` lines in `/boot/loader.conf.local` (a dated copy of the file
is kept), the `rc.d` hook and the GUI pages. `--yes` skips the question;
`--remove-all` also deletes the test logs and captures. Reboot afterwards.

The `octepN` ports are also taken out of the pfSense configuration (the LAN
bridge of the bridge page, optional interfaces on `octepN` ports, their DHCP
servers and rules), after a copy of it is saved in `/root`, so the firewall
does not wait for them at the next boot. WAN or LAN on an `octepN` port is
taken out too, as long as an interface on another port is left to start with;
the firewall then has no WAN until you assign one. `--keep-config` leaves the
configuration alone. Details: [uninstall_readme.md](uninstall_readme.md).

The script is new and has not yet been run on an appliance. To remove the
install by hand instead:

    /sbin/kldunload xgs_octep
    /bin/rm /boot/modules/xgs_octep.ko /usr/local/etc/rc.d/xgs_octep /usr/local/etc/xgs_octep.path /usr/local/www/xgs_octep_status.php /usr/local/www/xgs_repo_update.php /usr/local/www/xgs_lan_bridge.php

Then delete the `xgs_octep_load` and `hw.xgs_octep.*` lines from
`/boot/loader.conf.local` and reboot. `kldunload` fails with `EBUSY` once the
rings are armed; in that case remove the files and the loader lines, then
reboot to finish removal.

## Start-up commands (optional)

`startup_scripts/startup.sh` is optional and is not part of the tested setup.
The installer does not install or run it, and the driver works without it. It
is a per-interface option script (hardware offload options off on `octepN`,
`ix`, `igc`, `igb`, `em` and `lo0`) kept as an example.

To run it at boot it needs the pfSense **Shellcmd** package, which must be
installed **first** (`pfSense-pkg-Shellcmd`, installed from System > Package Manager > Available
Packages). Add an entry of type `shellcmd` with `/bin/sh` and the full path to
the script. Without the package, run it by hand once the interfaces are stable.
Automation this way is untested.

## Layout

| Path | Purpose |
|---|---|
| `driver/xgs_octep.c`, `Makefile` | the driver |
| `driver/prebuilt/xgs_octep.ko` | built module for the 2.9.2 kernel |
| `driver/install.sh`, `install.sh` | module and full install |
| `uninstall.sh`, `uninstall_readme.md` | removal of the install (not yet run on an appliance) |
| `rc.d/xgs_octep` | boot hook |
| `boot_loader/loader.conf.local` | loader settings used on the test box |
| `startup_scripts/startup.sh` | optional per-interface option script (not tested) |
| `npu-status-testing/xgs_octep_status.php` | status and testing page (offload banner, health, flow indicators, test and iperf buttons) |
| `lan_bridge/xgs_lan_bridge.php` | LAN bridge page: chosen NPU ports in one bridge with an address and DHCP ([README](lan_bridge/README.md)) |
| `driver/offload-quick.sh` | quick offload check: host CPU and packets per second by path, with a verdict (read-only) |
| `vulnerabilities/`, `issues/vulnerabilities.md` | review findings and planned checks |

## Pre-Upload Test Record

For a reproducible test record, save the output of the following after
installation, and identify the pfSense version and kernel:

    /usr/bin/uname -a
    /sbin/kldstat -n xgs_octep
    /sbin/sysctl dev.xgs_octep.0.status
    /sbin/ifconfig -l
    /sbin/dmesg | /usr/bin/grep xgs_octep

Keep the saved record with the tested source or archive. Do not describe other
pfSense versions, kernels, SFP cages or hardware acceleration as tested unless
they were verified separately.

## Failure Logs

If bring-up fails, collect:

    /sbin/dmesg > /root/dmesg.txt
    /sbin/sysctl dev.xgs_octep.0.status
    /sbin/sysctl dev.xgs_octep.0.links

The driver messages are in `dmesg` (the message buffer persists across
reboots). Record the pfSense version and `uname -a` with the results. The
install is tested on the XGS 2300 with pfSense CE 2.9.2 only.

## TODO

- Configure NAT, firewall and routing as on any pfSense install. The driver
  only provides the interfaces.
- Flow offload: connections without NAT; more than 32 connections at once; the retransmits in the second of the hand-over; the download direction and UDP are not tested.
- SFP cages and 10G ports (Task 7).
- Real link polling and media on `octepN`.
- LAN bridge: spanning tree on the members; rerun bridge Port 1 on the current driver.
- Host path: two speeds for the same transfer (about 370 and about 730 Mbit/s), not explained.
- Vulnerability review (Task 8).

## License

This project is licensed under the GNU General Public License, version 2 or
(at your option) any later version. See [LICENSE](LICENSE). Source files use
the SPDX identifier `GPL-2.0-or-later`.
