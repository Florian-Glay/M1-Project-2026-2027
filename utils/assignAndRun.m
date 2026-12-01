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
function assignAndRun(app)
    global tlm;
    tlm.conf.mpiProcesses = biocadStudyUI('selection', app);
    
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

    % 1. On récupère les valeurs et on les convertit en texte (string)
    mesh_val = num2str(app.MeshnumberEditField.Value);
    study_val = num2str(app.StudynumberEditField.Value);
    term_val = num2str(app.TerminalnumberEditField.Value); 

    % 2. On les assemble avec des crochets (méthode la plus rapide en MATLAB)
    tlm.conf.mesh_label = ['mesh', mesh_val];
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
    
    currentDate = string(datetime);
    tlm.conf.Name = strcat('Simul ',strrep(currentDate, ':', '-'));
    tlm.conf.Name = strrep(tlm.conf.Name, ' ', '_');
    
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
    app.loadedModel.model.mesh(tlm.conf.mesh_label).feature('size').set('hauto',tlm.conf.mesh);
    app.loadedModel.model.mesh(tlm.conf.mesh_label).run;
    
    tlm.model = app.loadedModel.model;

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
    app.loadedModel.model.mesh(tlm.conf.mesh_label).feature('size').set('hauto',tlm.conf.mesh);
    app.loadedModel.model.mesh(tlm.conf.mesh_label).run;
    
    %tlm.model = app.loadedModel.model;
    
    [tlm,model] = Compute(tlm,fil, tlm.model);
    
    % Postprocess the various analysis
    tlm = Postprocess(tlm,fil, app,model);

    app.tlm = tlm;
    
    % logGuard closes the log on success or error.
    app.lastResultFolderName = tlm.conf.Name;
    cd(tlm.conf.src);
    %ajouté par vsnz le 09/10/2024
    clear app;
end