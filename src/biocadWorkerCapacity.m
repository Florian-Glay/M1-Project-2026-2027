function info = biocadWorkerCapacity(totalBytes, cores)
% User policy: half of installed RAM, reserving 4 GiB per MATLAB worker.
% Windows excludes firmware/GPU reservations: round OS-visible RAM up to
% the next GiB to recover nominal capacity (e.g. 31.46 GiB -> 32 GiB).
if nargin<1
    totalBytes=0;
    try
        [~,systemMemory]=memory;
        totalBytes=systemMemory.PhysicalMemory.Total;
    catch
        % Unknown capacity: keep serial execution available.
    end
end
if nargin<2, cores=feature('numcores'); end
validateattributes(totalBytes,{'numeric'},{'scalar','nonnegative','finite'});
validateattributes(cores,{'numeric'},{'scalar','positive','finite'});
gib=1024^3;
nominalGiB=ceil(totalBytes/gib);
budget=nominalGiB*gib/2;
maximum=max(1,min(floor(budget/(4*gib)),floor(cores)));
info=struct('totalGiB',nominalGiB,'budgetBytes',budget, ...
    'bytesPerWorker',4*gib,'maximum',maximum, ...
    'toolboxAvailable',license('test','Distrib_Computing_Toolbox') && ~isempty(ver('parallel')));
end
