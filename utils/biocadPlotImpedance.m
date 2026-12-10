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
    % Frequency annotations use one deliberately quiet visual language on all
    % three plots: a small black dot, a thin leader and a nearby label.
    directions=[1 1; 1 -1; -1 1];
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
    end
    % Draw one label when several requested frequencies resolve to the same
    % sampled point, while retaining one black marker for each requested role.
    for k=1:3
        if ~isfinite(indices(k)), continue; end
        index=indices(k);
        duplicate=k>1 && any(indices(1:k-1)==index);
        addFrequencyAnnotation(axesList{1},f(index),magnitude(index),labels{k}, ...
            directions(k,:),['BiocadFrequency_' roles{k}],~duplicate);
        addFrequencyAnnotation(axesList{2},f(index),phase(index),labels{k}, ...
            directions(k,:),['BiocadFrequency_' roles{k}],~duplicate);
        addFrequencyAnnotation(axesList{3},real(Z(index)),-imag(Z(index)),labels{k}, ...
            directions(k,:),['BiocadFrequency_' roles{k}],~duplicate);
    end
    for k=1:3
        hold(axesList{k},'off');
        legend(axesList{k},'show','Location','best','Interpreter','none');
    end
end

function addFrequencyAnnotation(ax,x,y,label,direction,tag,drawLabel)
% Draw a compact black dot + leader line + text annotation without adding a
% separate entry to the axes legend.
    xLimits=xlim(ax); yLimits=ylim(ax);
    xSpan=diff(xLimits); ySpan=diff(yLimits);
    if ~isfinite(xSpan) || xSpan<=0, xSpan=max(abs(x),1); end
    if ~isfinite(ySpan) || ySpan<=0, ySpan=max(abs(y),1); end

    if strcmp(ax.XScale,'log')
        % Use a generous horizontal offset on logarithmic Bode axes so the
        % label does not sit directly on top of the response curve.
        anchorX=x*10^(0.08*direction(1));
    else
        anchorX=x+0.08*xSpan*direction(1);
    end
    anchorY=y+0.10*ySpan*direction(2);

    plot(ax,x,y,'k.','MarkerSize',13,'HandleVisibility','off','Tag',tag);
    if ~drawLabel
        xlim(ax,xLimits); ylim(ax,yLimits);
        return;
    end
    line(ax,[x anchorX],[y anchorY],'Color','k','LineWidth',0.65, ...
        'HandleVisibility','off','Tag','BiocadFrequencyLeader');
    text(ax,anchorX,anchorY,[' ' label ' '], ...
        'Color','k','FontSize',9,'Interpreter','none', ...
        'BackgroundColor','w','Margin',2,'EdgeColor',[0.75 0.75 0.75], ...
        'HorizontalAlignment',ternary(direction(1)>0,'left','right'), ...
        'VerticalAlignment',ternary(direction(2)>0,'bottom','top'), ...
        'HandleVisibility','off','Tag','BiocadFrequencyLabel');
    % Keep annotations outside the data range calculation: only the plotted
    % response should determine the axes limits.
    xlim(ax,xLimits); ylim(ax,yLimits);
end

function result=ternary(condition,whenTrue,whenFalse)
    if condition, result=whenTrue; else, result=whenFalse; end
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
