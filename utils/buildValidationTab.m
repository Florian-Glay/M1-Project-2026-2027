function varargout = buildValidationTab(app, action, varargin)
%BUILDVALIDATIONTAB  "Validation" tab: run a predefined test case and compare.
%   buildValidationTab(app)                    builds the tab (once)
%   buildValidationTab(app,'select',id,mesh)   picks a case (and mesh name)
%   buildValidationTab(app,'show')             shows the saved reference run
%   buildValidationTab(app,'run')              runs the selected case
%   buildValidationTab(app,'open')             "Open in the Simulation tab" button
%   buildValidationTab(app,'compare')          "Compare with the saved run" button
%   r = buildValidationTab(app,'result')       last result struct (tests)
%
%   The cases are listed in biocadValidationCases.m. The user picks one and
%   clicks Run: BIOCAD loads the case model, applies its settings (mesh,
%   frequencies, voltage, methods) and runs ANA, FEM and SPICE, then shows
%   the errors against the reference method and the gap to the saved
%   reference run. No COMSOL file has to be loaded by hand.
%   Built with plain uigridlayout/uipanel calls so it runs on R2024a.

    if nargin >= 2 && ~strcmp(action, 'init')
        tab = findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadValidationTab');
        if isempty(tab)
            error('BIOCAD:ValidationTab', 'The Validation tab is not built.');
        end
        api = getappdata(tab(1), 'BiocadValidationApi');
        [varargout{1:nargout}] = api.(action)(varargin{:});
        return
    end
    if ~isempty(findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadValidationTab'))
        return
    end

    root = biocadRoot(app);
    cases = biocadValidationCases(root);
    state = struct('result', [], 'runDir', '', 'savedDir', '');

    tab = uitab(app.MainTabGroup, 'Title', 'Validation', 'Tag', 'BiocadValidationTab');
    layout = uigridlayout(tab, [1 2]);
    layout.ColumnWidth = {300, '1x'};

    left = uipanel(layout, 'Title', 'Test case', 'BorderType', 'line');
    left.Layout.Row = 1; left.Layout.Column = 1;
    g = uigridlayout(left, [14 1]);
    g.RowHeight = {22, 22, 170, 22, 22, 22, 22, 22, 22, 30, 30, 30, 30, '1x'};
    g.RowSpacing = 6;
    g.Scrollable = 'on';

    uilabel(g, 'Text', 'Predefined case', 'FontWeight', 'bold');
    caseDrop = uidropdown(g, 'Items', {cases.title}, 'ItemsData', 1:numel(cases), ...
        'ValueChangedFcn', @(~, ~) caseChanged());
    descr = uitextarea(g, 'Editable', 'off', 'WordWrap', 'on');
    uilabel(g, 'Text', 'Mesh', 'FontWeight', 'bold');
    meshDrop = uidropdown(g, 'Items', {'-'}, 'ValueChangedFcn', @(~, ~) meshChanged());
    uilabel(g, 'Text', 'Methods', 'FontWeight', 'bold');
    boxes = uigridlayout(g, [1 3]);
    boxes.Padding = [0 0 0 0];
    chkSPICE = uicheckbox(boxes, 'Text', 'SPICE', 'Value', true, 'Enable', 'off', ...
        'Tooltip', 'SPICE always runs: it is the tool being validated.');
    chkFEM = uicheckbox(boxes, 'Text', 'FEM', 'Value', true);
    chkANA = uicheckbox(boxes, 'Text', 'ANA', 'Value', true);
    uilabel(g, 'Text', 'Top plot', 'FontWeight', 'bold');
    viewDrop = uidropdown(g, 'Items', {'Bode: |Z| (dB re 1 ohm)', 'Nyquist: -Im(Z) vs Re(Z)'}, ...
        'ItemsData', {'bode', 'nyquist'}, 'ValueChangedFcn', @(~, ~) redraw());
    runBtn = uibutton(g, 'Text', 'Run this case', 'FontWeight', 'bold', ...
        'ButtonPushedFcn', @(~, ~) runCase());
    showBtn = uibutton(g, 'Text', 'Show the saved reference run', ...
        'ButtonPushedFcn', @(~, ~) showSaved());
    openBtn = uibutton(g, 'Text', 'Open in the Simulation tab', 'Enable', 'off', ...
        'ButtonPushedFcn', @(~, ~) openSimulation());
    twoBtn = uibutton(g, 'Text', 'Compare with the saved run', 'Enable', 'off', ...
        'ButtonPushedFcn', @(~, ~) openTwo());
    status = uilabel(g, 'Text', 'Pick a case, then Run (or show the saved run).', ...
        'WordWrap', 'on', 'VerticalAlignment', 'top');

    right = uigridlayout(layout, [4 1]);
    right.Layout.Row = 1; right.Layout.Column = 2;
    right.RowHeight = {'1x', '1x', '1x', 150};
    ax.Mag = uiaxes(right);
    ax.Phase = uiaxes(right);
    ax.Err = uiaxes(right);
    summary = uitextarea(right, 'Editable', 'off', 'WordWrap', 'on', ...
        'FontName', 'Consolas');
    for h = [ax.Mag, ax.Phase, ax.Err]
        h.Toolbar.Visible = 'off';
        box(h, 'on'); grid(h, 'on');
    end
    title(ax.Mag, 'Pick a case');

    api = struct('select', @apiSelect, 'show', @showSaved, 'run', @runCase, ...
        'open', @openSimulation, 'compare', @openTwo, ...
        'result', @getResult);
    setappdata(tab, 'BiocadValidationApi', api);
    caseChanged();

    % ----------------------------------------------------------------------
    function r = getResult()
        r = state.result;
    end

    function c = current()
        c = cases(caseDrop.Value);
    end

    function k = meshIndex()
        k = find(strcmp(current().meshes, meshDrop.Value), 1);
    end

    function caseChanged()
        c = current();
        meshDrop.Items = c.meshes;
        meshDrop.Value = c.meshes{1};
        lines = c.description;
        if isempty(c.threshold)
            lines{end+1} = sprintf('Reference method: %s (no pass/fail limit).', c.reference);
        else
            lines{end+1} = sprintf('Reference method: %s, limit %g %%.', c.reference, c.threshold);
        end
        descr.Value = lines;
        isTic = strcmp(c.kind, 'tic');
        chkANA.Enable = onOff(~isTic); chkANA.Value = ~isTic;
        chkFEM.Enable = onOff(~isTic); chkFEM.Value = true;
        meshChanged();
    end

    function meshChanged()
        state.savedDir = fullfile(root, current().saved{meshIndex()});
        if hasResults(state.savedDir)
            showBtn.Enable = 'on';
            status.Text = sprintf('Saved run: %s', relPath(state.savedDir));
        else
            showBtn.Enable = 'off';
            status.Text = 'No saved run for this mesh yet: click Run.';
        end
    end

    function apiSelect(id, mesh)
        k = find(strcmp({cases.id}, id), 1);
        if isempty(k), error('BIOCAD:ValidationCase', 'Unknown case %s.', id); end
        caseDrop.Value = k;
        caseChanged();
        if nargin > 1 && ~isempty(mesh)
            meshDrop.Value = mesh;
            meshChanged();
        end
    end

    function showSaved()
        if ~hasResults(state.savedDir), return, end
        state.runDir = '';
        compare(state.savedDir, '');
    end

    function runCase()
        c = current();
        k = meshIndex();
        stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
        name = sprintf('Validation_%s_%s_%s', c.id, lower(strrep(c.meshes{k}, ' ', '_')), stamp);
        busy(true);
        cleanup = onCleanup(@() busy(false));
        status.Text = sprintf('Running %s, %s mesh...', c.title, c.meshes{k});
        drawnow;
        try
            if strcmp(c.kind, 'tic')
                runDir = runTiC(c, k, name);
            else
                runDir = runStudy(c, k, name);
            end
        catch ME
            disp(getReport(ME, 'extended', 'hyperlinks', 'off'));
            status.Text = ['The run failed: ' ME.message];
            uialert(app.UIFigure, ME.message, 'Validation run failed');
            return
        end
        state.runDir = runDir;
        compare(runDir, state.savedDir);
    end

    function runDir = runStudy(c, k, name)
        file = fullfile(root, c.model);
        model = mphload(file);
        app.loadedModel.model = model;
        [~, n, e] = fileparts(file);
        app.loadedModel.filename = [n e];
        app.loadedModel.path = file;
        app.settings.dimensions = 3;
        app.settings.probes = countElectrodes(model);
        if ~isfield(app.settings, 'workingDir') || isempty(app.settings.workingDir) || ...
                ~isfolder(app.settings.workingDir)
            app.settings.workingDir = fullfile(root, 'simulation');
        end
        app.settings.srcDir = root;
        biocadElectrodeUI('refresh', app);
        biocadMaterialUI('refresh', app);
        biocadGeometryUI('refresh', app);
        biocadGeometryUI('density', app, c.density(k));
        app.minFrequencyEditField.Value = c.freq(1); app.minFrequencyUnitDropDown.Value = 'Hz';
        app.maxFrequencyEditField.Value = c.freq(2); app.maxFrequencyUnitDropDown.Value = 'Hz';
        frequencies=10.^(log10(c.freq(1))+(0:floor(c.pointsPerDecade*log10(c.freq(2)/c.freq(1))))/c.pointsPerDecade);
        app.intFrequencyEditField.Value = frequencies(ceil(numel(frequencies)/2));
        app.intFrequencyUnitDropDown.Value = 'Hz';
        app.PointsperdecadeEditField.Value = c.pointsPerDecade;
        app.VoltageDropEditField.Value = c.voltage_mV; app.VoltageUnitDropDown.Value = 'mV';
        studies = {};
        if chkFEM.Value, studies{end+1} = 'Finite Elements'; end
        if chkANA.Value, studies{end+1} = 'Analytical'; end
        app.StudiesListBox.Value = studies;
        global tlm;
        tlm.conf.validationFourPoint=strcmp(c.id,'case3');
        measurementGuard=onCleanup(@clearValidationMeasurement);
        field = findall(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadOutputName');
        field(1).Value = name;
        app.lastResultFolderName = '';
        here = pwd;
        back = onCleanup(@() cd(here));
        biocadStudyUI('run', app, false);
        if isempty(char(app.lastResultFolderName))
            error('BIOCAD:ValidationRun', 'The study failed: see the MATLAB console.');
        end
        runDir = fullfile(app.settings.workingDir, char(app.lastResultFolderName));
        app.MainTabGroup.SelectedTab = tab;
    end

    function runDir = runTiC(c, k, name)
        addpath(fullfile(root, 'tests', 'validation'));
        outRoot = fullfile(char(app.settings.workingDir), name);
        cfg = '2pt';
        if strcmp(c.id, 'tic4'), cfg = '4pt'; end
        S = run_tic_crosscheck({cfg}, c.density(k), outRoot);
        runDir = S(1).dir;
    end

    function compare(dir, savedDir)
        c = current();
        r = CompareResults(dir, 'LoadOnly', true);
        methods = intersect({'SPICE', 'FEM', 'ANA'}, r.available, 'stable');
        ref = c.reference;
        if ~ismember(ref, methods)
            ref = methods{end};
        end
        thr = c.threshold;
        if isempty(thr), thr = 1; end
        res = CompareResults(dir, 'Methods', methods, 'Reference', ref, ...
            'Threshold', thr, 'View', viewDrop.Value, 'Axes', ax);
        lines = {sprintf('Run: %s', relPath(dir))};
        z0 = res.data.(ref).Z(1);
        lines{end+1} = sprintf('%s at %s: Re(Z) = %.2f ohm, Im(Z) = %.2f ohm', ...
            ref, freqText(res.freq(1)), real(z0), imag(z0));
        pass = numel(methods)>1 && ismember(c.reference,methods);
        for m = setdiff(methods, {ref}, 'stable')
            cm = res.cmp.(m{1});
            verdict = '';
            if ~isempty(c.threshold)
                ok = cm.nValid>0 && isfinite(cm.maxErrMag) && cm.maxErrMag < c.threshold;
                pass = pass && ok;
                verdict = ternary(ok, '  PASS', '  FAIL');
            end
            lines{end+1} = sprintf('%-5s vs %s: max complex error %.3g %% at %s%s', ...
                m{1}, ref, cm.maxErrMag, freqText(cm.fMaxErrMag), verdict); %#ok<AGROW>
        end
        if ~isempty(savedDir) && hasResults(savedDir)
            for m = methods
                try
                    s = compareSimulations(dir, savedDir, m{1}, 'Reference', 'SIM2');
                    lines{end+1} = sprintf('%-5s gap to the saved run: max %.3g %%', ...
                        m{1}, s.cmp.SIM1.maxErrMag); %#ok<AGROW>
                catch ME
                    lines{end+1} = sprintf('%-5s gap to the saved run: not computed (%s)', ...
                        m{1}, ME.message); %#ok<AGROW>
                end
            end
        end
        if isempty(c.threshold)
            lines{end+1} = 'Cross-check (no pass/fail): compare the gap across meshes, see simulation/Cas_7_TiC/README.md.';
        else
            lines{end+1} = ternary(pass, 'Result: PASS (all methods within the limit).', ...
                'Result: FAIL (see the lines above).');
        end
        summary.Value = lines;
        state.result = struct('dir', dir, 'res', res, 'pass', pass, 'lines', {lines});
        openBtn.Enable = 'on';
        twoBtn.Enable = onOff(~isempty(state.runDir) && hasResults(state.savedDir));
        status.Text = ternary(isempty(state.runDir), 'Showing the saved reference run.', ...
            'Run finished. Results are in the summary below the plots.');
    end

    function redraw()
        if ~isempty(state.result)
            compare(state.result.dir, ternary(isempty(state.runDir), '', state.savedDir));
        end
    end

    function openSimulation()
        if isempty(state.result), return, end
        if biocadSimulationUI('load', app, state.result.dir)
            % Loading fills the Simulation tab but does not show it.
            biocadSimulationUI('show', app);
        end
    end

    function openTwo()
        if isempty(state.runDir), return, end
        % New run = Simulation 1; the saved reference run = Simulation 2.
        buildSimulationComparisonTab(app, 'load', state.runDir, state.savedDir, 'SIM2');
        biocadSimulationUI('show', app, ...
            findall(app.MainTabGroup, 'Tag', 'BiocadTwoSimulations'));
    end

    function busy(on)
        if ~isvalid(tab), return, end
        set([runBtn, showBtn, caseDrop, meshDrop], 'Enable', onOff(~on));
        if ~on, meshChanged(); end
    end
end

function tf = hasResults(folder)
% A finished run holds at least one BIOCAD result file.
    tf = isfolder(folder) && (~isempty(dir(fullfile(folder, '*.fem'))) || ...
        ~isempty(dir(fullfile(folder, '*.cir.FD.csv'))) || ~isempty(dir(fullfile(folder, '*.ana'))));
end

function clearValidationMeasurement
global tlm;
if isstruct(tlm) && isfield(tlm,'conf') && isfield(tlm.conf,'validationFourPoint')
    tlm.conf=rmfield(tlm.conf,'validationFourPoint');
end
end

function n = countElectrodes(model)
% Same rule as the File tab: count the selections named "Electrode...".
    n = 0;
    tags = cell(model.component('comp1').selection.tags);
    for k = 1:numel(tags)
        label = char(model.component('comp1').selection(tags{k}).label);
        if startsWith(label, 'Electrode', 'IgnoreCase', true), n = n + 1; end
    end
    if n < 2, n = 2; end
end

function root = biocadRoot(app)
    root = '';
    if isfield(app.settings, 'srcDir') && ~isempty(app.settings.srcDir)
        root = char(app.settings.srcDir);
    end
    if isempty(root) || ~isfolder(fullfile(root, 'models'))
        root = fileparts(fileparts(mfilename('fullpath')));
    end
end

function t = relPath(p)
    root = fileparts(fileparts(mfilename('fullpath')));
    t = strrep(char(p), [root filesep], '');
end

function t = freqText(f)
    if f >= 1e9, t = sprintf('%g GHz', f / 1e9);
    elseif f >= 1e6, t = sprintf('%g MHz', f / 1e6);
    elseif f >= 1e3, t = sprintf('%g kHz', f / 1e3);
    else, t = sprintf('%g Hz', f);
    end
end

function s = onOff(tf)
    if tf, s = 'on'; else, s = 'off'; end
end

function v = ternary(c, a, b)
    if c, v = a; else, v = b; end
end
