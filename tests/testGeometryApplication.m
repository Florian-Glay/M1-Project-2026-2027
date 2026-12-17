function testGeometryApplication(model,screenshot)
% Smoke test the shipped mlapp, including startup-created controls.
app=biocad;
cleanup=onCleanup(@() closeApplication(app));
assert(~isempty(findall(app.GEOMESTab,'Tag','BiocadBuildMesh')));
assert(strcmp(app.MeshdensitySlider.Visible,'off'));
assert(strcmp(app.SaveAllFiguresButton_GEOMES.Visible,'off'));
app.loadedModel=struct('model',model,'filename','Layered model.mph','path','');
app.MainTabGroup.SelectedTab=app.GEOMESTab;
biocadGeometryUI('refresh',app);
biocadGeometryUI('density',app,9);
button=findall(app.GEOMESTab,'Tag','BiocadBuildMesh');
callback=button.ButtonPushedFcn;
callback(button,[]);
assert(~isempty(findall(app.UIAxesGeometry_GEOMESResult,'Type','patch')));
assert(~isempty(findall(app.UIAxesMesh_GEOMESResult,'Type','patch')));
assert(strcmp(button.Enable,'on'));
if nargin>1, exportapp(app.UIFigure,screenshot); end
f=logspace(2,7,41)'; Z=1./(1e-3+1i*2*pi*f*1e-7);
biocadPlotImpedance(app,'SPICE',f,Z,struct('min',f(1),'int',5e4,'max',f(end)));
simulation=findall(app.MainTabGroup,'Type','uitab','Tag','BiocadSimulationTab');
assert(numel(simulation)==1);
app.MainTabGroup.SelectedTab=simulation;
simulationGroup=findall(simulation,'Type','uitabgroup','Tag','BiocadSimulationTabGroup');
simulationGroup.SelectedTab=app.SPICETab;
app.TabGroup_SPICE.SelectedTab=app.Nyquist_SPICETab;
assert(numel(findall(app.UIAxes_Nyquist_SPICE,'Tag','BiocadFrequencyLabel'))==3);
if nargin>1
    [folder,name]=fileparts(screenshot);
    exportapp(app.UIFigure,fullfile(folder,[name '_nyquist.png']));
end
fprintf('PASS: shipped biocad.mlapp startup, actual Build callback and geometry/mesh display.\n');
testImpedancePlots;
end

function closeApplication(app)
if isvalid(app)
    if isgraphics(app.externalFigure), delete(app.externalFigure); end
    delete(app);
end
end
