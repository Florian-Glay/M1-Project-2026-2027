function testResponsiveLayout
% Verify legacy controls scale while grid-managed controls stay grid-managed.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'utils'));
f = uifigure('Visible', 'off', 'Position', [100 100 927 725]);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
p = uipanel(f, 'Position', [10 10 400 300]);
b = uibutton(p, 'Position', [20 30 120 30], 'Text', 'Test');
gp = uipanel(f, 'Position', [420 10 480 300]);
g = uigridlayout(gp, [1 1]);
uilabel(g, 'Text', 'Grid');
tg = uitabgroup(f, 'Position', [10 330 400 300]);
tab = uitab(tg);
tp = uipanel(tab, 'Position', [10 10 350 220]);
tb = uibutton(tp, 'Position', [20 30 120 30], 'Text', 'Tab');
tg.SelectedTab = tab;
app = struct('UIFigure', f, 'MainTabGroup', tg);
biocadResponsiveLayout('install', app);
before = b.Position;
f.Position = [100 100 1200 900];
drawnow;
biocadResponsiveLayout('resize', app);
after = b.Position;
assert(after(1) > before(1) && after(3) == before(3));
assert(tb.Position(3) == 120 && tb.Position(1) > 20);
% Regression: a nested SPICE/FEM/ANA tab must follow its top-level page and
% return to the original geometry after a maximize -> restore cycle.
f.Position = [100 100 927 725];
drawnow;
biocadResponsiveLayout('resize', app);
assert(max(abs(tb.Position - [20 30 120 30])) < 1);
assert(strcmp(f.Resize, 'on'));
fprintf('PASS responsive legacy and grid layout test.\n');
end
