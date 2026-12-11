%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%                              BIOCAD Program
%                               Release 1.0
%
%   Authors: Vincent Senez
%   
%   Release 1.0 : January 2019
%   Refactored  : March 2026
%
%   Routine RechercheIndice3D called by Compute.m 
%
%   Function:   Look for the number of the Point PT1, PT2, PT3, ... in the
%               global mesh, Flag the domains, Fix the conductivity & 
%               & permittivity of each domain
%
%   Remark: RAS 
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function [tlm,model]=RechercheIndice3Dnew(tlm,model)

    % Récupération des données de maillage globales
    global fem_mesh_p; % Noeuds (coordonnées)
    global fem_mesh_t; % Domaines
    global fem_mesh_e;
    global fem_mesh_f;
    global fem_mesh_f_entity;

    fprintf('\n\t . Recherche des indices du maillage ...');

    % --- 1. EXTRACTION DES COORDONNÉES CIBLES (HORS BOUCLE) ---
    % On récupère les coordonnées une seule fois pour gagner en vitesse
    scale = tlm.var.scale;
    selectedPair = isfield(tlm.conf, 'electrodeSelection') && ...
        isstruct(tlm.conf.electrodeSelection) && ...
        isfield(tlm.conf.electrodeSelection, 'sourceElectrode') && ...
        isfield(tlm.conf.electrodeSelection, 'returnElectrode');
    facePair = selectedPair && (...
        isFaceElectrode(tlm.conf.electrodeSelection.sourceElectrode) || ...
        isFaceElectrode(tlm.conf.electrodeSelection.returnElectrode));
    if ~selectedPair
    
    % Points d'intérêt 
    try
        coord_pt1 = model.component('comp1').geom('geom1').obj('pt1').getVertexCoord() * scale;
        coord_pt2 = model.component('comp1').geom('geom1').obj('pt2').getVertexCoord() * scale;
    catch
        error('Erreur : Les points de repère (pt1, pt2) sont introuvables dans le modèle COMSOL.');
    end

    % --- 2. FONCTION DE RECHERCHE DE NOEUD (VECTORISÉE) ---
    % Cette fonction interne trouve l'indice du nœud le plus proche d'une coordonnée [x;y;z]
    find_node = @(target) find_nearest_node(fem_mesh_p, target);

    % Identification des points clés 
    tlm.ind.pt.elec1 = find_node(coord_pt1); % Point sur l'électrode de masse
    tlm.ind.pt.elec2 = find_node(coord_pt2); % Point sur l'électrode terminale


    end

    % Resolve the COMSOL 3D selections and assign each domain its properties.

    % Determine the physical regions from COMSOL selections, not domain count.
    tlm.ind.dom.DoubleLayer = [];
    % Some imported COMSOL models, including TiC, do not expose the
    % historical "MilOrg" selection. Resolve it when available, then infer
    % the medium from the remaining mesh domains after electrode/optional
    % regions have been identified.
    tlm.ind.dom.MilOrga = getDomainsByLabel(model, 'MilOrg', false);
    if ~selectedPair
        tlm.ind.dom.elec1 = getDomainsByLabel(model, 'Electrode1');
        tlm.ind.dom.elec2 = getDomainsByLabel(model, 'Electrode2');
    end
    if selectedPair
        returnDomains = selectedDomainEntities(tlm.conf.returnElectrode);
        sourceDomains = selectedDomainEntities(tlm.conf.sourceElectrode);
        returnBoundaries = selectedBoundaryEntities(tlm.conf.returnElectrode);
        sourceBoundaries = selectedBoundaryEntities(tlm.conf.sourceElectrode);
        if ~facePair && (isempty(returnDomains) || isempty(sourceDomains) || ...
                any(ismember(returnDomains, sourceDomains)))
            error('BIOCAD:ElectrodePair', 'The selected electrodes must contain two different 3D domains.');
        end
        tlm.ind.dom.elec1 = returnDomains;
        tlm.ind.dom.elec2 = sourceDomains;
        tlm.ind.electrodeNodes = struct();
        if ~isempty(returnBoundaries)
            tlm.ind.electrodeNodes.elec1 = findNodesForBoundaries( ...
                fem_mesh_f, fem_mesh_f_entity, returnBoundaries, size(fem_mesh_p, 2));
            tlm.ind.pt.elec1 = chooseReferenceNode(fem_mesh_p, tlm.ind.electrodeNodes.elec1);
        else
            tlm.ind.pt.elec1 = findNodeForDomains(fem_mesh_p, fem_mesh_e, fem_mesh_t, returnDomains);
        end
        if ~isempty(sourceBoundaries)
            tlm.ind.electrodeNodes.elec2 = findNodesForBoundaries( ...
                fem_mesh_f, fem_mesh_f_entity, sourceBoundaries, size(fem_mesh_p, 2));
            tlm.ind.pt.elec2 = chooseReferenceNode(fem_mesh_p, tlm.ind.electrodeNodes.elec2);
        else
            tlm.ind.pt.elec2 = findNodeForDomains(fem_mesh_p, fem_mesh_e, fem_mesh_t, sourceDomains);
        end
        if isfield(tlm.conf.electrodeSelection, 'allDomainEntities')
            allElectrodeDomains = double(tlm.conf.electrodeSelection.allDomainEntities(:).');
        else
            allElectrodeDomains = [returnDomains sourceDomains];
        end
    else
        allElectrodeDomains = [tlm.ind.dom.elec1(:); tlm.ind.dom.elec2(:)].';
    end

    regions = cell(0, 2);
    if ~isempty(tlm.ind.dom.elec1)
        regions(end + 1, :) = {tlm.ind.dom.elec1, 'electrode'}; %#ok<AGROW>
    end
    if ~isempty(tlm.ind.dom.elec2)
        regions(end + 1, :) = {tlm.ind.dom.elec2, 'electrode'}; %#ok<AGROW>
    end
    if selectedPair
        unusedElectrodes = setdiff(allElectrodeDomains, [returnDomains sourceDomains]);
        if ~isempty(unusedElectrodes)
            regions(end + 1, :) = {unusedElectrodes, 'electrode'};
        end
    end
    optional = {
        'DoubleLayer', 'DoubleLayer';
        'Matrix',      'MilOrgb';
        'PDMS',        'PDMS';
        'Glass',       'Glass';
        'Plastic Cap', 'Plastic_Cap';
        'Double_layer', 'DoubleLayer'
    };
    for k = 1:size(optional, 1)
        domains = getDomainsByLabel(model, optional{k, 1}, false);
        if ~isempty(domains)
            if ~isfield(tlm.var.sig, optional{k, 2}) || ...
                    ~isfield(tlm.var.eps, optional{k, 2})
                % No BIOCAD GUI field for this region (e.g. Double_layer):
                % use the COMSOL material so FEM and SPICE share parameters.
                [sigMat, epsMat] = getMaterialProps(model, optional{k, 1}, tlm.var.eps0);
                if isempty(sigMat)
                    error('Parametres electriques manquants pour "%s".', optional{k, 1});
                end
                tlm.var.sigComsol.(optional{k, 2}) = sigMat;
                if sigMat <= 0
                    % A purely capacitive layer leaves no DC path, which makes
                    % the SPICE operating point singular. Negligible leakage.
                    sigMat = 1e-9;
                    fprintf('\n\t ! sigma("%s") = 0 -> 1e-9 S/m pour SPICE (DC path)', optional{k, 1});
                end
                tlm.var.sig.(optional{k, 2}) = sigMat;
                tlm.var.eps.(optional{k, 2}) = epsMat;
                fprintf('\n\t . %s : sigma = %g S/m, epsr = %g (materiau COMSOL)', ...
                    optional{k, 1}, sigMat, epsMat / tlm.var.eps0);
            end
            tlm.ind.dom.(optional{k, 2}) = domains;
            regions(end + 1, :) = {domains, optional{k, 2}}; %#ok<AGROW>
        end
    end

    if isempty(tlm.ind.dom.MilOrga)
        assigned = [];
        for k = 1:size(regions, 1)
            assigned = [assigned, double(regions{k, 1}(:).')]; %#ok<AGROW>
        end
        meshDomains = unique(double(fem_mesh_t(:)).');
        tlm.ind.dom.MilOrga = setdiff(meshDomains, unique(assigned));
        if isempty(tlm.ind.dom.MilOrga)
            error(['No medium domain was identified for the 3D model. ' ...
                'Create a COMSOL selection named "MilOrg" or assign a material domain.']);
        end
        warning('BIOCAD:MediumSelectionFallback', ...
            'COMSOL selection "MilOrg" was not found; using remaining non-electrode domains: %s.', ...
            mat2str(tlm.ind.dom.MilOrga));
    end
    regions = [{tlm.ind.dom.MilOrga, 'MilOrga'}; regions];

    assigned = [];
    for k = 1:size(regions, 1)
        domains = regions{k, 1};
        overlap = intersect(assigned, domains);
        if ~isempty(overlap)
            error('BIOCAD:OverlappingMaterials', ...
                'Domains assigned to multiple electrical regions: %s.', mat2str(overlap));
        end
        tlm.dom.sig(domains) = tlm.var.sig.(regions{k, 2});
        tlm.dom.eps(domains) = tlm.var.eps.(regions{k, 2});
        assigned = [assigned, domains(:)']; %#ok<AGROW>
    end
    missing = setdiff(unique(double(fem_mesh_t(:))), unique(assigned));
    if ~isempty(missing)
        error('Domaines du maillage sans proprietes electriques : %s. Verifiez les selections COMSOL.', ...
            mat2str(missing(:)'));
    end
end

    % --- FONCTION AUXILIAIRE DE RECHERCHE ---
function idx = find_nearest_node(mesh_p, target)
    % Calcule la distance euclidienne carrée entre le target et tous les points du maillage
    % mesh_p est 3xN, target est 3x1
    dists = sum((mesh_p - target).^2, 1);
    [min_dist, idx] = min(dists);
    
    % Sécurité : si le point est à plus de 1 micron, on prévient
    if min_dist > (1e-6)^2
        warning('Le nœud le plus proche est très éloigné du point cible (dist^2 = %g)', min_dist);
    end
end

function idx = findNodeForDomains(mesh_p, mesh_e, mesh_t, domains)
    mask = ismember(double(mesh_t(:)), double(domains(:)));
    if ~any(mask)
        error('BIOCAD:ElectrodeMesh', 'No mesh element was found for the selected electrode domain.');
    end
    nodeIds = unique(double(mesh_e(:, mask))) + 1;
    nodeIds = nodeIds(nodeIds >= 1 & nodeIds <= size(mesh_p, 2));
    center = mean(double(mesh_p(:, nodeIds)), 2);
    [~, local] = min(sum((double(mesh_p(:, nodeIds)) - center).^2, 1));
    idx = nodeIds(local);
end

function nodes = findNodesForBoundaries(mesh_f, mesh_f_entity, boundaries, nodeCount)
    if isempty(mesh_f) || isempty(mesh_f_entity)
        error('BIOCAD:ElectrodeMesh', ['The selected electrode is a COMSOL face, but the boundary ' ...
            'mesh/entity mapping is unavailable. Rebuild the mesh and try again.']);
    end
    connectivity = double(mesh_f);
    entityIds = double(mesh_f_entity(:));
    if size(connectivity, 2) ~= numel(entityIds) && size(connectivity, 1) == numel(entityIds)
        connectivity = connectivity.';
    end
    if size(connectivity, 2) ~= numel(entityIds)
        error('BIOCAD:ElectrodeMesh', 'Boundary mesh connectivity and entity IDs have inconsistent sizes.');
    end
    mask = ismember(entityIds, double(boundaries(:)));
    if ~any(mask)
        error('BIOCAD:ElectrodeMesh', 'No mesh face was found for the selected COMSOL electrode boundary.');
    end
    nodes = unique(connectivity(:, mask)) + 1;
    nodes = nodes(nodes >= 1 & nodes <= nodeCount);
    if isempty(nodes)
        error('BIOCAD:ElectrodeMesh', 'The selected COMSOL electrode boundary contains no mesh node.');
    end
end

function idx = chooseReferenceNode(mesh_p, nodes)
    nodes = double(nodes(:));
    center = mean(double(mesh_p(:, nodes)), 2);
    [~, local] = min(sum((double(mesh_p(:, nodes)) - center).^2, 1));
    idx = nodes(local);
end

function domains = selectedDomainEntities(electrode)
    if isFaceElectrode(electrode)
        domains = [];
    elseif isfield(electrode, 'domainEntities') && ~isempty(electrode.domainEntities)
        domains = double(electrode.domainEntities(:).');
    elseif isfield(electrode, 'entities')
        domains = double(electrode.entities(:).');
    else
        domains = [];
    end
end

function boundaries = selectedBoundaryEntities(electrode)
    boundaries = [];
    if isFaceElectrode(electrode) && isfield(electrode, 'entities')
        boundaries = double(electrode.entities(:).');
    end
end

function tf = isFaceElectrode(electrode)
    tf = isstruct(electrode) && isfield(electrode, 'dimension') && ...
        ~isempty(electrode.dimension) && double(electrode.dimension) == 2;
end

function domains = getDomainsByLabel(model, targetLabel, required)
    if nargin < 3
        required = true;
    end
    component = model.component('comp1');
    tags = string(component.selection.tags());
    domains = [];
    found = false;
    for i = 1:numel(tags)
        tag = char(tags(i));
        sel = component.selection(tag);
        label = char(sel.label());
        if strcmpi(strtrim(label), targetLabel)
            if found
                error('Plusieurs selections portent le nom "%s".', ...
                    targetLabel);
            end
            info = mphgetselection(sel);
            if info.dimension ~= 3
                error('La selection "%s" doit contenir des domaines 3D.', ...
                    targetLabel);
            end
            domains = double(info.entities);
            found = true;
        end
    end
    % Geometry-generated selections are not always exposed by
    % component.selection.tags(). The material carries the same domain set.
    % This also supports imported models whose medium is stored only as a
    % material selection (as in several TiC files).
    if ~found
        materialTags = string(component.material.tags());
        for i = 1:numel(materialTags)
            material = component.material(char(materialTags(i)));
            if strcmpi(strtrim(char(material.label())), targetLabel)
                info = mphgetselection(material.selection);
                if info.dimension ~= 3
                    error('Le materiau "%s" doit couvrir des domaines 3D.', targetLabel);
                end
                domains = double(info.entities);
                found = true;
                break;
            end
        end
    end
    if ~found
        if required
            error('Selection COMSOL "%s" introuvable.', targetLabel);
        end
        return;
    end
    if isempty(domains)
        error('La selection "%s" est vide.', targetLabel);
    end
    fprintf('\nSelection %s : ', targetLabel);
    fprintf('%d ', domains);
end

function [sig, eps] = getMaterialProps(model, label, eps0)
% Read conductivity and relative permittivity of a COMSOL material by label.
    sig = []; eps = [];
    component = model.component('comp1');
    materialTags = string(component.material.tags());
    for i = 1:numel(materialTags)
        material = component.material(char(materialTags(i)));
        if strcmpi(strtrim(char(material.label())), label)
            pg = material.propertyGroup('def');
            sExpr = string(pg.getStringArray('electricconductivity'));
            eExpr = string(pg.getStringArray('relpermittivity'));
            sig = evalComsolExpr(model, sExpr(1));
            eps = evalComsolExpr(model, eExpr(1)) * eps0;
            return;
        end
    end
end

function v = evalComsolExpr(model, expr)
    expr = char(expr);
    try
        v = double(mphevaluate(model, expr));
    catch
        v = double(model.param.evaluate(expr));
    end
end
