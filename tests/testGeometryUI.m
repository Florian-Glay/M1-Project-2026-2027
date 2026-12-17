function testGeometryUI(model, screenshot)
% Integration test on an in-memory COMSOL model, never saves its MPH file.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'utils'));
app.UIFigure=uifigure('Visible','off','Position',[100 100 950 740]);
cleanup=onCleanup(@() delete(app.UIFigure));
group=uitabgroup(app.UIFigure,'Position',[1 1 950 740]);
app.GEOMESTab=uitab(group,'Title','Geometry & Mesh');
app.ToolsPanel_Plot_GEOMES=uipanel(app.GEOMESTab,'Position',[3 615 923 60]);
app.MeshdensitySlider=uislider(app.ToolsPanel_Plot_GEOMES,'Limits',[1 9],'Value',5);
app.MeshdensitySliderLabel=uilabel(app.ToolsPanel_Plot_GEOMES);
app.MeshnumberEditField=uieditfield(app.ToolsPanel_Plot_GEOMES,'numeric','Value',1);
app.MeshnumberEditFieldLabel=uilabel(app.ToolsPanel_Plot_GEOMES);
app.SaveAllFiguresButton_GEOMES=uibutton(app.ToolsPanel_Plot_GEOMES);
app.UIAxesGeometry_GEOMESResult=uiaxes(app.GEOMESTab,'Position',[28 67 429 493]);
app.UIAxesMesh_GEOMESResult=uiaxes(app.GEOMESTab,'Position',[469 67 441 506]);
app.StudynumberEditField=uieditfield(app.GEOMESTab,'numeric','Value',1,'Visible','off');
app.RunButton=uibutton(app.GEOMESTab,'Visible','off');
app.loadedModel=struct('model',[],'filename','test.mph');
biocadGeometryUI('init',app);
drop=findall(app.GEOMESTab,'Tag','BiocadMeshDensity');
button=findall(app.GEOMESTab,'Tag','BiocadBuildMesh');
assert(strcmp(button.Enable,'off'));
assert(isequal(drop.ItemsData,1:9));
assert(strcmp(drop.Items{1},'Extremely fine') && strcmp(drop.Items{9},'Extremely coarse'));
assert(strcmp(app.MeshdensitySlider.Visible,'off'));
assert(strcmp(app.MeshnumberEditField.Visible,'off'));
assert(strcmp(app.SaveAllFiguresButton_GEOMES.Visible,'off'));
app.loadedModel.model=model;
biocadGeometryUI('refresh',app);
assert(strcmp(button.Enable,'on'));
assert(~isempty(findall(app.UIAxesGeometry_GEOMESResult,'Type','patch')));
tag=biocadGeometryUI('selection',app);
app.UIFigure.Visible='on'; % MATLAB progress dialogs require a visible figure.
biocadGeometryUI('density',app,9);
biocadGeometryUI('build',app);
coarse=model.mesh(tag).getNumElem();
assert(coarse>0 && biocadMeshSettings('read',model,tag)==9);
biocadGeometryUI('density',app,5);
biocadGeometryUI('build',app);
normal=model.mesh(tag).getNumElem();
assert(normal>coarse,'COMSOL Normal should refine this test model.');
assert(app.MeshdensitySlider.Value==5 && drop.Value==5);
assert(~isempty(findall(app.UIAxesMesh_GEOMESResult,'Type','patch')));
assert(strcmp(button.Enable,'on') && strcmp(app.RunButton.Enable,'on'));
if nargin>1
    exportapp(app.UIFigure,screenshot);
end
% A study can explicitly select a mesh whose name is not mesh1.
model.component('comp1').mesh.create('meshUiSecondary');
model.study('std1').feature('freq').mesh('geom1','meshUiSecondary');
biocadGeometryUI('refresh',app);
assert(strcmp(biocadGeometryUI('selection',app),'meshUiSecondary'));
selector=findall(app.GEOMESTab,'Tag','BiocadMeshSequence');
assert(strcmp(selector.Visible,'on'));
biocadGeometryUI('select',app,tag);
biocadGeometryUI('density',app,3);
assert(strcmp(biocadGeometryUI('selection',app),tag) && drop.Value==3);
biocadGeometryUI('busy',app,true);
assert(strcmp(button.Enable,'off') && strcmp(drop.Enable,'off'));
biocadGeometryUI('busy',app,false);
assert(strcmp(button.Enable,'on') && strcmp(drop.Enable,'on'));
model.study('std1').feature('freq').mesh('geom1',tag);
model.component('comp1').mesh.remove('meshUiSecondary');
app.loadedModel.model=[];
biocadGeometryUI('refresh',app);
assert(strcmp(button.Enable,'off'));
assert(isempty(findall(app.UIAxesGeometry_GEOMESResult,'Type','patch')));
assert(isempty(findall(app.UIAxesMesh_GEOMESResult,'Type','patch')));
fprintf('PASS: geometry preview, mesh levels (%d -> %d elements), Build, state restoration and clear.\n',coarse,normal);
end
