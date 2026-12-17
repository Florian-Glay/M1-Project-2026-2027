function testResponsiveLayout
% Verify legacy controls scale while grid-managed controls stay grid-managed.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'utils'));
f = uifigure('Visible', 'off', 'Position', [100 100 927 725]);
cleanup = onCleanup(@() delete(f));
p = uipanel(f, 'Position', [10 10 400 300]);
b = uibutton(p, 'Position', [20 30 120 30], 'Text', 'Test');
gp = uipanel(f, 'Position', [420 10 480 300]);
g = uigridlayout(gp, [1 1]);
uilabel(g, 'Text', 'Grid');
tg = uitabgroup(f, 'Position', [10 330 400 300]);
tab = uitab(tg);
tp = uipanel(tab, 'Position', [10 10 350 220]);
tb = uibutton(tp, 'Position', [20 30 120 30], 'Text', 'Tab');
tab2 = uitab(tg);
tp2 = uipanel(tab2, 'Position', [10 10 350 220]);
tb2 = uibutton(tp2, 'Position', [20 30 120 30], 'Text', 'Hidden tab');
tg.SelectedTab = tab;
app = struct('UIFigure', f, 'MainTabGroup', tg);
biocadResponsiveLayout('install', app);
before = b.Position;
f.Position = [100 100 1200 900];
drawnow;
biocadResponsiveLayout('resize', app);
% Run the deferred hidden-page phase explicitly for this synchronous test.
biocadResponsiveLayout('background', app);
after = b.Position;
assert(after(1) > before(1) && after(3) == before(3));
assert(tb.Position(3) == 120 && tb.Position(1) > 20);
assert(tb2.Position(3) == 120 && tb2.Position(1) > 20);
assert(abs(tg.Position(3) - (f.Position(3)-1)) < 1);
% The tab group must keep native page sizing; only legacy descendants are
% handled by the responsive pass.
if isprop(tg, 'AutoResizeChildren')
    assert(strcmp(tg.AutoResizeChildren, 'on'));
end
% Regression: a nested SPICE/FEM/ANA tab must follow its top-level page and
% return to the original geometry after a maximize -> restore cycle.
f.Position = [100 100 927 725];
drawnow;
biocadResponsiveLayout('resize', app);
assert(max(abs(tb.Position - [20 30 120 30])) < 1);
assert(strcmp(f.Resize, 'on'));
biocadResponsiveLayout('uninstall', app);
fprintf('PASS responsive legacy and grid layout test.\n');
end
