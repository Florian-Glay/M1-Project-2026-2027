function varargout = biocadStudyUI(action, app, varargin)
% Runtime controls are created in Study to preserve the original designer layout.
    switch action
        case 'init'
            initControls(app);
            buildComparisonTab(app);
        case 'refresh'
            refreshLimit(app);
        case 'profile'
            dropdown = findall(app.STUDYTab, 'Tag', 'BiocadSpiceProfile');
            varargout{1} = dropdown.Value;
        case 'selection'
            refreshLimit(app);
            spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
            info = getappdata(app.RunStudy, 'BiocadMPIInfo');
            if info.maximum < 1
                error('BIOCAD:MPIUnavailable', '%s', info.diagnostic);
            end
            profile = biocadSpiceProfile(struct('spiceProfile', biocadStudyUI('profile', app)));
            if profile.useMPI
                varargout{1} = min(info.maximum, max(1, round(spinner.Value)));
            else
                varargout{1} = 1;
            end
        case 'run'
            executeStudy(app, varargin{1});
        otherwise
            error('BIOCAD:UnknownStudyAction', 'Unknown Study UI action.');
    end
end

function initControls(app)
    % Keep values used by assignAndRun, but remove technical fields from Study.
    hidden = {'StudynumberEditFieldLabel','StudynumberEditField', ...
        'TerminalnumberEditFieldLabel','TerminalnumberEditField'};
    for k = 1:numel(hidden)
        if (isstruct(app) && isfield(app, hidden{k})) || ...
                (isobject(app) && isprop(app, hidden{k}))
            app.(hidden{k}).Visible = 'off';
        end
    end
    if ~isempty(findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses'))
        return
    end
    % Reuse the original SPICE box: both alternatives stay visible.
    selector = app.TransportLatticeListBox;
    selector.Items = {'SPICE', 'Xyce KLU Optimisation'};
    selector.ItemsData = {'standard', 'klu'};
    selector.Value = 'standard';
    selector.Multiselect = 'off';
    selector.Tag = 'BiocadSpiceProfile';
    selector.Position = [26 65 220 54];
    selector.BackgroundColor = [0.94 0.94 0.94];
    selector.Tooltip = 'Select one SPICE mode. Both use Xyce.';
    selector.ValueChangedFcn = @(~,~) biocadStudyUI('refresh', app);
    app.StudiesListBox.Position = [264 65 150 54];
    uilabel(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadSpiceHint', ...
        'Text', '', 'WordWrap', 'on', 'FontSize', 11, ...
        'Position', [26 6 500 52]);
    uilabel(app.RunStudy, 'Tag', 'BiocadMPITitle', 'Text', 'Parallel processes (SPICE)', ...
        'FontWeight', 'bold', 'Position', [170 96 186 22]);
    uispinner(app.RunStudy, 'Tag', 'BiocadMPIProcesses', ...
        'Limits', [1 8], 'Step', 1, 'RoundFractionalValues', 'on', ...
        'Value', 8, 'Position', [170 66 86 25], ...
        'Tooltip', 'Parallel processes for SPICE. More processes may not be faster.');
    uibutton(app.RunStudy, 'push', 'Tag', 'BiocadMPIRefresh', ...
        'Text', 'Refresh', 'Position', [266 66 83 25], ...
        'ButtonPushedFcn', @(~,~) biocadStudyUI('refresh', app));
    uilabel(app.RunStudy, 'Tag', 'BiocadMPILimitLabel', ...
        'Text', 'Detecting WSL...', 'FontSize', 11, ...
        'WordWrap', 'on', 'Position', [170 35 185 29]);
    uilabel(app.RunStudy, 'Tag', 'BiocadMPINote', 'Text', '90% of logical CPUs (not CPU load)', ...
        'FontSize', 10, 'FontColor', [0.35 0.39 0.45], ...
        'WordWrap', 'on', 'Position', [170 5 185 30]);

    report = uipanel(app.STUDYTab, 'Tag', 'BiocadStudyReport', ...
        'Position', [6 35 915 245], 'Visible', 'off', ...
        'BackgroundColor', [0.96 0.98 0.97]);
    uilabel(report, 'Tag', 'BiocadStudyReportTitle', ...
        'Text', 'Study completed', 'FontSize', 15, 'FontWeight', 'bold', ...
        'Position', [15 205 840 29]);
    uibutton(report, 'push', 'Text', char(215), ...
        'FontSize', 16, 'Tooltip', 'Dismiss study report', ...
        'Position', [873 207 30 28], ...
        'ButtonPushedFcn', @(~,~) set(report, 'Visible', 'off'));
    uitextarea(report, 'Tag', 'BiocadStudyReportBody', ...
        'Editable', 'off', 'FontSize', 12, ...
        'Position', [15 12 885 185], 'Value', {''});
    refreshLimit(app);
end

function refreshLimit(app)
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    label = findall(app.RunStudy, 'Tag', 'BiocadMPILimitLabel');
    profile = biocadSpiceProfile(struct('spiceProfile', biocadStudyUI('profile', app)));
    controls = findall(app.RunStudy, '-regexp', 'Tag', ...
        '^BiocadMPI(Processes|Refresh|Title|Note)$');
    hint = findall(app.STUDYTab, 'Tag', 'BiocadSpiceHint');
    if profile.useMPI
        set(controls, 'Visible', 'on');
        hint.Text = 'SPICE: adjustable parallel processing.';
    else
        set(controls, 'Visible', 'off');
        hint.Text = 'KLU: automatic single-process solver for RC circuits.';
    end
    oldValue = spinner.Value;
    [available, maximum, diagnostic] = biocadMPILimit();
    setappdata(app.RunStudy, 'BiocadMPIInfo', ...
        struct('available', available, 'maximum', maximum, 'diagnostic', diagnostic));
    if maximum < 1
        spinner.Enable = 'off';
        label.Text = 'WSL unavailable / no MPI capacity';
        label.Tooltip = diagnostic;
        label.FontColor = [0.65 0.15 0.10];
        return
    end
    % Widen temporarily before setting Value, so a reduced limit cannot
    % invalidate the previous value. The final limit is enforced by MATLAB.
    spinner.Limits = [1 max([spinner.Limits(2), maximum, oldValue])];
    spinner.Value = min(maximum, max(1, round(oldValue)));
    spinner.Limits = [1 max(2, maximum)];
    if maximum == 1 || strcmp(app.RunButton.Enable, 'off')
        spinner.Enable = 'off'; % one permitted choice or an active study
    else
        spinner.Enable = 'on';
    end
    label.Text = sprintf('Max: %d / %d logical CPUs', maximum, available);
    label.Tooltip = sprintf('floor(0.90 x %d) = %d MPI processes', available, maximum);
    label.FontColor = [0.16 0.35 0.23];
    if ~profile.useMPI
        spinner.Enable = 'off';
        label.Text = 'KLU: 1 process (automatic)';
    end
end

function executeStudy(app, nativeOnly)
    startDir = pwd;
    timerTotal = tic;
    report = findall(app.STUDYTab, 'Tag', 'BiocadStudyReport');
    report.Visible = 'off';
    app.RunButton.Enable = 'off';
    app.PreviewallButton.Enable = 'off';
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    refresh = findall(app.RunStudy, 'Tag', 'BiocadMPIRefresh');
    spinner.Enable = 'off';
    refresh.Enable = 'off';
    dropdown = findall(app.STUDYTab, 'Tag', 'BiocadSpiceProfile');
    dropdown.Enable = 'off';
    guard = onCleanup(@() restoreControls(app, startDir)); %#ok<NASGU>
    loading = uiprogressdlg(app.UIFigure, 'Title', 'Computing', ...
        'Message', 'Running study...', 'Indeterminate', 'on');
    dialogGuard = onCleanup(@() closeProgress(loading)); %#ok<NASGU>
    drawnow;
    try
        if nativeOnly
            runNativeTiC(app);
            lines = {sprintf('Total study time: %.2f s', toc(timerTotal)); ...
                'Native COMSOL FEM study. Xyce / MPI not used.'; ...
                ['Output folder: ' char(app.settings.workingDir)]};
        else
            assignAndRun(app);
            % Keep the original result previews.
            cla(app.UIAxesGeometry_GEOMESResult);
            try
                mphgeom(app.loadedModel.model, 'geom1', 'facemode', 'off', ...
                    'parent', app.UIAxesGeometry_GEOMESResult);
            catch MEplot
                warning('BIOCAD:GeometryPreview', '%s', MEplot.message);
            end
            cla(app.UIAxesMesh_GEOMESResult);
            try
                mphmesh(app.loadedModel.model, app.tlm.conf.mesh_label, ...
                    'Facealpha', 0.4, 'parent', app.UIAxesMesh_GEOMESResult);
                axis(app.UIAxesMesh_GEOMESResult, 'equal', 'tight');
                view(app.UIAxesMesh_GEOMESResult, 3);
            catch MEplot
                warning('BIOCAD:MeshPreview', '%s', MEplot.message);
            end
            lines = buildSummary(app, toc(timerTotal));
        end
        closeProgress(loading);
        showReport(app, true, lines);
    catch ME
        closeProgress(loading);
        disp(getReport(ME, 'extended', 'hyperlinks', 'off'));
        if isvalid(app) && isvalid(app.UIFigure)
            showReport(app, false, {sprintf('Elapsed time: %.2f s', toc(timerTotal)); ...
                'Simulation failed. See the MATLAB console.'; ME.message});
        end
    end
end

function lines = buildSummary(app, elapsed)
    result = app.tlm;
    v = result.var;
    lines = {sprintf('Xyce completed in %.2f seconds.', v.xyce_seconds); ...
        sprintf('Processes used: %d / MPI limit: %d / logical CPUs: %d', ...
            v.mpi_processes, v.mpi_maximum, v.mpi_available); ...
        sprintf('TLM (setup + solver): %.2f s', v.time_for_tlm)};
    if isfield(v, 'spice_profile')
        lines = [{['SPICE : ' v.spice_profile]}; lines];
    end
    if ismember(result.conf.calcul, [1 2]) && isfield(v, 'time_for_fem')
        lines{end+1,1} = sprintf('COMSOL FEM : %.2f s', v.time_for_fem);
    end
    if ismember(result.conf.calcul, [2 3]) && result.conf.Cell <= 1 && isfield(v, 'time_for_ana')
        lines{end+1,1} = sprintf('Analytical method: %.2f s', v.time_for_ana);
    end
    lines{end+1,1} = sprintf('Total time (including postprocessing): %.2f s', elapsed);
    if isfield(result, 'sol') && isfield(result.sol, 'spi') && ~isempty(result.sol.spi)
        lines{end+1,1} = sprintf('TLM frequency points: %d', size(result.sol.spi, 1));
    end
    if isfield(v, 'study_mesh_nodes') && isfield(v, 'study_mesh_elements')
        lines{end+1,1} = sprintf('Mesh: %d nodes / %d elements', ...
            v.study_mesh_nodes, v.study_mesh_elements);
    end
    lines{end+1,1} = ['Results: ' char(fullfile(app.settings.workingDir, app.lastResultFolderName))];
end

function showReport(app, success, lines)
    report = findall(app.STUDYTab, 'Tag', 'BiocadStudyReport');
    titleLabel = findall(report, 'Tag', 'BiocadStudyReportTitle');
    body = findall(report, 'Tag', 'BiocadStudyReportBody');
    if success
        report.BackgroundColor = [0.93 0.97 0.94];
        titleLabel.Text = 'Study completed successfully';
        titleLabel.FontColor = [0.12 0.38 0.23];
    else
        report.BackgroundColor = [0.99 0.94 0.93];
        titleLabel.Text = 'Study failed';
        titleLabel.FontColor = [0.65 0.15 0.10];
    end
    body.Value = lines(:);
    report.Visible = 'on';
    app.MainTabGroup.SelectedTab = app.STUDYTab;
end

function restoreControls(app, startDir)
    if isfolder(startDir)
        cd(startDir);
    end
    if ~isvalid(app) || ~isvalid(app.UIFigure)
        return
    end
    app.RunButton.Enable = 'on';
    app.PreviewallButton.Enable = 'on';
    refresh = findall(app.RunStudy, 'Tag', 'BiocadMPIRefresh');
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    refresh.Enable = 'on';
    dropdown = findall(app.STUDYTab, 'Tag', 'BiocadSpiceProfile');
    dropdown.Enable = 'on';
    info = getappdata(app.RunStudy, 'BiocadMPIInfo');
    if info.maximum > 1
        spinner.Enable = 'on';
    else
        spinner.Enable = 'off';
    end
    if strcmp(dropdown.Value, 'klu'), spinner.Enable = 'off'; end
end

function closeProgress(dialog)
    if isvalid(dialog)
        close(dialog);
    end
end
