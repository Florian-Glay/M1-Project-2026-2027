function Z=seriesSlabImpedance(f, lengths, area, sigma, epsilon)
% Planar layers normal to the current, constant isotropic properties in SI.
validateattributes(f,{'numeric'},{'real','finite','nonnegative'});
validateattributes(lengths,{'numeric'},{'vector','real','finite','positive'});
validateattributes(area,{'numeric'},{'scalar','real','finite','positive'});
assert(numel(lengths)==numel(sigma) && numel(sigma)==numel(epsilon));
validateattributes(sigma,{'numeric'},{'real','finite','nonnegative'});
validateattributes(epsilon,{'numeric'},{'real','finite','nonnegative'});
Z=zeros(size(f));
for k=1:numel(lengths)
    Z=Z+lengths(k)./(area*(sigma(k)+1i*2*pi*f*epsilon(k)));
end
end
