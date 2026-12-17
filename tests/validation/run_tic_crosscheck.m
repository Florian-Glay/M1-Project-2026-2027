function S = run_tic_crosscheck(configs, levels, outRoot, params)
%RUN_TIC_CROSSCHECK  Section 7: FEM against SPICE on the TiC chip model.
%   Model: models/26_04_02_TiC_elec.mph (full chip, cylindrical matrix in
%   the central well, double layer on the CC electrodes). There is no
%   analytical solution: this is a cross-check of two methods on the same
%   mesh, repeated on finer meshes until the result stops changing.
%
%   For each electrode configuration and each mesh level:
%     FEM   : the model's own electric study (std3, Electric Currents,
%             terminals on the electrode faces, quadratic elements).
%     SPICE : BIOCAD's RC conversion of the same tetrahedral mesh
%             (assembleTetAdmittance, P1, signed R and C on every edge),
%             solved by Xyce. Each terminal face is one ideal equipotential
%             node, like a COMSOL terminal.
%   Both are driven with Vin = 25 mV on CC_in, CC_ground at 0 V, the PU
%   faces floating (zero current), 100 Hz to 10 GHz, 3 points per decade.
%     2 electrodes (model parameter electrodes = 2): Z = Vin / I.
%     4 electrodes (electrodes = 1): Z4 = (V_PU1 - V_PU2) / I, and the
%       two-point Z of the same geometry.
%
%   S = run_tic_crosscheck                     % both configurations, levels 6 5 4 3
%   S = run_tic_crosscheck({'2pt'}, [6 5])     % quick run
%   S = run_tic_crosscheck({'2pt'}, 6, dir, {'elec_dl', '0'})
%                                  % model parameters changed before the run
%
%   Each run is saved in simulation/Cas_7_TiC/TiC_<config>_<level>/:
%   tic_results.csv (both methods, Re/Im, complex error), run_stats.json,
%   run_params.json, the Xyce netlist (*_xyce.sp) and its raw output, and .fem / .cir.FD.csv
%   files in BIOCAD's format so the Comparison tabs can open the folder.
%   Needs COMSOL LiveLink and Xyce under WSL, like the app.

    if nargin < 1 || isempty(configs), configs = {'2pt', '4pt'}; end
    if nargin < 2 || isempty(levels), levels = [6 5 4 3]; end
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    if nargin < 3 || isempty(outRoot), outRoot = fullfile(root, 'simulation', 'Cas_7_TiC'); end
    if nargin < 4, params = {}; end
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'));
    addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
    try
        mphtags;
    catch
        port = mphstartcomsolmphserver('hide', 'on', 'np', 4);
        mphstart(port);
    end
    if ~isfolder(outRoot), mkdir(outRoot); end

    file = fullfile(root, 'models', '26_04_02_TiC_elec.mph');
    cleanModel = onCleanup(@() com.comsol.model.util.ModelUtil.remove('BiocadTiC'));
    freqs = 10 .^ (2:1/3:10)';
    densityNames = {'Extremely fine','Extra fine','Finer','Fine','Normal', ...
                    'Coarse','Coarser','Extra coarse','Extremely coarse'};

    S = struct('config', {}, 'level', {}, 'dir', {});
    for c = 1:numel(configs)
        cfg = configs{c};
        % Fresh copy for each configuration: after switching the electrodes
        % parameter in a loaded model, the terminal selections read back
        % from the API can be stale. Own tag, so the app's model is kept.
        model = mphload(file, 'BiocadTiC');
        comp = model.component('comp1');
        hElectrode = [];
        for k = 1:2:numel(params)
            if strcmp(params{k}, 'electrode_hmax_um')
                hElectrode = str2double(params{k+1});   % local size on the electrode faces
            else
                model.param.set(params{k}, params{k+1});
            end
        end
        switch cfg
            case '2pt', model.param.set('electrodes', '2');
            case '4pt', model.param.set('electrodes', '1');
            otherwise, error('Unknown configuration %s (use 2pt or 4pt).', cfg);
        end
        comp.geom('geom1').run;
        ec = comp.physics('ec');
        term = struct('in', ec.feature('term1').selection.entities, ...
                      'gnd', ec.feature('term2').selection.entities, ...
                      'pu1', ec.feature('term3').selection.entities, ...
                      'pu2', ec.feature('term4').selection.entities);
        fourPoint = strcmp(cfg, '4pt');
        if fourPoint && (isempty(term.pu1) || isempty(term.pu2))
            error('The PU terminals have no boundary in the 4-electrode geometry.');
        end
        [sigma, epsr] = domainMaterials(comp);

        for lev = levels
            name = sprintf('TiC_%s_%s', cfg, strrep(lower(densityNames{lev}), ' ', '_'));
            dirK = fullfile(outRoot, name);
            if ~isfolder(dirK), mkdir(dirK); end
            fprintf('\n=== %s (mesh level %d) ===\n', name, lev);

            meshTimer = tic;
            biocadMeshSettings('build', model, 'mesh3', lev);
            mesh = comp.mesh('mesh3');
            if ~isempty(hElectrode)
                refineElectrodes(mesh, [term.in(:); term.gnd(:); term.pu1(:); term.pu2(:)], hElectrode);
            end
            p = double(mesh.getVertex) * 1e-3;                 % mm -> m
            tets = double(mesh.getElem('tet')) + 1;
            dom = double(mesh.getElemEntity('tet'));
            tri = double(mesh.getElem('tri')) + 1;
            bnd = double(mesh.getElemEntity('tri'));
            meshSeconds = toc(meshTimer);
            fprintf('Mesh: %d nodes, %d tetrahedra\n', size(p, 2), size(tets, 2));

            % FEM ---------------------------------------------------------
            % P1 has exactly the unknowns of the SPICE network: the two must
            % agree to solver precision. P2 is the model's own setting.
            [fem1, fem1Stats] = runFem(model, freqs, fourPoint, '1');
            [fem, femStats] = runFem(model, freqs, fourPoint, '2');
            % SPICE -------------------------------------------------------
            faces = struct('in', faceNodes(tri, bnd, term.in), 'gnd', faceNodes(tri, bnd, term.gnd), ...
                           'pu1', faceNodes(tri, bnd, term.pu1), 'pu2', faceNodes(tri, bnd, term.pu2));
            [spi, spiStats] = runSpice(dirK, name, p, tets, dom, sigma, epsr * 8.854187817e-12, ...
                                       faces, freqs, 0.025, fourPoint);

            stats = struct('mesh_level', lev, 'mesh_density_name', densityNames{lev}, ...
                'mesh_nodes', size(p, 2), 'mesh_elements', size(tets, 2), 'mesh_seconds', meshSeconds, ...
                'fem_dof', femStats.dof, 'fem_seconds_solver', femStats.seconds, ...
                'fem_p1_dof', fem1Stats.dof, 'fem_p1_seconds_solver', fem1Stats.seconds, ...
                'spice_nodes', spiStats.nodes, 'spice_resistors', spiStats.resistors, ...
                'spice_capacitors', spiStats.capacitors, 'spice_seconds_setup', spiStats.setupSeconds, ...
                'spice_seconds_xyce', spiStats.xyceSeconds);
            writeJson(fullfile(dirK, 'run_stats.json'), stats);
            params = struct('source', 'run_tic_crosscheck (section 7)', ...
                'date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), ...
                'model_file', '26_04_02_TiC_elec.mph', 'mesh_tag', 'mesh3', ...
                'mesh_density', lev, 'mesh_density_name', densityNames{lev}, ...
                'electrodes', 2 + 2 * fourPoint, 'methods', {{'SPICE', 'FEM'}}, ...
                'freq_min_Hz', freqs(1), 'freq_max_Hz', freqs(end), 'points_per_decade', 3, ...
                'excitation', 'voltage', 'voltage_V', 0.025, ...
                'impedance', ternary(fourPoint, '(V_PU1 - V_PU2) / I_CC', 'V_CC / I_CC'), ...
                'culture_medium', struct('sigma_S_per_m', 1.5, 'eps_r', 80), ...
                'matrix', struct('sigma_S_per_m', 1.5, 'eps_r', 80), ...
                'double_layer', struct('sigma_S_per_m', 1e-12, 'eps_r', 1700));
            writeJson(fullfile(dirK, 'run_params.json'), params);

            % Results ----------------------------------------------------
            err2 = 100 * abs(spi.Z2 - fem.Z2) ./ abs(fem.Z2);
            err2p1 = 100 * abs(spi.Z2 - fem1.Z2) ./ abs(fem1.Z2);
            T = table(freqs, real(fem.Z2), imag(fem.Z2), real(fem1.Z2), imag(fem1.Z2), ...
                real(spi.Z2), imag(spi.Z2), err2, err2p1, ...
                'VariableNames', {'freq_Hz', 'FEM_Re_Z2', 'FEM_Im_Z2', 'FEMP1_Re_Z2', 'FEMP1_Im_Z2', ...
                'SPICE_Re_Z2', 'SPICE_Im_Z2', 'err_Z2_pct', 'err_Z2_vs_P1_pct'});
            Zmain = struct('fem', fem.Z2, 'spi', spi.Z2);
            if fourPoint
                err4 = 100 * abs(spi.Z4 - fem.Z4) ./ abs(fem.Z4);
                T.FEM_Re_Z4 = real(fem.Z4); T.FEM_Im_Z4 = imag(fem.Z4);
                T.FEMP1_Re_Z4 = real(fem1.Z4); T.FEMP1_Im_Z4 = imag(fem1.Z4);
                T.SPICE_Re_Z4 = real(spi.Z4); T.SPICE_Im_Z4 = imag(spi.Z4);
                T.err_Z4_pct = err4;
                T.err_Z4_vs_P1_pct = 100 * abs(spi.Z4 - fem1.Z4) ./ abs(fem1.Z4);
                fprintf('Z4 SPICE vs FEM P1: max %.3g %%\n', max(T.err_Z4_vs_P1_pct));
                Zmain = struct('fem', fem.Z4, 'spi', spi.Z4);
                fprintf('Z4 SPICE vs FEM: max complex error %.3g %%\n', max(err4));
            end
            fprintf('Z2 SPICE vs FEM: max complex error %.3g %% (vs FEM P1: %.3g %%)\n', max(err2), max(err2p1));
            writetable(T, fullfile(dirK, 'tic_results.csv'));
            writeBiocadFiles(dirK, name, freqs, Zmain.fem, Zmain.spi);

            S(end+1) = struct('config', cfg, 'level', lev, 'dir', dirK); %#ok<AGROW>
        end
    end
end

function refineElectrodes(mesh, faces, h)
% Local maximum element size (um) on the terminal faces, where the current
% crowds at the electrode edges. The global predefined size is kept.
    if mesh.isAutomatic(), mesh.automatic(false); end
    ft = mesh.feature('ftet1');
    if ~any(strcmp(cell(ft.feature.tags), 'szel'))
        ft.create('szel', 'Size');
    end
    sz = ft.feature('szel');
    sz.selection.geom('geom1', 2);
    sz.selection.set(faces);
    sz.set('custom', 'on');
    sz.set('hmaxactive', true);
    sz.set('hmax', sprintf('%g[um]', h));
    mesh.run();
end

function [sigma, epsr] = domainMaterials(comp)
% Conductivity and relative permittivity of every domain, from the COMSOL
% materials (the values FEM uses).
    n = comp.geom('geom1').getNDomains;
    sigma = nan(n, 1); epsr = nan(n, 1);
    tags = cell(comp.material.tags);
    for k = 1:numel(tags)
        m = comp.material(tags{k});
        if m.selection.dim ~= 3, continue, end
        d = m.selection.entities;
        g = m.propertyGroup('def');
        sigma(d) = leadingNumber(g.getStringArray('electricconductivity'));
        epsr(d)  = leadingNumber(g.getStringArray('relpermittivity'));
    end
    if any(isnan(sigma) | isnan(epsr))
        error('Domains without electrical properties: %s', mat2str(find(isnan(sigma) | isnan(epsr))'));
    end
end

function v = leadingNumber(raw)
    raw = cellstr(string(raw));
    v = str2double(regexp(raw{1}, '^[-+0-9.eE]+', 'match', 'once'));
end

function nodes = faceNodes(tri, bnd, faces)
    nodes = unique(tri(:, ismember(bnd, faces)));
    nodes = nodes(:);
end

function [r, st] = runFem(model, freqs, fourPoint, order)
    model.component('comp1').physics('ec').prop('ShapeProperty').set('order_electricpotential', order);
    study = model.study('std3');
    step = study.feature('freq');
    step.set('plist', sprintf('%.12g ', freqs));
    % Only the electric physics: the transport interface is also active in
    % this study in the original file, but it does not affect ec.
    act = cell(step.getStringArray('activate'));
    for k = 1:2:numel(act)
        if ~any(strcmp(act{k}, {'ec'})) && ~startsWith(act{k}, 'frame'), act{k+1} = 'off'; end
    end
    step.set('activate', act);
    t = tic;
    study.run();
    st.seconds = toc(t);
    solTag = char(study.getSolverSequences('SolverSequence'));
    try
        % Degrees of freedom of the electric potential only.
        info = mphxmeshinfo(model, 'soltag', solTag);
        st.dof = double(info.fieldndofs(strcmp(info.fieldnames, 'comp1.V')));
    catch
        st.dof = NaN;
    end
    ds = 'biocadTiCcheck';
    if any(strcmp(cell(model.result.dataset.tags), ds)), model.result.dataset.remove(ds); end
    model.result.dataset.create(ds, 'Solution');
    model.result.dataset(ds).set('solution', solTag);
    [f, I, V1] = mphglobal(model, {'freq', 'ec.I0_1', 'ec.V0_1'}, 'dataset', ds, ...
        'solnum', 'all', 'complexout', 'on');
    f = real(f(:));
    assert(max(abs(f ./ freqs - 1)) < 1e-6, 'FEM frequencies do not match.');
    I = I(:);
    r.Z2 = V1(:) ./ I;
    if fourPoint
        % A current terminal with I0 = 0 is a floating equipotential face:
        % its potential is the mean of V over that face.
        ec = model.component('comp1').physics('ec');
        v3 = mphmean(model, 'V', 'surface', 'selection', ec.feature('term3').selection.entities, ...
            'dataset', ds, 'solnum', 'all');
        v4 = mphmean(model, 'V', 'surface', 'selection', ec.feature('term4').selection.entities, ...
            'dataset', ds, 'solnum', 'all');
        r.Z4 = (v3(:) - v4(:)) ./ I;
    end
    fprintf('FEM: %d DOF, %.1f s\n', st.dof, st.seconds);
end

function [r, st] = runSpice(dirK, name, p, tets, dom, sigma, epsilon, faces, freqs, v0, fourPoint)
    t = tic;
    [G, C] = assembleTetAdmittance(p, tets, dom, sigma, epsilon);
    nn = size(p, 2);
    % Node names: each terminal face becomes one node (ideal equipotential).
    label = arrayfun(@(k) sprintf('n%d', k), 1:nn, 'UniformOutput', false);
    label(faces.in) = {'nin'};
    label(faces.gnd) = {'0'};
    if fourPoint
        label(faces.pu1) = {'npu1'};
        label(faces.pu2) = {'npu2'};
    end
    [a, b] = find(triu(spones(G) + spones(C), 1));
    idx = sub2ind(size(G), a, b);
    g = full(-G(idx)); c = full(-C(idx));
    la = label(a); lb = label(b);
    keep = ~strcmp(la, lb);
    la = la(keep); lb = lb(keep); g = g(keep); c = c(keep);
    % Not *.cir: Xyce writes <netlist>.FD.csv, and the Comparison tabs take
    % any *.cir.FD.csv as the SPICE result of the folder.
    cir = fullfile(dirK, [name '_xyce.sp']);
    fid = fopen(cir, 'w');
    fprintf(fid, '* TiC chip, P1 RC network from the COMSOL mesh3 (section 7)\n');
    fprintf(fid, '.AC DEC 3 %.12g %.12g\n', freqs(1), freqs(end));
    pr = '.PRINT AC FORMAT=CSV FREQ IR(VIN) II(VIN) VR(nin) VI(nin)';
    if fourPoint, pr = [pr ' VR(npu1) VI(npu1) VR(npu2) VI(npu2)']; end
    fprintf(fid, '%s\n', pr);
    fprintf(fid, 'VIN nin 0 DC 0 AC %.12g\n', v0);
    nR = 0; nC = 0;
    for k = 1:numel(g)
        if g(k) ~= 0
            nR = nR + 1;
            fprintf(fid, 'R%d %s %s %.16e\n', nR, la{k}, lb{k}, 1 / g(k));
        end
        if c(k) ~= 0
            nC = nC + 1;
            fprintf(fid, 'C%d %s %s %.16e\n', nC, la{k}, lb{k}, c(k));
        end
    end
    % Direct sparse solver for the AC sweep. With Xyce's default iterative
    % solver the TiC network (1.5 S/m next to 1e-14 S/m) gives currents
    % that depend on the MPI process count (up to 2x off); KLU is exact.
    fprintf(fid, '.OPTIONS LINSOL TYPE=KLU\n.OPTIONS LINSOL-AC TYPE=KLU\n');
    fprintf(fid, '.END\n');
    fclose(fid);
    st.setupSeconds = toc(t);
    st.resistors = nR; st.capacitors = nC;
    st.nodes = numel(unique([la(:); lb(:)]));

    [status, lin] = system(sprintf('wsl wslpath -a "%s"', cir));
    assert(status == 0, 'wslpath failed');
    t = tic;
    status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));
    st.xyceSeconds = toc(t);
    assert(status == 0, 'Xyce failed on %s', cir);

    M = readmatrix([cir '.FD.csv']);
    M = M(:, 2:end);                         % Xyce writes FREQ twice
    f = M(:, 1);
    assert(numel(f) == numel(freqs) && max(abs(f ./ freqs - 1)) < 1e-6, 'SPICE frequencies do not match.');
    I = -(M(:, 2) + 1i * M(:, 3));          % source current, flowing into the chip
    r.Z2 = (M(:, 4) + 1i * M(:, 5)) ./ I;
    if fourPoint
        r.Z4 = ((M(:, 6) + 1i * M(:, 7)) - (M(:, 8) + 1i * M(:, 9))) ./ I;
    end
    fprintf('SPICE: %d nodes, %d R + %d C, setup %.1f s, Xyce %.1f s\n', ...
        st.nodes, nR, nC, st.setupSeconds, st.xyceSeconds);
end

function writeBiocadFiles(dirK, name, f, Zfem, Zspi)
% Same formats as BIOCAD's own outputs, read by CompareResults.
    fid = fopen(fullfile(dirK, [name '.fem']), 'w');
    fprintf(fid, '%s.fem\n* TiC chip, COMSOL std3 (section 7 cross-check)\n* Values:\n', name);
    fprintf(fid, '%.12g %.15g %.15g %.15g %.15g\n', ...
        [f, 20*log10(abs(Zfem)), angle(Zfem)*180/pi, real(Zfem), imag(Zfem)]');
    fclose(fid);
    fid = fopen(fullfile(dirK, [name '.cir.FD.csv']), 'w');
    fprintf(fid, 'FREQ,FREQ,ZDB,ZPHASE\n');
    fprintf(fid, '%.12e,%.12e,%.12e,%.12e\n', [f, f, 20*log10(abs(Zspi)), angle(Zspi)*180/pi]');
    fclose(fid);
end

function writeJson(file, s)
    fid = fopen(file, 'w');
    fprintf(fid, '%s', jsonencode(s, PrettyPrint=true));
    fclose(fid);
end

function v = ternary(c, a, b)
    if c, v = a; else, v = b; end
end
