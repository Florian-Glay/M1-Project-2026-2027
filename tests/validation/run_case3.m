function run_case3(variants, meshes)
%RUN_CASE3  Validation Case 3 (four-point probes), run through the app.
%   Uses the Validation tab of BIOCAD (no clicks): case 'case3' is
%   models/case_3_1_model.mph, 'case3dl' is models/case_3_2_model.mph (with
%   the Case 2 double layer). Each run is copied to
%   simulation/Cas_3_validation/Cas_3[_DL]_<mesh>, files renamed the same.
%
%   run_case3                              % both models, three meshes
%   run_case3({'case3'}, {'Coarse'})       % one quick run
%
%   Needs COMSOL LiveLink and Xyce (WSL), like the app.

    if nargin < 1 || isempty(variants), variants = {'case3', 'case3dl'}; end
    if nargin < 2 || isempty(meshes), meshes = {'Coarse', 'Normal', 'Extra fine'}; end
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    cd(root);
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'));
    addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
    try
        mphtags;
    catch
        port = mphstartcomsolmphserver('hide', 'on', 'np', 4);
        mphstart(port);
    end
    outRoot = fullfile(root, 'simulation', 'Cas_3_validation');
    if ~isfolder(outRoot), mkdir(outRoot); end

    app = biocad;
    closer = onCleanup(@() delete(app));
    app.settings.workingDir = fullfile(tempdir, 'biocad_validation_runs');
    if ~isfolder(app.settings.workingDir), mkdir(app.settings.workingDir); end
    app.settings.srcDir = root;
    for v = 1:numel(variants)
        for m = 1:numel(meshes)
            buildValidationTab(app, 'select', variants{v}, meshes{m});
            buildValidationTab(app, 'run');
            r = buildValidationTab(app, 'result');
            assert(~isempty(r) && contains(r.dir, ['Validation_' variants{v} '_' strrep(lower(meshes{m}), ' ', '_') '_']), ...
                'The %s run failed: see the log above.', variants{v});
            fprintf('%s\n', r.lines{:});
            prefix = 'Cas_3_';
            if strcmp(variants{v}, 'case3dl'), prefix = 'Cas_3_DL_'; end
            name = [prefix strrep(lower(meshes{m}), ' ', '_')];
            name = strrep(name, 'extra_fine', 'extra_fin');   % same names as Cases 1 and 4
            dst = fullfile(outRoot, name);
            if isfolder(dst), rmdir(dst, 's'); end
            copyfile(r.dir, dst);
            [~, runName] = fileparts(r.dir);
            files = dir(fullfile(dst, [runName '*']));
            for j = 1:numel(files)
                movefile(fullfile(dst, files(j).name), fullfile(dst, strrep(files(j).name, runName, name)));
            end
            fprintf('Copied to %s\n', dst);
        end
    end
end
