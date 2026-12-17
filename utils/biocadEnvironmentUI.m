
function status = biocadEnvironmentUI(app)

    %% Check the environment

    status = biocadCheckEnvironment();

    %% Remove the previous panel

    oldPanel = findall(app.BiocadTab, ...
        'Tag', 'BiocadEnvironmentPanel');

    delete(oldPanel);

    %% Create the environment panel

    panel = uipanel(app.BiocadTab, ...
        'Tag', 'BiocadEnvironmentPanel', ...
        'Title', 'Environment status', ...
        'FontWeight', 'bold', ...
        'FontSize', 13, ...
        'Position', [193 100 588 130], ...
        'BackgroundColor', [0.97 0.97 0.97]);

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
        'Text', xyceText, ...
        'FontColor', xyceColor, ...
        'FontWeight', 'bold', ...
        'Position', [15 45 440 24], ...
        'Tooltip', status.xyceMessage);

    %% Refresh button

    uibutton(panel, ...
        'Text', 'Refresh', ...
        'Position', [470 75 100 24], ...
        'ButtonPushedFcn', ...
        @(~,~) biocadEnvironmentUI(app));

    %% Details button

    uibutton(panel, ...
        'Text', 'Details', ...
        'Position', [470 45 100 24], ...
        'ButtonPushedFcn', ...
        @(~,~) showDetails(app, status));

    %% Global status

    if status.ready

        message = 'Environment ready for simulation.';
        messageColor = green;

    else

        message = 'Configuration error. Click Details.';
        messageColor = red;

    end

    uilabel(panel, ...
        'Text', message, ...
        'FontColor', messageColor, ...
        'Position', [15 8 440 25]);

    %% Save status for later use

    setappdata(app.UIFigure, ...
        'BiocadEnvironmentStatus', status);

    % The Simulation initializer selects its parent tab while constructing
    % the result views. Once startup is complete, return to the BIOCAD home
    % tab and remember that this has already been done. Later environment
    % refreshes must not interrupt the user's current tab.
    if isempty(getappdata(app.UIFigure, 'BiocadInitialTabSelected')) && ...
            isprop(app, 'MainTabGroup') && isprop(app, 'BiocadTab') && ...
            isvalid(app.MainTabGroup) && isvalid(app.BiocadTab)
        app.MainTabGroup.SelectedTab = app.BiocadTab;
        setappdata(app.UIFigure, 'BiocadInitialTabSelected', true);
    end

end


function showDetails(app, status)

    message = sprintf( ...
        'COMSOL:\n%s\n\nXYCE:\n%s', ...
        status.comsolMessage, ...
        status.xyceMessage);

    if status.ready
        icon = 'success';
    else
        icon = 'error';
    end

    uialert(app.UIFigure, message, ...
        'Environment diagnostics', ...
        'Icon', icon);

end
