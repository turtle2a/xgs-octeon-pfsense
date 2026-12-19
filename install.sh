#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
set -eu
TOP=$(cd "$(dirname "$0")" && pwd)

# install.sh            module, boot settings (flow offload settings included), pages
# install.sh --no-flow  the same, without the flow offload settings in /boot/loader.conf.local
# install.sh --tuned    set the pfSense performance settings (boot lines and System Tunables), no question
# install.sh --no-tune  leave them out, no question
# With neither, the install asks at a terminal every time; Enter keeps the last answer (tuned the
# first time). Where nobody can answer (the Updates page) it uses the last answer, or tuned.
FLOW=
TUNE=
PICK=
CHOICE=${XGS_TUNE_FILE:-/usr/local/etc/xgs_octep.tune}
for a in "$@"; do
	case "$a" in
	--flow) ;;
	--no-flow) FLOW=--no-flow ;;
	--tuned) PICK=tuned ;;
	--no-tune) PICK=no-tune ;;
	*) echo "usage: install.sh [--no-flow] [--tuned | --no-tune]" >&2; exit 2 ;;
	esac
done
SAVE=1
LAST=
if [ -f "${CHOICE}" ]; then
	case "$(cat "${CHOICE}")" in tuned) LAST=tuned ;; no-tune) LAST=no-tune ;; esac
fi
if [ -z "${PICK}" ]; then
	if [ -t 0 ]; then
		echo "pfSense performance settings (boot loader lines and System Tunables; see README):"
		echo "  1) tuned    RECOMMENDED: best performance, as used for the high-load tests"
		echo "  2) no-tune  pfSense's own settings; takes the tuned values out again (reboot afterwards)"
		echo "  To get settings of your own back afterwards, restore your pfSense configuration backup."
		if [ "${LAST}" = no-tune ]; then
			printf "Choose 1 or 2 (1 is recommended; Enter = 2, no-tune, your last answer): "
		else
			printf "Choose 1 or 2 (Enter = 1, tuned, recommended): "
		fi
		read ans || ans=
		case "${ans}" in 1) PICK=tuned ;; 2) PICK=no-tune ;; *) PICK=${LAST:-tuned} ;; esac
	elif [ -n "${LAST}" ]; then
		PICK=${LAST}
	else
		PICK=tuned
		SAVE=0
	fi
fi
[ "${SAVE}" -eq 0 ] || echo "${PICK}" > "${CHOICE}" 2>/dev/null || true
echo "performance settings: ${PICK} (to change: install.sh --tuned or install.sh --no-tune)"
[ "${PICK}" != no-tune ] || TUNE=--no-tune
sh "${TOP}/driver/install.sh" --boot ${FLOW} ${TUNE}
# The pfSense System Tunables the results were taken with (see README). One already set is kept.
PHP=/usr/local/bin/php
if [ -n "${TUNE}" ]; then
	# no-tune takes out the System Tunables that have the tuned values; ones with other values stay
	if [ -x "${PHP}" ] && [ -f /etc/inc/config.inc ]; then
		"${PHP}" -f "${TOP}/install_tunables.php" -- --remove ||
			echo "WARNING: the tuned System Tunables could not be removed; see System > Advanced > System Tunables"
	fi
	echo "System Tunables (no-tune): the ones with other values than the tuned ones are left as they are"
elif [ ! -x "${PHP}" ] || [ ! -f /etc/inc/config.inc ]; then
	echo "WARNING: cannot set the System Tunables (php or pfSense's config.inc missing); see README"
else
	"${PHP}" -f "${TOP}/install_tunables.php" || echo "WARNING: the System Tunables were not set; see README"
	echo "performance settings: back up the pfSense configuration before each install or update (Diagnostics > Backup & Restore);"
	echo "  to keep your own values restore that backup afterwards, or change them under System > Advanced > System Tunables"
	echo "  (description \"XGS performance\") and in /boot/loader.conf.local; see README"
fi
install -m 0555 "${TOP}/rc.d/xgs_octep" /usr/local/etc/rc.d/xgs_octep
echo "boot hook installed: /usr/local/etc/rc.d/xgs_octep"
install -m 0644 "${TOP}/npu-status-testing/xgs_octep_status.php" /usr/local/www/xgs_octep_status.php
install -m 0644 "${TOP}/repo_update/xgs_repo_update.php" /usr/local/www/xgs_repo_update.php
install -m 0644 "${TOP}/lan_bridge/xgs_lan_bridge.php" /usr/local/www/xgs_lan_bridge.php
# Boot guard: pfSense runs /etc/rc.custom_boot_early before its check for missing interfaces.
GUARD=/etc/rc.custom_boot_early
if [ ! -e "${GUARD}" ] || grep -q 'XGS-BOOT-GUARD' "${GUARD}"; then
	install -m 0755 "${TOP}/boot_guard/rc.custom_boot_early" "${GUARD}"
	echo "boot guard installed: ${GUARD} (an assigned NPU port that is missing no longer stops the start-up)"
else
	echo "WARNING: ${GUARD} exists and is not ours; boot guard not installed"
fi
echo "${TOP}" > /usr/local/etc/xgs_octep.path
chmod +x "${TOP}"/driver/*.sh "${TOP}"/install.sh "${TOP}"/repo-update.sh 2>/dev/null || true
echo "status page: https://<firewall>/xgs_octep_status.php (scripts from ${TOP}/driver)"
echo "updates page: https://<firewall>/xgs_repo_update.php (or ${TOP}/repo-update.sh --check)"
echo "LAN bridge page: https://<firewall>/xgs_lan_bridge.php (bridges chosen NPU ports into one LAN with DHCP)"
