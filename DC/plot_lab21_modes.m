function plot_lab21_modes(outDir)
% FRA271 Lab 2.1 - เทียบ Sign-Magnitude (SM) กับ Locked Anti-Phase (LAP)
%  ใช้ lab21_sweep_20261122_003703.mat (SM) และ lab21_lap_*.mat ล่าสุดของแต่ละความถี่ (LAP)
%  LAP: ω จากเฟิร์มแวร์มีแต่ขนาด (เครื่องหมายตามคำสั่ง) -> ω = sign(duty_eq)·|ω|
%  กระแส: ΔI = i_adc − offset ของรอบนั้น (คนละบอร์ด offset ต่างกัน)
%  รูปตาม Lecture 1 (FontSize 14, LineWidth 2, grid minor, LaTeX), บันทึก .pdf/.png 300 dpi/.fig

here = fileparts(mfilename('fullpath'));
if nargin < 1, outDir = fullfile(here, 'figs'); end
if ~exist(outDir, 'dir'), mkdir(outDir); end

% ---------- SM ----------
S = load(fullfile(here, 'lab21_sweep_20261122_003703.mat'), 'summary', 'I_offset_adc');
sm = S.summary;  sm.dI = sm.mean_I - S.I_offset_adc;  sm.sdI = sm.std_I;

% ---------- LAP (ไฟล์ล่าสุดต่อความถี่) ----------
L = dir(fullfile(here, 'lab21_lap_2*.mat'));
[~, o] = sort({L.name});  L = L(o);
lap = table();  lapF = [];
for k = numel(L):-1:1
    D = load(fullfile(here, L(k).name), 'summary', 'I_offset_adc');
    T = D.summary;
    T = T(~ismember(T.Freq, lapF), :);
    if isempty(T), continue; end
    T.w = sign(T.PWM) .* abs(T.mean_w_last);
    T.dI = T.mean_I - D.I_offset_adc;  T.sdI = T.std_I;
    lap = [lap; T(:, {'Freq', 'PWM', 'w', 'std_w_last', 'dI', 'sdI'})]; %#ok<AGROW>
    lapF = [lapF; unique(T.Freq)]; %#ok<AGROW>
    fprintf('LAP %s -> %s Hz\n', L(k).name, mat2str(unique(T.Freq)'));
end
lapF = sort(lapF(:))';

% ---------- รูป 1: speed vs duty ----------
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
plotPair(ax, sm, lap, lapF, 'w', 'std_w_last');
style(ax, 'Speed vs duty: Sign-Magnitude vs Locked Anti-Phase', ...
      'Equivalent duty cycle $D$ (LAP: $D = 2d_{LAP}-1$)', 'Speed $\omega$ (rad/s)');
xlim(ax, [-1.05 1.05]);  legend(ax, 'Location', 'northwest', 'Interpreter', 'latex', 'FontSize', 12);
saveFig(fig, outDir, 'dc_mode_speed_vs_duty');

% ---------- รูป 2: current vs duty ----------
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
plotPair(ax, sm, lap, lapF, 'dI', 'sdI');
yline(ax, 0, 'k-', 'LineWidth', 1, 'HandleVisibility', 'off');
style(ax, 'Current vs duty: Sign-Magnitude vs Locked Anti-Phase', ...
      'Equivalent duty cycle $D$ (LAP: $D = 2d_{LAP}-1$)', 'Current $I - I_{offset}$ (ADC counts)');
xlim(ax, [-1.05 1.05]);  legend(ax, 'Location', 'northeast', 'Interpreter', 'latex', 'FontSize', 12);
saveFig(fig, outDir, 'dc_mode_current_vs_duty');

% ---------- ตารางสรุป ----------
fprintf('\n%-4s %6s %6s | %9s %9s\n', 'mode', 'f(Hz)', 'D', 'w(rad/s)', 'dI(ADC)');
for D = [-1 -0.5 0 0.5 1]
    for f = unique([2000 lapF])
        r = sm(sm.Freq == f & abs(sm.PWM - D) < 1e-6, :);
        if ~isempty(r), fprintf('%-4s %6g %6.1f | %9.2f %9.2f\n', 'SM', f, D, r.mean_w_last, r.dI); end
        r = lap(lap.Freq == f & abs(lap.PWM - D) < 1e-6, :);
        if ~isempty(r), fprintf('%-4s %6g %6.1f | %9.2f %9.2f\n', 'LAP', f, D, r.w, r.dI); end
    end
end
fprintf('รูปอยู่ที่ %s\n', outDir);
end

% ======================= helpers =======================
function plotPair(ax, sm, lap, lapF, col, sdcol)
cols = lines(max(numel(lapF), 1));
for i = 1:numel(lapF)
    f = lapF(i);  c = cols(i, :);
    r = sm(sm.Freq == f, :);
    if ~isempty(r)
        y = r.mean_w_last;  if ~strcmp(col, 'w'), y = r.(col); end
        sd = r.std_w_last;  if ~strcmp(sdcol, 'std_w_last'), sd = r.(sdcol); end
        errorbar(ax, r.PWM, y, sd, '-o', 'Color', c, 'LineWidth', 2, 'MarkerSize', 7, ...
                 'MarkerFaceColor', c, 'DisplayName', sprintf('SM, %g Hz', f));
    end
    r = lap(lap.Freq == f, :);
    errorbar(ax, r.PWM, r.(col), r.(sdcol), '--s', 'Color', c, 'LineWidth', 2, 'MarkerSize', 7, ...
             'MarkerFaceColor', 'w', 'DisplayName', sprintf('LAP, %g Hz', f));
end
end

function fig = newFig()
fig = figure('Color', 'w', 'Units', 'pixels', 'Position', [100 100 900 600]);
try, theme(fig, 'light'); catch, end %#ok<NOSEMI>
end

function style(ax, ttl, xl, yl)
set(ax, 'FontSize', 14, 'LineWidth', 1.5, 'Box', 'on');
grid(ax, 'on');  grid(ax, 'minor');
title(ax, ttl, 'FontSize', 16, 'Interpreter', 'latex');
xlabel(ax, xl, 'FontSize', 14, 'Interpreter', 'latex');
ylabel(ax, yl, 'FontSize', 14, 'Interpreter', 'latex');
end

function saveFig(fig, outDir, name)
pdfFile = fullfile(outDir, [name '.pdf']);
exportgraphics(fig, pdfFile, 'ContentType', 'vector');
py = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'stepper', 'lab22_auto', 'pdf2png.py');
[st, msg] = system(sprintf('python "%s" "%s"', py, pdfFile));
if st ~= 0
    warning('PDF->PNG ไม่สำเร็จ (%s)', strtrim(msg));
    exportgraphics(fig, fullfile(outDir, [name '.png']), 'Resolution', 300);
end
savefig(fig, fullfile(outDir, [name '.fig']));
close(fig);
end
