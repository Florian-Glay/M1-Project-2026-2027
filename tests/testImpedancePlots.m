function testImpedancePlots
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'utils'));
fprintf('Starting impedance graphics test...\n');
fig=uifigure('Visible','off','Position',[100 100 950 740]);
cleanup=onCleanup(@() delete(fig));
group=uitabgroup(fig);
methods={'SPICE','FEM','ANA'};
f=[100; 300; 1000; 1e4]; Z=1./(1e-3+1i*2*pi*f*1e-7);
frequency=struct('min',100,'int',350,'max',1e4);
for k=1:numel(methods)
    method=methods{k};
    fprintf('Plotting %s...\n',method);
    app.([method 'Tab'])=uitab(group,'Title',method);
    parent=app.([method 'Tab']);
    app.(['UIAxesMagnitude_Bode_' method])=uiaxes(parent);
    app.(['UIAxesPhase_Bode_' method])=uiaxes(parent);
    app.(['UIAxes_Nyquist_' method])=uiaxes(parent);
    biocadPlotImpedance(app,method,flipud(f),flipud(Z),frequency);
    ax=app.(['UIAxes_Nyquist_' method]);
    line=findobj(ax,'Type','line','DisplayName',method);
    assert(isequal(line.XData,real(Z)') && isequal(line.YData,-imag(Z)'));
<<<<<<< HEAD
    mid=findobj(ax,'Tag','BiocadFrequency_int');
=======
    % Markers are hidden from legends via HandleVisibility='off'.
    mid=findall(ax,'Tag','BiocadFrequency_int');
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    assert(mid.XData==real(Z(2)));
    labels=findall(ax,'Tag','BiocadFrequencyLabel');
    assert(any(contains(string(get(labels,'String')),'requested 350 Hz')));
    assert(numel(findall(ax,'Tag','BiocadFrequencyLabel'))==3);
    assert(strcmp(ax.YLabel.String,'-Im(Z) (ohm)'));
    assert(numel(ax.Legend.String)==1 && strcmp(ax.Legend.String{1},method));
    for role={'min','int','max'}
<<<<<<< HEAD
        assert(numel(findobj(ax,'Tag',['BiocadFrequency_' role{1}]))==1);
=======
        assert(numel(findall(ax,'Tag',['BiocadFrequency_' role{1}]))==1);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    end
    % A second run replaces annotations instead of accumulating them.
    biocadPlotImpedance(app,method,f,Z,frequency);
    assert(numel(findall(ax,'Tag','BiocadFrequencyLabel'))==3);
    magnitude=app.(['UIAxesMagnitude_Bode_' method]);
    assert(strcmp(magnitude.XScale,'log'));
    assert(~isempty(magnitude.Title.String) && ~isempty(magnitude.YLabel.String));
end
% Equal min/int/max must not create three overlapping text objects.
biocadPlotImpedance(app,'ANA',100,Z(1),struct('min',100,'int',100,'max',100));
assert(numel(findall(app.UIAxes_Nyquist_ANA,'Tag','BiocadFrequencyLabel'))==1);
biocadClearStudyResults(app);
assert(isempty(findall(fig,'Tag','BiocadFrequencyLabel')));
fprintf('PASS: SPICE/FEM/ANA markers, actual sample labels, units, legends and repeated plotting.\n');
end

