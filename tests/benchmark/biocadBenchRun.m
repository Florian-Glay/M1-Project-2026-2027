function r = biocadBenchRun(app, c, level, opt)
%BIOCADBENCHRUN  One BIOCAD study, run through the app without clicks.
%   r = biocadBenchRun(app, c, level, opt) loads the model of validation
%   case c (see biocadValidationCases), meshes it with COMSOL size level
%   (1 extremely fine ... 9 extremely coarse) and runs the normal study.
%   Shared by benchmark_biocad and convergence_biocad.
%
%   opt fields (all optional):
%     order        element order used by BOTH solvers: SPICE circuit
%                  (1 or 2) and COMSOL shape functions (1, 2, 3...).
%                  [] keeps BIOCAD's choices (SPICE 'auto', FEM as saved).
%     femOrder     COMSOL order when it must differ from order (e.g. P3)
%     studies      {'Finite Elements','Analytical'} (default) or {} for SPICE only
%     reduce       true (default, as the app): Xyce gets the reduced
%                  circuit; false: Xyce solves the full circuit
%     ppd          points per decade (default: the case's value)
%     profile      true: run under the MATLAB profiler and return its table
%     name         output folder name
%     saveNetwork  .mat file: keep the full RC network (G, C, port, f)
%                  for the parallel sweep check
%
%   r holds the sizes, the stage times (s), the errors against ANA (%)
%   and, with profile, the profiler's function table.

    if nargin < 4, opt = struct(); end
    opt = defaults(opt, struct('order', [], 'femOrder', [], ...
        'studies', {{'Finite Elements', 'Analytical'}}, 'reduce', true, ...
        'ppd', c.pointsPerDecade, 'profile', false, 'name', '', 'saveNetwork', ''));
    root = char(app.settings.srcDir);

    % ---- model and mesh -------------------------------------------------
    file = fullfile(root, c.model);
    loadTimer = tic;
    model = mphload(file);
    tLoad = toc(loadTimer);
    femOrder = opt.femOrder;
    if isempty(femOrder), femOrder = opt.order; end
    if ~isempty(femOrder)
        model.component('comp1').physics('ec').prop('ShapeProperty') ...
            .set('order_electricpotential', femOrder);
    end
    app.loadedModel.model = model;
    [~, n, e] = fileparts(file);
    app.loadedModel.filename = [n e];
    app.loadedModel.path = file;
    app.settings.dimensions = 3;
    app.settings.probes = 2;
    biocadElectrodeUI('refresh', app);
    biocadMaterialUI('refresh', app);
    biocadGeometryUI('refresh', app);
    biocadGeometryUI('density', app, level);

    % ---- study settings (same as the Validation tab) --------------------
    app.minFrequencyEditField.Value = c.freq(1); app.minFrequencyUnitDropDown.Value = 'Hz';
    app.maxFrequencyEditField.Value = c.freq(2); app.maxFrequencyUnitDropDown.Value = 'Hz';
    f = 10.^(log10(c.freq(1)) + (0:floor(opt.ppd*log10(c.freq(2)/c.freq(1))))/opt.ppd);
    app.intFrequencyEditField.Value = f(ceil(numel(f)/2)); app.intFrequencyUnitDropDown.Value = 'Hz';
    app.PointsperdecadeEditField.Value = opt.ppd;
    app.VoltageDropEditField.Value = c.voltage_mV; app.VoltageUnitDropDown.Value = 'mV';
    app.StudiesListBox.Value = opt.studies;
    name = opt.name;
    if isempty(name)
        name = sprintf('Bench_%s_L%d_%s', c.id, level, char(datetime('now', 'Format', 'HHmmss')));
    end
    field = findall(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadOutputName');
    field(1).Value = name;
    app.lastResultFolderName = '';

    global tlm;
    tlm.conf.validationFourPoint = startsWith(c.id, 'case3');
    tlm.conf.elementOrderOverride = [];
    if ~isempty(opt.order), tlm.conf.elementOrderOverride = min(opt.order, 2); end
    tlm.conf.reduceCircuit = opt.reduce;
    tlm.conf.benchmarkNetworkFile = opt.saveNetwork;
    guard = onCleanup(@clearOverrides);

    % ---- run --------------------------------------------------------------
    here = pwd;
    back = onCleanup(@() cd(here));
    if opt.profile
        profile('clear'); profile('on');
    end
    wall = tic;
    biocadStudyUI('run', app, false);
    tWall = toc(wall);
    if opt.profile
        profile('off');
        info = profile('info');
    end
    if isempty(char(app.lastResultFolderName))
        error('BIOCAD:BenchRun', 'The study %s failed: see the MATLAB console.', name);
    end
    runDir = fullfile(char(app.settings.workingDir), char(app.lastResultFolderName));

    % ---- collect ----------------------------------------------------------
    timing = readJson(fullfile(runDir, 'tlm_timing.json'));
    stats = readJson(fullfile(runDir, 'run_stats.json'));
    v = app.tlm.var;
    r = struct();
    r.case = c.id; r.level = level; r.dir = runDir;
    r.reduce = opt.reduce;
    r.spice_order = get(stats, 'spice_element_order', NaN);
    r.fem_order = NaN;
    try
        r.fem_order = str2double(string(model.component('comp1').physics('ec') ...
            .prop('ShapeProperty').getString('order_electricpotential')));
    catch
    end
    r.frequencies = numel(f);
    r.mesh_nodes = get(stats, 'mesh_nodes', NaN);
    r.mesh_elements = get(stats, 'mesh_elements', NaN);
    r.spice_unknowns = get(stats, 'spice_nodes', NaN);
    r.fem_dof = get(stats, 'fem_dof', NaN);
    r.t_load_model = tLoad;
    r.t_materials = get(timing, 'materials', NaN);     % RechercheIndice3Dnew
    r.t_connectivity = get(timing, 'connectivity', NaN); % Remplissage3Dnew
    r.t_assembly = get(timing, 'assembly', NaN);       % CalculRC3D
    netlist = get(timing, 'netlist', NaN);             % EcriNetList3Dnew
    rom = get(stats, 'reduction_seconds', 0);
    if ~opt.reduce, rom = 0; end
    % EcriNetList3Dnew solves the full network in MATLAB when it reduces it
    % (reduceRCNetwork): that part is a solve, not circuit generation.
    r.t_netlist_write = netlist - rom;
    r.t_matlab_sweep = rom;
    r.t_xyce = get(timing, 'solver', NaN);
    r.t_spice_other = get(timing, 'other', NaN);
    r.t_spice_total = get(timing, 'total', NaN);
    r.t_generation = r.t_materials + r.t_connectivity + r.t_assembly + r.t_netlist_write;
    r.t_spice_solve = r.t_matlab_sweep + r.t_xyce;
    r.t_fem_total = field0(v, 'time_for_fem');
    r.t_fem_solve = get(stats, 'fem_seconds_solver', NaN);
    r.t_fem_other = r.t_fem_total - r.t_fem_solve;
    r.t_ana = field0(v, 'time_for_ana');
    r.t_wall = tWall;
    r.t_postprocess = tWall - r.t_spice_total - nz(r.t_fem_total) - nz(r.t_ana);
    r.sweep_workers = NaN;
    if isfield(stats, 'network_sweep'), r.sweep_workers = stats.network_sweep.workers; end
    r.xyce_processes = get(timing, 'workers', NaN);

    [r.err_spice, r.err_fem] = errorsAgainstANA(runDir);
    r.profile = [];
    if opt.profile, r.profile = profileTable(info, root); end
end

% -------------------------------------------------------------------------
function [eS, eF] = errorsAgainstANA(runDir)
    eS = NaN; eF = NaN;
    try
        l = CompareResults(runDir, 'LoadOnly', true);
        if ~ismember('ANA', l.available), return; end
        methods = intersect({'SPICE', 'FEM', 'ANA'}, l.available, 'stable');
        res = CompareResults(runDir, 'Methods', methods, 'Reference', 'ANA', 'Threshold', 1);
        if isfield(res.cmp, 'SPICE'), eS = res.cmp.SPICE.maxErrMag; end
        if isfield(res.cmp, 'FEM'), eF = res.cmp.FEM.maxErrMag; end
    catch ME
        warning('BIOCAD:BenchCompare', 'No error against ANA: %s', ME.message);
    end
end

function T = profileTable(info, root)
% Functions of BIOCAD (src, utils) with their total and self time, and
% their three slowest lines.
    ft = info.FunctionTable;
    keep = false(numel(ft), 1);
    for k = 1:numel(ft)
        keep(k) = startsWith(ft(k).FileName, root, 'IgnoreCase', true) && ...
            ~contains(ft(k).FileName, [filesep 'tests' filesep]);
    end
    ft = ft(keep);
    T = struct('name', {}, 'file', {}, 'calls', {}, 'total', {}, 'self', {}, 'lines', {});
    for k = 1:numel(ft)
        childTime = 0;
        if ~isempty(ft(k).Children), childTime = sum([ft(k).Children.TotalTime]); end
        lines = ft(k).ExecutedLines;           % [line, calls, time]
        if ~isempty(lines)
            [~, o] = sort(lines(:, 3), 'descend');
            lines = lines(o(1:min(3, end)), :);
        end
        T(end+1) = struct('name', ft(k).FunctionName, 'file', ft(k).FileName, ...
            'calls', ft(k).NumCalls, 'total', ft(k).TotalTime, ...
            'self', ft(k).TotalTime - childTime, 'lines', lines); %#ok<AGROW>
    end
end

function s = readJson(file)
    s = struct();
    if isfile(file), s = jsondecode(fileread(file)); end
end

function v = get(s, f, d)
    if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end
end

function v = field0(s, f)
    v = NaN;
    if isfield(s, f) && ~isempty(s.(f)), v = s.(f); end
end

function v = nz(x)
    v = x; if ~isfinite(v), v = 0; end
end

function o = defaults(o, d)
    for f = fieldnames(d)'
        if ~isfield(o, f{1}), o.(f{1}) = d.(f{1}); end
    end
end

function clearOverrides
    global tlm;
    if ~isstruct(tlm) || ~isfield(tlm, 'conf'), return; end
    stale = intersect(fieldnames(tlm.conf), {'validationFourPoint', 'elementOrderOverride', 'reduceCircuit', 'benchmarkNetworkFile'});
    tlm.conf = rmfield(tlm.conf, stale);
end
