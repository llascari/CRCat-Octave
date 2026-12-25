#!/usr/bin/env bash
# Generate the CRCat catalog with GNU Octave alone, one process per entry,
# in parallel, with a per-entry time limit. Resumable: entries that already
# have a JSON file in OUTDIR are skipped (delete a file to redo that entry).
#
# Usage (from the repository root):
#   octave/tools/generate_catalog.sh FIRST LAST [JOBS] [TIMEOUT_S] [TARGET] [OUTDIR]
# Example:
#   octave/tools/generate_catalog.sh 1 623 8 3600
# CRCAT_MEM_LIMIT_MB (default 4096; 0 disables) caps the virtual memory of each
# Octave process and its SymPy child, so a runaway entry fails cleanly with an
# allocation error (status "memory") instead of invoking the kernel OOM killer.
# Worst-case use is about JOBS * 2 * CRCAT_MEM_LIMIT_MB.
set -u
FIRST=${1:?first id}; LAST=${2:?last id}
JOBS=${3:-4}; LIMIT=${4:-1800}; TARGET=${5:-base}
OUTDIR=${6:-octave/catalog_build/$TARGET}
ROOT=$(pwd)
[ -d "$ROOT/@CRCat" ] || { echo "Run from the repository root." >&2; exit 1; }
mkdir -p "$OUTDIR/logs"

run_one() {
    local id=$1 file
    file=$(printf '%s/%04d.json' "$OUTDIR" "$id")
    [ -f "$file" ] && return 0
    # Tag the job so its SymPy child, which survives Octave being killed on
    # timeout, can be found and stopped afterwards.
    local tag="CRCAT_JOB_TAG=$$-$id-$RANDOM"
    local memkb=$(( ${CRCAT_MEM_LIMIT_MB:-4096} * 1024 ))
    [ "$memkb" -gt 0 ] && ulimit -v "$memkb"
    env "$tag" timeout --kill-after=30 "$LIMIT" octave-cli --no-init-file --no-history --quiet --eval \
        "addpath(fullfile('$ROOT','octave')); addpath(fullfile('$ROOT','octave','tools')); \
         octave_startup('$ROOT'); generate_entries('$TARGET',$id,'$OUTDIR');" \
        > "$(printf '%s/logs/%04d.log' "$OUTDIR" "$id")" 2>&1
    local rc=$?
    local pid
    for pid in $(grep -lz "^$tag\$" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3); do
        kill -9 "$pid" 2>/dev/null
    done
    if [ ! -f "$file" ]; then
        local status=crash
        [ $rc -eq 124 ] || [ $rc -eq 137 ] && status=timeout
        grep -qiE 'out of memory|MemoryError|bad_alloc|allocation still failed' \
            "$(printf '%s/logs/%04d.log' "$OUTDIR" "$id")" && status=memory
        printf '{"format":"CRCat-Octave-Entry-1","target":"%s","id":%d,"status":"%s","seconds":%d,"exitCode":%d}\n' \
            "$TARGET" "$id" "$status" "$LIMIT" "$rc" > "$(printf '%s/%04d.fail' "$OUTDIR" "$id")"
    fi
    echo "id $id rc $rc"
}
export -f run_one
export OUTDIR LIMIT TARGET ROOT
seq "$FIRST" "$LAST" | xargs -P "$JOBS" -I{} bash -c 'run_one {}'
