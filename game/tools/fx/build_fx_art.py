"""스킬 이펙트 그림 굽기(g1.3.53) — 바닥 균열·룬 원·먼지 뭉치.

바닥에 붙는 그림(데칼)은 채널마다 뜻이 다르다(셰이더 ground_glyph.gdshader가 읽는다):
  R = 그을음·깨진 땅(어둡게 덮는 양), G = 갈라진 틈 속 빛(뜨거운 심), B = 룬 글자·선(룬 원만).
갈라짐은 무작위 걸음(꺾이며 가늘어지는 선 + 가지)으로 그리고, 2배로 그려 줄여 계단을 없앤다.
같은 시드 = 같은 그림(다시 구워도 그대로).

  /tmp/uienv/bin/python -I game/tools/fx/build_fx_art.py
"""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fx")

# 칼에 새긴 룬 글자와 같은 획(procgen._GLYPHS) — 바닥 룬 원도 같은 글자를 쓴다(컨셉 통일)
GLYPHS = [
    [((0.5, 0.0), (0.5, 1.0)), ((0.5, 0.7), (0.9, 0.95)), ((0.5, 0.45), (0.1, 0.2))],
    [((0.3, 0.0), (0.3, 1.0)), ((0.3, 1.0), (0.85, 0.65)), ((0.85, 0.65), (0.3, 0.35))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.1, 0.8), (0.9, 0.55)), ((0.1, 0.55), (0.9, 0.8))],
    [((0.2, 0.0), (0.2, 1.0)), ((0.8, 0.0), (0.8, 1.0)), ((0.2, 0.75), (0.8, 0.4))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.1, 0.65), (0.5, 1.0)), ((0.9, 0.65), (0.5, 1.0)), ((0.5, 0.3), (0.85, 0.1))],
    [((0.5, 0.15), (0.15, 0.5)), ((0.15, 0.5), (0.5, 0.85)), ((0.5, 0.85), (0.85, 0.5)), ((0.85, 0.5), (0.5, 0.15)),
     ((0.5, 0.0), (0.5, 0.15)), ((0.5, 0.85), (0.5, 1.0))],
    [((0.35, 0.0), (0.35, 1.0)), ((0.35, 0.6), (0.85, 0.85)), ((0.35, 0.3), (0.85, 0.55))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.15, 1.0), (0.5, 0.6)), ((0.85, 1.0), (0.5, 0.6))],
]


def crack_walk(rng: random.Random, x: float, y: float, ang: float, length: float, step: float, w0: float,
               jitter: float, branch: float, depth: int, out: list, drift: float = 0.7, fork=(0.45, 1.0)) -> None:
    """(x,y)에서 ang쪽으로 꺾이며 가늘어지는 갈라짐 한 줄. out에 (점들, 굵기들)을 쌓는다."""
    pts = [(x, y)]
    ws = [w0]
    n = max(2, int(length / step))
    a = ang
    for i in range(n):
        a += rng.uniform(-jitter, jitter)
        a = ang + max(-drift, min(drift, a - ang))   # 처음 방향에서 너무 벗어나지 않게
        x += math.cos(a) * step
        y += math.sin(a) * step
        f = 1.0 - (i + 1) / n
        pts.append((x, y))
        ws.append(max(w0 * (0.15 + 0.85 * f), 0.6))
        if depth > 0 and rng.random() < branch and 0.15 < f < 0.9:
            side = rng.choice((-1, 1))
            crack_walk(rng, x, y, a + side * rng.uniform(fork[0], fork[1]), length * f * rng.uniform(0.35, 0.6), step,
                       ws[-1] * 0.7, jitter, branch * 0.5, depth - 1, out, drift, fork)
    out.append((pts, ws))


def draw_cracks(size: int, lines: list, scale: float) -> tuple[np.ndarray, np.ndarray]:
    """갈라짐 줄들 → (넓은 그을음, 가는 빛 심) 두 장(0~1)."""
    big = size * 2
    wide = Image.new("L", (big, big), 0)
    core = Image.new("L", (big, big), 0)
    dw, dc = ImageDraw.Draw(wide), ImageDraw.Draw(core)
    for pts, ws in lines:
        for i in range(len(pts) - 1):
            p0 = (pts[i][0] * scale * 2, pts[i][1] * scale * 2)
            p1 = (pts[i + 1][0] * scale * 2, pts[i + 1][1] * scale * 2)
            w = ws[i] * 2
            dw.line([p0, p1], fill=255, width=max(2, int(w * 3.2)))
            dc.line([p0, p1], fill=255, width=max(1, int(w)))
            r = w * 1.6
            dw.ellipse([p1[0] - r, p1[1] - r, p1[0] + r, p1[1] + r], fill=255)
    wide = wide.resize((size, size), Image.LANCZOS)
    core = core.resize((size, size), Image.LANCZOS)
    a = np.asarray(wide, np.float32) / 255.0
    b = np.asarray(core, np.float32) / 255.0
    a = np.clip(ndi.gaussian_filter(a, 2.2) * 1.4, 0, 1)
    b = np.clip(ndi.gaussian_filter(b, 0.6) * 1.2, 0, 1)
    return a, b


def save(name: str, r: np.ndarray, g: np.ndarray, b: np.ndarray) -> None:
    img = np.stack([r, g, b], -1)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name))
    print("구움", name, img.shape)


def noise(size: int, seed: int, octaves=(8, 16, 32, 64)) -> np.ndarray:
    rs = np.random.RandomState(seed)
    acc = np.zeros((size, size), np.float32)
    amp = 1.0
    tot = 0.0
    for o in octaves:
        n = rs.rand(o, o).astype(np.float32)
        n = np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC), np.float32) / 255
        acc += n * amp
        tot += amp
        amp *= 0.55
    return acc / tot


def ring_crack(rng: random.Random, c: float, r: float, a0: float, a1: float, step: float, w: float, out: list) -> None:
    """둘레 방향으로 꺾이며 이어지는 갈라짐(거미줄처럼 방사 갈라짐을 잇는 고리 조각)."""
    pts = []
    ws = []
    n = max(3, int(abs(a1 - a0) * r / step))
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        rr = r * (1.0 + rng.uniform(-0.06, 0.06))
        pts.append((c + math.cos(a) * rr, c + math.sin(a) * rr))
        ws.append(w * (0.5 + 0.5 * math.sin(math.pi * i / n)))
    out.append((pts, ws))


def crack_radial(size=512) -> None:
    """내려찍은 자리: 가운데 움푹 꺼진 자리 + 꺾이며 뻗는 방사 갈라짐 + 그 사이를 잇는 고리 조각(깨진 땅판).
    나무뿌리처럼 보이지 않게 가지를 줄이고 꺾임을 크게(각진 땅 갈라짐)."""
    rng = random.Random(11)
    c = size / 2
    lines: list = []
    n = 10
    angs = []
    for k in range(n):
        ang = (k + rng.uniform(-0.3, 0.3)) / n * math.tau
        angs.append(ang)
        r0 = rng.uniform(0.07, 0.11) * size
        crack_walk(rng, c + math.cos(ang) * r0, c + math.sin(ang) * r0, ang, rng.uniform(0.26, 0.42) * size,
                   size * 0.04, rng.uniform(5.5, 8.0), 0.55, 0.12, 1, lines, 0.45, (0.4, 0.8))
    for k in range(n):   # 고리 조각: 이웃한 방사 갈라짐 사이를 띄엄띄엄 잇는다
        if rng.random() < 0.55:
            r = rng.choice((0.2, 0.3, 0.38)) * size
            a0 = angs[k]
            a1 = angs[(k + 1) % n] + (math.tau if k == n - 1 else 0)
            ring_crack(rng, c, r, a0, a1, size * 0.03, rng.uniform(3.0, 4.5), lines)
    wide, core = draw_cracks(size, lines, 1.0)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    rr = np.hypot(xx - c, yy - c) / (size / 2)
    nz = noise(size, 5)
    crater = np.clip((0.15 + 0.05 * (nz - 0.5) - rr) / 0.03, 0, 1)            # 움푹 꺼진 가운데
    rim = np.exp(-((rr - 0.16 - 0.04 * (nz - 0.5)) / 0.025) ** 2)              # 가장자리 솟은 흙(빛 테)
    soot = np.clip(1.0 - rr / 0.6, 0, 1) ** 1.6 * (0.55 + 0.45 * nz)           # 그을음
    edge = np.clip((1.0 - rr) / 0.12, 0, 1)
    r = np.clip(np.maximum(wide * 0.95, np.maximum(soot * 0.62, crater * 0.9)), 0, 1) * edge
    hot = np.clip(1.15 - rr * 0.9, 0.3, 1.0)                                    # 가운데일수록 뜨겁게
    g = np.clip(np.maximum(core * hot, np.maximum(crater * 0.7 * (0.5 + 0.5 * nz), rim * 0.4)), 0, 1) * edge
    save("crack_radial.png", r, g, np.zeros_like(r))


def crack_cone(size=512) -> None:
    """대지 가르기: 왼쪽 가운데(칼을 꽂은 자리)에서 앞(오른쪽)으로 부채꼴로 찢어지는 땅."""
    rng = random.Random(23)
    cy = size / 2
    lines: list = []
    half = math.radians(25)
    n = 7
    for k in range(n):
        f = k / (n - 1)
        ang = -half + 2 * half * f + rng.uniform(-0.05, 0.05)
        main = abs(f - 0.5) < 0.1
        crack_walk(rng, size * 0.02, cy, ang, size * (0.95 if main else rng.uniform(0.6, 0.85)), size * 0.04,
                   9.0 if main else rng.uniform(5.0, 7.0), 0.4, 0.14, 1, lines, 0.22, (0.3, 0.6))
    wide, core = draw_cracks(size, lines, 1.0)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    u = xx / size
    v = (yy - cy) / (size / 2)
    nz = noise(size, 9)
    # 가운데 깊은 고랑(칼이 끌고 간 자리) + 부채꼴 안 그을음
    gouge = np.clip(1.0 - np.abs(v) / (0.05 + 0.04 * u + 0.03 * (nz - 0.5)), 0, 1) * np.clip(1.0 - u / 0.9, 0, 1)
    inside = np.clip((math.tan(half) * u * 1.15 - np.abs(v)) / 0.08, 0, 1)
    soot = inside * (0.5 + 0.5 * nz) * np.clip(1.0 - u, 0, 1) ** 0.6
    fade = np.clip((1.0 - u) / 0.12, 0, 1) * np.clip(u / 0.02, 0, 1)
    r = np.clip(np.maximum(wide, np.maximum(soot * 0.55, gouge)), 0, 1) * fade
    hot = np.clip(1.1 - u * 0.75, 0.3, 1.0)
    g = np.clip(np.maximum(core * hot, gouge * 0.9 * (0.6 + 0.4 * nz)), 0, 1) * fade
    save("crack_cone.png", r, g, np.zeros_like(r))


def rune_circle(size=512) -> None:
    """룬 원: 바깥 고리 두 겹 사이에 칼과 같은 룬 글자 16개, 안쪽 고리·눈금·가운데 마름모(룬 해방·룬 파열)."""
    big = size * 2
    img = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(img)
    c = big / 2
    R = big / 2

    def ring(rad: float, w: float) -> None:
        d.ellipse([c - rad, c - rad, c + rad, c + rad], outline=255, width=max(1, int(w)))

    ring(R * 0.96, R * 0.012)
    ring(R * 0.80, R * 0.008)
    ring(R * 0.52, R * 0.010)
    ring(R * 0.47, R * 0.006)
    n = 18
    gw, gh = R * 0.085, R * 0.12
    for k in range(n):
        a = k / n * math.tau
        mid = R * 0.88
        strokes = GLYPHS[(k * 5 + 3) % len(GLYPHS)]
        ca, sa = math.cos(a), math.sin(a)
        for (u0, v0), (u1, v1) in strokes:
            pts = []
            for u, v in ((u0, v0), (u1, v1)):
                lx = (u - 0.5) * gw           # 둘레 방향
                ly = (v - 0.5) * gh           # 반지름 방향(바깥이 글자 위)
                px = c + ca * (mid + ly) - sa * lx
                py = c + sa * (mid + ly) + ca * lx
                pts.append((px, py))
            d.line(pts, fill=255, width=max(2, int(R * 0.013)))
    for k in range(48):   # 안쪽 고리 눈금
        a = k / 48 * math.tau
        l0, l1 = R * 0.52, R * (0.6 if k % 4 == 0 else 0.56)
        d.line([(c + math.cos(a) * l0, c + math.sin(a) * l0), (c + math.cos(a) * l1, c + math.sin(a) * l1)],
               fill=255, width=max(1, int(R * 0.008)))
    for k in range(8):   # 안쪽 팔각 별(두 겹 네모 — 룬 함 창의 마름모를 겹친 꼴)
        a = k / 8 * math.tau + math.pi / 8
        a2 = a + math.pi * 3 / 4
        p0 = (c + math.cos(a) * R * 0.46, c + math.sin(a) * R * 0.46)
        p1 = (c + math.cos(a2) * R * 0.46, c + math.sin(a2) * R * 0.46)
        d.line([p0, p1], fill=255, width=max(1, int(R * 0.008)))
    dm = R * 0.12
    d.polygon([(c, c - dm), (c + dm * 0.7, c), (c, c + dm), (c - dm * 0.7, c)], outline=255, width=max(2, int(R * 0.012)))
    lines = np.asarray(img.resize((size, size), Image.LANCZOS), np.float32) / 255.0
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    rr = np.hypot(xx - size / 2, yy - size / 2) / (size / 2)
    halo = np.clip(ndi.gaussian_filter(lines, 4.0) * 2.6, 0, 1)
    soot = np.clip(1.0 - rr, 0, 1) ** 0.8 * 0.3 * (rr < 0.98)
    r = np.clip(np.maximum(soot, halo * 0.8), 0, 1)
    g = np.clip(halo * 0.3, 0, 1)
    b = np.clip(lines * 0.95, 0, 1)
    save("rune_circle.png", r, g, b)


def puff(size=128) -> None:
    """먼지·연기 뭉치 4장(2×2 묶음): 부드럽게 번지는 구름(가장자리가 칼같이 서지 않게) + 안쪽 결.
    g1.3.53 고침: 꽃잎처럼 튀어나온 가장자리(각도 sin 덩이) + 짙은 알파가 별 모양 도장처럼 보였다 →
    덩이는 아주 약하게, 가장자리는 넓게 번지고, 안쪽은 여러 겹 잡음으로 뭉게뭉게."""
    out = np.zeros((size * 2, size * 2), np.float32)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    for k in range(4):
        # 가운데를 살짝 비껴 둔 작은 뭉치 셋을 겹쳐 한 덩어리 구름으로(둥근 원판 하나보다 덜 기계적)
        rng = np.random.default_rng(70 + k)
        m = np.zeros((size, size), np.float32)
        for j in range(3):
            cx = size / 2 + rng.uniform(-0.12, 0.12) * size
            cy = size / 2 + rng.uniform(-0.12, 0.12) * size
            rad = rng.uniform(0.26, 0.34) * size
            d = np.hypot(xx - cx, yy - cy) / rad
            m = np.maximum(m, np.exp(-d * d * 1.6))
        nz = noise(size, 30 + k, (6, 12, 24))
        nz2 = noise(size, 50 + k, (3, 6))
        m = m * (0.55 + 0.6 * nz) * (0.8 + 0.4 * nz2)
        # 판 가장자리에서는 반드시 0(잘린 네모 테가 보이지 않게)
        rr = np.hypot(xx - size / 2, yy - size / 2) / (size / 2)
        m *= np.clip((1.0 - rr) / 0.25, 0, 1)
        m = np.clip(m / max(m.max(), 1e-4), 0, 1) ** 1.15
        oy, ox = (k // 2) * size, (k % 2) * size
        out[oy:oy + size, ox:ox + size] = m
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "L").save(os.path.join(OUT, "puff.png"))
    print("구움 puff.png", out.shape)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    crack_radial()
    crack_cone()
    rune_circle()
    puff()
