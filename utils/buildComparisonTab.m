function buildComparisonTab(app, action, varargin)

    if nargin >= 2 && strcmp(action, 'load')
        comparisonTab = findall(app.MainTabGroup, 'Type', 'uitab', ...
            'Tag', 'BiocadComparisonTab');
        if isempty(comparisonTab)
            return
        end
        ctx = getappdata(comparisonTab(1), 'BiocadComparisonContext');
        if ~isempty(ctx) && ~isempty(varargin)
            loadFolder(ctx, varargin{1});
        end
        return
    end

    TAB_TITLE = 'Comparison';
    METHODS   = {'SPICE', 'FEM', 'ANA'};
    FORMATS   = {'csv', 'xlsx', 'mat', 'txt', 'png', 'pdf'};

    kids = app.MainTabGroup.Children;
    for i = 1:numel(kids)
        if strcmp(kids(i).Title, TAB_TITLE)
            return
        end
    end

    tab = uitab(app.MainTabGroup, 'Tag', 'BiocadComparisonTab');
    tab.Title = TAB_TITLE;
    tab.BackgroundColor = [0.9412 0.9412 0.9412];
    tab.UserData = struct('res', [], 'loadedFolder', '', 'lastAutoLoaded', '');

    pnl = uipanel(tab);
    pnl.Title = 'Comparison settings';
    pnl.Position = [8 8 255 590];

    uilabel(pnl, 'Tag', 'BiocadComparisonFolderTitle', ...
            'Text', 'Simulation folder', 'FontWeight', 'bold', ...
            'Position', [10 600 235 22], 'Visible', 'off');
    pathLabel = uilabel(pnl, 'Tag', 'BiocadComparisonPathLabel', ...
            'Text', 'No folder loaded', 'WordWrap', 'on', ...
            'FontColor', [0.4 0.4 0.4], 'VerticalAlignment', 'top', ...
            'Position', [10 470 235 55], 'Visible', 'off');
    lastBtn   = uibutton(pnl, 'push', 'Tag', 'BiocadComparisonLastButton', 'Text', 'Last simulation', ...
            'Position', [10 440 112 24], 'Visible', 'off');
    browseBtn = uibutton(pnl, 'push', 'Tag', 'BiocadComparisonBrowseButton', 'Text', 'Browse...', ...
            'Position', [133 440 112 24], 'Visible', 'off');

    uilabel(pnl, 'Text', 'Methods to compare', 'FontWeight', 'bold', ...
            'Position', [10 535 235 22]);
    chk = struct();
    for k = 1:numel(METHODS)
        chk.(METHODS{k}) = uicheckbox(pnl, 'Text', METHODS{k}, 'Value', false, ...
            'Enable', 'off', 'Position', [15 535 - 25 * k 220 22]);
    end

    uilabel(pnl, 'Text', 'Reference method (ANA = analytical)', 'FontWeight', 'bold', ...
            'Position', [10 420 235 22]);
    refDrop = uidropdown(pnl, 'Items', {'ANA'}, 'Value', 'ANA', ...
            'Position', [10 395 235 22]);

    uilabel(pnl, 'Text', 'Error measure', 'FontWeight', 'bold', ...
            'Position', [10 365 235 22]);
    measDrop = uidropdown(pnl, ...
            'Items', {'Complex: 100|Z-Zref|/|Zref|', 'Magnitude only: |Z|'}, ...
            'ItemsData', {'complex', 'magnitude'}, 'Value', 'complex', ...
            'Tooltip', 'Complex error = validation document definition (modulus and phase together)', ...
            'Position', [10 342 235 22]);

    uilabel(pnl, 'Text', 'Divergence threshold (%)', 'FontWeight', 'bold', ...
            'Position', [10 312 235 22]);
    thrEdit = uieditfield(pnl, 'numeric', 'Value', 1, ...
            'Limits', [0 Inf], 'LowerLimitInclusive', 'off', ...
            'Position', [10 289 235 22]);

    uilabel(pnl, 'Text', 'Phase error threshold (deg)', 'FontWeight', 'bold', ...
            'Position', [10 260 235 22]);
    phaseThrEdit = uieditfield(pnl, 'numeric', 'Value', 5, ...
            'Limits', [0 180], 'LowerLimitInclusive', 'off', ...
            'Position', [10 237 235 22]);

    uilabel(pnl, 'Text', 'Export formats', 'FontWeight', 'bold', ...
            'Position', [10 210 235 22]);
    fmtList = uilistbox(pnl, 'Items', FORMATS, 'Multiselect', 'on', ...
<<<<<<< HEAD
            'Value', {'csv', 'png'}, 'Position', [10 95 235 95]);
    exportBtn = uibutton(pnl, 'push', 'Text', 'Export', 'Enable', 'off', ...
            'Position', [10 62 235 28]);

    statusLabel = uilabel(pnl, 'Text', 'Run a simulation, then open this tab, or use "Browse...".', ...
            'WordWrap', 'on', 'VerticalAlignment', 'top', ...
            'FontColor', [0.4 0.4 0.4], 'Position', [10 10 235 39]);
=======
            'Value', {'csv', 'png'}, 'Position', [10 150 235 58]);
    exportBtn = uibutton(pnl, 'push', 'Text', 'Export', 'Enable', 'off', ...
            'Position', [10 118 235 26]);

    uilabel(pnl, 'Text', 'Top plot', 'FontWeight', 'bold', ...
            'Position', [10 88 235 22]);
    viewDrop = uidropdown(pnl, ...
            'Items', {'Bode: |Z| (dB re 1 ohm)', 'Nyquist: -Im(Z) vs Re(Z)'}, ...
            'ItemsData', {'bode', 'nyquist'}, 'Value', 'bode', ...
            'Position', [10 64 235 22]);

    statusLabel = uilabel(pnl, 'Text', 'Run a simulation, then open this tab, or use "Browse...".', ...
            'WordWrap', 'on', 'VerticalAlignment', 'top', ...
            'FontColor', [0.4 0.4 0.4], 'Position', [10 6 235 52]);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2

    axMag   = uiaxes(tab, 'Position', [275 455 645 100]);
    axPhase = uiaxes(tab, 'Position', [275 350 645 100]);
    axErr   = uiaxes(tab, 'Position', [275 245 645 100]);
    title(axMag,   'Bode diagram : Magnitude');
    title(axPhase, 'Bode diagram : Phase');
    axPhaseErr = uiaxes(tab, 'Position', [275 140 645 100]);
    title(axErr,   'Deviation from the reference');

    try
        summaryArea = uihtml(tab, 'Position', [275 3 645 125]);
        summaryArea.HTMLSource = messageHtml({'Load a simulation to see the comparison.'});
    catch
        summaryArea = uitextarea(tab, 'Editable', 'off', 'Value', {''}, ...
                'FontName', 'Courier New', 'Position', [275 8 645 115]);
    end

    ctx = struct('app', app, 'tab', tab, 'title', TAB_TITLE, 'methods', {METHODS}, ...
<<<<<<< HEAD
                 'chk', chk, 'refDrop', refDrop,'measDrop', measDrop, 'thrEdit', thrEdit, 'phaseThrEdit', phaseThrEdit, ...
=======
                 'chk', chk, 'refDrop', refDrop,'measDrop', measDrop, 'thrEdit', thrEdit, 'phaseThrEdit', phaseThrEdit, 'viewDrop', viewDrop, ...
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
                 'fmtList', fmtList, 'exportBtn', exportBtn, ...
                 'pathLabel', pathLabel, 'statusLabel', statusLabel, ...
                 'summaryArea', summaryArea, ...
                 'axs', struct('Mag', axMag, 'Phase', axPhase, 'Err', axErr, 'PhaseErr', axPhaseErr));
    setappdata(tab, 'BiocadComparisonContext', ctx);

    lastBtn.ButtonPushedFcn   = @(~, ~) onLast(ctx);
    browseBtn.ButtonPushedFcn = @(~, ~) onBrowse(ctx);
    exportBtn.ButtonPushedFcn = @(~, ~) onExport(ctx);
    refDrop.ValueChangedFcn   = @(~, ~) runComparison(ctx);
    thrEdit.ValueChangedFcn   = @(~, ~) runComparison(ctx);
    phaseThrEdit.ValueChangedFcn = @(~, ~) runComparison(ctx);
    measDrop.ValueChangedFcn  = @(~, ~) runComparison(ctx);
<<<<<<< HEAD
=======
    viewDrop.ValueChangedFcn  = @(~, ~) runComparison(ctx);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    for k = 1:numel(METHODS)
        chk.(METHODS{k}).ValueChangedFcn = @(~, ~) runComparison(ctx);
    end

    app.MainTabGroup.SelectionChangedFcn = @(~, event) onTabChanged(ctx, event);
end

function onTabChanged(ctx, event)
    if ~isequal(event.NewValue, ctx.tab)
        return
    end
    folder = lastRunFolder(ctx.app);
    st = ctx.tab.UserData;
    if isempty(folder) || strcmp(folder, st.lastAutoLoaded) || ~exist(folder, 'dir')
        return
    end
    if loadFolder(ctx, folder)
        st = ctx.tab.UserData;
        st.lastAutoLoaded = folder;
        ctx.tab.UserData = st;
    end
end

function onLast(ctx)
    folder = lastRunFolder(ctx.app);
    if isempty(folder)
        uialert(ctx.app.UIFigure, ['No simulation has been run in this session yet. ' ...
                'Use "Browse..." to choose a result folder.'], ctx.title, 'Icon', 'info');
    elseif ~exist(folder, 'dir')
        uialert(ctx.app.UIFigure, sprintf('Folder not found:\n%s', folder), ctx.title);
    else
        if loadFolder(ctx, folder)
            st = ctx.tab.UserData;
            st.lastAutoLoaded = folder;
            ctx.tab.UserData = st;
        end
    end
end

function onBrowse(ctx)
    start = biocadBrowseFolder(ctx.app, 'simulation');
    folder = uigetdir(start, 'Select a simulation result folder');
    figure(ctx.app.UIFigure);
    if isequal(folder, 0), return, end
    loadFolder(ctx, folder);
end

function success = loadFolder(ctx, folder)
    success = false;
    dlg = uiprogressdlg(ctx.app.UIFigure, 'Title', 'Loading results', 'Indeterminate', 'on');
    closer = onCleanup(@() close(dlg));
    drawnow
    try
        res = CompareResults(folder, 'LoadOnly', true);
    catch err
        uialert(ctx.app.UIFigure, err.message, ctx.title);
        return
    end

    st = ctx.tab.UserData;
    st.res = res;
    st.loadedFolder = folder;
    ctx.tab.UserData = st;
    ctx.pathLabel.Text = folder;

    for k = 1:numel(ctx.methods)
        m = ctx.methods{k};
        found = any(strcmp(res.available, m));
        ctx.chk.(m).Enable = onoff(found);
        ctx.chk.(m).Value  = found;
        if found
            ctx.chk.(m).Text = m;
        else
            ctx.chk.(m).Text = [m ' (no result file)'];
        end
    end
    ctx.refDrop.Items = res.available;
    % The analytical solution is the reference when it exists (validation).
<<<<<<< HEAD
    if any(strcmp(res.available, 'ANA'))
=======
    if any(strcmp(res.available,'FEM')) && isfield(res,'analyticalKind') && contains(res.analyticalKind,'semi-analytical')
        ctx.refDrop.Value='FEM';
    elseif any(strcmp(res.available, 'ANA'))
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
        ctx.refDrop.Value = 'ANA';
    elseif any(strcmp(res.available, 'FEM'))
        ctx.refDrop.Value = 'FEM';
    else
        ctx.refDrop.Value = res.available{1};
    end
    runComparison(ctx);
    success = true;
end

function runComparison(ctx)
    st = ctx.tab.UserData;
    res = st.res;
    if isempty(res), return, end

    selected = false(size(ctx.methods));
    for k = 1:numel(ctx.methods)
        m = ctx.methods{k};
        selected(k) = ctx.chk.(m).Value && any(strcmp(res.available, m));
    end
    sel = ctx.methods(selected);

    if numel(sel) < 2
        cla(ctx.axs.Mag); cla(ctx.axs.Phase); cla(ctx.axs.Err); cla(ctx.axs.PhaseErr);
        ctx.exportBtn.Enable = 'off';
        setSummary(ctx, [{sprintf('Simulation: %s', res.name)}; {''}; ...
                {'Two methods with a result file are needed to compare.'}; ...
                cellColumn(res.loadWarnings)], '');
        ctx.statusLabel.Text = 'Select at least two methods that have a result file.';
        return
    end

    try
        res = CompareResults(res, 'Methods', sel, 'Reference', ctx.refDrop.Value, ...
                             'Threshold', ctx.thrEdit.Value, 'PhaseThreshold', ...
<<<<<<< HEAD
                             ctx.phaseThrEdit.Value, 'Measure', ctx.measDrop.Value, 'Axes', ctx.axs);
=======
                             ctx.phaseThrEdit.Value, 'Measure', ctx.measDrop.Value, ...
                             'View', ctx.viewDrop.Value, 'Axes', ctx.axs);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    catch err
        uialert(ctx.app.UIFigure, err.message, ctx.title);
        return
    end
    st.res = res;
    ctx.tab.UserData = st;

    ctx.refDrop.Value     = res.reference;
    setSummary(ctx, res.summary(:), res.html);
    ctx.exportBtn.Enable  = 'on';
    ctx.statusLabel.Text  = sprintf('%s compared with %s as reference.', ...
                                    strjoin(setdiff(res.methods, {res.reference}, 'stable'), ', '), ...
                                    res.reference);
    if isfield(res,'analyticalKind') && contains(res.analyticalKind,'semi-analytical')
        ctx.statusLabel.Text=[ctx.statusLabel.Text ' ANA is a semi-analytical RC model, sharing the SPICE discretization.'];
    end
end

function onExport(ctx)
    st = ctx.tab.UserData;
    res = st.res;
    if isempty(res) || ~isfield(res, 'cmp'), return, end

    fmts = cellstr(ctx.fmtList.Value);
    if isempty(fmts)
        uialert(ctx.app.UIFigure, 'Select at least one export format.', ctx.title, 'Icon', 'info');
        return
    end

    outDir = fullfile(st.loadedFolder, 'comparison');
    dlg = uiprogressdlg(ctx.app.UIFigure, 'Title', 'Exporting', 'Indeterminate', 'on');
    closer = onCleanup(@() close(dlg));
    drawnow
    try
        res = CompareResults(res, 'Export', fmts, 'ExportDir', outDir);
    catch err
        uialert(ctx.app.UIFigure, err.message, ctx.title);
        return
    end
    st.res = res;
    ctx.tab.UserData = st;
    uialert(ctx.app.UIFigure, sprintf('%d file(s) written in:\n%s', numel(res.exported), outDir), ...
            'Export', 'Icon', 'success');
end

function folder = lastRunFolder(app)

    name = char(app.lastResultFolderName);
    if isempty(name)
        folder = '';
    else
        folder = fullfile(char(app.settings.workingDir), name);
    end
end

function s = onoff(tf)
    if tf, s = 'on'; else, s = 'off'; end
end

function c = cellColumn(x)

    if isempty(x), c = cell(0, 1); else, c = x(:); end
end

function setSummary(ctx, lines, html)

    if isa(ctx.summaryArea, 'matlab.ui.control.HTML')
        if isempty(html)
            html = messageHtml(lines);
        end
        ctx.summaryArea.HTMLSource = html;
    else
        ctx.summaryArea.Value = lines;
    end
end

function h = messageHtml(lines)

    parts = cell(1, numel(lines));
    for k = 1:numel(lines)
        t = lines{k};
        t = strrep(t, '&', '&amp;'); t = strrep(t, '<', '&lt;'); t = strrep(t, '>', '&gt;');
        if isempty(t), t = '&nbsp;'; end
        parts{k} = ['<div>' t '</div>'];
    end
    body = [parts{:}];
    h = ['<!DOCTYPE html><html><head><meta charset="utf-8"><style>' ...
         'body{margin:0;padding:8px 10px;font-family:"Segoe UI",Arial,sans-serif;font-size:12px;color:#555}' ...
         '</style></head><body>' body '</body></html>'];
end
