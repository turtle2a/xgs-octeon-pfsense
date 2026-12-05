#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
#
# 2026 turtle2a <354865938+turtle2a@users.noreply.github.com>
# Quick offload verdict: no packet captures, a few NPU counter samples over the window.
# Usage: /bin/sh offload-quick.sh [seconds=30] [samples=3] [on|off]
# Offload must already be on (it is after boot). Start iperf on the LAN client when READY shows.
# Prints the host CPU per sample and packets/s by path. "off" measures the host path with the
# gate switched off, for the on/off comparison. Read-only: changes nothing. Run as root.
SECS=${1:-30}
N=${2:-3}
EXPECT=${3:-on}
D=dev.xgs_octep.0
SYSCTL=${SYSCTL:-/sbin/sysctl}
case "$SECS$N" in '' | *[!0-9]*) echo "usage: $0 [seconds] [samples] [on|off]" >&2; exit 2 ;; esac
[ "$N" -ge 1 ] && [ "$SECS" -ge "$N" ] || { echo "need samples >= 1 and seconds >= samples" >&2; exit 2; }
case "$EXPECT" in on | off) ;; *) echo "usage: $0 [seconds] [samples] [on|off]" >&2; exit 2 ;; esac

status_val() { $SYSCTL -n $D.status | /usr/bin/tr ' ' '\n' | /usr/bin/grep "^$1=" | /usr/bin/cut -d= -f2; }
GATE=$(status_val offload)
FWCFG=$(status_val fw_cfg)
case "$EXPECT:$GATE" in
on:1 | off:0) ;;
on:*) echo "FAIL: offload is not on (offload=$GATE fw_cfg=$FWCFG)  (to measure the host path, add: off)" >&2; exit 1 ;;
*) echo "FAIL: asked for the off measurement but offload=$GATE fw_cfg=$FWCFG" >&2; exit 1 ;;
esac
echo "offload-quick v1 (host CPU per sample; expecting offload $EXPECT)"
echo "settings: offload=$GATE fw_cfg=$FWCFG rpc_ready=$(status_val rpc_ready) ports_up=$(status_val ports_up)"

# -> "rx_wire wire_to_wire rx_kn mflow_not_active"
snap() { $SYSCTL -n $D.accel | /usr/bin/awk -F= '$1==0{a=$2} $1==2{b=$2} $1==3{c=$2} $1==59{d=$2} END{print a+0, b+0, c+0, d+0}'; }
# -> one line: the all-cores counters, then each core's (user nice sys intr idle, five apiece)
cpusnap() { echo "$($SYSCTL -n kern.cp_time) $($SYSCTL -n kern.cp_times)"; }
# two cpusnap lines -> "all-cores% busiest-core% cpuN"
hostcpu() {
	printf '%s\n%s\n' "$1" "$2" | /usr/bin/awk '
	NR==1 { for (i = 1; i <= NF; i++) o[i] = $i; next }
	{
		mx = 0; who = "cpu0"; all = 0
		for (g = 0; g * 5 + 5 <= NF; g++) {
			t = 0
			for (j = 1; j <= 5; j++) { d[j] = $(g * 5 + j) - o[g * 5 + j]; t += d[j] }
			if (t <= 0) continue
			p = (t - d[5]) * 100 / t
			if (g == 0) all = p
			else if (p >= mx) { mx = p; who = "cpu" (g - 1) }
		}
		printf "%d %d %s\n", all, mx, who
	}'
}

STEP=$((SECS / N))
set -- $(snap); w0=$1; f0=$2; k0=$3; W=$w0; F=$f0; K=$k0
C0=$(cpusnap); CP=$C0
START=$(/bin/date +%s); TP=$START
echo "READY: start iperf on the LAN client now (${SECS}s, $N samples)"
i=1
while [ "$i" -le "$N" ]; do
	left=$((START + i * STEP - $(/bin/date +%s))); [ "$left" -gt 0 ] && /bin/sleep "$left"
	set -- $(snap); now=$(/bin/date +%s); el=$((now - TP)); [ "$el" -gt 0 ] || el=1; TP=$now
	dw=$(($1 - W)); df=$(($2 - F)); dk=$(($3 - K)); W=$1; F=$2; K=$3
	CN=$(cpusnap); set -- $(hostcpu "$CP" "$CN"); CP=$CN
	echo "sample $i/$N (+$((now - START))s): HOST CPU $1% (busiest core $3 $2%)  |  packets/s wire=$((dw / el)) via_npu=$((df / el)) via_host=$((dk / el))"
	i=$((i + 1))
done
set -- $(hostcpu "$C0" "$CP"); hall=$1; hmax=$2; hwho=$3
tw=$((W - w0)); tf=$((F - f0)); tk=$((K - k0))
[ "$tw" -gt 0 ] && share=$((tf * 100 / tw)) || share=0
echo "LOAD over the window: HOST CPU ${hall}% (busiest core $hwho ${hmax}%)"
echo "packets: wire=$tw via_npu=$tf via_host=$tk"
if [ "$tw" -lt $((SECS * 1000)) ]; then
	echo "VERDICT: NO TRAFFIC (under 1000 packets/s seen; was iperf started?)"; exit 3
elif [ "$EXPECT" = off ]; then
	if [ "$share" -lt 1 ]; then echo "VERDICT: OFF CONFIRMED - host carried the traffic (NPU forwarded ${share}%)"; exit 0; fi
	echo "VERDICT: FAIL - offload is off but the NPU still forwarded ${share}%"; exit 1
elif [ "$share" -ge 90 ]; then
	echo "VERDICT: PASS - NPU forwarded ${share}% of wire packets"; exit 0
elif [ "$share" -ge 10 ]; then
	echo "VERDICT: PARTIAL - NPU forwarded ${share}% (offload came and went)"; exit 1
else
	echo "VERDICT: FAIL - host path (NPU forwarded ${share}%)"; exit 1
fi
