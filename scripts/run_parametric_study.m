function campaign = run_parametric_study(app, studies)
%RUN_PARAMETRIC_STUDY  Simulation campaign of the parametric-sweep report (v3).
%
%   campaign = run_parametric_study()           starts BIOCAD and runs every study
%   campaign = run_parametric_study(app)        uses a BIOCAD window already open
%   campaign = run_parametric_study(app, ids)   runs only the listed studies
%
%   Studies (ids), in the order they run:
%     V        validation of the sweep tool against closed-form impedances
%              (tests/test_parametric_sweep: case 4 sigma / epsr CM2, case 2 Cdl)
%     G        case 4, 2-parameter grid: sigma CM2 x epsr CM2 (3 x 3 runs)
%     P        case 3.2, Cdl sweep: impedance between the electrodes and
%              between the probes (4-point measurement)
%     T_sigma  TiC geometry, matrix conductivity   = {0.25 0.5 1 2 4} x model value
%     T_epsr   TiC geometry, matrix permittivity   = same factors
%     T_Cdl    TiC geometry, double-layer capacitance = same factors
%     M_case2  case 2, computational cost against mesh level (9 to 5)
%     M_TiC    TiC, computational cost against mesh level (7 and 6)
%
%   Every study is an ordinary parametric sweep (biocadParametricSweep):
%   geometry and mesh are the same for all runs of a study. Case models use
%   the Extremely coarse mesh (level 9); TiC uses level 8 (level 9 is not a
%   valid electrical mesh for TiC).
%
%   Results go to results/parametric_study/:
%     <study folder>\run_xxx\          normal BIOCAD result folders
%     <study folder>\sweep_*.csv, overlay_*.png
%     campaign.mat, campaign_log.csv, campaign_info.json
%     matlab_console.txt                full console output of the campaign
%     screenshots\                      BIOCAD window captures
%
%   A failed study is recorded and the next one starts.

    root = fileparts(fileparts(mfilename('fullpath')));
    addpath(fullfile(root, 'tests'));
    if nargin < 1 || isempty(app)
        cd(root);
        app = biocad;
        drawnow;
    end
    allIds = {'V', 'G', 'P', 'T_sigma', 'T_epsr', 'T_Cdl', 'M_case2', 'M_TiC'};
    if nargin < 2 || isempty(studies)
        studies = allIds;
    end
    studies = cellstr(studies);
    unknown = setdiff(studies, allIds);
    if ~isempty(unknown)
        error('Unknown study id(s): %s. Valid: %s.', strjoin(unknown, ', '), strjoin(allIds, ', '));
    end

    outRoot = fullfile(root, 'results', 'parametric_study');
    if ~isfolder(outRoot), mkdir(outRoot); end
    diary off
    diary(fullfile(outRoot, 'matlab_console.txt'));
    store = char(app.settings.workingDir);
    app.settings.workingDir = outRoot;
    cleanup = onCleanup(@() finish(app, store)); %#ok<NASGU>

    campaign = struct();
    campaign.started = stamp();
    campaign.info = environmentInfo(root);
    campaign.studies = emptyEntries();
    file = fullfile(outRoot, 'campaign.mat');
    if isfile(file)
        previous = load(file, 'campaign');
        if isfield(previous, 'campaign') && isfield(previous.campaign, 'studies')
            keep = previous.campaign.studies(~ismember({previous.campaign.studies.id}, studies));
            campaign.studies = keep;   % results of studies not rerun this time
        end
    end

    for i = 1:numel(studies)
        id = studies{i};
        fprintf('\n######## %s  study %s ########\n', stamp(), id);
        t0 = tic;
        entry = struct('id', id, 'title', '', 'model', '', 'status', '', ...
            'seconds', NaN, 'folders', {{}}, 'reference', struct(), 'message', '');
        try
            entry = runStudy(app, root, id, entry);
            entry.status = 'ok';
        catch err
            entry.status = 'failed';
            entry.message = err.message;
            fprintf(2, '[campaign] study %s failed: %s\n', id, err.message);
        end
        entry.seconds = toc(t0);
        fprintf('######## %s  study %s: %s (%.0f s) ########\n', stamp(), id, entry.status, entry.seconds);
        campaign.studies(end + 1) = entry;
        save(file, 'campaign');
        writeLog(campaign, outRoot);
    end
    campaign.finished = stamp();
    try
        screenshots(app, outRoot, campaign);
    catch err
        fprintf(2, '[campaign] screenshots skipped: %s\n', err.message);
    end
    save(file, 'campaign');
    writeLog(campaign, outRoot);
    fid = fopen(fullfile(outRoot, 'campaign_info.json'), 'w');
    fprintf(fid, '%s', jsonencode(rmfield(campaign, 'studies'), 'PrettyPrint', true));
    fclose(fid);
    fprintf('\nCAMPAIGN FINISHED %s: %d of %d studies ok. Results: %s\n', campaign.finished, ...
        sum(strcmp({campaign.studies.status}, 'ok')), numel(campaign.studies), outRoot);
end

% ---------------------------------------------------------------------
function entry = runStudy(app, root, id, entry)
    factors = [0.25 0.5 1 2 4];
    ticModel = '26_04_02_TiC_elec.mph';
    switch id
        case 'V'
            entry.title = 'Validation against closed-form impedances';
            entry.model = 'case_4_model.mph; case_2_model.mph';
            report = test_parametric_sweep(app);
            entry.folders = {report.folder};
            entry.reference = struct('allPassed', report.allPassed, ...
                'checks', height(report.summary));
            if ~report.allPassed
                error('Validation: %d check(s) failed.', sum(~report.summary.pass));
            end

        case 'G'
            entry.title = 'Case 4: grid of matrix conductivity x permittivity';
            entry.model = 'case_4_model.mph';
            loadModel(app, root, entry.model);
            selectMethods(app);
            S = sweep(app, 'G_case4_grid_sigma_epsr', ...
                {'CM2_sigma', [0.5 1 2]; 'CM2_epsr', [20 80 320]}, 9);
            entry.folders = {S.folder};

        case 'P'
            entry.title = 'Case 3.2: double-layer capacitance, electrodes vs probes';
            entry.model = 'case_3_2_model.mph';
            loadModel(app, root, entry.model);
            selectMethods(app);
            S = sweep(app, 'P_case3_2_Cdl_probes', {'Cdl', [0.025 0.05 0.1 0.2 0.4]}, 9);
            entry.folders = {S.folder};

        case {'T_sigma', 'T_epsr', 'T_Cdl'}
            entry.model = ticModel;
            loadModel(app, root, entry.model);
            ref = ticReference(app);
            entry.reference = ref;
            switch id
                case 'T_sigma'
                    entry.title = 'TiC: matrix (CM2) conductivity';
                    key = 'CM2_sigma'; value = ref.CM2_sigma;
                case 'T_epsr'
                    entry.title = 'TiC: matrix (CM2) relative permittivity';
                    key = 'CM2_epsr'; value = ref.CM2_epsr;
                otherwise
                    entry.title = 'TiC: double-layer capacitance per unit area';
                    key = 'Cdl'; value = ref.Cdl;
            end
            values = round(value * factors, 3, 'significant');
            fprintf('[campaign] %s reference %.4g, values %s\n', key, value, mat2str(values));
            S = sweep(app, ['T_TiC_' key], {key, values}, 8);
            entry.folders = {S.folder};

        case 'M_case2'
            entry.title = 'Case 2: computational cost against mesh level';
            entry.model = 'case_2_model.mph';
            loadModel(app, root, entry.model);
            selectMethods(app);
            for level = [9 8 7 6 5]
                S = sweep(app, sprintf('M_case2_mesh_level%d', level), {'Cdl', 0.1}, level);
                entry.folders{end + 1} = S.folder;
            end

        case 'M_TiC'
            entry.title = 'TiC: computational cost against mesh level';
            entry.model = ticModel;
            loadModel(app, root, entry.model);
            ref = ticReference(app);
            entry.reference = ref;
            for level = [7 6]
                S = sweep(app, sprintf('M_TiC_mesh_level%d', level), {'CM2_sigma', ref.CM2_sigma}, level);
                entry.folders{end + 1} = S.folder;
            end
    end
end

function S = sweep(app, name, params, level)
    p = struct('key', params(:, 1)', 'values', params(:, 2)');
    spec = struct('name', name, 'parameters', p, 'mode', 'grid', ...
        'meshDensity', level, 'reuseMesh', true);
    S = biocadParametricSweep('run', app, spec);
    failed = ~[S.runs.ok];
    if any(failed)
        fprintf(2, '[campaign] %s: %d run(s) failed.\n', name, sum(failed));
    end
end

function loadModel(app, root, file)
    biocadLoadModel(app, fullfile(root, 'models', file));
end

function selectMethods(app)
% SPICE always runs; FEM and ANA are added for the case models.
    app.StudiesListBox.Value = intersect(app.StudiesListBox.Items, ...
        {'Finite Elements', 'Analytical'}, 'stable');
end

function ref = ticReference(app)
% Material values of the loaded model (Materials tab), Cdl from the double layer.
    eps0 = 8.8541878128e-12;
    ref = struct();
    ref.CM1_sigma = app.CM1_conduct.Value;
    ref.CM1_epsr = app.CM1_permit.Value;
    ref.CM2_sigma = app.CM2_conduct.Value;
    ref.CM2_epsr = app.CM2_permit.Value;
    ref.DL_sigma = app.DoubleLayer_conduct.Value;
    ref.DL_epsr = app.DoubleLayer_permit.Value;
    ref.DL_thickness_m = biocadParametricSweep('layerThickness', app.loadedModel.model);
    ref.Cdl = ref.DL_epsr * eps0 / ref.DL_thickness_m;
    try
        ref.electrodes = biocadElectrodeUI('selection', app);
    catch
    end
end

function info = environmentInfo(root)
    info = struct();
    info.project = root;
    info.matlab = version;
    try
        info.comsol = char(mphversion);
    catch
        info.comsol = '';
    end
    info.computer = getenv('COMPUTERNAME');
    info.cores = feature('numcores');
    try
        [~, sys] = memory;
        info.ram_GB = round(sys.PhysicalMemory.Total / 2^30, 1);
    catch
    end
end

function entries = emptyEntries()
    entries = struct('id', {}, 'title', {}, 'model', {}, 'status', {}, ...
        'seconds', {}, 'folders', {}, 'reference', {}, 'message', {});
end

function writeLog(campaign, outRoot)
    s = campaign.studies;
    if isempty(s), return, end
    folders = cellfun(@(c) strjoin(cellstr(c), '; '), {s.folders}, 'UniformOutput', false);
    T = table({s.id}', {s.title}', {s.model}', {s.status}', [s.seconds]', folders', {s.message}', ...
        'VariableNames', {'study', 'title', 'model', 'status', 'seconds', 'folders', 'message'});
    writetable(T, fullfile(outRoot, 'campaign_log.csv'));
end

function screenshots(app, outRoot, campaign)
% Capture the Parametric sweep tab showing the TiC conductivity sweep.
    shots = fullfile(outRoot, 'screenshots');
    if ~isfolder(shots), mkdir(shots); end
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab');
    if isempty(tab), return, end
    app.MainTabGroup.SelectedTab = tab(1);
    try
        app.UIFigure.WindowState = 'maximized';
    catch
    end
    k = find(strcmp({campaign.studies.id}, 'T_sigma') & strcmp({campaign.studies.status}, 'ok'), 1);
    if ~isempty(k)
        h = getappdata(tab(1), 'BiocadSweep');
        h.S = biocadParametricSweep('load', campaign.studies(k).folders{1});
        setappdata(tab(1), 'BiocadSweep', h);
        h.method.Value = 'SPICE';
        h.method.ValueChangedFcn(h.method, []);
    end
    drawnow;
    pause(2);
    exportapp(app.UIFigure, fullfile(shots, 'parametric_sweep_tab_TiC_sigma.png'));
end

function finish(app, store)
    try
        app.settings.workingDir = store;
    catch
    end
    diary off
end

function s = stamp()
    s = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
end
