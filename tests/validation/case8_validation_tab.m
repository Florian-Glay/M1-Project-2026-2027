function case8_validation_tab(runCases, checkSaved)
%CASE8_VALIDATION_TAB  Section 8: check the Validation tab, without clicking.
%   case8_validation_tab                 shows every saved run in the tab
%   case8_validation_tab({'case4','Coarse'; 'case1','Coarse'})
%                                        also runs these cases from the tab
%
%   For each case the tab is driven through its own actions ('select',
%   'show', 'run'), exactly what the buttons call. Screenshots and the
%   summary lines go to simulation/Cas_8_validation. Running a case needs
%   COMSOL LiveLink and Xyce (WSL), like the app.

    if nargin < 1, runCases = cell(0, 2); end
    if nargin < 2, checkSaved=true; end
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    cd(root);
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'), fullfile(root, 'tests', 'validation'));
    outDir = fullfile(root, 'simulation', 'Cas_8_validation');
    if ~isfolder(outDir), mkdir(outDir); end
    if ~isempty(runCases)
        addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
        try
            mphtags;
        catch
            port = mphstartcomsolmphserver('hide', 'on', 'np', 4);
            mphstart(port);
        end
    end

    app = biocad;
    closer = onCleanup(@() delete(app));
    % New runs go to a temporary folder, not into the repository.
    app.settings.workingDir = fullfile(tempdir, 'biocad_validation_runs');
    if ~isfolder(app.settings.workingDir), mkdir(app.settings.workingDir); end
    app.settings.srcDir = root;
    tab = findall(app.MainTabGroup, 'Tag', 'BiocadValidationTab');
    assert(~isempty(tab), 'The Validation tab is missing.');
    app.MainTabGroup.SelectedTab = tab;
    fprintf('MATLAB %s, tabs: %s\n', version, strjoin(arrayfun(@(t) t.Title, ...
        app.MainTabGroup.Children, 'UniformOutput', false), ' | '));

    log = {};
    cases = biocadValidationCases(root);
    if ~checkSaved, cases=cases([]); end
    for c = 1:numel(cases)
        for m = 1:numel(cases(c).meshes)
            if ~hasRun(fullfile(root, cases(c).saved{m})), continue, end
            buildValidationTab(app, 'select', cases(c).id, cases(c).meshes{m});
            buildValidationTab(app, 'show');
            r = buildValidationTab(app, 'result');
            log = [log, {sprintf('== Saved run, %s, %s mesh', cases(c).title, cases(c).meshes{m})}, r.lines]; %#ok<AGROW>
            if m == numel(cases(c).meshes) || ~hasRun(fullfile(root, cases(c).saved{m + 1}))
                shot(app, fullfile(outDir, sprintf('saved_%s.png', cases(c).id)));
            end
            % A saved run is shown twice from different meshes: the second
            % must not keep the first one's numbers.
            assert(contains(r.lines{1}, strrep(cases(c).saved{m}, '/', filesep)), 'Wrong folder shown.');
        end
    end

    for k = 1:size(runCases, 1)
        id = runCases{k, 1}; mesh = runCases{k, 2};
        buildValidationTab(app, 'select', id, mesh);
        t = tic;
        buildValidationTab(app, 'run');
        r = buildValidationTab(app, 'result');
        assert(~isempty(r) && contains(r.dir, ['Validation_' id '_' lower(strrep(mesh, ' ', '_')) '_']), 'The run of %s did not finish.', id);
        log = [log, {sprintf('== Run from the tab, %s, %s mesh (%.0f s)', id, mesh, toc(t))}, r.lines]; %#ok<AGROW>
        shot(app, fullfile(outDir, sprintf('run_%s_%s.png', id, lower(strrep(mesh, ' ', '_')))));
        if k == size(runCases, 1)
            % The two buttons under Run, on the last run.
            buildValidationTab(app, 'open');
            sel = app.MainTabGroup.SelectedTab;
            ctx = getappdata(app.UIFigure, 'BiocadSimulationContext');
            okOpen = strcmp(sel.Tag, 'BiocadSimulationTab') && strcmp(char(ctx.loadedFolder), r.dir);
            shot(app, fullfile(outDir, 'button_open_simulation.png'));
            buildValidationTab(app, 'compare');
            sel = app.MainTabGroup.SelectedTab;
            okTwo = strcmp(sel.Tag, 'BiocadTwoSimulations');
            shot(app, fullfile(outDir, 'button_compare_saved.png'));
            log = [log, {sprintf('== Buttons: open in Simulation tab %s, compare with saved run %s', ...
                passText(okOpen), passText(okTwo))}]; %#ok<AGROW>
        end
    end

    fid = fopen(fullfile(outDir, 'validation_tab_log.txt'), 'w');
    fprintf(fid, '%s\n', log{:});
    fclose(fid);
    fprintf('%s\n', log{:});
end

function tf = hasRun(d)
    tf = ~isempty(dir(fullfile(d, '*.fem'))) || ~isempty(dir(fullfile(d, '*.cir.FD.csv')));
end

function t = passText(ok)
    if ok, t = 'OK'; else, t = 'FAILED'; end
end

function shot(app, file)
    drawnow; pause(1);
    exportapp(app.UIFigure, file);
end
