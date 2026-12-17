function [lengths, area, domains, axisIndex] = planarMeshLayers(p, e, d)
% Identify contiguous, full rectangular layers from a tetrahedral mesh in SI.
% e is one-based. Reject holes, unequal cross sections and non-planar stacks.
    domains = unique(d(:))';
    lo = zeros(3,numel(domains)); hi = lo; volumes = zeros(size(domains));
    for k=1:numel(domains)
        tet = e(:,d==domains(k));
        xyz = p(:,unique(tet));
        lo(:,k)=min(xyz,[],2); hi(:,k)=max(xyz,[],2);
        a=p(:,tet(2,:))-p(:,tet(1,:));
        b=p(:,tet(3,:))-p(:,tet(1,:));
        c=p(:,tet(4,:))-p(:,tet(1,:));
        volumes(k)=sum(abs(sum(a.*cross(b,c,1),1)))/6;
    end
    widths=hi-lo;
    if any(widths(:)<=0) || any(abs(volumes-prod(widths,1))>1e-6*prod(widths,1))
        error('BIOCAD:AnalyticalGeometry','ANA requires full rectangular layers without holes.');
    end
    tol=1e-7*max(widths(:));
    for axisIndex=1:3
        transverse=setdiff(1:3,axisIndex);
        if any(abs(lo(transverse,:)-lo(transverse,1))>tol,'all') || ...
                any(abs(hi(transverse,:)-hi(transverse,1))>tol,'all')
            continue
        end
        [~,order]=sort(lo(axisIndex,:));
        if any(abs(hi(axisIndex,order(1:end-1))-lo(axisIndex,order(2:end)))>tol)
            continue
        end
        lengths=widths(axisIndex,order);
        area=prod(widths(transverse,1));
        domains=domains(order);
        return
    end
    error('BIOCAD:AnalyticalGeometry','ANA requires contiguous planar layers with the same cross section.');
end
