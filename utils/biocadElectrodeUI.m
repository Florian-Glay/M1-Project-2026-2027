function varargout = biocadElectrodeUI(action, app, varargin)
% Advanced electrode-pair selection and COMSOL terminal inspection.
    switch lower(char(action))
        case 'init'
            initTab(app);
        case 'refresh'
            refreshModel(app);
        case 'selection'
            varargout{1} = readSelection(app);
        case 'busy'
            setBusy(app, varargin{1});
        otherwise
            error('BIOCAD:ElectrodeAction', 'Unknown electrode action: %s.', action);
    end
end

function initTab(app)
    tab = findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadElectrodeTab');
    if isempty(tab)
        tab = uitab(app.MainTabGroup, 'Title', 'Electrodes', 'Tag', 'BiocadElectrodeTab');
    else
        tab = tab(1);
    end
    % A tab may already be present in the .mlapp component tree.  Populate
    % it only once; this keeps Design View and runtime on the same tab.
    if ~isappdata(tab, 'BiocadElectrodeContext')
        layout = uigridlayout(tab, [1 2]);
        layout.ColumnWidth = {315, '1x'};
        layout.Padding = [8 8 8 8];
        layout.ColumnSpacing = 10;

        panel = uipanel(layout, 'Title', 'Electrical terminals', 'FontWeight', 'bold');
        panel.Layout.Column = 1;
        controls = uigridlayout(panel, [8 1]);
        controls.RowHeight = {22, 24, 22, 30, 22, 30, '1x', 46};
        controls.RowSpacing = 6;
        uilabel(controls, 'Text', 'Select the pair used for the excitation');
        status = uilabel(controls, 'Tag', 'BiocadElectrodeStatus', ...
            'Text', 'Load a COMSOL model to inspect its terminals.', ...
            'WordWrap', 'on', 'FontColor', [0.35 0.35 0.35]);
        uilabel(controls, 'Text', 'Voltage / current source electrode', 'FontWeight', 'bold');
        source = uidropdown(controls, 'Tag', 'BiocadSourceElectrode', ...
            'Items', {'No electrode'}, 'ItemsData', 0, 'Value', 0, ...
            'Enable', 'off', 'ValueChangedFcn', @(src,event) selectionChanged(app,src,event));
        uilabel(controls, 'Text', 'Return / ground electrode', 'FontWeight', 'bold');
        returnDrop = uidropdown(controls, 'Tag', 'BiocadReturnElectrode', ...
            'Items', {'No electrode'}, 'ItemsData', 0, 'Value', 0, ...
            'Enable', 'off', 'ValueChangedFcn', @(src,event) selectionChanged(app,src,event));
        table = uitable(controls, 'Tag', 'BiocadElectrodeTable', ...
            'ColumnName', {'Electrode', 'Condition'}, ...
            'ColumnWidth', {145, 'auto'}, 'RowName', []);
        note = uilabel(controls, 'Tag', 'BiocadElectrodeNote', ...
            'Text', 'The initial roles and conditions are read from the COMSOL model.', ...
            'WordWrap', 'on', 'FontSize', 10, 'FontColor', [0.35 0.35 0.35]);

        ax = uiaxes(layout, 'Tag', 'BiocadElectrodeAxes');
        ax.Layout.Column = 2;
        title(ax, 'Electrodes in the loaded model');
        xlabel(ax, 'X'); ylabel(ax, 'Y'); zlabel(ax, 'Z');

        ctx = struct('tab', tab, 'source', source, 'returnDrop', returnDrop, ...
            'table', table, 'status', status, 'note', note, 'axes', ax);
        setappdata(tab, 'BiocadElectrodeContext', ctx);
        placeAfterGeometry(app, tab);
    end
    refreshModel(app);
end

function refreshModel(app)
    biocadProbeUI('refreshPoints', app);
    tab = findTab(app);
    if isempty(tab), return; end
    ctx = getappdata(tab, 'BiocadElectrodeContext');
    model = [];
    if hasProperty(app, 'loadedModel') && isstruct(app.loadedModel) && isfield(app.loadedModel, 'model')
        model = app.loadedModel.model;
    end
    if isempty(model)
        resetControls(ctx);
        cla(ctx.axes); title(ctx.axes, 'Electrodes in the loaded model');
        text(ctx.axes, 0.5, 0.5, 'No COMSOL model loaded', 'Units', 'normalized', ...
            'HorizontalAlignment', 'center');
        return
    end

    try
        electrodes = inspectElectrodes(model);
        if isempty(electrodes)
            resetControls(ctx);
            ctx.status.Text = 'No electrical terminal or electrode selection was found.';
            renderModel(ctx.axes, model, {});
            return
        end
        ids = 1:numel(electrodes);
        labels = cell(1, numel(electrodes));
        rows = cell(numel(electrodes), 2);
        for k = ids
            labels{k} = sprintf('%d - %s', k, electrodes(k).label);
            rows{k,1} = labels{k};
            rows{k,2} = electrodes(k).condition;
            if electrodes(k).probeOnly
                rows{k,2} = [rows{k,2} ' (probe only)'];
            end
        end
        % PU/pick-up terminals are voltage probes, not excitation terminals.
        % Keep them visible in the inspection table but never offer them as
        % source/return choices.  If a legacy model has only probe-labelled
        % terminals, retain the old generic behaviour as a safe fallback.
        driveIds = ids(~[electrodes.probeOnly]);
        if numel(driveIds) < 2, driveIds = ids; end
        driveElectrodes = electrodes(driveIds);
        driveLabels = labels(driveIds);
        ctx.source.Items = driveLabels; ctx.source.ItemsData = 1:numel(driveIds);
        ctx.returnDrop.Items = driveLabels; ctx.returnDrop.ItemsData = 1:numel(driveIds);
        sourceId = defaultRole(driveElectrodes, 'source');
        returnId = defaultRole(driveElectrodes, 'return');
        if sourceId == returnId && numel(driveIds) > 1, returnId = find((1:numel(driveIds)) ~= sourceId, 1); end
        ctx.source.Value = sourceId; ctx.returnDrop.Value = returnId;
        ctx.source.Enable = onoff(numel(driveIds) >= 2);
        ctx.returnDrop.Enable = onoff(numel(driveIds) >= 2);
        ctx.table.Data = rows;
        config = makeConfig(driveElectrodes, sourceId, returnId);
        config.allElectrodes = electrodes;
        config.probeElectrodes = electrodes([electrodes.probeOnly]);
        setappdata(tab, 'BiocadElectrodeConfig', config);
        applyPairToModel(model, config);
        renderModel(ctx.axes, model, driveElectrodes, sourceId, returnId);
        ctx.status.Text = sprintf('%d electrode(s) detected; %d excitation electrode(s), %d PU probe(s).', ...
            numel(electrodes), numel(driveIds), sum([electrodes.probeOnly]));
        ctx.note.Text = 'CC/source: orange. CC/return: blue. PU electrodes are probe-only.';
        syncLegacyControls(app, sourceId, returnId, numel(driveIds));
    catch ME
        resetControls(ctx);
        ctx.status.Text = ['Electrode inspection unavailable: ' ME.message];
        warning('BIOCAD:ElectrodeInspection', '%s', ME.message);
    end
end

function selectionChanged(app, src, ~)
    tab = ancestor(src, 'uitab');
    if isempty(tab), return; end
    ctx = getappdata(tab, 'BiocadElectrodeContext');
    config = getappdata(tab, 'BiocadElectrodeConfig');
    if isempty(config), return; end
    if src == ctx.source, config.source = src.Value; else, config.return = src.Value; end
    if config.source == config.return
        if src == ctx.source
            other = config.return;
            config.source = find(config.electrodeIds ~= other, 1);
            ctx.source.Value = config.source;
        else
            other = config.source;
            config.return = find(config.electrodeIds ~= other, 1);
            ctx.returnDrop.Value = config.return;
        end
    end
    config.sourceElectrode=config.electrodes(config.source);
    config.returnElectrode=config.electrodes(config.return);
    setappdata(tab, 'BiocadElectrodeConfig', config);
    model = [];
    if hasProperty(app, 'loadedModel') && isstruct(app.loadedModel) && isfield(app.loadedModel, 'model')
        model = app.loadedModel.model;
    end
    if ~isempty(model), applyPairToModel(model, config); end
    if ~isempty(model)
        renderModel(ctx.axes, model, config.electrodes, config.source, config.return);
    end
    ctx.status.Text = sprintf('Source: %s | Return: %s', ...
        config.electrodes(config.source).label, config.electrodes(config.return).label);
end

function config = readSelection(app)
    tab = findTab(app);
    if isempty(tab) || ~isappdata(tab, 'BiocadElectrodeConfig')
        config = struct('electrodes', [], 'electrodeIds', [], 'source', [], 'return', [], ...
            'sourceElectrode', [], 'returnElectrode', [], 'allDomainEntities', []);
        return
    end
    config = getappdata(tab, 'BiocadElectrodeConfig');
    if isempty(config.source) || isempty(config.return) || config.source == config.return
        error('BIOCAD:ElectrodePair', 'Select two different electrodes before running the study.');
    end
end

function config = makeConfig(electrodes, sourceId, returnId)
    domainIds = [];
    for k = 1:numel(electrodes)
        % A boundary electrode is not a volume region.  Its adjacent 3D
        % domains belong to the medium and must not be removed from it.
        if isfield(electrodes, 'dimension') && electrodes(k).dimension == 3
            domainIds = [domainIds, double(electrodes(k).entities(:).')]; %#ok<AGROW>
        elseif ~isfield(electrodes, 'dimension') && isfield(electrodes, 'domainEntities')
            domainIds = [domainIds, double(electrodes(k).domainEntities(:).')]; %#ok<AGROW>
        end
    end
    config = struct('electrodes', electrodes, 'electrodeIds', 1:numel(electrodes), ...
        'source', sourceId, 'return', returnId, ...
        'sourceElectrode', electrodes(sourceId), 'returnElectrode', electrodes(returnId), ...
        'sourceFeature', electrodes(sourceId), 'returnFeature', electrodes(returnId), ...
        'allDomainEntities', unique(domainIds));
end

function applyPairToModel(model, config)
% Reuse the conditions already defined in COMSOL, moving their selections
% to the pair chosen in this tab when the model exposes terminal features.
    applyFeatureSelection(model, config.sourceFeature, config.electrodes(config.source));
    applyFeatureSelection(model, config.returnFeature, config.electrodes(config.return));
end

function applyFeatureSelection(model, target, electrode)
    if isempty(target.physicsTag) || isempty(target.featureTag), return; end
    try
        feature = model.component('comp1').physics(target.physicsTag).feature(target.featureTag);
        feature.selection().set(double(electrode.entities(:).'));
    catch
        % Geometry-only selections do not own a physics condition.
    end
end

function resetControls(ctx)
    ctx.source.Items = {'No electrode'}; ctx.source.ItemsData = 0; ctx.source.Value = 0; ctx.source.Enable = 'off';
    ctx.returnDrop.Items = {'No electrode'}; ctx.returnDrop.ItemsData = 0; ctx.returnDrop.Value = 0; ctx.returnDrop.Enable = 'off';
    ctx.table.Data = cell(0, 2);
    ctx.status.Text = 'Load a COMSOL model to inspect its terminals.';
end

function electrodes = inspectElectrodes(model)
    electrodes = struct('label', {}, 'condition', {}, 'type', {}, 'probeOnly', {}, ...
        'entities', {}, 'domainEntities', {}, 'dimension', {}, 'physicsTag', {}, 'featureTag', {}, 'selectionObject', {});
    component = model.component('comp1');
    try, geometryElectrodes = inspectGeometrySelections(component, model); catch, geometryElectrodes = []; end
    geometryDomains = [];
    if ~isempty(geometryElectrodes), geometryDomains = unique([geometryElectrodes.domainEntities]); end
    physicsTags = cellstr(string(component.physics.tags()));
    for p = 1:numel(physicsTags)
        physics = component.physics(physicsTags{p});
        featureTags = cellstr(string(physics.feature.tags()));
        for k = 1:numel(featureTags)
            tag = featureTags{k}; feature = physics.feature(tag);
            type = safeType(feature); label = safeLabel(feature, tag);
            if ~(contains(lower(type), 'terminal') || contains(lower(type), 'ground') || ...
                    contains(lower(label), 'electrode'))
                continue
            end
            [entities, dimension, selectionObject, domainEntities] = featureSelection(feature, model);
            if isempty(entities), continue; end
            if dimension == 2 && ~isempty(geometryDomains)
                domainEntities = intersect(domainEntities, geometryDomains);
            end
            electrodes(end+1) = struct('label', label, ...
                'condition', readCondition(feature, type), 'type', type, ...
                'probeOnly', isProbeElectrode(label), ...
                'entities', double(entities(:).'), 'domainEntities', double(domainEntities(:).'), 'dimension', dimension, ...
                'physicsTag', physicsTags{p}, 'featureTag', tag, ...
                'selectionObject', selectionObject); %#ok<AGROW>
        end
    end
    if isempty(electrodes)
        electrodes = inspectGeometrySelections(component, model);
    end
end

function electrodes = inspectGeometrySelections(component, model)
    electrodes = struct('label', {}, 'condition', {}, 'type', {}, 'probeOnly', {}, ...
        'entities', {}, 'domainEntities', {}, 'dimension', {}, 'physicsTag', {}, 'featureTag', {}, 'selectionObject', {});
    tags = cellstr(string(component.selection.tags()));
    for k = 1:numel(tags)
        tag = tags{k}; sel = component.selection(tag);
        label = safeLabel(sel, tag);
        if ~contains(lower(label), 'electrode'), continue; end
        try
            info = mphgetselection(sel);
            entities = info.entities; dimension = info.dimension;
        catch
            continue
        end
        domainEntities = [];
        if dimension == 3
            domainEntities = entities;
        elseif dimension == 2
            try
                domainEntities = mphgetadj(model, 'geom1', 'domain', 'boundary', entities);
            catch
            end
        end
        electrodes(end+1) = struct('label', label, 'condition', 'Geometry selection', ...
            'type', 'Selection', 'probeOnly', isProbeElectrode(label), ...
            'entities', double(entities(:).'), 'domainEntities', double(domainEntities(:).'), 'dimension', dimension, ...
            'physicsTag', '', 'featureTag', tag, 'selectionObject', sel); %#ok<AGROW>
    end
end

function [entities, dimension, selectionObject, domainEntities] = featureSelection(feature, model)
    entities = []; dimension = 0; selectionObject = []; domainEntities = [];
    try
        selectionObject = feature.selection();
        info = mphgetselection(selectionObject);
        entities = info.entities; dimension = info.dimension;
        if dimension == 3
            domainEntities = entities;
        elseif dimension == 2
            try
                domainEntities = mphgetadj(model, 'geom1', 'domain', 'boundary', entities);
            catch
                domainEntities = [];
            end
        end
    catch
    end
end

function textValue = readCondition(feature, type)
    textValue = type;
    properties = {'TerminalType', 'terminaltype', 'V0', 'I0', 'V', 'I', 'Q'};
    values = {};
    for k = 1:numel(properties)
        try
            value = char(feature.getString(properties{k}));
            if ~isempty(strtrim(value)), values{end+1} = [properties{k} '=' value]; end %#ok<AGROW>
        catch
        end
    end
    if ~isempty(values), textValue = strjoin(values, '; '); end
    if contains(lower(type), 'ground'), textValue = [textValue ' (0 V)']; end
end

function tf = isProbeElectrode(label)
    % PU/pick-up/probe names are model conventions used by the TiC files.
    % Match PU as a token so unrelated labels such as "Input" are kept.
    textValue = lower(char(label));
    tf = ~isempty(regexp(textValue, '(^|[^a-z])pu([_\s\-]|[0-9]|$)', 'once')) || ...
        contains(textValue, 'pick-up') || contains(textValue, 'pickup') || ...
        contains(textValue, 'probe');
end

function value = defaultRole(electrodes, role)
    value = 1;
    for k = 1:numel(electrodes)
        textValue = lower([electrodes(k).type ' ' electrodes(k).condition]);
        if strcmp(role, 'return') && (contains(textValue, 'ground') || contains(textValue, 'return'))
            value = k; return
        elseif strcmp(role, 'source') && (contains(textValue, 'voltage') || contains(textValue, 'current') || contains(textValue, 'terminal'))
            value = k; return
        end
    end
    if strcmp(role, 'return') && numel(electrodes) > 1, value = 2; end
end

function renderModel(ax, model, electrodes, sourceId, returnId)
    if nargin < 4, sourceId = []; returnId = []; end
    % LiveLink is more reliable with a standard axes than with a UIAxes.
    % Keep the COMSOL rendering in a hidden standard axes and normalize the
    % copied graphics afterwards so the selected faces remain visible.
    fig = figure('Visible', 'off', 'HandleVisibility', 'off');
    cleanup = onCleanup(@() delete(fig)); %#ok<NASGU>
    temp = axes(fig);
    try
        % Wireframe base: all model faces stay transparent so the electrodes
        % remain visible from every viewing direction.
        mphgeom(model, 'geom1', 'parent', temp, 'facemode', 'off');
        % LiveLink can return world/group graphics rather than ordinary
        % patch objects. Inspect every child exposing face properties.
        baseChildren = temp.Children;
        baseObjects = findall(temp);
        for n = 1:numel(baseObjects)
            try
                if isprop(baseObjects(n), 'FaceColor')
                    baseObjects(n).FaceColor = 'none';
                end
                if isprop(baseObjects(n), 'FaceAlpha')
                    baseObjects(n).FaceAlpha = 0;
                end
                if isprop(baseObjects(n), 'EdgeColor')
                    baseObjects(n).EdgeColor = [0.15 0.15 0.15];
                end
                if isprop(baseObjects(n), 'LineWidth')
                    baseObjects(n).LineWidth = 0.5;
                end
            catch
                % Keep objects returned by older LiveLink versions untouched.
            end
        end
        hold(temp, 'on');
        colors = {[0.85 0.25 0.10], [0.10 0.35 0.90]};
        selectedIds = [sourceId returnId];
        for k = 1:numel(selectedIds)
            electrodeId = selectedIds(k);
            if isempty(electrodeId) || electrodeId < 1 || electrodeId > numel(electrodes), continue; end
            electrode = electrodes(electrodeId);
            try
                entityType = 'domain';
                if electrode.dimension == 2, entityType = 'boundary'; end
                if electrode.dimension == 1, entityType = 'edge'; end
                if electrode.dimension == 0, entityType = 'point'; end
                mphviewselection(model, 'geom1', electrode.entities, ...
                    'entity', entityType, 'parent', temp, ...
                    'geommode', 'off', ...
                    'facecolorselected', colors{k}, 'facealpha', 0.95);
            catch
                try
                    if ~isempty(electrode.selectionObject)
                        mphviewselection(model, electrode.selectionObject, ...
                            'parent', temp, 'facecolorselected', colors{k}, ...
                            'geommode', 'off', ...
                            'facealpha', 0.75);
                    end
                catch
                    % Older LiveLink versions may not support selection overlays.
                end
            end
        end
        hold(temp, 'off');
        % Put overlays last in the temporary scene. The explicit order is
        % important for models such as case_1 where the two electrodes are
        % coplanar with or behind a transparent geometry face.
        allObjects = findall(temp);
        overlayObjects = allObjects(~ismember(allObjects, baseObjects));
        for n = 1:numel(overlayObjects)
            try
                if isprop(overlayObjects(n), 'FaceAlpha')
                    overlayObjects(n).FaceAlpha = 1;
                end
                uistack(overlayObjects(n), 'top');
            catch
                % Some LiveLink container graphics do not support uistack.
            end
        end
    catch ME
        cla(ax); text(ax, 0.5, 0.5, ['3D preview unavailable: ' ME.message], ...
            'Units', 'normalized', 'HorizontalAlignment', 'center');
        return
    end
    cla(ax, 'reset');
    try, ax.SortMethod = 'childorder'; catch, end
    % Copy the model first and the selected overlays afterwards. Relying on
    % the original mixed child order lets the depth sorter hide the orange
    % electrode of case_1 until the camera is moved.
    tempChildren = temp.Children;
    overlayChildren = tempChildren(~ismember(tempChildren, baseChildren));
    if ~isempty(baseChildren), copyobj(baseChildren, ax); end
    overlayObjects = [];
    if ~isempty(overlayChildren)
        copiedOverlays = copyobj(overlayChildren, ax);
        overlayObjects = findall(copiedOverlays);
    end
    % Re-apply the wireframe/overlay distinction after copying. This avoids
    % UIAxes depth sorting treating a copied COMSOL face as opaque.
    visibleObjects = findall(ax);
    for n = 1:numel(visibleObjects)
        try
            if isprop(visibleObjects(n), 'FaceColor')
                faceColor = visibleObjects(n).FaceColor;
                isSelected = false;
                if isnumeric(faceColor) && numel(faceColor) == 3
                    isSelected = isequal(faceColor, colors{1}) || isequal(faceColor, colors{2});
                end
                isOverlay = ~isempty(overlayObjects) && ismember(visibleObjects(n), overlayObjects);
                if ~isSelected && ~isOverlay
                    visibleObjects(n).FaceColor = 'none';
                elseif (isSelected || isOverlay) && isprop(visibleObjects(n), 'FaceAlpha')
                    visibleObjects(n).FaceAlpha = 1;
                end
            end
        catch
            % Keep graphics returned by older LiveLink versions untouched.
        end
    end
    unit = 'model unit';
    try, unit = char(model.component('comp1').geom('geom1').lengthUnit()); catch, end
    xlabel(ax, ['X (' unit ')']); ylabel(ax, ['Y (' unit ')']); zlabel(ax, ['Z (' unit ')']);
    axis(ax, 'equal', 'tight'); grid(ax, 'on'); view(ax, 3);
    % Keep the selected electrode overlays visible even when they are on the
    % far side of the transparent wireframe model. This also avoids waiting
    % for a mouse rotation to make the renderer refresh its depth order.
    try, ax.SortMethod = 'childorder'; catch, end
    title(ax, 'Model and detected electrodes');
    drawnow;
end

function syncLegacyControls(app, sourceId, returnId, count)
    names = {'CurrentPositiveDropDown_E', 'V0DropDown_E'};
    for k = 1:numel(names)
        if hasProperty(app, names{k}), setLegacyValue(app.(names{k}), sourceId, count); end
    end
    names = {'CurrentNegativeDropDown_E', 'VDDropDown_E'};
    for k = 1:numel(names)
        if hasProperty(app, names{k}), setLegacyValue(app.(names{k}), returnId, count); end
    end
end

function setLegacyValue(control, value, count)
    items = string(1:count);
    control.Items = cellstr(items);
    if value <= count, control.Value = char(items(value)); end
end

function setBusy(app, isBusy)
    tab = findTab(app); if isempty(tab), return; end
    ctx = getappdata(tab, 'BiocadElectrodeContext');
    ids = double(ctx.source.ItemsData);
    enable = onoff(~isBusy && ~isempty(ids) && any(ids > 0));
    ctx.source.Enable = enable; ctx.returnDrop.Enable = enable;
end

function tab = findTab(app)
    tab = findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadElectrodeTab');
    if numel(tab) > 1, tab = tab(1); end
end

function placeAfterGeometry(app, tab)
    try
        children = app.MainTabGroup.Children(:).';
        children(children == tab) = [];
        geometry = app.GEOMESTab;
        index = find(children == geometry, 1);
        if ~isempty(index)
            app.MainTabGroup.Children = [children(1:index), tab, children(index+1:end)];
        end
    catch
        % Tab order is cosmetic and depends on the MATLAB release.
    end
end

function value = safeType(object)
    try, value = char(object.getType()); catch, value = ''; end
end

function value = safeLabel(object, fallback)
    try, value = char(object.label()); catch, value = fallback; end
    if isempty(strtrim(value)), value = fallback; end
end

function value = hasProperty(app, name)
    value = (isstruct(app) && isfield(app, name)) || (isobject(app) && isprop(app, name));
end

function value = onoff(flag)
    if flag, value = 'on'; else, value = 'off'; end
end
