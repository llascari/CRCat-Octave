function theRows = CRSolve( theEqns,theVars )
    % Rows = CRSolve( Eqns,Vars ): Solve Eqns == 0 for the symbolic vector
    % Vars and return the solutions as a sym matrix, one solution per row,
    % columns in the order of Vars. Returns [] if there is no solution.
    % Normalizes the different result formats of MATLAB solve (struct of
    % column vectors) and the Octave symbolic package (sym vector, struct of
    % scalars, or cell array of structs). Solutions that leave any of Vars
    % undetermined are dropped.
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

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
