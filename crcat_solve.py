"""Solver cascade for CRSolve under GNU Octave (see CRSolve.m).

Loaded into the Symbolic package's Python session by CRSolve.
CRCat and associated software is licensed under the MIT open software
license. See the file LICENSE.TXT in the main directory.
"""
import signal
import sympy as sp

def _formula_roots(c):
    """Generic closed-form roots (no simplification or case analysis) of the
    polynomial with coefficients c, highest degree first, degree <= 4."""
    h = sp.Rational(1, 2)
    if len(c) == 2:
        return [-c[1] / c[0]]
    if len(c) == 3:
        a, b, e = c
        D = sp.sqrt(b**2 - 4*a*e)
        return [(-b + D) / (2*a), (-b - D) / (2*a)]
    if len(c) == 4:
        a, b, e, d = c
        D0 = b**2 - 3*a*e
        D1 = 2*b**3 - 9*a*b*e + 27*a**2*d
        C = sp.cbrt((D1 + sp.sqrt(D1**2 - 4*D0**3)) / 2)
        xi = (-1 + sp.sqrt(3)*sp.I) / 2
        return [-(b + xi**k*C + D0/(xi**k*C)) / (3*a) for k in range(3)]
    if len(c) == 5:
        a, b, e, d, f = c
        p = (8*a*e - 3*b**2) / (8*a**2)
        q = (b**3 - 4*a*b*e + 8*a**2*d) / (8*a**3)
        D0 = e**2 - 3*b*d + 12*a*f
        D1 = 2*e**3 - 9*b*e*d + 27*b**2*f + 27*a*d**2 - 72*a*e*f
        Q = sp.cbrt((D1 + sp.sqrt(D1**2 - 4*D0**3)) / 2)
        S = h*sp.sqrt(-sp.Rational(2, 3)*p + (Q + D0/Q) / (3*a))
        m = -b / (4*a)
        r1 = h*sp.sqrt(-4*S**2 - 2*p + q/S)
        r2 = h*sp.sqrt(-4*S**2 - 2*p - q/S)
        return [m - S + r1, m - S - r1, m + S + r2, m + S - r2]
    raise ValueError('degree')


def solve_xxix_5():
    """Generic synthesis for XXIX-5, in Ra, La, Lb, Rc, Cc order."""
    a0, a1, a2, b0, b1, b2, b3 = sp.symbols('a0 a1 a2 b0 b1 b2 b3')
    k, p = b3 / a2, b0 / a0
    x, d, w, q, h, z = sp.symbols('x d w q h z')
    u = (d - 1)*x - d
    # With x = Lb/k and d = (b1/a0)/k, u/(x*(x-2)) = p/Rc.
    # Substitute into b2/a0 and combine with a1/a0 for a quadratic.
    cubic = (w*(x - d) - q*(x - 2))*(x - 2)**2 - h*u*(x - d)**2
    quadratic = (z - w)*x*(x - d) + q*(x - 1)*(x - 2)
    p3, p2, p1, p0 = sp.Poly(cubic, x).all_coeffs()
    q2, q1, q0 = sp.Poly(quadratic, x).all_coeffs()
    # q2**2 times the remainder is linear and shares the physical root.
    constant = p3*q1*q0 - p2*q0*q2 + p0*q2**2
    linear = p3*(q1**2 - q2*q0) - p2*q1*q2 + p1*q2**2
    root = -constant/linear
    root = root.xreplace({d: b1/(a0*k), w: b2/a0, q: a2*p/a0, h: k**2/p, z: k*a1/a0})
    lb, la = k*root, k*root/(root - 1)
    # Recover the other elements without dividing by La-Lb.
    inv_total_r = (lb*a1 - b2)/(a0*lb**2)
    cc = (a1/a0 - (la + lb)*inv_total_r)/p
    rc_fraction = a2/(a0*cc*(la + lb))
    return sp.Matrix([[p/rc_fraction, la, lb, p/(1 - rc_fraction), cc]])


def _elim(eqs, vs, maxdeg=4):
    """Triangular elimination: substitute variables appearing linearly,
    eliminate with resultants, solve univariate factors up to maxdeg in
    radicals, back-substitute. Returns a list of dicts (may contain spurious
    solutions; callers check numerically)."""
    vs = list(vs)

    def prep(ps, rem):
        out = []
        for p in ps:
            if isinstance(p, tuple):
                p = sp.Mul(*p)
            p = sp.numer(sp.together(p))
            if p == 0:
                continue
            fs = sp.factor_list(sp.expand(p), *rem)[1] if rem else []
            keep = [f for f, m in fs if f.free_symbols & set(rem) and not (f.is_Symbol and f in rem)]
            if not keep:
                if rem and not (p.free_symbols & set(rem)):
                    return None  # Nonzero constant: inconsistent.
                continue
            q = keep[0] if len(keep) == 1 else tuple(keep)
            if q not in out:
                out.append(q)
        return out

    def rec(ps, rem):
        ps = prep(ps, rem)
        if ps is None:
            return []
        if not rem:
            return [{}]
        if not ps:
            return []  # Undetermined.
        # Branch on the irreducible factors of a reducible polynomial.
        for k, p in enumerate(ps):
            if isinstance(p, tuple):
                others = ps[:k] + ps[k+1:]
                res = []
                for f in p:
                    res += rec([f] + others, rem)
                return res
        # 1) A variable appearing linearly with a simple coefficient.
        best = None
        for p in ps:
            for v in rem:
                P = sp.Poly(p, v)
                if P.degree() == 1:
                    c1, c0 = P.all_coeffs()
                    sc = sp.count_ops(c1) + sp.count_ops(c0)
                    if best is None or sc < best[0]:
                        best = (sc, p, v, -c0 / c1)
        if best is not None:
            _, p, v, val = best
            others = [q.subs(v, val) for q in ps if q is not p]
            res = []
            for s in rec(others, [w for w in rem if w != v]):
                res.append({**s, v: sp.together(val.subs(s))})
            return res
        # 2) A univariate polynomial.
        for p in ps:
            fv = [v for v in rem if p.has(v)]
            if len(fv) == 1:
                v = fv[0]
                res = []
                for f, m in sp.factor_list(p, v)[1]:
                    d = sp.Poly(f, v).degree()
                    if d < 1:
                        continue
                    if d > maxdeg:
                        raise ValueError('degree')
                    for r in _formula_roots(sp.Poly(f, v).all_coeffs()):
                        others = [q.subs(v, r) for q in ps if q is not p]
                        for s in rec(others, [w for w in rem if w != v]):
                            res.append({**s, v: r})
                return res
        # 3) Resultant: eliminate the variable with the lowest total degree.
        if len(ps) < 2:
            return []
        cand = []
        for v in rem:
            dps = [(sp.Poly(p, v).degree(), i) for i, p in enumerate(ps) if p.has(v)]
            if len(dps) >= 2:
                dps.sort()
                cand.append((dps[0][0] + dps[1][0], v, dps[0][1], dps[1][1]))
        if not cand:
            return []
        cand.sort(key=lambda c: c[0])
        _, v, i, j = cand[0]
        p, q = ps[i], ps[j]
        sr = sp.subresultants(p, q, v)
        r = sr[-1]
        if r.has(v):
            return []
        # Back-substitute with the lowest-degree subresultant in v (linear
        # when the chain has one), solved in closed form.
        g = min((x for x in sr if x.has(v)), key=lambda x: sp.Poly(x, v).degree())
        cg = sp.Poly(g, v).all_coeffs()
        if len(cg) > maxdeg + 1:
            raise ValueError('degree')
        rest = [r] + [ps[k] for k in range(len(ps)) if k not in (i, j)]
        res = []
        for s in rec(rest, [w for w in rem if w != v]):
            for val in _formula_roots([x.subs(s) for x in cg]):
                res.append({**s, v: val})
        return res

    return rec(eqs, vs)

class _Timeout(BaseException):
    pass


def _alarm(*a):
    raise _Timeout()


def _nonlin(eqs, vs):
    r = sp.nonlinsolve(eqs, vs)
    if not isinstance(r, sp.FiniteSet):
        raise ValueError('not finite')
    return [dict(zip(vs, s)) for s in r if isinstance(s, sp.Tuple)]


def _giac(eqs, vs, exe, tlim):
    import subprocess, tempfile, os, re
    syms = sorted(set().union(*[e.free_symbols for e in eqs]) | set(vs), key=str)
    fwd = {s: sp.Symbol('v%d' % i) for i, s in enumerate(syms)}
    back = {str(v): s for s, v in fwd.items()}
    g = lambda e: str(e.xreplace(fwd)).replace('**', '^')
    with tempfile.TemporaryDirectory() as d:
        out = os.path.join(d, 'out.txt')
        cmd = 'S:=solve([%s],[%s]);\nfprint(fopen("%s"),Unquoted,string(S));\n' % (
            ','.join(g(e) for e in eqs), ','.join(g(v) for v in vs), out)
        try:
            subprocess.run([exe], input=cmd, text=True, stdout=subprocess.DEVNULL,
                           stderr=subprocess.DEVNULL, timeout=tlim)
            txt = open(out).read().strip()
        except Exception:
            return None
    txt = re.sub(r'^list', '', txt).replace('^', '**')
    try:
        sols = sp.sympify(txt, locals=back)
    except Exception:
        return None
    return [dict(zip(vs, r)) for r in sols if hasattr(r, '__len__') and len(r) == len(vs)]


def crcat_solve(eqs, vs, limit, elimlimit, giac, glimit):
    """Try the methods in turn, each limited by SIGALRM, until one gives a
    complete solution. Returns a list of rows (lists ordered as vs)."""
    eqs, vs = list(eqs), list(vs)
    methods = [
        (lambda: sp.solve(eqs, vs, dict=True), limit),
        (lambda: _nonlin(eqs, vs), limit),
        (lambda: _elim(eqs, vs), elimlimit),
        (lambda: sp.solve(eqs, vs, dict=True, manual=True, check=False, simplify=False), limit),
    ]
    if giac:
        methods.append((lambda: _giac(eqs, vs, giac, glimit), 0))
    vset = set(vs)
    bad = (sp.nan, sp.zoo, sp.oo, -sp.oo)
    # SIGALRM is blocked in the signal mask inherited from Octave.
    signal.pthread_sigmask(signal.SIG_UNBLOCK, [signal.SIGALRM])
    old = signal.signal(signal.SIGALRM, _alarm)
    rows = []
    try:
        for f, lim in methods:
            signal.alarm(lim)
            try:
                res = f() or []
            except (_Timeout, Exception):
                res = []
            finally:
                signal.alarm(0)
            for d in res:
                if all(v in d for v in vs) and not any(d[v].free_symbols & vset for v in vs) \
                        and not any(d[v].has(*bad) for v in vs):
                    row = [d[v] for v in vs]
                    if row not in rows:
                        rows.append(row)
            if rows:
                break
    finally:
        signal.signal(signal.SIGALRM, old)
    return rows
