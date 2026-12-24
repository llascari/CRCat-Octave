# GNU Octave standalone port: status and handoff

Read this first when resuming the port. Keep it current with each commit.

## Goal

Run CRCat as a standalone GNU Octave package on open-source tools only
(Octave + Symbolic package + SymPy). MATLAB must not be required at runtime
**or** to bootstrap the catalog. MATLAB may be used only as an optional, one-time
reference for comparison, never as a dependency.

## Environment validated

| Component | Version |
| --- | --- |
| GNU Octave | 11.3.0 |
| Octave Symbolic package | 3.2.2 |
| SymPy | 1.14.0 |

Start Octave from the repository root:

```sh
octave-cli --no-init-file --quiet --eval "addpath(fullfile(pwd,'octave')); octave_startup(pwd); CRFitTest"
```

`--no-init-file` avoids personal `~/.octaverc` packages that shadow built-ins.

## Current state (branch `octave-11-compat`)

- **Catalog generation works with Octave alone.** `CRCat.ProbeFill` and
  `octave/tools/generate_catalog.sh` generate entries from the network
  definitions in the source. Each accepted synthesis solution is checked
  numerically by re-fitting (RMS < 1e-10), as in the MATLAB code.
  Entries 1–125 all ran. 98 have synthesis equations. 27 found none; these
  still have to be compared with the MATLAB reference. 4-element entries
  take minutes to tens of minutes in SymPy `solve`.
- **Portable catalog format**: JSON is the single format under Octave
  (`octave/Catalogs/A{Base,Custom,Default}Catalog.json`, written by `Save`,
  read by `FromCatalogFile`). Loading rebuilds the syms with one batched SymPy
  call (`import_plain_batch`, about 90 s). The result is cached in the user
  cache folder (`~/.cache/crcat-octave`), so later loads take about 2 s.
- Assembled + reloaded catalog: `CRComp.Eval`/`Fit` recover the exact element
  values for ParRL, ParRLC, III-1, and III-9.
- Shipped `@CRCat/Catalogs/*.mat` and `CRCatTestData/*.mat` are MATLAB classdef
  objects and are unusable in Octave. The Octave catalog JSON replaces the
  former. Octave-native test fixtures for the latter are still to do.
- `CRFitTest`: 20/23. Tests 7 and 18 also fail in MATLAB R2025a on this fork
  (inherited). Test 17 fails only in Octave.
- `CRFitAuto` cannot reach high accuracy in Octave: `CRFit` uses double
  precision there, so the `digits()` escalation has no effect. For example,
  hairpin S21 stalls at RMS 7.7e-3 against a 1e-5 target.
- Equivalence/degeneracy (`SameSet`) is not yet run under Octave.

## Generating the catalog (Octave only)

```sh
# From the repository root. Resumable; one process per entry.
octave/tools/generate_catalog.sh FIRST LAST [JOBS] [TIMEOUT_S] [base|custom] [OUTDIR]
octave/tools/generate_catalog.sh 1 623 12 3600 base   # -> octave/catalog_build/base/NNNN.json
```

- `NNNN.json` records `status` (`ok`/`error`), timing, tool versions, and the
  entry in portable form. `NNNN.fail` marks a timeout or crash. Delete the file
  to retry that entry. Logs (`logs/`) are git-ignored.
- Edits to `@CRCat/CRCat.m` affect runs that are in progress, because each
  entry starts a new process. Avoid breaking edits during a run, or run from a
  separate `git worktree`.
- Assemble (definitions come from the source; stale entries are rejected):

```sh
octave-cli --no-init-file --quiet --eval "addpath('octave','octave/tools'); octave_startup(pwd); assemble_catalog('base','octave/catalog_build/base','octave/Catalogs/ABaseCatalog.json');"
```

## Confirmed Octave/Symbolic differences (and fixes)

| Issue | Fix pattern | Status |
| --- | --- | --- |
| `y(1).p = v` (any indexed assignment) turns a classdef variable into an object array; then `y.Method(args)` fails ("called with too many outputs" / indexing) | Avoid indexed assignment on the caller's variable; assign through a handle copy `a = y(i); a.p = v`, or call `Method(y,args)` | Fixed in `CRComp` constructor |
| `char(937)` (Ω) out of range: Octave chars are bytes | `char([206 169])` (UTF-8) under Octave | Fixed (`CRCat.Units`, `CRComp.OhmChar`) |
| `theFileName == ""` errors | `isempty(char(theFileName))` | Fixed (`SnP.Get`) |
| `ismember` on sym arrays throws Python TypeError | compare `char` names | Fixed (`SetSymAB`) |
| `arrayfun` over a sym vector calls once with the whole vector | iterate indices `arrayfun(@(i) f(v(i)),1:numel(v))` | Fixed (flag signatures in `FinishCatFill`) |
| `numden` of nested rational leaves `1/s` | `CRNumDen`: SymPy `cancel(together(Y))`, then expand | Fixed |
| `has(vec, vec)` compares element-wise | `CRSymHas` (MATLAB semantics) | Fixed (`CRComp.Fit`, `SetSynthEqn`) |
| multi-var multi-solution `solve` returns a cell array of structs | `CRSolve`: rows = solutions, columns = vars | Fixed in `SetSynthEqn`; open in `SameSymConv` |
| `resize(A,m)` gives m×m in Octave | `A(1:m,:)` | Fixed (`SetSynthEqn`) |
| `pycall_sympy__` multi-line code | pass a cellstr, one line per cell; tuple returns are multiple outputs | — |
| sym objects are slow to rebuild from strings | batch with one SymPy call; native `save -binary` of syms is fast | Used in loader cache |
| `solve(...,'MaxDegree',4)` unsupported | SymPy-specific path | Open (`AltCalcXXIX_5`) |
| `vpa`/`digits` precision escalation not used in Octave CRFit | variable-precision or better-conditioned numeric solve | Open (`CRFit`, `CRFitAuto`) |

## Plan (milestones, in order)

Merged from two independent expert reviews (2026-12-24).

1. **Hermetic baseline.** Clean startup, repeatable test totals, Touchstone
   loading, units. *Gate:* `CRFitTest` totals reproducible; inherited failures
   7/18 documented separately from Octave-only 17. (Mostly done.)
2. **Symbolic adapter helpers** (rational normalization, coefficient order,
   membership/`has`, `solve` result normalization). *Gate:* R, L, C and all six
   two-element networks pass exact identities and numeric checks.
3. **Topology + admittance for all 623 entries without synthesis.** *Gate:* stable
   names/order; signatures; symbolic admittance equals `CRComp.Nodal` numeric
   nodal analysis across several element sets and frequencies.
4. **Numeric `CRComp.Eval`/`Fit` correctness.** Validate `double(subs(...))`,
   fixed elements, multiple solution branches. *Gate:* synthetic networks recover
   element values.
5. **Incremental synthesis.** Two/three elements, then representative 5-element
   networks. Explicit status for unsupported or timed-out entries; never treat a
   timeout as "no solution".
6. **Portable catalog generated by Octave**, committed. One authoritative format
   (today load prefers JSON while save writes MAT, which can conflict). Version
   schema, provenance, per-stage status, resumable checkpoints.
7. **Roots, equivalence transforms (`SameSet`), CRFitAuto precision, and package
   acceptance** on a clean machine.

Cheaper path suggested by review: ship topologies/admittances first and compute
synthesis/transforms lazily or progressively, committing Octave-generated caches.

## Continue here

1. Let the full generation run finish. Then compare it with the MATLAB reference
   (`/tmp/matref/base_ref.json`, from the shipped MAT catalog using MATLAB
   once). Check which "no synthesis" entries are real, and whether the
   solutions agree.
2. Fix the remaining "no synthesis" and timeout cases. Candidates: `SetBestTestEL`/
   `CRFit` conditioning, solver strategy, `AltCalc*` (`'MaxDegree'` unsupported).
3. Port `SameSet`/`SameSymConv` (solve normalization), then generate the custom
   catalog, assemble base/custom/default JSON, and commit them.
4. Octave-native test fixtures; CRFitAuto precision; README.

## Log

- 2026-12-24: Investigated status; two expert reviews; fixed classdef object-array
  dispatch in `CRComp`, Ω character, `SnP` empty-filename check, sym `ismember`,
  sym `arrayfun` flag signatures.
- Rational normalization, solve/has helpers, `FillOneId`/`ProbeFill`; Octave-only
  synthesis for entries 1–20 verified. Resumable generator and assembler;
  batched JSON import; JSON as the single Octave catalog format; load cache.
