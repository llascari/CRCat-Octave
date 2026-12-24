function theFlags = CRSymHas( theExprs,theSyms )
    % Flags = CRSymHas( Exprs,Syms ): Logical array, same size as the sym
    % array Exprs, true where that element contains any symbolic variable in
    % Syms. Same as MATLAB has(Exprs,Syms) for symbolic variables; the GNU
    % Octave symbolic package has() compares the arrays element by element
    % instead.
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    aNames = arrayfun( @(i) char(theSyms(i)),1:numel(theSyms),'UniformOutput',false );
    theFlags = false( size(theExprs) );
    for iE = 1:numel( theExprs )
        aVars = symvar( theExprs(iE) );
        aVarNames = arrayfun( @(i) char(aVars(i)),1:numel(aVars),'UniformOutput',false );
        theFlags(iE) = any( ismember( aVarNames,aNames ) );
    end % for iE

end % CRSymHas
