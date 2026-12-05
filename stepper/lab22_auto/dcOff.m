function dcOff()
% dcOff  ตั้งตัวแปรของ DC motor ใน base workspace ให้มอเตอร์ DC ไม่ทำงาน
%   MotorXploer_auto.slx สร้างจากโมเดลที่ใช้กับ DC sweep ซึ่งมีบล็อก Constant
%   Value = pwm_cmd (duty) และ Value = pwm_freq (ความถี่ PWM) ถ้าไม่มีตัวแปร โมเดลจะ compile ไม่ผ่าน
assignin('base', 'pwm_cmd',  0);       % duty = 0 -> DC motor หยุด
assignin('base', 'pwm_freq', 2000);    % ค่าเดิมของบล็อก Motor Frequency (ไม่มีผลเมื่อ duty = 0)
end
