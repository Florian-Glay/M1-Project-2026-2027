function inspectElectricalModels(port)
% Read-only inspection of the shipped electrical models.
addpath('C:/Program Files/COMSOL/COMSOL63/Multiphysics/mli');
if nargin == 0
    port=mphstartcomsolmphserver('hide','on','silent','on','np',2);
end
mphstart(port);
guard=onCleanup(@() com.comsol.model.util.ModelUtil.disconnect()); %#ok<NASGU>
for file={'26_04_02_TiC_elec.mph','case_3_2_model.mph'}
    model=mphload(fullfile(pwd,'models',file{1}));
    fprintf('\nMODEL %s\n',file{1});
    comp=model.component('comp1');
    fprintf('UNIT %s\n',char(comp.geom('geom1').lengthUnit));
    for tag=string(comp.material.tags()).'
        mat=comp.material(char(tag));
        fprintf('MAT %s %s\n',tag,char(mat.label));
        disp(mphgetselection(mat.selection));
        pg=mat.propertyGroup('def');
        try, disp(string(pg.getStringArray('electricconductivity'))); catch, end
        try, disp(string(pg.getStringArray('relpermittivity'))); catch, end
    end
    for tag=string(comp.physics.tags()).'
        phys=comp.physics(char(tag));
        fprintf('PHYS %s %s\n',tag,char(phys.getType));
        disp(mphgetselection(phys.selection));
        for ft=string(phys.feature.tags()).'
            feat=phys.feature(char(ft));
            fprintf('FEATURE %s %s\n',ft,char(feat.getType));
            try, disp(mphgetselection(feat.selection)); catch, end
            for prop={'TerminalType','V0','I0','sigma_mat','epsilonr_mat','sigma','epsilonr','d'}
                try, fprintf('%s: %s\n',prop{1},strjoin(string(feat.getStringArray(prop{1})),',')); catch, end
            end
        end
    end
    for tag=string(model.study.tags()).'
        fprintf('STUDY %s\n',tag);
        disp(string(model.study(char(tag)).feature.tags()));
        try, disp(string(model.study(char(tag)).feature('freq').getString('plist'))); catch, end
    end
    for tag=string(comp.mesh.tags()).'
        fprintf('MESH %s: %d nodes\n',tag,comp.mesh(char(tag)).getNumVertex);
    end
end
end
