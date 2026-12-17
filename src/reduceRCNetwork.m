function rom = reduceRCNetwork(G,C,b,frequencies,tolerance,requestedWorkers)
% Passive congruence reduction, certified against the full network sweep.
% Z(s)=b'*(G+s*C)^(-1)*b; the ROM is not an independent FEM reference.
if nargin<5, tolerance=5e-4; end
if nargin<6, requestedWorkers=1; end
timer=tic; f=frequencies(:); n=size(G,1);
scale=1./sqrt(full(diag(G+2*pi*sqrt(f(1)*f(end))*C)));
assert(all(isfinite(scale) & scale>0),'BIOCAD:NetworkScaling','Invalid network diagonal.');
D=spdiags(scale,0,n,n); G=D*G*D; C=D*C*D; b=D*b;
[X,Z,sweep]=solveRCFrequencies(G,C,b,f,requestedWorkers);
reductionTimer=tic;
selected=unique(round(linspace(1,numel(f),min(8,numel(f)))));
for iteration=1:20
    snapshots=[real(X(:,selected)),imag(X(:,selected))];
    norms=vecnorm(snapshots); snapshots=snapshots(:,norms>0)./norms(norms>0);
    [Q,S,~]=svd(snapshots,'econ');
    singular=diag(S); Q=Q(:,singular>1e-11*singular(1));
    Gr=Q.'*G*Q; Cr=Q.'*C*Q; br=Q.'*b;
    Gr=(Gr+Gr.')/2; Cr=(Cr+Cr.')/2;
    [U,L]=eig(Gr,Cr,'chol'); poles=real(diag(L));
    if any(poles < -1e-10*max(abs(poles)))
        error('BIOCAD:NonPassiveROM','The projected conductance is not positive semidefinite.');
    end
    poles=max(poles,0); residues=(U.'*br).^2;
    terms=residues./(poles+1i*2*pi*f.');
    % Numerically unobservable modes can produce tiny series resistances
    % and enormous capacitances, destroying the conditioning of a SPICE
    % realization. Discard only terms whose summed bound is < 1% of the
    % error budget; recheck the complete transfer function afterwards.
    impact=max(abs(terms)./abs(Z.'),[],2);
    keep=impact>tolerance/(100*numel(poles));
    poles=poles(keep); residues=residues(keep);
    Zr=sum(terms(keep,:),1).';
    errors=abs(Zr-Z)./abs(Z);
    [worst,index]=max(errors);
    if worst<=tolerance, break; end
    if ismember(index,selected)
        error('BIOCAD:ROMAccuracy','Modal reduction failed at a retained frequency (error %.6g%%).',100*worst);
    end
    selected=unique([selected index]);
end
assert(worst<=tolerance,'BIOCAD:ROMAccuracy','Reduced circuit exceeds the requested tolerance.');
reductionSeconds=toc(reductionTimer);
% Keep node potentials for field maps; these are the certified full-network
% solutions for unit port current, not new fictitious Xyce node outputs.
rom=struct('poles',poles,'residues',residues,'frequency',f, ...
    'impedance',Zr,'fullImpedance',Z,'maxRelativeError',worst, ...
    'tolerance',tolerance,'nodes',n,'order',numel(poles),'seconds',toc(timer), ...
    'unitCurrentPotential',scale.*X,'sweep',sweep,'reductionSeconds',reductionSeconds);
end
