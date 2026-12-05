function appendCsv(file, header, fmt, varargin)
% appendCsv  เพิ่ม 1 แถวต่อท้ายไฟล์ CSV (เขียน header ให้ถ้าไฟล์ยังไม่มี)
%   appendCsv('data/exp4_results.csv', 'k,A,rep', '%d,%g,%d', 1, 500, 2)
isNew = ~exist(file, 'file');
fid = fopen(file, 'a');
if fid < 0, error('เปิดไฟล์ไม่ได้: %s', file); end
if isNew, fprintf(fid, '%s\n', header); end
fprintf(fid, [fmt '\n'], varargin{:});
fclose(fid);
end
