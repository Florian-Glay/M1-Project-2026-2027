% Quantify the two separate geometric errors at DC on the same mesh.
addpath('src'); load('simulation/validation/spice_fem_2026-12-06/mesh.mat','p','e','d');
nt=size(e,2); nn=size(p,2); volumes=zeros(nt,1);
for t=1:nt
    volumes(t)=abs(det(p(:,e(2:4,t))-p(:,e(1,t))))/6;
end
pairs=nchoosek(1:4,2); edges=zeros(6*nt,2); tet=zeros(6*nt,1);
for t=1:nt
    idx=(t-1)*6+(1:6); edges(idx,:)=sort(reshape(e(pairs,t),6,2),2); tet(idx)=t;
end
[edgesUnique,~,group]=unique(edges,'rows');
sigma=[1e5 1.5 1e5]; sig=sigma(d(tet)); sig=sig(:);
len2=sum((p(:,edges(:,1))-p(:,edges(:,2))).^2,1)';
for mode=1:2
    if mode==1, weights=volumes(edges(:,1))/2; else, weights=volumes(tet)/2; end
    g=accumarray(group,sig.*weights./len2);
    a=edgesUnique(:,1); b=edgesUnique(:,2);
    G=sparse([a;b;a;b],[a;b;b;a],[g;g;-g;-g],nn,nn);
    free=setdiff(1:nn,[62 652]); v=zeros(nn,1); v(62)=1;
    v(free)=-G(free,free)\G(free,62);
    R=1/(G(62,:)*v);
    fprintf('Legacy mode %d: R=%.12g ohm, error versus 15000 ohm=%.9g %%\n',mode,R,100*(R/15000-1));
end
raw=readmatrix('simulation/validation/spice_fem_2026-12-06/corrected.cir.FD.csv','NumHeaderLines',1);
lines=readlines('simulation/Simul06-Dec-2026_12-39-16/Simul06-Dec-2026_12-39-16.fem');
values=[];
for line=lines'
    v=sscanf(line,'%f'); if numel(v)==5, values(end+1,:)=v'; end %#ok<AGROW>
end
assert(all(abs(raw(:,2)./values(:,1)-1)<.005));
err=100*(10.^((raw(:,3)-values(:,2))/20)-1);
fprintf('Same sweep row comparison: max magnitude error %.9g %%, phase %.9g deg\n',max(abs(err)),max(abs(raw(:,4)-values(:,3))));
fprintf('Exact sense conversion removes %.9g %% scaling\n',100*(10^((-66-20*log10(.0005))/20)-1));
