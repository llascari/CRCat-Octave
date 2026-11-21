function out = string(value)
% MATLAB string compatibility for the CRCat Octave port.
    if nargin == 0
        out = '';
        return
    end

    if ischar(value)
        out = value;
        return
    end

    if iscell(value)
        out = cellfun(@stringScalar, value, 'UniformOutput', false);
        return
    end

    if isnumeric(value) || islogical(value)
        out = cellfun(@num2str, num2cell(value), 'UniformOutput', false);
        if isscalar(out)
            out = out{1};
        end
        return
    end

    try
        out = char(value);
    catch
        out = num2str(value);
    end
end

function out = stringScalar(value)
    if ischar(value)
        out = value;
    elseif iscell(value)
        out = value;
    elseif isnumeric(value) || islogical(value)
        out = num2str(value);
    else
        try
            out = char(value);
        catch
            out = num2str(value);
        end
    end
end
