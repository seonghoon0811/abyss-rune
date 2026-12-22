"""v3 비교 사진: 얼굴마다 [기준 두 장 얼굴만 작게 | 정면 | 3/4], 그리고 네 명 한 장 모음."""
import json, sys
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, "C:/AbyssMH")
from fit_common import CANDS, FIT, TDIR, eyes

D = "C:/AbyssMH/Saved/Faces/v3"
S = 512
curves = json.load(open(f"{FIT}/targets_curves.json"))
info = json.load(open(f"{TDIR}/targets.json"))
try:
    font = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 28)
except Exception:
    font = ImageFont.load_default()


def ref_crop(n, size):
    im = Image.open(f"{TDIR}/{n}.jpg").convert("RGB")
    k = im.width / info[n][0]
    (lx, ly), (rx, ry) = eyes(curves[n])
    cx, cy = (lx + rx) / 2 * k, (ly + ry) / 2 * k
    d = abs(rx - lx) * k
    h = d * 1.5
    box = (int(cx - h), int(cy - h * 0.8), int(cx + h), int(cy + h * 1.2))
    return im.crop(box).resize((size, size), Image.LANCZOS)


rows = []
for name, sex, weights, hair, brow in CANDS:
    row = Image.new("RGB", (S // 2 + 2 * S, S), (30, 30, 30))
    for i, n in enumerate(sorted(weights, key=lambda k: -weights[k])):
        row.paste(ref_crop(n, S // 2), (0, i * S // 2))
    row.paste(Image.open(f"{D}/{name}_front.png").convert("RGB").resize((S, S)), (S // 2, 0))
    row.paste(Image.open(f"{D}/{name}_34.png").convert("RGB").resize((S, S)), (S // 2 + S, 0))
    dr = ImageDraw.Draw(row)
    dr.rectangle((S // 2, 0, S // 2 + 70, 40), fill=(0, 0, 0))
    dr.text((S // 2 + 8, 4), name, fill=(255, 220, 120), font=font)
    row.save(f"{D}/{name}_compare.jpg", quality=88)
    rows.append(row)
sheet = Image.new("RGB", (rows[0].width, S * len(rows)), (0, 0, 0))
for i, r in enumerate(rows):
    sheet.paste(r, (0, i * S))
sheet.save(f"{D}/sheet.jpg", quality=85)
print(sheet.size)
