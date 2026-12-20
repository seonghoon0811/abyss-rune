"""땅 덮개 질감(g1.3.98, 시안 a01 「잿빛 들판」·a08 광산 길) — 직접 만든 질감(사진 자료 없음, 라이선스 = 우리 것).

  - cover_grass: 위에서 본 마른 풀밭. 시안 a01: 들판은 맨흙이 아니라 누렇게 시든 풀이 덮었고(L* 15~20, 누런빛 채도 9~14),
    흙길만 밝은 진창(L* 29). 풀 포기(가운데서 사방으로 눕는 잎 10~25장) 수백 개 + 흩어진 낱잎, 포기 밑·틈은 어두운 흙.
    잎은 밑동이 어둡고 끝이 밝은 짚색·황토·잿빛 갈색. 한 장 = 1.6m(EnvKit.GROUND cover_s).
  - cover_gravel: 광산 길 자갈(시안 a08 광산 바닥 — 부서진 돌·자갈). 거친 흙 위에 모난 돌 알(지름 1~6cm, 큰 돌 몇 개)을
    겹쳐 뿌리고 높은 알이 낮은 알을 덮음, 알 둘레 흙은 그늘. 한 장 = 1.0m.
이음매 없음(잎·돌을 가장자리 너머로 감아 찍는다). 법선은 높이 지도에서.

    /tmp/uienv/bin/python -I tools/assets/cover_tex.py      → assets/textures/cover_grass_diff·nor.jpg · cover_gravel_diff·nor.jpg
"""
from __future__ import annotations

import math
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
N = 512
S = 2   # 2배로 그려 줄인다(잎 가장자리 부드럽게)


def band_noise(rng: np.random.Generator, lo: float, hi: float, n: int = N) -> np.ndarray:
    """주기(이음매 없는) 잡음: 파장 lo~hi 화소 띠, -1~1."""
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    r = np.sqrt(fx * fx + fy * fy) + 1e-9
    lam = 1.0 / r
    mask = np.exp(-((np.log(lam) - np.log(np.sqrt(lo * hi))) ** 2) / (2 * (np.log(hi / lo) / 2.2) ** 2))
    w = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * mask).real
    return w / (np.abs(w).max() + 1e-9)


def normal_from(h: np.ndarray, k: float) -> Image.Image:
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    nz = 1.0 / np.sqrt(dx * dx + dy * dy + 1.0)
    nx, ny = -dx * nz, dy * nz   # OpenGL 법선(초록 = 위) — 다른 질감과 같게
    rgb = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], -1)
    return Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))


def grass() -> None:
    rng = np.random.default_rng(980)
    M = N * S
    col = Image.new("RGB", (M, M))
    hgt = Image.new("L", (M, M), 0)
    # 흙 바탕: 어두운 잿빛 갈색 + 얼룩
    soil_n = band_noise(rng, 20, 120)
    soil = np.stack([46 + 10 * soil_n, 40 + 9 * soil_n, 32 + 7 * soil_n], -1)
    col = Image.fromarray(np.clip(np.kron(soil, np.ones((S, S, 1))), 0, 255).astype(np.uint8))
    dc = ImageDraw.Draw(col)
    dh = ImageDraw.Draw(hgt)
    tones = [(150, 126, 78), (132, 106, 62), (112, 92, 58), (98, 86, 70), (122, 112, 92), (84, 70, 48)]

    def blade(x0: float, y0: float, ang: float, ln: float, w: float, tone, lift: float) -> None:
        # 밑동(어둡고 낮음) → 끝(밝고 높음), 잎은 살짝 휜다. 이음매 없게 3×3 감아 찍기
        bend = rng.uniform(-0.5, 0.5)
        seg = 5
        pts = []
        for i in range(seg + 1):
            t = i / seg
            a = ang + bend * t * t
            pts.append((x0 + math.cos(a) * ln * t, y0 + math.sin(a) * ln * t, t))
        for ox in (-M, 0, M):
            for oy in (-M, 0, M):
                for i in range(seg):
                    xa, ya, ta = pts[i]
                    xb, yb, tb = pts[i + 1]
                    if not (-ln - 4 < xa + ox < M + ln + 4 and -ln - 4 < ya + oy < M + ln + 4):
                        continue
                    k = 0.55 + 0.45 * tb
                    c = tuple(int(v * k) for v in tone)
                    ww = max(1, int(round(w * S * (1.0 - 0.55 * ta))))
                    dc.line([(xa + ox, ya + oy), (xb + ox, yb + oy)], fill=c, width=ww)
                    dh.line([(xa + ox, ya + oy), (xb + ox, yb + oy)], fill=int(255 * min(1.0, lift * (0.35 + 0.65 * tb))), width=ww)

    # 포기: 가운데서 사방으로 눕는 잎
    for _ in range(420):
        cx, cy = rng.uniform(0, M, 2)
        base_tone = tones[rng.integers(len(tones))]
        for _ in range(rng.integers(10, 26)):
            ang = rng.uniform(0, 2 * math.pi)
            ln = rng.uniform(14, 44) * S
            t = tuple(int(np.clip(v * rng.uniform(0.82, 1.12), 0, 255)) for v in base_tone)
            blade(cx + rng.normal(0, 2.5 * S), cy + rng.normal(0, 2.5 * S), ang, ln, rng.uniform(1.0, 2.2), t, rng.uniform(0.6, 1.0))
    # 흩어진 낱잎(쓰러진 마른 잎)
    for _ in range(2600):
        x, y = rng.uniform(0, M, 2)
        t = tones[rng.integers(len(tones))]
        blade(x, y, rng.uniform(0, 2 * math.pi), rng.uniform(8, 26) * S, rng.uniform(0.8, 1.5), t, rng.uniform(0.25, 0.6))
    c = np.asarray(col.resize((N, N), Image.LANCZOS)).astype(np.float32)
    h = np.asarray(hgt.resize((N, N), Image.LANCZOS)).astype(np.float32) / 255.0
    # 넓은 얼룩(더 누런 곳 / 더 잿빛인 곳) + 포기 밑 가림
    big = band_noise(rng, 60, 260)[..., None]
    grey = c.mean(-1, keepdims=True)
    c = c * (1.0 + 0.12 * big)
    c = grey + (c - grey) * (1.0 + 0.25 * big)
    ao = 0.72 + 0.28 * np.clip(h * 1.6, 0, 1)
    c = c * ao[..., None]
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "cover_grass_diff.jpg"), quality=92)
    normal_from(h, 3.0).save(os.path.join(OUT, "cover_grass_nor.jpg"), quality=92)


def gravel() -> None:
    """흩어진 자갈: 거친 흙 바탕 위에 모난 돌 알(지름 1.5~6cm)을 겹쳐 뿌림 — 높은 알이 낮은 알을 덮고, 알 둘레 흙은 그늘."""
    rng = np.random.default_rng(981)
    grit = band_noise(rng, 2, 5)
    soil_n = band_noise(rng, 24, 140)
    col = np.stack([58 + 9 * soil_n + 10 * grit, 54 + 8 * soil_n + 9 * grit, 48 + 7 * soil_n + 8 * grit], -1).astype(np.float32)
    hgt = np.zeros((N, N), np.float32) + 0.04 * grit
    shade = np.ones((N, N), np.float32)   # 알 둘레 흙 그늘
    # 큰 돌 몇 개 → 중간 → 잔돌 순(나중 것이 위에 놓일 수 있게 높이로 가림)
    sizes = [(18, 9.0, 15.0), (760, 5.0, 9.5), (1300, 2.5, 5.0)]
    for count, rlo, rhi in sizes:
        for _ in range(count):
            cx, cy = rng.uniform(0, N, 2)
            R = rng.uniform(rlo, rhi)
            ell = rng.uniform(0.0, 0.32)
            phi = rng.uniform(0, math.pi)
            harm = [(k, rng.uniform(0, 0.09 / k ** 0.5), rng.uniform(0, 2 * math.pi)) for k in (3, 4, 5, 7)]
            pad = int(R * 1.9) + 3
            ys = np.arange(int(cy) - pad, int(cy) + pad + 1)
            xs = np.arange(int(cx) - pad, int(cx) + pad + 1)
            gy, gx = np.meshgrid(ys - cy, xs - cx, indexing="ij")
            th = np.arctan2(gy, gx)
            rr = R * (1.0 + ell * np.cos(2 * (th - phi)))
            for k, a, ph in harm:
                rr = rr * (1.0 + a * np.cos(k * th + ph))
            d = np.sqrt(gx * gx + gy * gy) / rr
            inside = d < 1.0
            iy = (ys % N)[:, None].repeat(len(xs), 1)
            ix = (xs % N)[None, :].repeat(len(ys), 0)
            # 둘레 흙 그늘(접지 가림)
            ring = np.clip((1.6 - d) / 0.6, 0, 1) * (~inside)
            shade[iy, ix] = np.minimum(shade[iy, ix], 1.0 - 0.45 * ring)
            sink = rng.uniform(0.0, 0.35)
            dome = np.sqrt(np.clip(1.0 - d * d, 0, 1)) ** 0.8
            hh = (0.25 + 0.75 * R / 15.0) * (dome - sink * (1 - dome) * 0) + 0.12 - sink * 0.12
            cur = hgt[iy, ix]
            win = inside & (hh > cur)
            if not win.any():
                continue
            tone = rng.uniform(0.68, 1.3)
            warm = rng.uniform(-0.07, 0.08)
            base = np.array([108 * (1 + warm), 106, 102 * (1 - warm)], np.float32) * tone
            # 알 안 얼룩(광물 결) + 가장자리 어둡게
            spot = 1.0 + 0.1 * grit[iy, ix] + 0.06 * np.cos(gx * rng.uniform(0.3, 0.9) + gy * rng.uniform(-0.6, 0.6))
            rim = 0.62 + 0.38 * np.clip((1.0 - d) / 0.45, 0, 1)
            cnew = base[None, None, :] * (spot * rim)[..., None]
            col[iy[win], ix[win]] = cnew[win]
            hgt[iy[win], ix[win]] = hh[win]
    col *= shade[..., None]
    big = band_noise(rng, 60, 260)[..., None]
    col *= 1.0 + 0.1 * big
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "cover_gravel_diff.jpg"), quality=92)
    normal_from(hgt * 6.0, 2.2).save(os.path.join(OUT, "cover_gravel_nor.jpg"), quality=92)


if __name__ == "__main__":
    grass()
    gravel()
    print("cover_grass · cover_gravel")
