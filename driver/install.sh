#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
TOP=$(dirname "${HERE}")
# --boot     also write the boot settings to /boot/loader.conf.local, flow offload settings included
# --no-flow  with --boot: leave the flow offload settings out (see README, Flow offload and pf)
# --no-tune  with --boot: leave the four pfSense performance settings out (see README, Loader tunables)
BOOT=0
FLOW=1
TUNE=1
for a in "$@"; do
	case "$a" in
	--boot) BOOT=1 ;;
	--flow) FLOW=1 ;;
	--no-flow) FLOW=0 ;;
	--tuned) TUNE=1 ;;
	--no-tune) TUNE=0 ;;
	*) echo "usage: install.sh [--boot] [--no-flow] [--tuned | --no-tune]" >&2; exit 2 ;;
	esac
done

if [ -z "${SYSDIR:-}" ]; then
	for d in "${TOP}"/src/*/sys; do
		[ -f "${d}/sys/param.h" ] && SYSDIR=${d} && break
	done
fi
: ${SYSDIR:=/usr/src/sys}

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
PRE=${HERE}/prebuilt/xgs_octep.ko
SRC=${HERE}/xgs_octep.c
if [ ! -f "${PRE}" ]; then
	[ -f "${SYSDIR}/sys/param.h" ] || { echo "no kernel sources at ${SYSDIR}; run: sh ${TOP}/fetch-sources.sh" >&2; exit 1; }
fi
# The source the prebuilt module was built from is recorded beside it. File times say nothing after a clone.
if [ -f "${PRE}" ] && [ -f "${SRC}" ] && [ -f "${PRE}.src.sha256" ] &&
    [ "$(/sbin/sha256 -q "${SRC}")" != "$(cat "${PRE}.src.sha256")" ]; then
	echo "note: prebuilt xgs_octep.ko was not built from this copy of xgs_octep.c; the prebuilt module is installed" >&2
fi
/usr/sbin/pciconf -l | grep -qE 'chip=0xa300177d|vendor=0x177d[[:space:]]+device=0xa300' ||
	{ echo "no OCTEON TX (177d:a300) found; this is for the XGS 2300" >&2; exit 1; }
echo "kernel : $(uname -v)"
RUNVER=$(/sbin/sysctl -n kern.osreldate)
install -d /boot/modules
if [ -f "${PRE}" ]; then
	echo "module : prebuilt ${PRE}"
	PIN=$(cat "${PRE}.sha256" 2>/dev/null) || { echo "missing ${PRE}.sha256; refusing to install" >&2; exit 1; }
	GOT=$(/sbin/sha256 -q "${PRE}")
	[ -n "${PIN}" ] && [ "${GOT}" = "${PIN}" ] ||
		{ echo "hash mismatch: module ${GOT}, pinned ${PIN}; refusing to install" >&2; exit 1; }
	echo "pin ok : ${GOT}"
	BUILT=$(cat "${PRE}.kver" 2>/dev/null) || { echo "missing ${PRE}.kver; refusing to install" >&2; exit 1; }
	[ "${BUILT}" = "${RUNVER}" ] ||
		{ echo "kernel mismatch: module built for ${BUILT}, running ${RUNVER}; refusing to install" >&2; exit 1; }
	echo "kernel ok : ${RUNVER}"
	install -m 0555 "${PRE}" /boot/modules/xgs_octep.ko
else
	SRCVER=$(awk '$1 == "#define" && $2 == "__FreeBSD_version" {print $3; exit}' "${SYSDIR}/sys/param.h")
	[ "${SRCVER}" = "${RUNVER}" ] ||
		{ echo "kernel mismatch: sources ${SRCVER:-unknown}, running ${RUNVER}; refusing to build" >&2; exit 1; }
	echo "kernel ok : ${RUNVER}"
	command -v make >/dev/null && command -v cc >/dev/null ||
		{ echo "make and cc are needed to build; put a built xgs_octep.ko in ${HERE}/prebuilt/" >&2; exit 1; }
	echo "sources: ${SYSDIR}"
	WORK=$(mktemp -d)
	trap 'rm -rf "${WORK}"' EXIT
	cp "${HERE}/xgs_octep.c" "${HERE}/Makefile" "${WORK}/"
	(cd "${WORK}" && make SYSDIR="${SYSDIR}")
	install -m 0555 "${WORK}/xgs_octep.ko" /boot/modules/xgs_octep.ko
fi

if /sbin/kldstat -q -n xgs_octep && ! /sbin/kldunload xgs_octep; then
	echo "module stays loaded (in use); the new file takes effect after a reboot"
else
	/sbin/kldload xgs_octep
fi

if [ "${BOOT}" -eq 1 ]; then
	LC=/boot/loader.conf.local
	touch "${LC}"
	grep -q '^xgs_octep_load=' "${LC}" || echo 'xgs_octep_load="YES"' >> "${LC}"
	grep -q '^hw.xgs_octep.autostart=' "${LC}" || echo 'hw.xgs_octep.autostart="1"' >> "${LC}"
	grep -q '^hw.xgs_octep.ifaces=' "${LC}" || echo 'hw.xgs_octep.ifaces="1"' >> "${LC}"
	grep -q '^hw.xgs_octep.tx=' "${LC}" || echo 'hw.xgs_octep.tx="1"' >> "${LC}"
	if [ "${FLOW}" -eq 1 ]; then
		# A line that is already there is left as it is, so ft="0" keeps flow offload off.
		ADDED=0
		for kv in 'hw.xgs_octep.ft="1"' 'hw.xgs_octep.ft_auto="1"' 'hw.xgs_octep.ft_delay_ms="100"' 'hw.xgs_octep.ft_pf_sloppy="1"'; do
			if ! grep -q "^${kv%%=*}=" "${LC}"; then
				[ "${ADDED}" -eq 1 ] || cp -p "${LC}" "${LC}.xgs-flow-$(date +%Y%m%d-%H%M%S)"
				echo "${kv}" >> "${LC}"
				ADDED=1
			fi
		done
		if [ "${ADDED}" -eq 1 ]; then
			echo "flow offload settings added to ${LC}; they take effect at the next boot"
		fi
		echo "flow offload: $(grep '^hw.xgs_octep.ft=' "${LC}") in ${LC} (to turn it off: set it to \"0\" and reboot)"
	elif ! grep -q '^hw.xgs_octep.ft=' "${LC}"; then
		echo "flow offload settings left out (--no-flow)"
	fi
	if [ "${TUNE}" -eq 1 ]; then
		# pfSense settings the results were taken with; for the host path under many connections.
		# A line that is already there is left as it is.
		ADDED=0
		for kv in 'net.isr.maxthreads="-1"' 'net.isr.defaultqlimit="2048"' 'net.inet.tcp.soreceive_stream="1"' 'net.inet.tcp.syncache.bucketlimit="100"'; do
			if ! grep -q "^${kv%%=*}=" "${LC}"; then
				[ "${ADDED}" -eq 1 ] || cp -p "${LC}" "${LC}.xgs-tune-$(date +%Y%m%d-%H%M%S)"
				echo "${kv}" >> "${LC}"
				ADDED=1
			fi
		done
		if [ "${ADDED}" -eq 1 ]; then
			echo "performance settings added to ${LC}; they take effect at the next boot (--no-tune leaves them out)"
		fi
	else
		# no-tune also takes out the boot lines a tuned install wrote: same name and same value
		REMOVED=0
		for kv in 'net.isr.maxthreads="-1"' 'net.isr.defaultqlimit="2048"' 'net.inet.tcp.soreceive_stream="1"' 'net.inet.tcp.syncache.bucketlimit="100"'; do
			if grep -q -x -F "${kv}" "${LC}"; then
				[ "${REMOVED}" -eq 1 ] || cp -p "${LC}" "${LC}.xgs-tune-$(date +%Y%m%d-%H%M%S)"
				grep -v -x -F "${kv}" "${LC}" > "${LC}.xgs-tmp" || true
				cat "${LC}.xgs-tmp" > "${LC}"
				rm -f "${LC}.xgs-tmp"
				REMOVED=1
			fi
		done
		if [ "${REMOVED}" -eq 1 ]; then
			echo "performance settings (no-tune): the install's boot lines removed from ${LC}; pfSense's own values apply from the next boot"
		else
			echo "performance settings left out (no-tune)"
		fi
	fi
fi

echo "loaded. The NPU can take minutes after boot to answer; check with:"
echo "  /sbin/sysctl dev.xgs_octep.0.status"
echo "  /sbin/dmesg | grep xgs_octep"
