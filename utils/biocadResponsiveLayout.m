function biocadResponsiveLayout(action, app)
% Keep the legacy App Designer layout usable at any window size.
% Grid layouts created by utils remain in charge of their own children.
    if nargin < 1, action = 'install'; end
    if nargin < 2 || isempty(app) || ~isvalid(app.UIFigure), return, end
    switch lower(char(action))
        case 'install'
            app.UIFigure.Resize = 'on';
            app.UIFigure.AutoResizeChildren = 'off';
            % Normalize the main tab group before taking the reference
            % snapshot.  Otherwise the first resize pass can use the
            % pre-normalized pixel rectangle and leave nested views offset.
            enableNativeMainTab(app);
            state = captureTree(app.UIFigure);
            setappdata(app.UIFigure, 'BiocadResponsiveLayout', state);
            setappdata(app.UIFigure, 'BiocadResponsivePending', false);
            app.UIFigure.SizeChangedFcn = @(~,~) biocadResponsiveLayout('resize', app);
            try
                oldListener = getappdata(app.UIFigure, 'BiocadResponsiveTabListener');
                if ~isempty(oldListener) && isvalid(oldListener), delete(oldListener); end
                listener = addlistener(app.MainTabGroup, 'SelectionChanged', ...
                    @(~,~) biocadResponsiveLayout('resize', app));
                setappdata(app.UIFigure, 'BiocadResponsiveTabListener', listener);
            catch
            end
        case 'deferredinstall'
            old = getappdata(app.UIFigure, 'BiocadResponsiveTimer');
            if ~isempty(old) && isvalid(old), stop(old); delete(old); end
            timerObj = timer('ExecutionMode', 'singleShot', 'StartDelay', 10.0, ...
                'TimerFcn', @(~,~) biocadResponsiveLayout('install', app));
            setappdata(app.UIFigure, 'BiocadResponsiveTimer', timerObj);
            start(timerObj);
        case 'resize'
            if ~isvalid(app.UIFigure), return, end
            if getappdata(app.UIFigure, 'BiocadResponsiveBusy')
                setappdata(app.UIFigure, 'BiocadResponsivePending', true);
                return
            end
            setappdata(app.UIFigure, 'BiocadResponsiveBusy', true);
            setappdata(app.UIFigure, 'BiocadResponsivePending', false);
            guard = onCleanup(@() finishResize(app)); %#ok<NASGU>
            state = getappdata(app.UIFigure, 'BiocadResponsiveLayout');
            if isempty(state), return, end
            root = app.UIFigure.Position;
            sx = max(root(3), 1) / state.rootSize(1);
            sy = max(root(4), 1) / state.rootSize(2);
            hasTabGroup = (isstruct(app) && isfield(app, 'MainTabGroup')) || ...
                (~isstruct(app) && isprop(app, 'MainTabGroup'));
            selectedTab = [];
            if hasTabGroup, selectedTab = app.MainTabGroup.SelectedTab; end
            for k = 1:numel(state.items)
                item = state.items(k);
                if ~isvalid(item.handle) || ~isvalid(item.parent), continue, end
                if ~isempty(item.tab) && ~isempty(selectedTab)
                    if isvalid(item.tab) && ~isequal(item.tab, selectedTab)
                        continue
                    end
                end
                if hasTabGroup && isequal(item.handle, app.MainTabGroup), continue, end
                if isa(item.handle, 'matlab.ui.container.Tab'), continue, end
                p = item.position .* [sx sy sx sy];
                if isa(item.handle, 'matlab.ui.control.Slider')
                    p(4) = item.position(4);
                elseif isLeafControl(item.handle)
                    % Keep intrinsic control sizes. Scaling them is what
                    % makes neighbouring legacy buttons overlap.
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
            % A few legacy panels use absolute positions internally.  Keep
            % their important groups aligned after the generic scale pass.
            applySemanticLayout(app);
    end
end

function enableNativeMainTab(app)
    % Let MATLAB stretch the top-level tab group natively.  This removes
    % the largest visible lag; the detailed legacy controls are handled by
    % the lightweight pass below.
    try
        group = app.MainTabGroup;
        if ~isvalid(group) || ~strcmp(group.Units, 'pixels'), return, end
        root = app.UIFigure.Position;
        p = group.Position;
        group.Units = 'normalized';
        group.Position = [p(1)/max(root(3),1), p(2)/max(root(4),1), ...
            p(3)/max(root(3),1), p(4)/max(root(4),1)];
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
            biocadResponsiveLayout('resize', app);
        end
    catch
    end
end

function applySemanticLayout(app)
    % Study controls: two coherent rows, with MPI controls on the right.
    try
        panel = app.RunStudy;
        w = panel.Position(3); h = panel.Position(4);
        setPos(app.RunStudyLabel, [max(8,(min(w,220)-150)/2) h-30 150 22]);
        setPos(app.FigCheckBox, [18 h-60 44 22]);
        setPos(app.LogCheckBox, [108 h-60 44 22]);
        setPos(app.PreviewallButton, [12 18 74 43]);
        setPos(app.RunButton, [95 18 53 43]);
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

    % Home page: centre the logo, diagnostics and store-directory group.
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
        logo = app.BiocadLogo;
        lp = logo.Position;
        setPos(logo, [(W-lp(3))/2 max(170,(H-lp(4))*0.42) lp(3:4)]);
        env = findall(app.BiocadTab, 'Tag', 'BiocadEnvironmentPanel');
        if ~isempty(env)
            ep = env(1).Position;
            setPos(env(1), [(W-ep(3))/2 max(35,(H-ep(4))*0.20) ep(3:4)]);
        end
        store = app.StoreDirectoryButtonGroup;
        sp = store.Position;
        setPos(store, [(W-sp(3))/2 20 sp(3:4)]);
    catch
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
         isa(h, 'matlab.ui.control.ListBox') || ...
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
    try, children = parent.Children; catch, return, end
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
