function testDomainTerminalMaterials(model)
% Integration regression on an in-memory copy of case_4_model.mph.
domains=1:5;
expectMissing(@() readComsolDomainMaterials(model,domains));
expectMissing(@() readComsolDomainMaterials(model,domains,1));
[sigma,epsilon,tags]=readComsolDomainMaterials(model,domains,[1 5]);
assert(all(sigma([1 5])==0) && all(epsilon([1 5])==0));
assert(all(startsWith(tags([1 5]),'ideal-terminal:')));
assert(all(isfinite(sigma(2:4))) && all(isfinite(epsilon(2:4))));
assert(all(strlength(tags(2:4))>0));
% Even declaring every domain tied must not exempt an ordinary medium.
mat=model.component('comp1').material('mat2');
selection=mphgetselection(mat.selection);
guard=onCleanup(@() mat.selection.set(selection.entities));
mat.selection.set([]);
expectMissing(@() readComsolDomainMaterials(model,domains,domains));
clear guard;
% An inactive terminal cannot stand in for a missing volume material.
terminal=model.component('comp1').physics('ec').feature('term4');
guard=onCleanup(@() terminal.active(true));
terminal.active(false);
expectMissing(@() readComsolDomainMaterials(model,domains,[1 5]));
clear guard;
fprintf('PASS: Case4 domain terminals; missing bulk, untied and inactive domains rejected.\n');
end

function expectMissing(action)
try
    action();
catch ME
    assert(strcmp(ME.identifier,'BIOCAD:MissingMaterial'), ...
        'Expected MissingMaterial, received %s: %s',ME.identifier,ME.message);
    return
end
error('BIOCAD:TestFailure','A missing electrical material was silently accepted.');
end
