function setupAutoModel()
% setupAutoModel  สร้าง MotorXploer_auto.slx จาก MotorXploer.slx (รันครั้งเดียว)
%   ไฟล์ต้นฉบับไม่ถูกแก้ สิ่งที่เปลี่ยนในไฟล์ใหม่:
%   1) Stepper Frequency (Constant) -> From Workspace ตัวแปร prof
%   2) EN (Constant)                -> From Workspace ตัวแปร enProf
%      (สคริปต์ตั้ง EN = 1 ช่วงท้ายทุกรอบ ไดรเวอร์จึงปิดเองหลังจบ)
%   3) M0, M1, M2, DIR              -> อ่านค่าจากตัวแปรชื่อเดียวกัน
%   4) PWM Range = 0 (DC motor ไม่ทำงาน)
%   5) To Workspace: w (Motor Angular Velocity), fEcho (Stepper Frequency echo) แบบ Timeseries
%   6) Stop time = ตัวแปร Tstop
C = labConfig();
src = C.srcModel;  dst = C.model;

if ~exist([src '.slx'], 'file')
    error('ไม่พบ %s.slx ให้ cd ไปโฟลเดอร์ที่มีไฟล์ หรือ addpath ก่อน', src);
end
if bdIsLoaded(dst), close_system(dst, 0); end
if bdIsLoaded(src)
    if strcmp(get_param(src, 'Dirty'), 'on')
        error('%s เปิดอยู่และมีการแก้ที่ยังไม่ได้ Save ให้ Save หรือปิดก่อน', src);
    end
    close_system(src, 0);
end

% Save As เป็นไฟล์ใหม่ในโฟลเดอร์ของโค้ดนี้
here = fileparts(mfilename('fullpath'));
dstFile = fullfile(here, [dst '.slx']);
if exist(dstFile, 'file'), delete(dstFile); end
load_system(src);
save_system(src, dstFile);          % โมเดลใน memory เปลี่ยนชื่อเป็น dst
mdl = dst;

% 1-2) Constant -> From Workspace
replaceWithFromWs(mdl, 'Stepper Frequency', 'StepperProfile', 'prof',   'on');
replaceWithFromWs(mdl, 'EN',                'ENProfile',      'enProf', 'off');

% 3) ตัวแปรของ M0 M1 M2 DIR
names = {'M0', 'M1', 'M2', 'DIR'};
for i = 1:numel(names)
    set_param([mdl '/' names{i}], 'Value', names{i});
end

% 4) ปิด DC motor
set_param([mdl '/PWM Range'], 'Value', '0');

% 5) To Workspace จาก Host Serial Rx1 (out2 = ความเร็ว, out6 = echo)
addToWs(mdl, 'Host Serial Rx1', 2, 'w');
addToWs(mdl, 'Host Serial Rx1', 6, 'fEcho');

% 6) ตั้งค่าการรัน
set_param(mdl, 'StopTime', 'Tstop', ...
    'ReturnWorkspaceOutputs', 'on', 'ReturnWorkspaceOutputsName', 'out');

save_system(mdl);
fprintf('สร้าง %s แล้ว เปิดดูได้ด้วย open_system(''%s'')\n', dstFile, mdl);
fprintf('ต่อไป: ตั้ง COM port ในบล็อก Host Serial ทั้ง 3 ตัว แล้ว Save\n');
fprintf('และปิดไฟล์ %s ต้นฉบับก่อนรันสคริปต์ (ใช้ COM port เดียวกัน)\n', src);
end

% ------------------------------------------------------------------------
function replaceWithFromWs(mdl, oldName, newName, varName, interp)
blk = [mdl '/' oldName];
pos = get_param(blk, 'Position');
ph  = get_param(blk, 'PortHandles');
ln  = get_param(ph.Outport(1), 'Line');
dstPorts = get_param(ln, 'DstPortHandle');
delete_line(ln);
delete_block(blk);
nb = add_block('simulink/Sources/From Workspace', [mdl '/' newName], ...
    'Position', pos);
set_param(nb, 'VariableName', varName, 'SampleTime', '0.001', ...
    'Interpolate', interp, 'OutputAfterFinalValue', 'Holding final value');
nph = get_param(nb, 'PortHandles');
for p = dstPorts(:)'
    add_line(mdl, nph.Outport(1), p, 'autorouting', 'on');
end
end

function addToWs(mdl, srcName, port, varName)
ph = get_param([mdl '/' srcName], 'PortHandles');
op = ph.Outport(port);
p  = get_param(op, 'Position');                 % [x y] ของพอร์ต
x0 = p(1) + 260;                                % วางขวาของ Display เดิม
nb = add_block('simulink/Sinks/To Workspace', [mdl '/ToWS_' varName], ...
    'Position', [x0, p(2) - 12, x0 + 90, p(2) + 12]);
set_param(nb, 'VariableName', varName, 'SaveFormat', 'Timeseries', ...
    'SampleTime', '-1', 'MaxDataPoints', 'inf');
nph = get_param(nb, 'PortHandles');
add_line(mdl, op, nph.Inport(1), 'autorouting', 'on');
end
