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
    magnitude=abs(Z); phase=angle(Z)*180/pi;   % |Z| in ohm (log axis)
    axesList={app.(['UIAxesMagnitude_Bode_' method]), ...
        app.(['UIAxesPhase_Bode_' method]),app.(['UIAxes_Nyquist_' method])};
    for k=1:3
        cla(axesList{k}); legend(axesList{k},'off');
        axesList{k}.NextPlot='replace';
    end
    loglog(axesList{1},f,magnitude,'LineWidth',1.4,'DisplayName',method);
    semilogx(axesList{2},f,phase,'LineWidth',1.4,'DisplayName',method);
    plot(axesList{3},real(Z),-imag(Z),'LineWidth',1.4,'DisplayName',method);
    title(axesList{1},[method ' - Impedance magnitude']);
    title(axesList{2},[method ' - Impedance phase']);
    title(axesList{3},[method ' - Nyquist']);
    xlabel(axesList{1},'Frequency (Hz)'); ylabel(axesList{1},'|Z| (\Omega)');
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
    cutoffFrequencies = estimateCutoffFrequencies(f,Z);
    cutoffDirections = [1 -1; -1 1; 1 1; -1 -1];
    for k=1:numel(cutoffFrequencies)
        cutoff = cutoffFrequencies(k);
        [~,index] = min(abs(log(f/cutoff)));
        suffix = '';
        if numel(cutoffFrequencies)>1, suffix=sprintf('%d',k); end
        label = sprintf('fc%s = %s',suffix,formatHz(cutoff));
        direction = cutoffDirections(mod(k-1,size(cutoffDirections,1))+1,:);
        addFrequencyAnnotation(axesList{1},f(index),magnitude(index),label, ...
            direction,['BiocadCutoff_' method '_mag_' num2str(k)],true);
        addFrequencyAnnotation(axesList{2},f(index),phase(index),label, ...
            direction,['BiocadCutoff_' method '_phase_' num2str(k)],true);
        addFrequencyAnnotation(axesList{3},real(Z(index)),-imag(Z(index)),label, ...
            direction,['BiocadCutoff_' method '_nyquist_' num2str(k)],true);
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
    if strcmp(ax.YScale,'log') && y>0 && all(yLimits>0)
        % Same vertical offset as on a linear axis, in decades.
        anchorY=y*10^(0.10*log10(yLimits(2)/yLimits(1))*direction(2));
    else
        anchorY=y+0.10*ySpan*direction(2);
    end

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

function cutoffs=estimateCutoffFrequencies(f,Z)
% Estimate one or more transition frequencies from phase/magnitude slopes.
    f=f(:); Z=Z(:);
    valid=isfinite(f) & f>0 & isfinite(Z);
    f=f(valid); Z=Z(valid);
    cutoffs=[];
    if numel(f)<5, return; end
    [f,order]=sort(f); Z=Z(order);
    x=log10(f); candidates=zeros(0,2);
    phase=unwrap(angle(Z))*180/pi;
    if max(phase)-min(phase)>=20
        candidates=[candidates; localPeaks(x,abs(diff(phase)./diff(x)),2)]; %#ok<AGROW>
    end
    magnitude=20*log10(abs(Z));
    if max(magnitude)-min(magnitude)>=3
        candidates=[candidates; localPeaks(x,abs(diff(magnitude)./diff(x)),0.3)]; %#ok<AGROW>
    end
    if isempty(candidates), return; end
    [~,order]=sort(candidates(:,2),'descend'); selected=zeros(0,1);
    for k=order(:).'
        candidate=candidates(k,1);
        if isempty(selected) || all(abs(candidate-selected)>=0.18)
            selected(end+1,1)=candidate; %#ok<AGROW>
        end
    end
    cutoffs=sort(10.^selected).';
    cutoffs=cutoffs(cutoffs>f(1) & cutoffs<f(end));
end

function peaks=localPeaks(x,slope,minimumStrength)
    peaks=zeros(0,2);
    if numel(slope)<3, return; end
    smoothSlope=conv(slope,ones(3,1)/3,'same');
    threshold=max(minimumStrength,0.15*max(smoothSlope));
    isPeak=smoothSlope(2:end-1)>=smoothSlope(1:end-2) & ...
        smoothSlope(2:end-1)>=smoothSlope(3:end) & ...
        smoothSlope(2:end-1)>=threshold;
    indices=find(isPeak)+1;
    for k=1:numel(indices)
        i=indices(k);
        peaks(end+1,:)=[0.5*(x(i)+x(i+1)),smoothSlope(i)]; %#ok<AGROW>
    end
end
