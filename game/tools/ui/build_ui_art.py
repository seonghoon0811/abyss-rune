"""UI 그림 굽기(g1.3.45) — 행동 막대 틀·구슬 받침·칸 틀·스킬 그림·작은 지도 고리·대상 띠·장식 줄·창 틀.

손으로 그린 듯한 쇠·청동 질감을 '높이 그림 → 빛 계산'으로 만든다(포토샵 없이 같은 결과를 다시 구울 수 있게).
  - 모양은 거리장(SDF)으로 잡고, 깎은 테·두드린 쇠 결·리벳·새긴 룬 홈을 높이로 더한다.
  - 높이에서 면 방향을 구해 왼쪽 위 빛·반사·홈 그늘·모서리 닳음(밝은 청동)을 칠한다.
  - 스킬 그림은 game-icons.net(Lorc, CC BY 3.0) 실루엣을 바탕으로, 빛·호박빛 번짐·결을 입혀 다시 칠한다.
결과는 game/assets/ui/*.png (화면 크기의 2배로 굽고 게임이 줄여 그린다).

  python3 -m venv /tmp/uienv && /tmp/uienv/bin/pip install numpy scipy pillow cairosvg
  git clone --depth 1 https://github.com/game-icons/icons /tmp/gi
  /tmp/uienv/bin/python -I game/tools/ui/build_ui_art.py --icons /tmp/gi [--only frame,icons,...]
"""
from __future__ import annotations

import argparse
import io
import math
import os

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

S = 2  # 굽는 배율(화면 1px = 그림 2px)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ui")

# g1.3.130 재질 바꿈(7단계 UI·UX 기준서 3장 「주워 든 고대 룬 기구」): 쇠·청동(중세 대장간) → 고대 룬 공학
#   바탕 = 검은 이음매 없는 돌(거의 검정, 매끈, 모서리만 닳음), 테 = 흰빛 합금(바랜 은백), 빛 = 룬 홈 도관.
#   변수 이름(IRON·BRONZE)은 다른 굽기 함수가 그대로 쓰도록 두고 뜻만 바꾼다: IRON = 검은 돌, BRONZE = 흰빛 합금.
IRON = np.array([0.062, 0.061, 0.066], np.float32)      # 검은 돌(아주 옅은 푸른 잿빛)
IRON_DK = np.array([0.036, 0.035, 0.039], np.float32)
BRONZE = np.array([0.5, 0.5, 0.49], np.float32)          # 흰빛 합금(바랜 은백 — 채도 0)
EDGE = np.array([0.46, 0.46, 0.45], np.float32)          # 닳은 모서리(돌 모서리가 하얗게 바램)
EMBER = np.array([1.0, 0.56, 0.18], np.float32)
GLOW_W = np.array([1.0, 0.9, 0.72], np.float32)          # 룬 홈 기본 빛(따뜻한 흰빛) — 색은 게임이 빛 그림을 물들여 정한다


# ---------------------------------------------------------------- 기본 도구
def grid(w: int, h: int):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    return xx + 0.5, yy + 0.5


def sd_box(x, y, cx, cy, hw, hh, r=0.0):
    qx = np.abs(x - cx) - hw + r
    qy = np.abs(y - cy) - hh + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def sd_circle(x, y, cx, cy, r):
    return np.hypot(x - cx, y - cy) - r


def sd_poly(x, y, pts):
    """닫힌 다각형까지 거리(안쪽 음수)."""
    pts = np.asarray(pts, np.float32)
    d = np.full(x.shape, 1e9, np.float32)
    s = np.ones(x.shape, np.float32)
    n = len(pts)
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        ex, ey = bx - ax, by - ay
        wx, wy = x - ax, y - ay
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
        dx, dy = wx - ex * t, wy - ey * t
        d = np.minimum(d, dx * dx + dy * dy)
        c1 = y >= ay
        c2 = y < by
        c3 = ex * wy > ey * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(flip, -s, s)
    return s * np.sqrt(d)


def sd_seg(x, y, ax, ay, bx, by):
    ex, ey = bx - ax, by - ay
    wx, wy = x - ax, y - ay
    t = np.clip((wx * ex + wy * ey) / max(ex * ex + ey * ey, 1e-6), 0, 1)
    return np.hypot(wx - ex * t, wy - ey * t)


def cover(sd, aa=1.0):
    return np.clip(0.5 - sd / aa, 0.0, 1.0)


def bevel(sd, width, height):
    """안쪽으로 width만큼 둥글게 솟는 테(바깥 0, 안쪽 height)."""
    t = np.clip(-sd / width, 0.0, 1.0)
    return height * (1.0 - (1.0 - t) ** 2)


def torus(r, rc, hw, height):
    t = np.clip(1.0 - ((r - rc) / hw) ** 2, 0.0, 1.0)
    return height * np.sqrt(t)


def bump(x, y, cx, cy, rad, height):
    d2 = ((x - cx) ** 2 + (y - cy) ** 2) / (rad * rad)
    return height * np.sqrt(np.clip(1.0 - d2, 0.0, 1.0))


def fbm(shape, scale, octaves=4, seed=0):
    rng = np.random.default_rng(seed)
    out = np.zeros(shape, np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s = max(1, int(scale / (2 ** o)))
        small = rng.random((shape[0] // s + 3, shape[1] // s + 3)).astype(np.float32)
        up = ndi.zoom(small, s, order=3)[: shape[0], : shape[1]]
        out += up * amp
        tot += amp
        amp *= 0.5
    return out / tot


def blur(a, sigma):
    return ndi.gaussian_filter(a, sigma)


def save(rgb, alpha, name):
    rgb = np.clip(rgb, 0, 1)
    a = np.clip(alpha, 0, 1)
    img = np.dstack([rgb, a[..., None]])
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print("  ", name, img.shape[1], "x", img.shape[0])


# ---------------------------------------------------------------- 쇠 칠하기
def paint_metal(h, alb, bronze, emis=None, k=1.0, seed=1, wear=1.0):
    """높이 h(px 단위) + 바탕색 alb(HxWx3) + 청동 비율 bronze(0~1) → 빛 받은 색."""
    gy, gx = np.gradient(h)
    nx, ny = -gx * k, -gy * k
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + 1.0)
    nx, ny, nz = nx * inv, ny * inv, inv
    L = np.array([-0.48, -0.68, 0.56], np.float32)
    L /= np.linalg.norm(L)
    diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    Hv = L + np.array([0, 0, 1], np.float32)
    Hv /= np.linalg.norm(Hv)
    spec = np.clip(nx * Hv[0] + ny * Hv[1] + nz * Hv[2], 0, 1)
    spec_i = spec ** 28 * (0.1 + 0.8 * bronze) + spec ** 5 * (0.035 + 0.06 * bronze)
    # 홈 그늘(주변보다 낮은 곳) · 모서리 닳음(주변보다 높은 곳)
    cav = np.clip((blur(h, 3.0 * S) - h) * 0.22, 0, 1)
    conv = np.clip((h - blur(h, 1.2 * S)) * 0.55 * wear, 0, 1)
    grime = fbm(h.shape, 18 * S, 4, seed)
    col = alb * (0.16 + 1.0 * diff)[..., None]
    col *= (1.0 - 0.7 * cav)[..., None] * (0.82 + 0.3 * grime)[..., None]
    col += (conv * (0.5 + 0.5 * grime))[..., None] * EDGE[None, None, :] * 0.55
    spec_col = (1 - bronze)[..., None] * np.array([0.7, 0.72, 0.76]) + bronze[..., None] * np.array([0.95, 0.95, 0.93])
    col += spec_i[..., None] * spec_col
    # 아래쪽에서 오는 아주 옅은 불빛(세계가 불빛으로만 색을 가진다 — 아트 규칙)
    under = np.clip(-ny, 0, 1) * 0.06
    col += under[..., None] * EMBER[None, None, :]
    if emis is not None:
        glow = blur(emis, 2.5 * S) * 0.9 + blur(emis, 7 * S) * 0.5
        col += emis[..., None] * GLOW_W * 0.9 + glow[..., None] * GLOW_W * 0.45
    return col


def albedo(shape, bronze, seed):
    n = fbm(shape, 6 * S, 3, seed)
    iron = IRON[None, None, :] * (0.8 + 0.45 * n)[..., None]
    return iron * (1 - bronze)[..., None] + BRONZE[None, None, :] * (0.75 + 0.5 * n)[..., None] * bronze[..., None]


def hammered(shape, seed, amp):
    """g1.3.130: 두드린 쇠 결 → 매끈한 돌의 아주 옅은 결(망치 자국 금지). 진폭을 1/4로."""
    return (fbm(shape, 9 * S, 3, seed) - 0.5) * amp * 0.25


def cracks(x, y, seed, n, region, width=0.55):
    """오래된 유물의 가는 금(crack) 깊이 0~1. region = (x0, y0, x1, y1) 화면 단위 안에서 n개, 꺾인 짧은 선."""
    rng = np.random.default_rng(seed)
    d = np.full(x.shape, 1e9, np.float32)
    x0, y0, x1, y1 = region
    for _ in range(n):
        px, py = rng.uniform(x0, x1), rng.uniform(y0, y1)
        a = rng.uniform(0, math.tau)
        for _k in range(rng.integers(2, 5)):
            L = rng.uniform(4, 11)
            qx, qy = px + math.cos(a) * L, py + math.sin(a) * L
            d = np.minimum(d, sd_seg(x, y, px, py, qx, qy))
            px, py = qx, qy
            a += rng.uniform(-0.9, 0.9)
    return np.clip(1 - d / width, 0, 1)


# 새긴 룬(지어낸 각진 글자) — 획 목록(0~1 칸 안 좌표)
RUNES = [
    [(0.5, 0, 0.5, 1), (0.5, 0.25, 0.85, 0.05), (0.5, 0.5, 0.85, 0.3)],
    [(0.2, 0, 0.2, 1), (0.2, 0.15, 0.8, 0.45), (0.8, 0.45, 0.2, 0.75)],
    [(0.5, 0, 0.5, 1), (0.15, 0.3, 0.5, 0.55), (0.85, 0.3, 0.5, 0.55)],
    [(0.2, 0, 0.2, 1), (0.8, 0, 0.8, 1), (0.2, 0.2, 0.8, 0.6)],
    [(0.5, 0, 0.15, 0.5), (0.15, 0.5, 0.5, 1), (0.5, 1, 0.85, 0.5), (0.85, 0.5, 0.5, 0)],
    [(0.3, 0, 0.3, 1), (0.3, 0.1, 0.8, 0.35), (0.3, 0.6, 0.8, 0.35)],
    [(0.15, 0.2, 0.85, 0.8), (0.85, 0.2, 0.15, 0.8), (0.5, 0, 0.5, 1)],
    [(0.5, 0, 0.5, 1), (0.5, 0.35, 0.15, 0.1), (0.5, 0.35, 0.85, 0.1), (0.5, 0.75, 0.85, 1.0)],
]


def rune_groove(x, y, cx, cy, size, idx, width):
    """룬 한 글자 홈의 깊이(0~1)."""
    d = np.full(x.shape, 1e9, np.float32)
    for (ax, ay, bx, by) in RUNES[idx % len(RUNES)]:
        d = np.minimum(d, sd_seg(x, y, cx + (ax - 0.5) * size * 0.6, cy + (ay - 0.5) * size,
                                 cx + (bx - 0.5) * size * 0.6, cy + (by - 0.5) * size))
    return np.clip(1.0 - d / width, 0, 1)


# ---------------------------------------------------------------- 행동 막대 틀
# 화면 단위(1600×900 기준) 배치 — ActionBar가 같은 값을 쓴다.
FRAME_W, FRAME_H = 1000, 172
ORB_R = 62
ORB_C = [(86, 98), (FRAME_W - 86, 98)]


def _octagon(cx, cy, r):
    """45° 모서리를 깎은 팔각(꼭짓점이 위·아래·옆이 아니라 면이 위·아래·옆을 보게)."""
    return [(cx + math.cos(math.radians(22.5 + 45 * k)) * r, cy + math.sin(math.radians(22.5 + 45 * k)) * r) for k in range(8)]


def r02_groove(x, y, cx, cy, size, width):
    """R02 룬 문양(작게): 마름모 핵 + 대각선 네 살 + 위·아래 줄기 — 홈 깊이 0~1(아트 규칙 0-4, rune_sigil.gdshader와 같은 문법)."""
    d = np.full(x.shape, 1e9, np.float32)
    h = size * 0.5
    core = [(cx, cy - h * 0.26), (cx + h * 0.18, cy), (cx, cy + h * 0.26), (cx - h * 0.18, cy)]
    for i in range(4):
        ax, ay = core[i]
        bx, by = core[(i + 1) % 4]
        d = np.minimum(d, sd_seg(x, y, ax, ay, bx, by))
    for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        d = np.minimum(d, sd_seg(x, y, cx + sx * h * 0.22, cy + sy * h * 0.22, cx + sx * h * 0.72, cy + sy * h * 0.72))
    d = np.minimum(d, sd_seg(x, y, cx, cy - h * 0.4, cx, cy - h))
    d = np.minimum(d, sd_seg(x, y, cx, cy + h * 0.4, cx, cy + h))
    # 계열 표식(잿불 = 위로 튀는 꺾임) — 줄기 끝 옆으로
    d = np.minimum(d, sd_seg(x, y, cx, cy - h, cx + h * 0.28, cy - h * 0.72))
    return np.clip(1 - d / width, 0, 1)


def sd_chamfer(x, y, cx, cy, hw, hh, c):
    """네 모서리를 45°로 c만큼 깎은 네모(고대 룬 기구의 기하 모서리 — 둥근 모서리 대신)."""
    return sd_poly(x, y, [(cx - hw + c, cy - hh), (cx + hw - c, cy - hh), (cx + hw, cy - hh + c), (cx + hw, cy + hh - c),
                          (cx + hw - c, cy + hh), (cx - hw + c, cy + hh), (cx - hw, cy + hh - c), (cx - hw, cy - hh + c)])


def build_frame():
    """g1.3.130 HUD 틀 — 「주워 든 고대 룬 기구」(7단계 UI·UX 기준서 3장).
    검은 이음매 없는 돌 판 + 흰빛 합금 얇은 테 + 팔각 그릇 받침(45° 깎음, 갈퀴·리벳 없음) + 룬 홈 도관.
    도관의 빛은 틀에 굽지 않고 따로 hud_glow_life.png·hud_glow_rune.png(알파 = 홈)로 구워 게임이 색을 입힌다
    (생명의 빛 = 따뜻한 흰빛, 룬빛 = 공명 계열 색 — 성장 v2 3-5)."""
    W, H = FRAME_W * S, FRAME_H * S
    x, y = grid(W, H)
    x /= S
    y /= S
    cxm = FRAME_W / 2
    hgt = np.zeros(x.shape, np.float32)
    alloy = np.zeros(x.shape, np.float32)
    glow_l = np.zeros(x.shape, np.float32)
    glow_r = np.zeros(x.shape, np.float32)

    # 1) 가운데 판: 낮고 긴 검은 돌 덩이, 양 끝은 45° 깎음. 윗변에 흰빛 합금 띠 한 줄
    top_y, bot_y = 92.0, 200.0
    half = 384.0
    plate = sd_poly(x, y, [(cxm - half + 22, top_y), (cxm + half - 22, top_y), (cxm + half, top_y + 22),
                           (cxm + half, bot_y), (cxm - half, bot_y), (cxm - half, top_y + 22)])
    hgt = np.maximum(hgt, bevel(plate, 6, 8))
    band = sd_poly(x, y, [(cxm - half + 24, top_y + 1.0), (cxm + half - 24, top_y + 1.0), (cxm + half - 21.5, top_y + 4.0),
                          (cxm - half + 21.5, top_y + 4.0)])
    bm = cover(band, 1.0 / S)
    hgt += bm * 2.0
    alloy = np.maximum(alloy, bm)
    # 칸이 앉는 낮은 홈
    recess = sd_box(x, y, cxm, 128, 302, 33, 2)
    hgt -= bevel(recess, 2.5, 4.0) * cover(plate, 1.0)
    # 홈 둘레 합금 실선(얇게)
    alloy = np.maximum(alloy, np.clip(1 - np.abs(recess - 1.4) / 0.7, 0, 1) * 0.8 * cover(plate, 1.0))
    # 2) 도관: 합금 띠 바로 아래 가는 홈 — 왼쪽 그릇에서 가운데까지 = 생명, 가운데에서 오른쪽 그릇까지 = 룬빛
    duct_y = top_y + 8.5
    for side, tgt in ((-1, glow_l), (1, glow_r)):
        d = sd_seg(x, y, cxm + side * 6, duct_y, cxm + side * (half - 30), duct_y)
        g = np.clip(1 - d / 0.9, 0, 1)
        # 도관 가운데 끝: R02 작은 마디(위로 솟은 줄기)
        hgt -= g * 1.6
        tgt += g
    # 가운데 R02 문양(두 빛이 만나는 곳) — 양쪽 빛 반씩
    g = r02_groove(x, y, cxm, duct_y + 0.5, 15, 0.9)
    hgt -= g * 1.6
    glow_l += g * (x < cxm)
    glow_r += g * (x >= cxm)
    # 홈 양 끝 세로 도관 세 줄(칸 줄 바깥)
    for side, tgt in ((-1, glow_l), (1, glow_r)):
        for k in range(3):
            gx = cxm + side * (318 + k * 7)
            d = sd_seg(x, y, gx, 108 + k * 3, gx, 152 - k * 3)
            gg = np.clip(1 - d / 0.8, 0, 1)
            hgt -= gg * 1.4
            tgt += gg * (0.85 - 0.2 * k)

    # 3) 그릇 받침: 팔각 검은 돌 고리(45° 깎음) + 안쪽 흰빛 합금 입술 + 고리 위 도관 원호 + 위쪽 R02
    for ci, (ox, oy) in enumerate(ORB_C):
        tgt = glow_l if ci == 0 else glow_r
        r = np.hypot(x - ox, y - oy)
        ang = np.arctan2(y - oy, x - ox)
        octo = sd_poly(x, y, _octagon(ox, oy, ORB_R + 24))
        hgt = np.maximum(hgt, bevel(octo, 7, 10))
        # 팔각 바깥 테 합금 실선
        alloy = np.maximum(alloy, np.clip(1 - np.abs(octo + 1.6) / 0.8, 0, 1) * 0.75)
        # 안쪽 합금 입술(둥근, 얇음)
        lip = torus(r, ORB_R + 1.4, 2.0, 12.5) * (r > ORB_R - 1)
        hgt = np.maximum(hgt, lip)
        alloy = np.maximum(alloy, np.clip(1 - np.abs(r - (ORB_R + 1.4)) / 2.2, 0, 1))
        # 도관 원호: 고리 둘레 반지름 ORB_R+11, 위쪽 3/4만(아래는 판과 만남), 8마디로 끊김
        ring = np.clip(1 - np.abs(r - (ORB_R + 11)) / 0.85, 0, 1)
        a01 = (ang + math.pi) / math.tau
        seg_on = (np.mod(a01 * 16, 2.0) < 1.72)
        lower = np.sin(ang) > 0.55
        rg = ring * seg_on * (~lower)
        hgt -= rg * 1.6
        tgt += rg
        # 위쪽 R02 문양(고리 위 꼭대기)
        g = r02_groove(x, y, ox, oy - ORB_R - 13, 13, 0.85)
        hgt -= g * 1.5
        tgt += g
        # 받침 팔: 팔각에서 판으로 이어지는 낮은 각진 돌
        side = 1 if ox < cxm else -1
        arm = sd_poly(x, y, [(ox + side * 46, oy - 6), (ox + side * 120, top_y + 22), (ox + side * 120, bot_y),
                             (ox + side * 20, bot_y), (ox + side * 20, oy + 40)])
        hgt = np.maximum(hgt, bevel(arm, 7, 8.5))
        # 그릇 구멍(안쪽은 비운다)
        hole = r < ORB_R
        hgt = np.where(hole, 0, hgt)
        alloy = np.where(hole, 0, alloy)
        tgt *= ~hole

    # 오래된 유물의 가는 금(읽기를 막지 않게 판 아래쪽·받침 바깥에만)
    cr = cracks(x, y, 71, 9, (cxm - 360, 150, cxm + 360, 175)) + cracks(x, y, 73, 4, (10, 120, 60, 168)) \
        + cracks(x, y, 79, 4, (FRAME_W - 60, 120, FRAME_W - 10, 168))
    hgt -= np.clip(cr, 0, 1) * 1.3 * (hgt > 0.5)
    hgt += hammered(hgt.shape, 3, 0.9) * (hgt > 0.3)

    solid = np.clip(hgt * 2.0, 0, 1)
    for (ox, oy) in ORB_C:
        solid = np.where(np.hypot(x - ox, y - oy) < ORB_R, 0, solid)
    solid = np.clip(blur(solid, 0.35 * S), 0, 1)
    alb = albedo(hgt.shape, alloy, 5)
    col = paint_metal(hgt, alb, alloy, None, k=0.9, seed=7)
    # 홈 속은 빛이 없을 때 더 검게(게임이 빛 그림을 위에 더한다)
    gsum = np.clip(glow_l + glow_r, 0, 1)
    col *= (1 - 0.6 * gsum)[..., None]

    # 그릇 유리(구멍 안: 반 투명 반사·가장자리 그늘만 — 빛은 게임 셰이더가 아래에 그린다)
    glass_a = np.zeros(x.shape, np.float32)
    glass_c = np.zeros(x.shape + (3,), np.float32)
    for (ox, oy) in ORB_C:
        dx, dy = (x - ox) / ORB_R, (y - oy) / ORB_R
        rr = np.hypot(dx, dy)
        inside = rr < 1.0
        edge_dark = np.clip((rr - 0.74) / 0.26, 0, 1) ** 2 * 0.8
        cres = np.clip(1 - np.hypot(dx + 0.22, dy + 0.3) / 0.78, 0, 1) - np.clip(1 - np.hypot(dx + 0.05, dy + 0.12) / 0.74, 0, 1)
        cres = np.clip(cres * 3.2, 0, 1) * np.clip(-dy * 1.6 + 0.2, 0, 1)
        rim = np.clip(1 - np.abs(rr - 0.94) / 0.04, 0, 1) * np.clip(dy + dx * 0.3 + 0.2, 0, 1) * 0.4
        hi = np.clip(cres * 0.16 + rim * 0.3, 0, 1)
        a = np.maximum(edge_dark, hi)
        c = np.where(hi[..., None] > edge_dark[..., None], np.array([0.92, 0.94, 0.98]) * (hi / np.maximum(a, 1e-4))[..., None], 0.0)
        glass_a = np.where(inside, a, glass_a)
        glass_c = np.where(inside[..., None], c, glass_c)
    glass_a = blur(glass_a, 0.4 * S)

    shadow = np.clip(blur(solid, 9 * S) * 0.85, 0, 1)
    out_a = solid + (1 - solid) * np.maximum(glass_a, shadow * 0.75)
    out_c = col * solid[..., None]
    out_c += glass_c * (glass_a * (1 - solid))[..., None]
    out_c = out_c / np.maximum(out_a, 1e-4)[..., None]
    save(out_c, out_a, "hud_frame.png")
    # 도관 빛 그림: 흰 심 + 번짐(알파). 게임이 색을 곱해 더하기로 그린다.
    for name, gm in (("hud_glow_life.png", glow_l), ("hud_glow_rune.png", glow_r)):
        gm = np.clip(gm, 0, 1)
        halo = np.clip(blur(gm, 1.6 * S) * 1.6 + blur(gm, 5 * S) * 0.9, 0, 1)
        a = np.clip(gm * 0.95 + halo * 0.55, 0, 1)
        core = np.clip(gm * 1.2, 0, 1)[..., None]
        rgb = np.ones(x.shape + (3,), np.float32) * (0.72 + 0.28 * core)
        save(rgb, a, name)


# ---------------------------------------------------------------- 칸 틀
SLOT_PX = 56  # 칸 바깥 크기(화면 단위)


def build_slot():
    n = SLOT_PX
    W = n * S
    x, y = grid(W, W)
    x /= S
    y /= S
    c = n / 2
    outer = sd_chamfer(x, y, c, c, n / 2 - 0.5, n / 2 - 0.5, 7)
    inner = sd_chamfer(x, y, c, c, n / 2 - 5.5, n / 2 - 5.5, 4)
    frame_m = (outer < 0) & (inner > 0)
    hgt = bevel(outer, 3.2, 5) - bevel(inner, 2.0, 5)
    hgt = np.where(inner < 0, 0, hgt)
    hgt += hammered(hgt.shape, 11, 0.5) * frame_m
    bronze = np.clip(1 - np.abs(-outer - 1.6) / 1.4, 0, 1) * 0.55
    # g1.3.130: 리벳 대신 깎은 모서리 네 곳에 합금 빗금 한 줄씩(고대 기구 — 쇠못 없음)
    for (px, py, sx, sy) in [(5.6, 5.6, 1, 1), (n - 5.6, 5.6, -1, 1), (5.6, n - 5.6, 1, -1), (n - 5.6, n - 5.6, -1, -1)]:
        bronze = np.maximum(bronze, np.clip(1 - sd_seg(x, y, px - sx * 2.2, py + sy * 2.2, px + sx * 2.2, py - sy * 2.2) / 0.6, 0, 1))
    alb = albedo(hgt.shape, bronze, 13)
    col = paint_metal(hgt, alb, bronze, k=1.0, seed=17)
    solid = cover(outer, 1.0 / S) * (1 - cover(inner, 1.0 / S))
    # 안쪽 그늘(그림이 홈 속에 들어앉아 보이게) + 위쪽 유리 반사 한 줄
    din = np.clip(-inner, 0, 99)
    in_sh = np.clip(1 - din / 7.0, 0, 1) ** 1.6 * 0.75 * (inner < 0)
    gl = np.clip(1 - np.abs(y - 9.5) / 3.5, 0, 1) * np.clip(1 - np.abs(x - c) / (n / 2 - 7), 0, 1) * 0.10 * (inner < 0)
    a = solid + (1 - solid) * np.maximum(in_sh, gl)
    rgb = col * solid[..., None] + (np.array([1.0, 0.95, 0.85]) * gl[..., None]) * (1 - solid)[..., None]
    rgb = rgb / np.maximum(a, 1e-4)[..., None]
    save(rgb, a, "slot.png")


# ---------------------------------------------------------------- 작은 지도 고리
MM_R = 118      # 지도 원 반지름(화면 단위)
MM_PAD = 26     # 고리·장식 여백


def build_minimap_ring():
    n = (MM_R + MM_PAD) * 2
    W = n * S
    x, y = grid(W, W)
    x /= S
    y /= S
    c = n / 2
    r = np.hypot(x - c, y - c)
    ang = np.arctan2(y - c, x - c)
    hgt = torus(r, MM_R + 8, 8.5, 10)
    hgt = np.maximum(hgt, torus(r, MM_R + 1.2, 2.2, 11.5) * (r > MM_R - 1))
    bronze = np.clip(1 - np.abs(r - (MM_R + 1.2)) / 2.6, 0, 1) * 0.9
    hgt -= np.clip(1 - np.abs(r - (MM_R + 13.5)) / 0.8, 0, 1) * 1.2
    emis = np.zeros(x.shape, np.float32)
    # 눈금 + 리벳(대각선 넷) + 룬 새김(위아래 양옆 사이)
    for k in range(24):
        a = k * math.tau / 24
        px, py = c + math.cos(a) * (MM_R + 8), c + math.sin(a) * (MM_R + 8)
        if k % 6 == 3:   # g1.3.130: 리벳 → 빛나는 짧은 룬 홈
            g = np.clip(1 - sd_seg(x, y, c + math.cos(a) * (MM_R + 3), c + math.sin(a) * (MM_R + 3),
                                   c + math.cos(a) * (MM_R + 14), c + math.sin(a) * (MM_R + 14)) / 0.9, 0, 1)
            hgt -= g * 1.5
            emis = np.maximum(emis, g * 0.7)
        elif k % 6 == 0:
            continue
        else:
            g = np.clip(1 - sd_seg(x, y, c + math.cos(a) * (MM_R + 4), c + math.sin(a) * (MM_R + 4),
                                   c + math.cos(a) * (MM_R + 12), c + math.sin(a) * (MM_R + 12)) / 0.8, 0, 1)
            hgt -= g * 1.3
    # 위쪽 꼭지(창끝 장식) + 아래 받침
    top = sd_poly(x, y, [(c - 13, c - MM_R - 12), (c, c - MM_R - 25), (c + 13, c - MM_R - 12), (c, c - MM_R - 4)])
    hgt = np.maximum(hgt, bevel(top, 4, 12))
    gtop = rune_groove(x, y, c, c - MM_R - 14, 9, 2, 1.0)
    hgt -= gtop * 1.5
    emis = np.maximum(emis, gtop * 0.6)
    hgt += hammered(hgt.shape, 21, 0.8) * (hgt > 0.3)
    alb = albedo(hgt.shape, bronze, 23)
    col = paint_metal(hgt, alb, bronze, emis, k=0.9, seed=29)
    solid = np.clip(hgt * 2, 0, 1) * (r >= MM_R - 0.5)
    solid = np.clip(blur(solid, 0.35 * S), 0, 1)
    # 원 안 가장자리 그늘 + 밖 그림자
    rin = np.clip((r - MM_R * 0.62) / (MM_R * 0.38), 0, 1) ** 2.2 * 0.85 * (r < MM_R)
    shadow = np.clip(blur(solid, 6 * S), 0, 1) * 0.7
    a = solid + (1 - solid) * np.maximum(rin, shadow * (r > MM_R))
    rgb = col * solid[..., None] / np.maximum(a, 1e-4)[..., None]
    save(rgb, a, "minimap_ring.png")


# ---------------------------------------------------------------- 대상 띠 틀(세 조각으로 늘려 씀)
TB_W, TB_H, TB_CAP = 400, 30, 40


def build_target_bar():
    W, H = TB_W * S, TB_H * S
    x, y = grid(W, H)
    x /= S
    y /= S
    cy = TB_H / 2
    # 가운데 칸(체력 들어갈 홈)
    body = sd_chamfer(x, y, TB_W / 2, cy, TB_W / 2 - 22, 9, 5)
    hole = sd_box(x, y, TB_W / 2, cy, TB_W / 2 - 26, 5.5, 1.5)
    hgt = bevel(body, 2.6, 5)
    # 양 끝 창날 모양 마개
    for side in (-1, 1):
        ex = TB_W / 2 + side * (TB_W / 2 - 4)
        cap = sd_poly(x, y, [(ex, cy), (ex - side * 22, cy - 12), (ex - side * 34, cy), (ex - side * 22, cy + 12)])
        hgt = np.maximum(hgt, bevel(cap, 4, 9))
    bronze = np.zeros(x.shape, np.float32)
    for side in (-1, 1):
        ex = TB_W / 2 + side * (TB_W / 2 - 4)
        cap = sd_poly(x, y, [(ex, cy), (ex - side * 22, cy - 12), (ex - side * 34, cy), (ex - side * 22, cy + 12)])
        bronze = np.maximum(bronze, np.clip(1 - np.abs(cap + 1.3) / 0.7, 0, 1))
    bronze = np.maximum(bronze, np.clip(1 - np.abs(-body - 1.2) / 1.2, 0, 1) * 0.5)
    hgt = np.where(hole < 0, 0, hgt)
    hgt += hammered(hgt.shape, 31, 0.4) * (hgt > 0.3)
    alb = albedo(hgt.shape, bronze, 37)
    col = paint_metal(hgt, alb, bronze, k=1.0, seed=41)
    solid = np.clip(hgt * 2, 0, 1) * (hole >= 0)
    solid = np.clip(blur(solid, 0.3 * S), 0, 1)
    # 홈 안은 비운다(게임이 어두운 바탕·체력 띠를 먼저 그리고 이 틀을 위에 덮는다) — 홈 가장자리 안쪽 그늘만
    din = np.clip(-hole, 0, 99)
    in_sh = np.clip(1 - din / 3.0, 0, 1) ** 1.5 * 0.6 * (hole < 0)
    a = solid + (1 - solid) * in_sh
    rgb = col * solid[..., None] / np.maximum(a, 1e-4)[..., None]
    save(rgb, a, "target_bar.png")


# ---------------------------------------------------------------- 장식 줄(구역 이름 아래)
RULE_W, RULE_H = 520, 22


def build_rule():
    W, H = RULE_W * S, RULE_H * S
    x, y = grid(W, H)
    x /= S
    y /= S
    cx, cy = RULE_W / 2, RULE_H / 2
    fade = np.clip(1 - np.abs(x - cx) / (RULE_W / 2 - 4), 0, 1) ** 0.7
    line = np.clip(1 - np.abs(y - cy) / 1.1, 0, 1) * fade
    hgt = line * 3
    dia = sd_poly(x, y, [(cx, cy - 8), (cx + 8, cy), (cx, cy + 8), (cx - 8, cy)])
    hgt = np.maximum(hgt, bevel(dia, 3, 7))
    for side in (-1, 1):
        d2 = sd_poly(x, y, [(cx + side * 16, cy - 4), (cx + side * 20, cy), (cx + side * 16, cy + 4), (cx + side * 12, cy)])
        hgt = np.maximum(hgt, bevel(d2, 2, 4))
    bronze = np.clip(hgt, 0, 1) * 0.8
    alb = albedo(hgt.shape, bronze, 43)
    col = paint_metal(hgt, alb, bronze, k=1.0, seed=47, wear=1.5)
    col = col * 1.5 + np.array([0.12, 0.08, 0.04]) * line[..., None]
    solid = np.clip(np.maximum(line, cover(dia, 0.5)), 0, 1)
    for side in (-1, 1):
        solid = np.maximum(solid, cover(sd_poly(x, y, [(cx + side * 16, cy - 4), (cx + side * 20, cy), (cx + side * 16, cy + 4), (cx + side * 12, cy)]), 0.5))
    glow = blur(solid, 3 * S) * 0.5 * fade
    a = np.clip(solid + glow * 0.6, 0, 1)
    rgb = (col * solid[..., None] + GLOW_W * 0.3 * (glow * (1 - solid))[..., None]) / np.maximum(a, 1e-4)[..., None]
    save(rgb, a, "rule.png")


# ---------------------------------------------------------------- 창 틀(9조각) — 메뉴·큰 지도
PANEL_N, PANEL_M = 128, 30


def build_panel():
    n = PANEL_N
    W = n * S
    x, y = grid(W, W)
    x /= S
    y /= S
    c = n / 2
    outer = sd_chamfer(x, y, c, c, c - 1, c - 1, 14)
    inner = sd_chamfer(x, y, c, c, c - 12, c - 12, 9)
    hgt = bevel(outer, 4, 7) - bevel(inner, 2.5, 7)
    hgt = np.where(inner < 0, 0, hgt)
    # 안쪽 둘레 가는 청동 줄
    bronze = np.clip(1 - np.abs(inner - 2.0) / 1.0, 0, 1) * 0.9
    hgt += np.clip(1 - np.abs(inner - 2.0) / 1.0, 0, 1) * 1.5
    # g1.3.130: 리벳·마름모 장식 대신 깎은 모서리마다 짧은 룬 홈 도관(따뜻한 흰빛) + 바깥 합금 실선
    emis = np.zeros(x.shape, np.float32)
    bronze = np.maximum(bronze, np.clip(1 - np.abs(outer + 1.4) / 0.7, 0, 1) * 0.8)
    for (px, py, sx, sy) in [(7.5, 7.5, 1, 1), (n - 7.5, 7.5, -1, 1), (7.5, n - 7.5, 1, -1), (n - 7.5, n - 7.5, -1, -1)]:
        g = np.clip(1 - sd_seg(x, y, px - sx * 3.5, py + sy * 3.5, px + sx * 3.5, py - sy * 3.5) / 0.75, 0, 1)
        hgt -= g * 1.4
        emis = np.maximum(emis, g * 0.7)
    hgt += hammered(hgt.shape, 51, 0.6) * (hgt > 0.3)
    alb = albedo(hgt.shape, bronze, 53)
    col = paint_metal(hgt, alb, bronze, emis, k=1.0, seed=57)
    solid = np.clip(hgt * 2, 0, 1) * (inner >= -0.5)
    solid = np.clip(blur(solid, 0.3 * S), 0, 1)
    # 안쪽 바탕: 거의 검은 반 투명 + 가장자리 그늘
    din = np.clip(-inner, 0, 999)
    back_a = (0.86 + 0.1 * np.clip(1 - din / 14, 0, 1)) * (inner < 0)
    back = np.array([0.035, 0.031, 0.028]) * (0.9 + 0.2 * fbm(x.shape, 10 * S, 3, 59))[..., None]
    a = solid + (1 - solid) * back_a
    rgb = (col * solid[..., None] + back * (back_a * (1 - solid))[..., None]) / np.maximum(a, 1e-4)[..., None]
    save(rgb, a, "panel.png")


# ---------------------------------------------------------------- 스킬 그림
ICONS = [
    # (칸 종류, [(game-icons 경로, 크기, 가로 밀기, 세로 밀기, 돌림°)], 빛 색, 몸 색 경사)
    ("flask", [("lorc/round-bottom-flask", 0.8, 0, 0, 0)], (0.9, 0.35, 0.2), "bone"),
    ("slash", [("lorc/quick-slash", 0.84, 0.1, 0.02, 0), ("lorc/broadsword", 0.56, -0.13, 0.1, 0)], (1.0, 0.62, 0.25), "bone"),
    ("move", [("lorc/boot-prints", 0.74, 0, 0, 0)], (0.75, 0.6, 0.42), "bone"),
    ("skill_q", [("lorc/spinning-sword", 0.86, 0, 0, 0)], (1.0, 0.6, 0.2), "ember"),        # 회오리(g1.3.53)
    ("skill_w", [("lorc/saber-slash", 0.86, 0, 0, 0)], (1.0, 0.5, 0.16), "ember"),           # 처형 베기
    ("skill_e", [("lorc/earth-crack", 0.86, 0, 0.02, 0)], (1.0, 0.45, 0.12), "ember"),       # 대지 가르기
    ("skill_r", [("lorc/impact-point", 0.84, 0, 0, 0)], (1.0, 0.66, 0.3), "ember"),          # 도약 내려찍기
    ("ult", [("lorc/rune-sword", 0.88, 0, 0, 0)], (1.0, 0.82, 0.45), "gold"),                # 룬 해방
    ("dash", [("lorc/sprint", 0.8, 0, 0, 0)], (0.85, 0.7, 0.5), "bone"),
    # 자동 스킬(g1.3.54) — 검·룬 계열이라 금빛
    ("auto_afterimage", [("lorc/blade-drag", 0.84, 0, 0, 0)], (1.0, 0.78, 0.4), "gold"),     # 잔영 베기
    ("auto_blades", [("lorc/spinning-blades", 0.86, 0, 0, 0)], (1.0, 0.78, 0.4), "gold"),    # 룬 칼날
    ("auto_wave", [("lorc/concentric-crescents", 0.84, 0, 0, 0)], (1.0, 0.78, 0.4), "gold"), # 검기 파동
    ("auto_burst", [("lorc/shatter", 0.84, 0, 0, 0)], (1.0, 0.78, 0.4), "gold"),             # 룬 파열
    # g1.3.114 길잡이(바람길 사냥꾼) — 흰 금빛(깃·빛)
    ("h_shot", [("lorc/arrow-flights", 0.84, 0, 0, 0)], (1.0, 0.86, 0.55), "bone"),          # 화살 쏘기
    ("h_fan", [("lorc/arrow-cluster", 0.86, 0, 0, 0)], (1.0, 0.86, 0.55), "gold"),           # 갈래 화살
    ("h_flare", [("delapouite/flying-target", 0.84, 0, 0, 0)], (1.0, 0.9, 0.6), "gold"),     # 신호 화살
    ("h_disengage", [("felbrigg/dodge", 0.84, 0, 0, 0)], (1.0, 0.86, 0.55), "bone"),         # 물러서며 쏘기
    ("h_pierce", [("lorc/target-arrows", 0.86, 0, 0, 0)], (1.0, 0.8, 0.45), "gold"),         # 관통 사격
    ("h_dawn_rain", [("delapouite/sunrise", 0.88, 0, 0, 0)], (1.0, 0.86, 0.5), "gold"),      # 새벽 화살비
    ("h_auto_wave", [("lorc/feather", 0.84, 0, 0, 0)], (1.0, 0.86, 0.55), "gold"),           # 추적 깃 룬
    ("h_auto_afterimage", [("lorc/echo-ripples", 0.84, 0, 0, 0)], (1.0, 0.86, 0.55), "gold"),  # 메아리 화살 룬
    ("h_auto_chain", [("lorc/lightning-branches", 0.84, 0, 0, 0)], (0.85, 0.92, 1.0), "gold"),  # 번개 사슬 룬
    ("h_auto_dash_mark", [("lorc/wolf-trap", 0.84, 0, 0, 0)], (1.0, 0.86, 0.55), "gold"),    # 덫 룬
    # 점등사(등불 학원) — 호박빛 + 서리 문자 푸른빛
    ("m_bolt", [("lorc/rune-stone", 0.82, 0, 0, 0)], (1.0, 0.62, 0.25), "ember"),            # 룬 탄
    ("m_frost_glyph", [("lorc/snowflake-2", 0.84, 0, 0, 0)], (0.6, 0.85, 1.0), "frost"),     # 서리 문자
    ("m_ember_glyph", [("lorc/ember-shot", 0.86, 0, 0, 0)], (1.0, 0.5, 0.16), "ember"),      # 잿불 문자
    ("m_lantern", [("lorc/lantern-flame", 0.84, 0, 0, 0)], (1.0, 0.7, 0.3), "gold"),         # 등불 결계
    ("m_recital", [("lorc/book-storm", 0.86, 0, 0, 0)], (0.6, 0.85, 1.0), "frost"),          # 서리 낭독
    ("m_sunset", [("delapouite/sunset", 0.88, 0, 0, 0)], (1.0, 0.6, 0.2), "ember"),          # 대일몰
    ("m_blink", [("lorc/teleport", 0.84, 0, 0, 0)], (1.0, 0.7, 0.3), "gold"),                # 점멸
    ("m_auto_wave", [("lorc/open-book", 0.84, 0, 0, 0)], (1.0, 0.7, 0.3), "gold"),           # 떠도는 책 룬
    ("m_auto_dash_mark", [("delapouite/ice-spell-cast", 0.84, 0, 0, 0)], (0.6, 0.85, 1.0), "frost"),  # 서린 발자국 룬
    ("m_auto_spark", [("lorc/burning-dot", 0.84, 0, 0, 0)], (1.0, 0.5, 0.16), "ember"),      # 잿불 자국 룬
    ("m_auto_blades", [("lorc/orbital", 0.84, 0, 0, 0)], (1.0, 0.7, 0.3), "gold"),           # 등불 궤도 룬
    # g1.3.179 룬 글자 12(세 직업 공용 그림 — 같은 글자, 직업마다 다른 글씨체) · 새긴 고리 안에 글자의 뜻
    ("r_jat", [("delapouite/stakes-fence", 0.66, 0, 0.02, 0)], (1.0, 0.62, 0.25), "ember"),   # 잣(성)
    ("r_salbyeol", [("lorc/comet-spark", 0.66, 0, 0, 0)], (1.0, 0.8, 0.42), "gold"),          # 살별(혜성)
    ("r_matbaram", [("lorc/wind-slap", 0.64, 0, 0, 0)], (0.85, 0.92, 0.95), "bone"),          # 맞바람
    ("r_sal", [("lorc/sun-radiations", 0.64, 0, 0, 0)], (1.0, 0.88, 0.55), "gold"),           # 살(빛살)
    ("r_chorong", [("lorc/lantern-flame", 0.62, 0, 0, 0)], (1.0, 0.7, 0.3), "gold"),          # 초롱(등)
    ("r_daenggim", [("lorc/match-head", 0.64, 0, 0, 0)], (1.0, 0.5, 0.16), "ember"),          # 댕김(불붙임)
    ("r_okmae", [("lorc/crossed-chains", 0.62, 0, 0, 0)], (0.9, 0.78, 0.6), "bone"),          # 옭매(묶음)
    ("r_sotdae", [("delapouite/djed-pillar", 0.66, 0, 0, 0)], (1.0, 0.8, 0.45), "gold"),      # 솟대(장대)
    ("r_geumeum", [("lorc/eclipse", 0.64, 0, 0, 0)], (0.78, 0.66, 0.95), "shadow"),           # 그믐
    ("r_neoul", [("lorc/wave-crest", 0.64, 0, 0, 0)], (0.6, 0.85, 1.0), "frost"),             # 너울(물결)
    ("r_meari", [("lorc/resonance", 0.64, 0, 0, 0)], (0.9, 0.86, 0.7), "bone"),               # 메아리
    ("r_um", [("lorc/sprout", 0.64, 0, 0.02, 0)], (0.75, 1.0, 0.6), "gold"),                  # 움(새싹)
    # 낱말 6(두 글자 = 겹 고리)
    ("w_haeneomi", [("delapouite/sunset", 0.64, 0, 0, 0)], (1.0, 0.58, 0.2), "ember"),        # 해넘이
    ("w_gatbalgi", [("delapouite/sunrise", 0.64, 0, 0, 0)], (1.0, 0.88, 0.55), "gold"),       # 갓밝이
    ("w_sareum", [("lorc/fire-ring", 0.64, 0, 0, 0)], (1.0, 0.5, 0.16), "ember"),             # 사름
    ("w_gaduri", [("delapouite/cage", 0.6, 0, 0, 0)], (1.0, 0.75, 0.4), "gold"),              # 가두리
    ("w_eoseureum", [("lorc/moon-claws", 0.64, 0, 0, 0)], (0.78, 0.66, 0.95), "shadow"),      # 어스름
    ("w_mulmaru", [("lorc/big-wave", 0.64, 0, 0, 0)], (0.6, 0.85, 1.0), "frost"),             # 물마루
    # g1.3.181 파수꾼 몸 기술 새 여섯(잿불 — 몸 기술은 고리 없이 큰 그림)
    ("b_neoseol", [("lorc/earth-spit", 0.86, 0, 0.02, 0)], (1.0, 0.5, 0.16), "ember"),       # 대지 분쇄「너설」
    ("b_chidaleum", [("lorc/fire-dash", 0.86, 0, 0, 0)], (1.0, 0.56, 0.2), "ember"),         # 성문 돌파「치달음」
    ("b_paengi", [("lorc/sword-spin", 0.86, 0, 0, 0)], (1.0, 0.6, 0.22), "ember"),           # 선회검「팽이」
    ("b_kalbaram", [("lorc/crescent-blade", 0.84, 0, 0, 0)], (1.0, 0.62, 0.26), "ember"),    # 검풍 일섬「칼바람」
    ("b_me", [("lorc/hammer-drop", 0.86, 0, 0, 0)], (1.0, 0.45, 0.12), "ember"),             # 파성추「메」
    ("b_dorikkae", [("lorc/dervish-swords", 0.86, 0, 0, 0)], (1.0, 0.52, 0.18), "ember"),    # 잿불 난무「도리깨」
    # g1.3.189 길잡이 몸 기술 새 여섯(흰 금빛 — 바람·빛)
    ("h_sonagi", [("lorc/striking-arrows", 0.86, 0, 0, 0)], (1.0, 0.86, 0.55), "gold"),     # 질풍 연사「소나기」
    ("h_deot", [("lorc/mantrap", 0.86, 0, 0.04, 0)], (1.0, 0.86, 0.55), "gold"),         # 바람 덫「덫」
    ("h_dolgae", [("lorc/pentarrows-tornado", 0.86, 0, 0, 0)], (0.9, 0.95, 0.9), "bone"),   # 회오리 화살「돌개」
    ("h_mulsujebi", [("caro-asercion/ricochet", 0.84, 0, 0, 0)], (0.75, 0.9, 1.0), "gold"),  # 도탄 사격「물수제비」
    ("h_maenun", [("lorc/hawk-emblem", 0.88, 0, 0, 0)], (1.0, 0.8, 0.45), "gold"),          # 매의 눈「매눈」
    ("h_jachwi", [("lorc/lob-arrow", 0.86, 0, 0, 0)], (1.0, 0.86, 0.55), "gold"),           # 바람의 추적「자취」
]
ICON_PX = 128
RAMPS = {
    # 밝은 면 → 가운데 → 그늘
    "bone": [(0.97, 0.93, 0.84), (0.72, 0.64, 0.52), (0.2, 0.16, 0.12)],
    "ember": [(1.0, 0.92, 0.7), (0.95, 0.55, 0.18), (0.3, 0.1, 0.03)],
    "gold": [(1.0, 0.97, 0.85), (1.0, 0.72, 0.28), (0.4, 0.17, 0.04)],
    "frost": [(0.95, 0.98, 1.0), (0.55, 0.75, 0.92), (0.08, 0.14, 0.24)],
    "shadow": [(0.95, 0.9, 1.0), (0.58, 0.46, 0.74), (0.1, 0.06, 0.16)],
}


def _letter_ring(x, y, n, double):
    """룬 글자·낱말 그림의 새긴 고리(가는 테 + 눈금 12). 낱말은 겹 고리."""
    rr = np.hypot(x - n / 2, y - n / 2) / (n / 2)
    ang = np.arctan2(y - n / 2, x - n / 2)
    ring = np.exp(-((rr - 0.9) / 0.018) ** 2)
    ticks = np.exp(-((rr - 0.84) / 0.03) ** 2) * (np.cos(ang * 12) > 0.93)
    m = ring + ticks * 0.9
    if double:
        m += np.exp(-((rr - 0.78) / 0.014) ** 2) * 0.8
    return np.clip(m, 0, 1)


def _ramp(t, ramp):
    a, b, c = (np.array(v, np.float32) for v in ramp)
    t = np.clip(t, 0, 1)[..., None]
    return np.where(t > 0.5, b + (a - b) * ((t - 0.5) * 2), c + (b - c) * (t * 2))


def _silhouette(svg_path, n, scale, dx=0.0, dy=0.0, rot=0.0):
    import cairosvg
    raw = open(svg_path, "rb").read().decode("utf-8")
    # 바탕 검은 네모를 빼고 흰 모양만 남긴다
    raw = raw.replace('<path d="M0 0h512v512H0z"/>', "")
    png = cairosvg.svg2png(bytestring=raw.encode(), output_width=int(n * scale), output_height=int(n * scale))
    im = Image.open(io.BytesIO(png)).convert("RGBA")
    a = np.asarray(im, np.float32)[..., 3] / 255.0
    lum = np.asarray(im.convert("L"), np.float32) / 255.0
    m = a * lum
    out = np.zeros((n, n), np.float32)
    o = (n - m.shape[0]) // 2
    out[o:o + m.shape[0], o:o + m.shape[1]] = m
    if rot:
        out = ndi.rotate(out, rot, reshape=False, order=1)
    if dx or dy:
        out = ndi.shift(out, (dy * n, dx * n), order=1)
    return np.clip(out, 0, 1)


def build_icons(icon_dir):
    N = 512
    atlas = Image.new("RGBA", (ICON_PX * 3, ICON_PX * ((len(ICONS) + 2) // 3)), (0, 0, 0, 0))
    x, y = grid(N, N)
    cx = cy = N / 2
    for i, (kind, parts, glow_c, ramp) in enumerate(ICONS):
        m = np.zeros((N, N), np.float32)
        for (src, scale, dx, dy, rot) in parts:
            m = np.maximum(m, _silhouette(os.path.join(icon_dir, src + ".svg"), N, scale, dx, dy, rot))
        if kind.startswith("r_") or kind.startswith("w_"):
            m = np.maximum(m, _letter_ring(x, y, N, kind.startswith("w_")))
        glow_c = np.array(glow_c, np.float32)
        # 바탕: 어두운 그을린 돌 + 가운데 불빛 웅덩이
        rr = np.hypot(x - cx, y - cy) / (N / 2)
        noise = fbm((N, N), 40, 5, 100 + i)
        bg = np.array([0.075, 0.062, 0.052]) * (0.65 + 0.7 * noise)[..., None]
        bg += glow_c * (np.clip(1 - rr, 0, 1) ** 2 * 0.22)[..., None]
        bg *= (1 - np.clip(rr - 0.55, 0, 1) * 1.1)[..., None]
        # 몸: 가짜 높이(둥글린 실루엣) → 빛
        h = blur(m, 6) * 26 + blur(m, 1.6) * 9
        gy, gx = np.gradient(h)
        nx, ny = -gx, -gy
        inv = 1 / np.sqrt(nx * nx + ny * ny + 1)
        L = np.array([-0.5, -0.7, 0.5])
        L /= np.linalg.norm(L)
        diff = np.clip((nx * L[0] + ny * L[1] + inv * L[2]) / 1, 0, 1)
        vert = np.clip(1 - y / N, 0, 1)
        t = 0.25 + 0.55 * diff + 0.25 * vert
        body = _ramp(t, RAMPS[ramp])
        if kind == "flask":
            # 병 속 액체: 아래쪽 덩어리를 검붉게
            lab, nlab = ndi.label(m > 0.5)
            if nlab > 1:
                sizes = ndi.sum(np.ones_like(m), lab, range(1, nlab + 1))
                cys = ndi.center_of_mass(np.ones_like(m), lab, range(1, nlab + 1))
                for k in range(nlab):
                    if sizes[k] > 2000 and cys[k][0] > N * 0.55:
                        liq = blur((lab == k + 1).astype(np.float32), 1.5)
                        red = _ramp(t, [(0.95, 0.45, 0.3), (0.55, 0.08, 0.05), (0.15, 0.02, 0.02)])
                        body = body * (1 - liq[..., None]) + red * liq[..., None]
        grit = 0.93 + 0.12 * fbm((N, N), 14, 3, 200 + i)
        body *= grit[..., None]
        # 빛 번짐(실루엣 둘레 호박빛) + 넓은 아지랑이
        g1 = blur(m, 6) * (1 - m)
        g2 = blur(m, 26)
        col = bg * (1 - m[..., None])
        col += glow_c * (g1 * 1.0 + g2 * 0.35)[..., None] * (1 - m[..., None])
        col += body * m[..., None]
        # 실루엣 가장자리 어두운 테(그림체 외곽선)
        edge = np.clip(blur(m, 2.2) * 2.2 - m * 2.2, 0, 1) * (1 - m)
        col *= (1 - edge * 0.75)[..., None]
        # 불티(작은 점)
        rng = np.random.default_rng(300 + i)
        spark = np.zeros((N, N), np.float32)
        for _ in range(26):
            px, py = rng.uniform(40, N - 40, 2)
            if m[int(py), int(px)] > 0.1:
                continue
            spark += bump(x, y, px, py, rng.uniform(2.0, 4.5), 1.0)
        col += glow_c * (blur(spark, 2.5) * 0.9)[..., None] * (0.4 + 0.6 * np.clip(1 - rr, 0, 1))[..., None]
        col = np.clip(col, 0, 1)
        im = Image.fromarray((col * 255 + 0.5).astype(np.uint8), "RGB").resize((ICON_PX, ICON_PX), Image.LANCZOS)
        atlas.paste(im.convert("RGBA"), ((i % 3) * ICON_PX, (i // 3) * ICON_PX))
    atlas.save(os.path.join(OUT, "icons.png"))
    print("   icons.png", atlas.size)


# ---------------------------------------------------------------- 메뉴 단추 그림(g1.3.49)
MENU_ICONS = [
    # (종류, game-icons 경로, 크기)
    ("char", "lorc/visored-helm", 0.82),
    ("bag", "lorc/knapsack", 0.82),
    ("skills", "lorc/open-book", 0.86),
    ("map", "lorc/treasure-map", 0.84),
    ("menu", "lorc/cog", 0.8),
]


def build_menu_icons(icon_dir):
    """작은 단추용: 바탕 없이 뼈빛 돋을새김 실루엣 + 어두운 테(어떤 바탕 위에서도 읽히게)."""
    N = 256
    atlas = Image.new("RGBA", (ICON_PX * len(MENU_ICONS), ICON_PX), (0, 0, 0, 0))
    x, y = grid(N, N)
    for i, (kind, src, scale) in enumerate(MENU_ICONS):
        m = _silhouette(os.path.join(icon_dir, src + ".svg"), N, scale)
        h = blur(m, 3) * 14 + blur(m, 0.8) * 4
        gy, gx = np.gradient(h)
        inv = 1 / np.sqrt(gx * gx + gy * gy + 1)
        L = np.array([-0.5, -0.7, 0.5])
        L /= np.linalg.norm(L)
        diff = np.clip(-gx * L[0] - gy * L[1] + inv * L[2], 0, 1)
        t = 0.3 + 0.55 * diff + 0.2 * np.clip(1 - y / N, 0, 1)
        body = _ramp(t, RAMPS["bone"]) * (0.93 + 0.12 * fbm((N, N), 10, 3, 400 + i))[..., None]
        edge = np.clip(blur(m, 3.0) * 2.4, 0, 1)
        a = np.maximum(m, edge * 0.9)
        rgb = body * m[..., None] + np.array([0.02, 0.016, 0.012]) * ((1 - m) * edge)[..., None]
        rgb = rgb / np.maximum(a, 1e-4)[..., None]
        out = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
        im = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").resize((ICON_PX, ICON_PX), Image.LANCZOS)
        atlas.paste(im, (i * ICON_PX, 0))
    atlas.save(os.path.join(OUT, "menu_icons.png"))
    print("   menu_icons.png", atlas.size)


# ---------------------------------------------------------------- 캐릭터·짐 창(g1.3.133)
# 기준서 knowledge/claude/캐릭터-짐-창-기준서-v1.md: 칸 = 돌에 판 홈 + 청동 테, 부위 실루엣은 판화 선으로 흐리게 새김.
SOCKET_PX = 64
EQUIP_GLYPHS = [
    # (종류, game-icons 경로, 크기) — InfoWindow.EQUIP_GLYPH 순서와 같게
    ("helm", "lorc/visored-helm", 0.78),
    ("armor", "lorc/breastplate", 0.8),
    ("gloves", "delapouite/gauntlet", 0.78),
    ("boots", "lorc/boots", 0.78),
    ("amulet", "lorc/gem-pendant", 0.78),
    ("ring", "delapouite/ring", 0.7),
    ("greatsword", "delapouite/two-handed-sword", 0.9),
    ("bow", "delapouite/bow-arrow", 0.86),
    ("staff", "lorc/wizard-staff", 0.88),
    ("record", "lorc/scroll-unfurled", 0.8),
    ("rune", "lorc/rune-stone", 0.78),
    ("bag", "lorc/knapsack", 0.8),
]


def build_socket():
    """장비·짐 칸: 청동 테 안쪽이 돌에 판 홈(왼쪽 위 벽이 그늘, 바닥은 결 있는 어두운 돌)."""
    n = SOCKET_PX
    W = n * S
    x, y = grid(W, W)
    x /= S
    y /= S
    c = n / 2
    outer = sd_box(x, y, c, c, n / 2 - 0.5, n / 2 - 0.5, 3)
    inner = sd_box(x, y, c, c, n / 2 - 4.0, n / 2 - 4.0, 1.5)
    rim_m = (outer < 0) & (inner > 0)
    hgt = bevel(outer, 2.2, 4) - bevel(inner, 1.4, 4)
    hgt = np.where(inner < 0, 0, hgt)
    hgt += hammered(hgt.shape, 71, 0.4) * rim_m
    bronze = np.clip(1 - np.abs(-outer - 1.4) / 1.6, 0, 1) * 0.75
    alb = albedo(hgt.shape, bronze, 73)
    col = paint_metal(hgt, alb, bronze, k=1.0, seed=77, wear=0.7)
    rim = cover(outer, 1.0 / S) * (1 - cover(inner, 1.0 / S))
    # 홈 바닥: 잿빛 돌 결 + 왼쪽 위 벽 그늘(빛이 왼쪽 위에서 오므로 판 홈은 왼쪽·위 안벽이 어둡다)
    din = np.clip(-inner, 0, 99)
    grain = fbm(x.shape, 9 * S, 4, 79)
    vein = np.clip(1 - np.abs(fbm(x.shape, 22 * S, 3, 81) - 0.5) * 22, 0, 1) * 0.35
    stone = np.array([0.075, 0.07, 0.066]) * (0.75 + 0.5 * grain)[..., None] * (1 - 0.4 * vein)[..., None]
    lx = np.clip(1 - (x - (c - n / 2 + 4)) / 9.0, 0, 1)
    ly = np.clip(1 - (y - (c - n / 2 + 4)) / 9.0, 0, 1)
    wall = np.maximum(lx, ly) ** 1.5 * 0.7
    lit = np.maximum(np.clip(1 - ((c + n / 2 - 4) - x) / 3.0, 0, 1), np.clip(1 - ((c + n / 2 - 4) - y) / 3.0, 0, 1)) * 0.25
    stone = stone * (1 - wall)[..., None] + np.array([0.3, 0.27, 0.23]) * lit[..., None] * 0.35
    floor = (inner < 0).astype(np.float32) * (1 - rim)
    rgb = col * rim[..., None] + stone * floor[..., None]
    a = np.clip(rim + floor * 0.96, 0, 1)
    rgb = rgb / np.maximum(a, 1e-4)[..., None]
    save(rgb, a, "socket.png")


def build_equip_glyphs(icon_dir):
    """부위 실루엣을 돌에 새긴 홈처럼(판화): 홈 안 왼쪽 위 벽은 그늘, 오른쪽 아래 벽은 빛을 받는 테. 바탕 투명."""
    N = 256
    atlas = Image.new("RGBA", (ICON_PX * 4, ICON_PX * ((len(EQUIP_GLYPHS) + 3) // 4)), (0, 0, 0, 0))
    for i, (kind, src, scale) in enumerate(EQUIP_GLYPHS):
        m = _silhouette(os.path.join(icon_dir, src + ".svg"), N, scale)
        h = -(blur(m, 2.2) * 10)
        gy, gx = np.gradient(h)
        L = np.array([-0.55, -0.65, 0.52])
        L /= np.linalg.norm(L)
        inv = 1 / np.sqrt(gx * gx + gy * gy + 1)
        diff = (-gx * L[0] - gy * L[1] + inv * L[2]) * inv
        lit = np.clip((diff - 0.52) * 3.2, 0, 1)        # 빛 받는 안벽
        shade = np.clip((0.52 - diff) * 3.2, 0, 1)      # 그늘 안벽
        groove = np.clip(blur(m, 0.7), 0, 1)
        # 선 판화 결: 홈 바닥에 가는 빗금(45°)
        hatch = (np.sin((np.arange(N)[None, :] + np.arange(N)[:, None]) * 0.55) > 0.55).astype(np.float32)
        floor = groove * (0.55 + 0.25 * hatch)
        a = np.clip(np.maximum(floor, np.maximum(lit, shade) * 0.9), 0, 1)
        rgb = (np.array([0.0, 0.0, 0.0]) * (floor + shade)[..., None] + np.array([0.86, 0.8, 0.7]) * lit[..., None])
        rgb = rgb / np.maximum(floor + shade + lit, 1e-4)[..., None]
        out = np.dstack([np.clip(rgb, 0, 1), a])
        im = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").resize((ICON_PX, ICON_PX), Image.LANCZOS)
        atlas.paste(im, ((i % 4) * ICON_PX, (i // 4) * ICON_PX))
    atlas.save(os.path.join(OUT, "equip_glyphs.png"))
    print("   equip_glyphs.png", atlas.size)


CLASS_EMBLEMS = ["greatsword", "bow", "staff"]   # InfoWindow.EMBLEM_ORDER와 같게


def build_class_emblems(icon_dir):
    """캐릭터 창 가운데 직업 문장(g1.3.135): 쥔 무기 실루엣이 홈 속에서 빛나는 모양. 흰빛으로 구워 두고 게임이 직업 빛으로 물들인다.
    홈 가장자리(빛이 넘치는 테)가 가장 밝고 안은 조금 어둡게, 바깥에 번짐."""
    N = 256
    src = {k: (p, sc) for k, p, sc in EQUIP_GLYPHS}
    atlas = Image.new("RGBA", (N * len(CLASS_EMBLEMS), N), (0, 0, 0, 0))
    for i, kind in enumerate(CLASS_EMBLEMS):
        path, scale = src[kind]
        m = _silhouette(os.path.join(icon_dir, path + ".svg"), N, scale * 0.92)
        core = np.clip(blur(m, 0.6), 0, 1)
        edge = np.clip(core - np.clip(blur(m, 2.4) * 1.25 - 0.25, 0, 1), 0, 1)   # 테
        halo = blur(m, 7.0) * 0.55 + blur(m, 18.0) * 0.35
        lum = np.clip(0.62 * core + 0.6 * edge, 0, 1)
        a = np.clip(np.maximum(lum, halo), 0, 1)
        v = np.where(a > 1e-4, np.clip((lum + halo * 0.7) / np.maximum(a, 1e-4), 0, 1), 0)
        rgb = np.dstack([v, v * 0.97, v * 0.93])
        atlas.paste(Image.fromarray((np.dstack([rgb, a]) * 255 + 0.5).astype(np.uint8), "RGBA"), (i * N, 0))
    atlas.save(os.path.join(OUT, "class_emblems.png"))
    print("   class_emblems.png", atlas.size)


def build_rune_circle():
    """캐릭터 창 가운데 직업 문장 둘레의 새긴 룬 원(처음엔 3D 몸 발밑 — g1.3.135에 몸을 빼고 정면으로 그림)(R02 고리 문법: 겹 고리 + 룬 홈 12 — 홈 속에만 잿불 빛). 위에서 비스듬히 본 모양은 게임이 납작하게 그린다."""
    n = 256
    W = n * S
    x, y = grid(W, W)
    x /= S
    y /= S
    c = n / 2
    r = np.hypot(x - c, y - c)
    ang = np.arctan2(y - c, x - c)
    ring = np.maximum(np.clip(1 - np.abs(r - 118) / 1.6, 0, 1), np.clip(1 - np.abs(r - 104) / 1.0, 0, 1))
    ring = np.maximum(ring, np.clip(1 - np.abs(r - 70) / 0.9, 0, 1) * 0.8)
    glyph = np.zeros_like(x)
    for k in range(12):
        a0 = k / 12 * 2 * math.pi - math.pi / 2
        gx, gy = c + math.cos(a0) * 87, c + math.sin(a0) * 87
        # 글자는 고리 접선 방향으로 서 있지 않아도 됨(판화 장식) — 글자 크기 14
        glyph = np.maximum(glyph, rune_groove(x, y, gx, gy, 14, k, 1.1))
    ticks = np.clip(1 - np.abs(np.sin(ang * 36)) * 12, 0, 1) * (np.abs(r - 111) < 4)
    m = np.clip(np.maximum(np.maximum(ring, glyph), ticks * 0.7), 0, 1)
    # 홈 속 빛: 안쪽일수록 조금 밝게, 고르지 않게 꺼져 가는(fbm) 잿불
    flick = 0.55 + 0.6 * fbm(x.shape, 14 * S, 3, 91)
    glow = blur(m, 2.0 * S) * 0.7 + blur(m, 6 * S) * 0.35
    col = np.array([1.0, 0.95, 0.88])   # g1.3.135: 거의 흰빛으로 굽고 게임이 직업 빛으로 물들임(파수꾼 잿불·길잡이·점등사)
    a = np.clip(m * flick + glow * 0.5, 0, 1) * (r < 124)
    rgb = np.ones(x.shape + (3,)) * col
    save(rgb, a, "rune_circle.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--icons", default="/tmp/gi", help="game-icons 저장소 경로")
    ap.add_argument("--only", default="", help="frame,slot,minimap,target,rule,panel,icons,menu,socket,glyphs,circle,emblem")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    only = set(a.only.split(",")) if a.only else None
    jobs = [("frame", build_frame), ("slot", build_slot), ("minimap", build_minimap_ring),
            ("target", build_target_bar), ("rule", build_rule), ("panel", build_panel)]
    for name, fn in jobs:
        if only is None or name in only:
            fn()
    if only is None or "icons" in only:
        build_icons(a.icons)
    if only is None or "menu" in only:
        build_menu_icons(a.icons)
    if only is None or "socket" in only:
        build_socket()
    if only is None or "glyphs" in only:
        build_equip_glyphs(a.icons)
    if only is None or "circle" in only:
        build_rune_circle()
    if only is None or "emblem" in only:
        build_class_emblems(a.icons)


if __name__ == "__main__":
    main()
