# Running catalog jobs on several machines

How the Octave catalog was generated and its SameSet transforms solved on a
small group of Linux machines. Nothing here is required to *use* CRCat; it is
only for regenerating `octave/Catalogs/*.json`. Host names below (`host1`,
`host2`, …, `local`) are placeholders.

## Prerequisites on every host

- GNU Octave 11.3, Octave Symbolic 3.2.2, SymPy 1.14 (the versions recorded
  in each output file's `tools` field; mixing versions is not recommended).
- A systemd user manager (`systemd-run --user` works). If units must keep
  running after you log out of a host, enable lingering there
  (`loginctl enable-linger`).
- Passwordless SSH from the coordinating machine (`ssh -o BatchMode=yes host1
  true` must succeed) and `rsync`.
- A clone of this repository. Use a separate `git worktree` per run so code
  edits never reach running jobs (each entry or Id starts a fresh Octave that
  reads the current source):

  ```sh
  git worktree add --detach ~/crcat-run-wt        # once
  cd ~/crcat-run-wt && git fetch -q origin BRANCH && git checkout -q --detach FETCH_HEAD   # update
  mkdir -p octave/Catalogs                        # not present in a fresh worktree
  ```

  Push first: workers can only fetch commits that are on the remote.

## Memory safety (required)

Neither the kernel OOM killer nor a unit's own cgroup limit may ever kill a
job: both raise desktop notifications and lose work. Every job therefore has
three layers, from inner to outer:

1. **Per-process virtual-memory limit** `CRCAT_MEM_LIMIT_MB` (the scripts
   apply `ulimit -v`). A runaway job fails its own allocation and is
   recorded (`.fail` with status `memory`) instead of being killed. The
   limit is on address space (VmSize), which is well above the resident
   memory. 2560 MB suffices for most SameSet Ids but gives SymPy
   `MemoryError`s on others; use 8192 MB together with the guard below.
   Generation needs 4096 MB, some entries 8192 MB. Values below 2560 make
   OpenBLAS fail at startup.
2. **`OPENBLAS_NUM_THREADS=1`.** OpenBLAS reserves buffers per thread; on a
   20-CPU host that alone exceeds a 2560 MB limit at startup. One thread per
   job is also the right CPU budget.
3. **Unit cap** `MemoryMax` with `MemorySwapMax=0`. The per-process limit
   applies to Octave and to its SymPy child separately, so
   `MemoryMax > JOBS * 2 * CRCAT_MEM_LIMIT_MB` is the strictly safe rule;
   with 8192 MB that allows few jobs, so rely on the per-host guard instead.
4. **Per-host guard** `octave/tools/fleet_guard.sh`, one `crcat-guard` unit
   per host. Every 15 s it SIGKILLs the single largest job of any
   `crcat-ss*` unit above 85% of its `MemoryMax`, or when the host's
   MemAvailable is below `GUARD_MIN_GB` (default 6), before the cgroup or
   kernel OOM killer acts. Kills are logged in its journal
   (`journalctl --user -u crcat-guard | grep killed`); the Id gets a
   `.fail` and is rerun. Tested with a dummy unit: only the dummy was
   killed, at 564 of 600 MB, with no OOM event.

Plus a **fleet monitor**: `octave/tools/fleet_monitor.sh` stops the optional
extra unit (`PREFIX2`) on any host whose available memory falls below
`CRCAT_GUARD_GB` (default 8) and exits with an alert on any OOM event.
For generation on shared machines, `octave/tools/run_guarded.sh` runs one
entry at a time with a 5 s watchdog (see `PORT_STATUS.md`).

Observed footprints: SameSet about 1.4 GiB per job; generation varies, up to
the limit for the hardest 5-element entries.

Stop work only with `systemctl --user stop UNIT` (or `kill` with explicit
PIDs). Octave answers SIGTERM by writing `octave-workspace` into the working
directory; delete it afterwards.

## Output must be on disk

`/tmp` is often a tmpfs: a reboot (e.g. for updates) deletes everything in
it. Put output directories and worktrees on disk, or copy results to disk
regularly (see Collecting).

## Generating entries

```sh
octave/tools/generate_catalog.sh FIRST LAST [JOBS] [TIMEOUT_S] [base|custom] [OUTDIR]
```

Resumable: an existing `NNNN.json` is skipped; delete a `.fail` marker to
retry. Assign Id ranges (or `run_guarded.sh TIMEOUT ID...` lists) per host,
balanced by earlier runtimes. Hard entries need up to 3 h; most take
minutes. Compare outputs with a reference before importing (see
`PORT_STATUS.md`).

## SameSet across hosts

**Superseded (2026-12-26):** the final SameSet was finished on one machine
with plain SymPy substitution, in minutes (see "Final SameSet" in
[PORT_STATUS.md](PORT_STATUS.md)). The fleet procedure below is kept as
a record and for very large future catalogs. If you do use it, collect only
files with `"status":"ok"`; an `error` or placeholder file must never
replace an `ok` one.

SameSet runs per base Id on the assembled catalog, comparing the Id with
every Id that has the same flagSig. Its cost grows with the group size: the
63-member group takes 30 min to over 3.5 h per Id.

1. Assemble the catalog without SameSet results (about 20 min) and copy it
   to every worktree's `octave/Catalogs/`:

   ```sh
   octave-cli --no-init-file --quiet --eval "addpath('octave','octave/tools'); octave_startup(pwd); assemble_catalog('base','octave/catalog_build/base','octave/Catalogs/ABaseCatalog.json');"
   scp octave/Catalogs/ABaseCatalog.json host1:~/crcat-run-wt/octave/Catalogs/
   ```

2. Plan: split the Ids by work, weighted by each host's job count. Use
   about half the host's CPUs per unit (each job uses about 1.3 CPUs):

   ```sh
   python3 octave/tools/fleet_plan.py octave/catalog_build/base ~/crcat-plan host1:10 host2:8 local:6
   scp ~/crcat-plan/host1 host1:~/crcat-ids    # and so on; local: cp
   ```

3. Launch one unit per host (`--working-directory` needs an absolute path;
   a `~` after `=` is not expanded):

   ```sh
   ssh host1 'systemd-run --user -q --unit=crcat-ss -p MemoryMax=52G -p MemorySwapMax=0 \
     --working-directory=$HOME/crcat-run-wt \
     --setenv=OPENBLAS_NUM_THREADS=1 --setenv=CRCAT_MEM_LIMIT_MB=2560 --setenv=CRCAT_IDS_FILE=$HOME/crcat-ids \
     /bin/bash octave/tools/sameset_catalog.sh octave/Catalogs/ABaseCatalog.json 1 623 10 21600 $HOME/crcat-ssout'
   ```

   Start the per-host guard as well (section "Memory safety").

   The first step of each unit builds the catalog's binary cache (about
   12 min, once per host, in `~/.cache/crcat-octave`).

4. Fill the remaining CPUs with a second unit `crcat-ss2` working the same
   list in reverse (`tac ~/crcat-ids > ~/crcat-ids-rev`), fewer jobs, the
   same output directory. Ids with existing output are skipped and writes
   are atomic, so the two units meet in the middle. Near the meeting point
   both may start the same Id; this wastes a little time and overwrites that
   Id's log, but not its result.

5. Monitor from the coordinating machine:

   ```sh
   octave/tools/fleet_monitor.sh crcat-ss '$HOME/crcat-ssout' host1 host2 local >> ~/crcat-fleet.log &
   ```

## Collecting and rerunning

```sh
D=octave/catalog_build/sameset_ABaseCatalog; mkdir -p $D
for h in host1 host2; do rsync -a -e 'ssh -o BatchMode=yes' "$h:crcat-ssout/*.json" $D/; done
```

Check every result's `status` and `message` before assembling. A `.fail`
marker or `"status":"error"` means rerun. Typical causes:

- `timeout`: raise the per-Id limit (6 h for the 63-member group).
- `memory`, `readblock ... errno=12`, `MemoryError`, `element number 1
  undefined in return list`: most likely a SymPy reply exceeded the
  per-process limit (the IPC then fails; confirmed for `errno=12`). Rerun
  alone with `CRCAT_MEM_LIMIT_MB=8192` in a unit with `MemoryMax=17G`.
- Error messages end with the failing function and line (`ProbeSameSet`).

A `.fail` written right after a unit starts with exit code 1 is a startup
failure (e.g. OpenBLAS): check the log, fix, delete the marker. A unit
restarted on an Id still running elsewhere overwrites its log, so the
log's last lines may belong to the other run.

Then assemble with the results (rejects results from a changed flagSig
group) and commit:

```sh
octave-cli --no-init-file --quiet --eval "addpath('octave','octave/tools'); octave_startup(pwd); assemble_catalog('base','octave/catalog_build/base','octave/Catalogs/ABaseCatalog.json','octave/catalog_build/sameset_ABaseCatalog');"
```

## Pitfalls seen

- `systemctl --user reset-failed UNIT` before reusing a unit name.
- Stopping a service does not stop `systemd-run --scope` units it started;
  kill processes tagged `CRCAT_JOB_TAG` (see `/proc/*/environ`).
- Entry regeneration under full load can return bulkier or single-branch
  forms (solver time limits fall through); keep verified entries.
- Never pass name patterns to `pkill`/`killall` on shared hosts.
- After every launch, check one job's real settings:
  `tr '\0' '\n' < /proc/PID/environ | grep -E 'CRCAT|OPENBLAS'` and
  `grep 'address space' /proc/PID/limits`. A templated launch command once
  rewrote `CRCAT_MEM_LIMIT_MB` into another name, so jobs silently ran
  with the 4096 MB default.
- Do not lower running jobs' limits with `prlimit --as` to fit a unit cap.
  Re-applying `VmSize + 512 MB` every poll ratcheted the limits down and
  caused most of the SymPy `MemoryError`s and the follow-on
  `A(..,I,..) = []: index out of bounds` errors (a failed numeric case is
  dropped in `CRComp.Eval`). Use the guard instead. Non-root users cannot
  raise a lowered hard limit again.
- Some Ids need more than 6 h (larger flagSig groups); the rerun pass uses
  86400 s.
- Rerun pass while other units still run: use a separate output directory
  (a unit skips Ids whose `.json` exists, including `"status":"error"`
  ones). To stop a running unit from starting Ids handed to another host,
  write placeholder files `NNNN.json` with `"status":"delegated"` into its
  output directory, and never collect those.
