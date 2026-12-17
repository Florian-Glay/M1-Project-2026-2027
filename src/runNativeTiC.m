function result = runNativeTiC(app)
% Run the TiC FEM study, then the common TLM SPICE + ANA workflow.
% The native FEM impedance is Vin / terminal 1 current.
    % Resolve/parse the downstream functions before the expensive FEM run.
    nargin('SolANA3D');
    nargin('Compute');
    nargin('Read3D');
    result = struct('frequency', [], 'impedance', [], ...
        'studyFrequency', struct(), 'resultFolder', '');
    biocadMaterialUI('apply', app);
    model = app.loadedModel.model;
    runFEM = isStudySelected(app, 'Finite Elements');
    runANA = isStudySelected(app, 'Analytical');

    % The TiC path used to run the native COMSOL study unconditionally.
    % Respect the Study selection: when FEM is unchecked, run only the
    % requested TLM/SPICE and analytical methods.
    if ~runFEM
        fprintf('[BIOCAD] TiC FEM disabled: skipping native COMSOL FEM study.\n');
        environment = biocadEnvironmentUI(app);
        if ~environment.xyce
            error('BIOCAD:TiCXyceUnavailable', ...
                'TiC SPICE/ANA requires Xyce MPI. %s', environment.xyceMessage);
        end
        assignAndRun(app, '', []);
        result.resultFolder = fullfile(app.settings.workingDir, ...
            app.lastResultFolderName);
        return
    end

    voltageUnits=struct('V',1,'mV',1e-3,'nV',1e-9);
    voltageUnit=char(app.VoltageUnitDropDown.Value);
    if isfield(voltageUnits,voltageUnit)
        excitation=app.VoltageDropEditField.Value*voltageUnits.(voltageUnit);
    else
        excitation=app.VoltageDropEditField.Value*1e-6;
    end
    selection=biocadElectrodeUI('selection',app);
    currentExpression=configureElectricalPair(model,selection,excitation);
    if isempty(currentExpression)
        error('BIOCAD:ElectrodePair','Select a COMSOL voltage terminal and return electrode.');
    end
    study = model.study('std3');
    step = study.feature('freq');
    units=struct('Hz',1,'kHz',1e3,'MHz',1e6,'GHz',1e9);
    fmin=app.minFrequencyEditField.Value*units.(app.minFrequencyUnitDropDown.Value);
    fmax=app.maxFrequencyEditField.Value*units.(app.maxFrequencyUnitDropDown.Value);
    ppd=app.PointsperdecadeEditField.Value;
    frequencies=10.^(log10(fmin)+(0:floor(ppd*log10(fmax/fmin)+1e-10))/ppd);
    step.set('plist',sprintf('%.17g ',frequencies));
    electricalMeshTag=char(step.mesh('geom1'));
    meshTag=biocadGeometryUI('selection',app);

    fprintf('[BIOCAD] Building electrical mesh...\n');
    meshTime = tic;
<<<<<<< HEAD
    biocadMeshSettings('build', model, 'mesh3', app.MeshdensitySlider.Value);
    fprintf('[BIOCAD] Mesh completed in %.2f seconds\n', ...
        toc(meshTime));    
=======
    requestedMeshLevel = app.MeshdensitySlider.Value;
    model.component('comp1').geom('geom1').run();
    % Use one mesh for every method. Refine only when a mesh is invalid.
    nativeMeshLevel=requestedMeshLevel;
    for level=requestedMeshLevel:-1:1
        try
            biocadMeshSettings('build',model,meshTag,level);
            validateElectricalMesh(model.component('comp1').mesh(meshTag),model);
            nativeMeshLevel=level;
            break
        catch ME
            if strcmp(ME.identifier,'BIOCAD:ElectricalMeshCoverage') && ~strcmp(meshTag,electricalMeshTag)
                fprintf('[BIOCAD] Selected mesh excludes electrical domains; using %s for all methods.\n',electricalMeshTag);
                meshTag=electricalMeshTag;
                try
                    biocadMeshSettings('build',model,meshTag,level);
                    validateElectricalMesh(model.component('comp1').mesh(meshTag),model);
                    nativeMeshLevel=level;
                    break
                catch fallbackError
                    ME=fallbackError;
                end
            end
            if level==1, rethrow(ME); end
            fprintf('[BIOCAD] Mesh level %d invalid: retrying level %d.\n',level,level-1);
        end
    end
    step.mesh('geom1',meshTag);
    result.meshSeconds=toc(meshTime);
    fprintf('[BIOCAD] Mesh completed in %.2f seconds\n',result.meshSeconds);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    fprintf('[BIOCAD] Running electrical study...\n');    
    studyTime = tic;   
    try
        model.study('std3').run();
    catch ME
        % Retry meshing without modifying physical material properties.
        retryLevels = unique([max(1, nativeMeshLevel - 1), ...
            max(1, nativeMeshLevel - 2), 1], 'stable');
        lastError = ME;
        solved = false;
        for retryLevel = retryLevels
            fprintf('[BIOCAD] Retrying the electrical study with automatic mesh level %d.\n', ...
                retryLevel);
            try
                biocadMeshSettings('build', model, meshTag, retryLevel);
                validateElectricalMesh(model.component('comp1').mesh(meshTag),model);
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
    result.seconds=toc(studyTime);
    fprintf('[BIOCAD] Study completed in %.2f seconds\n',result.seconds);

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
    result.dataset=tag;
    result.dof=numel(mphgetu(model,'soltag',char(solTags(1)),'solnum',1));
    [f, I] = mphglobal(model, {'freq',currentExpression}, ...
        'dataset', tag, 'solnum', 'all', 'complexout', 'on');
    f = f(:); I = I(:); Vin = repmat(excitation,size(f));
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
<<<<<<< HEAD
=======
    result.frequency = f;
    result.impedance = Z;
    result.studyFrequency = studyFrequency;
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    if isfolder(app.settings.workingDir)
        T = table(f,real(Z),imag(Z),abs(Z),angle(Z)*180/pi, ...
            'VariableNames',{'Frequency_Hz','ReZ_ohm','ImZ_ohm','AbsZ_ohm','Phase_deg'});
        name = ['TiC_FEM_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')) '.csv'];
        writetable(T,fullfile(app.settings.workingDir,name));
    end

    % The TiC model has a native COMSOL study, but it can also be used by
    % BIOCAD's TLM pipeline for SPICE and optionally ANA.  The native FEM
    % result is passed separately, so the TLM stage must not run FEM again.
    environment = biocadEnvironmentUI(app);
    if ~environment.xyce
        error('BIOCAD:TiCXyceUnavailable', ...
            'TiC SPICE/ANA requires Xyce MPI. %s', environment.xyceMessage);
    end
    originalStudies = app.StudiesListBox.Value;
    restoreStudies = onCleanup(@() restoreStudySelection(app, originalStudies)); %#ok<NASGU>
    if runANA
        app.StudiesListBox.Value = {'Analytical'};
    else
        app.StudiesListBox.Value = {};
    end
    assignAndRun(app,meshTag,result);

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

function tf = isStudySelected(app, label)
    value = app.StudiesListBox.Value;
    tf = any(strcmp(string(value), string(label)));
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

function validateElectricalMesh(mesh,model)
    p=double(mesh.getVertex); e=double(mesh.getElem('tet'))+1;
    a=p(:,e(2,:))-p(:,e(1,:)); b=p(:,e(3,:))-p(:,e(1,:)); c=p(:,e(4,:))-p(:,e(1,:));
    determinant=sum(a.*cross(b,c,1),1);
    scale=sqrt(sum(a.^2,1).*sum(b.^2,1).*sum(c.^2,1));
    if isempty(e) || any(~isfinite(determinant) | abs(determinant)<=1e-14*scale)
        error('BIOCAD:DegenerateTet','Electrical mesh contains degenerate tetrahedra.');
    end
    active=mphgetselection(model.component('comp1').physics('ec').selection);
    if any(~ismember(double(active.entities),double(mesh.getElemEntity('tet'))))
        error('BIOCAD:ElectricalMeshCoverage','Selected mesh excludes active electrical domains.');
    end
end
