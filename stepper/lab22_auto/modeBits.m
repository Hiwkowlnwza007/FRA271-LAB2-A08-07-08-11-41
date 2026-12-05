function b = modeBits(k)
% modeBits  ค่า [M0 M1 M2] ของ DRV8825 สำหรับโหมด k
%   k = 1 Full, 2 Half, 4, 8, 16, 32 (ตารางใน datasheet: M2 M1 M0)
switch k
    case 1,  b = [0 0 0];
    case 2,  b = [1 0 0];
    case 4,  b = [0 1 0];
    case 8,  b = [1 1 0];
    case 16, b = [0 0 1];
    case 32, b = [1 0 1];
    otherwise
        error('modeBits:k', 'k ต้องเป็น 1, 2, 4, 8, 16 หรือ 32');
end
end
