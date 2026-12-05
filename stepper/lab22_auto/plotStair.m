function plotStair(name)
% plotStair  ดูผล 1 รอบ: ความเร็วที่สั่ง/วัดได้ตามเวลา แบ่งขั้นบันได และขั้นที่หลุด
%   plotStair('stair_m1_D500_r1')
C = labConfig();
d = load(fullfile(C.dataDir, [name '.mat']));
R = analyzeStair(d);
w = d.s * (1 - 2*d.dir) * d.w(:);
dt = median(diff(d.t));
rpmMeas = movmean(w, max(1, round(0.02/dt))) * 60/(2*pi);
rpmCmd  = 60 * d.fEcho / (d.N * d.k);

figure('Name', name);  hold on;  grid on
plot(d.t, rpmMeas, 'Color', [0.3 0.5 0.9], 'DisplayName', 'measured (20 ms avg)');
plot(d.t, rpmCmd, 'k-', 'LineWidth', 1.2, 'DisplayName', 'command (fEcho)');
T0 = d.meta.stairT0;  D = d.meta.dwell;
for j = 1:numel(T0)
    if R.valid(j)
        c = [0 0.6 0];  if R.lossStair(j), c = [0.85 0 0]; end
        plot([T0(j) + D/2, T0(j) + D], R.rpmMeas(j) * [1 1], '-', 'Color', c, 'LineWidth', 3, ...
            'HandleVisibility', 'off');
    end
end
if R.loss, xline(R.tLoss, 'r--', sprintf('loss @ %g Hz', R.fLoss), 'HandleVisibility', 'off'); end
if d.stoppedEarly, xline(d.tEarly, 'm:', 'stopped', 'HandleVisibility', 'off'); end
xlabel('Time (s)');  ylabel('Speed (rpm)');
title(sprintf('%s  (dwell %.1f s, เขียว = ตามทัน, แดง = หลุด)', strrep(name, '_', '\_'), D));
legend('Location', 'northwest');
end
