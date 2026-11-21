function out = strings(varargin)
% MATLAB strings compatibility for scalar/rectangular string arrays.
    if nargin == 0
        out = {''};
        return
    end

    dimensions = cell2mat(varargin);
    if numel(dimensions) == 1
        count = dimensions(1);
        out = reshape(repmat({''}, count, 1), [1 count]);
    else
        count = prod(dimensions);
        out = reshape(repmat({''}, count, 1), dimensions);
    end
end
