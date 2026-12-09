function buildComparisonTab(app)

    TAB_TITLE = 'Comparison';
    METHODS   = {'SPICE', 'FEM', 'ANA'};
    FORMATS   = {'csv', 'xlsx', 'mat', 'txt', 'png', 'pdf'};

    kids = app.MainTabGroup.Children;
    for i = 1:numel(kids)
        if strcmp(kids(i).Title, TAB_TITLE)
            return
        end
    end

    tab = uitab(app.MainTabGroup);
    tab.Title = TAB_TITLE;
    tab.BackgroundColor = [0.9412 0.9412 0.9412];
    tab.UserData = struct('res', [], 'loadedFolder', '', 'lastAutoLoaded', '');

    pnl = uipanel(tab);
    pnl.Title = 'Comparison settings';
    pnl.Position = [8 8 255 660];

    uilabel(pnl, 'Text', 'Simulation folder', 'FontWeight', 'bold', ...
            'Position', [10 600 235 22]);
    pathLabel = uilabel(pnl, 'Text', 'No folder loaded', 'WordWrap', 'on', ...
            'FontColor', [0.4 0.4 0.4], 'VerticalAlignment', 'top', ...
            'Position', [10 535 235 62]);
    lastBtn   = uibutton(pnl, 'push', 'Text', 'Last simulation', ...
            'Position', [10 505 112 24]);
    browseBtn = uibutton(pnl, 'push', 'Text', 'Browse...', ...
            'Position', [133 505 112 24]);

    uilabel(pnl, 'Text', 'Methods to compare', 'FontWeight', 'bold', ...
            'Position', [10 465 235 22]);
    chk = struct();
    for k = 1:numel(METHODS)
        chk.(METHODS{k}) = uicheckbox(pnl, 'Text', METHODS{k}, 'Value', false, ...
            'Enable', 'off', 'Position', [15 465 - 25 * k 220 22]);
    end

    uilabel(pnl, 'Text', 'Reference method (ANA = analytical)', 'FontWeight', 'bold', ...
            'Position', [10 360 235 22]);
    refDrop = uidropdown(pnl, 'Items', {'ANA'}, 'Value', 'ANA', ...
            'Position', [10 335 235 22]);

    uilabel(pnl, 'Text', 'Error measure', 'FontWeight', 'bold', ...
            'Position', [10 305 235 22]);
    measDrop = uidropdown(pnl, ...
            'Items', {'Complex: 100|Z-Zref|/|Zref|', 'Magnitude only: |Z|'}, ...
            'ItemsData', {'complex', 'magnitude'}, 'Value', 'complex', ...
            'Tooltip', 'Complex error = validation document definition (modulus and phase together)', ...
            'Position', [10 282 235 22]);

    uilabel(pnl, 'Text', 'Divergence threshold (%)', 'FontWeight', 'bold', ...
            'Position', [10 252 235 22]);
    thrEdit = uieditfield(pnl, 'numeric', 'Value', 1, ...
            'Limits', [0 Inf], 'LowerLimitInclusive', 'off', ...
            'Position', [10 229 235 22]);

    uilabel(pnl, 'Text', 'Phase error threshold (deg)', 'FontWeight', 'bold', ...
            'Position', [10 247 235 22]);
    phaseThrEdit = uieditfield(pnl, 'numeric', 'Value', 5, ...
            'Limits', [0 180], 'LowerLimitInclusive', 'off', ...
            'Position', [10 222 235 22]);

    uilabel(pnl, 'Text', 'Phase error threshold (deg)', 'FontWeight', 'bold', ...
            'Position', [10 247 235 22]);
    phaseThrEdit = uieditfield(pnl, 'numeric', 'Value', 5, ...
            'Limits', [0 180], 'LowerLimitInclusive', 'off', ...
            'Position', [10 222 235 22]);

    uilabel(pnl, 'Text', 'Export formats', 'FontWeight', 'bold', ...
            'Position', [10 192 235 22]);
    fmtList = uilistbox(pnl, 'Items', FORMATS, 'Multiselect', 'on', ...
            'Value', {'csv', 'png'}, 'Position', [10 140 235 50]);
    exportBtn = uibutton(pnl, 'push', 'Text', 'Export', 'Enable', 'off', ...
            'Position', [10 105 235 28]);

    statusLabel = uilabel(pnl, 'Text', 'Run a simulation, then open this tab, or use "Browse...".', ...
            'WordWrap', 'on', 'VerticalAlignment', 'top', ...
            'FontColor', [0.4 0.4 0.4], 'Position', [10 10 235 85]);

    axMag   = uiaxes(tab, 'Position', [275 545 645 122]);
    axPhase = uiaxes(tab, 'Position', [275 422 645 122]);
    axErr   = uiaxes(tab, 'Position', [275 299 645 122]);
    title(axMag,   'Bode diagram : Magnitude');
    title(axPhase, 'Bode diagram : Phase');
    axPhaseErr = uiaxes(tab, 'Position', [275 175 645 122]);
    title(axErr,   'Deviation from the reference');

    try
        summaryArea = uihtml(tab, 'Position', [275 3 645 170]);
        summaryArea.HTMLSource = messageHtml({'Load a simulation to see the comparison.'});
    catch
        summaryArea = uitextarea(tab, 'Editable', 'off', 'Value', {''}, ...
                'FontName', 'Courier New', 'Position', [275 8 645 160]);
    end

    ctx = struct('app', app, 'tab', tab, 'title', TAB_TITLE, 'methods', {METHODS}, ...
                 'chk', chk, 'refDrop', refDrop, 'thrEdit', thrEdit, 'phaseThrEdit', phaseThrEdit, ...
                 'fmtList', fmtList, 'exportBtn', exportBtn, ...
                 'pathLabel', pathLabel, 'statusLabel', statusLabel, ...
                 'summaryArea', summaryArea, ...
                 'axs', struct('Mag', axMag, 'Phase', axPhase, 'Err', axErr, 'PhaseErr', axPhaseErr));

    lastBtn.ButtonPushedFcn   = @(~, ~) onLast(ctx);
    browseBtn.ButtonPushedFcn = @(~, ~) onBrowse(ctx);
    exportBtn.ButtonPushedFcn = @(~, ~) onExport(ctx);
    refDrop.ValueChangedFcn   = @(~, ~) runComparison(ctx);
    thrEdit.ValueChangedFcn   = @(~, ~) runComparison(ctx);
    phaseThrEdit.ValueChangedFcn = @(~, ~) runComparison(ctx);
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
    if any(strcmp(res.available, 'ANA'))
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

    sel = {};
    for k = 1:numel(ctx.methods)
        m = ctx.methods{k};
        if ctx.chk.(m).Value && any(strcmp(res.available, m))
            sel{end+1} = m;
        end
    end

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
                             'Threshold', ctx.thrEdit.Value, 'PhaseThreshold', ctx.phaseThrEdit.Value, 'Axes', ctx.axs);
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

    body = '';
    for k = 1:numel(lines)
        t = lines{k};
        t = strrep(t, '&', '&amp;'); t = strrep(t, '<', '&lt;'); t = strrep(t, '>', '&gt;');
        if isempty(t), t = '&nbsp;'; end
        body = [body '<div>' t '</div>'];
    end
    h = ['<!DOCTYPE html><html><head><meta charset="utf-8"><style>' ...
         'body{margin:0;padding:8px 10px;font-family:"Segoe UI",Arial,sans-serif;font-size:12px;color:#555}' ...
         '</style></head><body>' body '</body></html>'];
end
