function R = analyzeStair(d)
% analyzeStair  วิเคราะห์ 1 รอบของ stair test
%   R = analyzeStair(d)      d = load('data/stair_m1_D500_r1.mat')
%   ทุกขั้น j: ความเร็วเฉลี่ยจากมุมที่ encoder วัด ในครึ่งหลังของขั้น (ข้ามช่วงแกว่งหลังกระโดด)
%   ขั้นที่ |วัดได้/สั่ง - 1| > C.lossTol = ขั้นที่หลุด
%   ผลต่อขั้น : R.fCmd, R.rpmCmd, R.rpmMeas, R.rpmStd, R.fEcho, R.ratio, R.lossStair, R.valid
%   ผลต่อรอบ : R.startSlip, R.jFirstOk, R.loss (ลื่นครั้งแรก), R.pullOut/R.jPull/R.fPull/R.fMaxPull (หลุดถาวร), R.jLoss, R.fLoss, R.rpmLoss, R.tLoss, R.fMaxOk, R.rpmMaxOk
C = labConfig();
t  = d.t(:);
w  = d.s * (1 - 2*d.dir) * d.w(:);
th = cumtrapz(t, w);
fList = d.meta.fList(:);
T0    = d.meta.stairT0(:);
D     = d.meta.dwell;
N = d.N;  k = d.k;
n = numel(fList);

R.fCmd      = fList;
R.rpmCmd    = 60 * fList / (N * k);
R.rpmMeas   = nan(n, 1);
R.rpmStd    = nan(n, 1);
R.fEcho     = nan(n, 1);
R.ratio     = nan(n, 1);
R.lossStair = false(n, 1);
R.valid     = false(n, 1);

for j = 1:n
    tA = T0(j) + D/2;
    tB = T0(j) + D - 0.002;
    if tB > t(end), break; end                 % รอบที่หยุดก่อนจบ: ขั้นหลังจากนี้ไม่มีข้อมูล
    m = t >= tA & t <= tB;
    if nnz(m) < 5, continue; end
    tm = t(m);  thm = th(m);
    R.rpmMeas(j)   = (thm(end) - thm(1)) / (tm(end) - tm(1)) * 60/(2*pi);
    R.rpmStd(j)    = std(w(m)) * 60/(2*pi);
    R.fEcho(j)     = mean(d.fEcho(m));
    R.ratio(j)     = R.rpmMeas(j) / R.rpmCmd(j);
    R.lossStair(j) = abs(R.ratio(j) - 1) > C.lossTol;
    R.valid(j)     = true;
end

% ช่วงออกตัว: ขั้นต้น ๆ ที่ยังไม่ตามทัน (rotor สะดุดตอนเริ่มของ Full/Half ที่ 250 Hz)
% แล้วตามทันได้ภายหลัง ไม่นับเป็น loss step  -> R.startSlip = true
% loss step = ขั้นแรกที่หลุด "หลังจาก" เคยตามทันแล้ว; ถ้าไม่เคยตามทันเลย = หลุดที่ขั้นแรก
okStair = R.valid & ~R.lossStair;
jFirstOk = find(okStair, 1);
R.startSlip = ~isempty(jFirstOk) && jFirstOk > 1;
if isempty(jFirstOk)
    jL = find(R.valid, 1);
    R.jFirstOk = NaN;
else
    R.jFirstOk = jFirstOk;
    jL = jFirstOk - 1 + find(R.lossStair(jFirstOk:end), 1);
end
R.loss  = ~isempty(jL);
R.jLoss = NaN;  R.fLoss = NaN;  R.rpmLoss = NaN;  R.tLoss = NaN;
if R.loss
    R.jLoss   = jL;
    R.fLoss   = fList(jL);
    R.rpmLoss = R.rpmCmd(jL);
    R.tLoss   = T0(jL);
    jOk = jL - 1;
else
    jOk = find(R.valid, 1, 'last');
    if isempty(jOk), jOk = 0; end
end
% หลุดถาวร (pull-out): ขั้นที่หลุดแล้วไม่มีขั้นไหนหลังจากนั้นกลับมาตามทันอีก
% (loss step ข้างบน = ลื่นครั้งแรก ซึ่งอาจกลับมาตามทันได้ = ลื่นชั่วคราว)
R.pullOut = false;  R.jPull = NaN;  R.fPull = NaN;  R.fMaxPull = NaN;
if R.loss
    vIdx = find(R.valid);
    lastOk = vIdx(find(~R.lossStair(vIdx), 1, 'last'));
    if isempty(lastOk), lastOk = 0; end
    if lastOk < vIdx(end)                      % ขั้นสุดท้ายที่มีข้อมูลยังหลุดอยู่
        R.pullOut = true;
        R.jPull = vIdx(find(vIdx > lastOk, 1));
        R.fPull = fList(R.jPull);
    end
end
if R.pullOut
    if R.jPull > 1, R.fMaxPull = fList(R.jPull - 1); else, R.fMaxPull = 0; end
else
    R.fMaxPull = fList(find(R.valid, 1, 'last'));
end
R.transientSlip = R.loss && (~R.pullOut || R.jPull > R.jLoss);
% ความถี่สูงสุดที่ยังตามทัน (0 = หลุดตั้งแต่ขั้นแรก)
if jOk >= 1
    R.fMaxOk = fList(jOk);  R.rpmMaxOk = R.rpmCmd(jOk);
else
    R.fMaxOk = 0;           R.rpmMaxOk = 0;
end
% ขั้นที่ใช้ทำกราฟความเร็ว vs ความถี่ได้ (มีข้อมูล และอยู่ก่อนขั้นที่หลุด)
if R.loss, jCut = jL; else, jCut = n + 1; end
if isempty(jFirstOk), j0 = n + 1; else, j0 = jFirstOk; end
R.beforeLoss = R.valid & ((1:n)' >= j0) & ((1:n)' < jCut);   % ไม่รวมขั้นออกตัวที่ยังไม่ทัน
end
