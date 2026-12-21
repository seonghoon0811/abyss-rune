# -*- coding: utf-8 -*-
"""분야별 보드(번호 붙은 썸네일 모음) 만들기. python make_boards.py OUTDIR [열=6] [한 장당=36]
결과: OUTDIR/_boards/<분야>_NN.jpg"""
import os, sys
from PIL import Image, ImageDraw
out = sys.argv[1]; cols = int(sys.argv[2]) if len(sys.argv) > 2 else 6; per = int(sys.argv[3]) if len(sys.argv) > 3 else 36
bd = os.path.join(out, "_boards"); os.makedirs(bd, exist_ok=True)
TW, TH = 320, 220
for cat in sorted(os.listdir(out)):
    p = os.path.join(out, cat)
    if cat.startswith("_") or not os.path.isdir(p): continue
    fs = sorted(f for f in os.listdir(p) if f.endswith(".png"))
    for k in range(0, len(fs), per):
        chunk = fs[k:k+per]; rows = (len(chunk) + cols - 1) // cols
        B = Image.new("RGB", (cols * TW, rows * (TH + 18)), (14, 14, 16)); d = ImageDraw.Draw(B)
        for j, f in enumerate(chunk):
            im = Image.open(os.path.join(p, f)).convert("RGB"); im.thumbnail((TW - 4, TH - 4))
            x, y = (j % cols) * TW, (j // cols) * (TH + 18)
            B.paste(im, (x + (TW - im.width) // 2, y + 2)); d.text((x + 4, y + TH + 2), f[:-4], fill=(220, 200, 150))
        B.save(os.path.join(bd, f"{cat}_{k//per+1:02d}.jpg"), quality=82)
print("done")
