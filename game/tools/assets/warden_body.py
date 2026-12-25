"""마지막 수문장(gate_warden, g1.3.738)의 뼈대와 몸: 속이 빈 채로 서 있는 문지기의 껍데기. 판과 판 사이에 아무것도 없고, 얼굴 자리에는 열쇠 구멍만 뚫렸다.

드랄(문짝을 등에 진 거인), 등지기들과 갈리게: 가늘고 길다. 판은 저마다 떠 있고, 빈 문틀 안에 이름돌 셋이 매달렸다.
  몸통 = 서 있는 문틀(안이 비어 뒤가 비친다) · 머리 = 떠 있는 자물쇠통과 열쇠 구멍 · 왼 어깨 = 금고 문의 바퀴, 오른 어깨 = 빗장 셋 · 팔다리 = 앞뒤로 갈라진 반원통 껍데기 · 등 = 이름띠 열일곱 가닥의 망토
  왼팔 = 덧문처럼 접히고 펴지는 방패(가로 문살 일곱, 뼈 sh_0~6) · 오른손 = 벽에서 뽑아 쓰는 동료의 창(뼈 spear, 손에 없을 때는 크기 0)
본 것: 두루마리 덧문의 겹친 살, 금고 문의 빗장 바퀴, 매미 허물의 갈라진 등. 갑옷이 아니라 문의 부품으로 지은 몸이다.
단위 = 뼈대 m(게임 크기는 balance enemies.gate_warden.scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only gate_warden
"""
import math
import random

import numpy as np
from mathutils import Vector

import stone_giant as S

X, Y, Z = S.X, S.Y, S.Z
IRON, DEEP, BRONZE, VERD, PALE = np.array((0.070, 0.069, 0.066)), np.array((0.022, 0.024, 0.026)), np.array((0.150, 0.108, 0.060)), np.array((0.066, 0.082, 0.070)), np.array((0.34, 0.29, 0.21))
CLOTH = [np.array((0.27, 0.225, 0.155)), np.array((0.205, 0.165, 0.110)), np.array((0.31, 0.27, 0.20))]
HIP, KNEE, HOCK = (0.22, 0.02, 1.38), (0.25, -0.05, 0.80), (0.26, 0.04, 0.17)
SH, EL, WR = (0.55, 0.03, 2.36), (0.68, 0.12, 1.80), (0.66, -0.10, 1.27)
PALM, SLATS = 0.20, 7
SLAT_H, SLAT_W = 0.375, 0.60                                                           # 방패 살 하나의 높이, 반너비
NAMES = (2.30, 2.075, 1.85)                                                             # 이름돌의 높이
SPEAR = (-1.05, 1.75)                                                                  # 쥔 자리에서 창 꽁무니까지, 날 끝까지


def _m(p, x) -> Vector:
    return Vector((p[0] * x, p[1], p[2]))


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0.02, 1.42), (0, 0.02, 1.70)), ("chest", "body", (0, 0.02, 1.70), (0, 0.02, 2.44)), ("head", "chest", (0, 0.0, 2.58), (0, 0.0, 3.04)),
           ("names", "chest", (0, 0.02, 2.44), (0, 0.02, 1.90)), ("shield", "root", (0, -0.9, 1.4), (0, -0.9, 1.7)), ("spear", "root", (0, -1.4, 1.4), (0, -1.4, 1.7))]
    for i in range(SLATS):
        out.append((f"sh_{i}", "shield", (0, -0.9, 1.4), (0, -0.9, 1.5)))
    out.append(("sk_f", "body", (0, -0.13, 1.58), (0, -0.16, 1.10)))
    for i, x in enumerate((0.33, 0.0, -0.33)):
        out += [(f"ck_{i}", "chest", (x, 0.18, 2.48), (x, 0.24, 1.72)), (f"cl_{i}", f"ck_{i}", (x, 0.24, 1.72), (x, 0.28, 0.98))]
    for s, x in (("l", 1), ("r", -1)):
        w = _m(WR, x)
        out += [(f"thigh_{s}", "body", _m(HIP, x), _m(KNEE, x)), (f"shin_{s}", f"thigh_{s}", _m(KNEE, x), _m(HOCK, x)), (f"foot_{s}", f"shin_{s}", _m(HOCK, x), (x * 0.26, -0.24, 0.05)),
                (f"arm_{s}", "chest", _m(SH, x), _m(EL, x)), (f"fore_{s}", f"arm_{s}", _m(EL, x), w), (f"hand_{s}", f"fore_{s}", w, w - Z * PALM),
                (f"fa_{s}", f"hand_{s}", w - Z * PALM, w - Z * (PALM + 0.13)), (f"fb_{s}", f"fa_{s}", w - Z * (PALM + 0.13), w - Z * (PALM + 0.25)), (f"th_{s}", f"hand_{s}", w + Vector((-x * 0.10, -0.03, -0.06)), w + Vector((-x * 0.16, -0.08, -0.20)))]
    return out


class _Bare:
    def __init__(self, arm):
        self.arm, self.rng = arm, random.Random(99)


def shell(kit, bone: str, a, b, ra: tuple, rb: tuple, g0: float, g1: float, col, th: float = 0.022, seg: int = 10, rows: int = 2, lip: float = 0.014, skew: float = 0.0, teeth: int = 0) -> None:
    """a에서 b로 가는 축을 감싼 휜 판. 각 0 = 앞, 90 = 왼쪽. ra·rb = 두 끝의 (좌우, 앞뒤) 반지름. 안쪽은 어둡고 모서리는 닳아 밝다."""
    rng = kit.b.rng
    a, b = Vector(a), Vector(b)
    ax = (b - a).normalized()
    u = (X - ax * X.dot(ax)).normalized()
    v = ax.cross(u) if ax.cross(u).y > 0 else -ax.cross(u)
    tone = rng.uniform(0.86, 1.14)
    out, inn = [], []
    for i in range(rows + 1):
        t = i / rows
        o_row, i_row = [], []
        for j in range(seg + 1):
            g = math.radians(g0 + (g1 - g0) * j / seg)
            q = min(max(t + skew * (j / seg - 0.5), 0.0), 1.0)
            c = a.lerp(b, q)
            rx, ry = ra[0] + (rb[0] - ra[0]) * t, ra[1] + (rb[1] - ra[1]) * t
            k = lip * (i in (0, rows)) + (0.045 if teeth and i == rows and (j * teeth // max(seg, 1)) % 2 else 0.0)
            d = u * math.sin(g) - v * math.cos(g)
            p = c + u * math.sin(g) * (rx + k) - v * math.cos(g) * (ry + k)
            o_row.append(p), i_row.append(p - d * th)
        out.append(o_row), inn.append(i_row)

    def quad(ps: list, c, k: float) -> None:
        n = len(kit.v)
        nrm = (ps[1] - ps[0]).cross(ps[2] - ps[0])
        kit.v += [Vector(p) for p in ps]
        kit.f.append(list(range(n, n + 4)))
        kit.w += [{bone: 1.0}] * 4
        shade = 0.74 + 0.26 * max(-0.6, nrm.normalized().z if nrm.length > 0 else 0)
        kit.c += [np.array(c) * k * shade * rng.uniform(0.92, 1.08) for _ in ps]
    flip = (out[0][1] - out[0][0]).cross(out[1][0] - out[0][0]).dot(out[0][0] - a.lerp(b, 0.0)) < 0

    def face(p0, p1, p2, p3, c, k) -> None:
        quad([p0, p3, p2, p1] if flip else [p0, p1, p2, p3], c, k)
    for i in range(rows):
        for j in range(seg):
            face(out[i][j], out[i][j + 1], out[i + 1][j + 1], out[i + 1][j], col, tone * rng.uniform(0.93, 1.07) * (1.0 if 0 < i < rows - 1 or rows < 3 else 1.12))
            face(inn[i][j + 1], inn[i][j], inn[i + 1][j], inn[i + 1][j + 1], DEEP, 0.55)
    for j in range(seg):
        face(inn[0][j], inn[0][j + 1], out[0][j + 1], out[0][j], col, 1.7 * tone)
        face(out[rows][j], out[rows][j + 1], inn[rows][j + 1], inn[rows][j], col, 1.7 * tone)
    for i in range(rows):
        face(inn[i][0], out[i][0], out[i + 1][0], inn[i + 1][0], col, 1.6 * tone)
        face(out[i][seg], inn[i][seg], inn[i + 1][seg], out[i + 1][seg], col, 1.6 * tone)


def drum(kit, bone, c, axis, r, h, col, bevel=0.006) -> None:
    c, n = Vector(c), Vector(axis).normalized()
    u = n.orthogonal().normalized()
    kit.block(bone, [(c - n * h, r * 0.9, r * 0.9), (c - n * h * 0.55, r, r), (c + n * h * 0.55, r, r), (c + n * h, r * 0.9, r * 0.9)], u, n.cross(u), 0.58, bevel, col)


def _quad(kit, bone: str, ps: list, col) -> None:
    n = len(kit.v)
    kit.v += [Vector(p) for p in ps]
    kit.f.append(list(range(n, n + 4)))
    kit.w += [{bone: 1.0}] * 4
    kit.c += [np.array(col) * kit.b.rng.uniform(0.92, 1.08) for _ in ps]


def cloak(kit, col: int, top, ln: float, w: float, k: int) -> None:
    """망토의 이름띠 한 가닥: 위 절반은 뼈 ck, 아래는 cl을 따른다. 천 한 장의 앞뒤, 줄마다 적힌 이름은 어둡다."""
    rng = kit.b.rng
    n, prev = 9, None
    tone = CLOTH[k % 3] * rng.uniform(0.62, 1.0)
    for i in range(n + 1):
        t = i / n
        z = top.z - ln * t
        mid = Vector((top.x * (1.0 + 0.16 * t) + 0.016 * math.sin(t * 6 + k), top.y + 0.085 * t + 0.020 * math.sin(t * 7 + k * 1.7), z))
        half = w * (1.0 + 0.14 * math.sin(k * 2.1 + i)) * (0.55 if i == n else 1.0)
        row = (mid - X * half, mid + X * half + Z * (0.05 * (k % 3 - 1) * (i == n)))
        if prev is not None:
            bone = f"ck_{col}" if (prev[0].z + z) / 2 > 1.72 else f"cl_{col}"
            dark = tone * (0.42 if i % 3 == 2 else 1.0) * (1.0 - 0.35 * t)
            _quad(kit, bone, [prev[0], prev[1], row[1], row[0]], dark)
            _quad(kit, bone, [p + Y * 0.004 for p in (row[0], row[1], prev[1], prev[0])], dark)
        prev = row


def ribbon(kit, bone, top, d, side, ln: float, w: float, k: int) -> None:
    """이름띠: 매듭 하나, 접힌 천, 끝이 갈라졌다. 가로줄 셋 = 적힌 이름."""
    rng = kit.b.rng
    top, d, side = Vector(top), Vector(d).normalized(), Vector(side).normalized()
    out = d.cross(side).normalized()
    drum(kit, bone, top, side, 0.022, w * 0.7, CLOTH[1], 0.0)
    n, prev = 5, None
    for i in range(n + 1):
        t = i / n
        c = top + d * (ln * t) + out * (0.018 * math.sin(t * 5 + k) + 0.012)
        row = (c, w * (1.0 + 0.12 * math.sin(k + i)), 0.004)
        if prev is not None:
            kit.block(bone, [prev, row], side, out, 0.0, 0.0, CLOTH[k % 3] * (0.55 if i in (2, 3) and k % 2 else 1.0))
        prev = row


def spear(iron, pale, bone: str, at, d, k: int = 0) -> None:
    """동료의 창: 여러 번 갈아 끼운 자루, 납작한 잎 날, 날 밑에 매단 이름띠."""
    at, d = Vector(at), Vector(d).normalized()
    u = d.orthogonal().normalized() if abs(d.z) < 0.9 else X
    v = d.cross(u).normalized()
    lo, hi = SPEAR
    pts = [lo + (hi - 0.52 - lo) * i / 5 for i in range(6)]
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        iron.block(bone, [(at + d * p, 0.019, 0.019), (at + d * q, 0.018, 0.018)], u, v, 0.55, 0.0, (IRON * 1.3, BRONZE * 0.8, IRON * 1.1, BRONZE * 0.6, IRON)[(i + k) % 5])
        drum(iron, bone, at + d * q, d, 0.027, 0.016, BRONZE, 0.0)
    iron.block(bone, [(at + d * lo, 0.026, 0.026), (at + d * (lo - 0.10), 0.006, 0.006)], u, v, 0.5, 0.0, BRONZE)
    b = hi - 0.50
    iron.block(bone, [(at + d * b, 0.024, 0.020), (at + d * (b + 0.10), 0.082, 0.014), (at + d * (b + 0.24), 0.070, 0.013), (at + d * hi, 0.003, 0.003)], u, v, 0.9, 0.0, PALE * 0.75)
    iron.block(bone, [(at + d * (b - 0.02), 0.10, 0.014), (at + d * (b + 0.02), 0.10, 0.014)], u, v, 0.3, 0.0, BRONZE)
    ribbon(pale, bone, at + d * (b - 0.08) + v * 0.024, -d + v * 0.12, u, 0.42, 0.040, k)


def shield(iron, bone_of, at=Vector((0, -0.9, 1.4))) -> None:
    """덧문 방패: 가로 살 일곱. 뼈마다 살 하나이고 접히면 한 자리에 겹친다(동작이 편다). 살마다 문고리와 새긴 홈."""
    for i in range(SLATS):
        b = bone_of(i)
        dy = 0.016 * (i - 3)                                                           # 겹칠 때 서로 뚫지 않게
        c = at + Vector((0, dy, 0))
        w = SLAT_W * (1.0 - 0.05 * abs(i - 3))
        n = 6
        for j in range(n):                                                             # 앞으로 부른 살
            x0, x1 = -w + 2 * w * j / n, -w + 2 * w * (j + 1) / n - 0.004
            f = lambda x: -0.10 * (1 - (x / w) ** 2)
            iron.block(b, [(c + Vector((x0, f(x0), 0)), SLAT_H * 0.5, 0.017), (c + Vector((x1, f(x1), 0)), SLAT_H * 0.5, 0.017)], Z, Y, 0.25, 0.005, (IRON * 1.15 if (i + j) % 3 else VERD) * (1.0 if j not in (0, 5) else 1.25), 0.006 if j in (1, 2, 3, 4) else 0.0)
        for z in (-SLAT_H * 0.44, SLAT_H * 0.44):
            for j in range(n):
                x0, x1 = -w + 2 * w * j / n, -w + 2 * w * (j + 1) / n
                f = lambda x: -0.10 * (1 - (x / w) ** 2) - 0.022
                iron.block(b, [(c + Vector((x0, f(x0), z)), 0.020, 0.016), (c + Vector((x1, f(x1), z)), 0.020, 0.016)], Z, Y, 0.4, 0.0, BRONZE * (0.9 if z > 0 else 0.7))
        for x in (-w, w):
            drum(iron, b, c + Vector((x, 0.0, 0)), Z, 0.040, SLAT_H * 0.40, BRONZE, 0.004)


def build(arm) -> None:
    b = _Bare(arm)
    fe, cl, nm = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    c = Vector((0, 0.02, 0))
    # 몸통 = 서 있는 문틀 하나. 문설주 둘, 상인방, 문지방. 그 안은 비어서 뒤가 비쳐 보인다
    for x in (1, -1):
        fe.block("chest", [(c + Vector((x * 0.275, 0, 1.70)), 0.070, 0.120), (c + Vector((x * 0.325, 0, 2.05)), 0.060, 0.105), (c + Vector((x * 0.385, 0, 2.42)), 0.080, 0.135)], X, Y, 0.30, 0.010, IRON, 0.014)
        fe.block("chest", [(c + Vector((x * 0.200, -0.050, 1.72)), 0.014, 0.070), (c + Vector((x * 0.258, -0.050, 2.05)), 0.012, 0.062), (c + Vector((x * 0.300, -0.050, 2.40)), 0.014, 0.078)], X, Y, 0.3, 0.004, BRONZE)      # 문설주 안쪽의 닳은 놋쇠 홈
        for z in (1.80, 1.98, 2.16, 2.34):
            w = 0.275 + (z - 1.70) * 0.15
            fe.block("chest", [(c + Vector((x * (w + 0.075), 0.0, z - 0.035)), 0.030, 0.075), (c + Vector((x * (w + 0.095), 0.0, z + 0.035)), 0.030, 0.082)], X, Y, 0.35, 0.005, VERD if z in (1.98, 2.34) else IRON * 1.3)   # 바깥의 돌쩌귀
    fe.block("chest", [(c + Vector((-0.54, 0, 2.46)), 0.070, 0.100), (c + Vector((-0.36, 0, 2.485)), 0.085, 0.145), (c + Vector((0, -0.01, 2.51)), 0.070, 0.155), (c + Vector((0.36, 0, 2.485)), 0.085, 0.145), (c + Vector((0.54, 0, 2.46)), 0.070, 0.100)], Z, Y, 0.30, 0.012, IRON * 1.1, 0.016)
    for k in range(9):                                                                 # 상인방 앞에 새긴 눈금: 선 해를 센 자국
        x = -0.32 + 0.08 * k
        fe.block("chest", [(c + Vector((x, -0.160, 2.475)), 0.010, 0.012), (c + Vector((x, -0.166, 2.545)), 0.008, 0.012)], X, Y, 0.0, 0.0, PALE * (0.9 if k < 7 else 0.35))
    fe.block("body", [(c + Vector((-0.34, 0, 1.63)), 0.045, 0.135), (c + Vector((0, 0, 1.625)), 0.055, 0.165), (c + Vector((0.34, 0, 1.63)), 0.045, 0.135)], Z, Y, 0.30, 0.010, BRONZE * 0.9, 0.010)          # 문지방
    fe.block("body", [(c + Vector((0, 0, 1.55)), 0.190, 0.120), (c + Vector((0, 0, 1.44)), 0.150, 0.115), (c + Vector((0, 0, 1.34)), 0.085, 0.080)], X, Y, 0.34, 0.010, IRON, 0.012)
    # 이름돌 셋: 빈 문 안에 매달렸다. 정점 색 = 차례(재질 warden_name이 하나씩 켠다)
    for i, z in enumerate(NAMES):
        nm.block("names", [(Vector((0, 0.0, z + 0.100)), 0.100, 0.026), (Vector((0, 0.0, z)), 0.140, 0.040), (Vector((0, 0.0, z - 0.100)), 0.100, 0.026)], X, Y, 0.35, 0.0, (1, 1, 1))
        drum(fe, "names", (0, 0.0, z + 0.112), X, 0.016, 0.034, BRONZE, 0.0)
    # 머리: 얼굴도 투구도 없다. 떠 있는 자물쇠통 하나와 뚫린 열쇠 구멍, 그 둘레를 끊긴 이가 돈다
    h = Vector((0, 0.0, 2.93))
    shell(fe, "head", h + Y * 0.17, h - Y * 0.13, (0.150, 0.150), (0.205, 0.205), 0, 360, IRON, 0.030, 20, 3, 0.012)
    shell(fe, "head", h + Y * 0.20, h + Y * 0.12, (0.105, 0.105), (0.165, 0.165), 0, 360, BRONZE, 0.024, 16, 1, 0.006)
    n = 28
    for j in range(n):                                                                 # 앞판: 둥근 판에서 열쇠 구멍을 뺀 조각들
        g0, g1 = math.tau * j / n, math.tau * (j + 1) / n

        def rim(g: float) -> float:
            """구멍의 가장자리까지의 거리: 위는 둥글고 아래는 벌어진 긴 홈."""
            sx, cz = abs(math.sin(g)), math.cos(g)
            if cz < 0:
                return max(min(0.215, 0.034 / max(sx - 0.20 * -cz, 1e-3)), 0.066) if sx < 0.62 else 0.066
            return 0.066
        i0, i1 = min(rim(g0), 0.150), min(rim(g1), 0.150)
        at = lambda g, q: h + Vector((math.sin(g) * q, -0.140 - 0.030 * (1 - (q / 0.2) ** 2), math.cos(g) * q))
        for q0, q1, k in ((0.0, 0.5, 0.62), (0.5, 1.0, 0.50)):
            a0, a1 = i0 + (0.198 - i0) * q0, i0 + (0.198 - i0) * q1
            b0, b1 = i1 + (0.198 - i1) * q0, i1 + (0.198 - i1) * q1
            _quad(fe, "head", [at(g0, a0), at(g1, b0), at(g1, b1), at(g0, a1)], PALE * k)
            _quad(fe, "head", [p + Y * 0.018 for p in (at(g0, a1), at(g1, b1), at(g1, b0), at(g0, a0))], DEEP * 0.4)
        _quad(fe, "head", [at(g0, i0) + Y * 0.030, at(g1, i1) + Y * 0.030, at(g1, i1), at(g0, i0)], DEEP * 0.5)
    for k in range(11):                                                                # 떠 있는 열쇠 이: 아래가 끊긴 고리
        g = math.radians(-125 + 25 * k)
        d = Vector((math.sin(g), 0, math.cos(g)))
        ln = (0.075, 0.120, 0.050, 0.095, 0.060, 0.150, 0.055, 0.085, 0.110, 0.045, 0.080)[k]
        fe.block("head", [(h + d * 0.262, 0.026, 0.030), (h + d * (0.262 + ln), 0.022, 0.024)], d.cross(Y), Y, 0.25, 0.005, BRONZE * rngk(k))
    fe.block("chest", [(c + Vector((0, 0, 2.58)), 0.080, 0.080), (c + Vector((0, 0, 2.66)), 0.045, 0.045)], X, Y, 0.5, 0.006, BRONZE)
    # 이름띠 망토: 죽은 동료들의 이름을 적은 천이 상인방 뒤에서 늘어진다. 두 마디로 흔들린다
    for i in range(17):
        x = -0.50 + 1.0 * i / 16
        col = 0 if x > 0.18 else (2 if x < -0.18 else 1)
        lay = i % 2
        cloak(cl, col, c + Vector((x, 0.150 + 0.035 * lay, 2.50)), 1.62 + b.rng.uniform(-0.42, 0.16) - 0.25 * abs(x), 0.044, i)
    for i, x in enumerate((-0.13, 0.0, 0.13)):
        ribbon(cl, "sk_f", c + Vector((x, -0.150, 1.58)), Vector((0, -0.10, -1)), X, 0.52 + 0.14 * (i == 1), 0.050, i)
    for s, x in (("l", 1), ("r", -1)):
        _leg(fe, s, x)
        _arm(fe, cl, s, x)
    shield(fe, lambda i: f"sh_{i}")
    spear(fe, cl, "spear", (0, -1.4, 1.4), Z, 1)
    fe.done("Warden_Shell", "warden_shell")
    cl.done("Warden_Cloth", "boss_cloth")
    nm.done("Warden_Names", "warden_name")
    _index(nm)


def _index(nm) -> None:
    """이름돌: UV = 돌 앞면의 자리, 정점 색 빨강 = 몇째 돌인지."""
    import bpy
    o = bpy.data.objects["Warden_Names"]
    col, uv = o.data.color_attributes["Color"].data, o.data.uv_layers[0].data
    for q in o.data.polygons:
        for li in q.loop_indices:
            p = o.data.vertices[o.data.loops[li].vertex_index].co
            i = min(range(3), key=lambda k: abs(p.z - NAMES[k]))
            col[o.data.loops[li].vertex_index].color = ((i + 0.5) / 3, 1 if abs(q.normal.y) > 0.6 else 0.3, 0, 1)
            uv[li].uv = (p.x / 0.24 + 0.5, (p.z - NAMES[i]) / 0.20 + 0.5)


def _leg(fe, s: str, x: int) -> None:
    hip, knee, hock = _m(HIP, x), _m(KNEE, x), _m(HOCK, x)
    out = 90 if x > 0 else 270
    drum(fe, f"thigh_{s}", hip + X * x * 0.03, X, 0.085, 0.060, BRONZE)
    shell(fe, f"thigh_{s}", hip - Z * 0.06, knee + Z * 0.13, (0.135, 0.145), (0.105, 0.115), -72, 72, IRON, 0.018, 9, 3)
    shell(fe, f"thigh_{s}", hip - Z * 0.04, knee + Z * 0.15, (0.140, 0.150), (0.105, 0.115), out - 62 + (90 if x > 0 else -90), out + 62 + (90 if x > 0 else -90), VERD, 0.018, 8, 3)
    drum(fe, f"shin_{s}", knee, X, 0.075, 0.115, BRONZE)
    shell(fe, f"shin_{s}", knee + Z * 0.10, knee - Z * 0.09, (0.085, 0.125), (0.112, 0.150), -62, 62, PALE * 0.55, 0.018, 8, 2, 0.010)             # 무릎받이
    shell(fe, f"shin_{s}", knee - Z * 0.11, hock + Z * 0.09, (0.112, 0.122), (0.142, 0.160), -80, 80, IRON, 0.018, 10, 3)
    shell(fe, f"shin_{s}", knee - Z * 0.11, hock + Z * 0.07, (0.108, 0.118), (0.140, 0.156), 104, 256, IRON * 1.2, 0.018, 9, 3)
    fe.block(f"shin_{s}", [(knee + Vector((x * 0.120, 0, -0.10)), 0.014, 0.030), (hock + Vector((x * 0.160, 0, 0.08)), 0.014, 0.036)], X, Y, 0.3, 0.0, BRONZE)
    drum(fe, f"foot_{s}", hock, X, 0.060, 0.090, BRONZE)
    f = Vector((x * 0.265, 0, 0))
    fe.block(f"foot_{s}", [(f + Vector((0, 0.19, 0.050)), 0.070, 0.045), (f + Vector((0, 0.03, 0.075)), 0.110, 0.072), (f + Vector((0, -0.16, 0.060)), 0.125, 0.056), (f + Vector((0, -0.30, 0.036)), 0.100, 0.034)], X, Z, 0.35, 0.010, IRON, 0.008)
    for i in range(3):
        fe.block(f"foot_{s}", [(f + Vector((0, -0.04 - 0.085 * i, 0.128 - 0.024 * i)), 0.112, 0.022), (f + Vector((0, -0.12 - 0.085 * i, 0.108 - 0.024 * i)), 0.120, 0.018)], X, Z, 0.3, 0.004, VERD if i == 1 else IRON * 1.2)


def _arm(fe, cl, s: str, x: int) -> None:
    sh, el, wr = _m(SH, x), _m(EL, x), _m(WR, x)
    a, w, hd = f"arm_{s}", f"fore_{s}", f"hand_{s}"
    # 어깨: 왼쪽은 금고 문의 빗장 바퀴, 오른쪽은 삐져나온 빗장 셋
    ax = Vector((x * 0.97, 0.0, 0.24)).normalized()
    o = sh + Vector((x * 0.07, 0, 0.05))
    drum(fe, a, sh + Vector((x * 0.02, 0, 0.0)), X, 0.090, 0.085, BRONZE)
    if x > 0:
        u = ax.orthogonal().normalized()
        v = ax.cross(u)
        for k in range(18):                                                            # 테
            g0, g1 = math.tau * k / 18, math.tau * (k + 1) / 18
            d0, d1 = (u * math.cos(g) + v * math.sin(g) for g in (g0, g1))
            fe.block(a, [(o + d0 * 0.300, 0.036, 0.034), (o + d1 * 0.300, 0.036, 0.034)], ax, d0, 0.3, 0.004, IRON * rngk(k))
        for k in range(6):                                                             # 살과 손잡이
            d = u * math.cos(math.tau * k / 6 + 0.3) + v * math.sin(math.tau * k / 6 + 0.3)
            fe.block(a, [(o + d * 0.04, 0.022, 0.022), (o + d * 0.395, 0.017, 0.017)], ax, d.cross(ax), 0.4, 0.004, BRONZE)
            drum(fe, a, o + d * 0.405, d, 0.032, 0.040, PALE * 0.6, 0.004)
        drum(fe, a, o + ax * 0.03, ax, 0.085, 0.045, VERD, 0.008)
    else:
        for k, (dy, dz, ln) in enumerate(((-0.10, 0.02, 0.24), (0.02, 0.10, 0.40), (0.12, 0.0, 0.17))):
            q = sh + Vector((-0.02, dy, dz + 0.05))
            fe.block(a, [(q, 0.050, 0.050), (q - X * ln, 0.050, 0.050)], Y, Z, 0.35, 0.007, (IRON * 1.2, BRONZE, VERD * 1.2)[k], 0.006)
            drum(fe, a, q - X * (ln * 0.55), X, 0.066, 0.022, PALE * 0.45, 0.004)
        fe.block(a, [(sh + Vector((-0.03, 0.01, -0.02)), 0.17, 0.14), (sh + Vector((-0.10, 0.01, -0.02)), 0.15, 0.12)], Y, Z, 0.3, 0.008, IRON)
    for p, q, bone, r0, r1, c0, c1 in ((sh, el, a, 0.098, 0.092, IRON, VERD), (el, wr, w, 0.100, 0.082, IRON * 1.15, IRON)):
        d = (q - p).normalized()
        p0, q0 = p + d * (0.12 if bone == a else 0.07), q - d * (0.07 if bone == a else 0.05)
        shell(fe, bone, p0, q0, (r0, r0), (r1, r1), -78, 78, c0, 0.016, 8, 3)
        shell(fe, bone, p0, q0, (r0 * 0.98, r0 * 0.98), (r1 * 0.98, r1 * 0.98), 102, 258, c1, 0.016, 8, 3)
    drum(fe, w, el, X, 0.068, 0.095, BRONZE)
    d = (wr - el).normalized()
    shell(fe, w, el + d * 0.10, el + d * 0.36, (0.128, 0.128), (0.118, 0.118), (30 if x > 0 else 190), (170 if x > 0 else 330), PALE * 0.5, 0.016, 8, 2, 0.008)   # 팔 바깥 덧판
    ribbon(cl, w, el + d * 0.42 + Vector((x * 0.10, 0.02, 0)), (x * 0.12, 0.05, -1), Y, 0.30, 0.032, 2 + (x > 0))
    # 손: 손등 판과 손가락 넷, 엄지
    drum(fe, hd, wr, X, 0.050, 0.072, BRONZE)
    fe.block(hd, [(wr + Vector((0, 0.024, -0.03)), 0.075, 0.036), (wr + Vector((0, 0.030, -0.12)), 0.100, 0.040), (wr + Vector((0, 0.022, -PALM)), 0.096, 0.032)], X, Y, 0.3, 0.007, IRON, 0.006)
    for i in range(4):
        c = wr + Vector(((i - 1.5) * 0.050, 0.010, -PALM))
        fe.block(f"fa_{s}", [(c, 0.022, 0.024), (c - Z * 0.118, 0.021, 0.021)], X, Y, 0.3, 0.004, IRON * 1.2)
        fe.block(f"fb_{s}", [(c - Z * 0.132, 0.020, 0.020), (c - Z * (0.225 + 0.02 * (i in (1, 2))), 0.013, 0.012)], X, Y, 0.3, 0.003, BRONZE * 0.8)
    t0, t1 = wr + Vector((-x * 0.095, -0.02, -0.06)), wr + Vector((-x * 0.150, -0.075, -0.19))
    fe.block(f"th_{s}", [(t0, 0.026, 0.026), (t0.lerp(t1, 0.6), 0.024, 0.024), (t1, 0.014, 0.014)], X, Y, 0.3, 0.004, IRON * 1.2)


def rngk(k: int) -> float:
    return 0.75 + 0.4 * ((k * 7) % 5) / 4
