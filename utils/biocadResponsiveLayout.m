function biocadResponsiveLayout(action, app)
% Keep the legacy App Designer layout usable at any window size.
% Grid layouts created by utils remain in charge of their own children.
    if nargin < 1, action = 'install'; end
    if nargin < 2 || isempty(app) || ~isvalid(app.UIFigure), return, end
    switch lower(char(action))
        case 'install'
            app.UIFigure.Resize = 'on';
            app.UIFigure.AutoResizeChildren = 'off';
            cancelResizeTimer(app.UIFigure);
            cancelBackgroundTimer(app.UIFigure);
            disableNativeAutoResize(app.UIFigure);
            % Synchronize the main tab group before taking the reference
            % snapshot so nested views start from the current figure size.
            enableNativeMainTab(app);
            state = captureTree(app.UIFigure);
            setappdata(app.UIFigure, 'BiocadResponsiveLayout', state);
            setappdata(app.UIFigure, 'BiocadResponsivePending', false);
            setappdata(app.UIFigure, 'BiocadResponsiveBusy', false);
            app.UIFigure.SizeChangedFcn = @(~,~) biocadResponsiveLayout('request', app);
            % Apply the layout once immediately.  A maximized App Designer
            % window may not emit a SizeChanged event after startup.
            biocadResponsiveLayout('resize', app);
            try
                oldListener = getappdata(app.UIFigure, 'BiocadResponsiveTabListener');
                if ~isempty(oldListener) && isvalid(oldListener), delete(oldListener); end
                % Every page is laid out during the deferred resize pass;
                % changing tabs therefore needs no second visible pass.
                setappdata(app.UIFigure, 'BiocadResponsiveTabListener', []);
            catch
            end
        case 'deferredinstall'
            old = getappdata(app.UIFigure, 'BiocadResponsiveTimer');
            if ~isempty(old) && isvalid(old), stop(old); delete(old); end
            timerObj = timer('ExecutionMode', 'singleShot', 'StartDelay', 10.0, ...
                'TimerFcn', @(~,~) biocadResponsiveLayout('install', app));
            setappdata(app.UIFigure, 'BiocadResponsiveTimer', timerObj);
            start(timerObj);
        case 'uninstall'
            fig = app.UIFigure;
            cancelResizeTimer(fig);
            cancelBackgroundTimer(fig);
            listener = getappdata(fig, 'BiocadResponsiveTabListener');
            if ~isempty(listener) && isvalid(listener), delete(listener); end
            deferred = getappdata(fig, 'BiocadResponsiveTimer');
            if ~isempty(deferred) && isvalid(deferred)
                stop(deferred);
                delete(deferred);
            end
            fig.SizeChangedFcn = [];
        case 'request'
            % SizeChangedFcn can fire dozens of times during one Windows
            % resize gesture.  Debounce those notifications and apply only
            % the last size, so controls never visibly chase intermediate
            % dimensions.
            % The sweep tab is grid-based, so its inexpensive layout pass
            % can run immediately while the legacy pages remain debounced.
            enableNativeMainTab(app);
            try
                biocadSweepUI('layout', app);
            catch
            end
            requestResize(app);
        case 'resize'
            if ~isvalid(app.UIFigure), return, end
            if getappdata(app.UIFigure, 'BiocadResponsiveBusy')
                setappdata(app.UIFigure, 'BiocadResponsivePending', true);
                return
            end
            setappdata(app.UIFigure, 'BiocadResponsiveBusy', true);
            setappdata(app.UIFigure, 'BiocadResponsivePending', false);
            guard = onCleanup(@() finishResize(app));
            state = getappdata(app.UIFigure, 'BiocadResponsiveLayout');
            if isempty(state), return, end
            root = app.UIFigure.Position;
            % Size the page container first.  Normalized tab-group
            % positions can lag one resize event behind the figure.
            enableNativeMainTab(app);
            sx = max(root(3), 1) / state.rootSize(1);
            sy = max(root(4), 1) / state.rootSize(2);
            hasTabGroup = (isstruct(app) && isfield(app, 'MainTabGroup')) || ...
                (~isstruct(app) && isprop(app, 'MainTabGroup'));
            selectedTab = [];
            if hasTabGroup
                selectedTab = app.MainTabGroup.SelectedTab;
            end
            activeItems = zeros(1, 0);
            backgroundItems = zeros(1, 0);
            for k = 1:numel(state.items)
                itemTab = state.items(k).tab;
                if isempty(selectedTab) || isempty(itemTab) || ...
                        (isvalid(itemTab) && isequal(itemTab, selectedTab))
                    activeItems(end+1) = k; %#ok<AGROW>
                else
                    backgroundItems(end+1) = k; %#ok<AGROW>
                end
            end
            % The visible page is always laid out first.  Hidden pages are
            % then prepared by the same timer, so opening one later is free
            % of visible corrective movement.
            applyItems(app, state.items, activeItems, sx, sy, hasTabGroup);
            applySemanticLayout(app, selectedTab);
            try
                biocadSweepUI('layout', app);
            catch
            end
            % Paint the active page before hidden-page work is allowed to
            % run; otherwise the user sees the resize in several stages.
            drawnow nocallbacks
            scheduleBackgroundResize(app, state.items, backgroundItems, ...
                sx, sy, hasTabGroup);
        case 'background'
            runBackgroundResize(app);
        case 'environment'
            % Environment status is rebuilt dynamically by Refresh and is
            % not present in the captured control tree.  Lay out only the
            % home page immediately, even when another page is selected.
            if hasAppField(app, 'BiocadTab')
                applySemanticLayout(app, app.BiocadTab);
                drawnow nocallbacks
            end
    end
end

function applyItems(app, items, indices, sx, sy, hasTabGroup)
    for n = 1:numel(indices)
        item = items(indices(n));
        if ~isvalid(item.handle) || ~isvalid(item.parent), continue, end
        if hasTabGroup && isequal(item.handle, app.MainTabGroup), continue, end
        if isa(item.handle, 'matlab.ui.container.Tab'), continue, end
        p = item.position .* [sx sy sx sy];
        if isa(item.handle, 'matlab.ui.control.Slider')
            p(4) = item.position(4);
        elseif isLeafControl(item.handle)
            % Keep intrinsic control sizes. Scaling them is what makes
            % neighbouring legacy buttons overlap.
            p(3:4) = item.position(3:4);
        end
        try
            oldPosition = item.handle.Position;
            if max(abs(oldPosition-p)) > 0.25
                item.handle.Position = p;
            end
        catch
        end
    end
end

function enableNativeMainTab(app)
    % Keep the top-level tab group synchronized with the figure. Explicit
    % pixels avoid a stale normalized width on some MATLAB releases.
    try
        group = app.MainTabGroup;
        if ~isvalid(group), return, end
        root = app.UIFigure.Position;
        target = [1 26 max(1,root(3)-1) max(1,root(4)-26)];
        if ~strcmp(group.Units, 'pixels')
            group.Units = 'pixels';
        end
        current = group.Position;
        if numel(current) ~= 4 || max(abs(current-target)) > 0.5
            group.Position = target;
        end
    catch
    end
end

function finishResize(app)
    try
        fig = app.UIFigure;
        if ~isvalid(fig), return, end
        pending = logical(getappdata(fig, 'BiocadResponsivePending'));
        setappdata(fig, 'BiocadResponsiveBusy', false);
        if pending
            setappdata(fig, 'BiocadResponsivePending', false);
            requestResize(app);
        end
    catch
    end
end

function requestResize(app)
    try
        fig = app.UIFigure;
        if ~isvalid(fig), return, end
        cancelBackgroundTimer(fig);
        setappdata(fig, 'BiocadResponsivePending', true);
        if logical(getappdata(fig, 'BiocadResponsiveBusy'))
            return
        end
        timerObj = getappdata(fig, 'BiocadResponsiveResizeTimer');
        if isempty(timerObj) || ~isvalid(timerObj)
            % Wait until the native resize gesture has settled.  This
            % prevents a slow corner drag from producing several visible
            % intermediate layouts while remaining below perception.
            timerObj = timer('ExecutionMode', 'singleShot', ...
                'StartDelay', 0.08, ...
                'TimerFcn', @(~,~) biocadResponsiveLayout('resize', app));
            setappdata(fig, 'BiocadResponsiveResizeTimer', timerObj);
        else
            stop(timerObj);
            timerObj.StartDelay = 0.08;
        end
        start(timerObj);
    catch
    end
end

function scheduleBackgroundResize(app, items, indices, sx, sy, hasTabGroup)
    try
        fig = app.UIFigure;
        if ~isvalid(fig) || isempty(indices), return, end
        cancelBackgroundTimer(fig);
        info = struct('items', items, 'indices', indices, 'sx', sx, ...
            'sy', sy, 'hasTabGroup', hasTabGroup);
        setappdata(fig, 'BiocadResponsiveBackgroundData', info);
        timerObj = timer('ExecutionMode', 'singleShot', 'StartDelay', 0.02, ...
            'TimerFcn', @(~,~) biocadResponsiveLayout('background', app));
        setappdata(fig, 'BiocadResponsiveBackgroundTimer', timerObj);
        start(timerObj);
    catch
    end
end

function runBackgroundResize(app)
    try
        fig = app.UIFigure;
        if ~isvalid(fig), return, end
        info = getappdata(fig, 'BiocadResponsiveBackgroundData');
        setappdata(fig, 'BiocadResponsiveBackgroundData', []);
        if isempty(info), return, end
        applyItems(app, info.items, info.indices, info.sx, info.sy, ...
            info.hasTabGroup);
    catch
    end
end

function cancelResizeTimer(fig)
    try
        timerObj = getappdata(fig, 'BiocadResponsiveResizeTimer');
        if ~isempty(timerObj) && isvalid(timerObj)
            stop(timerObj);
            delete(timerObj);
        end
        setappdata(fig, 'BiocadResponsiveResizeTimer', []);
    catch
    end
end

function cancelBackgroundTimer(fig)
    try
        timerObj = getappdata(fig, 'BiocadResponsiveBackgroundTimer');
        if ~isempty(timerObj) && isvalid(timerObj)
            stop(timerObj);
            delete(timerObj);
        end
        setappdata(fig, 'BiocadResponsiveBackgroundTimer', []);
        setappdata(fig, 'BiocadResponsiveBackgroundData', []);
    catch
    end
end

function applySemanticLayout(app, selectedTab)
    runStudyLayout = isempty(selectedTab) || ...
        isAppTabSelected(app, 'STUDYTab', selectedTab);
    homeLayout = isempty(selectedTab) || ...
        isAppTabSelected(app, 'BiocadTab', selectedTab);

    % Study controls: two coherent rows, with MPI controls on the right.
    if runStudyLayout
      try
        panel = app.RunStudy;
        w = panel.Position(3); h = panel.Position(4);
        % Keep the checkboxes and their buttons on the same two columns.
        % Previously their x positions differed, which made Preview/Run
        % look shifted relative to Fig/Log after resizing.
        leftX = 18;
        rightX = 108;
        previewW = 74;
        runW = 53;
        groupRight = rightX + runW;
        titleW = 150;
        titleX = max(8, (leftX + groupRight - titleW) / 2);
        setPos(app.RunStudyLabel, [titleX h-30 titleW 22]);
        setPos(app.FigCheckBox, [leftX h-60 44 22]);
        setPos(app.LogCheckBox, [rightX h-60 44 22]);
        setPos(app.PreviewallButton, [leftX 18 previewW 43]);
        setPos(app.RunButton, [rightX 18 runW 43]);
        title = findall(panel, 'Tag', 'BiocadMPITitle');
        spin = findall(panel, 'Tag', 'BiocadMPIProcesses');
        lim = findall(panel, 'Tag', 'BiocadMPILimitLabel');
        note = findall(panel, 'Tag', 'BiocadMPINote');
        % The original panel is 366 px wide and its MPI column starts at
        % 170 px.  Keep that minimum so the column remains inside the panel;
        % on wider windows it moves towards the right edge.
        x = max(170, w-195);
        setPos(title, [x h-30 185 22]);
        setPos(spin, [x h-60 95 25]);
        setPos(lim, [x h-92 185 29]);
        setPos(note, [x 5 185 30]);
      catch
      end
    end

    % Home page: centre the logo, diagnostics and store-directory group.
    if homeLayout
      try
        % Use the current figure size as the source of truth.  During a
        % drag, MATLAB can update the tab group one event later; using its
        % stale width is what shifted the logo to the left.
        root = app.UIFigure.Position;
        W = max(root(3)-1, 1);
        H = max(root(4)-26, 1);
        menu = app.ToolsPanel_Menu;
        mp = menu.Position;
        setPos(menu, [0 max(0,H-mp(4)) W mp(4)]);
        env = findall(app.BiocadTab, 'Tag', 'BiocadEnvironmentPanel');
        store = app.StoreDirectoryButtonGroup;
        sp = store.Position;
        % Keep the lower groups in a stable vertical stack.  Their children
        % use absolute positions, so letting the groups drift independently
        % is what made the logo overlap the diagnostics panel.
        storeH = min(max(sp(4), 52), max(52, H*0.12));
        storeW = min(max(sp(3), 420), max(300, W-30));
        setPos(store, [(W-storeW)/2 20 storeW storeH]);
        if ~isempty(env)
            % The diagnostics panel is recreated by Refresh, so it may not
            % have been present during install.
            disableNativeAutoResize(env(1));
            % Do not use the current rectangle as a new reference: native
            % auto-resize may already have distorted it after Refresh.
            % The panel is created at this stable design size.
            envW = min(588, max(300, W-30));
            envH = min(130, max(90, H*0.28));
            envY = 20 + storeH + 28;
            menuBottom = max(0, H-mp(4));
            if envY + envH > menuBottom - 20
                envH = max(90, menuBottom - 20 - envY);
            end
            setPos(env(1), [(W-envW)/2 envY envW envH]);
            layoutEnvironmentPanel(env(1));
        else
            envW = min(max(sp(3), 420), max(300, W-30));
            envH = 0;
            envY = 20 + storeH + 28;
        end
        logo = app.BiocadLogo;
        lp = logo.Position;
        aspect = lp(4) / max(lp(3), 1);
        logoW = min(max(0.96*envW, 280), max(280, W-30));
        logoH = logoW * aspect;
        logoY = envY + envH + 40;
        availableTop = max(80, menuBottom - 20);
        if logoY + logoH > availableTop
            logoH = max(60, availableTop - logoY);
            logoW = min(logoW, logoH / max(aspect, eps));
            logoY = min(logoY, max(35, availableTop-logoH));
        end
        setPos(logo, [(W-logoW)/2 logoY logoW logoH]);
      catch
      end
    end
end

function tf = isAppTabSelected(app, fieldName, selectedTab)
    tf = false;
    try
        if isstruct(app)
            if ~isfield(app, fieldName), return, end
        elseif ~isprop(app, fieldName)
            return
        end
        candidate = app.(fieldName);
        tf = ~isempty(candidate) && isvalid(candidate) && ...
            isequal(candidate, selectedTab);
    catch
        tf = false;
    end
end

function tf = hasAppField(app, fieldName)
    if isstruct(app)
        tf = isfield(app, fieldName);
    else
        tf = isprop(app, fieldName);
    end
end

function layoutEnvironmentPanel(panel)
    % This panel is recreated by Refresh and therefore is not part of the
    % original capture tree.  Lay out its small set of children explicitly.
    try
        w = max(panel.Position(3), 1);
        h = max(panel.Position(4), 1);
        labels = findall(panel, '-isa', 'matlab.ui.control.Label');
        textWidth = max(60, w-160);
        for k = 1:numel(labels)
            label = labels(k);
            caption = string(label.Text);
            if contains(caption, 'COMSOL', 'IgnoreCase', true)
                setPos(label, [15 max(8,h-55) textWidth 24]);
            elseif contains(caption, 'Xyce', 'IgnoreCase', true)
                setPos(label, [15 max(8,h-85) textWidth 24]);
            else
                setPos(label, [15 8 textWidth 25]);
            end
        end
        buttons = findall(panel, '-isa', 'matlab.ui.control.Button');
        bx = max(15, w-115);
        for k = 1:numel(buttons)
            button = buttons(k);
            if strcmpi(string(button.Text), 'Refresh')
                setPos(button, [bx max(8,h-55) 100 24]);
            else
                setPos(button, [bx max(8,h-85) 100 24]);
            end
        end
    catch
    end
end

function disableNativeAutoResize(root)
    % A panel can resize its children while the figure callback is running.
    % That native pass races with our deterministic pass and is the source
    % of the visible two-step deformation during a single drag.
    try
        % The sweep tab is composed of native grid layouts.  Its tab-level
        % auto-resize must stay enabled so the grid receives the new page
        % size immediately when the figure is reduced.
        if isa(root, 'matlab.ui.container.Tab') && ...
                strcmp(string(root.Tag), 'BiocadSweepTab')
            root.AutoResizeChildren = 'on';
            return
        end
        % TabGroup must retain native page sizing; only its descendants
        % (panels and controls) are owned by this layout pass.
        if ~isa(root, 'matlab.ui.container.TabGroup') && ...
                isprop(root, 'AutoResizeChildren')
            root.AutoResizeChildren = 'off';
        end
    catch
    end
    if isa(root, 'matlab.ui.container.GridLayout'), return, end
    try
        children = root.Children;
    catch
        return
    end
    for k = 1:numel(children)
        child = children(k);
        if isvalid(child) && isLayoutContainer(child)
            disableNativeAutoResize(child);
        end
    end
end

function setPos(h, p)
    if isempty(h), return, end
    for k = 1:numel(h)
        if isvalid(h(k))
            try
                if max(abs(h(k).Position-p)) > 0.25
                    h(k).Position = p;
                end
            catch
            end
        end
    end
end

function tf = isLeafControl(h)
    tf = isa(h, 'matlab.ui.control.Button') || ...
         isa(h, 'matlab.ui.control.CheckBox') || ...
         isa(h, 'matlab.ui.control.DropDown') || ...
         isa(h, 'matlab.ui.control.EditField') || ...
         isa(h, 'matlab.ui.control.NumericEditField') || ...
         isa(h, 'matlab.ui.control.ListBox') || ...
         isa(h, 'matlab.ui.control.Spinner') || ...
         isa(h, 'matlab.ui.control.TextArea') || ...
         isa(h, 'matlab.ui.control.Label') || ...
         isa(h, 'matlab.ui.control.Image');
end

function state = captureTree(root)
    state.rootSize = root.Position(3:4);
    state.items = struct('handle', {}, 'parent', {}, 'position', {}, ...
        'parentSize', {}, 'hasFont', {}, 'fontSize', {}, 'tab', {});
    state.items = walk(root, state.items, []);
end

function items = walk(parent, items, tabRoot)
    % A uigridlayout owns its children; resizing their Position would fight
    % the grid engine and is therefore deliberately skipped.
    if isa(parent, 'matlab.ui.container.GridLayout'), return, end
    % Keep the top-level MainTabGroup page as the ownership marker.  A
    % simulation page contains a second tab group (SPICE/FEM/ANA); marking
    % that inner page here used to make every nested axis skip the resize
    % pass because it did not equal MainTabGroup.SelectedTab.
    if isa(parent, 'matlab.ui.container.Tab') && isempty(tabRoot)
        tabRoot = parent;
    end
    try
        children = parent.Children;
    catch
        return
    end
    for k = 1:numel(children)
        h = children(k);
        if ~isvalid(h), continue, end
        % Tab pages are sized by their parent tab group. Assigning their
        % Position back causes MATLAB to restore the old tab-group size.
        hasPosition = isprop(h, 'Position') && ...
            ~isa(h, 'matlab.ui.container.Tab');
        if hasPosition
            try
                p = h.Position;
                if numel(p) == 4
                    hasFont = isprop(h, 'FontSize');
                    fontSize = 0;
                    if hasFont, fontSize = h.FontSize; end
                    items(end+1) = struct('handle', h, 'parent', parent, ...
                        'position', p, 'parentSize', parent.Position(3:4), ...
                        'hasFont', hasFont && isscalar(fontSize), 'fontSize', fontSize, ...
                        'tab', tabRoot); %#ok<AGROW>
                end
            catch
            end
        end
        if isLayoutContainer(h)
            items = walk(h, items, tabRoot);
        end
    end
end

function tf = isLayoutContainer(h)
    tf = isa(h, 'matlab.ui.Figure') || ...
         isa(h, 'matlab.ui.container.Panel') || ...
         isa(h, 'matlab.ui.container.ButtonGroup') || ...
         isa(h, 'matlab.ui.container.TabGroup') || ...
         isa(h, 'matlab.ui.container.Tab');
end
