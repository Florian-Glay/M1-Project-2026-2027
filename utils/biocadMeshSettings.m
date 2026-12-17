function out = biocadMeshSettings(action, model, tag, level)
% Use COMSOL's nine predefined sizes without replacing local mesh features.
    mesh = model.mesh(tag);
    switch action
        case 'read'
            if mesh.isAutomatic()
                out = double(mesh.autoMeshSize());
            else
                out = double(mesh.feature('size').getDouble('hauto'));
            end
        case 'build'
            validateattributes(level, {'numeric'}, {'scalar','integer','>=',1,'<=',9});
            if mesh.isAutomatic()
                mesh.autoMeshSize(level);
            else
                % Only the global Size node changes; local refinements stay.
                mesh.feature('size').set('custom', 'off');
                mesh.feature('size').set('hauto', level);
            end
            mesh.run();
            out = tag;
        otherwise
            error('BIOCAD:MeshAction', 'Unknown mesh action: %s', action);
    end
end
