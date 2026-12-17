function [X,Z,info] = solveRCFrequencies(G,C,b,f,requested,memoryBudget)
% Bound concurrent sparse factorizations; retain every frequency and field.
if nargin<5, requested=1; end
validateattributes(requested,{'numeric'},{'scalar','integer','positive','finite'});
timer=tic; n=size(G,1); f=f(:);
info=struct('requested',requested,'workers',1,'reason','Serial execution', ...
    'memoryBudgetBytes',0,'estimatedWorkerBytes',0,'poolSeconds',0,'solveSeconds',0);
order=symamd(spones(G)+spones(C));
G=G(order,order); C=C(order,order); b=b(order);
capacity=biocadWorkerCapacity();
if nargin<6, memoryBudget=capacity.budgetBytes; end
validateattributes(memoryBudget,{'numeric'},{'scalar','nonnegative','finite'});
% Scheduling reservation, not an operating-system memory limit.
bytesPerWorker=capacity.bytesPerWorker;
info.estimatedWorkerBytes=bytesPerWorker;
info.memoryBudgetBytes=memoryBudget;
cores=feature('numcores');
workers=max(1,min([requested,numel(f),capacity.maximum, ...
    floor(memoryBudget/bytesPerWorker)]));
if workers<requested, info.reason='Limited by 50% total RAM / 4 GiB per worker, CPUs or frequency count'; end
if n<1000 || numel(f)<4
    workers=1; info.reason='Small network: serial execution';
end
ownedPool=[];
poolTimer=tic;
if workers>1
    if capacity.toolboxAvailable
        try
            pool=gcp('nocreate');
            if ~isempty(pool) && isa(pool,'parallel.ProcessPool') && ...
                    isa(pool.Cluster,'parallel.cluster.Local') && ...
                    (pool.NumWorkers~=workers || pool.Cluster.NumThreads~=1)
                queue=pool.FevalQueue;
                if ~isempty(queue.RunningFutures) || ~isempty(queue.QueuedFutures)
                    error('BIOCAD:ParallelPoolBusy','Existing pool is busy; cannot resize it.');
                end
                delete(pool); pool=[]; % Honor the newly selected worker count.
            end
            if isempty(pool)
                cluster=parcluster('local');
                cluster.NumThreads=1;
                workers=min(workers,cluster.NumWorkers);
                pool=parpool(cluster,workers);
                ownedPool=pool;
            end
            % Host RAM estimates only apply to local process workers.
            % Leave any user-owned thread/remote pool untouched.
            if ~isa(pool,'parallel.ProcessPool') || ~isa(pool.Cluster,'parallel.cluster.Local')
                error('BIOCAD:ParallelPool','A local process pool is required; the existing pool was preserved.');
            end
            workers=min(workers,pool.NumWorkers);
            workers=min(workers,max(1,floor(0.9*cores/max(1,pool.Cluster.NumThreads))));
            info.reason='Parallel frequency solves; 50% total RAM / 4 GiB per worker';
        catch ME
            workers=1; info.reason=['Pool unavailable: ' ME.message];
        end
    else
        workers=1; info.reason='Parallel Computing Toolbox unavailable';
    end
end
guard=onCleanup(@() closeOwnedPool(ownedPool)); %#ok<NASGU>
info.poolSeconds=toc(poolTimer); info.workers=workers;
fprintf('MATLAB frequency solves: %d requested / %d used; budget %.1f GiB, %.1f GiB per worker. %s\n', ...
    requested,workers,memoryBudget/1024^3,bytesPerWorker/1024^3,info.reason);
Y=complex(zeros(n,numel(f)));
solveTimer=tic;
if workers>1
    try
        parfor (k=1:numel(f),workers)
            Y(:,k)=(G+1i*2*pi*f(k)*C)\b;
        end
    catch ME
        % Worker startup/runtime failures must not discard the study.
        % Recompute the complete sweep serially; never retain partial fields.
        clear guard;
        info.workers=1;
        info.reason=['Parallel execution failed; serial retry: ' ME.message];
        warning('BIOCAD:ParallelFallback','%s',info.reason);
        for k=1:numel(f)
            Y(:,k)=(G+1i*2*pi*f(k)*C)\b;
        end
    end
else
    for k=1:numel(f)
        Y(:,k)=(G+1i*2*pi*f(k)*C)\b;
    end
end
Z=(b.'*Y).'; X=complex(zeros(size(Y))); X(order,:)=Y;
info.solveSeconds=toc(solveTimer);
clear guard; % Release our workers before COMSOL/postprocessing needs memory.
info.totalSeconds=toc(timer);
end

function closeOwnedPool(pool)
if ~isempty(pool) && isvalid(pool)
    try
        delete(pool);
    catch ME
        warning('BIOCAD:PoolCleanup','Could not close the study pool: %s',ME.message);
    end
end
end
