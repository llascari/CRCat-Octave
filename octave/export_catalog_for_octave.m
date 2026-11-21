function export_catalog_for_octave(theRepoRoot,theStartIndex,theEndIndex)
% Re-export the MATLAB catalogs as plain-data Octave catalogs.
% Run under MATLAB: export_catalog_for_octave('/path/to/CRCat-Octave')

if nargin < 1
    theRepoRoot = fileparts(fileparts(mfilename('fullpath')));
end
if nargin < 2
    theStartIndex = 1;
end
if nargin < 3
    theEndIndex = inf;
end

addpath(theRepoRoot);
addpath(fullfile(theRepoRoot,'@CRCat'));
addpath(fullfile(theRepoRoot,'octave'));

aDestinationDir = fullfile(theRepoRoot,'octave','Catalogs');
if ~exist(aDestinationDir,'dir')
    mkdir(aDestinationDir);
end

aBaseDestination = fullfile(aDestinationDir,'ABaseCatalog.mat');
aCustomDestination = fullfile(aDestinationDir,'ACustomCatalog.mat');
aDefaultDestination = fullfile(aDestinationDir,'ADefaultCatalog.mat');

aBaseCat = CRCat('base_nock',0);
aFinalIndex = min(numel(aBaseCat.list),theEndIndex);
aBasePlain = export_catalog_plain_properties(aBaseCat);
aBasePlain.list = export_plain_value(aBaseCat.list(theStartIndex:aFinalIndex));
theCat = aBasePlain;
save(aBaseDestination,'theCat','-v7.3');
if exist('jsonencode','builtin') ~= 0
    fid = fopen(strrep(aBaseDestination,'.mat','.json'),'w');
    if fid >= 0
        fwrite(fid,jsonencode(aBasePlain,'PrettyPrint',true),'char');
        fclose(fid);
    end
end
fprintf('Exported base catalog entries %d/%d\n',aFinalIndex,numel(aBaseCat.list));

aCustomCat = CRCat('custom_nock',0);
aCustomPlain = export_catalog_plain_properties(aCustomCat);
aCustomPlain.list = export_plain_value(aCustomCat.list);
theCat = aCustomPlain;
save(aCustomDestination,'theCat','-v7');
if exist('jsonencode','builtin') ~= 0
    fid = fopen(strrep(aCustomDestination,'.mat','.json'),'w');
    if fid >= 0
        fwrite(fid,jsonencode(aCustomPlain,'PrettyPrint',true),'char');
        fclose(fid);
    end
end

fprintf('Exported Octave base catalog: %s\n',aBaseDestination);
fprintf('Exported Octave custom catalog: %s\n',aCustomDestination);
end


function out = export_catalog_plain_properties(theCat)
out.octave_catalog_format = 'CRCat-Octave-Catalog-1';
out.fUnit = theCat.fUnit;
out.fMult = theCat.fMult;
out.resUnit = theCat.resUnit;
out.indUnit = theCat.indUnit;
out.capUnit = theCat.capUnit;
end


function out = export_plain_value(value)
aIsSym = false;
try
    aIsSym = isa(value,'sym') || strcmp(class(value),'sym');
catch
end

if aIsSym
    aShape = size(value);
    aValues = cell(1,numel(value));
    aStrings = string(value);
    for iValue = 1:numel(value)
        aValues{iValue} = char(aStrings(iValue));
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
    out = repmat(struct(),size(value));
    for iValue = 1:numel(value)
        aNames = fieldnames(value(iValue));
        for iField = 1:length(aNames)
            aName = aNames{iField};
            out(iValue).(aName) = export_plain_value(value(iValue).(aName));
        end
    end
else
    out = value;
end
end
