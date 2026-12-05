function testSpin(k, f, T)
% testSpin  ลองหมุนสั้น ๆ เพื่อเช็คระบบก่อนรันจริง (ไฟล์ test_*.mat ไม่ถูกนับเป็นผล)
%   testSpin             Full step, 200 Hz (60 rpm), 3 s
%   testSpin(16, 1000)   1/16 step, 1000 Hz
if nargin < 1, k = 1; end
if nargin < 2, f = 200; end
if nargin < 3, T = 3; end
C = labConfig();
prof = makeProfile([1 0; 1 f; T f; 0.001 0; 1.5 0]);   % เร่ง 1 s กันหลุดตอนออกตัว
name = sprintf('test_m%d_f%g_%s', k, f, datestr(now, 'HHMMSS'));
d = runOne(name, k, prof, struct('dir', C.dir));
w = d.s * (1 - 2*d.dir) * d.w(:);
th = cumtrapz(d.t, w);
m = d.t >= 2.5 & d.t <= 2 + T;
rpm = (th(find(m, 1, 'last')) - th(find(m, 1))) / (T - 0.5) * 60/(2*pi);
fprintf('สั่ง %.2f rpm (%g Hz, k = %d) วัดได้ %.2f rpm\n', 60*f/(C.N*k), f, k, rpm);
if abs(rpm / (60*f/(C.N*k)) - 1) > 0.05
    fprintf('  ! ต่างกันเกิน 5%% ให้เช็คทิศ encoder (C.s), N, สาย encoder หรือก้าน load cell\n');
end
end
