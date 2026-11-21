function octave_startup(theRepoRoot)
% Initialize CRCat for GNU Octave.
% Run: octave --eval "octave_startup(pwd); CRCatTest"
    if nargin < 1
        theRepoRoot = fileparts(fileparts(mfilename('fullpath')));
    end

    pkg load symbolic
    addpath(fullfile(theRepoRoot, 'octave'));
    addpath(fullfile(theRepoRoot, 'octave', 'compat'));
    addpath(theRepoRoot);
    addpath(fullfile(theRepoRoot, '@CRCat'));
end
