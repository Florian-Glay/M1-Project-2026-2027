function testDoubleLayerANA(model)
% Integration: real layered mesh, independent circuit formula and ANA export.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src'),fullfile(root,'utils'));
global fem_mesh_p fem_mesh_e fem_mesh_t;
mesh=model.component('comp1').mesh('mesh1');
fem_mesh_p=double(mesh.getVertex)*1e-3;
fem_mesh_e=double(mesh.getElem('tet'));
fem_mesh_t=double(mesh.getElemEntity('tet'));
[lengths,area,domains]=planarMeshLayers(fem_mesh_p,fem_mesh_e+1,fem_mesh_t);
assert(isequal(domains,[1 2 3 4 5]));
assert(max(abs(lengths-[1e-4 1e-5 1e-3 1e-5 1e-4]))<1e-12);
assert(abs(area-1e-6)<1e-15);
f=logspace(2,8,55)';
sigma=[5.998e7 0 1.5 0 5.998e7];
epsilon=[8.854187817e-12 1e-6 80*8.854187817e-12 1e-6 8.854187817e-12];
Z=seriesSlabImpedance(f,lengths,area,sigma,epsilon);
w=2*pi*f;
expected=1./(1/ (1e-3/(1.5*area)) + 1i*w*(epsilon(3)*area/1e-3)) ...
    +2./(1i*w*0.1*area)+2e-4./(area*(sigma(1)+1i*w*epsilon(1)));
assert(max(abs(Z-expected)./abs(expected))<1e-12);
% A hole must be rejected rather than silently treated as a full slab.
try
    planarMeshLayers(fem_mesh_p,fem_mesh_e(:,2:end)+1,fem_mesh_t(2:end));
    error('Test:ExpectedRejection','Incomplete mesh was accepted.');
catch ME
    assert(strcmp(ME.identifier,'BIOCAD:AnalyticalGeometry'));
end
folder=tempname; mkdir(folder); previous=pwd; guard=onCleanup(@() cd(previous));
cd(folder);
writematrix([(0:numel(f)-1)' f], 'layered.cir.FD.csv');
tlm.conf=struct('Name',"layered",'points',2,'Cell',0,'Milo',1);
tlm.ind.dom=struct('DoubleLayer',[2 4],'elec1',1,'elec2',5);
tlm.dom=struct('sig',sigma,'eps',epsilon);
tlm.var=struct('EcartementElectrode',1.02e-3,'LargeurChambre',1e-3,'EpaisseurChambre',1e-3);
[tlm,~]=SolANA3D(tlm,model);
assert(isfile('layered.ana'));
expectedIdeal=expected-2e-4./(area*(sigma(1)+1i*w*epsilon(1)));
assert(max(abs(tlm.sol.val(:,7)+1i*tlm.sol.val(:,8)-expectedIdeal)./abs(expectedIdeal))<1e-12);
% Export comparison without rerunning either numerical solver.
copyfile('layered.ana','layered.fem');
r=CompareResults(folder,'Methods',{'FEM','ANA'},'Export',{'csv','png','mat'});
assert(numel(r.exported)>=3);
fprintf('PASS: layered geometry, circuit formula, ANA file and comparison exports.\n');
end
