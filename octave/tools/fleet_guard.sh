#!/bin/bash
# Per-host memory guard for crcat-ss* user units (see octave/FLEET.md). Every
# 15 s, if a unit nears its MemoryMax (>85%) or the host's MemAvailable drops
# below GUARD_MIN_GB (default 6), SIGKILL the largest job (Octave + its SymPy
# child, found by CRCAT_JOB_TAG) so neither the unit's cgroup nor the kernel
# OOM-kills anything. The killed Id gets a .fail marker and is rerun later.
# Run one per host: systemd-run --user --unit=crcat-guard -p MemoryMax=200M \
#   /bin/bash octave/tools/fleet_guard.sh
MIN_GB=${GUARD_MIN_GB:-6}
CG=/sys/fs/cgroup/user.slice/user-$(id -u).slice/user@$(id -u).service/app.slice
kill_largest() {
  local procs="$1" best= bestrss=0 tag rss
  declare -A sum
  for p in $procs; do
    tag=$(tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep '^CRCAT_JOB_TAG=') || continue
    rss=$(awk '/VmRSS/{print $2}' /proc/$p/status 2>/dev/null); [ -n "$rss" ] || continue
    sum[$tag]=$(( ${sum[$tag]:-0} + rss ))
  done
  for tag in "${!sum[@]}"; do
    [ ${sum[$tag]} -gt $bestrss ] && bestrss=${sum[$tag]} && best=$tag
  done
  [ -n "$best" ] || return
  for p in $(grep -lz "^$best\$" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3); do
    case $(cat /proc/$p/comm 2>/dev/null) in octave*|python*) kill -KILL $p;; esac
  done
  echo "$(date +%T) $2: killed ${best#CRCAT_JOB_TAG=} rss=$((bestrss/1024))MB"
}
while :; do
  avail=$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)
  for d in $CG/crcat-ss*.service; do
    [ -d "$d" ] || continue
    max=$(cat $d/memory.max); cur=$(cat $d/memory.current)
    if [ "$avail" -lt "$MIN_GB" ]; then
      kill_largest "$(cat $d/cgroup.procs)" "$(basename $d) host-avail=${avail}G"; sleep 30; continue 2
    elif [ "$max" != max ] && [ $((cur*100)) -gt $((max*85)) ]; then
      kill_largest "$(cat $d/cgroup.procs)" "$(basename $d) cur=$((cur>>20))MB max=$((max>>20))MB"; sleep 30; continue 2
    fi
  done
  sleep 15
done
