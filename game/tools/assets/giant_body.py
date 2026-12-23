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
        for i in range(SKIRT):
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
    lay = lambda p: p[..., 2] * 105 + 16 * p[..., 0] * np.sign(p[..., 1]) + 1.4 * np.sin(p[..., 0] * 11)
    f.relief = lambda p: 0.006 * np.abs(np.sin(lay(p))) + 0.003 * R._noise(p, 8, (22, 41))

    def sash(p, ao):
        w = np.abs(np.sin(lay(p)))[:, None]
        return np.array((0.105, 0.085, 0.066)) * (0.45 + 0.9 * w) * (1 + 0.2 * R._noise(p, 2, (8, 15))[:, None]) * ao[:, None] ** 1.4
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


BODIES = {"lampkeeper": lampkeeper}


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
