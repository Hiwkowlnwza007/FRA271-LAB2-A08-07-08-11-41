function port = setComPort(port)
% setComPort  ตั้ง COM port ให้บล็อก Host Serial ทุกตัวใน MotorXploer_auto แล้ว Save
%   setComPort            หา port ของ ST-Link เอง (ใช้ค่า C.comPort ถ้าไม่ใช่ 'stlink')
%   setComPort('COM9')    ระบุเอง
%   หมายเหตุ: ตัวเลือก <auto> ของ Waijung ใช้ไม่ได้บนเครื่องนี้ (autoport mex โหลดไม่ขึ้น)
%   จึงต้องตั้ง port ตรง ๆ ไม่งั้น Simulink จะรันได้แต่ไม่ได้รับข้อมูลจากบอร์ด (ทุกค่าเป็น 0)
C = labConfig();
if nargin < 1 || isempty(port), port = C.comPort; end
if strcmpi(port, 'stlink'), port = findStlinkPort(); end
if ~bdIsLoaded(C.model), open_system(C.model); end
blks = find_system(C.model, 'Regexp', 'on', 'ReferenceBlock', '^amg_usbconverter_n_connect_lib/');
if isempty(blks), error('setComPort:noblock', 'ไม่พบบล็อก Host Serial ใน %s', C.model); end
changed = false;
for i = 1:numel(blks)
    if strcmp(get_param(blks{i}, 'port'), port), continue; end
    try
        set_param(blks{i}, 'port', port);
    catch err
        dp = get_param(blks{i}, 'DialogParameters');
        opts = '';
        if isfield(dp.port, 'Enum'), opts = strjoin(dp.port.Enum, ', '); end
        error('setComPort:set', 'ตั้ง %s ที่ %s ไม่ได้ (%s)\nตัวเลือกที่มี: %s\nเช็คว่าเสียบ USB ของบอร์ดแล้ว', ...
            port, blks{i}, err.message, opts);
    end
    changed = true;
end
if changed
    save_system(C.model);
    fprintf('ตั้ง COM port = %s ให้บล็อก Host Serial %d ตัว แล้ว Save\n', port, numel(blks));
end
end

function port = findStlinkPort()
% หา COM port ของ "STMicroelectronics STLink Virtual COM Port (COMx)" จาก Windows
[st, out] = system(['powershell -NoProfile -Command "Get-CimInstance Win32_PnPEntity | ' ...
    'Where-Object { $_.Name -match ''STLink.*\(COM\d+\)'' } | ForEach-Object { $_.Name }"']);
tok = regexp(out, '\((COM\d+)\)', 'tokens');
if st ~= 0 || isempty(tok)
    error('setComPort:nostlink', ['ไม่พบ ST-Link Virtual COM Port ใน Device Manager\n' ...
        'เช็คสาย USB ของบอร์ด แล้วลองใหม่ หรือระบุเอง เช่น setComPort(''COM9'')']);
end
if numel(tok) > 1
    warning('setComPort:multi', 'เจอ ST-Link หลายตัว ใช้ %s', tok{1}{1});
end
port = tok{1}{1};
end
