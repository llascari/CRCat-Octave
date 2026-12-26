"""For every same-flagSig pair (i->j): evaluate symEL_j at coefficients of i (60 digits), back-substitute."""
import json,collections,re,sys,random,pickle
import sympy as sp, mpmath as mp
from multiprocessing import Pool
import os
B=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','catalog_build','base','')
ent={i:json.load(open(f'{B}{i:04d}.json'))['entry'] for i in range(1,624)}
mp.mp.dps=60
def L(x):
    v=x.get('values') if isinstance(x,dict) else x
    if v is None: return []
    return v if isinstance(v,list) else [v]
def names(strs):
    n=set()
    for t in strs: n|=set(re.findall(r'\b([RLC][A-Za-z0-9_]*|[ab]\d+|s)\b',t))
    return {k:sp.Symbol(k) for k in n if k not in('I',)}
def load(i):
    e=ent[i]; V=L(e['symVn']); C=L(e['symC']); el=L(e['symEL'])
    loc=names(V+C+L(e['symA'])+L(e['symB'])+el); loc.update({v:sp.Symbol(v) for v in V+C}); s=sp.Symbol('s')
    A=sp.Poly(sp.expand(sp.sympify(L(e['symA'])[0],locals=loc)),s); Bp=sp.Poly(sp.expand(sp.sympify(L(e['symB'])[0],locals=loc)),s)
    co=[(A if c[0]=='a' else Bp).coeff_monomial(s**int(c[1:])) for c in C]
    fc=sp.lambdify([loc[v] for v in V],co,'mpmath',cse=True)
    fe=None;sh=None
    if el:
        sh=e['symEL']['shape']; fe=sp.lambdify([loc[c] for c in C],[sp.sympify(t,locals=loc) for t in el],'mpmath',cse=True)
    return dict(C=C,V=V,fc=fc,fe=fe,sh=sh,test=[mp.mpf(repr(float(x))) for x in L(e['testEL'])])
def ev(fi,fj,x):
    """list of per-row (relerr, maxabs, minabs) or 'sing'"""
    c=fi['fc'](*x); out=[]
    try: v=fj['fe'](*c)
    except ZeroDivisionError: return ['sing']
    nr,nc=fj['sh']
    for r in range(nr):
        w=[mp.mpmathify(v[r+nr*k]) for k in range(nc)]
        try:
            if any(mp.isnan(q) or mp.isinf(q) for q in w): out.append('sing');continue
            d=fj['fc'](*w); n=d[-1]
            if n==0: out.append('sing');continue
            err=max(abs(d[k]/n-c[k]/c[-1])/abs(c[k]/c[-1]) for k in range(len(c)))
            out.append((float(err),float(max(map(abs,w))),float(min(map(abs,w))),float(max(abs(mp.im(q)) for q in w))))
        except ZeroDivisionError: out.append('sing')
    return out
def group(ids):
    try: f={i:load(i) for i in ids}
    except Exception as x: return ids,repr(x)
    res={}
    for i in ids:
        rnd=random.Random(i); x2=[mp.mpf(rnd.randint(11,997))/rnd.randint(11,997) for _ in f[i]['V']]
        for j in ids:
            if f[j]['fe'] is None: res[i,j]='Nil';continue
            assert f[i]['C']==f[j]['C']
            res[i,j]=(ev(f[i],f[j],f[i]['test']),ev(f[i],f[j],x2))
    return ids,res
if __name__=='__main__':
    g=collections.defaultdict(list)
    for i,e in ent.items(): g[e['flagSig']].append(i)
    R={}
    with Pool(4) as p:
        for ids,r in p.imap_unordered(group,sorted(g.values(),key=len,reverse=True)):
            if isinstance(r,str): print('ERR',ids[:3],r); continue
            R.update(r)
    pickle.dump(R,open('num.pkl','wb')); print(len(R))
