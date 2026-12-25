function theOut = CRSimplify( theIn )
    % Out = CRSimplify( In ): simplify each element of the sym array In.
    % In GNU Octave, each element gets at most CRCAT_SIMPLIFY_TIMEOUT
    % seconds (default 60); an element that takes longer is returned
    % unchanged. SymPy's simplify can run for hours on the large radical
    % expressions of some 5-element synthesis solutions.
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    if ~exist( 'OCTAVE_VERSION','builtin' )
        theOut = simplify( theIn );
        return;
    end % if ~exist

    aLimit = round( str2double( getenv('CRCAT_SIMPLIFY_TIMEOUT') ) );
    if isnan( aLimit ) || aLimit <= 0
        aLimit = 60;
    end % if isnan
    aCode = { ...
        'import signal'
        'class _Timeout(BaseException): pass'
        'def _alarm(*a): raise _Timeout()'
        'M, limit = _ins[0], int(_ins[1])'
        'signal.pthread_sigmask(signal.SIG_UNBLOCK, [signal.SIGALRM])'  % Blocked in the mask inherited from Octave.
        'old = signal.signal(signal.SIGALRM, _alarm)'
        'out = []'
        'try:'
        '    for e in (M if isinstance(M, sp.MatrixBase) else [M]):'
        '        signal.alarm(limit)'
        '        try:'
        '            e = sp.simplify(e)'
        '        except (_Timeout, Exception):'
        '            pass'
        '        finally:'
        '            signal.alarm(0)'
        '        out.append(e)'
        'finally:'
        '    signal.signal(signal.SIGALRM, old)'
        'return sp.Matrix(M.shape[0], M.shape[1], out) if isinstance(M, sp.MatrixBase) else out[0],'
        };
    theOut = pycall_sympy__( aCode,sym(theIn),sprintf('%d',aLimit) );

end % CRSimplify
