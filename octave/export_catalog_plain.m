function out = export_catalog_plain(theCat)
% Export a CRCat object to plain MATLAB/Octave-compatible data.

out.octave_catalog_format = 'CRCat-Octave-Catalog-1';
out.fUnit = theCat.fUnit;
out.fMult = double(theCat.fMult);
out.resUnit = theCat.resUnit;
out.indUnit = theCat.indUnit;
out.capUnit = theCat.capUnit;
out.list = export_plain_value(theCat.list);
end

