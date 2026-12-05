%% FRA271 Lab 2.1 - PWM sweep (Duty x Frequency)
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
freq_list  = [500 2000 8000 20000];   % [Hz] ความถี่ PWM (MDD20A รับได้สูงสุด 20 kHz)
pwm_list   = round(-1:0.1:1, 2);      % duty -1 ... 1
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

n_total = numel(freq_list) * numel(pwm_list) * n_rep;
fprintf('จะวัดทั้งหมด %d ครั้ง (%d ความถี่ x %d duty x %d ซ้ำ)\n', ...
        n_total, numel(freq_list), numel(pwm_list), n_rep);

%% ---------------- วัด offset ของ current sensor ----------------
fprintf('วัด offset ของ current sensor (PWM = 0) ...\n');
out = runOnce(mdl, 0, pwm_freq, T_run);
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

try
    for f = freq_list
        fprintf('\n===== ความถี่ PWM = %g Hz =====\n', f);
        for d = pwm_list
            for r = 1:n_rep
                k_run = k_run + 1;
                fprintf('[%3d/%3d] f = %5g Hz  PWM = %5.2f  ครั้งที่ %d\n', k_run, n_total, f, d, r);

                fprintf('   หยุดมอเตอร์ ... ');
                runOnce(mdl, 0, f, T_rest);
                fprintf('เสร็จ | กำลังวัด ... ');

                tic;
                out = runOnce(mdl, d, f, T_run);
                t_wall = toc;

                [tw, wf] = getSig(out, 'w_filt');
                [ti, ia] = getSig(out, 'i_adc');
                if has_wraw
                    [tr, wr] = getSig(out, 'w_raw');
                else
                    tr = []; wr = [];
                end

                mi = ti >= T_settle & isfinite(ia);

                s.Freq        = f;
                s.PWM         = d;
                s.Rep         = r;
                s.w_filt_last = lastFinite(wf);          % ค่าสุดท้ายหลัง butter
                s.w_raw_last  = lastFinite(wr);          % ค่าสุดท้ายก่อนกรอง (NaN ถ้าไม่ได้ log)
                s.i_adc_mean  = mean(ia(mi));            % กระแสเฉลี่ยช่วงนิ่ง (ADC)
                s.i_adc_std   = std(ia(mi));             % ใช้บอก ripple ได้
                s.Ts_est      = median(diff(tw));
                s.T_wall      = t_wall;
                s.w_filt_tail = tailMean(tw, wf, T_tail);    % เฉลี่ยช่วงท้ายหลัง butter
                s.w_raw_tail  = tailMean(tr, wr, T_tail);    % เฉลี่ยช่วงท้ายก่อนกรอง
                key = [w_source '_' w_mode];                 % เช่น 'w_filt_tail'
                s.w_last = w_sign * s.(key);                 % ค่า w ที่ใช้พล็อต/สรุป
                rows = [rows; s];                                         %#ok<AGROW>
                raw  = [raw; struct('Freq', f, 'PWM', d, 'Rep', r, 't', tw, ...
                        'w_filt', wf, 'w_raw', wr, 't_i', ti, 'i_adc', ia)]; %#ok<AGROW>

                % เวลาที่เหลือโดยประมาณ
                t_el  = toc(t_start);
                t_eta = t_el / k_run * (n_total - k_run);
                fprintf('w = %.3f rad/s, I = %.1f ADC  | เหลือ ~%.0f นาที\n', ...
                        s.w_last, s.i_adc_mean, t_eta/60);
            end
        end
        % บันทึกสำรองทุกครั้งที่จบ 1 ความถี่ (ถ้า error ทีหลัง ข้อมูลไม่หาย)
        save(['lab21_sweep_partial_' stamp '.mat'], 'rows', 'raw', 'I_offset_adc');
    end
catch ME
    runOnce(mdl, 0, pwm_freq, 1);
    save(['lab21_sweep_partial_' stamp '.mat'], 'rows', 'raw', 'I_offset_adc');
    fprintf('\n!! หยุดเพราะ error - ข้อมูลที่วัดได้ถูกบันทึกใน lab21_sweep_partial_%s.mat\n', stamp);
    rethrow(ME);
end

runOnce(mdl, 0, pwm_freq, 1);
results = struct2table(rows);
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
save(['lab21_sweep_' stamp '.mat'], 'results', 'summary', 'raw', 'I_offset_adc', ...
     'freq_list', 'pwm_list', 'T_run', 'T_settle', 'w_source');
writetable(results, ['lab21_sweep_' stamp '.csv']);
writetable(summary, ['lab21_sweep_summary_' stamp '.csv']);

%% ---------------- กราฟ ----------------
figure('Name', 'Lab 2.1: Duty x Frequency');
tiledlayout(2, 1);

nexttile; hold on;
for f = freq_list
    m = summary.Freq == f;
    errorbar(summary.PWM(m), summary.mean_w_last(m), summary.std_w_last(m), 'o-', ...
             'LineWidth', 1.2, 'DisplayName', sprintf('%g Hz', f));
end
xlabel('PWM duty'); ylabel('\omega (rad/s)'); grid on; xlim([-1.05 1.05]);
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
xlabel('PWM duty'); ylabel(I_label); grid on; xlim([-1.05 1.05]);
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
