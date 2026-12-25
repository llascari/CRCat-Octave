function theRoots = CRRoots( thePoly,theVar )
    % Roots = CRRoots( Poly,Var ): GNU Octave only. Distinct roots of the
    % symbolic polynomial Poly in Var as a sym column, like MATLAB solve:
    % Poly is factored, roots of factors up to degree 2 are given
    % explicitly (simplified), and each root of a higher degree factor is
    % left unevaluated as root(Factor(z), z, k), k = 1..degree. SymPy's
    % closed-form cubic and quartic roots are huge and can take hours to
    % simplify. Returns [] if there are no roots.
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    aCode = { ...
        'p, x = _ins'
        'z = sp.Symbol("z")'
        'out = []'
        'if p.has(x):'
        '    for f, _ in sp.factor_list(sp.together(p), x)[1]:'
        '        if not f.has(x):'
        '            continue'
        '        d = sp.degree(f, x)'
        '        if d <= 2:'
        '            for r in sp.roots(sp.Poly(f, x)).keys():'
        '                r = sp.simplify(r)'
        '                if r not in out:'
        '                    out.append(r)'
        '        else:'
        '            fz = sp.expand(f.subs(x, z))'
        '            out.extend(sp.Function("root")(fz, z, k) for k in range(1, d + 1))'
        'return sp.Matrix(len(out), 1, out),'
        };
    theRoots = pycall_sympy__( aCode,sym(thePoly),sym(theVar) );
    if isempty( theRoots )
        theRoots = [];
    end

end % CRRoots
