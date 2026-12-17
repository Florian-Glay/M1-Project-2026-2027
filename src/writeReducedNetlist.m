function tlm = writeReducedNetlist(tlm)
% Export a passive Foster RC circuit after checking every requested frequency.
global fem_mesh_p;
nn=size(fem_mesh_p,2); nodeMap=(1:nn)';
for k=1:numel(tlm.bulk.ties)
    nodeMap(tlm.bulk.ties(k).nodes)=tlm.bulk.ties(k).ref;
end
a=nodeMap(tlm.bulk.nodes(:,1)); b=nodeMap(tlm.bulk.nodes(:,2));
g=tlm.bulk.conductance; c=tlm.bulk.capacitance;
inside=a==b; g(inside)=0; c(inside)=0;
G=sparse([a;b;a;b],[a;b;b;a],[g;g;-g;-g],nn,nn);
C=sparse([a;b;a;b],[a;b;b;a],[c;c;-c;-c],nn,nn);
ground=nodeMap(tlm.ind.pt.elec1); source=nodeMap(tlm.ind.pt.elec2);
active=unique(nodeMap); active(active==ground)=[];
G=G(active,active); C=C(active,active); port=double(active==source);
fr=tlm.var.frequence;
frequency=10.^(log10(fr.min)+(0:floor(fr.step*log10(fr.max/fr.min)+1e-10))/fr.step)';
% Benchmark only: keep the network so the parallel sweep can be timed alone.
if isfield(tlm.conf,'benchmarkNetworkFile') && ~isempty(tlm.conf.benchmarkNetworkFile)
    f=frequency; %#ok<NASGU>
    save(tlm.conf.benchmarkNetworkFile,'G','C','port','f','-v7.3');
end
requested=1;
if isfield(tlm.conf,'matlabWorkers'), requested=tlm.conf.matlabWorkers; end
rom=reduceRCNetwork(G,C,port,frequency,5e-4,requested);
exportTimer=tic;
fprintf('Certified RC reduction: %d nodes -> %d modes, %.3f s; max error %.6g%%.\n', ...
    rom.nodes,rom.order,rom.seconds,100*rom.maxRelativeError);

% Field maps retain the full spatial solve, including the sense-resistor
% offset. They are explicitly labelled as reconstructed circuit fields.
[~,ids]=ismember(nodeMap,active);
assert(all(ids>0 | nodeMap==ground),'BIOCAD:ROMNodes','Unmapped circuit node.');
senseResistance=50e-5;
current=tlm.var.v0./(rom.fullImpedance+senseResistance);
unit=[zeros(1,numel(frequency));rom.unitCurrentPotential];
potentialMagnitude=abs(unit(ids+1,:).*current.'+senseResistance*current.');
studyFrequency=struct('min',fr.min,'int',sqrt(fr.min*fr.max),'max',fr.max);
if isfield(fr,'int'), studyFrequency.int=fr.int; end
save([char(tlm.conf.Name) '.fields.mat'],'frequency','potentialMagnitude','studyFrequency','-v7');
rom=rmfield(rom,'unitCurrentPotential');
save([char(tlm.conf.Name) '.rom.mat'],'rom');
tlm.portModel=rom;

fid=fopen([char(tlm.conf.Name) '.cir'],'w');
assert(fid>=0,'BIOCAD:NetlistWrite','Cannot write reduced circuit.');
guard=onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'BIOCAD passive reduced RC network, certified max relative error %.16g\n',rom.maxRelativeError);
fprintf(fid,'* Full network: %d nodes. Reduced order: %d.\n',rom.nodes,rom.order);
fprintf(fid,'.AC DEC %.16g %.16g %.16g\n',fr.step,fr.min,fr.max);
fprintf(fid,'.OPTIONS LINSOL TYPE=KLU\n.OPTIONS LINSOL-AC TYPE=KLU\n');
valid=rom.residues>0; residues=rom.residues(valid); poles=rom.poles(valid);
% Only regularize exact DC poles for Xyce's operating point. The perturbation
% is <= 1e-9 relative at the lowest frequency, without changing materials.
poles=max(poles,2*pi*frequency(1)*1e-9);
last=numel(poles)+1;
fprintf(fid,'.PRINT AC FORMAT=CSV FREQ {VDB(1,%d)-VDB(%d)+(%.16e)} {VP(1,%d)-VP(%d)}\n', ...
    last,last,20*log10(senseResistance),last,last);
fprintf(fid,'Vin 1 0 DC 0 AC %.16g\nRg %d 0 %.16g\n',tlm.var.v0,last,senseResistance);
for k=1:numel(poles)
    fprintf(fid,'R%d %d %d %.16e\nC%d %d %d %.16e\n', ...
        k,k,k+1,residues(k)/poles(k),k,k,k+1,1/residues(k));
end
fprintf(fid,'.END\n');
coord=fopen([char(tlm.conf.Name) '.cor'],'w');
assert(coord>=0,'BIOCAD:CoordinateWrite','Cannot write coordinates.');
coordGuard=onCleanup(@() fclose(coord)); %#ok<NASGU>
fprintf(coord,'%u\t%.16g\t%.16g\t%.16g\n',[(1:nn);fem_mesh_p]);
tlm.conf.Resistor=numel(poles); tlm.conf.Capacitor=numel(poles);
tlm.conf.reducedCircuit=true;
clear guard coordGuard;
tlm.var.rc_export_seconds=toc(exportTimer);
tlm=rmfield(tlm,'bulk');
end
