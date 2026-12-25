function theRows = CRSolve( theEqns,theVars )
    % Rows = CRSolve( Eqns,Vars ): Solve Eqns == 0 for the symbolic vector
    % Vars and return the solutions as a sym matrix, one solution per row,
    % columns in the order of Vars. Returns [] if there is no solution.
    % Normalizes the different result formats of MATLAB solve (struct of
    % column vectors) and the Octave symbolic package (sym vector, struct of
    % scalars, or cell array of structs). Solutions that leave any of Vars
    % undetermined are dropped.
    % In GNU Octave, crcat_solve.py tries, in order: SymPy solve and
    % nonlinsolve (each limited to CRCAT_SOLVE_TIMEOUT seconds, default 60),
    % elimination by resultants with closed-form roots up to degree 4
    % (CRCAT_ELIM_TIMEOUT, default 600), and solve with manual=True. The
    % next method is tried on a timeout, error, or no complete solution.
    % Later methods can return spurious solutions, so callers must check
    % solutions (SetSynthEqn checks them numerically).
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

    aLimit = EnvSeconds( 'CRCAT_SOLVE_TIMEOUT',60 );
    aElimLimit = EnvSeconds( 'CRCAT_ELIM_TIMEOUT',600 );
    aGiacLimit = EnvSeconds( 'CRCAT_GIAC_TIMEOUT',1800 );
    aFile = fullfile( fileparts( mfilename('fullpath') ),'crcat_solve.py' );
    aCode = { ...
        'g = {}'
        'exec(compile(open(_ins[0]).read(), _ins[0], "exec"), g)'
        'rows = g["crcat_solve"](_ins[1], _ins[2], int(_ins[3]), int(_ins[4]), str(_ins[5]), int(_ins[6]))'
        'return sp.Matrix(rows) if rows else sp.Matrix(0, 0, []),'
        };
    theRows = pycall_sympy__( aCode,aFile,theEqns(:),theVars(:),sprintf('%d',aLimit), ...
                              sprintf('%d',aElimLimit),getenv('CRCAT_GIAC'),sprintf('%d',aGiacLimit) );
    if isempty( theRows )
        theRows = [];
    end % if isempty

end % CRSolve > SolveCascade


function theSeconds = EnvSeconds( theName,theDefault )
% Seconds = EnvSeconds( Name,Default ): positive integer from an environment variable.

    theSeconds = round( str2double( getenv(theName) ) );
    if isnan( theSeconds ) || theSeconds <= 0
        theSeconds = theDefault;
    end % if isnan

end % CRSolve > EnvSeconds
