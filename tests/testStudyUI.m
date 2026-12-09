function testStudyUI
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'utils'));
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
fprintf('PASS: Study offers only standard SPICE with the existing MPI selection.\n');
end
