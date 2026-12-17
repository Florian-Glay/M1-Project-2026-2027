function run_case2_case3(ids, meshes)
%RUN_CASE2_CASE3  Compute and save the Case 2 and Case 3 reference runs.
%   Uses the Validation tab of BIOCAD (no clicks): 'case2' (double layer),
%   'case3' (four-point probes) and 'case3dl' (probes and double layer).
%   Each run is copied to the folder listed in utils/biocadValidationCases.m,
%   with its files renamed the same.
%
%   run_case2_case3                        % everything, three meshes each
%   run_case2_case3({'case3'}, {'Coarse'}) % one quick run
%
%   Needs COMSOL LiveLink and Xyce (WSL), like the app.

    if nargin < 1 || isempty(ids), ids = {'case2', 'case3', 'case3dl'}; end
    if nargin < 2, meshes = {}; end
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
    cases = biocadValidationCases();

    app = biocad;
    closer = onCleanup(@() delete(app));
    app.settings.workingDir = fullfile(tempdir, 'biocad_validation_runs');
    if ~isfolder(app.settings.workingDir), mkdir(app.settings.workingDir); end
    app.settings.srcDir = root;
    for v = 1:numel(ids)
        c = cases(strcmp({cases.id}, ids{v}));
        todo = meshes;
        if isempty(todo), todo = c.meshes; end
        for m = 1:numel(todo)
            buildValidationTab(app, 'select', ids{v}, todo{m});
            buildValidationTab(app, 'run');
            r = buildValidationTab(app, 'result');
            % After a failed run, 'result' is still the previous one.
            tag = sprintf('Validation_%s_%s_', ids{v}, strrep(lower(todo{m}), ' ', '_'));
            assert(~isempty(r) && contains(r.dir, tag), ...
                'The %s %s run failed: see the log above.', ids{v}, todo{m});
            fprintf('%s\n', r.lines{:});
            dst = fullfile(root, c.saved{strcmp(c.meshes, todo{m})});
            [~, name] = fileparts(dst);
            if ~isfolder(fileparts(dst)), mkdir(fileparts(dst)); end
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
