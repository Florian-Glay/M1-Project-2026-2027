<<<<<<< HEAD
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%                              BIOCAD Program
%                               Release 1.0
%
%   Authors: Vincent Senez
%   
%   Release 1.0 : January 2019
%
%   Release 2.0 : January 2025
%
%   Function : Solve the 3D system by Analytical Method
%
%   Called by: Compute.m
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function [tlm,model]=SolANA3D(tlm,model)

hasDoubleLayer = isfield(tlm.ind.dom, 'DoubleLayer') && ~isempty(tlm.ind.dom.DoubleLayer);
eDL = 0;
if hasDoubleLayer && tlm.conf.points == 2
    % A DoubleLayer material/domain can still be present in a reusable
    % COMSOL model even when the electrodes touch the chamber directly. In
    % that case the geometric thickness is zero and the regular model must be
    % used instead of rejecting the study.
    eDL = (tlm.var.EcartementElectrode - tlm.var.LongueurChambre)/2;
    geometryScale = max([abs(tlm.var.EcartementElectrode), abs(tlm.var.LongueurChambre), 1]);
    thicknessTolerance = max(1e-12, 1e-9 * geometryScale);
    if eDL < -thicknessTolerance
        error('BIOCAD:AnalyticalDL', 'Double layer thickness not positive (%g m).', eDL);
    end
    hasDoubleLayer = eDL > thicknessTolerance;
end
tlm.sol.val = [];
tlm.sol.fre=[];

%Turn off duplicate data point warning.
warning off MATLAB:griddata:DuplicateDataPoints

=======
function [tlm,model] = SolANA3D(tlm,model)
% Exact impedance of verified rectangular layers. No fitted homogeneous slab.
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
<<<<<<< HEAD
end

tlm.conf.Name0=tlm.conf.Name;

name1=sprintf('%s.spi',tlm.conf.Name0);     % Name of the file
fid=fopen(name1, 'r');                     % Open the File
xyceCsvName=sprintf('%s.cir.FD.csv',tlm.conf.Name0);

if fid>=0       % The file exists
    
    tlineref='Values:';

    i=0;

    while ~feof(fid)
        tlineread = fgetl(fid);
        C = strcmp(tlineref,tlineread);
        if C==1
            imul=log10(tlm.var.frequence.max)-log10(tlm.var.frequence.min);
            while i<(tlm.var.frequence.step*imul+1)
                    tlineread = fgetl(fid);
%                    disp(tlineread);
                       tlm.sol.fre(i+1,:)=sscanf(strrep(tlineread, ',', ' '), '%f').';

                       fgetl(fid); % Skip this record; advancing the file is required.
%                    disp(tlineread);
                    fgetl(fid); % Skip this record; advancing the file is required.
%                    disp(tlineread);
                    fgetl(fid); % Skip this record; advancing the file is required.
%                    disp(tlineread);
                    i=i+1;
=======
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
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
            end
        end
    end
<<<<<<< HEAD

    fclose(fid);

else
    if exist(xyceCsvName,'file')==2
        xyceData=readmatrix(xyceCsvName);
        if ~isempty(xyceData) && size(xyceData,2)>=2
            tlm.sol.fre(:,1)=xyceData(:,1);
            tlm.sol.fre(:,2)=xyceData(:,2);
            fprintf('\n\t\t . The Xyce CSV file has been exploited to extract frequencies\n');

        else
            fprintf('\n\t\t . The Xyce CSV file exists but is malformed\n');

        end
    else
        fprintf('\n\t\t . The SPI File does not exist in the current result directory\n');

    end

end

if isempty(tlm.sol.fre) || size(tlm.sol.fre,2)<2
    error('No valid frequency list found for analytical study. Expected %s.spi or %s', tlm.conf.Name0, xyceCsvName);
end

if tlm.conf.points==2               % for 2 points measurement
                
%    long=tlm.var.EcartementElectrode+tlm.var.LargeurElectrode;
    long=tlm.var.EcartementElectrode;
            
elseif tlm.conf.points==4           % for 4 points measurement

    long=tlm.var.LongueurChambre;
            
end

% Calculate Bode and Nyquist Plots

% 1st Case

% There is either no cell or the cell is electrically equal to the Milorga in  terms of electrical properties

% Calculate the Electrical Impedance with the Analytical (RC) Model 

% Double layer (case 2): detected from the COMSOL "Double_layer" region.
hasDL = hasDoubleLayer && tlm.conf.points==2 && isfield(tlm,'ind') && isfield(tlm.ind,'dom') && ...
    isfield(tlm.ind.dom,'DoubleLayer') && isfield(tlm.var.sig,'DoubleLayer');
if hasDL
    eDL = (tlm.var.EcartementElectrode - tlm.var.LongueurChambre)/2;
    sigDL = tlm.var.sig.DoubleLayer;
    if isfield(tlm.var,'sigComsol') && isfield(tlm.var.sigComsol,'DoubleLayer')
        sigDL = tlm.var.sigComsol.DoubleLayer;   % exact COMSOL value (may be 0)
    end
    epsDL = tlm.var.eps.DoubleLayer;
    fprintf('\n\t . ANA: double layer e = %g m, sigma = %g S/m, epsr = %g', ...
        eDL, sigDL, epsDL/tlm.var.eps0);
end

nFreq=size(tlm.sol.fre,1);
cpt=0;

for a=1:1:nFreq
 %   for b=1:1:tlm.var.frequence.step
        cpt=cpt+1;
 %       f=b*10^a;
        f=tlm.sol.fre(cpt,2);
        area=tlm.var.LargeurChambre*tlm.var.EpaisseurChambre;
        if tlm.conf.Milo==1 && hasDL
            % Case 2: medium (length LongueurChambre) in series with one
            % double layer of thickness eDL on each injection electrode.
            Z=seriesSlabImpedance(f,[eDL,tlm.var.LongueurChambre,eDL],area, ...
                [sigDL,tlm.var.sig.MilOrga,sigDL], ...
                [epsDL,tlm.var.eps.MilOrga,epsDL]);
        elseif tlm.conf.Milo==1
            Z=seriesSlabImpedance(f,long,area,tlm.var.sig.MilOrga,tlm.var.eps.MilOrga);
        elseif tlm.conf.Milo==2
            % Valid only for two equal-length slabs in series.
            Z=seriesSlabImpedance(f,[long/2,long/2],area, ...
                [tlm.var.sig.MilOrga,tlm.var.sig.MilOrgb], ...
                [tlm.var.eps.MilOrga,tlm.var.eps.MilOrgb]);
        else
            error('BIOCAD:AnalyticalGeometry','Unsupported analytical medium configuration.');
        end
            
        tlm.sol.val(cpt,4)=f;
        tlm.sol.val(cpt,5)=20*log10(abs(Z));
        tlm.sol.val(cpt,6)=angle(Z)*180/pi;
        tlm.sol.val(cpt,7)=real(Z);
        tlm.sol.val(cpt,8)=imag(Z);

    %end
end
    
% Plots
   
%modifié à partir d'ici par vsnz le 04/10/24
%if (tlm.conf.figure==1)
    
%    % Plot the Bode Plot for the Analytical Calculation
    
%    figure(10);
%    clf('reset');
%    tlm.conf.fig=tlm.conf.fig+1;

%    subplot(2,1,1);
%    semilogx(tlm.sol.val(:,4),tlm.sol.val(:,5)); vsnz 04/10
%    title('Bode Plot from Analytical Calculations');
%    ylabel('Magnitude (dB)');
%    xlabel('Frequency');

%    subplot(2,1,2);
%    semilogx(tlm.sol.val(:,4),tlm.sol.val(:,6));
%    ylabel('Phase (Degrees)');
%    xlabel('Frequency');
    
%    % Plot the Nyquist diagramm for the Analytical Calculation

%    figure(11);
%    clf('reset');
%    tlm.conf.fig=tlm.conf.fig+1;

%    loglog(tlm.sol.val(:,7),-tlm.sol.val(:,8),'-or');

%    axis ij;
%    axis square;
%    axis([1 1000000 1 1000000]);

%    cpt=0;

%    for a=log10(tlm.var.frequence.min):1:log10(tlm.var.frequence.max)
%        for b=1:1:tlm.var.frequence.step
%            f=b*10^a;
%            cpt=cpt+1;
%            if (tlm.sol.val(cpt,7)>1 && tlm.sol.val(cpt,7)<1000000) && ...
%               (-tlm.sol.val(cpt,8)>1 && -tlm.sol.val(cpt,8)<1000000) && (b==1)    
%                text(tlm.sol.val(cpt,7),-tlm.sol.val(cpt,8),tlm.conf.f(a));
%            elseif (tlm.sol.val(cpt,7)>1 && tlm.sol.val(cpt,7)<1000000) && ...
%               (-tlm.sol.val(cpt,8)>1 && -tlm.sol.val(cpt,8)<1000000) && (f==tlm.var.frequence.max)    
%                text(tlm.sol.val(cpt,7),-tlm.sol.val(cpt,8),tlm.conf.f(10));
%            end
%        end
%    end

%    title('Nyquist Plot from Analytical Calculations');
%    ylabel('Im(|Z|)   (Ohms)');
%    xlabel('Re(|Z|)   (Ohms)');
    
%end
%fin modifications par vsnz le 04/10/24

% Save the results of the simulation in a file xx.ana

name1=sprintf('%s.ana',tlm.conf.Name);        % Name of the file for the Bode Diagramm
fid=fopen(name1, 'w');                     % Open the File

fprintf(fid, '%s.ana\n',tlm.conf.Name);       % Write the first line of the file which is use as a title of the graphical output
fprintf(fid, '********************************************************************************\n');            
fprintf(fid, '*\n');            
fprintf(fid, '*               Bode Diagram Calculated by Analytical Method \n'); 
fprintf(fid, '*\n');            
fprintf(fid, '*                              BIOCAD Program\n');            
fprintf(fid, '*                               Release 3.1\n');            
fprintf(fid, '*\n');            
fprintf(fid, '*   Authors: Vincent Senez, Benoit Poussard, Thomas Delmas\n'); 
fprintf(fid, '*\n');            
fprintf(fid, '*   Release 1.0 : July 2003\n'); 
fprintf(fid, '*   Release 1.1 : December 2004\n');
fprintf(fid, '*   Release 1.2 : July 2005\n'); 
fprintf(fid, '*   Release 2.0 : December 2005\n');
fprintf(fid, '*   Release 2.1 : July 2006\n');     
fprintf(fid, '*   Release 3.0 : December 2006\n');
fprintf(fid, '*   Release 3.1 : December 2007\n');
fprintf(fid, '*\n');            
fprintf(fid, '********************************************************************************\n');            
fprintf(fid, '*\n');
fprintf(fid, '* Values:\n');  

cpt=0;

for a=1:1:nFreq
%for a=log10(tlm.var.frequence.min):1:log10(tlm.var.frequence.max)-1
%    for b=1:1:tlm.var.frequence.step
        cpt=cpt+1;
        fprintf(fid, '%.16g %.16g %.16g\n',tlm.sol.val(cpt,4), tlm.sol.val(cpt,5), tlm.sol.val(cpt,6));
%    end
end

fclose(fid);
    
% The legacy spatial formula does not describe electrode double layers.
if hasDoubleLayer
    tlm.conf.Name=tlm.conf.Name0;
=======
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
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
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
<<<<<<< HEAD
    
    tlm.conf.Name=[tlm.conf.Name0 '_' num2str(f) 'Hz'];

    % Read the coordinates of the Nodes

    name1=sprintf('%s.cor',tlm.conf.Name0);       % Name of the file (generated in EcritNetlist3D)containing the coordinates of all nodes of the fem mesh

    [tlm.var.Node1, tlm.var.X, tlm.var.Y, tlm.var.Z] = textread(name1,'%u %f %f %f');
    
%    % Read the Voltage value at each node

%    name2=sprintf('%s.aex',[tlm.conf.Name0 '_full']);     % Name of the file (generated by SPICE) containing the voltage value at each of the fem nodes
%    fid=fopen(name2, 'r');                     % Open the File

%    if fid>=0       % The file exists

%        [tlm.var.Node2, tlm.var.Suf, Equal, tlm.var.Volt] = textread(name2,'*V(%[0 1 2 3 4 5 6 7 8 9]%s %q %f','headerlines',4);
%    
%        fclose(fid);
%    
%    end

    % Calculate the Electric Potential

    pulse=2*pi*f;                       % angular frequency

    E0=tlm.var.v0/(tlm.var.EcartementElectrode+2*tlm.var.LargeurElectrode);    % Electrical Field
    
    perm1=complex(tlm.var.eps.MilOrga,-tlm.var.sig.MilOrga/pulse);                % complex permittivity
    perm2=complex(tlm.var.eps.MembCel(1),-tlm.var.sig.MembCel(1)/pulse);
    perm3=complex(tlm.var.eps.Cytoplasme(1),-tlm.var.sig.Cytoplasme(1)/pulse);

%    K1=(perm2-perm1)/(perm2+perm1);
%    K2=perm2/(perm2+perm3);

    R1=tlm.var.RayonXCellule(1);               %radius of the cytoplasm
    R2=R1+tlm.var.EpaisseurMembrane;           %radius of the cell
%    a=R1/R2;

    % calcul of the laplace solution parameter

    if tlm.conf.Cell==1
        K=(R2^2*(perm2+perm3)+R1^2*(perm2-perm3))/(R2^2*(perm2+perm3)*(perm1+perm2)+R1^2*(perm1-perm2)*(perm2-perm3));
        A=-2*perm1*E0*R2^2*(K-1/(2*perm1));
        B=(1/(2*perm2))*(-E0*R2^2*(perm2-perm1)+A*(perm1+perm2));
        C=-E0+(A-B)/R2^2;
        D=C+B/R1^2;
    end

    %Calculation of the electrostatic potential

    tlm.sol.Res=zeros(size(tlm.var.Node1,1),3);            %initialisation

    for ii=1:1:size(tlm.var.Node1,1)                 %for each 
        
        r=sqrt((tlm.var.X(ii,1)-tlm.var.DecentrageYCellule(1))^2+(tlm.var.Y(ii,1)-tlm.var.DecentrageXCellule(1))^2+...
               (tlm.var.Z(ii,1)-tlm.var.DecentrageZCellule(1))^2);
           
        if r>0
            teta=acos((tlm.var.Y(ii,1)-tlm.var.DecentrageXCellule(1))/r);
        else
            teta=0;
        end
        
        
%        zcoorxy=complex(tlm.var.X(ii,1)-tlm.var.DecentrageYCellule(1),tlm.var.Y(ii,1)-tlm.var.DecentrageXCellule(1)); % The cell is centered on (0,0)

%        rxy=abs(zcoorxy); %polar coordonate
        
%        zcoor=complex(rxy,tlm.var.Z(ii,1)-tlm.var.DecentrageZCellule(1)); % The cell is centered on (0,0)teta=atan2(-imag(zcoor),real(zcoor));
%        if ii>=170 & ii<=180
%            disp(r)
%        end
%        if (-tlm.var.EcartementElectrode/2<tlm.var.X(ii,1)) & (tlm.var.X(ii,1)<tlm.var.EcartementElectrode/2) %restrict visualisation (The formula is not valid in the electrodes)

        if tlm.conf.Cell==0
                
            pot=-E0*r*cos(teta);
                
        elseif tlm.conf.Cell==1
                
            if r>=R1                        % out of the cell
                pot=(-E0*r+A/r)*cos(teta);
            else                            % in the cell
                pot=D*r*cos(teta);
            end
        end
            
        tlm.sol.num(ii,2)=pot+tlm.var.v0/2;      % middle tension off-set (Vin/2)

        
%        else
        
%            tlm.var.Res(ii,1)=0.;  
        
%        end 
    
    end

    % Début de modification par Vincent Senez
%    % Plot the results 

%    % Application mode 1

%    clear appl

%    appl.mode.class = 'QuasiStatics';
%    appl.module = 'ACDC';
%    appl.name = 'qvw';
%    appl.assignsuffix = '_qvw';

%    clear prop

%    prop.elemdefault='Lag1';
%    prop.analysis='smallcurr';

%    appl.prop = prop;
%    fem.appl{1} = appl;
%    fem=multiphysics(fem);
%    fem.xmesh=meshextend(fem);
    
%    % Extraction of nodes coordinates for our ddl V
 
%    if tlm.conf.fem==33
%        nodes = xmeshinfo(fem.xmesh,'out','nodes');
%    else
%        x = asseminit(fem,'init','x','out','u');
%        y = asseminit(fem,'init','y','out','u');
%        z = asseminit(fem,'init','z','out','u');
%
%        % Define the table linking the coordinates arrays to the solution array
%        % The value of the variable i at node k is stored in
%        % fem.sol.u at index table(i,k) fem.sol.u(table(i,k))
%        % where k is the location of the node in p.x, p.y and p.z

%        clear table;
%        
%        for k=1:size(fem_mesh_p,2)
%            pos=((x==fem_mesh_p(1,k))&(y==fem_mesh_p(2,k))&(z==fem_mesh_p(3,k)));
%            table(1,k)=find(pos);
%        end
%    end
%    
%    for k=1:size(fem_mesh_p,2)
%       if tlm.conf.fem==33
%           u(nodes.dofs(1,k),1)=tlm.sol.num(k,2);
%       else
%           u(table(1,k),1)=tlm.sol.num(k,2);
%       end
%    end
%        
%    nodes = xmeshinfo(fem.xmesh,'out','nodes');
        
%    for k=1:size(fem_mesh_p,2)
%        u(nodes.dofs(1,k),1)=tlm.sol.num(k,2);
%    end

%    fem.sol=femsol(u);
%        
%    if tlm.conf.Cell==0 && tlm.conf.Nucleus==0 && tlm.conf.Mitocho==0
%        % case without cell
%        if tlm.conf.Milo==1
%            tlm.dom.list = [1,2,3,4,5];
%        elseif tlm.conf.Milo==2
%            tlm.dom.list = [1,2,3,4,5,6];
%        end
%    elseif tlm.conf.Cell==1 && tlm.conf.Nucleus==0 && tlm.conf.Mitocho==0
%        % case with one cell (without membrane)
%        tlm.dom.list = [1,2,3,4,5,6];
%    elseif tlm.conf.Cell==2 && tlm.conf.Nucleus==0 && tlm.conf.Mitocho==0
%        % case with two cell (without membrane)
%        tlm.dom.list = [1,2,3,4,5,6,7];
%    elseif tlm.conf.Cell==1 && tlm.conf.Nucleus==1 && tlm.conf.Mitocho==0
%        % case with one cell + nucleus (without membrane)
%        tlm.dom.list = [1,2,3,4,5,6,7];
%    elseif tlm.conf.Cell==2 && tlm.conf.Nucleus==1 && tlm.conf.Mitocho==0
%        % case with two cell + nucleus (without membrane)
%        tlm.dom.list = [1,2,3,4,5,6,7,8,9];
%    elseif tlm.conf.Cell==1 && tlm.conf.Nucleus==1 && tlm.conf.Mitocho==1
%        % case with one cell + nucleus + mitochondria (without membrane)
%        tlm.dom.list = [1,2,3,4,5,6,7,8];
%    elseif tlm.conf.Cell==2 && tlm.conf.Nucleus==1 && tlm.conf.Mitocho==1
%        % case with two cell + nucleus + mitochondria (without membrane)
%        tlm.dom.list = [1,2,3,4,5,6,7,8,9,10,11];
%    end

%    % Plot the result

%    if (tlm.conf.figure==1)
%    
%        if ij==1
%            figure(12);
%        elseif ij==2
%            figure(14);
%        elseif ij==3
%            figure(16);
%        end

%        clf('reset');
%        tlm.conf.fig=tlm.conf.fig+1;

%        postplot(fem, ...
%                    'slicedata',{'V','cont','internal'}, ...
%                    'slicexspacing',1, ...
%                    'sliceyspacing',1, ...
%                    'slicezspacing',1, ...
%                    'slicemap','cool(1024)', ...
%                    'solnum',1, ...
%                    'phase',(0)*pi/180, ...
%                    'title',['Surface: Electrical Potential   Frequency: ',num2str(f,'%0.2g'),' Hertz obtained by Analytical Model'], ...
%                    'refine',3, ...
%                    'geom','on', ...
%                    'geomnum',1, ...
%                    'sdl',{tlm.dom.list}, ...
%                    'axisvisible','on', ...
%                    'axisequal','on', ...
%                    'grid','on', ...
%                    'camlight','off', ...
%                    'scenelight','off', ...
%                    'campos',[1.E-4,1.E-4,1.E-4], ...
%                    'camprojection','orthographic', ...
%                    'transparency',1.0);
%               
                
%        % Plot one specific slice (at zlin1) of the Analytique values in a 2D
       % figure 
       % 
       % xlin1=linspace(tlm.var.OrigineX-tlm.var.LargeurElectrode/2,tlm.var.OrigineX+tlm.var.LargeurElectrode/2,100);
       % ylin1=linspace(tlm.var.OrigineY-tlm.var.EcartementElectrode/2-tlm.var.LargeurElectrode,tlm.var.OrigineY+tlm.var.EcartementElectrode/2+tlm.var.LargeurElectrode,100);
       % zlin1=tlm.var.OrigineZ+tlm.var.EpaisseurElectrode/2;
       % 
       % % Define a regular grid
       % 
       % [X1,Y1,Z1]= meshgrid(xlin1,ylin1,zlin1);
       % 
       %  % Interpolate the potential on the regular (X1,Y1,Z1) grid
       % 
       % xx=[X1(:),Y1(:),Z1(:)]';
       % size(xx,1);
       % Res1 = mphinterp(model, 'V', 'coord', xx);
       % Res1=reshape(real(Res1(1,:)),size(X1));
       % 
       % % Plot the result
       % 
       % if ij==1
       %     figure(13);
       % elseif ij==2
       %     figure(15);
       % elseif ij==3
       %     figure(17);
       % end
       % 
       % clf('reset');
       % tlm.conf.fig=tlm.conf.fig+1;
       % 
       % colormap(hot(256));
       % 
       % surf(X1,Y1,Res1);
       % 
       % camlight right;
       % lighting phong;
       % shading interp;
       % 
       % az=125;
       % el=20;
       % view(az,el);
       % 
       % axis tight; 
       % title(['2D Map of the Electric Potential (Volt) obtained by Analytical Model at F=',num2str(f,'%0.2g'),' Hertz and for z=',num2str(zlin1),' m']);
       % zlabel('Potential Difference   (V)');
       % ylabel('Y coordinate   (microns)');
       % xlabel('X coordinate   (microns)');

     
        
%    end
    
    % Save the results of the simulation in a file xx.ana_cou

    name1=sprintf('%s.ana_cou',tlm.conf.Name);        % Name of the file for the Net List
    fid=fopen(name1, 'w');                     % Open the File

    fprintf(fid, '%s.ana_cou\n',tlm.conf.Name);       % Write the first line of the file which is use as a title of the graphical output
    fprintf(fid, '********************************************************************************\n');            
    fprintf(fid, '*\n');            
    fprintf(fid, '*         3D Map of Electric Potential Calculated by Analytical Model \n'); 
    fprintf(fid, '*                THE FREQUENCY FOR THIS RESULT IS %e HERTZ \n',f); 
    fprintf(fid, '*\n');            
    fprintf(fid, '*                              BIOCAD Program\n');            
    fprintf(fid, '*                               Release 3.1\n');            
    fprintf(fid, '*\n');            
    fprintf(fid, '*   Authors: Vincent Senez, Benoit Poussard, Thomas Delmas, Hugo Bertacchini\n'); 
    fprintf(fid, '*\n');            
    fprintf(fid, '*   Release 1.0 : July 2003\n');     
    fprintf(fid, '*   Release 1.1 : December 2004\n');     
    fprintf(fid, '*   Release 1.2 : July 2005\n');     
    fprintf(fid, '*   Release 2.0 : December 2005\n');     
    fprintf(fid, '*   Release 2.1 : July 2006\n');     
    fprintf(fid, '*   Release 3.0 : December 2006\n');     
    fprintf(fid, '*   Release 3.1 : December 2007\n');     
    fprintf(fid, '*\n');            
    fprintf(fid, '********************************************************************************\n');            

    for ik=1:1:size(tlm.var.Node1,1)
            fprintf(fid, '%1.10g %1.10g %1.10g %1.10g\n',tlm.var.X(ik,1), tlm.var.Y(ik,1), tlm.var.Z(ik,1), tlm.sol.num(ik,2));  
    end
    
    fclose(fid);
end

tlm.conf.Name=tlm.conf.Name0;

=======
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
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
