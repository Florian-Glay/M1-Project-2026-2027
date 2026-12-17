function testMergeProbes
% Probe output must bypass a one-port ROM and check ties after building them.
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'src'),fullfile(root,'utils'));
global fem_mesh_p;
previous=fem_mesh_p; folder=pwd;
out=tempname; mkdir(out);
guard=onCleanup(@() restore(folder,previous)); %#ok<NASGU>
cd(out);
fem_mesh_p=[0 1 2 3;zeros(2,4)];
tlm.conf=struct('Name','probes','points',2,'fourPoint',true);
tlm.var=struct('v0',1,'frequence',struct('min',100,'max',1000,'step',2));
tlm.ind.pt=struct('elec1',1,'elec2',4,'mesu1',2,'mesu2',3);
tlm.bulk=struct('nodes',[1 2;2 3;3 4], ...
    'conductance',ones(3,1),'capacitance',ones(3,1)*1e-9);
result=EcriNetList3Dnew(tlm,[]);
assert(~result.conf.reducedCircuit);
assert(contains(fileread('probes.cir'),'VDB(3,2)'));
tlm.bulk.ties=struct('nodes',[1 2],'ref',1);
try
    EcriNetList3Dnew(tlm,[]);
    error('Test:MissingError','Electrode probe should have been rejected.');
catch ME
    assert(strcmp(ME.identifier,'BIOCAD:Probes'));
end
f=uifigure('Visible','off');
uiGuard=onCleanup(@() delete(f)); %#ok<NASGU>
app=struct('UIFigure',f,'MainTabGroup',uitabgroup(f));
biocadProbeUI('init',app);
assert(~isempty(findall(f,'Tag','BiocadProbeTab')));
fprintf('PASS: merged probe netlist, electrode rejection and UI initialization.\n');
end

function restore(folder,mesh)
global fem_mesh_p;
cd(folder); fem_mesh_p=mesh;
end
