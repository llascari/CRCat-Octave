"""SameSet in plain SymPy, stage 2: build CRCat-Octave-SameSet-1 files.

Inputs (this folder): num.pkl/cls.pkl (numcheck.py, classify.py), raw.pkl
(stage1_subst.py), recheck.json, probe/o*.txt (sameset_fitprobe.m: patched
SameSetOne classification of the pairs numcheck could not decide).

For Ids with a status ok fleet file, only the recheck pairs are replaced.
Missing Ids are built pair by pair following SameSetOne/SameSymConv:
Nil (no symEL), NoXfrm (no fit), Trivial (extreme fit values), symVn for
i == j, otherwise the transform by substitution. A transform with any
element free of variables is EqnNotFound, as SameSymConv rejects it.

Transforms whose tidied text exceeds LIMIT characters are stored as the
marker 'Compose:r1,r2,...' (1-based valid rows of symEL of the target),
which CRCat.Transformation composes on demand.
"""
import json, glob, pickle, signal, time, random, sys, os
import sympy as sp
from multiprocessing import Pool
from numcheck import ent, L, names
from stage1_subst import ok_results, good_rows, coeffs

LIMIT = 20000
TIDY_SEC = 10
OUT = sys.argv[1] if len(sys.argv) > 1 else 'sameset_out'
TOOLS = 'Python %s, SymPy %s (stage2_build.py, substitution)' % (sys.version.split()[0], sp.__version__)


class TO(BaseException):
    pass


def _alarm(*a):
    raise TO()


def parse(t):
    return sp.sympify(t, locals=names([t]))


def tidy(e):
    if e.is_Atom:
        return e
    if e.is_rational_function():
        return sp.factor(e)
    return e.func(*[tidy(x) for x in e.args])


def tidy_checked(x):
    """Shorter of x and tidy(x); tidy is kept only if exact at a rational point."""
    signal.signal(signal.SIGALRM, _alarm)
    try:
        signal.alarm(TIDY_SEC)
        y = tidy(x)
    except (TO, Exception):
        return x
    finally:
        signal.alarm(0)
    if len(str(y)) >= len(str(x)):
        return x
    rnd = random.Random(len(str(x)))
    p = {v: sp.Rational(rnd.randint(11, 997), rnd.randint(11, 997)) for v in x.free_symbols}
    try:
        signal.alarm(TIDY_SEC)
        d = sp.N(x.xreplace(p) - y.xreplace(p), 40)
        ok = d == 0 or abs(d) < sp.Float('1e-30') * (1 + abs(sp.N(x.xreplace(p), 40)))
    except (TO, Exception):
        ok = False
    finally:
        signal.alarm(0)
    return y if ok else x


def sym_payload(rows):
    nr, nc = len(rows), len(rows[0])
    vals = [str(rows[r][k]) for k in range(nc) for r in range(nr)]  # Column-major.
    return {'octave_sym_format': 'CRCat-Octave-Sym-1', 'shape': [nr, nc], 'values': vals}


def char(code):
    return {'kind': 'char', 'payload': code}


def transform(i, j, rows_idx, rows_str):
    """Entry for a fitting pair from substituted rows (strings) of symEL_j."""
    if not rows_idx:
        return char('EqnNotFound'), 'eqn'
    rows = [[parse(t) for t in r] for r in rows_str]
    if any(not x.free_symbols for r in rows for x in r):
        return char('EqnNotFound'), 'const'
    if sum(len(t) for r in rows_str for t in r) > 5 * LIMIT:  # Tidy keeps about half of large ones.
        return char('Compose:' + ','.join(str(r + 1) for r in rows_idx)), 'compose'
    rows = [[tidy_checked(x) for x in r] for r in rows]
    n = sum(len(str(x)) for r in rows for x in r)
    if n > LIMIT:
        return char('Compose:' + ','.join(str(r + 1) for r in rows_idx)), 'compose'
    return {'kind': 'sym', 'payload': sym_payload(rows)}, 'sym'


def subst_rows(i, j, rows_idx):
    c = coeffs(i)
    nr, nc = ent[j]['symEL']['shape']
    el = L(ent[j]['symEL'])
    return [[str(parse(el[r + nr * k]).xreplace(c)) for k in range(nc)] for r in rows_idx]


def any_extreme(i, j):
    """SameSetOne: Trivial if any fitted value at testEL is a short or open."""
    return any(x != 'sing' and (x[1] > 1e10 or x[2] < 1e-10) for x in R[i, j][0])


def decide(i, j, N, N2, raw, probe):
    """Entry and a short tag for pair i -> j of a missing Id."""
    if not L(ent[j].get('symEL')):
        return char('Nil'), 'Nil'
    if (i, j) in probe:
        cls, rows_idx = probe[i, j]
        if cls == 'Nil':
            return char('Nil'), 'Nil'
        if cls == 'NoXfrm':
            return char('NoXfrm'), 'NoXfrm'
        if cls == 'Trivial':
            return char('Trivial'), 'Trivial'
        if cls == 'FitsNoRows':
            return char('EqnNotFound'), 'eqn'
        if i == j:
            return {'kind': 'sym', 'payload': sym_payload([L(ent[i]['symVn'])])}, 'self'
        rows_idx = [r for r in rows_idx if r in good_rows(R[i, j])[0]]  # Valid at both points.
        return transform(i, j, rows_idx, subst_rows(i, j, rows_idx))
    a, b = N[i, j], N2[i, j]
    if a == b == 'NO':
        return char('NoXfrm'), 'NoXfrm'
    if a == b == 'TRIV':
        return char('Trivial'), 'Trivial'
    if a == b == 'FIT':
        if any_extreme(i, j):
            return char('Trivial'), 'Trivial'
        if i == j:
            return {'kind': 'sym', 'payload': sym_payload([L(ent[i]['symVn'])])}, 'self'
        r = raw[i, j]
        keep = good_rows_cache[i, j]
        return transform(i, j, keep, r['rows'])
    raise ValueError('undecided pair %d -> %d (%s, %s)' % (i, j, a, b))


def build(job):
    i, base, fix = job
    t0 = time.time()
    grp = sorted(k for k in ent if ent[k]['flagSig'] == ent[i]['flagSig'])
    tags = {}
    if base is not None:
        E = base['symSame']['entries']
        E = E if isinstance(E, list) else [E]
        assert [int(x) for x in L(base['sameId'])] == grp, i
        for j, (e, t) in fix.items():
            E[grp.index(j)] = e
            tags[j] = t
        out = dict(base)
    else:
        E = []
        for j in grp:
            e, t = fix[j]
            E.append(e)
            tags[j] = t
        out = {'format': 'CRCat-Octave-SameSet-1', 'id': i, 'name': ent[i]['name'],
               'status': 'ok', 'message': ''}
        out['sameId'] = {'octave_numeric_format': 'CRCat-Octave-Numeric-1', 'class': 'double',
                         'shape': [1, len(grp)], 'values': [float(j) for j in grp]}
    out['symSame'] = {'octave_cell_format': 'CRCat-Octave-Cell-1', 'shape': [1, len(grp)], 'entries': E}
    if fix:
        out['tools'] = (out.get('tools', '') + '; ' if base is not None else '') + TOOLS
        out['seconds'] = round(float(out.get('seconds', 0)) + time.time() - t0, 1)
    f = os.path.join(OUT, '%04d.json' % i)
    with open(f + '.tmp', 'w') as h:
        h.write(json.dumps(out) + '\n')
    os.replace(f + '.tmp', f)
    return i, tags


good_rows_cache = {}


def work(job):
    i, base, pairs = job
    fix = {j: decide(i, j, N, N2, raw, probe) for j in pairs}
    return build((i, base, fix))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    R = pickle.load(open('num.pkl', 'rb'))
    N, N2, O, src = pickle.load(open('cls.pkl', 'rb'))
    raw = pickle.load(open('raw.pkl', 'rb'))
    rc = json.load(open('recheck.json')) if os.path.exists('recheck.json') else {'eqnnotfound_but_fits': [], 'noxfrm_but_fits': [], 'matlab_sym_octave_noxfrm_numeric_unclear': []}
    probe = {}
    for f in glob.glob('probe/o*.txt'):
        for line in open(f):
            p = line.split()
            probe[int(p[0]), int(p[1])] = (p[2], [int(x) - 1 for x in p[3].split(',')] if len(p) > 3 else [])
    for k in raw:
        good_rows_cache[k] = good_rows(R[k])[0]
    done = ok_results()
    fixes = {}
    for i, j in rc['eqnnotfound_but_fits'] + rc['noxfrm_but_fits']:
        fixes.setdefault(i, []).append(j)
    for i, j in rc['matlab_sym_octave_noxfrm_numeric_unclear']:
        fixes.setdefault(i, []).append(j)
    jobs = []
    for i in sorted(ent):
        grp = sorted(k for k in ent if ent[k]['flagSig'] == ent[i]['flagSig'])
        if i in done:
            jobs.append((i, done[i], sorted(set(fixes.get(i, [])))))
        else:
            jobs.append((i, None, grp))
    print('ids', len(jobs), 'missing', sum(1 for j in jobs if j[1] is None), flush=True)
    tags = {}
    import multiprocessing as mpc
    with mpc.get_context('fork').Pool(int(os.environ.get('NPROC', '12'))) as p:
        for n, (i, t) in enumerate(p.imap_unordered(work, jobs, chunksize=1)):
            tags.update({(i, j): v for j, v in t.items()})
            if n % 50 == 0:
                print(n, flush=True)
    pickle.dump(tags, open('stage2_tags.pkl', 'wb'))
    import collections
    print(collections.Counter(tags.values()))
