function high = highContrastMedia(tlm)
%HIGHCONTRASTMEDIA  True when a study needs direct linear solvers.
%   The media between the electrodes are compared through |sigma+j*w*eps| at
%   both ends of the frequency range. From a factor 100 (for example the
%   double layer of validation Cases 2 and 3), the default iterative solvers
%   of COMSOL and Xyce give wrong currents, so the direct ones are used.
%   Without material data the answer is true: direct is slower but safe.
    global fem_mesh_t;
    high = true;
    if ~isfield(tlm, 'dom') || ~isfield(tlm.dom, 'sig') || isempty(fem_mesh_t)
        return
    end
    electrodes = [tlm.ind.dom.elec1(:); tlm.ind.dom.elec2(:)];
    media = setdiff(unique(double(fem_mesh_t(:))), double(electrodes));
    if isempty(media), return, end
    contrast = 1;
    for f = [tlm.var.frequence.min, tlm.var.frequence.max]
        y = abs(tlm.dom.sig(media) + 1i*2*pi*f*tlm.dom.eps(media));
        contrast = max(contrast, max(y)/min(y));
    end
    high = ~(contrast < 100);   % NaN or Inf: direct
end
