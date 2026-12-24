function out = import_plain_value(value,cache)
% import_plain_value: reconstruct a value written by export_plain_value.
% cache (optional) holds syms for octave_sym_ref markers (see import_plain_batch).
if nargin < 2
    cache = {};
end
if isstruct(value) && numel(value) == 1 && isfield(value,'octave_sym_ref')
    out = cache{value.octave_sym_ref};
    return;
end
if isstruct(value)
    if isfield(value,'octave_struct_format') && ...
       ischar(value.octave_struct_format) && ...
       strcmp(value.octave_struct_format,'CRCat-Octave-StructArray-1')
        aShape = reshape(double(value.shape),1,[]);
        aRaw = value.entries;
        if isstruct(aRaw) % jsondecode merges objects with identical keys into a struct array.
            aRaw = num2cell(aRaw);
        end
        aCount = numel(aRaw);
        aEntries = cell(1,aCount);
        for iEntry = 1:aCount
            aEntries{iEntry} = import_plain_value(aRaw{iEntry},cache);
        end
        aFirstEntry = aEntries{1};
        out = repmat(aFirstEntry,aShape);
        for iEntry = 2:aCount
            out(iEntry) = aEntries{iEntry};
        end
        return;
    end

    if isfield(value,'octave_cell_format') && ...
       ischar(value.octave_cell_format) && ...
       strcmp(value.octave_cell_format,'CRCat-Octave-Cell-1')
        aShape = double(value.shape);
        out = cell(aShape);
        for iEntry = 1:numel(value.entries)
            aEntry = value.entries(iEntry);
            switch aEntry.kind
                case 'char'
                    aPayload = aEntry.payload;
                case 'sym'
                    aPayload = import_plain_value(aEntry.payload,cache);
                case 'cell'
                    aPayload = import_plain_value(aEntry.payload,cache);
                case 'struct'
                    aPayload = import_plain_value(aEntry.payload,cache);
                otherwise
                    aPayload = aEntry.payload;
            end
            out{iEntry} = aPayload;
        end
        out = reshape(out,aShape);
        return;
    end

    if isfield(value,'octave_numeric_format') && ...
       ischar(value.octave_numeric_format) && ...
       strcmp(value.octave_numeric_format,'CRCat-Octave-Numeric-1')
        aShape = reshape(double(value.shape),1,[]);
        out = cast(reshape(double(value.values),aShape),value.class);
        return;
    end

    if isfield(value,'octave_sym_format') && ...
       ischar(value.octave_sym_format) && ...
       strcmp(value.octave_sym_format,'CRCat-Octave-Sym-1')
        aShape = reshape(double(value.shape),1,[]);
        if isfield(value,'values')
            aValues = value.values;
            if ischar(aValues)
                aValues = {aValues};
            elseif iscell(aValues)
                aValues = aValues(:)';
            else
                aValues = num2cell(aValues);
            end
        else
            aLengths = reshape(double(value.lengths),1,[]);
            aValues = cell(1,numel(aLengths));
            aText = reshape(value.text',1,[]);
            aOffset = 0;
            for iValue = 1:numel(aLengths)
                aLength = aLengths(iValue);
                aValues{iValue} = aText(aOffset+1:aOffset+aLength);
                aOffset = aOffset+aLength;
            end
        end
        aCount = numel(aValues);
        if aCount == 0
            out = sym([]);
            return;
        end
        aSym = sym(zeros(1,aCount));
        for iValue = 1:aCount
            aSym(iValue) = sym(aValues{iValue});
        end
        if numel(aShape) == 1
            aShape = [1 aShape];
        end
        out = reshape(aSym,aShape);
        return;
    end

    out = repmat(struct(),size(value));
    for iValue = 1:numel(value)
        aNames = fieldnames(value(iValue));
        for iField = 1:length(aNames)
            aName = aNames{iField};
            out(iValue).(aName) = import_plain_value(value(iValue).(aName),cache);
        end
    end
elseif iscell(value)
    out = cell(size(value));
    for iValue = 1:numel(value)
        out{iValue} = import_plain_value(value{iValue},cache);
    end
else
    out = value;
end
end
