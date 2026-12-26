"""Check every stage 2 transform: element values of j from the transform at
testEL of i must reproduce i's normalized coefficients (60 digits)."""
import json, pickle, sys, collections
import sympy as sp, mpmath as mp
from numcheck import ent, L, names, load
mp.mp.dps = 60
T = pickle.load(open('stage2_tags.pkl', 'rb'))

def check(i):
    out = []
    d = json.load(open('out/%04d.json' % i))
    ids = [int(x) for x in L(d['sameId'])]
    E = d['symSame']['entries']; E = E if isinstance(E, list) else [E]
    fi = load(i); V = L(ent[i]['symVn'])
    x = fi['test']; c = fi['fc'](*x); cn = [a / c[-1] for a in c]
    sub = {sp.Symbol(v): sp.Float(str(t), 60) for v, t in zip(V, x)}
    for j, e in zip(ids, E):
        if (i, j) not in T or T[i, j] not in ('sym', 'compose'):
            continue
        fj = load(j)
        if e['kind'] == 'sym':
            p = e['payload']; nr, nc = p['shape']; vals = L(p)
            rows = [[vals[r + nr * k] for k in range(nc)] for r in range(nr)]
        else:
            idx = [int(t) - 1 for t in e['payload'].split(':')[1].split(',')]
            el = L(ent[j]['symEL']); nr0 = ent[j]['symEL']['shape'][0]; nc = ent[j]['symEL']['shape'][1]
            co = dict(zip([sp.Symbol(n) for n in fi['C']], c))
            rows = [[el[r + nr0 * k] for k in range(nc)] for r in idx]
        worst = []
        for row in rows:
            try:
                if e['kind'] == 'sym':
                    w = [mp.mpmathify(sp.N(sp.sympify(t, locals=names([t])).xreplace(sub), 60)) for t in row]
                else:
                    w = [mp.mpmathify(sp.N(sp.sympify(t, locals=names([t])).xreplace({sp.Symbol(k): sp.Float(str(v), 60) for k, v in zip(fi['C'], c)}), 60)) for t in row]
                dd = fj['fc'](*w)
                worst.append(float(max(abs(dd[k] / dd[-1] - cn[k]) / abs(cn[k]) for k in range(len(cn)))))
            except Exception as ex:
                worst.append(float('inf'))
        out.append((i, j, e['kind'], min(worst) if worst else None, max(worst) if worst else None))
    return out

if __name__ == '__main__':
    import multiprocessing as mpc
    ids = sorted({i for i, _ in T})
    res = []
    with mpc.get_context('fork').Pool(10) as p:
        for r in p.imap_unordered(check, ids):
            res += r
    pickle.dump(res, open('verify.pkl', 'wb'))
    bad = [r for r in res if r[4] is None or r[4] > 1e-20]
    print('checked', len(res), 'rows-all-good', len(res) - len(bad), 'bad', len(bad))
    for r in bad[:20]: print(r)
