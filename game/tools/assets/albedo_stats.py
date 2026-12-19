"""바탕색 통계(g1.3.81): 환경 질감(_diff)마다 선형 밝기 중간값 → assets/textures/albedo_stats.json.

게임(EnvKit)은 재질마다 '바탕색 목표(sRGB 중간값)'만 적고, 질감 밝기로 나눠 곱할 색을 정한다.
까닭: g1.3.80까지 tint를 손으로 어둡게 적었는데, 셰이더가 tint를 sRGB로 읽어 선형으로는 0.15~0.26배가 됐다
→ 바탕색 중간값 sRGB 48(석탄 수준, PBR 하한 30~50). 원인 진단: knowledge/claude/야영지-그래픽-원인-기준서-v1.md

    python tools/assets/albedo_stats.py      (build_assets.py가 질감·모델을 구운 뒤 부른다)
"""
import glob
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures", "albedo_stats.json")
DIRS = [os.path.join(ROOT, "assets", "textures"), os.path.join(ROOT, "assets", "env", "textures")]


def to_linear(a: np.ndarray) -> np.ndarray:
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def stats(path: str) -> dict:
    a = np.asarray(Image.open(path).convert("RGB").resize((128, 128), Image.BILINEAR), np.float32) / 255.0
    lin = to_linear(a)
    y = lin @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    rgb = lin.reshape(-1, 3).mean(0)
    return {"med": round(float(np.median(y)), 5), "rgb": [round(float(v), 5) for v in rgb]}


def main() -> None:
    out = {}
    for d in DIRS:
        for f in sorted(glob.glob(os.path.join(d, "*_diff.jpg"))):
            out[os.path.basename(f)[:-len("_diff.jpg")]] = stats(f)
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=1, sort_keys=True)
    print(f"바탕색 통계 {len(out)}개 → {os.path.relpath(OUT, ROOT)}")


if __name__ == "__main__":
    main()
