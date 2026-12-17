function case6_screenshots(rootDir)
%CASE6_SCREENSHOTS  Screenshots of the "Compare simulations" tab for section 6.
%   Loads, without the folder dialogs:
%     same_twice_<method>.png       Cas_4_normal against itself
%     case1_vs_case4_<method>.png   Cas_1_normal (SIM1, reference) against Cas_4_normal
%     case1_vs_case4_nyquist.png    the same, Nyquist view, ANA
%     different_grid.png            Cas_4_normal against a Case 1 run on another grid
%   and saves them in simulation/Cas_6_validation.
%
%   Run from the repository root, after case6_comparison_check:
%     addpath('src','utils','tests/validation'); case6_screenshots

    if nargin < 1, rootDir = pwd; end
    outDir = fullfile(rootDir, 'simulation', 'Cas_6_validation');
    c1 = fullfile(rootDir, 'simulation', 'Cas_1_validation', 'Cas_1_normal');
    c4 = fullfile(rootDir, 'simulation', 'Cas_4_validation', 'Cas_4_normal');
    grid = fullfile(outDir, 'Cas_1_ANA_grille_7ppd_100Hz_1GHz');

    app = biocad;
    closer = onCleanup(@() delete(app));
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadTwoSimulations');
    app.MainTabGroup.SelectedTab = tab;
    drops = findall(tab, 'Type', 'uidropdown');
    methodDrop = drops(arrayfun(@(d) any(strcmp(d.Items, 'FEM')), drops));
    viewDrop   = drops(arrayfun(@(d) iscell(d.ItemsData) && any(strcmp(d.ItemsData, 'nyquist')), drops));

    shots = {
        c4, c4, 'SPICE', 'bode',    'same_twice_SPICE.png'
        c4, c4, 'FEM',   'bode',    'same_twice_FEM.png'
        c4, c4, 'ANA',   'bode',    'same_twice_ANA.png'
        c1, c4, 'SPICE', 'bode',    'case1_vs_case4_SPICE.png'
        c1, c4, 'FEM',   'bode',    'case1_vs_case4_FEM.png'
        c1, c4, 'ANA',   'bode',    'case1_vs_case4_ANA.png'
        c1, c4, 'ANA',   'nyquist', 'case1_vs_case4_nyquist.png'
        c4, grid, 'ANA', 'bode',    'different_grid.png'
    };
    for k = 1:size(shots, 1)
        buildSimulationComparisonTab(app, 'load', shots{k, 1}, shots{k, 2});
        methodDrop.Value = shots{k, 3};
        viewDrop.Value = shots{k, 4};
        methodDrop.ValueChangedFcn(methodDrop, []);
        drawnow; pause(1.5);
        out = fullfile(outDir, shots{k, 5});
        exportapp(app.UIFigure, out);
        fprintf('Saved %s\n', out);
    end
end
