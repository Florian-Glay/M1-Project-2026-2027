
function status = biocadEnvironmentUI(app)

    %% Check the environment

    status = biocadCheckEnvironment();

    %% Remove the previous panel

    oldPanel = findall(app.BiocadTab, ...
        'Tag', 'BiocadEnvironmentPanel');

    % Refresh in place when possible.  Recreating the panel from inside the
    % Refresh button callback deletes the very object that is executing the
    % callback and can make the button appear unresponsive.
    if ~isempty(oldPanel) && canUpdateEnvironmentPanel(oldPanel(1))
        updateEnvironmentPanel(oldPanel(1), status);
        setappdata(app.UIFigure, 'BiocadEnvironmentStatus', status);
        try
            biocadResponsiveLayout('environment', app);
        catch
        end
        selectInitialHomeTab(app);
        return
    end

    delete(oldPanel);

    %% Create the environment panel

    panel = uipanel(app.BiocadTab, ...
        'Tag', 'BiocadEnvironmentPanel', ...
        'Title', 'Environment status', ...
        'FontWeight', 'bold', ...
        'FontSize', 13, ...
        'Position', [193 100 588 130], ...
        'BackgroundColor', [0.97 0.97 0.97]);
    % This panel is recreated by every Refresh after the responsive manager
    % has already captured the application tree.  Disable native child
    % resizing immediately; the responsive manager will place it explicitly.
    if isprop(panel, 'AutoResizeChildren')
        panel.AutoResizeChildren = 'off';
    end

    %% Status colors

    green = [0.10 0.55 0.25];
    red   = [0.80 0.15 0.15];

    %% COMSOL status

    if status.comsol
        comsolText = 'COMSOL LiveLink: Connected';
        comsolColor = green;
    else
        comsolText = 'COMSOL LiveLink: Disconnected';
        comsolColor = red;
    end

    uilabel(panel, ...
        'Tag', 'BiocadEnvironmentComsol', ...
        'Text', comsolText, ...
        'FontColor', comsolColor, ...
        'FontWeight', 'bold', ...
        'Position', [15 75 440 24], ...
        'Tooltip', status.comsolMessage);

    %% Xyce status

    if status.xyce
        xyceText = 'Xyce MPI: Available';
        xyceColor = green;
    else
        xyceText = 'Xyce MPI: Unavailable';
        xyceColor = red;
    end

    uilabel(panel, ...
        'Tag', 'BiocadEnvironmentXyce', ...
        'Text', xyceText, ...
        'FontColor', xyceColor, ...
        'FontWeight', 'bold', ...
        'Position', [15 45 440 24], ...
        'Tooltip', status.xyceMessage);

    %% Refresh button

    uibutton(panel, ...
        'Tag', 'BiocadEnvironmentRefresh', ...
        'Text', 'Refresh', ...
        'Position', [470 75 100 24], ...
        'ButtonPushedFcn', ...
        @(~,~) refreshEnvironment(app));

    %% Details button

    uibutton(panel, ...
        'Tag', 'BiocadEnvironmentDetails', ...
        'Text', 'Details', ...
        'Position', [470 45 100 24], ...
        'ButtonPushedFcn', @(~,~) showDetails(app));

    %% Global status

    if status.ready

        message = 'Environment ready for simulation.';
        messageColor = green;

    else

        message = 'Configuration error. Click Details.';
        messageColor = red;

    end

    uilabel(panel, ...
        'Tag', 'BiocadEnvironmentMessage', ...
        'Text', message, ...
        'FontColor', messageColor, ...
        'Position', [15 8 440 25]);

    %% Save status for later use

    setappdata(app.UIFigure, ...
        'BiocadEnvironmentStatus', status);

    % Apply the home-page layout now, rather than waiting for the next
    % window resize.  Otherwise a refreshed panel can remain off-screen and
    % its Refresh/Details buttons appear to be missing.
    try
        biocadResponsiveLayout('environment', app);
    catch
    end

    selectInitialHomeTab(app);

end

function refreshEnvironment(app)
    % Show immediate feedback because the WSL/MPI checks are synchronous.
    panel = findall(app.BiocadTab, 'Tag', 'BiocadEnvironmentPanel');
    refreshButton = findall(panel, 'Tag', 'BiocadEnvironmentRefresh');
    messageLabel = findall(panel, 'Tag', 'BiocadEnvironmentMessage');
    try
        if ~isempty(refreshButton), refreshButton(1).Enable = 'off'; end
        if ~isempty(messageLabel)
            messageLabel(1).Text = 'Checking environment...';
            drawnow;
        end
        biocadEnvironmentUI(app);
    catch ME
        % Keep the application usable and expose callback errors to the user.
        if ~isempty(messageLabel) && isvalid(messageLabel(1))
            messageLabel(1).Text = 'Environment check failed. Click Details.';
            messageLabel(1).FontColor = [0.80 0.15 0.15];
        end
        try
            uialert(app.UIFigure, ME.message, ...
                'Environment diagnostics error', 'Icon', 'error');
        catch
            warning('BIOCAD:EnvironmentRefresh', '%s', ME.message);
        end
    end
    % The panel may have been rebuilt, so find the current button again.
    panel = findall(app.BiocadTab, 'Tag', 'BiocadEnvironmentPanel');
    refreshButton = findall(panel, 'Tag', 'BiocadEnvironmentRefresh');
    if ~isempty(refreshButton) && isvalid(refreshButton(1))
        refreshButton(1).Enable = 'on';
    end
end

function showDetails(app)
    status = getappdata(app.UIFigure, 'BiocadEnvironmentStatus');
    if isempty(status)
        status = biocadCheckEnvironment();
        setappdata(app.UIFigure, 'BiocadEnvironmentStatus', status);
    end

    message = sprintf( ...
        'COMSOL:\n%s\n\nXYCE:\n%s', ...
        status.comsolMessage, ...
        status.xyceMessage);

    if status.ready
        icon = 'success';
    else
        icon = 'error';
    end

    try
        uialert(app.UIFigure, message, ...
            'Environment diagnostics', 'Icon', icon);
    catch ME
        % Keep Details usable on MATLAB releases where uialert is not
        % available for the current UIFigure implementation.
        details = uifigure('Name', 'Environment diagnostics', ...
            'Position', [100 100 620 260]);
        uilabel(details, 'Position', [20 55 580 180], ...
            'Text', message, 'WordWrap', 'on', ...
            'VerticalAlignment', 'top');
        uibutton(details, 'Text', 'Close', ...
            'Position', [520 15 80 28], ...
            'ButtonPushedFcn', @(~,~) delete(details));
        warning('BIOCAD:EnvironmentDetails', ...
            'uialert failed (%s); opened a fallback details window.', ME.message);
    end

end

function tf = canUpdateEnvironmentPanel(panel)
    tf = false;
    try
        tf = isvalid(panel) && ...
            ~isempty(findall(panel, 'Tag', 'BiocadEnvironmentComsol')) && ...
            ~isempty(findall(panel, 'Tag', 'BiocadEnvironmentXyce')) && ...
            ~isempty(findall(panel, 'Tag', 'BiocadEnvironmentMessage')) && ...
            ~isempty(findall(panel, 'Tag', 'BiocadEnvironmentRefresh')) && ...
            ~isempty(findall(panel, 'Tag', 'BiocadEnvironmentDetails'));
    catch
    end
end

function updateEnvironmentPanel(panel, status)
    green = [0.10 0.55 0.25];
    red = [0.80 0.15 0.15];
    if status.comsol
        comsolText = 'COMSOL LiveLink: Connected'; comsolColor = green;
    else
        comsolText = 'COMSOL LiveLink: Disconnected'; comsolColor = red;
    end
    if status.xyce
        xyceText = 'Xyce MPI: Available'; xyceColor = green;
    else
        xyceText = 'Xyce MPI: Unavailable'; xyceColor = red;
    end
    if status.ready
        message = 'Environment ready for simulation.'; messageColor = green;
    else
        message = 'Configuration error. Click Details.'; messageColor = red;
    end
    comsol = findall(panel, 'Tag', 'BiocadEnvironmentComsol');
    xyce = findall(panel, 'Tag', 'BiocadEnvironmentXyce');
    globalMessage = findall(panel, 'Tag', 'BiocadEnvironmentMessage');
    if ~isempty(comsol), comsol.Text = comsolText; comsol.FontColor = comsolColor; end
    if ~isempty(xyce), xyce.Text = xyceText; xyce.FontColor = xyceColor; end
    if ~isempty(globalMessage), globalMessage.Text = message; globalMessage.FontColor = messageColor; end
    if ~isempty(comsol), comsol.Tooltip = status.comsolMessage; end
    if ~isempty(xyce), xyce.Tooltip = status.xyceMessage; end
end

function selectInitialHomeTab(app)
    % The Simulation initializer selects its parent tab while constructing
    % result views. Return to Home only once during startup.
    try
        if isempty(getappdata(app.UIFigure, 'BiocadInitialTabSelected')) && ...
                isprop(app, 'MainTabGroup') && isprop(app, 'BiocadTab') && ...
                isvalid(app.MainTabGroup) && isvalid(app.BiocadTab)
            app.MainTabGroup.SelectedTab = app.BiocadTab;
            setappdata(app.UIFigure, 'BiocadInitialTabSelected', true);
        end
    catch
    end
end
