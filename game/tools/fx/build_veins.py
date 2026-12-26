#!/usr/bin/env python3
"""땅이 터지기 전에 뻗는 금(fx_vein.gdshader). 2x2칸 묶음.
R = 금(가운데 1, 가로 0), G = 가운데에서 그 자리까지 금이 뻗는 차례 0~1, B = 금 둘레로 번지는 열.
쓰기: python3 tools/fx/build_veins.py  (게임 폴더에서)"""
import math
import random
import numpy as np
from PIL import Image
from scipy import ndimage

S = 1024          # 한 칸(2배로 그려 줄임)
OUT = "assets/fx/veins.png"


def web(seed: int) -> np.ndarray:
    rnd = random.Random(seed)
    order = np.zeros((S, S), np.float32)
    width = np.zeros((S, S), np.float32)
    hit = np.zeros((S, S), bool)

    def dab(x: float, y: float, w: float, o: float) -> None:
        i, j = int(y), int(x)
        if 2 <= i < S - 2 and 2 <= j < S - 2 and not hit[i, j]:
            hit[i, j] = True
            order[i, j] = o
            width[i, j] = w

    def grow(x: float, y: float, a: float, w: float, gone: float, reach: float, depth: int) -> None:
        turn = 0.0
        curl = rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.2)
        while gone < reach:
            seg = rnd.uniform(14, 52)
            turn = turn * 0.35 + rnd.gauss(0, 0.36)
            out = math.atan2(y - S / 2, x - S / 2)
            far = math.hypot(x - S / 2, y - S / 2) / (S / 2)
            aim = out + curl * max(far - 0.62, 0) * 3.4      # 끝에 가면 옆으로 휘어 둘레를 감는다
            a += turn + 0.5 * math.sin(aim - a)
            for _ in range(int(seg)):
                x += math.cos(a)
                y += math.sin(a)
                gone += 1
                k = gone / reach
                dab(x, y, w * (1 - 0.75 * k) * rnd.uniform(0.75, 1.25), min(gone / (S * 0.62), 1))
            if depth < 3 and rnd.random() < (0.13, 0.07, 0.0)[depth]:
                s = rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.1)
                grow(x, y, a + s, w * 0.6, gone, min(gone + rnd.uniform(0.1, 0.42) * S * 0.5, S * 0.6), depth + 1)
            if math.hypot(x - S / 2, y - S / 2) > S * 0.47:
                return

    n = rnd.randint(8, 10)
    for i in range(n):
        a = math.tau * (i + rnd.uniform(-0.3, 0.3)) / n
        grow(S / 2 + math.cos(a) * 14, S / 2 + math.sin(a) * 14, a, rnd.uniform(5.5, 11.0), 0, rnd.uniform(0.34, 0.62) * S, 0)
    d, (ii, jj) = ndimage.distance_transform_edt(~hit, return_indices=True)
    w = ndimage.gaussian_filter(width[ii, jj], 1.5)
    ragged = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=(S, S)), 3)
    ragged /= ragged.std()
    line = np.clip(1.15 - d / np.maximum(w * (1 + 0.28 * ragged), 0.8), 0, 1)
    glow = np.exp(-d / (6 + 3.4 * w)) * np.clip(w / 6, 0.25, 1)
    o = ndimage.gaussian_filter(order[ii, jj], 1.0)
    yy, xx = np.mgrid[0:S, 0:S]
    rim = np.clip((0.5 - np.hypot(xx - S / 2, yy - S / 2) / S) * 24, 0, 1)
    return np.stack([line * rim, o, glow * rim], -1)


top = np.concatenate([web(3), web(11)], 1)
low = np.concatenate([web(23), web(42)], 1)
a = (np.concatenate([top, low], 0) * 255).astype(np.uint8)
Image.fromarray(a).save(OUT)
