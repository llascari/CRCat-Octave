function out = export_plain_value(value)
% export_plain_value: portable plain-data form of a CRCat value (sym, cell, struct, numeric).
aIsSym = false;
try
    aIsSym = isa(value,'sym') || strcmp(class(value),'sym');
catch
end

if aIsSym
    aShape = size(value);
    aValues = cell(1,numel(value));
    if exist('OCTAVE_VERSION','builtin') ~= 0
        for iValue = 1:numel(value)
            aValues{iValue} = char(value(iValue));
        end
    else
        aStrings = string(value);
        for iValue = 1:numel(value)
            aValues{iValue} = char(aStrings(iValue));
        end
    end
    out.octave_sym_format = 'CRCat-Octave-Sym-1';
    out.shape = uint32(aShape);
    out.values = aValues;
elseif iscell(value)
    out.octave_cell_format = 'CRCat-Octave-Cell-1';
    out.shape = uint32(size(value));
    out.entries = repmat(struct('kind','none','payload',[]),1,numel(value));
    for iValue = 1:numel(value)
        aValue = value{iValue};
        if ischar(aValue)
            out.entries(iValue).kind = 'char';
            out.entries(iValue).payload = aValue;
        elseif isa(aValue,'sym') || strcmp(class(aValue),'sym')
            out.entries(iValue).kind = 'sym';
            out.entries(iValue).payload = export_plain_value(aValue);
        elseif iscell(aValue)
            out.entries(iValue).kind = 'cell';
            out.entries(iValue).payload = export_plain_value(aValue);
        elseif isstruct(aValue)
            out.entries(iValue).kind = 'struct';
            out.entries(iValue).payload = export_plain_value(aValue);
        elseif isnumeric(aValue) || islogical(aValue)
            out.entries(iValue).kind = 'numeric';
            out.entries(iValue).payload = aValue;
        else
            out.entries(iValue).kind = 'unknown';
            out.entries(iValue).payload = aValue;
        end
    end
elseif isstruct(value)
    out = struct();
    if numel(value) > 1
        out.octave_struct_format = 'CRCat-Octave-StructArray-1';
        out.shape = uint32(size(value));
        out.entries = cell(1,numel(value));
        for iValue = 1:numel(value)
            aNames = fieldnames(value(iValue));
            aEntry = struct();
            for iField = 1:length(aNames)
                aName = aNames{iField};
                aEntry.(aName) = export_plain_value(value(iValue).(aName));
            end
            out.entries{iValue} = aEntry;
        end
        return;
    end
    for iValue = 1:numel(value)
        aNames = fieldnames(value(iValue));
        for iField = 1:length(aNames)
            aName = aNames{iField};
            out(iValue).(aName) = export_plain_value(value(iValue).(aName));
        end
    end
elseif (isnumeric(value) || islogical(value)) && numel(value) ~= 1
    % JSON arrays decode as columns, so keep the shape explicitly.
    out.octave_numeric_format = 'CRCat-Octave-Numeric-1';
    out.class = class(value);
    out.shape = uint32(size(value));
    out.values = double(value(:)');
else
    out = value;
end
end
