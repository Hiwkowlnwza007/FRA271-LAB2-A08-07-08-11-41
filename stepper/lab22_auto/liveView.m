classdef liveView < handle
% liveView  หน้าต่างกราฟสดระหว่างเก็บข้อมูล
%   แถวบน : รอบที่กำลังวิ่ง (ขาว = สั่ง, ฟ้า = วัดได้) อัปเดตระหว่างรัน
%   6 ช่อง : ผลสะสมแยกตามโหมด อัปเดตทุกครั้งที่จบ 1 รอบ
%            Exp 1: ความเร็วที่วัดได้ vs ความถี่ (จุดทึบ = ก่อนหลุด, x = หลังหลุด, เส้นประ = ทฤษฎี)
%            Exp 2: ความถี่สูงสุดที่ตามทัน vs dwell (ทุกรอบ, ดาว = ไม่หลุดจนสุดบันได)
%   ทุกครั้งที่อัปเดตผลสะสม บันทึกรูปเป็น data/figs/<pngName>
%   lv = liveView(expNo, C, matFiles, pngName)
    properties
        exp; C; fig; axTr; axM; hMeas; tB; wB; n = 0; sgn = 1; k = 1; tDraw; pngFile
        runs = struct('k', {}, 'D', {}, 'rep', {}, 'R', {});
    end
    methods
        function obj = liveView(expNo, C, matFiles, pngName)
            if nargin < 3, matFiles = {}; end
            if nargin < 4, pngName = sprintf('live_exp%d.png', expNo); end
            obj.exp = expNo;  obj.C = C;
            figDir = fullfile(C.dataDir, 'figs');
            if ~exist(figDir, 'dir'), mkdir(figDir); end
            obj.pngFile = fullfile(figDir, pngName);
            obj.fig = figure('Name', sprintf('Lab 2.2 Exp %d', expNo), ...
                'Position', [40 60 1250 820], 'NumberTitle', 'off');
            try, theme(obj.fig, 'dark'); catch, end       % บังคับธีมมืด
            tl = tiledlayout(obj.fig, 3, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
            obj.axTr = nexttile(tl, [1 3]);
            title(obj.axTr, 'waiting for first run ...');
            for i = 1:6, obj.axM(i) = nexttile(tl); end
            for i = 1:numel(matFiles)
                d = load(matFiles{i});
                obj.addRun(d, analyzeStair(d));
            end
            obj.drawSummary();
        end

        % ---------- ระหว่างรัน ----------
        function startRun(obj, name, k, prof, dirv)
            if ~obj.ok(), return; end
            obj.k = k;  obj.sgn = obj.C.s * (1 - 2*dirv);
            obj.tB = nan(5000, 1);  obj.wB = obj.tB;  obj.n = 0;  obj.tDraw = tic;
            ax = obj.axTr;  cla(ax);  hold(ax, 'on');  grid(ax, 'on');
            rc = 60 * prof(:,2) / (obj.C.N * k);
            plot(ax, prof(:,1), rc, '-', 'Color', [0.92 0.92 0.92], 'LineWidth', 1.2);
            obj.hMeas = plot(ax, nan, nan, '-', 'Color', [0.20 0.55 0.93], 'LineWidth', 1);
            xlim(ax, [0 prof(end,1)]);  ylim(ax, [-0.05 1.15] * max(rc) + [-1 1]);
            title(ax, sprintf('%s   RUNNING   (white = command, blue = measured)', strrep(name, '_', '\_')));
            xlabel(ax, 'Time (s)');  ylabel(ax, 'Speed (rpm)');
            drawnow limitrate
        end

        function point(obj, t, w)
            % เรียกจาก monitor ของ runOne (ทุก ~10 ms) ห้าม error
            try
                if ~obj.ok() || isempty(obj.tB), return; end
                obj.n = obj.n + 1;
                if obj.n > numel(obj.tB), obj.tB(2*end) = NaN;  obj.wB(2*end) = NaN; end
                obj.tB(obj.n) = t;  obj.wB(obj.n) = obj.sgn * w * 60/(2*pi);
                if toc(obj.tDraw) > 0.15
                    set(obj.hMeas, 'XData', obj.tB(1:obj.n), 'YData', obj.wB(1:obj.n));
                    drawnow limitrate
                    obj.tDraw = tic;
                end
            catch
            end
        end

        function finishRun(obj, d, R)
            obj.addRun(d, R);
            if ~obj.ok(), return; end
            try
                w = d.s * (1 - 2*d.dir) * d.w(:);
                dt = median(diff(d.t));
                set(obj.hMeas, 'XData', d.t, 'YData', movmean(w, max(1, round(0.02/dt))) * 60/(2*pi));
                if R.loss
                    xline(obj.axTr, R.tLoss, 'r--', sprintf('loss @ %g Hz', R.fLoss), 'LineWidth', 1.2);
                    res = sprintf('LOSS at %g Hz', R.fLoss);
                else
                    res = sprintf('no loss up to %g Hz', R.fMaxOk);
                end
                title(obj.axTr, sprintf('%s   done: %s', strrep(d.name, '_', '\_'), res));
            catch
            end
            obj.drawSummary();
        end

        % ---------- ผลสะสม ----------
        function addRun(obj, d, R)
            obj.runs(end+1) = struct('k', d.k, 'D', d.meta.dwell, 'rep', d.meta.rep, 'R', R);
        end

        function drawSummary(obj)
            if ~obj.ok(), return; end
            modes = obj.C.modes;
            for i = 1:min(6, numel(modes))
                k = modes(i);  ax = obj.axM(i);
                cla(ax);  hold(ax, 'on');  grid(ax, 'on');
                rs = obj.runs([obj.runs.k] == k);
                if obj.exp == 1
                    obj.drawExp1(ax, k, rs);
                else
                    obj.drawExp2(ax, k, rs);
                end
            end
            sgtitle(obj.fig, sprintf('Lab 2.2 Exp %d  -  %d runs so far  (%s)', obj.exp, numel(obj.runs), ...
                datestr(now, 'HH:MM:SS')), 'FontWeight', 'bold');
            drawnow
            try, exportgraphics(obj.fig, obj.pngFile, 'Resolution', 110); catch, end
        end
    end

    methods (Access = private)
        function tf = ok(obj)
            tf = ~isempty(obj.fig) && isvalid(obj.fig);
        end

        function drawExp1(obj, ax, k, rs)
            fMax = max(obj.C.fList);
            plot(ax, [0 fMax], 60 * [0 fMax] / (obj.C.N * k), '--', 'Color', [0.65 0.65 0.65]);
            col = modeColor(k);
            for r = rs
                R = r.R;  b = R.beforeLoss;  a = R.valid & ~R.beforeLoss;
                plot(ax, R.fCmd(b), R.rpmMeas(b), 'o', 'MarkerSize', 5, 'Color', col, 'MarkerFaceColor', col);
                plot(ax, R.fCmd(a), R.rpmMeas(a), 'x', 'MarkerSize', 5, 'Color', [0.55 0.55 0.55]);
            end
            nl = sum(arrayfun(@(r) r.R.loss, rs));
            title(ax, sprintf('%s   (%d runs, %d lost)', modeName(k), numel(rs), nl));
            xlim(ax, [0 fMax * 1.03]);  ylim(ax, [0 60 * fMax / (obj.C.N * k) * 1.1]);
            xlabel(ax, 'STEP frequency (Hz)');  ylabel(ax, 'Speed (rpm)');
        end

        function drawExp2(obj, ax, k, rs)
            dws = sort(obj.C.exp2Dwell, 'descend');
            fMax = max(obj.C.fList);
            col = modeColor(k);
            for r = rs
                x = find(abs(dws - r.D) < 1e-6) + (r.rep - 2) * 0.12;
                if isempty(x), continue; end
                if ~r.R.loss
                    plot(ax, x, fMax, 'p', 'MarkerSize', 11, 'Color', col, 'MarkerFaceColor', col);
                elseif r.R.pullOut && r.R.jPull == r.R.jLoss      % หลุดถาวรตั้งแต่ลื่นครั้งแรก
                    plot(ax, x, r.R.fMaxOk, 'o', 'MarkerSize', 7, 'Color', col, 'MarkerFaceColor', col);
                else                                              % ลื่นชั่วคราว (ตำแหน่ง = ก่อนลื่นครั้งแรก)
                    plot(ax, x, r.R.fMaxOk, 'o', 'MarkerSize', 7, 'Color', col, 'LineWidth', 1.5);
                    if r.R.pullOut                                % ... แล้วหลุดถาวรทีหลัง
                        plot(ax, x, r.R.fMaxPull, 'o', 'MarkerSize', 7, 'Color', col, 'MarkerFaceColor', col);
                        plot(ax, [x x], [r.R.fMaxOk r.R.fMaxPull], ':', 'Color', col);
                    end
                end
            end
            nl = sum(arrayfun(@(r) r.R.loss, rs));  np = sum(arrayfun(@(r) r.R.pullOut, rs));
            title(ax, sprintf('%s  (%d runs: %d slipped, %d pulled out)', modeName(k), numel(rs), nl, np));
            xlim(ax, [0.5 numel(dws) + 0.5]);  ylim(ax, [-150 fMax * 1.07]);
            xticks(ax, 1:numel(dws));
            xticklabels(ax, arrayfun(@(D) sprintf('%.1f s (%g Hz/s)', D, 250 / D), dws, 'UniformOutput', false));
            xlabel(ax, 'dwell per stair (acceleration)');  ylabel(ax, 'Max freq in sync (Hz)');
        end
    end
end

function s = modeName(k)
switch k
    case 1, s = 'Full step';
    case 2, s = 'Half step';
    otherwise, s = sprintf('1/%d step', k);
end
end

function c = modeColor(k)
pal = [0.145 0.490 0.878; 0.957 0.447 0.188; 0 0.722 0.580; ...
       0.949 0.651 0; 0.933 0.498 0.675; 0 0.541 0.090];
c = pal(min(6, 1 + round(log2(k))), :);
end
