"""등불 창의 작은 표시(단·빛 알)를 룬과 같은 방식으로 굽는다: 검은 돌에 판 홈의 높이로 그늘을 셈하고, 빛은 홈 바닥에서만 나온다.
쓰는 법: python3 -I tools/ui/rune/bake_marks.py assets/ui/runes  → mark_seg_{0,1,2}.png(단: 꺼짐·켤 수 있음·켜짐) mark_pit_{0,2}.png(빛 한 알)"""
import sys
import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1]
SS = 4


def noise(h, w, cell, rng):
    a = rng.random((max(h // cell, 1) + 2, max(w // cell, 1) + 2)).astype(np.float32)
    return np.asarray(Image.fromarray(a).resize((w, h), Image.BICUBIC))


def blur(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255


def bake(name, w, h, dist, depth_w, seed):
    """dist = 홈 가운데 선까지의 거리(0 = 바닥 한가운데), depth_w = 홈 반너비(점)."""
    rng = np.random.default_rng(seed)
    H, W = h * SS, w * SS
    y, x = np.mgrid[0:H, 0:W].astype(np.float32) / SS
    rough = (noise(H, W, 26, rng) - .5) * 5 + (noise(H, W, 9, rng) - .5) * 2.2
    edge = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y)) + rough * .55   # 깨진 돌 조각의 가장자리
    alpha = np.clip((edge - 2) * 1.5, 0, 1)
    d = dist(x, y) + rough * .32
    alpha = alpha * np.clip((depth_w * 1.75 - d) / (depth_w * .55), 0, 1)     # 홈과 그 턱만 남김(네모난 받침 없이 창 바닥에 바로 팬 것처럼)
    wall = np.clip((d - depth_w * .45) / (depth_w * .5), 0, 1)     # 0 바닥 · 1 돌 윗면
    z = wall * 9 + np.clip(edge / 7, 0, 1) * 7 + rough * .5 + (noise(H, W, 4, rng) - .5) * .7
    gy, gx = np.gradient(z * SS)
    n = np.stack([-gx / SS, -gy / SS, np.full_like(gx, .9)])
    n /= np.sqrt((n ** 2).sum(0))
    lit = np.clip(n[0] * -.45 + n[1] * -.7 + n[2] * .55, 0, 1)
    stone = (.16 + .62 * lit ** 1.3) * (.35 + .65 * wall)
    base = np.stack([stone * .40, stone * .372, stone * .345], -1)
    floor = 1 - wall
    core = np.clip(1 - d / (depth_w * .62), 0, 1)
    for st, p in {0: 0.0, 1: .34, 2: 1.0}.items():
        fl = floor * (.72 + .5 * (noise(H, W, 14, np.random.default_rng(seed + 7)) - .3))
        heat = np.clip(fl * .75 + core * .6, 0, 1.3) * p
        fire = np.stack([np.clip(heat * 1.55, 0, 1.1), np.clip(heat ** 1.7 * .92, 0, 1), np.clip(heat ** 3.6 * .55, 0, 1)], -1)
        spill = blur(floor * p, 5 * SS)[..., None] * np.array([.42, .17, .05]) * (.3 + lit[..., None])   # 벽과 턱에 번진 빛
        rgb = np.clip(base + spill + fire, 0, 1)
        im = np.dstack([rgb, alpha])
        Image.fromarray((im * 255).astype(np.uint8), "RGBA").resize((w, h), Image.LANCZOS).save(f"{OUT}/{name}_{st}.png")


def seg(x, y):   # 두 번 꺾이고 끝으로 갈수록 좁아지는 홈(룬의 굵은 홈 한 마디)
    mid = np.interp(x, [20, 62, 78, 140], [34, 25, 33, 22])
    thin = np.interp(x, [18, 40, 92, 142], [7, 0, 0, 8])
    out = np.maximum(np.maximum(22 - x, x - 140), 0)
    return np.hypot(np.abs(y - mid) + thin, out)


def pit(x, y):   # 룬 핵 한 알: 길쭉하게 패인 구멍
    return np.hypot((x - 32) * 1.25, (y - 32) * .82)


bake("mark_seg", 160, 56, seg, 12, 3)
bake("mark_pit", 64, 64, pit, 15, 11)
