function varargout = biocadSimulationUI(action, app, varargin)
% Group the result views under one Simulation tab:
%   SPICE | FEM | ANA | Comparison      read the folder chosen in the header;
%   Compare simulations | Probe impedance   have their own folder controls,
%                                           so the header is hidden for them.
% Actions: 'init', 'load', 'studyComplete', plus
%   'group'  : tab group that holds the Simulation views (parent for new views)
%   'show'   : select a view (or, with no view, a result view) and the
%              Simulation tab in the main tab group
%   'layout' : show or hide the header for the selected view
    switch action
        case 'init'
            buildSimulationTab(app);
        case 'load'
            varargout{1} = loadSimulation(app, varargin{1});
        case 'studyComplete'
            syncStudyResult(app, varargin{1});
        case 'group'
            varargout{1} = simulationGroup(app);
        case 'show'
            showView(app, varargin{:});
        case 'layout'
            layoutSimulation(app);
        otherwise
            error('BIOCAD:UnknownSimulationAction', 'Unknown Simulation UI action: %s', action);
    end
end

function buildSimulationTab(app)
    if ~isempty(findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadSimulationTab'))
        return
    end

    comparisonTab = findall(app.MainTabGroup, 'Type', 'uitab', ...
        'Tag', 'BiocadComparisonTab');
    if isempty(comparisonTab)
        error('BIOCAD:SimulationUI', 'Comparison tab must be created before Simulation.');
    end

    simulationTab = uitab(app.MainTabGroup, 'Tag', 'BiocadSimulationTab', ...
        'Title', 'Simulation', 'BackgroundColor', [0.9412 0.9412 0.9412]);
    header = uipanel(simulationTab, 'BorderType', 'none', ...
        'Position', [2 610 926 60], 'BackgroundColor', [0.902 0.902 0.902]);
    uilabel(header, 'Text', 'Simulation folder', 'FontWeight', 'bold', ...
        'Position', [12 31 130 22]);
    pathLabel = uilabel(header, 'Tag', 'BiocadSimulationPathLabel', ...
        'Text', 'No simulation loaded', 'FontColor', [0.35 0.35 0.35], ...
        'Position', [145 31 520 22]);
    lastButton = uibutton(header, 'push', 'Text', 'Last simulation', ...
        'Position', [675 31 112 22]);
    browseButton = uibutton(header, 'push', 'Text', 'Browse...', ...
        'Position', [800 31 112 22]);
    statusLabel = uilabel(header, 'Text', 'Choose a result folder to load its SPICE, FEM, ANA and comparison views.', ...
        'FontSize', 10, 'FontColor', [0.35 0.35 0.35], ...
        'Position', [12 6 900 20]);

    group = uitabgroup(simulationTab, 'Tag', 'BiocadSimulationTabGroup', ...
        'Position', [1 1 930 600]);

    resultTabs = {app.SPICETab, app.FEMTab, app.ANATab, comparisonTab(1)};
    names = {'SPICE', 'FEM', 'ANA', 'Comparison'};
    for k = 1:numel(resultTabs)
        resultTabs{k}.Parent = group;
        resultTabs{k}.Title = names{k};
    end

    % The folder is now owned by Simulation; keep comparison controls for
    % thresholds and methods, but hide its duplicate folder selectors.
    duplicateTags = {'BiocadComparisonPathLabel', 'BiocadComparisonLastButton', ...
        'BiocadComparisonBrowseButton'};
    for k = 1:numel(duplicateTags)
        duplicateControls = findall(resultTabs{4}, 'Tag', duplicateTags{k});
        for j = 1:numel(duplicateControls)
            duplicateControls(j).Visible = 'off';
        end
    end

    for k = 1:3
        groupName = ['TabGroup_' names{k}];
        if isprop(app, groupName)
            methodGroup = app.(groupName);
            methodGroup.Visible = 'on';
            methodGroup.TabLocation = 'top';
            methodGroup.Position = [1 1 930 575];
            exposeMethodSubtabs(methodGroup);
            fitMethodContent(methodGroup);
        end
    end

    ctx = struct('tab', simulationTab, 'group', group, 'pathLabel', pathLabel, ...
        'statusLabel', statusLabel, 'loadedFolder', '', 'header', header, ...
        'headerGap', header.Position(2) - sum(group.Position([2 4])));
    setappdata(simulationTab, 'BiocadSimulationContext', ctx);
    setappdata(app.UIFigure, 'BiocadSimulationContext', ctx);

    lastButton.ButtonPushedFcn = @(~, ~) loadLastSimulation(app);
    browseButton.ButtonPushedFcn = @(~, ~) browseSimulation(app);
    % Compare simulations and Probe impedance join this group later
    % (biocadStudyUI). They choose their own folders: hide the header there.
    group.SelectionChangedFcn = @(~, ~) layoutSimulation(app);

    % Make the new parent the default result view.
    app.MainTabGroup.SelectedTab = simulationTab;
end

function group = simulationGroup(app)
% Parent of the Simulation views; the main tab group if Simulation is absent.
    group = app.MainTabGroup;
    found = findall(app.MainTabGroup, 'Type', 'uitabgroup', ...
        'Tag', 'BiocadSimulationTabGroup');
    if ~isempty(found)
        group = found(1);
    end
end

function tf = ownsFolder(tab)
% Views with their own folder controls (the header does not apply to them).
    tf = any(strcmp(get(tab, 'Tag'), {'BiocadTwoSimulations', 'BiocadProbeTab'}));
end

function showView(app, view)
% Select a view and every tab above it, up to the main tab group.
% Without a view: open Simulation on a result view (SPICE, FEM, ANA, ...).
    if nargin < 2 || isempty(view)
        if isempty(findall(app.MainTabGroup, 'Type', 'uitab', ...
                'Tag', 'BiocadSimulationTab'))
            return
        end
        group = simulationGroup(app);
        view = group.SelectedTab;
        if isempty(view) || ownsFolder(view)
            tabs = group.Children;
            for k = 1:numel(tabs)
                if ~ownsFolder(tabs(k))
                    view = tabs(k);
                    break
                end
            end
        end
    end
    node = view(1);
    while isgraphics(node) && ~isa(node, 'matlab.ui.Figure')
        parent = node.Parent;
        if isa(node, 'matlab.ui.container.Tab') && ...
                isa(parent, 'matlab.ui.container.TabGroup')
            parent.SelectedTab = node;
        end
        if isequal(parent, app.MainTabGroup), break, end
        node = parent;
    end
    layoutSimulation(app);
end

function layoutSimulation(app)
% Folder header above the result views. Views with their own folder
% controls hide it and use the full height of the Simulation tab.
    ctx = getappdata(app.UIFigure, 'BiocadSimulationContext');
    if isempty(ctx) || ~isfield(ctx, 'header') || ...
            ~isvalid(ctx.group) || ~isvalid(ctx.header)
        return
    end
    group = ctx.group;
    header = ctx.header;
    own = ~isempty(group.SelectedTab) && ownsFolder(group.SelectedTab);
    if own
        top = header.Position(2) + header.Position(4);
        header.Visible = 'off';
    else
        top = header.Position(2) - ctx.headerGap;
    end
    for tab = reshape(group.Children, 1, [])
        try
            tab.AutoResizeChildren = 'off';   % fixed layouts stay as drawn
        catch
        end
    end
    position = group.Position;
    position(4) = max(1, top - position(2));
    if ~isequal(group.Position, position)
        group.Position = position;
    end
    if ~own
        header.Visible = 'on';
    end
end

function browseSimulation(app)
    start = pwd;
    if isprop(app, 'settings') && isfield(app.settings, 'workingDir') && isfolder(app.settings.workingDir)
        start = app.settings.workingDir;
    end
    folder = uigetdir(start, 'Select a simulation result folder');
    if isequal(folder, 0), return; end
    loadSimulation(app, folder);
end

function fitMethodContent(methodGroup)
% Reserve the space occupied by the visible method selector bar.
    tabs = methodGroup.Children;
    for k = 1:numel(tabs)
        axesList = findall(tabs(k), 'Type', 'axes');
        tabTitle = lower(char(tabs(k).Title));
        for j = 1:numel(axesList)
            ax = axesList(j);
            tag = lower(char(ax.Tag));
            axisTitle = '';
            if isprop(ax, 'Title') && ~isempty(ax.Title.String)
                axisTitle = lower(char(ax.Title.String));
            end
            if contains(tabTitle, 'bode') && (contains(tag, 'magnitude') || contains(axisTitle, 'magnitude'))
                ax.Position = [15 265 900 220];
            elseif contains(tabTitle, 'bode') && (contains(tag, 'phase') || contains(axisTitle, 'phase'))
                ax.Position = [15 20 900 220];
            elseif contains(tabTitle, 'nyquist')
                ax.Position = [160 15 650 465];
            else
                ax.Position = [96 30 738 450];
            end
        end
    end
end

function loadLastSimulation(app)
    folder = '';
    if isprop(app, 'lastResultFolderName') && isprop(app, 'settings') && ...
            isfield(app.settings, 'workingDir')
        folder = fullfile(app.settings.workingDir, app.lastResultFolderName);
    end
    if isempty(folder) || ~isfolder(folder)
        uialert(app.UIFigure, 'No valid simulation result folder is available.', ...
            'Simulation', 'Icon', 'info');
        return
    end
    loadSimulation(app, folder);
end

function success = loadSimulation(app, folder)
    success = false;
    ctx = getappdata(app.UIFigure, 'BiocadSimulationContext');
    if isempty(ctx), return; end
    folder = char(folder);
    if ~isfolder(folder)
        uialert(app.UIFigure, sprintf('Folder not found:\n%s', folder), 'Simulation');
        return
    end

    % Clear every result pane before reading the new simulation.
    biocadClearStudyResults(app);
    dlg = [];
    if strcmp(app.UIFigure.Visible, 'on')
        dlg = uiprogressdlg(app.UIFigure, 'Title', 'Loading simulation', ...
            'Message', 'Reading SPICE, FEM and ANA results...', 'Indeterminate', 'on');
    end
    guard = onCleanup(@() closeDialog(dlg));
    drawnow;
    try
        res = CompareResults(folder, 'LoadOnly', true);
        markers = markerFrequencies(res,folder);
        methods = fieldnames(res.raw)';
        for k = 1:numel(methods)
            m = methods{k};
            r = res.raw.(m);
            biocadPlotImpedance(app, m, r.f, r.Z, markers);
        end
        loadPotentialMaps(app, folder, res.name, markers);
        buildComparisonTab(app, 'load', folder);
        ctx.loadedFolder = folder;
        ctx.pathLabel.Text = folder;
        ctx.statusLabel.Text = sprintf('Loaded %s (%s).', res.name, strjoin(methods, ', '));
        setappdata(app.UIFigure, 'BiocadSimulationContext', ctx);
        success = true;
    catch ME
        ctx.statusLabel.Text = 'Simulation load failed.';
        setappdata(app.UIFigure, 'BiocadSimulationContext', ctx);
        if strcmp(app.UIFigure.Visible,'on')
            uialert(app.UIFigure, ME.message, 'Simulation');
        else
            rethrow(ME);
        end
    end
end

function syncStudyResult(app, folder)
    ctx = getappdata(app.UIFigure, 'BiocadSimulationContext');
    if isempty(ctx), return; end
    ctx.loadedFolder = char(folder);
    ctx.pathLabel.Text = char(folder);
    ctx.statusLabel.Text = 'Study completed and loaded in the current Simulation view.';
    setappdata(app.UIFigure, 'BiocadSimulationContext', ctx);
    % Use the same map provenance and rendering after Run and after Browse.
    res = CompareResults(folder, 'LoadOnly', true);
    loadPotentialMaps(app, folder, res.name, markerFrequencies(res,folder));
    buildComparisonTab(app, 'load', folder);
end

function markers = markerFrequencies(res,folder)
    allF = [];
    methods = fieldnames(res.raw)';
    for k = 1:numel(methods)
        allF = [allF; res.raw.(methods{k}).f(:)]; %#ok<AGROW>
    end
    allF = sort(unique(allF));
    markers = struct('min', allF(1), 'int', allF(ceil(numel(allF)/2)), 'max', allF(end));
    fieldFile=fullfile(folder,[res.name '.fields.mat']);
    if isfile(fieldFile)
        metadata=whos('-file',fieldFile);
        if any(strcmp({metadata.name},'studyFrequency'))
            saved=load(fieldFile,'studyFrequency');
            markers=saved.studyFrequency;
        end
    end
end

function loadPotentialMaps(app, folder, name, markers)
% Load the saved potential maps when a result folder is imported directly.
% Postprocess already creates these maps after Run; this covers the folder
% import path reads reconstructed RC fields as well as legacy exports.
    roles = {'min', 'int', 'max'};
    requested = [markers.min, markers.int, markers.max];
    methods = {'SPICE', 'FEM', 'ANA'};
    extensions = {'.spi_cou', '.fem_cou', '.ana_cou'};
    statusFile = fullfile(folder, [name '.ana_status.json']);
    anaStatus = [];
    if isfile(statusFile), anaStatus = jsondecode(fileread(statusFile)); end
    for m = 1:numel(methods)
        method = methods{m};
        isModalANA = strcmp(method,'ANA') && ~isempty(anaStatus) && ...
            anaStatus.available && strcmp(anaStatus.method,'semi-analytical modal RC');
        fieldFile = fullfile(folder, [name '.fields.mat']);
        if (strcmp(method, 'SPICE') || isModalANA) && isfile(fieldFile)
            try
                fields = load(fieldFile, 'frequency', 'potentialMagnitude');
                [x, y, z] = readCoordinates(fullfile(folder, [name '.cor']));
                f = fields.frequency(:);
                assert(~isempty(x) && ~isempty(f) && all(isfinite(f) & f>0) && ...
                    isequal(size(fields.potentialMagnitude), [numel(x),numel(f)]), ...
                    'BIOCAD:SimulationMapImport', 'Saved RC fields do not match coordinates/frequencies.');
                for k = 1:numel(roles)
                    [~, index] = min(abs(log(f/requested(k))));
                    ax = potentialMapAxes(app, method, roles{k});
                    drawPotentialMap(ax, x, y, z, fields.potentialMagnitude(:,index), ...
                        method, f(index));
                    if isModalANA
                        title(ax, {sprintf('ANA: RC spatial reconstruction at %.4g Hz',f(index)), ...
                            'Shared with SPICE; not an independent analytical field'}, 'Interpreter','none');
                    end
                end
                continue
            catch ME
                warning('BIOCAD:SimulationMapImport', 'Could not load saved RC fields: %s', ME.message);
            end
        end
        if strcmp(method,'ANA') && ~isempty(anaStatus)
            % The current ANA solver exports impedance, not *_cou maps.
            % Such files belong to an older calculation and must not be used.
            for k=1:numel(roles)
                ax=potentialMapAxes(app,method,roles{k});
                cla(ax); colorbar(ax,'off');
                title(ax,'Analytical potential map unavailable');
                text(ax,0.5,0.5,{'No validated spatial ANA field saved for this study.', ...
                    'Legacy ANA maps were excluded.'},'Units','normalized', ...
                    'HorizontalAlignment','center');
            end
            continue
        end
        files = dir(fullfile(folder, [name '_*Hz' extensions{m}]));
        if isempty(files) && strcmp(method, 'ANA')
            base = dir(fullfile(folder, [name extensions{m}]));
            files = base;
        end
        if isempty(files) && strcmp(method, 'SPICE') && ...
                isfile(fullfile(folder, [name '.cir.FD.csv']))
            [x, y, z] = readCoordinates(fullfile(folder, [name '.cor']));
            for k = 1:numel(roles)
                values = readCsvPotential(fullfile(folder, [name '.cir.FD.csv']), ...
                    numel(x), requested(k));
                if ~isempty(values)
                    ax = potentialMapAxes(app, method, roles{k});
                    try
                        drawPotentialMap(ax, x, y, z, values, method, requested(k));
                    catch ME
                        warning('BIOCAD:SimulationMapImport', ...
                            'Could not load SPICE map at %.4g Hz: %s', requested(k), ME.message);
                    end
                end
            end
            continue
        end
        if isempty(files), continue; end

        [fileFrequencies, headerFrequencies] = mapFileFrequencies(files, folder);
        for k = 1:numel(roles)
            fileIndex = chooseMapFile(fileFrequencies, headerFrequencies, requested(k));
            if isempty(fileIndex), continue; end
            filePath = fullfile(folder, files(fileIndex).name);
            try
                [x, y, z, values] = readPotentialMap(method, filePath, folder, name, requested(k));
                if isempty(values), continue; end
                ax = potentialMapAxes(app, method, roles{k});
                actualFrequency=fileFrequencies(fileIndex);
                if ~isfinite(actualFrequency), actualFrequency=headerFrequencies(fileIndex); end
                drawPotentialMap(ax, x, y, z, values, method, actualFrequency);
            catch ME
                warning('BIOCAD:SimulationMapImport', ...
                    'Could not load %s map %s: %s', method, files(fileIndex).name, ME.message);
            end
        end
    end
end

function ax = potentialMapAxes(app, method, role)
    switch [method '_' role]
        case 'SPICE_min', ax = app.UIAxes_PotentialMapfmin_SPICE;
        case 'SPICE_int', ax = app.UIAxes_PotentialMapfint_SPICE;
        case 'SPICE_max', ax = app.UIAxes_PotentialMapfmax_SPICE;
        case 'FEM_min',   ax = app.UIAxes_PotentialMapfmin_FEM;
        case 'FEM_int',   ax = app.UIAxes_PotentialMapfint_FEM;
        case 'FEM_max',   ax = app.UIAxes_PotentialMapfmax_FEM;
        case 'ANA_min',   ax = app.UIAxes_PotentialMapfmin_ANA;
        case 'ANA_int',   ax = app.UIAxes_PotentialMapfint_ANA;
        case 'ANA_max',   ax = app.UIAxes_PotentialMapfmax_ANA;
        otherwise
            error('BIOCAD:SimulationMapImport', 'Unknown map selector: %s/%s', method, role);
    end
end

function [frequencies, headerFrequencies] = mapFileFrequencies(files, folder)
    frequencies = nan(1, numel(files));
    headerFrequencies = nan(1, numel(files));
    for k = 1:numel(files)
        token = regexp(files(k).name, '_(?<f>[0-9.eE+\-]+)Hz\.', 'names', 'once');
        if ~isempty(token), frequencies(k) = str2double(token.f); end
        if isnan(frequencies(k))
            headerFrequencies(k) = readHeaderFrequency(fullfile(folder, files(k).name));
        end
    end
end

function index = chooseMapFile(frequencies, headerFrequencies, requested)
    available = frequencies;
    available(isnan(available)) = headerFrequencies(isnan(available));
    valid = isfinite(available) & available > 0;
    if ~any(valid)
        index = [];
        return
    end
    candidates = find(valid);
    [~, local] = min(abs(log(available(candidates) ./ requested)));
    index = candidates(local);
end

function frequency = readHeaderFrequency(filePath)
    frequency = NaN;
    fid = fopen(filePath, 'r');
    if fid < 0, return; end
    cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
    while true
        line = fgetl(fid);
        if ~ischar(line), break; end
        token = regexp(line, 'FREQUENCY FOR THIS RESULT IS\s+([0-9.+-eE]+)', 'tokens', 'once');
        if ~isempty(token)
            frequency = str2double(token{1});
            return
        end
    end
end

function [x, y, z, values] = readPotentialMap(method, filePath, folder, name, requested)
    if strcmp(method, 'SPICE')
        [x, y, z] = readCoordinates(fullfile(folder, [name '.cor']));
        values = readSpicePotential(filePath, numel(x), requested);
        if isempty(values)
            values = readCsvPotential(fullfile(folder, [name '.cir.FD.csv']), ...
                numel(x), requested);
        end
    else
        rows = readNumericRows(filePath, 4);
        if isempty(rows)
            x = []; y = []; z = []; values = [];
        else
            x = rows(:,1); y = rows(:,2); z = rows(:,3); values = rows(:,4);
        end
    end
    n = min([numel(x), numel(y), numel(z), numel(values)]);
    x = x(1:n); y = y(1:n); z = z(1:n); values = values(1:n);
end

function [x, y, z] = readCoordinates(filePath)
    rows = readNumericRows(filePath, 4);
    if isempty(rows), x=[]; y=[]; z=[]; return; end
    x = rows(:,2); y = rows(:,3); z = rows(:,4);
end

function values = readSpicePotential(filePath, nNodes, requested)
    values = [];
    rows = readNumericRows(filePath, 1);
    if ~isempty(rows)
        values = rows(:,1);
    end
    if numel(values) > nNodes
        values = values(end-nNodes+1:end);
    end
    if numel(values) ~= nNodes
        values = [];
    end
end

function values = readCsvPotential(filePath, nNodes, requested)
    values = [];
    if ~isfile(filePath), return; end
    fid = fopen(filePath, 'r');
    if fid < 0, return; end
    cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fgetl(fid); % Skip the long Xyce header without using readmatrix.
    bestDistance = Inf;
    bestValues = [];
    while true
        line = fgetl(fid);
        if ~ischar(line), break; end
        row = sscanf(strrep(line, ',', ' '), '%f').';
        if numel(row) < 4 + nNodes || ~isfinite(row(2)) || row(2) <= 0
            continue
        end
        distance = abs(log(row(2) / requested));
        if distance < bestDistance
            bestDistance = distance;
            bestValues = row(5:4+nNodes).';
        end
    end
    values = bestValues;
end

function rows = readNumericRows(filePath, minimumColumns)
    rows = zeros(0, minimumColumns);
    fid = fopen(filePath, 'r');
    if fid < 0, return; end
    cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
    while true
        line = fgetl(fid);
        if ~ischar(line), break; end
        values = sscanf(strrep(strtrim(line), ',', ' '), '%f').';
        if numel(values) >= minimumColumns
            rows(end+1, 1:minimumColumns) = values(1:minimumColumns); %#ok<AGROW>
        end
    end
end

function drawPotentialMap(ax, x, y, z, values, method, frequency)
    if numel(x) < 4, return; end
    x=x(:); y=y(:); z=z(:); values=values(:);
    good = isfinite(x) & isfinite(y) & isfinite(z) & isfinite(values);
    x=x(good); y=y(good); z=z(good); values=real(values(good));
    if numel(x) < 4, return; end
    % COMSOL/Xyce exports can contain several rows for the same spatial
    % point (for example one row per element or per terminal result). Passing
    % these duplicates directly to griddata produces one warning per map and
    % can make the interpolation unstable. Average them explicitly first.
    [points, ~, pointIndex] = unique([x y z], 'rows');
    if size(points, 1) < 4, return; end
    values = accumarray(pointIndex, values, [], @mean);
    x = points(:, 1); y = points(:, 2); z = points(:, 3);
    xGrid = linspace(min(x), max(x), 100);
    yGrid = linspace(min(y), max(y), 100);
    zSlice = min(z) + 0.25 * (max(z) - min(z));
    [X, Y] = meshgrid(xGrid, yGrid);
    Z = repmat(zSlice, size(X));
    V = griddata(x, y, z, values, X, Y, Z, 'linear');
    if all(isnan(V), 'all')
        [xy, ~, xyIndex] = unique([x y], 'rows');
        if size(xy, 1) >= 3
            xyValues = accumarray(xyIndex, values, [], @mean);
            V = griddata(xy(:, 1), xy(:, 2), xyValues, X, Y, 'natural');
        end
    end
    cla(ax); colormap(ax, parula(256));
    ax.XDir='normal'; ax.YDir='normal'; ax.ZDir='normal';
    ax.XScale='linear'; ax.YScale='linear'; ax.ZScale='linear';
    ax.CLimMode='auto';
    ax.DataAspectRatioMode='auto'; ax.PlotBoxAspectRatioMode='auto';
    surf('Parent', ax, 'XData', X, 'YData', Y, 'ZData', V, 'EdgeColor', 'none');
    shading(ax, 'interp'); view(ax, [40 50]); axis(ax, 'tight');
    cb = colorbar(ax); cb.Label.String = 'Potential (V)';
    title(ax, sprintf('%s potential map at %.4g Hz', method, frequency), 'Interpreter', 'none');
    xlabel(ax, 'X coordinate (m)'); ylabel(ax, 'Y coordinate (m)'); zlabel(ax, '|V| (V)');
end

function closeDialog(dialog)
    if ~isempty(dialog) && isvalid(dialog), close(dialog); end
end

function exposeMethodSubtabs(group)
% Give the existing method-specific views compact, consistent tab labels.
    tabs = group.Children;
    for k = 1:numel(tabs)
        label = lower(char(tabs(k).Title));
        if contains(label, 'bode')
            tabs(k).Title = 'Bode';
        elseif contains(label, 'nyquist')
            tabs(k).Title = 'Nyquist';
        elseif contains(label, 'fmin')
            tabs(k).Title = 'V(fmin)';
        elseif contains(label, 'fint')
            tabs(k).Title = 'V(fint)';
        elseif contains(label, 'fmax')
            tabs(k).Title = 'V(fmax)';
        end
    end
end
