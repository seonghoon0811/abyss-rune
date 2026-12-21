"""세계 지도(월드맵) 바탕 그림 굽기 — g1.3.115.

아트 한 줄 「잿빛 판화, 룬의 빛」대로: 세상은 채도 뺀 잿빛 동판화(등고선·빗금·점묘), 색은 빛에만
(R2 청록 룬 이끼·R3 주황 광맥·작은 심연 탁한 자주 #9a5a86). 지역 모양·경계·안개·글자·아이콘은 게임이 위에 그린다
(가 본 곳에 따라 바뀌므로). 이 그림은 땅 생김새만.

자리는 data/world.json의 마디 at(장마다 가로 0~1000, 세로 0~600)을 그대로 쓴다 → world.json의 자리를 바꾸면 다시 굽는다.
    python3 game/tools/ui/build_worldmap_art.py      (numpy·scipy·pillow, /tmp/uienv)
→ game/assets/ui/worldmap_surface.png · worldmap_under.png · worldmap_rift.png (2000×1200, 지도 1 = 2화소)
"""
from __future__ import annotations

import json
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(GAME, "assets", "ui")
W, H = 2000, 1200
K = 2.0  # 지도 1 → 화소


def load_world() -> dict:
    with open(os.path.join(GAME, "data", "world.json"), encoding="utf-8") as f:
        return json.load(f)


# ------------------------------------------------------------------ 잡음

def fbm(seed: int, scales=(256, 128, 64, 32, 16, 8), amps=None, w=W, h=H) -> np.ndarray:
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amps = amps or [1.0 / (i + 1) ** 0.9 for i in range(len(scales))]
    for s, a in zip(scales, amps):
        g = rng.random((h // s + 3, w // s + 3)).astype(np.float32)
        z = ndimage.zoom(g, s, order=3)[:h, :w]
        out += z * a
    out -= out.min()
    out /= max(out.max(), 1e-6)
    return out


def ridged(seed: int, scales=(192, 96, 48, 24)) -> np.ndarray:
    n = fbm(seed, scales)
    return 1.0 - np.abs(n * 2.0 - 1.0)


def gauss(cx: float, cy: float, r: float) -> np.ndarray:
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    return np.exp(-(((xx - cx) ** 2 + (yy - cy) ** 2) / (2.0 * r * r)))


def dist_to_poly(pts: list[tuple[float, float]]) -> np.ndarray:
    """화소마다 꺾은선까지 거리(화소)."""
    img = Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(img)
    d.line(pts, fill=0, width=3)
    return ndimage.distance_transform_edt(np.array(img) > 0).astype(np.float32)


def wiggle(a: tuple, b: tuple, rng: random.Random, amp: float, n: int = 24) -> list:
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L, dx / L
    ph = rng.random() * 6.28
    ph2 = rng.random() * 6.28
    pts = []
    for i in range(n + 1):
        t = i / n
        o = (math.sin(t * math.pi * 2.0 + ph) * 0.6 + math.sin(t * math.pi * 5.0 + ph2) * 0.4) * amp * math.sin(t * math.pi)
        pts.append((ax + dx * t + nx * o, ay + dy * t + ny * o))
    return pts


# ------------------------------------------------------------------ 판화 칠하기

def engrave(height: np.ndarray, base: tuple, ink: tuple, light: tuple, contour_step: float, hatch_k: float,
            seed: int) -> np.ndarray:
    """높이 → 동판화: 바탕 + 언덕 그늘(북서 빛) + 밝은 등고선 + 그늘 속에만 가는 빗금 + 종이 결."""
    hs = ndimage.gaussian_filter(height, 2.0)
    gy, gx = np.gradient(hs * 60.0)
    shade = np.clip(0.5 + (-gx * 0.7 - gy * 0.7) * 0.8, 0.0, 1.0)            # 1 = 밝은 면
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    hatch = (np.sin((xx + yy) * 0.9) * 0.5 + 0.5)                            # 45° 빗금(촘촘)
    hatch2 = (np.sin((xx - yy) * 0.9) * 0.5 + 0.5)
    dark = np.clip((0.42 - shade) * 3.0, 0.0, 1.0)
    hatch_ink = (hatch > 0.7) * dark * hatch_k * 0.6
    hatch_ink += (hatch2 > 0.75) * np.clip(dark * 2.0 - 1.0, 0, 1) * hatch_k * 0.5
    # 등고선: 밝은 잉크(동판에 긁은 선), 다섯 줄마다 진하게
    q = hs / contour_step
    fr = np.abs(q - np.round(q))
    gm = np.hypot(*np.gradient(q))
    cl = np.clip(1.0 - fr / np.maximum(gm * 1.2, 1e-4), 0.0, 1.0)
    major = (np.abs(np.round(q) % 5) < 0.5)
    cl = cl * np.where(major, 0.5, 0.22)
    grain = fbm(seed + 9, (8, 4, 2), [0.5, 0.3, 0.2])
    base_v = np.array(base, np.float32)
    ink_v = np.array(ink, np.float32)
    light_v = np.array(light, np.float32)
    img = np.ones((H, W, 3), np.float32) * base_v
    img *= (0.7 + 0.6 * shade[..., None])                                    # 언덕 그늘(진하게)
    img += (grain[..., None] - 0.5) * 0.03
    a_ink = np.clip(hatch_ink, 0.0, 1.0)[..., None]
    img = img * (1.0 - a_ink) + ink_v * a_ink
    img += cl[..., None] * light_v * 0.22
    return img


def vignette(img: np.ndarray, k: float = 1.0) -> np.ndarray:
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    nx = (xx / W - 0.5) * 2.0
    ny = (yy / H - 0.5) * 2.0
    v = np.clip(1.0 - (np.maximum(np.abs(nx) ** 3.0, np.abs(ny) ** 3.0)) * 0.85 * k, 0.0, 1.0)
    v = v * (0.75 + 0.25 * np.clip(1.0 - (nx * nx + ny * ny) * 0.35, 0, 1))
    return img * v[..., None]


class Ink:
    """2배 크기로 그려 줄이는 선·도장 층(RGBA)."""

    def __init__(self) -> None:
        self.s = 2
        self.im = Image.new("RGBA", (W * self.s, H * self.s), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def P(self, x: float, y: float) -> tuple:
        return (x * self.s, y * self.s)

    def line(self, pts, col, w=1.0):
        self.d.line([self.P(*p) for p in pts], fill=col, width=max(1, int(round(w * self.s))), joint="curve")

    def poly(self, pts, fill=None, outline=None, w=1.0):
        self.d.polygon([self.P(*p) for p in pts], fill=fill, outline=outline, width=max(1, int(round(w * self.s))))

    def circle(self, x, y, r, fill=None, outline=None, w=1.0):
        self.d.ellipse([self.P(x - r, y - r), self.P(x + r, y + r)], fill=fill, outline=outline,
                       width=max(1, int(round(w * self.s))))

    def dots(self, pts, col, r=0.8):
        for (x, y) in pts:
            self.circle(x, y, r, fill=col)

    def done(self) -> np.ndarray:
        im = self.im.resize((W, H), Image.LANCZOS)
        return np.asarray(im).astype(np.float32) / 255.0


def over(img: np.ndarray, layer: np.ndarray) -> np.ndarray:
    a = layer[..., 3:4]
    return img * (1.0 - a) + layer[..., :3] * a


def glow_add(img: np.ndarray, mask: np.ndarray, col: tuple, radius: float, k: float) -> np.ndarray:
    g = ndimage.gaussian_filter(mask.astype(np.float32), radius)
    g = g / max(g.max(), 1e-6)
    return img + g[..., None] * np.array(col, np.float32) * k


def frame(ink: Ink, col_hi: tuple, col_lo: tuple) -> None:
    """가장자리 두 줄 테두리 + 룬 눈금 + 모서리 마름모."""
    m = 18
    for o, c, w in ((0, col_lo, 3.0), (0, col_hi, 1.2), (9, col_hi, 0.8)):
        ink.line([(m + o, m + o), (W - m - o, m + o), (W - m - o, H - m - o), (m + o, H - m - o), (m + o, m + o)], c, w)
    for x in range(m + 40, W - m - 30, 40):
        ink.line([(x, m), (x, m + 9)], col_hi, 0.7)
        ink.line([(x, H - m - 9), (x, H - m)], col_hi, 0.7)
    for y in range(m + 40, H - m - 30, 40):
        ink.line([(m, y), (m + 9, y)], col_hi, 0.7)
        ink.line([(W - m - 9, y), (W - m, y)], col_hi, 0.7)
    for (x, y) in ((m + 4, m + 4), (W - m - 4, m + 4), (W - m - 4, H - m - 4), (m + 4, H - m - 4)):
        ink.poly([(x, y - 12), (x + 12, y), (x, y + 12), (x - 12, y)], fill=col_lo, outline=col_hi, w=1.2)


def compass(ink: Ink, cx: float, cy: float, r: float, col: tuple, dim: tuple) -> None:
    """룬 나침반(R02 문법: 고리로 감싼 핵 + 네 꼭짓점 별 + 마름모 끝)."""
    ink.circle(cx, cy, r, outline=dim, w=1.0)
    ink.circle(cx, cy, r * 0.82, outline=col, w=1.0)
    ink.circle(cx, cy, r * 0.25, outline=col, w=1.2)
    for i in range(4):
        a = i * math.pi / 2 - math.pi / 2
        ca, sa = math.cos(a), math.sin(a)
        nx, ny = -sa, ca
        L = r * (1.15 if i == 0 else 0.95)
        ink.poly([(cx + nx * r * 0.12, cy + ny * r * 0.12), (cx + ca * L, cy + sa * L),
                  (cx - nx * r * 0.12, cy - ny * r * 0.12)], fill=col if i == 0 else dim, outline=col, w=0.8)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        ca, sa = math.cos(a), math.sin(a)
        ink.line([(cx + ca * r * 0.3, cy + sa * r * 0.3), (cx + ca * r * 0.62, cy + sa * r * 0.62)], col, 0.8)
    ink.poly([(cx, cy - r * 1.32), (cx + 6, cy - r * 1.2), (cx, cy - r * 1.08), (cx - 6, cy - r * 1.2)], fill=col)


# ------------------------------------------------------------------ 지상

def tree(ink: Ink, x, y, s, col, shade):
    ink.circle(x + s * 0.35, y + s * 0.35, s, fill=shade)
    ink.circle(x, y, s, fill=(0, 0, 0, 0), outline=col, w=0.7)
    ink.line([(x - s * 0.5, y + s * 0.1), (x + s * 0.4, y - s * 0.4)], col, 0.5)


def mountain(ink: Ink, x, y, s, col, shade, rng=None):
    """동판화 산: 울퉁불퉁한 봉우리 윤곽(어두운 칠) + 빛 받는 왼쪽 능선 굵은 선 + 그늘진 오른쪽 면에 능선과 나란한 빗금."""
    rng = rng or random.Random(int(x * 7 + y * 13))
    peak = (x + rng.uniform(-0.15, 0.15) * s, y - s * rng.uniform(0.7, 1.0))
    left = [(x - s * 1.1, y + s * 0.5)]
    for t in (0.35, 0.7):
        left.append((left[0][0] + (peak[0] - left[0][0]) * t + rng.uniform(-0.08, 0.08) * s,
                     left[0][1] + (peak[1] - left[0][1]) * t + rng.uniform(-0.1, 0.05) * s))
    right = []
    for t in (0.3, 0.65):
        rx = peak[0] + (x + s * 1.1 - peak[0]) * t + rng.uniform(-0.08, 0.08) * s
        ry = peak[1] + (y + s * 0.5 - peak[1]) * t + rng.uniform(-0.05, 0.1) * s
        right.append((rx, ry))
    right.append((x + s * 1.1, y + s * 0.5))
    outline = left + [peak] + right
    ink.poly(outline, fill=(30, 28, 25, 255))
    ink.line(left + [peak], col, 1.3)                       # 빛 받는 능선
    ink.line([peak] + right, (col[0], col[1], col[2], 110), 0.7)
    # 그늘 면 빗금: 봉우리 → 바닥 여러 줄
    base_mid = (peak[0] + s * 0.25, y + s * 0.5)
    for k in range(1, 6):
        t = k / 6
        bx = peak[0] + (x + s * 1.1 - peak[0]) * t
        ink.line([(peak[0] + (bx - peak[0]) * 0.25, peak[1] + (y + s * 0.5 - peak[1]) * 0.25), (bx * 0.6 + base_mid[0] * 0.4, y + s * 0.5)],
                 (col[0], col[1], col[2], 70), 0.5)
    # 눈금 같은 작은 바위 점 몇 개
    for k in range(2):
        ink.circle(x + rng.uniform(-0.6, 0.6) * s, y + s * rng.uniform(0.2, 0.45), 0.8, fill=(col[0], col[1], col[2], 90))


def house(ink: Ink, x, y, s, rot, col, broken):
    c, sn = math.cos(rot), math.sin(rot)
    pts = [(-s, -s * 0.7), (s, -s * 0.7), (s, s * 0.7), (-s, s * 0.7)]
    P = [(x + px * c - py * sn, y + px * sn + py * c) for px, py in pts]
    if broken:
        ink.line(P[:3], col, 0.8)
    else:
        ink.poly(P, fill=(0, 0, 0, 0), outline=col, w=0.8)


def surface(world: dict) -> np.ndarray:
    nodes = {n["id"]: n for n in world["nodes"] if n["layer"] == "surface"}
    rng = random.Random(7)
    P = lambda n: (n["at"][0] * K, n["at"][1] * K)
    r1, r2, r3, r4 = (P(nodes[k]) for k in ("r1", "r2", "r3", "r4"))
    # 높이: 둘레 잡음 + R3 협곡 산줄기 + R2 숲 언덕 + R4 높은 대지 + 강 골짜기
    h = fbm(11) * 0.45
    h += ridged(12) * gauss(*r3, 220) * 1.3
    h += fbm(13, (96, 48, 24)) * gauss(*r2, 200) * 0.35
    h += gauss(*r4, 260) * 0.25
    river = wiggle((1270, -20), (1240, H + 20), rng, 70, 40)
    rd = dist_to_poly(river)
    h -= np.exp(-(rd / 60.0) ** 2) * 0.25
    img = engrave(h, (0.165, 0.158, 0.148), (0.07, 0.065, 0.06), (0.9, 0.85, 0.75), 0.035, 0.9, 1)
    # 강: 어두운 물 + 물결 가로줄
    water = rd < 9
    img[water] = img[water] * 0.35 + np.array([0.05, 0.06, 0.07]) * 0.65
    ink = Ink()
    bone = (205, 192, 165, 200)
    bone_d = (160, 148, 125, 150)
    shade = (0, 0, 0, 70)
    ink.line(river, (120, 120, 118, 160), 1.0)
    ink.line([(x + 10, y) for x, y in river], (90, 90, 90, 110), 0.6)
    # R1 잿빛 들판: 밭 조각(빗금 사각) + 농가 + 둘레 무너진 외성(끊긴 원) + 초소
    cx, cy = r1
    for i in range(60):
        a = rng.random() * 6.283
        d = 40 + rng.random() * 150
        x, y = cx + math.cos(a) * d * 1.15, cy + math.sin(a) * d * 0.85
        rot = rng.random() * 0.6 - 0.3
        s = 10 + rng.random() * 16
        c, sn = math.cos(rot), math.sin(rot)
        pts = [(-s, -s * 0.6), (s, -s * 0.6), (s, s * 0.6), (-s, s * 0.6)]
        Pp = [(x + px * c - py * sn, y + px * sn + py * c) for px, py in pts]
        ink.poly(Pp, fill=(0, 0, 0, 0), outline=bone_d, w=0.5)
        for k in range(1, 4):
            t = k / 4
            ink.line([(Pp[0][0] + (Pp[1][0] - Pp[0][0]) * t, Pp[0][1] + (Pp[1][1] - Pp[0][1]) * t),
                      (Pp[3][0] + (Pp[2][0] - Pp[3][0]) * t, Pp[3][1] + (Pp[2][1] - Pp[3][1]) * t)], (150, 140, 118, 90), 0.4)
    for i in range(26):
        a = rng.random() * 6.283
        d = 30 + rng.random() * 110
        house(ink, cx + math.cos(a) * d, cy + math.sin(a) * d * 0.8, 4 + rng.random() * 3, rng.random() * 3, bone, rng.random() < 0.4)
    # 외성(동쪽 반쪽 폐허 성벽 — 끊긴 호 + 탑)
    for i in range(18):
        a0 = -1.2 + i * 0.16
        if rng.random() < 0.3:
            continue
        a1 = a0 + 0.12
        arc = [(cx + 40 + math.cos(a0 + (a1 - a0) * t / 6) * 175, cy + math.sin(a0 + (a1 - a0) * t / 6) * 140) for t in range(7)]
        ink.line(arc, bone, 1.6)
        if i % 3 == 0:
            ink.circle(arc[0][0], arc[0][1], 4.0, fill=(40, 38, 35, 255), outline=bone, w=0.8)
    # 야영지 자리: 옛 성채 터(작은 팔각 성벽)
    camp = P(nodes["camp"])
    oct_ = [(camp[0] + math.cos(i * math.pi / 4 + math.pi / 8) * 26, camp[1] + math.sin(i * math.pi / 4 + math.pi / 8) * 22) for i in range(9)]
    ink.line(oct_, bone, 1.4)
    # R2 빛 결정 숲: 나무 도장 빽빽 + 청록 룬 이끼 점(빛은 아래 glow로)
    moss = np.zeros((H, W), np.float32)
    cx, cy = r2
    for i in range(520):
        a = rng.random() * 6.283
        d = math.sqrt(rng.random()) * 230
        x, y = cx + math.cos(a) * d * 1.4, cy + math.sin(a) * d * 0.75
        if y < 30 or y > H - 30:
            continue
        tree(ink, x, y, 5 + rng.random() * 4, (175, 170, 150, 170), shade)
        if rng.random() < 0.12:
            moss[int(min(max(y, 0), H - 1)), int(min(max(x, 0), W - 1))] = 1.0
    # R3 사슬 황무지: 산 도장 + 협곡 균열 + 주황 광맥
    vein = np.zeros((H, W), np.float32)
    cx, cy = r3
    peaks = []
    for row in range(4):
        for i in range(12):
            x = cx - 300 + i * 52 + rng.uniform(-14, 14) + row * 20
            y = cy - 110 + row * 52 + rng.uniform(-10, 10)
            if y > H - 50 or rng.random() < 0.15:
                continue
            peaks.append((y, x, 16 + rng.random() * 12 - row * 1.5))
    for y, x, sz in sorted(peaks):
        mountain(ink, x, y, sz, bone, (12, 11, 10, 200), rng)
    for k in range(5):
        a = (cx - 220 + k * 110, cy - 60 + rng.random() * 40)
        b = (a[0] + 60 + rng.random() * 60, cy + 120 + rng.random() * 40)
        cr = wiggle(a, b, rng, 18, 16)
        ink.line(cr, (20, 18, 16, 230), 2.2)
        ink.line([(x + 1.5, y) for x, y in cr], bone_d, 0.6)
        vimg = Image.new("L", (W, H), 0)
        ImageDraw.Draw(vimg).line(cr, fill=255, width=2)
        vein = np.maximum(vein, np.asarray(vimg).astype(np.float32) / 255.0)
    # R4 무너진 나라의 터: 큰 성벽 고리 + 탑 + 길 격자 + 가운데 대성당 자리(십자 평면)
    cx, cy = r4
    R = 190
    for i in range(48):
        a0 = i * 6.283 / 48
        if rng.random() < 0.22:
            continue
        a1 = a0 + 6.283 / 48 * 0.85
        arc = [(cx + math.cos(a0 + (a1 - a0) * t / 4) * R * 1.15, cy + math.sin(a0 + (a1 - a0) * t / 4) * R * 0.82) for t in range(5)]
        ink.line(arc, bone, 2.0)
        if i % 4 == 0:
            ink.circle(arc[0][0], arc[0][1], 5.5, fill=(40, 38, 35, 255), outline=bone, w=1.0)
    for gx in range(-5, 6):
        for gy in range(-4, 5):
            x, y = cx + gx * 34 + rng.random() * 6, cy + gy * 30 + rng.random() * 6
            if ((x - cx) / (R * 1.05)) ** 2 + ((y - cy) / (R * 0.75)) ** 2 > 1.0 or (abs(gx) < 2 and abs(gy) < 2):
                continue
            if rng.random() < 0.75:
                house(ink, x, y, 9 + rng.random() * 4, 0.0, bone_d, rng.random() < 0.5)
    cross = [(-14, -40), (14, -40), (14, -12), (38, -12), (38, 12), (14, 12), (14, 46), (-14, 46), (-14, 12), (-38, 12), (-38, -12), (-14, -12)]
    ink.poly([(cx + x, cy + y) for x, y in cross], fill=(30, 28, 26, 255), outline=bone, w=1.4)
    ink.circle(cx, cy - 40, 10, fill=(30, 28, 26, 255), outline=bone, w=1.2)
    # 길(지역 문 잇는 옛 큰길): 두 줄 점선
    for a, b in ((r1, r2), (r1, r3), (r1, r4)):
        pts = wiggle(a, b, rng, 26, 30)
        for i in range(0, len(pts) - 1, 2):
            ink.line([pts[i], pts[i + 1]], (190, 178, 150, 120), 1.0)
    # 다리(R1 → R4 큰길이 강을 건너는 곳)
    by = (r1[1] + r4[1]) * 0.5
    ink.line([(1225, by - 8), (1290, by - 8)], bone, 1.4)
    ink.line([(1225, by + 8), (1290, by + 8)], bone, 1.4)
    frame(ink, (190, 176, 145, 220), (12, 11, 10, 255))
    compass(ink, W - 120, H - 130, 46, (205, 190, 160, 230), (120, 110, 95, 200))
    img = over(img, ink.done())
    img = glow_add(img, moss, (0.25, 0.75, 0.68), 3.0, 0.5)
    img = glow_add(img, vein, (1.0, 0.5, 0.15), 1.5, 0.35)
    return vignette(img)


# ------------------------------------------------------------------ 지하

def under(world: dict) -> np.ndarray:
    nodes = {n["id"]: n for n in world["nodes"] if n["layer"] == "under"}
    rng = random.Random(21)
    P = lambda n: (n["at"][0] * K, n["at"][1] * K)
    # 바위: 세포 잡음 균열 + 굴(밝은 바닥) 덩어리
    h = fbm(31, (128, 64, 32, 16)) * 0.8
    cave = np.zeros((H, W), np.float32)
    for n in nodes.values():
        x, y = P(n)
        r = (n.get("r", 0) or 0) * K
        if n["kind"] == "hub":
            cave = np.maximum(cave, gauss(x, y, r * 0.75))
        else:
            cave = np.maximum(cave, gauss(x, y, 46))
    tunnels = []
    for ln in world["links"]:
        a, b = nodes.get(ln["a"]), nodes.get(ln["b"])
        if a is None or b is None:
            continue
        tunnels.append(wiggle(P(a), P(b), rng, 30, 30))
    # 얕은 지하 → 각자 위(지상) 쪽 갱도(위 가장자리로)
    for n in nodes.values():
        if n["kind"] == "dungeon" and n["at"][1] < 150:
            x, y = P(n)
            tunnels.append(wiggle((x, y), (x + rng.uniform(-30, 30), 20), rng, 10, 10))
    for t in tunnels:
        d = dist_to_poly(t)
        cave = np.maximum(cave, np.exp(-(d / 16.0) ** 2) * 0.8)
    cave = np.clip(cave + (fbm(33, (48, 24, 12)) - 0.5) * 0.55 * np.clip(cave * 3.0, 0, 1), 0.0, 1.0)   # 둥근 굴을 울퉁불퉁하게
    h = h * (1.0 - cave * 0.9) - cave * 0.4
    img = engrave(h, (0.11, 0.115, 0.125), (0.035, 0.037, 0.045), (0.7, 0.75, 0.85), 0.05, 1.0, 2)
    floor = np.clip(cave * 1.4, 0, 1)[..., None]
    img = img * (1.0 - floor * 0.6) + np.array([0.24, 0.23, 0.215]) * floor * 0.6
    ink = Ink()
    bone = (190, 190, 200, 190)
    bone_d = (140, 140, 150, 130)
    # 굴 가장자리 선(바닥 경계를 잉크로)
    edge = (cave > 0.35).astype(np.uint8)
    er = ndimage.binary_erosion(edge, iterations=2)
    rim = np.logical_and(edge, np.logical_not(er))
    img[rim] = img[rim] * 0.3 + np.array([0.55, 0.55, 0.6]) * 0.7
    # 종유석 점(바위 쪽 무작위)
    for i in range(900):
        x, y = rng.random() * W, rng.random() * H
        if cave[int(y), int(x)] > 0.2:
            continue
        ink.circle(x, y, 1.0 + rng.random() * 1.2, fill=(95, 98, 108, 120))
    # 대공동 1: 묻힌 외곽 도시(무너진 길 격자) · 대공동 2: 기관 홀(기둥 줄)
    for key, kind in (("cavern1", "city"), ("cavern2", "hall")):
        n = nodes.get(key)
        if not n:
            continue
        cx, cy = P(n)
        if kind == "city":
            for gx in range(-4, 5):
                for gy in range(-3, 4):
                    x, y = cx + gx * 30, cy + gy * 26
                    if ((x - cx) / 120) ** 2 + ((y - cy) / 85) ** 2 > 1.0 or rng.random() < 0.3:
                        continue
                    house(ink, x, y, 9, 0.0, bone_d, rng.random() < 0.5)
        else:
            for row in (-1, 1):
                for i in range(-5, 6):
                    ink.circle(cx + i * 22, cy + row * 34, 4.5, fill=(30, 30, 34, 255), outline=bone, w=0.9)
            ink.line([(cx - 120, cy), (cx + 120, cy)], bone_d, 1.0)
    # 수로 폭포(대공동 1 → 2) 물줄기
    a, b = nodes.get("cavern1"), nodes.get("cavern2")
    if a and b:
        pa, pb = P(a), P(b)
        for k in range(3):
            ink.line(wiggle((pa[0] + 60 + k * 6, pa[1] + 60), (pb[0] + 60 + k * 6, pb[1] - 60), rng, 8, 12), (110, 125, 140, 160), 0.8)
    frame(ink, (170, 175, 190, 210), (8, 8, 10, 255))
    compass(ink, W - 120, H - 130, 46, (190, 192, 205, 220), (100, 102, 115, 190))
    img = over(img, ink.done())
    return vignette(img)


# ------------------------------------------------------------------ 작은 심연

def rift(world: dict) -> np.ndarray:
    nodes = {n["id"]: n for n in world["nodes"] if n["layer"] == "rift"}
    rng = random.Random(41)
    P = lambda n: (n["at"][0] * K, n["at"][1] * K)
    h = fbm(51, (160, 80, 40, 20, 10)) * 0.7
    img = engrave(h, (0.075, 0.068, 0.078), (0.02, 0.018, 0.024), (0.55, 0.45, 0.6), 0.06, 0.8, 3)
    ink = Ink()
    cracks = np.zeros((H, W), np.float32)
    cimg = Image.new("L", (W, H), 0)
    cd = ImageDraw.Draw(cimg)

    def branch(x, y, a, L, depth):
        pts = [(x, y)]
        for i in range(int(L / 8)):
            a += rng.uniform(-0.45, 0.45)
            x += math.cos(a) * 8
            y += math.sin(a) * 8
            pts.append((x, y))
            if depth < 3 and rng.random() < 0.06:
                branch(x, y, a + rng.choice((-1, 1)) * rng.uniform(0.5, 1.1), L * 0.5, depth + 1)
        cd.line(pts, fill=255 if depth == 0 else 170, width=3 if depth == 0 else 1)
        ink.line(pts, (10, 6, 12, 255), 2.2 if depth == 0 else 1.0)

    for n in nodes.values():
        cx, cy = P(n)
        for k in range(9):
            a = k * 6.283 / 9 + rng.random() * 0.5
            branch(cx + math.cos(a) * 30, cy + math.sin(a) * 22, a, 140 + rng.random() * 120, 0)
        # 결정 무리
        for k in range(14):
            a = rng.random() * 6.283
            d = 25 + rng.random() * 45
            x, y = cx + math.cos(a) * d, cy + math.sin(a) * d * 0.7
            s = 5 + rng.random() * 7
            ink.poly([(x, y - s * 1.6), (x + s * 0.5, y), (x, y + s * 0.4), (x - s * 0.5, y)],
                     fill=(60, 34, 56, 255), outline=(170, 110, 155, 220), w=0.8)
    # 맨 바닥 봉인(대심연 하강로) — 아래 가운데, 어두운 원 + 룬 눈금
    sx, sy = W * 0.5, H - 170
    ink.circle(sx, sy, 70, fill=(4, 3, 5, 255), outline=(110, 80, 105, 200), w=1.6)
    ink.circle(sx, sy, 58, outline=(80, 60, 78, 180), w=0.8)
    for i in range(36):
        a = i * 6.283 / 36
        ink.line([(sx + math.cos(a) * 60, sy + math.sin(a) * 60), (sx + math.cos(a) * 68, sy + math.sin(a) * 68)], (120, 90, 115, 200), 0.8)
    cracks = np.asarray(cimg).astype(np.float32) / 255.0
    frame(ink, (160, 130, 155, 200), (6, 4, 7, 255))
    img = over(img, ink.done())
    img = glow_add(img, cracks, (0.6, 0.35, 0.53), 4.0, 0.6)
    img = glow_add(img, cracks, (0.75, 0.5, 0.7), 1.0, 0.18)
    return vignette(img, 1.2)


def save(name: str, img: np.ndarray) -> None:
    arr = (np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
    Image.fromarray(arr, "RGB").save(os.path.join(OUT, name))
    print("구움", name, arr.shape, "밝기 평균 %.1f" % arr.mean())


def main() -> None:
    world = load_world()
    save("worldmap_surface.png", surface(world))
    save("worldmap_under.png", under(world))
    save("worldmap_rift.png", rift(world))


if __name__ == "__main__":
    main()
