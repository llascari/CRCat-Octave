function out = load_catalog_json(theFileName)
% Load and reconstruct an Octave JSON catalog export.

fid = fopen(theFileName,'r');
if fid < 0
    error('JSON catalog not found: %s',theFileName);
end
aText = fread(fid,'*char')';
fclose(fid);

aCatalog = jsondecode(aText);
out = import_catalog_plain(aCatalog);
end
