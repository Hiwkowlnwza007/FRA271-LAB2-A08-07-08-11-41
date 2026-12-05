function C = labConfig()
% labConfig  ค่าตั้งต้นของการทดลอง Lab 2.2 (Stair test) แก้ที่ไฟล์นี้ไฟล์เดียว

% ---- โมเดล ----
C.srcModel = 'MotorXploer';        % ไฟล์ต้นฉบับจาก GitHub (ไม่ถูกแก้)
C.model    = 'MotorXploer_auto';   % ไฟล์ที่ setupAutoModel สร้างให้
C.comPort  = 'stlink';             % 'stlink' = หา port ของ ST-Link เอง หรือระบุ เช่น 'COM9'
                                   % (ห้ามใช้ <auto> ของ Waijung: ใช้ไม่ได้บนเครื่องนี้)

% ---- ค่าคงที่ของมอเตอร์ ----
% มอเตอร์ 11HS3410: 1.8 deg, 1.0 A, 4.0 ohm; DRV8825 Vref = 0.50 V (current limit 1.0 A)
C.N = 200;          % full steps ต่อรอบ
C.s = 1;            % ทิศของ encoder เทียบกับ DIR = 0 (+1 หรือ -1) ถูกแทนด้วย data/calib.mat ถ้ามี

% ---- การออกแบบการทดลอง ----
C.modes     = [1 2 4 8 16 32];        % k: 1 = Full, 2 = Half, 4..32 = Microstep
C.fList     = 250:250:5000;           % Hz ความถี่ STEP ของแต่ละขั้นบันได (เหมือนกันทุกโหมด ทั้ง 2 การทดลอง)
C.reps      = 3;                      % ทำซ้ำต่อเงื่อนไข
C.dir       = 0;                      % ทิศหมุน
% Exp 1: ความเร็วรอบ vs ความถี่ STEP  (dwell ยาว ให้ความเร็วนิ่งก่อนวัด)
C.exp1Dwell = 2.0;                    % s เวลาค้างต่อขั้น
% Exp 2: loss step vs ความเร่ง  (ความเร่ง = 250 Hz / dwell)
C.exp2Dwell = [1.0 0.5 0.2 0.1];      % s เวลาค้างต่อขั้น แต่ละค่า = 1 กราฟ
% ทั้ง 2 การทดลอง
C.idle      = 1.0;                    % s ช่วง f = 0 ก่อนเริ่ม (ไดรเวอร์เปิด, rotor นิ่ง)
C.rampIn    = 0;                      % s ไต่เชิงเส้น 0 -> fList(1) ก่อนขั้นแรก; 0 = กระโดดทันที
C.tail      = 1.5;                    % s ช่วง f = 0 หลังจบ (ปิดไดรเวอร์ 0.3 s สุดท้าย)
C.extraStairs = 5;                    % Exp 1: เมื่อหลุดแล้ว วิ่งต่ออีกกี่ขั้นแล้วหยุด (กันมอเตอร์ร้อน)
C.exp2ExtraStairs = 2;                % Exp 2: หลุดแล้ววิ่งต่ออีก 2 ขั้นแล้วหยุด

% ---- ความปลอดภัย / พัก ----
C.fMaxFw       = 20000;  % Hz ความถี่ STEP สูงสุดที่ยอมสั่ง
C.cooldown     = 5;      % s พักหลังรอบที่ไม่หลุด
C.cooldownLoss = 10;     % s พักหลังรอบที่หลุด (มอเตอร์สั่นค้างช่วงหนึ่ง)

% ---- เกณฑ์ตัดสิน loss step (วิเคราะห์หลังรัน) ----
% แต่ละขั้น: ความเร็วเฉลี่ยจากมุม ในครึ่งหลังของขั้น เทียบกับที่สั่ง
C.lossTol = 0.20;        % ต่างจากที่สั่งเกิน 20% = ขั้นนั้นหลุด

% ---- เกณฑ์ตรวจระหว่างรัน (ใช้แค่ตัดสินใจหยุดก่อน ไม่ใช่ผลการทดลอง) ----
% ประเมินทีละขั้นตอนจบขั้น จากความเร็วเฉลี่ยครึ่งหลังของขั้น (หลักเดียวกับ analyzeStair แต่หลวมกว่า)
C.monMinRpm = 20;        % ไม่ประเมินขั้นที่สั่งช้ากว่านี้ (ความเร็วจาก encoder หยาบเกินไป)
C.monRatio  = 0.6;       % ขั้นที่ได้ต่ำกว่า 60% ของที่สั่ง (หลังเคยตามทันแล้ว) = หลุด -> วิ่งต่อ extraStairs แล้วหยุด

% ---- ที่เก็บไฟล์ ----
C.dataDir = fullfile(fileparts(mfilename('fullpath')), 'data');
C.logFile = fullfile(C.dataDir, 'log.csv');

% ---- ค่า N และ s จากการตรวจของชุดเดิม (Exp 0) ----
calFile = fullfile(C.dataDir, 'calib.mat');
if exist(calFile, 'file')
    cal = load(calFile);
    if isfield(cal, 'N'), C.N = cal.N; end
    if isfield(cal, 's'), C.s = cal.s; end
end
end
