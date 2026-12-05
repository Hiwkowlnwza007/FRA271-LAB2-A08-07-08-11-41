function plot_lab21_all(outDir)
% FRA271 Lab 2.1 DC Motor - รูปผลการทดลองทั้งหมดจากข้อมูลที่มี (รูปแบบ Lecture 1, ภาษาอังกฤษ)
%  ข้อมูล: lab21_sweep_20261122_003703.mat (Sign-Magnitude, 4 ความถี่ × 21 duty × 3 ซ้ำ)
%          lab21_lap_*.mat (Locked Anti-Phase 2 kHz)
%  ผลลัพธ์: figs/*.png (300 dpi), *.pdf (vector), *.fig และ figs/dc_*.csv (ตารางสำหรับรายงาน)

here = fileparts(mfilename('fullpath'));
if nargin < 1, outDir = fullfile(here, 'figs'); end
if ~exist(outDir, 'dir'), mkdir(outDir); end

S = load(fullfile(here, 'lab21_sweep_20261122_003703.mat'), 'summary', 'raw', 'I_offset_adc', 'results');
sm = S.summary;  sm.dI = sm.mean_I - S.I_offset_adc;
F = unique(sm.Freq)';  C = lines(numel(F));
fprintf('SM offset = %.1f ADC\n', S.I_offset_adc);

%% 1) speed vs duty (SM, 4 frequencies)
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
for i = 1:numel(F)
    r = sm(sm.Freq == F(i), :);
    errorbar(ax, r.PWM, r.mean_w_last, r.std_w_last, '-o', 'Color', C(i,:), 'LineWidth', 2, ...
             'MarkerSize', 6, 'MarkerFaceColor', C(i,:), 'DisplayName', sprintf('%g Hz', F(i)));
end
style(ax, 'Sign-Magnitude: speed vs duty cycle (mean of 3 runs $\pm$ SD)', ...
      'Duty cycle $D$', 'Speed $\omega$ (rad/s)');
xlim(ax, [-1.05 1.05]);
legend(ax, 'Location', 'northwest', 'Interpreter', 'latex', 'FontSize', 12);
saveFig(fig, outDir, 'dc_sm_speed_vs_duty');

%% 2) current vs duty (SM)
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
for i = 1:numel(F)
    r = sm(sm.Freq == F(i), :);
    errorbar(ax, r.PWM, r.dI, r.std_I, '-o', 'Color', C(i,:), 'LineWidth', 2, ...
             'MarkerSize', 6, 'MarkerFaceColor', C(i,:), 'DisplayName', sprintf('%g Hz', F(i)));
end
yline(ax, 0, 'k-', 'LineWidth', 1, 'HandleVisibility', 'off');
style(ax, 'Sign-Magnitude: current vs duty cycle (mean of 3 runs $\pm$ SD)', ...
      'Duty cycle $D$', 'Current $I - I_{offset}$ (ADC counts)');
xlim(ax, [-1.05 1.05]);
legend(ax, 'Location', 'northeast', 'Interpreter', 'latex', 'FontSize', 12);
saveFig(fig, outDir, 'dc_sm_current_vs_duty');

%% 3) linear fit ω = K·(D − D0) ของช่วงที่หมุน + ตาราง
fitT = table();
for i = 1:numel(F)
    for sgn = [1 -1]
        r = sm(sm.Freq == F(i) & sign(sm.PWM) == sgn & abs(sm.mean_w_last) > 1, :);
        p = polyfit(r.PWM, r.mean_w_last, 1);
        yhat = polyval(p, r.PWM);
        R2 = 1 - sum((r.mean_w_last - yhat).^2) / sum((r.mean_w_last - mean(r.mean_w_last)).^2);
        Dmin = min(abs(r.PWM));
        fitT = [fitT; table(F(i), sgn, p(1), -p(2)/p(1), R2, Dmin, ...
                'VariableNames', {'Freq', 'Dir', 'K_rad_s_per_D', 'D0', 'R2', 'Dmin_spin'})]; %#ok<AGROW>
    end
end
disp(fitT);  writetable(fitT, fullfile(outDir, 'dc_sm_linear_fit.csv'));

%% 4) repeatability: SD ระหว่าง 3 ครั้ง (รายงานเป็นตัวเลข)
spin = abs(sm.mean_w_last) > 1;
fprintf('Repeatability: median SD = %.2f rad/s, max SD = %.2f rad/s, median CV = %.2f %%\n', ...
        median(sm.std_w_last(spin)), max(sm.std_w_last(spin)), ...
        100*median(sm.std_w_last(spin) ./ abs(sm.mean_w_last(spin))));

%% 5) FFT ของ ω ก่อนกรอง (w_raw) ที่ D = 0.5 และ 1.0 แต่ละความถี่ PWM
raw = S.raw;  fs = 1000;
fig = newFig([100 100 1100 750]);  tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
fftTab = table();
for i = 1:numel(F)
    ax = nexttile(tl);  hold(ax, 'on');
    for D = [0.5 1.0]
        k = find([raw.Freq] == F(i) & abs([raw.PWM] - D) < 1e-6);
        A = [];
        for j = k
            t = raw(j).t;  w = raw(j).w_raw;
            w = w(t >= 1.5 & isfinite(w));  w = w - mean(w);
            N = numel(w);  X = abs(fft(w .* hann(N))) / sum(hann(N)) * 2;
            A = [A, X(1:floor(N/2)+1)]; %#ok<AGROW>
        end
        A = mean(A, 2);  fr = (0:numel(A)-1)' * fs / N;
        semilogy(ax, fr, A, 'LineWidth', 1.5, 'DisplayName', sprintf('$D = %.1f$', D));
        [pk, ip] = max(A(fr > 2));  f2 = fr(fr > 2);
        fftTab = [fftTab; table(F(i), D, f2(ip), pk, 'VariableNames', {'PWM_Hz', 'D', 'peak_Hz', 'peak_amp'})]; %#ok<AGROW>
    end
    set(ax, 'YScale', 'log');  xlim(ax, [0 500]);
    xline(ax, 12, 'k--', 'LineWidth', 1.2, 'HandleVisibility', 'off');
    style(ax, sprintf('PWM %g Hz', F(i)), 'Frequency (Hz)', '$|\Omega(f)|$ (rad/s)');
    legend(ax, 'Location', 'northeast', 'Interpreter', 'latex', 'FontSize', 11);
end
title(tl, 'FFT of unfiltered speed $\omega_{raw}$ ($f_s$ = 1 kHz, steady state, mean of 3 runs)', ...
      'Interpreter', 'latex', 'FontSize', 16);
saveFig(fig, outDir, 'dc_fft_speed');
disp(fftTab);  writetable(fftTab, fullfile(outDir, 'dc_fft_peaks.csv'));

%% 6) LPF: w_raw vs w_filt (time domain)
k = find([raw.Freq] == 2000 & abs([raw.PWM] - 0.5) < 1e-6, 1);
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
plot(ax, raw(k).t, -raw(k).w_raw, 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'DisplayName', 'Unfiltered $\omega_{raw}$');
plot(ax, raw(k).t, -raw(k).w_filt, 'Color', C(1,:), 'LineWidth', 2.5, 'DisplayName', 'Filtered (Butterworth, 4th order, 12 Hz)');
style(ax, 'Low-pass filtering of measured speed (PWM 2 kHz, $D$ = 0.5)', 'Time (s)', 'Speed $\omega$ (rad/s)');
legend(ax, 'Location', 'southeast', 'Interpreter', 'latex', 'FontSize', 12);
saveFig(fig, outDir, 'dc_lpf_time');
m = raw(k).t >= 1.5;
fprintf('LPF @2kHz D=0.5: SD raw = %.2f, SD filt = %.2f rad/s (ลด %.0f เท่า)\n', ...
        std(raw(k).w_raw(m)), std(raw(k).w_filt(m)), std(raw(k).w_raw(m)) / std(raw(k).w_filt(m)));

%% 7) Bode ของ LPF (ทฤษฎี) + ค่าที่วัดจากข้อมูล (tfestimate w_raw -> w_filt)
[b, a] = butter(4, 2*pi*12, 's');
f = logspace(-1, log10(500), 400);  H = freqs(b, a, 2*pi*f);
Hm = [];  fm = [];
for j = find([raw.Freq] == 2000 & abs([raw.PWM]) >= 0.4)
    x = raw(j).w_raw;  y = raw(j).w_filt;  m = raw(j).t >= 1.5;
    [Txy, fe] = tfestimate(x(m) - mean(x(m)), y(m) - mean(y(m)), hann(512), 256, 512, fs);
    Hm = [Hm, Txy]; %#ok<AGROW>
    fm = fe;
end
Hm = mean(Hm, 2);  keep = fm >= 1 & fm <= 60;
fig = newFig([100 100 900 750]);  tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
ax = nexttile(tl);  hold(ax, 'on');
semilogx(ax, f, 20*log10(abs(H)), 'LineWidth', 2.5, 'Color', C(1,:), 'DisplayName', 'Design: $H(s)$');
semilogx(ax, fm(keep), 20*log10(abs(Hm(keep))), 'o', 'Color', C(2,:), 'MarkerSize', 5, 'LineWidth', 1.2, ...
         'DisplayName', 'Measured: $\omega_{raw} \rightarrow \omega_{filt}$');
yline(ax, -3, 'k--', '$-3$ dB', 'Interpreter', 'latex', 'HandleVisibility', 'off', 'FontSize', 12);
xline(ax, 12, 'k:', '12 Hz', 'HandleVisibility', 'off', 'FontSize', 12, 'LineWidth', 1.5);
set(ax, 'XScale', 'log');  ylim(ax, [-100 5]);  xlim(ax, [0.1 500]);
style(ax, 'Bode plot of speed low-pass filter (Butterworth, $N$ = 4, $f_c$ = 12 Hz)', '', 'Magnitude (dB)');
legend(ax, 'Location', 'southwest', 'Interpreter', 'latex', 'FontSize', 12);
ax = nexttile(tl);  hold(ax, 'on');
semilogx(ax, f, unwrap(angle(H))*180/pi, 'LineWidth', 2.5, 'Color', C(1,:));
semilogx(ax, fm(keep), unwrap(angle(Hm(keep)))*180/pi, 'o', 'Color', C(2,:), 'MarkerSize', 5, 'LineWidth', 1.2);
xline(ax, 12, 'k:', 'HandleVisibility', 'off', 'LineWidth', 1.5);
set(ax, 'XScale', 'log');  xlim(ax, [0.1 500]);  ylim(ax, [-380 10]);  yticks(ax, -360:90:0);
style(ax, '', 'Frequency (Hz)', 'Phase (deg)');
saveFig(fig, outDir, 'dc_lpf_bode');

%% 8) SM vs LAP
plot_lab21_modes(outDir);
fprintf('\nรูปทั้งหมดอยู่ที่ %s\n', outDir);
end

% ======================= helpers =======================
function fig = newFig(pos)
if nargin < 1, pos = [100 100 900 600]; end
fig = figure('Color', 'w', 'Units', 'pixels', 'Position', pos);
try, theme(fig, 'light'); catch, end %#ok<NOSEMI>
end

function style(ax, ttl, xl, yl)
set(ax, 'FontSize', 14, 'LineWidth', 1.5, 'Box', 'on');
grid(ax, 'on');  grid(ax, 'minor');
if ~isempty(ttl), title(ax, ttl, 'FontSize', 16, 'Interpreter', 'latex'); end
if ~isempty(xl), xlabel(ax, xl, 'FontSize', 14, 'Interpreter', 'latex'); end
ylabel(ax, yl, 'FontSize', 14, 'Interpreter', 'latex');
end

function saveFig(fig, outDir, name)
pdfFile = fullfile(outDir, [name '.pdf']);
exportgraphics(fig, pdfFile, 'ContentType', 'vector');
py = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'stepper', 'lab22_auto', 'pdf2png.py');
[st, msg] = system(sprintf('python "%s" "%s"', py, pdfFile));
if st ~= 0
    warning('PDF->PNG failed (%s)', strtrim(msg));
    exportgraphics(fig, fullfile(outDir, [name '.png']), 'Resolution', 300);
end
savefig(fig, fullfile(outDir, [name '.fig']));
close(fig);
end
