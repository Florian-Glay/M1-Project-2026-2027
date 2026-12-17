function build_case4_models(repoDir)
%BUILD_CASE4_MODELS  COMSOL models for validation Case 4 (layered medium).
%   Starts from the Case 1 models (models/milieu_homogene_2_electrodes_*.mph)
%   and splits the 1 mm medium into three slabs across the whole section:
%     CM1  x = 0   .. 0.3 mm   sigma = 1.5 S/m, eps_r = 80   (selection "MilOrg")
%     CM2  x = 0.3 .. 0.7 mm   sigma = 1.1 S/m, eps_r = 75   (selection "Matrix")
%     CM1  x = 0.7 .. 1   mm   sigma = 1.5 S/m, eps_r = 80   (selection "MilOrg")
%   Electrodes, terminals and study are unchanged. The material labels are
%   "Culture medium" and "Matrix" so that the BIOCAD material panel reads
%   and writes them.
%
%   Writes models/milieu_heterogene_3_tranches_{coarse,normal,extra_fin}.mph.
%
%   Run with COMSOL LiveLink available:
%     build_case4_models(pwd)

    if nargin < 1
        repoDir = pwd;
    end
    addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
    try
        mphtags; % already connected
    catch
        port = mphstartcomsolmphserver('hide', 'on', 'np', 2);
        mphstart(port);
    end

    meshes = {'coarse', 'normal', 'extra_fin'};
    for k = 1:numel(meshes)
        src = fullfile(repoDir, 'models', ['milieu_homogene_2_electrodes_' meshes{k} '.mph']);
        dst = fullfile(repoDir, 'models', ['milieu_heterogene_3_tranches_' meshes{k} '.mph']);
        model = mphload(src);
        buildOne(model);
        mphsave(model, dst);
        fprintf('Saved %s\n', dst);
        com.comsol.model.util.ModelUtil.remove(char(model.tag));
    end
end

function buildOne(model)
    comp = model.component('comp1');
    geom = comp.geom('geom1');
    assert(strcmp(char(geom.lengthUnit), 'mm'), 'Expected a geometry in mm.');

    % Which side each electrode selection and terminal is on (left: x < 0).
    left0 = domIn(model, -0.2, 1e-3);
    side = @(entities) sideOf(entities, left0);
    sides.sel1 = side(mphgetselection(comp.selection('sel1')).entities);
    sides.sel2 = side(mphgetselection(comp.selection('sel2')).entities);
    sides.term3 = side(comp.physics('ec').feature('term3').selection.entities(3));
    sides.term4 = side(comp.physics('ec').feature('term4').selection.entities(3));
    fprintf('Electrode1 %s, Electrode2 %s, term3 %s, term4 %s\n', ...
        sides.sel1, sides.sel2, sides.term3, sides.term4);

    % Parameters
    p = model.param;
    p.set('L1', '0.3[mm]', 'CM1 slab length (each side)');
    p.set('L2', '0.4[mm]', 'CM2 slab length (centre)');
    p.set('sigma_cm2', '1.1[S/m]', 'CM2 electrical conductivity');
    p.set('epsr_cm2', '75', 'CM2 relative permittivity');
    p.set('eps_cm2', 'epsilon0_const*epsr_cm2', 'CM2 absolute permittivity');
    p.set('R_ref', '(L-L2)/(sigma_cm*S)+L2/(sigma_cm2*S)', 'Analytical low-frequency resistance');

    % Centre slab: a block inside the medium, before Form Union
    tags = cell(geom.feature.tags);
    geom.create('blk4', 'Block');
    geom.feature('blk4').label('CM2_slab');
    geom.feature('blk4').set('size', {'L2' 'W' 'H'});
    geom.feature('blk4').set('pos', {'L1' '0' '0'});
    geom.feature.move('blk4', find(strcmp(tags, 'fin')) - 1);
    geom.run;

    left = domIn(model, -0.2, 1e-3); right = domIn(model, 1 - 1e-3, 1.2);
    cm1 = [domIn(model, -1e-3, 0.3 + 1e-3), domIn(model, 0.7 - 1e-3, 1 + 1e-3)];
    cm2 = domIn(model, 0.3 - 1e-3, 0.7 + 1e-3);
    assert(numel(unique([left right cm1 cm2])) == 5, 'Expected five domains.');
    pick = @(s) ifelse(strcmp(s, 'left'), left, right);

    comp.selection('sel1').set(pick(sides.sel1));
    comp.selection('sel2').set(pick(sides.sel2));
    comp.selection('sel3').set(cm1);
    if any(strcmp(cell(comp.selection.tags), 'sel5'))
        comp.selection.remove('sel5');
    end
    comp.selection.create('sel5', 'Explicit');
    comp.selection('sel5').label('Matrix');
    comp.selection('sel5').set(cm2);

    % Lateral insulating faces of the medium (y = 0, y = W, z = 0, z = H)
    b = [];
    boxes = {[-1e-3 1+1e-3; -1e-3 1e-3; -1e-3 1+1e-3], [-1e-3 1+1e-3; 1-1e-3 1+1e-3; -1e-3 1+1e-3], ...
             [-1e-3 1+1e-3; -1e-3 1+1e-3; -1e-3 1e-3], [-1e-3 1+1e-3; -1e-3 1+1e-3; 1-1e-3 1+1e-3]};
    for i = 1:numel(boxes)
        b = [b, mphselectbox(model, 'geom1', boxes{i}, 'boundary')]; %#ok<AGROW>
    end
    comp.selection('sel4').set(unique(b));

    comp.physics('ec').feature('term3').selection.set(pick(sides.term3));
    comp.physics('ec').feature('term4').selection.set(pick(sides.term4));

    % Materials, numeric so the BIOCAD material panel can read them
    mat1 = comp.material('mat1');
    mat1.label('Culture medium');
    mat1.selection.set(cm1);
    mat1.propertyGroup('def').set('electricconductivity', {'1.5'});
    mat1.propertyGroup('def').set('relpermittivity', {'80'});
    if any(strcmp(cell(comp.material.tags), 'mat2'))
        comp.material.remove('mat2');
    end
    mat2 = comp.material.create('mat2', 'Common');
    mat2.label('Matrix');
    mat2.selection.set(cm2);
    mat2.propertyGroup('def').set('electricconductivity', {'1.1'});
    mat2.propertyGroup('def').set('relpermittivity', {'75'});

    comp.mesh('mesh1').run;
    try
        model.sol('sol1').clearSolutionData;
    catch
    end
    fprintf('Domains: Electrode1 %s, Electrode2 %s, CM1 %s, CM2 %d; insulation faces %s\n', ...
        mat2str(pick(sides.sel1)), mat2str(pick(sides.sel2)), mat2str(cm1), cm2, mat2str(unique(b)));
end

function d = domIn(model, x0, x1)
% The one domain lying entirely between x0 and x1 (mm).
    d = mphselectbox(model, 'geom1', [x0 x1; -0.01 1.01; -0.01 1.01], 'domain');
    assert(numel(d) == 1, 'Expected one domain between x = %g and %g mm, found %s.', x0, x1, mat2str(d));
end

function s = sideOf(entities, leftDomain)
    assert(numel(entities) == 1, 'Expected one domain.');
    if entities == leftDomain, s = 'left'; else, s = 'right'; end
end

function v = ifelse(c, a, b)
    if c, v = a; else, v = b; end
end
