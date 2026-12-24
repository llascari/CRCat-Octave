function sameset_entries( theCatFile,theIds,theOutDir )
    % sameset_entries( CatFile,Ids,OutDir ): Solve the SameSet transforms for
    % base Ids of the JSON catalog CatFile (see assemble_catalog) with GNU
    % Octave alone and write one JSON file per Id, OutDir/NNNN.json, with
    % status, timing, sameId and symSame in portable plain form. Used by
    % sameset_catalog.sh.

    warning('off','OctSymPy:sym:rationalapprox');
    if ~exist( theOutDir,'dir' )
        mkdir( theOutDir );
    end % if ~exist

    aCat = CRCat('empty',0);
    aCat = aCat.FromCatalogFile( theCatFile );
    aReport = aCat.ProbeSameSet( theIds );
    aVer = pkg('list','symbolic');
    aSymPy = pycall_sympy__('return sp.__version__,');

    for iR = 1:numel( aReport )
        aId = aReport(iR).id;
        aOut = struct();
        aOut.format = 'CRCat-Octave-SameSet-1';
        aOut.id = aId;
        aOut.name = aReport(iR).name;
        if aReport(iR).ok
            aOut.status = 'ok';
        else
            aOut.status = 'error';
        end % if ok
        aOut.message = aReport(iR).message;
        aOut.seconds = round( 10*aReport(iR).seconds )/10;
        aOut.tools = sprintf( 'Octave %s, symbolic %s, SymPy %s', ...
            OCTAVE_VERSION,aVer{1}.version,aSymPy );
        aOut.sameId = export_plain_value( aCat.list(aId).sameId );
        aOut.symSame = export_plain_value( aCat.list(aId).symSame );
        aFile = fullfile( theOutDir,sprintf('%04d.json',aId) );
        aFid = fopen( [aFile '.tmp'],'w' );
        fprintf( aFid,'%s\n',jsonencode( aOut ) );
        fclose( aFid );
        movefile( [aFile '.tmp'],aFile ); % Atomic, so partial files never look complete.
        fprintf( '\n%4d %-12s %-5s %7.1fs %s\n',aId,aOut.name,aOut.status,aOut.seconds,aOut.message );
    end % for iR

end % sameset_entries
