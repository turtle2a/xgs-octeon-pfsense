#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
#
# Removes what install.sh put on the firewall, and takes the octepN ports out of
# the pfSense configuration (the LAN bridge made on the XGS LAN bridge page,
# optional interfaces on octepN ports, their DHCP servers and rules, and WAN or
# LAN on an octepN port), so the firewall does not wait for them at the next boot. The configuration is copied
# to /root first; --keep-config leaves it alone. This project folder is not touched.
set -u

LC=/boot/loader.conf.local
KO=/boot/modules/xgs_octep.ko
FILES="/usr/local/etc/rc.d/xgs_octep
/usr/local/etc/xgs_octep.path
/usr/local/etc/xgs_octep.tune
/usr/local/www/xgs_octep_status.php
/usr/local/www/xgs_repo_update.php
/usr/local/www/xgs_lan_bridge.php
/usr/local/etc/xgs_lan_bridge.json"
LOGDIR=/var/tmp/xgs-tests
PCAPDIR=/home/pcaps

YES=0
ALL=0
KEEPCFG=0

usage()
{
	echo "usage: /bin/sh uninstall.sh [--yes] [--remove-all] [--keep-config]"
	echo "  --yes         do not ask for confirmation"
	echo "  --remove-all  also delete the test logs (${LOGDIR}) and captures (${PCAPDIR})"
	echo "  --keep-config do not take the octepN ports out of the pfSense configuration"
}

for a in "$@"; do
	case "$a" in
	--yes|-y) YES=1 ;;
	--remove-all) ALL=1 ;;
	--keep-config) KEEPCFG=1 ;;
	--help|-h) usage; exit 0 ;;
	*) echo "unknown option: $a"; usage; exit 2 ;;
	esac
done

[ "$(id -u)" -eq 0 ] || { echo "run as root"; exit 1; }

echo "This removes the xgs_octep driver, its boot settings and its GUI pages."
echo "The octepN ports disappear at the next boot, so they are also taken out of"
echo "the pfSense configuration: the LAN bridge of the bridge page and optional"
echo "interfaces on octepN ports, with their DHCP servers and rules, and WAN or LAN"
echo "if it is on an octepN port. A copy of the configuration is kept in /root."
echo "Keep console or non-octep access to the firewall."
if [ "${YES}" -ne 1 ]; then
	printf "Continue? [y/N] "
	read ans || ans=""
	case "${ans}" in
	y|Y|yes|YES) ;;
	*) echo "nothing removed"; exit 0 ;;
	esac
fi

# The NPU ports go out of the pfSense configuration too, so the firewall does not wait for
# them at the next start-up. Done first, while the pfSense tools are certain to be there.
TOP=$(cd "$(dirname "$0")" && pwd)
PHP=/usr/local/bin/php
if [ "${KEEPCFG}" -eq 1 ]; then
	echo "pfSense configuration left as it is (--keep-config)"
elif [ ! -x "${PHP}" ] || [ ! -f "${TOP}/uninstall_config.php" ] || [ ! -f /etc/inc/config.inc ]; then
	echo "WARNING: cannot clean the pfSense configuration (php or uninstall_config.php missing)."
	echo "Unassign the octepN ports in Interfaces > Assignments before you restart."
else
	[ ! -f "${TOP}/install_tunables.php" ] || "${PHP}" -f "${TOP}/install_tunables.php" -- --remove ||
		echo "WARNING: the tuned System Tunables could not be removed; see System > Advanced > System Tunables"
	"${PHP}" -f "${TOP}/uninstall_config.php" octep
	rc=$?
	if [ "${rc}" -eq 1 ]; then
		echo "WARNING: the pfSense configuration was not changed. Unassign the octepN ports in"
		echo "Interfaces > Assignments before you restart."
	fi
fi

for p in /var/run/xgs-pcap-*.pid; do
	[ -f "$p" ] || continue
	pid=$(cat "$p" 2>/dev/null)
	case "${pid}" in
	''|*[!0-9]*) ;;
	*) /bin/ps -p "${pid}" -o comm= 2>/dev/null | grep -q tcpdump && kill "${pid}" 2>/dev/null ;;
	esac
	rm -f "$p"
done

if [ -f "${LC}" ] && grep -q -E '^(xgs_octep_load=|hw\.xgs_octep\.)' "${LC}"; then
	BK="${LC}.xgs-uninstall-$(date +%Y%m%d-%H%M%S)"
	cp -p "${LC}" "${BK}" || { echo "cannot back up ${LC}; nothing removed"; exit 1; }
	TMP=$(mktemp "${LC}.XXXXXX") || { echo "cannot write next to ${LC}; nothing removed"; exit 1; }
	grep -v -E '^(xgs_octep_load=|hw\.xgs_octep\.)' "${BK}" > "${TMP}"
	cat "${TMP}" > "${LC}"
	rm -f "${TMP}"
	echo "loader lines removed from ${LC} (copy kept: ${BK})"
else
	echo "no xgs_octep lines in ${LC}"
fi

echo "${FILES}" | while read -r f; do
	if [ -e "$f" ]; then
		rm -f "$f" && echo "removed: $f"
	fi
done

if [ -f /etc/rc.custom_boot_early ] && grep -q 'XGS-BOOT-GUARD' /etc/rc.custom_boot_early; then
	rm -f /etc/rc.custom_boot_early && echo "removed: /etc/rc.custom_boot_early (boot guard)"
fi

REBOOT=0
if /sbin/kldstat -q -n xgs_octep 2>/dev/null; then
	if /sbin/kldunload xgs_octep 2>/dev/null; then
		echo "module unloaded"
	else
		echo "module is in use and stays loaded until the reboot"
		REBOOT=1
	fi
fi
if [ -e "${KO}" ]; then
	rm -f "${KO}" && echo "removed: ${KO}"
fi

if [ "${ALL}" -eq 1 ]; then
	for d in "${LOGDIR}" "${PCAPDIR}"; do
		if [ -d "$d" ]; then
			rm -rf "$d" && echo "removed: $d"
		fi
	done
else
	echo "kept: ${LOGDIR} and ${PCAPDIR} (use --remove-all to delete them)"
fi

echo
echo "Not removed: packages (git, iperf3, Shellcmd)"
echo "and this project folder. If a Shellcmd entry runs startup_scripts/startup.sh,"
echo "delete it in the GUI (Services > Shellcmd)."
if [ "${REBOOT}" -eq 1 ]; then
	echo "Reboot to finish: /sbin/shutdown -r now"
else
	echo "Reboot when convenient: /sbin/shutdown -r now"
fi
