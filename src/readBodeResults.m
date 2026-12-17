function values = readBodeResults(file)
% Read every exported sample, independent of the requested sweep density.
values=zeros(0,3);
fid=fopen(file,'r');
if fid<0, return; end
guard=onCleanup(@() fclose(fid)); %#ok<NASGU>
while ~feof(fid)
    line=strtrim(fgetl(fid));
    if isempty(line) || line(1)=='*', continue; end
    row=sscanf(line,'%f');
    if numel(row)<3, continue; end
    if any(~isfinite(row(1:3))) || row(1)<=0
        error('BIOCAD:InvalidBodeResult','Invalid impedance sample in %s.',file);
    end
    values(end+1,:)=row(1:3).'; %#ok<AGROW>
end
end
