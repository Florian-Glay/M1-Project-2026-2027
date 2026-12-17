function testSimulationMapImport(realFolder)
% Exercise the same folder loader as Browse, without any live solver state.
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'utils'));
fig=uifigure('Visible','off');
guard=onCleanup(@() delete(fig)); %#ok<NASGU>
app.UIFigure=fig; app.MainTabGroup=uitabgroup(fig);
for method={'SPICE','FEM','ANA'}
    m=method{1}; tab=uitab(app.MainTabGroup,'Title',m);
    app.([m 'Tab'])=tab;
    for prefix={'UIAxesMagnitude_Bode_','UIAxesPhase_Bode_','UIAxes_Nyquist_', ...
            'UIAxes_PotentialMapfmin_','UIAxes_PotentialMapfint_','UIAxes_PotentialMapfmax_'}
        app.([prefix{1} m])=uiaxes(tab);
    end
end
ctx=struct('pathLabel',uilabel(fig),'statusLabel',uilabel(fig),'loadedFolder','');
setappdata(fig,'BiocadSimulationContext',ctx);
folder=tempname; mkdir(folder);
frequency=[100;1000;10000;100000];
studyFrequency=struct('min',100,'int',10000,'max',100000);
potentialMagnitude=repmat([1 2 3 4],8,1);
save(fullfile(folder,'sample.fields.mat'),'frequency','potentialMagnitude','studyFrequency');
status=struct('available',true,'method','semi-analytical modal RC','reason','Shared RC discretization.');
fid=fopen(fullfile(folder,'sample.ana_status.json'),'w');
fprintf(fid,'%s',jsonencode(status)); fclose(fid);
xyz=[0 0 0;1 0 0;0 1 0;1 1 0;0 0 1;1 0 1;0 1 1;1 1 1];
writematrix([(1:8)' xyz],fullfile(folder,'sample.cor'),'FileType','text');
% A stale ANA slab export must never override the current modal fields.
writematrix([xyz ones(8,1)*999],fullfile(folder,'sample_100Hz.ana_cou'),'FileType','text');
csv=fullfile(folder,'sample.cir.FD.csv');
writeCsv(csv,frequency,[]);
assert(biocadSimulationUI('load',app,folder));
checkMaps(app,[1 3 4]); % Saved fint differs from the sweep's middle sample.
checkModalMaps(app);
% A second folder uses the old full CSV with VM columns and no fields MAT.
legacy=tempname; mkdir(legacy);
copyfile(fullfile(folder,'sample.cor'),fullfile(legacy,'sample.cor'));
writeCsv(fullfile(legacy,'sample.cir.FD.csv'),frequency,potentialMagnitude');
assert(biocadSimulationUI('load',app,legacy));
checkMaps(app,[1 2 4]);
if nargin>0
    assert(biocadSimulationUI('load',app,realFolder));
    checkMaps(app,[]);
    checkModalMaps(app);
end

function checkModalMaps(app)
for role={'min','int','max'}
    a=app.(['UIAxes_PotentialMapf' role{1} '_ANA']);
    s=app.(['UIAxes_PotentialMapf' role{1} '_SPICE']);
    sa=findobj(a,'Type','surface'); ss=findobj(s,'Type','surface');
    assert(numel(sa)==1 && isequaln(sa.ZData,ss.ZData));
    assert(contains(string(a.Title.String(end)),'not an independent'));
    assert(strcmp(a.XDir,s.XDir) && strcmp(a.YDir,s.YDir));
end
end
fprintf('PASS: Browse imports all three reduced RC maps, saved fint and legacy CSV maps.\n');
end

function writeCsv(file,f,values)
fid=fopen(file,'w'); guard=onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'INDEX,FREQ,ZDB,PHASE');
for k=1:size(values,2), fprintf(fid,',VM(%d)',k); end
fprintf(fid,'\n');
rows=[(0:numel(f)-1)' f ones(numel(f),1)*20 zeros(numel(f),1) values];
format=[repmat('%.16g,',1,size(rows,2)-1) '%.16g\n'];
fprintf(fid,format,rows');
end

function checkMaps(app,expected)
roles={'min','int','max'};
for k=1:3
    ax=app.(['UIAxes_PotentialMapf' roles{k} '_SPICE']);
    surface=findobj(ax,'Type','surface');
    assert(numel(surface)==1,'Missing or duplicate SPICE potential map.');
    v=surface.ZData; v=v(isfinite(v));
    assert(~isempty(v));
    if ~isempty(expected), assert(max(abs(v-expected(k)))<1e-10); end
end
end
