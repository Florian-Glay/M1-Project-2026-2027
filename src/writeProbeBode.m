function writeProbeBode(fileName, method, f, Z, withReIm)
% writeProbeBode - Write a probe Bode diagram to a .fem file in the "probe" subfolder.
% Same format as the main .fem / .ana files.
%
% Inputs:
%   fileName  - name of the output file (e.g. '<case>.fem')
%   method    - method label written in the header (e.g. 'FEM')
%   f         - frequency vector (Hz)
%   Z         - complex impedance vector (same length as f)
%   withReIm  - if true, also write Re(Z) and Im(Z) columns
%
% Output file columns: f, 20*log10(|Z|), angle(Z) [deg], [real(Z), imag(Z)]
%
% Part of BIOCAD Program (Vincent Senez, refactored March 2026).

if ~isfolder('probe'), mkdir('probe'); end
fid = fopen(fullfile('probe', fileName), 'w');
if fid < 0
    warning('BIOCAD:Probes', 'Cannot write probe\\%s', fileName);
    return
end
fprintf(fid, '%s\n', fileName);
fprintf(fid, '********************************************************************************\n');
fprintf(fid, '*\n* Bode Diagram Calculated by %s - impedance between the two probes*\n', method);
fprintf(fid, '********************************************************************************\n');
fprintf(fid, '*\n* Values:\n');
if withReIm
    fprintf(fid, '%.16g %.16g %.16g %.16g %.16g\n', [f(:), 20*log10(abs(Z(:))), angle(Z(:))*180/pi, real(Z(:)), imag(Z(:))]');
else
    fprintf(fid, '%.16g %.16g %.16g\n', [f(:), 20*log10(abs(Z(:))), angle(Z(:))*180/pi]');
end
fclose(fid);
end
