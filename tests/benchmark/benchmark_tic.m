function T = benchmark_tic(varargin)
%BENCHMARK_TIC  Time the TiC chip pipeline, FEM against SPICE, step by step.
%   benchmark_tic                               2 and 4 electrodes, meshes 7 to 4
%   benchmark_tic('Configs', {'2pt'}, 'Levels', [7 6])   quick run (a few minutes)
%
%   The TiC chip runs through run_tic_crosscheck (the script behind the
%   TiC cases of the Validation tab), once per mesh level, under the MATLAB
%   profiler. For every run:
%     mesh          COMSOL meshing of mesh3
%     FEM P1, P2    COMSOL study std3 (solve), linear and quadratic
%     generation    BIOCAD's P1 RC circuit: assembly + netlist writing
%     Xyce          full circuit, KLU direct solver, 8 MPI processes
%   Same mesh, same 25 frequencies (100 Hz to 10 GHz). SPICE is P1, so
%   the fair comparison is SPICE against FEM P1 (same unknowns).
%   The time of each step is fitted as t = a N^p (N = mesh nodes), and the
%   slowest profiled lines are listed.
%   Output: simulation/Benchmark/tic_<date>: runs.csv, scaling.csv,
%   hot_lines.csv, benchmark_tic.png, summary.md.

    p = inputParser;
    addParameter(p, 'Configs', {'2pt', '4pt'});
    addParameter(p, 'Levels', [7 6 5 4]);
    addParameter(p, 'Out', '');
    parse(p, varargin{:});
    o = p.Results;
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    cd(root);
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'), fullfile(root, 'tests', 'validation'));
    out = o.Out;
    if isempty(out)
        out = fullfile(root, 'simulation', 'Benchmark', ['tic_' char(datetime('now', 'Format', 'yyyyMMdd_HHmm'))]);
    end
    if ~isfolder(out), mkdir(out); end
    diary(fullfile(out, 'console.log'));
    stopDiary = onCleanup(@() diary('off'));
    runs = fullfile(tempdir, 'biocad_benchmark_tic');      % raw runs, outside the repository

    rows = {}; H = {};
    for cfg = cellstr(o.Configs)
        for lev = o.Levels
            fprintf('\n===== TiC %s, level %d =====\n', cfg{1}, lev);
            profile('clear'); profile('on');
            wall = tic;
            try
                S = run_tic_crosscheck(cfg, lev, runs);
            catch ME
                profile('off');
                fprintf(2, 'TiC %s level %d failed: %s\n', cfg{1}, lev, ME.message);
                continue
            end
            tWall = toc(wall);
            profile('off');
            info = profile('info');
            st = jsondecode(fileread(fullfile(S(end).dir, 'run_stats.json')));
            res = readtable(fullfile(S(end).dir, 'tic_results.csv'));
            gapP1 = max(res.err_Z2_vs_P1_pct);
            if strcmp(cfg{1}, '4pt'), gapP1 = max(res.err_Z4_vs_P1_pct); end
            rows(end+1, :) = {cfg{1}, lev, st.mesh_nodes, st.mesh_elements, st.fem_p1_dof, st.fem_dof, ...
                st.spice_resistors, st.mesh_seconds, st.fem_p1_seconds_solver, st.fem_seconds_solver, ...
                st.spice_seconds_setup, st.spice_seconds_xyce, tWall, gapP1}; %#ok<AGROW>
            H = [H; profileLines(info, root, cfg{1}, lev, tWall)]; %#ok<AGROW>
            fprintf('Mesh %d nodes: FEM P1 %.1f s, FEM P2 %.1f s, SPICE generation %.1f s, Xyce %.1f s\n', ...
                st.mesh_nodes, st.fem_p1_seconds_solver, st.fem_seconds_solver, st.spice_seconds_setup, st.spice_seconds_xyce);
        end
    end
    T = cell2table(rows, 'VariableNames', {'config', 'level', 'mesh_nodes', 'mesh_elements', ...
        'fem_p1_dof', 'fem_p2_dof', 'spice_resistors', 't_mesh', 't_fem_p1', 't_fem_p2', ...
        't_spice_generation', 't_xyce', 't_wall', 'gap_spice_vs_fem_p1_pct'});
    writetable(T, fullfile(out, 'runs.csv'));

    % Scaling t = a N^p
    stages = {'t_mesh', 't_fem_p1', 't_fem_p2', 't_spice_generation', 't_xyce'};
    Sc = {};
    for cfg = unique(T.config)'
        R = T(strcmp(T.config, cfg{1}), :);
        for k = 1:numel(stages)
            [pexp, n] = fitExponent(R.mesh_nodes, R.(stages{k}));
            Sc(end+1, :) = {cfg{1}, stages{k}, pexp, n, max(R.(stages{k}))}; %#ok<AGROW>
        end
    end
    Sc = cell2table(Sc, 'VariableNames', {'config', 'stage', 'exponent', 'points', 'largest_t'});
    writetable(Sc, fullfile(out, 'scaling.csv'));
    if ~isempty(H)
        H = cell2table(H, 'VariableNames', {'config', 'level', 'function', 'line', 'seconds', 'share_pct', 'code'});
        H = sortrows(H, 'seconds', 'descend');
        writetable(H, fullfile(out, 'hot_lines.csv'));
    end

    % Plot
    fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 1200 500]);
    tl = tiledlayout(fig, 1, numel(unique(T.config)));
    for cfg = unique(T.config)'
        ax = nexttile(tl); hold(ax, 'on');
        R = sortrows(T(strcmp(T.config, cfg{1}), :), 'mesh_nodes');
        labels = {'COMSOL meshing', 'FEM P1 (same unknowns as SPICE)', 'FEM P2', ...
            'SPICE: circuit generation', 'SPICE: Xyce solve (full circuit)'};
        for k = 1:numel(stages)
            loglog(ax, R.mesh_nodes, max(R.(stages{k}), 1e-2), '-o', 'DisplayName', labels{k});
        end
        set(ax, 'XScale', 'log', 'YScale', 'log'); grid(ax, 'on');
        xlabel(ax, 'mesh nodes'); ylabel(ax, 'time (s)');
        title(ax, sprintf('TiC chip, %s', strrep(cfg{1}, 'pt', ' electrodes')));
        legend(ax, 'Location', 'northwest');
    end
    exportgraphics(fig, fullfile(out, 'benchmark_tic.png'), 'BackgroundColor', 'white', 'Resolution', 150);
    close(fig);

    % Summary
    fid = fopen(fullfile(out, 'summary.md'), 'w');
    fprintf(fid, '# TiC chip benchmark: FEM against SPICE\n\n25 frequencies (100 Hz to 10 GHz). SPICE = P1 RC circuit solved by Xyce (KLU, 8 MPI processes).\n\n');
    fprintf(fid, '| Config | Level | Nodes | FEM P1 DOF | FEM P2 DOF | Meshing (s) | FEM P1 (s) | FEM P2 (s) | SPICE generation (s) | Xyce (s) | SPICE vs FEM P1 (%%) |\n|---|---|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(T)
        fprintf(fid, '| %s | %d | %d | %d | %d | %.1f | %.1f | %.1f | %.1f | %.1f | %.2g |\n', T.config{k}, T.level(k), ...
            T.mesh_nodes(k), T.fem_p1_dof(k), T.fem_p2_dof(k), T.t_mesh(k), T.t_fem_p1(k), T.t_fem_p2(k), ...
            T.t_spice_generation(k), T.t_xyce(k), T.gap_spice_vs_fem_p1_pct(k));
    end
    fprintf(fid, '\n## Scaling t = a N^p (N = mesh nodes)\n\n| Config | Stage | p | Points | Largest time (s) |\n|---|---|---|---|---|\n');
    for k = 1:height(Sc)
        fprintf(fid, '| %s | %s | %.2f | %d | %.1f |\n', Sc.config{k}, Sc.stage{k}, Sc.exponent(k), Sc.points(k), Sc.largest_t(k));
    end
    if istable(H) && height(H) > 0
        fprintf(fid, '\n## Slowest lines (profiler)\n\n| Config | Level | Function | Line | Time (s) | Share (%%) | Code |\n|---|---|---|---|---|---|---|\n');
        for k = 1:min(20, height(H))
            fprintf(fid, '| %s | %d | %s | %d | %.1f | %.1f | `%s` |\n', H.config{k}, H.level(k), H.function{k}, ...
                H.line(k), H.seconds(k), H.share_pct(k), strrep(H.code{k}, '|', '\|'));
        end
    end
    fclose(fid);
    fprintf('\nTiC benchmark written to %s\n', out);
end

function rows = profileLines(info, root, cfg, lev, wall)
% Leaf lines over 0.5 s in BIOCAD code (src, utils, tests/validation).
    ft = info.FunctionTable;
    names = regexprep({ft.FunctionName}, '^.*>', '');
    rows = {};
    for k = 1:numel(ft)
        if ~startsWith(ft(k).FileName, root, 'IgnoreCase', true), continue, end
        L = ft(k).ExecutedLines;
        for j = 1:size(L, 1)
            if L(j, 3) < 0.5, continue, end
            code = '';
            try
                txt = readlines(ft(k).FileName); code = strtrim(char(txt(L(j, 1))));
            catch
            end
            calls = any(cellfun(@(n) ~isempty(regexp(code, ['\<' n '\s*\('], 'once')), unique(names)));
            if calls, continue, end
            rows(end+1, :) = {cfg, lev, ft(k).FunctionName, L(j, 1), L(j, 3), 100 * L(j, 3) / wall, code}; %#ok<AGROW>
        end
    end
end

function [pexp, n] = fitExponent(N, t)
    ok = isfinite(N) & isfinite(t) & t > 0.05 & N > 0;
    n = nnz(ok); pexp = NaN;
    if n >= 3
        c = polyfit(log(N(ok)), log(t(ok)), 1);
        pexp = c(1);
    end
end
