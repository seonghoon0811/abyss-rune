"""얼굴 후보 사진을 한 장으로 모으기(번호 붙인 대조표) — PIL만 쓰는 보통 파이썬(집 PC는 ComfyUI python_embeded).

  python -I contact_sheet.py C:/AbyssMH/Saved/Faces/r1            → r1/sheet.jpg (+ sheet_2.jpg …)
  python -I contact_sheet.py C:/AbyssMH/Saved/Faces/r1 --per 4     → 한 장에 4명씩(폰에서 크게 보기)

한 줄 = 후보 한 명: [정면 | 3/4 | 게임 시점]. 왼쪽 위에 큰 번호 — 성훈 님이 번호로 고른다.
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

TAGS = ("front", "34", "game")
CELL = 520
GAP = 10
BG = (22, 21, 20)


def font(size: int):
    for f in ("C:/Windows/Fonts/malgunbd.ttf", "C:/Windows/Fonts/arialbd.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main() -> None:
    d = sys.argv[1]
    per = int(sys.argv[sys.argv.index("--per") + 1]) if "--per" in sys.argv else 8
    with open(os.path.join(d, "manifest.json"), encoding="utf-8") as f:
        man = json.load(f)
    cands = [c for c in man["candidates"] if c.get("shots")]
    big, small = font(64), font(22)
    pages = [cands[i:i + per] for i in range(0, len(cands), per)]
    for pi, page in enumerate(pages):
        w = GAP + len(TAGS) * (CELL + GAP)
        h = GAP + len(page) * (CELL + GAP)
        sheet = Image.new("RGB", (w, h), BG)
        dr = ImageDraw.Draw(sheet)
        for r, c in enumerate(page):
            y = GAP + r * (CELL + GAP)
            for k, tag in enumerate(TAGS):
                x = GAP + k * (CELL + GAP)
                p = os.path.join(d, f"{c['name']}_{tag}.png")
                if os.path.exists(p):
                    im = Image.open(p).convert("RGB").resize((CELL, CELL), Image.LANCZOS)
                    sheet.paste(im, (x, y))
                else:
                    dr.rectangle([x, y, x + CELL, y + CELL], outline=(90, 60, 60), width=3)
                    dr.text((x + 20, y + 20), "사진 없음", fill=(200, 120, 120), font=small)
            dr.rectangle([GAP, y, GAP + 96, y + 84], fill=(0, 0, 0))
            dr.text((GAP + 14, y + 6), str(c["n"]), fill=(255, 214, 150), font=big)
            hair = os.path.basename(str(c.get("hair") or "")).split(".")[0]
            dr.text((GAP + 8, y + CELL - 30), hair, fill=(200, 200, 200), font=small)
        name = "sheet.jpg" if pi == 0 else f"sheet_{pi + 1}.jpg"
        sheet.save(os.path.join(d, name), quality=88)
        print(os.path.join(d, name), sheet.size)


if __name__ == "__main__":
    main()
