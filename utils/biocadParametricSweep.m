function varargout = biocadParametricSweep(action, varargin)
%BIOCADPARAMETRICSWEEP  Automated series of BIOCAD simulations.
%
%   Runs the normal BIOCAD study (SPICE, and FEM / ANA when selected in the
%   Study tab) several times, changing one or more material parameters
%   between runs. Geometry and mesh stay the same for every run.
%
%   S = biocadParametricSweep('run', app, spec)
%       spec.name           sweep name; results go to <workingDir>\<name>\
%       spec.parameters     struct array: .key (see 'catalog') and .values
%       spec.mode           'grid' (every combination, default) or
%                           'oneAtATime' (each parameter alone, the others
%                           at their current Materials-tab value)
%       spec.meshDensity    [] = Geometry & Mesh setting, or 1..9
%                           (9 = Extremely coarse, fastest)
%       spec.reuseMesh      true (default): mesh once, reuse for every run
%       spec.layerThickness [] = measured in the model (needed for Cdl)
%       spec.progressFcn    optional @(k, n, S) called after each run
%       spec.stopFcn        optional @() true to stop after the current run
%
%   P = biocadParametricSweep('catalog')            parameters available
%   e = biocadParametricSweep('layerThickness', model)
%   [f, Z] = biocadParametricSweep('spectrum', S, k, method, impedance)
%       method 'SPICE' | 'FEM' | 'ANA', impedance 'electrodes' | 'probes'
%   T = biocadParametricSweep('runsTable', S)
%   T = biocadParametricSweep('spectraTable', S)
%   files = biocadParametricSweep('export', S)       CSV + PNG in the sweep folder
%   biocadParametricSweep('plot', S, axMag, axPhase, method, impedance)
%   S = biocadParametricSweep('load', sweepFolderOrMatFile)
%
%   Cdl (F/m^2) is applied to the double-layer volume as
%   eps_r = Cdl * e / eps0, e being the layer thickness. A layer of
%   thickness e and permittivity eps_r has exactly the capacitance Cdl per
%   unit area.

    switch action
        case 'catalog'
            varargout{1} = catalog();
        case 'available'
            [varargout{1}, varargout{2}] = availableParameters(varargin{:});
        case 'run'
            varargout{1} = runSweep(varargin{:});
        case 'layerThickness'
            varargout{1} = layerThickness(varargin{:});
        case 'spectrum'
            [varargout{1}, varargout{2}] = spectrum(varargin{:});
        case 'runsTable'
            varargout{1} = runsTable(varargin{:});
        case 'spectraTable'
            varargout{1} = spectraTable(varargin{:});
        case 'export'
            varargout{1} = exportSweep(varargin{:});
        case 'plot'
            plotSweep(varargin{:});
        case 'load'
            varargout{1} = loadSweep(varargin{:});
        otherwise
            error('BIOCAD:Sweep', 'Unknown sweep action "%s".', action);
    end
end

% =====================================================================
% Parameters that can be swept (geometry and mesh are not parameters)
% =====================================================================
function P = catalog()
    P = struct( ...
        'key',      {'CM2_sigma', 'CM2_epsr', 'Cdl', 'CM1_sigma', 'CM1_epsr', 'DL_sigma', 'DL_epsr'}, ...
        'label',    {'Matrix CM2 conductivity', 'Matrix CM2 relative permittivity', ...
                     'Double-layer capacitance per unit area', 'Culture medium conductivity', ...
                     'Culture medium relative permittivity', 'Double-layer conductivity', ...
                     'Double-layer relative permittivity'}, ...
        'symbol',   {'sigma_CM2', 'epsr_CM2', 'Cdl', 'sigma_CM1', 'epsr_CM1', 'sigma_DL', 'epsr_DL'}, ...
        'unit',     {'S/m', '', 'F/m^2', 'S/m', '', 'S/m', ''}, ...
        'field',    {'CM2_conduct', 'CM2_permit', 'DoubleLayer_permit', 'CM1_conduct', ...
                     'CM1_permit', 'DoubleLayer_conduct', 'DoubleLayer_permit'}, ...
        'material', {'matrix', 'matrix', 'doublelayer', 'medium', 'medium', 'doublelayer', 'doublelayer'});
end

function [P, labels] = availableParameters(model)
% Catalogue entries whose material exists in the model, and the model's
% material labels. No model: no parameter.
    P = catalog();
    labels = {};
    if isempty(model)
        P = P([]);
        return
    end
    keep = false(size(P));
    kinds = unique({P.material});
    for k = 1:numel(kinds)
        keep(strcmp({P.material}, kinds{k})) = ~isempty(materialTag(model, kinds{k}));
    end
    P = P(keep);
    labels = materialLabels(model);
end

function p = catalogEntry(key)
    P = catalog();
    k = find(strcmp({P.key}, key), 1);
    if isempty(k)
        error('BIOCAD:Sweep', 'Unknown sweep parameter "%s". Known: %s.', key, strjoin({P.key}, ', '));
    end
    p = P(k);
end

% =====================================================================
% Run
% =====================================================================
function S = runSweep(app, spec)
    spec = normaliseSpec(spec);
    model = app.loadedModel.model;
    if isempty(model)
        error('BIOCAD:Sweep', 'Load a COMSOL model first (File tab).');
    end

    % ---- parameters and the list of runs
    np = numel(spec.parameters);
    params = repmat(catalogEntry(spec.parameters(1).key), 1, np);
    for i = 1:np
        params(i) = catalogEntry(spec.parameters(i).key);
        checkMaterial(model, params(i));
    end
    fieldsUsed = {params.field};
    if numel(unique(fieldsUsed)) < numel(fieldsUsed)
        error('BIOCAD:Sweep', ['Two selected parameters change the same Materials field ' ...
            '(double-layer permittivity and Cdl): keep only one.']);
    end
    thickness = NaN;
    if any(strcmp({params.key}, 'Cdl'))
        thickness = spec.layerThickness;
        if isempty(thickness) || ~isfinite(thickness) || thickness <= 0
            thickness = layerThickness(model);
        end
    end
    reference = zeros(1, np);
    for i = 1:np
        reference(i) = readParameter(app, params(i), thickness);
    end
    values = buildRunValues(spec, reference);
    nRuns = size(values, 1);
    if nRuns > 500
        error('BIOCAD:Sweep', '%d runs requested: the limit is 500.', nRuns);
    end

    % ---- sweep folder (never overwrite an earlier sweep)
    baseDir = char(app.settings.workingDir);
    name = regexprep(strtrim(spec.name), '[<>:"/\\|?*\s]+', '_');
    if isempty(name), name = 'sweep'; end
    sweepDir = fullfile(baseDir, name);
    if isfolder(sweepDir) && ~isempty(dir(fullfile(sweepDir, 'run_*')))
        name = sprintf('%s_%s', name, char(datetime('now', 'Format', 'yyyyMMdd_HHmmss')));
        sweepDir = fullfile(baseDir, name);
    end
    if ~isfolder(sweepDir), mkdir(sweepDir); end

    % ---- everything the sweep changes is restored at the end
    nameField = outputNameField(app);
    saved = struct('workingDir', baseDir, 'outputName', nameField.Value, ...
        'cwd', pwd, 'density', app.MeshdensitySlider.Value);
    for i = 1:np
        saved.fields.(params(i).field) = app.(params(i).field).Value;
    end
    restore = onCleanup(@() restoreApp(app, saved, nameField)); %#ok<NASGU>

    S = struct();
    S.version = 1;
    S.name = name;
    S.folder = sweepDir;
    S.created = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
    S.model = char(app.loadedModel.filename);
    S.modelPath = char(app.loadedModel.path);
    S.mode = spec.mode;
    S.parameters = params;
    S.reference = reference;
    S.values = values;
    S.layerThickness = thickness;
    S.methods = cellstr(app.StudiesListBox.Value);
    S.meshDensity = [];
    S.meshTag = '';
    S.meshSeconds = NaN;
    S.reuseMesh = spec.reuseMesh;
    S.native = isNativeTiC(app);
    S.runs = struct('name', {}, 'folder', {}, 'values', {}, 'applied', {}, 'ok', {}, ...
        'message', {}, 'seconds', {}, 'xyce_seconds', {}, 'fem_seconds', {}, ...
        'ana_seconds', {}, 'tlm_seconds', {}, 'mesh_nodes', {}, 'measurement', {});
    S.stopped = false;

    app.settings.workingDir = sweepDir;
    if ~isempty(spec.meshDensity)
        biocadGeometryUI('density', app, spec.meshDensity);
    end
    S.meshDensity = app.MeshdensitySlider.Value;

    % ---- mesh once (the TiC path meshes inside runNativeTiC)
    meshTag = '';
    if spec.reuseMesh && ~S.native
        fprintf('\n[BIOCAD sweep] Building the mesh once (density %d)...\n', S.meshDensity);
        t = tic;
        meshTag = biocadGeometryUI('run', app);
        S.meshSeconds = toc(t);
        S.meshTag = meshTag;
        fprintf('[BIOCAD sweep] Mesh ready in %.2f s, reused by all %d runs.\n', S.meshSeconds, nRuns);
    end
    saveSweep(S);

    for k = 1:nRuns
        if ~isempty(spec.stopFcn) && spec.stopFcn()
            S.stopped = true;
            fprintf('\n[BIOCAD sweep] Stopped by the user after %d of %d runs.\n', k - 1, nRuns);
            break
        end
        runName = sprintf('run_%03d', k);
        applied = zeros(1, np);
        for i = 1:np
            applied(i) = writeParameter(app, params(i), values(k, i), thickness);
        end
        nameField.Value = runName;
        fprintf('\n[BIOCAD sweep] Run %d/%d (%s): %s\n', k, nRuns, runName, describe(params, values(k, :)));

        app.lastResultFolderName = '';
        run = struct('name', runName, 'folder', fullfile(sweepDir, runName), ...
            'values', values(k, :), 'applied', applied, 'ok', false, 'message', '', ...
            'seconds', NaN, 'xyce_seconds', NaN, 'fem_seconds', NaN, 'ana_seconds', NaN, ...
            'tlm_seconds', NaN, 'mesh_nodes', NaN, 'measurement', '');
        t = tic;
        try
            try
                biocadProbeUI('apply', app);
            catch probeError
                if ~strcmp(probeError.identifier, 'MATLAB:UndefinedFunction'), rethrow(probeError); end
            end
            if S.native
                result = runNativeTiC(app);
                folder = result.resultFolder;
            else
                if isempty(meshTag)
                    assignAndRun(app);
                else
                    assignAndRun(app, meshTag);
                end
                folder = fullfile(char(app.settings.workingDir), char(app.lastResultFolderName));
            end
            run.folder = folder;
            try
                biocadProbeUI('studyComplete', app, folder);   % writes the probe\ results
            catch probeError
                warning('BIOCAD:Sweep', 'Probe results not written: %s', probeError.message);
            end
            run.ok = true;
        catch err
            run.message = err.message;
            fprintf(2, '[BIOCAD sweep] Run %s failed: %s\n', runName, err.message);
            disp(getReport(err, 'extended', 'hyperlinks', 'off'));
        end
        cd(saved.cwd);
        run.seconds = toc(t);
        run = addTimings(run, app);
        S.runs(end + 1) = run;
        saveSweep(S);
        if ~isempty(spec.progressFcn)
            spec.progressFcn(k, nRuns, S);
        end
    end
    S.finished = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
    saveSweep(S);
    try
        S.files = exportSweep(S);
        saveSweep(S);
    catch err
        warning('BIOCAD:Sweep', 'Export failed: %s', err.message);
    end
    fprintf('\n[BIOCAD sweep] Done: %d of %d runs succeeded. Results: %s\n', ...
        sum([S.runs.ok]), numel(S.runs), sweepDir);
end

function spec = normaliseSpec(spec)
    defaults = struct('name', 'sweep', 'mode', 'grid', 'meshDensity', [], 'reuseMesh', true, ...
        'layerThickness', [], 'progressFcn', [], 'stopFcn', []);
    f = fieldnames(defaults);
    for i = 1:numel(f)
        if ~isfield(spec, f{i}), spec.(f{i}) = defaults.(f{i}); end
    end
    if ~isfield(spec, 'parameters') || isempty(spec.parameters)
        error('BIOCAD:Sweep', 'spec.parameters must list at least one parameter.');
    end
    for i = 1:numel(spec.parameters)
        v = double(spec.parameters(i).values(:)');
        if isempty(v) || any(~isfinite(v))
            error('BIOCAD:Sweep', 'Parameter %s: give finite values.', spec.parameters(i).key);
        end
        if any(v < 0)
            error('BIOCAD:Sweep', 'Parameter %s: values must be >= 0.', spec.parameters(i).key);
        end
        spec.parameters(i).values = v;
    end
    if ~any(strcmp(spec.mode, {'grid', 'oneAtATime'}))
        error('BIOCAD:Sweep', 'spec.mode must be ''grid'' or ''oneAtATime''.');
    end
    if ~isempty(spec.meshDensity)
        validateattributes(spec.meshDensity, {'numeric'}, {'scalar', 'integer', '>=', 1, '<=', 9});
    end
end

function V = buildRunValues(spec, reference)
    np = numel(spec.parameters);
    if np == 1
        V = spec.parameters(1).values(:);
    elseif strcmp(spec.mode, 'grid')
        grids = cell(1, np);
        [grids{:}] = ndgrid(spec.parameters.values);
        V = zeros(numel(grids{1}), np);
        for i = 1:np, V(:, i) = grids{i}(:); end
    else
        % One at a time: the reference run first, then each parameter alone.
        V = reference;
        for i = 1:np
            for v = spec.parameters(i).values
                row = reference;
                row(i) = v;
                if ~any(all(abs(V - row) <= 1e-12 * max(1, abs(row)), 2))
                    V(end + 1, :) = row; %#ok<AGROW>
                end
            end
        end
    end
end

% =====================================================================
% Materials
% =====================================================================
function v = readParameter(app, p, thickness)
    v = app.(p.field).Value;
    if strcmp(p.key, 'Cdl')
        v = v * 8.8541878128e-12 / thickness;   % Cdl = eps0 * eps_r / e
    end
end

function applied = writeParameter(app, p, value, thickness)
    applied = value;
    if strcmp(p.key, 'Cdl')
        applied = value * thickness / 8.8541878128e-12;   % eps_r = Cdl * e / eps0
    end
    app.(p.field).Value = applied;
end

function checkMaterial(model, p)
    if isempty(materialTag(model, p.material))
        error('BIOCAD:Sweep', ['"%s" cannot be swept: the model has no %s material. ' ...
            'Material labels found: %s.'], p.label, materialName(p.material), ...
            strjoin(materialLabels(model), ', '));
    end
end

function name = materialName(kind)
    switch kind
        case 'matrix',      name = 'Matrix';
        case 'doublelayer', name = 'Double layer';
        otherwise,          name = 'Culture medium';
    end
end

function labels = materialLabels(model)
    tags = string(model.component('comp1').material.tags());
    labels = cell(1, numel(tags));
    for k = 1:numel(tags)
        labels{k} = char(model.component('comp1').material(char(tags(k))).label());
    end
end

function tag = materialTag(model, kind)
% Same label rules as biocadMaterialUI.
    tag = '';
    tags = string(model.component('comp1').material.tags());
    for k = 1:numel(tags)
        label = lower(strtrim(char(model.component('comp1').material(char(tags(k))).label())));
        compact = regexprep(label, '[ _-]', '');
        switch kind
            case 'matrix',      hit = any(strcmp(compact, {'matrix', 'extracellularmatrix', 'matriceextracellulaire'}));
            case 'doublelayer', hit = strcmp(compact, 'doublelayer');
            otherwise,          hit = any(strcmp(compact, {'culturemedium', 'milorga'}));
        end
        if hit
            tag = char(tags(k));
            return
        end
    end
end

function e = layerThickness(model)
% Thickness of the double layer = smallest side of each layer domain's
% bounding box (the layers are thin slabs on the electrodes).
    tag = materialTag(model, 'doublelayer');
    if isempty(tag)
        error('BIOCAD:Sweep', 'The model has no Double layer material.');
    end
    sel = mphgetselection(model.component('comp1').material(tag).selection);
    domains = sel.entities;
    scale = lengthScale(model);
    t = zeros(1, numel(domains));
    for k = 1:numel(domains)
        pts = mphgetadj(model, 'geom1', 'point', 'domain', domains(k));
        c = mphgetcoords(model, 'geom1', 'point', pts);
        t(k) = min(max(c, [], 2) - min(c, [], 2)) * scale;
    end
    e = median(t);
    if numel(t) > 1 && (max(t) - min(t)) > 0.05 * e
        warning('BIOCAD:Sweep', 'Double-layer domains have different thicknesses (%s m); using %g m.', ...
            mat2str(t, 4), e);
    end
    fprintf('[BIOCAD sweep] Double-layer thickness measured in the model: %g m (%d domain(s)).\n', ...
        e, numel(domains));
end

function scale = lengthScale(model)
    unit = 'm';
    try
        unit = char(model.component('comp1').geom('geom1').lengthUnit());
    catch
    end
    unit = strrep(strrep(unit, char(181), 'u'), char(956), 'u');
    switch lower(unit)
        case 'm',  scale = 1;
        case 'cm', scale = 1e-2;
        case 'mm', scale = 1e-3;
        case 'um', scale = 1e-6;
        case 'nm', scale = 1e-9;
        otherwise
            error('BIOCAD:Sweep', 'Unsupported geometry length unit "%s".', unit);
    end
end

% =====================================================================
% Helpers for the run loop
% =====================================================================
function field = outputNameField(app)
    field = findall(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadOutputName');
    if isempty(field)
        error('BIOCAD:Sweep', 'The Study output-name field is unavailable.');
    end
    field = field(1);
end

function tf = isNativeTiC(app)
% Same rule as the Run button: the TiC model uses its own COMSOL study.
    tf = contains(string(app.loadedModel.filename), "26_04_02_TiC_elec", 'IgnoreCase', true);
end

function restoreApp(app, saved, nameField)
    try
        if ~isvalid(app), return, end
        app.settings.workingDir = saved.workingDir;
        nameField.Value = saved.outputName;
        f = fieldnames(saved.fields);
        for i = 1:numel(f)
            app.(f{i}).Value = saved.fields.(f{i});
        end
        biocadGeometryUI('density', app, saved.density);
        cd(saved.cwd);
    catch err
        warning('BIOCAD:Sweep', 'Could not restore every setting: %s', err.message);
    end
end

function txt = describe(params, row)
    parts = cell(1, numel(params));
    for i = 1:numel(params)
        parts{i} = valueText(params(i), row(i));
    end
    txt = strjoin(parts, ', ');
end

function s = valueText(p, v)
    if isempty(p.unit)
        s = sprintf('%s = %g', p.symbol, v);
    else
        s = sprintf('%s = %g %s', p.symbol, v, p.unit);
    end
end

function run = addTimings(run, app)
    try
        v = app.tlm.var;
    catch
        return
    end
    names = {'xyce_seconds', 'xyce_seconds'; 'time_for_fem', 'fem_seconds'; ...
             'time_for_ana', 'ana_seconds'; 'time_for_tlm', 'tlm_seconds'; ...
             'study_mesh_nodes', 'mesh_nodes'; 'probeMessage', 'measurement'};
    for i = 1:size(names, 1)
        if isfield(v, names{i, 1}) && ~isempty(v.(names{i, 1}))
            run.(names{i, 2}) = v.(names{i, 1});
        end
    end
    % The probe tab writes the final measurement of the run to a file;
    % it is the reference, the solver message is only a fallback.
    file = fullfile(char(run.folder), 'probe_measurement.txt');
    if isfile(file)
        run.measurement = fileread(file);
    end
    run.measurement = oneLine(run.measurement);
end

function s = oneLine(s)
% First line of a message, without Java stack traces, at most 160 characters.
    s = char(string(s));
    s = regexprep(s, '\s*\(?Java exception occurred.*', '');
    s = strtrim(regexprep(s, '[\r\n].*', ''));
    if numel(s) > 160
        s = [s(1:157) '...'];
    end
end

function saveSweep(S)
    sweep = S; %#ok<NASGU>
    save(fullfile(S.folder, 'sweep.mat'), 'sweep');
end

function S = loadSweep(src)
    src = char(src);
    if isfolder(src), src = fullfile(src, 'sweep.mat'); end
    data = load(src, 'sweep');
    S = data.sweep;
    % Folders follow the sweep file, even if the sweep was moved.
    S.folder = fileparts(src);
    for k = 1:numel(S.runs)
        S.runs(k).folder = fullfile(S.folder, S.runs(k).name);
    end
end

% =====================================================================
% Results
% =====================================================================
function [f, Z] = spectrum(S, k, method, impedance)
    f = []; Z = [];
    run = S.runs(k);
    if ~run.ok, return, end
    folder = run.folder;
    if strcmp(impedance, 'probes'), folder = fullfile(folder, 'probe'); end
    if ~isfolder(folder), return, end
    try
        res = CompareResults(folder, 'LoadOnly', true, 'Name', run.name);
    catch
        return
    end
    if isfield(res.raw, method)
        f = res.raw.(method).f(:);
        Z = res.raw.(method).Z(:);
    end
end

function T = runsTable(S)
    n = numel(S.runs);
    T = table((1:n)', {S.runs.name}', 'VariableNames', {'index', 'run'});
    for i = 1:numel(S.parameters)
        col = arrayfun(@(r) r.values(i), S.runs)';
        T.(columnName(S.parameters(i))) = col;
        if strcmp(S.parameters(i).key, 'Cdl')
            T.epsr_DL_applied = arrayfun(@(r) r.applied(i), S.runs)';
        end
    end
    T.ok = [S.runs.ok]';
    T.seconds = [S.runs.seconds]';
    T.xyce_seconds = [S.runs.xyce_seconds]';
    T.fem_seconds = [S.runs.fem_seconds]';
    T.ana_seconds = [S.runs.ana_seconds]';
    T.mesh_nodes = [S.runs.mesh_nodes]';
    T.measurement = cellfun(@oneLine, {S.runs.measurement}', 'UniformOutput', false);
    T.message = cellfun(@oneLine, {S.runs.message}', 'UniformOutput', false);
end

function name = columnName(p)
    name = p.symbol;
    if ~isempty(p.unit)
        name = [name '_' regexprep(strrep(p.unit, '/', '_per_'), '[^A-Za-z0-9_]', '')];
    end
end

function T = spectraTable(S)
    rows = {};
    for k = 1:numel(S.runs)
        for m = {'SPICE', 'FEM', 'ANA'}
            for w = {'electrodes', 'probes'}
                [f, Z] = spectrum(S, k, m{1}, w{1});
                if isempty(f), continue, end
                n = numel(f);
                block = table(repmat({S.runs(k).name}, n, 1), 'VariableNames', {'run'});
                for i = 1:numel(S.parameters)
                    block.(columnName(S.parameters(i))) = repmat(S.runs(k).values(i), n, 1);
                end
                block.method = repmat(m, n, 1);
                block.impedance = repmat(w, n, 1);
                block.frequency_Hz = f;
                block.ReZ_ohm = real(Z);
                block.ImZ_ohm = imag(Z);
                block.absZ_ohm = abs(Z);
                block.phase_deg = angle(Z) * 180 / pi;
                rows{end + 1} = block; %#ok<AGROW>
            end
        end
    end
    if isempty(rows)
        T = table();
    else
        T = vertcat(rows{:});
    end
end

function files = exportSweep(S)
    files = {};
    T = runsTable(S);
    files{end + 1} = fullfile(S.folder, 'sweep_runs.csv');
    writetable(T, files{end});
    T = spectraTable(S);
    if height(T) > 0
        files{end + 1} = fullfile(S.folder, 'sweep_spectra.csv');
        writetable(T, files{end});
    end
    for m = {'SPICE', 'FEM', 'ANA'}
        for w = {'electrodes', 'probes'}
            if ~hasAny(S, m{1}, w{1}), continue, end
            fig = figure('Visible', 'off', 'Position', [100 100 900 650]);
            cleanup = onCleanup(@() close(fig));
            tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
            axMag = nexttile(tl); axPh = nexttile(tl);
            plotSweep(S, axMag, axPh, m{1}, w{1});
            files{end + 1} = fullfile(S.folder, sprintf('overlay_%s_%s.png', m{1}, w{1})); %#ok<AGROW>
            exportgraphics(fig, files{end}, 'Resolution', 150);
            clear cleanup
        end
    end
end

function tf = hasAny(S, method, impedance)
    tf = false;
    for k = 1:numel(S.runs)
        f = spectrum(S, k, method, impedance);
        if ~isempty(f), tf = true; return, end
    end
end

function plotSweep(S, axMag, axPh, method, impedance)
    cla(axMag); cla(axPh);
    legend(axMag, 'off');
    n = numel(S.runs);
    colors = parula(max(n, 2) + 1);
    lines = gobjects(0);
    labels = {};
    hold(axMag, 'on'); hold(axPh, 'on');
    for k = 1:n
        [f, Z] = spectrum(S, k, method, impedance);
        if isempty(f), continue, end
        label = describe(S.parameters, S.runs(k).values);
        lm = plot(axMag, f, abs(Z), '-', 'Color', colors(k, :), 'LineWidth', 1.5, ...
            'Tag', sprintf('BiocadSweepRun%d', k), 'DisplayName', label);
        lp = plot(axPh, f, angle(Z) * 180 / pi, '-', 'Color', colors(k, :), 'LineWidth', 1.5, ...
            'Tag', sprintf('BiocadSweepRun%d', k), 'DisplayName', label);
        addRunDataTip([lm lp], sprintf('%s: %s', S.runs(k).name, label), numel(f));
        lines(end + 1) = lm; %#ok<AGROW>
        labels{end + 1} = describe(S.parameters, S.runs(k).values); %#ok<AGROW>
    end
    hold(axMag, 'off'); hold(axPh, 'off');
    set(axMag, 'XScale', 'log', 'YScale', 'log');
    set(axPh, 'XScale', 'log');
    grid(axMag, 'on'); grid(axPh, 'on');
    if strcmp(impedance, 'probes')
        where = 'between the probes';
    else
        where = 'between the electrodes';
    end
    title(axMag, sprintf('%s - %s: |Z| %s', S.name, method, where), 'Interpreter', 'none');
    title(axPh, sprintf('%s - phase %s', method, where), 'Interpreter', 'none');
    ylabel(axMag, '|Z| (\Omega)');
    ylabel(axPh, 'Phase (deg)');
    xlabel(axPh, 'Frequency (Hz)');
    % A legend only while it stays readable; with more runs it would hide
    % the curves: hover a curve or click a table row to identify a run.
    if ~isempty(lines) && numel(lines) <= 8
        legend(axMag, lines, labels, 'Location', 'best', 'Interpreter', 'none', 'FontSize', 8);
    elseif ~isempty(lines)
        subtitle(axMag, sprintf(['%d runs: hover a curve, or click a row of the table, ' ...
            'to see its parameters'], numel(lines)), 'FontSize', 9, 'Color', [0.35 0.35 0.35]);
    end
end

function addRunDataTip(h, label, n)
% Show the run and its parameter values in the data tip of each curve.
    for i = 1:numel(h)
        try
            h(i).DataTipTemplate.DataTipRows(end + 1) = dataTipTextRow('Run', repmat({label}, 1, n));
        catch
        end
    end
end
