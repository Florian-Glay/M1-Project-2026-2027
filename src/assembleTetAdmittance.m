function [G, C] = assembleTetAdmittance(p, elements, domains, sigma, epsilon)
% Linear tetrahedral Galerkin matrices, SI coordinates, isotropic materials.
% Off-diagonal edge weights are signed: never take abs or clip them.
validateattributes(p, {'double'}, {'2d','real','finite','nrows',3});
validateattributes(elements, {'double'}, {'2d','integer','positive','nrows',4});
nt = size(elements,2); nn = size(p,2);
assert(numel(domains)==nt && all(elements(:)<=nn), 'Invalid mesh dimensions.');
domains = domains(:);
assert(all(domains>=1 & domains==fix(domains)) && ...
    all(domains<=numel(sigma)) && all(domains<=numel(epsilon)), 'Invalid material domains.');
assert(all(isfinite(sigma(domains))) && all(sigma(domains)>=0) && ...
    all(isfinite(epsilon(domains))) && all(epsilon(domains)>=0), 'Invalid material properties.');
% Six off-diagonal entries per tet, vectorized in bounded batches.
% Diagonals follow from partition of unity (sum grad Ni = 0).
ii=zeros(6*nt,1); jj=ii; gg=ii; cc=ii;
pairs=nchoosek(1:4,2);
for first=1:50000:nt
    t=first:min(nt,first+49999); nodes=elements(:,t);
    a=p(:,nodes(2,:))-p(:,nodes(1,:));
    b=p(:,nodes(3,:))-p(:,nodes(1,:));
    c=p(:,nodes(4,:))-p(:,nodes(1,:));
    bc=cross(b,c,1); determinant=sum(a.*bc,1);
    scale=sqrt(sum(a.^2,1).*sum(b.^2,1).*sum(c.^2,1));
    if any(~isfinite(determinant) | abs(determinant)<=1e-14*scale)
        error('BIOCAD:DegenerateTet','Degenerate tetrahedron in batch starting at %d.',first);
    end
    grad=cell(1,4);
    grad{2}=bc./determinant;
    grad{3}=cross(c,a,1)./determinant;
    grad{4}=cross(a,b,1)./determinant;
    grad{1}=-grad{2}-grad{3}-grad{4};
    volume=abs(determinant)/6;
    sig=reshape(sigma(domains(t)),1,[]); eps=reshape(epsilon(domains(t)),1,[]);
    for k=1:6
        u=pairs(k,1); v=pairs(k,2); idx=(t-1)*6+k;
        ii(idx)=min(nodes(u,:),nodes(v,:)); jj(idx)=max(nodes(u,:),nodes(v,:));
        weight=volume.*sum(grad{u}.*grad{v},1);
        gg(idx)=sig.*weight; cc(idx)=eps.*weight;
    end
end
G=sparse(ii,jj,gg,nn,nn); G=G+G';
C=sparse(ii,jj,cc,nn,nn); C=C+C';
G=G-spdiags(sum(G,2),0,nn,nn);
C=C-spdiags(sum(C,2),0,nn,nn);
end
