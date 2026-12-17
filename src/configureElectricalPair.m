function currentExpression = configureElectricalPair(model, selection, voltage)
% Apply the same driven pair to COMSOL and the exported circuit.
currentExpression='';
if isempty(selection.source) || isempty(selection.return), return; end
source=selection.electrodes(selection.source);
ground=selection.electrodes(selection.return);
if isempty(source.physicsTag) || isempty(source.featureTag), return; end
if ~strcmp(source.physicsTag,ground.physicsTag)
    error('BIOCAD:ElectrodePhysics','Source and return must belong to the same physics.');
end
for k=1:numel(selection.electrodes)
    electrode=selection.electrodes(k);
    if ~strcmp(electrode.physicsTag,source.physicsTag), continue; end
    feat=model.component('comp1').physics(electrode.physicsTag).feature(electrode.featureTag);
    if ~contains(char(feat.getType),'Terminal')
        if k==selection.return && contains(char(feat.getType),'Ground'), continue; end
        error('BIOCAD:ElectrodeType','Only voltage/current terminals and a return ground are supported.');
    end
    feat.selection.set(double(electrode.entities(:).'));
    if k==selection.source
        feat.set('TerminalType','Voltage'); feat.set('V0',sprintf('%.17g[V]',voltage));
        currentExpression=[source.physicsTag '.I0_' char(feat.getString('TerminalName'))];
    elseif k==selection.return
        feat.set('TerminalType','Voltage'); feat.set('V0','0[V]');
    else
        feat.set('TerminalType','Current'); feat.set('I0','0[A]');
    end
end
end
