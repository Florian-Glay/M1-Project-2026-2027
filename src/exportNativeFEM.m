function exportNativeFEM(tlm,model,native)
% Export the selected native solution before any result reader is called.
writeImpedanceResult([char(tlm.conf.Name) '.fem'],native.frequency,native.impedance,'Native COMSOL FEM on the common electrical mesh');
requested=[tlm.var.frequence.min,tlm.var.frequence.int,tlm.var.frequence.max];
for k=1:numel(requested)
    [~,index]=min(abs(log(native.frequency/requested(k))));
    data=mpheval(model,'V','dataset',native.dataset,'solnum',index);
    file=sprintf('%s_%sHz.fem_cou',tlm.conf.Name,num2str(requested(k)));
    fid=fopen(file,'w'); assert(fid>=0,'BIOCAD:ResultWrite','Cannot write FEM field.');
    guard=onCleanup(@() fclose(fid));
    fprintf(fid,'* Native FEM potential magnitude at %.16g Hz\n',native.frequency(index));
    for header=2:14, fprintf(fid,'*\n'); end
    fprintf(fid,'%.16g %.16g %.16g %.16g\n',[data.p*tlm.var.scale;abs(data.d1)]);
    clear guard;
end
end
