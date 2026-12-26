addpath(fullfile(pwd,'octave')); octave_startup(pwd);
tic; aCat = CRCat('default'); toc
aFreq = linspace(1,10,20); nOK = 0; nBad = 0;
for i = 1:numel(aCat.list)
  S = aCat.list(i).sameId;
  for k = 1:numel(S)
    j = S(k);
    if i == j || (i < 624 && j < 624), continue; end
    e = aCat.list(i).symSame{k};
    if ~(isa(e,'sym') || aCat.IsCompose(e)), continue; end
    try
    a = CRComp(i,aCat); b = a.Transform(j,aCat);
    ya = a.Eval(aFreq); yb = b.Eval(aFreq);
    catch x, nBad++; printf('ERR %d->%d %s: %s\n',i,j,class(e),x.message); continue; end
    err = max(abs(yb - ya(1,:)),[],2) ./ max(abs(ya(1,:)));
    if ~isempty(err) && all(err < 1e-8), nOK++; else, nBad++; printf('BAD %d->%d %s\n',i,j,mat2str(err',3)); end
  end
end
printf('verified %d ok, %d bad\n', nOK, nBad);
