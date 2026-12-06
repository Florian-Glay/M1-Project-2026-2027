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
ii=zeros(16*nt,1); jj=ii; gg=ii; cc=ii;
for t=1:nt
    nodes=elements(:,t);
    J=p(:,nodes(2:4))-p(:,nodes(1));
    if rcond(J)<1e-14
        error('BIOCAD:DegenerateTet','Degenerate tetrahedron %d.',t);
    end
    volume=abs(det(J))/6;
    grad=J'\[-ones(1,3);eye(3)]';
    K=volume*(grad'*grad);
    [a,b]=ndgrid(nodes,nodes);
    idx=(t-1)*16+(1:16);
    ii(idx)=a(:); jj(idx)=b(:);
    gg(idx)=sigma(domains(t))*K(:);
    cc(idx)=epsilon(domains(t))*K(:);
end
G=sparse(ii,jj,gg,nn,nn); C=sparse(ii,jj,cc,nn,nn);
end
