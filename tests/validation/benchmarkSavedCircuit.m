function benchmarkSavedCircuit(folder,name)
root=fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(fullfile(root,'src'));
if nargin<1, folder=fullfile(root,'simulation','simulation'); end
if nargin<2, name='simulation'; end
text=fileread(fullfile(folder,[name '.cir']));
tokens=regexp(text,'(?m)^([RC])\S*\s+(\d+)\s+(\d+)\s+([-+\deE.]+)','tokens');
rows=zeros(numel(tokens),4);
for k=1:numel(tokens)
    token=tokens{k}; rows(k,1:2)=[str2double(token{2}),str2double(token{3})];
    value=str2double(token{4});
    if strcmp(token{1},'R'), rows(k,3)=1/value; else, rows(k,4)=value; end
end
source=regexp(text,'(?m)^Vin\s+(\d+)','tokens','once'); source=str2double(source{1});
ground=regexp(text,'(?m)^Rg\s+(\d+)','tokens','once'); ground=str2double(ground{1});
rows=rows(all(rows(:,1:2)>0,2),:); % exclude measurement resistor
nodes=unique(rows(:,1:2)); nodes(nodes==ground)=[];
nn=max(rows(:,1:2),[],'all');
a=rows(:,1); c=rows(:,2);
G=sparse([a;c;a;c],[a;c;c;a],[rows(:,3);rows(:,3);-rows(:,3);-rows(:,3)],nn,nn);
C=sparse([a;c;a;c],[a;c;c;a],[rows(:,4);rows(:,4);-rows(:,4);-rows(:,4)],nn,nn);
G=G(nodes,nodes); C=C(nodes,nodes); b=double(nodes==source);
freq=readStudyFrequencies(fullfile(folder,name));
fprintf('Reducing %d nodes, %d frequencies\n',numel(nodes),size(freq,1));
rom=reduceRCNetwork(G,C,b,freq(:,2));
save(fullfile(folder,[name '_rom_benchmark.mat']),'rom','nodes','-v7.3');
fprintf('ROM: %d modes, %.3f seconds, max error %.9g percent\n',rom.order,rom.seconds,100*rom.maxRelativeError);
data=readmatrix(fullfile(folder,[name '.cir.FD.csv']));
z=10.^(data(:,3)/20).*exp(1i*pi/180*data(:,4));
fprintf('Full network vs original Xyce: %.9g percent\n',max(100*abs(z-rom.fullImpedance)./abs(z)));
end
