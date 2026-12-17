function res = CompareResults(src, varargin)

    p = inputParser;
    p.FunctionName = 'CompareResults';
    addParameter(p, 'Methods',   {'SPICE', 'FEM', 'ANA'});
    addParameter(p, 'Reference', 'FEM');
    addParameter(p, 'Threshold', 1);
    addParameter(p, 'Measure',   'complex');
    addParameter(p, 'PhaseThreshold', 5);
    addParameter(p, 'DifferenceMode', false);
    addParameter(p, 'Name',      '');
    addParameter(p, 'Axes',      []);
    addParameter(p, 'Plot',      false);
    addParameter(p, 'Export',    {});
    addParameter(p, 'ExportDir', '');
    addParameter(p, 'LoadOnly',  false);
    addParameter(p, 'View',      'bode');   % top plot: 'bode' (|Z|) or 'nyquist'
    parse(p, varargin{:});
    opt = p.Results;

    if isstruct(src) && isfield(src, 'reference')
        if any(strcmp(p.UsingDefaults, 'Methods')),   opt.Methods   = src.methods;   end
        if any(strcmp(p.UsingDefaults, 'Reference')), opt.Reference = src.reference; end
        if any(strcmp(p.UsingDefaults, 'Threshold')), opt.Threshold = src.threshold; end
        if any(strcmp(p.UsingDefaults, 'PhaseThreshold')) && isfield(src, 'phaseThreshold')
            opt.PhaseThreshold = src.phaseThreshold;
        end
        if any(strcmp(p.UsingDefaults, 'Measure')) && isfield(src, 'measure'), opt.Measure = src.measure; end
<<<<<<< HEAD
=======
        if any(strcmp(p.UsingDefaults, 'View')) && isfield(src, 'view'), opt.View = src.view; end
    end
    opt.View = lower(char(opt.View));
    if ~any(strcmp(opt.View, {'bode', 'nyquist'}))
        error('CompareResults:badView', 'View must be ''bode'' or ''nyquist''.');
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    end

    opt.Methods   = upper(cellstr(opt.Methods));
    opt.Reference = upper(char(opt.Reference));
    opt.Export    = lower(cellstr(opt.Export));
    opt.Name      = char(opt.Name);
    opt.ExportDir = char(opt.ExportDir);
    opt.Measure   = lower(char(opt.Measure));
    if ~any(strcmp(opt.Measure, {'complex', 'magnitude'}))
        error('CompareResults:badMeasure', 'Measure must be ''complex'' or ''magnitude''.');
    end

    if ~isscalar(opt.Threshold) || ~isnumeric(opt.Threshold) || opt.Threshold <= 0
        error('CompareResults:badThreshold', 'Threshold must be a positive number (in %%).');
    end

    validateattributes(opt.PhaseThreshold, {'numeric'}, {'real','scalar','finite','positive','<=',180}, ...
        'CompareResults', 'PhaseThreshold');

    if isstruct(src)
        res = src;
    else
        res = loadResults(char(src), opt.Name);
    end

    if opt.LoadOnly
        return
    end

    res.differenceMode = logical(opt.DifferenceMode);
    res = computeComparison(res, opt);

    if ~isempty(opt.Axes)
        drawComparison(res, opt.Axes);
    elseif opt.Plot
        [~, ax] = makeFigure(res, 'on');
        drawComparison(res, ax);
    end

    if ~isempty(opt.Export)
        outDir = opt.ExportDir;
        if isempty(outDir), outDir = res.dir; end
        res.exported = exportComparison(res, opt.Export, outDir);
    end
end

function res = loadResults(dirPath, name)

    if ~exist(dirPath, 'dir')
        error('CompareResults:noFolder', 'Folder not found: %s', dirPath);
    end
    if isempty(name)
        name = detectName(dirPath);
    end

    res = struct();
    res.dir  = dirPath;
    res.name = name;
    res.loadWarnings = {};
    res.raw  = struct();
    res.analyticalKind='unknown';
    res.theory = loadTheoryMetadata(dirPath, name);

    fSpice = fullfile(dirPath, [name '.cir.FD.csv']);
    fFem   = fullfile(dirPath, [name '.fem']);
    fAna   = fullfile(dirPath, [name '.ana']);

    [r, msg] = readSpiceCsv(fSpice);
    res = storeRaw(res, 'SPICE', r, msg, 'no .cir.FD.csv file (SPICE not run, or Xyce failed)');

    [r, msg] = readBodeFile(fFem, 5);
    res = storeRaw(res, 'FEM', r, msg, 'no .fem file (FEM study not selected)');

    [r, msg] = readBodeFile(fAna, 3);
    statusFile=fullfile(dirPath,[name '.ana_status.json']);
    if isfile(statusFile)
        status=jsondecode(fileread(statusFile));
        res.analyticalKind=status.method;
        if ~status.available
            r=[]; msg=status.reason;
        elseif contains(status.method,'semi-analytical')
            msg=status.reason;
        end
    end
    res = storeRaw(res, 'ANA', r, msg, 'no .ana file (analytical study not selected, or the model has cells)');

    res.available = fieldnames(res.raw)';

    % Study settings saved with the results (biocadRunParams).
    res.params = [];
    fParams = fullfile(dirPath, 'run_params.json');
    if exist(fParams, 'file')
        try
            res.params = jsondecode(fileread(fParams));
        catch err
            res.loadWarnings{end+1} = sprintf('run_params.json unreadable: %s', err.message);
        end
    else
        res.loadWarnings{end+1} = 'no run_params.json: the study settings of this run are unknown';
    end

    if isempty(fieldnames(res.raw))
        error('CompareResults:noData', ...
              'No usable result for "%s" in %s.\n%s', name, dirPath, strjoin(res.loadWarnings, char(10)));
    end
end

function name = detectName(dirPath)

    patterns = {'*.cir.FD.csv', '*.fem', '*.ana'};
    suffixes = {'.cir.FD.csv',  '.fem',  '.ana'};
    for k = 1:numel(patterns)
        d = dir(fullfile(dirPath, patterns{k}));
        if ~isempty(d)
            [~, i] = max([d.datenum]);
            name = d(i).name(1:end - numel(suffixes{k}));
            return
        end
    end
    error('CompareResults:noData', 'No .cir.FD.csv, .fem or .ana file in %s', dirPath);
end

function res = storeRaw(res, method, r, msg, missingText)
    if isempty(r)
        if isempty(msg), msg = missingText; end
        res.loadWarnings{end+1} = sprintf('%s: %s', method, msg);
    else
        res.raw.(method) = r;
        if ~isempty(msg)
            res.loadWarnings{end+1} = sprintf('%s: %s', method, msg);
        end
    end
end

function theory = loadTheoryMetadata(dirPath, name)
% Read optional analytical cutoff metadata beside a simulation result.
    theory = struct('cutoffs', [], 'source', 'not available');
    candidates = {fullfile(dirPath, 'README.md'), fullfile(dirPath, 'summary.txt'), ...
                  fullfile(dirPath, 'theory.txt')};
    for k = 1:numel(candidates)
        file = candidates{k};
        if ~exist(file, 'file'), continue; end
        textData = fileread(file);
        values = parseCutoffText(textData);
        if ~isempty(values)
            theory.cutoffs = unique(values, 'stable');
            theory.source = file;
            return
        end
    end

    theory = theoryFromName(name, dirPath);
end

function values = parseCutoffText(textData)
    values = [];
    expr = '(?i)(?:cutoff frequency|transition[^\r\n]*|\bfc\b)[^\r\n]{0,100}?([0-9]+(?:\.[0-9]+)?)\s*(Hz|kHz|MHz|GHz)';
    tokens = regexp(textData, expr, 'tokens');
    for k = 1:numel(tokens)
        value = str2double(tokens{k}{1});
        unit = lower(tokens{k}{2});
        scale = 1;
        if strcmp(unit, 'khz'), scale = 1e3; end
        if strcmp(unit, 'mhz'), scale = 1e6; end
        if strcmp(unit, 'ghz'), scale = 1e9; end
        if isfinite(value), values(end+1) = value * scale; end %#ok<AGROW>
    end
end

function theory = theoryFromName(name, dirPath)
% Built-in analytical expectations from the validation cases.
    theory = struct('cutoffs', [], 'source', 'not available');
    key = lower([char(name) ' ' char(dirPath)]);
    eps0 = 8.8541878128e-12;
    if contains(key, 'cas_1') || contains(key, 'homogene')
        theory.cutoffs = 1.5 / (2*pi*eps0*80);
        theory.source = 'analytical case 1: sigma = 1.5 S/m, epsr = 80';
    elseif contains(key, 'cas_2') || contains(key, 'double')
        rBulk = 666.67;
        cDoubleLayer = 100e-9;
        theory.cutoffs = [1 / (2*pi*rBulk*cDoubleLayer), ...
                          1.5 / (2*pi*eps0*80)];
        theory.source = 'analytical case 2: Cdl = 100 nF per electrode';
    elseif contains(key, 'cas_3')
        theory.cutoffs = 1.5 / (2*pi*eps0*80);
        theory.source = 'analytical case 3: sigma = 1.5 S/m, epsr = 80';
    elseif contains(key, 'cas_4') || contains(key, 'heterogene')
        theory.cutoffs = [1.5 / (2*pi*eps0*80), 1.1 / (2*pi*eps0*75)];
        theory.source = 'analytical case 4: characteristic frequencies of CM1 and CM2';
    end
end

function theory = theoryForMethod(res, method)
    theory = struct('cutoffs', [], 'source', 'not available');
    if isfield(res, 'theory')
        if isfield(res.theory, method)
            theory = res.theory.(method);
        elseif isfield(res.theory, 'cutoffs')
            theory = res.theory;
        end
    end
    if isempty(theory.cutoffs)
        theory = theoryFromName(res.name, res.dir);
    end
end

function [r, msg] = readSpiceCsv(file)

    r = []; msg = '';
    if ~exist(file, 'file'), return, end

    fid = fopen(file, 'r');
    if fid < 0, msg = 'cannot open the file'; return, end
    cleaner = onCleanup(@() fclose(fid));
    fgetl(fid);

    v = zeros(0, 4);
    while true
        ln = fgetl(fid);
        if ~ischar(ln), break, end
        if numel(ln) < 7, continue, end
        c = strfind(ln(1:min(numel(ln), 300)), ',');
        if numel(c) >= 4, ln = ln(1:c(4)-1); end
        x = sscanf(ln, '%f,%f,%f,%f');
        if numel(x) == 4, v(end+1, :) = x'; end
    end

    [r, msg] = buildRaw(v(:,2), v(:,3), v(:,4), file);
    if isempty(r), return, end

    % The exported voltage/current ratio already fixes the phase convention.
    % Never infer a global sign correction from one potentially inaccurate point.

end

function [r, msg] = readBodeFile(file, nCol)

    r = []; msg = '';
    if ~exist(file, 'file'), return, end

    fid = fopen(file, 'r');
    if fid < 0, msg = 'cannot open the file'; return, end
    cleaner = onCleanup(@() fclose(fid));

    v = zeros(0, 3);
    while true
        ln = fgetl(fid);
        if ~ischar(ln), break, end
        ln = strtrim(ln);
        if isempty(ln) || ln(1) == '*', continue, end
        x = sscanf(ln, '%f');
        if numel(x) >= 3 && numel(x) <= nCol, v(end+1, :) = x(1:3)'; end
    end

    [r, msg] = buildRaw(v(:,1), v(:,2), v(:,3), file);
end

function [r, msg] = buildRaw(f, dB, ph, file)

    msg = '';
    f = f(:); dB = dB(:); ph = ph(:);
    good = isfinite(f) & f > 0 & isfinite(dB) & isfinite(ph) & abs(dB) < 300;
    nBad = sum(~good);
    if nBad > 0
        msg = sprintf('%d of %d points are NaN/Inf/overflow and were ignored', nBad, numel(f));
    end
    f = f(good); dB = dB(good); ph = ph(good);
    if numel(f) < 2
        r = [];
        msg = joinMsg(msg, 'fewer than 2 valid points: method not usable');
        return
    end
    [f, k] = sort(f); dB = dB(k); ph = ph(k);
    r.f        = f;
    r.dB       = dB;
    r.phaseDeg = ph;
    r.Z        = 10.^(dB / 20) .* exp(1i * ph * pi / 180);
    r.file     = file;
    r.nBad     = nBad;
end

function s = joinMsg(a, b)
    if isempty(a), s = b; else, s = [a '; ' b]; end
end

function res = computeComparison(res, opt)

    res.threshold = opt.Threshold;
    res.phaseThreshold = opt.PhaseThreshold;
    res.measure   = opt.Measure;
<<<<<<< HEAD
=======
    res.view      = opt.View;
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    res.warnings  = res.loadWarnings;

    avail = fieldnames(res.raw)';
    keep  = ismember(opt.Methods, avail);
    for k = find(~keep)
        m = opt.Methods{k};
        already = any(strncmp(res.loadWarnings, [m ':'], numel(m) + 1));
        if ~already
            res.warnings{end+1} = sprintf('%s requested but not available, ignored', m);
        end
    end
    methods = opt.Methods(keep);
    methods = unique(methods, 'stable');
    if numel(methods) < 2
        error('CompareResults:notEnough', ...
              ['At least two methods with valid results are needed to compare.\n' ...
               'Available: %s\n%s'], strjoin(avail, ', '), strjoin(res.warnings, char(10)));
    end

    ref = opt.Reference;
    if ~ismember(ref, methods)
        res.warnings{end+1} = sprintf('Reference %s not available: using %s instead', ref, methods{1});
        ref = methods{1};
    end

    res.methods   = methods;
    res.reference = ref;
    fr = res.raw.(ref).f;
    res.freq = fr;

    res.data = struct();
    res.cmp  = struct();
    res.cutoffs = struct();
    res.theoreticalCutoffs = struct();
    info = {};

    for k = 1:numel(methods)
        m = methods{k};
        [Z, mode, nOut] = alignToGrid(res.raw.(m), fr);
        res.data.(m).Z        = Z;
        res.data.(m).magOhm   = abs(Z);
        res.data.(m).magdB    = 20 * log10(abs(Z));
        res.data.(m).phaseDeg = angle(Z) * 180 / pi;
        res.data.(m).pairing  = mode;
        if strcmp(mode, 'interp')
            fm = res.raw.(m).f;
            info{end+1} = sprintf(['%s interpolated on the %s frequencies (different grid: %s to %s, %d points). ' ...
                'The gap includes a small interpolation error; use the same grid for a validation.'], ...
                seriesLabel(res, m), seriesLabel(res, ref), fmtFreq(fm(1)), fmtFreq(fm(end)), numel(fm));
            if nOut > 0
                res.warnings{end+1} = sprintf(['%s: %d reference frequencies are outside its range ' ...
                    '(not extrapolated, left out of the comparison)'], seriesLabel(res, m), nOut);
            end
        end
        theory = theoryForMethod(res, m);
        detected = estimateTransitionFrequencies(res.raw.(m).f, res.raw.(m).Z);
        res.cutoffs.(m) = selectExpectedTransitions(detected, theory.cutoffs);
        res.theoreticalCutoffs.(m) = theory.cutoffs;
    end

    Zr = res.data.(ref).Z;
    for k = 1:numel(methods)
        m = methods{k};
        if strcmp(m, ref), continue, end
        res.cmp.(m) = compareToRef(fr, res.data.(m).Z, Zr, opt.Threshold, opt.Measure);
    end

    res.info    = info;
    res.summary = buildSummary(res);
    res.html    = buildHtmlSummary(res);
end

function [Zal, mode, nOut] = alignToGrid(r, fr)

    nOut = 0;
    if numel(r.f) == numel(fr) && max(abs(r.f ./ fr - 1)) < 1e-9
        Zal = r.Z; mode = 'index';
        return
    end
    mode = 'interp';
    [lf, k] = unique(log10(r.f));
    lm = log10(abs(r.Z(k)));
    ph = unwrap(angle(r.Z(k)));
    q  = log10(fr);
    % Shape-preserving cubic in log(f): far smaller error than linear on
    % smooth impedance curves, no overshoot, and NaN outside the range
    % (never extrapolated).
    lmi = interp1(lf, lm, q, 'pchip', NaN);
    phi = interp1(lf, ph, q, 'pchip', NaN);
    Zal = 10.^lmi .* exp(1i * phi);
    nOut = sum(isnan(lmi));
end

function c = compareToRef(f, Zm, Zr, thr, measure)
% measure 'complex'   : e(f) = 100 |Zm - Zr| / |Zr|   (validation document)
% measure 'magnitude' : e(f) = 100 (|Zm| - |Zr|) / |Zr|
    if nargin < 5, measure = 'complex'; end

    magM = abs(Zm); magR = abs(Zr);
    ok = isfinite(magM) & isfinite(magR) & magR > 0;

    errMag = nan(size(f));
    errMag(ok) = 100 * (magM(ok) - magR(ok)) ./ magR(ok);

    dPh = nan(size(f));
    dPh(ok) = mod((angle(Zm(ok)) - angle(Zr(ok))) * 180 / pi + 180, 360) - 180;

    errC = nan(size(f));
    errC(ok) = 100 * abs(Zm(ok) - Zr(ok)) ./ magR(ok);

    c.errMagPct     = errMag;
    c.errPhaseDeg   = dPh;
    c.errComplexPct = errC;
    c.nValid        = sum(ok);
    c.nPoints       = numel(f);

    % The statistics below (max/mean/RMS/threshold) use the chosen measure.
    if strcmp(measure, 'complex')
        a = abs(errC);
    else
        a = abs(errMag);
    end
    c.errSelPct = a;
    if any(ok)
        [c.maxErrMag, i] = max(a(ok));
        fok = f(ok);  c.fMaxErrMag = fok(i);
        c.meanErrMag = mean(a(ok));
        c.rmsErrMag  = sqrt(mean(a(ok).^2));
        c.nAbove     = sum(errMag(ok) > 0);
        c.nBelow     = sum(errMag(ok) < 0);
        pa = abs(dPh);
        [c.maxErrPhase, j] = max(pa(ok));
        c.fMaxErrPhase = fok(j);
    else
        c.maxErrMag = NaN; c.fMaxErrMag = NaN; c.meanErrMag = NaN; c.rmsErrMag = NaN;
        c.maxErrPhase = NaN; c.fMaxErrPhase = NaN;
        c.nAbove = 0; c.nBelow = 0;
    end

    over = ok & a > thr;
    c.overThreshold = over;
    c.nOver     = sum(over);
    c.bands     = findBands(f, over);
    c.fFirstDiv = NaN;
    if any(over), c.fFirstDiv = f(find(over, 1, 'first')); end

    dec = floor(log10(f));
    ud  = unique(dec(ok));
    c.perDecade = zeros(numel(ud), 3);
    for k = 1:numel(ud)
        s = ok & dec == ud(k);
        c.perDecade(k, :) = [10^ud(k), mean(a(s)), max(a(s))];
    end
end

function bands = findBands(f, mask)

    mask = mask(:); f = f(:);
    d = diff([false; mask; false]);
    s = find(d == 1);
    e = find(d == -1) - 1;
    bands = [f(s), f(e)];
end

function L = buildSummary(res)

    f = res.freq;
    L = {};
    L{end+1} = sprintf('Simulation: %s', res.name);
<<<<<<< HEAD
    L{end+1} = sprintf('Phase error threshold: %g deg', res.phaseThreshold);
    L{end+1} = sprintf('Reference: %s   |   Divergence threshold: %g %% on the %s', res.reference, res.threshold, measureName(res));
=======
    if isfield(res, 'differenceMode') && res.differenceMode
        L{end+1} = sprintf('Phase difference threshold: %g deg', res.phaseThreshold);
        L{end+1} = sprintf('Reference: %s   |   Amplitude difference threshold: %g dB', res.reference, res.threshold);
    else
        L{end+1} = sprintf('Phase error threshold: %g deg', res.phaseThreshold);
        L{end+1} = sprintf('Reference: %s   |   Divergence threshold: %g %% on the %s', res.reference, res.threshold, measureName(res));
    end
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    L{end+1} = sprintf('Frequency range: %s to %s (%d points)', fmtFreq(f(1)), fmtFreq(f(end)), numel(f));
    L{end+1} = 'Cutoff frequencies:';
    for k = 1:numel(res.methods)
        m = res.methods{k};
        measured = formatFrequencyList(res.cutoffs.(m));
        expected = formatFrequencyList(res.theoreticalCutoffs.(m));
        L{end+1} = sprintf('  %s: detected %s | theoretical %s', m, measured, expected);
    end

    for k = 1:numel(res.methods)
        m = res.methods{k};
        if strcmp(m, res.reference), continue, end
        c = res.cmp.(m);
        L{end+1} = '';
        L{end+1} = sprintf('%s vs %s', seriesLabel(res, m), seriesLabel(res, res.reference));
        if c.nPoints > c.nValid
            L{end+1} = sprintf('  %d of %d points compared (%d outside the common range)', ...
                               c.nValid, c.nPoints, c.nPoints - c.nValid);
        end
        if c.nValid == 0
            L{end+1} = '  No valid point to compare.';
            continue
        end
        L{end+1} = sprintf(['  ' measureName(res) ': max %.3g %% at %s | mean %.3g %% | RMS %.3g %%'], ...
                           c.maxErrMag, fmtFreq(c.fMaxErrMag), c.meanErrMag, c.rmsErrMag);
        L{end+1} = sprintf('  Phase deviation: max %.3g deg at %s', c.maxErrPhase, fmtFreq(c.fMaxErrPhase));
        if c.nOver == 0
            L{end+1} = sprintf('  Agreement within %g %% on the whole range.', res.threshold);
        else
            L{end+1} = sprintf('  Above threshold on %d of %d points, first divergence at %s', ...
                               c.nOver, c.nValid, fmtFreq(c.fFirstDiv));
            b = c.bands;
            txt = cell(1, size(b, 1));
            for i = 1:size(b, 1)
                if b(i,1) == b(i,2)
                    txt{i} = fmtFreq(b(i,1));
                else
                    txt{i} = sprintf('%s - %s', fmtFreq(b(i,1)), fmtFreq(b(i,2)));
                end
            end
            L{end+1} = sprintf('  Diverging ranges: %s', strjoin(txt, ', '));
        end
    end

    if ~isempty(res.info) || ~isempty(res.warnings)
        L{end+1} = '';
        for k = 1:numel(res.info),     L{end+1} = ['Note: ' res.info{k}]; end
        for k = 1:numel(res.warnings), L{end+1} = ['Warning: ' res.warnings{k}]; end
    end
end

function h = buildHtmlSummary(res)

    f   = res.freq;
    thr = res.threshold;
    PHASE_OK = res.phaseThreshold;

    rows = '';
    verdicts = {};
    phaseOk  = [];
    for k = 1:numel(res.methods)
        m = res.methods{k};
        if strcmp(m, res.reference), continue, end
        c = res.cmp.(m);

        if c.nValid == 0
            rows = [rows sprintf('<tr><td>%s</td><td colspan="5">no valid point to compare</td></tr>', htmlEsc(seriesLabel(res, m)))];
            continue
        end

        if c.maxErrMag <= thr   % every frequency within the target
            col = '#2e7d32'; word = 'OK'; v = 'good';
        elseif c.meanErrMag <= 4 * thr
            col = '#b26a00'; word = 'so-so'; v = 'fair';
        else
            col = '#c62828'; word = 'bad'; v = 'poor';
        end
        verdicts{end+1} = v;

        if c.nBelow == 0
            dirTxt = 'higher';
        elseif c.nAbove == 0
            dirTxt = 'lower';
        else
            dirTxt = 'mixed';
        end

        if c.maxErrPhase <= PHASE_OK
            phTxt = 'same';
        elseif c.maxErrPhase <= 15
            phTxt = 'close';
        else
            phTxt = 'different';
        end
        phaseOk(end+1) = c.maxErrPhase <= 15;

        rows = [rows sprintf(['<tr><td><b>%s</b></td><td>%s (%s)</td><td>%s</td><td>%d / %d</td>' ...
                '<td>%s (%.2g&deg;)</td><td style="color:%s"><b>%s</b></td></tr>'], ...
                htmlEsc(seriesLabel(res, m)), fmtGap(c.meanErrMag), dirTxt, fmtGap(c.maxErrMag), ...
                c.nValid - c.nOver, c.nValid, phTxt, c.maxErrPhase, col, word)];
    end

    cutoffRows = '';
    for k = 1:numel(res.methods)
        m = res.methods{k};
        cutoffRows = [cutoffRows sprintf('<tr><td>%s</td><td>%s</td><td>%s</td></tr>', ...
            htmlEsc(m), htmlEsc(formatFrequencyList(res.cutoffs.(m))), ...
            htmlEsc(formatFrequencyList(res.theoreticalCutoffs.(m))))]; %#ok<AGROW>
    end

    tip = '';
    if ~isempty(verdicts)
        if all(strcmp(verdicts, 'good'))
            tip = 'Everything is within the accepted gap.';
        elseif any(phaseOk == 1)
            tip = 'Same shape but a different level: probably a scale or geometry difference.';
        else
            tip = 'Curves do not even have the same shape: check materials and frequency range.';
        end
    end

    notes = '';
    pl = parameterLines(res);
    for k = 1:numel(pl)
        if ~isempty(pl{k}), notes = [notes '<br>' htmlEsc(strtrim(pl{k}))]; end
    end
    for k = 1:numel(res.info)
        notes = [notes sprintf('<br>Note: %s', htmlEsc(res.info{k}))];
    end
    for k = 1:numel(res.warnings)
        notes = [notes sprintf('<br>Warning: %s', htmlEsc(res.warnings{k}))];
    end

    css = ['body{margin:0;padding:6px 8px;font-family:Arial,sans-serif;font-size:12px;color:#222;background:#f0f0f0}' ...
           'table{border-collapse:collapse;width:100%;background:#fff}' ...
           'th,td{border:1px solid #aaa;padding:3px 6px;text-align:left}' ...
           'th{background:#e2e2e2;font-weight:bold}' ...
           '.small{font-size:11px;color:#555;margin:4px 0}'];

    h = ['<!DOCTYPE html><html><head><meta charset="utf-8"><style>' css '</style></head><body>' ...
         sprintf('<div class="small">Reference: <b>%s</b> | accepted gap: %g %% | %s to %s</div>', ...
<<<<<<< HEAD
                 htmlEsc(res.reference), thr, fmtFreq(f(1)), fmtFreq(f(end))) ...
         sprintf('<table><tr><th>Method</th><th>Mean %s</th><th>Worst gap</th>', htmlEsc(measureName(res))) ...
         '<th>Points in gap</th><th>Phase</th><th>Result</th></tr>' rows '</table>'];
=======
                 htmlEsc(seriesLabel(res, res.reference)), thr, fmtFreq(f(1)), fmtFreq(f(end))) ...
         sprintf('<table><tr><th>Method</th><th>Mean %s</th><th>Worst gap</th>', htmlEsc(measureName(res))) ...
         '<th>Points in gap</th><th>Phase</th><th>Result</th></tr>' rows '</table>' ...
         '<div class="small"><b>Cutoff frequencies</b></div>' ...
         '<table><tr><th>Method</th><th>Detected</th><th>Theoretical</th></tr>' cutoffRows '</table>'];
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    if ~isempty(tip)
        h = [h '<div class="small">' tip '</div>'];
    end
    h = [h '<div class="small">' notes '</div></body></html>'];
end

function s = measureName(res)
    if isfield(res, 'measure') && strcmp(res.measure, 'magnitude')
        s = '|Z| error';
    else
        s = 'complex error';
    end
end

function s = fmtGap(x)
    if x >= 100
        s = sprintf('%.0f %%', x);
    elseif x >= 10
        s = sprintf('%.0f %%', x);
    else
        s = sprintf('%.2g %%', x);
    end
end

function s = htmlEsc(s)
    s = strrep(s, '&', '&amp;');
    s = strrep(s, '<', '&lt;');
    s = strrep(s, '>', '&gt;');
end

function s = fmtFreq(f)
    if isnan(f),       s = 'n/a';
    elseif f >= 1e9,   s = sprintf('%.3g GHz', f / 1e9);
    elseif f >= 1e6,   s = sprintf('%.3g MHz', f / 1e6);
    elseif f >= 1e3,   s = sprintf('%.3g kHz', f / 1e3);
    else,              s = sprintf('%.3g Hz', f);
    end
end

function s = formatFrequencyList(values)
    values = values(isfinite(values) & values > 0);
    if isempty(values), s = 'n/a'; return; end
    labels = cell(1, numel(values));
    for k = 1:numel(values), labels{k} = fmtFreq(values(k)); end
    s = strjoin(labels, ', ');
end

function [fig, ax] = makeFigure(res, visible)
    fig = figure('Visible', visible, 'Name', ['Comparison - ' res.name], ...
                 'NumberTitle', 'off', 'Position', [100 80 900 900]);
    ax.Mag   = subplot(4, 1, 1);
    ax.Phase = subplot(4, 1, 2);
    ax.Err   = subplot(4, 1, 3);
    ax.PhaseErr = subplot(4, 1, 4);
end

function col = methodColor(m)
    switch m
        case 'SIM1', col = [0.00 0.447 0.741];
        case 'SIM2', col = [0.85 0.325 0.098];
        case 'SPICE', col = [0.00 0.447 0.741];
        case 'FEM',   col = [0.85 0.325 0.098];
        case 'ANA',   col = [0.466 0.674 0.188];
        otherwise,    col = [0.3 0.3 0.3];
    end
end

function drawComparison(res, ax)

    if ~isstruct(ax) || ~all(isfield(ax, {'Mag', 'Phase', 'Err'}))
        error('CompareResults:badAxes', '''Axes'' must be a struct with fields Mag, Phase and Err.');
    end

    f = res.freq; ms = res.methods; ref = res.reference;
    nyquist = isfield(res, 'view') && strcmp(res.view, 'nyquist');
    cla(ax.Mag); cla(ax.Phase); cla(ax.Err);
    hold(ax.Mag, 'on'); hold(ax.Phase, 'on'); hold(ax.Err, 'on');

    labels = cell(1, numel(ms));
    for k = 1:numel(ms)
        m = ms{k}; d = res.data.(m);
        isRef = strcmp(m, ref);
        lw = 1.3 + 1.0 * isRef;
        ls = '-'; if isRef, ls = '--'; end
        if nyquist
            plot(ax.Mag, real(d.Z), -imag(d.Z), ls, 'Color', methodColor(m), 'LineWidth', lw);
        else
            plot(ax.Mag, f, d.magdB, ls, 'Color', methodColor(m), 'LineWidth', lw);
        end
        plot(ax.Phase, f, d.phaseDeg, ls, 'Color', methodColor(m), 'LineWidth', lw);
        labels{k} = seriesLabel(res, m); if isRef, labels{k} = [labels{k} ' (ref)']; end
    end

    thr = res.threshold;
    showReference = isfield(res,'showReferenceError') && res.showReferenceError;
    allErr = [];
    for k = 1:numel(ms)
        if strcmp(ms{k}, ref), continue, end
        allErr = [allErr; errOf(res.cmp.(ms{k}))];
    end
    allErr = allErr(isfinite(allErr) & allErr > 0);
    lo = max(min([allErr; thr]) / 3, 1e-6);
    hi = max([allErr; thr]) * 8;
    if showReference
        lo = 0;
        hi = 1.2 * max([allErr; thr]);
    end

    hOK = patch('Parent', ax.Err, 'XData', [f(1) f(end) f(end) f(1)], 'YData', [lo lo thr thr], ...
                'FaceColor', [0.72 0.90 0.72], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    hKO = patch('Parent', ax.Err, 'XData', [f(1) f(end) f(end) f(1)], 'YData', [thr thr hi hi], ...
                'FaceColor', [0.96 0.74 0.74], 'FaceAlpha', 0.5, 'EdgeColor', 'none');

    hLine = []; errLabels = {};
    for k = 1:numel(ms)
        m = ms{k};
<<<<<<< HEAD
        style = '-'; label = m;
        if strcmp(m, ref)
            if ~showReference, continue, end
            errorValues = zeros(size(f)); style = '--'; label = [m ' (ref, 0 %)'];
        else
            errorValues = max(errOf(res.cmp.(m)), lo);
=======
        style = '-'; label = seriesLabel(res, m);
        if strcmp(m, ref)
            if ~showReference, continue, end
            errorValues = zeros(size(f)); style = '--'; label = [label ' (ref, 0 %)'];
        else
            % Points outside the common range stay NaN (a gap in the
            % curve), never drawn as a zero error.
            errorValues = errOf(res.cmp.(m));
            low = isfinite(errorValues) & errorValues < lo;
            errorValues(low) = lo;
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
        end
        hLine(end+1) = plot(ax.Err, f, errorValues, style, ...
                            'Color', methodColor(m), 'LineWidth', 1.5);
        errLabels{end+1} = label;
    end
    hThr = plot(ax.Err, [f(1) f(end)], [thr thr], 'k--', 'LineWidth', 1);

    lg = legend(ax.Err, [hLine, hThr, hOK, hKO], ...
                [errLabels, {sprintf('Threshold (%g %%)', thr), 'Within threshold', 'Outside threshold'}], ...
                'Location', 'northeast', 'FontSize', 8, 'Interpreter', 'none');
    try, lg.NumColumns = 2; catch, end

    set(ax.Phase, 'XScale', 'log');
    set(ax.Err,   'XScale', 'log', 'YScale', 'log');
    ylim(ax.Err, [lo hi]);
    if showReference
        set(ax.Err,'YScale','linear'); ylim(ax.Err,[-0.05*hi hi]);
    end
<<<<<<< HEAD
    for a = {ax.Mag, ax.Phase, ax.Err}
=======
    axList = {ax.Phase, ax.Err};
    if nyquist
        set(ax.Mag, 'XScale', 'linear', 'YScale', 'linear', 'XLimMode', 'auto', 'YLimMode', 'auto');
        axis(ax.Mag, 'equal');
        grid(ax.Mag, 'on');
        xlabel(ax.Mag, 'Re(Z) (ohm)');
        ylabel(ax.Mag, '-Im(Z) (ohm)');
    else
        set(ax.Mag, 'XScale', 'log', 'YScale', 'linear', 'DataAspectRatioMode', 'auto', ...
            'PlotBoxAspectRatioMode', 'auto');
        axList = [{ax.Mag}, axList];
        xlabel(ax.Mag, '');
        ylabel(ax.Mag, '|Z| (dB re 1 ohm)');
    end
    for a = axList
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
        xlim(a{1}, [f(1) f(end)]);
        grid(a{1}, 'on');
    end

<<<<<<< HEAD
    ylabel(ax.Mag,   '|Z| (dB)');
    ylabel(ax.Phase, 'Phase (deg)');
=======
    ylabel(ax.Phase, 'Phase of Z (deg)');
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    % Keep vertical labels compact: the comparison tab stacks four axes and
    % long rotated labels can otherwise overlap the neighbouring plot.
    ylabel(ax.Err,   sprintf('Error vs %s (%%)', ref), 'FontSize', 9);
    xlabel(ax.Err,   'Frequency (Hz)');
    title(ax.Mag,    res.name, 'Interpreter', 'none');
    title(ax.Phase,  '');
    title(ax.Err,    '');
    legend(ax.Mag, labels, 'Location', 'best');
    drawBodeCutoffMarkers(res, ax.Mag, ax.Phase);

    if isfield(res, 'differenceMode') && res.differenceMode
        drawDifferencePanels(res, ax, labels);
        return
    end

    % Absolute circular phase difference in degrees: valid even at zero phase.
    % Keep compatibility with callers supplying only the original three axes.
    if isfield(ax, 'PhaseErr')
        cla(ax.PhaseErr);
        legend(ax.PhaseErr, 'off');
        hold(ax.PhaseErr, 'on');
        phaseThr = res.phaseThreshold;
        phaseErrors = [];
        for k = 1:numel(ms)
            if strcmp(ms{k}, ref), continue, end
            phaseErrors = [phaseErrors; abs(res.cmp.(ms{k}).errPhaseDeg(:))];
        end
        phaseErrors = phaseErrors(isfinite(phaseErrors));
        phaseHi = 1.2 * max([phaseThr; phaseErrors]);
        phaseOK = patch('Parent', ax.PhaseErr, 'XData', [f(1) f(end) f(end) f(1)], ...
            'YData', [0 0 phaseThr phaseThr], 'FaceColor', [0.72 0.90 0.72], ...
            'FaceAlpha', 0.5, 'EdgeColor', 'none');
        phaseKO = patch('Parent', ax.PhaseErr, 'XData', [f(1) f(end) f(end) f(1)], ...
            'YData', [phaseThr phaseThr phaseHi phaseHi], 'FaceColor', [0.96 0.74 0.74], ...
            'FaceAlpha', 0.5, 'EdgeColor', 'none');
        phaseLines = gobjects(0); phaseLabels = {};
        for k = 1:numel(ms)
            m = ms{k};
<<<<<<< HEAD
            style = '-'; label = m;
            if strcmp(m, ref)
                if ~showReference, continue, end
                phaseValues = zeros(size(f)); style = '--'; label = [m ' (ref, 0 deg)'];
=======
            style = '-'; label = seriesLabel(res, m);
            if strcmp(m, ref)
                if ~showReference, continue, end
                phaseValues = zeros(size(f)); style = '--'; label = [label ' (ref, 0 deg)'];
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
            else
                phaseValues = abs(res.cmp.(m).errPhaseDeg);
            end
            phaseLines(end+1) = plot(ax.PhaseErr, f, phaseValues, ...
                style, 'Color', methodColor(m), 'LineWidth', 1.5);
            phaseLabels{end+1} = label;
        end
        set(ax.PhaseErr, 'XScale', 'log', 'YScale', 'linear', 'YLimMode', 'auto');
        ylim(ax.PhaseErr, [0 phaseHi]);
        if showReference, ylim(ax.PhaseErr,[-0.05*phaseHi phaseHi]); end
        xlim(ax.PhaseErr, [f(1) f(end)]);
        grid(ax.PhaseErr, 'on');
        ylabel(ax.PhaseErr, 'Phase error (deg)', 'FontSize', 9);
        xlabel(ax.PhaseErr, 'Frequency (Hz)');
        xlabel(ax.Err, '');
        title(ax.PhaseErr, '');
        phaseThresholdLine = plot(ax.PhaseErr, [f(1) f(end)], [phaseThr phaseThr], 'k--', 'LineWidth', 1);
        lg = legend(ax.PhaseErr, [phaseLines, phaseThresholdLine, phaseOK, phaseKO], ...
            [phaseLabels, {sprintf('Threshold (%g deg)', phaseThr), 'Within threshold', 'Outside threshold'}], ...
            'Location', 'northeast', 'FontSize', 8, 'Interpreter', 'none');
        try, lg.NumColumns = 2; catch, end
        hold(ax.PhaseErr, 'off');
    end

end

<<<<<<< HEAD
=======
function drawDifferencePanels(res, ax, labels)
% Display signed amplitude and phase differences relative to the reference.
    f = res.freq;
    methods = res.methods;
    ref = res.reference;
    refData = res.data.(ref);
    ampThreshold = res.threshold;
    phaseThreshold = res.phaseThreshold;

    cla(ax.Err); cla(ax.PhaseErr);
    hold(ax.Err, 'on'); hold(ax.PhaseErr, 'on');
    ampValues = []; phaseValues = [];
    ampLines = gobjects(0); phaseLines = gobjects(0);
    ampLabels = {}; phaseLabels = {};
    for k = 1:numel(methods)
        method = methods{k};
        if strcmp(method, ref)
            ampDiff = zeros(size(f));
            phaseDiff = zeros(size(f));
            lineStyle = '--';
            label = [method ' (reference, 0)'];
        else
            data = res.data.(method);
            ampDiff = data.magdB - refData.magdB;
            phaseDiff = res.cmp.(method).errPhaseDeg;
            lineStyle = '-';
            label = method;
        end
        ampValues = [ampValues; ampDiff(:)]; %#ok<AGROW>
        phaseValues = [phaseValues; phaseDiff(:)]; %#ok<AGROW>
        ampLines(end+1) = plot(ax.Err, f, ampDiff, lineStyle, ...
            'Color', methodColor(method), 'LineWidth', 1.5);
        phaseLines(end+1) = plot(ax.PhaseErr, f, phaseDiff, lineStyle, ...
            'Color', methodColor(method), 'LineWidth', 1.5);
        ampLabels{end+1} = label; %#ok<AGROW>
        phaseLabels{end+1} = label; %#ok<AGROW>
    end

    ampRange = max([abs(ampValues(:)); ampThreshold; 1e-9]) * 1.2;
    phaseRange = max([abs(phaseValues(:)); phaseThreshold; 1e-9]) * 1.2;
    ampOK = patch('Parent', ax.Err, 'XData', [f(1) f(end) f(end) f(1)], ...
        'YData', [-ampThreshold -ampThreshold ampThreshold ampThreshold], ...
        'FaceColor', [0.72 0.90 0.72], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    ampKO = patch('Parent', ax.Err, 'XData', [f(1) f(end) f(end) f(1)], ...
        'YData', [-ampRange -ampRange ampRange ampRange], ...
        'FaceColor', [0.96 0.74 0.74], 'FaceAlpha', 0.25, 'EdgeColor', 'none');
    phaseOK = patch('Parent', ax.PhaseErr, 'XData', [f(1) f(end) f(end) f(1)], ...
        'YData', [-phaseThreshold -phaseThreshold phaseThreshold phaseThreshold], ...
        'FaceColor', [0.72 0.90 0.72], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    phaseKO = patch('Parent', ax.PhaseErr, 'XData', [f(1) f(end) f(end) f(1)], ...
        'YData', [-phaseRange -phaseRange phaseRange phaseRange], ...
        'FaceColor', [0.96 0.74 0.74], 'FaceAlpha', 0.25, 'EdgeColor', 'none');
    uistack(ampLines, 'top');
    uistack(phaseLines, 'top');

    xlim(ax.Err, [f(1) f(end)]); ylim(ax.Err, [-ampRange ampRange]);
    xlim(ax.PhaseErr, [f(1) f(end)]); ylim(ax.PhaseErr, [-phaseRange phaseRange]);
    set(ax.Err, 'XScale', 'log', 'YScale', 'linear');
    set(ax.PhaseErr, 'XScale', 'log', 'YScale', 'linear');
    ax.Err.FontSize = 9;
    ax.PhaseErr.FontSize = 9;
    grid(ax.Err, 'on'); grid(ax.PhaseErr, 'on');
    xlabel(ax.Err, 'Frequency (Hz)'); xlabel(ax.PhaseErr, 'Frequency (Hz)');
    ylabel(ax.Err, 'dA (dB)');
    ylabel(ax.PhaseErr, 'dPhase (deg)');
    ax.Err.YLabel.FontSize = 8;
    ax.PhaseErr.YLabel.FontSize = 8;
    ax.Err.Title.FontSize = 10;
    ax.PhaseErr.Title.FontSize = 10;
    title(ax.Err, 'Amplitude difference');
    title(ax.PhaseErr, 'Phase difference');
    legend(ax.Err, [ampLines(:); ampOK; ampKO], ...
        [ampLabels, {sprintf('Accepted amplitude gap (±%g dB)', ampThreshold), 'Outside gap'}], ...
        'Location', 'best', 'FontSize', 8);
    legend(ax.PhaseErr, [phaseLines(:); phaseOK; phaseKO], ...
        [phaseLabels, {sprintf('Accepted phase gap (±%g deg)', phaseThreshold), 'Outside gap'}], ...
        'Location', 'best', 'FontSize', 8);
    hold(ax.Err, 'off'); hold(ax.PhaseErr, 'off');
end

function drawBodeCutoffMarkers(res, magAx, phaseAx)
% Add one compact estimated transition-frequency marker per curve.
% The test cases define an RC transition for the homogeneous medium; for
% other models the value is estimated from the phase transition (or from
% the magnitude transition when the phase is not sufficiently varying).
    if ~isfield(res, 'raw') || ~isfield(res, 'data'), return; end
    fCommon = res.freq(:);
    directions = [1 1; 1 -1; -1 1; -1 -1];
    for k = 1:numel(res.methods)
        method = res.methods{k};
        if ~isfield(res.raw, method) || ~isfield(res.data, method), continue; end
        raw = res.raw.(method);
        if isfield(res, 'cutoffs') && isfield(res.cutoffs, method)
            cutoffs = res.cutoffs.(method);
        else
            cutoffs = estimateTransitionFrequencies(raw.f, raw.Z);
        end
        cutoffs = cutoffs(cutoffs >= fCommon(1) & cutoffs <= fCommon(end));
        for j = 1:numel(cutoffs)
            fc = cutoffs(j);
            [~, idx] = min(abs(log(fCommon / fc)));
            direction = directions(mod(k+j-2, size(directions,1))+1, :);
            suffix = '';
            if numel(cutoffs) > 1, suffix = sprintf('%d', j); end
            label = sprintf('%s fc%s = %s', method, suffix, fmtFreq(fc));
            markerIndex = (k-1) * max(numel(cutoffs), 1) + j;
            addCutoffAnnotation(magAx, fCommon(idx), res.data.(method).magdB(idx), ...
                label, direction, sprintf('BiocadCutoffMag_%s_%d', method, j), markerIndex);
            addCutoffAnnotation(phaseAx, fCommon(idx), res.data.(method).phaseDeg(idx), ...
                label, direction, sprintf('BiocadCutoffPhase_%s_%d', method, j), markerIndex);
        end
    end
end

function cutoffs = estimateTransitionFrequencies(f, Z)
    f = f(:); Z = Z(:);
    valid = isfinite(f) & f > 0 & isfinite(Z);
    f = f(valid); Z = Z(valid);
    cutoffs = [];
    if numel(f) < 5, return; end
    [f, order] = sort(f); Z = Z(order);
    x = log10(f);
    candidates = zeros(0, 2); % [log10(frequency), transition strength]

    phase = unwrap(angle(Z)) * 180/pi;
    if max(phase) - min(phase) >= 20
        slope = abs(diff(phase) ./ diff(x));
        candidates = [candidates; localTransitionPeaks(x, slope, 2)]; %#ok<AGROW>
    end

    magnitude = 20 * log10(abs(Z));
    if max(magnitude) - min(magnitude) >= 3
        slope = abs(diff(magnitude) ./ diff(x));
        candidates = [candidates; localTransitionPeaks(x, slope, 0.3)]; %#ok<AGROW>
    end
    if isempty(candidates), return; end

    [~, order] = sort(candidates(:,2), 'descend');
    selected = zeros(0,1);
    for k = order(:).'
        candidate = candidates(k,1);
        if isempty(selected) || all(abs(candidate - selected) >= 0.18)
            selected(end+1,1) = candidate; %#ok<AGROW>
        end
    end
    cutoffs = sort(10.^selected).';
end

function peaks = localTransitionPeaks(x, slope, minimumStrength)
    peaks = zeros(0, 2);
    if numel(slope) < 3, return; end
    smoothSlope = conv(slope, ones(3,1)/3, 'same');
    threshold = max(minimumStrength, 0.15 * max(smoothSlope));
    isPeak = smoothSlope(2:end-1) >= smoothSlope(1:end-2) & ...
             smoothSlope(2:end-1) >= smoothSlope(3:end) & ...
             smoothSlope(2:end-1) >= threshold;
    indices = find(isPeak) + 1;
    for k = 1:numel(indices)
        i = indices(k);
        peaks(end+1,:) = [0.5 * (x(i) + x(i+1)), smoothSlope(i)]; %#ok<AGROW>
    end
end

function selected = selectExpectedTransitions(detected, expected)
% When analytical expectations exist, reject unrelated slope peaks and keep
% the closest detected transition for each expected frequency.
    detected = detected(isfinite(detected) & detected > 0);
    expected = expected(isfinite(expected) & expected > 0);
    if isempty(expected) || isempty(detected)
        selected = detected;
        return
    end
    selected = zeros(1, numel(expected));
    for k = 1:numel(expected)
        [~, i] = min(abs(log(detected / expected(k))));
        if detected(i) / expected(k) >= 0.1 && detected(i) / expected(k) <= 10
            selected(k) = detected(i);
        end
    end
    selected = unique(selected(selected > 0), 'stable');
    if isempty(selected), selected = detected; end
end

function addCutoffAnnotation(ax, x, y, label, direction, tag, curveIndex)
% Compact black point + thin leader + small label box for a Bode curve.
    xLimits = xlim(ax); yLimits = ylim(ax);
    xSpan = diff(xLimits); ySpan = diff(yLimits);
    if ~isfinite(xSpan) || xSpan <= 0, xSpan = max(abs(x), 1); end
    if ~isfinite(ySpan) || ySpan <= 0, ySpan = max(abs(y), 1); end
    if strcmp(ax.XScale, 'log')
        anchorX = x * 10^(0.06 * direction(1));
    else
        anchorX = x + 0.06 * xSpan * direction(1);
    end
    anchorY = y + (0.08 + 0.08 * mod(curveIndex-1, 3)) * ySpan * direction(2);
    plot(ax, x, y, 'k.', 'MarkerSize', 10, 'HandleVisibility', 'off', 'Tag', tag);
    line(ax, [x anchorX], [y anchorY], 'Color', 'k', 'LineWidth', 0.55, ...
        'HandleVisibility', 'off', 'Tag', 'BiocadCutoffLeader');
    text(ax, anchorX, anchorY, [' ' label ' '], 'Color', 'k', 'FontSize', 7, ...
        'Interpreter', 'none', 'BackgroundColor', 'w', 'Margin', 1, ...
        'EdgeColor', [0.75 0.75 0.75], ...
        'HorizontalAlignment', ternary(direction(1)>0, 'left', 'right'), ...
        'VerticalAlignment', ternary(direction(2)>0, 'bottom', 'top'), ...
        'HandleVisibility', 'off', 'Tag', 'BiocadCutoffLabel');
    xlim(ax, xLimits); ylim(ax, yLimits);
end

function s = seriesLabel(res, key)
% Name shown in legends and tables: the simulation name when two runs are
% compared (res.labels), the method name otherwise.
    s = key;
    if isfield(res, 'labels') && isstruct(res.labels) && isfield(res.labels, key)
        s = res.labels.(key);
    end
end

function L = parameterLines(res)
% Study settings of each compared run, and the settings that differ.
    L = {};
    if ~isfield(res, 'params') || isempty(res.params), return, end
    P = res.params;
    if isfield(res, 'labels') && isstruct(P) && ~isfield(P, 'source') && ~isfield(P, 'model_file')
        keys = intersect(fieldnames(P), res.methods, 'stable');
        flat = cell(size(keys));
        for k = 1:numel(keys)
            p = P.(keys{k});
            if isempty(p)
                L{end+1} = sprintf('%s: settings not saved with this run', seriesLabel(res, keys{k}));
                flat{k} = struct();
            else
                L{end+1} = sprintf('%s: %s', seriesLabel(res, keys{k}), paramText(p));
                flat{k} = flattenParams(p, '');
            end
        end
        if numel(keys) == 2 && ~isempty(fieldnames(flat{1})) && ~isempty(fieldnames(flat{2}))
            ignore = {'date', 'source', 'matlab', 'model_path', 'mesh_nodes', 'mesh_elements', 'note'};
            names = union(fieldnames(flat{1}), fieldnames(flat{2}));
            diffs = {};
            for i = 1:numel(names)
                n = names{i};
                if any(strcmp(n, ignore)), continue, end
                a = valueText(flat{1}, n); b = valueText(flat{2}, n);
                if ~strcmp(a, b)
                    diffs{end+1} = sprintf('%s %s / %s', strrep(n, '_', ' '), a, b);
                end
            end
            if isempty(diffs)
                L{end+1} = 'Same study settings for both runs.';
            else
                L{end+1} = ['Settings that differ: ' strjoin(diffs, '; ')];
            end
        end
    elseif isstruct(P)
        L{end+1} = ['Settings: ' paramText(P)];
    end
end

function s = paramText(p)
    parts = {};
    if isfield(p, 'model_file'), parts{end+1} = p.model_file; end
    if isfield(p, 'mesh_density_name'), parts{end+1} = ['mesh ' p.mesh_density_name]; end
    if isfield(p, 'culture_medium')
        parts{end+1} = sprintf('medium %g S/m, eps_r %g', p.culture_medium.sigma_S_per_m, p.culture_medium.eps_r);
    end
    if isfield(p, 'matrix')
        parts{end+1} = sprintf('Matrix %g S/m, eps_r %g', p.matrix.sigma_S_per_m, p.matrix.eps_r);
    end
    if isfield(p, 'double_layer')
        parts{end+1} = sprintf('double layer %g S/m, eps_r %g', p.double_layer.sigma_S_per_m, p.double_layer.eps_r);
    end
    if isfield(p, 'freq_min_Hz')
        parts{end+1} = sprintf('%s to %s, %g pts/decade', fmtFreq(p.freq_min_Hz), fmtFreq(p.freq_max_Hz), p.points_per_decade);
    end
    if isfield(p, 'voltage_V'), parts{end+1} = sprintf('%g mV', 1000 * p.voltage_V); end
    s = strjoin(parts, ', ');
end

function out = flattenParams(p, prefix)
    out = struct();
    names = fieldnames(p);
    for i = 1:numel(names)
        v = p.(names{i});
        key = [prefix names{i}];
        if isstruct(v) && isscalar(v)
            sub = flattenParams(v, [key '_']);
            sn = fieldnames(sub);
            for j = 1:numel(sn), out.(sn{j}) = sub.(sn{j}); end
        else
            out.(key) = v;
        end
    end
end

function t = valueText(s, n)
    if ~isfield(s, n), t = '(none)'; return, end
    v = s.(n);
    if isnumeric(v) || islogical(v)
        t = strjoin(arrayfun(@(x) sprintf('%g', x), v(:)', 'UniformOutput', false), ' ');
    elseif iscell(v)
        t = strjoin(cellfun(@char, v(:)', 'UniformOutput', false), '+');
    else
        t = char(v);
    end
end

>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
function e = errOf(c)
    if isfield(c, 'errSelPct'), e = c.errSelPct(:); else, e = abs(c.errMagPct(:)); end
end

<<<<<<< HEAD
=======
function value = ternary(condition, whenTrue, whenFalse)
    if condition, value = whenTrue; else, value = whenFalse; end
end

>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
function files = exportComparison(res, formats, outDir)

    if ~exist(outDir, 'dir'), mkdir(outDir); end
    base  = fullfile(outDir, [res.name '_comparison']);
    files = {};

    for k = 1:numel(formats)
        fmt = formats{k};
        switch fmt
            case 'csv'
                [hdr, M] = tableData(res);
                file = [base '.csv'];
                fid = fopen(file, 'w');
                fprintf(fid, '%s\n', strjoin(hdr, ','));
                fmtRow = [repmat('%.10g,', 1, size(M, 2) - 1) '%.10g\n'];
                fprintf(fid, fmtRow, M');
                fclose(fid);
                files{end+1} = file;

            case 'xlsx'
                if exist('writecell', 'file')
                    [hdr, M] = tableData(res);
                    file = [base '.xlsx'];
                    writecell([hdr; num2cell(M)], file);
                    files{end+1} = file;
                else
                    warning('CompareResults:noXlsx', 'xlsx export needs MATLAB R2019a or later: skipped.');
                end

            case 'mat'
                file = [base '.mat'];
                comparison = res;
                save(file, 'comparison');
                files{end+1} = file;

            case 'txt'
                file = [base '_summary.txt'];
                fid = fopen(file, 'w');
                fprintf(fid, '%s\n', res.summary{:});
                fclose(fid);
                files{end+1} = file;

            case {'png', 'pdf'}
                file = [base '.' fmt];
                [fig, ax] = makeFigure(res, 'off');
                drawComparison(res, ax);
                if exist('exportgraphics', 'file')
                    exportgraphics(fig, file, 'Resolution', 200);
                else
                    print(fig, file, ['-d' fmt], '-r200');
                end
                close(fig);
                files{end+1} = file;

            otherwise
                warning('CompareResults:badFormat', 'Unknown export format "%s": skipped.', fmt);
        end
    end
end

function [hdr, M] = tableData(res)

    hdr = {'freq_Hz'};
    M   = res.freq(:);
    for k = 1:numel(res.methods)
        m = res.methods{k}; d = res.data.(m);
        hdr = [hdr, strcat(m, {'_absZ_ohm', '_absZ_dB', '_phase_deg', '_Re_ohm', '_Im_ohm'})];
        M = [M, d.magOhm(:), d.magdB(:), d.phaseDeg(:), real(d.Z(:)), imag(d.Z(:))];
    end
    for k = 1:numel(res.methods)
        m = res.methods{k};
        if strcmp(m, res.reference), continue, end
        c = res.cmp.(m);
        hdr = [hdr, strcat(m, '_vs_', res.reference, {'_errAbsZ_pct', '_errPhase_deg', '_errComplex_pct'})];
        M = [M, c.errMagPct(:), c.errPhaseDeg(:), c.errComplexPct(:)];
    end
end
