function out = import_catalog_plain(theCatalog)
% Reconstruct symbolic data from an exported Octave catalog.

out.octave_catalog_format = theCatalog.octave_catalog_format;
out.fUnit = import_plain_value(theCatalog.fUnit);
out.fMult = import_plain_value(theCatalog.fMult);
out.resUnit = import_plain_value(theCatalog.resUnit);
out.indUnit = import_plain_value(theCatalog.indUnit);
out.capUnit = import_plain_value(theCatalog.capUnit);
out.list = import_plain_value(theCatalog.list);
end


function out = import_plain_value(value)
if isstruct(value)
    if isfield(value,'octave_struct_format') && ...
       ischar(value.octave_struct_format) && ...
       strcmp(value.octave_struct_format,'CRCat-Octave-StructArray-1')
        aShape = double(value.shape);
        aCount = numel(value.entries);
        aEntries = cell(1,aCount);
        for iEntry = 1:aCount
            aEntries{iEntry} = import_plain_value(value.entries{iEntry});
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
                    aPayload = import_plain_value(aEntry.payload);
                case 'cell'
                    aPayload = import_plain_value(aEntry.payload);
                case 'struct'
                    aPayload = import_plain_value(aEntry.payload);
                otherwise
                    aPayload = aEntry.payload;
            end
            out{iEntry} = aPayload;
        end
        out = reshape(out,aShape);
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
            out(iValue).(aName) = import_plain_value(value(iValue).(aName));
        end
    end
elseif iscell(value)
    out = cell(size(value));
    for iValue = 1:numel(value)
        out{iValue} = import_plain_value(value{iValue});
    end
else
    out = value;
end
end
