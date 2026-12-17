function case1_report(rootDir)
%CASE1_REPORT  Reference files and Re/Im plots for validation Case 1.
%   Case 1: homogeneous medium between two electrodes,
%   L = 1 mm, S = 1 mm^2, sigma = 1.5 S/m, eps_r = 80.
%   Exact impedance: Z(f) = L / (S * (sigma + j*2*pi*f*eps0*eps_r)).
%
%   For each mesh folder (Cas_1_coarse, Cas_1_normal, Cas_1_extra_fin)
%   this writes, next to the results:
%     <mesh>_reference.csv  f, exact Re/Im, SPICE/FEM/ANA Re/Im and the
%                           complex error 100|Z-Zref|/|Zref| of each
%     reim_<mesh>.png       Re(Z) and -Im(Z) versus frequency, all methods
%                           overlaid on the exact curve
%
%   Run from the repository root:
%     addpath('src','utils','tests/validation'); case1_report

    if nargin < 1
        rootDir = fullfile('simulation', 'Cas_1_validation');
    end

    L = 1e-3; S = 1e-6; sigma = 1.5; epsr = 80; eps0 = 8.854187817e-12;
    zExact = @(f) L ./ (S .* (sigma + 1i * 2 * pi * f(:) * eps0 * epsr));

    meshes  = {'coarse', 'normal', 'extra_fin'};
    methods = {'SPICE', 'FEM', 'ANA'};
    colors  = {[0 0.45 0.74], [0.85 0.33 0.10], [0.47 0.67 0.19]};

    for k = 1:numel(meshes)
        name = ['Cas_1_' meshes{k}];
        dirK = fullfile(rootDir, name);
        res  = CompareResults(dirK, 'Methods', methods, 'Reference', 'ANA');
        f    = res.freq(:);
        Zr   = zExact(f);

        T = table(f, real(Zr), imag(Zr), 'VariableNames', {'f_Hz', 'ReZ_exact_Ohm', 'ImZ_exact_Ohm'});
        for m = 1:numel(methods)
            Z = res.data.(methods{m}).Z(:);
            T.(['ReZ_' methods{m} '_Ohm'])   = real(Z);
            T.(['ImZ_' methods{m} '_Ohm'])   = imag(Z);
            T.(['err_' methods{m} '_pct'])   = 100 * abs(Z - Zr) ./ abs(Zr);
        end
        writetable(T, fullfile(dirK, [name '_reference.csv']));

<<<<<<< HEAD
        fig = figure('Visible', 'off', 'Position', [100 100 1100 450]);
=======
        fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 1100 450]);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
        title(ax1, ['Case 1 ' strrep(meshes{k}, '_', '-') ': real part']);
        title(ax2, ['Case 1 ' strrep(meshes{k}, '_', '-') ': imaginary part']);
        legend(ax1, 'Location', 'southwest'); legend(ax2, 'Location', 'northwest');
        exportgraphics(fig, fullfile(rootDir, ['reim_' meshes{k} '.png']), 'Resolution', 150);
        close(fig);

        fprintf('%-10s max error vs exact: SPICE %.2e %%, FEM %.2e %%, ANA %.2e %%\n', meshes{k}, ...
            max(T.err_SPICE_pct), max(T.err_FEM_pct), max(T.err_ANA_pct));
    end
end
