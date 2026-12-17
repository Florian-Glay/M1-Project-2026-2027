function testRCFrequencyParallel
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'src'));
n=1200;
G=spdiags([-ones(n,1),3*ones(n,1),-ones(n,1)],-1:1,n,n);
C=speye(n)*1e-8; b=sparse(1,1,1,n,1); f=logspace(2,7,9)';
[serial,z]=solveRCFrequencies(G,C,b,f,1);
[candidate,q,info]=solveRCFrequencies(G,C,b,f,2);
assert(max(abs(candidate-serial),[],'all')<1e-12);
assert(max(abs(q-z))<1e-12);
[limited,~,cap]=solveRCFrequencies(G,C,b,f,12,0);
assert(cap.workers==1 && max(abs(limited-serial),[],'all')<1e-12);
if info.workers>1
    fprintf('PASS: parallel and serial potentials/impedance agree; memory cap respected.\n');
else
    fprintf('PASS: serial fallback and memory cap. Parallel execution not tested: %s\n',info.reason);
end
end
