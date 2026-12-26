"""탐식 군체의 어미(swarm_mother, g1.3.706)의 뼈대와 몸: 떼가 들어 나르는 어미. 걷지 않고 낮게 떠서 미끄러진다.

균열의 어미(여섯 다리로 기는 거미)와 멀리서도 갈리게: 세로로 길다. 다리는 늘어져 있고, 어깨에는 종이 벌집이 망토처럼 자라 붙었다.
  머리 = 작고 좁은 가면, 턱 밑에 접힌 긴 대롱(봉인의 빛을 빤다) · 팔 = 어깨 높이로 접어 든 긴 갈고리 팔 둘과 배 앞에 모은 작은 팔 둘
  망토 = 벌집판 셋(등, 왼쪽, 오른쪽). 겉은 말벌집처럼 겹겹이 바른 종이, 안쪽은 여섯모 방. 판이 들리면 그 틈에서 떼가 쏟아진다
  배 = 빤 빛으로 부푼 자루(재질 swarm_sac, 채운 만큼 밝다) 위에 검은 등판이 띄엄띄엄 얹혔다. 아래로 처졌다가 앞으로 말려 침으로 끝난다
본 것: 꿀단지개미의 부푼 배와 등판 조각, 장수말벌의 접은 앞다리와 늘어뜨린 뒷다리, 말벌집의 줄무늬 종이, 여치벌의 긴 침.
단위 = 뼈대 m(게임 크기는 balance enemies.swarm_mother.scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only swarm_mother
"""
import math
import random

import bmesh
import numpy as np
from mathutils import Matrix, Vector

import beast_kit as K
import eater_body
import rift_body as R
import stone_giant as S

X, Y, Z = S.X, S.Y, S.Z
SHELL, SHELL_LOW, BONE = np.array((0.020, 0.015, 0.016)), np.array((0.058, 0.034, 0.026)), np.array((0.30, 0.24, 0.17))
PAPER = [(0.205, 0.160, 0.112), (0.130, 0.100, 0.074), (0.270, 0.215, 0.150), (0.082, 0.064, 0.050)]
ABD = [(0, 0.06, 1.56), (0, 0.42, 1.24), (0, 0.58, 0.78), (0, 0.36, 0.34), (0, -0.10, 0.17), (0, -0.62, 0.30)]
ARM = {"a": (0.30, -0.04, 2.24), "b": (0.86, 0.20, 2.46), "c": (0.94, -0.52, 1.72), "t": (0.80, -0.98, 1.12)}
HAND = {"a": (0.17, -0.20, 1.92), "b": (0.38, -0.46, 1.60), "t": (0.12, -0.74, 1.74)}
LEG = {"a": (0.17, 0.10, 1.52), "b": (0.46, 0.20, 0.98), "t": (0.38, 0.36, 0.36)}
WING = {"a": ((0.13, 0.24, 2.30), (1.62, 0.92, 3.16)), "b": ((0.13, 0.26, 2.12), (1.34, 1.16, 2.02))}
MANTLE = {"c": (0, 0.30, 2.42), "l": (0.36, 0.16, 2.40), "r": (-0.36, 0.16, 2.40)}


def _m(p, x):
    return Vector((p[0] * x, p[1], p[2]))


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0, 1.55), (0, 0, 1.85)), ("chest", "body", (0, 0.02, 1.80), (0, 0.04, 2.35)),
           ("head", "chest", (0, -0.12, 2.46), (0, -0.52, 2.50)), ("prob", "head", (0, -0.44, 2.36), (0, -0.50, 1.96))]
    for i in range(5):
        out.append((f"abd_{i}", f"abd_{i - 1}" if i else "body", ABD[i], ABD[i + 1]))
    out.append(("comb_c", "chest", MANTLE["c"], Vector(MANTLE["c"]) + Vector((0, 0.34, -1.10))))
    for s, x in (("l", 1), ("r", -1)):
        out += [(f"comb_{s}", "chest", MANTLE[s], Vector(MANTLE[s]) + Vector((0.52 * x, 0.10, -0.90))),
                (f"ua_{s}", "chest", _m(ARM["a"], x), _m(ARM["b"], x)), (f"ub_{s}", f"ua_{s}", _m(ARM["b"], x), _m(ARM["c"], x)), (f"uc_{s}", f"ub_{s}", _m(ARM["c"], x), _m(ARM["t"], x)),
                (f"ha_{s}", "chest", _m(HAND["a"], x), _m(HAND["b"], x)), (f"hb_{s}", f"ha_{s}", _m(HAND["b"], x), _m(HAND["t"], x)),
                (f"la_{s}", "body", _m(LEG["a"], x), _m(LEG["b"], x)), (f"lb_{s}", f"la_{s}", _m(LEG["b"], x), _m(LEG["t"], x)), (f"jaw_{s}", "head", (0.10 * x, -0.44, 2.42), (0.05 * x, -0.66, 2.30))]
        for k, (p, q) in WING.items():
            out.append((f"w{k}_{s}", "chest", _m(p, x), _m(q, x)))
    return out


def _shell(p, ao):
    n = R._noise(p, 11, (3, 8, 15))
    c = SHELL + (SHELL_LOW - SHELL) * np.clip(0.4 + n * 1.3, 0, 1)[:, None]
    worn = np.clip((ao - 0.80) * 3.2 + n * 0.8 - 0.35, 0, 1)[:, None]                  # 모서리는 닳아 뼈 빛이 난다
    return (c + (BONE - c) * worn * 0.20) * ao[:, None]


def _core(arm) -> None:
    """가슴, 잘록한 허리, 머리."""
    f = K.Flesh()
    f.ball("chest", (0, 0.06, 2.12), (0.30, 0.27, 0.36), 0.08)
    f.ball("chest", (0, 0.16, 2.36), (0.34, 0.24, 0.20), 0.07)
    f.ball("chest", (0, -0.10, 2.02), (0.17, 0.16, 0.26), 0.06)
    f.rod("chest", (0, 0.04, 1.96), (0, 0.02, 1.76), 0.18, 0.085, 0.05)
    f.rod("body", (0, 0.02, 1.76), (0, 0.05, 1.56), 0.075, 0.105, 0.05)
    f.rod("chest", (0, 0.00, 2.40), (0, -0.16, 2.47), 0.12, 0.09, 0.04)
    f.ball("head", (0, -0.30, 2.50), (0.150, 0.215, 0.165), 0.03, 12)
    f.ball("head", (0, -0.44, 2.40), (0.105, 0.115, 0.115), 0.03)
    f.ball("head", (0, -0.12, 2.60), (0.095, 0.17, 0.085), 0.03, -26)                  # 뒤로 솟은 이마
    for x in (-1, 1):
        f.ball("head", (0.115 * x, -0.36, 2.54), (0.060, 0.115, 0.085), 0.015, 20)     # 겹눈 자리
        f.rod(f"jaw_{'l' if x > 0 else 'r'}", (0.10 * x, -0.44, 2.40), (0.115 * x, -0.62, 2.32), 0.045, 0.030, 0.02)
        f.rod(f"jaw_{'l' if x > 0 else 'r'}", (0.115 * x, -0.62, 2.32), (0.015 * x, -0.72, 2.25), 0.030, 0.008, 0.01)

    def relief(p):
        rings = np.sin(p[:, 2] * 62 + p[:, 1] * 14) * np.clip((1.96 - p[:, 2]) * 6, 0, 1) if p.ndim == 2 else 0.0
        return 0.006 * R._noise(p, 5, (7, 15)) - 0.008 * rings
    f.relief = relief

    def color(p, ao):
        c = _shell(p, ao)
        eye = (np.minimum(np.linalg.norm((p - (0.125, -0.37, 2.55)) / (0.060, 0.110, 0.080), axis=1), np.linalg.norm((p - (-0.125, -0.37, 2.55)) / (0.060, 0.110, 0.080), axis=1)) < 0.98)[:, None]
        mask = (R._step(-p[:, 1], 0.34, 0.50) * R._step(p[:, 2], 2.30, 2.40))[:, None]  # 얼굴은 뼈 빛 가면
        c = c + (BONE * 1.15 - c) * mask * 0.78
        return np.where(eye, np.array((0.012, 0.010, 0.012)), c)
    R._sculpt("Swarm_Core", f, arm, (-0.46, -0.80, 1.44), (0.46, 0.50, 2.80), 0.018, 9000, color, 0.03)


def _sac(arm) -> None:
    """빛을 빨아 부푼 배: 마디마다 잘록하고, 등판이 띄엄띄엄 얹혔다."""
    f = K.Flesh()
    rs = (0.15, 0.36, 0.45, 0.35, 0.20, 0.03)
    for i in range(5):
        a, b = Vector(ABD[i]), Vector(ABD[i + 1])
        f.rod(f"abd_{i}", tuple(a), tuple(b), rs[i] * 0.88, rs[i + 1] * 0.88, 0.10)
        if i < 4:
            c = a.lerp(b, 0.62)
            f.ball(f"abd_{i}", tuple(c), (rs[i + 1] * 1.02, rs[i + 1] * 0.94, rs[i + 1] * 0.88), 0.07)

    def relief(p):
        return 0.012 * R._noise(p, 3, (4, 9))
    f.relief = relief
    R._sculpt("Swarm_Sac", f, arm, (-0.62, -0.72, -0.16), (0.62, 1.16, 1.76), 0.028, 9000, lambda p, ao: np.repeat(ao[:, None], 3, 1), 0.05, "swarm_sac")
    # 등판: 배의 등 쪽을 감싼 휜 판. 자루가 부풀어 판과 판 사이가 벌어졌다
    pts = [Vector(p) for p in ABD]
    bm, col, ws = bmesh.new(), [], []
    rng = random.Random(3)

    def axis(u: float) -> tuple:
        """배 줄기를 따라 u(마디 번호)에서 (가운데, 반지름, 등 쪽)."""
        i = min(int(u), 4)
        t = u - i
        c = pts[i].lerp(pts[i + 1], t)
        d0, d1 = (pts[i + 1] - pts[max(i - 1, 0)]).normalized(), (pts[min(i + 2, 5)] - pts[i]).normalized()
        d = d0.lerp(d1, t).normalized()
        fat = math.sin(math.pi * t) * (0.10 if i < 4 else 0.0)
        return c, (rs[i] + (rs[i + 1] - rs[i]) * t) * (0.97 + fat), X.cross(d).normalized(), d
    side = 1 if axis(1.5)[2].y > 0 else -1                                            # 배의 등은 뒤쪽(+Y)
    for u0, u1, half in ((0.55, 1.05, 66), (1.18, 1.62, 78), (1.78, 2.22, 84), (2.38, 2.80, 82), (2.98, 3.38, 80), (3.54, 3.90, 86), (4.04, 4.46, 96)):
        rows, m = 5, 15
        grid = []
        for i in range(rows + 1):
            u = u0 + (u1 - u0) * i / rows
            c, r, out, _d = axis(u)
            lift = 0.020 + 0.040 * (i / rows) ** 2 + (0.0 if i else -0.030)           # 뒷단이 들려 있다
            line = []
            for j in range(m + 1):
                g = 2 * j / m - 1
                ang = math.radians(half * g * (1.0 - 0.10 * (i / rows)))
                notch = 0.05 * abs(math.sin(g * 9)) * (i == rows)
                p0 = c + (out * side * math.cos(ang) + X * math.sin(ang)) * (r + lift - 0.030 * g ** 4 + rng.uniform(-0.004, 0.004)) - _d * notch
                line.append(bm.verts.new(p0))
                worn = (0.55 if i == rows else 0.14) * (0.5 + rng.random()) + 0.25 * g ** 6
                col.append((SHELL * 1.1 + (SHELL_LOW - SHELL) * 0.8 * (1 - i / rows)) * (1 - worn) + BONE * worn * 0.75)
                k = min(int(u), 4)
                f1 = min(max((u - k - 0.5) * 2, 0), 1) * 0.5 if k < 4 else 0.0
                f0 = min(max((0.5 - (u - k)) * 2, 0), 1) * 0.5 if k > 0 else 0.0
                w = {f"abd_{k}": 1.0 - f1 - f0}
                if f1 > 0:
                    w[f"abd_{k + 1}"] = f1
                if f0 > 0:
                    w[f"abd_{k - 1}"] = f0
                ws.append(w)
            grid.append(line)
        for g0, g1 in zip(grid, grid[1:]):
            for j in range(m):
                bm.faces.new((g0[j], g0[j + 1], g1[j + 1], g1[j]) if side < 0 else (g0[j], g1[j], g1[j + 1], g0[j + 1]))
    bm.verts.index_update()
    o = eater_body.H._new_object("Swarm_Plates", bm, ["swarm_plate"], arm)
    o.data.materials[0].use_backface_culling = False
    K._paint(o, [tuple(np.clip(c, 0.003, 1)) for c in col])
    eater_body.H._skin(o, arm, ws)
    for q in o.data.polygons:
        q.use_smooth = True
    R.F._box_uv(o, 1.5)
    s = K.Flesh()                                                                    # 침
    s.rod("abd_4", (0, -0.40, 0.235), (0, -0.70, 0.33), 0.085, 0.030, 0.02)
    s.rod("abd_4", (0, -0.70, 0.33), (0, -1.12, 0.50), 0.028, 0.004, 0.01)
    R._sculpt("Swarm_Sting", s, arm, (-0.14, -1.16, 0.10), (0.14, -0.30, 0.56), 0.012, 900, _shell, 0.02)


def _limbs(arm) -> None:
    f = K.Flesh()
    for s, x in (("l", 1), ("r", -1)):
        a, b, c, t = (_m(ARM[k], x) for k in "abct")
        f.ball(f"ua_{s}", tuple(a), (0.13, 0.12, 0.12), 0.04)
        f.rod(f"ua_{s}", tuple(a), tuple(b), 0.092, 0.062, 0.03)
        f.ball(f"ub_{s}", tuple(b), (0.075, 0.075, 0.075), 0.02)
        f.rod(f"ub_{s}", tuple(b), tuple(b.lerp(c, 0.45)), 0.066, 0.092, 0.03)
        f.rod(f"ub_{s}", tuple(b.lerp(c, 0.45)), tuple(c), 0.092, 0.050, 0.03)
        f.rod(f"uc_{s}", tuple(c), tuple(c.lerp(t, 0.5) + Vector((0.03 * x, 0.07, 0))), 0.055, 0.058, 0.02)
        f.rod(f"uc_{s}", tuple(c.lerp(t, 0.5) + Vector((0.03 * x, 0.07, 0))), tuple(t), 0.056, 0.006, 0.02)
        n = (t - c).normalized()
        for k in range(5):                                                             # 갈고리 안쪽의 톱니
            p = c.lerp(t, 0.14 + 0.15 * k)
            f.rod(f"uc_{s}", tuple(p), tuple(p + Vector((-0.02 * x, 0.02, 0)) + n.cross(X).normalized() * -0.12), 0.024, 0.004, 0.008)
        for k in range(4):
            p = b.lerp(c, 0.30 + 0.17 * k)
            f.rod(f"ub_{s}", tuple(p), tuple(p + (c - b).normalized().cross(X).normalized() * 0.15), 0.026, 0.004, 0.008)
        a, b, t = (_m(HAND[k], x) for k in "abt")
        f.rod(f"ha_{s}", tuple(a), tuple(b), 0.050, 0.034, 0.02)
        f.rod(f"hb_{s}", tuple(b), tuple(t), 0.036, 0.006, 0.015)
        a, b, t = (_m(LEG[k], x) for k in "abt")
        f.rod(f"la_{s}", tuple(a), tuple(b), 0.062, 0.044, 0.03)
        f.ball(f"lb_{s}", tuple(b), (0.052, 0.052, 0.052), 0.02)
        f.rod(f"lb_{s}", tuple(b), tuple(b.lerp(t, 0.55)), 0.046, 0.040, 0.02)
        f.rod(f"lb_{s}", tuple(b.lerp(t, 0.55)), tuple(t), 0.036, 0.007, 0.02)
    f.relief = lambda p: 0.004 * R._noise(p, 8, (12, 25))
    R._sculpt("Swarm_Limbs", f, arm, (-1.14, -1.10, 0.28), (1.14, 0.44, 2.62), 0.020, 13000, _shell, 0.02)
    g = K.Flesh()                                                                    # 접힌 대롱: 뻗을 때는 뼈가 늘어난다
    g.rod("prob", (0, -0.44, 2.36), (0, -0.52, 1.98), 0.034, 0.016, 0.01)
    R._sculpt("Swarm_Prob", g, arm, (-0.08, -0.60, 1.90), (0.08, -0.36, 2.44), 0.010, 700, _shell, 0.02)


def _frame(s: str) -> tuple:
    """망토 판의 틀: (붙은 자리, 옆으로, 아래로, 밖으로, 너비 절반, 길이)."""
    o = Vector(MANTLE[s])
    if s == "c":
        d, n = Vector((0, 0.30, -1)).normalized(), Vector((0, 1, 0.30)).normalized()
        return o, X, d, n, 0.46, 1.36
    x = 1 if s == "l" else -1
    d = Vector((0.50 * x, 0.06, -1)).normalized()
    n = Vector((1.0 * x, 0.46, 0.50)).normalized()
    n = (n - d * n.dot(d)).normalized()
    return o, d.cross(n).normalized() * x, d, n, 0.40, 1.08


def _mantle(arm, rng) -> None:
    """벌집 망토: 겉은 비늘처럼 겹친 종이 켜, 안쪽은 여섯모 방."""
    for s in "clr":
        o, u, d, n, w, ln = _frame(s)

        def spot(a: float, t: float, h: float) -> Vector:
            """a −1~1 너비, t 0~1 길이, h 겉으로 뜬 높이. 판은 어깨를 감싸듯 휘었다."""
            half = w * (0.72 + 0.62 * t - 0.34 * t * t)
            return o + u * (a * half) + d * (t * ln) + n * (h + 0.10 * math.sin(math.pi * min(t * 1.1, 1)) - 0.20 * a * a)
        bm, col = bmesh.new(), []
        rows = 9
        for r in range(rows):                                                          # 종이 켜: 아래 켜가 위 켜 밑으로 들어간다
            t0, t1 = r / rows, (r + 1.55) / rows
            m = 13
            tone = PAPER[(r * 3 + rng.randrange(2)) % 4]
            grid = []
            for i in range(4):
                line = []
                for j in range(m + 1):
                    a = -1.04 + 2.08 * j / m
                    edge = 0.055 * abs(math.sin((j / m * 3.2 + r * 0.5) * math.pi)) + rng.uniform(-0.010, 0.012)   # 물결진 아랫단
                    t = t0 + (t1 - t0 - (0.05 - edge) * (i == 3)) * i / 3
                    p = spot(a, min(t, 1.10), 0.030 + 0.034 * i / 3 * (1.2 if i == 3 else 1) + 0.022 * math.sin(a * 5 + r) + rng.uniform(-0.003, 0.003))
                    line.append(bm.verts.new(p))
                    band = 0.62 + 0.38 * math.sin((i / 3 * 2.4 + 0.3 * math.sin(j * 0.9 + r)) * math.pi)
                    col.append(np.array(tone) * (0.55 + 0.50 * band) * (0.60 if i == 0 else 1.0))
                grid.append(line)
            for x0, x1 in zip(grid, grid[1:]):
                for j in range(m):
                    if rng.random() < 0.018 + 0.05 * (r >= rows - 2):                   # 찢겨 나간 자리
                        continue
                    bm.faces.new((x0[j], x0[j + 1], x1[j + 1], x1[j]))
        bm.verts.index_update()
        _piece(f"Swarm_Paper_{s}", bm, col, f"comb_{s}", arm, "swarm_paper")
        # 안쪽 방: 여섯모 통. 더러는 막혀 있고(하얀 뚜껑) 더러는 비었다
        bm, col = bmesh.new(), []
        q = 0.062
        for iy in range(int(ln * 0.96 / (q * 1.52))):
            t = 0.06 + iy * q * 1.52 / ln
            half = w * (0.72 + 0.62 * t - 0.34 * t * t)
            for ix in range(-9, 10):
                cx = (ix + 0.5 * (iy % 2)) * q * 1.76
                if abs(cx) > half * 0.96 or rng.random() < 0.05:
                    continue
                a = cx / half
                deep = 0.075 + rng.uniform(0, 0.035)
                capped = rng.random() < 0.30
                top, bot, inn = [], [], []
                for k in range(6):
                    g = math.radians(60 * k + 30)
                    da, dt = math.cos(g) * q / half, math.sin(g) * q / ln
                    top.append(bm.verts.new(spot(a + da, t + dt, 0.018))), bot.append(bm.verts.new(spot(a + da, t + dt, 0.018 - deep)))
                    inn.append(bm.verts.new(spot(a + da * 0.74, t + dt * 0.74, 0.018 - deep)))
                    col += [np.array(PAPER[1]) * 0.6, np.array(PAPER[2]) * 0.95, np.array(PAPER[2]) * 0.8]
                mid = [bm.verts.new(spot(a + math.cos(math.radians(60 * k + 30)) * q * 0.70 / half, t + math.sin(math.radians(60 * k + 30)) * q * 0.70 / ln, 0.018 - (deep + 0.012 if capped else 0.020))) for k in range(6)]
                col += [np.array((0.34, 0.31, 0.25)) if capped else np.array((0.012, 0.010, 0.010))] * 6
                for k in range(6):
                    e = (k + 1) % 6
                    bm.faces.new((top[k], bot[k], bot[e], top[e])), bm.faces.new((bot[k], inn[k], inn[e], bot[e])), bm.faces.new((inn[k], mid[k], mid[e], inn[e]))
                bm.faces.new(mid)
        bm.verts.index_update()
        _piece(f"Swarm_Cells_{s}", bm, col, f"comb_{s}", arm, "swarm_paper")


def _piece(name: str, bm, col: list, bone: str, arm, mat: str) -> None:
    o = eater_body.H._new_object(name, bm, [mat], arm)
    o.data.materials[0].use_backface_culling = False
    K._paint(o, [tuple(c) for c in col])
    eater_body.H._skin(o, arm, [{bone: 1.0}] * len(col))
    R.F._box_uv(o, 2.0)


def _wings(arm, rng) -> None:
    """찢긴 날개 넷: UV.x = 뿌리에서 끝, UV.y = 앞에서 뒤. 떨림은 재질(swarm_wing)이 낸다."""
    for s, x in (("l", 1), ("r", -1)):
        for k, (p, q) in WING.items():
            p, q = _m(p, x), _m(q, x)
            along = q - p
            back = Vector((0.12 * x, 0.55, -0.80 if k == "a" else -0.62)).normalized()
            back = (back - along.normalized() * back.dot(along.normalized())).normalized()
            n, m = 18, 5
            bm = bmesh.new()
            uv = bm.loops.layers.uv.new("UVMap")
            grid = []
            for i in range(n + 1):
                t = i / n
                wide = (0.30 if k == "a" else 0.26) * math.sin(math.pi * min(t * 0.86 + 0.10, 1.0)) ** 0.7
                torn = wide * (1.0 - (0.30 * max(0.0, math.sin(i * 2.3 + (x > 0) + (k == "b") * 2)) + rng.uniform(0, 0.12)) * (t > 0.25))
                grid.append([(bm.verts.new(p + along * t + back * torn * j / m + Vector((0, 0, 0.05 * math.sin(math.pi * t)))), (t, wide and torn / wide * j / m)) for j in range(m + 1)])
            for g0, g1 in zip(grid, grid[1:]):
                for j in range(m):
                    fc = bm.faces.new((g0[j][0], g0[j + 1][0], g1[j + 1][0], g1[j][0]))
                    for lp, w in zip(fc.loops, (g0[j][1], g0[j + 1][1], g1[j + 1][1], g1[j][1])):
                        lp[uv].uv = w
            bm.verts.index_update()
            o = eater_body.H._new_object(f"Swarm_Wing_{k}{s}", bm, ["swarm_wing"], arm)
            o.data.materials[0].use_backface_culling = False
            K._paint(o, [(1, 1, 1)] * len(o.data.vertices))
            eater_body.H._skin(o, arm, [{f"w{k}_{s}": 1.0}] * len(o.data.vertices))


def build(arm) -> None:
    rng = random.Random(17)
    _core(arm)
    _sac(arm)
    _limbs(arm)
    _mantle(arm, rng)
    _wings(arm, rng)
