function res = compareSimulations(first, second, method, varargin)
% Adapt two independent result sets to the shared comparison engine.
    method = upper(char(method));
    if ~isstruct(first), first = CompareResults(first, 'LoadOnly', true); end
    if ~isstruct(second), second = CompareResults(second, 'LoadOnly', true); end
    if ~isfield(first.raw, method) || ~isfield(second.raw, method)
        error('BIOCAD:MissingComparisonMethod', ...
            '%s must be available in both simulation folders.', method);
    end
    seed = struct('name', sprintf('%s: SIM1 = %s / SIM2 = %s', ...
        method, first.name, second.name), 'dir', first.dir, ...
        'loadWarnings', {{}});
    seed.raw.SIM1 = first.raw.(method);
    seed.raw.SIM2 = second.raw.(method);
<<<<<<< HEAD
    seed.available = {'SIM1','SIM2'};
=======
    seed.theory = struct();
    if isfield(first, 'theory'), seed.theory.SIM1 = first.theory; end
    if isfield(second, 'theory'), seed.theory.SIM2 = second.theory; end
    seed.available = {'SIM1','SIM2'};
    % Name each curve after its simulation folder, and keep both runs'
    % study settings so the summary can list them and their differences.
    n1 = first.name; n2 = second.name;
    if strcmp(n1, n2) && strcmp(first.dir, second.dir)
        n2 = [n2 ' (loaded twice)'];
    end
    seed.labels = struct('SIM1', ['SIM1: ' n1], 'SIM2', ['SIM2: ' n2]);
    seed.params = struct('SIM1', {paramsOf(first)}, 'SIM2', {paramsOf(second)});
    seed.dirs   = struct('SIM1', first.dir, 'SIM2', second.dir);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    seed.showReferenceError = true;
    a = seed.raw.SIM1.f; b = seed.raw.SIM2.f;
    if max(min(a),min(b)) >= min(max(a),max(b))
        error('BIOCAD:NoFrequencyOverlap', 'The simulations have no shared frequency interval.');
    end
<<<<<<< HEAD
    seed.loadWarnings = [first.loadWarnings second.loadWarnings];
    res = CompareResults(seed, 'Methods', {'SIM1','SIM2'}, varargin{:});
=======
    seed.loadWarnings = [prefixed('SIM1 ', first.loadWarnings), prefixed('SIM2 ', second.loadWarnings)];
    res = CompareResults(seed, 'Methods', {'SIM1','SIM2'}, ...
        'DifferenceMode', true, varargin{:});
end

function p = paramsOf(run)
    p = [];
    if isfield(run, 'params'), p = run.params; end
end

function c = prefixed(tag, c)
    c = cellfun(@(w) [tag w], c(:)', 'UniformOutput', false);
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
end
