"""pdf2png.py  แปลงรูป vector PDF ที่ MATLAB export เป็น PNG 300 dpi
(exportgraphics แบบ image ใน -batch ของ R2026a ทำป้ายแกนบางตัวหาย; vector PDF ถูกต้อง)
ใช้: python pdf2png.py file1.pdf [file2.pdf ...]"""
import sys
import pypdfium2 as pdfium

for fn in sys.argv[1:]:
    page = pdfium.PdfDocument(fn)[0]
    page.render(scale=300 / 72).to_pil().convert('RGB').save(fn[:-4] + '.png', dpi=(300, 300))
