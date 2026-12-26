"""Classify every same-flagSig pair from numcheck.py's num.pkl at both check
points (FIT, TRIV, NO, SING, Nil) and read optional earlier Octave results.
Writes cls.pkl, mat.pkl (if same_ref.json exists) and probe_pairs.txt: the
pairs of Ids without an earlier result whose two classes disagree or are
SING. Classify those with sameset_fitprobe.m before stage2_build.py."""
import json,glob,pickle,collections,os
R=pickle.load(open('num.pkl','rb'))
def cls(v,t=0):
    if v=='Nil': return 'Nil'
    rows=v[t]; good=[r for r in rows if r!='sing' and r[0]<1e-20]
    if good: return 'TRIV' if all(r[1]>1e10 or r[2]<1e-10 for r in good) else 'FIT'
    return 'SING' if any(r=='sing' for r in rows) else 'NO'
N={k:cls(v,0) for k,v in R.items()}; N2={k:cls(v,1) for k,v in R.items()}
print('point1 vs point2',collections.Counter((N[k],N2[k]) for k in N))
P=os.environ.get('SAMESET_FLEET_DIR','')  # Optional: earlier Octave SameSet results, <dir>/<host>/ssbase/NNNN.json
O={};src={}
for f in (sorted(glob.glob(os.path.join(P,'*','ssbase','*.json'))) if P else []):
    d=json.load(open(f))
    if d['status']!='ok': continue
    i=d['id']; ids=d['sameId']; ids=ids['values'] if isinstance(ids,dict) else ids; ids=ids if isinstance(ids,list) else [ids]
    for j,e in zip(ids,(lambda z:z if isinstance(z,list) else [z])(d['symSame']['entries'])):
        p=e['payload']; O[i,j]=(p if e['kind']=='char' else 'SYM', 0 if e['kind']=='char' else p['shape'][0]); src[i]=f.split('/')[-2]
print('ok ids',len(src),'pairs',len(O))
print('OCT vs numeric:'); 
for k,n in collections.Counter((O[k][0],N[k],N2[k]) for k in O).most_common(): print('  ',n,k)
pickle.dump((N,N2,O,src),open('cls.pkl','wb'))
und=sorted(k for k in N if k[0] not in src and N[k]!='Nil' and not (N[k]==N2[k] and N[k] in ('FIT','TRIV','NO')))
open('probe_pairs.txt','w').write(''.join('%d %d\n'%k for k in und)); print('undecided pairs',len(und))
if os.path.exists('same_ref.json'):
    M={}
    for r in json.load(open('same_ref.json')):
        ids=r['sameId'] if isinstance(r['sameId'],list) else [r['sameId']]
        co=r['code'] if isinstance(r['code'],list) else [r['code']]; rw=r['rows'] if isinstance(r['rows'],list) else [r['rows']]
        for j,c,n in zip(ids,co,rw): M[r['id'],j]=(c,n)
    pickle.dump(M,open('mat.pkl','wb'))
    print('MATLAB vs numeric')
    for k,n in collections.Counter((M[k][0],N[k]) for k in M if k in N).most_common(): print('  ',n,k)
    print('MATLAB vs OCT')
    for k,n in collections.Counter((M[k][0],O[k][0]) for k in O if k in M).most_common(): print('  ',n,k)
