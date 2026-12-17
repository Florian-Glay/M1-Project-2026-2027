function validateElectricalAgreement(whichModel, level, pointsPerDecade, elementOrder, meshOverride, benchmarkWorkers)
% Independent COMSOL / exported Xyce comparison on the same physical model.
% Does not save or alter the shipped MPH files.
if nargin<1, whichModel='TiC'; end
if nargin<2, level=3; end
if nargin<3, pointsPerDecade=2; end
if nargin<4, elementOrder=2; end
if nargin<5, meshOverride=''; end
if nargin<6, benchmarkWorkers=[]; end
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src'),fullfile(root,'utils'));
addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
port=mphstartcomsolmphserver('hide','on','silent','on','np',4);
mphstart(port);
serverGuard=onCleanup(@() com.comsol.model.util.ModelUtil.disconnect()); %#ok<NASGU>
if strcmp(whichModel,'TiC')
    file='26_04_02_TiC_elec.mph'; meshTag='mesh3'; studyTag='std3';
elseif strcmp(whichModel,'Case4')
    file='case_4_model.mph'; meshTag='mesh1'; studyTag='std1';
else
    file='case_3_2_model.mph'; meshTag='mesh1'; studyTag='std1';
end
if ~isempty(meshOverride), meshTag=meshOverride; end
folder=fullfile(root,'simulation','validation',sprintf('%s_P%d_level%d_%dppd',whichModel,elementOrder,level,pointsPerDecade));
if ~isempty(meshOverride), folder=[folder '_' meshOverride]; end
if ~isfolder(folder), mkdir(folder); end
totalTimer=tic;
model=mphload(fullfile(root,'models',file));
if strcmp(whichModel,'Case4')
    addpath(fullfile(root,'tests'));
    testDomainTerminalMaterials(model);
end
model.component('comp1').geom('geom1').run();
fprintf('Loaded %s; building mesh level %d\n',file,level);
for effectiveLevel=level:-1:1
    try
        biocadMeshSettings('build',model,meshTag,effectiveLevel);
        candidate=model.component('comp1').mesh(meshTag);
        xyz=double(candidate.getVertex); tet=double(candidate.getElem('tet'))+1;
        u=xyz(:,tet(2,:))-xyz(:,tet(1,:)); v=xyz(:,tet(3,:))-xyz(:,tet(1,:)); w=xyz(:,tet(4,:))-xyz(:,tet(1,:));
        detJ=sum(u.*cross(v,w,1),1);
        scale=sqrt(sum(u.^2,1).*sum(v.^2,1).*sum(w.^2,1));
        assert(~isempty(tet) && all(abs(detJ)>1e-14*scale),'Degenerate electrical mesh.');
        break
    catch ME
        if effectiveLevel==1, rethrow(ME); end
        fprintf('Mesh level %d invalid; retrying %d\n',effectiveLevel,effectiveLevel-1);
    end
end
mesh=model.component('comp1').mesh(meshTag);
global fem_mesh_p fem_mesh_e fem_mesh_t fem_mesh_f fem_mesh_f_entity;
fem_mesh_p=double(mesh.getVertex)*1e-3;
fem_mesh_e=double(mesh.getElem('tet'));
fem_mesh_t=double(mesh.getElemEntity('tet'));
fem_mesh_f=double(mesh.getElem('tri'));
fem_mesh_f_entity=double(mesh.getElemEntity('tri'));
fprintf('MESH %d nodes %d tets\n',size(fem_mesh_p,2),size(fem_mesh_e,2));
tlm.conf=struct('Name',fullfile(folder,whichModel),'Cell',0,'points',2,'Milo',1);
tlm.conf.elementOrder=elementOrder;
tlm.var.frequence=struct('min',100,'max',1e10,'step',pointsPerDecade,'int',1e6);
tlm.var.v0=1; tlm.var.scale=1e-3; tlm.var.eps0=8.8541878128e-12;
tlm.ind.dom=struct('elec1',[],'elec2',[],'DoubleLayer',[]);
phys=model.component('comp1').physics('ec');
tags=string(phys.feature.tags());
sourceExpression=''; sourceVoltage=NaN;
for k=1:numel(tags)
    feat=phys.feature(char(tags(k)));
    if ~contains(char(feat.getType),'Terminal') || ~feat.isActive(), continue; end
    if ~strcmpi(char(feat.getString('TerminalType')),'Voltage'), continue; end
    voltage=biocadMaterialScalar(model,feat.getStringArray('V0'));
    sel=mphgetselection(feat.selection);
    if voltage==0, role='elec1'; else, role='elec2'; end
    electrode=struct('dimension',sel.dimension,'entities',double(sel.entities));
    if voltage==0, tlm.conf.returnElectrode=electrode; else, tlm.conf.sourceElectrode=electrode; end
    if sel.dimension==3
        tlm.ind.dom.(role)=double(sel.entities);
        nodes=unique(fem_mesh_e(:,ismember(fem_mesh_t,sel.entities)))+1;
    else
        nodes=unique(fem_mesh_f(:,ismember(fem_mesh_f_entity,sel.entities)))+1;
    end
    tlm.ind.electrodeNodes.(role)=nodes(:);
    assert(~isempty(nodes),'BIOCAD:TerminalMesh','Selected mesh does not contain terminal %s.',tags(k));
    tlm.ind.pt.(role)=nodes(1);
    if voltage~=0
        terminalName=char(feat.getString('TerminalName'));
        sourceExpression=['ec.I0_' terminalName]; sourceVoltage=voltage;
    end
end
assert(~isempty(sourceExpression),'No driven voltage terminal.');
tlm.conf.electrodeSelection=struct('sourceElectrode',tlm.conf.sourceElectrode,'returnElectrode',tlm.conf.returnElectrode);
[tlm,~]=RechercheIndice3Dnew(tlm,model);
tlm=initializeMeshPlotGeometry(tlm,fem_mesh_p,fem_mesh_e+1,fem_mesh_t);
fprintf('MATERIALS\n'); disp(table((1:numel(tlm.dom.sig))',tlm.dom.sig',tlm.dom.eps',tlm.dom.materialTags', ...
    'VariableNames',{'Domain','Sigma','Epsilon','Material'}));
save(fullfile(folder,'input.mat'),'tlm','fem_mesh_p','fem_mesh_e','fem_mesh_t','fem_mesh_f','fem_mesh_f_entity');
[tlm,~]=CalculRC3D(tlm,model);
if ~isempty(benchmarkWorkers)
    benchmarkRCWorkers(tlm,benchmarkWorkers,folder);
    return
end
[tlm,~]=EcriNetList3Dnew(tlm,model);
f=logspace(2,10,8*pointsPerDecade+1)';
step=model.study(studyTag).feature('freq');
step.mesh('geom1',meshTag); step.set('plist',sprintf('%.17g ',f));
fprintf('Solving COMSOL %d frequencies\n',numel(f));
femTimer=tic;
model.study(studyTag).run();
femSeconds=toc(femTimer);
sol=string(model.study(studyTag).getSolverSequences('SolverSequence'));
assert(numel(sol)==1);
model.result.dataset.create('validation','Solution');
model.result.dataset('validation').set('solution',char(sol));
[ff,current]=mphglobal(model,{'freq',sourceExpression},'dataset','validation','solnum','all');
Zfem=sourceVoltage./current(:);
exportNativeFEM(tlm,model,struct('frequency',ff(:),'impedance',Zfem,'dataset','validation'));
assert(max(abs(ff(:)./f-1))<1e-10);
save(fullfile(folder,'fem.mat'),'f','Zfem');
fid=fopen([tlm.conf.Name '.fem'],'w'); fprintf(fid,'* Values:\n');
fprintf(fid,'%.16g %.16g %.16g\n',[f,20*log10(abs(Zfem)),angle(Zfem)*180/pi]'); fclose(fid);
fprintf('Solving exported circuit with Xyce\n');
[status,linuxPath]=system(sprintf('wsl wslpath -a "%s.cir"',tlm.conf.Name)); assert(status==0);
command=sprintf('wsl /usr/local/xyce_mpi/bin/Xyce "%s"',strtrim(linuxPath));
xyceTimer=tic;
[status,output]=system(command);
xyceSeconds=toc(xyceTimer);
fid=fopen(fullfile(folder,'xyce.log'),'w'); fprintf(fid,'%s',output); fclose(fid);
assert(status==0,'Xyce failed; see xyce.log');
data=readmatrix([tlm.conf.Name '.cir.FD.csv']);
Zspice=10.^(data(:,3)/20).*exp(1i*pi/180*data(:,4));
errorPercent=100*abs(Zspice-Zfem)./abs(Zfem);
writetable(table(f,real(Zfem),imag(Zfem),real(Zspice),imag(Zspice),errorPercent, ...
    'VariableNames',{'Hz','FEM_Re','FEM_Im','SPICE_Re','SPICE_Im','ComplexErrorPercent'}),fullfile(folder,'agreement.csv'));
fprintf('RESULT %s level %d: max complex error %.9g percent, mean %.9g percent\n', ...
    whichModel,level,max(errorPercent),mean(errorPercent));
ana=SolANA3D(tlm,model);
if ana.sol.anaStatus.available
    Za=ana.sol.val(:,7)+1i*ana.sol.val(:,8);
    fprintf('ANA vs FEM max %.9g percent; ANA vs SPICE max %.9g percent\n', ...
        max(100*abs(Za-Zfem)./abs(Za)),max(100*abs(Za-Zspice)./abs(Za)));
end
stats=struct('total_seconds',toc(totalTimer),'fem_seconds',femSeconds, ...
    'xyce_seconds',xyceSeconds,'mesh',meshTag,'requested_level',level,'effective_level',effectiveLevel, ...
    'max_complex_error_percent',max(errorPercent));
if isfield(tlm,'portModel')
    stats.reduction_seconds=tlm.portModel.seconds;
    stats.reduction_order=tlm.portModel.order;
    stats.reduction_max_error_percent=100*tlm.portModel.maxRelativeError;
end
fid=fopen(fullfile(folder,'validation_stats.json'),'w'); fprintf(fid,'%s',jsonencode(stats,PrettyPrint=true)); fclose(fid);
disp(stats);
assert(max(errorPercent)<1,'BIOCAD:ValidationThreshold','SPICE/FEM exceeds 1 percent.');
end
