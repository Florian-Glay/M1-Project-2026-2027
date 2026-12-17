function case4_report(rootDir)
%CASE4_REPORT  Reference files and Re/Im plots for validation Case 4.
%   Case 4: layered medium between two electrodes, S = 1 mm^2,
%   CM1 (0.3 mm) / CM2 (0.4 mm) / CM1 (0.3 mm),
%   CM1: sigma = 1.5 S/m, eps_r = 80;  CM2: sigma = 1.1 S/m, eps_r = 75.
%   Exact impedance:
%     Z(f) = (L1+L3) / (S (sigma1 + j w eps1)) + L2 / (S (sigma2 + j w eps2))
%   Low-frequency resistance: 400 + 363.64 = 763.64 Ohm.
%
%   For each mesh folder (Cas_4_coarse, Cas_4_normal, Cas_4_extra_fin) this
%   writes <mesh>_reference.csv (exact and SPICE/FEM/ANA Re/Im, complex
%   error of each method) and reim_<mesh>.png. A folder whose name ends in
%   _CM2_egal_CM1 (CM2 given CM1's properties) is checked against the
%   Case 1 formula instead.
%
%   Run from the repository root:
%     addpath('src','utils','tests/validation'); case4_report

    if nargin < 1
        rootDir = fullfile('simulation', 'Cas_4_validation');
    end

    S = 1e-6; eps0 = 8.854187817e-12;
    zLayered = @(f) seriesSlabImpedance(f(:), [0.6e-3 0.4e-3], S, [1.5 1.1], [80 75] * eps0);
    zCase1   = @(f) seriesSlabImpedance(f(:), 1e-3, S, 1.5, 80 * eps0);

    methods = {'SPICE', 'FEM', 'ANA'};
    colors  = {[0 0.45 0.74], [0.85 0.33 0.10], [0.47 0.67 0.19]};
    folders = dir(fullfile(rootDir, 'Cas_4_*'));
    folders = folders([folders.isdir]);
    summary = {};

    for k = 1:numel(folders)
        name = folders(k).name;
        dirK = fullfile(rootDir, name);
        label = strrep(erase(name, 'Cas_4_'), '_', '-');
        if endsWith(name, '_CM2_egal_CM1')
            zExact = zCase1; refName = 'Case 1 formula';
        else
            zExact = zLayered; refName = 'Case 4 formula';
        end
        res = CompareResults(dirK, 'Methods', methods, 'Reference', 'ANA');
        f   = res.freq(:);
        Zr  = zExact(f);

        T = table(f, real(Zr), imag(Zr), 'VariableNames', {'f_Hz', 'ReZ_exact_Ohm', 'ImZ_exact_Ohm'});
        for m = 1:numel(methods)
            Z = res.data.(methods{m}).Z(:);
            T.(['ReZ_' methods{m} '_Ohm']) = real(Z);
            T.(['ImZ_' methods{m} '_Ohm']) = imag(Z);
            T.(['err_' methods{m} '_pct']) = 100 * abs(Z - Zr) ./ abs(Zr);
        end
        writetable(T, fullfile(dirK, [name '_reference.csv']));

        fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 1100 450]);
        ax1 = subplot(1, 2, 1); ax2 = subplot(1, 2, 2);
        semilogx(ax1, f, real(Zr), 'k-', 'LineWidth', 3, 'DisplayName', 'Exact'); hold(ax1, 'on');
        semilogx(ax2, f, -imag(Zr), 'k-', 'LineWidth', 3, 'DisplayName', 'Exact'); hold(ax2, 'on');
        for m = 1:numel(methods)
            Z = res.data.(methods{m}).Z(:);
            semilogx(ax1, f, real(Z), 'o', 'Color', colors{m}, 'MarkerSize', 4, 'DisplayName', methods{m});
            semilogx(ax2, f, -imag(Z), 'o', 'Color', colors{m}, 'MarkerSize', 4, 'DisplayName', methods{m});
        end
        grid(ax1, 'on'); grid(ax2, 'on');
        xlabel(ax1, 'Frequency (Hz)'); ylabel(ax1, 'Re(Z) (\Omega)');
        xlabel(ax2, 'Frequency (Hz)'); ylabel(ax2, '-Im(Z) (\Omega)');
        title(ax1, ['Case 4 ' label ': real part']);
        title(ax2, ['Case 4 ' label ': imaginary part']);
        legend(ax1, 'Location', 'southwest'); legend(ax2, 'Location', 'northwest');
        exportgraphics(fig, fullfile(rootDir, ['reim_' erase(name, 'Cas_4_') '.png']), 'Resolution', 150);
        close(fig);

        % Bode (modulus, phase), Nyquist and complex error, all methods
        fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 1100 800]);
        ax = gobjects(4, 1);
        for i = 1:4, ax(i) = subplot(2, 2, i); hold(ax(i), 'on'); grid(ax(i), 'on'); end
        set(ax([1 2 4]), 'XScale', 'log'); set(ax([1 4]), 'YScale', 'log');
        plot(ax(1), f, abs(Zr), 'k-', 'LineWidth', 3, 'DisplayName', 'Exact');
        plot(ax(2), f, angle(Zr) * 180 / pi, 'k-', 'LineWidth', 3, 'DisplayName', 'Exact');
        plot(ax(3), real(Zr), -imag(Zr), 'k-', 'LineWidth', 3, 'DisplayName', 'Exact');
        for m = 1:numel(methods)
            Z = res.data.(methods{m}).Z(:);
            c = {'o', 'Color', colors{m}, 'MarkerSize', 4, 'DisplayName', methods{m}};
            plot(ax(1), f, abs(Z), c{:});
            plot(ax(2), f, angle(Z) * 180 / pi, c{:});
            plot(ax(3), real(Z), -imag(Z), c{:});
            plot(ax(4), f, max(T.(['err_' methods{m} '_pct']), 1e-14), '-o', c{2:end});
        end
        yline(ax(4), 1, 'r--', '1 %', 'DisplayName', 'Limit');
        xlabel(ax(1), 'Frequency (Hz)'); ylabel(ax(1), '|Z| (\Omega)');
        xlabel(ax(2), 'Frequency (Hz)'); ylabel(ax(2), 'Phase (deg)');
        xlabel(ax(3), 'Re(Z) (\Omega)'); ylabel(ax(3), '-Im(Z) (\Omega)'); axis(ax(3), 'equal');
        xlabel(ax(4), 'Frequency (Hz)'); ylabel(ax(4), 'e(f) = 100|Z-Z_{ref}|/|Z_{ref}| (%)');
        title(ax(1), 'Bode: modulus'); title(ax(2), 'Bode: phase');
        title(ax(3), 'Nyquist'); title(ax(4), ['Complex error vs ' refName]);
        legend(ax(1), 'Location', 'southwest'); legend(ax(4), 'Location', 'best');
        sgtitle(fig, ['Case 4 ' label]);
        exportgraphics(fig, fullfile(rootDir, ['bode_nyquist_' erase(name, 'Cas_4_') '.png']), 'Resolution', 150);
        close(fig);

        line = sprintf('%-22s vs %s: Re(Z) at %g Hz = %.2f Ohm; max error SPICE %.2e %%, FEM %.2e %%, ANA %.2e %%', ...
            label, refName, f(1), real(res.data.ANA.Z(1)), ...
            max(T.err_SPICE_pct), max(T.err_FEM_pct), max(T.err_ANA_pct));
        fprintf('%s\n', line);
        summary{end + 1, 1} = line; %#ok<AGROW>
    end
    writelines(summary, fullfile(rootDir, 'summary.txt'));
end
