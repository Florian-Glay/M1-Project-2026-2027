function varargout = biocadGeometryUI(action, app, varargin)
% Geometry preview and mesh controls shared by Build and study execution.
    switch action
        case 'init'
            initControls(app);
            if hasAppField(app, 'MainTabGroup')
                biocadElectrodeUI('init', app);
            end
        case 'refresh'
            refreshModel(app);
            if hasAppField(app, 'MainTabGroup')
                biocadElectrodeUI('refresh', app);
            end
        case 'density'
            value = round(varargin{1});
            validateattributes(value, {'numeric'}, {'scalar','>=',1,'<=',9});
            app.MeshdensitySlider.Value = value; % legacy saved-study value
            set(controls(app, 'BiocadMeshDensity'), 'Value', value);
            markPending(app);
        case 'selection'
            selected = controls(app, 'BiocadMeshSequence');
            if isempty(app.loadedModel.model) || isempty(selected.Value)
                error('BIOCAD:NoMesh', 'Load a COMSOL model with a mesh first.');
            end
            varargout{1} = selected.Value;
        case 'select'
            selected = controls(app,'BiocadMeshSequence');
            if ismember(varargin{1}, selected.ItemsData)
                selected.Value=varargin{1};
                selectMesh(app);
            end
        case 'busy'
            widgets={controls(app,'BiocadBuildMesh'),controls(app,'BiocadMeshDensity'), ...
                controls(app,'BiocadMeshSequence')};
            if varargin{1}
                values=cellfun(@(h) h.Enable,widgets,'UniformOutput',false);
                setappdata(app.GEOMESTab,'BiocadMeshEnabled',values);
                for k=1:3, widgets{k}.Enable='off'; end
            elseif isappdata(app.GEOMESTab,'BiocadMeshEnabled')
                values=getappdata(app.GEOMESTab,'BiocadMeshEnabled');
                for k=1:3, widgets{k}.Enable=values{k}; end
            end
        case 'build'
            buildPreview(app);
        case 'run'
            tag = biocadGeometryUI('selection', app);
            app.loadedModel.model.geom(char(app.loadedModel.model.mesh(tag).geom())).run();
            biocadMeshSettings('build', app.loadedModel.model, tag, app.MeshdensitySlider.Value);
            varargout{1} = tag;
        case 'preview'
            showGeometry(app);
            showMesh(app);
        otherwise
            error('BIOCAD:GeometryAction', 'Unknown geometry action: %s', action);
    end
end

function initControls(app)
    hidden = {'MeshdensitySlider','MeshdensitySliderLabel', ...
        'MeshnumberEditField','MeshnumberEditFieldLabel','SaveAllFiguresButton_GEOMES'};
    for k=1:numel(hidden), app.(hidden{k}).Visible='off'; end
    if ~isempty(findall(app.GEOMESTab,'Tag','BiocadBuildMesh')), return; end
    panel=app.ToolsPanel_Plot_GEOMES;
    uilabel(panel,'Text','Mesh density','Position',[15 20 90 22]);
    uidropdown(panel,'Tag','BiocadMeshDensity', ...
        'Items',{'Extremely fine','Extra fine','Finer','Fine','Normal', ...
                 'Coarse','Coarser','Extra coarse','Extremely coarse'}, ...
        'ItemsData',1:9,'Value',5,'Enable','off','Position',[110 18 190 26], ...
        'Tooltip','COMSOL predefined element size. Local mesh refinements are preserved.', ...
        'ValueChangedFcn',@(src,~) biocadGeometryUI('density',app,src.Value));
    uilabel(panel,'Tag','BiocadMeshSequenceLabel','Text','Mesh', ...
        'Visible','off','Position',[330 20 40 22]);
    uidropdown(panel,'Tag','BiocadMeshSequence','Items',{''},'Value','', ...
        'Visible','off','Enable','off','Position',[375 18 245 26], ...
        'ValueChangedFcn',@(~,~) selectMesh(app));
    uibutton(panel,'Text','Build','Tag','BiocadBuildMesh','Enable','off', ...
        'Position',[650 15 110 32], ...
        'Tooltip','Build and display the selected mesh without running the study.', ...
        'ButtonPushedFcn',@(~,~) biocadGeometryUI('build',app));
    uilabel(app.GEOMESTab,'Tag','BiocadMeshStatus', ...
        'Text','Load a COMSOL model to preview its geometry.', ...
        'Position',[28 575 880 30],'WordWrap','on');
    blank(app.UIAxesGeometry_GEOMESResult,'Model geometry','No model loaded');
    blank(app.UIAxesMesh_GEOMESResult,'Model mesh','Load a model, then click Build');
end

function refreshModel(app)
    density=controls(app,'BiocadMeshDensity');
    selected=controls(app,'BiocadMeshSequence');
    build=controls(app,'BiocadBuildMesh');
    if isempty(density), return; end
    blank(app.UIAxesMesh_GEOMESResult,'Model mesh','Click Build to generate the mesh');
    if isempty(app.loadedModel.model)
        setappdata(app.GEOMESTab,'BiocadMeshTag','');
        density.Enable='off'; build.Enable='off'; selected.Enable='off';
        selected.Items={''}; selected.ItemsData={}; selected.Value='';
        selected.Visible='off'; set(controls(app,'BiocadMeshSequenceLabel'),'Visible','off');
        blank(app.UIAxesGeometry_GEOMESResult,'Model geometry','No model loaded');
        status(app,'Load a COMSOL model to preview its geometry.');
        return;
    end
    blank(app.UIAxesGeometry_GEOMESResult,'Model geometry','Loading geometry...');
    try
        model=app.loadedModel.model;
        tags=cellstr(string(model.mesh.tags()));
        tags=tags(:)';
        % BIOCAD solves geom1. Exclude unrelated components/workplane meshes.
        keep=cellfun(@(tag) strcmp(char(model.mesh(tag).geom()),'geom1'),tags);
        tags=tags(keep);
        if isempty(tags)
            setappdata(app.GEOMESTab,'BiocadMeshTag','');
            density.Enable='off'; build.Enable='off'; selected.Enable='off';
            selected.ItemsData={}; selected.Items={''}; selected.Value='';
            selected.Visible='off';
            set(controls(app,'BiocadMeshSequenceLabel'),'Visible','off');
            showGeometry(app);
            status(app,'This model has no mesh for geom1. Create a mesh sequence in COMSOL.');
            return;
        end
        preferred=tags{1};
        studyTag=sprintf('std%d',round(app.StudynumberEditField.Value));
        native=contains(string(app.loadedModel.filename),'26_04_02_TiC_elec','IgnoreCase',true);
        if native, studyTag='std3'; end
        try
            candidate=char(model.study(studyTag).feature('freq').mesh('geom1'));
            if ismember(candidate,tags), preferred=candidate; end
        catch
            % Models without an explicit mesh assignment use their first mesh.
        end
        labels=cellfun(@(tag) sprintf('%s (%s)',char(model.mesh(tag).label()),tag), ...
            tags,'UniformOutput',false);
        selected.ItemsData={}; selected.Items=labels; selected.ItemsData=tags;
        selected.Value=preferred;
        selected.Enable='on';
        if native, selected.Enable='off'; end % std3 explicitly uses mesh3
        selected.Visible=onoff(numel(tags)>1);
        set(controls(app,'BiocadMeshSequenceLabel'),'Visible',selected.Visible);
        density.Enable='on'; build.Enable='on';
        selectMesh(app);
        showGeometry(app);
    catch ME
        build.Enable='off';
        blank(app.UIAxesGeometry_GEOMESResult,'Model geometry','Geometry preview unavailable');
        status(app,['Geometry preview unavailable: ' ME.message]);
        warning('BIOCAD:GeometryPreview','%s',ME.message);
    end
end

function selectMesh(app)
    tag=biocadGeometryUI('selection',app);
    setappdata(app.GEOMESTab,'BiocadMeshTag',tag);
    try
        level=biocadMeshSettings('read',app.loadedModel.model,tag);
    catch
        level=5;
    end
    biocadGeometryUI('density',app,level);
    number=sscanf(tag,'mesh%d');
    if ~isempty(number), app.MeshnumberEditField.Value=number; end
end

function markPending(app)
    blank(app.UIAxesMesh_GEOMESResult,'Model mesh','Click Build to apply the selected size');
    status(app,'Mesh settings changed. Click Build to generate the preview.');
end

function buildPreview(app)
    build=controls(app,'BiocadBuildMesh');
    density=controls(app,'BiocadMeshDensity');
    selected=controls(app,'BiocadMeshSequence');
    previous={build.Enable,density.Enable,selected.Enable,app.RunButton.Enable};
    build.Enable='off'; density.Enable='off'; selected.Enable='off'; app.RunButton.Enable='off';
    cleanup=onCleanup(@() restoreControls(app,previous));
    dlg=uiprogressdlg(app.UIFigure,'Title','Build mesh', ...
        'Message','Building geometry and mesh...','Indeterminate','on');
    closeDialog=onCleanup(@() delete(dlg));
    drawnow;
    try
        biocadGeometryUI('run',app);
        biocadGeometryUI('preview',app);
    catch ME
        blank(app.UIAxesMesh_GEOMESResult,'Model mesh','Mesh build failed');
        status(app,['Build failed: ' ME.message]);
        uialert(app.UIFigure,ME.message,'Mesh build error','Icon','error');
    end
end

function restoreControls(app,previous)
    if ~isvalid(app.UIFigure), return; end
    set(controls(app,'BiocadBuildMesh'),'Enable',previous{1});
    set(controls(app,'BiocadMeshDensity'),'Enable',previous{2});
    set(controls(app,'BiocadMeshSequence'),'Enable',previous{3});
    app.RunButton.Enable=previous{4};
end

function showGeometry(app)
    renderModel(app,'geometry',app.UIAxesGeometry_GEOMESResult);
    title(app.UIAxesGeometry_GEOMESResult, ...
        ['Model geometry - ' char(app.loadedModel.filename)],'Interpreter','none');
end

function showMesh(app)
    tag=biocadGeometryUI('selection',app);
    renderModel(app,'mesh',app.UIAxesMesh_GEOMESResult);
    mesh=app.loadedModel.model.mesh(tag);
    title(app.UIAxesMesh_GEOMESResult,['Model mesh - ' tag],'Interpreter','none');
    status(app,sprintf('%s | %s | %d nodes / %d elements', ...
        char(app.loadedModel.filename),tag,mesh.getNumVertex(),mesh.getNumElem()));
end

function renderModel(app,kind,target)
    % LiveLink supports standard axes reliably; copy its graphics into UIAxes.
    fig=figure('Visible','off','HandleVisibility','off');
    cleanup=onCleanup(@() delete(fig));
    ax=axes(fig);
    model=app.loadedModel.model;
    if strcmp(kind,'geometry')
        mphgeom(model,'geom1','parent',ax,'facemode','on','facealpha',0.35);
    else
        tag=biocadGeometryUI('selection',app);
        mphmesh(model,tag,'parent',ax,'facealpha',0.65);
    end
    cla(target,'reset');
    copyobj(ax.Children,target);
    colormap(target,colormap(ax));
    unit=char(model.geom('geom1').lengthUnit());
    xlabel(target,['X (' unit ')']); ylabel(target,['Y (' unit ')']); zlabel(target,['Z (' unit ')']);
    axis(target,'equal','tight'); grid(target,'on');
    if model.geom('geom1').getSDim()==3, view(target,3); else, view(target,2); end
end

function blank(ax,heading,message)
    cla(ax); title(ax,heading);
    text(ax,0.5,0.5,message,'Units','normalized','HorizontalAlignment','center');
end

function handle=controls(app,tag)
    handle=findall(app.GEOMESTab,'Tag',tag);
end

function status(app,message)
    set(controls(app,'BiocadMeshStatus'),'Text',message);
end

function value=onoff(flag)
    if flag, value='on'; else, value='off'; end
end

function value=hasAppField(app,name)
    value=(isstruct(app) && isfield(app,name)) || (isobject(app) && isprop(app,name));
end
