function testSpiceProfile
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'utils'));
baseline=biocadSpiceProfile(struct());
assert(baseline.useMPI && isempty(baseline.options));
klu=biocadSpiceProfile(struct('spiceProfile','klu'));
assert(~klu.useMPI && contains(klu.options,'.OPTIONS LINSOL-AC TYPE=KLU'));
out=fullfile(root,'simulation','validation','xyce_klu_2026-12-06'); if ~isfolder(out), mkdir(out); end
net=fileread(fullfile(root,'simulation','validation','spice_fem_2026-12-06','corrected.cir'));
fid=fopen(fullfile(out,'default.cir'),'w'); fprintf(fid,'%s',net); fclose(fid);
fid=fopen(fullfile(out,'klu.cir'),'w');
fprintf(fid,'%s',strrep(net,'.AC DEC',[klu.options '.AC DEC'])); fclose(fid);
% Isolated Study controls in the actual designer dimensions, no COMSOL needed.
app.UIFigure=uifigure('Visible','off','Position',[100 100 950 740]);
guard=onCleanup(@() delete(app.UIFigure)); %#ok<NASGU>
app.MainTabGroup=uitabgroup(app.UIFigure,'Position',[1 1 950 740]);
app.STUDYTab=uitab(app.MainTabGroup,'Title','Study');
uitab(app.MainTabGroup,'Title','Comparison'); % avoid unrelated comparison setup
app.ToolsPanel_Plot_STUDY=uipanel(app.STUDYTab,'Position',[2 536 926 137]);
app.RunStudy=uipanel(app.ToolsPanel_Plot_STUDY,'Position',[557 6 366 126]);
app.RunButton=uibutton(app.RunStudy,'Position',[95 26 53 43],'Text','Run');
app.PreviewallButton=uibutton(app.RunStudy,'Position',[6 26 74 43],'Text','Preview all');
uilabel(app.RunStudy,'Position',[13 99 130 22],'Text','Run Study');
app.TransportLatticeListBox=uilistbox(app.ToolsPanel_Plot_STUDY,'Position',[26 94 116 20],'Items',{'SPICE'});
app.StudiesListBox=uilistbox(app.ToolsPanel_Plot_STUDY,'Position',[160 77 116 39],'Items',{'Finite Elements','Analytical'});
biocadStudyUI('init',app);
assert(strcmp(biocadStudyUI('profile',app),'standard'));
dd=findall(app.STUDYTab,'Tag','BiocadSpiceProfile');
spinner=findall(app.RunStudy,'Tag','BiocadMPIProcesses');
previous=spinner.Value; dd.Value='klu'; dd.ValueChangedFcn(dd,[]);
assert(biocadStudyUI('selection',app)==1 && strcmp(spinner.Enable,'off'));
assert(strcmp(spinner.Visible,'off') && strcmp(dd.Multiselect,'off') && numel(dd.Items)==2);
drawnow; exportapp(app.UIFigure,fullfile(out,'study_klu.png'));
dd.Value='standard'; dd.ValueChangedFcn(dd,[]);
assert(spinner.Value==previous && biocadStudyUI('selection',app)==previous);
assert(strcmp(spinner.Visible,'on'));
drawnow; exportapp(app.UIFigure,fullfile(out,'study_standard.png'));
fprintf('PASS: default unchanged, AC KLU options, Study selection and MPI restoration.\n');
end
