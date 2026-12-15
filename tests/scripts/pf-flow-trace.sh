#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
# Single-flow trace, box side. Captures one TCP flow on LAN and WAN, programs it with ft_add
# after a delay, and logs the NPU counters once a second. Run as root before the iperf client.
# Usage: sh pf-flow-trace.sh client_ip server_ip [port] [seconds] [ft_add_delay_s] [LAN_IF] [WAN_IF]
# Defaults: port 5201, 20 s, hand-over at +3 s, octep6, octep1
# Output: $PCAP_DIR (default /home/pcaps) flowtrace-<stamp>-lan.pcap, -wan.pcap and flowtrace-<stamp>.log
# The WAN filter matches on the server address and port only, because pf NAT changes the client side.
[ $# -ge 2 ] || { echo "usage: $0 client_ip server_ip [port] [seconds] [delay] [LAN_IF] [WAN_IF]" >&2; exit 2; }
CLI=$1
SRV=$2
PORT=${3:-5201}
SECS=${4:-20}
DLY=${5:-3}
LAN=${6:-octep6}
WAN=${7:-octep1}
D=dev.xgs_octep.0
SYSCTL=${SYSCTL:-/sbin/sysctl}
PCAP_DIR=${PCAP_DIR:-/home/pcaps}

case "$SECS$DLY" in '' | *[!0-9]*) echo "usage: $0 [client] [server] [port] [seconds] [delay]" >&2; exit 2 ;; esac
[ "$DLY" -lt "$SECS" ] || { echo "ft_add delay must be shorter than the trace" >&2; exit 2; }

STAMP=$(date +%Y%m%d-%H%M%S)
mkdir -p "$PCAP_DIR" || exit 1
LOG="$PCAP_DIR/flowtrace-$STAMP.log"
out() { echo "$*" | tee -a "$LOG"; }

# -> "rx_wire wire_to_wire rx_kn mflow_not_active"
snap() {
	$SYSCTL -n $D.accel | awk -F= '$1==0{a=$2} $1==2{b=$2} $1==3{c=$2} $1==59{d=$2} END{print a+0, b+0, c+0, d+0}'
}

tcpdump -i "$LAN" -s 96 -w "$PCAP_DIR/flowtrace-$STAMP-lan.pcap" "host $CLI and port $PORT" \
	>/dev/null 2>"$PCAP_DIR/flowtrace-$STAMP-lan.err" &
LAN_PID=$!
tcpdump -i "$WAN" -s 96 -w "$PCAP_DIR/flowtrace-$STAMP-wan.pcap" "host $SRV and port $PORT" \
	>/dev/null 2>"$PCAP_DIR/flowtrace-$STAMP-wan.err" &
WAN_PID=$!
stop_caps() { kill "$LAN_PID" "$WAN_PID" 2>/dev/null; }
trap stop_caps EXIT INT TERM
DBG_PREV=$($SYSCTL -n hw.xgs_octep.ft_debug 2>/dev/null)
$SYSCTL hw.xgs_octep.ft_debug=1 >/dev/null 2>&1
restore_dbg() { $SYSCTL hw.xgs_octep.ft_debug=$DBG_PREV >/dev/null 2>&1; }
trap 'stop_caps; restore_dbg' EXIT INT TERM

out "flowtrace $STAMP: client $CLI server $SRV port $PORT, ${SECS}s, ft_add at +${DLY}s"
out "gate: hw.xgs_octep.offload=$($SYSCTL -n hw.xgs_octep.offload) $D.offload=$($SYSCTL -n $D.offload)"
[ "$($SYSCTL -n hw.xgs_octep.ft)" = 1 ] || out "WARNING: hw.xgs_octep.ft is 0, ft_add will be refused. Now: $SYSCTL hw.xgs_octep.ft=1; at boot: the line in /boot/loader.conf.local"
$SYSCTL $D.ft_del=1 >/dev/null 2>&1
out "sec  rx_wire  wire_to_wire  rx_kn  mflow_not_active  ft_offloaded_lines  event"
VER0=$(dmesg | grep -c 'ft: verify mismatch')
FC0=$(dmesg | grep -c 'program failed')
t=1; ADD_RC=-1; W2W_ADD=0; PREV_W2W=0; FLAT=0; MAXFLAT=0; FLAT_AT=0; M_ADD=0; M_END=0
while [ "$t" -le "$SECS" ]; do
	sleep 1
	event=""
	if [ "$t" -eq "$DLY" ]; then
		ADD_OUT=$($SYSCTL $D.ft_add=1 2>&1); ADD_RC=$?
		event="ft_add: $ADD_OUT (rc $ADD_RC)"
	fi
	set -- $(snap)
	ft=$(dmesg | grep -c 'ft: offloaded')
	out "$t  $1  $2  $3  $4  $ft  $event"
	if [ "$t" -eq "$DLY" ]; then W2W_ADD=$2; M_ADD=$4; fi
	if [ "$t" -gt "$DLY" ]; then
		if [ "$2" -eq "$PREV_W2W" ]; then FLAT=$((FLAT + 1)); else FLAT=0; fi
		if [ "$FLAT" -ge 2 ] && [ "$FLAT" -gt "$MAXFLAT" ]; then
			MAXFLAT=$FLAT
			FLAT_AT=$((t - FLAT + 1))
		fi
	fi
	PREV_W2W=$2
	M_END=$4
	t=$((t + 1))
done

stop_caps
wait "$LAN_PID" "$WAN_PID" 2>/dev/null
VER=$(( $(dmesg | grep -c 'ft: verify mismatch') - VER0 ))
FC=$(( $(dmesg | grep -c 'program failed') - FC0 ))
[ "$VER" -lt 0 ] && VER=0
[ "$FC" -lt 0 ] && FC=0
W2W_GAIN=$((PREV_W2W - W2W_ADD))
HOST=$((M_END - M_ADD))
if [ "$ADD_RC" -ne 0 ]; then
	VERDICT=FAIL; WHY="ft_add rejected (rc $ADD_RC)"
elif [ "$W2W_GAIN" -le 0 ]; then
	VERDICT=FAIL; WHY="no NPU packets after add"
elif [ "$MAXFLAT" -ge 2 ]; then
	VERDICT=FAIL; WHY="NPU flat ${MAXFLAT}s from +${FLAT_AT}s"
else
	VERDICT=PASS; WHY="NPU sustained to end"
fi
RES="$PCAP_DIR/flowtrace-results.txt"
echo "$STAMP $VERDICT $WHY" >> "$RES"
NPASS=$(grep -c ' PASS ' "$RES")
NFAIL=$(grep -c ' FAIL ' "$RES")
out "captures: $PCAP_DIR/flowtrace-$STAMP-lan.pcap  $PCAP_DIR/flowtrace-$STAMP-wan.pcap"
out "lif lines:"
dmesg | grep 'lif update' | tail -4 | tee -a "$LOG"
out "rearm lines:"
dmesg | grep 'rearm' | tail -2 | tee -a "$LOG"
out "stage and revive lines (revived since boot: $(sysctl -n dev.xgs_octep.0.alloc | sed -n 's/.*revived=\([0-9]*\).*/\1/p')):"
dmesg | grep -E 'ft: (stage|pf:|revive conn|conn [0-9]+ given back)' | tail -4 | tee -a "$LOG"
out "last ft lines:"
dmesg | grep 'ft:' | grep -v -E 'prepare:|revive conn|ft: stage|ft: pf:' | tail -6 | tee -a "$LOG"

out "  verdict: $VERDICT ($WHY)"
out "  npu: +$W2W_GAIN wire-to-wire after add; flat ${MAXFLAT}s from +${FLAT_AT}s"
out "  verify mismatches: $VER  flow-create failures: $FC"
out "  tally: $NPASS PASS, $NFAIL FAIL ($RES; delete it to reset)"
