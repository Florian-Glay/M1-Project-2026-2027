function biocadPlotImpedance(app, method, f, Z, studyFrequency)
% Identical Bode/Nyquist presentation for SPI, Xyce CSV, FEM and ANA results.
    f=f(:); Z=Z(:);
    if numel(f)~=numel(Z)
        error('BIOCAD:PlotData','Frequency and impedance lengths differ.');
    end
    valid=isfinite(f) & f>0 & isfinite(Z);
    f=f(valid); Z=Z(valid);
    if isempty(f), return; end
    [f,order]=sort(f); Z=Z(order);
    magnitude=20*log10(abs(Z)); phase=angle(Z)*180/pi;
    axesList={app.(['UIAxesMagnitude_Bode_' method]), ...
        app.(['UIAxesPhase_Bode_' method]),app.(['UIAxes_Nyquist_' method])};
    for k=1:3
        cla(axesList{k}); legend(axesList{k},'off');
        axesList{k}.NextPlot='replace';
    end
    semilogx(axesList{1},f,magnitude,'LineWidth',1.4,'DisplayName',method);
    semilogx(axesList{2},f,phase,'LineWidth',1.4,'DisplayName',method);
    plot(axesList{3},real(Z),-imag(Z),'LineWidth',1.4,'DisplayName',method);
    title(axesList{1},[method ' - Impedance magnitude']);
    title(axesList{2},[method ' - Impedance phase']);
    title(axesList{3},[method ' - Nyquist']);
    xlabel(axesList{1},'Frequency (Hz)'); ylabel(axesList{1},'Magnitude (dB re 1 ohm)');
    xlabel(axesList{2},'Frequency (Hz)'); ylabel(axesList{2},'Phase (deg)');
    xlabel(axesList{3},'Re(Z) (ohm)'); ylabel(axesList{3},'-Im(Z) (ohm)');
    for k=1:3
        grid(axesList{k},'on'); hold(axesList{k},'on');
        axesList{k}.XLimMode='auto'; axesList{k}.YLimMode='auto';
    end
    roles={'min','int','max'};
    markers={'o','s','^'};
    colors=[0.10 0.55 0.20; 0.85 0.35 0.05; 0.5 0.2 0.7];
    indices=nan(1,3); labels=cell(1,3);
    for k=1:3
        if ~isfield(studyFrequency,roles{k}), continue; end
        requested=studyFrequency.(roles{k});
        if ~isscalar(requested) || ~isfinite(requested) || requested<=0, continue; end
        [~,index]=min(abs(log(f/requested)));
        indices(k)=index;
        labels{k}=sprintf('f%s = %s',roles{k},formatHz(f(index)));
        if abs(f(index)/requested-1)>1e-6
            labels{k}=sprintf('%s (requested %s)',labels{k},formatHz(requested));
        end
        args={'Marker',markers{k},'MarkerSize',8,'LineStyle','none', ...
            'Color',colors(k,:),'MarkerFaceColor',colors(k,:), ...
            'Tag',['BiocadFrequency_' roles{k}],'DisplayName',labels{k}};
        plot(axesList{1},f(index),magnitude(index),args{:});
        plot(axesList{2},f(index),phase(index),args{:});
        plot(axesList{3},real(Z(index)),-imag(Z(index)),args{:});
    end
    % Combine coincident selections so a sparse sweep still has readable text.
    for index=unique(indices(isfinite(indices)))
        text(axesList{3},real(Z(index)),-imag(Z(index)), ...
            ['  ' strjoin(labels(indices==index),newline)], ...
            'Interpreter','none','VerticalAlignment','bottom','FontSize',10, ...
            'Tag','BiocadFrequencyLabel','HandleVisibility','off');
    end
    for k=1:3
        hold(axesList{k},'off');
        legend(axesList{k},'show','Location','best','Interpreter','none');
    end
end

function value=formatHz(f)
    if f>=1e9
        scale=1e9; unit='GHz';
    elseif f>=1e6
        scale=1e6; unit='MHz';
    elseif f>=1e3
        scale=1e3; unit='kHz';
    else
        scale=1; unit='Hz';
    end
    value=sprintf('%.4g %s',f/scale,unit);
end
