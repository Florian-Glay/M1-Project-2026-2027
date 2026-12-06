function profile = biocadSpiceProfile(conf)
% Shared profile definition for Study, netlist generation and execution.
name = 'standard';
if isfield(conf, 'spiceProfile'), name = char(conf.spiceProfile); end
switch name
    case 'standard'
        profile = struct('name', name, 'label', 'Xyce (default)', ...
            'useMPI', true, 'options', '');
    case 'klu'
        profile = struct('name', name, 'label', 'Xyce KLU Optimisation', ...
            'useMPI', false, 'options', sprintf( ...
            '.OPTIONS LINSOL TYPE=KLU\n.OPTIONS LINSOL-AC TYPE=KLU\n'));
    otherwise
        error('BIOCAD:SpiceProfile', 'Unknown SPICE profile: %s', name);
end
end
