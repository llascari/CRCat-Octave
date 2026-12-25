#!/usr/bin/env bash
# Generate catalog entries one at a time on a shared machine, with a memory
# watchdog. Run from the repository root:
#   octave/tools/run_guarded.sh TIMEOUT_S ID [ID ...]
# Each entry runs through generate_catalog.sh with JOBS=1 and a per-process
# address-space limit (CRCAT_MEM_LIMIT_MB, default 4096). Every 5 s the
# watchdog logs MemAvailable and memory pressure to logs/guard.log in the
# output directory. If MemAvailable falls below CRCAT_MIN_AVAIL_MB (default
# 16384) or full memory pressure (avg10) exceeds 5%, it kills the entry's
# processes and stops, so the OS never has to intervene. The entry is then
# marked failed with status "guard".
set -u
LIMIT=${1:?timeout seconds}; shift
OUTDIR=${CRCAT_OUTDIR:-octave/catalog_build/base}
MINAVAIL=${CRCAT_MIN_AVAIL_MB:-16384}
export CRCAT_MEM_LIMIT_MB=${CRCAT_MEM_LIMIT_MB:-4096}
mkdir -p "$OUTDIR/logs"
GLOG="$OUTDIR/logs/guard.log"

avail_mb() { awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo; }
full_avg10() { awk '/^full/{split($2,a,"="); print int(a[2])}' /proc/pressure/memory 2>/dev/null || echo 0; }

for id in "$@"; do
    [ -f "$(printf '%s/%04d.json' "$OUTDIR" "$id")" ] && continue
    octave/tools/generate_catalog.sh "$id" "$id" 1 "$LIMIT" base "$OUTDIR" &
    job=$!
    tripped=
    while kill -0 "$job" 2>/dev/null; do
        a=$(avail_mb); p=$(full_avg10)
        rss=$(ps -o rss= -g "$(ps -o pgid= -p $job | tr -d ' ')" 2>/dev/null | awk '{s+=$1} END{print int(s/1024)}')
        echo "$(date +%T) id=$id avail=${a}M full10=${p}% jobrss=${rss}M" >> "$GLOG"
        if [ "$a" -lt "$MINAVAIL" ] || [ "$p" -gt 5 ]; then
            tripped=1
            echo "$(date +%T) id=$id GUARD TRIPPED, stopping" >> "$GLOG"
            kill -9 "$job" 2>/dev/null
            for pid in $(grep -lz "^CRCAT_JOB_TAG=" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3); do
                kill -9 "$pid" 2>/dev/null
            done
            break
        fi
        sleep 5
    done
    wait "$job" 2>/dev/null
    if [ -n "$tripped" ]; then
        printf '{"format":"CRCat-Octave-Entry-1","target":"base","id":%d,"status":"guard","seconds":%d,"exitCode":137}\n' \
            "$id" "$LIMIT" > "$(printf '%s/%04d.fail' "$OUTDIR" "$id")"
        exit 3
    fi
done
