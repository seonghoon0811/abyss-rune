"""거목 이끼 질감(g1.3.96, 시안 a02 「이끼 낀 거목」) — 직접 만든 질감(사진 자료 없음, 라이선스 = 우리 것).

시안 a02: 거목 뿌리·줄기 윗면을 두껍게 덮은 쿠션 이끼 — 볕 든 윗면 L* 약 32·채도 약 26(노란 기 도는 녹색),
그늘 L* 18~23. 바닥 이끼 질감(ground_moss = 풀·흙·잔가지 사진)은 쿠션 이끼로 안 읽혀 따로 만든다.
  - 높이: 이끼 덩이(지름 1~4cm 둥근 쿠션) 수백 개를 겹쳐 쌓고(가장 높은 것) + 가는 털 잡음 + 넓은 굴곡.
  - 색: 덩이 꼭대기는 밝고 노란 녹색, 틈은 어두운 녹갈색, 넓은 얼룩(노란 쪽 / 짙은 쪽)과 드문 갈색 마른 자리.
  - 이음매 없음(잡음은 FFT 걸러 낸 주기 잡음, 덩이는 가장자리를 감아 찍는다).
질감 한 장 = 약 1m(EnvKit.MATS tree_moss uv 1.0).

    /tmp/uienv/bin/python -I tools/assets/moss_tex.py      → assets/textures/tree_moss_diff.jpg · tree_moss_nor.jpg
"""
from __future__ import annotations

import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
N = 512


def band_noise(rng: np.random.Generator, lo: float, hi: float) -> np.ndarray:
    """주기(이음매 없는) 잡음: 파장 lo~hi 화소 띠만 남긴 흰 잡음, -1~1."""
    f = np.fft.fftfreq(N)
    fx, fy = np.meshgrid(f, f)
    r = np.sqrt(fx * fx + fy * fy) + 1e-9
    lam = 1.0 / r
    mask = np.exp(-((np.log(lam) - np.log(np.sqrt(lo * hi))) ** 2) / (2 * (np.log(hi / lo) / 2.2) ** 2))
    w = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * mask).real
    return w / (np.abs(w).max() + 1e-9)


def clumps(rng: np.random.Generator, count: int, rmin: float, rmax: float) -> tuple[np.ndarray, np.ndarray]:
    """둥근 쿠션 덩이: 높이(덩이 꼭대기 1)와 덩이 번호별 밝기 흔들기."""
    h = np.zeros((N, N), np.float32)
    tone = np.zeros((N, N), np.float32)
    for _ in range(count):
        cx, cy = rng.uniform(0, N, 2)
        r = rng.uniform(rmin, rmax)
        top = rng.uniform(0.55, 1.0)
        t = rng.uniform(-1, 1)
        R = int(r) + 2
        xs = np.arange(int(cx) - R, int(cx) + R + 1)
        ys = np.arange(int(cy) - R, int(cy) + R + 1)
        X, Y = np.meshgrid(xs, ys)
        d2 = ((X - cx) ** 2 + (Y - cy) ** 2) / (r * r)
        dome = np.where(d2 < 1.0, top * np.clip(1.0 - d2, 0, 1) ** 1.4, 0.0).astype(np.float32)
        iy, ix = Y % N, X % N
        cur = h[iy, ix]
        win = dome > cur
        tone[iy[win], ix[win]] = t
        # 부드러운 합(가장 높은 것 + 겹친 몫 조금) — 덩이 경계가 칼로 자른 원처럼 보이지 않게
        h[iy, ix] = np.maximum(cur, dome) + 0.35 * np.minimum(cur, dome)
    return h, tone


def main() -> None:
    rng = np.random.default_rng(96)
    big, big_t = clumps(rng, 260, 16.0, 40.0)     # 큰 쿠션(1장 = 1m → 지름 3~8cm)
    small, small_t = clumps(rng, 1600, 3.0, 8.0)   # 작은 덩이(사이를 메움)
    hgt = big + small * 0.35
    tone = np.where(big >= small * 0.35, big_t, small_t)
    fiber = band_noise(rng, 1.2, 3.0)
    broad = band_noise(rng, 120.0, 400.0)
    mid = band_noise(rng, 24.0, 80.0)
    hgt = hgt * 0.62 + fiber * 0.16 + mid * 0.14 + broad * 0.08
    hgt = (hgt - hgt.min()) / (hgt.max() - hgt.min())

    # 색: 틈(어두운 녹갈) → 몸(녹) → 꼭대기(밝은 노란 녹), 넓은 얼룩이 노란 쪽/짙은 쪽을 오간다
    deep = np.array([0.10, 0.13, 0.06])
    body = np.array([0.27, 0.36, 0.13])
    tip = np.array([0.46, 0.52, 0.20])
    warm = np.array([0.40, 0.45, 0.14])
    dead = np.array([0.30, 0.25, 0.14])
    t = np.clip(hgt, 0, 1)[..., None]
    col = np.where(t < 0.45, deep + (body - deep) * (t / 0.45), body + (tip - body) * ((t - 0.45) / 0.55))
    zone = np.clip(broad * 1.6, -1, 1)[..., None]
    col = col + (warm - body) * np.clip(zone, 0, 1) * 0.55 * t - 0.25 * np.clip(-zone, 0, 1) * col
    col = col * (1.0 + 0.07 * tone[..., None]) * (1.0 + 0.22 * fiber[..., None])
    deadm = np.clip((band_noise(rng, 60.0, 160.0) - 0.55) * 4.0, 0, 1)[..., None] * 0.55
    col = col + (dead * (0.6 + 0.6 * t) - col) * deadm
    srgb = np.clip(col, 0, 1)
    Image.fromarray((srgb * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "tree_moss_diff.jpg"), quality=92)

    # 법선(GL: 초록 = 위): 높이 기울기
    k = 5.0
    gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.5 * k
    gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.5 * k
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "tree_moss_nor.jpg"), quality=92)
    print("이끼 질감 → assets/textures/tree_moss_diff.jpg · tree_moss_nor.jpg")


if __name__ == "__main__":
    main()
