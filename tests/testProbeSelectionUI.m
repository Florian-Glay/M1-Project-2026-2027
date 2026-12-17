function testProbeSelectionUI
% Requires an active COMSOL LiveLink connection; no simulation is run.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'utils'));
global tlm;
previous = tlm;
guard = onCleanup(@() restore(previous)); %#ok<NASGU>
model = mphload(fullfile(root,'models','case_3_1_model.mph'));
f = uifigure('Visible','off');
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
app = struct('UIFigure',f,'MainTabGroup',uitabgroup(f), ...
    'loadedModel',struct('model',model));
biocadProbeUI('init',app);
tab = findall(f,'Tag','BiocadProbeTab');
h = getappdata(tab,'BiocadProbe');
assert(all(ismember({'pt3','pt4'},{h.points.tag})));
button = findall(f,'Tag','BiocadReadProbes');
button.ButtonPushedFcn(button,[]);
assert(strcmp(h.mode.Value,'4') && strcmp(h.probeA.Enable,'on'));
h.probeA.Value='pt4'; h.probeB.Value='pt3';
tlm=struct('conf',struct());
biocadProbeUI('apply',app);
assert(isequal(tlm.conf.probeTags,{'pt4','pt3'}));
h.probeB.Value='pt4';
try
    biocadProbeUI('apply',app);
    error('Test:ExpectedError','Duplicate probes accepted.');
catch ME
    assert(strcmp(ME.identifier,'BIOCAD:Probes'));
end
h.mode.Value='2';
biocadProbeUI('apply',app);
assert(isempty(tlm.conf.probeTags));
app.loadedModel.model=[];
biocadProbeUI('refreshPoints',app);
h=getappdata(tab,'BiocadProbe');
assert(isempty(h.points) && isempty(h.probeA.Value));
fprintf('PASS: COMSOL probe discovery, selection, refresh, validation and reset.\n');
end

function restore(previous)
global tlm;
tlm=previous;
end
