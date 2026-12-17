function biocadLoadModel(app, file)
%BIOCADLOADMODEL  Load a COMSOL .mph model into BIOCAD without the file dialog.
%   biocadLoadModel(app, 'C:\...\models\case_4_model.mph') does what
%   File > Import mph does, so studies and sweeps can be scripted:
%       app = biocad;
%       biocadLoadModel(app, fullfile(app.settings.srcDir, 'models', 'case_4_model.mph'));
    file = char(file);
    if ~isfile(file)
        error('BIOCAD:LoadModel', 'Model file not found: %s', file);
    end
    [folder, base, ext] = fileparts(file);
    model = mphload(file);
    app.loadedModel.model = model;
    app.loadedModel.filename = [base ext];
    app.loadedModel.path = [folder filesep base ext];
    biocadMaterialUI('refresh', app);
    biocadGeometryUI('refresh', app);
    app.settings.dimensions = app.loadedModel.model.geom('geom1').getSDim;
    app.settings.probes = countElements(app, "Electrode");
    refreshParametersDisplay(app);
    try
        if app.cells.number == 0
            app.cells.number = countElements(app, "Cell");
        end
    catch
    end
    try
        dispFileInfo(app, "system");
        cla(app.UIAxes_MicroSystem);
        mphgeom(app.loadedModel.model, 'geom1', 'facemode', 'off', 'parent', app.UIAxes_MicroSystem);
        grid(app.UIAxes_MicroSystem, 'on');
        checkModelCells(app);
    catch
        % Preview only: not needed for a study.
    end
    fprintf('[BIOCAD] Model loaded: %s (%d electrode(s))\n', app.loadedModel.filename, app.settings.probes);
end
