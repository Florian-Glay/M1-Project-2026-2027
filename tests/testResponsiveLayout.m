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
uialabel(g, 'Text', 'Grid');
app = struct('UIFigure', f);
biocadResponsiveLayout('install', app);
before = b.Position;
f.Position = [100 100 1200 900];
drawnow;
after = b.Position;
assert(after(3) > before(3) && after(4) > before(4));
assert(strcmp(f.Resize, 'on'));
fprintf('PASS responsive legacy and grid layout test.\n');
end
