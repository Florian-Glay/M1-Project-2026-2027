%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%                              BIOCAD Program
%                               Release 1.0
%
%   Authors: Dalmas Eugenie - Arbache Remi
%
%   Release 1.0 : April 2021
%
%   Function : Create the approximated IMS cells to a COMSOL model
%
%   Called by : Biocad
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% Create the approximated cells from IMARIS to a COMSOL model.
% Inputs:
%   app - Application calling the function
%   isSaved - Bool true if want to create a .mph file copy of the system with the added cells
% Output:
%   systemModel - COMSOL model where the cells are added
function [systemModel] = buildImarisCells(app, isSaved)
    systemModel = app.loadedModel.model;
    % Verify if IMARIS cells exits from the interface
    if app.cells.filename == ""
        disp("ERROR : Cannot builds cells that does not exist, cells not imported to BIOCAD interface");
        return
    end

    % Handle referential shifts
    geom = app.loadedModel.model.geom('geom1');
    childrenTags = string(geom.feature().tags());
    imsRef = [];    
    % Search for the Imaris referential point
    for i = 1:numel(childrenTags)
        feature = geom.feature(char(childrenTags(i)));    
        label = string(feature.label());    
        if contains(label, "Pt_imaris_referential")
            imsRef = feature;
            break;
        end    
    end
    
    % Translation provided by the user
    offset = [
        app.DistanceToReferentialEditField_X.Value, ...
        app.DistanceToReferentialEditField_Y.Value, ...
        app.DistanceToReferentialEditField_Z.Value
    ];    
    % Convert Imaris coordinates from um to COMSOL units
    geometryUnit = string(geom.lengthUnit());    
    switch geometryUnit    
        case "m"
            unitScale = 1e-6;    
        case "cm"
            unitScale = 1e-4;    
        case "mm"
            unitScale = 1e-3;    
        case {"um", "µm"}
            unitScale = 1;    
        case "nm"
            unitScale = 1e3;    
        otherwise
            error("Unsupported geometry unit: %s", geometryUnit);
    end    
    % Determine reference position
    if ~isempty(imsRef)    
        imsRef_prop = mphgetproperties(imsRef);    
        imsRef_pos = str2double( ...
            split(string(imsRef_prop.p), ','));    
        if numel(imsRef_pos) ~= 3 || ...
                any(~isfinite(imsRef_pos))    
            error("Invalid Imaris reference coordinates.");    
        end    
        referencePosition = reshape(imsRef_pos, 1, 3);    
    else    
        % Use COMSOL origin when no reference point exists
        referencePosition = [0, 0, 0];    
        warning("No Imaris reference point found. Using COMSOL origin.");    
    end

positionShifts = referencePosition - offset * unitScale;
    
    % Load a base COMSOL model
    if isSaved
        % Create a copy of the .mph file to save modifications
        source = app.loadedModel.path; % retrieve system model path
        [modelfolder,modelname,~] = fileparts(source); 
        destination = sprintf("%s\\%s_with_%s_imaris_cells.mph", modelfolder, modelname, app.cells.filename); % copy of .mph has the same name with imaris specified, in the same directory
        copyfile(source, destination, 'f'); % copy the .mph file
        systemModel = mphopen(convertStringsToChars(destination));
        disp(destination);
    else
        % System model loaded
        % systemModel = mphload(app.loadedModel.path);
        systemModel = app.loadedModel.model;
    end
    
    % Add ellipsoidal cells to global model (run each cells)
    for i = 1:app.cells.number
        % Get needed properties of loaded IMARIS cells
        position = app.cells.pos;
        axisA = app.cells.direction.A;
        size = app.cells.size;
        
        % Apply referential shifts to the position of each cell
        position.X(i) = position.X(i) * unitScale ...
            + positionShifts(1);
        
        position.Y(i) = position.Y(i) * unitScale ...
            + positionShifts(2);
        
        position.Z(i) = position.Z(i) * unitScale ...
            + positionShifts(3);
        
        ellipsoidLabel = convertStringsToChars(sprintf("Cell_%d", i)); % name each ellipsoid to Cell_i
        
        systemModel.component('comp1').geom('geom1').create(ellipsoidLabel, 'Ellipsoid'); % Create cell
        systemModel.component('comp1').geom('geom1').feature(ellipsoidLabel).set('selresult', 'on');
        systemModel.component('comp1').geom('geom1').feature(ellipsoidLabel).set('selresultshow', 'dom');
        systemModel.component('comp1').geom('geom1').feature(ellipsoidLabel).set('semiaxes', [size.Y(i) size.Z(i) size.X(i)] * unitScale);
        systemModel.component('comp1').geom('geom1').feature(ellipsoidLabel).set('axistype', 'cartesian');
        systemModel.component('comp1').geom('geom1').feature(ellipsoidLabel).set('axis', axisA{i});   % axis A orientation vector
        systemModel.component('comp1').geom('geom1').feature(ellipsoidLabel).set('semiaxes', [size.Y(i) size.Z(i) size.X(i)]);  % Ellipsoid length on (B,C,A) axis respectively
        
        % Build the created ellipsoid in model
        systemModel.component('comp1').geom('geom1').run(ellipsoidLabel);
        
        % Create gravity center point of each cell
        pointLabel = convertStringsToChars(sprintf("Point_cell_%d", i)); % name each point to Point_Cell_i
        systemModel.component('comp1').geom('geom1').create(pointLabel, 'Point');
        systemModel.component('comp1').geom('geom1').feature(pointLabel).set('p', [position.X(i) position.Y(i) position.Z(i)]);  % Position
        systemModel.component('comp1').geom('geom1').run(pointLabel);
    end 

    % Rebuild the complete geometry
    systemModel.component('comp1').geom('geom1').run();

    % ==========================================
    % ASSIGN ELECTRICAL MATERIAL TO IMARIS CELLS
    % ==========================================
    
    loadingBar.Value = 0.80;
    loadingBar.Message = 'Assigning cell material...';
    
    drawnow;
    
    component = systemModel.component('comp1');
    
    cellDomains = [];
    
    % Retrieve all cellular domains
    for i = 1:app.cells.number
    
        selectionTag = sprintf('geom1_Cell_%d_dom', i);
    
        selectionTags = string(component.selection.tags());
    
        if ~any(selectionTags == selectionTag)
            error("Cell selection not found: %s", selectionTag);
        end
    
        info = mphgetselection( ...
            component.selection(selectionTag));
    
        domains = double(info.entities);
    
        if isempty(domains)
            error("No domain found for cell %d.", i);
        end
    
        cellDomains = [cellDomains, domains(:)'];
    
    end
    
    cellDomains = unique(cellDomains);
    
    fprintf('\n[BIOCAD] Cellular domains:\n');
    disp(cellDomains);
    
    % Create biological material
    materialTag = 'matImarisCells';
    
    materialTags = string(component.material.tags());
    
    if ~any(materialTags == materialTag)
    
        component.material.create(materialTag, 'Common');
    
    end
    
    cellMaterial = component.material(materialTag);
    
    cellMaterial.label('Imaris Biological Cells');
    
    % Assign material to cellular domains
    cellMaterial.selection.set(cellDomains);
    
    % Relative permittivity - illustrative test value
    cellMaterial.propertyGroup('def').set('relpermittivity',...
    {'60','0','0','0','60','0','0','0','60'});
    
    % Electrical conductivity - illustrative test value
    cellMaterial.propertyGroup('def').set('electricconductivity',...
    {'0.5[S/m]','0','0','0','0.5[S/m]','0','0','0','0.5[S/m]'});
    
    fprintf('[BIOCAD] Cell material assigned.\n');
    
    loadingBar.Value = 0.85;
    loadingBar.Message = 'Cell material successfully assigned';
    
    drawnow;
    
    if isSaved
        % Update application model information
        app.loadedModel.model = systemModel;
        app.loadedModel.path = convertStringsToChars(destination);
        app.loadedModel.filename = convertStringsToChars(sprintf("%s_with_%s_imaris_cells.mph", modelname, app.cells.filename));
        mphsave(systemModel, destination); % save model with cells to .mph copy file
        
        uialert(app.UIFigure, sprintf("Succesfully copied model to %s file and added IMARIS cells to COMSOL model.", app.loadedModel.filename), "Action completed", "Icon", "success", "Modal", true);
        return
    end
    uialert(app.UIFigure, sprintf("Succesfully added IMARIS cells to COMSOL model.", app.loadedModel.filename), "Action completed", "Icon", "success", "Modal", true);
end
