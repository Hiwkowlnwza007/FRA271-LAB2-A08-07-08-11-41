function d = runOne(name, k, prof, opts)
% runOne  รันการทดลอง 1 รอบบนบอร์ดจริง แล้วบันทึกข้อมูลดิบเป็น data/<name>.mat
%   d = runOne(name, k, prof, opts)
%   name : ชื่อไฟล์ เช่น 'stair_m16_D500_r1'
%   k    : โหมด (1, 2, 4, 8, 16, 32)
%   prof : [t f] จาก makeProfile ต้องจบด้วย f = 0 อย่างน้อย 1 s
%   opts : (ไม่บังคับ)
%          .dir = 0/1, .note = ข้อความ, .meta = struct เก็บเพิ่ม, .overwrite = false
%          .monitor = @(tSim, w) -> true เมื่อต้องการหยุดก่อนจบ profile
%                     (เรียกซ้ำระหว่างรัน w = ความเร็วล่าสุดจาก encoder, rad/s)
%          .enable = false เพื่อปิดไดรเวอร์ทั้งรอบ
%   ถ้าหยุดก่อนจบ (monitor) จะเรียก parkMotor ให้หลังบันทึก (f = 0, EN = 1)
if nargin < 4, opts = struct(); end
C = labConfig();
dirv      = getOpt(opts, 'dir', 0);
note      = getOpt(opts, 'note', '');
meta      = getOpt(opts, 'meta', struct());
overwrite = getOpt(opts, 'overwrite', false);
enable    = getOpt(opts, 'enable', true);
monitor   = getOpt(opts, 'monitor', []);

% ---- ตรวจก่อนรัน ----
if ~exist(C.dataDir, 'dir'), mkdir(C.dataDir); end
matFile = fullfile(C.dataDir, [name '.mat']);
if exist(matFile, 'file') && ~overwrite
    error('runOne:exists', '%s มีอยู่แล้ว (ใช้ opts.overwrite = true ถ้าตั้งใจรันทับ)', name);
end
if max(prof(:,2)) > C.fMaxFw
    error('runOne:fmax', 'profile สั่ง %.0f Hz เกิน C.fMaxFw = %.0f Hz', max(prof(:,2)), C.fMaxFw);
end
if prof(end,2) ~= 0 || prof(end,1) - lastNonZeroTime(prof) < 1
    error('runOne:tail', 'profile ต้องจบด้วย f = 0 อย่างน้อย 1 s');
end

Tstop  = prof(end,1);
bits   = modeBits(k);
enProf = [0 0; Tstop - 0.3, 0; Tstop - 0.299, 1; Tstop, 1];   % ปิดไดรเวอร์ 0.3 s สุดท้าย
if ~enable, enProf(:,2) = 1; end

assignin('base', 'prof',   prof);
assignin('base', 'enProf', enProf);
assignin('base', 'Tstop',  Tstop);
assignin('base', 'M0',  bits(1));
assignin('base', 'M1',  bits(2));
assignin('base', 'M2',  bits(3));
assignin('base', 'DIR', dirv);
dcOff();                                   % บล็อกของ DC motor ในโมเดลอ้างถึง pwm_cmd, pwm_freq
evalin('base', 'clear out w fEcho');

% ---- รัน (เหมือนกดปุ่ม Run) ----
if ~bdIsLoaded(C.model), open_system(C.model); end
ensurePort();
state = containers.Map({'done'}, {false});
cleaner = onCleanup(@() abortHandler(C.model, state)); %#ok<NASGU>
fprintf('[%s] %-24s k=%-2d %5.1f s ... ', datestr(now, 'HH:MM:SS'), name, k, Tstop);
t0 = tic;
set_param(C.model, 'SimulationCommand', 'start');
try
    % ครั้งแรกหลังเปิด MATLAB ต้อง compile โมเดลก่อน อาจใช้เวลานาน
    waitStatus(C.model, @(st) ~strcmp(st, 'stopped'), 60, 'simulation ไม่เริ่ม');
catch errStart
    % error ของ Simulink ไปอยู่ที่ Diagnostic Viewer: compile ซ้ำแบบ update เพื่อดึงข้อความออกมา
    reason = 'ไม่พบ error ตอน compile (น่าจะเป็นที่การเชื่อมต่อ COM port / บอร์ด)';
    try
        set_param(C.model, 'SimulationCommand', 'update');
    catch errUpd
        reason = errUpd.message;
    end
    error('runOne:start', '%s\nสาเหตุ: %s\nดูเพิ่มที่ Diagnostic Viewer ของ %s', ...
        errStart.message, reason, C.model);
end

hasMon = ~isempty(monitor);
monWarned = false;
if hasMon
    % To Workspace ไม่มี RuntimeObject (ถูก block reduction ตัดออก) -> อ่านจาก output ของบล็อกที่ป้อนมันแทน
    try
        pc = get_param([C.model '/ToWS_w'], 'PortConnectivity');
        wSrc = pc(1).SrcBlock;  wPort = pc(1).SrcPort + 1;
    catch err
        fprintf('\n   ! หาแหล่งสัญญาณ w ไม่เจอ (%s) รอบนี้จะวิ่งจนจบ profile\n   ', err.message);
        hasMon = false;
    end
end
stoppedEarly = false;  tEarly = NaN;
tRun = NaN;  tEndRun = NaN;
while true
    st = get_param(C.model, 'SimulationStatus');
    if isnan(tRun) && strcmp(st, 'running'), tRun = toc(t0); end
    if strcmp(st, 'stopped'), break; end
    if ~isnan(tRun) && ~strcmp(st, 'running') && isnan(tEndRun), tEndRun = toc(t0); end
    % ---- ตรวจระหว่างรัน: หยุดก่อนจบถ้า monitor ขอ ----
    if hasMon && ~stoppedEarly && strcmp(st, 'running')
        try
            rto = get_param(wSrc, 'RuntimeObject');
            if ~isempty(rto)
                tSim = get_param(C.model, 'SimulationTime');
                wNow = double(rto.OutputPort(wPort).Data);
                if monitor(tSim, wNow(1))
                    stoppedEarly = true;  tEarly = tSim;
                    set_param(C.model, 'SimulationCommand', 'stop');
                end
            end
        catch err
            if ~monWarned
                fprintf('\n   ! อ่านความเร็วระหว่างรันไม่ได้ (%s) รอบนี้จะวิ่งจนจบ profile\n   ', err.message);
                monWarned = true;
            end
            hasMon = false;
        end
    end
    if toc(t0) > Tstop * 5 + 60
        error('runOne:timeout', 'simulation ไม่จบตามเวลา');
    end
    if hasMon, pause(0.01); else, pause(0.05); end
end
wall = toc(t0);
if isnan(tEndRun), tEndRun = wall; end
wallRun = tEndRun - tRun;
state('done') = true;

% ---- ดึงข้อมูล ----
[w, fE] = fetchSignals();
d.name   = name;
d.k      = k;
d.dir    = dirv;
d.N      = C.N;
d.s      = C.s;
d.t      = w.Time(:);
d.w      = double(squeeze(w.Data));   d.w = d.w(:);
d.fEcho  = resampleTo(fE, d.t);
d.prof   = prof;
d.Tstop  = Tstop;
d.stoppedEarly = stoppedEarly;
d.tEarly = tEarly;
d.tEnd   = d.t(end);
d.wall   = wall;
d.wallRun = wallRun;
d.rtRatio = wallRun / d.tEnd;     % 1 = real time
d.when   = datestr(now, 'yyyy-mm-dd HH:MM:SS');
d.note   = note;
d.meta   = meta;
save(matFile, '-struct', 'd');

% ---- ตรวจคุณภาพข้อมูล ----
if all(d.w == 0) && all(d.fEcho == 0)
    if stoppedEarly, parkMotor(); end
    error('runOne:noboard', ['ไม่ได้รับข้อมูลจากบอร์ดเลย (w และ fEcho เป็น 0 ทั้งรอบ, บันทึกไว้ที่ %s)\n' ...
        '- เช็ค COM port: setComPort (หา ST-Link เอง) หรือ setComPort(''COM9'')\n' ...
        '- กด Reset บนบอร์ด / เช็คว่า flash motorxplorer.bin แล้ว (ไฟ LED กระพริบ 1 Hz)\n' ...
        '- ปิด MotorXploer.slx หรือ MATLAB อื่นที่ใช้ port เดียวกัน'], matFile);
end
if abs(wallRun - d.tEnd) > max(0.05 * d.tEnd, 1.0)
    warning('runOne:realtime', ['simulation วิ่ง %.2f s จริง ต่อ %.2f s ของ simulation ' ...
        'ไม่ใช่ real time (เปิด Simulation Pacing)'], wallRun, d.tEnd);
end
mChk = d.t > 0.3;
tc = d.t(mChk);
pv = [interp1(prof(:,1), prof(:,2), tc - 0.05, 'linear', 0), ...
      interp1(prof(:,1), prof(:,2), tc,        'linear', 0), ...
      interp1(prof(:,1), prof(:,2), tc + 0.05, 'linear', 0)];
fe = d.fEcho(mChk);
fMismatch = max([0; max(min(pv, [], 2) - fe, 0) + max(fe - max(pv, [], 2), 0)]);
if fMismatch > 0.02 * max(prof(:,2)) + 1
    warning('runOne:echo', 'fEcho ต่างจาก profile สูงสุด %.0f Hz ให้ตรวจขีดจำกัดของ firmware', fMismatch);
end

if stoppedEarly
    fprintf('หยุดก่อนจบที่ t = %.2f s ... ', tEarly);
    parkMotor();
end
appendLog(C.logFile, d);
end

% ========================================================================
function abortHandler(mdl, state)
% เรียกตอนออกจาก runOne: ถ้ายังไม่จบปกติ (เช่นกด Ctrl+C) ให้หยุดและปิดไดรเวอร์
if state('done'), return; end
fprintf('\nหยุดกลางคัน: สั่งหยุด simulation และปิดไดรเวอร์\n');
try
    if ~strcmp(get_param(mdl, 'SimulationStatus'), 'stopped')
        set_param(mdl, 'SimulationCommand', 'stop');
        waitStatus(mdl, @(st) strcmp(st, 'stopped'), 20, 'หยุดไม่ได้');
    end
    parkMotor();
catch err
    fprintf('ปิดไดรเวอร์ไม่สำเร็จ (%s) ให้กด Reset บนบอร์ดหรือถอดไฟ 24V\n', err.message);
end
end

function ensurePort()
% ตั้ง COM port ครั้งแรกของแต่ละ MATLAB session (และเมื่อเปิดโมเดลใหม่)
persistent done
if isempty(done) || ~done
    setComPort();
    done = true;
end
end

function v = getOpt(s, f, def)
if isfield(s, f), v = s.(f); else, v = def; end
end

function t = lastNonZeroTime(prof)
i = find(prof(:,2) ~= 0, 1, 'last');
if isempty(i), t = 0; else, t = prof(i+1,1); end
end

function waitStatus(mdl, cond, timeout, msg)
t0 = tic;
while ~cond(get_param(mdl, 'SimulationStatus'))
    if toc(t0) > timeout
        error('runOne:timeout', '%s (รอนานเกิน %.0f s)', msg, timeout);
    end
    pause(0.1);
end
end

function [w, fE] = fetchSignals()
if evalin('base', 'exist(''out'', ''var'')')
    out = evalin('base', 'out');
    w  = out.get('w');
    fE = out.get('fEcho');
else
    w  = evalin('base', 'w');
    fE = evalin('base', 'fEcho');
end
if isempty(w) || isempty(fE)
    error('runOne:nodata', 'ไม่พบข้อมูล w หรือ fEcho (เช็คว่ารัน setupAutoModel แล้ว)');
end
end

function y = resampleTo(ts, t)
y = interp1(ts.Time(:), double(squeeze(ts.Data)), t, 'previous', 'extrap');
y = y(:);
end

function appendLog(logFile, d)
isNew = ~exist(logFile, 'file');
fid = fopen(logFile, 'a');
if fid < 0, warning('เปิด log ไม่ได้: %s', logFile); return; end
if isNew
    fprintf(fid, 'when,name,k,dir,Tstop_s,tEnd_s,stoppedEarly,wallRun_s,maxF_Hz,note\n');
end
fprintf(fid, '%s,%s,%d,%d,%.3f,%.3f,%d,%.3f,%.1f,"%s"\n', d.when, d.name, d.k, d.dir, ...
    d.Tstop, d.tEnd, d.stoppedEarly, d.wallRun, max(d.prof(:,2)), strrep(d.note, '"', ''''));
fclose(fid);
end
