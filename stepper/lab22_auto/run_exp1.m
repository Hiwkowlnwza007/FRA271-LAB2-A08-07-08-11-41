function run_exp1(modes, reps)
% run_exp1  Exp 1: ความเร็วรอบ vs ความถี่ STEP
%   ทุกโหมด: 0 -> ขั้นบันได 250, 500, ..., 5000 Hz ค้างขั้นละ C.exp1Dwell (2 s)
%   วัดความเร็วเฉลี่ยในครึ่งหลังของทุกขั้น, หลุดแล้ววิ่งต่ออีก C.extraStairs ขั้นแล้วหยุด, ซ้ำ C.reps รอบ
%   run_exp1              ทุกโหมด 3 รอบ (18 รอบ ประมาณ 20 นาที)
%   run_exp1([1 16], 1)   ลองระบบแบบสั้น
C = labConfig();
if nargin < 1 || isempty(modes), modes = C.modes; end
if nargin < 2 || isempty(reps),  reps = C.reps; end
cond = zeros(0, 3);  names = {};
for k = modes(:)'
    for r = 1:reps
        cond(end+1, :) = [k C.exp1Dwell r]; %#ok<AGROW>
        names{end+1} = sprintf('speed_m%d_r%d', k, r); %#ok<AGROW>
    end
end
runStairSet(1, cond, names);
end
