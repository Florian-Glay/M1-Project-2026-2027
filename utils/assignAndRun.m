%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%                              BIOCAD Program
%                               Release 1.0
%
%   Authors: Dalmas Eugenie - Arbache Remi
%
%   Release 1.0 : April 2021
%
%   Function : Create the approximated IMS cells to a COMSOL model
%
%   Called by : Biocad
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% Assign the needed value to the tlm struct and other used variables.
% Input:
%   app - Biocad application
function assignAndRun(app, solvedMeshTag, nativeFEM)
    if nargin<2, solvedMeshTag=''; end
    if nargin<3, nativeFEM=[]; end
    biocadMaterialUI('apply', app);
    global tlm;
    tlm.conf.mpiProcesses = biocadStudyUI('selection', app);
    tlm.conf.matlabWorkers = biocadStudyUI('workerSelection', app);
    tlm.conf.elementOrder = 'auto';
    % Benchmark and convergence scripts may force the SPICE element order
    % (1 or 2), to compare with FEM at the same order.
    if isfield(tlm.conf,'elementOrderOverride') && ~isempty(tlm.conf.elementOrderOverride)
        tlm.conf.elementOrder = tlm.conf.elementOrderOverride;
    end
    tlm.conf.reducedCircuit=false;
    if isfield(tlm,'portModel'), tlm=rmfield(tlm,'portModel'); end
    if isfield(tlm,'var')
        staleTiming=intersect(fieldnames(tlm.var), ...
            {'time_for_fem','fem_solve_seconds','fem_dof','native_mesh_seconds','time_for_ana'});
        tlm.var=rmfield(tlm.var,staleTiming);
    end
    if isfield(tlm.conf,'currentExpression'), tlm.conf=rmfield(tlm.conf,'currentExpression'); end
    if isfield(tlm.conf,'spiceProfile'), tlm.conf=rmfield(tlm.conf,'spiceProfile'); end
    
    % Debug
    tlm.conf.save = 1;
    
    tlm.conf.fem = 54;
    
    tlm.conf.src = app.settings.srcDir;
    tlm.conf.store = app.settings.workingDir;
    tlm.conf.fig = 1; % deprecated
    tlm.conf.log = app.LogCheckBox.Value;
    tlm.conf.figure = app.FigCheckBox.Value;
    tlm.conf.dim = app.settings.dimensions;
    % Next 2 become deprecated if we can load .m from COMSOL
    tlm.conf.micro = 1;
    tlm.conf.Milo = 1;
    
    tlm.conf.Cell = 0; % app.cells.number;
    tlm.conf.Membrane = 0;
    tlm.conf.Nucleus = 0;
    tlm.conf.Mitocho = 0;
    tlm.conf.points = app.settings.probes;
    tlm.conf.mesh = app.MeshdensitySlider.Value;
    electrodeSelection = biocadElectrodeUI('selection', app);
    if ~isempty(electrodeSelection.source)
        % The advanced electrode panel currently defines the excitation
        % pair only (source + return).  A four-point measurement needs two
        % explicitly selected voltage probes. Keep four-point runs when the
        % Probe impedance tab supplied them; use two-point only for legacy
        % or automatic runs without a valid pair.
        hasProbePair = isfield(tlm.conf, 'probeTags') && ...
            numel(tlm.conf.probeTags) == 2 && ...
            all(~cellfun(@isempty, tlm.conf.probeTags));
        if tlm.conf.dim == 3 && tlm.conf.points == 4 && ~hasProbePair
            fprintf('\n3D study: no voltage-probe pair defined; using 2-point measurement.\n');
            tlm.conf.points = 2;
        end
        % Keep the run configuration serializable: COMSOL selection handles
        % are useful for the preview but must not be sent to worker processes.
        runSelection = electrodeSelection;
        for k = 1:numel(runSelection.electrodes)
            runSelection.electrodes(k).selectionObject = [];
        end
        runSelection.sourceElectrode.selectionObject = [];
        runSelection.returnElectrode.selectionObject = [];
        tlm.conf.electrodeSelection = runSelection;
        tlm.conf.sourceElectrode = runSelection.sourceElectrode;
        tlm.conf.returnElectrode = runSelection.returnElectrode;
    else
        stale=intersect(fieldnames(tlm.conf),{'electrodeSelection','sourceElectrode','returnElectrode'});
        tlm.conf=rmfield(tlm.conf,stale);
    end

    if isfield(tlm.conf,'validationFourPoint') && tlm.conf.validationFourPoint
        tlm.conf.points=4;
    end

    % 1. On récupère les valeurs et on les convertit en texte (string)
    study_val = num2str(app.StudynumberEditField.Value);
    term_val = num2str(app.TerminalnumberEditField.Value); 

    % 2. On les assemble avec des crochets (méthode la plus rapide en MATLAB)
    tlm.conf.mesh_label = biocadGeometryUI('selection', app);
<<<<<<< HEAD
=======
    if ~isempty(solvedMeshTag), tlm.conf.mesh_label=solvedMeshTag; end
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    tlm.conf.study_label = ['std', study_val];
    tlm.conf.admitance = ['ec.Y', term_val, term_val];
        
    TL = 1; % Transport Lattice
    FE = 0; % Finite Elements
    AN = 0; % Analytical
    
    for study = app.StudiesListBox.Value
        if strcmp(study, 'Finite Elements')
            FE = 1;
        elseif strcmp(study, 'Analytical')
            AN = 1;
        end
    end
    
    % Define the type of analysis
    if (TL==1 && FE==0 && AN==0)
        tlm.conf.calcul = 0;
    elseif (TL==1 && FE==1 && AN==0)
        tlm.conf.calcul = 1;
    elseif (TL==1 && FE==1 && AN==1)
        tlm.conf.calcul=2;
    elseif (TL==1 && FE==0 && AN==1)
        tlm.conf.calcul = 3;
    end
    
    tlm.conf.Shape = 0; % biocells shape = ellipsoidal
    
    nameField = findall(app.ToolsPanel_Plot_STUDY, 'Tag', 'BiocadOutputName');
    if isempty(nameField)
        error('BIOCAD:OutputName', 'The output simulation name field is unavailable.');
    end
    outputName = strtrim(char(string(nameField(1).Value)));
    outputName = regexprep(outputName, '[<>:"/\\|?*]', '_');
    outputName = regexprep(outputName, '\s+', '_');
    outputName = regexprep(outputName, '^\.+$', '');
    if isempty(outputName)
        error('BIOCAD:OutputName', 'Enter a valid output simulation name before running the study.');
    end
    tlm.conf.Name = outputName;
    
    mkdir(tlm.conf.store, tlm.conf.Name)
    cd(strcat(tlm.conf.store, "\", tlm.conf.Name))
    
    tlm.conf.step = 'filename.step'; % deprecated -> .m COMSOL
    tlm.conf.gds = 'filename.gds';   % idem
    % Electrical components
    
    tlm.var.frequence.step = app.PointsperdecadeEditField.Value;
    % Minimum frequency 
    switch app.minFrequencyUnitDropDown.Value
        case "Hz"
            tlm.var.frequence.min = app.minFrequencyEditField.Value;
        case "kHz"
            tlm.var.frequence.min = app.minFrequencyEditField.Value * 1000;
        case "MHz"
            tlm.var.frequence.min = app.minFrequencyEditField.Value * 1000000;
        case "GHz"
            tlm.var.frequence.min = app.minFrequencyEditField.Value * 1000000000;
    end
    % Maximum frequency
    switch app.maxFrequencyUnitDropDown.Value
        case "Hz"
            tlm.var.frequence.max = app.maxFrequencyEditField.Value;
        case "kHz"
            tlm.var.frequence.max = app.maxFrequencyEditField.Value * 1000;
        case "MHz"
            tlm.var.frequence.max = app.maxFrequencyEditField.Value * 1000000;
        case "GHz"
            tlm.var.frequence.max = app.maxFrequencyEditField.Value * 1000000000;
    end
    % Intermediate frequency
    switch app.intFrequencyUnitDropDown.Value
        case "Hz"
            tlm.var.frequence.int = app.intFrequencyEditField.Value;
        case "kHz"
            tlm.var.frequence.int = app.intFrequencyEditField.Value * 1000;
        case "MHz"
            tlm.var.frequence.int = app.intFrequencyEditField.Value * 1000000;
        case "GHz"
            tlm.var.frequence.int = app.intFrequencyEditField.Value * 1000000000;
    end
    % Tension
    switch app.VoltageUnitDropDown.Value
        case "V"
            tlm.var.v0 = app.VoltageDropEditField.Value;
        case "mV"
            tlm.var.v0 = app.VoltageDropEditField.Value / 1000;
        case "µV"
            tlm.var.v0 = app.VoltageDropEditField.Value / 1000000;
        case "nV"
            tlm.var.v0 = app.VoltageDropEditField.Value / 1000000000;
    end
    
    
    % Initialize other geometry parameters
    tlm.model = app.loadedModel.model;
    if ~isempty(electrodeSelection.source)
        currentExpression=configureElectricalPair(tlm.model,electrodeSelection,tlm.var.v0);
        if ~isempty(currentExpression)
            tlm.conf.currentExpression=currentExpression;
        end
    end

    tlm = IniGeoPhy(tlm,tlm.model,app);
    
    tlm.conf.Init = 1;
    if tlm.conf.Init == 1
        tlm = Calibration(tlm);
        % TODO : run adequate IniPara function
    end
    
    if tlm.conf.log == 1 % open log file
        name = sprintf('%s_postprocess.log', tlm.conf.Name);
        fil = fopen(name, 'w');
        if fil < 0
            error('BIOCAD:LogFile', 'Cannot open study log: %s', name);
        end
        logGuard = onCleanup(@() fclose(fil)); %#ok<NASGU>
    else
        fil = 0;
    end
    
    % Adapt model mesh density based on user input
<<<<<<< HEAD
    biocadGeometryUI('run', app);
=======
    if isempty(solvedMeshTag)
        biocadGeometryUI('run', app);
    end
>>>>>>> 7e34a4dcccf9a0b28bc28844328d9343dece7fa2
    
    %tlm.model = app.loadedModel.model;
    
    if ~isempty(nativeFEM)
        tlm.var.time_for_fem=nativeFEM.seconds;
        tlm.var.fem_solve_seconds=nativeFEM.seconds;
        tlm.var.fem_dof=nativeFEM.dof;
        tlm.var.native_mesh_seconds=nativeFEM.meshSeconds;
    end
    [tlm,model] = Compute(tlm,fil, tlm.model);
    if ~isempty(nativeFEM), exportNativeFEM(tlm,model,nativeFEM); end
    
    % Postprocess the various analysis
    tlm = Postprocess(tlm,fil, app,model);

    app.tlm = tlm;

    % Keep the study settings with the results (read by the Comparison tabs).
    biocadRunParams(app, tlm, fullfile(char(tlm.conf.store), char(tlm.conf.Name)));

    % logGuard closes the log on success or error.
    app.lastResultFolderName = tlm.conf.Name;
    cd(tlm.conf.src);
    %ajouté par vsnz le 09/10/2024
    clear app;
end
