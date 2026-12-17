function buildSimulationComparisonTab(app, varargin)
% Independent comparison workspace: two folders, one common solver.
    requestedLoad = nargin >= 2 && strcmpi(string(varargin{1}), 'load');
    parent = biocadSimulationUI('parent', app);
    tab = findall(app.MainTabGroup,'Type','uitab','Tag','BiocadTwoSimulations');
    if ~isempty(tab)
        tab = tab(1);
        if ~isequal(tab.Parent, parent)
            tab.Parent = parent;
        end
        if isappdata(tab, 'BiocadTwoSimulationsContext')
            context = getappdata(tab, 'BiocadTwoSimulationsContext');
            if requestedLoad && isstruct(context) && isfield(context, 'loadFolders') && ...
                    numel(varargin) >= 3
                context.loadFolders(varargin{2}, varargin{3});
            end
            return
        end
    else
        tab = uitab(parent,'Title','Compare simulations','Tag','BiocadTwoSimulations');
    end
    tab.Title = 'Compare simulations';
    layout = uigridlayout(tab,[2 2]);
    layout.RowHeight = {92,'1x'};
    layout.ColumnWidth = {255,'1x'};
    folders = uigridlayout(layout,[2 3]);
    folders.Layout.Row = 1; folders.Layout.Column = [1 2];
    folders.ColumnWidth = {100,'1x',140};
    paths = cell(1,2);
    for k=1:2
        uilabel(folders,'Text',sprintf('Simulation %d',k),'FontWeight','bold');
        paths{k} = uilabel(folders,'Text','No folder selected','WordWrap','on');
        uibutton(folders,'Text','Browse...', 'ButtonPushedFcn',@(~,~) choose(k));
    end
    panel = uipanel(layout,'BorderType','line');
    panel.Layout.Row = 2; panel.Layout.Column = 1;
    settings = uigridlayout(panel,[15 1]);
    settings.Scrollable = 'on';
    settings.RowHeight = {22,28,22,28,22,28,22,28,22,28,22,95,28,44,'1x'};
    settings.RowSpacing = 8;
    uilabel(settings,'Text','Method for both simulations','FontWeight','bold');
    method = uidropdown(settings,'Items',{'SPICE','FEM','ANA'},'Enable','off','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Reference simulation','FontWeight','bold');
    reference = uidropdown(settings,'Items',{'Simulation 1','Simulation 2'}, ...
        'ItemsData',{'SIM1','SIM2'},'ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Difference measure','FontWeight','bold');
    measure = uidropdown(settings,'Items',{'Amplitude difference (dB) + phase difference (deg)'}, ...
        'ItemsData',{'complex'},'Value','complex','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Amplitude difference threshold (dB)','FontWeight','bold');
    threshold = uieditfield(settings,'numeric','Value',1,'Limits',[0 Inf], ...
        'LowerLimitInclusive','off','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Phase difference threshold (deg)','FontWeight','bold');
    phaseThreshold = uieditfield(settings,'numeric','Value',5,'Limits',[0 180], ...
        'LowerLimitInclusive','off','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Export formats','FontWeight','bold');
    formats = uilistbox(settings,'Items',{'csv','xlsx','mat','txt','png','pdf'}, ...
        'Multiselect','on','Value',{'csv','png'});
    export = uibutton(settings,'Text','Export', ...
        'Enable','off','ButtonPushedFcn',@exportResult);
    status = uilabel(settings,'Text','Select two simulation folders.','WordWrap','on');
    plots = uigridlayout(layout,[5 1]);
    plots.Layout.Row = 2; plots.Layout.Column = 2;
    plots.RowHeight = {'1x','1x','1x','1x',125};
    plots.RowSpacing = 10;
    fields = {'Mag','Phase','Err','PhaseErr'};
    for k=1:4, axes.(fields{k}) = uiaxes(plots); end
    summary = uitable(plots, ...
        'Data',{'Status','Select two simulations.'}, ...
        'ColumnName',{'Information','Value'}, ...
        'ColumnWidth',{150,'auto'}, ...
        'RowName',[]);
    loaded = {[],[]}; result = [];

    % Keep a loader callback so Validation can reuse this workspace without
    % rebuilding the tab or asking the user to browse for both folders.
    setappdata(tab, 'BiocadTwoSimulationsContext', ...
        struct('loadFolders', @loadFolders));

    function choose(index)
        start = char(app.settings.workingDir);
        if ~isfolder(start), start = pwd; end
        folder = uigetdir(start,sprintf('Select simulation %d',index));
        if isequal(folder,0), return; end
        loaded{index} = []; paths{index}.Text = folder; paths{index}.Tooltip = folder;
        clearPlots();
        try
            loaded{index} = CompareResults(folder,'LoadOnly',true);
            refresh();
        catch ME
            method.Enable = 'off'; status.Text = ME.message;
        end
    end

    function loadFolders(folder1, folder2)
        foldersToLoad = {char(folder1), char(folder2)};
        clearPlots();
        for index = 1:2
            if ~isfolder(foldersToLoad{index})
                status.Text = sprintf('Folder not found: %s', foldersToLoad{index});
                return
            end
            try
                loaded{index} = CompareResults(foldersToLoad{index}, 'LoadOnly', true);
                paths{index}.Text = foldersToLoad{index};
                paths{index}.Tooltip = foldersToLoad{index};
            catch ME
                loaded{index} = [];
                status.Text = ME.message;
                return
            end
        end
        refresh();
    end

    function clearPlots()
        result = []; export.Enable = 'off';
        for n=1:4
            ax = axes.(fields{n}); cla(ax); legend(ax,'off'); title(ax,'');
            xlabel(ax,''); ylabel(ax,'');
        end
        summary.Data = {'Status','No comparison loaded.'};
    end

    function refresh(varargin)
        clearPlots();
        if isempty(loaded{1}) || isempty(loaded{2}), return; end
        common = intersect({'SPICE','FEM','ANA'}, ...
            intersect(loaded{1}.available,loaded{2}.available),'stable');
        if isempty(common)
            method.Enable = 'off'; status.Text = 'No common method in the two folders.'; return
        end
        previous = method.Value; method.Items = common;
        if ismember(previous,common), method.Value = previous; end
        method.Enable = 'on';
        try
            result = compareSimulations(loaded{1},loaded{2},method.Value, ...
                'Reference',reference.Value,'Measure',measure.Value, ...
                'Threshold',threshold.Value,'PhaseThreshold',phaseThreshold.Value,'Axes',axes);
            title(axes.Mag,[method.Value ' - Simulation 1 / Simulation 2'],'Interpreter','none');
            summary.Data = summaryRows(result);
            status.Text = 'Comparison ready.';
            export.Enable = 'on';
        catch ME
            clearPlots(); status.Text = ME.message;
        end
    end

    function rows = summaryRows(~)
        rows = {
            % A rétablir quand j'aurais de meilleur formatage pour les fréquences
            %'Simulation 1', loaded{1}.name;
            %'Simulation 2', loaded{2}.name;
            %'Method', method.Value;
            %'Reference', reference.Value;
            %'Frequency range', sprintf('%s to %s (%d points)', ...
            %    fmtFrequency(result.freq(1)), fmtFrequency(result.freq(end)), numel(result.freq));
            %'SIM1 cutoffs', formatCutoffList(result.cutoffs.SIM1);
            %'SIM1 theoretical', formatCutoffList(result.theoreticalCutoffs.SIM1);
            %'SIM2 cutoffs', formatCutoffList(result.cutoffs.SIM2);
            %'SIM2 theoretical', formatCutoffList(result.theoreticalCutoffs.SIM2);
            %'Amplitude threshold', sprintf('+/- %g dB', threshold.Value);
            %'Phase threshold', sprintf('+/- %g deg', phaseThreshold.Value)};
        };
    end

    function exportResult(~,~)
        if isempty(result), return; end
        if isempty(formats.Value)
            status.Text = 'Select at least one export format.'; return
        end
        folder = uigetdir(pwd,'Export comparison to folder');
        if isequal(folder,0), return; end
        try
            saved = result; saved.name = ['simulation_comparison_' method.Value];
            CompareResults(saved,'Export',cellstr(formats.Value),'ExportDir',folder);
            status.Text = ['Exported to ' folder];
        catch ME
            status.Text = ME.message;
        end
    end
end
