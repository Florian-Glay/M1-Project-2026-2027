function biocadResizableWindow(app)
%BIOCADRESIZABLEWINDOW  Let the BIOCAD window be resized and maximized.
%
%   The tab group follows the window size. Tabs built with grid layouts
%   (Parametric sweep, ...) stretch to fill the space; tabs with fixed
%   pixel positions keep their layout, anchored at the top-left corner.
%   The views of the Simulation tab (SPICE, FEM, ANA, Comparison, Compare
%   simulations, Probe impedance) grow with the window the same way.
%   Labels under the tab group (copyright) stay at the bottom, centred.

    fig = app.UIFigure;
    if isappdata(fig, 'BiocadResizable')
        return
    end
    fig.AutoResizeChildren = 'off';
    state.figSize = fig.Position(3:4);
    state.previous = fig.SizeChangedFcn;     % keep any existing callback
    setappdata(fig, 'BiocadResizable', state);
    % Width of the Simulation views relative to the main tab group.
    group = findall(app.MainTabGroup, 'Type', 'uitabgroup', ...
        'Tag', 'BiocadSimulationTabGroup');
    if ~isempty(group)
        setappdata(group(1), 'BiocadWidthOffset', ...
            group(1).Position(3) - app.MainTabGroup.Position(3));
    end
    fig.SizeChangedFcn = @(src, event) onResize(app, src, event);
    fig.Resize = 'on';
end

function onResize(app, src, event)
    fig = app.UIFigure;
    state = getappdata(fig, 'BiocadResizable');
    if isa(state.previous, 'function_handle')
        try
            state.previous(src, event);
        catch
        end
    end
    % Size read once: a window still growing while this callback runs gets
    % the rest of the change in the next call.
    current = fig.Position(3:4);
    d = current - state.figSize;
    if all(d == 0)
        return
    end
    tg = app.MainTabGroup;
    for t = reshape(tg.Children, 1, [])
        try
            t.AutoResizeChildren = 'off';   % keep each tab's own layout
        catch
        end
    end
    bottom = tg.Position(2);
    newTab = max(tg.Position(3:4) + d, [200 200]);
    dTab = newTab - tg.Position(3:4);
    tg.Position(3:4) = newTab;

    % Other components of the window.
    for c = reshape(fig.Children, 1, [])
        if c == tg || ~isprop(c, 'Position'), continue, end
        try
            if c.Position(2) < bottom          % under the tab group: stay at the bottom
                c.Position(1) = c.Position(1) + dTab(1) / 2;
            else                                % above or beside it: follow the top
                c.Position(2) = c.Position(2) + dTab(2);
            end
        catch
        end
    end

    % Fixed-position tab contents: keep them anchored at the top-left.
    for t = reshape(tg.Children, 1, [])
        for c = reshape(t.Children, 1, [])
            if isa(c, 'matlab.ui.container.GridLayout'), continue, end
            if isa(c, 'matlab.ui.container.TabGroup') && ...
                    strcmp(c.Tag, 'BiocadSimulationTabGroup')
                stretchGroup(c, dTab, tg.Position(3));   % Simulation views grow too
                continue
            end
            try
                c.Position(2) = c.Position(2) + dTab(2);
            catch
            end
        end
    end
    try
        biocadSimulationUI('layout', app);  % folder header shown or hidden
    catch
    end
    state.figSize = current;
    setappdata(fig, 'BiocadResizable', state);
end

function stretchGroup(group, dTab, tabGroupWidth)
% Grow a nested tab group with the window. Grid-layout views fill it;
% fixed-position views stay anchored at the top-left. The width is set
% from the main tab group (not by adding steps), so it cannot drift while
% Windows reports intermediate sizes; biocadSimulationUI('layout') then
% sets the height from the folder header.
    for s = reshape(group.Children, 1, [])
        try
            s.AutoResizeChildren = 'off';
        catch
        end
    end
    if ~isappdata(group, 'BiocadWidthOffset')
        setappdata(group, 'BiocadWidthOffset', ...
            group.Position(3) - (tabGroupWidth - dTab(1)));
    end
    group.Position(3) = max(50, tabGroupWidth + getappdata(group, 'BiocadWidthOffset'));
    group.Position(4) = max(50, group.Position(4) + dTab(2));
    for s = reshape(group.Children, 1, [])
        for c = reshape(s.Children, 1, [])
            if isa(c, 'matlab.ui.container.GridLayout'), continue, end
            try
                c.Position(2) = c.Position(2) + dTab(2);
            catch
            end
        end
    end
end
