function T = convergence_biocad(varargin)
%CONVERGENCE_BIOCAD  Convergence against mesh size and element order.
%   T = convergence_biocad                        TiC chip, 2 electrodes
%   T = convergence_biocad('Levels', [7 6 5], 'FemOrders', [1 2])
%   T = convergence_biocad('Part', 'analytical')  Case 1 and Case 4 too
%
%   Part 'tic' (default): the TiC chip (models/26_04_02_TiC_elec.mph),
%   which has no exact solution and a non-uniform field. For every mesh
%   level (COMSOL sizes, 9 coarsest ... 1 finest):
%     FEM   P1, P2, P3   COMSOL Electric Currents, shape order 1, 2, 3
%     SPICE P1, P2       BIOCAD's RC circuit of the same mesh (the
%                        matrices of assembleTetAdmittance and
%                        assembleQuadraticTetAdmittance, i.e. exactly what
%                        Xyce gets), solved here by a sparse direct solve.
%   Reference: FEM P3 on the finest mesh. Error = largest complex gap
%   100 |Z - Zref| / |Zref| over the frequencies. The observed order of
%   convergence is the slope of log(error) against log(DOF^(1/3)) ~ log(1/h).
%
%   Part 'analytical': validation cases with an exact solution ('Cases',
%   default Cases 1 and 4; also 'case2', 'case3', 'case3dl') through the
%   full BIOCAD study (biocadBenchRun), every order, against ANA. Runs
%   larger than 'MaxCaseDof' unknowns are skipped.
%
%   Part 'hex': the Case 1 block meshed with hexahedra and prisms (swept
%   mesh) instead of tetrahedra, FEM P1/P2, against the exact solution.
%
%   Output: simulation/Convergence/<date>: convergence.csv, *.png, summary.md

    p = inputParser;
    addParameter(p, 'Part', {'tic', 'analytical', 'hex'});
    addParameter(p, 'Levels', [8 7 6 5 4]);
    addParameter(p, 'FemOrders', [1 2 3]);
    addParameter(p, 'SpiceOrders', [1 2]);
    addParameter(p, 'Config', '2pt');
    addParameter(p, 'MaxDof', 2.5e6);       % skip FEM runs above this size
    addParameter(p, 'Out', '');
    addParameter(p, 'Cases', {'case1', 'case4'});   % 'analytical' part: validation case ids
    addParameter(p, 'MaxCaseDof', 2e5);    % 'analytical' part: skip larger runs
    parse(p, varargin{:});
    o = p.Results;
    parts = cellstr(o.Part);

    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    cd(root);
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'), ...
        fullfile(root, 'tests', 'validation'), fullfile(root, 'tests', 'benchmark'));
    startComsol();
    out = o.Out;
    if isempty(out)
        out = fullfile(root, 'simulation', 'Convergence', char(datetime('now', 'Format', 'yyyyMMdd_HHmm')));
    end
    if ~isfolder(out), mkdir(out); end
    diary(fullfile(out, 'console.log'));
    stopDiary = onCleanup(@() diary('off'));

    T = table();
    old = fullfile(out, 'convergence.csv');
    if isfile(old)
        % Same folder again: keep the parts that are not rerun.
        T = readtable(old, 'TextType', 'char', 'Delimiter', ',');
        T = removevars(T, intersect('rate', T.Properties.VariableNames));
        rerun = {};
        if any(strcmp(parts, 'tic')), rerun{end+1} = ticPart(o.Config); end
        if any(strcmp(parts, 'analytical')), rerun = [rerun, cellstr(o.Cases)]; end
        if any(strcmp(parts, 'hex')), rerun{end+1} = 'case1_block'; end
        T(ismember(T.part, rerun), :) = [];
        T.key = cellstr(string(T.key)); T.key(strcmp(T.key, 'NaN') | strcmp(T.key, '<missing>')) = {''};
        T.reference = cellstr(string(T.reference));
    end
    if any(strcmp(parts, 'tic'))
        Ttic = ticConvergence(root, o, out);
        T = [T; Ttic];
        writetable(T, fullfile(out, 'convergence.csv'));
    end
    if any(strcmp(parts, 'analytical'))
        Tana = analyticalConvergence(root, o);
        T = [T; Tana];
        writetable(T, fullfile(out, 'convergence.csv'));
    end
    if any(strcmp(parts, 'hex'))
        Thex = hexConvergence(root, o);
        T = [T; Thex];
        writetable(T, fullfile(out, 'convergence.csv'));
    end
    T = addRates(T);
    writetable(T, fullfile(out, 'convergence.csv'));
    plots(T, out);
    writeSummary(T, o, out);
    fprintf('\nConvergence study written to %s\n', out);
end

% =========================================================================
% TiC chip
% =========================================================================
function T = ticConvergence(root, o, out)
    file = fullfile(root, 'models', '26_04_02_TiC_elec.mph');
    model = mphload(file, 'BiocadConv');
    cleanModel = onCleanup(@() com.comsol.model.util.ModelUtil.remove('BiocadConv'));
    comp = model.component('comp1');
    fourPoint = strcmp(o.Config, '4pt');
    model.param.set('electrodes', ternary(fourPoint, '1', '2'));
    comp.geom('geom1').run;
    ec = comp.physics('ec');
    term = struct('in', ec.feature('term1').selection.entities, ...
                  'gnd', ec.feature('term2').selection.entities, ...
                  'pu1', ec.feature('term3').selection.entities, ...
                  'pu2', ec.feature('term4').selection.entities);
    [sigma, epsr] = domainMaterials(comp);
    freqs = 10 .^ (2:1/3:10)';
    v0 = 0.025;

    rows = {};
    Z = struct();
    for lev = o.Levels
        biocadMeshSettings('build', model, 'mesh3', lev);
        mesh = comp.mesh('mesh3');
        pts = double(mesh.getVertex) * 1e-3;            % mm -> m
        tets = double(mesh.getElem('tet')) + 1;
        dom = double(mesh.getElemEntity('tet'));
        tri = double(mesh.getElem('tri')) + 1;
        bnd = double(mesh.getElemEntity('tri'));
        h = meshSize(pts, tets);
        fprintf('\n=== TiC %s, level %d: %d nodes, %d tets, h = %.3g mm ===\n', ...
            o.Config, lev, size(pts, 2), size(tets, 2), 1e3 * h);
        faces = struct('in', faceNodes(tri, bnd, term.in), 'gnd', faceNodes(tri, bnd, term.gnd), ...
                       'pu1', faceNodes(tri, bnd, term.pu1), 'pu2', faceNodes(tri, bnd, term.pu2));
        for ord = o.FemOrders
            dofPerNode = [1 7.5 25];
            est = size(pts, 2) * dofPerNode(ord);      % rough DOF count
            if est > o.MaxDof
                fprintf('FEM P%d skipped (about %d DOF)\n', ord, round(est)); continue
            end
            try
                [r, st] = runFem(model, freqs, fourPoint, ord);
                key = sprintf('FEM_P%d_L%d', ord, lev);
                Z.(key) = pick(r, fourPoint);
                rows(end+1, :) = {ticPart(o.Config), 'FEM', ord, 'tet', lev, size(pts, 2), size(tets, 2), h, st.dof, st.seconds, key}; %#ok<AGROW>
            catch ME
                fprintf(2, 'FEM P%d level %d failed: %s\n', ord, lev, ME.message);
            end
        end
        for ord = o.SpiceOrders
            try
                [r, st] = solveSpice(pts, tets, dom, sigma, epsr * 8.854187817e-12, faces, freqs, v0, fourPoint, ord);
                key = sprintf('SPICE_P%d_L%d', ord, lev);
                Z.(key) = pick(r, fourPoint);
                rows(end+1, :) = {ticPart(o.Config), 'SPICE', ord, 'tet', lev, size(pts, 2), size(tets, 2), h, st.unknowns, st.seconds, key}; %#ok<AGROW>
                fprintf('SPICE P%d: %d unknowns, assembly %.1f s, solve %.1f s\n', ord, st.unknowns, st.assembly, st.solve);
            catch ME
                fprintf(2, 'SPICE P%d level %d failed: %s\n', ord, lev, ME.message);
            end
        end
        save(fullfile(out, [ticPart(o.Config) '_impedances.mat']), 'Z', 'rows', 'freqs');
    end

    T = cell2table(rows, 'VariableNames', {'part', 'method', 'order', 'element', 'level', ...
        'mesh_nodes', 'mesh_elements', 'h_m', 'dof', 'seconds', 'key'});
    % Reference: the highest FEM order on the finest mesh it ran on.
    fem = T(strcmp(T.method, 'FEM'), :);
    fem = sortrows(fem, {'order', 'mesh_nodes'}, {'descend', 'descend'});
    ref = fem.key{1};
    fprintf('\nReference: %s\n', ref);
    zr = Z.(ref);
    T.error_pct = nan(height(T), 1);
    T.error_lowf_pct = nan(height(T), 1);
    for k = 1:height(T)
        e = 100 * abs(Z.(T.key{k}) - zr) ./ abs(zr);
        T.error_pct(k) = max(e);
        T.error_lowf_pct(k) = e(freqs == 1e4);      % in the medium plateau
    end
    T.reference = repmat({ref}, height(T), 1);
    % Same mesh, same order: FEM and SPICE solve the same system.
    T.gap_fem_spice_pct = nan(height(T), 1);
    for k = find(strcmp(T.method, 'SPICE'))'
        twin = sprintf('FEM_P%d_L%d', T.order(k), T.level(k));
        if isfield(Z, twin)
            T.gap_fem_spice_pct(k) = max(100 * abs(Z.(T.key{k}) - Z.(twin)) ./ abs(Z.(twin)));
        end
    end
    save(fullfile(out, [ticPart(o.Config) '_impedances.mat']), 'Z', 'T', 'freqs');
end

function name = ticPart(config)
% 'tic' for 2 electrodes (Z), 'tic_4pt' for 4 electrodes (Z4).
    name = 'tic';
    if strcmp(config, '4pt'), name = 'tic_4pt'; end
end

function z = pick(r, fourPoint)
    if fourPoint, z = r.Z4; else, z = r.Z2; end
end

function h = meshSize(p, t)
% Mean edge length of the tetrahedra (m).
    e = [1 2; 1 3; 1 4; 2 3; 2 4; 3 4];
    L = 0;
    for k = 1:6
        L = L + sqrt(sum((p(:, t(e(k, 1), :)) - p(:, t(e(k, 2), :))).^2, 1));
    end
    h = mean(L) / 6;
end

function [r, st] = solveSpice(p, tets, dom, sigma, epsilon, faces, freqs, v0, fourPoint, order)
% BIOCAD's RC circuit of the mesh, each terminal face one node, solved by a
% sparse direct solve at each frequency (what Xyce does with KLU).
    t = tic;
    nv = size(p, 2);
    if order == 1
        [G, C] = assembleTetAdmittance(p, tets, dom, sigma, epsilon);
        edges = zeros(0, 2);
    else
        [G, C, ~, edges] = assembleQuadraticTetAdmittance(p, tets, dom, sigma, epsilon);
    end
    nn = size(G, 1);
    group = (1:nn)';                       % merged node of each node
    names = {'in', 'gnd', 'pu1', 'pu2'};
    if ~fourPoint, names = names(1:2); end
    ref = zeros(1, numel(names));
    for k = 1:numel(names)
        nodes = faces.(names{k});
        if ~isempty(edges)
            nodes = [nodes(:); find(all(ismember(edges, nodes), 2)) + nv];
        end
        ref(k) = nodes(1);
        group(nodes) = nodes(1);
    end
    [~, ~, idx] = unique(group);
    P = sparse((1:nn)', idx, 1, nn, max(idx));
    G = P' * G * P; C = P' * C * P;
    iIn = idx(ref(1)); iG = idx(ref(2));
    free = setdiff(1:size(G, 1), [iIn iG]);
    st.assembly = toc(t);
    st.unknowns = numel(free) + 1;
    t = tic;
    I = zeros(numel(freqs), 1); V = zeros(size(G, 1), numel(freqs));
    for k = 1:numel(freqs)
        Y = G + 1i * 2 * pi * freqs(k) * C;
        v = zeros(size(G, 1), 1); v(iIn) = v0;
        v(free) = -(Y(free, free) \ (Y(free, iIn) * v0));
        I(k) = Y(iIn, :) * v;
        V(:, k) = v;
    end
    st.solve = toc(t);
    st.seconds = st.assembly + st.solve;
    r.Z2 = v0 ./ I;
    if fourPoint
        r.Z4 = (V(idx(ref(3)), :).' - V(idx(ref(4)), :).') ./ I;
    end
end

% =========================================================================
% Cases with an exact solution, through the full BIOCAD study
% =========================================================================
function T = analyticalConvergence(root, o)
    cases = biocadValidationCases(root);
    app = openBiocad();
    closer = onCleanup(@() delete(app));
    app.settings.srcDir = root;
    app.settings.workingDir = fullfile(tempdir, 'biocad_convergence_runs');
    if ~isfolder(app.settings.workingDir), mkdir(app.settings.workingDir); end
    rows = {};
    dofPerNode = [1 7.5 25];
    for id = cellstr(o.Cases)
        c = cases(strcmp({cases.id}, id{1}));
        nodes = meshNodes(root, c, o.Levels);
        for ord = o.FemOrders
            for lev = o.Levels(o.Levels >= 4)
                if nodes(o.Levels == lev) * dofPerNode(ord) > o.MaxCaseDof
                    fprintf('%s P%d level %d skipped (%d nodes)\n', c.id, ord, lev, nodes(o.Levels == lev));
                    continue
                end
                try
                    r = biocadBenchRun(app, c, lev, struct('order', ord, 'ppd', 3, ...
                        'name', sprintf('Conv_%s_P%d_L%d', c.id, ord, lev)));
                    rows(end+1, :) = {c.id, 'FEM', ord, 'tet', lev, r.mesh_nodes, r.mesh_elements, NaN, ...
                        r.fem_dof, r.t_fem_total, '', r.err_fem, NaN, 'ANA', NaN}; %#ok<AGROW>
                    rows(end+1, :) = {c.id, 'SPICE', r.spice_order, 'tet', lev, r.mesh_nodes, r.mesh_elements, NaN, ...
                        r.spice_unknowns, r.t_spice_total, '', r.err_spice, NaN, 'ANA', NaN}; %#ok<AGROW>
                catch ME
                    fprintf(2, '%s P%d level %d failed: %s\n', c.id, ord, lev, ME.message);
                end
            end
        end
    end
    T = cell2table(rows, 'VariableNames', {'part', 'method', 'order', 'element', 'level', ...
        'mesh_nodes', 'mesh_elements', 'h_m', 'dof', 'seconds', 'key', 'error_pct', ...
        'error_lowf_pct', 'reference', 'gap_fem_spice_pct'});
end

function n = meshNodes(root, c, levels)
% Mesh nodes of the case's model at each level (to skip runs too large).
    model = mphload(fullfile(root, c.model), 'BiocadSize');
    cleanup = onCleanup(@() com.comsol.model.util.ModelUtil.remove('BiocadSize'));
    comp = model.component('comp1');
    tag = char(comp.mesh.tags); tag = tag(1, :);
    n = zeros(size(levels));
    for k = 1:numel(levels)
        biocadMeshSettings('build', comp, tag, levels(k));
        n(k) = comp.mesh(tag).getNumVertex();
    end
    fprintf('%s mesh nodes per level %s: %s\n', c.id, mat2str(levels), mat2str(n));
end

% =========================================================================
% Hexahedra and prisms (swept mesh) on the Case 1 block
% =========================================================================
function T = hexConvergence(root, o)
% FEM only: BIOCAD's SPICE conversion is written for tetrahedra.
    file = fullfile(root, 'models', 'milieu_homogene_2_electrodes_coarse.mph');
    rows = {};
    kinds = {'tet', 'hex', 'prism'};
    for kk = 1:numel(kinds)
        for lev = o.Levels(o.Levels >= 4)
            for ord = o.FemOrders(o.FemOrders <= 2)
                model = mphload(file, 'BiocadHex');
                try
                    comp = model.component('comp1');
                    meshTag = char(comp.mesh.tags);
                    meshTag = meshTag(1, :);
                    nElem = buildMesh(model, comp, meshTag, kinds{kk}, lev);
                    comp.physics('ec').prop('ShapeProperty').set('order_electricpotential', ord);
                    std = model.study(char(model.study.tags));
                    f = [10 1e4 1e6 1e8 1e10];
                    std.feature('freq').set('plist', sprintf('%.12g ', f));
                    t = tic; std.run(); sec = toc(t);
                    Y = mphglobal(model, 'ec.Y11', 'solnum', 'all', 'complexout', 'on');
                    Zn = 1 ./ Y(:);
                    Za = exactBlock(model, f);
                    err = max(100 * abs(Zn - Za) ./ abs(Za));
                    u = mphgetu(model, 'solnum', 1);
                    nodes = comp.mesh(meshTag).getNumVertex();
                    rows(end+1, :) = {'case1_block', 'FEM', ord, kinds{kk}, lev, nodes, nElem, NaN, ...
                        numel(u), sec, '', err, NaN, 'ANA', NaN}; %#ok<AGROW>
                    fprintf('%s level %d P%d: %d elements, %d DOF, %.1f s, error %.3g %%\n', ...
                        kinds{kk}, lev, ord, nElem, numel(u), sec, err);
                catch ME
                    fprintf(2, '%s level %d P%d failed: %s\n', kinds{kk}, lev, ord, ME.message);
                end
                com.comsol.model.util.ModelUtil.remove('BiocadHex');
            end
        end
    end
    T = cell2table(rows, 'VariableNames', {'part', 'method', 'order', 'element', 'level', ...
        'mesh_nodes', 'mesh_elements', 'h_m', 'dof', 'seconds', 'key', 'error_pct', ...
        'error_lowf_pct', 'reference', 'gap_fem_spice_pct'});
end

function n = buildMesh(model, comp, tag, kind, level)
    mesh = comp.mesh(tag);
    if strcmp(kind, 'tet')
        biocadMeshSettings('build', comp, tag, level);
        n = mesh.getNumElem('tet'); return
    end
    % Swept mesh: the block is an extrusion along its length.
    mesh.automatic(false);
    for t = cell(mesh.feature.tags)'
        if ~any(strcmp(t{1}, {'size'})), mesh.feature.remove(t{1}); end
    end
    mesh.feature('size').set('hauto', level);
    if strcmp(kind, 'hex')
        mesh.create('map1', 'Map');            % quads on the source face
    else
        mesh.create('ftri1', 'FreeTri');       % triangles on the source face
    end
    src = mesh.feature(ternary(strcmp(kind, 'hex'), 'map1', 'ftri1'));
    src.selection.geom('geom1', 2);
    src.selection.set(sweepSourceFace(model, comp));
    mesh.create('swe1', 'Sweep');
    mesh.run();
    n = mesh.getNumElem(ternary(strcmp(kind, 'hex'), 'hex', 'prism'));
end

function f = sweepSourceFace(model, comp)
% A boundary normal to the electrode axis: the face with the smallest
% coordinate along the longest side of the block.
    bb = comp.geom('geom1').getBoundingBox();     % [xmin xmax ymin ymax zmin zmax]
    [~, ax] = max(bb(2:2:end) - bb(1:2:end));
    nb = comp.geom('geom1').getNBoundaries();
    best = inf; f = 1;
    for k = 1:nb
        c = mphgetcoords(model, 'geom1', 'boundary', k);
        if max(c(ax, :)) - min(c(ax, :)) < 1e-9 && mean(c(ax, :)) < best
            best = mean(c(ax, :)); f = k;
        end
    end
end

function Z = exactBlock(~, f)
% Case 1 block: L = 1 mm, S = 1 mm2, sigma = 1.5 S/m, eps_r = 80 (see
% biocadValidationCases). Z = L / [S (sigma + j w eps)].
    L = 1e-3; S = 1e-6; sigma = 1.5; eps = 80 * 8.854187817e-12;
    Z = L ./ (S * (sigma + 1i * 2 * pi * f(:) * eps));
end

% =========================================================================
% Rates, plots, summary
% =========================================================================
function T = addRates(T)
% Observed order: slope of log(error) against log(DOF^(1/3)).
    T.rate = nan(height(T), 1);
    groups = unique(strcat(T.part, '|', T.method, '|', string(T.order), '|', T.element));
    for g = groups'
        k = strcmp(strcat(T.part, '|', T.method, '|', string(T.order), '|', T.element), g);
        x = T.dof(k).^(1/3); y = T.error_pct(k);
        ok = isfinite(x) & isfinite(y) & y > 0 & ~strcmp(T.key(k), T.reference(k));
        if nnz(ok) >= 2
            c = polyfit(log(x(ok)), log(y(ok)), 1);
            T.rate(k) = -c(1);
        end
    end
end

function plots(T, out)
    for part = unique(T.part)'
        S = T(strcmp(T.part, part{1}) & ~strcmp(T.key, T.reference), :);
        if isempty(S), continue, end
        fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 1300 520]);
        tl = tiledlayout(fig, 1, 2);
        groups = unique(strcat(S.method, " P", string(S.order), " ", S.element));
        for k = 1:2
            ax = nexttile(tl); hold(ax, 'on');
            for g = groups'
                s = S(strcat(S.method, " P", string(S.order), " ", S.element) == g, :);
                s = sortrows(s, 'dof');
                if k == 1, x = s.dof; else, x = s.seconds; end
                loglog(ax, x, max(s.error_pct, 1e-9), '-o', 'DisplayName', char(g));
            end
            set(ax, 'XScale', 'log', 'YScale', 'log'); grid(ax, 'on');
            ylabel(ax, 'largest complex error (%)');
            if k == 1, xlabel(ax, 'degrees of freedom'); title(ax, 'Accuracy against size');
            else, xlabel(ax, 'computation time (s)'); title(ax, 'Accuracy against cost'); end
            legend(ax, 'Location', 'southwest');
        end
        title(tl, sprintf('Convergence: %s (reference: %s)', part{1}, S.reference{1}), 'Interpreter', 'none');
        exportgraphics(fig, fullfile(out, sprintf('convergence_%s.png', part{1})), ...
            'BackgroundColor', 'white', 'Resolution', 150);
        close(fig);
    end
end

function writeSummary(T, o, out)
    fid = fopen(fullfile(out, 'summary.md'), 'w');
    fprintf(fid, '# Convergence against mesh size and element order\n\n');
    fprintf(fid, 'Levels: %s (COMSOL sizes, 9 coarsest, 1 finest). FEM orders: %s. SPICE orders: %s. TiC configuration: %s.\n\n', ...
        mat2str(o.Levels), mat2str(o.FemOrders), mat2str(o.SpiceOrders), o.Config);
    fprintf(fid, '| Part | Method | Order | Element | Level | Nodes | DOF | Time (s) | Error (%%) | Error at 10 kHz (%%) | FEM/SPICE gap, same mesh (%%) | Observed order |\n');
    fprintf(fid, '|---|---|---|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(T)
        fprintf(fid, '| %s | %s | P%d | %s | %d | %d | %d | %.1f | %.3g | %.3g | %.2g | %.2f |\n', ...
            T.part{k}, T.method{k}, T.order(k), T.element{k}, T.level(k), T.mesh_nodes(k), ...
            T.dof(k), T.seconds(k), T.error_pct(k), T.error_lowf_pct(k), T.gap_fem_spice_pct(k), T.rate(k));
    end
    fprintf(fid, '\nError: largest complex gap 100 |Z - Zref| / |Zref| over the frequencies; Zref is the exact solution (Cases 1, 4, block) or the reference run named in convergence.csv (TiC).\n');
    fprintf(fid, 'Observed order: slope of log(error) against log(DOF^(1/3)), about the order in 1/h.\n');
    fclose(fid);
end

% =========================================================================
% Helpers (same as run_tic_crosscheck)
% =========================================================================
function [sigma, epsr] = domainMaterials(comp)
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
    assert(~any(isnan(sigma) | isnan(epsr)), 'Domains without electrical properties.');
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
        info = mphxmeshinfo(model, 'soltag', solTag);
        st.dof = double(info.fieldndofs(strcmp(info.fieldnames, 'comp1.V')));
    catch
        st.dof = NaN;
    end
    ds = 'biocadConv';
    if any(strcmp(cell(model.result.dataset.tags), ds)), model.result.dataset.remove(ds); end
    model.result.dataset.create(ds, 'Solution');
    model.result.dataset(ds).set('solution', solTag);
    [f, I, V1] = mphglobal(model, {'freq', 'ec.I0_1', 'ec.V0_1'}, 'dataset', ds, ...
        'solnum', 'all', 'complexout', 'on');
    assert(max(abs(real(f(:)) ./ freqs - 1)) < 1e-6, 'FEM frequencies do not match.');
    r.Z2 = V1(:) ./ I(:);
    if fourPoint
        ec = model.component('comp1').physics('ec');
        v3 = mphmean(model, 'V', 'surface', 'selection', ec.feature('term3').selection.entities, ...
            'dataset', ds, 'solnum', 'all');
        v4 = mphmean(model, 'V', 'surface', 'selection', ec.feature('term4').selection.entities, ...
            'dataset', ds, 'solnum', 'all');
        r.Z4 = (v3(:) - v4(:)) ./ I(:);
    end
    fprintf('FEM P%d: %d DOF, %.1f s\n', order, st.dof, st.seconds);
end

function app = openBiocad()
    if isMATLABReleaseOlderThan('R2024b') && exist('biocad_2024', 'file')
        app = biocad_2024;
    else
        app = biocad;
    end
end

function startComsol()
    addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
    try
        mphtags;
    catch
        port = mphstartcomsolmphserver('hide', 'on', 'np', 4);
        mphstart(port);
    end
end

function v = ternary(c, a, b)
    if c, v = a; else, v = b; end
end
