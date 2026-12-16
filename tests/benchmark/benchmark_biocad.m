function R = benchmark_biocad(varargin)
%BENCHMARK_BIOCAD  Time BIOCAD routine by routine, FEM against SPICE.
%   benchmark_biocad                       Case 1, levels 8 to 2, P1 and P2
%   benchmark_biocad('Levels', [7 5 3])    fewer meshes (faster)
%   benchmark_biocad('Case', 'case4', 'Orders', 2)
%   benchmark_biocad('From', 'simulation/Benchmark/case1_.../results.mat')
%                                          redo the analysis of saved runs
%                                          (an interrupted benchmark)
%
%   For each mesh level and element order, three runs of the same study:
%     A. timed run, SPICE + FEM + ANA, no profiler: the fair FEM/SPICE
%        comparison (same mesh, same frequencies, same element order).
%     B. SPICE only, under the MATLAB profiler: time of every BIOCAD
%        routine and of its slowest lines.
%     C. SPICE only, full circuit sent to Xyce (no reduction), while the
%        circuit has at most 'FullCircuitMax' unknowns: Xyce's own solve.
%   Then:
%     - the time of each stage is fitted as t = a * N^p over the meshes
%       (N = SPICE unknowns): p > 1.3 means the routine grows faster than
%       the problem, the loops that "blow up";
%     - the same fit is done for every profiled line;
%     - the parallel frequency sweep (Parallel Computing Toolbox) is timed
%       against the serial one on the largest circuit.
%   Everything goes to simulation/Benchmark/<case>_<date>: results.mat,
%   runs.csv, scaling.csv, hot_lines.csv, parallel.txt, *.png, summary.md.
%
%   Needs COMSOL LiveLink and Xyce (WSL), like the app.

    p = inputParser;
    addParameter(p, 'Case', 'case1');
    addParameter(p, 'Levels', [8 7 6 5 4 3 2]);
    addParameter(p, 'Orders', [1 2]);
    addParameter(p, 'PointsPerDecade', 5);
    addParameter(p, 'FullCircuitMax', 20000);
    addParameter(p, 'Profile', true);
    addParameter(p, 'Parallel', true);
    addParameter(p, 'Out', '');
    addParameter(p, 'From', '');            % saved results.mat: analysis only
    addParameter(p, 'NetworkLevel', 4);     % From: mesh level of the parallel check
    parse(p, varargin{:});
    o = p.Results;

    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    cd(root);
    addpath(fullfile(root, 'src'), fullfile(root, 'utils'), ...
        fullfile(root, 'tests', 'validation'), fullfile(root, 'tests', 'benchmark'));
    startComsol();
    cases = biocadValidationCases(root);
    c = cases(strcmp({cases.id}, o.Case));
    assert(~isempty(c) && strcmp(c.kind, 'study'), 'Unknown study case: %s', o.Case);

    out = o.Out;
    if ~isempty(o.From)
        o.From = char(java.io.File(o.From).getAbsolutePath());   % runs change folder
        out = fileparts(o.From);
    end
    if isempty(out)
        out = fullfile(root, 'simulation', 'Benchmark', ...
            sprintf('%s_%s', c.id, char(datetime('now', 'Format', 'yyyyMMdd_HHmm'))));
    end
    if ~isfolder(out), mkdir(out); end
    diary(fullfile(out, 'console.log'));
    stopDiary = onCleanup(@() diary('off'));

    app = openBiocad();
    closer = onCleanup(@() delete(app));
    app.settings.srcDir = root;
    % Runs go to a temporary folder, not into the repository.
    app.settings.workingDir = fullfile(tempdir, 'biocad_benchmark_runs');
    if ~isfolder(app.settings.workingDir), mkdir(app.settings.workingDir); end

    fprintf('BIOCAD benchmark: %s, MATLAB %s, %d cores\n', c.title, version, feature('numcores'));
    R = struct('A', [], 'B', [], 'C', [], 'options', o, 'machine', machine());
    if ~isempty(o.From)
        saved = load(o.From, 'R');
        R = saved.R;
        o.PointsPerDecade = R.options.PointsPerDecade;
        R.options.From = o.From;
        o.Orders = [];                          % no new timed runs
        net = fullfile(out, 'benchmark_network.mat');
        if o.Parallel && ~isfile(net)
            % SPICE-only run that keeps its full RC network.
            biocadBenchRun(app, c, o.NetworkLevel, struct('order', max([R.A.spice_order]), ...
                'ppd', o.PointsPerDecade, 'studies', {{}}, 'saveNetwork', net, ...
                'name', sprintf('BenchNet_%s_L%d', c.id, o.NetworkLevel)));
        end
    end
    for order = o.Orders
        for level = o.Levels
            tag = sprintf('%s_L%d_P%d', c.id, level, order);
            fprintf('\n===== %s =====\n', tag);
            base = struct('order', order, 'ppd', o.PointsPerDecade);
            try
                a = biocadBenchRun(app, c, level, with(base, 'name', ['BenchA_' tag]));
                R.A = cat(1, R.A, a);
                fprintf('A: %d unknowns, SPICE %.2f s (gen %.2f, solve %.2f), FEM %.2f s\n', ...
                    a.spice_unknowns, a.t_spice_total, a.t_generation, a.t_spice_solve, a.t_fem_total);
                if o.Profile
                    net = '';
                    if o.Parallel && level == min(o.Levels) && order == max(o.Orders)
                        net = fullfile(out, 'benchmark_network.mat');   % largest circuit
                    end
                    b = biocadBenchRun(app, c, level, with(base, 'studies', {{}}, ...
                        'profile', true, 'name', ['BenchB_' tag], 'saveNetwork', net));
                    R.B = cat(1, R.B, b);
                end
                if a.spice_unknowns <= o.FullCircuitMax
                    cc = biocadBenchRun(app, c, level, with(base, 'studies', {{}}, ...
                        'reduce', false, 'name', ['BenchC_' tag]));
                    R.C = cat(1, R.C, cc);
                    fprintf('C: full circuit, Xyce %.2f s\n', cc.t_xyce);
                end
            catch ME
                fprintf(2, 'Run %s failed: %s\n', tag, ME.message);
            end
            save(fullfile(out, 'results.mat'), 'R');   % keep what is done
        end
    end
    if isempty(R.A), error('BIOCAD:Benchmark', 'No run finished.'); end

    writeRuns(R, out);
    S = scaling(R, out);
    H = hotLines(R, out);
    P = parallelCheck(R, o, out);
    plots(R, out);
    writeSummary(R, S, H, P, c, out);
    save(fullfile(out, 'results.mat'), 'R', 'S', 'H', 'P');
    fprintf('\nBenchmark written to %s\n', out);
end

% =========================================================================
function app = openBiocad()
% biocad.mlapp needs R2024b or later (slider Step); biocad_2024 is the same app.
    if isMATLABReleaseOlderThan('R2024b') && exist('biocad_2024', 'file')
        app = biocad_2024;
    else
        app = biocad;
    end
end

function startComsol()
    addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
    try
        mphtags;
    catch
        port = mphstartcomsolmphserver('hide', 'on', 'np', 4);
        mphstart(port);
    end
end

function s = with(s, varargin)
    for k = 1:2:numel(varargin)
        v = varargin{k+1};
        if iscell(v) && isscalar(v) && iscell(v{1}), v = v{1}; end
        s.(varargin{k}) = v;
    end
end

function m = machine()
    m = struct('matlab', version, 'cores', feature('numcores'), 'ramGiB', NaN, ...
        'parallelToolbox', license('test', 'Distrib_Computing_Toolbox') && ~isempty(ver('parallel')));
    try
        [~, s] = memory; m.ramGiB = s.PhysicalMemory.Total / 1024^3;
    catch
    end
end

% ---- tables ---------------------------------------------------------------
function writeRuns(R, out)
    cols = {'case', 'level', 'spice_order', 'fem_order', 'frequencies', 'mesh_nodes', ...
        'mesh_elements', 'spice_unknowns', 'fem_dof', 't_materials', 't_connectivity', ...
        't_assembly', 't_netlist_write', 't_generation', 't_matlab_sweep', 't_xyce', ...
        't_spice_solve', 't_spice_total', 't_fem_total', 't_fem_solve', 't_fem_other', ...
        't_ana', 't_postprocess', 't_wall', 'err_spice', 'err_fem', 'sweep_workers', 'xyce_processes'};
    T = struct2table(rmfield(R.A, setdiff(fieldnames(R.A), cols)));
    writetable(T(:, cols), fullfile(out, 'runs.csv'));
    if ~isempty(R.C)
        C = struct2table(rmfield(R.C, setdiff(fieldnames(R.C), cols)));
        writetable(C(:, cols), fullfile(out, 'runs_full_circuit.csv'));
    end
end

function S = scaling(R, out)
% t = a N^p fitted on the runs that take more than 50 ms.
    stages = {'t_materials', 't_connectivity', 't_assembly', 't_netlist_write', ...
        't_matlab_sweep', 't_xyce', 't_generation', 't_spice_solve', 't_spice_total', ...
        't_fem_solve', 't_fem_total', 't_postprocess'};
    S = struct('order', {}, 'stage', {}, 'exponent', {}, 'points', {}, 'largest_N', {}, 'largest_t', {});
    for order = unique([R.A.spice_order])
        A = R.A([R.A.spice_order] == order);
        for k = 1:numel(stages)
            N = [A.spice_unknowns]; t = [A.(stages{k})];
            if startsWith(stages{k}, 't_fem'), N = [A.fem_dof]; end
            [pexp, n] = fitExponent(N, t);
            [~, i] = max(N);
            S(end+1) = struct('order', order, 'stage', stages{k}, 'exponent', pexp, ...
                'points', n, 'largest_N', N(i), 'largest_t', t(i)); %#ok<AGROW>
        end
        if ~isempty(R.C)
            Cc = R.C([R.C.spice_order] == order);
            [pexp, n] = fitExponent([Cc.spice_unknowns], [Cc.t_xyce]);
            if n > 0
                [~, i] = max([Cc.spice_unknowns]);
                S(end+1) = struct('order', order, 'stage', 't_xyce_full_circuit', 'exponent', pexp, ...
                    'points', n, 'largest_N', Cc(i).spice_unknowns, 'largest_t', Cc(i).t_xyce); %#ok<AGROW>
            end
        end
    end
    writetable(struct2table(S), fullfile(out, 'scaling.csv'));
end

function [pexp, n] = fitExponent(N, t)
    ok = isfinite(N) & isfinite(t) & t > 0.05 & N > 0;
    n = nnz(ok); pexp = NaN;
    if n >= 3
        c = polyfit(log(N(ok)), log(t(ok)), 1);
        pexp = c(1);
    end
end

function H = hotLines(R, out)
% Every profiled line that costs > 0.2 s on the largest mesh, with the
% exponent of its time against the circuit size.
    H = struct('order', {}, 'function', {}, 'line', {}, 'code', {}, 'largest_t', {}, 'exponent', {}, 'share', {});
    if isempty(R.B), return; end
    for order = unique([R.B.spice_order])
        B = R.B([R.B.spice_order] == order);
        [~, big] = max([B.spice_unknowns]);
        total = B(big).t_wall;
        % Leaf lines only: a line that calls another BIOCAD function is
        % counted in that function's own lines.
        callees = unique(regexprep({B(big).profile.name}, '^.*>', ''));
        for f = B(big).profile
            for j = 1:size(f.lines, 1)
                ln = f.lines(j, :);
                if ln(3) < 0.2, continue, end
                code = codeLine(f.file, ln(1));
                if any(cellfun(@(n) ~isempty(regexp(code, ['\<' n '\s*\('], 'once')), callees)), continue, end
                N = []; t = [];
                for b = B'
                    g = b.profile(strcmp({b.profile.name}, f.name));
                    if isempty(g), continue, end
                    row = g(1).lines(g(1).lines(:, 1) == ln(1), :);
                    if isempty(row), continue, end
                    N(end+1) = b.spice_unknowns; t(end+1) = row(3); %#ok<AGROW>
                end
                H(end+1) = struct('order', order, 'function', f.name, 'line', ln(1), ...
                    'code', code, 'largest_t', ln(3), ...
                    'exponent', fitExponent(N, t), 'share', 100 * ln(3) / total); %#ok<AGROW>
            end
        end
    end
    if isempty(H), return; end
    [~, o] = sort([H.largest_t], 'descend'); H = H(o);
    writetable(struct2table(H), fullfile(out, 'hot_lines.csv'));
end

function s = codeLine(file, n)
    s = '';
    try
        L = readlines(file);
        s = strtrim(char(L(n)));
    catch
    end
end

function P = parallelCheck(R, o, out)
% Serial against parallel frequency sweep on the largest circuit, with the
% same matrices (benchmarkSavedRCWorkers, the sweep of reduceRCNetwork).
    P = struct('done', false, 'text', 'Not run.');
    if ~o.Parallel, return; end
    cap = biocadWorkerCapacity();
    P.capacity = cap;
    lines = {sprintf('Machine: %d cores, %d GiB RAM; BIOCAD allows %d MATLAB worker(s) (half the RAM, 4 GiB each).', ...
        feature('numcores'), cap.totalGiB, cap.maximum)};
    if ~cap.toolboxAvailable
        P.text = strjoin([lines, {'Parallel Computing Toolbox not available.'}], newline); return
    end
    if ~isfile(fullfile(out, 'benchmark_network.mat'))
        P.text = strjoin([lines, {'No saved network (the largest run did not finish).'}], newline); return
    end
    workers = max(2, cap.maximum);
    try
        log = evalc('r = benchmarkSavedRCWorkers(out, workers);');
        lines = [lines, {strtrim(log)}];
        P.result = r;
        P.done = true;
    catch ME
        lines{end+1} = ['Parallel check failed: ' ME.message];
    end
    P.text = strjoin(lines, newline);
    fid = fopen(fullfile(out, 'parallel.txt'), 'w');
    fprintf(fid, '%s\n', P.text); fclose(fid);
end

% ---- plots ----------------------------------------------------------------
function plots(R, out)
    for order = unique([R.A.spice_order])
        A = R.A([R.A.spice_order] == order);
        [~, o] = sort([A.spice_unknowns]); A = A(o);
        N = [A.spice_unknowns];

        fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 900 600]);
        names = {'t_materials', 't_connectivity', 't_assembly', 't_netlist_write', 't_matlab_sweep', 't_xyce'};
        labels = {'materials (RechercheIndice3Dnew)', 'connectivity (Remplissage3Dnew)', ...
            'assembly (CalculRC3D)', 'netlist writing (EcriNetList3Dnew)', ...
            'frequency sweep in MATLAB (reduceRCNetwork)', 'Xyce'};
        hold on
        for k = 1:numel(names)
            loglog(N, max([A.(names{k})], 1e-4), '-o', 'DisplayName', labels{k});
        end
        set(gca, 'XScale', 'log', 'YScale', 'log'); grid on
        xlabel('SPICE unknowns N'); ylabel('time (s)');
        title(sprintf('SPICE stages, P%d', order));
        legend('Location', 'northwest');
        save1(fig, fullfile(out, sprintf('spice_stages_P%d.png', order)));

        fig = figure('Visible', 'off', 'Color', 'w', 'Renderer', 'painters', 'Position', [100 100 900 600]);
        hold on
        loglog(N, [A.t_generation], '-o', 'DisplayName', 'SPICE: circuit generation');
        loglog(N, [A.t_spice_solve], '-s', 'DisplayName', 'SPICE: solve (MATLAB sweep + Xyce)');
        loglog([A.fem_dof], [A.t_fem_solve], '-^', 'DisplayName', 'FEM: COMSOL solve (x = FEM DOF)');
        loglog([A.fem_dof], [A.t_fem_total], '-v', 'DisplayName', 'FEM: total (x = FEM DOF)');
        if ~isempty(R.C)
            Cc = R.C([R.C.spice_order] == order);
            if ~isempty(Cc)
                loglog([Cc.spice_unknowns], [Cc.t_xyce], '--d', 'DisplayName', 'Xyce on the full circuit');
            end
        end
        set(gca, 'XScale', 'log', 'YScale', 'log'); grid on
        xlabel('unknowns'); ylabel('time (s)');
        title(sprintf('FEM against SPICE, same mesh and frequencies, order %d', order));
        legend('Location', 'northwest');
        save1(fig, fullfile(out, sprintf('fem_vs_spice_P%d.png', order)));
    end
end

function save1(fig, file)
    exportgraphics(fig, file, 'BackgroundColor', 'white', 'Resolution', 150);
    close(fig);
end

% ---- summary ----------------------------------------------------------------
function writeSummary(R, S, H, P, c, out)
    fid = fopen(fullfile(out, 'summary.md'), 'w');
    w = @(varargin) fprintf(fid, varargin{:});
    m = R.machine;
    w('# BIOCAD benchmark: %s\n\n', c.title);
    w('MATLAB %s, %d cores, %.0f GiB RAM, Parallel Computing Toolbox: %s. %d frequencies (%d per decade, %g Hz to %g Hz).\n\n', ...
        m.matlab, m.cores, m.ramGiB, string(m.parallelToolbox), R.A(1).frequencies, ...
        R.options.PointsPerDecade, c.freq(1), c.freq(2));
    w('## Runs (same mesh, frequencies and element order for FEM and SPICE)\n\n');
    w('| Level | Order | Mesh nodes | SPICE unknowns | FEM DOF | Generation (s) | SPICE solve (s) | SPICE total (s) | FEM solve (s) | FEM total (s) | Err SPICE (%%) | Err FEM (%%) |\n');
    w('|---|---|---|---|---|---|---|---|---|---|---|---|\n');
    for a = R.A'
        w('| %d | P%d/P%d | %d | %d | %d | %.2f | %.2f | %.2f | %.2f | %.2f | %.2g | %.2g |\n', ...
            a.level, a.spice_order, a.fem_order, a.mesh_nodes, a.spice_unknowns, a.fem_dof, ...
            a.t_generation, a.t_spice_solve, a.t_spice_total, a.t_fem_solve, a.t_fem_total, a.err_spice, a.err_fem);
    end
    w('\nGeneration = materials + connectivity + assembly + netlist writing. SPICE solve = frequency sweep of the full network in MATLAB (reduceRCNetwork, used to build the reduced circuit) + Xyce.\n\n');
    if ~isempty(R.C)
        w('## Xyce on the full circuit (no reduction)\n\n| Level | Order | Unknowns | Netlist writing (s) | Xyce (s) |\n|---|---|---|---|---|\n');
        for cc = R.C'
            w('| %d | P%d | %d | %.2f | %.2f |\n', cc.level, cc.spice_order, cc.spice_unknowns, cc.t_netlist_write, cc.t_xyce);
        end
        w('\n');
    end
    w('## Scaling: t = a N^p\n\np = 1 is linear in the problem size. p > 1.3 grows faster: these are the stages that blow up on fine meshes.\n\n');
    w('| Order | Stage | p | Points | Largest N | Time at largest N (s) |\n|---|---|---|---|---|---|\n');
    for s = S
        w('| P%d | %s | %.2f | %d | %d | %.2f |\n', s.order, s.stage, s.exponent, s.points, s.largest_N, s.largest_t);
    end
    if ~isempty(H)
        w('\n## Slowest lines on the largest mesh (profiler, SPICE only)\n\n| Order | Function | Line | Time (s) | Share (%%) | p | Code |\n|---|---|---|---|---|---|---|\n');
        for h = H(1:min(25, end))
            w('| P%d | %s | %d | %.2f | %.1f | %.2f | `%s` |\n', h.order, h.function, h.line, ...
                h.largest_t, h.share, h.exponent, strrep(h.code, '|', '\|'));
        end
    end
    w('\n## Parallel Computing Toolbox\n\n```\n%s\n```\n', P.text);
    fclose(fid);
end
