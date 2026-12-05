function [prof, T0] = stairProfile(fList, D, idle, tail, rampIn)
% stairProfile  profile ความถี่แบบขั้นบันได
%   [prof, T0] = stairProfile(fList, D, idle, tail, rampIn)
%   f = 0 นาน idle s -> ไต่เชิงเส้น 0 -> fList(1) ใน rampIn s -> ค้าง fList(1) D s
%   -> กระโดดไป fList(2) ค้าง D s -> ... -> f = 0 นาน tail s
%   rampIn = 0 : กระโดดจาก 0 ไป fList(1) ทันที
%   T0(j) = เวลาเริ่มขั้นที่ j (s) (ขั้นแรกเริ่มหลังไต่เสร็จ)
if nargin < 3, idle = 1.0; end
if nargin < 4, tail = 1.5; end
if nargin < 5, rampIn = 0; end
seg = [idle 0];
t   = idle;
if rampIn > 0
    seg = [seg; rampIn fList(1)];
    t = t + rampIn;
end
T0  = zeros(size(fList));
for j = 1:numel(fList)
    T0(j) = t;
    seg = [seg; 0.001 fList(j); D - 0.001 fList(j)]; %#ok<AGROW>
    t = t + D;
end
seg  = [seg; 0.001 0; tail 0];
prof = makeProfile(seg);
end
