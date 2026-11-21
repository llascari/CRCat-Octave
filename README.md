# CRCat
CRCat: Complex Rational Catalog of all Possible RLC Networks of up to and Including Five Elements

Please go to the very detailed README.pdf Word file in this directory.

## GNU Octave

GNU Octave 11.3 support uses the Octave Symbolic package backed by SymPy:

```octave
pkg install -forge symbolic
octave --eval "addpath(fullfile(pwd,'octave')); octave_startup(pwd); CRFitTest"
```

If the Symbolic package is already installed:

```octave
octave --eval "addpath(fullfile(pwd,'octave')); octave_startup(pwd); CRCat('empty',0)"
```
