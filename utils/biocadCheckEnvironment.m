
function status = biocadCheckEnvironment()
    import com.comsol.model.util.*
    % Default environment status
    status.comsol = false;
    status.xyce = false;

    status.comsolMessage = '';
    status.xyceMessage = '';

    %% COMSOL LiveLink verification

    try

        if isempty(which('mphload')) || ...
           isempty(which('mphgeom'))

            error('COMSOL LiveLink functions not found.');

        end

        % Check the actual server connection
        
        ModelUtil.tags();

        status.comsol = true;
        status.comsolMessage = ...
            'COMSOL LiveLink connected successfully.';

    catch ME

        status.comsol = false;

        status.comsolMessage = sprintf( ...
            ['COMSOL connection failed.\n' ...
             'Start COMSOL Multiphysics with MATLAB.\n%s'], ...
            ME.message);

    end

    %% Xyce verification

    try

        xycePath = '/usr/local/xyce_mpi/bin/Xyce';

        if ispc

            command = sprintf('wsl "%s" -v', xycePath);

        elseif isunix

            command = sprintf('"%s" -v', xycePath);

        else

            error('Unsupported operating system.');

        end

        [exitCode, output] = system(command);

        if exitCode ~= 0

            error('%s', output);

        end

        % Check MPI process launch
        if ispc
            mpiCommand = 'wsl mpirun -np 2 hostname';
        else
            mpiCommand = 'mpirun -np 2 hostname';
        end

        [mpiCode, mpiOutput] = system(mpiCommand);

        if mpiCode ~= 0
            error('%s', mpiOutput);
        end

        status.xyce = true;

        status.xyceMessage = ...
            'Xyce available. MPI launch test successful.';

    catch ME

        status.xyce = false;

        status.xyceMessage = sprintf( ...
            ['Xyce or MPI is unavailable.\n' ...
             'Check the Xyce installation in WSL.\n%s'], ...
            ME.message);

    end

    %% Global status

    status.ready = status.comsol && status.xyce;

end
