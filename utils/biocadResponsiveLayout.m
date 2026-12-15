function biocadResponsiveLayout(action, app)
% Keep the legacy App Designer layout usable at any window size.
% Grid layouts created by utils remain in charge of their own children.
    if nargin < 1, action = 'install'; end
    if nargin < 2 || isempty(app) || ~isvalid(app.UIFigure), return, end
    switch lower(char(action))
        case 'install'
            app.UIFigure.Resize = 'on';
            app.UIFigure.AutoResizeChildren = 'off';
            state = captureTree(app.UIFigure);
            setappdata(app.UIFigure, 'BiocadResponsiveLayout', state);
            app.UIFigure.SizeChangedFcn = @(~,~) biocadResponsiveLayout('resize', app);
            biocadResponsiveLayout('resize', app);
        case 'deferredinstall'
            old = getappdata(app.UIFigure, 'BiocadResponsiveTimer');
            if ~isempty(old) && isvalid(old), stop(old); delete(old); end
            timerObj = timer('ExecutionMode', 'singleShot', 'StartDelay', 0.25, ...
                'TimerFcn', @(~,~) biocadResponsiveLayout('install', app));
            setappdata(app.UIFigure, 'BiocadResponsiveTimer', timerObj);
            start(timerObj);
        case 'resize'
            if ~isvalid(app.UIFigure), return, end
            state = getappdata(app.UIFigure, 'BiocadResponsiveLayout');
            if isempty(state), return, end
            root = app.UIFigure.Position;
            sx = max(root(3), 1) / state.rootSize(1);
            sy = max(root(4), 1) / state.rootSize(2);
            for k = 1:numel(state.items)
                item = state.items(k);
                if ~isvalid(item.handle) || ~isvalid(item.parent), continue, end
                parentPos = item.parent.Position;
                if numel(parentPos) < 4, continue, end
                px = max(parentPos(3), 1) / item.parentSize(1);
                py = max(parentPos(4), 1) / item.parentSize(2);
                p = item.position;
                p(1) = p(1) * px; p(2) = p(2) * py;
                p(3) = max(1, p(3) * px); p(4) = max(1, p(4) * py);
                try, item.handle.Position = p; catch, end
                if item.hasFont
                    try
                        item.handle.FontSize = max(8, item.fontSize * min(px, py));
                    catch
                    end
                end
            end
    end
end

function state = captureTree(root)
    state.rootSize = root.Position(3:4);
    state.items = struct('handle', {}, 'parent', {}, 'position', {}, ...
        'parentSize', {}, 'hasFont', {}, 'fontSize', {});
    state.items = walk(root, state.items);
end

function items = walk(parent, items)
    % A uigridlayout owns its children; resizing their Position would fight
    % the grid engine and is therefore deliberately skipped.
    if isa(parent, 'matlab.ui.container.GridLayout'), return, end
    try, children = parent.Children; catch, return, end
    for k = 1:numel(children)
        h = children(k);
        if ~isvalid(h), continue, end
        hasPosition = isprop(h, 'Position');
        if hasPosition
            try
                p = h.Position;
                if numel(p) == 4
                    hasFont = isprop(h, 'FontSize');
                    fontSize = 0;
                    if hasFont, fontSize = h.FontSize; end
                    items(end+1) = struct('handle', h, 'parent', parent, ...
                        'position', p, 'parentSize', parent.Position(3:4), ...
                        'hasFont', hasFont && isscalar(fontSize), 'fontSize', fontSize); %#ok<AGROW>
                end
            catch
            end
        end
        if ~isa(h, 'matlab.ui.container.GridLayout')
            items = walk(h, items);
        end
    end
end
