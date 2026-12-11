function [tlm,model]=CalculRC3D(tlm,model)
% Exact continuous-bulk tetrahedral P1 circuit (SI units).
    global fem_mesh_p fem_mesh_t fem_mesh_e;
    % The current mesh API uses 4 x Nt zero-based connectivity and Nt domains.
    % Use the exact P1 weak form for continuous bulk media. The former
    % interface implementation used an incompatible old mesh layout.
    if tlm.conf.Cell ~= 0
        error('BIOCAD:UnsupportedMembranes', ...
            '3D membrane interfaces need an explicit surface assembly before SPICE simulation.');
    end
    [G,C] = assembleTetAdmittance(double(fem_mesh_p), ...
        double(fem_mesh_e)+1, double(fem_mesh_t), tlm.dom.sig, tlm.dom.eps);
    [a,b]=find(triu(spones(G)+spones(C),1));
    idx=sub2ind(size(G),a,b);
    tlm.bulk=struct('nodes',[a,b],'conductance',full(-G(idx)), ...
        'capacitance',full(-C(idx)));
    tlm.conf.bulkP1 = true;

    % Ideal electrodes (same as the COMSOL "Domain Terminal"): every mesh
    % node of an electrode domain is held at the electrode potential.
    % Without this, the source drives a single node of the electrode block
    % and the spreading resistance around that node adds an error that
    % grows as the mesh is refined.
    % The electrode's own R/C elements are kept: they carry no current once
    % both ends are tied, and they keep every node connected for Xyce.
    tlm.bulk.ties = electrodeTies(tlm, double(fem_mesh_e)+1, double(fem_mesh_t));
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
