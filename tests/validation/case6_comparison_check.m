function T = case6_comparison_check(rootDir)
%CASE6_COMPARISON_CHECK  Section 6: check BIOCAD's comparison tool.
%   Feeds the comparison engine (CompareResults / compareSimulations, used
%   by the "Comparison" and "Compare simulations" tabs) with results whose
%   answer is known, and checks what it reports:
%     1. the same result loaded twice gives a zero gap;
%     2. Case 1 against Case 4 gives the gap worked out by hand from the
%        two formulas, at every frequency (14.545 % at low frequency);
%     3. units, phase sign and Nyquist convention;
%     4. different frequency grids: interpolation and points outside the
%        range are reported, nothing is extrapolated;
%     5. each simulation keeps its parameters and is named in the legends.
%   Writes simulation/Cas_6_validation/case6_checks.csv (one line per check)
%   and gap_case1_vs_case4_<method>.csv, and returns the check table.
%
%   Run from the repository root:
%     addpath('src','utils','tests/validation'); case6_comparison_check

    if nargin < 1, rootDir = pwd; end
    outDir = fullfile(rootDir, 'simulation', 'Cas_6_validation');
    if ~isfolder(outDir), mkdir(outDir); end
    c1 = fullfile(rootDir, 'simulation', 'Cas_1_validation', 'Cas_1_normal');
    c4 = fullfile(rootDir, 'simulation', 'Cas_4_validation', 'Cas_4_normal');

    S = 1e-6; eps0 = 8.854187817e-12;
    z1 = @(f) seriesSlabImpedance(f(:), 1e-3, S, 1.5, 80 * eps0);
    z4 = @(f) seriesSlabImpedance(f(:), [0.6e-3 0.4e-3], S, [1.5 1.1], [80 75] * eps0);
    handGap = @(f) 100 * abs(z4(f) - z1(f)) ./ abs(z1(f));

    rows = {};
    methods = {'SPICE', 'FEM', 'ANA'};

    % 1. Same result twice -------------------------------------------------
    for k = 1:numel(methods)
        m = methods{k};
        r = compareSimulations(c4, c4, m, 'Reference', 'SIM1');
        c = r.cmp.SIM2;
        rows(end+1, :) = {'1 same result twice', m, 'max complex gap (%)', 0, ...
            c.maxErrMag, c.maxErrMag == 0};
        rows(end+1, :) = {'1 same result twice', m, 'max phase gap (deg)', 0, ...
            c.maxErrPhase, c.maxErrPhase == 0};
    end

    % 2. Case 1 vs Case 4 against the hand values --------------------------
    % ANA is the formula itself; FEM and SPICE carry their own small error
    % (below 0.005 %), so the tool may differ from the hand gap by that much.
    tol = struct('SPICE', 0.01, 'FEM', 0.01, 'ANA', 1e-6);
    for k = 1:numel(methods)
        m = methods{k};
        r = compareSimulations(c1, c4, m, 'Reference', 'SIM1');
        f = r.freq; c = r.cmp.SIM2;
        hand = handGap(f);
        d = abs(c.errComplexPct(:) - hand(:));
        rows(end+1, :) = {'2 Case 1 vs Case 4', m, sprintf('gap at %g Hz (%%)', f(1)), ...
            hand(1), c.errComplexPct(1), abs(c.errComplexPct(1) - hand(1)) <= tol.(m)};
        rows(end+1, :) = {'2 Case 1 vs Case 4', m, 'max |tool - hand| over 10 Hz-10 GHz (points of %)', ...
            0, max(d), max(d) <= tol.(m)};
        handMag = 100 * (abs(z4(f)) - abs(z1(f))) ./ abs(z1(f));
        rm = compareSimulations(c1, c4, m, 'Reference', 'SIM1', 'Measure', 'magnitude');
        dm = abs(rm.cmp.SIM2.errMagPct(:) - handMag(:));
        rows(end+1, :) = {'2 Case 1 vs Case 4', m, 'max |tool - hand| on |Z| gap (points of %)', ...
            0, max(dm), max(dm) <= tol.(m)};
        handPh = angle(z4(f) ./ z1(f)) * 180 / pi;
        dp = abs(c.errPhaseDeg(:) - handPh(:));
        rows(end+1, :) = {'2 Case 1 vs Case 4', m, 'max |tool - hand| on phase gap (deg)', ...
            0, max(dp), max(dp) <= 0.01};
        writematrix([f(:), hand(:), c.errComplexPct(:), handMag(:), rm.cmp.SIM2.errMagPct(:), ...
            handPh(:), c.errPhaseDeg(:)], fullfile(outDir, ['gap_case1_vs_case4_' m '.csv']));
        prependHeader(fullfile(outDir, ['gap_case1_vs_case4_' m '.csv']), ...
            'freq_Hz,hand_complex_gap_pct,tool_complex_gap_pct,hand_absZ_gap_pct,tool_absZ_gap_pct,hand_phase_gap_deg,tool_phase_gap_deg');
    end

    % 3. Units, phase sign and Nyquist convention (Case 1, ANA) -----------
    r = compareSimulations(c1, c4, 'ANA', 'Reference', 'SIM1');
    f = r.freq; d = r.data.SIM1; zh = z1(f);
    rows(end+1, :) = {'3 units', 'ANA', '|Z| at 10 Hz (ohm)', abs(zh(1)), d.magOhm(1), abs(d.magOhm(1) - abs(zh(1))) < 1e-6};
    rows(end+1, :) = {'3 units', 'ANA', '|Z| at 10 Hz (dB re 1 ohm)', 20*log10(abs(zh(1))), d.magdB(1), abs(d.magdB(1) - 20*log10(abs(zh(1)))) < 1e-9};
    [~, i] = min(abs(log(f / 337e6)));
    rows(end+1, :) = {'3 phase sign', 'ANA', sprintf('phase at %.3g Hz (deg, capacitive < 0)', f(i)), ...
        angle(zh(i)) * 180 / pi, d.phaseDeg(i), abs(d.phaseDeg(i) - angle(zh(i)) * 180 / pi) < 1e-6 && d.phaseDeg(i) < 0};
    negIm = -imag(d.Z);
    rows(end+1, :) = {'3 Nyquist', 'ANA', 'min of -Im(Z) (>= 0 for a capacitive load)', 0, min(negIm), min(negIm) >= 0};
    rows(end+1, :) = {'3 Nyquist', 'ANA', 'max of -Im(Z) (ohm, about R/2)', max(-imag(zh)), max(negIm), abs(max(negIm) - max(-imag(zh))) < 1e-6};

    % 4. Different frequency grids ----------------------------------------
    gridDir = fullfile(outDir, 'Cas_1_ANA_grille_7ppd_100Hz_1GHz');
    fg = 10 .^ (2:1/7:9)';
    writeAnaFile(gridDir, 'Cas_1_ANA_grille_7ppd_100Hz_1GHz', fg, z1(fg));
    r = compareSimulations(c4, gridDir, 'ANA', 'Reference', 'SIM1');
    fr = r.freq;
    outside = fr < fg(1) * (1 - 1e-9) | fr > fg(end) * (1 + 1e-9);
    zs = r.data.SIM2.Z;
    warned = any(contains(r.warnings, sprintf('%d reference frequencies are outside', sum(outside))));
    noted = any(contains([r.info(:); r.summary(:)], 'interpolated'));
    rows(end+1, :) = {'4 different grids', 'ANA', 'Case 4 points outside the 100 Hz-1 GHz run, reported', ...
        sum(outside), sum(outside) * warned, warned};
    rows(end+1, :) = {'4 different grids', 'ANA', 'values outside the range (must stay empty, no extrapolation)', ...
        0, sum(isfinite(zs(outside))), all(~isfinite(zs(outside)))};
    rows(end+1, :) = {'4 different grids', 'ANA', 'interpolation announced', 1, double(noted), noted};
    in = ~outside;
    gap = 100 * abs(zs(in) - z4(fr(in))) ./ abs(z4(fr(in)));
    handIn = 100 * abs(z1(fr(in)) - z4(fr(in))) ./ abs(z4(fr(in)));
    dI = abs(gap(:) - handIn(:));
    rows(end+1, :) = {'4 different grids', 'ANA', 'interpolation error on the gap (points of %)', ...
        0, max(dI), max(dI) < 0.05};
    noOverlap = fullfile(outDir, 'Cas_1_ANA_grille_100GHz_1THz');
    fn = 10 .^ (11:1/7:12)';
    writeAnaFile(noOverlap, 'Cas_1_ANA_grille_100GHz_1THz', fn, z1(fn));
    refused = false;
    try
        compareSimulations(c4, noOverlap, 'ANA');
    catch err
        refused = strcmp(err.identifier, 'BIOCAD:NoFrequencyOverlap');
    end
    rows(end+1, :) = {'4 different grids', 'ANA', 'no common range: comparison refused', 1, double(refused), refused};

    % 5. Parameters kept, simulations named in the legends ----------------
    r = compareSimulations(c1, c4, 'ANA', 'Reference', 'SIM1');
    fig = figure('Visible', 'off');
    ax = struct('Mag', subplot(4,1,1), 'Phase', subplot(4,1,2), 'Err', subplot(4,1,3), 'PhaseErr', subplot(4,1,4));
    CompareResults(r, 'Axes', ax);
    lg = ax.Mag.Legend.String;
    named = numel(lg) == 2 && contains(lg{1}, 'Cas_1_normal') && contains(lg{2}, 'Cas_4_normal');
    close(fig);
    rows(end+1, :) = {'5 legends', 'ANA', 'each curve named after its simulation', 1, double(named), named};
    hasParams = isfield(r, 'params') && isfield(r.params, 'SIM1') && isfield(r.params, 'SIM2') ...
        && ~isempty(r.params.SIM1) && ~isempty(r.params.SIM2);
    rows(end+1, :) = {'5 parameters', 'ANA', 'parameters of both runs kept', 1, double(hasParams), hasParams};
    shown = hasParams && any(contains(r.summary, '1.1')) && any(contains(r.summary, 'Matrix'));
    rows(end+1, :) = {'5 parameters', 'ANA', 'parameter differences listed (matrix 1.1 S/m)', 1, double(shown), shown};

    T = cell2table(rows, 'VariableNames', {'test', 'method', 'quantity', 'expected', 'tool', 'pass'});
    writetable(T, fullfile(outDir, 'case6_checks.csv'));
    disp(T);
    fprintf('%d of %d checks pass.\n', sum(T.pass), height(T));
end

function writeAnaFile(dirPath, name, f, Z)
    if ~isfolder(dirPath), mkdir(dirPath); end
    fid = fopen(fullfile(dirPath, [name '.ana']), 'w');
    fprintf(fid, '%s.ana\n* Synthetic analytical result for section 6 (Case 1 formula)\n* Values:\n', name);
    fprintf(fid, '%.10g %.15g %.15g\n', [f(:), 20*log10(abs(Z(:))), angle(Z(:))*180/pi]');
    fclose(fid);
    p = struct('source', 'synthetic result written by case6_comparison_check (Case 1 formula)', ...
        'methods', {{'ANA'}}, 'freq_min_Hz', f(1), 'freq_max_Hz', f(end), ...
        'points_per_decade', round(1 / mean(diff(log10(f)))), ...
        'culture_medium', struct('sigma_S_per_m', 1.5, 'eps_r', 80));
    fid = fopen(fullfile(dirPath, 'run_params.json'), 'w');
    fprintf(fid, '%s', jsonencode(p, PrettyPrint=true));
    fclose(fid);
end

function prependHeader(file, header)
    txt = fileread(file);
    fid = fopen(file, 'w');
    fprintf(fid, '%s\n%s', header, txt);
    fclose(fid);
end
