function [G,C,p,edges] = assembleQuadraticTetAdmittance(p,e,d,sigma,epsilon)
% Ten-node tetrahedral Galerkin circuit, straight-sided geometry, SI units.
% Four-point Gaussian integration is exact for quadratic shape gradients.
validateattributes(p,{'double'},{'real','finite','nrows',3});
validateattributes(e,{'double'},{'integer','positive','nrows',4});
d=d(:); nt=size(e,2); nv=size(p,2);
assert(numel(d)==nt && all(e(:)<=nv));
assert(all(d>=1 & d==fix(d) & d<=numel(sigma) & d<=numel(epsilon)));
assert(all(isfinite(sigma(d)) & sigma(d)>=0) && all(isfinite(epsilon(d)) & epsilon(d)>=0));
localEdges=nchoosek(1:4,2);
allEdges=zeros(6*nt,2);
for k=1:6
    allEdges((k-1)*nt+(1:nt),:)=sort(e(localEdges(k,:),:),1).';
end
[edges,~,map]=unique(allEdges,'rows');
ten=[e; reshape(map,nt,6).'+nv];
p=[p,(p(:,edges(:,1))+p(:,edges(:,2)))/2];
nn=size(p,2); pairs=nchoosek(1:10,2);
ii=zeros(45*nt,1); jj=ii; gg=ii; cc=ii;
a=(5+3*sqrt(5))/20; b=(5-sqrt(5))/20;
bary=b*ones(4); bary(1:5:end)=a;
for first=1:3000:nt
    t=first:min(nt,first+2999); nodes=e(:,t);
    u=p(:,nodes(2,:))-p(:,nodes(1,:));
    v=p(:,nodes(3,:))-p(:,nodes(1,:));
    w=p(:,nodes(4,:))-p(:,nodes(1,:));
    detJ=sum(u.*cross(v,w,1),1);
    scale=sqrt(sum(u.^2,1).*sum(v.^2,1).*sum(w.^2,1));
    if any(abs(detJ)<=1e-14*scale | ~isfinite(detJ))
        error('BIOCAD:DegenerateTet','Degenerate tetrahedron at batch %d.',first);
    end
    grad=cell(1,4);
    grad{2}=cross(v,w,1)./detJ; grad{3}=cross(w,u,1)./detJ;
    grad{4}=cross(u,v,1)./detJ; grad{1}=-grad{2}-grad{3}-grad{4};
    weights=zeros(45,numel(t));
    for q=1:4
        shape=cell(1,10);
        for k=1:4, shape{k}=(4*bary(q,k)-1)*grad{k}; end
        for k=1:6
            i=localEdges(k,1); j=localEdges(k,2);
            shape{k+4}=4*(bary(q,i)*grad{j}+bary(q,j)*grad{i});
        end
        for k=1:45
            weights(k,:)=weights(k,:)+sum(shape{pairs(k,1)}.*shape{pairs(k,2)},1).*abs(detJ)/24;
        end
    end
    sig=reshape(sigma(d(t)),1,[]); eps=reshape(epsilon(d(t)),1,[]);
    for k=1:45
        idx=(t-1)*45+k;
        ii(idx)=min(ten(pairs(k,:),t),[],1);
        jj(idx)=max(ten(pairs(k,:),t),[],1);
        gg(idx)=weights(k,:).*sig; cc(idx)=weights(k,:).*eps;
    end
end
G=sparse(ii,jj,gg,nn,nn); G=G+G'; G=G-spdiags(sum(G,2),0,nn,nn);
C=sparse(ii,jj,cc,nn,nn); C=C+C'; C=C-spdiags(sum(C,2),0,nn,nn);
end
