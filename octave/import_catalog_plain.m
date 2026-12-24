function out = import_catalog_plain(theCatalog)
% Reconstruct symbolic data from an exported Octave catalog.

out.octave_catalog_format = theCatalog.octave_catalog_format;
out.fUnit = import_plain_value(theCatalog.fUnit);
out.fMult = import_plain_value(theCatalog.fMult);
out.resUnit = import_plain_value(theCatalog.resUnit);
out.indUnit = import_plain_value(theCatalog.indUnit);
out.capUnit = import_plain_value(theCatalog.capUnit);
out.list = import_plain_batch(theCatalog.list);
end

