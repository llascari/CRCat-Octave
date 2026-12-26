function sameset_fitprobe( theCatFile,thePairFile,theOutFile )
    % sameset_fitprobe( CatFile,PairFile,OutFile ): For each pair "i j" in
    % PairFile, classify the transform i -> j exactly as the patched
    % SameSetOne does (vpa Y, any valid row), but without calling solve:
    % Nil, NoXfrm, Trivial, Fits (with the rows whose fit error is below
    % 1e-10) or FitsNoRows (empty fit, SameSetOne's EqnNotFound branch).
    % Writes one line per pair: i j class row,row,...

    warning('off','OctSymPy:sym:rationalapprox');
    aCat = CRCat('empty',0);
    aCat = aCat.FromCatalogFile( theCatFile );
    aPairs = load( thePairFile );
    aFreq = linspace(1,10,20); % Same as SameSet.
    aLimit = 1e-10;
    aFid = fopen( theOutFile,'w' );
    aBase = 0;
    for iP = 1:rows( aPairs )
        i = aPairs(iP,1); j = aPairs(iP,2);
        if i ~= aBase
            aBaseY = CRComp( i,aCat ).Eval( aFreq,true );
            aBase = i;
        end % if i
        aRows = [];
        aSame = CRComp( j,aCat );
        if isempty( aSame.symEL )
            aClass = 'Nil';
        else
            try
                aErr = aSame.Fit( aBaseY,aFreq );
            catch aE
                aErr = [];
                fprintf( '%d %d fit error: %s\n',i,j,aE.message );
            end % try
            if isempty( aErr )
                aClass = 'FitsNoRows';
            elseif any( aErr < aLimit )
                aRows = find( aErr < aLimit );
                aVal = aSame.valEL; % All rows, as SameSetOne tests.
                if any( abs(aVal(:)) > 1e10 ) || any( abs(aVal(:)) < 1e-10 )
                    aClass = 'Trivial';
                else
                    aClass = 'Fits';
                end % if any
            else
                aClass = 'NoXfrm';
            end % if isempty
        end % if isempty
        fprintf( aFid,'%d %d %s %s\n',i,j,aClass,strjoin( arrayfun(@num2str,aRows(:)','UniformOutput',false),',' ) );
        fflush( aFid );
        fprintf( '%d %d %s\n',i,j,aClass );
    end % for iP
    fclose( aFid );
end % sameset_fitprobe
