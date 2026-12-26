# GNU Octave standalone port: status and handoff

Read this first when resuming the port. Keep it current with each commit.
How the port was done (agents, instructions, what worked and what failed):
[HOW_IT_WAS_DONE.md](HOW_IT_WAS_DONE.md).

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
  In the initial run, entries 1–125 all ran: 98 had synthesis equations
  and 27 found none. Later comparison results are below.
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
- `CRFit` under Octave picks the normalized coefficient by 2-norm condition
  number and solves the (badly conditioned) normal equations in mpmath at
  `digits()` digits (`SolveMP`), matching MATLAB's `vpa` path. The system is
  singular when its diagonally scaled condition number reaches 10^digits().
  `CRFitTest`: 23/23 (test 7 fails in MATLAB R2025a). `CRFitAuto` hairpin S21
  matches MATLAB (67 digits, 40 terms, RMS 7.4968e-9, about 10 s).
  `CREval` evaluates sym coefficients in mpmath at their own precision.
- **5-element timeouts fixed** (pending confirmation by the full run):
  - `Zeros`/`Poles` used `solve(poly, s)`. For cubic/quartic factors SymPy
    builds closed-form roots with Piecewise and simplifies them for hours.
    `CRRoots` factors the polynomial, solves factors up to degree 2, and keeps
    `root(poly(z), z, k)` placeholders otherwise, as MATLAB does. XIII-3 (122)
    now fills in about 40 s.
  - `CRSolve` under Octave calls SymPy directly with a time-limited cascade:
    `solve`, then `nonlinsolve`, then `solve(manual=True)`, each limited to
    `CRCAT_SOLVE_TIMEOUT` s (default 60) via SIGALRM. SIGALRM is blocked in
    the mask inherited from Octave, so it is unblocked first. Fallback
    candidates can be spurious; `SetSynthEqn` keeps only those that re-fit
    with RMS < 1e-10.
- **Solver gap and Giac fallback (before resultant elimination).** On the first ~311 entries, 279 matched
  MATLAB and 32 differed. About 30 of the differences (ids 156–292, families
  XXI–XXVII) had 0 synthesis rows where MATLAB finds 1–2: no SymPy method
  solves the system even with 600 s (e.g. 156 XXI-1, which MATLAB solves in
  about 50 s). Linear/quadratic elimination and lex Gröbner bases in SymPy
  also failed. Giac, an open-source (GPL) CAS, solves 156 and returns
  MATLAB's 2 solutions in about 6 min. `CRSolve` now tries Giac last when
  `CRCAT_GIAC` names a Giac executable (`CRCAT_GIAC_TIMEOUT`, default 1800 s).
  Giac is needed only to generate the catalog, which is committed, so users
  need only Octave + Symbolic. Used here: `pip install passagemath-giac` in a
  venv, which ships a standalone binary at
  `<venv>/lib/python3.X/site-packages/sage_wheels/bin/giac`. Distribution
  packages (`giac`, `xcas`) should also work but are untested.
- **Resultant elimination (`366e80c`).** The Octave solver now also tries
  polynomial elimination with closed-form roots; `CRSimplify` bounds symbolic
  simplification, and `AltCalcXXIX_5` now uses `CRSolve` under Octave.
  On 2026-12-25, entry 156 regenerated without Giac in 90.6 s and produced
  two synthesis rows, matching the optional MATLAB reference. All 299
  available base checkpoints match that reference by flag signature and
  synthesis row count; this is not a full numerical comparison. Regenerated
  entries 141, 143, and 154 each have one synthesis row, as expected after
  deduplication.
- **Entry 331 (XXIX-5).** The Symbolic bridge spent minutes pretty-printing
  the original radical matrix for transport. The new Octave path uses the
  linear remainder of two polynomials to get a compact rational expression,
  then applies the full-response check. If the compact candidate does not
  pass that check, generation still tries the original Octave solve path.
  Generation without Giac passed in 57.4 s, with one synthesis row matching
  the reference. The Octave regression also recovered known element values
  from numerical nodal responses with distinct and equal inductances.
  The rational formula assumes a nonzero linear remainder coefficient;
  these tests are not an exhaustive singular-case analysis.
- **Duplicate rows fixed.** `SetSynthEqn` deduplicated with an absolute
  RMS < 1e-10 on element values that are only accurate to about 1e-9, so
  equal solutions were kept twice (ids 141, 143, 154, 160; a fresh MATLAB run
  also gives 2 rows for 154, while the shipped catalog has 1). It now uses a
  relative tolerance of 1e-7. Entries generated before commit 951c4df must be
  rechecked (compare: Octave rows > MATLAB rows) and regenerated.
- After the `SolveMP` fix, the 19 entries that disagreed with MATLAB were
  regenerated and all matched. The subsequent comparison is noted above.
- **SameSet works under Octave.** `SameSymConv` is ported (uses `CRSolve`).
  `SameSet`'s per-Id body is now `SameSetOne`; the public `ProbeSameSet` and
  `octave/tools/sameset_catalog.sh` run it per base Id, in parallel and
  resumable. On the partial catalog, base Ids 12, 15, and 30 give exactly the
  MATLAB catalog's transform codes and solution counts.
  - Source fix: when the target Id had no synthesis equations, `SameSet` set
    `Nil` and then fell through to the no-fit branch, overwriting it with
    `NoXfrm`. The shipped MATLAB catalog has `Nil`, as the code comment
    intends; `Nil` is now kept.
  - SameSet must run on the full base catalog, since each base Id is compared
    with every Id sharing its flagSig. `assemble_catalog` rejects stale SameSet
    results (flagSig group changed).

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

SameSet (after all entries are generated and assembled to JSON):

```sh
octave/tools/sameset_catalog.sh octave/Catalogs/ABaseCatalog.json 1 623 12 7200   # -> octave/catalog_build/sameset_ABaseCatalog/NNNN.json
octave-cli --no-init-file --quiet --eval "addpath('octave','octave/tools'); octave_startup(pwd); assemble_catalog('base','octave/catalog_build/base','octave/Catalogs/ABaseCatalog.json','octave/catalog_build/sameset_ABaseCatalog');"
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
| multi-var multi-solution `solve` returns a cell array of structs | `CRSolve`: rows = solutions, columns = vars | Fixed in `SetSynthEqn` and `SameSymConv` (row order may differ from MATLAB) |
| `resize(A,m)` gives m×m in Octave | `A(1:m,:)` | Fixed (`SetSynthEqn`) |
| `pycall_sympy__` multi-line code | pass a cellstr, one line per cell; tuple returns are multiple outputs | — |
| `sp.Matrix(r,c,list)` fills row-major; encoded values are column-major | build `sp.Matrix(c,r,list).T` | Fixed (`import_plain_batch`, with `%!test`) |
| sym objects are slow to rebuild from strings | batch with one SymPy call; native `save -binary` of syms is fast | Used in loader cache |
| `solve(poly, s)` for degree 3/4: huge closed forms, hours in `simplify` | `CRRoots`: factor; `root(...)` placeholders above degree 2 | Fixed (`Zeros`/`Poles`) |
| `solve` on some 5-element systems never finishes | `CRSolve` cascade with SIGALRM limits (unblock SIGALRM first) | Fixed |
| SymPy's general solvers miss some 5-element synthesis systems | resultant elimination and optional Giac fallback in `CRSolve` (`CRCAT_GIAC`) | Entry 156 verified without Giac; remaining entries unverified |
| `solve(...,'MaxDegree',4)` unsupported | Compact rational synthesis in `AltCalcXXIX_5`; original Octave solve as fallback | Entry 331 generated and tested |
| `vpa`/`digits` precision not available to Octave CRFit (double normal equations too ill-conditioned) | build and solve normal equations in mpmath via `pycall_sympy__` | Fixed (`CRFit` `SolveMP`, `CREval` `EvalMP`) |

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

1. Resume base generation in small batches. The eight-worker run did not
   survive the VS Code shutdown; the cause of the process group's memory
   growth was not isolated. Do not restart it at that concurrency. On a
   Linux host with a systemd user manager, this is the bounded configuration
   used for the entry 156 check (use a fresh output directory to rerun):

   ```sh
   systemd-run --user --scope --quiet -p MemoryMax=6G -p MemorySwapMax=0 -p CPUQuota=100% -- \
     env OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 CRCAT_SOLVE_TIMEOUT=30 CRCAT_GIAC= \
     octave/tools/generate_catalog.sh 156 156 1 360 base octave/catalog_build/check-156
   ```

   Run missing IDs into the base directory in bounded batches. Compare with
   MATLAB only when the optional reference is available. The previous
   comparison used local, untracked `/tmp/compare.py` and
   `/tmp/matref/base_ref.json`; neither is needed to generate the catalog.
2. Investigate missing synthesis branches. Entry 157 (XXI-2) produced one
   Octave row, while a fresh MATLAB run also confirmed the two reference
   rows. The unverified Octave result is under the ignored base `logs/`
   directory, not in the assembler's input. Entry 351 also produced one
   row against two in the saved reference; it still needs a fresh check.
   The 2026-12-25 remote batches show the same loss for 350, 353, 355, 357
   (1 row vs 2), 427 (1 vs 3), and 428 (1 vs 4).
   **Cause found:** Octave's `sym(double)` uses a short rational
   approximation (4.0185432995603225 -> 3034/755), so `CRComp.Eval`
   rejected valid solutions with non-decimal element values (fit error
   1.4e-8 > 1e-10). `CRSymNum` now converts exactly (`sym(x,'f')`) at every
   `subs` of numeric values; entry 157 then gives MATLAB's two rows.
   Entries 427, 428, and 351 are correct with one row: MATLAB's extra rows
   give identical element values (duplicates kept by MATLAB's absolute
   tolerance), so the row-count comparison must allow this.
   **Second cause found (2026-12-25):** `SetSynthEqn` fitted to a double
   `Y`; its rounding, amplified by the badly conditioned normal equations,
   limits fitted element values to about 1e-8 (MATLAB's `CRFit` does the
   same for entry 576), so valid solutions failed the 1e-10 check. Under
   Octave the fit now uses `CRComp.Eval(Freq,true)` (vpa `Y`) and
   `SolveMP` reads it at full precision; entry 576 then gives MATLAB's row.
   The shipped catalog's `testEL` values are historical (`SetSynthEqn`
   keeps an existing `testEL`), so Octave's `FindSensEL` result, which
   follows the code, differs for most entries; only the synthesis test
   point depends on it.
   **Final base entries (2026-12-25):** all 623 generated; every flagSig
   matches MATLAB and 591 have MATLAB's row count. The other 32:
   - 401, 473: one row where MATLAB has none; 547: two rows, of which row 2
     was removed because it recovers the element values in 0 of 5 random
     draws (row 1: 5 of 5; see the entry's `message`).
   - No synthesis equations (`symEL` empty, as for 132 MATLAB entries):
     527, 562, 579, 588, 589, 616 (synthesis returned no row; for 562 see
     below); 342, 369 (3 h / 1 h timeouts) and 574 (its single row is one
     Cardano branch, 1 of 5 draws) are `CRCAT_SKIP_SYNTH=1` placeholders.
   - Fewer rows than MATLAB, Octave rows verified: 212, 248, 329, 351, 359,
     368, 374, 402, 427, 428, 440, 456, 505, 532, 593 (MATLAB's extra rows
     give the same element values at `testEL`), and 360, 376, 392, 582,
     612 (MATLAB has one more distinct solution; 612 has 2 of MATLAB's 4
     rows, which are 2 distinct). 582's row recovers the elements in 4 of 5
     draws.
   For 562 the cascade's `_elim` finds both solutions (about 130 s) but
   returns 300k-character radical expressions (MATLAB's are about 1k); the
   transfer to Octave exceeds the per-process limit. Plain SymPy `solve`
   (with or without `a0 = 1`, on numerators) and a lex Groebner basis each
   run over 15 min without a result.
   A regeneration of 333 tracked entries with the vpa fix under full fleet
   load matched 275 exactly; the rest differ in form only (`root()`
   placeholders for zeros/poles), except 12 whose `symEL` came out as a
   bulkier, sometimes single-branch form (e.g. 127, 163), probably because
   the solver cascade's time limits fell through under load. The tracked
   (MATLAB-verified) entries were kept.
3. Assemble the base JSON catalog, run `sameset_catalog.sh` on it, assemble again
   with the SameSet results, and commit `octave/Catalogs/ABaseCatalog.json`.
   Assembling 601 entries takes about 20 min. The first load of a JSON
   catalog builds a binary cache (~12 min for the base catalog after
   chunking the import; the symbolic package parses each reply in
   superlinear time); later loads take seconds, and `sameset_catalog.sh`
   builds the cache once before its parallel jobs. SameSet time per Id
   ranges from seconds to over 30 min for large flagSig groups (Id 400's
   group has 63 members). Ids 1, 50 and 200 match MATLAB's `sameId`
   (200 lacks only 358, not yet in the catalog). A full run on a
   preliminary 601-entry catalog was started 2026-12-25 in a separate
   worktree; `assemble_catalog` rejects SameSet results whose group has
   changed since, so only those groups need rerunning.
   **That run was discarded:** until `c0ecf2d`, `import_plain_batch`
   loaded every sym matrix with more than one row and column in the wrong
   (row-major) order, so the 65 multi-row `symEL` entries were scrambled in
   every loaded or assembled catalog and in loaded test fixtures, and
   SameSet fitted with wrong synthesis equations. Entry files were never
   affected (generation starts from an empty catalog). The binary cache key
   now includes a loader version (`aLoader` in `load_catalog_json.m`).
   **Final SameSet (2026-12-26): plain-SymPy substitution, not `solve`.**
   The four-host Octave run ([FLEET.md](FLEET.md)) gave 477 Ids `ok` and
   was then stopped: a review found its remaining failures came from code
   bugs (an unbounded `simplify` in `SameSymConv`, a double-precision `Y`
   in `SameSetOne`, the all-rows fit test, `CRComp.Eval` row deletion)
   and that `solve` is not needed. These are fixed in the source. A
   transform i -> j (same flagSig, same `symC`) is `symEL` of j with its
   coefficient symbols replaced by i's coefficients (`aK`/`bK` = the
   coefficient of s^K in `symA`/`symB` of i), so the remaining work was
   done with SymPy alone:
   - Kept the 477 `ok` fleet files, except for the pairs the review
     flagged (`EqnNotFound`/`NoXfrm` although the target fits exactly);
     those, and all pairs of the 146 Ids without a result, were rebuilt.
   - Pair codes follow `SameSetOne`: `Nil` (target has no `symEL`),
     `NoXfrm` (no exact fit), `Trivial` (any fitted value at `testEL`
     beyond 1e10 or below 1e-10), the base `symVn` for i == j, otherwise
     the substituted rows that are exact at two points (`testEL` and a
     random point, 60 digits); a row with a constant element gives
     `EqnNotFound`, as in `SameSymConv`. Where these numeric classes
     disagreed (a singular point, or fit at one point only), the patched
     `SameSetOne` fit test decided (`octave/tools/sameset_fitprobe.m`,
     160 pairs, including 30 controls that all reproduced).
   - Transforms are tidied (rational parts factored, 10 s limit per
     element, kept only if exact at a rational point). If still longer
     than 20,000 characters (665 of 2,906), the entry is the marker
     `'Compose:r1,r2,...'` (rows of the target's `symEL`), which
     `Transformation` composes on demand (`ComposeXfrm`, one SymPy call).
     `TransformMap`, `FindOrder` and `Relationship` treat it as a stored
     transform. Inline, the base catalog would grow by about 70 MB.
   - Every one of the 2,906 rebuilt transforms was checked: each stored
     row reproduces the base coefficients to better than 1e-20 at `testEL`.
   - Against MATLAB's shipped catalog (15,332 pairs): 14,467 agree. Of the
     rest, 515 come from Octave and MATLAB disagreeing on which entries
     have `symEL` (see "Final base entries" above); 240 are transforms
     MATLAB's `solve` did not find (`EqnNotFound`; 55 of them to Id 327,
     including the five pairs `SameSymConv` skips); 40 MATLAB transforms
     are `NoXfrm` here because Octave's equivalent `symEL` of the target
     is 0/0 at the base coefficients (targets 550, 557, 566 and similar;
     MATLAB's `symEL` has another form); the remaining ~70 are
     `Trivial`/`NoXfrm` swaps at singular points or kept fleet results.
   - The scripts are in [tools/sameset_py/](tools/sameset_py/README.md),
     made runnable from scratch; intermediate data is not tracked.
   Done: `ABaseCatalog.json` assembled with SameSet and committed
   (`204ab93`); `CRCatTest` 16/16 passes.
4. Custom catalog: done. `octave/Catalogs/ACustomCatalog.json`, 8 entries
   (entry 8 took 31 min), flagSig, rows and SameSet groups (1-5, 6-7, 8)
   match MATLAB.
   **Default catalog: done (2026-12-26).** `CRCat('default')` (base +
   custom, `Append` -> `SameSet` with Octave `solve` for the new pairs)
   wrote `octave/Catalogs/ADefaultCatalog.json` in 73 min (4.4 GB peak;
   run in a systemd user unit with `MemoryMax=17G` and `ulimit -v 8 GiB`).
   The first build left six pairs `EqnNotFound` (625-628 -> 239/413,
   630 -> 15), exactly the pairs MATLAB's catalog has as `EqnNotFound`;
   substitution gives short, exact transforms for all six (response error
   2e-16). `SameSetOne` therefore now falls back to `SameCompose`
   (substitution through `ComposeXfrm`, rejected if any element is
   constant, `Compose` marker above 20,000 characters) when `solve`
   finds nothing for an exact fit; the catalog was rebuilt with it and has
   no `EqnNotFound` custom pairs. Other differences from MATLAB's custom
   rows: Octave finds transforms 624 -> 239/413/500/624-628 and
   631 -> 169/334 (MATLAB `NoXfrm`), and gives `Nil` for 629/630 -> 78 etc.
   and 631 -> 369 (no `symEL` in Octave's base entry; see "Final base
   entries"). Every stored transform from or to a custom entry (51) was
   checked by `CRComp.Transform` and `Eval` (relative error below 1e-8).
   This found an upstream bug: `Transformation` returned `fromVar = symV`,
   which omits fixed elements, so `Transform` failed from any fixed-element
   entry (MATLAB too: "Sizes of second and third arguments must match"
   for 625 -> 500). It now returns `symVn`.
5. Test fixtures: `CRTestData` reads/writes JSON under Octave (converted
   from the shipped `.mat`; `ACustomCatalogForTest.json` from Octave's
   custom catalog). `CRCompTest` and `CRFitAutoTest` pass; `CRCatTest` to
   be rerun on the final base catalog. README still to update.
   `CRCatTest` 08 (`SameSymConv(100,39)`) gives MATLAB's two solutions in
   the other row order (checked numerically). Tests 08 and 15 therefore
   use `CRTestData('isequal',A,B)`: plain `isequal` under MATLAB; under
   Octave, sym arrays are compared at random rational points with rows
   matched as sets (it rejects swapped columns or changed values).

### Resuming the distributed batches

The 2026-12-25 workers use separate detached worktrees pinned to `1c66052`
for IDs unaffected by the XXIX-5 change. Assigned ranges are 338–345 then
354–383, 346–353 then 384–413, and 414–443. Each worker runs at most two
catalog processes with an 8 GiB group memory cap, no swap, and 600 s per
entry. Two groups (338–345 and 414–443) hit their own memory limits.
The recovery units `crcat-isolated-338-383.service` (after 354–383) and
`crcat-isolated-414-443.service` run one entry at a time, each in a
separate systemd scope with a 6 GiB memory cap, no swap, one CPU, and a
360 s time limit. A failed scope does not stop the remaining entries.
Follow-up and recovery units are bounded to three hours. Use the
`crcat-catalog-FIRST-LAST.service` user journal on the worker to check
completion (or the isolated unit's journal after recovery); outputs
remain in its `octave/catalog_build/base/`. Do not
switch revisions in a running worktree. Compare outputs before importing;
leave mismatches and failure markers out of the assembled inputs.

Memory safety: every 2026-12-25 kill on the three worker hosts was the kernel
enforcing the job's own cgroup cap (`CONSTRAINT_MEMCG`); each host still had
more than 50 GiB available, and no system-wide or `systemd-oomd` kill
occurred. Those cgroup kills still raise desktop notifications, so
`generate_catalog.sh` now sets a per-process virtual-memory limit
(`CRCAT_MEM_LIMIT_MB`, default 4096). A runaway entry then fails its own
allocation and is recorded with status `memory`. Keep a larger cgroup cap
(above `JOBS * 2 * CRCAT_MEM_LIMIT_MB`) only as a backstop. Stopping a
service does not stop the separate `systemd-run --scope` units it started;
kill tagged processes (`CRCAT_JOB_TAG` in `/proc/*/environ`) afterwards.
On shared machines use `octave/tools/run_guarded.sh TIMEOUT ID...`
instead: one entry at a time, the per-process limit, and a 5 s watchdog
(log in `logs/guard.log`) that stops the run when MemAvailable falls below
`CRCAT_MIN_AVAIL_MB` (default 16384) or memory pressure rises, before the
OS acts. A tripped entry gets a `guard` failure marker.

Fleet runs used user units `crcat-g0`…`gN` on four 16–20 CPU, 60 GiB hosts
(one CPU each, guard floor 16 GiB; 20 GiB on the desktop), each running `run_guarded.sh` over
a share of IDs balanced by earlier runtimes. The runs at `aff9307` (900 s,
then 3600 s for timeouts) had no OOM events or guard trips. The run started
2026-12-25 12:30 at `573cba5` first reruns the open IDs above into `base/`,
then regenerates every tracked entry into `octave/catalog_build/regen/` to
confirm the vpa fit change leaves verified entries unchanged. Collect
untracked JSON files from each worktree, compare with the reference, and
import matches. Row counts below the reference are acceptable only when
MATLAB's extra rows evaluate to identical element values (as for 351, 427,
428) or cannot be evaluated at its test point.

**Unit cap rule:** the per-process limit applies to Octave and to its SymPy
child separately, so a unit's `MemoryMax` must exceed
`2 * CRCAT_MEM_LIMIT_MB` for each concurrent job (17 GiB for one job at
8 GiB). On 2026-12-25 a 10 GiB unit running an 8 GiB-limit entry (358) was
killed by its own cgroup cap; running units were raised live with
`systemctl --user set-property --runtime crcat-gK MemoryMax=17G`.

To rerun the entry 331 regression from the repository root:

```sh
CRCAT_GIAC= octave-cli --no-init-file --quiet --eval \
  "addpath('octave','octave/tools'); octave_startup(pwd); sym(1); assert(test('generate_entries','verbose'));"
```

## Possible future path: a native Python port

Discussed 2026-12-24 as an option, not a decision. The Octave port continues.

- **Why consider it.** Octave's Symbolic package already delegates all symbolic
  work to SymPy, and `CRFit` now uses mpmath, so the hard math already runs in
  Python. Most Octave porting effort goes to Octave-specific quirks (classdef
  dispatch, Symbolic API differences, Octave-to-Python call overhead), which
  helpers such as `CRNumDen`, `CRSolve`, and `CRSymHas` exist only to work
  around. Python has a larger open-source and RF audience (numpy, scikit-rf),
  standard packaging (`pip`), testing (pytest), and CI.
- **Cost.** About 12,300 lines of MATLAB in 27 files, mostly `@CRCat/CRCat.m`
  (~6,200), `CRComp.m`, `SnP.m`, `CRFit.m`, and `CRFitAuto.m`. Rough estimate:
  4–6 weeks for a faithful, validated port, versus 1–2 weeks to finish the
  Octave port.
- **What carries over.** The JSON catalog format and generated entries (their
  expressions are SymPy strings); the resumable per-entry generator design; the
  MATLAB reference comparison; the lessons in this document. Touchstone I/O
  could use scikit-rf or a port of `SnP`.
- **Trade-offs.** Octave keeps one codebase that also runs in MATLAB, so
  upstream MATLAB changes and existing user scripts keep working. Python would
  be a separate codebase with a different API (0-based indexing, Python style).
- **Middle path.** Finish the Octave catalog generation, then build a Python
  package that reads the same JSON catalogs, so both share one catalog format.
  Keep the catalog JSON schema stable for this reason.

## Log

- 2026-12-24: Investigated status; two expert reviews; fixed classdef object-array
  dispatch in `CRComp`, Ω character, `SnP` empty-filename check, sym `ismember`,
  sym `arrayfun` flag signatures.
- Rational normalization, solve/has helpers, `FillOneId`/`ProbeFill`; Octave-only
  synthesis for entries 1–20 verified. Resumable generator and assembler;
  batched JSON import; JSON as the single Octave catalog format; load cache.
- Octave `CRFit` solves normal equations in mpmath (`SolveMP`): IV-9 now
  synthesizes; `CRFitTest` 22/23. Documented a possible future Python port.
- Regenerated the 19 MATLAB mismatches: 18 now match. Ported `SameSymConv`.
- All 19 MATLAB mismatches fixed. `SameSet` split into `SameSetOne`; added
  `ProbeSameSet`, `sameset_catalog.sh`, and SameSet overlay in
  `assemble_catalog`. Kept `Nil` for targets without synthesis (source fix).
- `CRFit`: mpmath norm selection and scaled-condition singularity test
  (`CRFitTest` 23/23, hairpin matches MATLAB). 5-element timeouts traced to
  `Zeros`/`Poles` closed-form roots (`CRRoots`) and unbounded `solve`
  (`CRSolve` cascade). Generation restarted.
- Relative dedup tolerance in `SetSynthEqn`. SymPy cannot solve about 30
  5-element systems; added optional Giac fallback to `CRSolve` (solves 156 with
  MATLAB's 2 solutions). Generation restarted with Giac.
- 2026-12-25: `CRSymNum` exact numeric `subs`; guarded fleet generation
  (`run_guarded.sh`); vpa `Y` for the synthesis fit check. 601 of 623 base
  entries verified and committed. Chunked JSON import, SameSet cache
  warm-up and per-process memory cap; full SameSet run started. Custom
  catalog generated: entries 1–7 match MATLAB's flagSig and row counts.
- 2026-12-26: base SameSet finished by plain-SymPy substitution and
  verified (`204ab93`); `Compose` markers for long transforms. Default
  catalog built with `CRCat('default')`; `SameSetOne` falls back to
  substitution (`SameCompose`) when `solve` misses a transform.
