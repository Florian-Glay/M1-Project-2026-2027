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
    model.component('comp1').mesh('mesh3').run();    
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
    ax = app.UIAxesMagnitude_Bode_FEM;
    cla(ax); semilogx(ax,f,20*log10(abs(Z)),'o-'); grid(ax,'on');
    xlabel(ax,'Frequency (Hz)'); ylabel(ax,'Magnitude (dB re 1 ohm)');
    title(ax,'TiC FEM - Input impedance');
    ax = app.UIAxesPhase_Bode_FEM;
    cla(ax); semilogx(ax,f,angle(Z)*180/pi,'o-'); grid(ax,'on');
    xlabel(ax,'Frequency (Hz)'); ylabel(ax,'Phase (deg)');
    title(ax,'TiC FEM - Input impedance phase');
    ax = app.UIAxes_Nyquist_FEM;
    cla(ax); plot(ax,real(Z),imag(Z),'o-'); grid(ax,'on');
    xlabel(ax,'Re(Z) (ohm)'); ylabel(ax,'Im(Z) (ohm)');
    title(ax,'TiC FEM - Input impedance');
    if isfolder(app.settings.workingDir)
        T = table(f,real(Z),imag(Z),abs(Z),angle(Z)*180/pi, ...
            'VariableNames',{'Frequency_Hz','ReZ_ohm','ImZ_ohm','AbsZ_ohm','Phase_deg'});
        name = ['TiC_FEM_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')) '.csv'];
        writetable(T,fullfile(app.settings.workingDir,name));
    end
    app.MainTabGroup.SelectedTab = app.FEMTab;
end
