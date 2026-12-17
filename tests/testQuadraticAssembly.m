function testQuadraticAssembly
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'src'));
p=[0 1 0 0;0 0 1 0;0 0 0 1]; e=(1:4)';
[G,C,p2,edges]=assembleQuadraticTetAdmittance(p,e,1,2,3);
assert(size(p2,2)==10 && size(edges,1)==6);
v=p2(1,:).^2;
% Integral on the unit tetrahedron: integral 4*x^2 dV = 1/15.
assert(abs(v*G*v'-2/15)<1e-13);
assert(norm(G*ones(10,1),inf)<1e-13);
assert(norm(C-1.5*G,'fro')<1e-13);
% Affine energy and reversed tetrahedron orientation.
v=[2 3 4]*p2+5;
assert(abs(v*G*v'-2*(4+9+16)/6)<1e-12);
[Gr,Cr,pr]=assembleQuadraticTetAdmittance(p,e([2 1 3 4]),1,2,3);
assert(isequal(pr,p2));
assert(norm(Gr-G,'fro')<1e-13 && norm(Cr-C,'fro')<1e-13);
% A zero-volume element from a COMSOL boundary feature is ignored while the
% valid element still contributes a finite circuit.
warningState = warning('query','BIOCAD:DegenerateTetSkipped');
warning('off',warningState.identifier);
warningGuard = onCleanup(@() warning(warningState.state,warningState.identifier));
eWithDegenerate=[e,[1;1;2;3]];
[Gd,Cd]=assembleQuadraticTetAdmittance(p,eWithDegenerate,[1;1],2,3);
assert(all(isfinite(nonzeros(Gd))) && all(isfinite(nonzeros(Cd))));
% Conforming six-tetrahedron cube: shared edge DOFs and terminal current.
p=[0 1 0 1 0 1 0 1;0 0 1 1 0 0 1 1;0 0 0 0 1 1 1 1];
e=[1 2 4 8;1 4 3 8;1 3 7 8;1 7 5 8;1 5 6 8;1 6 2 8]';
[G,C,p2]=assembleQuadraticTetAdmittance(p,e,ones(6,1),2,3e-9);
source=find(p2(1,:)==1); ground=find(p2(1,:)==0);
free=setdiff(1:size(p2,2),[source ground]);
for f=[100 1e6 1e10]
    Y=G+1i*2*pi*f*C; v=zeros(size(p2,2),1); v(source)=1;
    v(free)=-Y(free,free)\sum(Y(free,source),2);
    impedance=1/sum(Y(source,:)*v);
    assert(abs(impedance*(2+1i*2*pi*f*3e-9)-1)<1e-12);
end
fprintf('PASS: quadratic tetrahedron exact polynomial energy, conservation and orientation.\n');
end
