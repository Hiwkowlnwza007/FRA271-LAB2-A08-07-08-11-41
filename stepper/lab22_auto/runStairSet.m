function runStairSet(expNo, cond, names)
% runStairSet  วนรันชุดเงื่อนไขของ stair test พร้อมกราฟสด (ใช้ผ่าน run_exp1 / run_exp2)
%   cond  = [k dwell rep] ต่อแถว, names = ชื่อไฟล์ต่อแถว
%   รอบที่มีไฟล์ใน data/ แล้วจะถูกข้าม: Ctrl+C แล้วสั่งใหม่ = ทำต่อจากที่ค้าง
C = labConfig();
if expNo == 2, C.extraStairs = C.exp2ExtraStairs; end   % Exp 2 หยุดเร็วกว่า
if ~exist(C.dataDir, 'dir'), mkdir(C.dataDir); end
have = cellfun(@(nm) exist(fullfile(C.dataDir, [nm '.mat']), 'file') == 2, names);
todo = find(~have);
fprintf('Exp %d: ทั้งหมด %d รอบ, ทำแล้ว %d, เหลือ %d\n', expNo, numel(names), nnz(have), numel(todo));
fprintf('ความถี่ %g -> %g Hz ขั้นละ %g Hz, ไต่ช่วงแรก %.1f s, dwell %s s\n', C.fList(1), C.fList(end), ...
    C.fList(2) - C.fList(1), C.rampIn, mat2str(unique(cond(:,2))'));
if isempty(todo), summarize_lab22(); return; end
input('ตรวจ: ถอดก้าน load cell, Vref = 0.5 V, 24V + USB เสียบแล้ว, ปิด MotorXploer.slx ต้นฉบับ -> กด Enter ', 's');

lv = liveView(expNo, C, fullfile(C.dataDir, strcat(names(have), '.mat')));
resFile = fullfile(C.dataDir, sprintf('exp%d_runs.csv', expNo));
hdr = 'k,dwell_s,accel_Hz_s,rep,name,startSlip,loss,jLoss,fLoss_Hz,fMaxOk_Hz,pullOut,fPull_Hz,fMaxPull_Hz,stoppedEarly,tEnd_s';
fmt = '%d,%.3f,%.1f,%d,%s,%d,%d,%g,%g,%g,%d,%g,%g,%d,%.3f';
tStart = tic;
for ii = 1:numel(todo)
    i = todo(ii);
    k = cond(i,1);  D = cond(i,2);  r = cond(i,3);  name = names{i};
    [prof, T0] = stairProfile(C.fList, D, C.idle, C.tail, C.rampIn);
    accel = (C.fList(2) - C.fList(1)) / D;
    meta = struct('exp', expNo, 'dwell', D, 'fList', C.fList, 'stairT0', T0, 'rep', r, ...
        'accel_Hz_s', accel, 'rampIn', C.rampIn);
    mon = stairMonitor(C.fList, T0, D, k, C, C.dir);
    lv.startRun(name, k, prof, C.dir);
    d = runOne(name, k, prof, struct('dir', C.dir, 'meta', meta, ...
        'monitor', @(ts, w) monStep(mon, lv, ts, w)));
    R = analyzeStair(d);
    lv.finishRun(d, R);
    if R.startSlip, fprintf('(ออกตัวช้า ตามทันที่ขั้น %d) ', R.jFirstOk); end
    if R.pullOut
        fprintf('PULL-OUT ที่ %g Hz, ', R.fPull);
    end
    if R.loss
        fprintf('LOSS ที่ขั้น %d (%g Hz, %.1f rpm)\n', R.jLoss, R.fLoss, R.rpmLoss);
    else
        fprintf('ok ถึง %g Hz (%.1f rpm)\n', R.fMaxOk, R.rpmMaxOk);
    end
    appendCsv(resFile, hdr, fmt, k, D, accel, r, name, R.startSlip, R.loss, R.jLoss, R.fLoss, R.fMaxOk, ...
        R.pullOut, R.fPull, R.fMaxPull, d.stoppedEarly, d.tEnd);
    el = toc(tStart);
    fprintf('   (%d/%d เสร็จ, เหลือประมาณ %.0f นาที)\n', ii, numel(todo), el/ii * (numel(todo) - ii) / 60);
    if R.loss, pause(C.cooldownLoss); else, pause(C.cooldown); end
end
parkMotor();
summarize_lab22();
end

function stop = monStep(mon, lv, ts, w)
lv.point(ts, w);
stop = mon.step(ts, w);
end
