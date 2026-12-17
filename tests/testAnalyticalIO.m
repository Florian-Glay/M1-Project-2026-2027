function testAnalyticalIO
% Exercise the real ANA reader/export without a COMSOL installation.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'src'));
global fem_mesh_p fem_mesh_e fem_mesh_t;
previousMesh = {fem_mesh_p, fem_mesh_e, fem_mesh_t};
previousFolder = pwd;
folder = tempname;
mkdir(folder);
guard = onCleanup(@() restoreState(previousFolder, previousMesh)); %#ok<NASGU>
cd(folder);

% Five contiguous slabs: electrode, double layer, medium, double layer,
% electrode. Each rectangular slab is split into six tetrahedra.
lengths = [1e-4 1e-5 1e-3 1e-5 1e-4];
sigma = [5.998e7 0 1.5 0 5.998e7];
epsilon = [1 1 80 1 1] * 8.854187817e-12;
epsilon([2 4]) = 1e-6;
cube = [0 1 0 1 0 1 0 1; 0 0 1 1 0 0 1 1; 0 0 0 0 1 1 1 1];
tet = [1 2 4 8; 1 4 3 8; 1 3 7 8; 1 7 5 8; 1 5 6 8; 1 6 2 8]';
fem_mesh_p = zeros(3, 40);
fem_mesh_e = zeros(4, 30);
fem_mesh_t = repelem(1:5, 6);
for k = 1:5
    xyz = cube .* [lengths(k); 1e-3; 1e-3];
    xyz(1,:) = xyz(1,:) + sum(lengths(1:k-1));
    fem_mesh_p(:, (1:8)+8*(k-1)) = xyz;
    fem_mesh_e(:, (1:6)+6*(k-1)) = tet + 8*(k-1) - 1;
end

f = [100; 350; 1000];
tlm.conf = struct('Name', 'reader', 'points', 2, 'Cell', 0, 'Milo', 1);
tlm.ind.dom = struct('DoubleLayer', [2 4], 'elec1', 1, 'elec2', 5);
tlm.dom = struct('sig', sigma, 'eps', epsilon);
tlm.var = struct('EcartementElectrode', 1.02e-3, ...
    'LargeurChambre', 1e-3, 'EpaisseurChambre', 1e-3, ...
    'frequence', struct('min', 100, 'max', 1000, 'step', 2));
w = 2*pi*f;
area = 1e-6;
expected = 1e-3 ./ (area * (1.5 + 1i*w*epsilon(3))) ...
<<<<<<< HEAD
    + 2e-5 ./ (area * 1i*w*epsilon(2)) ...
    + 2e-4 ./ (area * (sigma(1) + 1i*w*epsilon(1)));
=======
    + 2e-5 ./ (area * 1i*w*epsilon(2));
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2

% A frequency record contains an index AND a frequency. The next three
% records must be consumed even though their values are not needed by ANA.
fid = fopen('reader.spi', 'w');
fprintf(fid, 'Title: reader regression\nValues:\n');
for k = 1:numel(f)
    fprintf(fid, '%d\t%.16e\n', k-1, f(k));
    fprintf(fid, '12.3\n-0.45\n\n');
end
fclose(fid);
model = struct('sentinel', 42);
[spi, returnedModel] = SolANA3D(tlm, model);
assert(isequal(returnedModel, model));
assert(isequal(spi.sol.fre, [(0:2)' f]));
z = spi.sol.val(:,7) + 1i*spi.sol.val(:,8);
assert(max(abs(z./expected - 1)) < 1e-12);
<<<<<<< HEAD
exported = readmatrix('reader.ana', 'FileType', 'text', 'NumHeaderLines', 21);
=======
exported = readmatrix('reader.ana', 'FileType', 'text', 'NumHeaderLines', 2);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
assert(max(abs(exported(:,1)-f)) == 0);
assert(max(abs(exported(:,2)-20*log10(abs(expected)))) < 1e-12);
assert(max(abs(exported(:,3)-angle(expected)*180/pi)) < 1e-12);

% Exercise the CSV fallback with the same frequencies and physical model.
tlm.conf.Name = 'reader_csv';
writematrix([(0:2)' f], 'reader_csv.cir.FD.csv');
csv = SolANA3D(tlm, model);
assert(isequal(csv.sol.fre, spi.sol.fre));
assert(max(abs(csv.sol.val-spi.sol.val), [], 'all') < 1e-12);
<<<<<<< HEAD
fprintf('PASS: SPI record alignment, CSV fallback, layered ANA and exported impedance.\n');
=======

% No geometric defaults or averaged material properties are required.
% The merged probe export must remain inside SolANA3D and use real newlines.
probe = tlm;
probe.conf.fourPoint = true;
probe.var.EcartementSonde = 5e-4;
probe.var.sig.MilOrga = sigma(3);
probe.var.eps.MilOrga = epsilon(3);
probe.var.ptCoord.mesu1 = [2e-4;5e-4;5e-4];
probe.var.ptCoord.mesu2 = [7e-4;5e-4;5e-4];
SolANA3D(probe, model);
probeRows = readBodeResults(fullfile('probe', 'reader_csv.ana'));
assert(size(probeRows,1) == numel(f));
probeExpected=5e-4./(area*(sigma(3)+1i*w*epsilon(3)));
assert(max(abs(probeRows(:,2)-20*log10(abs(probeExpected))))<1e-10);
probe.conf.points=4;
fourPoint=SolANA3D(probe,model);
assert(max(abs((fourPoint.sol.val(:,7)+1i*fourPoint.sol.val(:,8))./probeExpected-1))<1e-10);

tlm.conf.Name = 'imported';
tlm.var = struct();
fem_mesh_t = fem_mesh_t(:);
writematrix([(0:2)' f], 'imported.cir.FD.csv');
imported = SolANA3D(tlm, model);
assert(max(abs((imported.sol.val(:,7)+1i*imported.sol.val(:,8))./expected-1)) < 1e-12);
assert(imported.sol.anaStatus.available);
% A hole invalidates the formula; an old .ana file must not survive as truth.
fem_mesh_e(:,1)=[]; fem_mesh_t(1)=[];
invalid = SolANA3D(tlm, model);
assert(~invalid.sol.anaStatus.available && isempty(invalid.sol.val));
assert(contains(fileread('imported.ana'),'ANA unavailable'));
status=jsondecode(fileread('imported.ana_status.json'));
assert(~status.available);
fprintf('PASS: SPI/CSV, exact layered ANA, ideal electrodes, rejection of nonplanar geometry.\n');

>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
end

function restoreState(folder, mesh)
global fem_mesh_p fem_mesh_e fem_mesh_t;
cd(folder);
fem_mesh_p = mesh{1}; fem_mesh_e = mesh{2}; fem_mesh_t = mesh{3};
end
