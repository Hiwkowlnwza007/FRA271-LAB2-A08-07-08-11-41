function summarize_lab22()
% summarize_lab22  วิเคราะห์ทุกไฟล์ใหม่ทั้งหมด -> ตาราง CSV + รูปสรุป
%   data/exp1_summary.csv, exp1_steps.csv   (speed_*.mat)
%   data/exp2_summary.csv, exp2_steps.csv   (accel_*.mat)
%   data/figs/exp1_summary.png, exp2_summary.png
%   แก้เกณฑ์ใน labConfig (เช่น lossTol) แล้วสั่งใหม่ได้โดยไม่ต้องทดลองซ้ำ
C = labConfig();
pats = {'speed_m*_r*.mat', 'accel_m*_D*_r*.mat'};
for e = 1:2
    files = dir(fullfile(C.dataDir, pats{e}));
    if isempty(files), fprintf('Exp %d: ยังไม่มีข้อมูล\n', e); continue; end
    paths = fullfile({files.folder}, {files.name});
    rr = struct([]);  ss = struct([]);
    for i = 1:numel(paths)
        d = load(paths{i});  R = analyzeStair(d);
        a = struct('name', d.name, 'k', d.k, 'dwell_s', d.meta.dwell, 'accel_Hz_s', d.meta.accel_Hz_s, ...
            'rep', d.meta.rep, 'startSlip', double(R.startSlip), 'loss', double(R.loss), 'jLoss', R.jLoss, 'fLoss_Hz', R.fLoss, ...
            'rpmLoss', R.rpmLoss, 'fMaxOk_Hz', R.fMaxOk, 'rpmMaxOk', R.rpmMaxOk, ...
            'pullOut', double(R.pullOut), 'fPull_Hz', R.fPull, 'fMaxPull_Hz', R.fMaxPull, ...
            'stoppedEarly', double(d.stoppedEarly), 'tEnd_s', d.tEnd);
        rr = [rr; a]; %#ok<AGROW>
        for j = 1:numel(R.fCmd)
            b = struct('name', d.name, 'k', d.k, 'dwell_s', d.meta.dwell, 'rep', d.meta.rep, 'stair', j, ...
                'fCmd_Hz', R.fCmd(j), 'fEcho_Hz', R.fEcho(j), 'rpmCmd', R.rpmCmd(j), ...
                'rpmMeas', R.rpmMeas(j), 'rpmStd', R.rpmStd(j), 'ratio', R.ratio(j), ...
                'valid', double(R.valid(j)), 'lossStair', double(R.lossStair(j)), ...
                'beforeLoss', double(R.beforeLoss(j)));
            ss = [ss; b]; %#ok<AGROW>
        end
    end
    runs  = sortrows(struct2table(rr), {'k', 'dwell_s', 'rep'}, {'ascend', 'descend', 'ascend'});
    steps = sortrows(struct2table(ss), {'k', 'dwell_s', 'rep', 'stair'}, {'ascend', 'descend', 'ascend', 'ascend'});
    writetable(runs,  fullfile(C.dataDir, sprintf('exp%d_summary.csv', e)));
    writetable(steps, fullfile(C.dataDir, sprintf('exp%d_steps.csv', e)));

    % ตารางจำนวนรอบที่หลุด (โหมด x dwell)
    dws = unique(runs.dwell_s, 'sorted')';  dws = fliplr(dws);
    fprintf('\nExp %d: รอบที่หลุด / ทั้งหมด  (แถว = k, คอลัมน์ = dwell s)\n%6s', e, 'k');
    fprintf('%9.1f', dws);  fprintf('\n');
    for k = unique(runs.k)'
        fprintf('%6d', k);
        for D = dws
            m = runs.k == k & abs(runs.dwell_s - D) < 1e-6;
            fprintf('%9s', sprintf('%d/%d', sum(runs.loss(m)), nnz(m)));
        end
        fprintf('\n');
    end

    lv = liveView(e, C, paths, sprintf('exp%d_summary.png', e));
    ax = lv.axTr;  cla(ax);  axis(ax, 'off');  title(ax, '');
    if e == 1
        txt = {'Exp 1 (dwell 2 s): filled dot = stair in sync (after start-up, before loss), grey x = after loss, dashed = theory 60f/(200k)'};
    else
        txt = {'Exp 2: y = highest STEP frequency still in sync, x = dwell per stair (acceleration = 250 Hz / dwell), 3 reps per column', ...
               'star = no slip up to 5000 Hz      hollow circle = first slip, motor recovered (transient slip)', ...
               'filled circle = pulled out (lost sync permanently); dotted line joins first slip -> pull-out of the same run'};
    end
    text(ax, 0.01, 0.5, txt, 'Units', 'normalized', 'FontSize', 11, 'VerticalAlignment', 'middle');
    lv.drawSummary();
end
fprintf('\nตารางอยู่ที่ %s, รูปอยู่ที่ %s\n', C.dataDir, fullfile(C.dataDir, 'figs'));
end
