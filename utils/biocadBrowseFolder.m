function folder = biocadBrowseFolder(app, kind)
% Resolve picker locations independently of the current MATLAB directory.
    simulation = char(app.settings.workingDir);
    if isempty(simulation) || ~isfolder(simulation)
        simulation = fullfile(char(app.settings.srcDir), 'simulation');
    end
    % Remove trailing separators before finding the sibling directories.
    root = fileparts(regexprep(simulation, '[\\/]+$', ''));
    switch kind
        case 'model'
            candidates = {fullfile(root,'model'), fullfile(root,'models'), root};
        case 'statistics'
            candidates = {fullfile(root,'statistics'), fullfile(root,'Statistics'), root};
        case 'simulation'
            candidates = {simulation, root};
        otherwise
            error('BIOCAD:BrowseFolder', 'Unknown folder category: %s', kind);
    end
    candidates = [candidates, {char(app.settings.srcDir), pwd}];
    for k = 1:numel(candidates)
        if isfolder(candidates{k})
            folder = candidates{k};
            return
        end
    end
end
