function prof = makeProfile(seg)
% makeProfile  สร้าง profile ความถี่สำหรับบล็อก From Workspace
%   seg = [ระยะเวลา(s), f_ปลายช่วง(Hz); ...]
%   f เปลี่ยนเชิงเส้นจากค่าก่อนหน้าไปถึง f_ปลายช่วง ภายในระยะเวลานั้น
%   ใช้ระยะเวลา 0.001 s (1 sample) แทนการกระโดดทันที
%   ผลลัพธ์ prof = [t f] เริ่มที่ t = 0, f = 0
t = 0;  f = 0;
for i = 1:size(seg, 1)
    if seg(i,1) <= 0
        error('makeProfile:dur', 'ระยะเวลาแถวที่ %d ต้องมากกว่า 0', i);
    end
    t(end+1) = t(end) + seg(i,1); %#ok<AGROW>
    f(end+1) = seg(i,2);          %#ok<AGROW>
end
prof = [t(:) f(:)];
end
