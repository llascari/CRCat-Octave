#!/usr/bin/env bash
# Solve the SameSet (equivalence/degeneracy) transforms of a CRCat JSON
# catalog with GNU Octave alone, one process per base Id, in parallel, with a
# per-Id time limit. Resumable: Ids that already have a JSON file in OUTDIR
# are skipped (delete a file to redo that Id).
#
# Usage (from the repository root):
#   octave/tools/sameset_catalog.sh CATFILE FIRST LAST [JOBS] [TIMEOUT_S] [OUTDIR]
# Example:
#   octave/tools/sameset_catalog.sh octave/Catalogs/ABaseCatalog.json 1 623 12 7200
# CRCAT_MEM_LIMIT_MB (default 4096; 0 disables) caps the virtual memory of each
# Octave process and its SymPy child, as in generate_catalog.sh.
# CRCAT_IDS_FILE, if set, lists the Ids to run (one per line, in that order)
# instead of FIRST..LAST, e.g. to balance large flagSig groups across hosts.
set -u
CATFILE=${1:?catalog json}; FIRST=${2:?first id}; LAST=${3:?last id}
JOBS=${4:-4}; LIMIT=${5:-3600}
OUTDIR=${6:-octave/catalog_build/sameset_$(basename "$CATFILE" .json)}
ROOT=$(pwd)
[ -d "$ROOT/@CRCat" ] || { echo "Run from the repository root." >&2; exit 1; }
CATFILE=$(realpath "$CATFILE")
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
         octave_startup('$ROOT'); sameset_entries('$CATFILE',$id,'$OUTDIR');" \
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
        printf '{"format":"CRCat-Octave-SameSet-1","id":%d,"status":"%s","seconds":%d,"exitCode":%d}\n' \
            "$id" "$status" "$LIMIT" "$rc" > "$(printf '%s/%04d.fail' "$OUTDIR" "$id")"
    fi
    echo "id $id rc $rc"
}
export -f run_one
export OUTDIR LIMIT CATFILE ROOT
# Build the binary catalog cache (see load_catalog_json) once, before the
# parallel jobs, so they do not each rebuild it.
octave-cli --no-init-file --no-history --quiet --eval \
    "addpath(fullfile('$ROOT','octave')); octave_startup('$ROOT'); load_catalog_json('$CATFILE');" \
    > "$OUTDIR/logs/cache.log" 2>&1
if [ -n "${CRCAT_IDS_FILE:-}" ]; then
    grep -E '^[0-9]+$' "$CRCAT_IDS_FILE"
else
    seq "$FIRST" "$LAST"
fi | xargs -P "$JOBS" -I{} bash -c 'run_one {}'
