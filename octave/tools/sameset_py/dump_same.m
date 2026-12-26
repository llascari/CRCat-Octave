function dump_same(outf)
  % MATLAB only, from the repository root: dump_same('same_ref.json')
  s = load(fullfile('@CRCat','Catalogs','ABaseCatalog.mat'));
  f = fieldnames(s); c = s.(f{1}); L = c.list;
  out = cell(1,numel(L));
  for i=1:numel(L)
    e = L(i); r=struct; r.id=i; r.sameId=e.sameId; n=numel(e.symSame);
    r.code=cell(1,n); r.rows=zeros(1,n); r.len=zeros(1,n);
    for k=1:n
      v=e.symSame{k};
      if ischar(v)||isstring(v), r.code{k}=char(v);
      elseif isempty(v), r.code{k}='EMPTY';
      else, r.code{k}='SYM'; r.rows(k)=size(v,1); end
    end
    out{i}=r;
  end
  fid=fopen(outf,'w'); fprintf(fid,'%s',jsonencode(out)); fclose(fid);
end
