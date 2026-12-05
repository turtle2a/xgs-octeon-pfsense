#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
set -eu
TOP=$(cd "$(dirname "$0")" && pwd)

sh "${TOP}/driver/install.sh" --boot
install -m 0555 "${TOP}/rc.d/xgs_octep" /usr/local/etc/rc.d/xgs_octep
echo "boot hook installed: /usr/local/etc/rc.d/xgs_octep"
install -m 0644 "${TOP}/npu-status-testing/xgs_octep_status.php" /usr/local/www/xgs_octep_status.php
install -m 0644 "${TOP}/repo_update/xgs_repo_update.php" /usr/local/www/xgs_repo_update.php
install -m 0644 "${TOP}/lan_bridge/xgs_lan_bridge.php" /usr/local/www/xgs_lan_bridge.php
echo "${TOP}" > /usr/local/etc/xgs_octep.path
chmod +x "${TOP}"/driver/*.sh "${TOP}"/install.sh "${TOP}"/repo-update.sh 2>/dev/null || true
echo "status page: https://<firewall>/xgs_octep_status.php (scripts from ${TOP}/driver)"
echo "updates page: https://<firewall>/xgs_repo_update.php (or ${TOP}/repo-update.sh --check)"
echo "LAN bridge page: https://<firewall>/xgs_lan_bridge.php (bridges chosen NPU ports into one LAN with DHCP)"
