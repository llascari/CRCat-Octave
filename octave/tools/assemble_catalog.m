function theCat = assemble_catalog( theTarget,theBuildDir,theOutFile )
    % Cat = assemble_catalog( Target,BuildDir,OutFile ): Build a catalog
    % from the per-entry JSON files written by generate_catalog.sh. The
    % network definitions are taken fresh from the CRCat source; a generated
    % entry is used only if it is 'ok' and its name, nodes and element
    % variables match the source. Entries without usable results keep only
    % their definitions (empty flagSig), so they are regenerated later.
    % If OutFile is passed, the catalog is written there as portable JSON.

    warning('off','OctSymPy:sym:rationalapprox');
    aCat = CRCat('empty',0);
    aCat.ProbeFill( theTarget,[] ); % Initialize the definitions only.
    aList = aCat.list;
    aFields = { 'symC','symA','symB','symEL','testEL','flagSig','symZeros','symPoles' };

    aNumUsed = 0;
    aProblems = {};
    for iId = 1:numel( aList )
        aFile = fullfile( theBuildDir,sprintf('%04d.json',iId) );
        if exist( aFile,'file' ) ~= 2
            continue;
        end % if exist
        aRecord = jsondecode( fileread(aFile) );
        if ~strcmp( aRecord.status,'ok' )
            aProblems{end+1} = sprintf( '%d %s: %s',iId,aRecord.name,aRecord.message ); %#ok<AGROW>
            continue;
        end % if ~strcmp
        aEntry = import_plain_batch( aRecord.entry );
        if ~strcmp( aEntry.name,aList(iId).name ) || ...
           ~isequal( double(aEntry.nodes),double(aList(iId).nodes) ) || ...
           ~strcmp( SymNames(aEntry.symVn),SymNames(aList(iId).symVn) )
            aProblems{end+1} = sprintf( '%d %s: stale, definition changed',iId,aList(iId).name ); %#ok<AGROW>
            continue;
        end % if ~strcmp
        for iF = 1:numel( aFields )
            aList(iId).(aFields{iF}) = aEntry.(aFields{iF});
        end % for iF
        aNumUsed = aNumUsed + 1;
    end % for iId

    aData = struct( 'fUnit',aCat.fUnit,'fMult',aCat.fMult,'resUnit',aCat.resUnit, ...
                    'indUnit',aCat.indUnit,'capUnit',aCat.capUnit );
    aData.list = aList;
    theCat = aCat.FromCatalogData( aData );
    fprintf( 'Assembled %s catalog: %d of %d entries generated.\n',theTarget,aNumUsed,numel(aList) );
    for iP = 1:numel( aProblems )
        fprintf( '   %s\n',aProblems{iP} );
    end % for iP

    if nargin >= 3 && ~isempty( theOutFile )
        aFid = fopen( theOutFile,'w' );
        fprintf( aFid,'%s\n',jsonencode( export_catalog_plain(theCat) ) );
        fclose( aFid );
        fprintf( 'Wrote %s\n',theOutFile );
    end % if nargin

end % assemble_catalog


function theNames = SymNames( theSym )
    theNames = strjoin( arrayfun( @(i) char(theSym(i)),1:numel(theSym),'UniformOutput',false ),',' );
end % SymNames
