function varargout = biocadProbeUI(action, app, varargin)
% BIOCAD version 2 - "Probe impedance" tab.
% Actions: 'init', 'refreshPoints', 'apply', 'studyComplete'
    switch action
        case 'init'
            buildTab(app);
        case 'refreshPoints'
            refreshPoints(app);
        case 'apply'
            applySelection(app);
        case 'studyComplete'
            folder = char(varargin{1});
            writeProbeInfo(folder);
            removeStaleProbeFiles(folder);
            extractSpiceProbe(folder);
            loadFolder(app, folder, false);
        otherwise
            error('BIOCAD:ProbeUI', 'Unknown probe UI action "%s".', action);
    end
    if nargout > 0
        varargout{1} = [];
    end
end
% ================================================================ layout
function buildTab(app)
    parent = biocadSimulationUI('parent', app);
    tab = findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadProbeTab');
    if ~isempty(tab)
        tab = tab(1);
        if ~isequal(tab.Parent, parent)
            tab.Parent = parent;
        end
        if isappdata(tab, 'BiocadProbe')
            return
        end
    else
        tab = uitab(parent, 'Title', 'Probe impedance', 'Tag', 'BiocadProbeTab');
    end
    METHODS = {'SPICE', 'FEM', 'ANA'};
    tab.BackgroundColor = [0.9412 0.9412 0.9412];

    main = uigridlayout(tab, [1 2]);
    main.ColumnWidth = {340, '1x'};
    main.Padding = [6 6 6 6];
    main.BackgroundColor = tab.BackgroundColor;
    pnl = uipanel(main, 'Title', 'Probe impedance settings');
    g = uigridlayout(pnl, [30 1]);
    g.Scrollable = 'on';
    g.RowSpacing = 5;
    g.Padding = [8 8 8 8];
    g.RowHeight = {22, 24, 26, 18, 24, 18, 24, 56, ...
                   22, 26, 22, 22, 22, ...
                   22, 22, 22, 22, 22, 24, 22, 24, ...
                   22, 24, 22, 24, 22, 95, 28, 45, '1x'};

    uilabel(g, 'Text', '1. Measurement points (before Run)', 'FontWeight', 'bold');
    h.mode = uidropdown(g, ...
        'Items', {'Auto: pt3 / pt4 if they exist', '2-point: between the electrodes', ...
                  '4-point: between two COMSOL points'}, ...
        'ItemsData', {'auto', '2', '4'}, 'Value', '2', 'Tag', 'BiocadProbeMode', ...
        'ValueChangedFcn', @(~,~) updateInfo(app));
    uibutton(g, 'Text', 'Read points from COMSOL model', ...
        'Tag', 'BiocadReadProbes', 'ButtonPushedFcn', @(~,~) selectPoints(app));
    uilabel(g, 'Text', 'Probe A', 'FontSize', 11);
    h.probeA = uidropdown(g, 'Tag', 'BiocadProbeA', 'Items', {'(no points read)'}, 'ItemsData', {''}, ...
        'ValueChangedFcn', @(~,~) updateInfo(app));
    uilabel(g, 'Text', 'Probe B', 'FontSize', 11);
    h.probeB = uidropdown(g, 'Tag', 'BiocadProbeB', 'Items', {'(no points read)'}, 'ItemsData', {''}, ...
        'ValueChangedFcn', @(~,~) updateInfo(app));
    h.info = uilabel(g, 'Text', 'Load a COMSOL model, then read its points.', ...
        'WordWrap', 'on', 'FontSize', 11, 'VerticalAlignment', 'top', ...
        'FontColor', [0.25 0.25 0.25]);
    uilabel(g, 'Text', '2. Results', 'FontWeight', 'bold');
    buttons = uigridlayout(g, [1 2]);
    buttons.Padding = [0 0 0 0];
    buttons.ColumnSpacing = 8;
    uibutton(buttons, 'Text', 'Last run', 'ButtonPushedFcn', @(~,~) loadLast(app));
    uibutton(buttons, 'Text', 'Browse...', 'ButtonPushedFcn', @(~,~) browse(app));
    uilabel(g, 'Text', 'Impedance to show', 'FontWeight', 'bold');
    h.showElec = uicheckbox(g, 'Text', 'Between the electrodes (2-point)', 'Value', true, ...
        'Enable', 'off', 'ValueChangedFcn', @(~,~) runComparison(app));
    h.showProbe = uicheckbox(g, 'Text', 'Between the probes', 'Value', true, ...
        'Enable', 'off', 'ValueChangedFcn', @(~,~) runComparison(app));
    uilabel(g, 'Text', 'Methods to compare', 'FontWeight', 'bold');
    for k = 1:numel(METHODS)
        h.chk.(METHODS{k}) = uicheckbox(g, 'Text', METHODS{k}, 'Value', false, ...
            'Enable', 'off', 'ValueChangedFcn', @(~,~) runComparison(app));
    end
    uilabel(g, 'Text', 'Reference method (ANA = analytical)', 'FontWeight', 'bold');
    h.refDrop = uidropdown(g, 'Items', {'ANA'}, 'Value', 'ANA', ...
        'ValueChangedFcn', @(~,~) runComparison(app));
    uilabel(g, 'Text', 'Error measure', 'FontWeight', 'bold');
    h.measDrop = uidropdown(g, ...
        'Items', {'Complex: 100|Z-Zref|/|Zref|', 'Magnitude only: |Z|'}, ...
        'ItemsData', {'complex', 'magnitude'}, 'Value', 'complex', ...
        'ValueChangedFcn', @(~,~) runComparison(app));
    uilabel(g, 'Text', 'Divergence threshold (%)', 'FontWeight', 'bold');
    h.thrEdit = uieditfield(g, 'numeric', 'Value', 1, 'Limits', [0 Inf], ...
        'LowerLimitInclusive', 'off', 'ValueChangedFcn', @(~,~) runComparison(app));
    uilabel(g, 'Text', 'Phase error threshold (deg)', 'FontWeight', 'bold');
    h.phaseThrEdit = uieditfield(g, 'numeric', 'Value', 5, 'Limits', [0 180], ...
        'LowerLimitInclusive', 'off', 'ValueChangedFcn', @(~,~) runComparison(app));
    uilabel(g, 'Text', 'Export formats', 'FontWeight', 'bold');
    h.fmtList = uilistbox(g, 'Items', {'csv', 'xlsx', 'mat', 'txt', 'png', 'pdf'}, ...
        'Multiselect', 'on', 'Value', {'csv', 'png'});
    h.exportBtn = uibutton(g, 'Text', 'Export', 'Enable', 'off', ...
        'ButtonPushedFcn', @(~,~) onExport(app));
    h.status = uilabel(g, 'Text', 'Run a study, or use "Browse..." to load a result folder.', ...
        'WordWrap', 'on', 'VerticalAlignment', 'top', 'FontColor', [0.4 0.4 0.4]);

    right = uigridlayout(main, [5 1]);
    right.RowHeight = {'1x', '1x', '1x', '1x', 200};
    right.RowSpacing = 4;
    right.Padding = [0 0 0 0];
    right.BackgroundColor = tab.BackgroundColor;
    h.axs = struct( ...
        'Mag',      uiaxes(right), ...
        'Phase',    uiaxes(right), ...
        'Err',      uiaxes(right), ...
        'PhaseErr', uiaxes(right));
    title(h.axs.Mag, 'Bode diagram : Magnitude');
    title(h.axs.Phase, 'Bode diagram : Phase');
    title(h.axs.Err, 'Deviation from the reference');
    title(h.axs.PhaseErr, 'Phase error vs reference');
    try
        h.summaryArea = uihtml(right);
        h.summaryArea.HTMLSource = messageHtml({ ...
            'Choose the measurement points, run the study: SPICE, FEM and ANA appear here.'});
    catch
        h.summaryArea = uitextarea(right, 'Editable', 'off', 'Value', {''}, ...
            'FontName', 'Courier New');
    end

    h.methods = METHODS;
    h.points = struct('tag', {}, 'coord', {});
    h.unit = '';
    h.res = [];
    h.resP = [];
    h.cmpE = []; h.cmpP = [];
    h.folder = '';
    h.measurement = '';
    setappdata(tab, 'BiocadProbe', h);
    try
        refreshPoints(app);
    catch
    end
end

% ========================================================= COMSOL points
function selectPoints(app)
    h0 = handles(app);
    try
        if isempty(app.loadedModel.model) && ~isempty(h0.res)
            loadAssociatedModel(app, h0.res);
        end
    catch
    end
    refreshPoints(app);
    h = handles(app);
    if numel(h.points) >= 2
        h.mode.Value = '4';
    end
    updateInfo(app);
end

function refreshPoints(app)
    h = handles(app);
    if isempty(h), return, end
    previousA = h.probeA.Value;
    previousB = h.probeB.Value;
    model = [];
    try
        model = app.loadedModel.model;
    catch
    end
    if isempty(model)
        h.points = struct('tag', {}, 'coord', {});
        set(h.probeA, 'Items', {'(no model loaded)'}, 'ItemsData', {''}, 'Value', '');
        set(h.probeB, 'Items', {'(no model loaded)'}, 'ItemsData', {''}, 'Value', '');
        store(app, h);
        h.info.Text = 'No COMSOL model loaded (File tab), so no points to list.';
        return
    end
    try
        [points, unit] = listPoints(model);
    catch err
        h.info.Text = ['Could not read the COMSOL points: ' err.message];
        return
    end
    h.points = points;
    h.unit = unit;
    if isempty(points)
        set(h.probeA, 'Items', {'(no extra points in the geometry)'}, 'ItemsData', {''});
        set(h.probeB, 'Items', {'(no extra points in the geometry)'}, 'ItemsData', {''});
    else
        items = cell(1, numel(points));
        for k = 1:numel(points)
            items{k} = sprintf('%s  [%.4g, %.4g, %.4g] %s', points(k).tag, points(k).coord, unit);
        end
        data = {points.tag};
        set(h.probeA, 'Items', items, 'ItemsData', data);
        set(h.probeB, 'Items', items, 'ItemsData', data);
        if any(strcmp(data, 'pt3')), h.probeA.Value = 'pt3'; end
        if any(strcmp(data, 'pt4'))
            h.probeB.Value = 'pt4';
        elseif numel(data) > 1
            h.probeB.Value = data{2};
        end
        if ismember(previousA, data), h.probeA.Value = previousA; end
        if ismember(previousB, data), h.probeB.Value = previousB; end
    end
    store(app, h);
    updateInfo(app);
end

function [points, unit] = listPoints(model)
% Every geometry object that is a single vertex = a COMSOL "Point".
% Same call as RechercheIndice3Dnew (geom.obj(tag).getVertexCoord), so any
% point listed here can also be found by the solvers.
    geom = model.component('comp1').geom('geom1');
    unit = '';
    try
        unit = char(geom.lengthUnit());
    catch
    end
    tags = {};
    try
        t = geom.feature().tags();
        if ischar(t) || isstring(t), t = cellstr(t); end
        for k = 1:numel(t)
            if iscell(t), tags{end+1} = char(t{k}); else, tags{end+1} = char(t(k)); end %#ok<AGROW>
        end
    catch
    end
    try
        t = geom.objectNames();
        if ischar(t) || isstring(t), t = cellstr(t); end
        for k = 1:numel(t)
            if iscell(t), tags{end+1} = char(t{k}); else, tags{end+1} = char(t(k)); end %#ok<AGROW>
        end
    catch
    end
    tags = unique(tags, 'stable');
    points = struct('tag', {}, 'coord', {});
    for k = 1:numel(tags)
        tag = tags{k};
        if any(strcmpi(tag, {'pt1', 'pt2'}))
            continue   % electrode points used by the source and the sense resistor
        end
        c = readPointCoord(geom, tag);
        if isempty(c)
            continue
        end
        if size(c, 2) == 1 && numel(c) == 3
            points(end + 1) = struct('tag', tag, 'coord', c(:)'); %#ok<AGROW>
        end
    end
    % TiC (and similar models) create the four PU electrodes in a workplane
    % Array.  They are 2-D geometry objects, not Point features, so enumerate
    % the resulting objects and use their centres as probe locations.
    puPoints = listPickupGeometryPoints(model);
    if ~isempty(puPoints)
        points = [points, puPoints];
    end
    % Some COMSOL models implement sense probes as electric terminal
    % features instead of geometry objects.  Add those only when the PU
    % geometry did not already provide the individual probes.
    if isempty(puPoints)
        try
            ec = model.component('comp1').physics('ec');
            ft = ec.feature().tags();
            if ischar(ft) || isstring(ft), ft = cellstr(ft); end
            for k = 1:numel(ft)
                if iscell(ft), tag = char(ft{k}); else, tag = char(ft(k)); end
                if ~startsWith(lower(tag), 'term') || any(strcmpi(tag, {'term1','term2'})), continue, end
                points(end+1) = struct('tag', tag, 'coord', [NaN NaN NaN]); %#ok<AGROW>
            end
        catch
        end
    end
end

function points = listPickupGeometryPoints(model)
% Return individual objects from workplanes labelled PU/pick-up/probe.
% A TiC PU workplane contains arr1(1,1)..arr1(4,1), which must remain
% separate so the user can choose any two of the four probes.
    points = struct('tag', {}, 'coord', {});
    geom = model.component('comp1').geom('geom1');
    try, featureTags = cellstr(string(geom.feature.tags())); catch, return; end
    for k = 1:numel(featureTags)
        featureTag = featureTags{k};
        try
            feature = geom.feature(featureTag);
            label = lower(char(feature.label()));
            if ~(contains(label, 'pu') || contains(label, 'pick-up') || ...
                    contains(label, 'pickup') || contains(label, 'probe'))
                continue
            end
            sequence = feature.geom();
            objectNames = cellstr(string(sequence.objectNames()));
        catch
            continue
        end
        for j = 1:numel(objectNames)
            objectTag = objectNames{j};
            try
                bb = double(sequence.obj(objectTag).getBoundingBox());
                if numel(bb) >= 6
                    c = [mean(bb(1:2)), mean(bb(3:4)), mean(bb(5:6))];
                elseif numel(bb) >= 4
                    % Workplane objects expose a 2-D bounding box.  The
                    % TiC PU workplane lies on z=0, so promote its centre
                    % to a 3-D coordinate for the electrical mesh.
                    c = [mean(bb(1:2)), mean(bb(3:4)), 0];
                else
                    continue
                end
                if any(~isfinite(c)), continue; end
                tag = [featureTag '/' objectTag];
                if ~any(strcmp({points.tag}, tag))
                    points(end+1) = struct('tag', tag, 'coord', c); %#ok<AGROW>
                end
            catch
                % Ignore workplane helper objects without a final bounding box.
            end
        end
    end
end

function c = readPointCoord(geom, tag)
% COMSOL versions expose point coordinates either through geom.obj or the
% geometry feature.  TiC uses the latter representation for pt3/pt4.
    c = [];
    candidates = {tag, [tag '(1)']};
    for k = 1:numel(candidates)
        try
            c = double(geom.obj(candidates{k}).getVertexCoord());
            if ~isempty(c), return, end
        catch
        end
        try
            c = double(geom.feature(candidates{k}).getVertexCoord());
            if ~isempty(c), return, end
        catch
        end
    end
end

function writeProbeInfo(folder)
% Record which impedance the run computed, so a folder can be identified later.
    global tlm %#ok<GVMIS>
    try
        if isfield(tlm.conf, 'fourPoint') && tlm.conf.fourPoint
            text = sprintf('probes %s and %s (d = %g m along x)', ...
                tlm.var.probeTagSrc, tlm.var.probeTagRet, tlm.var.EcartementSonde);
        else
            text = 'no probes: electrodes only';
        end
        fid = fopen(fullfile(folder, 'probe_measurement.txt'), 'w');
        if fid >= 0
            fprintf(fid, '%s\n', text);
            fclose(fid);
        end
    catch
    end
end

% ============================================================ comparison
function loadLast(app)
    name = '';
    try
        name = char(app.lastResultFolderName);
    catch
    end
    if isempty(name)
        uialert(app.UIFigure, ['No simulation has been run in this session yet. ' ...
            'Use "Browse..." to choose a result folder.'], 'Probe impedance', 'Icon', 'info');
        return
    end
    loadFolder(app, fullfile(char(app.settings.workingDir), name), true);
end

function removeStaleProbeFiles(folder)
% A result folder can be reused (same output name): drop probe files that
% were not produced by this run, so old curves are never shown.
    global tlm %#ok<GVMIS>
    probeDir = fullfile(folder, 'probe');
    if ~isfolder(probeDir), return, end
    fourPoint = false;
    name = '';
    try
        fourPoint = isfield(tlm.conf, 'fourPoint') && tlm.conf.fourPoint;
        name = char(tlm.conf.Name);
    catch
    end
    main = dir(fullfile(folder, [name '.cir.FD.csv']));
    files = [dir(fullfile(probeDir, '*.fem')); dir(fullfile(probeDir, '*.ana')); ...
             dir(fullfile(probeDir, '*.csv'))];
    for k = 1:numel(files)
        old = ~fourPoint || isempty(main) || files(k).datenum < main(1).datenum - 1/86400;
        if old
            try
                delete(fullfile(probeDir, files(k).name));
            catch
            end
        end
    end
end

function extractSpiceProbe(folder)
% The v2 netlist appends the probe impedance (dB, deg) as the LAST two columns
% of <name>.cir.FD.csv. Copy them to probe\<name>.cir.FD.csv (4 columns, same
% layout as the main file) so CompareResults can read them.
    global tlm %#ok<GVMIS>
    try
        if ~(isfield(tlm.conf, 'fourPoint') && tlm.conf.fourPoint)
            return
        end
        name = char(tlm.conf.Name);
    catch
        return
    end
    src = fullfile(folder, [name '.cir.FD.csv']);
    if ~isfile(src), return, end
    fin = fopen(src, 'r');
    if fin < 0, return, end
    closeIn = onCleanup(@() fclose(fin));
    fgetl(fin);                                   % long Xyce header
    rows = zeros(0, 3);
    while true
        ln = fgetl(fin);
        if ~ischar(ln), break, end
        c = find(ln == ',');
        if numel(c) < 4, continue, end
        fr = sscanf(ln(c(1)+1:c(2)-1), '%f');
        db = sscanf(ln(c(end-1)+1:c(end)-1), '%f');
        ph = sscanf(ln(c(end)+1:end), '%f');
        if isscalar(fr) && isscalar(db) && isscalar(ph)
            rows(end+1, :) = [fr db ph]; %#ok<AGROW>
        end
    end
    if isempty(rows), return, end
    probeDir = fullfile(folder, 'probe');
    if ~isfolder(probeDir), mkdir(probeDir); end
    fout = fopen(fullfile(probeDir, [name '.cir.FD.csv']), 'w');
    if fout < 0, return, end
    fprintf(fout, 'FREQ,FREQ,ZDB_PROBES,ZPHASE_PROBES\n');
    fprintf(fout, '%.8e,%.8e,%.8e,%.8e\n', [rows(:,1) rows(:,1) rows(:,2) rows(:,3)]');
    fclose(fout);
end
function loadFolder(app, folder, showTab)
    h = handles(app);
    folder = regexprep(char(folder), '[\\\/]+$', '');
    try
        res = CompareResults(folder, 'LoadOnly', true);
    catch err
        h.status.Text = err.message;
        return
    end
    resP = [];
    probeDir = fullfile(folder, 'probe');
    if isfolder(probeDir)
        try
            resP = CompareResults(probeDir, 'LoadOnly', true, 'Name', res.name);
        catch
            resP = [];
        end
    end
    h.res = res;
    h.resP = resP;
    h.folder = folder;
    h.measurement = '';
    infoFile = fullfile(folder, 'probe_measurement.txt');
    if isfile(infoFile)
        h.measurement = strtrim(fileread(infoFile));
    end
    % Older four-point runs stored probe impedance in the main CSV.
    loadedFourPoint = false;
    try
        loadedFourPoint = isfield(res.params, 'electrodes') && ...
            isequal(double(res.params.electrodes), 4);
    catch
    end
    if loadedFourPoint && isempty(resP)
        resP = res;
        h.resP = resP;
        h.measurement = 'four-point result stored in the main result file';
    end
    % A result folder is not enough to enumerate alternative probes: load
    % the COMSOL model recorded with the study when no model is active.
    loadAssociatedModel(app, res);
    h.showElec.Enable = 'on';
    h.showProbe.Enable = onoff(~isempty(resP));
    h.showProbe.Value = ~isempty(resP);
    if loadedFourPoint, h.showElec.Value = false; end
    if isempty(resP)
        h.showProbe.Text = 'Between the probes (no probe results)';
    else
        h.showProbe.Text = 'Between the probes';
    end
    available = res.available;
    if ~isempty(resP), available = union(available, resP.available, 'stable'); end
    for k = 1:numel(h.methods)
        m = h.methods{k};
        found = any(strcmp(available, m));
        h.chk.(m).Enable = onoff(found);
        h.chk.(m).Value = found;
        if found
            h.chk.(m).Text = m;
        else
            h.chk.(m).Text = [m ' (no result file)'];
        end
    end
    h.refDrop.Items = available;
    if any(strcmp(available, 'ANA'))
        h.refDrop.Value = 'ANA';
    elseif any(strcmp(available, 'FEM'))
        h.refDrop.Value = 'FEM';
    else
        h.refDrop.Value = available{1};
    end
    store(app, h);
    try, refreshPoints(app); catch, end
    if loadedFourPoint
        h = handles(app);
        h.mode.Value = '4';
        try
            savedTags = cellstr(res.params.probe_tags);
            tags = {h.points.tag};
            if numel(savedTags) == 2 && all(ismember(savedTags, tags))
                h.probeA.Value = savedTags{1};
                h.probeB.Value = savedTags{2};
            end
        catch
        end
        store(app, h);
        updateInfo(app);
    end
    runComparison(app);
    if showTab
        tab = findall(app.MainTabGroup, 'Tag', 'BiocadProbeTab');
        if ~isempty(tab)
            biocadSimulationUI('select', app, tab(1));
        end
    end
end

function loadAssociatedModel(app, res)
    try
        if ~isfield(res, 'params') || ~isstruct(res.params)
            return
        end
        modelFile = '';
        if isfield(res.params, 'model_path'), modelFile = char(res.params.model_path); end
        if (~isfile(modelFile)) && isfield(res.params, 'model_file')
            projectRoot = fileparts(fileparts(mfilename('fullpath')));
            try, configuredRoot = char(app.settings.srcDir); catch, configuredRoot = ''; end
            roots = unique({configuredRoot, projectRoot, fileparts(configuredRoot), pwd}, 'stable');
            modelFile = '';
            for ir = 1:numel(roots)
                if isempty(roots{ir}), continue, end
                candidates = {fullfile(roots{ir}, 'models', char(res.params.model_file)), ...
                              fullfile(roots{ir}, 'model', char(res.params.model_file))};
                hit = find(cellfun(@isfile, candidates), 1);
                if ~isempty(hit), modelFile = candidates{hit}; break, end
            end
        end
        if ~isfile(modelFile), return; end
        current = app.loadedModel.model;
        if ~isempty(current)
            try
                if strcmpi(char(app.loadedModel.path), modelFile), return, end
            catch
            end
        end
        if isempty(which('mphload'))
            return
        end
        model = mphload(modelFile);
        app.loadedModel.model = model;
        app.loadedModel.path = modelFile;
        [~, n, e] = fileparts(modelFile);
        app.loadedModel.filename = [n e];
        try, biocadElectrodeUI('refresh', app); catch, end
    catch err
        warning('BIOCAD:ProbeModelLoad', 'Associated COMSOL model not loaded: %s', err.message);
    end
end

function runComparison(app)
    h = handles(app);
    if isempty(h.res), return, end
    sel = {};
    for k = 1:numel(h.methods)
        if h.chk.(h.methods{k}).Value, sel{end+1} = h.methods{k}; end %#ok<AGROW>
    end
    sets = struct('label', {}, 'style', {}, 'res', {});
    problems = {};
    pairs = {h.showElec.Value, 'Electrodes', '-', h.res; ...
             h.showProbe.Value && ~isempty(h.resP), 'Probes', '-.', h.resP};
    for k = 1:size(pairs, 1)
        if ~pairs{k, 1}, continue, end
        r = pairs{k, 4};
        use = sel(ismember(sel, r.available));
        if numel(use) < 2
            problems{end+1} = sprintf('%s: fewer than two selected methods have results.', pairs{k, 2}); %#ok<AGROW>
            continue
        end
        try
            r = CompareResults(r, 'Methods', use, 'Reference', h.refDrop.Value, ...
                'Threshold', h.thrEdit.Value, 'PhaseThreshold', h.phaseThrEdit.Value, ...
                'Measure', h.measDrop.Value);
        catch err
            problems{end+1} = sprintf('%s: %s', pairs{k, 2}, err.message); %#ok<AGROW>
            continue
        end
        sets(end+1) = struct('label', pairs{k, 2}, 'style', pairs{k, 3}, 'res', r); %#ok<AGROW>
    end
    if isempty(sets)
        for a = {'Mag', 'Phase', 'Err', 'PhaseErr'}
            cla(h.axs.(a{1})); legend(h.axs.(a{1}), 'off');
        end
        h.exportBtn.Enable = 'off';
        h.sets = [];
        setSummary(h, [{sprintf('Simulation: %s', h.res.name)}; problems(:)], '');
        h.status.Text = 'Select at least two methods and one impedance to show.';
        store(app, h);
        return
    end
    h.sets = sets;
    drawBoth(h, sets);
    setSummary(h, {}, buildHtml(h, sets, problems));
    h.exportBtn.Enable = 'on';
    shown = strjoin({sets.label}, ' and ');
    h.status.Text = sprintf('%s shown, reference %s.', shown, sets(1).res.reference);
    store(app, h);
end
function col = methodColor(m)
    switch m
        case 'SPICE', col = [0.00 0.447 0.741];
        case 'FEM',   col = [0.85 0.325 0.098];
        case 'ANA',   col = [0.466 0.674 0.188];
        otherwise,    col = [0.3 0.3 0.3];
    end
end

function drawBoth(h, sets)
% Electrodes: solid lines. Probes: dash-dot lines. Reference: thicker line.
    ax = h.axs;
    for a = {'Mag', 'Phase', 'Err', 'PhaseErr'}
        cla(ax.(a{1})); legend(ax.(a{1}), 'off'); hold(ax.(a{1}), 'on');
    end
    thr = sets(1).res.threshold;
    phaseThr = sets(1).res.phaseThreshold;
    fAll = []; allErr = []; allPh = [];
    for s = 1:numel(sets)
        r = sets(s).res;
        fAll = [fAll; r.freq(:)]; %#ok<AGROW>
        for k = 1:numel(r.methods)
            m = r.methods{k};
            if strcmp(m, r.reference), continue, end
            c = r.cmp.(m);
            allErr = [allErr; c.errSelPct(:)]; %#ok<AGROW>
            allPh = [allPh; abs(c.errPhaseDeg(:))]; %#ok<AGROW>
        end
    end
    f1 = min(fAll); f2 = max(fAll);
    allErr = allErr(isfinite(allErr) & allErr > 0);
    lo = max(min([allErr; thr]) / 3, 1e-6);
    hi = max([allErr; thr]) * 8;
    allPh = allPh(isfinite(allPh));
    phHi = 1.2 * max([phaseThr; allPh]);
    bandOK = patch('Parent', ax.Err, 'XData', [f1 f2 f2 f1], 'YData', [lo lo thr thr], ...
        'FaceColor', [0.72 0.90 0.72], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    bandKO = patch('Parent', ax.Err, 'XData', [f1 f2 f2 f1], 'YData', [thr thr hi hi], ...
        'FaceColor', [0.96 0.74 0.74], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    patch('Parent', ax.PhaseErr, 'XData', [f1 f2 f2 f1], 'YData', [0 0 phaseThr phaseThr], ...
        'FaceColor', [0.72 0.90 0.72], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    patch('Parent', ax.PhaseErr, 'XData', [f1 f2 f2 f1], 'YData', [phaseThr phaseThr phHi phHi], ...
        'FaceColor', [0.96 0.74 0.74], 'FaceAlpha', 0.5, 'EdgeColor', 'none');

    magLines = gobjects(0); magLabels = {};
    errLines = gobjects(0); errLabels = {};
    phLines = gobjects(0);
    for s = 1:numel(sets)
        r = sets(s).res; f = r.freq; ls = sets(s).style;
        tag = lower(sets(s).label);
        for k = 1:numel(r.methods)
            m = r.methods{k}; d = r.data.(m);
            isRef = strcmp(m, r.reference);
            lw = 1.4 + 1.2 * isRef;
            magLines(end+1) = plot(ax.Mag, f, d.magOhm, ls, 'Color', methodColor(m), 'LineWidth', lw); %#ok<AGROW>
            plot(ax.Phase, f, d.phaseDeg, ls, 'Color', methodColor(m), 'LineWidth', lw);
            if isRef
                magLabels{end+1} = sprintf('%s (ref) - %s', m, tag); %#ok<AGROW>
                continue
            end
            magLabels{end+1} = sprintf('%s - %s', m, tag); %#ok<AGROW>
            c = r.cmp.(m);
            errLines(end+1) = plot(ax.Err, f, max(c.errSelPct, lo), ls, ...
                'Color', methodColor(m), 'LineWidth', 1.5); %#ok<AGROW>
            errLabels{end+1} = sprintf('%s - %s', m, tag); %#ok<AGROW>
            phLines(end+1) = plot(ax.PhaseErr, f, abs(c.errPhaseDeg), ls, ...
                'Color', methodColor(m), 'LineWidth', 1.5); %#ok<AGROW>
        end
    end
    thrLine = plot(ax.Err, [f1 f2], [thr thr], 'k--', 'LineWidth', 1);
    phThrLine = plot(ax.PhaseErr, [f1 f2], [phaseThr phaseThr], 'k--', 'LineWidth', 1);

    set(ax.Mag, 'XScale', 'log', 'YScale', 'log'); set(ax.Phase, 'XScale', 'log');
    set(ax.Err, 'XScale', 'log', 'YScale', 'log'); ylim(ax.Err, [lo hi]);
    set(ax.PhaseErr, 'XScale', 'log', 'YScale', 'linear'); ylim(ax.PhaseErr, [0 phHi]);
    for a = {'Mag', 'Phase', 'Err', 'PhaseErr'}
        xlim(ax.(a{1}), [f1 f2]); grid(ax.(a{1}), 'on'); hold(ax.(a{1}), 'off');
        title(ax.(a{1}), '');
    end
    ylabel(ax.Mag, '|Z| (\Omega)');
    ylabel(ax.Phase, 'Phase (deg)');
    ylabel(ax.Err, sprintf('Error vs %s (%%)', sets(1).res.reference), 'FontSize', 9);
    ylabel(ax.PhaseErr, 'Phase error (deg)', 'FontSize', 9);
    xlabel(ax.PhaseErr, 'Frequency (Hz)');
    ttl = sets(1).res.name;
    if ~isempty(h.measurement), ttl = [ttl '  -  ' h.measurement]; end
    title(ax.Mag, ttl, 'Interpreter', 'none');
    lg = legend(ax.Mag, magLines, magLabels, 'Location', 'southwest', 'FontSize', 8);
    try, lg.NumColumns = 2; catch, end
    if ~isempty(errLines)
        lg = legend(ax.Err, [errLines, thrLine, bandOK, bandKO], ...
            [errLabels, {sprintf('Threshold (%g %%)', thr), 'Within threshold', 'Outside threshold'}], ...
            'Location', 'northeast', 'FontSize', 8);
        try, lg.NumColumns = 2; catch, end
        lg = legend(ax.PhaseErr, [phLines, phThrLine], ...
            [errLabels, {sprintf('Threshold (%g deg)', phaseThr)}], 'Location', 'northeast', 'FontSize', 8);
        try, lg.NumColumns = 2; catch, end
    end
end
function out = buildHtml(h, sets, problems)
% One table for both impedances, same verdict rules as CompareResults.
    rows = '';
    verdicts = {};
    for s = 1:numel(sets)
        r = sets(s).res; thr = r.threshold;
        [~, i0] = min(r.freq);
        for k = 1:numel(r.methods)
            m = r.methods{k};
            z0 = r.data.(m).magOhm(i0);
            if strcmp(m, r.reference)
                rows = [rows sprintf(['<tr><td>%s</td><td><b>%s</b> (ref)</td><td>%s</td>' ...
                    '<td colspan="4" style="color:#777">reference</td></tr>'], ...
                    sets(s).label, m, fmtOhm(z0))]; %#ok<AGROW>
                continue
            end
            c = r.cmp.(m);
            if c.nValid == 0
                rows = [rows sprintf('<tr><td>%s</td><td><b>%s</b></td><td>%s</td><td colspan="4">no valid point</td></tr>', ...
                    sets(s).label, m, fmtOhm(z0))]; %#ok<AGROW>
                continue
            end
            if c.maxErrMag <= thr
                col = '#2e7d32'; word = 'OK'; v = 'good';
            elseif c.meanErrMag <= 4 * thr
                col = '#b26a00'; word = 'so-so'; v = 'fair';
            else
                col = '#c62828'; word = 'bad'; v = 'poor';
            end
            verdicts{end+1} = v; %#ok<AGROW>
            if c.maxErrPhase <= r.phaseThreshold
                phTxt = 'same';
            elseif c.maxErrPhase <= 15
                phTxt = 'close';
            else
                phTxt = 'different';
            end
            rows = [rows sprintf(['<tr><td>%s</td><td><b>%s</b></td><td>%s</td><td>%s</td>' ...
                '<td>%s</td><td>%d / %d</td><td>%s (%.2g&deg;)</td>' ...
                '<td style="color:%s"><b>%s</b></td></tr>'], ...
                sets(s).label, m, fmtOhm(z0), fmtGap(c.meanErrMag), fmtGap(c.maxErrMag), ...
                c.nValid - c.nOver, c.nValid, phTxt, c.maxErrPhase, col, word)]; %#ok<AGROW>
        end
    end
    r = sets(1).res;
    tip = '';
    if ~isempty(verdicts)
        if all(strcmp(verdicts, 'good'))
            tip = 'Everything is within the accepted gap.';
        else
            tip = 'Some curves leave the accepted gap: see the error plots.';
        end
    end
    for k = 1:numel(problems), tip = [tip '<br>' esc(problems{k})]; end %#ok<AGROW>
    css = ['body{margin:0;padding:6px 8px;font-family:Arial,sans-serif;font-size:12px;color:#222;background:#f0f0f0}' ...
           'table{border-collapse:collapse;width:100%;background:#fff}' ...
           'th,td{border:1px solid #aaa;padding:2px 5px;text-align:left}' ...
           'th{background:#e2e2e2;font-weight:bold}' ...
           '.small{font-size:11px;color:#555;margin:3px 0}'];
    measureTxt = 'complex error';
    if strcmp(r.measure, 'magnitude'), measureTxt = '|Z| error'; end
    head = '';
    for s = 1:numel(sets)
        rs = sets(s).res;
        [~, i0] = min(rs.freq);
        head = [head sprintf('%s<b>%s: |Z| = %s</b> (%s, %s)', repmat(' &nbsp;|&nbsp; ', 1, double(s > 1)), ...
            sets(s).label, fmtOhm(rs.data.(rs.reference).magOhm(i0)), rs.reference, fmtFreqTxt(rs.freq(i0)))]; %#ok<AGROW>
    end
    out = ['<!DOCTYPE html><html><head><meta charset="utf-8"><style>' css '</style></head><body>' ...
        '<div style="font-size:13px;margin:2px 0 4px 0">' head '</div>' ...
        sprintf('<div class="small">Reference: <b>%s</b> | accepted gap: %g %% | %s</div>', ...
            esc(r.reference), r.threshold, esc(h.measurement)) ...
        '<table><tr><th>Impedance</th><th>Method</th><th>|Z| at f min</th>' ...
        sprintf('<th>Mean %s</th>', measureTxt) ...
        '<th>Worst gap</th><th>Points in gap</th><th>Phase</th><th>Result</th></tr>' rows '</table>' ...
        '<div class="small">' tip '</div></body></html>'];
end

function s = fmtOhm(z)
    if z >= 1e6
        s = sprintf('%.4g M&Omega;', z / 1e6);
    elseif z >= 1e3
        s = sprintf('%.4g k&Omega;', z / 1e3);
    else
        s = sprintf('%.5g &Omega;', z);
    end
end

function s = fmtFreqTxt(f)
    if f >= 1e9,     s = sprintf('%.3g GHz', f / 1e9);
    elseif f >= 1e6, s = sprintf('%.3g MHz', f / 1e6);
    elseif f >= 1e3, s = sprintf('%.3g kHz', f / 1e3);
    else,            s = sprintf('%.3g Hz', f);
    end
end

function s = fmtGap(x)
    if x >= 10
        s = sprintf('%.0f %%', x);
    else
        s = sprintf('%.2g %%', x);
    end
end
function onExport(app)
    h = handles(app);
    if ~isfield(h, 'sets') || isempty(h.sets), return, end
    fmts = cellstr(h.fmtList.Value);
    if isempty(fmts)
        uialert(app.UIFigure, 'Select at least one export format.', 'Probe impedance', 'Icon', 'info');
        return
    end
    outRoot = fullfile(h.folder, 'probe_comparison');
    written = 0;
    try
        for s = 1:numel(h.sets)
            r = CompareResults(h.sets(s).res, 'Export', fmts, ...
                'ExportDir', fullfile(outRoot, lower(h.sets(s).label)));
            written = written + numel(r.exported);
        end
    catch err
        uialert(app.UIFigure, err.message, 'Probe impedance');
        return
    end
    if any(ismember(fmts, {'png', 'pdf'}))
        try
            if ~isfolder(outRoot), mkdir(outRoot); end
            exportapp(app.UIFigure, fullfile(outRoot, 'probe_impedance_tab.png'));
            written = written + 1;
        catch
        end
    end
    uialert(app.UIFigure, sprintf('%d file(s) written in:\n%s', written, outRoot), ...
        'Export', 'Icon', 'success');
end

function setSummary(h, lines, html)
    if isa(h.summaryArea, 'matlab.ui.control.HTML')
        if isempty(html)
            html = messageHtml(lines);
        end
        h.summaryArea.HTMLSource = html;
    else
        h.summaryArea.Value = lines;
    end
end

function out = messageHtml(lines)
    parts = cell(1, numel(lines));
    for k = 1:numel(lines)
        t = lines{k};
        t = strrep(t, '&', '&amp;'); t = strrep(t, '<', '&lt;'); t = strrep(t, '>', '&gt;');
        if isempty(t), t = '&nbsp;'; end
        parts{k} = ['<div>' t '</div>'];
    end
    out = ['<!DOCTYPE html><html><head><meta charset="utf-8"><style>' ...
        'body{margin:0;padding:8px 10px;font-family:"Segoe UI",Arial,sans-serif;font-size:12px;color:#555}' ...
        '</style></head><body>' [parts{:}] '</body></html>'];
end

function s = onoff(tf)
    if tf, s = 'on'; else, s = 'off'; end
end

function s = esc(s)
    s = strrep(s, '&', '&amp;'); s = strrep(s, '<', '&lt;'); s = strrep(s, '>', '&gt;');
end
function browse(app)
    start = char(app.settings.workingDir);
    if ~isfolder(start), start = pwd; end
    folder = uigetdir(start, 'Select a simulation result folder');
    figure(app.UIFigure);
    if isequal(folder, 0), return; end
    loadFolder(app, folder, true);
end

function updateInfo(app)
    h = handles(app);
    mode = h.mode.Value;
    fourPoint = strcmp(mode, '4');
    h.probeA.Enable = onoff(fourPoint);
    h.probeB.Enable = onoff(fourPoint);
    tags = {h.points.tag};
    switch mode
        case '2'
            h.info.Text = 'Electrodes only. To select two probes, choose 4-point above or click Read points from COMSOL model.';
        case 'auto'
            if all(ismember({'pt3', 'pt4'}, tags))
                h.info.Text = 'pt3 and pt4 found: Z between pt3 and pt4 (4-point).';
            else
                h.info.Text = 'No pt3/pt4 read: Z between the electrodes (2-point).';
            end
        case '4'
            a = h.probeA.Value; b = h.probeB.Value;
            if isempty(a) || isempty(b)
                h.info.Text = 'Read the points from the COMSOL model first.';
            elseif strcmp(a, b)
                h.info.Text = 'Probe A and probe B must be different points.';
            else
                ca = h.points(strcmp(tags, a)).coord;
                cb = h.points(strcmp(tags, b)).coord;
                if numel(ca) == 3 && numel(cb) == 3
                    h.info.Text = sprintf('Z between %s and %s, spacing along x = %.4g %s (used by ANA).', ...
                        a, b, abs(ca(1) - cb(1)), h.unit);
                else
                    h.info.Text = sprintf('Z between %s and %s.', a, b);
                end
            end
    end
end

function applySelection(app)
% Called just before the study runs: pass the choice to the solvers.
    global tlm %#ok<GVMIS>
    refreshPoints(app);
    h = handles(app);
    if isempty(h)
        return
    end
    switch h.mode.Value
        case 'auto'
            if isstruct(tlm) && isfield(tlm, 'conf') && isfield(tlm.conf, 'probeTags')
                tlm.conf = rmfield(tlm.conf, 'probeTags');
            end
        case '2'
            tlm.conf.probeTags = {};
        case '4'
            a = h.probeA.Value; b = h.probeB.Value;
            if isempty(a) || isempty(b)
                error('BIOCAD:Probes', ['4-point mode: read the points from the COMSOL ' ...
                    'model and choose probe A and probe B (Probe impedance tab).']);
            end
            if strcmp(a, b)
                error('BIOCAD:Probes', 'Probe A and probe B must be two different points.');
            end
            tlm.conf.probeTags = {a, b};
    end
end
function h = handles(app)
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadProbeTab');
    if isempty(tab)
        h = [];
    else
        h = getappdata(tab(1), 'BiocadProbe');
    end
end

function store(app, h)
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadProbeTab');
    setappdata(tab(1), 'BiocadProbe', h);
end
