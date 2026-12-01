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

    fprintf('\n\t . Recherche des indices du maillage ...');

    % --- 1. EXTRACTION DES COORDONNÉES CIBLES (HORS BOUCLE) ---
    % On récupère les coordonnées une seule fois pour gagner en vitesse
    scale = tlm.var.scale;
    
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


    % --- 3. RÉCUPÉRATION DES ENSEMNLES DE DOMAINES VIA SÉLECTIONS COMSOL ---
    % L'ordre des sélections est important sur COMSOL

    if numel(unique(fem_mesh_t(:))) == 3
        domaines_MilOrga = getDomainsByLabel(model, 'MilOrg');
        domaines_elec1 = getDomainsByLabel(model, 'Electrode1');
        domaines_elec2 = getDomainsByLabel(model, 'Electrode2');

        % Création de variables - Ce sont des vecteurs d'indices de domaines
        tlm.ind.dom.MilOrga = domaines_MilOrga;
        tlm.ind.dom.elec1 = domaines_elec1;
        tlm.ind.dom.elec2 = domaines_elec2;

        % Assignation de l'Électrode 1 
        tlm.dom.sig(domaines_elec1) = tlm.var.sig.electrode;
        tlm.dom.eps(domaines_elec1) = tlm.var.eps.electrode;

        % Assignation de l'Électrode 2
        tlm.dom.sig(domaines_elec2) = tlm.var.sig.electrode;
        tlm.dom.eps(domaines_elec2) = tlm.var.eps.electrode;

        % Assignation du Milieu Organique (Fluide)
        tlm.dom.sig(domaines_MilOrga) = tlm.var.sig.MilOrga;
        tlm.dom.eps(domaines_MilOrga) = tlm.var.eps.MilOrga;
    else
        domaines_MilOrga = getDomainsByLabel(model, 'MilOrg');
        domaines_elec1 = getDomainsByLabel(model, 'Electrode1');
        domaines_elec2 = getDomainsByLabel(model, 'Electrode2');
        domaines_PDMS = getDomainsByLabel(model, 'PDMS');
        domaines_Glass = getDomainsByLabel(model, 'Glass');
        domaines_Cap = getDomainsByLabel(model, 'Plastic Cap');

        % Création de variables - Ce sont des vecteurs d'indices de domaines
        tlm.ind.dom.MilOrga = domaines_MilOrga;
        tlm.ind.dom.elec1 = domaines_elec1;
        tlm.ind.dom.elec2 = domaines_elec2;

        % Assignation de l'Électrode 
        tlm.dom.sig(domaines_elec1) = tlm.var.sig.electrode;
        tlm.dom.eps(domaines_elec1) = tlm.var.eps.electrode;
        tlm.dom.sig(domaines_elec2) = tlm.var.sig.electrode;
        tlm.dom.eps(domaines_elec2) = tlm.var.eps.electrode;

        % Assignation du Milieu Organique (Fluide)
        tlm.dom.sig(domaines_MilOrga) = tlm.var.sig.MilOrga;
        tlm.dom.eps(domaines_MilOrga) = tlm.var.eps.MilOrga;

        % Assignation du PDMS
        tlm.dom.sig(domaines_PDMS) = tlm.var.sig.PDMS;
        tlm.dom.eps(domaines_PDMS) = tlm.var.eps.PDMS;

        % Assignation du Plastic Cap
        tlm.dom.sig(domaines_Cap) = tlm.var.sig.Plastic_Cap;
        tlm.dom.eps(domaines_Cap) = tlm.var.eps.Plastic_Cap;

        % Assignation du Glass
        tlm.dom.sig(domaines_Glass) = tlm.var.sig.Glass;
        tlm.dom.eps(domaines_Glass) = tlm.var.eps.Glass;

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

function domains = getDomainsByLabel(model, targetLabel)
    component = model.component('comp1');
    tags = component.selection.tags();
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
    if ~found
        error('Selection COMSOL "%s" introuvable.', targetLabel);
    end
    if isempty(domains)
        error('La selection "%s" est vide.', targetLabel);
    end
    fprintf('\nSelection %s : ', targetLabel);
    fprintf('%d ', domains);
end