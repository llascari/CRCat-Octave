#!/bin/bash
# fleet_monitor.sh UNITPREFIX OUTDIR HOST [HOST ...]
# Poll each host every 2 min (HOST "local" = this machine, others over ssh) and
# print one status line: active units matching UNITPREFIX*, available memory,
# OOM events in the last 3 min (kernel or systemd user manager), and the
# number of .fail and .json files in OUTDIR. If a host's available memory
# falls below CRCAT_GUARD_GB (default 8), stop its ${UNITPREFIX}2 unit (the
# optional extra unit) before the kernel or a cgroup has to kill anything.
# Exits 2 on any OOM event, 0 when no matching units are left.
# Example: octave/tools/fleet_monitor.sh crcat-ss /tmp/ssbase host1 host2 local >> /tmp/fleet.log
PREFIX=$1 OUTDIR=$2; shift 2
GUARD=${CRCAT_GUARD_GB:-8}
cmd='u=$(systemctl --user list-units "'"$PREFIX"'*" --state=active --no-legend | wc -l); a=$(free -g | awk "/Mem/{print \$7}"); [ $a -lt '"$GUARD"' ] && systemctl --user stop '"$PREFIX"'2 && a="$a-STOPPED"; o=$(( $(journalctl -k --since "-3 min" -q -g "oom-kill|Out of memory" --no-pager | wc -l) + $(journalctl --user --since "-3 min" -q -g "oom" --no-pager | wc -l) )); f=$(ls '"$OUTDIR"'/*.fail 2>/dev/null | wc -l); n=$(ls '"$OUTDIR"'/*.json 2>/dev/null | wc -l); echo "$u $a $o $f $n"'
while :; do
    total=0; line="$(date +%T)"
    for h in "$@"; do
        if [ "$h" = local ]; then r=$(bash -c "$cmd")
        else r=$(ssh -o BatchMode=yes -o ConnectTimeout=8 -o LogLevel=error "$h" "$cmd" 2>/dev/null); fi
        read -r u a o f n <<< "$r"
        total=$((total + ${u:-0})); line="$line | $h u=$u avail=${a}G oom=$o fail=$f json=$n"
        if [ "${o:-0}" -gt 0 ]; then echo "$line ALERT"; exit 2; fi
    done
    echo "$line"
    [ $total -eq 0 ] && exit 0
    sleep 120
done
