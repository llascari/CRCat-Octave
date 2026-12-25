function out = import_plain_batch( value )
% import_plain_batch: same as import_plain_value, but converts all symbolic
% expressions in value with a single SymPy call, which is much faster than
% one call per expression. CRCat symbol names (R*, L*, C*, aN, bN, s) are
% always parsed as plain Symbols, never as SymPy functions or constants.

    aSpecs = {};
    [ aMarked,aSpecs ] = MarkSym( value,aSpecs );
    aCache = cell( 1,numel(aSpecs) );
    aToDo = find( cellfun( @(c) ~isempty(c{2}),aSpecs ) );
    if ~isempty( aToDo )
        aParts = cell( 1,numel(aToDo) );
        for iT = 1:numel( aToDo )
            aParts{iT} = jsonencode( { aSpecs{aToDo(iT)}{1},aSpecs{aToDo(iT)}{2} } );
        end % for iT
        % Encoded values are column-major (MATLAB order); sp.Matrix fills rows.
        aCode = { 'import json, re'
                  'pat = re.compile(r"\b([RLC]\w*|[ab]\d+|s)\b(?!\s*\()")'
                  'def conv(v):'
                  '    return sp.sympify(v, locals={n: sp.Symbol(n) for n in pat.findall(v)})'
                  'out = []'
                  'for shp, vals in json.loads(_ins[0]):'
                  '    ex = [conv(v) for v in vals]'
                  '    out.append(ex[0] if shp == [1, 1] else sp.Matrix(shp[1], shp[0], ex).T)'
                  'return out,' };
        % The symbolic package reads each reply in time quadratic in its
        % size, so convert in chunks of bounded total length.
        aChunk = 20000;
        aLen = cumsum( cellfun( @numel,aParts ) );
        iFirst = 1;
        while iFirst <= numel( aToDo )
            iLast = max( iFirst,find( aLen - aLen(iFirst) + numel(aParts{iFirst}) <= aChunk,1,'last' ) );
            aSyms = pycall_sympy__( aCode,[ '[' strjoin(aParts(iFirst:iLast),',') ']' ] );
            aCache( aToDo(iFirst:iLast) ) = aSyms;
            iFirst = iLast + 1;
        end % while iFirst
    end % if ~isempty
    for iS = 1:numel( aSpecs )
        if isempty( aSpecs{iS}{2} )
            aCache{iS} = sym( zeros( aSpecs{iS}{1} ) );
        end % if isempty
    end % for iS
    out = import_plain_value( aMarked,aCache );

end % import_plain_batch


function [ theOut,theSpecs ] = MarkSym( theValue,theSpecs )
    % Replace each encoded sym with a reference into theSpecs.
    theOut = theValue;
    if isstruct( theValue )
        if numel( theValue ) == 1 && isfield( theValue,'octave_sym_format' )
            aShape = reshape( double(theValue.shape),1,[] );
            if numel( aShape ) == 1
                aShape = [ 1 aShape ];
            end % if numel
            aValues = {};
            if isfield( theValue,'values' )
                aValues = theValue.values;
                if ischar( aValues )
                    aValues = { aValues };
                elseif ~iscell( aValues )
                    aValues = {};
                end % if ischar
            end % if isfield
            theSpecs{end+1} = { aShape,reshape(aValues,1,[]) };
            theOut = struct( 'octave_sym_ref',numel(theSpecs) );
            return;
        end % if numel
        aNames = fieldnames( theValue );
        for iV = 1:numel( theValue )
            for iF = 1:numel( aNames )
                [ aNew,theSpecs ] = MarkSym( theValue(iV).(aNames{iF}),theSpecs );
                theOut(iV).(aNames{iF}) = aNew;
            end % for iF
        end % for iV
    elseif iscell( theValue )
        for iV = 1:numel( theValue )
            [ theOut{iV},theSpecs ] = MarkSym( theValue{iV},theSpecs );
        end % for iV
    end % if isstruct
end % MarkSym

%!test
%! syms Ra Ca Rb Cb
%! aM = [Ra Ca Rb; Cb Ra*Cb 2];
%! aEnc = struct('m',export_plain_value(aM),'r',export_plain_value([Ra Cb]));
%! aOut = import_plain_batch(aEnc);
%! assert(isequal(aOut.m,aM));
%! assert(isequal(aOut.r,[Ra Cb]));
%! assert(isequal(aOut.m,import_plain_value(aEnc.m)));
