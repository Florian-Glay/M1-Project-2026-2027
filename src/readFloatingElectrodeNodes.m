function groups = readFloatingElectrodeNodes(model, elements, domains, faces, boundaries)
% A zero-current terminal is equipotential, not an insulating boundary.
groups = {};
phys = model.component('comp1').physics('ec');
tags = string(phys.feature.tags());
for k=1:numel(tags)
    feat=phys.feature(char(tags(k)));
    if ~contains(char(feat.getType),'Terminal') || ~feat.isActive(), continue; end
    if ~strcmpi(char(feat.getString('TerminalType')),'Current'), continue; end
    value=biocadMaterialScalar(model,feat.getStringArray('I0'));
    if value~=0
        error('BIOCAD:CurrentTerminal','Additional nonzero-current terminals require a multiport circuit.');
    end
    sel=mphgetselection(feat.selection);
    if sel.dimension==3
        nodes=unique(double(elements(:,ismember(domains,sel.entities))))+1;
    elseif sel.dimension==2
        nodes=unique(double(faces(:,ismember(boundaries,sel.entities))))+1;
    else
        error('BIOCAD:TerminalDimension','Unsupported terminal dimension.');
    end
    if isempty(nodes), error('BIOCAD:TerminalMesh','No nodes found for terminal %s.',tags(k)); end
    groups{end+1}=nodes(:); %#ok<AGROW>
end
end
