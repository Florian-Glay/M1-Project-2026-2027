function T = case7_report(outRoot)
%CASE7_REPORT  Tables and plots for section 7 (TiC chip, FEM vs SPICE).
%   Reads the folders written by run_tic_crosscheck in
%   simulation/Cas_7_TiC and writes there:
%     tic_convergence.csv   one row per configuration and mesh
%     bode_nyquist_<cfg>.png  FEM and SPICE on every mesh
%     error_vs_freq_<cfg>.png SPICE vs FEM gap against frequency
%     convergence.png       gaps against mesh size, both configurations
%   "Finest FEM" below is FEM with quadratic elements on the finest mesh:
%   the best estimate available, since the chip has no exact solution.

    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    if nargin < 1 || isempty(outRoot), outRoot = fullfile(root, 'simulation', 'Cas_7_TiC'); end
    configs = {'2pt', '4pt'};
    meshes = {'coarse', 'normal', 'fine', 'finer'};
    rows = {};
    for c = 1:numel(configs)
        cfg = configs{c};
        zcol = 'Z2'; if strcmp(cfg, '4pt'), zcol = 'Z4'; end
        runs = struct('mesh', {}, 'D', {}, 'stats', {});
        for m = 1:numel(meshes)
            d = fullfile(outRoot, sprintf('TiC_%s_%s', cfg, meshes{m}));
            if ~isfile(fullfile(d, 'tic_results.csv')), continue, end
            runs(end+1) = struct('mesh', meshes{m}, ...
                'D', readtable(fullfile(d, 'tic_results.csv')), ...
                'stats', jsondecode(fileread(fullfile(d, 'run_stats.json')))); %#ok<AGROW>
        end
        if isempty(runs), continue, end
        f = runs(1).D.freq_Hz;
        get = @(D, who) D.([who '_Re_' zcol]) + 1i * D.([who '_Im_' zcol]);
        best = get(runs(end).D, 'FEM');
        for k = 1:numel(runs)
            D = runs(k).D; s = runs(k).stats;
            fem = get(D, 'FEM'); fem1 = get(D, 'FEMP1'); spi = get(D, 'SPICE');
            e = @(a, b) max(100 * abs(a - b) ./ abs(b));
            i100 = 1; [~, i1M] = min(abs(f - 1e6));
            rows(end+1, :) = {cfg, runs(k).mesh, s.mesh_nodes, s.mesh_elements, ...
                s.fem_dof, s.fem_seconds_solver, s.fem_p1_dof, ...
                s.spice_resistors, s.spice_seconds_xyce, ...
                e(spi, fem), e(spi, fem1), e(fem, best), e(spi, best), ...
                real(fem(i100)), imag(fem(i100)), real(spi(i100)), imag(spi(i100)), ...
                abs(fem(i1M)), abs(spi(i1M))}; %#ok<AGROW>
        end
        plotRuns(outRoot, cfg, zcol, runs, get, f);
    end
    T = cell2table(rows, 'VariableNames', {'config', 'mesh', 'nodes', 'tetrahedra', ...
        'fem_dof_P2', 'fem_seconds_P2', 'fem_dof_P1', 'spice_resistors', 'xyce_seconds', ...
        'max_err_SPICE_vs_FEM_pct', 'max_err_SPICE_vs_FEM_P1_pct', ...
        'max_err_FEM_vs_finest_FEM_pct', 'max_err_SPICE_vs_finest_FEM_pct', ...
        'FEM_Re_Z_100Hz', 'FEM_Im_Z_100Hz', 'SPICE_Re_Z_100Hz', 'SPICE_Im_Z_100Hz', ...
        'FEM_absZ_1MHz', 'SPICE_absZ_1MHz'});
    writetable(T, fullfile(outRoot, 'tic_convergence.csv'));
    disp(T(:, [1 2 3 5 10 11 12 13]));
    plotConvergence(outRoot, T);
end

function plotRuns(outRoot, cfg, zcol, runs, get, f)
    colors = lines(numel(runs));
    fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [0 0 1200 800]);
    t = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
    title(t, sprintf('TiC chip, %s: FEM (solid) and SPICE (dashed) on each mesh, %s', ...
        strrep(cfg, 'pt', ' electrodes'), zcol), 'Interpreter', 'none');
    a1 = nexttile(t); a2 = nexttile(t); a3 = nexttile(t, [1 2]);
    hold([a1 a2 a3], 'on');
    names = {};
    for k = 1:numel(runs)
        fem = get(runs(k).D, 'FEM'); spi = get(runs(k).D, 'SPICE');
        semilogx(a1, f, 20*log10(abs(fem)), '-', 'Color', colors(k, :), 'LineWidth', 1.4);
        semilogx(a1, f, 20*log10(abs(spi)), '--', 'Color', colors(k, :), 'LineWidth', 1.4);
        semilogx(a2, f, angle(fem)*180/pi, '-', 'Color', colors(k, :), 'LineWidth', 1.4);
        semilogx(a2, f, angle(spi)*180/pi, '--', 'Color', colors(k, :), 'LineWidth', 1.4);
        plot(a3, real(fem), -imag(fem), '-o', 'Color', colors(k, :), 'MarkerSize', 3);
        plot(a3, real(spi), -imag(spi), '--x', 'Color', colors(k, :), 'MarkerSize', 4);
        names = [names, {['FEM ' runs(k).mesh], ['SPICE ' runs(k).mesh]}]; %#ok<AGROW>
    end
    set([a1 a2], 'XScale', 'log'); grid([a1 a2 a3], 'on'); box([a1 a2 a3], 'on');
    xlabel(a1, 'Frequency (Hz)'); ylabel(a1, '|Z| (dB re 1 ohm)');
    xlabel(a2, 'Frequency (Hz)'); ylabel(a2, 'Phase of Z (deg)');
    xlabel(a3, 'Re(Z) (ohm)'); ylabel(a3, '-Im(Z) (ohm)');
    allZ = cell2mat(arrayfun(@(r) [get(r.D, 'FEM'); get(r.D, 'SPICE')], runs(:), 'UniformOutput', false));
    if all(real(allZ) > 0 & -imag(allZ) > 0)
        % The double layer makes -Im(Z) 400 times Re(Z) at 100 Hz: log axes.
        title(a3, 'Nyquist (log scale on both axes; each point is one frequency)');
        set(a3, 'XScale', 'log', 'YScale', 'log');
    else
        % Z4 has a slightly positive phase around 1 MHz: linear, same scale.
        title(a3, 'Nyquist (same scale on both axes; each point is one frequency)');
        axis(a3, 'equal');
    end
    legend(a1, names, 'Location', 'southwest', 'Interpreter', 'none', 'NumColumns', 2);
    exportgraphics(fig, fullfile(outRoot, ['bode_nyquist_' cfg '.png']), 'Resolution', 150);
    close(fig);

    fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [0 0 1000 450]);
    ax = axes(fig); hold(ax, 'on');
    for k = 1:numel(runs)
        D = runs(k).D;
        loglog(ax, f, D.(['err_' zcol '_pct']), '-o', 'Color', colors(k, :), 'MarkerSize', 3, 'LineWidth', 1.3);
    end
    set(ax, 'XScale', 'log', 'YScale', 'log'); grid(ax, 'on'); box(ax, 'on');
    xlabel(ax, 'Frequency (Hz)'); ylabel(ax, '100 |Z_{SPICE} - Z_{FEM}| / |Z_{FEM}| (%)');
    title(ax, sprintf('TiC %s: SPICE vs FEM (quadratic), same mesh', strrep(cfg, 'pt', ' electrodes')));
    legend(ax, {runs.mesh}, 'Location', 'best');
    exportgraphics(fig, fullfile(outRoot, ['error_vs_freq_' cfg '.png']), 'Resolution', 150);
    close(fig);
end

function plotConvergence(outRoot, T)
    fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [0 0 1000 450]);
    ax = axes(fig); hold(ax, 'on');
    style = struct('c2pt', [0 0.447 0.741], 'c4pt', [0.85 0.325 0.098]);
    names = {};
    for cfg = {'2pt', '4pt'}
        r = strcmp(T.config, cfg{1});
        if ~any(r), continue, end
        col = style.(['c' cfg{1}]);
        loglog(ax, T.nodes(r), T.max_err_SPICE_vs_FEM_pct(r), '-o', 'Color', col, 'LineWidth', 1.5);
        loglog(ax, T.nodes(r), T.max_err_SPICE_vs_FEM_P1_pct(r), ':s', 'Color', col, 'LineWidth', 1.2);
        names = [names, {[cfg{1} ': SPICE vs FEM quadratic'], [cfg{1} ': SPICE vs FEM linear']}]; %#ok<AGROW>
    end
    set(ax, 'XScale', 'log', 'YScale', 'log'); grid(ax, 'on'); box(ax, 'on');
    set(ax, 'XTick', [5e3 1e4 2e4 4e4], 'XTickLabel', {'5,000', '10,000', '20,000', '40,000'});
    xlim(ax, [4e3 5e4]);
    xlabel(ax, 'Mesh nodes'); ylabel(ax, 'Max complex gap over 100 Hz - 10 GHz (%)');
    title(ax, 'TiC chip: SPICE vs FEM on the same mesh, against mesh size');
    legend(ax, names, 'Location', 'best', 'Interpreter', 'none');
    exportgraphics(fig, fullfile(outRoot, 'convergence.png'), 'Resolution', 150);
    close(fig);
end
