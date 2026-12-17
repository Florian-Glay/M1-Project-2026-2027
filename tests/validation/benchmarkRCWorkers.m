function benchmarkRCWorkers(tlm,requested,folder)
global fem_mesh_p;
n=size(fem_mesh_p,2); map=(1:n)';
for k=1:numel(tlm.bulk.ties)
    map(tlm.bulk.ties(k).nodes)=tlm.bulk.ties(k).ref;
end
a=map(tlm.bulk.nodes(:,1)); b=map(tlm.bulk.nodes(:,2));
g=tlm.bulk.conductance; c=tlm.bulk.capacitance;
g(a==b)=0; c(a==b)=0;
G=sparse([a;b;a;b],[a;b;b;a],[g;g;-g;-g],n,n);
C=sparse([a;b;a;b],[a;b;b;a],[c;c;-c;-c],n,n);
active=unique(map); active(active==map(tlm.ind.pt.elec1))=[];
G=G(active,active); C=C(active,active); port=double(active==map(tlm.ind.pt.elec2));
fr=tlm.var.frequence;
f=logspace(log10(fr.min),log10(fr.max),round(fr.step*log10(fr.max/fr.min))+1)';
save(fullfile(folder,'benchmark_network.mat'),'G','C','port','f','-v7.3');
fprintf('Benchmark: %d free nodes, %d frequencies, %d workers requested\n',numel(active),numel(f),requested);
serial=reduceRCNetwork(G,C,port,f,5e-4,1);
parallel=reduceRCNetwork(G,C,port,f,5e-4,requested);
error=max(abs(parallel.fullImpedance-serial.fullImpedance)./abs(serial.fullImpedance));
fieldError=norm(parallel.unitCurrentPotential-serial.unitCurrentPotential,'fro')/norm(serial.unitCurrentPotential,'fro');
assert(error<1e-8 && fieldError<1e-8);
result=struct('serial',serial.sweep,'parallel',parallel.sweep, ...
    'speedup',serial.seconds/parallel.seconds,'serialTotal',serial.seconds, ...
    'parallelTotal',parallel.seconds,'relativeError',error,'fieldRelativeError',fieldError);
save(fullfile(folder,'parallel_benchmark.mat'),'result');
disp(result);
fprintf('RESULT: %d requested / %d used, serial %.3fs, parallel %.3fs (startup included), speedup %.3fx, error %.3g\n', ...
    requested,parallel.sweep.workers,serial.seconds,parallel.seconds,result.speedup,error);
end
