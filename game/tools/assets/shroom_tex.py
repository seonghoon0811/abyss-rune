"""버섯 숲의 버섯 질감(시안 g01) — 직접 만든 질감(사진 자료 없음, 라이선스 = 우리 것).

12-23 성훈 님 「버섯치곤 너무 아쉬운 그래픽인걸?」: 갓 전체가 매끈한 청록 덩어리였다.
시안 g01 = 살은 어두운 갈회색, 빛은 갓 아랫면 주름과 살 틈에서만 새어 나온다. 그래서 색(살)과 빛(자국)을 나눠 굽는다.
  - shroom_cap  : 갓 윗면. 원판 하나(가운데 = 꼭지, 가장자리 = 갓 끝). 갈라져 들뜬 비늘 · 방사로 뻗은 섬유 · 얼룩 · 가장자리 골.
  - shroom_gill : 갓 아랫면. 원판 하나. 길고 짧은 주름살과 그 사이를 잇는 맥.
  - shroom_stem : 대. 가로 = 둘레(이음매 없음), 세로 = 키. 세로로 찢긴 섬유와 거스러미.
파일 셋씩: _diff(색) · _nor(법선 GL) · _arm(R 골의 그늘 · G 거칠기 · B 빛 자국).

    python3 tools/assets/shroom_tex.py
"""
from __future__ import annotations

import os

import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
N = 1024


def noise(rng, lam: float, shape=(N, N), stretch=(1.0, 1.0)) -> np.ndarray:
    """이음매 없는 부드러운 잡음 0~1(파장 lam 화소)."""
    w = rng.standard_normal(shape)
    g = ndi.gaussian_filter(w, (lam * 0.35 * stretch[0], lam * 0.35 * stretch[1]), mode="wrap")
    lo, hi = np.percentile(g, (1, 99))
    return np.clip((g - lo) / (hi - lo), 0, 1)


def polar(img: np.ndarray, r: np.ndarray, a: np.ndarray) -> np.ndarray:
    """펼친 그림(세로 = 반지름, 가로 = 각도)을 원판에 감는다."""
    h, w = img.shape
    return ndi.map_coordinates(img, [np.clip(r, 0, 1) * (h - 1), a / (2 * np.pi) * w], order=1, mode="grid-wrap")


def save(name: str, col, hgt, ao, rough, glow, k: float) -> None:
    gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.5 * k
    gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.5 * k
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    arm = np.dstack([ao, rough, glow])
    for kind, im in (("diff", col), ("nor", n * 0.5 + 0.5), ("arm", arm)):
        Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
            os.path.join(OUT, f"{name}_{kind}.jpg"), quality=92)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def step(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def disc():
    y, x = np.mgrid[0:N, 0:N]
    x = (x + 0.5) / N * 2 - 1
    y = (y + 0.5) / N * 2 - 1
    return np.hypot(x, y), np.arctan2(y, x) % (2 * np.pi), x, y


def cap(rng) -> None:
    r, a, x, y = disc()
    warp = noise(rng, 90) - 0.5
    # 들뜬 비늘: 가운데는 촘촘히 붙고 바깥으로 갈수록 벌어져 드문드문 떨어진다
    pts = []
    while len(pts) < 640:
        p = rng.uniform(-1.05, 1.05, 2)
        q = np.hypot(*p)
        if q < 1.05 and rng.random() < 0.35 + 0.65 * (1 - q):
            pts.append(p)
    pts = np.array(pts)
    wx = x + warp * 0.10 + (noise(rng, 22) - 0.5) * 0.035
    wy = y + (noise(rng, 90) - 0.5) * 0.10 + (noise(rng, 22) - 0.5) * 0.035
    d, i = cKDTree(pts).query(np.dstack([wx, wy]).reshape(-1, 2), k=2, workers=-1)
    edge = (d[:, 1] - d[:, 0]).reshape(N, N)
    cid = i[:, 0].reshape(N, N)
    tone = rng.uniform(0, 1, len(pts))[cid]
    keep = rng.uniform(0, 1, len(pts))[cid]
    gap = 0.006 + 0.034 * step(0.15, 0.95, r)
    scale = step(gap, gap + 0.012, edge) * (keep > step(0.55, 1.1, r) * 0.7)
    scale = ndi.gaussian_filter(scale.astype(float), 0.9)
    lift = scale * (0.55 + 0.45 * np.clip(edge / 0.07, 0, 1))
    # 방사 섬유와 가장자리 골
    fib = polar(noise(rng, 5.0, (256, 2048), (18.0, 1.0)), r, a)
    fib2 = polar(noise(rng, 11.0, (256, 2048), (10.0, 1.0)), r, a)
    phase = polar(noise(rng, 120.0, (256, 2048), (1.0, 1.0)), r, a)
    ribs = 0.5 + 0.5 * np.cos(a * 58 + (phase - 0.5) * 9.0)
    rim = step(0.70, 0.98, r)
    # 벌레 먹고 짓무른 자리
    rot = step(0.84, 0.97, noise(rng, 70)) * step(0.1, 0.35, r)
    broad = noise(rng, 210)
    hgt = 0.50 * lift + 0.13 * fib + 0.12 * fib2 + 0.10 * broad - 0.22 * rot + rim * (0.30 * ribs - 0.15)
    hgt = ndi.gaussian_filter(hgt, 0.8)

    flesh = mix([0.58, 0.53, 0.46], [0.42, 0.38, 0.34], fib * 0.65 + broad * 0.35)     # 비늘 사이 살
    flesh = mix(flesh, [0.62, 0.58, 0.52], rim * 0.6)
    skin = mix([0.27, 0.19, 0.145], [0.42, 0.31, 0.235], tone * 0.6 + fib2 * 0.4)      # 비늘
    skin = mix(skin, [0.12, 0.095, 0.085], step(0.45, 0.0, r) * 0.7)                    # 꼭지는 짙게
    col = mix(flesh, skin, np.clip(scale, 0, 1))
    col = mix(col, [0.13, 0.12, 0.10], rot * 0.75)
    col = mix(col, [0.22, 0.25, 0.17], step(0.62, 0.8, noise(rng, 55)) * step(0.55, 0.2, r) * 0.55)   # 앉은 이끼
    col = col * (0.80 + 0.35 * broad)[..., None] * (0.90 + 0.2 * noise(rng, 4))[..., None]
    ao = np.clip(1.0 - 1.6 * np.clip(ndi.gaussian_filter(hgt, 7) - hgt, 0, 1), 0.25, 1)
    rough = np.clip(0.80 - 0.28 * scale + 0.15 * fib, 0.3, 1)
    # 빛 자국: 얇은 가장자리 골 사이로 비치는 빛 + 몇 군데 깊은 틈
    crack = (1 - step(0.0, 0.011, edge)) * step(0.66, 0.92, noise(rng, 130)) * step(0.12, 0.3, r) * (1 - rim)
    crack = np.maximum(ndi.gaussian_filter(crack, 1.0), 0.35 * ndi.gaussian_filter(crack, 4.0))
    edge_l = step(0.74, 1.0, r) ** 1.6 * (0.25 + 0.75 * (1 - ribs)) * (0.45 + 0.55 * phase)
    save("shroom_cap", col, hgt, ao, rough, np.clip(edge_l + crack * 0.5, 0, 1), 15.0)


def gill(rng) -> None:
    r, a, x, y = disc()
    w = 4096
    ang = np.arange(w) / w * 2 * np.pi
    rows = np.linspace(0, 1, 512)[:, None]
    bend = (noise(rng, 160.0, (512, w)) - 0.5) * 0.035
    A = ang[None, :] + bend
    prof = lambda n, ph: np.abs(((A * n / (2 * np.pi) + ph) % 1.0) - 0.5) * 2.0   # 0 = 살 등, 1 = 골
    # 긴 주름 72 + 바깥에서만 시작하는 짧은 주름(72, 144)
    long_ = np.clip(1 - prof(72, 0.0) * 1.5, 0, 1)
    mid = np.clip(1 - prof(72, 0.5) * 1.9, 0, 1) * step(0.36, 0.5, rows)
    short = np.clip(1 - np.abs(((A * 144 / (2 * np.pi) + 0.25 * 2) % 1.0) - 0.5) * 4.6, 0, 1) * step(0.62, 0.74, rows)
    blade = np.maximum(np.maximum(long_, mid), short * 0.8)
    tear = noise(rng, 14.0, (512, w), (0.8, 2.0))
    blade = polar(blade * (0.75 + 0.25 * tear), r, a)
    hgt = ndi.gaussian_filter(blade, 0.8)
    fade = step(0.10, 0.2, r)
    col = mix([0.075, 0.085, 0.085], [0.50, 0.47, 0.43], np.clip(hgt * 1.15, 0, 1))
    col = mix([0.36, 0.33, 0.30], col, fade) * (0.8 + 0.3 * noise(rng, 60))[..., None]
    # 빛: 골 깊은 데서 새고 대 둘레에서 가장 세다. 맥이 가지를 치며 바깥으로 흐른다
    v = polar(np.abs(noise(rng, 34.0, (512, 2048), (3.5, 1.0)) - 0.5), r, a)
    vein = np.clip(1 - v / 0.035, 0, 1) * step(1.0, 0.45, r)
    deep = (1 - np.clip(hgt * 1.3, 0, 1))
    glow = deep * (0.35 + 0.65 * step(0.95, 0.15, r)) + 0.55 * vein * (0.3 + 0.7 * deep) + 0.10
    glow *= 0.65 + 0.35 * noise(rng, 120)
    save("shroom_gill", col, hgt, np.clip(0.35 + 0.65 * hgt, 0, 1), np.full_like(r, 0.7), np.clip(glow * fade, 0, 1), 9.0)


def stem(rng) -> None:
    fib = noise(rng, 5.0, (N, N), (26.0, 1.0))
    fib2 = noise(rng, 16.0, (N, N), (12.0, 1.0))
    split = step(0.09, 0.0, np.abs(noise(rng, 60.0, (N, N), (7.0, 1.0)) - 0.5)) * step(0.45, 0.7, noise(rng, 130))
    shag = noise(rng, 17.0, (N, N), (3.2, 1.0))
    flake = step(0.60, 0.68, shag)
    hgt = 0.35 * fib + 0.30 * fib2 + 0.35 * flake - 0.55 * split
    hgt = ndi.gaussian_filter(hgt, 0.8, mode="wrap")
    col = mix([0.27, 0.235, 0.205], [0.50, 0.46, 0.41], fib * 0.55 + fib2 * 0.45)
    col = mix(col, [0.29, 0.235, 0.20], flake * 0.55)
    col = mix(col, [0.09, 0.08, 0.075], split * 0.8)
    col = col * (0.72 + 0.4 * noise(rng, 180))[..., None]
    ao = np.clip(1.0 - 1.4 * np.clip(ndi.gaussian_filter(hgt, 7, mode="wrap") - hgt, 0, 1), 0.3, 1)
    save("shroom_stem", col, hgt, ao, np.clip(0.9 - 0.15 * flake, 0, 1), np.clip(split * 0.8, 0, 1), 9.0)


if __name__ == "__main__":
    cap(np.random.default_rng(2109))
    gill(np.random.default_rng(2110))
    stem(np.random.default_rng(2111))
