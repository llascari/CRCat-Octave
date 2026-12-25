function theOut = CRTestData( theAction,theFileName,theVars )
    % CRTestData: Load or save test fixture variables. jcr-octave 2026
    %   S = CRTestData('load',FileName): Load the variables saved in FileName
    %       into the fields of S, as load(FileName) does.
    %   CRTestData('save',FileName,S): Save the fields of S to FileName.
    %   CRTestData('tojson',FileName): Convert the MAT file FileName to the
    %       portable JSON form (run under MATLAB).
    % MATLAB uses FileName (a MAT file) as given. GNU Octave cannot read the
    % MATLAB objects in those files, so under Octave the fixtures are kept in
    % portable JSON files of the same name with extension .json (the format
    % of export_plain_value; CRCat objects in the catalog format).
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    aIsOctave = exist( 'OCTAVE_VERSION','builtin' ) ~= 0;
    aRoot = fileparts( mfilename('fullpath') );
    addpath( fullfile(aRoot,'octave') );
    [ aDir,aBase ] = fileparts( theFileName );
    aJsonName = fullfile( aDir,[aBase '.json'] );

    switch theAction
        case 'load'
            if ~aIsOctave
                theOut = load( theFileName );
                return;
            end % if ~aIsOctave
            aData = jsondecode( fileread(aJsonName) );
            theOut = struct();
            aNames = fieldnames( aData );
            for iN = 1:numel( aNames )
                aValue = aData.(aNames{iN});
                if isstruct( aValue ) && isfield( aValue,'octave_catalog_format' )
                    aCat = CRCat( 'empty',0 );
                    theOut.(aNames{iN}) = aCat.FromCatalogData( aValue );
                else
                    theOut.(aNames{iN}) = import_plain_batch( aValue );
                end % if isstruct
            end % for iN
        case 'save'
            if ~aIsOctave
                save( theFileName,'-struct','theVars' );
                return;
            end % if ~aIsOctave
            WriteJson( aJsonName,theVars );
        case 'tojson'
            WriteJson( aJsonName,load(theFileName) );
        otherwise
            error( 'CRTestData: unknown action ''%s''.',theAction );
    end % switch

end % CRTestData


function WriteJson( theFileName,theVars )
    aOut = struct();
    aNames = fieldnames( theVars );
    for iN = 1:numel( aNames )
        aValue = theVars.(aNames{iN});
        if isa( aValue,'CRCat' )
            aOut.(aNames{iN}) = export_catalog_plain( aValue );
        elseif isa( aValue,'string' )
            aOut.(aNames{iN}) = export_plain_value( cellstr(aValue) );
        else
            aOut.(aNames{iN}) = export_plain_value( aValue );
        end % if isa
    end % for iN
    aFid = fopen( [theFileName '.tmp'],'w' );
    fprintf( aFid,'%s\n',jsonencode(aOut) );
    fclose( aFid );
    movefile( [theFileName '.tmp'],theFileName );
end % WriteJson
