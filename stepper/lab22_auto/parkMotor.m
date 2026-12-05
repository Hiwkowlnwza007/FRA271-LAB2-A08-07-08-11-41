function parkMotor()
% parkMotor  สั่ง f = 0 และ EN = 1 (ปิดไดรเวอร์) ใช้ตอนหยุดกลางคันหรือก่อนเลิกทดลอง
C = labConfig();
if ~bdIsLoaded(C.model), open_system(C.model); end
assignin('base', 'prof',   [0 0; 0.5 0]);
assignin('base', 'enProf', [0 1; 0.5 1]);
assignin('base', 'Tstop',  0.5);
assignin('base', 'M0', 0);  assignin('base', 'M1', 0);
assignin('base', 'M2', 0);  assignin('base', 'DIR', 0);
dcOff();
set_param(C.model, 'SimulationCommand', 'start');
t0 = tic;
while ~strcmp(get_param(C.model, 'SimulationStatus'), 'stopped') || toc(t0) < 1
    if toc(t0) > 30, break; end
    pause(0.1);
end
fprintf('ปิดไดรเวอร์แล้ว (EN = 1)\n');
end
