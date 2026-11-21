function out = isstring(value)
% CRCat portability helper: recognize text accepted as MATLAB string data.
    out = ischar(value) || iscell(value);
end
