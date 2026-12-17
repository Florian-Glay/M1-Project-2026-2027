function [available, maximum, diagnostic] = biocadMPILimit()
% Maximum ranks = floor(90%% of logical processors available to WSL).
% No guessed CPU count is used if WSL cannot be queried.
    available = 0;
    maximum = 0;
    diagnostic = '';
    [status, output] = system('wsl --exec nproc');
    output = strrep(output, char(0), '');
    tokens = regexp(output, '(?m)^\s*([0-9]+)\s*$', 'tokens');
    if status ~= 0 || isempty(tokens)
        diagnostic = ['Cannot detect WSL processors: ' strtrim(output)];
        return
    end
    available = str2double(tokens{end}{1});
    if ~isfinite(available) || available < 1 || available ~= floor(available)
        available = 0;
        diagnostic = 'Invalid processor count returned by WSL.';
        return
    end
    maximum = floor(0.9 * available);
    if maximum < 1
        diagnostic = 'The 90% limit leaves no MPI process. WSL needs at least 2 logical processors.';
    end
end
