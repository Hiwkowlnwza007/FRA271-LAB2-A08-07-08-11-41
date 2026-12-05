classdef stairMonitor < handle
% stairMonitor  ตรวจ loss step ระหว่างรัน เพื่อหยุดหลังหลุดไปแล้ว C.extraStairs ขั้น
%   ใช้แค่ตัดสินใจหยุดก่อน (กันมอเตอร์ร้อน) ผลการทดลองจริงมาจาก analyzeStair หลังรัน
%   หลักเดียวกับ analyzeStair แต่หลวมกว่า (ไม่หยุดก่อนจุดที่หลุดจริง):
%     - ประเมินทีละขั้นเมื่อขั้นนั้นจบ จากความเร็วเฉลี่ยในครึ่งหลังของขั้น
%     - ขั้นที่ได้ >= (1 - C.lossTol) ของที่สั่ง = ตามทัน
%     - หลุด = ขั้นที่ได้ < C.monRatio ของที่สั่ง หลังจากเคยมีขั้นที่ตามทันแล้ว
%       (ยังไม่เคยตามทันเลย = ช่วงออกตัว ไม่นับ จนถึงขั้นที่ 4)
%   ขั้นที่สั่งช้ากว่า C.monMinRpm ไม่ประเมิน (ความเร็วจาก encoder หยาบเกิน)
%   mon = stairMonitor(fList, T0, D, k, C, dir);  runOne(..., struct('monitor', @(t,w) mon.step(t,w)))
    properties
        f; T0; D; k; N; sgn; minW; okRatio; lossRatio; extra
        curJ = 0;  sumW = 0;  nW = 0;
        seenGood = false;
        jLoss = NaN;          % ขั้นที่ตรวจพบว่าหลุดระหว่างรัน
        tStopAt = Inf;        % เวลา simulation ที่จะสั่งหยุด
    end
    methods
        function obj = stairMonitor(fList, T0, D, k, C, dirv)
            obj.f = fList;  obj.T0 = T0;  obj.D = D;  obj.k = k;  obj.N = C.N;
            obj.sgn       = C.s * (1 - 2*dirv);
            obj.minW      = C.monMinRpm * 2*pi/60;
            obj.okRatio   = 1 - C.lossTol;
            obj.lossRatio = C.monRatio;
            obj.extra     = C.extraStairs;
        end

        function stop = step(obj, tSim, w)
            stop = tSim >= obj.tStopAt;
            if stop || ~isnan(obj.jLoss), return; end
            j = find(obj.T0 <= tSim, 1, 'last');
            if isempty(j), return; end
            if tSim > obj.T0(end) + obj.D, j = numel(obj.T0) + 1; end   % หลังขั้นสุดท้าย
            if j ~= obj.curJ
                obj.judge(obj.curJ);                 % ขั้นก่อนหน้าจบแล้ว -> ประเมิน
                obj.curJ = j;  obj.sumW = 0;  obj.nW = 0;
                if ~isnan(obj.jLoss), stop = tSim >= obj.tStopAt; return; end
            end
            if j > numel(obj.T0), return; end
            if tSim >= obj.T0(j) + obj.D/2           % เก็บเฉพาะครึ่งหลังของขั้น
                obj.sumW = obj.sumW + obj.sgn * w;
                obj.nW = obj.nW + 1;
            end
        end
    end
    methods (Access = private)
        function judge(obj, j)
            if j < 1 || j > numel(obj.T0) || obj.nW < 3, return; end
            wCmd = 2*pi*obj.f(j) / (obj.N * obj.k);
            if wCmd < obj.minW, return; end
            r = (obj.sumW / obj.nW) / wCmd;
            if r >= obj.okRatio
                obj.seenGood = true;
            elseif r < obj.lossRatio && (obj.seenGood || j >= 4)
                obj.jLoss = j;
                obj.tStopAt = obj.T0(j) + (obj.extra + 1) * obj.D;   % จบขั้นที่หลุด แล้ววิ่งต่ออีก extra ขั้น
                if obj.tStopAt >= obj.T0(end) + obj.D
                    obj.tStopAt = Inf;                % ถึงขั้นสุดท้ายอยู่แล้ว ให้จบตาม profile
                end
            end
        end
    end
end
