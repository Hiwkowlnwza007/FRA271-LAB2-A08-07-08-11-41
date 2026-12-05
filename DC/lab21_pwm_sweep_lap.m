%% FRA271 Lab 2.1 - PWM sweep แบบ LOCKED ANTI-PHASE (LAP)
%  ดัดแปลงจาก lab21_pwm_sweep.m (Sign-Magnitude) ให้ผลเทียบกันได้
%  ต่อสาย LAP (MDD20A): PWM -> 3.3V ค้าง (HIGH), DIR -> PC7, ถอดสาย PC6
%  duty ที่ DIR: 0 = เต็มทางหนึ่ง, 0.5 = หยุด, 1 = เต็มอีกทาง -> เทียบ SM ด้วย duty_eq = 2*duty - 1
%  ค่า "หยุด" = 0.5 ทุกจุด (ห้ามใช้ 0 = หมุนเต็มที่)
%  v2: ไม่หยุดที่ 0.5 ระหว่างแต่ละครั้งแล้ว (เบรกจากความเร็วเต็มทำบอร์ดหลุด) -> วัดเรียง 0.5 -> 1 แล้ว 0.45 -> 0
%      เปลี่ยน duty ทีละ <= 0.05 (rampTo) และหยุดทันทีถ้า i_adc = 0 (บอร์ดหลุด)
%  ขั้น 0: ทดสอบความปลอดภัยก่อน (0.5 หยุดจริงไหม / หลัง sim จบมอเตอร์หยุดไหม) - เตรียมดึงปลั๊ก 24V
%
% ---- ส่วนหัวเดิม (SM) ----
%  ที่แต่ละความถี่ PWM และแต่ละ duty (-1 ... 1) วัด 3 ครั้ง
%   - w : ใช้ "ค่าสุดท้าย" ของแต่ละครั้ง (ไม่เฉลี่ยในครั้งนั้น)  -> เฉลี่ย 3 ครั้ง = 1 จุด
%   - I : ใช้ค่าเฉลี่ยช่วงนิ่งของแต่ละครั้ง (กระแสมี ripple จาก PWM) -> เฉลี่ย 3 ครั้ง = 1 จุด
%  ได้ 2 กราฟ: w vs duty และ I vs duty โดยมี 1 เส้นต่อ 1 ความถี่
%
%  สิ่งที่ต้องมีใน MotorXploer.slx
%   1) Constant ก่อน Gain (-K-)          -> Value = pwm_cmd      (ทำแล้ว)
%   2) Constant "Motor Frequency" (2000) -> Value = pwm_freq     (** ต้องเพิ่ม **)
%   3) To Workspace หลัง butter          -> w_filt , Timeseries  (ทำแล้ว)
%   4) To Workspace ที่ Current (PA1)    -> i_adc  , Timeseries  (ทำแล้ว)
%   5) To Workspace ที่ Motor Angular Velocity (ก่อน double/butter)
%                                        -> w_raw  , Timeseries  (** แนะนำมาก **)
%      ใช้เทียบว่าค่า w ที่ผิดปกติมาจาก encoder หรือจากฟิลเตอร์

clear; clc;

%% ---------------- ตั้งค่า ----------------
mdl        = 'MotorXploer';
freq_list  = 2000;                    % [Hz] LAP: วัดความถี่เดียว เทียบกับ SM ที่ 2 kHz
pwm_list   = round(0:0.05:1, 2);      % LAP: duty 0 ... 1 (0.5 = หยุด) -> duty_eq = 2*duty-1 = -1:0.1:1
stop_cmd   = 0.5;                     % LAP: ค่าหยุด
n_rep      = 3;                       % จำนวนครั้งต่อจุด
T_run      = 4;                       % เวลารันต่อครั้ง [s]
T_settle   = 2;                       % กระแส: เฉลี่ยตั้งแต่เวลานี้ถึงจบ [s]
T_rest     = 1.5;                     % สั่ง PWM = 0 ก่อนวัดแต่ละครั้ง [s]
w_source   = 'w_filt';                % ใช้ค่า w จาก 'w_filt' (หลัง butter) หรือ 'w_raw' (ก่อนกรอง)
w_mode     = 'tail';                  % 'tail' = เฉลี่ยช่วง T_tail วินาทีสุดท้าย (แนะนำ เพราะ w กระเพื่อมเป็นคาบ)
                                      % 'last' = ใช้ sample สุดท้ายจุดเดียว
T_tail     = 1.5;                     % ความยาวช่วงท้ายที่ใช้เฉลี่ย [s] (ควรครอบหลายคาบของการกระเพื่อม)
w_sign     = -1;                      % encoder นับกลับทิศกับ duty (+duty ได้ w ติดลบ) -> คูณ -1 ให้ทิศตรงกัน

% แปลง ADC -> A (ใส่หลัง calibrate; ถ้ายังไม่มีให้ปล่อย NaN = ใช้ค่า ADC)
Vref         = 3.3;
adc_max      = 4095;
sens_V_per_A = NaN;                   % [V/A]

pwm_cmd  = 0;                         % ให้ตัวแปรมีใน workspace (บล็อก Constant อ้างถึง)
pwm_freq = freq_list(1);
load_system(mdl);

%% ---------------- ขั้น 0: ทดสอบความปลอดภัย LAP ----------------
fprintf('ขั้น 0: ทดสอบ LAP (เตรียมดึงปลั๊ก 24V ถ้ามอเตอร์หมุนเต็มที่ค้าง)\n');
input('  จะสั่ง 0.5 (ควรหยุดนิ่ง) 3 s -> กด Enter ', 's');
o0 = runOnce(mdl, stop_cmd, pwm_freq, 3);
[~, ia0] = getSig(o0, 'i_adc');
if mean(ia0(isfinite(ia0))) < 100
    error('i_adc = %.1f -> บอร์ดไม่ส่งข้อมูล: ดึงปลั๊ก 24V, กด Reset บอร์ด (หรือถอด-เสียบ USB) แล้วรันใหม่', mean(ia0(isfinite(ia0))));
end
fprintf('  สื่อสารกับบอร์ดได้ (i_adc = %.1f)\n', mean(ia0(isfinite(ia0))));
[~, w0] = getSig(o0, 'w_filt');
fprintf('  ที่ 0.5: w ท้าย = %.1f rad/s (|w| < 15 ถือว่าหยุด; LAP 50%% อาจไม่สมดุลเป๊ะ)\n', lastFinite(w0));
if abs(lastFinite(w0)) > 15
    error('0.5 ไม่หยุด (w = %.1f rad/s) -> ตรวจสาย LAP: MDD20A PWM1 <- 3V3, DIR1 <- PC7, GND ร่วม', lastFinite(w0));
end
input('  จะสั่ง 0.7 นาน 3 s แล้ว sim จบ -> ดูว่าหลังจบมอเตอร์ทำอะไร, กด Enter ', 's');
o7 = runOnce(mdl, 0.7, pwm_freq, 3);
[~, w7] = getSig(o7, 'w_filt');
fprintf('  ที่ 0.7: |w| ท้าย = %.1f rad/s\n', abs(lastFinite(w7)));
if abs(lastFinite(w7)) < 5
    error('สั่ง 0.7 แล้วมอเตอร์ไม่หมุน -> ตรวจสาย LAP: MDD20A PWM1 <- 3.3V, DIR1 <- PC7, GND ร่วม');
end
a = lower(strtrim(input('  หลัง sim จบ มอเตอร์: s = หยุด, k = หมุนค้างความเร็วเดิม, f = หมุนเต็มที่: ', 's')));
runOnce(mdl, stop_cmd, pwm_freq, 2);
if strcmp(a, 'f')
    error('หลัง sim จบ PC7 ตกเป็น 0 -> มอเตอร์หมุนเต็มที่ ห้ามรัน sweep แบบนี้ (แจ้งให้แก้สคริปต์)');
end
fprintf('  ผ่าน (หลังจบ = %s)\n', a);

n_total = numel(freq_list) * numel(pwm_list) * n_rep;
fprintf('จะวัดทั้งหมด %d ครั้ง (%d ความถี่ x %d duty x %d ซ้ำ)\n', ...
        n_total, numel(freq_list), numel(pwm_list), n_rep);

%% ---------------- วัด offset ของ current sensor ----------------
fprintf('วัด offset ของ current sensor (LAP หยุด = 0.5) ...\n');
out = runOnce(mdl, stop_cmd, pwm_freq, T_run);
[ti, ia] = getSig(out, 'i_adc');
I_offset_adc = mean(ia(ti >= T_settle & isfinite(ia)));
fprintf('  offset = %.1f ADC\n', I_offset_adc);
has_wraw = ismember('w_raw', out.who);
if ~has_wraw
    fprintf('  (ไม่มี w_raw ใน output - แนะนำให้เพิ่ม To Workspace ก่อน butter)\n');
end

%% ---------------- วนวัด ----------------
rows = [];
raw  = [];
k_run = 0;
t_start = tic;
stamp = datestr(now, 'yyyymmdd_HHMMSS');
seq = [round(0.5:0.05:1, 2), round(0.45:-0.05:0, 2)];   % เรียงให้ความเร็วเปลี่ยนทีละน้อย
cur = stop_cmd;                                         % duty ที่สั่งอยู่ตอนนี้

try
    for f = freq_list
        fprintf('\n===== ความถี่ PWM = %g Hz =====\n', f);
        for r = 1:n_rep
            for d = seq
                k_run = k_run + 1;
                fprintf('[%3d/%3d] f = %5g Hz  PWM = %5.2f  ครั้งที่ %d ... ', k_run, n_total, f, d, r);
                cur = rampTo(mdl, cur, d, f);

                tic;
                out = runOnce(mdl, d, f, T_run);
                t_wall = toc;
                cur = d;

                [tw, wf] = getSig(out, 'w_filt');
                [ti, ia] = getSig(out, 'i_adc');
                if has_wraw
                    [tr, wr] = getSig(out, 'w_raw');
                else
                    tr = []; wr = [];
                end

                mi = ti >= T_settle & isfinite(ia);
                if ~any(mi) || mean(ia(mi)) < 100
                    error('LAP:lost', 'i_adc = %.1f -> บอร์ดหยุดส่งข้อมูล (กด Reset บอร์ดแล้วรันใหม่)', mean(ia(mi)));
                end

                s.Freq        = f;
                s.PWM         = d;
                s.Rep         = r;
                s.w_filt_last = lastFinite(wf);
                s.w_raw_last  = lastFinite(wr);
                s.i_adc_mean  = mean(ia(mi));
                s.i_adc_std   = std(ia(mi));
                s.Ts_est      = median(diff(tw));
                s.T_wall      = t_wall;
                s.w_filt_tail = tailMean(tw, wf, T_tail);
                s.w_raw_tail  = tailMean(tr, wr, T_tail);
                key = [w_source '_' w_mode];
                s.w_last = w_sign * s.(key);
                rows = [rows; s];                                         %#ok<AGROW>
                raw  = [raw; struct('Freq', f, 'PWM', d, 'Rep', r, 't', tw, ...
                        'w_filt', wf, 'w_raw', wr, 't_i', ti, 'i_adc', ia)]; %#ok<AGROW>

                t_el  = toc(t_start);
                t_eta = t_el / k_run * (n_total - k_run);
                fprintf('w = %.3f rad/s, I = %.1f ADC  | เหลือ ~%.0f นาที\n', ...
                        s.w_last, s.i_adc_mean, t_eta/60);
            end
            save(['lab21_lap_partial_' stamp '.mat'], 'rows', 'raw', 'I_offset_adc');
        end
        cur = rampTo(mdl, cur, stop_cmd, f);
    end
catch ME
    fprintf('\n');
    if ~strcmp(ME.identifier, 'LAP:lost')
        try
            rampTo(mdl, cur, stop_cmd, pwm_freq);
        catch
        end
    end
    save(['lab21_lap_partial_' stamp '.mat'], 'rows', 'raw', 'I_offset_adc');
    fprintf('\n!! หยุด - ข้อมูลที่วัดได้ถูกบันทึกใน lab21_lap_partial_%s.mat\n', stamp);
    fprintf('!! ถ้ามอเตอร์ยังหมุน ดึงปลั๊ก 24V แล้วกด Reset บอร์ด\n');
    rethrow(ME);
end

results = struct2table(rows);
results.PWM_LAP = results.PWM;
results.PWM = round(2*results.PWM - 1, 2);   % duty เทียบเท่า SM (-1..1) ใช้พล็อต/สรุป
fprintf('\nเสร็จ ใช้เวลาทั้งหมด %.1f นาที\n', toc(t_start)/60);

%% ---------------- กระแส: ADC -> A ----------------
if ~isnan(sens_V_per_A)
    k_A = (Vref/adc_max) / sens_V_per_A;
    results.I = (results.i_adc_mean - I_offset_adc) * k_A;
    I_label = 'Current (A)';
else
    results.I = results.i_adc_mean;
    I_label = 'Current (ADC)';
end

%% ---------------- เฉลี่ย 3 ครั้ง -> 1 จุดต่อ (ความถี่, duty) ----------------
summary = groupsummary(results, {'Freq', 'PWM'}, {'mean', 'std'}, {'w_last', 'I'});
disp(summary);

%% ---------------- ตรวจความผิดปกติ ----------------
if any(abs(results.T_wall - T_run) > 0.5*T_run + 3)
    warning('เวลาจริงต่างจาก T_run มาก -> Simulink อาจไม่ได้รันแบบ real-time (เปิด Simulation Pacing)');
end
big = abs(results.PWM) >= 0.5;
if any(big) && max(abs(results.w_last(big))) < 1
    warning(['|w| ที่ duty >= 0.5 น้อยกว่า 1 rad/s ทั้งหมด (datasheet: 70 rpm ~ 7.3 rad/s ที่ 12 V) ' ...
             '-> สัญญาณความเร็วน่าจะผิด ตรวจ encoder / บล็อก butter / เทียบ w_raw_last กับ w_filt_last']);
end
if has_wraw
    fprintf('เทียบ w ก่อน-หลังกรอง (ค่าสุดท้าย, เฉลี่ยทุกครั้ง): raw = %.3f, filt = %.3f rad/s\n', ...
            mean(abs(results.w_raw_last), 'omitnan'), mean(abs(results.w_filt_last), 'omitnan'));
end

%% ---------------- บันทึกไฟล์ ----------------
save(['lab21_lap_' stamp '.mat'], 'results', 'summary', 'raw', 'I_offset_adc', ...
     'freq_list', 'pwm_list', 'stop_cmd', 'T_run', 'T_settle', 'w_source');
writetable(results, ['lab21_lap_' stamp '.csv']);
writetable(summary, ['lab21_lap_summary_' stamp '.csv']);

%% ---------------- กราฟ ----------------
figure('Name', 'Lab 2.1: Duty x Frequency');
tiledlayout(2, 1);

nexttile; hold on;
for f = freq_list
    m = summary.Freq == f;
    errorbar(summary.PWM(m), summary.mean_w_last(m), summary.std_w_last(m), 'o-', ...
             'LineWidth', 1.2, 'DisplayName', sprintf('%g Hz', f));
end
xlabel('Equivalent duty 2d_{LAP} - 1'); ylabel('\omega (rad/s)'); grid on; xlim([-1.05 1.05]);
title(sprintf('\\omega (%s, %s; เฉลี่ย 3 ครั้ง \\pm SD) vs Duty', strrep(w_source, '_', '\_'), w_mode), ...
      'Interpreter', 'tex');
legend('Location', 'best');

nexttile; hold on;
for f = freq_list
    m = summary.Freq == f;
    errorbar(summary.PWM(m), summary.mean_I(m), summary.std_I(m), 'o-', ...
             'LineWidth', 1.2, 'DisplayName', sprintf('%g Hz', f));
end
if isnan(sens_V_per_A)
    yline(I_offset_adc, '--', 'offset (I = 0)', 'HandleVisibility', 'off');
end
xlabel('Equivalent duty 2d_{LAP} - 1'); ylabel(I_label); grid on; xlim([-1.05 1.05]);
title('กระแส (เฉลี่ยช่วงนิ่ง, เฉลี่ย 3 ครั้ง \pm SD) vs Duty');
legend('Location', 'best');

%% ======================= ฟังก์ชันช่วย =======================
function out = runOnce(mdl, duty, freq, T)
    in = Simulink.SimulationInput(mdl);
    in = in.setVariable('pwm_cmd', duty);
    in = in.setVariable('pwm_freq', freq);
    in = in.setModelParameter('StopTime', num2str(T));
    % ปิดคำเตือนที่ไม่มีผลกับผลการวัด (ตั้งเฉพาะตอนสคริปต์รัน ไม่แก้ไฟล์ .slx)
    in = in.setModelParameter('InheritedTsInSrcMsg', 'none', ...       % source sample time = -1
                              'ParameterPrecisionLossMsg', 'none');    % ค่าพารามิเตอร์ถูกปัดเป็น single
    n_try = 3;
    for attempt = 1:n_try
        try
            % evalc เก็บข้อความที่ Waijung พิมพ์ออกมา (เช่น auto port configuration failed)
            % ไม่ให้ขึ้นใน Command Window ส่วน error จริงยังแสดงตามปกติ
            evalc('out = sim(in);');
            return
        catch ME
            fprintf('\n   ! sim error (ลองครั้งที่ %d/%d): %s\n', attempt, n_try, ME.message);
            if attempt == n_try
                rethrow(ME);
            end
            pause(1);
        end
    end
end

function cur = rampTo(mdl, cur, target, freq)
    % เปลี่ยน duty ทีละ 0.05 (0.3 s ต่อขั้น) ไม่ให้กระแสกระชากตอนเร่ง/เบรก
    n = ceil(round(abs(target - cur) / 0.05, 6)) - 1;
    for k = 1:n
        runOnce(mdl, cur + (target - cur) * k / (n + 1), freq, 0.3);
    end
    cur = target;
end

function [t, y] = getSig(out, name)
    if ~ismember(name, out.who)
        error(['ไม่พบตัวแปร "%s" ใน output -> ตรวจชื่อ Variable name ของบล็อก To Workspace\n' ...
               'ตัวแปรที่ Simulink ส่งออกมาจริงคือ: %s'], name, strjoin(out.who, ', '));
    end
    s = out.get(name);
    if isa(s, 'timeseries')
        t = s.Time;  y = squeeze(s.Data);
    elseif isstruct(s)
        t = s.time;  y = squeeze(s.signals.values);
    else
        t = out.tout; y = s;
    end
    t = double(t(:));
    y = double(y(:));
end

function v = tailMean(t, y, T_tail)
    % ค่าเฉลี่ยของช่วง T_tail วินาทีสุดท้าย (ข้าม NaN/Inf)
    if isempty(y)
        v = NaN;
        return
    end
    m = t >= (t(end) - T_tail) & isfinite(y);
    v = mean(y(m));
end

function v = lastFinite(y)
    % ค่าสุดท้ายที่เป็นตัวเลขจริง (ข้าม NaN/Inf ที่อาจหลุดมาจาก serial)
    k = find(isfinite(y), 1, 'last');
    if isempty(k)
        v = NaN;
    else
        v = y(k);
    end
end
