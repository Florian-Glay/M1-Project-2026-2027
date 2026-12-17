function p = biocadRunParams(app, tlm, folder)
%BIOCADRUNPARAMS  Save the settings of a study next to its results.
%   p = biocadRunParams(app, tlm, folder) writes folder/run_params.json with
%   the model, mesh, materials, frequencies, excitation and methods used,
%   so that a result folder can be identified and compared later (the
%   Comparison tabs show these values and list the differences).
%   p = biocadRunParams(app, tlm) only returns the struct.

    p = struct();
    p.source      = 'BIOCAD study';
    p.date        = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
    p.matlab      = version('-release');
    p.model_file  = char(app.loadedModel.filename);
    p.model_path  = char(app.loadedModel.path);
    p.mesh_tag    = char(tlm.conf.mesh_label);
    p.mesh_density = tlm.conf.mesh;
    names = {'Extremely fine','Extra fine','Finer','Fine','Normal', ...
             'Coarse','Coarser','Extra coarse','Extremely coarse'};
    if isscalar(tlm.conf.mesh) && tlm.conf.mesh >= 1 && tlm.conf.mesh <= 9
        p.mesh_density_name = names{round(tlm.conf.mesh)};
    end
    if isfield(tlm.var, 'study_mesh_nodes')
        p.mesh_nodes    = tlm.var.study_mesh_nodes;
        p.mesh_elements = tlm.var.study_mesh_elements;
    end
    p.electrodes  = tlm.conf.points;
    if isfield(tlm.conf, 'probeTags') && numel(tlm.conf.probeTags) == 2
        p.probe_tags = tlm.conf.probeTags;
    elseif isfield(tlm, 'var') && isfield(tlm.var, 'probeTagSrc')
        p.probe_tags = {tlm.var.probeTagSrc, tlm.var.probeTagRet};
    end

    methods = {'SPICE'};
    if ismember(tlm.conf.calcul, [1 2]), methods{end+1} = 'FEM'; end
    if ismember(tlm.conf.calcul, [2 3]), methods{end+1} = 'ANA'; end
    p.methods = methods;

    p.freq_min_Hz       = tlm.var.frequence.min;
    p.freq_max_Hz       = tlm.var.frequence.max;
    p.freq_int_Hz       = tlm.var.frequence.int;
    p.points_per_decade = tlm.var.frequence.step;
    p.excitation        = 'voltage';
    p.voltage_V         = tlm.var.v0;

    p.culture_medium = struct('sigma_S_per_m', app.CM1_conduct.Value, ...
                              'eps_r', app.CM1_permit.Value);
    if strcmp(char(app.MatrixPanel.Visible), 'on')
        p.matrix = struct('sigma_S_per_m', app.CM2_conduct.Value, ...
                          'eps_r', app.CM2_permit.Value);
    end
    if isfield(tlm, 'ind') && isfield(tlm.ind, 'dom') && isfield(tlm.ind.dom, 'DoubleLayer') && ~isempty(tlm.ind.dom.DoubleLayer)
        p.double_layer = struct('sigma_S_per_m', app.DoubleLayer_conduct.Value, ...
                                'eps_r', app.DoubleLayer_permit.Value);
    end

    if nargin >= 3 && ~isempty(folder)
        fid = fopen(fullfile(char(folder), 'run_params.json'), 'w');
        if fid >= 0
            fprintf(fid, '%s', jsonencode(p, PrettyPrint=true));
            fclose(fid);
        else
            warning('BIOCAD:RunParams', 'Cannot write run_params.json in %s', char(folder));
        end
    end
end
