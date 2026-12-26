"""Compare stage 2 output codes with MATLAB same_ref.json, pair by pair."""
import json, glob, collections, pickle
from numcheck import ent, L
ref = {r['id']: r for r in json.load(open('same_ref.json'))}
N, N2, O, src = pickle.load(open('cls.pkl', 'rb'))
def code(e):
    if e['kind'] == 'sym': return 'SYM'
    p = e['payload']
    return 'SYM' if p.startswith('Compose:') else p
X = collections.Counter(); diffs = collections.defaultdict(list); bad = []
for f in sorted(glob.glob('out/*.json')):
    d = json.load(open(f)); i = d['id']
    ids = [int(x) for x in L(d['sameId'])]
    E = d['symSame']['entries']; E = E if isinstance(E, list) else [E]
    r = ref[i]; rid = r['sameId'] if isinstance(r['sameId'], list) else [r['sameId']]
    rc = r['code'] if isinstance(r['code'], list) else [r['code']]
    if ids != rid: bad.append(i)
    m = dict(zip(rid, rc))
    for j, e in zip(ids, E):
        k = (m.get(j, 'ABSENT'), code(e)); X[k] += 1
        if k[0] != k[1]: diffs[k].append((i, j))
print('sameId mismatches', bad)
for k, n in sorted(X.items(), key=lambda t: -t[1]): print(n, k)
json.dump({'%s->%s' % k: v for k, v in diffs.items()}, open('ref_diffs.json', 'w'))
