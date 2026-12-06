%% Info
% 4CBLB10 Group 3 - Fuel comparison
%
% Compares the valid test points of all four fuels.
% B7 and OME 12.5% were tested on engine 1, HVO and OME 25% on engine 2,
% so fuels should only be compared directly within the same engine.
%
% Input: Data/combined_valid_points.csv
% (B7, HVO, OME 12.5 from Krishna's SSA5, OME 25 from Data_analysis_combined.m)
%
% Figures (saved as PNG in Data)
%   1. Indicated efficiency vs isNOx at 3.0 bar
%   2. Soot at SOI 14 per engine
%   3. isNOx and soot vs SOI at 3.0 bar
%% init
clear; clc; close all;
scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir), scriptDir = pwd; end
figDir = fullfile(scriptDir,'Data');

T = readtable(fullfile(figDir,'combined_valid_points.csv'));
T.fuel = string(T.fuel);

fuels  = ["B7","OME12.5","HVO","OME25"];
engine = [1 1 2 2];
col    = [0.145 0.490 0.878; 0.957 0.447 0.188; 0 0.722 0.580; 0.949 0.651 0];
lineSt = {'-o','-o','--s','--s'};
names  = fuels + " (engine " + string(engine) + ")";
figPos = [0.5 0.5 8 3.8];   % same size for all figures [inch]

%% 1. Indicated efficiency vs isNOx at 3.0 bar
f1 = figure('Units','inches','Position',figPos);
t1 = tiledlayout(f1,1,1,'Padding','compact');
ax = nexttile(t1); hold(ax,'on')
for f = 1:numel(fuels)
    d = sortrows(T(T.fuel == fuels(f) & T.load == 3.0,:),'SOI');
    plot(ax, d.NOx, d.eta, lineSt{f}, 'Color', col(f,:), ...
        'MarkerFaceColor', col(f,:), 'LineWidth', 1.5, 'MarkerSize', 7);
    text(ax, d.NOx+0.08, d.eta+0.25, string(d.SOI), 'FontSize', 10);
end
hold(ax,'off'); grid(ax,'on')
xlabel(ax,'isNOx [g/kWh]'); ylabel(ax,'Indicated efficiency [%]');
lgd = legend(ax, names, 'Orientation','horizontal', 'NumColumns', 4);
lgd.Layout.Tile = 'south';
title(t1,'Efficiency vs NOx at 3.0 bar IMEP (labels = SOI [deg bTDC])');

%% 2. Soot at SOI 14 per engine
f2 = figure('Units','inches','Position',figPos);
t2 = tiledlayout(f2,1,2,'Padding','compact');
pairs = {[1 2], [3 4]};
loads = [1.5 3.0 4.5];
for e = 1:2
    ax = nexttile(t2);
    p = pairs{e};
    Lok = [];
    for L = loads
        if all(arrayfun(@(f) any(T.fuel == fuels(f) & T.load == L & T.SOI == 14), p))
            Lok(end+1) = L; %#ok<AGROW>
        end
    end
    S = zeros(numel(Lok), 2);
    for i = 1:numel(Lok)
        for j = 1:2
            S(i,j) = T.soot(T.fuel == fuels(p(j)) & T.load == Lok(i) & T.SOI == 14);
        end
    end
    b = bar(ax, S);
    for j = 1:2, b(j).FaceColor = col(p(j),:); end
    set(ax,'XTickLabel', compose('%.1f bar', Lok));
    ylabel(ax,'isSoot [g/kWh]'); grid(ax,'on')
    title(ax, sprintf('Engine %d', e));
    legend(ax, fuels(p), 'Location', 'southoutside', 'Orientation', 'horizontal');
end
title(t2,'Soot at SOI 14 deg bTDC');

%% 3. isNOx and soot vs SOI at 3.0 bar
f3 = figure('Units','inches','Position',figPos);
t3 = tiledlayout(f3,1,2,'Padding','compact');
yVar = {'NOx','soot'}; yLab = {'isNOx [g/kWh]','isSoot [g/kWh]'};
for q = 1:2
    ax = nexttile(t3); hold(ax,'on')
    for f = 1:numel(fuels)
        d = sortrows(T(T.fuel == fuels(f) & T.load == 3.0,:),'SOI');
        plot(ax, d.SOI, d.(yVar{q}), lineSt{f}, 'Color', col(f,:), ...
            'MarkerFaceColor', col(f,:), 'LineWidth', 1.5, 'MarkerSize', 7);
    end
    hold(ax,'off'); grid(ax,'on')
    xlabel(ax,'SOI [deg bTDC]'); ylabel(ax,yLab{q});
    xlim(ax,[13.5 20.5]); xticks(ax,14:2:20);
end
lgd = legend(ax, names, 'Orientation','horizontal', 'NumColumns', 4);
lgd.Layout.Tile = 'south';
title(t3,'NOx and soot vs SOI at 3.0 bar IMEP');

%% Save figures
figs  = [f1 f2 f3];
files = {'fig1_eta_vs_NOx.png','fig2_soot.png','fig3_NOx_soot_SOI.png'};
for k = 1:3
    set(findall(figs(k),'Type','axes'),'FontSize',12);
    set(findall(figs(k),'Type','legend'),'FontSize',11);
    exportgraphics(figs(k), fullfile(figDir,files{k}), 'Resolution', 200);
end
