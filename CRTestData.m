function theOut = CRTestData( theAction,theFileName,theVars )
    % CRTestData: Load or save test fixture variables. jcr-octave 2026
    %   S = CRTestData('load',FileName): Load the variables saved in FileName
    %       into the fields of S, as load(FileName) does.
    %   CRTestData('save',FileName,S): Save the fields of S to FileName.
    %   CRTestData('tojson',FileName): Convert the MAT file FileName to the
    %       portable JSON form (run under MATLAB).
    %   T = CRTestData('isequal',A,B): isequal(A,B) under MATLAB. Under Octave,
    %       sym arrays (also inside structs) are compared by value at random
    %       rational points, with rows compared as sets: SymPy returns the
    %       same solutions as MATLAB, but in other forms and row orders.
    % MATLAB uses FileName (a MAT file) as given. GNU Octave cannot read the
    % MATLAB objects in those files, so under Octave the fixtures are kept in
    % portable JSON files of the same name with extension .json (the format
    % of export_plain_value; CRCat objects in the catalog format).
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    aIsOctave = exist( 'OCTAVE_VERSION','builtin' ) ~= 0;
    aRoot = fileparts( mfilename('fullpath') );
    addpath( fullfile(aRoot,'octave') );
    if ischar( theFileName )
        [ aDir,aBase ] = fileparts( theFileName );
        aJsonName = fullfile( aDir,[aBase '.json'] );
    end % if ischar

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
        case 'isequal'
            if ~aIsOctave
                theOut = isequal( theFileName,theVars );
            else
                theOut = SymEquiv( theFileName,theVars );
            end % if ~aIsOctave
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


function theEqual = SymEquiv( theA,theB )
    if isstruct( theA ) && isstruct( theB )
        aNames = fieldnames( theA );
        theEqual = isequal( size(theA),size(theB) ) && isequal( sort(aNames),sort(fieldnames(theB)) );
        for iS = 1:numel( theA )
            for iN = 1:numel( aNames )
                if ~theEqual
                    return;
                end % if ~theEqual
                theEqual = SymEquiv( theA(iS).(aNames{iN}),theB(iS).(aNames{iN}) );
            end % for iN
        end % for iS
    elseif isa( theA,'sym' ) && isa( theB,'sym' )
        theEqual = isequal( size(theA),size(theB) );
        if ~theEqual || isequal( theA,theB )
            return;
        end % if ~theEqual
        aVars = symvar( [ theA(:); theB(:) ] );
        aState = rand( 'state' );
        rand( 'state',1 );
        for iTrial = 1:3
            aVals = sym( randi([11 97],1,numel(aVars)) ) ./ sym( randi([11 97],1,numel(aVars)) );
            aNumA = double( subs(theA,aVars,aVals) );
            aNumB = double( subs(theB,aVars,aVals) );
            aUsed = false( 1,rows(aNumB) );
            for iR = 1:rows( aNumA )
                aHit = find( ~aUsed & all( abs(aNumB - aNumA(iR,:)) <= 1e-9*max(1,abs(aNumA(iR,:))),2 )',1 );
                if isempty( aHit )
                    theEqual = false;
                    rand( 'state',aState );
                    return;
                end % if isempty
                aUsed(aHit) = true;
            end % for iR
        end % for iTrial
        rand( 'state',aState );
    else
        theEqual = isequal( theA,theB );
    end % if isstruct
end % SymEquiv
