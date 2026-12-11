function result = runNativeTiC(app)
% Run the TiC FEM study, then the common TLM SPICE + ANA workflow.
% The native FEM impedance is Vin / terminal 1 current.
    result = struct('frequency', [], 'impedance', [], ...
        'studyFrequency', struct(), 'resultFolder', '');
    biocadMaterialUI('apply', app);
    model = app.loadedModel.model;
    study = model.study('std3');
    step = study.feature('freq');
    if ~strcmp(char(step.mesh('geom1')), 'mesh3')
        error('Unexpected electrical mesh: expected mesh3.');
    end
    
    fprintf('[BIOCAD] Building electrical mesh...\n');
    meshTime = tic;
    requestedMeshLevel = app.MeshdensitySlider.Value;
    % The imported TiC geometry contains micrometre-scale thin regions.  The
    % coarser COMSOL automatic sizes can create degenerate elements there,
    % even though mesh.run() itself reports success.
    nativeMeshLevel = min(requestedMeshLevel, 3);
    if nativeMeshLevel ~= requestedMeshLevel
        fprintf('[BIOCAD] TiC thin-region mesh: using automatic level %d instead of %d.\n', ...
            nativeMeshLevel, requestedMeshLevel);
    end
    biocadMeshSettings('build', model, 'mesh3', nativeMeshLevel);
    fprintf('[BIOCAD] Mesh completed in %.2f seconds\n', ...
        toc(meshTime));    
    repairNativeElectricalMaterials(model);
    repairNativeTerminalConditions(model);
    fprintf('[BIOCAD] Running electrical study...\n');    
    studyTime = tic;   
    try
        model.study('std3').run();
    catch ME
        % A COMSOL model can keep an old material expression in memory after
        % the material controls have been edited.  Reapply the finite-value
        % guard once and retry, so a transient NaN/Inf does not abort TiC.
        repairNativeElectricalMaterials(model);
        repairNativeTerminalConditions(model);
        retryLevels = unique([max(1, nativeMeshLevel - 1), ...
            max(1, nativeMeshLevel - 2), 1], 'stable');
        lastError = ME;
        solved = false;
        for retryLevel = retryLevels
            fprintf('[BIOCAD] Retrying the electrical study with automatic mesh level %d.\n', ...
                retryLevel);
            try
                biocadMeshSettings('build', model, 'mesh3', retryLevel);
                model.study('std3').run();
                solved = true;
                break
            catch MEretry
                lastError = MEretry;
            end
        end
        if ~solved
            lastError = addCause(lastError, ME);
            rethrow(lastError);
        end
    end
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
    result.frequency = f;
    result.impedance = Z;
    result.studyFrequency = studyFrequency;
    if isfolder(app.settings.workingDir)
        T = table(f,real(Z),imag(Z),abs(Z),angle(Z)*180/pi, ...
            'VariableNames',{'Frequency_Hz','ReZ_ohm','ImZ_ohm','AbsZ_ohm','Phase_deg'});
        name = ['TiC_FEM_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')) '.csv'];
        writetable(T,fullfile(app.settings.workingDir,name));
    end

    % The TiC model has a native COMSOL study, but it can also be used by
    % BIOCAD's TLM pipeline for SPICE and ANA. Force the analytical option
    % here: assignAndRun always includes SPICE, and this gives calcul = 3
    % (TLM + analytical) without running a duplicate TLM FEM study.
    environment = biocadEnvironmentUI(app);
    if ~environment.xyce
        error('BIOCAD:TiCXyceUnavailable', ...
            'TiC SPICE/ANA requires Xyce MPI. %s', environment.xyceMessage);
    end
    originalStudies = app.StudiesListBox.Value;
    restoreStudies = onCleanup(@() restoreStudySelection(app, originalStudies)); %#ok<NASGU>
    app.StudiesListBox.Value = {'Analytical'};
    assignAndRun(app);

    result.resultFolder = fullfile(app.settings.workingDir, app.lastResultFolderName);
    writeNativeFEMResult(result.resultFolder, app.lastResultFolderName, f, Z);
    % Postprocess plots SPICE and ANA. Replot the native FEM last so all
    % three method panes are populated in the current Simulation view.
    biocadPlotImpedance(app, 'FEM', f, Z, studyFrequency);
    title(app.UIAxes_Nyquist_FEM,'TiC FEM - Input impedance');

    % FEM is now a subtab of Simulation, not a direct child of the main
    % tab group. Selecting it directly in MainTabGroup raises
    % "Invalid value for SelectedTab" after an otherwise successful run.
    selectResultTab(app, 'FEM', app.FEMTab);
end

function restoreStudySelection(app, value)
    try
        app.StudiesListBox.Value = value;
    catch
        % Do not hide the original study error if the UI is already closing.
    end
end

function writeNativeFEMResult(folder, name, f, Z)
    if ~isfolder(folder), mkdir(folder); end
    filePath = fullfile(folder, [char(name) '.fem']);
    fid = fopen(filePath, 'w');
    if fid < 0
        error('BIOCAD:TiCFEMOutput', 'Cannot write native FEM result: %s', filePath);
    end
    cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fprintf(fid, '%s.fem\n', char(name));
    fprintf(fid, '* Values:\n');
    data = [f(:), 20*log10(abs(Z(:))), angle(Z(:))*180/pi];
    fprintf(fid, '%.16g %.16g %.16g\n', data.');
end

function selectResultTab(app, title, fallbackTab)
    mainGroup = app.MainTabGroup;
    simulationTab = findall(mainGroup, 'Type', 'uitab', ...
        'Tag', 'BiocadSimulationTab');
    if ~isempty(simulationTab)
        mainGroup.SelectedTab = simulationTab(1);
        resultGroup = findall(simulationTab(1), 'Type', 'uitabgroup', ...
            'Tag', 'BiocadSimulationTabGroup');
        if ~isempty(resultGroup)
            resultTab = findall(resultGroup(1), 'Type', 'uitab', ...
                'Title', title);
            if ~isempty(resultTab)
                resultGroup(1).SelectedTab = resultTab(1);
            end
        end
        return
    end

    % Backward-compatible fallback for an app layout without the grouped
    % Simulation tab.
    if ~isempty(fallbackTab) && isvalid(fallbackTab) && ...
            any(mainGroup.Children == fallbackTab)
        mainGroup.SelectedTab = fallbackTab;
    end
end

function changed = repairNativeElectricalMaterials(model)
% Keep the native Electric Currents matrix finite for imported TiC models.
%
% Some TiC models contain a Double Layer domain.  If that domain is kept in
% the COMSOL geometry while its controls are set to zero, COMSOL assembles a
% zero/undefined electrical block and reports NaN/Inf in comp1.V.  The TLM
% path may legitimately ignore a zero-thickness layer, but the native FEM
% model still needs finite electrical coefficients for every active domain.
% Existing positive, finite, and anisotropic values are preserved.
    changed = {};
    try
        component = model.component('comp1');
        tags = cellstr(string(component.material.tags()));
    catch
        return
    end

    for k = 1:numel(tags)
        tag = tags{k};
        material = component.material(tag);
        try
            label = strtrim(char(material.label()));
        catch
            label = tag;
        end
        try
            group = material.propertyGroup('def');
        catch
            continue
        end

        [sigma, sigmaOK] = readNativeTensor(model, group, 'electricconductivity');
        [epsr, epsOK] = readNativeTensor(model, group, 'relpermittivity');
        sigmaValue = finiteDiagonalValue(sigma, sigmaOK, 1e-12);
        epsValue = finiteDiagonalValue(epsr, epsOK, 1);

        % Do not change a valid zero conductivity by itself: a dielectric
        % with finite permittivity is a valid frequency-domain material.
        % Only repair non-finite properties or a completely empty electrical
        % block (both tensors equal to zero).
        sigmaNeedsRepair = ~sigmaOK || any(~isfinite(sigma(:))) || ...
            any(sigma(:) < 0);
        epsNeedsRepair = ~epsOK || any(~isfinite(epsr(:))) || ...
            any(epsr(:) < 0);
        emptyElectricalBlock = sigmaOK && epsOK && ...
            all(abs(sigma(:)) == 0) && all(abs(epsr(:)) == 0);
        if emptyElectricalBlock
            sigmaNeedsRepair = true;
            epsNeedsRepair = true;
        end
        if ~(sigmaNeedsRepair || epsNeedsRepair)
            continue
        end

        if sigmaNeedsRepair
            sigmaValue = max(sigmaValue, 1e-12);
        end
        if epsNeedsRepair
            epsValue = max(epsValue, 1);
        end
        try
            group.set('electricconductivity', nativeIsotropicTensor(sigmaValue));
            group.set('relpermittivity', nativeIsotropicTensor(epsValue));
            changed{end+1} = sprintf('%s (%s)', label, tag); %#ok<AGROW>
        catch ME
            warning('BIOCAD:TiCMaterialRepair', ...
                'Could not repair electrical material %s: %s', label, ME.message);
        end
    end

    if ~isempty(changed)
        fprintf('[BIOCAD] Repaired finite electrical properties in: %s.\n', ...
            strjoin(changed, ', '));
    end
end

function changed = repairNativeTerminalConditions(model)
% Give every active EC terminal a finite excitation if an imported model has
% an empty expression.  Missing terminal values otherwise become undefined
% entries in the coupled V/terminal-voltage matrix.
    changed = {};
    try
        physics = model.component('comp1').physics('ec');
        tags = cellstr(string(physics.feature.tags()));
    catch
        return
    end
    for k = 1:numel(tags)
        tag = tags{k};
        feature = physics.feature(tag);
        try
            type = lower(strtrim(char(feature.getString('TerminalType'))));
        catch
            type = '';
        end
        if isempty(type)
            continue
        end
        if strcmp(type, 'voltage')
            propertyName = 'V0';
            fallback = '0[V]';
        elseif strcmp(type, 'current')
            propertyName = 'I0';
            fallback = '0[A]';
        else
            continue
        end
        expression = '';
        try
            expression = strtrim(char(feature.getString(propertyName)));
        catch
        end
        if isempty(expression) || ~isNativeExpressionFinite(model, expression)
            try
                feature.set(propertyName, fallback);
                changed{end+1} = tag; %#ok<AGROW>
            catch ME
                warning('BIOCAD:TiCTerminalRepair', ...
                    'Could not repair terminal %s: %s', tag, ME.message);
            end
        end
    end
    if ~isempty(changed)
        fprintf('[BIOCAD] Repaired terminal excitation(s): %s.\n', ...
            strjoin(changed, ', '));
    end
end

function tf = isNativeExpressionFinite(model, expression)
    value = str2double(expression);
    if isfinite(value)
        tf = true;
        return
    end
    try
        value = double(mphevaluate(model, expression));
    catch
        try
            value = double(model.param.evaluate(expression));
        catch
            value = NaN;
        end
    end
    tf = isscalar(value) && isfinite(value) && isreal(value);
end

function [values, ok] = readNativeTensor(model, group, propertyName)
    values = nan(9, 1);
    ok = false;
    try
        expressions = string(group.getStringArray(propertyName));
        expressions = expressions(:);
        if numel(expressions) == 1
            expressions = repmat(expressions, 9, 1);
        end
        if numel(expressions) ~= 9
            return
        end
        for n = 1:9
            values(n) = evaluateNativeScalar(model, char(expressions(n)));
        end
        ok = all(isfinite(values)) && isreal(values) && all(values >= 0);
    catch
        ok = false;
    end
end

function value = evaluateNativeScalar(model, expression)
    value = str2double(strtrim(expression));
    if isfinite(value)
        return
    end
    try
        value = double(mphevaluate(model, expression));
    catch
        try
            value = double(model.param.evaluate(expression));
        catch
            value = NaN;
        end
    end
    if ~isscalar(value)
        value = NaN;
    end
end

function value = finiteDiagonalValue(values, ok, fallback)
    if ~ok || numel(values) < 9
        value = fallback;
        return
    end
    diagonal = double(values([1 5 9]));
    diagonal = diagonal(isfinite(diagonal) & diagonal >= 0);
    if isempty(diagonal)
        value = fallback;
    else
        value = mean(diagonal);
    end
end

function values = nativeIsotropicTensor(value)
    values = repmat({'0'}, 1, 9);
    values([1 5 9]) = {num2str(value, 16)};
end
