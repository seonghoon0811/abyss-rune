"""사람 뼈대 보스의 겉몸(g1.3.474): 뼈대(65뼈 + 천 뼈)는 그대로 두고 살·천·쇠를 새로 빚는다.

전에는 사람 몸에 누더기 한 겹을 부풀려 씌워, 게임 카메라에서 갈색 자루로만 보였다. 지금은
  살 = 근육 덩이를 이어 빚는다(beast_kit과 같은 법) · 천 = 주름진 자락을 여러 겹, 갈기갈기 찢긴 단 · 어깨 = 겹친 천 조각
  쇠 = 따로 빚은 가면·띠·고리. 색은 모두 정점 색이고 게임 재질은 boss_skin · boss_cloth · boss_iron.

  /tmp/ve/bin/python -I giant_body.py --chars ../../assets/characters [--only lampkeeper]
"""
import argparse
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beast_kit as K  # noqa: E402
import hero_assemble as H  # noqa: E402
import mh_foes as F  # noqa: E402
import rift_body as R  # noqa: E402

FINGERS = ("index", "middle", "ring", "pinky", "thumb")
SKIRT = 8


class Body:
    """뼈대 하나에 붙여 가는 몸."""

    def __init__(self, src: str):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=src)
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        for o in list(bpy.data.objects):
            if o.type == "MESH":
                bpy.data.objects.remove(o)
        self.rng = random.Random(12)
        self.chain = []
        for i in range(SKIRT if "skirt_0_1" in self.arm.data.bones else 0):
            h = self.at(f"skirt_{i}_1")[0]
            self.chain.append(math.atan2(h[0], -(h[1] - 0.02)))      # 앞 = 0, 왼(+x) = 양수

    def at(self, bone: str):
        b = self.arm.data.bones[bone]
        return np.array(b.head_local), np.array(b.tail_local)

    # ---------------------------------------------------------------- 살

    def limbs(self, f: K.Flesh, arm_r: float, leg_r: float, hand: float = 1.0) -> None:
        """팔다리와 손. arm_r·leg_r = 위팔·넓적다리 굵기(m)."""
        for s, x in (("l", 1), ("r", -1)):
            sh, el = self.at(f"upperarm_{s}")
            _, wr = self.at(f"lowerarm_{s}")
            u, lo = f"upperarm_{s}", f"lowerarm_{s}"
            f.ball(u, sh + (x * 0.015, 0, -0.005), (arm_r * 1.45, arm_r * 1.3, arm_r * 1.4), 0.04)            # 어깨 세모근
            f.rod(u, sh, el, arm_r * 1.05, arm_r * 0.72, 0.03)
            f.ball(u, sh + (el - sh) * 0.5 + (0, -arm_r * 0.45, 0), (0.1, arm_r * 0.6, arm_r * 0.75), 0.03)   # 두갈래근
            f.ball(u, sh + (el - sh) * 0.45 + (0, arm_r * 0.5, 0), (0.11, arm_r * 0.55, arm_r * 0.8), 0.03)
            f.ball(lo, el, (arm_r * 0.75, arm_r * 0.75, arm_r * 0.75), 0.02)
            f.rod(lo, el + (x * 0.015, 0, 0), el + (wr - el) * 0.4, arm_r * 0.74, arm_r * 0.86, 0.02)
            f.rod(lo, el + (wr - el) * 0.4, wr, arm_r * 0.86, arm_r * 0.5, 0.02)
            palm = wr + (x * 0.06, -0.0, -0.005)
            f.ball(f"hand_{s}", palm, (0.062 * hand, 0.05 * hand, 0.024 * hand), 0.02)
            for name in FINGERS:
                for k in (1, 2, 3):
                    a, b = self.at(f"{name}_0{k}_{s}")
                    g = 0.0135 * hand * (1.12 if name == "thumb" else 1.0) * (1.08 - 0.1 * k)
                    f.rod(f"{name}_0{k}_{s}", a, b, g, g * 0.92, 0.008)
                if name != "thumb":
                    a, _ = self.at(f"{name}_01_{s}")
                    f.rod(f"hand_{s}", wr + (x * 0.02, (a[1] - wr[1]) * 0.6, 0), a, 0.016 * hand, 0.015 * hand, 0.012)
            hp, kn = self.at(f"thigh_{s}")
            _, an = self.at(f"calf_{s}")
            f.rod(f"thigh_{s}", hp, kn, leg_r, leg_r * 0.62, 0.04)
            f.ball(f"calf_{s}", kn + (0, -0.015, 0), (leg_r * 0.6, leg_r * 0.62, leg_r * 0.65), 0.03)
            f.ball(f"calf_{s}", kn + (an - kn) * 0.33 + (0, 0.02, 0), (leg_r * 0.58, leg_r * 0.68, 0.13), 0.03)
            f.rod(f"calf_{s}", kn, an, leg_r * 0.55, leg_r * 0.36, 0.03)
            ft = self.at(f"foot_{s}")[1]
            f.rod(f"foot_{s}", an + (0, 0.02, -0.03), ft + (0, 0, 0.025), 0.045, 0.04, 0.03)
            f.ball(f"ball_{s}", ft + (0, -0.06, 0.012), (0.05, 0.075, 0.028), 0.03)

    def skin(self, name: str, f: K.Flesh, lo, hi, cell: float, tris: int, color, mat: str = "boss_skin", soft: float = 0.022):
        return R._sculpt(name, f, self.arm, lo, hi, cell, tris, color, soft, mat)

    # ---------------------------------------------------------------- 천

    def skirt_weight(self, a: float, z: float) -> dict:
        """허리 아래 천: 각에 가까운 두 줄, 높이로 위·아래 마디."""
        d = sorted(((abs((a - c + math.pi) % math.tau - math.pi), i) for i, c in enumerate(self.chain)))[:2]
        w0 = 1.0 / (d[0][0] + 0.03), 1.0 / (d[1][0] + 0.03)
        tot = sum(w0)
        hip = float(np.clip((z - 0.8) / 0.2, 0, 1))
        low = float(np.clip((0.62 - z) / 0.2, 0, 1)) * (1 - hip)
        out = {"pelvis": hip} if hip > 0 else {}
        for (_, i), w in zip(d, w0):
            for bone, k in ((f"skirt_{i}_1", 1 - hip - low), (f"skirt_{i}_2", low)):
                if k * w / tot > 0.01:
                    out[bone] = k * w / tot
        return out

    def cloth(self, name: str, rows: list, weights: list, cols: list, mat: str = "boss_cloth", thick: float = 0.007):
        """점 격자 rows[i][j] → 두께 있는 천(앞뒤 두 겹). None인 칸은 찢긴 자리."""
        bm = bmesh.new()
        ni, nj = len(rows), len(rows[0])
        p = np.array([[q for q in r] for r in rows], float)
        du, dv = np.gradient(p, axis=1), np.gradient(p, axis=0)
        n = np.cross(du, dv)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        vs, ws, cs = [], [], []
        for side in (0.5, -0.5):
            for i in range(ni):
                for j in range(nj):
                    vs.append(bm.verts.new(p[i, j] + n[i, j] * thick * side))
                    ws.append(weights[i][j])
                    cs.append(np.array(cols[i][j]) * (1.0 if side > 0 else 0.5))
        at = lambda s, i, j: vs[s * ni * nj + i * nj + j]   # noqa: E731
        for i in range(ni - 1):
            for j in range(nj - 1):
                bm.faces.new((at(0, i, j), at(0, i, j + 1), at(0, i + 1, j + 1), at(0, i + 1, j)))
                bm.faces.new((at(1, i, j), at(1, i + 1, j), at(1, i + 1, j + 1), at(1, i, j + 1)))
        edge = [(0, j) for j in range(nj)] + [(i, nj - 1) for i in range(1, ni)] + [(ni - 1, j) for j in range(nj - 2, -1, -1)] + [(i, 0) for i in range(ni - 2, 0, -1)]
        for a, b in zip(edge, edge[1:] + edge[:1]):
            bm.faces.new((at(0, *b), at(0, *a), at(1, *a), at(1, *b)))
        bm.verts.index_update()
        o = H._new_object(name, bm, [mat], self.arm)
        K._paint(o, np.clip(cs, 0.002, 1))
        H._skin(o, self.arm, ws)
        for q in o.data.polygons:
            q.use_smooth = True
        F._box_uv(o, 2.0)
        return o

    def robe(self, name: str, a0: float, a1: float, z0: float, z1: float, r0, r1, folds: float, deep: float, col, trim, ragged: float = 0.12, nj: int = 40, ni: int = 14):
        """허리에서 내려오는 자락 한 폭. a = 각(앞 0), r = (옆, 앞뒤) 반지름 위·아래, folds = 폭 안 주름 수."""
        rng = self.rng
        ph, hem = rng.uniform(0, 6), [rng.uniform(0, 1) for _ in range(nj)]
        rows, ws, cs = [], [], []
        for i in range(ni):
            t = i / (ni - 1)
            row, rw, rc = [], [], []
            for j in range(nj):
                u = j / (nj - 1)
                a = a0 + (a1 - a0) * u
                tear = ragged * (0.35 * hem[j] + 0.65 * (0.5 + 0.5 * math.sin(u * 19 + ph)) ** 3)
                z = z0 + (z1 + tear - z0) * t
                w = math.sin(u * folds * math.tau + ph + 0.8 * t) + 0.35 * math.sin(u * folds * 2.3 * math.tau + ph * 2)
                k = t ** 0.8
                rx, ry = r0[0] + (r1[0] - r0[0]) * k, r0[1] + (r1[1] - r0[1]) * k
                d = deep * (0.25 + 0.75 * k) * w
                row.append((math.sin(a) * (rx + d), 0.02 - math.cos(a) * (ry + d), z))
                rw.append(self.skirt_weight(a, z))
                sh = (0.4 + 0.95 * (0.5 + 0.5 * w / 1.35)) * (1.0 - 0.25 * t)
                c = np.array(col) * sh * (1 + 0.15 * math.sin(u * 31 + t * 9))
                if t > 0.93:
                    c = c * 0.4 + np.array(trim) * 0.6
                rc.append(c)
            rows.append(row)
            ws.append(rw)
            cs.append(rc)
        return self.cloth(name, rows, ws, cs)

    def strips(self, name: str, items: list, col, tip) -> None:
        """겹친 천 조각 여럿: items = (뿌리, 흐르는 방향, 바깥, 길이, 폭, 뼈 무게). 끝이 찢겨 뾰족하다."""
        bm, cs, ws = bmesh.new(), [], []
        for c, flow, out, ln, wide, w in items:
            c, flow, out = Vector(c), Vector(flow).normalized(), Vector(out).normalized()
            side = flow.cross(out).normalized()
            sh, off = self.rng.uniform(0.7, 1.25), self.rng.uniform(-0.5, 0.5)
            prev = None
            for i in range(6):
                t = i / 5
                k = wide * (0.8 + 0.5 * math.sin(t * 2.2)) * (1 - t ** 3 * 0.85)
                q = c + flow * ln * t + out * (0.05 * math.sin(t * 2.6) * ln / 0.3) + side * off * wide * t * t
                tri = [bm.verts.new(q - side * k * 0.5), bm.verts.new(q + out * 0.018 * (1 - t)), bm.verts.new(q + side * k * 0.5)]
                for v, e in zip(tri, (0.7, 1.15, 0.7)):
                    cs.append((np.array(col) + (np.array(tip) - np.array(col)) * t ** 2) * sh * e * (0.55 + 0.45 * min(1.0, t * 3)))
                    ws.append(w)
                if prev:
                    for m in range(2):
                        bm.faces.new((prev[m], prev[m + 1], tri[m + 1], tri[m]))
                prev = tri
        bm.verts.index_update()
        o = H._new_object(name, bm, ["boss_cloth"], self.arm)
        K._paint(o, np.clip(cs, 0.002, 1))
        H._skin(o, self.arm, ws)
        for q in o.data.polygons:
            q.use_smooth = True
        F._box_uv(o, 2.0)

    # ---------------------------------------------------------------- 쇠

    def metal(self, name: str, bm, bone, col, worn) -> None:
        """쇠붙이. 모서리는 닳아 밝다."""
        w = bone if isinstance(bone, dict) else {bone: 1.0}
        o = H._new_object(name, bm, ["boss_iron"], self.arm)
        me = o.data
        p = np.array([v.co for v in me.vertices])
        sharp = np.zeros(len(p))
        nor = [[] for _ in p]
        for q in me.polygons:
            for v in q.vertices:
                nor[v].append(q.normal)
        for i, ns in enumerate(nor):
            sharp[i] = 1 - min((a.dot(b) for a in ns for b in ns), default=1)
        n = 0.75 + 0.35 * R._noise(p, 5, (25, 47))
        K._paint(o, np.clip((np.array(col) + (np.array(worn) - np.array(col)) * np.clip(sharp, 0, 1)[:, None]) * n[:, None], 0.002, 1))
        H._skin(o, self.arm, [w] * len(p))
        F._box_uv(o, 3.0)

    def write(self, path: str) -> None:
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=False, export_skins=True, export_morph=False, export_yup=True,
                                  export_image_format="NONE", export_materials="EXPORT", export_cameras=False, export_lights=False,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False)
        tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
        print(f"씀 {path} · 삼각형 {tris}")


def tube(bm, pts: list, r: float, seg: int = 8, closed: bool = False) -> None:
    """점을 잇는 관(띠·고리·사슬 마디)."""
    rows, n = [], len(pts)
    for i, q in enumerate(pts):
        a, b = pts[(i + 1) % n if closed else min(i + 1, n - 1)], pts[(i - 1) % n if closed else max(i - 1, 0)]
        d = (Vector(a) - Vector(b)).normalized()
        u = d.cross(Vector((0.21, 0.13, 1))).normalized()
        w = d.cross(u)
        rows.append([bm.verts.new(Vector(q) + (u * math.cos(k) + w * math.sin(k)) * r) for k in (math.tau * m / seg for m in range(seg))])
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for a, b in pairs:
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if not closed:
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])


def loop(c, rx: float, ry: float, tilt: float = 0.0, n: int = 28) -> list:
    return [(c[0] + math.sin(a) * rx, c[1] - math.cos(a) * ry, c[2] - math.cos(a) * tilt) for a in (math.tau * k / n for k in range(n))]


def chain(bm, pts: list, size: float, thick: float) -> None:
    """점을 따라가는 사슬: 고리마다 반 바퀴씩 틀어 물린다. size = 고리 길이."""
    path, k = [Vector(q) for q in pts], 0
    left, i, q = 0.0, 0, Vector(pts[0])
    while i < len(path) - 1:
        d = path[i + 1] - q
        if d.length < size * 0.68 - left:
            left += d.length
            i, q = i + 1, path[i + 1]
            continue
        d.normalize()
        q = q + d * (size * 0.68 - left)
        left = 0.0
        u = d.cross(Vector((0.3, 0.2, 1))).normalized()
        w = u if k % 2 else d.cross(u)
        k += 1
        tube(bm, [q + d * math.cos(m) * size * 0.5 + w * math.sin(m) * size * 0.31 for m in (math.tau * j / 9 for j in range(9))], thick, 5, True)


def around(a, b, r: float, turns: float, n: int = 40, squash: float = 1.0) -> list:
    """a → b 축을 감아 도는 나선."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Vector((0, 1, 0.01))).normalized()
    w = d.cross(u)
    return [a.lerp(b, i / (n - 1)) + (u * math.cos(turns * math.tau * i / (n - 1)) + w * squash * math.sin(turns * math.tau * i / (n - 1))) * r for i in range(n)]


def wrapped(f, col, turns: float = 105, slant: float = 16, deep: float = 0.006):
    """감은 천의 결을 살에 새기고 색 함수를 돌려준다."""
    lay = lambda p: p[..., 2] * turns + slant * p[..., 0] * np.sign(p[..., 1]) + 1.4 * np.sin(p[..., 0] * 11)   # noqa: E731
    f.relief = lambda p: deep * np.abs(np.sin(lay(p))) + 0.003 * R._noise(p, 8, (22, 41))

    def paint(p, ao):
        w = np.abs(np.sin(lay(p)))[:, None]
        return np.array(col) * (0.45 + 0.9 * w) * (1 + 0.2 * R._noise(p, 2, (8, 15))[:, None]) * ao[:, None] ** 1.4
    return paint


# ==================================================================== 마지막 등불지기 오르엔

SOOT = ((0.082, 0.083, 0.094), (0.24, 0.225, 0.21))          # 그을린 남빛 천, 바랜 끝
ASHEN, BURNT = np.array((0.20, 0.175, 0.165)), np.array((0.028, 0.026, 0.030))
BRASS = ((0.10, 0.072, 0.040), (0.46, 0.35, 0.19))


def lampkeeper(b: Body) -> None:
    """등불을 끄고 다니는 굶주린 거인: 갈비가 드러난 잿빛 몸, 팔꿈치까지 숯이 된 두 손, 눈구멍만 뚫린 놋쇠 가면,
    그을린 남빛 천 여러 겹과 어깨를 덮은 넝마 깃. 등 틀과 장대는 게임에서 붙는다(lk_frame·lk_crook)."""
    f = K.Flesh()
    f.ball("spine_03", (0, 0.03, 1.37), (0.175, 0.115, 0.15), 0.06)
    f.ball("spine_02", (0, 0.02, 1.23), (0.13, 0.085, 0.12), 0.06)
    f.ball("spine_01", (0, 0.025, 1.10), (0.10, 0.07, 0.1), 0.05)
    f.ball("pelvis", (0, 0.03, 0.98), (0.135, 0.095, 0.09), 0.05)
    f.rod("spine_03", (0, 0.075, 1.42), (0, 0.06, 1.52), 0.09, 0.075, 0.05)
    for x in (1, -1):
        f.rod(f"clavicle_{'l' if x > 0 else 'r'}", (x * 0.02, -0.045, 1.485), (x * 0.17, 0.04, 1.50), 0.015, 0.017, 0.02)
        f.ball("spine_03", (x * 0.085, -0.055, 1.40), (0.075, 0.03, 0.055), 0.03)
        f.ball("spine_03", (x * 0.12, 0.10, 1.40), (0.07, 0.03, 0.09), 0.03)
        f.rod("spine_03", (x * 0.05, 0.05, 1.54), (x * 0.17, 0.06, 1.49), 0.045, 0.035, 0.04)
        for k in range(6):                                                                   # 갈비
            z = 1.375 - 0.034 * k
            f.rod("spine_03" if k < 3 else "spine_02", (x * 0.02, -0.078 + 0.004 * k, z - 0.02), (x * (0.125 - 0.004 * k), -0.03, z), 0.009, 0.011, 0.010)
            f.rod("spine_03" if k < 3 else "spine_02", (x * (0.125 - 0.004 * k), -0.03, z), (x * (0.13 - 0.004 * k), 0.06, z + 0.03), 0.011, 0.009, 0.010)
    f.rod("neck_01", (0, 0.045, 1.50), (0, 0.02, 1.62), 0.052, 0.046, 0.03)
    b.limbs(f, 0.044, 0.07, 1.12)
    f.ball("Head", (0, 0.0, 1.70), (0.075, 0.095, 0.105), 0.03)

    def skin(p, ao):
        # 손에서 팔꿈치 위까지 숯, 그 사이 갈라진 금은 불씨 대신 재
        k = R._step(np.abs(p[:, 0]), 0.40, 0.56)[:, None]
        c = ASHEN * (1 + 0.28 * R._noise(p, 3, (9, 17, 29))[:, None])
        crack = R._step(0.10 - np.abs(R._noise(p, 9, (14, 23))), 0.0, 0.08)[:, None] * k
        c = c + (BURNT * (1 + 0.5 * R._noise(p, 4, (21, 40))[:, None]) - c) * k
        return (c + (np.array((0.20, 0.19, 0.19)) - c) * crack * 0.55) * ao[:, None] ** 1.3
    b.skin("Keeper_Skin", f, (-0.98, -0.28, -0.02), (0.98, 0.24, 1.84), 0.0135, 9500, skin, soft=0.018)

    # 두건: 머리 둘레를 감싼 두꺼운 천, 얼굴은 깊이 파이고 뒤로 늘어진다
    f = K.Flesh()
    f.ball("Head", (0, 0.015, 1.715), (0.125, 0.145, 0.145), 0.03, 6)
    f.ball("Head", (0, -0.075, 1.80), (0.085, 0.085, 0.045), 0.05, 20)
    f.ball("neck_01", (0, 0.06, 1.59), (0.15, 0.12, 0.09), 0.05)
    f.ball("spine_03", (0, 0.05, 1.525), (0.215, 0.145, 0.05), 0.06)
    f.rod("Head", (0, 0.12, 1.76), (0, 0.23, 1.62), 0.07, 0.025, 0.06)
    f.ball("Head", (0, -0.13, 1.69), (0.083, 0.12, 0.112), 0.0)
    f.cut()
    f.relief = lambda p: 0.007 * np.sin(p[..., 2] * 75 + 9 * np.abs(p[..., 0]) + 2 * np.sin(p[..., 1] * 14)) + 0.004 * R._noise(p, 6, (18, 33))

    def hood(p, ao):
        w = np.sin(p[:, 2] * 75 + 9 * np.abs(p[:, 0]) + 2 * np.sin(p[:, 1] * 14))[:, None]
        return np.array(SOOT[0]) * (0.95 + 0.4 * w) * ao[:, None] ** 1.5 * 1.15
    b.skin("Keeper_Hood", f, (-0.3, -0.22, 1.42), (0.3, 0.34, 1.94), 0.011, 2600, hood, "boss_cloth", 0.03)

    # 놋쇠 가면: 이마에서 턱까지 한 판, 가는 눈구멍 둘, 세로 숨구멍
    bm = bmesh.new()
    grid = []
    for i in range(9):
        t = i / 8
        z = 1.79 - 0.205 * t
        wide = 0.072 * (0.92 + 0.12 * math.sin(t * 3.0)) * (1 - 0.55 * max(0, t - 0.55) / 0.45)
        grid.append([bm.verts.new((wide * u, -0.108 - 0.03 * (1 - u * u) - 0.022 * math.sin(t * math.pi) + (0.012 if abs(u) == 0.5 and i in (3, 4) else 0), z)) for u in (-1, -0.75, -0.5, -0.25, 0, 0.25, 0.5, 0.75, 1)])
    for a, c in zip(grid, grid[1:]):
        for k in range(8):
            if not (grid.index(a) == 3 and k in (1, 2, 5, 6)):                  # 눈구멍
                bm.faces.new((a[k], a[k + 1], c[k + 1], c[k]))
    tube(bm, [(0, -0.165, 1.80), (0, -0.172, 1.72), (0, -0.168, 1.65), (0, -0.15, 1.59)], 0.007, 6)
    for x in (1, -1):
        tube(bm, [(x * 0.075, -0.10, 1.735), (x * 0.10, -0.02, 1.74), (x * 0.09, 0.07, 1.74)], 0.008, 6)
        for k in range(3):
            tube(bm, [(x * (0.018 + 0.014 * k), -0.163 + 0.006 * k, 1.655), (x * (0.016 + 0.012 * k), -0.155 + 0.006 * k, 1.612)], 0.0035, 4)
    b.metal("Keeper_Mask", bm, "Head", *BRASS)
    bm = bmesh.new()
    for x in (1, -1):
        r = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.017)
        for v in r["verts"]:
            v.co = Vector((x * 0.04 + v.co.x * 1.5, -0.112 + v.co.y * 0.5, 1.701 + v.co.z * 0.55))
    import beast_variants as V
    V._skinned("Keeper_Eyes", bm, ["foe_lamp_cold"], b.arm, "Head")

    # 허리에 여러 번 감은 천: 마른 허리와 치마 사이를 메우고 띠가 그 위에 걸린다
    f = K.Flesh()
    f.ball("pelvis", (0, 0.022, 1.035), (0.172, 0.140, 0.07), 0.05)
    f.ball("spine_01", (0, 0.022, 1.12), (0.155, 0.122, 0.09), 0.05)
    f.ball("spine_02", (0, 0.024, 1.21), (0.142, 0.108, 0.07), 0.05)
    sash = wrapped(f, (0.105, 0.085, 0.066))
    b.skin("Keeper_Sash", f, (-0.22, -0.18, 0.94), (0.22, 0.22, 1.30), 0.011, 1500, sash, "boss_cloth", 0.03)

    # 천: 뒤가 긴 속자락, 그 위에 옆 두 폭, 앞뒤로 내려온 좁은 띠
    b.robe("Keeper_Under", -math.pi, math.pi, 1.02, 0.08, (0.15, 0.115), (0.285, 0.265), 9, 0.018, (0.062, 0.060, 0.064), (0.17, 0.155, 0.14), 0.16, 72)
    b.robe("Keeper_Side_l", 0.55, 2.75, 1.05, 0.30, (0.165, 0.13), (0.34, 0.31), 5, 0.022, SOOT[0], SOOT[1], 0.26, 40)
    b.robe("Keeper_Side_r", -2.6, -0.45, 1.05, 0.22, (0.168, 0.133), (0.345, 0.315), 5, 0.022, SOOT[0], SOOT[1], 0.30, 40)
    b.robe("Keeper_Front", -0.30, 0.30, 1.06, 0.20, (0.175, 0.145), (0.33, 0.32), 1.2, 0.012, (0.215, 0.150, 0.085), (0.34, 0.27, 0.17), 0.10, 12)
    b.robe("Keeper_Back", 2.80, 3.48, 1.06, 0.02, (0.17, 0.14), (0.34, 0.36), 1.6, 0.014, (0.215, 0.150, 0.085), (0.34, 0.27, 0.17), 0.14, 12)

    # 어깨 넝마 깃: 목 둘레에서 바깥으로 겹겹
    items, rng = [], b.rng
    for ring, (rad, z, ln, n) in enumerate(((0.20, 1.40, 0.36, 22), (0.21, 1.515, 0.34, 30), (0.165, 1.55, 0.27, 24), (0.125, 1.585, 0.19, 18))):
        for k in range(n):
            a = math.tau * (k + 0.5 * (ring % 2)) / n + rng.uniform(-0.06, 0.06)
            x, y = math.sin(a), -math.cos(a)
            if ring == 0 and y < 0.1:                                               # 맨 아랫단은 등에만
                continue
            out = Vector((x * 0.8, y, 0.35))
            c = (x * rad * 1.12, 0.05 + y * rad * 0.62, z)
            flow = Vector((x * 0.7, y * (0.5 if y < 0 else 0.08), -0.9))           # 등이 굽어 있어 뒤쪽 깃은 몸에 붙여야 아래로 늘어진다
            s = "l" if x > 0 else "r"
            side = max(0.0, abs(x) - 0.55) / 0.45
            w = {"spine_03": 1 - 0.75 * side, f"clavicle_{s}": 0.45 * side, f"upperarm_{s}": 0.30 * side} if side > 0 else {"spine_03": 1.0}
            items.append((c, flow, out, ln * rng.uniform(0.75, 1.25), 0.085, w))
    b.strips("Keeper_Collar", items, SOOT[0], SOOT[1])
    # 위팔에 감긴 천 조각
    items = []
    for s, x in (("l", 1), ("r", -1)):
        for k in range(16):
            a, t = rng.uniform(0, math.tau), rng.uniform(0.15, 0.95)
            d = Vector((0, math.cos(a), math.sin(a)))
            items.append((Vector((x * (0.2 + 0.24 * t), 0.07, 1.46)) + d * 0.052, Vector((x * 0.9, 0, 0)) + d * 0.35, d, rng.uniform(0.10, 0.2), 0.06, {f"upperarm_{s}": 1.0}))
    b.strips("Keeper_Sleeve", items, SOOT[0], SOOT[1])

    # 허리와 가슴의 놋쇠: 등 틀을 멘 멜빵과 고리
    bm = bmesh.new()
    tube(bm, loop((0, 0.022, 1.075), 0.176, 0.143), 0.013, 6, True)
    tube(bm, loop((0, 0.022, 1.045), 0.182, 0.150), 0.010, 6, True)
    for k in range(7):                                                              # 끈 등불에서 떼어 온 덮개들
        a = math.tau * k / 7 + 0.3
        q = Vector((math.sin(a) * 0.196, 0.022 - math.cos(a) * 0.165, 1.04))
        n = 0.05 + 0.03 * (k % 3)
        tube(bm, [q, q - Vector((0, 0, n))], 0.004, 5)
        for z, rad in ((n, 0.012), (n + 0.022, 0.026)):
            tube(bm, [q - Vector((0, 0, z)), q - Vector((0, 0, z + 0.022))], rad, 8)
    b.metal("Keeper_Belt", bm, "pelvis", *BRASS)
    bm = bmesh.new()
    for x in (1, -1):
        tube(bm, [(x * 0.10, 0.17, 1.42), (x * 0.13, 0.12, 1.55), (x * 0.115, -0.02, 1.52), (x * 0.09, -0.098, 1.42), (x * 0.10, -0.085, 1.28), (x * 0.135, 0.02, 1.19)], 0.012, 6)
    tube(bm, [(0.09, -0.10, 1.40), (0, -0.112, 1.385), (-0.09, -0.10, 1.40)], 0.010, 6)
    b.metal("Keeper_Yoke", bm, {"spine_03": 0.8, "spine_02": 0.2}, *BRASS)


# ==================================================================== 묘역의 문지기

DEAD = np.array((0.150, 0.156, 0.130))                       # 오래 묻힌 살: 잿빛 녹색
SHROUD = ((0.066, 0.096, 0.088), (0.20, 0.20, 0.17))         # 무덤 흙이 밴 수의
LINEN = ((0.245, 0.212, 0.158), (0.09, 0.085, 0.07))           # 감은 베
IRON = ((0.050, 0.050, 0.052), (0.34, 0.33, 0.30))


def gatekeeper(b: Body) -> None:
    """제 무덤의 문짝을 등에 진 죽은 거인: 떡 벌어진 맨 어깨와 굵은 팔, 얼굴 자리엔 쇠창살, 팔뚝에 감긴 사슬,
    허리 아래는 흙이 밴 수의. 문짝(gk_slab)은 게임에서 붙는다."""
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.40), (0.235, 0.150, 0.155), 0.07)
    f.ball("spine_02", (0, 0.03, 1.25), (0.190, 0.140, 0.13), 0.07)
    f.ball("spine_01", (0, 0.02, 1.11), (0.175, 0.140, 0.11), 0.06)
    f.ball("pelvis", (0, 0.03, 0.98), (0.17, 0.13, 0.10), 0.05)
    f.ball("spine_03", (0, 0.13, 1.50), (0.18, 0.09, 0.09), 0.07)                                   # 짐에 눌려 솟은 등
    for x in (1, -1):
        c = f"clavicle_{'l' if x > 0 else 'r'}"
        f.ball("spine_03", (x * 0.105, -0.075, 1.405), (0.115, 0.062, 0.082), 0.025)                 # 가슴
        f.rod(c, (x * 0.05, 0.06, 1.575), (x * 0.20, 0.075, 1.53), 0.062, 0.055, 0.04)                # 등세모근
        f.ball("spine_02", (x * 0.165, 0.06, 1.33), (0.055, 0.095, 0.13), 0.04)                       # 넓은등근
        for k in range(3):                                                                           # 배와 옆구리
            f.ball("spine_02" if k < 2 else "spine_01", (x * 0.048, -0.105 + 0.006 * k, 1.285 - 0.075 * k), (0.046, 0.03, 0.036), 0.012)
            f.rod("spine_02", (x * 0.13, -0.085, 1.29 - 0.045 * k), (x * 0.185, 0.0, 1.32 - 0.045 * k), 0.016, 0.018, 0.012)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.64), 0.088, 0.072, 0.04)
    b.limbs(f, 0.080, 0.095, 1.45)
    f.ball("Head", (0, 0.0, 1.70), (0.080, 0.098, 0.105), 0.03)
    f.ball("Head", (0, -0.06, 1.645), (0.058, 0.05, 0.04), 0.03)
    f.relief = lambda p: 0.0035 * R._noise(p, 5, (16, 31)) - 0.004 * R._step(0.05 - np.abs(R._noise(p, 17, (9, 19))), 0.0, 0.05)

    def skin(p, ao):
        c = DEAD * (1 + 0.32 * R._noise(p, 3, (7, 15, 28))[:, None])
        vein = R._step(0.05 - np.abs(R._noise(p, 17, (9, 19))), 0.0, 0.05)[:, None]                   # 검게 죽은 핏줄
        c = c + (np.array((0.075, 0.085, 0.082)) - c) * vein * 0.7
        hand = R._step(np.abs(p[:, 0]), 0.52, 0.72)[:, None]                                         # 무덤을 판 손
        c = c + (np.array((0.075, 0.066, 0.052)) * (1 + 0.5 * R._noise(p, 4, (20, 39))[:, None]) - c) * hand * 0.85
        blotch = R._step(R._noise(p, 23, (5, 11)), 0.25, 0.6)[:, None]
        c = c + (np.array((0.155, 0.125, 0.125)) - c) * blotch * 0.45
        return c * ao[:, None] ** 1.35
    b.skin("Gate_Skin", f, (-0.98, -0.30, -0.02), (0.98, 0.30, 1.86), 0.0135, 11000, skin, soft=0.018)

    # 머리를 감은 베와 얼굴을 가둔 쇠창살
    f = K.Flesh()
    f.ball("Head", (0, 0.012, 1.722), (0.100, 0.118, 0.112), 0.03)
    f.ball("neck_01", (0, 0.045, 1.60), (0.105, 0.10, 0.055), 0.04)
    f.ball("Head", (0, -0.12, 1.69), (0.062, 0.07, 0.085), 0.0)
    f.cut()
    b.skin("Gate_Wrap", f, (-0.2, -0.2, 1.50), (0.2, 0.2, 1.88), 0.0095, 1500, wrapped(f, LINEN[0], 120, 10, 0.007), "boss_cloth", 0.03)
    bm = bmesh.new()
    for z, w in ((1.785, 0.084), (1.60, 0.066)):
        tube(bm, [(w * math.sin(a), -0.03 - 0.095 * math.cos(a), z) for a in (1.7 * (k / 8 - 0.5) * 2 for k in range(9))], 0.014, 6)
    for k in range(7):
        a = 1.15 * (k / 6 - 0.5) * 2
        tube(bm, [((0.084 - 0.018 * t) * math.sin(a), -0.03 - (0.098 + 0.02 * math.sin(t * math.pi)) * math.cos(a), 1.79 - 0.215 * t) for t in (0, 0.25, 0.5, 0.75, 1)], 0.0075, 5)
    tube(bm, [(0.085, -0.05, 1.70), (0, -0.152, 1.695), (-0.085, -0.05, 1.70)], 0.0085, 5)
    tube(bm, loop((0, 0.035, 1.555), 0.135, 0.125, 0.03), 0.026, 8, True)                              # 쇠 목테
    b.metal("Gate_Grille", bm, "Head", *IRON)
    bm = bmesh.new()
    for x in (1, -1):
        r = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.021)
        for v in r["verts"]:
            v.co = Vector((x * 0.034 + v.co.x * 1.2, -0.098 + v.co.y * 0.5, 1.715 + v.co.z * 0.7))
    import beast_variants as V
    V._skinned("Gate_Eyes", bm, ["foe_glow_gk"], b.arm, "Head")

    # 왼 어깨: 무덤에서 뜯어 온 쇠판 석 장 / 오른 어깨: 베를 감았다
    bm = bmesh.new()
    for k in range(3):
        cx, r = 0.215 + 0.062 * k, 0.140 - 0.014 * k
        grid = [[bm.verts.new((cx + 0.085 * v + 0.02 * math.cos(a), 0.07 - math.sin(a) * (r + 0.02 * v), 1.468 + math.cos(a) * (r - 0.02 * v))) for a in (2.5 * (m / 10 - 0.5) for m in range(11))] for v in (0, 0.5, 1)]
        for p, q in zip(grid, grid[1:]):
            for m in range(10):
                bm.faces.new((p[m], q[m], q[m + 1], p[m + 1]))
        tube(bm, [v.co.copy() for v in grid[2]], 0.010, 5)
    for a in (-0.8, 0.0, 0.8):
        r = bmesh.ops.create_uvsphere(bm, u_segments=7, v_segments=4, radius=0.017)
        for v in r["verts"]:
            v.co = v.co + Vector((0.245, 0.07 - math.sin(a) * 0.148, 1.468 + math.cos(a) * 0.148))
    b.metal("Gate_Pauldron", bm, {"clavicle_l": 0.45, "upperarm_l": 0.55}, *IRON)

    # 사슬: 두 팔뚝에 감기고 손목 쇠고랑에서 늘어지고, 가슴을 X자로 가로질러 등의 문짝을 묶는다
    for s, x in (("l", 1), ("r", -1)):
        bm = bmesh.new()
        chain(bm, around((x * 0.47, 0.07, 1.46), (x * 0.625, 0.07, 1.46), 0.083, 2.5, 60), 0.052, 0.0095)
        tube(bm, around((x * 0.655, 0.07, 1.46), (x * 0.6551, 0.07, 1.46), 0.062, 1.0, 17)[:-1], 0.017, 6, True)
        tube(bm, around((x * 0.455, 0.07, 1.46), (x * 0.4551, 0.07, 1.46), 0.078, 1.0, 17)[:-1], 0.012, 6, True)
        b.metal(f"Gate_Chain_{s}", bm, f"lowerarm_{s}", *IRON)
    bm = bmesh.new()
    for x in (1, -1):
        chain(bm, [(x * 0.19, 0.15, 1.52), (x * 0.165, 0.03, 1.595), (x * 0.13, -0.11, 1.50), (x * 0.05, -0.155, 1.38), (0, -0.155, 1.325), (-x * 0.09, -0.138, 1.25), (-x * 0.17, -0.07, 1.17), (-x * 0.205, 0.04, 1.13), (-x * 0.15, 0.16, 1.14)], 0.058, 0.0105)
    tube(bm, loop((0, 0, 0), 0.05, 0.05), 0.013, 6, True)
    for v in bm.verts[-28 * 6:]:
        v.co = Vector((v.co.x, -0.165 + v.co.z, 1.325 + v.co.y))
    b.metal("Gate_Harness", bm, {"spine_03": 0.55, "spine_02": 0.45}, *IRON)

    # 허리를 감은 베와 수의
    f = K.Flesh()
    f.ball("pelvis", (0, 0.022, 1.02), (0.205, 0.165, 0.075), 0.05)
    f.ball("spine_01", (0, 0.022, 1.10), (0.192, 0.158, 0.07), 0.05)
    b.skin("Gate_Sash", f, (-0.27, -0.22, 0.92), (0.27, 0.26, 1.20), 0.012, 1500, wrapped(f, LINEN[0], 90, 14), "boss_cloth", 0.03)
    # 수의는 왼 허리에만 길게 남고 오른 다리는 드러난다: 땅까지 닿는 고른 치마는 오르엔·드랄과 멀리서 같아 보였다(g1.3.564)
    b.robe("Gate_Under", -math.pi, math.pi, 1.0, 0.56, (0.18, 0.145), (0.245, 0.215), 8, 0.016, (0.052, 0.060, 0.056), SHROUD[1], 0.22, 72)
    b.robe("Gate_Side_l", 0.75, 2.75, 1.03, 0.16, (0.20, 0.165), (0.335, 0.315), 3.6, 0.024, SHROUD[0], SHROUD[1], 0.36, 36)
    b.robe("Gate_Side_r", -2.65, -0.62, 1.03, 0.66, (0.203, 0.168), (0.285, 0.250), 4.0, 0.020, SHROUD[0], SHROUD[1], 0.24, 36)
    for s, x in (("l", 1), ("r", -1)):                                                                # 정강이를 감은 베와 발목 쇠고랑
        f = K.Flesh()
        f.rod(f"calf_{s}", (x * 0.092, 0.045, 0.52), (x * 0.092, 0.085, 0.13), 0.088, 0.070, 0.02)
        ring = lambda p: p[..., 2] * 88 + 10 * p[..., 1]   # noqa: E731
        f.relief = lambda p: 0.007 * np.abs(np.sin(ring(p)))
        b.skin(f"Gate_Shin_{s}", f, (min(x * 0.22, x * -0.03), -0.09, 0.08), (max(x * 0.22, x * -0.03), 0.21, 0.60), 0.010, 900,
               lambda p, ao: np.array(LINEN[0]) * (0.35 + 0.85 * np.abs(np.sin(ring(p)))[:, None]) * (1 + 0.3 * R._noise(p, 2, (8, 15))[:, None]), "boss_cloth", 0.02)
        bm = bmesh.new()
        tube(bm, loop((x * 0.092, 0.085, 0.125), 0.094, 0.094), 0.022, 7, True)
        tube(bm, loop((x * 0.092, 0.085, 0.170), 0.090, 0.090), 0.010, 5, True)
        b.metal(f"Gate_Ankle_{s}", bm, f"calf_{s}", *IRON)
    for k, (a, w, z) in enumerate(((0.10, 0.15, 0.30), (-0.34, 0.10, 0.58), (0.52, 0.11, 0.46), (1.9, 0.13, 0.34), (-1.6, 0.11, 0.60), (3.0, 0.16, 0.26))):   # 풀려 늘어진 베 끝
        b.robe(f"Gate_Linen_{k}", a - w, a + w, 1.045, z, (0.212, 0.178), (0.345, 0.325), 0.8, 0.012, LINEN[0], LINEN[1], 0.16, 8, 10)
    f = K.Flesh()                                                                                     # 오른 위팔을 감은 베
    f.rod("upperarm_r", (-0.225, 0.07, 1.46), (-0.40, 0.07, 1.46), 0.104, 0.082, 0.03)
    lay = lambda p: p[..., 0] * 115 + 13 * (p[..., 2] - 1.46) * np.sign(p[..., 1] - 0.07)   # noqa: E731
    f.relief = lambda p: 0.008 * np.abs(np.sin(lay(p)))
    b.skin("Gate_Bind", f, (-0.52, -0.08, 1.30), (-0.10, 0.22, 1.62), 0.010, 1100,
           lambda p, ao: np.array(LINEN[0]) * (0.4 + 0.95 * np.abs(np.sin(lay(p)))[:, None]) * (1 + 0.3 * R._noise(p, 2, (8, 15))[:, None]), "boss_cloth", 0.03)
    items, rng = [], b.rng
    for k in range(5):                                                                                # 풀린 끝
        items.append((Vector((-0.25 - 0.035 * k, 0.03 + 0.02 * k, 1.375)), Vector((-0.55, 0.1, -0.5)), Vector((0, -0.4, -1)), rng.uniform(0.16, 0.30), 0.035, {"upperarm_r": 1.0}))
    b.strips("Gate_Ends", items, LINEN[0], LINEN[1])

    # 허리 사슬과 열쇠 꾸러미
    bm = bmesh.new()
    ring = loop((0, 0.022, 1.045), 0.222, 0.186, 0.02)
    chain(bm, ring + ring[:1], 0.066, 0.012)
    tube(bm, [Vector((0.12, -0.17, 0.945)) + Vector((math.sin(m) * 0.055, 0.0, math.cos(m) * 0.055)) for m in (math.tau * j / 16 for j in range(16))], 0.009, 6, True)
    for k in range(5):
        a = 2.2 + 0.45 * k
        q = Vector((0.12 + math.sin(a) * 0.055, -0.175 - 0.006 * (k % 2), 0.945 + math.cos(a) * 0.055))
        e = q + Vector((math.sin(a) * 0.05, 0, -0.10 - 0.02 * (k % 3)))
        tube(bm, [q, e], 0.0075, 5)
        tube(bm, [e, e + Vector((0.028, 0, 0.004))], 0.008, 4)
    b.metal("Gate_Belt", bm, "pelvis", *IRON)


# ==================================================================== 갱도의 감독관 모르크

HIDE = np.array((0.205, 0.135, 0.100))                       # 볕을 못 본 채 광석 먼지에 절은 살
SMOCK = ((0.105, 0.066, 0.040), (0.28, 0.19, 0.115))         # 기름 먹은 가죽 앞치마
TROUSER = np.array((0.062, 0.058, 0.060))
BRONZE = ((0.115, 0.075, 0.040), (0.50, 0.36, 0.19))


def shards(b: Body, name: str, items: list, mat: str, bone: str) -> None:
    """살을 뚫고 나온 결정: items = (밑동, 방향, 길이, 굵기)."""
    import beast_variants as V
    import boss_kit as BK
    bm = bmesh.new()
    for base, d, ln, r in items:
        BK._shard(bm, base, ln, r, d, b.rng, 0)
    V._skinned(name, bm, [mat], b.arm, bone)


def morc(b: Body) -> None:
    """광석에 먹힌 감독관: 통나무 같은 팔과 처진 배, 왼 어깨와 등을 뚫고 나온 호박빛 광석, 가죽 앞치마와 쇠 장화.
    곡괭이와 투구는 게임에서 붙는다(mr_pick·mr_helm)."""
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.40), (0.225, 0.155, 0.15), 0.07)
    f.ball("spine_02", (0, 0.01, 1.24), (0.205, 0.170, 0.14), 0.07)
    f.ball("spine_01", (0, -0.035, 1.10), (0.215, 0.200, 0.135), 0.07)                               # 처진 배
    f.ball("pelvis", (0, 0.03, 0.97), (0.185, 0.150, 0.10), 0.06)
    f.ball("spine_03", (0, 0.14, 1.49), (0.17, 0.085, 0.10), 0.07)
    f.ball("spine_03", (0.13, 0.11, 1.53), (0.11, 0.10, 0.075), 0.06)                                 # 광석이 밀어 올린 왼 등
    for x in (1, -1):
        c = f"clavicle_{'l' if x > 0 else 'r'}"
        f.ball("spine_03", (x * 0.105, -0.085, 1.385), (0.118, 0.070, 0.082), 0.03)
        f.rod(c, (x * 0.05, 0.06, 1.575), (x * 0.20, 0.075, 1.525), 0.070, 0.062, 0.04)
        f.ball("spine_02", (x * 0.175, 0.06, 1.31), (0.06, 0.10, 0.14), 0.05)
        s = "l" if x > 0 else "r"
        f.rod(f"thigh_{s}", (x * 0.10, 0.03, 0.93), (x * 0.095, 0.03, 0.55), 0.120, 0.095, 0.05)       # 헐렁한 바지
        f.ball(f"calf_{s}", (x * 0.092, 0.05, 0.47), (0.088, 0.092, 0.085), 0.04)
        f.rod(f"calf_{s}", (x * 0.092, 0.075, 0.38), (x * 0.09, 0.095, 0.08), 0.082, 0.066, 0.02)      # 장화 목
        f.rod(f"foot_{s}", (x * 0.09, 0.10, 0.06), (x * 0.092, -0.05, 0.05), 0.062, 0.058, 0.02)
        f.ball(f"ball_{s}", (x * 0.092, -0.115, 0.042), (0.066, 0.078, 0.045), 0.02)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.015, 1.65), 0.098, 0.086, 0.04)
    b.limbs(f, 0.088, 0.08, 1.4)
    f.ball("Head", (0, 0.005, 1.71), (0.086, 0.100, 0.105), 0.03)
    f.ball("Head", (0, -0.055, 1.635), (0.072, 0.060, 0.045), 0.03)                                   # 턱
    f.ball("Head", (0, -0.112, 1.69), (0.018, 0.026, 0.028), 0.012)                                   # 뭉툭한 코
    f.rod("Head", (-0.055, -0.085, 1.735), (0.055, -0.085, 1.735), 0.020, 0.020, 0.015)               # 눈두덩
    for x in (1, -1):
        f.ball("Head", (x * 0.034, -0.103, 1.708), (0.019, 0.016, 0.012), 0.0)
        f.cut()
    fold = lambda p: np.sin(p[..., 2] * 62 + 6 * np.sin(p[..., 0] * 22) + 4 * np.sin(p[..., 1] * 17))   # noqa: E731
    f.relief = lambda p: 0.003 * R._noise(p, 5, (16, 31)) + 0.005 * fold(p) * R._step(p[..., 2], 0.36, 0.42) * (1 - R._step(p[..., 2], 0.92, 0.98))

    def skin(p, ao):
        c = HIDE * (1 + 0.30 * R._noise(p, 3, (7, 15, 28))[:, None])
        soot = R._step(R._noise(p, 23, (4, 9)), 0.0, 0.5)[:, None]
        c = c + (np.array((0.060, 0.050, 0.046)) - c) * soot * 0.55
        d = np.linalg.norm(p - np.array((0.17, 0.09, 1.50)), axis=1)                                  # 광석 둘레의 달아오른 살
        rot = R._step(0.30 - d, 0.0, 0.22)[:, None]
        c = c + (np.array((0.115, 0.045, 0.030)) - c) * rot
        vein = (R._step(0.055 - np.abs(R._noise(p, 17, (11, 21))), 0.0, 0.05) * R._step(0.46 - d, 0.0, 0.3))[:, None]
        c = c + (np.array((0.95, 0.40, 0.09)) - c) * vein
        hand = R._step(np.abs(p[:, 0]), 0.58, 0.72)[:, None]
        c = c + (np.array((0.052, 0.045, 0.042)) - c) * hand * 0.8
        leg = (1 - R._step(p[:, 2], 0.985, 1.01))[:, None] * (np.abs(p[:, 0]) < 0.4)[:, None]
        c = c + (TROUSER * (0.75 + 0.45 * fold(p)[:, None]) - c) * leg
        boot = (1 - R._step(p[:, 2], 0.355, 0.375))[:, None]
        c = c + (np.array((0.085, 0.052, 0.032)) * (1 + 0.35 * R._noise(p, 4, (20, 39))[:, None]) - c) * boot
        return c * ao[:, None] ** 1.35
    b.skin("Morc_Skin", f, (-0.98, -0.32, -0.02), (0.98, 0.32, 1.86), 0.0135, 12500, skin, soft=0.018)
    bm = bmesh.new()
    for x in (1, -1):
        r = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.013)
        for v in r["verts"]:
            v.co = Vector((x * 0.034 + v.co.x * 1.2, -0.094 + v.co.y * 0.6, 1.708 + v.co.z * 0.7))
    import beast_variants as V
    V._skinned("Morc_Eyes", bm, ["crystal_light"], b.arm, "Head")

    # 광석: 왼 어깨에서 등으로 한 무더기, 팔에 잔가지
    rng = b.rng
    items = [((0.15, 0.17, 1.50), (0.25, 0.75, 1.0), 0.46, 0.066), ((0.07, 0.19, 1.47), (-0.10, 0.9, 0.8), 0.34, 0.052), ((0.20, 0.13, 1.51), (0.65, 0.45, 1.0), 0.36, 0.054),
             ((0.13, 0.20, 1.40), (0.30, 1.0, 0.25), 0.26, 0.046), ((-0.03, 0.19, 1.44), (-0.45, 0.9, 0.6), 0.20, 0.036)]
    for _ in range(9):
        a = rng.uniform(0, math.tau)
        items.append(((0.13 + 0.10 * math.cos(a), 0.16 + 0.02 * math.sin(a * 2), 1.47 + 0.07 * math.sin(a)), (math.cos(a) * 0.8, 0.8, 0.5 + math.sin(a) * 0.6), rng.uniform(0.08, 0.17), rng.uniform(0.018, 0.032)))
    shards(b, "Morc_Ore", items, "crystal_light", "spine_03")
    items = []
    for k in range(9):
        a, x = rng.uniform(-0.6, 1.9), 0.20 + 0.026 * k
        d = Vector((0.25, math.sin(a) * 0.9, math.cos(a)))
        items.append((Vector((x, 0.07, 1.46)) + Vector((0, d.y, d.z)) * 0.065, d, rng.uniform(0.09, 0.22) * (1.15 - 0.07 * k), rng.uniform(0.020, 0.036)))
    shards(b, "Morc_OreArm", items, "crystal_light", "upperarm_l")

    # 가죽 앞치마: 가슴받이 + 앞뒤 자락, 무릎까지
    rows, ws, cs = [], [], []
    for i in range(12):
        v = i / 11
        z, half = 1.42 - 0.40 * v, 0.098 + 0.10 * v ** 1.2
        y = -0.172 - 0.075 * math.sin(min(1, v * 1.15) * 2.6)
        rows.append([(half * u, y + 0.105 * (u * u) * (0.5 + v), z - 0.02 * (1 - u * u)) for u in (k / 8 - 1 for k in range(17))])
        ws.append([{"spine_03": max(0.0, 1 - v * 2), "spine_02": 1 - abs(v * 2 - 1), "spine_01": max(0.0, v * 2 - 1)}] * 17)
        cs.append([np.array(SMOCK[0]) * (0.8 + 0.5 * rng.random()) if 1 < k < 15 and i > 0 else np.array(SMOCK[1]) for k in range(17)])
    b.cloth("Morc_Bib", rows, [[{q: w for q, w in d.items() if w > 0.01} for d in r] for r in ws], cs, thick=0.012)
    b.robe("Morc_Apron", -0.85, 0.85, 1.04, 0.44, (0.222, 0.235), (0.29, 0.30), 1.6, 0.014, SMOCK[0], SMOCK[1], 0.10, 26, 12)
    b.robe("Morc_Back", 2.35, 3.95, 1.04, 0.50, (0.215, 0.165), (0.28, 0.26), 1.4, 0.014, SMOCK[0], SMOCK[1], 0.16, 22, 12)
    for x in (1, -1):
        b.robe(f"Morc_Flap_{x}", x * 1.58 - 0.55, x * 1.58 + 0.55, 1.04, 0.66, (0.222, 0.19), (0.275, 0.25), 1.2, 0.012, (0.050, 0.048, 0.052), (0.14, 0.125, 0.11), 0.14, 12, 9)

    # 쇠: 멜빵 버클, 허리띠와 연장, 오른 어깨 덮개, 손목띠, 장화 덧쇠
    bm = bmesh.new()
    tube(bm, loop((0, 0.0, 1.045), 0.232, 0.222, -0.02), 0.022, 7, True)
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]:
        v.co = Vector((v.co.x * 0.11, -0.236 + v.co.y * 0.03, 1.062 + v.co.z * 0.085))
    for k, a in enumerate((-1.25, -0.95, 1.0, 1.35, 1.7)):                                            # 띠에 찬 정과 화약 심지통
        q = Vector((math.sin(a) * 0.255, -math.cos(a) * 0.24, 1.04))
        tube(bm, [q, q - Vector((0, 0, 0.13 + 0.03 * (k % 2)))], 0.021 if k % 2 else 0.013, 7)
    b.metal("Morc_Belt", bm, "pelvis", *BRONZE)
    bm = bmesh.new()
    for x in (1, -1):
        tube(bm, [(x * 0.085, -0.175, 1.40), (x * 0.115, -0.12, 1.50), (x * 0.12, 0.03, 1.605), (x * 0.10, 0.19, 1.555), (x * 0.03, 0.245, 1.45), (-x * 0.04, 0.225, 1.34), (-x * 0.11, 0.195, 1.20), (-x * 0.15, 0.19, 1.05)], 0.016, 6)
        r = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.026)
        for v in r["verts"]:
            v.co = v.co + Vector((x * 0.085, -0.180, 1.40))
    b.metal("Morc_Straps", bm, {"spine_03": 0.75, "spine_02": 0.25}, (0.060, 0.038, 0.024), (0.30, 0.21, 0.12))
    bm = bmesh.new()
    for k in range(3):
        cx, rad = 0.205 + 0.066 * k, 0.150 - 0.013 * k
        grid = [[bm.verts.new((-(cx + 0.09 * v + 0.02 * math.cos(a)), 0.07 - math.sin(a) * (rad + 0.02 * v), 1.468 + math.cos(a) * (rad - 0.02 * v))) for a in (2.4 * (m / 10 - 0.5) for m in range(11))] for v in (0, 0.5, 1)]
        for p, q in zip(grid, grid[1:]):
            for m in range(10):
                bm.faces.new((p[m], p[m + 1], q[m + 1], q[m]))
        tube(bm, [v.co.copy() for v in grid[2]], 0.011, 5)
    b.metal("Morc_Pauldron", bm, {"clavicle_r": 0.45, "upperarm_r": 0.55}, *BRONZE)
    for s, x in (("l", 1), ("r", -1)):
        bm = bmesh.new()
        for u, rad in ((0.53, 0.082), (0.575, 0.077), (0.62, 0.070), (0.66, 0.062)):
            tube(bm, around((x * u, 0.07, 1.46), (x * (u + 0.0001), 0.07, 1.46), rad, 1.0, 17)[:-1], 0.019, 6, True)
        b.metal(f"Morc_Cuff_{s}", bm, f"lowerarm_{s}", *BRONZE)
        bm = bmesh.new()
        for z, rad in ((0.36, 0.098), (0.24, 0.090), (0.12, 0.080)):
            tube(bm, loop((x * 0.092, 0.078 + (0.36 - z) * 0.05, z), rad, rad, 0.0, 16), 0.013, 6, True)
        b.metal(f"Morc_Boot_{s}", bm, f"calf_{s}", *BRONZE)
        bm = bmesh.new()
        r = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=1.0)
        for v in r["verts"]:
            v.co = Vector((x * 0.092 + v.co.x * 0.072, -0.135 + v.co.y * 0.070, 0.045 + max(-0.4, v.co.z) * 0.052))
        b.metal(f"Morc_Toe_{s}", bm, f"ball_{s}", *BRONZE)


BODIES = {"lampkeeper": lampkeeper, "gatekeeper": gatekeeper, "morc": morc}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[1:])
    for n in (a.only.split(",") if a.only else BODIES):
        path = os.path.join(a.chars, f"foe_{n}.glb")
        b = Body(path)
        BODIES[n](b)
        b.write(path)


if __name__ == "__main__":
    main()
