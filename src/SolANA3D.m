function [tlm,model] = SolANA3D(tlm,model)
% Exact impedance of verified rectangular layers. No fitted homogeneous slab.
global fem_mesh_p fem_mesh_e fem_mesh_t;
p=double(fem_mesh_p); e=double(fem_mesh_e)+1; d=double(fem_mesh_t);
tlm.sol.val=[]; tlm.sol.fre=[];
status=struct('available',false,'method','planar layers','reason','');
try
    if ~ismember(tlm.conf.points,[2 4]) || tlm.conf.Cell~=0
        error('BIOCAD:AnalyticalGeometry','Exact 3D ANA requires two electrodes and no cell interfaces.');
    end
    if isfield(tlm.ind,'floatingElectrodeNodes') && ~isempty(tlm.ind.floatingElectrodeNodes)
        error('BIOCAD:AnalyticalGeometry','The planar formula does not describe floating electrodes.');
    end
    [lengths,area,domains,axisIndex]=planarMeshLayers(p,e,d);
    % Electrodes must span the complete outer end faces (or outer domains).
    for k=1:2
        key=sprintf('elec%d',k);
        dom=tlm.ind.dom.(key);
        if ~isempty(dom)
            if numel(dom)~=1 || ~ismember(dom,domains([1 end]))
                error('BIOCAD:AnalyticalGeometry','Domain electrodes must be the outer layers.');
            end
        else
            if ~isfield(tlm.ind,'electrodeNodes') || ~isfield(tlm.ind.electrodeNodes,key)
                error('BIOCAD:AnalyticalGeometry','Full electrode faces are required for planar ANA.');
            end
            nodes=tlm.ind.electrodeNodes.(key);
            tol=1e-8*max(lengths);
            pos=mean(p(axisIndex,nodes));
            lo=min(p(axisIndex,:)); hi=max(p(axisIndex,:));
            if min(abs(pos-[lo hi]))>tol || any(abs(p(axisIndex,nodes)-pos)>tol)
                error('BIOCAD:AnalyticalGeometry','Electrodes must be on opposite outer faces.');
            end
            expected=find(abs(p(axisIndex,:)-pos)<=tol);
            if ~isequal(sort(nodes(:)),sort(expected(:)))
                error('BIOCAD:AnalyticalGeometry','Partial electrode coverage needs a spatial field solution.');
            end
        end
    end
    keep=true(size(domains));
    ideal=~isfield(tlm.conf,'idealElectrodes') || tlm.conf.idealElectrodes;
    if ideal
        keep=~ismember(domains,[tlm.ind.dom.elec1(:);tlm.ind.dom.elec2(:)]);
    end
    if ~any(keep), error('BIOCAD:AnalyticalGeometry','No layer between the electrodes.'); end
catch ME
    if ~strcmp(ME.identifier,'BIOCAD:AnalyticalGeometry'), rethrow(ME); end
    if isfield(tlm,'portModel')
        % General geometry: evaluate the certified spatial RC model as a
        % rational function. This shares SPICE's discretization, not an
        % independent closed-form solution of the continuum geometry.
        rom=tlm.portModel;
        frequencies=readStudyFrequencies(tlm.conf.Name); f=frequencies(:,2);
        Z=sum(rom.residues./(rom.poles+1i*2*pi*f.'),1).';
        status.available=true;
        status.method='semi-analytical modal RC';
        status.reason='Certified reduced spatial RC model; shares the SPICE discretization. Use FEM as the independent reference.';
        status.maxReductionErrorPercent=100*rom.maxRelativeError;
        tlm.sol.fre=frequencies; tlm.sol.val=zeros(numel(f),8);
        tlm.sol.val(:,4:8)=[f,20*log10(abs(Z)),angle(Z)*180/pi,real(Z),imag(Z)];
        tlm.sol.anaStatus=status;
        writeStatus(tlm.conf.Name,status);
        fid=fopen([char(tlm.conf.Name) '.ana'],'w');
        assert(fid>=0,'BIOCAD:AnalyticalOutput','Cannot write modal ANA.');
        guard=onCleanup(@() fclose(fid));
        fprintf(fid,'* Semi-analytical modal RC; not an independent spatial reference\n* Values:\n');
        fprintf(fid,'%.16g %.16g %.16g\n',tlm.sol.val(:,4:6).');
        fprintf('ANA: %s (%d modes).\n',status.method,rom.order);
        return
    end
    status.reason=ME.message;
    writeStatus(tlm.conf.Name,status);
    % Replace an older approximate output so it cannot be reused as truth.
    fid=fopen([char(tlm.conf.Name) '.ana'],'w');
    assert(fid>=0,'BIOCAD:AnalyticalOutput','Cannot write ANA availability.');
    guard=onCleanup(@() fclose(fid));
    fprintf(fid,'* ANA unavailable: %s\n',status.reason);
    tlm.sol.anaStatus=status;
    warning('BIOCAD:AnalyticalUnavailable','ANA unavailable: %s Compare SPICE with FEM.',status.reason);
    return
end
frequencies=readStudyFrequencies(tlm.conf.Name);
f=frequencies(:,2);
Z=seriesSlabImpedance(f,lengths(keep),area, ...
    tlm.dom.sig(domains(keep)),tlm.dom.eps(domains(keep)));
if tlm.conf.points==4
    positions=sort([tlm.var.ptCoord.mesu1(axisIndex),tlm.var.ptCoord.mesu2(axisIndex)]);
    bounds=min(p(axisIndex,:))+[0 cumsum(lengths)];
    sections=max(0,min(bounds(2:end),positions(2))-max(bounds(1:end-1),positions(1)));
    selected=keep & sections>0;
    assert(any(selected),'BIOCAD:Probes','No material between the probe planes.');
    Z=seriesSlabImpedance(f,sections(selected),area,tlm.dom.sig(domains(selected)),tlm.dom.eps(domains(selected)));
end
tl= [f,20*log10(abs(Z)),angle(Z)*180/pi];
tlm.sol.fre=frequencies;
tlm.sol.val=zeros(numel(f),8);
tlm.sol.val(:,4:8)=[tl,real(Z),imag(Z)];
status.available=true;
status.reason='Verified full planar layers with complete electrode coverage.';
writeStatus(tlm.conf.Name,status);
tlm.sol.anaStatus=status;
fid=fopen([char(tlm.conf.Name) '.ana'],'w');
assert(fid>=0,'BIOCAD:AnalyticalOutput','Cannot write analytical output.');
guard=onCleanup(@() fclose(fid));
fprintf(fid,'* Exact planar-layer impedance (ideal electrode domains excluded)\n* Values:\n');
fprintf(fid,'%.16g %.16g %.16g\n',tl.');
% Version 2: impedance between the two probes, written to probe\<name>.ana.
% Integrate the verified layers between the actual probe coordinates.
if isfield(tlm.conf,'fourPoint') && tlm.conf.fourPoint
    fProbe = tlm.sol.fre(:,2);
    probePosition=sort([tlm.var.ptCoord.mesu1(axisIndex),tlm.var.ptCoord.mesu2(axisIndex)]);
    boundaries=min(p(axisIndex,:))+[0 cumsum(lengths)];
    probeLengths=max(0,min(boundaries(2:end),probePosition(2))- ...
        max(boundaries(1:end-1),probePosition(1)));
    probeKeep=keep & probeLengths>0;
    assert(any(probeKeep),'BIOCAD:Probes','No material between the probe planes.');
    Z4 = seriesSlabImpedance(fProbe,probeLengths(probeKeep),area, ...
        tlm.dom.sig(domains(probeKeep)),tlm.dom.eps(domains(probeKeep)));
    if ~isfolder('probe'), mkdir('probe'); end
    fidProbe = fopen(fullfile('probe', sprintf('%s.ana', tlm.conf.Name)), 'w');
    if fidProbe >= 0
        fprintf(fidProbe, '%s\n', sprintf('%s.ana', tlm.conf.Name));
        fprintf(fidProbe, '********************************************************************************\n');
        fprintf(fidProbe, '*\n* Bode Diagram Calculated by Analytical Method - impedance between the two probes\n');
        fprintf(fidProbe, '* d = %g m\n*\n', tlm.var.EcartementSonde);
        fprintf(fidProbe, '********************************************************************************\n');
        fprintf(fidProbe, '*\n* Values:\n');
        fprintf(fidProbe, '%.16g %.16g %.16g\n', [fProbe(:), 20*log10(abs(Z4(:))), angle(Z4(:))*180/pi]');
        fclose(fidProbe);
    end
    fprintf('\n\t . ANA: impedance between the probes (d = %g m) -> probe\\%s', ...
        tlm.var.EcartementSonde, sprintf('%s.ana', tlm.conf.Name));
end

end

function writeStatus(name,status)
fid=fopen([char(name) '.ana_status.json'],'w');
assert(fid>=0,'BIOCAD:AnalyticalOutput','Cannot write analytical status.');
guard=onCleanup(@() fclose(fid));
fprintf(fid,'%s',jsonencode(status,PrettyPrint=true));
end
