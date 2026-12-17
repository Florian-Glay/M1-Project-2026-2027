function biocadMaterialUI(action, app)
% Show separate culture-medium and extracellular-matrix material controls.
% CM1 and CM2 keep their existing app properties for saved studies and TLM.
    switch action
        case 'init'
            updatePanelVisibility(app, false);
        case 'refresh'
            [mediumTag, matrixTag, doubleLayerTag] = materialTags(app.loadedModel.model);
            readMaterial(app.loadedModel.model, doubleLayerTag, ...
                app.DoubleLayer_conduct, app.DoubleLayer_permit);
            hasMatrix = ~isempty(matrixTag);
            updatePanelVisibility(app, hasMatrix);
            readMaterial(app.loadedModel.model, mediumTag, ...
                app.CM1_conduct, app.CM1_permit);
            if hasMatrix
                readMaterial(app.loadedModel.model, matrixTag, ...
                    app.CM2_conduct, app.CM2_permit);
            end
            syncOtherVolumeMaterials('refresh',app);
            try
                biocadSweepUI('refresh', app);   % sweep tab: only this model's materials
            catch
            end
        case 'apply'
            [mediumTag, matrixTag, doubleLayerTag] = materialTags(app.loadedModel.model);
            writeMaterial(app.loadedModel.model, doubleLayerTag, ...
                app.DoubleLayer_conduct.Value, app.DoubleLayer_permit.Value);
            writeMaterial(app.loadedModel.model, mediumTag, ...
                app.CM1_conduct.Value, app.CM1_permit.Value);
            writeMaterial(app.loadedModel.model, matrixTag, ...
                app.CM2_conduct.Value, app.CM2_permit.Value);
            syncOtherVolumeMaterials('apply',app);
        otherwise
            error('BIOCAD:MaterialUI', 'Unknown material action: %s', action);
    end
end

function syncOtherVolumeMaterials(action,app)
% These GUI controls must update the same volume materials read by SPICE.
    model=app.loadedModel.model;
    tags=string(model.component('comp1').material.tags());
    for k=1:numel(tags)
        mat=model.component('comp1').material(char(tags(k)));
        sel=mphgetselection(mat.selection);
        if sel.dimension~=3, continue; end
        label=lower(regexprep(char(mat.label()),'[^a-zA-Z0-9]',''));
        prefix='';
        if startsWith(label,'pdms'), prefix='PDMS';
        elseif startsWith(label,'glass'), prefix='Glass';
        elseif startsWith(label,'plastic'), prefix='Plastic_Cap';
        elseif any(strcmp(label,{'electrode','electrodes','gold'})), prefix='Gold';
        end
        if isempty(prefix), continue; end
        c=[prefix '_conduct']; p=[prefix '_permit'];
        if (isstruct(app) && (~isfield(app,c) || ~isfield(app,p))) || ...
                (isobject(app) && (~isprop(app,c) || ~isprop(app,p))), continue; end
        if strcmp(action,'refresh')
            readMaterial(model,char(tags(k)),app.(c),app.(p));
        else
            writeMaterial(model,char(tags(k)),app.(c).Value,app.(p).Value);
        end
    end
end

function updatePanelVisibility(app, hasMatrix)
    if hasMatrix
        app.CultureMediumPanel.Position = [9 361 450 76];
        app.MatrixPanel.Visible = 'on';
        conductY = 28;
        permitY = 2;
    else
        app.CultureMediumPanel.Position = [9 277 450 160];
        app.MatrixPanel.Visible = 'off';
        conductY = 109;
        permitY = 79;
    end
    conductControls = {app.CM1_conduct_Label, app.CM1_conduct, ...
        app.CM1_conduct_unit};
    permitControls = {app.CM1_permit_Label, app.CM1_permit, ...
        app.CM1_unit};
    for k = 1:numel(conductControls)
        position = conductControls{k}.Position;
        position(2) = conductY;
        conductControls{k}.Position = position;
        position = permitControls{k}.Position;
        position(2) = permitY;
        permitControls{k}.Position = position;
    end
end

function [mediumTag, matrixTag, doubleLayerTag] = materialTags(model)
    mediumTag = '';
    matrixTag = '';
    doubleLayerTag = '';
    if isempty(model)
        return
    end
    materials = model.component('comp1').material;
    tags = string(materials.tags());
    for k = 1:numel(tags)
        tag = char(tags(k));
        label = lower(strtrim(char(model.component('comp1').material(tag).label())));
        if strcmp(regexprep(label, '[ _-]', ''), 'doublelayer')
            if ~isempty(doubleLayerTag)
                error('BIOCAD:DoubleLayerMaterial', 'Multiple Double Layer materials require separate controls.');
            end
            doubleLayerTag = tag;
        elseif any(strcmp(regexprep(label, '[ _-]', ''), {'culturemedium','milorga'}))
            mediumTag = tag;
        elseif strcmp(label, 'matrix') || ...
                strcmp(label, 'extracellular matrix') || ...
                strcmp(label, 'matrice extracellulaire')
            matrixTag = tag;
        end
    end
end

function readMaterial(model, tag, conduct, permit)
    if isempty(tag)
        return
    end
    group = model.component('comp1').material(tag).propertyGroup('def');
    conduct.Value = numericProperty(model, ...
        group.getStringArray('electricconductivity'), conduct.Value);
    permit.Value = numericProperty(model, ...
        group.getStringArray('relpermittivity'), permit.Value);
end

function value = numericProperty(model, raw, fallback)
    % Accept plain numbers ('1.5') and COMSOL expressions built from
    % Global Parameters (e.g. 'eps_r_dl' or 'Cdl*e_dl/(S_el*epsilon0_const)').
    if iscell(raw)
        raw = raw{1};
    end
    raw = string(raw);
    if isempty(raw)
        value = fallback;
        return
    end
    expr = strtrim(char(raw(1)));
    value = str2double(expr);
    if ~isfinite(value)
        try
            value = double(model.param.evaluate(expr));
        catch
            value = NaN;
        end
    end
    if ~isfinite(value)
        warning('BIOCAD:MaterialValue', ...
            'Could not evaluate material value "%s"; keeping %g.', expr, fallback);
        value = fallback;
    end
end

function writeMaterial(model, tag, conduct, permit)
    if isempty(tag)
        return
    end
    validateattributes(conduct, {'numeric'}, ...
        {'scalar', 'real', 'finite', 'nonnegative'});
    validateattributes(permit, {'numeric'}, ...
        {'scalar', 'real', 'finite', 'nonnegative'});
    group = model.component('comp1').material(tag).propertyGroup('def');
    group.set('electricconductivity', isotropicTensor(conduct));
    group.set('relpermittivity', isotropicTensor(permit));
end

function tensor = isotropicTensor(value)
    tensor = repmat({'0'}, 1, 9);
    tensor([1 5 9]) = {num2str(value, 16)};
end
