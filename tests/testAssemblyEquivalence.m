function testAssemblyEquivalence
% Independent element-by-element reference, heterogeneous skew tetrahedra.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'src'));
rng(42); p=rand(3,240)*1e-4; e=reshape(1:240,4,[]);
d=mod(1:60,3)+1; sigma=[0 1.5 1e5]; epsilon=[1e-11 0 7e-10];
[G,C]=assembleTetAdmittance(p,e,d,sigma,epsilon);
Gr=zeros(240); Cr=Gr;
for t=1:60
    n=e(:,t); J=p(:,n(2:4))-p(:,n(1));
    grad=J'\[-ones(1,3);eye(3)]';
    K=abs(det(J))/6*(grad'*grad);
    Gr(n,n)=Gr(n,n)+sigma(d(t))*K;
    Cr(n,n)=Cr(n,n)+epsilon(d(t))*K;
end
assert(norm(G-Gr,'fro')/norm(Gr,'fro')<1e-12);
assert(norm(C-Cr,'fro')/norm(Cr,'fro')<1e-12);
fprintf('PASS: vectorized assembly vs independent heterogeneous P1 reference.\n');
end
