function biocadResizableWindow(app)
%BIOCADRESIZABLEWINDOW  Let the BIOCAD window be resized and maximized.

    fig = app.UIFigure;
    if isappdata(fig, 'BiocadResizable')
        return
    end
    fig.AutoResizeChildren = 'off';
    state.figSize = fig.Position(3:4);
    state.previous = fig.SizeChangedFcn;
    setappdata(fig, 'BiocadResizable', state);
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
    current = fig.Position(3:4);
    d = current - state.figSize;
    if all(d == 0)
        return
    end
    tg = app.MainTabGroup;
    for t = reshape(tg.Children, 1, [])
        try
            t.AutoResizeChildren = 'off';
        catch
        end
    end
    bottom = tg.Position(2);
    newTab = max(tg.Position(3:4) + d, [200 200]);
    dTab = newTab - tg.Position(3:4);
    tg.Position(3:4) = newTab;

    for c = reshape(fig.Children, 1, [])
        if c == tg || ~isprop(c, 'Position'), continue, end
        try
            if c.Position(2) < bottom
                c.Position(1) = c.Position(1) + dTab(1) / 2;
            else
                c.Position(2) = c.Position(2) + dTab(2);
            end
        catch
        end
    end

    for t = reshape(tg.Children, 1, [])
        for c = reshape(t.Children, 1, [])
            if isa(c, 'matlab.ui.container.GridLayout'), continue, end
            if isa(c, 'matlab.ui.container.TabGroup') && ...
                    strcmp(c.Tag, 'BiocadSimulationTabGroup')
                stretchGroup(c, dTab, tg.Position(3));
                continue
            end
            try
                c.Position(2) = c.Position(2) + dTab(2);
            catch
            end
        end
    end
    try
        biocadSimulationUI('layout', app);
    catch
    end
    state.figSize = current;
    setappdata(fig, 'BiocadResizable', state);
end

function stretchGroup(group, dTab, tabGroupWidth)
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
