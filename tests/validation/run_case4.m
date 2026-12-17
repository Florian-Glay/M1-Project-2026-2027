function run_case4(meshes, cm2)
%RUN_CASE4  Run validation Case 4 through the BIOCAD app, without clicking.
%   Same settings as Case 1: 10 Hz to 10 GHz, 9 points per decade, 25 mV,
%   SPICE + FEM + ANA. Each result folder is copied to
%   simulation/Cas_4_validation/Cas_4_<mesh>, files renamed Cas_4_<mesh>.*
%
%   run_case4                         % all three meshes
%   run_case4({'coarse'})             % one mesh
%   run_case4({'normal'}, [1.5 80])   % CM2 = CM1: must reproduce Case 1
%
%   Needs COMSOL LiveLink and Xyce (WSL), like the app itself.

    if nargin < 1 || isempty(meshes), meshes = {'coarse', 'normal', 'extra_fin'}; end
    if nargin < 2 || isempty(cm2), cm2 = [1.1 75]; end
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    cd(root);
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'), fullfile(root, 'tests', 'validation'));
    addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
    try
        mphtags;
    catch
        port = mphstartcomsolmphserver('hide', 'on', 'np', 2);
        mphstart(port);
    end

    density = struct('coarse', 6, 'normal', 5, 'extra_fin', 2);
    outRoot = fullfile(root, 'simulation', 'Cas_4_validation');
    if ~isfolder(outRoot), mkdir(outRoot); end
    sameAsCM1 = isequal(cm2, [1.5 80]);

    app = biocad;
    closer = onCleanup(@() delete(app));
    for k = 1:numel(meshes)
        m = meshes{k};
        file = fullfile(root, 'models', ['milieu_heterogene_3_tranches_' m '.mph']);
        app.loadedModel.model = mphload(file);
        [~, n, e] = fileparts(file);
        app.loadedModel.filename = [n e];
        app.loadedModel.path = file;
        app.settings.dimensions = 3;
        app.settings.probes = 2;
        app.settings.workingDir = fullfile(root, 'simulation');
        app.settings.srcDir = root;
        biocadMaterialUI('refresh', app);
        app.CM1_conduct.Value = 1.5;     app.CM1_permit.Value = 80;
        app.CM2_conduct.Value = cm2(1);  app.CM2_permit.Value = cm2(2);

        app.MeshdensitySlider.Value = density.(m);
        app.MeshnumberEditField.Value = 1;
        app.StudynumberEditField.Value = 1;
        app.TerminalnumberEditField.Value = 1;
        app.minFrequencyEditField.Value = 10;   app.minFrequencyUnitDropDown.Value = 'Hz';
        app.maxFrequencyEditField.Value = 1e10; app.maxFrequencyUnitDropDown.Value = 'Hz';
        app.intFrequencyEditField.Value = 5e5;  app.intFrequencyUnitDropDown.Value = 'Hz';
        app.PointsperdecadeEditField.Value = 9;
        app.VoltageDropEditField.Value = 25;    app.VoltageUnitDropDown.Value = 'mV';
        app.StudiesListBox.Value = {'Finite Elements', 'Analytical'};
        app.lastResultFolderName = '';

        fprintf('\n=== Case 4 %s (CM2 sigma %g, eps_r %g) ===\n', m, cm2);
        biocadStudyUI('run', app, false);
        cd(root);
        res = char(app.lastResultFolderName);
        if isempty(res)
            error('Case 4 %s: the study failed, see the log above.', m);
        end
        [~, resName] = fileparts(res);
        src = fullfile(root, 'simulation', resName);
        name = ['Cas_4_' m];
        if sameAsCM1, name = [name '_CM2_egal_CM1']; end
        dst = fullfile(outRoot, name);
        if isfolder(dst), rmdir(dst, 's'); end
        copyfile(src, dst);
        files = dir(fullfile(dst, [resName '*']));
        for j = 1:numel(files)
            movefile(fullfile(dst, files(j).name), ...
                fullfile(dst, strrep(files(j).name, resName, name)));
        end
        fprintf('Results copied to %s\n', dst);
    end
end
