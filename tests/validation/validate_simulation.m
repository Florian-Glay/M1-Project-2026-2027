% Run from repository root: addpath('tests/validation'); validate_simulation
addpath('src','utils','tests'); testNumerics;
load('simulation/validation/spice_fem_2026-12-06/mesh.mat','p','e','d');
folder=fullfile('simulation','Simul06-Dec-2026_12-39-16');
base='Simul06-Dec-2026_12-39-16';
old=CompareResults(folder,'Reference','FEM');
fprintf('Original max magnitude error %.9g %%\n',old.cmp.SPICE.maxErrMag);
coord=readmatrix(fullfile(folder,[base '.cor']),'FileType','text');
assert(size(p,2)==size(coord,1) && max(abs(p'-coord(:,2:4)),[],'all')<=.51e-6, ...
    'Regenerated mesh does not match archived rounded coordinates.');
global fem_mesh_p fem_mesh_t fem_mesh_e;
fem_mesh_p=p; fem_mesh_t=d(:); fem_mesh_e=e-1;
tlm.conf.Cell=0; tlm.conf.points=2; tlm.conf.Name=fullfile('simulation','validation','spice_fem_2026-12-06','corrected');
tlm.ind.pt.elec2=62; tlm.ind.pt.elec1=652;
tlm.dom.sig=[1e5 1.5 1e5]; tlm.dom.eps=[8.8541878128e-12 80*8.8541878128e-12 8.8541878128e-12];
tlm.var.v0=.025; tlm.var.frequence=struct('step',9,'min',100,'max',1e10);
[tlm,~]=Remplissage3Dnew(tlm,[]);
[tlm,~]=CalculRC3D(tlm,[]);
[tlm,~]=EcriNetList3Dnew(tlm,[]);
[G,C]=assembleTetAdmittance(p,e,d,tlm.dom.sig,tlm.dom.eps);
f=old.raw.SPICE.f; % exact AC sweep, FEM export rounded its frequency labels
Z=zeros(size(f)); free=setdiff(1:size(p,2),[62 652]);
for k=1:numel(f)
    Y=G+1i*2*pi*f(k)*C; v=zeros(size(p,2),1); v(62)=1;
    v(free)=-Y(free,free)\Y(free,62);
    Z(k)=1/(Y(62,:)*v);
end
err=100*abs(abs(Z)./abs(old.data.FEM.Z)-1);
fprintf('P1 point-electrode, paired sweep rows: max magnitude error %.9g %%\n',max(err));
writetable(table(f,real(Z),imag(Z),err,'VariableNames',{'Hz','ReZ','ImZ','ErrorPct'}),'simulation/validation/spice_fem_2026-12-06/direct_p1.csv');
save('simulation/validation/spice_fem_2026-12-06/validation.mat','Z','f','err');
copyfile(fullfile(folder,[base '.fem']),'simulation/validation/spice_fem_2026-12-06/corrected.fem');
copyfile(fullfile(folder,[base '.ana']),'simulation/validation/spice_fem_2026-12-06/corrected.ana');
if isfile('simulation/validation/spice_fem_2026-12-06/corrected.cir.FD.csv')
    xyce=readmatrix('simulation/validation/spice_fem_2026-12-06/corrected.cir.FD.csv','NumHeaderLines',1);
    Zxyce=10.^(xyce(:,3)/20).*exp(1i*pi/180*xyce(:,4));
    solverError=max(abs(Zxyce./Z-1));
    assert(solverError<1e-5,'Xyce does not reproduce the assembled complex matrix.');
    fprintf('Xyce vs direct matrix: max relative complex error %.9g\n',solverError);
    result=CompareResults('simulation/validation/spice_fem_2026-12-06','Reference','FEM','Export',{'csv','txt'},'ExportDir','simulation/validation/spice_fem_2026-12-06/comparison');
    disp(result.summary);
end
