# SameSet by substitution (plain Python and SymPy)

The scripts that produced the SameSet transforms in
`octave/Catalogs/ABaseCatalog.json` (2026-12-26). They are kept as used. Only
the input paths were made relative, and the earlier fleet results made
optional. See "Final SameSet" in [PORT_STATUS.md](../../PORT_STATUS.md) for
the method and results, and [HOW_IT_WAS_DONE.md](../../HOW_IT_WAS_DONE.md)
for the history.

The transform i -> j (same flagSig, same `symC`) is `symEL` of j with each
coefficient symbol `aK`/`bK` replaced by the coefficient of s^K in `symA`/`symB`
of i. No `solve` is needed. Pair codes follow `SameSetOne`.

## Requirements

Python 3 with SymPy (validated with Python 3.14 and SymPy 1.14) and
GNU Octave for the probe step. The inputs are the per-entry files in
`octave/catalog_build/base/`.

## Steps

Run in an empty scratch folder (outputs are written to the current folder);
`T` is this folder:

```sh
T=/path/to/CRCat-Octave/octave/tools/sameset_py
export PYTHONPATH=$T
python3 $T/numcheck.py       # num.pkl: every pair at 60 digits, two points (seconds)
python3 $T/classify.py       # cls.pkl, probe_pairs.txt (pairs it cannot decide)
python3 $T/stage1_subst.py   # raw.pkl: substituted rows for fitting pairs
```

Classify the undecided pairs with the patched `SameSetOne` fit test, without
`solve`. On the first run, `probe_pairs.txt` had about 1,000 pairs. Split it
into a few files and run one Octave per file under a memory limit, from the
repository root:

```sh
ulimit -v $((8192*1024))
octave-cli --no-init-file --quiet --eval "addpath('octave','octave/tools'); octave_startup(pwd); \
  sameset_fitprobe('octave/Catalogs/ABaseCatalog.json','SCRATCH/probe/p0.txt','SCRATCH/probe/o0.txt');"
```

The catalog must be the assembled base catalog (SameSet not needed). Then,
in the scratch folder:

```sh
NPROC=12 python3 $T/stage2_build.py out   # out/NNNN.json SameSet files
python3 $T/verify_out.py                  # every stored row at testEL, 60 digits
python3 $T/compare_ref.py                 # optional: needs same_ref.json (dump_same.m)
```

`stage2_build.py` stops with "undecided pair" if a pair needs the probe
result. Assemble with the results (from the repository root):

```sh
octave-cli --no-init-file --quiet --eval "addpath('octave','octave/tools'); octave_startup(pwd); \
  assemble_catalog('base','octave/catalog_build/base','octave/Catalogs/ABaseCatalog.json','SCRATCH/out');"
```

## Optional inputs

- `SAMESET_FLEET_DIR`: earlier Octave SameSet results, laid out as
  `DIR/<host>/ssbase/NNNN.json`. Ids with an `ok` file are kept, and only their
  pairs listed in `recheck.json` are rebuilt. Without it, every Id is built.
- `recheck.json`: the pairs of those results to rebuild. Keys are
  `eqnnotfound_but_fits`, `noxfrm_but_fits` and
  `matlab_sym_octave_noxfrm_numeric_unclear`. It came from an independent
  review that compared them with `numcheck.py` and MATLAB.
- `same_ref.json`: MATLAB's `symSame` codes, from `dump_same('same_ref.json')`
  in MATLAB, run from the repository root.

## Other files

- `verify_default.m`: loads `CRCat('default')` and checks every stored
  transform from or to a custom entry with `CRComp.Transform` and `Eval`.
- `../sameset_fitprobe.m`: the probe used above.

## Notes

- Python 3.14 does not use `fork` by default. The scripts use
  `get_context('fork')`, because workers rely on module globals.
- Parse element names with explicit `locals`: SymPy reads `Le` as
  LessThan, and similar names have other built-in meanings.
- Transforms longer than 20,000 characters after tidying are stored as
  `'Compose:r1,r2,...'` markers. `CRCat.Transformation` composes them on
  demand.
