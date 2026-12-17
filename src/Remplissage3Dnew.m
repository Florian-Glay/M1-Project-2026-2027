function [tlm,model]=Remplissage3Dnew(tlm,model)
% Bulk P1 assembly needs connectivity only, not a nested edge/tetrahedron list.
% Clear any legacy arrays retained by a previous study.
global fem_mesh_t;
fem_mesh_t=fem_mesh_t(:);
if isfield(tlm,'result'), tlm=rmfield(tlm,'result'); end
if isfield(tlm,'bulk'), tlm=rmfield(tlm,'bulk'); end
if isfield(tlm,'portModel'), tlm=rmfield(tlm,'portModel'); end
if isfield(tlm,'geom')
    fields=intersect(fieldnames(tlm.geom), ...
        {'airvol','boundaryEE','boundaryEC','boundaryEN','boundaryEM'});
    tlm.geom=rmfield(tlm.geom,fields);
end
end
