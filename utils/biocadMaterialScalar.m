function value = biocadMaterialScalar(model, raw)
% Evaluate constant COMSOL parameters without silently replacing expressions.
    expressions = string(raw);
    values = zeros(size(expressions));
    for k = 1:numel(expressions)
        value = str2double(expressions(k));
        if ~isfinite(value)
            try
                value = model.param.evaluate(char(expressions(k)));
            catch
                error('BIOCAD:MaterialExpression', ...
                    'Cannot evaluate material expression "%s" as a constant. Frequency-dependent or spatial materials need a dedicated model.', expressions(k));
            end
        end
        validateattributes(value, {'numeric'}, {'real','finite','scalar'});
        values(k) = value;
    end
    if numel(values) == 1
        value = values(1);
    elseif numel(values) == 9
        value = values(1);
        expected = zeros(size(values)); expected([1 5 9]) = value;
        if any(abs(values(:)-expected(:)) > 1e-12*max(abs(value),realmin))
            error('BIOCAD:AnisotropicMaterial', 'Only isotropic materials are supported by this SPICE model.');
        end
    else
        error('BIOCAD:MaterialShape', 'Expected a scalar or isotropic 3-by-3 material tensor.');
    end
    validateattributes(value, {'numeric'}, {'nonnegative'});
end
