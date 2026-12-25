function theRows = CRSolve( theEqns,theVars )
    % Rows = CRSolve( Eqns,Vars ): Solve Eqns == 0 for the symbolic vector
    % Vars and return the solutions as a sym matrix, one solution per row,
    % columns in the order of Vars. Returns [] if there is no solution.
    % Normalizes the different result formats of MATLAB solve (struct of
    % column vectors) and the Octave symbolic package (sym vector, struct of
    % scalars, or cell array of structs). Solutions that leave any of Vars
    % undetermined are dropped.
    % In GNU Octave, SymPy is called directly: solve, then nonlinsolve,
    % then solve with manual=True, each limited to CRCAT_SOLVE_TIMEOUT
    % seconds (default 60); the next method is tried only on a timeout or
    % error. Later methods can return spurious or partial solution sets, so
    % callers must check solutions (SetSynthEqn checks them numerically).
    % If all of these fail and the environment variable CRCAT_GIAC names a
    % Giac executable (open source, GPL), Giac's solve is tried last,
    % limited to CRCAT_GIAC_TIMEOUT seconds (default 1800). This is only
    % useful when generating catalogs; normal use does not need Giac.
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    if exist( 'OCTAVE_VERSION','builtin' )
        theRows = SolveCascade( theEqns,theVars );
        return;
    end % if exist

    aNumVars = numel( theVars );
    aNames = arrayfun( @(i) char(theVars(i)),1:aNumVars,'UniformOutput',false );
    aResult = solve( theEqns,theVars );

    if isempty( aResult )
        theRows = [];
        return;
    end % if isempty

    if iscell( aResult ) % Octave: one struct per solution.
        aStructList = aResult;
    elseif isstruct( aResult )
        aStructList = { aResult };
    else % Single variable: column of solutions.
        theRows = aResult(:);
        return;
    end % if iscell

    theRows = sym( [] );
    for iS = 1:numel( aStructList )
        aStruct = aStructList{iS};
        if ~all( isfield( aStruct,aNames ) )
            continue; % Some variables undetermined.
        end % if ~all
        aNumSol = numel( aStruct.(aNames{1}) );
        aBlock = sym( zeros( aNumSol,aNumVars ) );
        for iV = 1:aNumVars
            aVal = aStruct.(aNames{iV});
            for iR = 1:aNumSol
                aBlock(iR,iV) = aVal(iR);
            end % for iR
        end % for iV
        theRows = [ theRows; aBlock ]; %#ok<AGROW>
    end % for iS

    if isempty( theRows )
        theRows = [];
    end % if isempty

end % CRSolve


function theRows = SolveCascade( theEqns,theVars )
% Rows = SolveCascade( Eqns,Vars ): GNU Octave only, see CRSolve.

    aLimit = str2double( getenv('CRCAT_SOLVE_TIMEOUT') );
    if isnan( aLimit ) || aLimit <= 0
        aLimit = 60;
    end % if isnan
    aCode = { ...
        'import signal'
        'eqs, vs, limit = list(_ins[0]), list(_ins[1]), int(_ins[2])'
        'giac, glimit = str(_ins[3]), int(_ins[4])'
        'def _giac(eqs, vs, exe, tlim):'
        '    import subprocess, tempfile, os, re'
        '    syms = sorted(set().union(*[e.free_symbols for e in eqs]) | set(vs), key=str)'
        '    fwd = {s: sp.Symbol("v%d" % i) for i, s in enumerate(syms)}'
        '    back = {str(v): s for s, v in fwd.items()}'
        '    g = lambda e: str(e.xreplace(fwd)).replace("**", "^")'
        '    with tempfile.TemporaryDirectory() as d:'
        '        out = os.path.join(d, "out.txt")'
        '        cmd = "S:=solve([%s],[%s]);\nfprint(fopen(\"%s\"),Unquoted,string(S));\n" % (",".join(g(e) for e in eqs), ",".join(g(v) for v in vs), out)'
        '        try:'
        '            subprocess.run([exe], input=cmd, text=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=tlim)'
        '            txt = open(out).read().strip()'
        '        except Exception:'
        '            return None'
        '    txt = re.sub(r"^list", "", txt).replace("^", "**")'
        '    try:'
        '        sols = sp.sympify(txt, locals=back)'
        '    except Exception:'
        '        return None'
        '    return [dict(zip(vs, r)) for r in sols if hasattr(r, "__len__") and len(r) == len(vs)]'
        'class _Timeout(BaseException): pass'
        'def _alarm(*a): raise _Timeout()'
        'def _default(): return sp.solve(eqs, vs, dict=True)'
        'def _nonlin():'
        '    r = sp.nonlinsolve(eqs, vs)'
        '    if not isinstance(r, sp.FiniteSet): raise ValueError("not finite")'
        '    return [dict(zip(vs, s)) for s in r if isinstance(s, sp.Tuple)]'
        'def _manual(): return sp.solve(eqs, vs, dict=True, manual=True, check=False, simplify=False)'
        'signal.pthread_sigmask(signal.SIG_UNBLOCK, [signal.SIGALRM])'  % Blocked in the mask inherited from Octave.
        'old = signal.signal(signal.SIGALRM, _alarm)'
        'res = None'
        'try:'
        '    for f in (_default, _nonlin, _manual):'
        '        signal.alarm(limit)'
        '        try:'
        '            res = f()'
        '            break'
        '        except (_Timeout, Exception):'
        '            res = None'
        '        finally:'
        '            signal.alarm(0)'
        'finally:'
        '    signal.signal(signal.SIGALRM, old)'
        'if res is None and giac:'
        '    res = _giac(eqs, vs, giac, glimit)'
        'vset = set(vs)'
        'rows = []'
        'for d in (res or []):'
        '    if all(v in d for v in vs) and not any(d[v].free_symbols & vset for v in vs):'
        '        row = [d[v] for v in vs]'
        '        if row not in rows: rows.append(row)'
        'return sp.Matrix(rows) if rows else sp.Matrix(0, 0, []),'
        };
    aGiac = getenv( 'CRCAT_GIAC' );
    aGiacLimit = str2double( getenv('CRCAT_GIAC_TIMEOUT') );
    if isnan( aGiacLimit ) || aGiacLimit <= 0
        aGiacLimit = 1800;
    end % if isnan
    theRows = pycall_sympy__( aCode,theEqns(:),theVars(:),sprintf('%d',round(aLimit)), ...
                              aGiac,sprintf('%d',round(aGiacLimit)) );
    if isempty( theRows )
        theRows = [];
    end % if isempty

end % CRSolve > SolveCascade
