function run_exp2(modes, dwellList, reps)
% run_exp2  Exp 2: loss step vs ความเร่ง
%   ขั้นบันไดเดียวกับ Exp 1 (250 -> 5000 Hz ขั้นละ 250 Hz)
%   แต่ลดเวลาค้างต่อขั้น (dwell) = C.exp2Dwell (1.0, 0.5, 0.2, 0.1 s) -> ความเร่ง 250, 500, 1250, 2500 Hz/s
%   หลุดแล้ววิ่งต่ออีก C.exp2ExtraStairs (2) ขั้นแล้วหยุด, ซ้ำ C.reps รอบ
%   run_exp2                    ทุกโหมด ทุก dwell 3 รอบ (72 รอบ ประมาณ 30 นาที)
%   run_exp2([1 16], [1 0.1], 1) ลองระบบแบบสั้น
C = labConfig();
if nargin < 1 || isempty(modes),     modes = C.modes; end
if nargin < 2 || isempty(dwellList), dwellList = C.exp2Dwell; end
if nargin < 3 || isempty(reps),      reps = C.reps; end
cond = zeros(0, 3);  names = {};
for k = modes(:)'
    for D = sort(dwellList(:)', 'descend')
        for r = 1:reps
            cond(end+1, :) = [k D r]; %#ok<AGROW>
            names{end+1} = sprintf('accel_m%d_D%d_r%d', k, round(D * 1000), r); %#ok<AGROW>
        end
    end
end
runStairSet(2, cond, names);
end
