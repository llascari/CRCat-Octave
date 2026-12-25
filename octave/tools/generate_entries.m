function generate_entries( theTarget,theIds,theOutDir )
    % generate_entries( Target,Ids,OutDir ): Generate catalog entries Ids of
    % Target ('base' or 'custom') with GNU Octave alone and write one JSON
    % file per entry, OutDir/NNNN.json, with status, timing and the entry in
    % portable plain form. Used by generate_catalog.sh. If the environment
    % variable CRCAT_SKIP_SYNTH is 1, synthesis is skipped (empty symEL) and
    % the message says so; use this only for Ids whose synthesis does not
    % finish, so that the catalog still has their admittance and flagSig.

    warning('off','OctSymPy:sym:rationalapprox');
    if ~exist( theOutDir,'dir' )
        mkdir( theOutDir );
    end % if ~exist

    aCat = CRCat('empty',0);
    aSkipSynth = strcmp( getenv('CRCAT_SKIP_SYNTH'),'1' );
    aReport = aCat.ProbeFill( theTarget,theIds,aSkipSynth );
    aVer = pkg('list','symbolic');
    aSymPy = pycall_sympy__('return sp.__version__,');

    for iR = 1:numel( aReport )
        aId = aReport(iR).id;
        aOut = struct();
        aOut.format = 'CRCat-Octave-Entry-1';
        aOut.target = theTarget;
        aOut.id = aId;
        aOut.name = aReport(iR).name;
        if aReport(iR).ok
            aOut.status = 'ok';
        else
            aOut.status = 'error';
        end % if ok
        aOut.message = aReport(iR).message;
        if aSkipSynth && aReport(iR).ok
            aOut.message = 'synthesis skipped';
        end % if aSkipSynth
        aOut.seconds = round( 10*aReport(iR).seconds )/10;
        aOut.tools = sprintf( 'Octave %s, symbolic %s, SymPy %s', ...
            OCTAVE_VERSION,aVer{1}.version,aSymPy );
        aOut.entry = export_plain_value( aCat.list(aId) );
        aFile = fullfile( theOutDir,sprintf('%04d.json',aId) );
        aFid = fopen( [aFile '.tmp'],'w' );
        fprintf( aFid,'%s\n',jsonencode( aOut ) );
        fclose( aFid );
        movefile( [aFile '.tmp'],aFile ); % Atomic, so partial files never look complete.
        fprintf( '%4d %-12s %-5s %7.1fs %s\n',aId,aOut.name,aOut.status,aOut.seconds,aOut.message );
    end % for iR

end % generate_entries

%!test
%! state = warning('query','OctSymPy:sym:rationalapprox');
%! restore = onCleanup(@() warning(state));
%! warning('off','OctSymPy:sym:rationalapprox');
%! cat = CRCat('empty',0);
%! report = cat.ProbeFill('base',331);
%! assert(report.ok,report.message);
%! assert(size(cat.list(331).symEL),[1 5]);
%! freq = [1/16 1/8 1/4 1/2 1 2 3 4 5 6 8 10 12 16];
%! for el = [3 2 5 7 1; 2 3 3 5 4].'
%!     comp = CRComp(331,cat,el.');
%!     err = comp.Fit(comp.Nodal(freq,cat),freq);
%!     assert(isscalar(err) && err < 1e-10);
%!     assert(norm(comp.valEL - el.',inf) < 1e-7*norm(el,inf));
%! endfor
