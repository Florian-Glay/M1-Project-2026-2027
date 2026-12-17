function case4_screenshots(rootDir)
%CASE4_SCREENSHOTS  Screenshots of the BIOCAD Comparison tab for Case 4.
%   For each result folder simulation/Cas_4_validation/Cas_4_<mesh>, opens
%   it in the Comparison tab (SPICE, FEM and ANA ticked, ANA reference,
%   complex error, 1 % threshold, the tab defaults) and saves
%   comparison_<mesh>.png next to the README, like the Case 1 figures.
%
%   Run from the repository root:
%     addpath('src','utils','tests/validation'); case4_screenshots

    if nargin < 1
        rootDir = fullfile(pwd, 'simulation', 'Cas_4_validation');
    end
    folders = dir(fullfile(rootDir, 'Cas_4_*'));
    folders = folders([folders.isdir]);

    app = biocad;
    closer = onCleanup(@() delete(app));
    tab = findobj(app.MainTabGroup.Children, 'flat', 'Title', 'Comparison');
    assert(~isempty(tab), 'Comparison tab not found.');
    app.MainTabGroup.SelectedTab = tab;
    lastBtn = findall(tab, 'Type', 'uibutton', 'Text', 'Last simulation');
    app.settings.workingDir = rootDir;

    for k = 1:numel(folders)
        name = folders(k).name;
        app.lastResultFolderName = name;
        lastBtn.ButtonPushedFcn(lastBtn, []);
        drawnow; pause(2);
        out = fullfile(rootDir, ['comparison_' erase(name, 'Cas_4_') '.png']);
        exportapp(app.UIFigure, out);
        fprintf('Saved %s\n', out);
    end
end
