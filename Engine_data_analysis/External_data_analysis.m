%% SSA 7 - Batch analysis of external experimental data (Group 003)
% Based on Data_analysis_combined.m (9 Dec 2026). Original files unchanged.
% Run this file first. OperatingPoints.csv is the editable input manifest.
clear; clc;
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root,'Functions'),fullfile(root,'Nasa'));

%% Settings
zipDir = fullfile(root,'Input_Zips'); % place the original ZIPs here
rawDir = fullfile(root,'Raw_Data');
outDir = fullfile(root,'Results');
groups = ["ALL"]; % e.g. ["003","005"] or ["ALL"]
% Provisional datasets are analysed but not eligible for final comparison.
% Edit Engine/Selection in OperatingPoints.csv only after confirmation.
nSkip = 20; RPM = 1500; N = 3600; bar = 1e5;
if ~isfolder(rawDir), mkdir(rawDir); end
if ~isfolder(outDir), mkdir(outDir); end
file = fullfile(root,'OperatingPoints.csv');
opts = detectImportOptions(file,'TextType','string');
opts = setvartype(opts,{'Group','Engine','Fuel','Selection','Archive','FDAQ','SDAQ','EmissionSource','Remarks','HC_unit','EmissionMapping','EmissionNotes'},'string');
opts = setvartype(opts,{'TargetIMEP','SetSOI','CO2_volpct','NOx_ppm','FSN','AirflowOverride_g_s','CO_volpct','HC_reported','HC_ppm','O2_volpct'},'double');
M = readtable(file,opts);
M.Group = string(compose("%03d",str2double(string(M.Group))));
% Include both engines: the project treats Engine 1 and 2 as comparable.
% Keep the actual Engine label. Exclude only explicitly excluded runs.
M = M(~strcmpi(M.Selection,'Exclude'),:);
if ~any(groups=="ALL"), M = M(ismember(M.Group,groups),:); end
if isempty(M), error('No selected operating points. Check groups and manifest.'); end
for a = unique(M.Archive)'
    [~,stem] = fileparts(a); dest = fullfile(rawDir,stem);
    if ~isfolder(dest)
        z = fullfile(zipDir,a);
        if ~isfile(z), fprintf('Missing ZIP: %s\n',z); continue; end
        mkdir(dest); unzip(z,dest);
    end
    nested = dir(fullfile(dest,'**','*.zip'));
    for k=1:numel(nested)
        [~,stem2] = fileparts(nested(k).name);
        d = fullfile(nested(k).folder,stem2);
        if ~isfolder(d), mkdir(d); unzip(fullfile(nested(k).folder,nested(k).name),d); end
    end
end

%% Original geometry and thermodynamic functions
Cyl = struct('Bore',.104,'Stroke',.085,'CompressionRatio',21.5,'ConRod',.1365,'TDCangle',0);
Vd = pi/4*Cyl.Bore^2*Cyl.Stroke;
global Runiv; Runiv=8.314;
[SpS,~] = myload(fullfile(root,'Nasa','NasaThermalDatabase.mat'),{'Diesel','O2','N2','CO2','H2O'});
% Use exactly the fuel constants in the supplied MATLAB revision, not JEC.
% B7 43.1, HVO 44.1, OME12.5 39.6, OME25 36.2 MJ/kg.
T = M;
num = {'Ncycles','SOI_meas','SOI_error','IMEP_bar','IMEP_error','COV_IMEP','n_comp','Pi_W','FuelFlow_g_s','FuelFlow_CV_pct','Airflow_g_s','eta','isFC','isCO2','NOx','soot','CA10','CA50','CA90','pMax_bar','Qtot_frac'};
for j=1:numel(num), T.(num{j})=nan(height(T),1); end
T.SOIStatus = repmat("Not assessed",height(T),1);
T.CombustionValid = false(height(T),1); T.PerformanceValid = false(height(T),1);
T.EmissionsAvailable = false(height(T),1); T.EmissionsReview = repmat("Not available",height(T),1);
% Eligibility is a metadata/selection flag, not a numerical validity flag.
% A point must also be PerformanceValid before entering the candidate dataset.
T.Eligible = ismember(T.Engine,["1","2"]) & ismember(T.Selection,["Include","Own data"]) & ismember(T.Fuel,["B7","HVO","OME12.5","OME25"]);
T.AirflowSource = repmat("Not assessed",height(T),1);
T.Reason = strings(height(T),1);
for i=1:height(T)
    fprintf('%d/%d | Group %s | %s\n',i,height(T),char(string(T.Group(i))),char(string(T.FDAQ(i))));
    why=""; clear CC
    try
        [~,stem]=fileparts(T.Archive(i)); base=fullfile(rawDir,stem);
        fast=fullfile(base,T.FDAQ(i));
        A=readNumeric(fast,3);
        if mod(size(A,1),N)~=0, error('FDAQ row count is not a multiple of 3600'); end
        nc=size(A,1)/N; T.Ncycles(i)=nc;
        Ca=reshape(A(:,1),N,nc); p=reshape(A(:,2),N,nc)*bar; I=reshape(A(:,3),N,nc);
        % Reject corrupted or misaligned angle grids, do not reshape silently.
        expected=(-359.8:0.2:360)';
        if any(abs(Ca-expected)>0.01,'all'), error('Unexpected crank-angle grid; inspect raw file'); end
        cam=Ca(:,1); V=CylinderVolume(Ca,Cyl); vm=V(:,1);
        % Original SOI definition: first 20% crossing, mean injector current.
        inj=mean(I,2); iw=find(cam>-40 & cam<10); peak=max(inj(iw));
        if peak>0
            q=find(inj(iw)>0.2*peak,1);
            if ~isempty(q), T.SOI_meas(i)=-cam(iw(q)); end
        end
        if isfinite(T.SetSOI(i)) && isfinite(T.SOI_meas(i))
            T.SOI_error(i)=abs(T.SOI_meas(i)-T.SetSOI(i));
            if T.SOI_error(i)<=1+1e-8, T.SOIStatus(i)="Valid"; else, T.SOIStatus(i)="Invalid"; end
        end
        % Same closed p-V trapezoidal integration as original script.
        vc=[V;V(1,:)]; pc=[p;p(1,:)];
        wi=sum(0.5*(pc(1:end-1,:)+pc(2:end,:)).*diff(vc,1,1),1);
        wm=mean(wi); T.IMEP_bar(i)=wm/Vd/bar; T.Pi_W(i)=wm*RPM/120;
        T.IMEP_error(i)=abs(T.IMEP_bar(i)-T.TargetIMEP(i));
        if wm>0, T.COV_IMEP(i)=std(wi)/wm*100; end
        if T.SOIStatus(i)~="Valid", why=why+"SOI missing or outside tolerance; "; end
        if ~isfinite(T.IMEP_error(i)) || T.IMEP_error(i)>0.1+1e-8, why=why+"IMEP missing or outside tolerance; "; end
        if ~isfinite(T.COV_IMEP(i)) || T.COV_IMEP(i)>6, why=why+"COV IMEP missing or >6%; "; end
        if nc<2, why=why+"Too few cycles; "; end
        % SDAQ is optional for the first SOI/IMEP check.
        if ismissing(T.SDAQ(i)) || strlength(T.SDAQ(i))==0
            T.Reason(i)=why+"No matched SDAQ; full validation unavailable"; continue;
        end
        B=readNumeric(fullfile(base,T.SDAQ(i)),5);
        if size(B,1)<=nSkip, error('Too few SDAQ rows after settling exclusion'); end
        B=B(nSkip+1:end,:); mf=mean(B(:,1))*1e-3; ma=mean(B(:,5))*1e-3;
        T.FuelFlow_g_s(i)=mf*1e3;
        if mf>0, T.FuelFlow_CV_pct(i)=100*std(B(:,1))/mean(B(:,1)); end
        % Keep the same airflow validity rule for both engines.
        % A constant SDAQ value (e.g. 12.5 g/s in Group 041) is unverified.
        % Use provided engine/run-specific airflow via AirflowOverride_g_s
        % only once the source and operating point are confirmed.
        airOK=ma>0 && isfinite(ma) && (max(B(:,5))-min(B(:,5)))>1e-8;
        T.AirflowSource(i)="SDAQ constant or invalid - not used";
        if airOK, T.AirflowSource(i)="SDAQ varying airflow"; end
        if isfinite(T.AirflowOverride_g_s(i)) && T.AirflowOverride_g_s(i)>0
            ma=T.AirflowOverride_g_s(i)*1e-3; airOK=true;
            T.AirflowSource(i)="Confirmed run-specific override";
        end
        % Retain the recorded value even if unverified; never use it for
        % specific emissions unless airOK is true (see AirflowSource).
        T.Airflow_g_s(i)=ma*1e3;
        pint=mean(B(:,4))*bar; pm=mean(p,2);
        if pint<=0, error('Invalid intake pressure'); end
        Opt=struct('CaIVC',-135,'CaEVO',149,'CaSOI',-T.SetSOI(i),'CaPeg',-180,'TIVC',330,'FiltWin',4,'Gamma','nasa','pIntake',pint,'PegMode','ambient','CaPoly',[-110 -50],'kPoly',1.32);
        if ~isfinite(Opt.CaSOI), Opt.CaSOI=-T.SOI_meas(i); end
        iB=abs(cam+180)<=3; ix=cam>=-100 & cam<=-30;
        pp=pm-mean(pm(iB))+pint;
        if all(pp(ix)>0), c=polyfit(log(vm(ix)),log(pp(ix)),1); T.n_comp(i)=-c(1); end
        if ~isfinite(T.n_comp(i)) || T.n_comp(i)<1.25 || T.n_comp(i)>1.35, why=why+"Compression exponent missing or out of range; "; end
        if isfinite(Opt.CaSOI)
            CC=CombustionAnalysis(cam,pm,vm,SpS,Opt);
            T.CA10(i)=CC.CA10; T.CA50(i)=CC.CA50; T.CA90(i)=CC.CA90; T.pMax_bar(i)=CC.pMax/bar;
        end
        if ~all(isfinite([T.CA10(i),T.CA50(i),T.CA90(i),T.pMax_bar(i)])) || T.CA10(i)>T.CA50(i) || T.CA50(i)>T.CA90(i)
            why=why+"Heat-release result needs review; ";
        end
        T.CombustionValid(i)=strlength(why)==0;
        [lhv,wC]=fuelProps(T.Fuel(i));
        if isfinite(lhv) && mf>0 && T.Pi_W(i)>0
            co2=mf*wC*44.01/12.011;
            KPI=CalculateKPI(T.Pi_W(i),mf,lhv,co2,NaN);
            T.eta(i)=100*KPI.BrakeEfficiency; T.isFC(i)=KPI.BSFC_g_kWh; T.isCO2(i)=KPI.BSCO2_g_kWh;
            if exist('CC','var'), T.Qtot_frac(i)=CC.Qtotal/(mf/(RPM/120)*lhv); end
        end
        if ~isfinite(T.eta(i)) || T.eta(i)<=0 || T.eta(i)>100, why=why+"Fuel flow or efficiency invalid; "; end
        % CV and peak pressure retained for manual review; no invented threshold.
        T.PerformanceValid(i)=T.CombustionValid(i) && isfinite(T.eta(i)) && T.eta(i)>0 && T.eta(i)<=100;
        T.EmissionsAvailable(i)=any(isfinite([T.CO2_volpct(i),T.NOx_ppm(i),T.FSN(i)]));
        if T.EmissionsAvailable(i)
            T.EmissionsReview(i)="Review analyser stability and run mapping";
            if T.EmissionMapping(i)=="Review"
                T.EmissionsReview(i)="Source mapping or units need confirmation; specific emissions withheld";
            elseif airOK && mf>0 && T.Pi_W(i)>0
                mexh=mf+ma; nexh=mexh/0.0288; toSpec=@(x)x/T.Pi_W(i)*3.6e9;
                T.NOx(i)=toSpec(T.NOx_ppm(i)*1e-6*nexh*0.04601);
                fsn=T.FSN(i); T.soot(i)=toSpec((1/.405)*4.95*fsn*exp(.38*fsn)*1e-6*mexh/1.293);
            else
                T.EmissionsReview(i)="Airflow unavailable or constant; specific emissions withheld";
            end
        end
        T.Reason(i)=strtrim(why);
    catch ME
        T.Reason(i)=why+string(ME.message);
        T.CombustionValid(i)=false; T.PerformanceValid(i)=false;
    end
    clear CC
end
writetable(T,fullfile(outDir,'All_Points.csv'));
fprintf('Finished. %d/%d combustion-valid; %d performance-valid.\n',sum(T.CombustionValid),height(T),sum(T.PerformanceValid));

function A=readNumeric(path,ncol)
    if ~isfile(path), error('File missing: %s',path); end
    fid=fopen(path,'r'); if fid<0, error('Cannot open %s',path); end
    guard=onCleanup(@()fclose(fid)); 
    x=fscanf(fid,'%f');
    if isempty(x) || mod(numel(x),ncol)~=0 || any(~isfinite(x)), error('Invalid numeric data: %s',path); end
    A=reshape(x,ncol,[])';
end
function [L,w]=fuelProps(f)
    switch f
        case "B7", L=43.1e6; w=.858;
        case "HVO", L=44.1e6; w=.850;
        case "OME12.5", L=39.6e6; w=.798;
        case "OME25", L=36.2e6; w=.739;
        otherwise, L=NaN; w=NaN;
    end
end
