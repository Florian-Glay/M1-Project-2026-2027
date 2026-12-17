function testSimulationViews(screenshotFolder)
% Simulation tab holds the result views; the main bar keeps the set-up tabs,
% Simulation, Validation and Parametric sweep. Opens the shipped mlapp, no
% COMSOL study is run.
%   testSimulationViews            checks only
%   testSimulationViews(folder)    also saves screenshots in folder
if nargin < 1, screenshotFolder = ''; end
root = fileparts(fileparts(mfilename('fullpath')));
app = biocad;
cleanup = onCleanup(@() closeApplication(app));
drawnow;

% 1. Main bar
top = string({app.MainTabGroup.Children.Title});
views = ["SPICE","FEM","ANA","Comparison","Compare simulations","Probe impedance"];
assert(~any(ismember(views, top)), 'Result views on the main bar: %s', strjoin(top, ' | '));
assert(all(ismember(["Simulation","Validation","Parametric sweep"], top)));
fprintf('Main bar        : %s\n', strjoin(top, ' | '));

% 2. Simulation views, in this order
simulation = findall(app.MainTabGroup, 'Type', 'uitab', 'Tag', 'BiocadSimulationTab');
group = biocadSimulationUI('group', app);
assert(isequal(group.Parent, simulation));
found = string({group.Children.Title});
assert(isequal(found, views), 'Simulation views: %s', strjoin(found, ' | '));
fprintf('Simulation views: %s\n', strjoin(found, ' | '));
ctx = getappdata(app.UIFigure, 'BiocadSimulationContext');
header = ctx.header;
two = findall(group, 'Tag', 'BiocadTwoSimulations');
probe = findall(group, 'Tag', 'BiocadProbeTab');

% 3. A saved run in the result views (read only)
runs = fullfile(root, 'results', 'parametric_study', 'G_case4_grid_sigma_epsr');
run1 = fullfile(runs, 'run_001'); run2 = fullfile(runs, 'run_005');
haveRuns = isfolder(run1) && isfolder(run2);
if haveRuns
    assert(biocadSimulationUI('load', app, run1));
end

% 4. Header for the result views, hidden for the views with their own folders
check(app.SPICETab, true);  shot('1_simulation_spice');
check(two, false);          shot('2_simulation_compare_simulations');
check(probe, false);        shot('3_simulation_probe_impedance');
biocadSimulationUI('show', app);                 % back to a result view
assert(isequal(group.SelectedTab, app.SPICETab) && strcmp(header.Visible, 'on'));
group.SelectedTab = probe;                       % same path as a mouse click
group.SelectionChangedFcn(group, []);
assert(strcmp(header.Visible, 'off'));
check(app.FEMTab, true);

% 5. Validation tab -> "Compare with the saved run"
if haveRuns
    buildSimulationComparisonTab(app, 'load', run1, run2, 'SIM2');
    biocadSimulationUI('show', app, two);
    drawnow;
    assert(~isempty(findall(two, 'Type', 'uilabel', 'Text', 'Comparison ready.')));
    drops = findall(two, 'Type', 'uidropdown');
    reference = drops(arrayfun(@(d) isequal(d.ItemsData, {'SIM1','SIM2'}), drops));
    assert(isscalar(reference) && strcmp(reference.Value, 'SIM2'));
    shot('4_compare_simulations_loaded');
end

% 6. Larger window: views grow, header stays at the top
check(app.SPICETab, true);
before = group.Position; headerBefore = header.Position;
figBefore = app.UIFigure.Position; tgBefore = app.MainTabGroup.Position;
app.UIFigure.Position = figBefore + [-120 -60 240 60];   % stays on screen
waitForSize(figBefore(3:4) + [240 60]);
grow = app.UIFigure.Position(3:4) - figBefore(3:4);    % what Windows allowed
fprintf('Window grown by %g x %g px\n', grow);
assert(all(grow > 0));
assert(max(abs(app.MainTabGroup.Position(3:4) - tgBefore(3:4) - grow)) < 1, 'Main tab group did not follow the window');
assert(abs(group.Position(3) - before(3) - grow(1)) < 1, 'Width %g -> %g', before(3), group.Position(3));
assert(abs(header.Position(2) - headerBefore(2) - grow(2)) < 1, 'Header %g -> %g', headerBefore(2), header.Position(2));
check(two, false);   shot('5_larger_window_compare');
check(app.SPICETab, true);
app.UIFigure.Position = figBefore;
waitForSize(figBefore(3:4));
check(app.SPICETab, true);
back = app.UIFigure.Position(3:4) - figBefore(3:4);    % Windows may round by 0.5 px
fprintf('Window back to %g x %g px (%+g, %+g)\n', app.UIFigure.Position(3:4), back);
assert(abs(group.Position(3) - before(3) - back(1)) < 1 && ...
    abs(header.Position(2) - headerBefore(2) - back(2)) < 1, ...
    'After restore: group %s (was %s), header %s (was %s)', mat2str(group.Position), ...
    mat2str(before), mat2str(header.Position), mat2str(headerBefore));
fprintf('PASS: Simulation views (%s), header, Validation link and resizing.\n', ...
    ternary(haveRuns, 'with saved runs', 'without saved runs'));

    function check(view, headerOn)
        biocadSimulationUI('show', app, view);
        drawnow;
        assert(isequal(app.MainTabGroup.SelectedTab, simulation));
        assert(isequal(group.SelectedTab, view));
        assert(strcmp(header.Visible, ternary(headerOn, 'on', 'off')));
        groupTop = group.Position(2) + group.Position(4);
        if headerOn
            expected = header.Position(2) - ctx.headerGap;
        else
            expected = header.Position(2) + header.Position(4);
        end
        assert(abs(groupTop - expected) < 1, 'Group top %g, expected %g', groupTop, expected);
    end

    function waitForSize(target)
        % SizeChangedFcn runs after the window has really changed size.
        for n = 1:40
            drawnow; pause(0.1);
            if max(abs(app.UIFigure.Position(3:4) - target)) < 1, break, end
        end
        drawnow; pause(0.3); drawnow;
    end

    function shot(name)
        if isempty(screenshotFolder), return, end
        if ~isfolder(screenshotFolder), mkdir(screenshotFolder); end
        drawnow; pause(0.3);
        exportapp(app.UIFigure, fullfile(screenshotFolder, [name '.png']));
    end
end

function out = ternary(condition, a, b)
if condition, out = a; else, out = b; end
end

function closeApplication(app)
if isvalid(app)
    if isprop(app, 'externalFigure') && isgraphics(app.externalFigure)
        delete(app.externalFigure);
    end
    delete(app);
end
end
