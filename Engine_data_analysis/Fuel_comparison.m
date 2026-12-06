%% Info
% 4CBLB10 Group 3 - Fuel comparison
%
% Compares all four fuels using the results of Data_analysis_combined.m.
% Run Data_analysis_combined.m once for every fuel first, so that every
% Data/Test* folder has Results_AllPoints.csv and Results_AllPoints.mat.
%
% B7 and OME 12.5% were tested on engine 1, HVO and OME 25% on engine 2,
% so fuels should only be compared directly within the same engine.
%
% A point is valid when:
%   - Flag = 0 (IMEP within 0.1 bar of the set load, n between 1.25 and 1.35)
%   - COV of IMEP <= 6 % (stable combustion)
%   - measured SOI within 1 deg of the set SOI (injector followed the setting)
%   - it is not in the manual exclusion list below
%
% Output (in Data)
%   combined_valid_points.csv  all points of all fuels, with Valid and Reason
%   best_SOI.csv               best SOI per fuel and load
%   fig1_eta_vs_NOx.png        indicated efficiency vs isNOx at 3.0 bar
%   fig2_soot.png              soot at SOI 14 per engine
%   fig3_NOx_soot_SOI.png      isNOx and soot vs SOI at 3.0 bar
%   fig4_aROHR.png             aROHR of all fuels at 3.0 bar, SOI 14
%% init
clear; clc; close all;
scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir), scriptDir = pwd; end
figDir = fullfile(scriptDir,'Data');

fuels   = ["B7","OME12.5","HVO","OME25"];
folders = ["Test1_B7","Test3_OME12_5","Test2_HVO","Test4_OME25"];
engine  = [1 1 2 2];
col     = [0.145 0.490 0.878; 0.957 0.447 0.188; 0 0.722 0.580; 0.949 0.651 0];
lineSt  = {'-o','-o','--s','--s'};
names   = fuels + " (engine " + string(engine) + ")";
figPos  = [0.5 0.5 8 3.8];   % same size for all figures [inch]

maxCOV  = 6;     % max COV of IMEP [%]
maxdSOI = 1;     % max difference measured - set SOI [deg]
% manual exclusions: fuel, load, SOI, reason
manualOut = {"OME12.5", 3.0, 18, "analyser not settled (emissions unreliable)";
             "HVO",     1.5, 20, "fuel flow not stable (efficiency 35 to 20% at the same load)"};

%% Load results of all fuels
T = table(); RR = cell(1,numel(fuels));
for f = 1:numel(fuels)
    d = readtable(fullfile(figDir, folders(f), 'Results_AllPoints.csv'));
    S = load(fullfile(figDir, folders(f), 'Results_AllPoints.mat'), 'R');
    RR{f} = S.R;
    n = height(d);
    t = table(repmat(fuels(f),n,1), repmat(engine(f),n,1), d.load, d.SOI, d.SOI_meas, ...
        d.IMEP_bar, d.COV_IMEP, d.n_comp, d.eta*100, d.isFC, d.isCO2, d.isNOx, d.isSoot, ...
        d.CA50, d.pMax_bar, d.Flag, 'VariableNames', {'fuel','engine','load','SOI','SOI_meas', ...
        'IMEP_bar','COV_IMEP','n_comp','eta','isFC','isCO2','NOx','soot','CA50','pMax_bar','Flag'});
    T = [T; t]; %#ok<AGROW>
end

%% Validity
T.Valid  = true(height(T),1);
T.Reason = strings(height(T),1);
for i = 1:height(T)
    r = "";
    if T.Flag(i) == 1, r = r + "IMEP off set load; "; end
    if T.Flag(i) == 2, r = r + "compression exponent out of range; "; end
    if T.COV_IMEP(i) > maxCOV, r = r + "unstable (COV IMEP > 6%); "; end
    if abs(T.SOI_meas(i) - T.SOI(i)) > maxdSOI, r = r + "injector did not follow SOI; "; end
    if ~isfinite(T.eta(i)) || ~isfinite(T.NOx(i)), r = r + "missing data; "; end
    for m = 1:size(manualOut,1)
        if T.fuel(i) == manualOut{m,1} && T.load(i) == manualOut{m,2} && T.SOI(i) == manualOut{m,3}
            r = r + manualOut{m,4} + "; ";
        end
    end
    T.Reason(i) = strip(r);
    T.Valid(i)  = (r == "");
end
writetable(T, fullfile(figDir,'combined_valid_points.csv'));
V = T(T.Valid,:);
fprintf('Valid points: %d of %d\n', height(V), height(T));
disp(T(~T.Valid, {'fuel','load','SOI','Reason'}));

%% Best SOI per fuel and load
% highest efficiency with NOx not above B7 at SOI 14 (same load)
B = table();
for f = 1:numel(fuels)
    for L = [1.5 3.0 4.5]
        d = V(V.fuel == fuels(f) & V.load == L,:);
        if isempty(d), continue; end
        ref = V.NOx(V.fuel == "B7" & V.load == L & V.SOI == 14);
        if ~isempty(ref), d2 = d(d.NOx <= ref,:); else, d2 = d; end
        if isempty(d2), d2 = d; end
        [~,i] = max(d2.eta);
        B = [B; d2(i,{'fuel','engine','load','SOI','eta','NOx','soot','CA50','pMax_bar'})]; %#ok<AGROW>
    end
end
writetable(B, fullfile(figDir,'best_SOI.csv'));
disp(B);

%% 1. Indicated efficiency vs isNOx at 3.0 bar
f1 = figure('Units','inches','Position',figPos);
t1 = tiledlayout(f1,1,1,'Padding','compact');
ax = nexttile(t1); hold(ax,'on')
for f = 1:numel(fuels)
    d = sortrows(V(V.fuel == fuels(f) & V.load == 3.0,:),'SOI');
    plot(ax, d.NOx, d.eta, lineSt{f}, 'Color', col(f,:), ...
        'MarkerFaceColor', col(f,:), 'LineWidth', 1.5, 'MarkerSize', 7);
    text(ax, d.NOx+0.08, d.eta+0.25, string(d.SOI), 'FontSize', 10);
end
hold(ax,'off'); grid(ax,'on')
xlabel(ax,'isNOx [g/kWh]'); ylabel(ax,'Indicated efficiency [%]');
lgd = legend(ax, names, 'Orientation','horizontal', 'NumColumns', 4);
lgd.Layout.Tile = 'south';

%% 2. Soot at SOI 14 per engine
f2 = figure('Units','inches','Position',figPos);
t2 = tiledlayout(f2,1,2,'Padding','compact');
pairs = {[1 2], [3 4]};
for e = 1:2
    ax = nexttile(t2);
    p = pairs{e};
    Lok = [];
    for L = [1.5 3.0 4.5]
        if all(arrayfun(@(f) any(V.fuel == fuels(f) & V.load == L & V.SOI == 14), p))
            Lok(end+1) = L; %#ok<AGROW>
        end
    end
    S = zeros(numel(Lok), 2);
    for i = 1:numel(Lok)
        for j = 1:2
            S(i,j) = V.soot(V.fuel == fuels(p(j)) & V.load == Lok(i) & V.SOI == 14);
        end
    end
    b = bar(ax, S);
    for j = 1:2, b(j).FaceColor = col(p(j),:); end
    set(ax,'XTickLabel', compose('%.1f bar', Lok));
    ylabel(ax,'isSoot [g/kWh]'); grid(ax,'on')
    title(ax, sprintf('Engine %d', e));
    legend(ax, fuels(p), 'Location', 'southoutside', 'Orientation', 'horizontal');
end

%% 3. isNOx and soot vs SOI at 3.0 bar
f3 = figure('Units','inches','Position',figPos);
t3 = tiledlayout(f3,1,2,'Padding','compact');
yVar = {'NOx','soot'}; yLab = {'isNOx [g/kWh]','isSoot [g/kWh]'};
for q = 1:2
    ax = nexttile(t3); hold(ax,'on')
    for f = 1:numel(fuels)
        d = sortrows(V(V.fuel == fuels(f) & V.load == 3.0,:),'SOI');
        plot(ax, d.SOI, d.(yVar{q}), lineSt{f}, 'Color', col(f,:), ...
            'MarkerFaceColor', col(f,:), 'LineWidth', 1.5, 'MarkerSize', 7);
    end
    hold(ax,'off'); grid(ax,'on')
    xlabel(ax,'SOI [deg bTDC]'); ylabel(ax,yLab{q});
    xlim(ax,[13.5 20.5]); xticks(ax,14:2:20);
end
lgd = legend(ax, names, 'Orientation','horizontal', 'NumColumns', 4);
lgd.Layout.Tile = 'south';

%% 4. aROHR of all fuels at 3.0 bar, SOI 14
f4 = figure('Units','inches','Position',figPos);
t4 = tiledlayout(f4,1,1,'Padding','compact');
ax = nexttile(t4); hold(ax,'on')
for f = 1:numel(fuels)
    R = RR{f};
    k = find([R.load] == 3.0 & [R.SOI] == 14, 1);
    plot(ax, R(k).CC.Ca, R(k).CC.aROHR, lineSt{f}(1:end-1), 'Color', col(f,:), 'LineWidth', 1.8);
end
hold(ax,'off'); grid(ax,'on')
xlim(ax,[-20 50]);
xlabel(ax,'Crank angle [deg aTDC]'); ylabel(ax,'aROHR [J/deg]');
lgd = legend(ax, names, 'Orientation','horizontal', 'NumColumns', 4);
lgd.Layout.Tile = 'south';

%% Save figures
figs  = [f1 f2 f3 f4];
files = {'fig1_eta_vs_NOx.png','fig2_soot.png','fig3_NOx_soot_SOI.png','fig4_aROHR.png'};
for k = 1:numel(figs)
    set(findall(figs(k),'Type','axes'),'FontSize',12);
    set(findall(figs(k),'Type','legend'),'FontSize',11);
    exportgraphics(figs(k), fullfile(figDir,files{k}), 'Resolution', 200);
end
