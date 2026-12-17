function tlm = initializeMeshPlotGeometry(tlm,p,e,d)
% Plot extents come from the actual mesh, never from analytical defaults.
domains=[];
for key={'MilOrga','MilOrgb'}
    if isfield(tlm.ind.dom,key{1}), domains=[domains;tlm.ind.dom.(key{1})(:)]; end %#ok<AGROW>
end
selected=ismember(d,domains);
if any(selected), nodes=unique(e(:,selected)); else, nodes=unique(e); end
lo=min(p(:,nodes),[],2); hi=max(p(:,nodes),[],2); center=(lo+hi)/2;
tlm.var.OrigineX=center(1); tlm.var.OrigineY=center(2); tlm.var.OrigineZ=center(3);
tlm.var.LongueurChambre=hi(1)-lo(1);
tlm.var.LargeurChambre=hi(2)-lo(2);
tlm.var.EpaisseurChambre=hi(3)-lo(3);
end
