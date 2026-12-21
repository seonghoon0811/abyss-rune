"""길잡이 활·점등사 등불 지팡이(g1.3.114) — 직업 기준서 v2의 무기 그릇.

  python3 game/tools/assets/class_weapons.py        # assets/weapons/bow.glb · lamp_staff.glb

둘 다 '그릇 룬'을 품은 무기다(기준서 v2 3장): 파수꾼 대검 = 날밑 룬 함, 길잡이 활 = 손잡이 위 유리 룬 그릇(바람길 사람들이
잿빛 성채령에서 얻은 빈 유리 함 — 사냥감 표식을 띄우는 빛), 점등사 지팡이 = 끝의 쇠 등롱(등불 학원 — 문자를 새기는 불씨).
색 규칙(아트 0-4): 빛 룬 = 호박빛, 핵은 흰빛 가까이. 붉은색은 적 공격 전용이라 쓰지 않는다.

좌표: 쥐는 자리가 원점. 활 = 활대가 ±Y, 과녁 쪽 +X, 시위는 -X 쪽. 지팡이 = 자루가 +Y(끝이 위), 쥐는 자리는 아래 1/3.
"""
from __future__ import annotations

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import procgen  # noqa: E402
from procgen import Builder, _cyl_sections, _prism, _slab, _tube  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons")

WOOD = {"color": (0.2, 0.135, 0.085), "metal": 0.0, "rough": 0.75}
BOW_WOOD = {"color": (0.42, 0.3, 0.19), "metal": 0.0, "rough": 0.6}   ## 활대는 밝은 물푸레 결(쿼터뷰에서 검은 옷에 묻히지 않게)
HORN = {"color": (0.075, 0.06, 0.05), "metal": 0.0, "rough": 0.45}
GRIP = {"color": (0.085, 0.058, 0.042), "metal": 0.0, "rough": 0.9}
IRON = {"color": (0.36, 0.35, 0.33), "metal": 0.85, "rough": 0.5}
GLASS = {"color": (0.55, 0.42, 0.26), "metal": 0.0, "rough": 0.12}
RUNE = {"color": (1.0, 0.7, 0.35), "metal": 0.0, "rough": 0.4, "emit": (1.0, 0.56, 0.2), "emit_power": 2.2}
STRING = {"color": (1.0, 0.86, 0.6), "metal": 0.0, "rough": 0.8, "emit": (1.0, 0.8, 0.5), "emit_power": 0.9}   ## 빛 시위(룬 실)


def _uv(p):
    return (float(p[0] * 4 + 0.5), float(p[1] * 2 + p[2] * 4))


def bow(path: str) -> int:
    """되굽은 장궁(1.42m): 검은 뿔을 덧댄 나무 활대가 끝에서 과녁 쪽으로 휘어 나간다(로아 호크아이·D4 로그 장궁 실루엣).
    손잡이 = 감은 가죽 + 위에 화살 받침 + 그 위 유리 룬 그릇(팔각 쇠테 안 호박빛 룬 — 사냥감 표식의 빛).
    시위는 끝 두 점을 잇는 곧은 빛 실(룬 실 — 쿼터뷰에서 활 모양이 읽히게 옅게 빛남)(손잡이에서 약 15cm 뒤)(당김은 아직 몸 동작만 — 시위 휨은 다음 판)."""
    b = Builder()
    for k, v in (("wood", BOW_WOOD), ("horn", HORN), ("grip", GRIP), ("iron", IRON), ("glass", GLASS), ("rune", RUNE),
                 ("string", STRING)):
        b.material(k, v)
    half = 0.78   # 1.56m 장궁(사람 키 가까이 — 쿼터뷰에서 활이 무기로 읽히게)
    tips = []
    for sy in (1, -1):
        pts, radii = [], []
        n = 14
        for i in range(n + 1):
            t = i / n
            y = 0.09 + t * (half - 0.09)
            # 시위에 당겨 활대가 시위 쪽(-X)으로 휘고(손잡이 = 가장 앞), 끝 20%는 과녁 쪽으로 되굽는다(되굽은 활)
            x = -0.2 * t ** 1.6
            if t > 0.8:
                u = (t - 0.8) / 0.2
                x += 0.075 * u * u
            pts.append(np.array((x, sy * y, 0.0)))
            radii.append(0.019 * (1 - t) + 0.0075 * t)
        procgen._tube(b, "wood", pts, radii, 6, 0.0, cap=True)
        # 뿔 덧대기(활 배 쪽, 바깥 2/3)
        horn_pts = [p + np.array((-r * 0.55, 0.0, 0.0)) for p, r in zip(pts[3:12], radii[3:12])]
        procgen._tube(b, "horn", horn_pts, [r * 0.62 for r in radii[3:12]], 5, 0.0, cap=False)
        tip = pts[-1]
        tips.append(tip)
        # 끝 쇠 고리(시위 거는 곳)
        _prism(b, "iron", [[p + tip - np.array((0, sy * 0.03, 0)) for p in s] for s in
                           _cyl_sections(0.0, sy * 0.03, 0.011, 0.009, n=6)], closed_tip=False)
    # 손잡이: 가죽 감기(납작한 팔각) + 쇠 덧띠 둘
    _prism(b, "grip", _cyl_sections(-0.1, 0.1, 0.022, 0.022, n=8, steps=2), closed_tip=False)
    for k in range(7):
        y0 = -0.085 + k * 0.026
        _prism(b, "grip", _cyl_sections(y0, y0 + 0.014, 0.025, 0.0255, n=8), closed_tip=False)
    for y0 in (-0.11, 0.095):
        _prism(b, "iron", _cyl_sections(y0, y0 + 0.016, 0.026, 0.026, n=8), closed_tip=False)
    # 화살 받침(손잡이 위 과녁 쪽 작은 턱)
    _slab(b, "horn", [(0.0, 0.112), (0.034, 0.118), (0.034, 0.128), (0.0, 0.135)], -0.006, 0.006, _uv)
    # 유리 룬 그릇: 손잡이 위 활 안쪽(시위 쪽)에 팔각 쇠테 + 유리 + 가운데 룬
    cy = 0.2
    R = 0.04
    ring = [(-0.035 + R * 0.7 * math.cos(math.pi / 8 + i * math.pi / 4), cy + R * math.sin(math.pi / 8 + i * math.pi / 4))
            for i in range(8)]
    _slab(b, "iron", ring, -0.016, 0.016, _uv)
    inner = [(-0.035 + (x + 0.035) * 0.72, cy + (y - cy) * 0.72) for x, y in ring]
    for sz in (-1, 1):
        _slab(b, "glass", inner, sz * 0.016, sz * 0.021, _uv) if sz > 0 else _slab(b, "glass", inner, -0.021, -0.016, _uv)
    core = [(-0.035 + 0.012 * math.cos(i * math.pi / 3), cy + 0.02 * math.sin(i * math.pi / 3)) for i in range(6)]
    _slab(b, "rune", core, -0.023, 0.023, _uv)
    # 시위
    a, c = tips
    procgen._tube(b, "string", [a + np.array((0, -0.02, 0)), (a + c) * 0.5 - np.array((0, 0, 0)), c + np.array((0, 0.02, 0))],
                  [0.0045, 0.0045, 0.0045], 4, 0.0, cap=False)
    b.write(path)
    return b.tris()


def lamp_staff(path: str) -> int:
    """등불 지팡이(1.78m): 두 가닥 꼰 검은 나무 자루 → 위에서 네 갈래로 벌어져 쇠 등롱을 감싸 쥔다(등불 학원 표식).
    등롱 = 쇠 고리 위아래 + 세로 살 여섯 + 그 안의 호박 룬 불씨(흰빛 핵) + 살에 매단 작은 문자 판 셋(새긴 문자 — 최대 3).
    아래 끝은 쇠 물미. 세라 지팡이(g1.3.87, 짚는 지팡이)와 달리 손에 쥐고 휘두르는 무기라 자루가 곧다."""
    b = Builder()
    for k, v in (("wood", WOOD), ("iron", IRON), ("glass", GLASS), ("rune", RUNE), ("grip", GRIP)):
        b.material(k, v)
    y0, y1 = -0.55, 0.98
    for k in range(2):
        pts, radii = [], []
        for i in range(25):
            t = i / 24
            y = y0 + (y1 - y0) * t
            a = 2 * math.pi * (t * 3.0 + k * 0.5)
            pts.append(np.array((math.cos(a) * 0.009, y, math.sin(a) * 0.009)))
            radii.append(0.017 - 0.004 * t)
        procgen._tube(b, "wood", pts, radii, 6, 0.0, cap=False)
    # 쥐는 자리 가죽
    for k in range(6):
        yy = -0.09 + k * 0.032
        _prism(b, "grip", _cyl_sections(yy, yy + 0.022, 0.025, 0.026, n=8), closed_tip=False)
    # 물미
    _prism(b, "iron", _cyl_sections(y0 - 0.07, y0 + 0.02, 0.008, 0.022, n=8), closed_tip=False)
    # 네 갈래 쇠 손가락이 등롱을 감싼다
    ly = 1.12   # 등롱 가운데 높이
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        d = np.array((math.cos(a), 0.0, math.sin(a)))
        pts = [np.array((0.0, y1 - 0.04, 0.0)) + d * 0.012,
               np.array((0.0, y1 + 0.04, 0.0)) + d * 0.05,
               np.array((0.0, ly, 0.0)) + d * 0.075,
               np.array((0.0, ly + 0.11, 0.0)) + d * 0.055,
               np.array((0.0, ly + 0.17, 0.0)) + d * 0.015]
        procgen._tube(b, "wood" if i % 2 else "iron", pts, [0.012, 0.011, 0.009, 0.008, 0.006], 5, 0.0, cap=True)
    # 등롱: 위아래 쇠 고리 + 세로 살 여섯
    for yy, r in ((ly - 0.075, 0.05), (ly + 0.075, 0.043)):
        ring = [np.array((math.cos(2 * math.pi * i / 16) * r, yy, math.sin(2 * math.pi * i / 16) * r)) for i in range(17)]
        procgen._tube(b, "iron", ring, [0.0055] * 17, 4, 0.0, cap=False)
    for i in range(6):
        a = 2 * math.pi * i / 6
        d = np.array((math.cos(a), 0.0, math.sin(a)))
        procgen._tube(b, "iron", [np.array((0, ly - 0.075, 0)) + d * 0.05, np.array((0, ly, 0)) + d * 0.052,
                                  np.array((0, ly + 0.075, 0)) + d * 0.043], [0.004] * 3, 4, 0.0, cap=False)
    # 유리 몸 + 룬 불씨(팔면 돌)
    _prism(b, "glass", _cyl_sections(ly - 0.07, ly + 0.07, 0.042, 0.036, n=8), closed_tip=False)
    for s in (1, -1):
        sec = [np.array((math.cos(2 * math.pi * i / 6) * 0.024, ly, math.sin(2 * math.pi * i / 6) * 0.024)) for i in range(6)]
        tip = [np.array((0.0, ly + s * 0.05, 0.0))] * 6
        _prism(b, "rune", [sec, tip] if s > 0 else [tip, sec], closed_tip=True)
    # 매단 문자 판 셋(쇠 테 + 룬 획 하나씩)
    for i in range(3):
        a = 2 * math.pi * (i / 3 + 0.08)
        d = np.array((math.cos(a), 0.0, math.sin(a)))
        c = np.array((0.0, ly - 0.13, 0.0)) + d * 0.06
        side = np.array((-d[2], 0.0, d[0]))
        quad = [c + side * 0.018 + np.array((0, 0.022, 0)), c - side * 0.018 + np.array((0, 0.022, 0)),
                c - side * 0.018 - np.array((0, 0.022, 0)), c + side * 0.018 - np.array((0, 0.022, 0))]
        for sgn in (1, -1):
            q = [p + d * 0.002 * sgn for p in quad]
            if sgn < 0:
                q = list(reversed(q))
            b.flat_tri("iron", q[0], q[1], q[2])
            b.flat_tri("iron", q[0], q[2], q[3])
        g = [c + d * 0.0035 + side * 0.004 + np.array((0, 0.016, 0)), c + d * 0.0035 - side * 0.004 + np.array((0, 0.016, 0)),
             c + d * 0.0035 - side * 0.004 - np.array((0, 0.016, 0)), c + d * 0.0035 + side * 0.004 - np.array((0, 0.016, 0))]
        b.flat_tri("rune", g[0], g[1], g[2])
        b.flat_tri("rune", g[0], g[2], g[3])
        procgen._tube(b, "iron", [np.array((0, ly - 0.075, 0)) + d * 0.05, c + np.array((0, 0.022, 0))], [0.002, 0.002], 3,
                      0.0, cap=False)
    b.write(path)
    return b.tris()


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    print("활", bow(os.path.join(OUT, "bow.glb")), "삼각형")
    print("등불 지팡이", lamp_staff(os.path.join(OUT, "lamp_staff.glb")), "삼각형")
