function records = readStudyFrequencies(name)
% Use the actual solved sweep, never infer a record count from GUI settings.
csv=[char(name) '.cir.FD.csv']; spi=[char(name) '.spi'];
if isfile(csv)
    values=readmatrix(csv);
    if size(values,2)<2, error('BIOCAD:FrequencyFile','Malformed Xyce CSV.'); end
    records=values(:,1:2);
else
    fid=fopen(spi,'r');
    if fid<0, error('BIOCAD:FrequencyFile','Missing frequency output for %s.',name); end
    guard=onCleanup(@() fclose(fid)); %#ok<NASGU>
    records=zeros(0,2);
    while ~feof(fid)
        line=fgetl(fid);
        if strcmp(strtrim(line),'Values:'), break; end
    end
    while ~feof(fid)
        line=fgetl(fid);
        if ~ischar(line) || isempty(strtrim(line)), continue; end
        row=sscanf(strrep(line,',',' '),'%f');
        if numel(row)~=2, error('BIOCAD:FrequencyFile','Invalid SPI frequency record.'); end
        records(end+1,:)=row.'; %#ok<AGROW>
        for k=1:3, fgetl(fid); end
    end
end
if isempty(records) || any(~isfinite(records(:,2)) | records(:,2)<=0) || ...
        any(diff(records(:,2))<=0)
    error('BIOCAD:FrequencyFile','Frequencies must be finite, positive and strictly increasing.');
end
end
