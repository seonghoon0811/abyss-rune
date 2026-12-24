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


BRONZE = {"color": (0.30, 0.2, 0.11), "metal": 0.9, "rough": 0.34}   ## 옛 룬 공학 청동(검게 삭은 바탕 + 닳은 모서리 빛)
LIMB_GLOW = {"color": (1.0, 0.72, 0.38), "metal": 0.0, "rough": 0.4, "emit": (1.0, 0.6, 0.24), "emit_power": 1.2}   ## 2.2는 화면에서 흰빛으로 타 점선이 됨(g1.3.265)

## 시위를 거는 두 점(활 국소, m) — 게임이 시위를 손 따라 당겨 그린다(CharacterModel.BOW_NOCKS). bow()가 고치면 같이 고칠 것.
## g1.3.217(성훈 님 12-22 「활이 거의 안 보임」「등에 흰 점선」): 쿼터뷰 뒤·위에서는 활을 거의 옆날로 보아 활대 폭(Z)만 보였다
## (뿌리 6cm → 끝 2.7cm, 화면 2~5화소) — 그 위에 밝은 시위가 겹쳐 활은 사라지고 흰 줄만 남음. 활을 1.6m로 늘리고 활대를
## 두께 ×1.3 · 폭 ×1.4~1.6으로 키워 옆날로 봐도 활 곡선이 굵게 읽히게.
BOW_HALF = 0.8
LIMB_T0, LIMB_T1 = 0.022, 0.012      ## 활대 반두께(뿌리·끝)
LIMB_W0, LIMB_W1 = 0.044, 0.021      ## 활대 반폭


def _limb_path(t: float, sy: int):
    """활대 중심선(0 = 몸통 끝, 1 = 끝): 시위 쪽(-X)으로 휘었다가 끝 22%는 과녁 쪽으로 되굽는다."""
    y = 0.23 + t * (BOW_HALF - 0.23)
    x = -0.17 * t ** 1.5
    if t > 0.78:
        u = (t - 0.78) / 0.22
        x += 0.10 * u * u
    return np.array((x, sy * y, 0.0))


def _sweep(b: Builder, mat: str, centers: list, half_t: list, half_w: list, offset=None, n: int = 10, power: float = 0.55,
           cap0: bool = True, cap1: bool = True):
    """중심선을 따라 납작한 둥근 사각 단면(두께 = 활 평면 안 법선 쪽, 폭 = Z)을 이어 부드러운 관을 짓는다.
    offset[k] = 법선 쪽으로 미는 양(m) — 활 배(시위 쪽 뿔)·등(과녁 쪽 청동 판) 겹을 얹을 때."""
    rings = []
    m = len(centers)
    for k in range(m):
        d = centers[min(k + 1, m - 1)] - centers[max(k - 1, 0)]
        d = d / np.linalg.norm(d)
        nrm = np.array((d[1], -d[0], 0.0))      # 활 평면 안에서 중심선에 수직
        if nrm[0] < 0:
            nrm = -nrm                          # 늘 과녁 쪽(+X)을 '등'으로
        z = np.array((0.0, 0.0, 1.0))
        c = centers[k] + nrm * (offset[k] if offset is not None else 0.0)
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            ca, sa = math.cos(a), math.sin(a)
            p = c + nrm * half_t[k] * math.copysign(abs(ca) ** power, ca) + z * half_w[k] * math.copysign(abs(sa) ** power, sa)
            nn = nrm * ca * half_w[k] + z * sa * half_t[k]
            nn = nn / max(np.linalg.norm(nn), 1e-9)
            ring.append(b.vert(mat, p, nn, (i / n, k / max(m - 1, 1))))
        rings.append((ring, c, d))
    for k in range(m - 1):
        r0, r1 = rings[k][0], rings[k + 1][0]
        for i in range(n):
            a, bb, cc, dd = r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]
            b.tri(mat, a, cc, bb)
            b.tri(mat, a, dd, cc)
    for idx, on, sgn in ((0, cap0, -1.0), (m - 1, cap1, 1.0)):
        if not on:
            continue
        ring, c, d = rings[idx]
        ci = b.vert(mat, c + d * sgn * 0.002, d * sgn, (0.5, 0.5))
        pts = b.parts[mat]["p"]
        cap = [b.vert(mat, pts[v], d * sgn, (0.5, 0.5)) for v in ring]
        for i in range(n):
            if sgn > 0:
                b.tri(mat, ci, cap[i], cap[(i + 1) % n])
            else:
                b.tri(mat, ci, cap[(i + 1) % n], cap[i])


def bow(path: str) -> int:
    """룬 장궁(1.52m, g1.3.188 — 성훈 님 「활 모델이 볼품없음」): 옛 룬 공학 청동 몸통 + 겹친 활대.
    - 몸통(줌통 위아래 0.46m): 검게 삭은 청동을 깎아 낸 모양, 가운데 감은 가죽 손잡이, 손잡이 위 양옆에 호박빛 룬 그릇(유리 렌즈 + 청동 테).
    - 활대: 밝은 물푸레 결 심 + 시위 쪽 검은 뿔 배 + 과녁 쪽 청동 마디 판 넷 + 등 한가운데 빛나는 룬 홈(쿼터뷰·어둠에서 활 모양이 읽히게).
    - 끝: 과녁 쪽으로 되굽고, 청동 덮개에서 작은 칼깃이 뻗음.
    - 몸통에서 과녁 쪽으로 청동 날개 둘(줌통 위·아래) — 실루엣.
    시위는 모델에 없다 — 게임이 BOW_NOCKS 두 점 사이를 빛 실로 그리고, 당길 때 손을 따라 V로 꺾는다(CharacterModel)."""
    b = Builder()
    for k, v in (("wood", BOW_WOOD), ("horn", HORN), ("grip", GRIP), ("bronze", BRONZE), ("glass", GLASS),
                 ("rune", RUNE), ("glow", LIMB_GLOW)):
        b.material(k, v)
    nocks = []
    for sy in (1, -1):
        # 몸통 한쪽(줌통 가운데 → 활대 뿌리): 손잡이에서 굵어졌다가 뿌리에서 활대 폭으로 넓고 얇게
        ys = np.linspace(0.0, 0.25, 12)
        cen = [np.array((0.012 * math.sin(math.pi * y / 0.25) * (1 if y > 0.06 else 0), sy * y, 0.0)) for y in ys]
        ht = [0.024 if y < 0.07 else 0.024 + 0.006 * math.sin(math.pi * min((y - 0.07) / 0.14, 1.0) * 0.5) - 0.009 * max(y - 0.19, 0) / 0.06
              for y in ys]
        hw = [0.017 if y < 0.07 else 0.017 + (LIMB_W0 - 0.017) * min((y - 0.07) / 0.15, 1.0) for y in ys]
        _sweep(b, "bronze", cen, ht, hw, cap0=False, cap1=False, n=12)
        # 활대(0~1): 심 + 배 + 등 판 + 룬 홈
        ts = np.linspace(0.0, 1.0, 26)
        lc = [_limb_path(t, sy) for t in ts]
        lt = [LIMB_T0 * (1 - t) + LIMB_T1 * t for t in ts]
        lw = [LIMB_W0 * (1 - t) + LIMB_W1 * t for t in ts]
        _sweep(b, "wood", lc, lt, lw)
        _sweep(b, "horn", lc, [x * 0.5 for x in lt], [x * 0.86 for x in lw], offset=[-x * 0.62 for x in lt])
        for t0, t1 in ((0.04, 0.2), (0.26, 0.42), (0.48, 0.62), (0.68, 0.79)):
            tt = np.linspace(t0, t1, 5)
            pc = [_limb_path(t, sy) for t in tt]
            pt = [LIMB_T0 * (1 - t) + LIMB_T1 * t for t in tt]
            pw = [LIMB_W0 * (1 - t) + LIMB_W1 * t for t in tt]
            _sweep(b, "bronze", pc, [x * 0.42 for x in pt], [x * 1.08 for x in pw], offset=[x * 0.78 for x in pt], n=8)
        tg = np.linspace(0.0, 0.93, 22)
        gc = [_limb_path(t, sy) for t in tg]
        gt = [LIMB_T0 * (1 - t) + LIMB_T1 * t for t in tg]
        gw = [(LIMB_W0 * (1 - t) + LIMB_W1 * t) * 0.34 for t in tg]
        _sweep(b, "glow", gc, [0.0022] * len(tg), gw, offset=[x * 1.22 for x in gt], n=6)
        # (옆면 룬 실은 뺌 — g1.3.265: 4mm 빛 실은 게임 거리에서 0.3화소라 화소 사이로 끊겨 활을 따라 흰 점선 두 줄이 되었다.
        #  성훈 님 12-22 「등에 흰 점선」의 마지막 원인. 활 곡선은 밝은 활대 결과 청동 판으로 읽힌다.)
        # 끝 덮개 + 칼깃(과녁 쪽 위로 뻗는 납작한 날)
        tc = np.linspace(0.9, 1.0, 5)
        _sweep(b, "bronze", [_limb_path(t, sy) for t in tc], [LIMB_T1 * 1.35] * 5, [LIMB_W1 * 1.25] * 5, n=10)
        tip = _limb_path(1.0, sy)
        d = tip - _limb_path(0.97, sy)
        d = d / np.linalg.norm(d)
        nrm = np.array((abs(d[1]), -d[0] * np.sign(d[1]), 0.0))
        fin = [tip + d * 0.004 - nrm * 0.006, tip + d * 0.05 + nrm * 0.03, tip + d * 0.085 + nrm * 0.004,
               tip + d * 0.02 - nrm * 0.008]
        fin2 = [(p[0], p[1]) for p in fin]
        if sy < 0:
            fin2 = list(reversed(fin2))
        _slab(b, "bronze", fin2, -0.0028, 0.0028, _uv)
        # 시위 거는 자리 = 끝 조금 안쪽의 배(시위 쪽) 면
        nk = _limb_path(0.965, sy)
        nocks.append(nk + np.array((-0.008, 0.0, 0.0)))
        # 청동 날개(몸통 → 과녁 쪽 위로 뻗은 얇은 날): 볼록 다각형
        wing = [(0.02, sy * 0.09), (0.075, sy * 0.16), (0.07, sy * 0.24), (0.03, sy * 0.27), (0.012, sy * 0.2)]
        if sy < 0:
            wing = list(reversed(wing))
        _slab(b, "bronze", wing, -0.004, 0.004, _uv)
        # 날개 안 룬 홈 한 줄(빛)
        g2 = [(0.028, sy * 0.12), (0.06, sy * 0.17), (0.057, sy * 0.21), (0.026, sy * 0.15)]
        if sy < 0:
            g2 = list(reversed(g2))
        for zz in (1, -1):
            _slab(b, "glow", g2, zz * 0.004, zz * 0.0052, _uv) if zz > 0 else _slab(b, "glow", g2, -0.0052, -0.004, _uv)
    # 손잡이: 감은 가죽(마디 일곱) + 청동 띠 둘
    gy = np.linspace(-0.075, 0.06, 8)
    _sweep(b, "grip", [np.array((0.0, y, 0.0)) for y in gy], [0.0265] * 8, [0.0205] * 8, n=12)
    for k in range(6):
        y0 = -0.068 + k * 0.022
        yy = np.linspace(y0, y0 + 0.011, 3)
        _sweep(b, "grip", [np.array((0.0, y, 0.0)) for y in yy], [0.0285] * 3, [0.0225] * 3, n=12)
    for y0 in (-0.088, 0.062):
        yy = np.linspace(y0, y0 + 0.016, 3)
        _sweep(b, "bronze", [np.array((0.0, y, 0.0)) for y in yy], [0.029] * 3, [0.0235] * 3, n=12)
    # 화살 받침(손잡이 위 과녁 쪽 작은 턱)
    _slab(b, "horn", [(0.02, 0.075), (0.044, 0.08), (0.044, 0.09), (0.02, 0.097)], -0.007, 0.007, _uv)
    # 룬 그릇: 손잡이 위(y 0.15) 몸통 양옆에 청동 테 + 호박빛 렌즈(사냥감 표식의 빛)
    cy, cx = 0.15, 0.012
    for zz in (1, -1):
        ring = [(cx + 0.027 * math.cos(math.pi / 8 + i * math.pi / 4), cy + 0.034 * math.sin(math.pi / 8 + i * math.pi / 4))
                for i in range(8)]
        inner = [(cx + (x - cx) * 0.7, cy + (y - cy) * 0.7) for x, y in ring]
        core = [(cx + 0.008 * math.cos(i * math.pi / 3), cy + 0.016 * math.sin(i * math.pi / 3)) for i in range(6)]
        z0 = 0.026
        if zz > 0:
            _slab(b, "bronze", ring, z0 - 0.004, z0 + 0.003, _uv)
            _slab(b, "glass", inner, z0 + 0.003, z0 + 0.006, _uv)
            _slab(b, "rune", core, z0 + 0.006, z0 + 0.0075, _uv)
        else:
            _slab(b, "bronze", ring, -z0 - 0.003, -z0 + 0.004, _uv)
            _slab(b, "glass", inner, -z0 - 0.006, -z0 - 0.003, _uv)
            _slab(b, "rune", core, -z0 - 0.0075, -z0 - 0.006, _uv)
    b.write(path)
    print("시위 두 점", [tuple(round(float(v), 4) for v in p) for p in nocks])
    return b.tris()


def lamp_staff(path: str) -> int:
    """등불 지팡이(1.84m): 두 가닥 꼰 검은 나무 자루 → 위에서 네 갈래로 벌어져 쇠 등롱을 감싸 쥔다(등불 학원 표식).
    쥐는 자리(원점) = 위에서 0.57m(g1.3.386, 성훈 님 12-23 17:58 「지팡이는 너무 아래를 잡고 있고 너무 위로 높이 솟아 있어」,
    검은사막 위자드·위치처럼 가슴 높이를 쥐면 등롱이 머리 높이, 물미가 땅에 닿게). 예전 = 아래에서 0.62m(위로 1.30m 솟아
    서 있을 때 등롱 끝이 2.55m — 머리 위 0.8m).
    등롱 = 쇠 고리 위아래 + 세로 살 여섯 + 그 안의 호박 룬 불씨(흰빛 핵) + 살에 매단 작은 문자 판 셋(새긴 문자 — 최대 3).
    아래 끝은 쇠 물미. 세라 지팡이(g1.3.87, 짚는 지팡이)와 달리 손에 쥐고 휘두르는 무기라 자루가 곧다."""
    b = Builder()
    for k, v in (("wood", WOOD), ("iron", IRON), ("glass", GLASS), ("rune", RUNE), ("grip", GRIP)):
        b.material(k, v)
    y0, y1 = -1.20, 0.30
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
    ly = 0.40   # 등롱 가운데 높이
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
