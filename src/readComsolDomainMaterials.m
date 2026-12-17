function [sigma, epsilon, materialTags] = readComsolDomainMaterials(model, domains, tiedDomains)
% Read the actual 3D material assignments, independently of display labels.
% Boundary coatings are not volume materials and must not overwrite bulk.
% Only explicitly tied domain terminals may omit a volume material.
if nargin<3, tiedDomains=[]; end
domains = unique(double(domains(:)));
sigma = nan(1,max(domains)); epsilon = sigma;
materialTags = strings(size(sigma));
component = model.component('comp1');
physics=component.physics('ec');
active=mphgetselection(physics.selection);
if any(~ismember(domains,double(active.entities)))
    error('BIOCAD:InactiveElectricalDomain', ...
        'The mesh includes domains outside Electric Currents; select an electrical-only mesh.');
end
tags = string(component.material.tags());
for k=1:numel(tags)
    mat = component.material(char(tags(k)));
    selection = mphgetselection(mat.selection);
    if selection.dimension ~= 3, continue; end
    assigned = intersect(domains,double(selection.entities(:)));
    if isempty(assigned), continue; end
    pg = mat.propertyGroup('def');
    sig = biocadMaterialScalar(model,pg.getStringArray('electricconductivity'));
    epsr = biocadMaterialScalar(model,pg.getStringArray('relpermittivity'));
    if any(strlength(materialTags(assigned)) > 0)
        error('BIOCAD:MaterialOverlap', ...
            'Overlapping bulk materials on domains %s; resolve the COMSOL material override explicitly.', ...
            mat2str(assigned(strlength(materialTags(assigned)) > 0).'));
    end
    sigma(assigned) = sig;
    epsilon(assigned) = epsr*8.8541878128e-12;
    materialTags(assigned) = tags(k);
end
% A user-defined conservation law overrides the material in COMSOL.
features=string(physics.feature.tags());
for k=1:numel(features)
    feature=physics.feature(char(features(k)));
    if ~strcmp(char(feature.getType),'CurrentConservation') || ~feature.isActive(), continue; end
    selection=mphgetselection(feature.selection);
    assigned=intersect(domains,double(selection.entities(:)));
    if strcmp(char(feature.getString('sigma_mat')),'userdef')
        sigma(assigned)=biocadMaterialScalar(model,feature.getStringArray('sigma'));
    end
    if strcmp(char(feature.getString('epsilonr_mat')),'userdef')
        epsilon(assigned)=biocadMaterialScalar(model,feature.getStringArray('epsilonr'))*8.8541878128e-12;
    end
end
missing = domains(~isfinite(sigma(domains)) | ~isfinite(epsilon(domains)));
for k=1:numel(features)
    feature=physics.feature(char(features(k)));
    if ~strcmp(char(feature.getType),'DomainTerminal') || ~feature.isActive(), continue; end
    selection=mphgetselection(feature.selection);
    if selection.dimension~=3, continue; end
    assigned=intersect(missing,intersect(double(selection.entities(:)),double(tiedDomains(:))));
    % These elements have no voltage drop after the equipotential constraint.
    % Zero bulk admittance avoids inventing a conductivity or permittivity.
    sigma(assigned)=0;
    epsilon(assigned)=0;
    materialTags(assigned)="ideal-terminal:"+features(k);
end
missing = domains(~isfinite(sigma(domains)) | ~isfinite(epsilon(domains)));
if ~isempty(missing)
    error('BIOCAD:MissingMaterial', ...
        'No isotropic electrical volume material for mesh domains %s.',mat2str(missing.'));
end
end
