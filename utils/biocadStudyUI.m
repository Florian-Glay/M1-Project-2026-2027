function varargout = biocadStudyUI(action, app, varargin)
% Runtime controls are created in Study to preserve the original designer layout.
    switch action
        case 'init'
            hideResultToolbars(app);
            initControls(app);
            buildComparisonTab(app);
            if hasResultTabs(app)
                biocadSimulationUI('init', app);
                buildSimulationComparisonTab(app);
<<<<<<< HEAD
            end
=======
                buildValidationTab(app);
            end
            biocadProbeUI('init', app);   % version 2: Probe impedance tab
            biocadResponsiveLayout('install', app);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
        case 'selection'
            refreshLimit(app);
            spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
            info = getappdata(app.RunStudy, 'BiocadMPIInfo');
            if info.maximum < 1
                error('BIOCAD:MPIUnavailable', '%s', info.diagnostic);
            end
            % Preserve the standard MPI process selection.
            varargout{1} = min(info.maximum, max(1, round(spinner.Value)));
        case 'run'
            executeStudy(app, varargin{1});
        case 'workerSelection'
            initWorkerControls(app);
            refreshWorkerLimit(app);
            control=findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadMATLABWorkers');
            info=getappdata(app.RunStudy,'BiocadWorkerInfo');
            varargout{1}=min(info.maximum,max(1,round(control.Value)));
            if ~info.toolboxAvailable, varargout{1}=1; end
        otherwise
            error('BIOCAD:UnknownStudyAction', 'Unknown Study UI action.');
    end
end

function tf = hasResultTabs(app)
    names = {'SPICETab', 'FEMTab', 'ANATab'};
    tf = true;
    for k = 1:numel(names)
        if (isstruct(app) && ~isfield(app, names{k})) || ...
                (isobject(app) && ~isprop(app, names{k}))
            tf = false;
            return
        end
    end
end

function hideResultToolbars(app)
    % Reclaim the obsolete Save All Figures / FILE toolbar space.
    methods = {'SPICE', 'FEM', 'ANA'};
    for k = 1:numel(methods)
        panelName = ['ToolsPanel_Plot_' methods{k}];
        groupName = ['TabGroup_' methods{k}];
        if (isstruct(app) && isfield(app, panelName)) || ...
                (isobject(app) && isprop(app, panelName))
            panel = app.(panelName);
            group = app.(groupName);
            panel.Visible = 'off';
            position = group.Position;
            position(4) = panel.Position(2) + panel.Position(4) - position(2);
            group.Position = position;
        end
    end
end

function initControls(app)
    % Keep values used by assignAndRun, but remove technical fields from Study.
    setDefaultFrequencyDomain(app);
    hidden = {'StudynumberEditFieldLabel','StudynumberEditField', ...
        'TerminalnumberEditFieldLabel','TerminalnumberEditField'};
    for k = 1:numel(hidden)
        if (isstruct(app) && isfield(app, hidden{k})) || ...
                (isobject(app) && isprop(app, hidden{k}))
            app.(hidden{k}).Visible = 'off';
        end
    end
    initWorkerControls(app);
    if ~isempty(findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses'))
        return
    end
    selector = app.TransportLatticeListBox;
    selector.ItemsData = {};
    selector.Items = {'SPICE'};
    selector.Value = 'SPICE';
    selector.Multiselect = 'off';
    selector.Position = [26 94 220 25];
    selector.BackgroundColor = [0.94 0.94 0.94];
    selector.Tooltip = 'Xyce: certified reduced RC for 3D two-electrode studies; selected MPI process count applies to reduced and full circuits.';
    selector.ValueChangedFcn = [];
    app.StudiesListBox.Position = [264 65 150 54];
    uilabel(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadSpiceHint', ...
        'Text', '', 'WordWrap', 'on', 'FontSize', 11, ...
<<<<<<< HEAD
        'Position', [26 6 500 52]);
=======
        'Position', [26 6 260 52]);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    uilabel(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadOutputNameLabel', ...
        'Text', 'Output simulation name', 'FontWeight', 'bold', ...
        'Position', [300 10 145 22]);
    uieditfield(app.ToolsPanel_Plot_STUDY, 'text', 'Tag', 'BiocadOutputName', ...
        'Value', 'simulation', 'Position', [450 10 100 22], ...
        'Tooltip', 'Prefix used for the result folder and generated files.');
    uilabel(app.RunStudy, 'Tag', 'BiocadMPITitle', 'Text', 'Parallel processes (SPICE)', ...
        'FontWeight', 'bold', 'Position', [170 96 186 22]);
    uispinner(app.RunStudy, 'Tag', 'BiocadMPIProcesses', ...
        'Limits', [1 8], 'Step', 1, 'RoundFractionalValues', 'on', ...
        'Value', 8, 'Position', [170 66 86 25], ...
        'Tooltip', 'Xyce MPI processes for reduced and full circuits; independent of MATLAB workers.');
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
    refreshWorkerLimit(app);
end

function initWorkerControls(app)
    if ~isempty(findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadMATLABWorkers')), return; end
    delete(findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadWorkerLimitLabel'));
    delete(findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadWorkerTitle'));
    capacity=biocadWorkerCapacity();
    uilabel(app.ToolsPanel_Plot_STUDY,'Tag','BiocadWorkerTitle','Text','MATLAB workers','FontWeight','bold', ...
        'Position',[430 98 120 22]);
    uispinner(app.ToolsPanel_Plot_STUDY,'Tag','BiocadMATLABWorkers', ...
        'Limits',[1 max(2,capacity.maximum)],'Value',1, ...
        'Step',1,'RoundFractionalValues','on','Position',[430 70 95 25], ...
        'Tooltip','Frequency solves: half the total RAM, 4 GiB per worker. Independent of Xyce MPI.');
    uilabel(app.ToolsPanel_Plot_STUDY,'Tag','BiocadWorkerLimitLabel', ...
        'Text','','FontSize',10,'WordWrap','on','Position',[430 36 120 32]);

end

function refreshWorkerLimit(app)
    % Temporarily hide MATLAB parallel selection and reset stale UI values.
    for tag={'BiocadMATLABWorkers','BiocadWorkerTitle','BiocadWorkerLimitLabel'}
        set(findall(app.ToolsPanel_Plot_STUDY,'Tag',tag{1}),'Visible','off');
    end
    info=biocadWorkerCapacity();
    setappdata(app.RunStudy,'BiocadWorkerInfo',info);
    control=findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadMATLABWorkers');
    label=findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadWorkerLimitLabel');
    control.Value=1;
    old=control.Value;
    control.Limits=[1 max([2 old info.maximum])];
    control.Value=min(info.maximum,max(1,round(old)));
    control.Limits=[1 max(2,info.maximum)];
    control.Enable='off';
    label.Text=sprintf('Max %d | %.0f GiB RAM\nBudget %.0f GiB', ...
        info.maximum,info.totalGiB,info.budgetBytes/1024^3);
    if info.toolboxAvailable
        if info.maximum>1 && strcmp(app.RunButton.Enable,'on'), control.Enable='on'; end
    else
        control.Value=1; label.Text='Parallel Computing Toolbox unavailable';
    end
end

function setDefaultFrequencyDomain(app)
    % Frequency defaults used for a new BIOCAD session.
    setNumericDefault(app, 'minFrequencyEditField', 100);
    setDropDownDefault(app, 'minFrequencyUnitDropDown', 'Hz');
    setNumericDefault(app, 'intFrequencyEditField', 100);
    setDropDownDefault(app, 'intFrequencyUnitDropDown', 'kHz');
    setNumericDefault(app, 'maxFrequencyEditField', 1e4);
    setDropDownDefault(app, 'maxFrequencyUnitDropDown', 'MHz');
    setNumericDefault(app, 'PointsperdecadeEditField', 9);
end

function setNumericDefault(app, name, value)
    if hasAppField(app, name)
        app.(name).Value = value;
    end
end

function setDropDownDefault(app, name, value)
    if ~hasAppField(app, name), return; end
    control = app.(name);
    if any(string(control.ItemsData) == string(value))
        control.Value = value;
    elseif any(string(control.Items) == string(value))
        control.Value = value;
    end
end

function tf = hasAppField(app, name)
    tf = (isstruct(app) && isfield(app, name)) || ...
        (isobject(app) && isprop(app, name));
end

function refreshLimit(app)
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    label = findall(app.RunStudy, 'Tag', 'BiocadMPILimitLabel');
    hint = findall(app.STUDYTab, 'Tag', 'BiocadSpiceHint');
    hint.Text = 'Xyce processes can be selected below. MATLAB uses one worker.';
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

end

function executeStudy(app, nativeOnly)
    biocadClearStudyResults(app);
    startDir = pwd;
    timerTotal = tic;
    report = findall(app.STUDYTab, 'Tag', 'BiocadStudyReport');
    report.Visible = 'off';
    app.RunButton.Enable = 'off';
    app.PreviewallButton.Enable = 'off';
    biocadGeometryUI('busy', app, true);
<<<<<<< HEAD
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    spinner.Enable = 'off';
=======
    biocadElectrodeUI('busy', app, true);
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    spinner.Enable = 'off';
    workerControl=findall(app.ToolsPanel_Plot_STUDY,'Tag','BiocadMATLABWorkers');
    workerControl.Enable='off';
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    guard = onCleanup(@() restoreControls(app, startDir));
    loading = uiprogressdlg(app.UIFigure, 'Title', 'Computing', ...
        'Message', 'Running study...', 'Indeterminate', 'on');
    dialogGuard = onCleanup(@() closeProgress(loading));
    drawnow;
    try
        biocadProbeUI('apply', app);
        if nativeOnly
            nativeResult = runNativeTiC(app);
            biocadSimulationUI('studyComplete', app, nativeResult.resultFolder);
        else
            assignAndRun(app);
<<<<<<< HEAD
            lines = buildSummary(app, toc(timerTotal));
=======
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
            biocadSimulationUI('studyComplete', app, ...
                fullfile(app.settings.workingDir, app.lastResultFolderName));
        end
        try
<<<<<<< HEAD
=======
            if nativeOnly
                probeFolder=nativeResult.resultFolder;
            else
                probeFolder=fullfile(app.settings.workingDir, app.lastResultFolderName);
            end
            biocadProbeUI('studyComplete', app, probeFolder);
        catch MEprobe
            warning('BIOCAD:ProbeUI', '%s', MEprobe.message);
        end
        try
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
            biocadGeometryUI('preview', app);
        catch MEplot
            warning('BIOCAD:GeometryPreview', '%s', MEplot.message);
        end
        closeProgress(loading);
        % Both paths populate app.tlm, including native FEM timings for TiC.
        lines = buildSummary(app, toc(timerTotal));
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
    if isfield(v,'mpi_requested')
        detail='';
        if isfield(result.conf,'reducedCircuit') && result.conf.reducedCircuit
            detail=' (reduced circuit)';
        end
        lines{end+1,1}=sprintf('Xyce processes: %d requested, %d used%s', ...
            v.mpi_requested,v.mpi_processes,detail);
    end
    if isfield(result,'portModel') && isfield(result.portModel,'sweep')
        r=result.portModel; s=r.sweep;
        lines{end+1,1}=sprintf('MATLAB network solves: %.2f s / %d requested, %d workers used', ...
            s.solveSeconds,s.requested,s.workers);
        lines{end+1,1}=sprintf('MATLAB pool startup: %.2f s / sweep total: %.2f s',s.poolSeconds,s.totalSeconds);
        lines{end+1,1}=sprintf('Memory budget (50%% total RAM): %.2f GiB / reserved per worker: %.2f GiB', ...
            s.memoryBudgetBytes/1024^3,s.estimatedWorkerBytes/1024^3);
        lines{end+1,1}=s.reason;
        lines{end+1,1}=sprintf('RC reduction + verification: %.2f s',r.reductionSeconds);
        lines{end+1,1}=sprintf('Netlist + field export: %.2f s',v.rc_export_seconds);
    end
    if isfield(v, 'tlm_stages')
        s=v.tlm_stages;
        lines{end+1,1}=sprintf('Setup: materials %.2f s / connectivity %.2f s / assembly %.2f s / network preparation total %.2f s', ...
            s.materials,s.connectivity,s.assembly,s.netlist);
    end
    if isfield(v, 'xyce_execution')
        lines{end+1,1}=sprintf('Execution: %s (%d workers/processes)',v.xyce_execution,v.mpi_processes);
    end
    % Native FEM is solved before Compute, whose calcul flag then selects
    % SPICE + ANA only. Report the measured FEM time independently of it.
    if isfield(v, 'time_for_fem')
        lines{end+1,1} = sprintf('COMSOL FEM : %.2f s', v.time_for_fem);
        if isfield(v, 'fem_dof')
            lines{end+1,1} = sprintf('FEM degrees of freedom: %d', v.fem_dof);
        end
<<<<<<< HEAD
=======
    end
    if isfield(v, 'native_mesh_seconds')
        lines{end+1,1} = sprintf('COMSOL meshing: %.2f s', v.native_mesh_seconds);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
    biocadGeometryUI('busy', app, false);
<<<<<<< HEAD
=======
    biocadElectrodeUI('busy', app, false);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    app.RunButton.Enable = 'on';
    app.PreviewallButton.Enable = 'on';
    refreshWorkerLimit(app);
    spinner = findall(app.RunStudy, 'Tag', 'BiocadMPIProcesses');
    info = getappdata(app.RunStudy, 'BiocadMPIInfo');
    if info.maximum > 1
        spinner.Enable = 'on';
    else
        spinner.Enable = 'off';
    end
end

function closeProgress(dialog)
    if isvalid(dialog)
        close(dialog);
    end
end
