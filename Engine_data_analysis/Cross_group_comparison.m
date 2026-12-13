%% SSA 7 - Cross-group comparison (Engines 1 and 2)
% Run External_data_analysis.m first. Nothing is written to the original project.
clear; clc;
root=fileparts(mfilename('fullpath')); outDir=fullfile(root,'Results');
file=fullfile(outDir,'All_Points.csv');
if ~isfile(file), error('Run External_data_analysis.m first.'); end
opts=detectImportOptions(file,'TextType','string');
opts=setvartype(opts,{'Group','Engine','Fuel','Selection','FDAQ','Reason'},'string');
opts=setvartype(opts,{'TargetIMEP','SetSOI','SOI_meas','IMEP_bar','eta','isFC','isCO2','CA50','pMax_bar','NOx','soot'},'double');
T=readtable(file,opts); T.Group=string(compose("%03d",str2double(string(T.Group))));
% CSV logical fields can be inferred as numeric or text; normalise explicitly.
T.PerformanceValid=asLogical(T.PerformanceValid);
T.Eligible=asLogical(T.Eligible);
T.CombustionValid=asLogical(T.CombustionValid);
actualSOITol=0.6; % proposed matching tolerance [deg CA]; not a validity threshold
actualIMEPTol=0.1; % proposed pairwise matching tolerance [bar]
% Both engines are treated as comparable, while fuel, load and measured
% conditions must still match. Keep the actual engine label in outputs.
% Retain all own reference settings, including failed runs, for the gap check.
O=T(T.Group=="003" & T.Eligible,:);
E=T(T.Group~="003" & T.PerformanceValid,:);
% Provisional data are retained separately, not used in final comparisons.
E.ReviewStatus=repmat("Pending confirmation",height(E),1);
E.ReviewStatus(E.Eligible)="Eligible for review";
writetable(E(E.Eligible,:),fullfile(outDir,'External_valid_candidates.csv'));
writetable(T(strcmpi(T.Selection,'Provisional'),:),fullfile(outDir,'Provisional_points.csv'));
if isempty(O), warning('No raw Group 003 reference points. Run first script with 003 included.'); end

%% 1. Direct comparisons: same fuel, same set load and measured conditions
C=table('Size',[0 18], 'VariableTypes',{'string','double','double','string','string','string','double','double','double','double','double','double','double','double','double','string','string','string'}, 'VariableNames',{'Fuel','TargetIMEP','ReferenceSetSOI','Group','ReferenceFDAQ','ExternalFDAQ','ExternalSetSOI','DeltaActualSOI_deg','DeltaActualIMEP_bar','OurEfficiency_pct','ExternalEfficiency_pct','DeltaEfficiency_pp','DeltaISFC_pct','DeltaISCO2_pct','DeltaCA50_deg','ReviewStatus','ReferenceEngine','ExternalEngine'});
for i=1:height(O)
    if ~O.PerformanceValid(i), continue; end
    idx=find(E.Eligible & E.Fuel==O.Fuel(i) & abs(E.TargetIMEP-O.TargetIMEP(i))<1e-8 & abs(E.SOI_meas-O.SOI_meas(i))<=actualSOITol & abs(E.IMEP_bar-O.IMEP_bar(i))<=actualIMEPTol);
    for k=idx'
        C(end+1,:)={O.Fuel(i),O.TargetIMEP(i),O.SetSOI(i),E.Group(k),O.FDAQ(i),E.FDAQ(k),E.SetSOI(k),E.SOI_meas(k)-O.SOI_meas(i),E.IMEP_bar(k)-O.IMEP_bar(i),O.eta(i),E.eta(k),E.eta(k)-O.eta(i),100*(E.isFC(k)-O.isFC(i))/O.isFC(i),100*(E.isCO2(k)-O.isCO2(i))/O.isCO2(i),E.CA50(k)-O.CA50(i),E.ReviewStatus(k),O.Engine(i),E.Engine(k)};
    end
end
writetable(C,fullfile(outDir,'Matched_comparison.csv'));

%% 2. Missing/invalid reference settings and possible replacements
% Same nominal set SOI = exact candidate. Adjacent settings can extend the
% SOI sweep, but must NOT be relabelled as the missing setting.
G=table('Size',[0 13], 'VariableTypes',{'string','double','double','string','string','double','double','double','double','string','string','string','string'}, 'VariableNames',{'Fuel','TargetIMEP','MissingSetSOI','GapReason','Group','ExternalSetSOI','ActualSOI','ActualIMEP','Efficiency_pct','MatchType','ReviewStatus','ExternalFDAQ','ExternalEngine'});
S=table('Size',[0 8], 'VariableTypes',{'string','double','double','string','double','double','double','double'}, 'VariableNames',{'Fuel','TargetIMEP','SetSOI','GapReason','EligibleExactCandidates','PendingExactCandidates','NearbyCandidates','PendingNearbyCandidates'});
for f=unique(O.Fuel)'
    for L=[1.5 3 4.5]
        for soi=[14 16 18 20]
            r=O(O.Fuel==f & abs(O.TargetIMEP-L)<1e-8 & abs(O.SetSOI-soi)<1e-8,:);
            if any(r.PerformanceValid), continue; end
            reason="Missing"; if ~isempty(r), reason="Invalid in Group 003"; end
            idx=find(E.Fuel==f & abs(E.TargetIMEP-L)<1e-8 & abs(E.SetSOI-soi)<=2);
            exact=abs(E.SetSOI(idx)-soi)<1e-8;
            S(end+1,:)={f,L,soi,reason,sum(exact & E.Eligible(idx)),sum(exact & ~E.Eligible(idx)),sum(~exact & E.Eligible(idx)),sum(~exact & ~E.Eligible(idx))};
            for k=idx'
                kind="Nearby SOI - not an exact replacement";
                if abs(E.SetSOI(k)-soi)<1e-8, kind="Exact nominal SOI candidate"; end
                G(end+1,:)={f,L,soi,reason,E.Group(k),E.SetSOI(k),E.SOI_meas(k),E.IMEP_bar(k),E.eta(k),kind,E.ReviewStatus(k),E.FDAQ(k),E.Engine(k)};
            end
        end
    end
end
writetable(G(G.ReviewStatus=="Eligible for review",:),fullfile(outDir,'Gap_candidates.csv'));
writetable(G(G.ReviewStatus=="Pending confirmation",:),fullfile(outDir,'Gap_candidates_pending.csv'));
writetable(S,fullfile(outDir,'Gap_summary.csv'));

%% 3. Combined candidate dataset (NOT automatically accepted)
V=T(T.Eligible & T.PerformanceValid,:);
V.FinalDecision=repmat("Review",height(V),1);
V.FinalDecision(V.Group=="003")="Own valid point - review";
writetable(V,fullfile(outDir,'Combined_candidate_dataset.csv'));
% The old Group 003 CSV is provided as a separate reference, not silently
% merged: its Engine 2 label for OME25 conflicts with the report's Engine 1.
% The uploaded raw own data only include OME12.5.

%% 4. Comparison plots by fuel and load (actual SOI on horizontal axis)
figDir=fullfile(outDir,'Plots'); if ~isfolder(figDir), mkdir(figDir); end
% Only eligible and valid points are used in comparison plots.
Tplot=V;
metrics={'eta','Indicated efficiency [%]';'isFC','ISFC [g/kWh]';'isCO2','ISCO2 [g/kWh]';'CA50','CA50 [deg aTDC]';'pMax_bar','Peak pressure [bar]';'NOx','ISNOx [g/kWh] - review required';'soot','Soot [g/kWh] - review required'};
for f=unique(Tplot.Fuel)'
    if f=="Unknown", continue; end
    for L=unique(Tplot.TargetIMEP(Tplot.Fuel==f & isfinite(Tplot.TargetIMEP)))'
        P=Tplot(Tplot.Fuel==f & abs(Tplot.TargetIMEP-L)<1e-8,:);
        if isempty(P), continue; end
        for m=1:size(metrics,1)
            metric=metrics{m,1};
            if ~any(isfinite(P.(metric))), continue; end
            fig=figure('Visible','off','Color','w'); ax=axes(fig); hold(ax,'on'); grid(ax,'on');
            for g=unique(P.Group)'
                Q=P(P.Group==g & P.PerformanceValid & isfinite(P.(metric)) & isfinite(P.SOI_meas),:);
                if isempty(Q), continue; end
                mark='o'; lbl="Group "+g+" (E"+strjoin(unique(Q.Engine),"/")+")";
                if g=="003", mark='s'; lbl=lbl+" (ours)"; elseif all(Q.Engine=="2"), mark='^'; end
                scatter(ax,Q.SOI_meas,Q.(metric),40,mark,'DisplayName',lbl);
            end
            % Invalid nominal settings are in Gap_summary; not plotted at
            % false actual angles or used as if they were valid data.
            if isempty(ax.Children), close(fig); continue; end
            xlabel(ax,'Actual SOI [deg CA bTDC]'); ylabel(ax,metrics{m,2});
            title(ax,sprintf('%s | target IMEP %.2f bar',f,L)); legend(ax,'Location','bestoutside');
            exportgraphics(fig,fullfile(figDir,sprintf('%s_L%g_%s.png',f,L,metric)),'Resolution',180); close(fig);
        end
    end
end
fprintf('Done: %d matched comparisons, %d gap candidates, %d eligible points for review.\n',height(C),sum(G.ReviewStatus=="Eligible for review"),height(V));

function b=asLogical(x)
    if islogical(x), b=x; elseif isnumeric(x), b=x==1; else, b=ismember(lower(string(x)),["true","1"]); end
end
