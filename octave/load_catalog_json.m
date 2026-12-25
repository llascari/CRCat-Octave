function out = load_catalog_json(theFileName)
% Load and reconstruct an Octave JSON catalog export.
% The JSON file is the portable, authoritative catalog. Rebuilding the
% symbolic data from it is slow, so the result is also kept in a binary
% cache in the user's cache folder (XDG_CACHE_HOME, LOCALAPPDATA, or
% ~/.cache), keyed by the JSON contents and the Octave and symbolic package
% versions. The cache is never required; delete it at any time.

fid = fopen(theFileName,'r');
if fid < 0
    error('JSON catalog not found: %s',theFileName);
end
aText = fread(fid,'*char')';
fclose(fid);

aCacheFile = CacheFileName(theFileName,aText);
if ~isempty(aCacheFile) && exist(aCacheFile,'file') == 2
    try
        aLoaded = load(aCacheFile);
        out = aLoaded.out;
        return;
    catch
        % Unreadable cache; rebuild below.
    end
end

aCatalog = jsondecode(aText);
out = import_catalog_plain(aCatalog);

if ~isempty(aCacheFile)
    try
        aDir = fileparts(aCacheFile);
        if ~exist(aDir,'dir')
            mkdir(aDir);
        end
        save('-binary',[aCacheFile '.tmp'],'out');
        movefile([aCacheFile '.tmp'],aCacheFile);
    catch
        % Caching is optional (e.g., read-only home folder).
    end
end
end


function theName = CacheFileName(theFileName,theText)
theName = '';
aBase = getenv('XDG_CACHE_HOME');
if isempty(aBase)
    aBase = getenv('LOCALAPPDATA');
end
if isempty(aBase)
    aHome = getenv('HOME');
    if isempty(aHome)
        return;
    end
    aBase = fullfile(aHome,'.cache');
end
aSymbolic = pkg('list','symbolic');
aSymVersion = '';
if ~isempty(aSymbolic)
    aSymVersion = aSymbolic{1}.version;
end
% Bump aLoader when the JSON import changes, so stale caches are not used.
aLoader = 'import-2';
aKey = hash('md5',[theText OCTAVE_VERSION aSymVersion aLoader]);
[~,aName] = fileparts(theFileName);
theName = fullfile(aBase,'crcat-octave',[aName '-' aKey '.bin']);
end
