function [tlm,model]=CalculRC3D(tlm,model)
% Galerkin bulk circuit; use quadratic fields outside verified layer stacks.
    global fem_mesh_p fem_mesh_t fem_mesh_e;
    % The current mesh API uses 4 x Nt zero-based connectivity and Nt domains.
    % Use the Galerkin weak form for continuous bulk media. The former
    % interface implementation used an incompatible old mesh layout.
    if tlm.conf.Cell ~= 0
        error('BIOCAD:UnsupportedMembranes', ...
            '3D membrane interfaces need an explicit surface assembly before SPICE simulation.');
    end
    if ~isfield(tlm.conf,'elementOrder') || isequal(tlm.conf.elementOrder,'auto')
        tlm.conf.elementOrder=2;
        try
            [~,~,layerDomains]=planarMeshLayers(double(fem_mesh_p),double(fem_mesh_e)+1,double(fem_mesh_t));
            electrodeDomains=[tlm.ind.dom.elec1(:);tlm.ind.dom.elec2(:)];
            if numel(electrodeDomains)==2 && isequal(sort(electrodeDomains),sort(layerDomains([1 end]).')) && ...
                    (~isfield(tlm.ind,'floatingElectrodeNodes') || isempty(tlm.ind.floatingElectrodeNodes))
                tlm.conf.elementOrder=1; % exact piecewise affine field
            end
        catch ME
            if ~strcmp(ME.identifier,'BIOCAD:AnalyticalGeometry'), rethrow(ME); end
        end
    end
    vertexCount=size(fem_mesh_p,2); edges=[];
    if tlm.conf.elementOrder==2
        [G,C,fem_mesh_p,edges] = assembleQuadraticTetAdmittance(double(fem_mesh_p), ...
            double(fem_mesh_e)+1, double(fem_mesh_t), tlm.dom.sig, tlm.dom.eps);
    elseif tlm.conf.elementOrder==1
        [G,C] = assembleTetAdmittance(double(fem_mesh_p), ...
            double(fem_mesh_e)+1, double(fem_mesh_t), tlm.dom.sig, tlm.dom.eps);
    else
        error('BIOCAD:ElementOrder','Supported tetrahedron orders: 1 and 2.');
    end
    [a,b]=find(triu(spones(G)+spones(C),1));
    idx=sub2ind(size(G),a,b);
    tlm.bulk=struct('nodes',[a,b],'conductance',full(-G(idx)), ...
        'capacitance',full(-C(idx)));
<<<<<<< HEAD
    tlm.conf.bulkP1 = true;
=======
    tlm.conf.bulkP1 = tlm.conf.elementOrder==1;
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2

    % Ideal electrodes (same as the COMSOL "Domain Terminal"): every mesh
    % node of an electrode domain is held at the electrode potential.
    % Without this, the source drives a single node of the electrode block
    % and the spreading resistance around that node adds an error that
    % grows as the mesh is refined.
    % The electrode's own R/C elements are kept: they carry no current once
    % both ends are tied, and they keep every node connected for Xyce.
    tlm.bulk.ties = electrodeTies(tlm, double(fem_mesh_e)+1, double(fem_mesh_t));
<<<<<<< HEAD
=======
    % A material-free terminal is valid only if all its vertices are tied.
    if isfield(tlm.dom,'materialTags')
        idealDomains=find(startsWith(tlm.dom.materialTags,'ideal-terminal:'));
        for domain=idealDomains(:).'
            nodes=unique(double(fem_mesh_e(:,fem_mesh_t==domain)))+1;
            tied=false;
            for k=1:numel(tlm.bulk.ties)
                tied=tied || all(ismember(nodes,tlm.bulk.ties(k).nodes));
            end
            assert(tied,'BIOCAD:UntiedTerminal', ...
                'Material-free terminal domain %d must be tied to one electrode potential.',domain);
        end
    end
    if isfield(tlm.ind,'floatingElectrodeNodes')
        for k=1:numel(tlm.ind.floatingElectrodeNodes)
            nodes=tlm.ind.floatingElectrodeNodes{k};
            for j=1:numel(tlm.bulk.ties)
                if any(ismember(nodes,tlm.bulk.ties(j).nodes))
                    error('BIOCAD:ElectrodesTouch','Floating and driven electrodes share nodes.');
                end
            end
            tlm.bulk.ties(end+1)=struct('ref',nodes(1),'nodes',nodes(:));
        end
    end
    if ~isempty(edges)
        for k=1:numel(tlm.bulk.ties)
            nodes=tlm.bulk.ties(k).nodes;
            mids=find(all(ismember(edges,nodes),2))+vertexCount;
            tlm.bulk.ties(k).nodes=[nodes(:);mids];
        end
        if isfield(tlm.ind,'electrodeNodes')
            for name={'elec1','elec2'}
                if isfield(tlm.ind.electrodeNodes,name{1})
                    nodes=tlm.ind.electrodeNodes.(name{1});
                    mids=find(all(ismember(edges,nodes),2))+vertexCount;
                    tlm.ind.electrodeNodes.(name{1})=[nodes(:);mids];
                end
            end
        end
    end
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
end

function ties = electrodeTies(tlm, elements, domains)
% One entry per electrode: the node the source/return is attached to
% (ref) and the other nodes of that electrode domain (nodes).
    ties = struct('ref', {}, 'nodes', {});
    if isfield(tlm.conf, 'idealElectrodes') && ~tlm.conf.idealElectrodes
        return
    end
    if ~isfield(tlm, 'ind') || ~isfield(tlm.ind, 'dom')
        return
    end
    % The COMSOL point names (pt1/pt2) and electrode selection names
    % (Electrode1/Electrode2) do not always match, so each electrode domain
    % is paired with the source/return point that lies inside it.
    doms = {'elec1', 'elec2'};
    refs = [];
    if isfield(tlm.ind.pt, 'elec1'), refs(end+1) = tlm.ind.pt.elec1; end
    if isfield(tlm.ind.pt, 'elec2'), refs(end+1) = tlm.ind.pt.elec2; end
    for k = 1:numel(doms)
        if ~isfield(tlm.ind.dom, doms{k}), continue, end
<<<<<<< HEAD
        tets = ismember(domains(:), tlm.ind.dom.(doms{k}));
        if ~any(tets), continue, end
        nodes = unique(elements(:, tets));
=======
        nodes = [];
        if isfield(tlm.ind, 'electrodeNodes') && ...
                isfield(tlm.ind.electrodeNodes, doms{k}) && ...
                ~isempty(tlm.ind.electrodeNodes.(doms{k}))
            nodes = unique(double(tlm.ind.electrodeNodes.(doms{k})(:)));
        else
            tets = ismember(domains(:), tlm.ind.dom.(doms{k}));
            if ~any(tets), continue, end
            nodes = unique(elements(:, tets));
        end
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
        ref = refs(ismember(refs, nodes));
        if numel(ref) ~= 1
            warning('BIOCAD:ElectrodeNode', ...
                'Electrode %s does not contain exactly one source/return point: left as a conductor.', doms{k});
            continue
        end
        ties(end+1) = struct('ref', ref, 'nodes', nodes(:)); %#ok<AGROW>
    end
    if numel(ties) == 2 && any(ismember(ties(1).nodes, ties(2).nodes))
        error('BIOCAD:ElectrodesTouch', 'The two electrode domains share mesh nodes.');
    end
end
