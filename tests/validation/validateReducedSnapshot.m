function validateReducedSnapshot(folder,name)
% Replay the complete saved physical input, reusing its independent FEM sweep.
root=fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(fullfile(root,'src'),fullfile(root,'utils'));
global fem_mesh_p fem_mesh_e fem_mesh_t fem_mesh_f fem_mesh_f_entity;
load(fullfile(folder,'input.mat'),'tlm','fem_mesh_p','fem_mesh_e','fem_mesh_t','fem_mesh_f','fem_mesh_f_entity');
out=fullfile(folder,'reduced'); if ~isfolder(out), mkdir(out); end
tlm.conf.Name=fullfile(out,name); tlm.conf.elementOrder='auto'; tlm.conf.reduceCircuit=true;
timer=tic;
[tlm,~]=CalculRC3D(tlm,[]);
[tlm,~]=EcriNetList3Dnew(tlm,[]);
[status,path]=system(sprintf('wsl wslpath -a "%s.cir"',tlm.conf.Name)); assert(status==0);
t=tic;
[status,output]=system(sprintf('wsl /usr/local/xyce_mpi/bin/Xyce "%s"',strtrim(path)));
xyceSeconds=toc(t);
fid=fopen(fullfile(out,'xyce.log'),'w'); fprintf(fid,'%s',output); fclose(fid); assert(status==0);
copyfile(fullfile(folder,[name '.fem']),[tlm.conf.Name '.fem']);
tlm=SolANA3D(tlm,[]);
res=CompareResults(out,'Reference','FEM','Threshold',1);
fprintf('Reduced snapshot %s: total %.3f s; Xyce %.3f s; order %d\n',name,toc(timer),xyceSeconds,tlm.portModel.order);
methods={'SPICE','ANA'};
fem=readBodeResults([tlm.conf.Name '.fem']);
f=fem(:,1); Zf=10.^(fem(:,2)/20).*exp(1i*pi/180*fem(:,3));
data=readmatrix([tlm.conf.Name '.cir.FD.csv']);
Zs=10.^(data(:,3)/20).*exp(1i*pi/180*data(:,4));
Za=tlm.sol.val(:,7)+1i*tlm.sol.val(:,8);
es=100*abs(Zs-Zf)./abs(Zf); ea=100*abs(Za-Zf)./abs(Zf);
fprintf('Max complex error SPICE/FEM %.9g%%; ANA/FEM %.9g%%\n',max(es),max(ea));
writetable(table(f,es,ea,'VariableNames',{'Hz','SPICE_FEM_percent','ANA_FEM_percent'}),fullfile(out,'agreement.csv'));
save(fullfile(out,'comparison.mat'),'res');
assert(max(es)<1 && max(ea)<1,'BIOCAD:ValidationThreshold','Agreement exceeds 1 percent.');
end
