addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
port=mphstartcomsolmphserver('hide','on','np',2);
mphstart(port);
model = mphload(fullfile(pwd,'models','geometry_finale_mph.mph'),'AuditGeometry');
disp(model.component('comp1').geom('geom1').lengthUnit);
disp(model.component('comp1').mesh.tags);
disp(model.component('comp1').physics.tags);
disp(model.component('comp1').selection.tags);
model.component('comp1').mesh('mesh1').run;
p = double(model.component('comp1').mesh('mesh1').getVertex)*1e-6;
e = double(model.component('comp1').mesh('mesh1').getElem('tet'))+1;
d = double(model.component('comp1').mesh('mesh1').getElemEntity('tet'));
fprintf('NODES %d ELEMENTS %d\n',size(p,2),size(e,2));
disp([min(p,[],2),max(p,[],2)]);
tags=cell(model.component('comp1').selection.tags);
for k=1:numel(tags)
 s=model.component('comp1').selection(tags{k});
 disp(char(s.label)); disp(mphgetselection(s));
end
save(fullfile(pwd,'simulation','validation','spice_fem_2026-12-06','mesh.mat'),'p','e','d');
mphsave(model,fullfile(pwd,'simulation','validation','spice_fem_2026-12-06','model_inspected.m'));
