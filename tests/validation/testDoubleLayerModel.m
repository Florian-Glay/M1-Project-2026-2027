function testDoubleLayerModel(model)
% Integration check on milieu_homogene_double_couche_coarse.mph.
% Requires a loaded model and COMSOL LiveLink; does not save the model.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'utils'), fullfile(root,'src'));
global fem_mesh_p fem_mesh_t;
mesh=model.component('comp1').mesh('mesh1');
fem_mesh_p=double(mesh.getVertex)*1e-3;
fem_mesh_t=double(mesh.getElemEntity('tet'));
assert(~isempty(fem_mesh_t), 'The electrical mesh must be built.');
group=model.component('comp1').material('mat2').propertyGroup('def');
sigma=biocadMaterialScalar(model,group.getStringArray('electricconductivity'));
epsr=biocadMaterialScalar(model,group.getStringArray('relpermittivity'));
assert(sigma==0);
assert(abs(epsr-model.param.evaluate('epsr_dl')) < 1e-8);
tlm.var.scale=1e-3;
tlm.var.sig=struct('MilOrga',1.5,'electrode',5.998e7,'DoubleLayer',sigma);
tlm.var.eps=struct('MilOrga',80*8.854187817e-12,'electrode',8.854187817e-12, ...
    'DoubleLayer',epsr*8.854187817e-12);
[tlm,~]=RechercheIndice3Dnew(tlm,model);
assert(isequal(sort(tlm.ind.dom.DoubleLayer(:)),[2;4]));
assert(all(tlm.dom.sig([2 4])==0));
assert(all(abs(tlm.dom.eps([2 4])-1e-6)<1e-14));
assert(all(isfinite(tlm.dom.eps(unique(fem_mesh_t)))));
fprintf('PASS: all real mesh domains assigned, double-layer parameters correct.\n');
end
