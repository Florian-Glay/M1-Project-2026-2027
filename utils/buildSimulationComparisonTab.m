function buildSimulationComparisonTab(app)
% Independent comparison workspace: two folders, one common solver.
<<<<<<< HEAD
    if ~isempty(findall(app.MainTabGroup,'Tag','BiocadTwoSimulations')), return; end
    tab = uitab(app.MainTabGroup,'Title','Compare simulations','Tag','BiocadTwoSimulations');
=======
    tab = findall(app.MainTabGroup,'Type','uitab','Tag','BiocadTwoSimulations');
    if ~isempty(tab)
        tab = tab(1);
        if isappdata(tab, 'BiocadTwoSimulationsContext'), return; end
    else
        tab = uitab(app.MainTabGroup,'Title','Compare simulations','Tag','BiocadTwoSimulations');
    end
    tab.Title = 'Compare simulations';
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    layout = uigridlayout(tab,[2 2]);
    layout.RowHeight = {92,'1x'};
    layout.ColumnWidth = {255,'1x'};
    folders = uigridlayout(layout,[2 3]);
    folders.Layout.Row = 1; folders.Layout.Column = [1 2];
    folders.ColumnWidth = {100,'1x',140};
<<<<<<< HEAD
=======
    paths = cell(1,2);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
<<<<<<< HEAD
    uilabel(settings,'Text','Error measure','FontWeight','bold');
    measure = uidropdown(settings,'Items',{'Complex: 100|Z-Zref|/|Zref|','Magnitude only: |Z|'}, ...
        'ItemsData',{'complex','magnitude'},'ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Divergence threshold (%)','FontWeight','bold');
    threshold = uieditfield(settings,'numeric','Value',1,'Limits',[0 Inf], ...
        'LowerLimitInclusive','off','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Phase error threshold (deg)','FontWeight','bold');
=======
    uilabel(settings,'Text','Difference measure','FontWeight','bold');
    measure = uidropdown(settings,'Items',{'Amplitude difference (dB) + phase difference (deg)'}, ...
        'ItemsData',{'complex'},'Value','complex','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Amplitude difference threshold (dB)','FontWeight','bold');
    threshold = uieditfield(settings,'numeric','Value',1,'Limits',[0 Inf], ...
        'LowerLimitInclusive','off','ValueChangedFcn',@refresh);
    uilabel(settings,'Text','Phase difference threshold (deg)','FontWeight','bold');
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
<<<<<<< HEAD
    plots.RowHeight = {'1x','1x','1x','1x',110};
    plots.RowSpacing = 10;
    fields = {'Mag','Phase','Err','PhaseErr'};
    for k=1:4, axes.(fields{k}) = uiaxes(plots); end
    summary = uitextarea(plots,'Editable','off','Value',{'Select two simulations.'});
=======
    plots.RowHeight = {'1x','1x','1x','1x',125};
    plots.RowSpacing = 10;
    fields = {'Mag','Phase','Err','PhaseErr'};
    for k=1:4, axes.(fields{k}) = uiaxes(plots); end
    summary = uitable(plots, ...
        'Data',{'Status','Select two simulations.'}, ...
        'ColumnName',{'Information','Value'}, ...
        'ColumnWidth',{150,'auto'}, ...
        'RowName',[]);
    % Marker used to distinguish an empty static .mlapp tab from a fully
    % hydrated comparison workspace on subsequent init calls.
    setappdata(tab, 'BiocadTwoSimulationsContext', true);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    loaded = {[],[]}; result = [];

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

    function clearPlots()
        result = []; export.Enable = 'off';
        for n=1:4
            ax = axes.(fields{n}); cla(ax); legend(ax,'off'); title(ax,'');
            xlabel(ax,''); ylabel(ax,'');
        end
<<<<<<< HEAD
        summary.Value = {'No comparison loaded.'};
=======
        summary.Data = {'Status','No comparison loaded.'};
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
<<<<<<< HEAD
            summary.Value = [result.summary(:); result.warnings(:)];
            status.Text = sprintf('SIM1: %s\nSIM2: %s',loaded{1}.name,loaded{2}.name);
=======
            summary.Data = summaryRows(result);
            status.Text = 'Comparison ready.';
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
            export.Enable = 'on';
        catch ME
            clearPlots(); status.Text = ME.message;
        end
    end

<<<<<<< HEAD
=======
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

>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
