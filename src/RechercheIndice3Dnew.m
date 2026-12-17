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
    tlm.conf.fourPoint = false; % Recompute for this run, never reuse old probes.
    tlm.ind = struct();
    tlm.var.probes = [];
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

    % tlm is global and survives from one study to the next: start the
    % indices afresh, or a domain found in the previous model (for example
    % the Case 4 "Matrix") is kept for a model that has none, and the
    % analytical solution then uses the wrong slabs.
    tlm.ind = struct();

    % Identification des points clés
    tlm.ind.pt.elec1 = find_node(coord_pt1); % Point sur l'électrode de masse
    tlm.ind.pt.elec2 = find_node(coord_pt2); % Point sur l'électrode terminale

    end % Legacy point-based electrodes.

    % Resolve the COMSOL 3D selections and assign each domain its properties.

    % Determine the physical regions from COMSOL selections, not domain count.
    tlm.ind.dom.DoubleLayer = [];
    % Semantic regions are used for geometry only; never infer electrical
    % properties from unrecognized display labels.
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
    end

<<<<<<< HEAD
    regions = {
        tlm.ind.dom.MilOrga, 'MilOrga';
        tlm.ind.dom.elec1,   'electrode';
        tlm.ind.dom.elec2,   'electrode'
    };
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
=======
    % Resolve optional probes after the actual source/return nodes are known.
    probeTags = {'pt3','pt4'};
    explicitProbes = isfield(tlm.conf,'probeTags');
    if explicitProbes, probeTags = tlm.conf.probeTags; end
    if tlm.conf.points==4 && (~explicitProbes || isempty(probeTags))
        probeTags={'pt3','pt4'}; explicitProbes=true;
    end
    if ~isempty(probeTags)
        assert(numel(probeTags)==2,'BIOCAD:Probes','Select exactly two probe points.');
        coords = [];
        try
            for k=1:2
                tag = char(probeTags{k});
                coords(:,k)=resolveGeometryProbeCoord(model, tag)*scale;
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
            end
        catch ME
            coords=zeros(3,2);
            terminalNodes = cell(1,2);
            resolved = true;
            for k=1:2
                tag = char(probeTags{k});
                try
                    coords(:,k)=resolveGeometryProbeCoord(model, tag)*scale;
                    terminalNodes{k}=[];
                catch
                    [coord, terminalNodes{k}] = terminalProbeCoord(model, tag, fem_mesh_p, fem_mesh_f, fem_mesh_f_entity);
                    if isempty(coord)
                        resolved = false;
                        break
                    end
                    coords(:,k)=coord;
                end
            end
            if ~resolved
                if explicitProbes
                    error('BIOCAD:Probes','Cannot read the selected probes: %s',ME.message);
                end
                coords=[];
            else
                tlm.var.probeTerminalNodes = terminalNodes;
            end
        end
        if ~isempty(coords)
            sourcePosition=fem_mesh_p(:,tlm.ind.pt.elec2);
            [~,order]=sort(sum((coords-sourcePosition).^2,1));
            probeSrc=coords(:,order(1)); probeRet=coords(:,order(2));
            tlm.ind.pt.mesu2=find_nearest_node(fem_mesh_p,probeSrc);
            tlm.ind.pt.mesu1=find_nearest_node(fem_mesh_p,probeRet);
            assert(tlm.ind.pt.mesu1~=tlm.ind.pt.mesu2,'BIOCAD:Probes','The probes fall on the same mesh node.');
            tlm.var.ptCoord.mesu2=probeSrc; tlm.var.ptCoord.mesu1=probeRet;
            tlm.var.probeTagSrc=char(probeTags{order(1)});
            tlm.var.probeTagRet=char(probeTags{order(2)});
            tlm.var.EcartementSonde=norm(probeSrc-probeRet);
            tlm.var.probes=struct('high',probeSrc/scale,'low',probeRet/scale,'spacing',norm(probeSrc-probeRet));
            tlm.conf.fourPoint=true;
        end
    end

    % COMSOL's material selections are authoritative. Display names must
    % never turn insulating glass/PDMS into conductive culture medium.
    tiedDomains=[];
    if ~isfield(tlm.conf,'idealElectrodes') || tlm.conf.idealElectrodes
        tiedDomains=[tlm.ind.dom.elec1(:);tlm.ind.dom.elec2(:)];
    end
    [tlm.dom.sig, tlm.dom.eps, tlm.dom.materialTags] = ...
        readComsolDomainMaterials(model, fem_mesh_t, tiedDomains);
    optional = {'DoubleLayer','DoubleLayer'; 'Matrix','MilOrgb'; ...
        'PDMS','PDMS'; 'Glass','Glass'; 'Plastic Cap','Plastic_Cap'};
    for k=1:size(optional,1)
        domains=getDomainsByLabel(model,optional{k,1},false);
        if ~isempty(domains), tlm.ind.dom.(optional{k,2})=domains; end
    end
    tlm.ind.floatingElectrodeNodes = readFloatingElectrodeNodes( ...
        model, fem_mesh_e, fem_mesh_t, fem_mesh_f, fem_mesh_f_entity);

end

function [coord, nodes] = terminalProbeCoord(model, tag, mesh_p, mesh_f, mesh_f_entity)
    coord=[]; nodes=[];
    try
        feature=model.component('comp1').physics('ec').feature(tag);
        info=mphgetselection(feature.selection());
        nodes=findNodesForBoundaries(mesh_f, mesh_f_entity, info.entities, size(mesh_p,2));
        coord=mean(double(mesh_p(:,nodes)),2);
    catch
    end
end

function coord = resolveGeometryProbeCoord(model, tag)
% Resolve a geometry Point or a workplane object encoded as feature/object.
% Example: wp4/arr1(2,1) is one of the four TiC PU squares.
    geom = model.component('comp1').geom('geom1');
    if contains(tag, '/')
        parts = strsplit(tag, '/');
        if numel(parts) < 2, error('BIOCAD:ProbeGeometry','Invalid probe tag.'); end
        sequence = geom.feature(parts{1}).geom();
        bb = double(sequence.obj(strjoin(parts(2:end), '/')).getBoundingBox());
        if numel(bb) >= 6
            coord = [mean(bb(1:2)); mean(bb(3:4)); mean(bb(5:6))];
        elseif numel(bb) >= 4
            coord = [mean(bb(1:2)); mean(bb(3:4)); 0];
        else
            error('BIOCAD:ProbeGeometry','Invalid probe object.');
        end
    else
        coord = double(geom.obj(tag).getVertexCoord());
        coord = coord(:);
    end
    if numel(coord) ~= 3 || any(~isfinite(coord))
        error('BIOCAD:ProbeGeometry','Invalid probe coordinates.');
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
        if strcmp(canonicalLabel(label), canonicalLabel(targetLabel))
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
<<<<<<< HEAD
    if ~found && any(strcmpi(targetLabel, {'Matrix', 'Double_layer'}))
        materialTags = string(component.material.tags());
        for i = 1:numel(materialTags)
            material = component.material(char(materialTags(i)));
            if strcmpi(strtrim(char(material.label())), targetLabel)
=======
    % This also supports imported models whose medium is stored only as a
    % material selection (as in several TiC files).
    if ~found
        materialTags = string(component.material.tags());
        for i = 1:numel(materialTags)
            material = component.material(char(materialTags(i)));
            if strcmp(canonicalLabel(char(material.label())), canonicalLabel(targetLabel))
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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

<<<<<<< HEAD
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
=======
function value = canonicalLabel(value)
    value=lower(regexprep(char(value),'[^a-zA-Z0-9]',''));
    if any(strcmp(value,{'culturemedium','milorga','milorg'})), value='medium'; end
    if startsWith(value,'pdms'), value='pdms'; end
    if startsWith(value,'glass'), value='glass'; end
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
end
