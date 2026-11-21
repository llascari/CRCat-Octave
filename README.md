# CRCat
CRCat: Complex Rational Catalog of all Possible RLC Networks of up to and Including Five Elements

Please go to the very detailed README.pdf Word file in this directory.

## GNU Octave

**Experimental compatibility status (GNU Octave 11.3):**

- The existing fitting and evaluation code has initial Octave-specific numeric
  and cross-platform paths.
- Octave Symbolic package 3.2.2 with SymPy 1.14.0 was used for symbolic
  validation.
- An empty catalog constructs successfully.
- A real 25-entry base catalog exported as JSON loaded successfully through
  `CRCat('base_nock',0)`, including reconstructed symbolic fields.
- `CRFitTest` completed with 20 of 23 cases passing. The remaining cases are
  rank-deficient or ill-conditioned polynomial tests.

This is not yet complete MATLAB/CRCat compatibility:

- The full 623-entry base catalog has not been exported or validated in JSON
  or MAT format.
- Catalog regeneration and synthesis-equation workflows have not been
  validated under Octave.
- MATLAB was used only as an optional, one-time bootstrap for catalog-format
  conversion. It is not a runtime dependency of the Octave compatibility code,
  but a portable catalog export is still required.
- Base/custom/default catalog modes cannot be considered complete until the
  full portable catalog export is available and validated.
- MATLAB and Octave/SymPy behavior can differ in symbolic solving edge cases,
  precision, and solver fallbacks.

GNU Octave 11.3 support uses the Octave Symbolic package backed by SymPy:

```octave
pkg install -forge symbolic
octave --eval "addpath(fullfile(pwd,'octave')); octave_startup(pwd); CRFitTest"
```

If the Symbolic package is already installed:

```octave
octave --eval "addpath(fullfile(pwd,'octave')); octave_startup(pwd); CRCat('empty',0)"
```
