"""SameSet in plain SymPy, stage 1: raw transforms by substitution.

The transform i -> j (same flagSig) is symEL_j with symC replaced by network
i's own coefficients (expressed in i's element names). This stage builds the
raw substituted rows for every pair that needs a formula, records which rows
are numerically valid at both check points (from num.pkl, see numcheck.py),
and their sizes. No simplification yet.

Output: raw.pkl = {(i,j): dict(rows=[[str,...],...] valid rows, nrows_all, len)}
"""
import json, glob, pickle, collections, sys, time, os
import sympy as sp
from multiprocessing import Pool
from numcheck import ent, L, names

SS = os.environ.get('SAMESET_FLEET_DIR','')  # Optional: earlier Octave SameSet results, <dir>/<host>/ssbase/NNNN.json
s = sp.Symbol('s')


def as_list(x):
    return x if isinstance(x, list) else [x]


def ok_results():
    out = {}
    for f in (sorted(glob.glob(os.path.join(SS, '*', 'ssbase', '*.json'))) if SS else []):
        d = json.load(open(f))
        if d['status'] == 'ok':
            out[d['id']] = d
    return out


def good_rows(v):
    """Indices of rows valid (rel. error < 1e-20) at both check points."""
    g = []
    for t in (0, 1):
        g.append({r for r, x in enumerate(v[t]) if x != 'sing' and x[0] < 1e-20})
    return sorted(g[0] & g[1]), g


def coeffs(i):
    e = ent[i]
    loc = names(L(e['symVn']) + L(e['symA']) + L(e['symB']))
    A, B = [sp.Poly(sp.expand(sp.sympify(L(e[q])[0], locals=loc)), s) for q in ('symA', 'symB')]
    return {sp.Symbol(x): (A if x[0] == 'a' else B).coeff_monomial(s**int(x[1:])) for x in L(e['symC'])}


def subst(job):
    i, js, R = job
    c = coeffs(i)
    out = {}
    for j in js:
        t0 = time.time()
        nr, nc = ent[j]['symEL']['shape']
        el = L(ent[j]['symEL'])
        keep, _ = good_rows(R[i, j])
        rows = [[str(sp.sympify(el[r + nr * k], locals=names([el[r + nr * k]])).xreplace(c))
                 for k in range(nc)] for r in keep]
        out[i, j] = dict(rows=rows, nrows_all=nr, len=sum(len(x) for r in rows for x in r),
                         sec=time.time() - t0)
    return out


if __name__ == '__main__':
    R = pickle.load(open('num.pkl', 'rb'))
    N, N2, O, src = pickle.load(open('cls.pkl', 'rb'))
    rc = json.load(open('recheck.json')) if os.path.exists('recheck.json') else {'eqnnotfound_but_fits': [], 'noxfrm_but_fits': [], 'matlab_sym_octave_noxfrm_numeric_unclear': []}
    done = ok_results()
    need = collections.defaultdict(list)
    for i, j in rc['eqnnotfound_but_fits'] + rc['noxfrm_but_fits']:
        need[i].append(j)
    for (i, j) in R:
        if i not in done and i != j and N[i, j] == N2[i, j] == 'FIT':
            need[i].append(j)
    jobs = [(i, js, {(i, j): R[i, j] for j in js}) for i, js in need.items()]
    print('pairs', sum(len(v) for v in need.values()), 'ids', len(need), flush=True)
    res = {}
    with Pool(12) as p:
        for r in p.imap_unordered(subst, jobs):
            res.update(r)
    pickle.dump(res, open('raw.pkl', 'wb'))
    Ln = sorted(v['len'] for v in res.values())
    n = len(Ln)
    print('pairs', n, 'median', Ln[n // 2], 'p78', Ln[int(.78 * n)], 'p90', Ln[int(.9 * n)],
          'p99', Ln[int(.99 * n)], 'max', Ln[-1], 'total MB %.1f' % (sum(Ln) / 1e6))
    print('zero valid rows', sum(1 for v in res.values() if not v['rows']))
    print('max sec %.2f' % max(v['sec'] for v in res.values()))
