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
    seed.theory = struct();
    if isfield(first, 'theory'), seed.theory.SIM1 = first.theory; end
    if isfield(second, 'theory'), seed.theory.SIM2 = second.theory; end
    seed.available = {'SIM1','SIM2'};
    a = seed.raw.SIM1.f; b = seed.raw.SIM2.f;
    if max(min(a),min(b)) >= min(max(a),max(b))
        error('BIOCAD:NoFrequencyOverlap', 'The simulations have no shared frequency interval.');
    end
    seed.loadWarnings = [first.loadWarnings second.loadWarnings];
    res = CompareResults(seed, 'Methods', {'SIM1','SIM2'}, ...
        'DifferenceMode', true, varargin{:});
end
