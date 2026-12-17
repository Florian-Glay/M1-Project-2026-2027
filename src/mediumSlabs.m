function [lengths, sigma, epsilon] = mediumSlabs(tlm, area)
%MEDIUMSLABS  Lengths of the culture medium and matrix along the current.
%   For media that fill the whole cross-section in slabs normal to the
%   current (validation Case 4: CM1 / CM2 / CM1), the total length of each
%   medium is its volume divided by the section area. The volumes come from
%   the BIOCAD mesh (SI units), so the slab positions need not be known.
%   Returns one entry per medium present: culture medium first, then matrix.
    global fem_mesh_p fem_mesh_e fem_mesh_t;
    p = double(fem_mesh_p);
    e = double(fem_mesh_e) + 1;
    d = double(fem_mesh_t(:));
    a = p(:, e(1, :)); b = p(:, e(2, :)); c = p(:, e(3, :)); q = p(:, e(4, :));
    vol = abs(dot(b - a, cross(c - a, q - a))) / 6;

    names = {'MilOrga', 'MilOrgb'};
    lengths = []; sigma = []; epsilon = [];
    for k = 1:numel(names)
        if ~isfield(tlm.ind.dom, names{k}), continue, end
        v = sum(vol(ismember(d, tlm.ind.dom.(names{k}))));
        lengths(end + 1) = v / area; %#ok<AGROW>
        sigma(end + 1) = tlm.var.sig.(names{k}); %#ok<AGROW>
        epsilon(end + 1) = tlm.var.eps.(names{k}); %#ok<AGROW>
    end
    if isfield(tlm.var, 'EcartementElectrode') && ...
            abs(sum(lengths) - tlm.var.EcartementElectrode) > 1e-6 * tlm.var.EcartementElectrode
        warning('BIOCAD:AnalyticalSlabs', ...
            ['The media do not fill the space between the electrodes as slabs ' ...
             '(total length %g m, electrode gap %g m): the analytical result is not exact.'], ...
            sum(lengths), tlm.var.EcartementElectrode);
    end
end
