"""창 공용 그림 굽기 「잿빛 판화, 룬의 빛」(12-22, UI·UX 기준서 v2 = C 바탕 + 칸 많은 곳 A 깨진 돌판).
ash_stone.png = 깨진 검은 돌판(갈라짐·결) 512 이음매 없는 타일 · ash_glow.png = 빛 번짐(가운데 흰빛 → 투명) 128.
  /tmp/uienv/bin/python -I game/tools/ui/build_ash_art.py
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui")


def fbm(n, octs, seed):
    r = np.random.default_rng(seed)
    out = np.zeros((n, n))
    amp = 1.0
    for o in range(octs):
        s = 2 ** (o + 2)
        g = r.standard_normal((s, s))
        g = np.pad(g, 3, mode="wrap")
        z = nd.zoom(g, n / s, order=3)
        off = int(3 * n / s)
        out += z[off:off + n, off:off + n] * amp
        amp *= 0.55
    return (out - out.min()) / (out.max() - out.min())


def cracks(n, seed, count):
    r = np.random.default_rng(seed)
    m = np.zeros((n, n))
    for _ in range(count):
        x, y = r.uniform(0, n, 2)
        a = r.uniform(0, 6.28)
        for _i in range(int(r.integers(60, 260))):
            a += r.normal(0, 0.09)
            x += np.cos(a) * 1.1
            y += np.sin(a) * 1.1
            m[int(y) % n, int(x) % n] = 1
    return nd.gaussian_filter(m, 0.6, mode="wrap")


def shade(h, k):
    gy, gx = np.gradient(h)
    l = np.array([-0.55, -0.7, 0.45])
    l /= np.linalg.norm(l)
    nz = 1 / np.sqrt(1 + (gx * k) ** 2 + (gy * k) ** 2)
    return np.clip((-gx * k * l[0] - gy * k * l[1] + l[2]) * nz, 0, 1)


def stone(n, seed, base, crack_n, name):
    h = fbm(n, 7, seed) * 0.6 + fbm(n, 4, seed + 9) * 0.4
    c = cracks(n, seed + 3, crack_n) if crack_n else 0
    H = h * 0.9 + fbm(n, 3, seed + 5) * 0.3 - c * 1.6
    s = shade(nd.gaussian_filter(H, 1.0, mode="wrap"), 30)
    v = base * (0.45 + 0.8 * s) * (0.7 + 0.6 * h)
    v = v * (1 - np.clip(c, 0, 1) * 0.75)
    rgb = np.stack([v * 1.0, v * 0.99, v * 1.03], -1)
    Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name))


stone(512, 1, 0.16, 7, "ash_stone.png")

# 빛 번짐: 부드러운 가우스 꼴(가장자리 0) — 글·물건 뒤에 늘여 깔아 등불 빛처럼
n = 128
yy, xx = np.mgrid[0:n, 0:n]
d = np.sqrt(((xx - n / 2 + 0.5) / (n / 2)) ** 2 + ((yy - n / 2 + 0.5) / (n / 2)) ** 2)
a = np.clip(np.exp(-d * d * 3.2) - np.exp(-3.2), 0, 1) / (1 - np.exp(-3.2))
img = np.zeros((n, n, 4), np.uint8)
img[..., :3] = 255
img[..., 3] = (a * 255).astype(np.uint8)
Image.fromarray(img, "RGBA").save(os.path.join(OUT, "ash_glow.png"))
print("ok")
