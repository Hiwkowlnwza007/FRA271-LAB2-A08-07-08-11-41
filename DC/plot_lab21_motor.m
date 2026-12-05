function M = plot_lab21_motor(outDir)
% FRA271 Lab 2.1 - Motor constants, characteristic curves, efficiency, signal conditioning
%  ข้อมูล: stall_dc.xlsx (stall test: น้ำหนักบน load cell + กระแส ADC, PWM 10..100 %, 3 ซ้ำ)
%          lab21_sweep_20261122_003703.mat (no-load SM sweep)
%
%  ===== ค่าที่ยังไม่ได้วัด (สมมติ) — แก้ 3 บรรทัดนี้แล้วรันใหม่ ผลทั้งหมดจะอัปเดต =====
P.Vs     = 12;      % [V]   แรงดันเข้า MDD20A (ผู้ใช้ยืนยัน 12 V)
P.r_arm  = 0.115;   % [m]   ระยะจากศูนย์เพลาถึงจุดที่ก้านกด load cell (วัดได้ 115 mm)
P.sens   = 0.033;   % [V/A] sensitivity WCS1700 (datasheet typ. 33 mV/A)    ** ค่าจาก datasheet **
%  =====================================================================================
P.fPWM   = 500;     % stall test ทำที่ความถี่เดียวกับความถี่แรกของ sweep (500 Hz, ผู้ใช้ยืนยัน)
P.g      = 9.81;
P.adc_per_V = 4095 / 3.3;
k = P.sens * P.adc_per_V;                    % ADC count ต่อ 1 A

here = fileparts(mfilename('fullpath'));
if nargin < 1, outDir = fullfile(here, 'figs'); end
S = load(fullfile(here, 'lab21_sweep_20261122_003703.mat'), 'summary', 'raw', 'I_offset_adc');
off = S.I_offset_adc;  sm = S.summary;

%% ---------- อ่าน stall test ----------
c = readcell(fullfile(here, 'stall_dc.xlsx'));
st = [];  D = NaN;
for i = 1:size(c, 1)
    if ischar(c{i,1}) && strcmpi(strtrim(c{i,1}), 'PWM'), D = c{i,4} / 100; continue; end
    if isnumeric(c{i,1}) && ~ismissing(c{i,1}) && isnumeric(c{i,5}) && ~ismissing(c{i,5}) && ~isnan(D)
        st = [st; D, c{i,1}, c{i,4}, c{i,5}]; %#ok<AGROW>
    end
end
st = array2table(st, 'VariableNames', {'D', 'rep', 'm_g', 'adc'});
st.F   = st.m_g / 1000 * P.g;                % [N]
st.tau = st.F * P.r_arm;                     % [N m]
st.I   = (off - st.adc) / k;                 % [A]  (+duty -> ADC ลดลง)
fprintf('stall test: %d แถว, duty %s\n', height(st), mat2str(unique(st.D)'));

G = groupsummary(st, 'D', {'mean', 'std'}, {'tau', 'I', 'm_g'});
G.V = G.D * P.Vs;

%% ---------- no-load ที่ duty เดียวกัน ----------
nl = sm(sm.Freq == P.fPWM & sm.PWM > 0, :);
[tf, loc] = ismember(round(G.D, 2), round(nl.PWM, 2));
G.w0 = NaN(height(G), 1);  G.I0 = G.w0;
G.w0(tf) = nl.mean_w_last(loc(tf));
G.I0(tf) = (off - nl.mean_I(loc(tf))) / k;
G.R  = G.V ./ G.mean_I;                      % R = V / I_stall
G.Ke = G.V .* (1 - G.I0 ./ G.mean_I) ./ G.w0;    % V = I0 R + Ke w0
G.Ke(G.w0 < 1 | G.D < 0.4) = NaN;   % ช่วง D < 0.4 ใกล้ deadband ไม่ใช้

%% ---------- Kt (2 วิธี) ----------
use = st.D >= 0.2;
p = polyfit(st.I(use), st.tau(use), 1);
Kt_mech = p(1);  I_fric = -p(2) / p(1);
R2 = 1 - sum((st.tau(use) - polyval(p, st.I(use))).^2) / sum((st.tau(use) - mean(st.tau(use))).^2);
Ke_el = mean(G.Ke, 'omitnan');
R_mean = mean(G.R(G.D >= 0.3));
fprintf('\nKt (กล: tau vs I_stall)    = %.4f N m/A  (R^2 = %.3f, I_friction = %.2f A)\n', Kt_mech, R2, I_fric);
fprintf('Ke (ไฟฟ้า: V = I R + Ke w)  = %.4f V s/rad  (เฉลี่ย D >= 0.4)\n', Ke_el);
fprintf('R  (V / I_stall)            = %.2f ohm (เฉลี่ย D >= 0.3)\n', R_mean);
fprintf('S in-situ (ทำให้ Kt = Ke)  = %.1f mV/A (datasheet %.0f mV/A, ต่างกัน %.0f %%)\n', ...
        1000*P.sens*Ke_el/Kt_mech, 1000*P.sens, 100*(Ke_el/Kt_mech - 1));
disp(G(:, {'D', 'V', 'mean_m_g', 'mean_tau', 'std_tau', 'mean_I', 'std_I', 'I0', 'w0', 'R', 'Ke'}));
writetable(G, fullfile(outDir, 'dc_stall_summary.csv'));

C = lines(7);

%% 1) Kt: torque vs stall current
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
Ds = unique(st.D);  cm = parula(numel(Ds) + 2);
for i = 1:numel(Ds)
    m = st.D == Ds(i);
    plot(ax, st.I(m), st.tau(m), 'o', 'MarkerSize', 8, 'LineWidth', 1.5, 'Color', cm(i,:), ...
         'MarkerFaceColor', cm(i,:), 'DisplayName', sprintf('%g\\%%', 100*Ds(i)));
end
xx = linspace(0, max(st.I) * 1.05, 50);
plot(ax, xx, polyval(p, xx), 'k-', 'LineWidth', 2.5, 'DisplayName', ...
     sprintf('Fit: $K_t$ = %.4f N$\\cdot$m/A', Kt_mech));
style(ax, 'Torque constant from stall test: $\tau_{stall} = K_t (I_{stall} - I_f)$', ...
      'Stall current $I_{stall}$ (A)', 'Stall torque $\tau = m g r$ (N$\cdot$m)');
legend(ax, 'Location', 'northwest', 'Interpreter', 'latex', 'FontSize', 11, 'NumColumns', 2);
note(ax, P);
saveFig(fig, outDir, 'dc_kt_stall');

%% 2) stall torque & stall current vs duty
fig = newFig([100 100 900 700]);  tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
ax = nexttile(tl);  hold(ax, 'on');
errorbar(ax, 100*G.D, G.mean_tau, G.std_tau, '-o', 'LineWidth', 2, 'MarkerSize', 7, 'Color', C(1,:), 'MarkerFaceColor', C(1,:));
style(ax, 'Stall test (mean of 3 $\pm$ SD)', '', 'Stall torque (N$\cdot$m)');
ax = nexttile(tl);  hold(ax, 'on');
errorbar(ax, 100*G.D, G.mean_I, G.std_I, '-s', 'LineWidth', 2, 'MarkerSize', 7, 'Color', C(2,:), 'MarkerFaceColor', C(2,:));
style(ax, '', 'Duty cycle (\%)', 'Stall current (A)');
saveFig(fig, outDir, 'dc_stall_vs_duty');

%% 3) speed-torque ที่ PWM ต่าง ๆ (เส้นตรง no-load -> stall)
ok = G.w0 > 1;  Gk = G(ok, :);  cm = parula(height(Gk) + 2);
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
for i = 1:height(Gk)
    plot(ax, [0 Gk.mean_tau(i)], [Gk.w0(i) 0], '-', 'LineWidth', 2.5, 'Color', cm(i,:), ...
         'DisplayName', sprintf('%g\\%% (%.1f V)', 100*Gk.D(i), Gk.V(i)));
end
style(ax, 'Speed--torque characteristic at different PWM duty', 'Torque $\tau$ (N$\cdot$m)', 'Speed $\omega$ (rad/s)');
xlim(ax, [0 max(G.mean_tau) * 1.05]);  ylim(ax, [0 max(G.w0) * 1.05]);
legend(ax, 'Location', 'northeast', 'Interpreter', 'latex', 'FontSize', 11);
note(ax, P, 0.62);
saveFig(fig, outDir, 'dc_speed_torque_pwm');

%% 4) characteristic curve ที่ 12 V
[~, i12] = min(abs(G.V - 12));  g12 = G(i12, :);
tau = linspace(0, g12.mean_tau, 200);
w   = g12.w0 * (1 - tau / g12.mean_tau);
I   = g12.I0 + (g12.mean_I - g12.I0) * tau / g12.mean_tau;
Pout = tau .* w;  Pin = g12.V * I;  eta = Pout ./ Pin;
[etaMax, im] = max(eta);
fig = newFig([100 100 1100 800]);  tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
labs = {'Speed $\omega$ (rad/s)', 'Current $I$ (A)', 'Power (W)', 'Efficiency $\eta$ (\%)'};
ys = {w, I, [], 100*eta};
for j = 1:4
    ax = nexttile(tl);  hold(ax, 'on');
    if j == 3
        plot(ax, tau, Pout, 'LineWidth', 2.5, 'Color', C(3,:), 'DisplayName', '$P_{out} = \tau\omega$');
        plot(ax, tau, Pin, '--', 'LineWidth', 2.5, 'Color', C(4,:), 'DisplayName', '$P_{in} = VI$');
        legend(ax, 'Location', 'northwest', 'Interpreter', 'latex', 'FontSize', 11);
    else
        plot(ax, tau, ys{j}, 'LineWidth', 2.5, 'Color', C(j,:));
    end
    xline(ax, tau(im), 'k:', 'LineWidth', 1.5, 'HandleVisibility', 'off');
    if j == 4
        plot(ax, tau(im), 100*etaMax, 'ko', 'MarkerSize', 9, 'MarkerFaceColor', 'k');
        text(ax, tau(im), 100*etaMax, sprintf('  $\\eta_{max}$ = %.1f \\%%', 100*etaMax), ...
             'Interpreter', 'latex', 'FontSize', 13, 'VerticalAlignment', 'bottom');
    end
    style(ax, '', 'Torque $\tau$ (N$\cdot$m)', labs{j});
end
title(tl, sprintf('Motor characteristic curves at %.0f V (duty %g \\%%)', g12.V, 100*g12.D), ...
      'Interpreter', 'latex', 'FontSize', 16);
saveFig(fig, outDir, 'dc_characteristic_12V');
M.eta12 = etaMax;  M.tau12 = tau(im);  M.w12 = w(im);  M.I12 = I(im);  M.P12 = Pout(im);
fprintf('\n12 V (D = %.2f): eta_max = %.1f %% ที่ tau = %.4f N m, w = %.1f rad/s (%.0f rpm), I = %.2f A, Pout = %.2f W\n', ...
        g12.D, 100*etaMax, tau(im), w(im), w(im)*60/(2*pi), I(im), Pout(im));
fprintf('    no-load w0 = %.1f rad/s, I0 = %.2f A ; stall tau = %.4f N m, I_s = %.2f A\n', ...
        g12.w0, g12.I0, g12.mean_tau, g12.mean_I);

%% 5) efficiency vs duty & PWM frequency: eta_max = (1 - sqrt(I0/Is))^2
F = unique(sm.Freq)';
fig = newFig();  ax = axes(fig);  hold(ax, 'on');
effT = table();
for j = 1:numel(F)
    r = sm(sm.Freq == F(j) & sm.PWM > 0 & sm.mean_w_last > 1, :);
    [tf2, l2] = ismember(round(r.PWM, 2), round(G.D, 2));
    r = r(tf2, :);  Is = G.mean_I(l2(tf2));
    I0 = (off - r.mean_I) / k;
    e = (1 - sqrt(I0 ./ Is)).^2;
    plot(ax, 100*r.PWM, 100*e, '-o', 'LineWidth', 2, 'MarkerSize', 7, 'Color', C(j,:), ...
         'MarkerFaceColor', C(j,:), 'DisplayName', sprintf('%g Hz', F(j)));
    effT = [effT; table(repmat(F(j), numel(e), 1), r.PWM, I0, Is, e, ...
            'VariableNames', {'Freq', 'D', 'I0_A', 'Is_A', 'eta_max'})]; %#ok<AGROW>
end
style(ax, 'Maximum efficiency vs duty cycle and PWM frequency', ...
      'Duty cycle (\%)', '$\eta_{max} = (1-\sqrt{I_0/I_{stall}})^2$ (\%)');
legend(ax, 'Location', 'southeast', 'Interpreter', 'latex', 'FontSize', 12);
saveFig(fig, outDir, 'dc_efficiency_vs_duty_freq');
writetable(effT, fullfile(outDir, 'dc_efficiency_table.csv'));
disp(unstack(effT(:, {'Freq', 'D', 'eta_max'}), 'eta_max', 'Freq'));

%% 6) signal conditioning ของกระแส (raw ADC -> offset -> เฉลี่ย -> A)
kk = find([S.raw.Freq] == 2000 & abs([S.raw.PWM] - 0.5) < 1e-6, 1);
t = S.raw(kk).t_i;  a = S.raw(kk).i_adc;
fig = newFig([100 100 900 750]);  tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
ax = nexttile(tl);  hold(ax, 'on');
plot(ax, t, a, 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'DisplayName', 'Raw ADC (1 kHz)');
plot(ax, t, movmean(a, 100), 'Color', C(1,:), 'LineWidth', 2.5, 'DisplayName', '100 ms moving average');
yline(ax, off, 'k--', 'LineWidth', 1.5, 'DisplayName', sprintf('Offset (PWM = 0) = %.1f', off));
xregion(ax, 2, t(end), 'FaceColor', C(3,:), 'FaceAlpha', 0.1, 'DisplayName', 'Averaging window');
style(ax, 'Current signal conditioning (PWM 2 kHz, $D$ = 0.5)', '', 'ADC count');
legend(ax, 'Location', 'southeast', 'Interpreter', 'latex', 'FontSize', 11);
ax = nexttile(tl);  hold(ax, 'on');
plot(ax, t, (off - movmean(a, 100)) / k, 'Color', C(2,:), 'LineWidth', 2.5);
style(ax, sprintf('$I = (ADC_{offset} - ADC)\\cdot\\frac{3.3}{4095}\\cdot\\frac{1}{S}$, $S$ = %.0f mV/A', 1000*P.sens), ...
      'Time (s)', 'Current (A)');
saveFig(fig, outDir, 'dc_current_conditioning');

M.P = P;  M.G = G;  M.Kt_mech = Kt_mech;  M.Ke_el = Ke_el;  M.R = R_mean;  M.I_fric = I_fric;
save(fullfile(outDir, 'dc_motor_constants.mat'), 'M');
end

% ======================= helpers =======================
function note(ax, P, y)
if nargin < 3, y = 0.02; end
text(ax, 0.99, y, sprintf('$V_s$ = %g V, $r$ = %g mm; $S$ = %g mV/A (datasheet)', P.Vs, 1000*P.r_arm, 1000*P.sens), ...
     'Units', 'normalized', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', ...
     'Interpreter', 'latex', 'FontSize', 11, 'Color', [0.35 0.35 0.35]);
end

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
