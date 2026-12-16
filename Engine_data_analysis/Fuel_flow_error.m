%% Info
% 4CBLB10 Group 3 - Fuel flow error
%
% Error of the mean fuel flow and what it does to the efficiency.
% Run Data_analysis_combined.m for all four fuels first.

clear; clc; close all;
scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir), scriptDir = pwd; end
dataDir = fullfile(scriptDir,'Data');

fuels   = {'B7','OME12.5','HVO','OME25'};
folders = {'Test1_B7','Test3_OME12_5','Test2_HVO','Test4_OME25'};
eWtW    = [92.1 85.4 10.8 78.0];   % g CO2eq/MJ, report 3.1 (diesel, e-OME blends, POME HVO)
col     = [0.145 0.490 0.878; 0.957 0.447 0.188; 0 0.722 0.580; 0.949 0.651 0];
nSkip   = 20;                      % same as Data_analysis_combined.m
uGroups = 4.2;                     % spread between groups, OME25 at 3.0 bar [%]

%% Error per point
fid = fopen(fullfile(dataDir,'fuel_flow_error.csv'),'w');
fprintf(fid,'fuel,load,SOI,SOI_meas,valid,fuelflow_g_s,scatter_pct,nEff,uFuel_pct,uIMEP_pct,eta,dEta,dEta_total,isCO2,disCO2\n');

for f = 1:4
    S = load(fullfile(dataDir,folders{f},'Results_AllPoints.mat'),'R');
    R = S.R;
    for k = 1:numel(R)
        file = dir(fullfile(dataDir,folders{f},sprintf('*_%07d_*sdaq.txt',R(k).run)));
        d  = load(fullfile(dataDir,folders{f},file.name));
        mf = d(nSkip+1:end,1);     % fuel flow [g/s]
        n  = numel(mf);
        x  = mf - mean(mf);

        % samples next to each other are not independent, so use the
        % autocorrelation to get the effective number of samples
        rhoSum = 0;
        for lag = 1:n-1
            rho = sum(x(1:end-lag).*x(1+lag:end))/sum(x.^2);
            if rho < 0, break; end
            rhoSum = rhoSum + rho;
        end
        nEff = n/(1 + 2*rhoSum);

        scatter = std(mf)/mean(mf)*100;              % [%]
        uFuel   = scatter/sqrt(nEff);                % [%]
        uIMEP   = R(k).COV_IMEP/sqrt(R(k).Ncycles);  % [%]
        u       = sqrt(uFuel^2 + uIMEP^2);           % [%]

        % same rules as Fuel_comparison.m, HVO at 1.5 bar was not stable
        valid = R(k).Flag == 0 && R(k).COV_IMEP <= 6 && abs(R(k).SOI_meas-R(k).SOI) <= 1 ...
            && ~(strcmp(fuels{f},'HVO') && R(k).load == 1.5);

        % 95% errors (factor 2)
        E(f).load(k)  = R(k).load;
        E(f).SOI(k)   = R(k).SOI;
        E(f).SOIm(k)  = R(k).SOI_meas;
        E(f).valid(k) = valid;
        E(f).uFuel(k) = uFuel;
        E(f).eta(k)   = R(k).eta*100;
        E(f).dEta(k)  = 2*u/100*E(f).eta(k);
        E(f).dTot(k)  = 2*sqrt(u^2 + uGroups^2)/100*E(f).eta(k);
        E(f).mf{k}    = mf/mean(mf)*100 - 100;

        fprintf(fid,'%s,%.1f,%d,%.1f,%d,%.4f,%.2f,%.1f,%.2f,%.2f,%.2f,%.2f,%.2f,%.0f,%.0f\n', ...
            fuels{f},R(k).load,R(k).SOI,R(k).SOI_meas,valid,mean(mf),scatter,nEff,uFuel,uIMEP, ...
            E(f).eta(k),E(f).dEta(k),E(f).dTot(k),R(k).isCO2,2*u/100*R(k).isCO2);
    end
end
fclose(fid);

%% Check: OME12.5 points where the injector stayed at 13.2 deg are repeats
for L = [3.0 4.5]
    k = E(2).load == L & E(2).SOIm == 13.2;
    fprintf('%.1f bar, %d repeats: measured spread %.2f%%, calculated %.2f%%\n', ...
        L,sum(k),std(E(2).eta(k))/mean(E(2).eta(k))*100,mean(E(2).uFuel(k)));
end

%% Efficiency and WtW per kWh at 3.0 bar, SOI 14
for f = 1:4
    k = find(E(f).load == 3.0 & E(f).SOI == 14);
    wtw = 3.6*eWtW(f)/(E(f).eta(k)/100);
    fprintf('%-8s eta %.1f +- %.1f (total %.1f) %%, WtW %.0f +- %.0f g/kWh\n', ...
        fuels{f},E(f).eta(k),E(f).dEta(k),E(f).dTot(k),wtw,wtw*E(f).dTot(k)/E(f).eta(k));
end

%% Figure 5: fuel flow signal
figure('Units','inches','Position',[1 1 8 4]);
subplot(1,2,1); hold on
for f = 1:4
    k = find(E(f).load == 3.0 & E(f).SOI == 14);
    plot(nSkip+1:nSkip+n,E(f).mf{k},'Color',col(f,:),'LineWidth',1.5);
end
hold off; grid on; box on; xlim([20 200]); ylim([-25 35]);
xlabel('Cycle [-]'); ylabel('Fuel flow, difference from mean [%]');
legend(fuels,'Location','northwest'); title('All fuels, 3.0 bar, SOI 14');

subplot(1,2,2); hold on
loads = [1.5 3.0 4.5]; shade = {'k-','b-','r-'};
for q = 1:3
    k = find(E(2).load == loads(q) & E(2).SOI == 14);
    plot(nSkip+1:nSkip+n,E(2).mf{k},shade{q},'LineWidth',1.5);
end
hold off; grid on; box on; xlim([20 200]); ylim([-25 35]);
xlabel('Cycle [-]');
legend('1.5 bar','3.0 bar','4.5 bar','Location','northwest'); title('OME 12.5%, SOI 14');
print(fullfile(dataDir,'fig5_fuel_flow.png'),'-dpng','-r200');

%% Figure 6: efficiency with error bars
figure('Units','inches','Position',[1 1 8 4]);
mark = {'-o','-o','--s','--s'};
for q = 1:3
    subplot(1,3,q); hold on
    for f = 1:4
        k = E(f).load == loads(q) & E(f).valid == 1;
        if ~any(k), continue; end
        % small shift in SOI so the error bars don't overlap
        h = errorbar(E(f).SOI(k)+0.12*(f-2.5),E(f).eta(k),E(f).dEta(k),mark{f});
        set(h,'Color',col(f,:),'MarkerFaceColor',col(f,:),'LineWidth',1.2);
    end
    hold off; grid on; box on; xlim([13 21]); ylim([26 48]);
    set(gca,'XTick',14:2:20);
    xlabel('SOI [deg bTDC]'); title(sprintf('%.1f bar',loads(q)));
end
subplot(1,3,1); ylabel('Indicated efficiency [%]');
subplot(1,3,2); legend(fuels,'Location','south');
print(fullfile(dataDir,'fig6_eta_error.png'),'-dpng','-r200');
