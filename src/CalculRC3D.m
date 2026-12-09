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
end
