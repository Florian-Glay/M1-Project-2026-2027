function report = test_parametric_sweep(app)
%TEST_PARAMETRIC_SWEEP  Validate the parametric sweep against closed-form results.
%
%   report = test_parametric_sweep()     starts BIOCAD from this project
%   report = test_parametric_sweep(app)  uses a BIOCAD window already open
%
%   Three sweeps, each on the Extremely coarse mesh built once:
%     A  case_4_model : Matrix CM2 conductivity   0.55, 1.1, 2.2 S/m
%     B  case_4_model : Matrix CM2 permittivity   20, 75, 300
%     C  case_2_model : double-layer capacitance  0.05, 0.1, 0.2 F/m^2
%
%   Reference: the models are slabs in series along x, so
%       Z(f) = sum_i t_i / ( A (sigma_i + j 2 pi f eps0 epsr_i) )
%   with every thickness t_i and the cross-section A measured in the
%   COMSOL geometry, and sigma / eps_r read from each run's run_params.json.
%   SPICE, FEM and ANA (electrode impedance) are compared with it, the
%   mesh is checked to be identical in every run, and the timings are kept.
%
%   Results: <store>\validation_parametric_sweep\ (one folder per sweep,
%   summary.csv, timing.csv) and the struct returned.

    root = fileparts(fileparts(mfilename('fullpath')));
    if nargin < 1 || isempty(app)
        cd(root);
        app = biocad;
        drawnow;
    end
    tolerance = 1;   % percent, as in the validation document

    tests = struct( ...
        'id',    {'A', 'B', 'C'}, ...
        'model', {'case_4_model.mph', 'case_4_model.mph', 'case_2_model.mph'}, ...
        'key',   {'CM2_sigma', 'CM2_epsr', 'Cdl'}, ...
        'values', {[0.55 1.1 2.2], [20 75 300], [0.05 0.1 0.2]});

    store = char(app.settings.workingDir);
    outDir = fullfile(store, 'validation_parametric_sweep');
    if ~isfolder(outDir), mkdir(outDir); end
    app.settings.workingDir = outDir;
    restoreStore = onCleanup(@() setStore(app, store));

    % SPICE always runs; add FEM and ANA so all three methods are checked.
    wanted = intersect(app.StudiesListBox.Items, {'Finite Elements', 'Analytical'}, 'stable');
    app.StudiesListBox.Value = wanted;

    rows = {};
    timing = {};
    sweeps = cell(1, numel(tests));
    for t = 1:numel(tests)
        T = tests(t);
        fprintf('\n===== Test %s: %s, %s = %s =====\n', T.id, T.model, T.key, mat2str(T.values));
        biocadLoadModel(app, fullfile(root, 'models', T.model));
        spec = struct('name', sprintf('test_%s_%s', T.id, T.key), ...
            'parameters', struct('key', T.key, 'values', T.values), ...
            'meshDensity', 9, 'reuseMesh', true);
        S = biocadParametricSweep('run', app, spec);
        sweeps{t} = S;
        geometry = slabGeometry(app.loadedModel.model);
        nodes = [S.runs.mesh_nodes];
        sameMesh = all(nodes == nodes(1));
        for k = 1:numel(S.runs)
            run = S.runs(k);
            timing(end + 1, :) = {T.id, run.name, run.values(1), run.ok, run.seconds, ...
                run.xyce_seconds, run.fem_seconds, run.ana_seconds, run.mesh_nodes, S.meshSeconds}; %#ok<AGROW>
            if ~run.ok
                rows(end + 1, :) = {T.id, T.key, run.values(1), 'all', NaN, NaN, NaN, false, ...
                    sameMesh, ['run failed: ' run.message]}; %#ok<AGROW>
                continue
            end
            params = jsondecode(fileread(fullfile(run.folder, 'run_params.json')));
            for m = {'SPICE', 'FEM', 'ANA'}
                [f, Z] = biocadParametricSweep('spectrum', S, k, m{1}, 'electrodes');
                if isempty(f), continue, end
                Zref = slabImpedance(geometry, params, f);
                err = 100 * abs(Z - Zref) ./ abs(Zref);
                [~, i0] = min(f);
                rows(end + 1, :) = {T.id, T.key, run.values(1), m{1}, abs(Zref(i0)), abs(Z(i0)), ...
                    max(err), max(err) <= tolerance, sameMesh, ''}; %#ok<AGROW>
            end
        end
    end

    summary = cell2table(rows, 'VariableNames', {'test', 'parameter', 'value', 'method', ...
        'absZref_fmin_ohm', 'absZ_fmin_ohm', 'max_error_percent', 'pass', 'same_mesh', 'note'});
    timingTable = cell2table(timing, 'VariableNames', {'test', 'run', 'value', 'ok', 'run_seconds', ...
        'xyce_seconds', 'fem_seconds', 'ana_seconds', 'mesh_nodes', 'mesh_once_seconds'});
    writetable(summary, fullfile(outDir, 'summary.csv'));
    writetable(timingTable, fullfile(outDir, 'timing.csv'));
    disp(summary);
    disp(timingTable);
    report = struct('summary', summary, 'timing', timingTable, 'sweeps', {sweeps}, ...
        'folder', outDir, 'allPassed', all(summary.pass) && all(summary.same_mesh));
    if report.allPassed
        fprintf('\nPARAMETRIC SWEEP VALIDATION: all %d checks passed (tolerance %g %%).\n', ...
            height(summary), tolerance);
    else
        fprintf(2, '\nPARAMETRIC SWEEP VALIDATION: %d of %d checks failed.\n', ...
            sum(~summary.pass | ~summary.same_mesh), height(summary));
    end
end

function setStore(app, folder)
    try
        app.settings.workingDir = folder;
    catch
    end
end

% ---------------------------------------------------------------------
function G = slabGeometry(model)
% Thickness along x and cross-section of every medium / matrix / layer domain.
    scale = geometryScale(model);
    kinds = {'medium', 'matrix', 'doublelayer'};
    G = struct('kind', {}, 'domain', {}, 't', {}, 'A', {});
    tags = string(model.component('comp1').material.tags());
    for k = 1:numel(tags)
        label = lower(regexprep(char(model.component('comp1').material(char(tags(k))).label()), '[ _-]', ''));
        if any(strcmp(label, {'culturemedium', 'milorga'}))
            kind = kinds{1};
        elseif any(strcmp(label, {'matrix', 'extracellularmatrix', 'matriceextracellulaire'}))
            kind = kinds{2};
        elseif strcmp(label, 'doublelayer')
            kind = kinds{3};
        else
            continue   % electrodes: ideal conductors
        end
        sel = mphgetselection(model.component('comp1').material(char(tags(k))).selection);
        for d = sel.entities(:)'
            pts = mphgetadj(model, 'geom1', 'point', 'domain', d);
            c = mphgetcoords(model, 'geom1', 'point', pts) * scale;
            ext = max(c, [], 2) - min(c, [], 2);
            G(end + 1) = struct('kind', kind, 'domain', d, 't', ext(1), 'A', ext(2) * ext(3)); %#ok<AGROW>
        end
    end
end

function Z = slabImpedance(G, params, f)
    eps0 = 8.8541878128e-12;
    w = 2 * pi * f(:);
    Z = zeros(size(w));
    for i = 1:numel(G)
        switch G(i).kind
            case 'medium',      m = params.culture_medium;
            case 'matrix',      m = params.matrix;
            case 'doublelayer', m = params.double_layer;
        end
        Z = Z + G(i).t ./ (G(i).A * (m.sigma_S_per_m + 1i * w * eps0 * m.eps_r));
    end
end

function scale = geometryScale(model)
    unit = char(model.component('comp1').geom('geom1').lengthUnit());
    unit = strrep(strrep(unit, char(181), 'u'), char(956), 'u');
    scales = struct('m', 1, 'cm', 1e-2, 'mm', 1e-3, 'um', 1e-6, 'nm', 1e-9);
    scale = scales.(lower(unit));
end
