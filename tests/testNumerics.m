function testNumerics
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'src'));
% A skew tetrahedron: exact energy for every affine field and any ordering.
p=[0 2 .3 .2;0 0 1.4 .1;0 0 0 .7]*1e-4; e=(1:4)';
[G,C]=assembleTetAdmittance(p,e,1,1.5,7e-10);
v=[.2 -.3 .5]*p+2;
vol=abs(det(p(:,2:4)-p(:,1)))/6;
assert(abs(v*G*v'-1.5*vol*sum([.2 -.3 .5].^2))<1e-18);
assert(norm(G*ones(4,1),inf)<1e-18);
assert(norm(C-G*(7e-10/1.5),'fro')<1e-25);
[G2,C2]=assembleTetAdmittance(p,e([2 1 4 3]),1,1.5,7e-10);
assert(norm(G-G2,'fro')<1e-18 && norm(C-C2,'fro')<1e-25);
% A cube split into six tetrahedra around the body diagonal. Exact linear V.
p=[0 1 0 1 0 1 0 1;0 0 1 1 0 0 1 1;0 0 0 0 1 1 1 1]*1e-4;
e=[1 2 4 8;1 4 3 8;1 3 7 8;1 7 5 8;1 5 6 8;1 6 2 8]';
[G,C]=assembleTetAdmittance(p,e,ones(6,1),1.5,7e-10);
f=logspace(2,10,73); v=p(1,:)'/1e-4;
for k=1:numel(f)
    Y=G+1i*2*pi*f(k)*C;
    Z=1/sum(Y(p(1,:)==1e-4,:)*v);
    ref=1/(1e-4*(1.5+1i*2*pi*f(k)*7e-10));
    assert(abs(Z/ref-1)<1e-12);
end
z=seriesSlabImpedance(f,[2e-5 3e-5],8e-9,[1.5 .2],[7e-10 2e-10]);
ref=2e-5./(8e-9*(1.5+1i*2*pi*f*7e-10))+3e-5./(8e-9*(.2+1i*2*pi*f*2e-10));
assert(max(abs(z./ref-1))<1e-14);
fprintf('PASS: affine energy, orientation, conservation, cube AC (73 frequencies), two layers.\n');
end
