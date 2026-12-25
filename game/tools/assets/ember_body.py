"""잿불을 삼킨 것(ember_eater, g1.3.704)의 뼈대와 몸: 삼킨 마을이 엉겨 붙은 채 네 다리로 걷는 숯덩이.

등불을 삼키는 자(목이 긴 새)·수로의 포식자(긴 물짐승)·깨다 만 거상(돌)과 멀리서도 갈리게: 어깨가 들소처럼 솟고, 그 위에 저마다 기운 집 여섯 채가 솟았다. 머리가 없다.
  얼굴 = 가슴에 박힌 집의 두 짝 대문(문짝이 턱이다. 열리면 속의 불, 닫히면 쾅) · 등 = 서로 밀며 기운 높은 집들(판판한 처마의 잔광 도시 집, last_kit.front와 같은 생김)과 타다 남은 들보 · 꼬리 = 끌려오는 골목(디딤돌과 울타리)
  창 서른 = 삼킨 불빛 서른. 남은 체력만큼만 켜져 있다(재질 ember_pane, UV.x = 꺼지는 차례)
  살 = 갈라진 틈에 불기가 남은 숯(재질 ember_crust)
본 것: 아메리카들소의 어깨 혹과 걸음, 소라게가 진 집, 다 탄 장작의 거북등 갈라짐, 구룡채성의 겹쳐 선 집들.
단위 = 뼈대 m(게임 크기는 balance enemies.ember_eater.scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only ember_eater
"""
import math
import random
from types import SimpleNamespace

import bpy
import numpy as np
from mathutils import Matrix, Vector

import beast_kit as K
import rift_body as R
import stone_giant as S

X, Y, Z = S.X, S.Y, S.Z
PANES = 30
CHAR, CHAR_TOP = np.array((0.030, 0.026, 0.024)), np.array((0.105, 0.092, 0.082))      # 숯과 그 위에 앉은 재
WALLS = [(0.215, 0.180, 0.145), (0.165, 0.152, 0.140), (0.230, 0.185, 0.140), (0.150, 0.128, 0.112)]
TRIM, SOOT = (0.105, 0.080, 0.062), (0.040, 0.034, 0.030)
EAVE, SHUT = (0.050, 0.044, 0.040), (0.040, 0.047, 0.045)
DOOR, DOOR_LOW, IRON = (0.046, 0.058, 0.056), (0.026, 0.028, 0.026), (0.085, 0.080, 0.078)
HINGE, DW, DH, SILL = (0.47, -1.20, 0.62), 0.45, 1.12, 0.62                              # 대문: 돌쩌귀 자리, 한 짝 너비, 높이, 문턱
FL = {"a": (0.66, -0.42, 1.36), "b": (1.02, -0.28, 0.80), "c": (0.95, -0.62, 0.15), "t": (0.95, -0.96, 0.05)}
BL = {"a": (0.44, 0.74, 1.06), "b": (0.68, 0.48, 0.62), "c": (0.66, 0.86, 0.14), "t": (0.66, 0.56, 0.05)}
TAIL = [(0, 1.12, 0.98), (0, 1.66, 0.62), (0, 2.22, 0.26), (0, 2.82, 0.10)]


def _m(p, x):
    return Vector((p[0] * x, p[1], p[2]))


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0.50, 1.05), (0, 0.50, 1.40)), ("chest", "body", (0, 0.20, 1.22), (0, -0.60, 1.42)),
           ("hump", "chest", (0, -0.14, 1.76), (0, -0.14, 2.70)), ("chim", "hump", (-0.10, 0.42, 2.10), (-0.10, 0.42, 2.50)),
           ("jaw", "chest", (0, -0.86, 0.66), (0, -1.34, 0.58)), ("hearth", "chest", (0, -0.72, 1.02), (0, -0.72, 1.42)), ("rump", "body", (0, 0.72, 1.50), (0, 0.82, 2.05))]
    for i in range(3):
        out.append((f"tail_{i}", f"tail_{i - 1}" if i else "body", TAIL[i], TAIL[i + 1]))
    for s, x in (("l", 1), ("r", -1)):
        out += [(f"door_{s}", "chest", _m(HINGE, x), _m(HINGE, x) + Z * DH), (f"gab_{s}", "chest", (0.66 * x, -0.20, 1.80), (0.92 * x, -0.24, 2.40))]
        for nm, p, leg in (("f", "chest", FL), ("b", "body", BL)):
            g = {k: _m(v, x) for k, v in leg.items()}
            out += [(f"{nm}a_{s}", p, g["a"], g["b"]), (f"{nm}b_{s}", f"{nm}a_{s}", g["b"], g["c"]), (f"{nm}c_{s}", f"{nm}b_{s}", g["c"], g["t"])]
    return out


class _Bare:
    """Masonry가 몸에서 쓰는 것 둘(뼈대, 고른 수)."""
    def __init__(self, arm, seed: int):
        self.arm, self.rng = arm, random.Random(seed)


def _cells(p, seed: int, size: float):
    """거북등 금까지의 거리(m): 숯이 갈라진 결."""
    rng = np.random.default_rng(seed)
    q = p.reshape(-1, 3)
    at = rng.uniform((-1.4, -1.5, -0.1), (1.4, 3.0, 2.3), (int(27 / size ** 1.5), 3))
    out = np.empty(len(q))
    for i in range(0, len(q), 12000):
        d = np.sqrt(((q[i:i + 12000, None] - at[None]) ** 2).sum(-1))
        two = np.partition(d, 1, axis=1)[:, :2]
        out[i:i + 12000] = np.abs(two[:, 1] - two[:, 0])
    return out.reshape(p.shape[:-1])


def _flesh(arm) -> None:
    f = K.Flesh()
    f.ball("body", (0, 0.62, 1.06), (0.50, 0.66, 0.46), 0.14, 6)
    f.ball("chest", (0, -0.12, 1.30), (0.76, 0.74, 0.62), 0.16, -8)
    f.ball("hump", (0, -0.06, 1.78), (0.66, 0.62, 0.40), 0.16)
    f.ball("chest", (0, -0.62, 1.16), (0.60, 0.42, 0.58), 0.12)
    for i in range(3):
        f.rod(f"tail_{i}", TAIL[i], TAIL[i + 1], (0.30, 0.19, 0.115)[i], (0.19, 0.115, 0.05)[i], 0.06)
    for s, x in (("l", 1), ("r", -1)):
        a, b, c, t = (_m(FL[k], x) for k in "abct")
        f.ball(f"fa_{s}", tuple(a + Vector((0.04 * x, 0.02, 0.02))), (0.34, 0.36, 0.38), 0.12)
        f.rod(f"fa_{s}", tuple(a), tuple(b), 0.27, 0.19, 0.08)
        f.ball(f"fb_{s}", tuple(b), (0.20, 0.21, 0.20), 0.06)
        f.rod(f"fb_{s}", tuple(b), tuple(c), 0.185, 0.165, 0.06)
        f.ball(f"fb_{s}", tuple(b.lerp(c, 0.55) + Vector((0, 0.05, 0))), (0.21, 0.23, 0.27), 0.06)
        f.ball(f"fc_{s}", tuple(c + Vector((0, -0.08, -0.03))), (0.26, 0.27, 0.13), 0.05)
        for k in (-1, 0, 1):                                       # 뭉툭한 발가락 셋
            f.ball(f"fc_{s}", tuple(c + Vector((0.145 * k, -0.30 + 0.04 * abs(k), -0.075))), (0.090, 0.135, 0.085), 0.025)
        a, b, c, t = (_m(BL[k], x) for k in "abct")
        f.ball(f"ba_{s}", tuple(a + Vector((0.05 * x, -0.03, -0.04))), (0.25, 0.32, 0.33), 0.10)
        f.rod(f"ba_{s}", tuple(a), tuple(b), 0.22, 0.155, 0.07)
        f.rod(f"bb_{s}", tuple(b), tuple(c), 0.150, 0.115, 0.05)
        f.ball(f"bc_{s}", tuple(c + Vector((0, -0.08, -0.03))), (0.19, 0.22, 0.12), 0.05)
        for k in (-1, 0, 1):
            f.ball(f"bc_{s}", tuple(c + Vector((0.11 * k, -0.25 + 0.03 * abs(k), -0.07))), (0.070, 0.110, 0.075), 0.02)
        for p, q, ra, rb in (((0.80, -0.70, 0.62), (0.84, -0.86, 1.30), 0.15, 0.13), ((0.84, -0.86, 1.30), (0.74, -0.94, 1.98), 0.13, 0.08), ((0.74, -0.94, 1.98), (0.30, -0.86, 2.34), 0.09, 0.05)):   # 대문 집을 옆과 위에서 움켜쥔 살
            f.rod("chest", (p[0] * x, p[1], p[2]), (q[0] * x, q[1], q[2]), ra, rb, 0.10)
    # 대문 안의 빈 속
    f.ball("chest", (0, -0.98, 1.16), (0.44, 0.50, 0.52), 0.02)
    f.cut()

    def relief(p):
        crack = np.clip(1 - _cells(p, 5, 0.22) / 0.035, 0, 1)
        fine = np.clip(1 - _cells(p, 9, 0.11) / 0.018, 0, 1)
        return 0.012 * R._noise(p, 3, (4, 9)) - 0.030 * crack - 0.010 * fine
    f.relief = relief

    def color(p, ao):
        up = R._step(p[:, 2], 0.9, 2.0)
        ash = np.clip(R._noise(p, 7, (3, 7, 13)) * 1.5 - 0.25 + 0.35 * up, 0, 1)[:, None]
        c = CHAR + (CHAR_TOP - CHAR) * ash
        dust = (1 - R._step(p[:, 2], 0.05, 0.55))[:, None]                            # 발치에는 밟고 온 재가 묻었다
        return (c + (np.array((0.14, 0.12, 0.10)) - c) * dust * 0.55) * ao[:, None]
    R._sculpt("Ember_Flesh", f, arm, (-1.36, -1.34, -0.06), (1.36, 2.96, 2.50), 0.030, 26000, color, 0.035, "ember_crust")


class Panes:
    """창유리: 한 장마다 꺼지는 차례를 UV.x에 적는다."""
    def __init__(self):
        self.v, self.f, self.w, self.n = [], [], [], []

    def add(self, bone, m, w, h, i):
        at = len(self.v)
        self.v += [m @ Vector(c) for c in ((-w, 0, -h), (w, 0, -h), (w, 0, h), (-w, 0, h))]
        self.f.append((at, at + 1, at + 2, at + 3))
        self.w += [{bone: 1.0}] * 4
        self.n.append(i)

    def done(self, arm):
        me = bpy.data.meshes.new("Ember_Panes")
        me.from_pydata([tuple(v) for v in self.v], [], self.f)
        o = bpy.data.objects.new("Ember_Panes", me)
        bpy.context.scene.collection.objects.link(o)
        uv = me.uv_layers.new(name="UVMap").data
        two = me.uv_layers.new(name="pane").data
        for q in me.polygons:
            for k, li in enumerate(q.loop_indices):
                uv[li].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k]
                two[li].uv = ((self.n[q.index] + 0.5) / PANES, (self.n[q.index] * 0.618) % 1.0)
        if arm is not None:
            S.H._skin(o, arm, self.w)
        me.materials.append(S.H._material("ember_pane"))


def houses(b, order: list) -> SimpleNamespace:
    """집을 짓는 손 한 벌. b = 뼈대와 고른 수, order = 창이 꺼지는 차례. 싸움 자리에 선 빈 집(ember_props.py)도 이것으로 짓는다."""
    wa, ro, wo, li = S.Masonry(b), S.Masonry(b), S.Masonry(b), S.Masonry(b)
    pn = Panes()
    count = [0]

    def box(kit, bone, m, c, half, col, bevel=0.0, chamfer=0.05):
        c, r = Vector(c), m.to_3x3()
        kit.block(bone, [(m @ (c - Z * half[2]), half[0], half[1]), (m @ (c + Z * half[2]), half[0], half[1])], r @ X, r @ Y, chamfer, bevel, col)

    def spar(bone, p, d, ln, r0):
        """타다 남은 들보: 끝이 뾰족하게 타들어 갔다."""
        d = Vector(d).normalized()
        u = d.cross(X if abs(d.x) < 0.8 else Z).normalized()
        wo.block(bone, [(p - d * 0.10, r0, r0 * 0.8), (p + d * ln * 0.7, r0 * 0.9, r0 * 0.7), (p + d * ln, r0 * 0.25, r0 * 0.2)], u, d.cross(u), 0.15, 0.0, SOOT)

    def window(bone, m, c, yaw, w=0.062, h=0.110, shut=True):
        """c = 벽 위의 자리, yaw = 벽이 보는 쪽(0 = 앞 −Y)."""
        if count[0] >= len(order):
            return
        w, h = w * b.rng.uniform(0.86, 1.16), h * b.rng.uniform(0.84, 1.14)
        f = m @ Matrix.Translation(Vector(c)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(b.rng.uniform(-8, 8)), 4, "Y")   # 벽이 뒤틀려 창틀도 삐뚤다
        box(wo, bone, f, (0, 0.004, 0), (w + 0.030, 0.014, h + 0.030), TRIM)
        pn.add(bone, f @ Matrix.Translation((0, -0.016, 0)), w, h, order[count[0]])
        count[0] += 1
        box(wo, bone, f, (0, -0.022, 0), (0.009, 0.010, h), TRIM)
        box(wo, bone, f, (0, -0.022, 0.02), (w, 0.010, 0.009), TRIM)
        if not shut:
            return
        box(wo, bone, f, (0, -0.034, -h - 0.026), (w + 0.045, 0.036, 0.014), SOOT)
        for sx in (-1, 1):                                          # 덧문 두 짝: 제각각 벌어지고, 더러는 떨어져 나갔다
            if b.rng.random() < 0.18:
                continue
            g = f @ Matrix.Translation((sx * (w + 0.026), -0.012, 0)) @ Matrix.Rotation(math.radians(sx * b.rng.uniform(8, 62)), 4, "Z") @ Matrix.Rotation(math.radians(b.rng.uniform(-5, 5)), 4, "Y")
            box(wo, bone, g, (sx * w * 0.5, 0, 0), (w * 0.48, 0.009, h + 0.005), SHUT)

    def tower(bone, at, yaw, roll, pitch, w, d, h, wall, wins=(), sky=(), broken=False, pots=()):
        """잔광 도시의 집 한 채: 좁고 높은 회벽에 판판한 처마. at = 밑 가운데, w·d = 반너비·반깊이.
        wins = (벽 yaw, 옆 자리, 높이), sky = 지붕의 유리 뚜껑 자리(내려다보는 화면에서 불빛이 보인다), broken = 꼭대기가 무너져 내린 집."""
        m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(roll), 4, "Y") @ Matrix.Rotation(math.radians(pitch), 4, "X")
        r = m.to_3x3()
        low = tuple(np.array(wall) * 0.42)
        wa.block(bone, [(m @ Vector((0, 0, -0.30)), w * 1.06, d * 1.06), (m @ Vector((0, 0, h * 0.30)), w * 1.02, d * 1.02)], r @ X, r @ Y, 0.02, 0.0, low)
        wa.block(bone, [(m @ Vector((0, 0, h * 0.30)), w * 1.01, d * 1.01), (m @ Vector((0, 0, h * 0.68)), w, d)], r @ X, r @ Y, 0.02, 0.0, tuple(np.array(wall) * 0.72))
        wa.block(bone, [(m @ Vector((0, 0, h * 0.68)), w, d), (m @ Vector((0, 0, h)), w * 0.98, d * 0.98)], r @ X, r @ Y, 0.02, 0.0, tuple(np.array(wall) * 0.62))   # 처마 밑은 그을음이 가장 짙다
        for z in (0.36, 0.70):
            box(wo, bone, m, (0, 0, h * z), (w + 0.018, d + 0.018, 0.014), SOOT)
        if broken:                                                  # 무너진 벽 끝과 드러난 들보
            def left(x, y):                                         # 한 모서리만 남기고 비스듬히 무너졌다
                return max(0.0, 0.42 * (0.55 * x / w + 0.45 * y / d) + 0.10)
            n = 9
            for sx, sy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                for k in range(n):
                    u = (k + 0.5) * 2 / n - 1
                    x, y = (sx * (w - 0.025), u * (d - 0.02)) if sx else (u * (w - 0.02), sy * (d - 0.025))
                    t = left(x, y) + b.rng.uniform(-0.022, 0.028)
                    if t < 0.03:
                        continue
                    along, thin = (Y, X) if sx else (X, Y)
                    half = (d if sx else w) / n + 0.004
                    wa.block(bone, [(m @ Vector((x, y, h - 0.02)), half, 0.024), (m @ Vector((x, y, h + t)), half, 0.020)], r @ along, r @ thin, 0.02, 0.0, wall)
            box(wo, bone, m, (0.1 * w, 0.1 * d, h + 0.012), (w * 0.86, d * 0.86, 0.012), SOOT)
            for k in range(3):
                spar(bone, m @ Vector((-w * 0.7 + w * 0.7 * k, 0, h)), (r @ Vector((0.3 * (k - 1), -0.35, 1.0))).normalized(), b.rng.uniform(0.18, 0.34), 0.024)
        else:
            box(ro, bone, m, (0, 0, h + 0.028), (w + 0.095, d + 0.095, 0.028), EAVE, 0.010)
            box(ro, bone, m, (0, 0, h + 0.070), (w + 0.050, d + 0.050, 0.018), tuple(np.array(EAVE) * 0.7), 0.006)
            for sx, sy in ((-1, 0), (1, 0), (0, -1), (0, 1)):       # 이 빠진 난간벽
                n = 4
                for k in range(n):
                    if b.rng.random() < 0.22:
                        continue
                    u = (k - (n - 1) / 2) * 2 / n
                    c = (sx * (w + 0.03) + (u * (w + 0.02) if sy else 0), sy * (d + 0.03) + (u * (d + 0.02) if sx else 0), h + 0.115 - b.rng.uniform(0, 0.025))
                    box(wa, bone, m, c, ((w + 0.02) / n if sy else 0.018, (d + 0.02) / n if sx else 0.018, 0.035), low)
            for x, y, t in pots:
                box(wa, bone, m, (x, y, h + 0.08 + t * 0.5), (0.045, 0.045, t * 0.5), (0.105, 0.070, 0.055), 0.006)
                box(wa, bone, m, (x, y, h + 0.08 + t), (0.060, 0.060, 0.018), SOOT, 0.004)
        for a, x, z in wins:
            c = {0: (x, -d * 1.01 - 0.010, z), 180: (x, d * 1.01 + 0.010, z), 90: (w * 1.01 + 0.010, x, z), -90: (-w * 1.01 - 0.010, x, z)}[a]
            window(bone, m, c, a)
        for x, y in sky:
            f = m @ Matrix.Translation((x, y, h + 0.115)) @ Matrix.Rotation(math.radians(-62), 4, "X")
            box(wo, bone, m, (x, y, h + 0.095), (0.115, 0.105, 0.045), TRIM)
            window(bone, f, (0, -0.02, 0), 0, 0.095, 0.085, shut=False)
        return m

    return SimpleNamespace(wa=wa, ro=ro, wo=wo, li=li, pn=pn, count=count, box=box, spar=spar, window=window, tower=tower)


def build(arm) -> None:
    _flesh(arm)
    order = list(range(PANES))
    random.Random(4).shuffle(order)
    h = houses(_Bare(arm, 30), order)
    wa, ro, wo, li, pn, count, box, spar, window, tower = h.wa, h.ro, h.wo, h.li, h.pn, h.count, h.box, h.spar, h.window, h.tower

    # 얼굴이 된 집: 가슴 앞. 대문 위로 창 셋과 처마 박공이 눈썹처럼 드리운다
    face = Matrix.Translation((0, -1.10, SILL)) @ Matrix.Rotation(math.radians(-7), 4, "X")
    for sx in (-1, 1):
        box(wa, "chest", face, (sx * 0.60, 0.06, 0.60), (0.125, 0.16, 0.72), WALLS[0], 0.010)
        box(wo, "chest", face, (sx * 0.475, -0.07, 0.56), (0.035, 0.075, 0.60), TRIM, 0.006)
        box(wo, "chest", face, (sx * 0.735, -0.09, 0.62), (0.032, 0.032, 0.74), TRIM, 0.004)
    box(wa, "chest", face, (0, 0.06, 1.36), (0.73, 0.16, 0.20), WALLS[0], 0.010)
    box(wo, "chest", face, (0, -0.10, 1.185), (0.54, 0.075, 0.050), TRIM, 0.008)
    box(wa, "chest", face, (0, 0.06, 1.66), (0.71, 0.15, 0.14), tuple(np.array(WALLS[0]) * 0.5), 0.010)
    box(ro, "chest", face, (0, 0.0, 1.835), (0.86, 0.30, 0.040), EAVE, 0.014)
    box(ro, "chest", face, (0, 0.0, 1.895), (0.79, 0.24, 0.025), tuple(np.array(EAVE) * 0.7), 0.008)
    for k in range(9):                                             # 문 위 처마에 매달린 이: 부러진 난간살
        x = -0.44 + 0.11 * k
        ln = 0.10 + 0.07 * ((k * 5) % 3)
        p = face @ Vector((x, -0.10, 1.14))
        d = (face.to_3x3() @ Vector((0.05 * ((k % 3) - 1), -0.10, -1))).normalized()
        wo.block("chest", [(p, 0.026, 0.018), (p + d * ln * 0.6, 0.020, 0.014), (p + d * ln, 0.004, 0.004)], X, d.cross(X), 0.2, 0.0, IRON)
    for x, z in ((-0.44, 1.50), (0.0, 1.50), (0.44, 1.50)):
        window("chest", face, (x, -0.112, z), 0, 0.080, 0.130)
    for x in (-0.605, 0.605):
        window("chest", face, (x, -0.112, 0.74), 0, 0.062, 0.12)
    # 문턱: 아래로 처지는 턱. 디딤돌 셋이 이처럼 솟았다
    box(wa, "jaw", Matrix.Identity(4), (0, -1.10, 0.585), (0.50, 0.20, 0.045), (0.185, 0.165, 0.145), 0.012)
    for x in (-0.32, 0.0, 0.32):
        box(wa, "jaw", Matrix.Translation((x, -1.27, 0.65)) @ Matrix.Rotation(math.radians(9 * (1 if x else -1)), 4, "Y"), (0, 0, 0), (0.105, 0.055, 0.055), (0.215, 0.19, 0.165), 0.012)
    # 문짝 둘: 널 넷, 쇠띠 둘, 고리. 안쪽 가장자리가 물어뜯은 자국처럼 너덜하다
    for s, x in (("l", 1), ("r", -1)):
        m = Matrix.Translation(_m(HINGE, x))
        for k in range(4):
            top = DH - 0.03 * ((k * 5) % 3) - (0.07 if k == 3 else 0)
            low = 0.02 + 0.035 * ((k * 7) % 3)
            box(wo, f"door_{s}", m, (-x * (0.062 + 0.113 * k), 0, (top + low) / 2), (0.053, 0.026, (top - low) / 2), DOOR if (k + (x > 0)) % 2 else DOOR_LOW, 0.006)
        for z in (0.24, 0.86):
            box(wo, f"door_{s}", m, (-x * 0.21, -0.032, z), (0.215, 0.012, 0.034), IRON, 0.004)
        box(wo, f"door_{s}", m, (-x * 0.36, -0.046, 0.56), (0.024, 0.020, 0.075), (0.30, 0.20, 0.09), 0.006)
    # 등의 집들: 서로 밀며 제각각 기울었다. 뒤로 갈수록 잠겨 있다
    tower("hump", (-0.30, 0.00, 1.86), 14, -15, 6, 0.30, 0.30, 1.02, WALLS[2], ((0, -0.13, 0.52), (0, 0.13, 0.52), (0, -0.13, 0.86), (-90, -0.12, 0.60), (-90, 0.13, 0.86), (-90, -0.12, 0.88)), ((0.02, 0.0),))
    tower("hump", (0.32, 0.16, 1.88), -16, 11, -6, 0.27, 0.27, 1.32, WALLS[1], ((0, 0.0, 0.78), (0, 0.0, 1.14), (90, -0.11, 0.80), (90, 0.12, 1.12), (0, 0.0, 0.44)), (), True)
    tower("hump", (0.02, -0.46, 1.98), 5, 2, -17, 0.24, 0.20, 0.56, WALLS[3], ((0, -0.10, 0.36), (0, 0.11, 0.36)), ((0.0, 0.0),), False, ((0.16, 0.10, 0.16),))
    tower("gab_l", (0.74, -0.22, 1.50), 36, 30, 4, 0.22, 0.23, 0.78, WALLS[3], ((0, 0.0, 0.50), (90, 0.0, 0.50)), ((0.0, 0.0),))
    tower("gab_r", (-0.74, -0.20, 1.46), -32, -33, 2, 0.24, 0.22, 0.66, WALLS[0], ((0, 0.0, 0.40), (-90, 0.0, 0.42)), (), True)
    tower("rump", (0.10, 0.80, 1.22), 170, -9, 22, 0.28, 0.27, 0.74, WALLS[1], ((0, -0.12, 0.50), (0, 0.12, 0.50), (90, 0.0, 0.48), (-90, 0.0, 0.50)), ((0.0, 0.0),), False, ((-0.18, 0.14, 0.22),))
    # 집과 집 사이로 비어져 나온 들보
    for bone, p, d, ln in (("hump", (-0.52, 0.34, 1.98), (-0.7, 0.6, 0.9), 0.55), ("hump", (0.62, 0.40, 1.92), (0.8, 0.5, 0.8), 0.48), ("hump", (0.02, 0.46, 2.02), (0.1, 0.8, 1.0), 0.60), ("chest", (0.98, 0.10, 1.52), (1.0, 0.3, 0.5), 0.44), ("chest", (-0.98, 0.14, 1.50), (-1.0, 0.2, 0.6), 0.52),
                           ("body", (0.40, 0.98, 1.24), (0.6, 0.9, 0.6), 0.40), ("body", (-0.36, 1.00, 1.28), (-0.5, 1.0, 0.8), 0.46), ("chest", (-0.70, -0.70, 1.72), (-0.8, -0.6, 0.6), 0.34), ("chest", (0.72, -0.66, 1.76), (0.9, -0.4, 0.7), 0.30)):
        spar(bone, Vector(p), d, ln, 0.045)
    # 두 집 사이의 빨랫줄: 저녁에 걷지 못한 것들
    p, q = Vector((-0.42, -0.26, 2.62)), Vector((0.28, -0.10, 2.70))
    n = 7
    pts = [p.lerp(q, k / n) - Z * 0.16 * math.sin(math.pi * k / n) for k in range(n + 1)]
    for a, c in zip(pts, pts[1:]):
        wo.block("hump", [(a, 0.007, 0.007), (c, 0.007, 0.007)], (c - a).cross(Z), Z, 0.3, 0.0, SOOT)
    for k, (ln, col) in enumerate(((0.20, (0.23, 0.20, 0.165)), (0.30, (0.17, 0.060, 0.045)), (0.16, (0.24, 0.215, 0.18)), (0.26, (0.075, 0.105, 0.125)))):
        c = pts[k + 1].lerp(pts[k + 2], 0.5)
        wa.block("hump", [(c, 0.052, 0.006), (c - Z * ln * 0.6 + Y * 0.02, 0.056, 0.006), (c - Z * ln + Y * 0.03, 0.040, 0.005)], (q - p).normalized(), Y, 0.1, 0.0, col)
    # 굴뚝: 제 뼈로 들썩인다
    box(wa, "chim", Matrix.Translation((-0.10, 0.42, 2.30)) @ Matrix.Rotation(math.radians(8), 4, "Y"), (0, 0, 0.13), (0.095, 0.095, 0.27), (0.21, 0.13, 0.10), 0.010)
    box(wa, "chim", Matrix.Translation((-0.10, 0.42, 2.30)) @ Matrix.Rotation(math.radians(8), 4, "Y"), (0, 0, 0.42), (0.125, 0.125, 0.040), SOOT, 0.010)
    # 끌려오는 골목: 디딤돌과 울타리 말뚝
    for i, (t0, t1) in enumerate(zip(TAIL, TAIL[1:])):
        t0, t1 = Vector(t0), Vector(t1)
        for k in range(3):
            c = t0.lerp(t1, (k + 0.5) / 3)
            w = 0.27 - 0.055 * (i + k / 3)
            box(wa, f"tail_{i}", Matrix.Translation(c + Z * (0.20 - 0.05 * i)) @ Matrix.Rotation(math.radians(14 * (-1) ** k), 4, "Z") @ Matrix.Rotation(math.radians(-28 + 6 * i), 4, "X"), (0, 0, 0), (w, 0.085, 0.032), (0.20, 0.18, 0.155), 0.012, 0.3)
            for sx in (-1, 1):
                if (k + i + (sx > 0)) % 3 == 0:
                    continue
                a = c + Vector((sx * (w + 0.02), 0, 0.10))
                e = a + Vector((sx * 0.14, 0.05, 0.40 - 0.07 * i))
                wo.block(f"tail_{i}", [(a, 0.026, 0.020), (a.lerp(e, 0.9), 0.024, 0.018), (e, 0.006, 0.006)], Y, (e - a).cross(Y), 0.3, 0.0, TRIM)
    # 속의 불: 대문 틈으로 보인다
    for k in range(5):
        a = math.tau * k / 5
        c = Vector((0.15 * math.cos(a), -0.72 + 0.06 * math.sin(a * 2), 1.08 + 0.17 * math.sin(a)))
        li.block("hearth", [(c - Z * 0.13, 0.06, 0.06), (c, 0.15, 0.13), (c + Z * 0.16, 0.04, 0.04)], X, Y, 0.5, 0, (1, 1, 1))
    assert count[0] == PANES, count[0]
    wa.done("Ember_Wall", "ember_wall")
    ro.done("Ember_Roof", "ember_roof")
    wo.done("Ember_Wood", "ember_wood")
    li.done("Ember_Hearth", "ember_hearth")
    pn.done(arm)
