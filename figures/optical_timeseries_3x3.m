%% optical_timeseries_3x3.m
% ONE 3x3 figure of the optical-clarity time series.
%   Rows:  (a) plain (no overlay)   (b) swell PERIOD T_p   (c) swell HEIGHT H_s
%   Cols:  Michelson contrast | Laplacian variance | Intensity std (sigma)
% LEFT axis = treatment mean +/- SE band (SE uses the ACTUAL per-day camera count,
% so it is n=3, not n=4, on days when cam4/cam5 were blacked out). RIGHT axis = swell
% (6-h rolling mean +/- SD). Vertical bands mark the cam4 (Acrylic) and cam5 (Glass)
% blackout windows, colored by that camera's treatment.
% Adapted from optical_timeseries_swell_V2.m.
clear; clc; close all;

%% ---- config -------------------------------------------------------------
imgCsv  = '/Volumes/samsung/Corinne/SLIPS082026/coral_cams/ROI_crops/biofouling_master.csv';
% ARCHIVE (historic) file — the realtime *_rt.nc rolls old data off, so Aug–Sep 2026
% is no longer in it. Historic holds the full record. (Verify station id 201p1.)
cdipURL = 'https://thredds.cdip.ucsd.edu/thredds/dodsC/cdip/archive/201p1/201p1_historic.nc';
metrics   = ["Michelson Contrast","Laplacian Variance","Intensity Std"];
metricLab = ["Michelson contrast","Laplacian variance","Intensity std (\sigma)"];
titleLab  = ["Michelson contrast (0-1)","Laplacian variance (a.u.)","Intensity std \sigma (grey levels)"];
treatments = ["Acrylic","Glass","SLIPS"];
tcol = containers.Map({'Acrylic','Glass','SLIPS'}, ...
       {[0.44 0.68 0.28],[0.88 0.48 0.33],[0.36 0.61 0.84]});
WIN = hours(6);
swcol_Hs=[0.25 0.25 0.25]; swcol_Tp=[0.55 0.20 0.60];

%% ---- load optical metrics ----------------------------------------------
T = readtable(imgCsv,'VariableNamingRule','preserve');
T.Date = datetime(string(T.Date),'InputFormat','yyyy-MM-dd');
T.Treatment = categorical(string(T.Treatment)); T.Camera = categorical(T.Camera);
d0 = min(T.Date); T.Daynum = days(T.Date - d0);

%% ---- blackout windows (day-of-deployment), colored by camera's treatment
bo(1).cam=4; bo(1).trt='Acrylic'; ...
   bo(1).x = days([datetime(2026,8,25,7,31,36) datetime(2026,9,2,7,0,13)] - d0);
bo(2).cam=5; bo(2).trt='Glass'; ...
   bo(2).x = days([datetime(2026,8,30,14,31,28) datetime(2026,9,9,12,30,14)] - d0);

%% ---- CDIP swell (native resolution -> 6-h rolling mean) ----------------
tt = ncread(cdipURL,'waveTime'); Hs = ncread(cdipURL,'waveHs'); Tp = ncread(cdipURL,'waveTp');
swTime = datetime(1970,1,1) + seconds(tt);
win = swTime >= d0 & swTime <= max(T.Date)+days(1);
swTime = swTime(win); Hs = Hs(win); Tp = Tp(win);
Hs(Hs>50)=NaN; Tp(Tp>100)=NaN;                 % CDIP fill values
swx = days(swTime - d0);
fprintf('CDIP samples in deployment window: %d  (valid Hs: %d, Tp: %d)\n', ...
        numel(swTime), sum(~isnan(Hs)), sum(~isnan(Tp)));
if numel(swTime) < 2
    warning('No CDIP swell samples in window — swell lines will be empty. Check cdipURL/station.');
end
[Hs_m, Hs_se] = rollstat(Hs, swTime, WIN);
[Tp_m, Tp_se] = rollstat(Tp, swTime, WIN);

%% ---- 3x3 figure ---------------------------------------------------------
modes   = ["plain","Tp","Hs"];
rowNote = ["no swell overlay","swell period T_p","swell height H_s"];
figure('Color','w','Position',[30 30 1500 1150]);
tl = tiledlayout(numel(modes), numel(metrics), 'TileSpacing','compact','Padding','compact');

for r = 1:numel(modes)
    mo = modes(r);
    for mi = 1:numel(metrics)
        % per-day treatment mean/SD/SE (SE uses actual GroupCount -> n=3 in blackouts)
        Tm = T; Tm.y = T.(char(metrics(mi)));
        G  = groupsummary(Tm,{'Treatment','Daynum'},{'mean','std'},'y');
        G.se = G.std_y ./ sqrt(G.GroupCount);

        nexttile; hold on

        % RIGHT axis: swell (rows b,c only) ---------------------------------
        if mo ~= "plain"
            yyaxis right
            if mo=="Tp", drawband(swx,Tp_m,Tp_se,swcol_Tp,1.4,'Swell period T_p (s)'); ylabel('T_p (s)');
            else,        drawband(swx,Hs_m,Hs_se,swcol_Hs,1.4,'Swell height H_s (m)'); ylabel('H_s (m)'); end
            set(gca,'YColor',[0.3 0.3 0.3]);
            yyaxis left
        end

        % LEFT axis: metric mean +/- SE band per treatment -----------------
        for kk = 1:numel(treatments)
            t_=treatments(kk); col=tcol(char(t_)); sel=string(G.Treatment)==t_;
            [dd,ord]=sort(G.Daynum(sel)); mu=G.mean_y(sel); mu=mu(ord); se=G.se(sel); se=se(ord);
            ok=~isnan(mu); dd=dd(ok); mu=mu(ok); se=se(ok); se(isnan(se))=0;
            fill([dd;flipud(dd)],[mu+se;flipud(mu-se)],col,'FaceAlpha',0.15, ...
                 'EdgeColor','none','HandleVisibility','off');
            plot(dd,mu,'-','Color',col,'LineWidth',1.5,'DisplayName',char(t_));
        end
        set(gca,'YColor','k'); yl = ylim;

        % blackout bands (one per affected camera, colored by treatment) ---
        for b = 1:numel(bo)
            bc = tcol(bo(b).trt);
            ph = patch([bo(b).x(1) bo(b).x(2) bo(b).x(2) bo(b).x(1)], ...
                       [yl(1) yl(1) yl(2) yl(2)], bc, 'FaceAlpha',0.12, ...
                       'EdgeColor',bc,'LineStyle','--','LineWidth',0.6);
            if r==1 && mi==1
                set(ph,'DisplayName',sprintf('cam%d blackout (%s)',bo(b).cam,bo(b).trt));
            else
                set(ph,'HandleVisibility','off');
            end
        end
        ylim(yl);

        % labels / titles / legend ----------------------------------------
        if r==1, title(titleLab(mi),'Interpreter','tex'); end   % metric + units = column title
        xlabel('Day of deployment');                            % x-label on every panel
        % left y-axis name removed (metric identified by the column title above)
        if r==1 && mi==1, axLeg = gca; end     % capture top-left tile for the shared legend
        grid on; box on;
    end
end

% one shared legend (treatments + blackout bands) in its own strip above the panels
lg = legend(axLeg,'Orientation','horizontal','Box','off','FontSize',8);
lg.Layout.Tile = 'north';

title(tl, "Optical clarity over time  (treatment mean \pm SE, n \leq 4; cam4 & cam5 = n=3 during blackouts)", ...
      'FontWeight','bold','Interpreter','tex');
% exportgraphics(gcf,'optical_timeseries_3x3.pdf','ContentType','vector');

%% ---- local functions ----------------------------------------------------
function [m, se] = rollstat(v, t, win)
    m  = movmean(v, win, 'omitnan', 'SamplePoints', t);
    se = movstd (v, win, 0, 'omitnan', 'SamplePoints', t);   % band = +/- SD (as in V2)
end

function drawband(x, m, se, col, lw, name)
    x=x(:); m=m(:); se=se(:); ok=~isnan(m)&~isnan(se);
    fill([x(ok);flipud(x(ok))],[m(ok)+se(ok);flipud(m(ok)-se(ok))],col, ...
         'FaceAlpha',0.12,'EdgeColor','none','HandleVisibility','off');
    plot(x, m, '-', 'Color', col, 'LineWidth', lw, 'DisplayName', name);
end
