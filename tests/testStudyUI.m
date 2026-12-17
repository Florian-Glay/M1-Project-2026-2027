function testStudyUI(outputImage)
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'utils'),fullfile(root,'src'));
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
assert(isequal(app.TransportLatticeListBox.Items,{'SPICE'}));
spinner=findall(app.RunStudy,'Tag','BiocadMPIProcesses');
assert(strcmp(spinner.Visible,'on'));
assert(biocadStudyUI('selection',app)==spinner.Value);
workers=findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadMATLABWorkers');
capacity=biocadWorkerCapacity();
assert(workers.Limits(2)==max(2,capacity.maximum));
assert(strcmp(workers.Visible,'off') && workers.Value==1);
mpiValue=spinner.Value;
workers.Value=1;
assert(biocadStudyUI('workerSelection',app)==1 && spinner.Value==mpiValue);
if capacity.toolboxAvailable
    workers.Value=capacity.maximum;
    assert(biocadStudyUI('workerSelection',app)==1);
end
for ram=[16 32 64]
    cap=biocadWorkerCapacity(ram*1024^3,32);
    assert(cap.maximum==ram/8 && cap.budgetBytes==ram*1024^3/2);
end
assert(biocadWorkerCapacity(31.46*1024^3,16).maximum==4);
% A UI already open before the update acquires the worker control on demand.
delete(workers);
assert(biocadStudyUI('workerSelection',app)>=1);
if nargin>0, exportapp(app.UIFigure,outputImage); end
fprintf('PASS: independent MPI/MATLAB selectors, 16/32/64 GiB RAM caps and saved selections.\n');
end
