function benchmark_setup(baselineRef)
% Compare current setup to committed baseline on a reproducible large mesh.
% Replicated disconnected mesh measures assembly cost, NOT solver convergence.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<1, baselineRef='59ded1daefe61b249b9ba8067ef14d84e8f6bcf8'; end
assert(~isempty(regexp(baselineRef,'^[a-fA-F0-9]{7,40}$','once')),'Use a git commit hash.');
addpath(fullfile(root,'src'),fullfile(root,'utils'));
data=load(fullfile(root,'simulation','validation','spice_fem_2026-12-06','mesh.mat'));
out=fullfile(root,'simulation','validation','tlm_setup_2026-12-06');
if ~isfolder(out), mkdir(out); end
baseline=tempname; mkdir(baseline); addpath(baseline);
cleanup=onCleanup(@() removeBaseline(baseline)); %#ok<NASGU>
names={'assembleTetAdmittance','Remplissage3Dnew','CalculRC3D','EcriNetList3Dnew'};
for k=1:numel(names)
    [status,text]=system(sprintf('git -C "%s" show %s:src/%s.m',root,baselineRef,names{k}));
    assert(status==0);
    % The historical writer's default profile emitted no extra solver options.
    text=replace(text,"profile = biocadSpiceProfile(tlm.conf);","profile.options = '';");
    for j=1:numel(names), text=strrep(text,names{j},['baseline_' names{j}]); end
    fid=fopen(fullfile(baseline,['baseline_' names{k} '.m']),'w'); fprintf(fid,'%s',text); fclose(fid);
end
global fem_mesh_p fem_mesh_e fem_mesh_t;
copies=132; nn=size(data.p,2); nt=size(data.e,2);
fem_mesh_p=repmat(data.p,1,copies);
fem_mesh_e=zeros(4,nt*copies);
for k=1:copies
    cols=(k-1)*nt+(1:nt);
    fem_mesh_e(:,cols)=data.e-1+(k-1)*nn;
end
fem_mesh_t=repmat(data.d(:),copies,1);
base.conf=struct('Cell',0,'points',2);
base.ind.pt=struct('elec1',652,'elec2',62);
base.dom.sig=[1e5 1.5 1e5]; base.dom.eps=[8.854187817e-12 80*8.854187817e-12 8.854187817e-12];
base.var=struct('v0',.025,'frequence',struct('step',9,'min',100,'max',1e10));
times=zeros(2,3);
for variant=1:2
    tlm=base; tlm.conf.Name=fullfile(out,sprintf('setup_%d',variant));
    if variant==1, prefix='baseline_'; else, prefix=''; end
    timer=tic; [tlm,~]=feval([prefix 'Remplissage3Dnew'],tlm,[]); times(variant,1)=toc(timer);
    timer=tic; [tlm,~]=feval([prefix 'CalculRC3D'],tlm,[]); times(variant,2)=toc(timer);
    timer=tic; [tlm,~]=feval([prefix 'EcriNetList3Dnew'],tlm,[]); times(variant,3)=toc(timer);
    fprintf('Setup variant %d: connectivity %.3fs, assembly %.3fs, write %.3fs\n',variant,times(variant,:));
    delete([tlm.conf.Name '.cir']); delete([tlm.conf.Name '.cor']);
    clear tlm;
end
result=struct('nodes',nn*copies,'tetrahedra',nt*copies,'seconds',times, ...
    'baseline_commit',baselineRef, ...
    'description','Replicated disconnected mesh: baseline vs vectorized setup only');
fid=fopen(fullfile(out,'setup_benchmark.json'),'w'); fprintf(fid,'%s',jsonencode(result,PrettyPrint=true)); fclose(fid);
end

function removeBaseline(folder)
rmpath(folder);
% This directory is created by tempname above and contains only generated baselines.
files=dir(fullfile(folder,'baseline_*.m'));
for k=1:numel(files), delete(fullfile(folder,files(k).name)); end
rmdir(folder);
end
