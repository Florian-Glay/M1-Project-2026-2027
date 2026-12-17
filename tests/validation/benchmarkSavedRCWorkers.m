function result=benchmarkSavedRCWorkers(folder,workers)
% Replay the identical TiC matrices; no COMSOL or model changes required.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src'));
if nargin<1, folder=fullfile(root,'simulation','validation','TiC_P2_level7_9ppd'); end
if nargin<2, capacity=biocadWorkerCapacity(); workers=capacity.maximum; end
data=load(fullfile(folder,'benchmark_network.mat'));
fprintf('BENCHMARK: %d unknowns, %d frequencies, %d workers requested\n',size(data.G,1),numel(data.f),workers);
parallel=reduceRCNetwork(data.G,data.C,data.port,data.f,5e-4,workers);
fprintf('PARALLEL finished: %d workers, %.3f s including startup and reduction\n',parallel.sweep.workers,parallel.seconds);
assert(parallel.sweep.workers==workers,'Requested workers were not used.');
save(fullfile(folder,'parallel_measured.mat'),'parallel','-v7.3');
serial=reduceRCNetwork(data.G,data.C,data.port,data.f,5e-4,1);
relativeError=max(abs(parallel.fullImpedance-serial.fullImpedance)./abs(serial.fullImpedance));
fieldError=norm(parallel.unitCurrentPotential-serial.unitCurrentPotential,'fro')/norm(serial.unitCurrentPotential,'fro');
assert(relativeError<1e-8 && fieldError<1e-8);
result=struct('serial',serial.sweep,'parallel',parallel.sweep, ...
    'speedup',serial.seconds/parallel.seconds,'serialTotal',serial.seconds, ...
    'parallelTotal',parallel.seconds,'relativeError',relativeError,'fieldRelativeError',fieldError);
save(fullfile(folder,'workers_comparison.mat'),'result');
fprintf('RESULT: serial %.3fs, parallel %.3fs; speedup %.3fx; impedance error %.3g; field error %.3g\n', ...
    result.serialTotal,result.parallelTotal,result.speedup,relativeError,fieldError);
end
