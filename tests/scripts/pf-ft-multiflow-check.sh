#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
# Read-only multiflow check for pfSense OCTEON auto offload.
# Run on the box while several concurrent iperf TCP flows are active from a LAN client.
# Usage: sh pf-ft-multiflow-check.sh [seconds=35] [samples=7]
# Verdict PASS requires:
#   - offload gate on
#   - wire-to-wire share >= 90%
#   - at least 2 concurrent offloaded slots observed
SECS=${1:-35}
N=${2:-7}
D=dev.xgs_octep.0
SYSCTL=${SYSCTL:-/sbin/sysctl}

case "$SECS$N" in '' | *[!0-9]*) echo "usage: $0 [seconds] [samples]" >&2; exit 2 ;; esac
[ "$N" -ge 1 ] && [ "$SECS" -ge "$N" ] || { echo "need samples >= 1 and seconds >= samples" >&2; exit 2; }

status_val() {
	$SYSCTL -n $D.status | /usr/bin/tr ' ' '\n' | /usr/bin/grep "^$1=" | /usr/bin/cut -d= -f2
}

alloc_val() {
	$SYSCTL -n $D.alloc | /usr/bin/tr ' ' '\n' | /usr/bin/grep "^$1=" | /usr/bin/cut -d= -f2
}

snap() {
	$SYSCTL -n $D.accel | /usr/bin/awk -F= '$1==0{a=$2} $1==2{b=$2} $1==3{c=$2} END{print a+0, b+0, c+0}'
}

GATE=$(status_val offload)
RPC=$(status_val rpc_ready)
FAUTO=$($SYSCTL -n hw.xgs_octep.ft_auto 2>/dev/null)
FDPORT=$($SYSCTL -n hw.xgs_octep.ft_auto_dport 2>/dev/null)
if [ "$GATE" != 1 ] || [ "$RPC" != 1 ] || [ "$FAUTO" != 1 ]; then
	echo "FAIL: prerequisites not met (offload=$GATE rpc_ready=$RPC ft_auto=$FAUTO)"
	exit 1
fi
echo "settings: ft_auto=$FAUTO ft_auto_dport=${FDPORT:-0}"

MARK=$(/sbin/dmesg | /usr/bin/grep -c 'ft: offloaded slot ')
STEP=$((SECS / N))
START=$(/bin/date +%s)

set -- $(snap); W0=$1; F0=$2; K0=$3; W=$W0; F=$F0; K=$K0
MAX_USED=0
echo "READY: start concurrent iperf flows now (${SECS}s, $N samples)"

i=1
while [ "$i" -le "$N" ]; do
	left=$((START + i * STEP - $(/bin/date +%s)))
	[ "$left" -gt 0 ] && /bin/sleep "$left"

	set -- $(snap)
	dw=$(($1 - W)); df=$(($2 - F)); dk=$(($3 - K))
	W=$1; F=$2; K=$3

	used=$(alloc_val conn_used)
	[ -n "$used" ] || used=0
	[ "$used" -gt "$MAX_USED" ] && MAX_USED=$used

	[ "$dw" -gt 0 ] && share=$((df * 100 / dw)) || share=0
	echo "sample $i/$N (+$(( $(/bin/date +%s) - START ))s): conn_used=$used wire=$dw wire_to_wire=$df (${share}%) host=$dk"
	i=$((i + 1))
done

TW=$((W - W0)); TF=$((F - F0)); TK=$((K - K0))
[ "$TW" -gt 0 ] && SHARE=$((TF * 100 / TW)) || SHARE=0
SLOTS=$(( $(/sbin/dmesg | /usr/bin/grep -c 'ft: offloaded slot ') - MARK ))

echo "window: wire=$TW wire_to_wire=$TF host=$TK share=${SHARE}%"
echo "max concurrent conn_used seen: $MAX_USED"
echo "new offloaded-slot lines in window: $SLOTS"

if [ "$TW" -lt $((SECS * 1000)) ]; then
	echo "VERDICT: NO TRAFFIC (under 1000 packets/s seen)"
	exit 3
fi
if [ "$MAX_USED" -ge 2 ] && [ "$SHARE" -ge 90 ]; then
	echo "VERDICT: PASS - multiflow offload active (max conn_used=$MAX_USED, share=${SHARE}%)"
	exit 0
fi
if [ "$MAX_USED" -ge 2 ] && [ "$SHARE" -ge 10 ]; then
	echo "VERDICT: PARTIAL - multiple slots seen but offload share unstable (share=${SHARE}%)"
	exit 1
fi
echo "VERDICT: FAIL - multiflow not established (max conn_used=$MAX_USED, share=${SHARE}%)"
exit 1
