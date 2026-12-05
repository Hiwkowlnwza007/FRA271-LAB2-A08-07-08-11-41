function plot_lab22_results(outDir)
% plot_lab22_results  สร้างรูปผลการทดลอง Lab 2.2 ทั้งหมดสำหรับรายงาน
%   รูปแบบตาม Lecture 1 (Plot Formatting): พื้นขาว, LineWidth 2 (แกน 1.5), FontSize 14 (หัวกราฟ 16),
%   grid on + grid minor, มี legend เมื่อมีมากกว่า 1 เส้น, LaTeX สำหรับสัญลักษณ์, export 300 dpi (.png + .fig)
%   plot_lab22_results               -> excel/figs_snapshot/
%   ข้อมูลอ่านจาก data/speed_*.mat (Exp 1), data/accel_*.mat (Exp 2)
C = labConfig();
if nargin < 1, outDir = fullfile(fileparts(mfilename('fullpath')), 'excel', 'figs_snapshot'); end
if ~exist(outDir, 'dir'), mkdir(outDir); end
here = fileparts(mfilename('fullpath'));

modes = C.modes;  N = C.N;  fMax = max(C.fList);
E1 = loadRuns(fullfile(C.dataDir, 'speed_m*_r*.mat'));
E2 = loadRuns(fullfile(C.dataDir, 'accel_m*_D*_r*.mat'));
dws = sort(C.exp2Dwell, 'descend');
acc = 250 ./ dws;                         % Hz/s
acc1 = 250 / C.exp1Dwell;                 % Exp 1 = ความเร่งต่ำสุดเพิ่มเติม

%% ===== Exp 1 / Fig 1: speed vs frequency, one subplot per mode =====
fig = newFig([60 60 1500 850]);
for i = 1:numel(modes)
    k = modes(i);  ax = subplot(2, 3, i);  hold(ax, 'on');
    [f, mu, sd] = exp1Stats(E1, k);
    h1 = plot(ax, [0 fMax], 60*[0 fMax]/(N*k), 'k--', 'LineWidth', 2);
    h2 = errorbar(ax, f, mu, sd, 'o', 'Color', modeCol(k), 'MarkerFaceColor', modeCol(k), ...
        'MarkerSize', 6, 'LineWidth', 1.5, 'CapSize', 4);
    hs = [h1 h2];  lab = {'Theory $n = 60f/(Nk)$', 'Measured (mean $\pm$ SD)'};
    fl = [E1([E1.k] == k).R];  fl = [fl([fl.pullOut]).fPull];
    if ~isempty(fl)
        h3 = xline(ax, median(fl), 'r-.', 'LineWidth', 2);
        hs(end+1) = h3;  lab{end+1} = sprintf('Loss step (median %g Hz)', median(fl)); %#ok<AGROW>
    end
    style(ax, sprintf('%s', modeName(k)), 'STEP frequency $f$ (Hz)', 'Speed $n$ (rpm)');
    xlim(ax, [0 fMax*1.02]);  ylim(ax, [0 60*fMax/(N*k)*1.08]);
    xticks(ax, 0:1000:fMax);  xticklabels(ax, string(0:1000:fMax));
    legend(ax, hs, lab, 'Interpreter', 'latex', 'Location', 'northwest', 'FontSize', 11);
end
sgtitle(fig, 'Experiment 1: Motor speed vs STEP frequency (dwell 2 s, 3 runs)', 'FontSize', 16, 'FontWeight', 'bold');
saveFig(fig, outDir, 'exp1_speed_vs_freq');

%% ===== Exp 1 / Fig 2: all modes on one axis =====
fig = newFig([80 80 1000 700]);  ax = axes(fig);  hold(ax, 'on');
hs = gobjects(0);  lab = {};
for k = modes
    [f, mu] = exp1Stats(E1, k);
    plot(ax, [0 fMax], 60*[0 fMax]/(N*k), '--', 'Color', modeCol(k), 'LineWidth', 1.2, 'HandleVisibility', 'off');
    hs(end+1) = plot(ax, f, mu, ['-' modeMrk(k)], 'Color', modeCol(k), 'MarkerFaceColor', modeCol(k), ...
        'LineWidth', 2, 'MarkerSize', 6); %#ok<AGROW>
    lab{end+1} = modeName(k); %#ok<AGROW>
end
hs(end+1) = plot(ax, nan, nan, 'k--', 'LineWidth', 1.2);  lab{end+1} = 'Theory (dashed)';
style(ax, 'Experiment 1: Speed vs STEP frequency, all modes', 'STEP frequency $f$ (Hz)', 'Speed $n$ (rpm)');
xlim(ax, [0 fMax*1.02]);  ylim(ax, [0 650]);
legend(ax, hs, lab, 'Location', 'northwest');
saveFig(fig, outDir, 'exp1_speed_all_modes');

%% ===== Exp 1 / Fig 3: error vs theory =====
fig = newFig([80 80 1000 650]);  ax = axes(fig);  hold(ax, 'on');
hs = gobjects(0);  lab = {};
for k = modes
    [f, mu] = exp1Stats(E1, k);
    hs(end+1) = plot(ax, f, 100*(mu ./ (60*f/(N*k)) - 1), ['-' modeMrk(k)], 'Color', modeCol(k), ...
        'MarkerFaceColor', modeCol(k), 'LineWidth', 2, 'MarkerSize', 6); %#ok<AGROW>
    lab{end+1} = modeName(k); %#ok<AGROW>
end
yline(ax, 0, 'k-', 'LineWidth', 1.5, 'HandleVisibility', 'off');
style(ax, 'Experiment 1: Speed error vs theory (mean of 3 runs)', 'STEP frequency $f$ (Hz)', ...
    'Error $(n_{meas}/n_{theory} - 1)$ (\%)');
xlim(ax, [0 fMax*1.02]);
ylim(ax, [-16 1]);
legend(ax, hs, lab, 'Location', 'southeast', 'NumColumns', 3);
saveFig(fig, outDir, 'exp1_speed_error');

%% ===== Exp 1 / Fig 4: example time responses =====
fig = newFig([80 80 1500 600]);
ex = {'speed_m1_r1', 'speed_m2_r1'};
for i = 1:numel(ex)
    ax = subplot(1, 2, i);
    plotTrace(ax, fullfile(C.dataDir, [ex{i} '.mat']));
end
sgtitle(fig, 'Experiment 1: Example time responses (command vs measured)', 'FontSize', 16, 'FontWeight', 'bold');
saveFig(fig, outDir, 'exp1_time_response');

%% ===== Exp 2 / Fig 5: loss-step frequency vs acceleration, all modes (grouped bar, mean of 3 runs) =====
% รอบที่ไม่เกิด loss step จนจบ profile นับเป็นความถี่สูงสุดที่ทดสอบ (5000 Hz)
fig = newFig([80 80 1200 700]);  ax = axes(fig);  hold(ax, 'on');
M = nan(numel(dws), numel(modes));
for i = 1:numel(modes)
    for j = 1:numel(dws)
        rs = E2([E2.k] == modes(i) & abs([E2.D] - dws(j)) < 1e-6);
        v = fMax * ones(1, numel(rs));
        for q = 1:numel(rs), if rs(q).R.loss, v(q) = rs(q).R.fLoss; end, end
        M(j, i) = mean(v);
    end
end
b = bar(ax, 1:numel(dws), M, 'grouped', 'LineWidth', 1);
for i = 1:numel(modes), b(i).FaceColor = modeCol(modes(i)); end
xticks(ax, 1:numel(dws));
xticklabels(ax, arrayfun(@(a, D) sprintf('%g Hz/s (T_d = %.1f s)', a, D), acc, dws, 'UniformOutput', false));
ylim(ax, [0 fMax*1.15]);
style(ax, 'Experiment 2: Loss-step frequency vs acceleration (mean of 3 runs)', ...
    'Acceleration $a$', 'Loss-step frequency (Hz)');
grid(ax, 'minor');  ax.XMinorGrid = 'off';
legend(ax, b, arrayfun(@modeName, modes, 'UniformOutput', false), 'Location', 'northoutside', ...
    'Orientation', 'horizontal', 'NumColumns', 6);
saveFig(fig, outDir, 'exp2_lossfreq_vs_accel');

%% ===== Exp 2 / Fig 6: pull-out speed vs acceleration (rpm, rpm/s) =====
fig = newFig([80 80 1000 650]);  ax = axes(fig);  hold(ax, 'on');
hs = gobjects(0);  lab = {};
for k = modes
    a = [acc1, acc];  m = nan(size(a));  s = m;
    [~, v1] = exp1Pull(E1, k);
    vals = {v1};
    for j = 1:numel(dws)
        rs = E2([E2.k] == k & abs([E2.D] - dws(j)) < 1e-6 & arrayfun(@(r) r.R.pullOut, E2));
        vals{end+1} = arrayfun(@(r) r.R.fMaxPull, rs); %#ok<AGROW>
    end
    for j = 1:numel(a)
        if numel(vals{j}) >= 2, m(j) = mean(60*vals{j}/(N*k));  s(j) = std(60*vals{j}/(N*k)); end
    end
    if all(isnan(m)) || k >= 4, continue; end
    hs(end+1) = errorbar(ax, 60*a/(N*k), m, s, ['-' modeMrk(k)], 'Color', modeCol(k), ...
        'MarkerFaceColor', modeCol(k), 'LineWidth', 2, 'MarkerSize', 7, 'CapSize', 5); %#ok<AGROW>
    lab{end+1} = modeName(k); %#ok<AGROW>
end
for k = modes(modes >= 4)                  % microstep: ไม่หลุดถาวร -> ความเร็วสูงสุดที่ทดสอบ
    hs(end+1) = plot(ax, 60*[acc1 acc]/(N*k), 60*fMax/(N*k)*ones(1, numel(acc)+1), [':' modeMrk(k)], ...
        'Color', modeCol(k), 'LineWidth', 1.5, 'MarkerSize', 6); %#ok<AGROW>
    lab{end+1} = sprintf('%s (no pull-out, test limit)', modeName(k)); %#ok<AGROW>
end
set(ax, 'XScale', 'log');
style(ax, 'Speed reached before pull-out vs angular acceleration', ...
    'Acceleration $60a/(Nk)$ (rpm/s)', 'Speed before pull-out (rpm)');
ylim(ax, [0 650]);
legend(ax, hs, lab, 'Location', 'eastoutside', 'FontSize', 11);
saveFig(fig, outDir, 'exp2_pullout_speed_vs_accel');

%% ===== Exp 2 / Fig 7: counts of transient slip and pull-out =====
fig = newFig([80 80 1500 600]);
cnt = zeros(numel(modes), numel(dws), 2);
for i = 1:numel(modes)
    for j = 1:numel(dws)
        rs = E2([E2.k] == modes(i) & abs([E2.D] - dws(j)) < 1e-6);
        cnt(i, j, 1) = sum(arrayfun(@(r) r.R.transientSlip, rs));
        cnt(i, j, 2) = sum(arrayfun(@(r) r.R.pullOut, rs));
    end
end
ttl = {'Runs with transient slip (recovered)', 'Runs with pull-out (lost sync permanently)'};
for p = 1:2
    ax = subplot(1, 2, p);
    b = bar(ax, cnt(:, :, p), 'grouped', 'LineWidth', 1);
    gr = [0.15 0.15 0.15; 0.40 0.40 0.40; 0.65 0.65 0.65; 0.88 0.88 0.88];
    for j = 1:numel(b), b(j).FaceColor = gr(j, :); end
    set(ax, 'XTickLabel', arrayfun(@modeName, modes, 'UniformOutput', false));
    style(ax, ttl{p}, 'Drive mode', 'Number of runs (of 3)');
    ylim(ax, [0 4.6]);  yticks(ax, 0:3);  ax.XTickLabelRotation = 0;
    legend(ax, arrayfun(@(D, a) sprintf('T_d = %.1f s (%g Hz/s)', D, a), dws, acc, 'UniformOutput', false), ...
        'Location', 'northeast', 'FontSize', 11);
end
sgtitle(fig, 'Experiment 2: Loss-step events by drive mode and acceleration', 'FontSize', 16, 'FontWeight', 'bold');
saveFig(fig, outDir, 'exp2_slip_counts');

%% ===== Exp 2 / Fig 8: example time responses =====
fig = newFig([60 60 1500 850]);
ex = {'accel_m1_D1000_r1', 'accel_m1_D100_r1', 'accel_m2_D500_r1', 'accel_m16_D100_r3'};
for i = 1:numel(ex)
    ax = subplot(2, 2, i);
    plotTrace(ax, fullfile(C.dataDir, [ex{i} '.mat']));
end
sgtitle(fig, 'Experiment 2: Example time responses (command vs measured)', 'FontSize', 16, 'FontWeight', 'bold');
saveFig(fig, outDir, 'exp2_time_response');

%% ===== Exp 2 / Fig 9-10: STEP frequency vs time (loss step) =====
fig = newFig([60 60 1500 850]);
ex = {'accel_m1_D1000_r1', 'accel_m2_D1000_r1', 'accel_m2_D500_r1', 'accel_m16_D100_r3'};
for i = 1:numel(ex)
    ax = subplot(2, 2, i);
    plotTraceFreq(ax, fullfile(C.dataDir, [ex{i} '.mat']), C);
end
sgtitle(fig, 'Experiment 2: Commanded vs actual step frequency (loss step)', 'FontSize', 16, 'FontWeight', 'bold');
saveFig(fig, outDir, 'exp2_freq_vs_time_examples');

for k = modes
    fig = newFig([60 60 1500 850]);
    for j = 1:numel(dws)
        ax = subplot(2, 2, j);
        plotDwellRuns(ax, C, k, dws(j));
    end
    sgtitle(fig, sprintf('Experiment 2: %s, STEP frequency vs time at each dwell time (3 runs)', modeName(k)), ...
        'FontSize', 16, 'FontWeight', 'bold');
    saveFig(fig, outDir, sprintf('exp2_freq_vs_time_m%d', k));
end

fprintf('บันทึกรูปทั้งหมดที่ %s\n', outDir);
end

% ======================================================================
function E = loadRuns(pat)
f = dir(pat);  E = struct('name', {}, 'k', {}, 'D', {}, 'rep', {}, 'stopped', {}, 'R', {});
for i = 1:numel(f)
    d = load(fullfile(f(i).folder, f(i).name));
    E(end+1) = struct('name', d.name, 'k', d.k, 'D', d.meta.dwell, 'rep', d.meta.rep, ...
        'stopped', d.stoppedEarly, 'R', analyzeStair(d)); %#ok<AGROW>
end
end

function [f, mu, sd] = exp1Stats(E, k)
% ค่าเฉลี่ย/SD ต่อความถี่ จากขั้นที่ตามทัน (หลังออกตัว ก่อนหลุด) ของทุกรอบในโหมด k
rs = [E([E.k] == k).R];
F = [];  V = [];
for R = rs
    F = [F; R.fCmd(R.beforeLoss)];  V = [V; R.rpmMeas(R.beforeLoss)]; %#ok<AGROW>
end
f = unique(F);
mu = arrayfun(@(x) mean(V(F == x)), f);
sd = arrayfun(@(x) std(V(F == x)), f);
end

function [fm, v] = exp1Pull(E, k)
% Exp 1: ความถี่สูงสุดก่อนหลุดถาวรของแต่ละรอบ (ไม่หลุด = ขีดจำกัดการทดสอบ)
rs = E([E.k] == k);
v = arrayfun(@pullVal, rs);  v = v(~isnan(v));
fm = mean(v);
end

function v = pullVal(r)
% ความถี่สูงสุดก่อนหลุดถาวร; รอบที่ถูกหยุดก่อนจบโดยไม่หลุดถาวร = ไม่รู้ค่าจริง (NaN)
if ~r.R.pullOut && r.stopped, v = NaN; else, v = r.R.fMaxPull; end
end

function plotTrace(ax, fn)
d = load(fn);  R = analyzeStair(d);  hold(ax, 'on');
w = d.s * (1 - 2*d.dir) * d.w(:) * 60/(2*pi);
dt = median(diff(d.t));
plot(ax, d.t, 60*d.fEcho/(d.N*d.k), 'k-', 'LineWidth', 2);
plot(ax, d.t, movmean(w, max(1, round(0.02/dt))), '-', 'Color', modeCol(d.k), 'LineWidth', 1.5);
lab = {'Command $60f/(Nk)$', 'Measured (20 ms average)'};
if R.loss
    xline(ax, R.tLoss, 'r--', 'LineWidth', 2);  lab{end+1} = sprintf('First slip (%g Hz)', R.fLoss);
end
if R.pullOut && R.jPull ~= R.jLoss
    xline(ax, d.meta.stairT0(R.jPull), 'm-.', 'LineWidth', 2);  lab{end+1} = sprintf('Pull-out (%g Hz)', R.fPull);
end
xlim(ax, [0 d.t(end)]);
ttl = sprintf('%s, $T_d$ = %.1f s, run %d', modeName(d.k), d.meta.dwell, d.meta.rep);
style(ax, ttl, 'Time $t$ (s)', 'Speed $n$ (rpm)');
legend(ax, lab, 'Interpreter', 'latex', 'Location', 'northwest', 'FontSize', 11);
end

function plotDwellRuns(ax, C, k, D)
% ความถี่ที่สั่ง + ความถี่จริงของ 3 รอบ ที่ dwell D พร้อมจุด loss step / pull-out ของแต่ละรอบ
hold(ax, 'on');  sh = [0 0.35 0.6];  ls = {'-', '-', '-'};
hs = gobjects(0);  lab = {};  tEnd = 0;  fTop = 0;
for r = 1:3
    fn = fullfile(C.dataDir, sprintf('accel_m%d_D%d_r%d.mat', k, round(1000*D), r));
    if ~exist(fn, 'file'), continue; end
    d = load(fn);  R = analyzeStair(d);
    dt = median(diff(d.t));
    fAct = movmean(d.s * (1 - 2*d.dir) * d.w(:), max(1, round(0.02/dt))) * d.N * d.k / (2*pi);
    if r == 1
        hs(end+1) = plot(ax, d.t, d.fEcho, 'k-', 'LineWidth', 2);  lab{end+1} = 'Command $f$'; %#ok<AGROW>
    end
    c = modeCol(k) + (1 - modeCol(k)) * sh(r);
    hs(end+1) = plot(ax, d.t, fAct, ls{r}, 'Color', c, 'LineWidth', 1.2); %#ok<AGROW>
    lab{end+1} = sprintf('Actual, run %d', r); %#ok<AGROW>
    if R.loss
        plot(ax, R.tLoss, R.fLoss, 'rx', 'MarkerSize', 14, 'LineWidth', 3);
    end
    if R.pullOut && R.jPull ~= R.jLoss
        plot(ax, d.meta.stairT0(R.jPull), R.fPull, 'ms', 'MarkerSize', 12, 'LineWidth', 2.5);
    end
    tEnd = max(tEnd, d.t(end));  fTop = max(fTop, max(d.fEcho));
end
hs(end+1) = plot(ax, nan, nan, 'rx', 'MarkerSize', 14, 'LineWidth', 3);  lab{end+1} = 'Loss step';
hs(end+1) = plot(ax, nan, nan, 'ms', 'MarkerSize', 12, 'LineWidth', 2.5);  lab{end+1} = 'Pull-out (after recovery)';
xlim(ax, [0 tEnd]);  ylim(ax, [0 fTop*1.1]);
style(ax, sprintf('$T_d$ = %.1f s per stair ($a$ = %g Hz/s)', D, 250/D), 'Time $t$ (s)', 'STEP frequency (Hz)');
legend(ax, hs, lab, 'Interpreter', 'latex', 'Location', 'northwest', 'FontSize', 10);
end

function plotTraceFreq(ax, fn, C)
% แกนตั้ง = ความถี่ STEP (Hz), แกนนอน = เวลา
% ความถี่จริงของมอเตอร์ = ความเร็วที่วัดได้แปลงกลับเป็นความถี่สเต็ป f = omega*N*k/(2*pi)
d = load(fn);  R = analyzeStair(d);  hold(ax, 'on');
w = d.s * (1 - 2*d.dir) * d.w(:);
dt = median(diff(d.t));
fAct = movmean(w, max(1, round(0.02/dt))) * d.N * d.k / (2*pi);
plot(ax, d.t, d.fEcho, 'k-', 'LineWidth', 2);
plot(ax, d.t, fAct, '-', 'Color', modeCol(d.k), 'LineWidth', 1.5);
plot(ax, d.t, (1 - C.lossTol) * d.fEcho, 'k:', 'LineWidth', 1.5);
lab = {'Command $f$', 'Actual $\omega Nk/2\pi$ (20 ms avg.)', sprintf('In-sync limit (%g%s of $f$)', 100*(1 - C.lossTol), '\%')};
if R.loss
    xline(ax, R.tLoss, 'r--', 'LineWidth', 2);
    if R.transientSlip, lab{end+1} = sprintf('First slip, recovered (%g Hz)', R.fLoss);
    else, lab{end+1} = sprintf('Loss step / pull-out (%g Hz)', R.fLoss); end
end
if R.pullOut && R.jPull ~= R.jLoss
    xline(ax, d.meta.stairT0(R.jPull), 'm-.', 'LineWidth', 2);  lab{end+1} = sprintf('Pull-out (%g Hz)', R.fPull);
end
xlim(ax, [0 d.t(end)]);  ylim(ax, [0 max(d.fEcho)*1.1]);
style(ax, sprintf('%s, $T_d$ = %.1f s, run %d', modeName(d.k), d.meta.dwell, d.meta.rep), ...
    'Time $t$ (s)', 'STEP frequency (Hz)');
legend(ax, lab, 'Interpreter', 'latex', 'Location', 'northwest', 'FontSize', 10);
end

function fig = newFig(pos)
fig = figure('Color', 'w', 'Position', pos);
try, theme(fig, 'light'); catch, end
end

function style(ax, ttl, xl, yl)
% รูปแบบตาม Lecture 1
set(ax, 'FontSize', 14, 'LineWidth', 1.5, 'Box', 'on');
grid(ax, 'on');  grid(ax, 'minor');
title(ax, ttl, 'FontSize', 16, 'Interpreter', 'latex');
xlabel(ax, xl, 'FontSize', 14, 'Interpreter', 'latex');
ylabel(ax, yl, 'FontSize', 14, 'Interpreter', 'latex');
end

function saveFig(fig, outDir, name)
% vector PDF (ใส่รายงานได้ตรงๆ) แล้วแปลงเป็น PNG 300 dpi ตาม Lecture 1
% (export แบบภาพตรงๆ ใน R2026a ทำป้ายแกนบางตัวหาย จึงแปลงจาก PDF ด้วย pdf2png.py)
pdfFile = fullfile(outDir, [name '.pdf']);
exportgraphics(fig, pdfFile, 'ContentType', 'vector');
here = fileparts(mfilename('fullpath'));
[st, msg] = system(sprintf('python "%s" "%s"', fullfile(here, 'pdf2png.py'), pdfFile));
if st ~= 0
    warning('แปลง PNG ไม่สำเร็จ (%s) ใช้ exportgraphics แทน', strtrim(msg));
    exportgraphics(fig, fullfile(outDir, [name '.png']), 'Resolution', 300);
end
savefig(fig, fullfile(outDir, [name '.fig']));
close(fig);
end

function s = modeName(k)
switch k
    case 1, s = 'Full step';
    case 2, s = 'Half step';
    otherwise, s = sprintf('1/%d step', k);
end
end

function c = modeCol(k)
pal = [0.000 0.447 0.741; 0.850 0.325 0.098; 0.466 0.674 0.188; ...
       0.494 0.184 0.556; 0.929 0.694 0.125; 0.301 0.745 0.933];
c = pal(min(6, 1 + round(log2(k))), :);
end

function m = modeMrk(k)
mk = 'os^dvp';
m = mk(min(6, 1 + round(log2(k))));
end
