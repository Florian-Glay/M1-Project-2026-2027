function biocadClearStudyResults(app)
% Clear every result, including maps not produced by the next study.
    tabs = {app.SPICETab, app.FEMTab, app.ANATab};
    if isprop(app, 'MainTabGroup')
        comparison = findall(app.MainTabGroup, 'Type', 'uitab', ...
            'Tag', 'BiocadComparisonTab');
        if ~isempty(comparison)
            tabs{end+1} = comparison(1);
        end
    end
    for t = 1:numel(tabs)
        axesList = findall(tabs{t}, 'Type', 'axes');
        for k = 1:numel(axesList)
            ax = axesList(k);
            delete(findall(ax, 'Tag', 'BiocadFrequencyLabel'));
            cla(ax);
            legend(ax, 'off');
            colorbar(ax, 'off');
            title(ax, '');
            text(ax, 0.5, 0.5, 'No result for the current study', ...
                'Units', 'normalized', 'HorizontalAlignment', 'center');
            ax.XLimMode = 'auto';
            ax.YLimMode = 'auto';
            ax.ZLimMode = 'auto';
            ax.CLimMode = 'auto';
            ax.NextPlot = 'replace';
        end
    end
end
