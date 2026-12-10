function runNativeTiC(app)
% Run the existing TiC electrical study without saving the MPH file.
% The plots show input impedance (Vin / terminal 1 current), not TLM.
    biocadMaterialUI('apply', app);
    model = app.loadedModel.model;
    study = model.study('std3');
    step = study.feature('freq');
    if ~strcmp(char(step.mesh('geom1')), 'mesh3')
        error('Unexpected electrical mesh: expected mesh3.');
    end
    
    fprintf('[BIOCAD] Building electrical mesh...\n');
    meshTime = tic;
    biocadMeshSettings('build', model, 'mesh3', app.MeshdensitySlider.Value);
    fprintf('[BIOCAD] Mesh completed in %.2f seconds\n', ...
        toc(meshTime));    
    fprintf('[BIOCAD] Running electrical study...\n');    
    studyTime = tic;   
    model.study('std3').run();
    fprintf('[BIOCAD] Study completed in %.2f seconds\n', ...
        toc(studyTime));

    solTags = string(study.getSolverSequences('SolverSequence'));
    if numel(solTags) ~= 1
        error('Expected one electrical solver sequence; inspect mphsolutioninfo(model).');
    end
    tags = string(model.result.dataset.tags());
    tag = 'biocadTiC';
    n = 1;
    while any(tags == string(tag))
        tag = sprintf('biocadTiC%d', n);
        n = n + 1;
    end
    model.result.dataset.create(tag, 'Solution');
    model.result.dataset(tag).set('solution', char(solTags(1)));
    [f, I, Vin] = mphglobal(model, {'freq','ec.I0_1','Vin'}, ...
        'dataset', tag, 'solnum', 'all', 'complexout', 'on');
    f = f(:); I = I(:); Vin = Vin(:);
    if isempty(f) || numel(f) ~= numel(I) || numel(f) ~= numel(Vin) || ...
            any(~isfinite(f) | imag(f) ~= 0 | real(f) <= 0) || ...
            any(~isfinite(I) | I == 0) || any(~isfinite(Vin))
        error('Invalid frequency/current/voltage data from the electrical solution.');
    end
    [f, order] = sort(real(f));
    if numel(unique(f)) ~= numel(f)
        error('Multiple solutions per frequency; select the desired parameter sweep first.');
    end
    Z = Vin(order)./I(order);
    if any(~isfinite(Z) | Z == 0)
        error('Invalid input impedance.');
    end
    units=struct('Hz',1,'kHz',1e3,'MHz',1e6,'GHz',1e9);
    studyFrequency=struct('min',min(f),'max',max(f), ...
        'int',app.intFrequencyEditField.Value*units.(app.intFrequencyUnitDropDown.Value));
    biocadPlotImpedance(app,'FEM',f,Z,studyFrequency);
    title(app.UIAxes_Nyquist_FEM,'TiC FEM - Input impedance');
    if isfolder(app.settings.workingDir)
        T = table(f,real(Z),imag(Z),abs(Z),angle(Z)*180/pi, ...
            'VariableNames',{'Frequency_Hz','ReZ_ohm','ImZ_ohm','AbsZ_ohm','Phase_deg'});
        name = ['TiC_FEM_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')) '.csv'];
        writetable(T,fullfile(app.settings.workingDir,name));
    end
    app.MainTabGroup.SelectedTab = app.FEMTab;
end
