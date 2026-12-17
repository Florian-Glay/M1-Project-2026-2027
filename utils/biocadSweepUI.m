function varargout = biocadSweepUI(action, app, varargin)
%BIOCADSWEEPUI  "Parametric sweep" tab: a front end for biocadParametricSweep.
%
%   Left : up to three parameters with their values, sweep mode, mesh,
%          double-layer thickness (for Cdl), name, Run / Stop / Load.
%   Right: all spectra overlaid (|Z| in ohm, phase) for the chosen method
%          and impedance, and the table of runs.
%
%   Values: a list "0.5, 1, 2", a range "0.5:0.5:2", or "lin(a,b,n)" /
%   "log(a,b,n)" for n linearly / logarithmically spaced values.
    switch action
        case 'init'
            buildTab(app);
        case 'refresh'
            refreshParameters(app);
        case 'layout'
            layoutTab(app);
        case 'parse'
            varargout{1} = parseValues(varargin{1});
        otherwise
            error('BIOCAD:SweepUI', 'Unknown sweep UI action "%s".', action);
    end
end

function layoutTab(app)
%LAYOUTTAB Adapt the sweep tab to the available window size.
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab');
    if isempty(tab) || ~isvalid(tab(1)), return, end
    h = getappdata(tab(1), 'BiocadSweep');
    if ~isfield(h, 'main') || ~isvalid(h.main), return, end
    try
        w = max(1, h.main.Position(3));
        height = max(1, h.main.Position(4));
        h.main.ColumnWidth = {min(380, max(280, round(0.24 * w))), '1x'};
        if isfield(h, 'right') && isvalid(h.right)
            tableHeight = min(220, max(120, round(0.18 * height)));
            h.right.RowHeight = {'1x', '1x', tableHeight};
        end
    catch
        % MATLAB may be between two tab-group resize passes.
    end
end

% ================================================================ layout
function buildTab(app)
    if ~isempty(findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab'))
        return
    end
    P = biocadParametricSweep('catalog');
    tab = uitab(app.MainTabGroup, 'Title', 'Parametric sweep', 'Tag', 'BiocadSweepTab');
    main = uigridlayout(tab, [1 2]);
    main.ColumnWidth = {300, '1x'};
    main.Padding = [6 6 6 6];

    pnl = uipanel(main, 'Title', 'Parametric sweep settings');
    g = uigridlayout(pnl, [30 1]);
    g.Scrollable = 'on';
    g.RowSpacing = 4;
    g.Padding = [8 8 8 8];
    g.RowHeight = [{22, 30}, repmat({18, 24, 24}, 1, 3), {18, 24, 18, 24, 18, 24, 18, 24, 22, ...
        30, 30, 64, 10, 22, 18, 24, 18, 24, '1x'}];

    uilabel(g, 'Text', '1. Parameters (geometry and mesh unchanged)', 'FontWeight', 'bold');
    h.materials = uilabel(g, 'Text', '', 'WordWrap', 'on', 'FontSize', 10, ...
        'FontColor', [0.3 0.3 0.3], 'VerticalAlignment', 'top');
    items = [{'(none)'}, {P.label}];
    data = [{''}, {P.key}];
    defaults = {'CM2_sigma', ''; '', ''; '', ''};
    for i = 1:3
        uilabel(g, 'Text', sprintf('Parameter %d', i), 'FontSize', 11);
        h.param(i) = uidropdown(g, 'Items', items, 'ItemsData', data, 'Value', defaults{i, 1}, ...
            'ValueChangedFcn', @(~,~) parameterChanged(app), ...
            'DropDownOpeningFcn', @(~,~) updatePlaceholders(app));
        h.values(i) = uieditfield(g, 'text', 'Value', defaults{i, 2}, ...
            'Placeholder', 'e.g. 0.5, 1, 2  |  0.5:0.5:2  |  lin(0.5,2,4)  |  log(0.01,1,5)', ...
            'ValueChangedFcn', @(~,~) updateInfo(app));
    end
    uilabel(g, 'Text', 'With several parameters', 'FontSize', 11);
    h.mode = uidropdown(g, 'Items', {'Every combination (grid)', ...
        'One at a time (others at Materials-tab value)'}, 'ItemsData', {'grid', 'oneAtATime'}, ...
        'Value', 'grid', 'ValueChangedFcn', @(~,~) updateInfo(app));
    uilabel(g, 'Text', 'Mesh for the sweep (built once, reused)', 'FontSize', 11);
    names = {'Extremely fine', 'Extra fine', 'Finer', 'Fine', 'Normal', 'Coarse', 'Coarser', ...
        'Extra coarse', 'Extremely coarse'};
    h.mesh = uidropdown(g, 'Items', [{'Geometry & Mesh tab setting'}, ...
        arrayfun(@(k) sprintf('%d - %s', k, names{k}), 1:9, 'UniformOutput', false)], ...
        'ItemsData', num2cell(0:9), 'Value', 9);
    uilabel(g, 'Text', 'Double-layer thickness for Cdl (m), 0 = measure', 'FontSize', 11);
    h.thickness = uieditfield(g, 'numeric', 'Value', 0, 'Limits', [0 Inf], ...
        'ValueChangedFcn', @(~,~) updatePlaceholders(app), ...
        'ValueDisplayFormat', '%.4g');
    uilabel(g, 'Text', 'Sweep name (folder in the store directory)', 'FontSize', 11);
    h.name = uieditfield(g, 'text', 'Value', 'sweep');
    h.count = uilabel(g, 'Text', '', 'FontSize', 11, 'FontColor', [0.3 0.3 0.3]);
    b1 = uigridlayout(g, [1 2]); b1.Padding = [0 0 0 0];
    h.runBtn = uibutton(b1, 'Text', 'Run sweep', 'FontWeight', 'bold', ...
        'ButtonPushedFcn', @(~,~) runSweep(app));
    h.stopBtn = uibutton(b1, 'Text', 'Stop', 'Enable', 'off', ...
        'ButtonPushedFcn', @(~,~) requestStop(app));
    b2 = uigridlayout(g, [1 2]); b2.Padding = [0 0 0 0];
    uibutton(b2, 'Text', 'Load sweep...', 'ButtonPushedFcn', @(~,~) loadSweep(app));
    h.folderBtn = uibutton(b2, 'Text', 'Open folder', 'Enable', 'off', ...
        'ButtonPushedFcn', @(~,~) openFolder(app));
    h.status = uilabel(g, 'Text', ['Methods, frequencies and electrodes come from the Study ' ...
        'and Electrodes tabs and from Simulation > Probe impedance.'], 'WordWrap', 'on', 'FontSize', 11, ...
        'FontColor', [0.3 0.3 0.3], 'VerticalAlignment', 'top');
    uilabel(g, 'Text', '');
    uilabel(g, 'Text', '2. Display', 'FontWeight', 'bold');
    uilabel(g, 'Text', 'Method', 'FontSize', 11);
    h.method = uidropdown(g, 'Items', {'SPICE', 'FEM', 'ANA'}, 'Value', 'SPICE', ...
        'ValueChangedFcn', @(~,~) redraw(app));
    uilabel(g, 'Text', 'Impedance', 'FontSize', 11);
    h.which = uidropdown(g, 'Items', {'Between the electrodes', 'Between the probes'}, ...
        'ItemsData', {'electrodes', 'probes'}, 'Value', 'electrodes', ...
        'ValueChangedFcn', @(~,~) redraw(app));
    uilabel(g, 'Text', '');

    right = uigridlayout(main, [3 1]);
    right.RowHeight = {'1x', '1x', 160};
    right.Padding = [0 0 0 0];
    h.axMag = uiaxes(right);
    h.axPh = uiaxes(right);
    h.table = uitable(right, 'RowName', [], ...
        'CellSelectionCallback', @(~, event) highlightRun(app, event));
    h.main = main;
    h.right = right;
    title(h.axMag, 'Impedance magnitude'); ylabel(h.axMag, '|Z| (\Omega)');
    title(h.axPh, 'Impedance phase'); ylabel(h.axPh, 'Phase (deg)');
    xlabel(h.axPh, 'Frequency (Hz)');

    h.S = [];
    h.stop = false;
    h.layerE = NaN;
    setappdata(tab, 'BiocadSweep', h);
    refreshParameters(app);
end

function refreshParameters(app)
% Offer only the parameters whose material exists in the loaded model.
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab');
    if isempty(tab), return, end
    h = getappdata(tab(1), 'BiocadSweep');
    model = [];
    try
        model = app.loadedModel.model;
    catch
    end
    [P, labels] = biocadParametricSweep('available', model);
    items = [{'(none)'}, {P.label}];
    data = [{''}, {P.key}];
    for i = 1:3
        old = h.param(i).Value;
        h.param(i).Items = items;
        h.param(i).ItemsData = data;
        if ~isempty(old) && any(strcmp(data, old))
            h.param(i).Value = old;
        elseif i == 1 && numel(data) > 1
            h.param(i).Value = data{2};
        else
            h.param(i).Value = '';
        end
    end
    h.layerE = NaN;
    if any(strcmp({P.key}, 'Cdl'))
        try
            h.layerE = biocadParametricSweep('layerThickness', model);
        catch
        end
    end
    if isempty(model)
        h.materials.Text = 'Load a COMSOL model (File tab) to see the parameters it allows.';
    elseif isempty(P)
        h.materials.Text = sprintf(['No sweepable material (Culture medium, Matrix, ' ...
            'Double layer) in this model. Materials: %s.'], strjoin(labels, ', '));
    else
        h.materials.Text = sprintf('Materials in the model: %s.', strjoin(labels, ', '));
    end
    store(app, h);
    updatePlaceholders(app);
    updateInfo(app);
end

function parameterChanged(app)
    updatePlaceholders(app);
    updateInfo(app);
end

function updatePlaceholders(app)
% Grey hint in each empty value box: the parameter's current (initial) value.
    h = handles(app);
    examples = 'e.g. 0.5, 1, 2  |  0.5:0.5:2  |  lin(0.5,2,4)  |  log(0.01,1,5)';
    for i = 1:3
        key = h.param(i).Value;
        if isempty(key)
            h.values(i).Placeholder = examples;
        else
            h.values(i).Placeholder = sprintf('Initial: %s   (%s)', currentValue(app, h, key), examples);
        end
    end
end

function txt = currentValue(app, h, key)
% Value the model starts from, read from the Materials tab (Cdl from the
% double-layer permittivity: Cdl = eps_r * eps0 / e).
    txt = '?';
    try
        P = biocadParametricSweep('catalog');
        p = P(strcmp({P.key}, key));
        v = app.(p.field).Value;
        if strcmp(key, 'Cdl')
            e = h.thickness.Value;
            if ~(e > 0), e = h.layerE; end
            if ~(e > 0)
                txt = sprintf('eps_r = %g (thickness unknown)', v);
                return
            end
            v = v * 8.8541878128e-12 / e;
        end
        txt = strtrim(sprintf('%.4g %s', v, strrep(p.unit, '^2', char(178))));
    catch
    end
end

function h = handles(app)
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab');
    h = getappdata(tab(1), 'BiocadSweep');
end

function store(app, h)
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab');
    setappdata(tab(1), 'BiocadSweep', h);
end

function selectTab(app)
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadSweepTab');
    app.MainTabGroup.SelectedTab = tab(1);
end

% ================================================================ input
function spec = readSpec(app)
    h = handles(app);
    spec = struct();
    spec.parameters = struct('key', {}, 'values', {});
    for i = 1:3
        key = h.param(i).Value;
        if isempty(key), continue, end
        if any(strcmp({spec.parameters.key}, key))
            error('BIOCAD:Sweep', 'Parameter %d is selected twice.', i);
        end
        v = parseValues(h.values(i).Value);
        if isempty(v)
            error('BIOCAD:Sweep', 'Give values for parameter %d.', i);
        end
        spec.parameters(end + 1) = struct('key', key, 'values', v);
    end
    if isempty(spec.parameters)
        error('BIOCAD:Sweep', 'Choose at least one parameter.');
    end
    spec.mode = h.mode.Value;
    spec.name = h.name.Value;
    spec.meshDensity = [];
    if h.mesh.Value > 0, spec.meshDensity = h.mesh.Value; end
    spec.layerThickness = [];
    if h.thickness.Value > 0, spec.layerThickness = h.thickness.Value; end
end

function n = countRuns(spec)
    counts = arrayfun(@(p) numel(p.values), spec.parameters);
    if strcmp(spec.mode, 'grid') || numel(counts) == 1
        n = prod(counts);
    else
        n = 1 + sum(counts);   % reference run + each parameter alone (at most)
    end
end

function updateInfo(app)
    h = handles(app);
    try
        spec = readSpec(app);
        n = countRuns(spec);
        if strcmp(spec.mode, 'oneAtATime') && numel(spec.parameters) > 1
            h.count.Text = sprintf('Up to %d runs', n);
        else
            h.count.Text = sprintf('%d run(s)', n);
        end
        h.count.FontColor = [0.3 0.3 0.3];
    catch err
        h.count.Text = err.message;
        h.count.FontColor = [0.75 0.1 0.1];
    end
end

function v = parseValues(txt)
% "0.5, 1, 2" | "0.5:0.5:2" | "lin(a,b,n)" | "log(a,b,n)"
    txt = strtrim(char(txt));
    v = [];
    if isempty(txt), return, end
    tok = regexp(txt, '^(lin|log)\s*\(\s*([^,]+),([^,]+),([^,\)]+)\)$', 'tokens', 'once');
    if ~isempty(tok)
        a = str2double(tok{2}); b = str2double(tok{3}); n = str2double(tok{4});
        if any(~isfinite([a b n])) || n < 2 || n ~= round(n)
            error('BIOCAD:Sweep', 'Use lin(a,b,n) or log(a,b,n) with numbers and n >= 2.');
        end
        if strcmp(tok{1}, 'lin')
            v = linspace(a, b, n);
        else
            if a <= 0 || b <= 0
                error('BIOCAD:Sweep', 'log(a,b,n) needs a > 0 and b > 0.');
            end
            v = logspace(log10(a), log10(b), n);
        end
        return
    end
    if contains(txt, ':')
        parts = str2double(strsplit(txt, ':'));
        if numel(parts) == 2, parts = [parts(1) 1 parts(2)]; end
        if numel(parts) ~= 3 || any(~isfinite(parts)) || parts(2) == 0
            error('BIOCAD:Sweep', 'Use a:step:b with numbers and a non-zero step.');
        end
        v = parts(1):parts(2):parts(3);
        if isempty(v)
            error('BIOCAD:Sweep', 'a:step:b gives no value: check the sign of the step.');
        end
        return
    end
    parts = regexp(txt, '[,;\s]+', 'split');
    parts = parts(~cellfun(@isempty, parts));
    v = str2double(parts);
    if any(~isfinite(v))
        error('BIOCAD:Sweep', 'Values must be numbers separated by commas.');
    end
end

% ================================================================ actions
function runSweep(app)
    refreshParameters(app);   % also refreshes the 'Initial' hints
    h = handles(app);
    try
        spec = readSpec(app);
    catch err
        uialert(app.UIFigure, err.message, 'Parametric sweep');
        return
    end
    n = countRuns(spec);
    if n > 20
        answer = uiconfirm(app.UIFigure, sprintf('This sweep runs up to %d simulations. Continue?', n), ...
            'Parametric sweep', 'Options', {'Run', 'Cancel'}, 'DefaultOption', 'Run');
        if ~strcmp(answer, 'Run'), return, end
    end
    h.stop = false;
    h.runBtn.Enable = 'off';
    h.stopBtn.Enable = 'on';
    h.status.Text = 'Starting the sweep...';
    store(app, h);
    controls = onCleanup(@() enableControls(app));
    spec.stopFcn = @() stopRequested(app);
    spec.progressFcn = @(k, total, S) progress(app, k, total, S);
    drawnow;
    try
        S = biocadParametricSweep('run', app, spec);
    catch err
        uialert(app.UIFigure, err.message, 'Parametric sweep');
        h = handles(app);
        h.status.Text = err.message;
        store(app, h);
        return
    end
    h = handles(app);
    h.S = S;
    h.folderBtn.Enable = 'on';
    nOk = sum([S.runs.ok]);
    if S.stopped
        h.status.Text = sprintf('Stopped: %d of %d runs done. Results in %s', nOk, numel(S.runs), S.folder);
    else
        h.status.Text = sprintf('Done: %d of %d runs succeeded. Results, CSV and figures in %s', ...
            nOk, numel(S.runs), S.folder);
    end
    store(app, h);
    selectTab(app);
    redraw(app);
end

function progress(app, k, total, S)
    h = handles(app);
    h.S = S;
    last = S.runs(end);
    if last.ok
        state = sprintf('%.1f s', last.seconds);
    else
        state = ['failed: ' last.message];
    end
    h.status.Text = sprintf('Run %d of %d done (%s).', k, total, state);
    store(app, h);
    selectTab(app);
    redraw(app);
    drawnow;
end

function tf = stopRequested(app)
    drawnow;   % lets a click on Stop be processed
    h = handles(app);
    tf = h.stop;
end

function requestStop(app)
    h = handles(app);
    h.stop = true;
    h.status.Text = 'Stopping after the current run...';
    store(app, h);
end

function enableControls(app)
    try
        h = handles(app);
        h.runBtn.Enable = 'on';
        h.stopBtn.Enable = 'off';
        store(app, h);
    catch
    end
end

function loadSweep(app)
    start = char(app.settings.workingDir);
    if ~isfolder(start), start = pwd; end
    [f, p] = uigetfile(fullfile(start, 'sweep.mat'), 'Select a sweep.mat file');
    figure(app.UIFigure);
    if isequal(f, 0), return, end
    h = handles(app);
    try
        h.S = biocadParametricSweep('load', fullfile(p, f));
    catch err
        uialert(app.UIFigure, err.message, 'Parametric sweep');
        return
    end
    h.folderBtn.Enable = 'on';
    h.status.Text = sprintf('Loaded %s: %d runs.', h.S.name, numel(h.S.runs));
    store(app, h);
    redraw(app);
end

function openFolder(app)
    h = handles(app);
    if ~isempty(h.S) && isfolder(h.S.folder)
        winopen(h.S.folder);
    end
end

function highlightRun(app, event)
% Clicking a row of the table brings that run's curves forward.
    if isempty(event.Indices), return, end
    k = event.Indices(1, 1);
    h = handles(app);
    tag = sprintf('BiocadSweepRun%d', k);
    for ax = [h.axMag h.axPh]
        L = findobj(ax, 'Type', 'line');
        set(L, 'LineWidth', 0.8);
        sel = findobj(L, 'Tag', tag);
        set(sel, 'LineWidth', 3.5);
        uistack(sel, 'top');
    end
    sel = findobj(h.axMag, 'Type', 'line', 'Tag', tag);
    if ~isempty(sel)
        subtitle(h.axMag, sprintf('Highlighted: run %d, %s', k, sel(1).DisplayName), ...
            'Interpreter', 'none', 'FontSize', 9, 'Color', [0 0 0]);
    end
end

function redraw(app)
    h = handles(app);
    S = h.S;
    if isempty(S) || isempty(S.runs)
        cla(h.axMag); cla(h.axPh);
        h.table.Data = table();
        return
    end
    biocadParametricSweep('plot', S, h.axMag, h.axPh, h.method.Value, h.which.Value);
    T = biocadParametricSweep('runsTable', S);
    keep = setdiff(T.Properties.VariableNames, {'index', 'measurement'}, 'stable');
    h.table.Data = T(:, keep);
end
