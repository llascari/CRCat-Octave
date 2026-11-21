function out = strlength(value)
% MATLAB strlength compatibility for char and cell arrays.
    if iscell(value)
        out = cellfun(@(x) length(char(x)), value);
    elseif ischar(value)
        out = size(value, 2);
    else
        try
            out = cellfun(@(x) length(char(x)), num2cell(value));
        catch
            out = 0;
        end
    end
end
