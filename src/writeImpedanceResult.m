function writeImpedanceResult(file,frequency,impedance,description)
frequency=frequency(:); impedance=impedance(:);
assert(numel(frequency)==numel(impedance) && all(isfinite(impedance)) && all(abs(impedance)>0));
fid=fopen(file,'w'); assert(fid>=0,'BIOCAD:ResultWrite','Cannot write %s.',file);
guard=onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'* %s\n* Values:\n',description);
fprintf(fid,'%.16g %.16g %.16g\n',[frequency,20*log10(abs(impedance)),angle(impedance)*180/pi].');
end
