#!/usr/bin/env python3
"""Split base Ids into per-host SameSet Id lists.

Usage: fleet_plan.py BUILDDIR OUTDIR HOST:JOBS [HOST:JOBS ...] [--ids FILE]

BUILDDIR holds the generated entries (NNNN.json, see generate_catalog.sh).
The cost of an Id's SameSet is roughly the size of its flagSig group, so Ids
are assigned longest first to the host with the least work per job. Writes
OUTDIR/HOST, one Id per line, for sameset_catalog.sh (CRCAT_IDS_FILE).
--ids limits the plan to the Ids listed in FILE (e.g. reruns).
"""
import collections
import glob
import json
import os
import sys


def main(argv):
    args = [a for a in argv if not a.startswith('--')]
    ids_file = None
    if '--ids' in argv:
        ids_file = argv[argv.index('--ids') + 1]
        args.remove(ids_file)
    builddir, outdir, hosts = args[0], args[1], args[2:]
    sig = {}
    for f in glob.glob(os.path.join(builddir, '[0-9][0-9][0-9][0-9].json')):
        d = json.load(open(f))
        sig[int(os.path.basename(f)[:4])] = json.dumps(d.get('entry', d).get('flagSig'))
    size = collections.Counter(sig.values())
    ids = sorted(sig)
    if ids_file:
        ids = [int(x) for x in open(ids_file).read().split()]
    jobs = {h.split(':')[0]: int(h.split(':')[1]) for h in hosts}
    load = {h: 0.0 for h in jobs}
    plan = {h: [] for h in jobs}
    for i in sorted(ids, key=lambda i: -size[sig[i]]):
        h = min(jobs, key=lambda h: load[h] / jobs[h])
        plan[h].append(i)
        load[h] += size[sig[i]]
    os.makedirs(outdir, exist_ok=True)
    for h in jobs:
        with open(os.path.join(outdir, h), 'w') as f:
            f.write(''.join(f'{i}\n' for i in plan[h]))
        print(f'{h}: {len(plan[h])} Ids, work {load[h]:.0f} ({load[h] / jobs[h]:.0f} per job)')


if __name__ == '__main__':
    main(sys.argv[1:])
