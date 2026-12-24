"""각진 판과 돌로 짓는 보스(g1.3.476): 공방의 파수 거상 · 교대 없는 문지기 드랄.

거상 = 각진 돌덩이를 합금 관절로 이은 고대 기계. 뼈대는 foe_colossus.glb 그대로, 겉만 새로 짓는다.

전에는 매끈한 타원을 이어 붙여 게임 카메라에서 검은 풍선으로 보였다. 지금은
  돌 = 모를 깎은 덩이(면마다 밝기가 다르고 모서리가 닳아 밝다, 큰 면에는 파인 판) · 덩이 사이 틈으로 금빛이 샌다
  합금 = 관절 축과 목테 · 등 = 곧게 선 해 고리(몸이 굽어도 게임 카메라에서 둥글게 보이게 뒤로 젖혔다)

  /tmp/ve/bin/python -I stone_giant.py --chars ../../assets/characters
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (bmesh·mathutils보다 먼저)
import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beast_kit as K  # noqa: E402
import giant_body as G  # noqa: E402
import hero_assemble as H  # noqa: E402
import mh_foes as F  # noqa: E402

STONE = np.array((0.235, 0.225, 0.200))      # 볕에 바랜 석회 돌
SLATE = np.array((0.070, 0.074, 0.084))      # 안쪽 덩이
GOLD, ALLOY = "foe_glow_gold", "boss_iron"


class Masonry:
    """돌덩이를 모아 한 메시로. 덩이마다 뼈 하나를 따른다."""

    def __init__(self, b: G.Body):
        self.b, self.v, self.f, self.w, self.c = b, [], [], [], []

    def block(self, bone: str, secs: list, u, v, chamfer: float = 0.28, bevel: float = 0.007, col=STONE, panel: float = 0.0) -> None:
        """secs = [(가운데, 반폭 u, 반폭 v)…]를 잇는 팔각 기둥. panel > 0이면 큰 면을 그 깊이만큼 판다."""
        bm = bmesh.new()
        u, v = Vector(u).normalized(), Vector(v).normalized()
        rows = []
        for c, hu, hv in secs:
            k = chamfer * min(hu, hv)
            rows.append([bm.verts.new(Vector(c) + u * a + v * d) for a, d in ((hu, hv - k), (hu - k, hv), (-hu + k, hv), (-hu, hv - k), (-hu, -hv + k), (-hu + k, -hv), (hu - k, -hv), (hu, -hv + k))])
        for a, d in zip(rows, rows[1:]):
            for i in range(8):
                bm.faces.new((a[i], a[(i + 1) % 8], d[(i + 1) % 8], d[i]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for q in bm.faces:
            q.material_index = 0
        if bevel > 0:
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.35]
            got = bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=1, affect="EDGES", profile=0.5)
            for q in got["faces"]:
                q.material_index = 1
        if panel > 0:
            big = [q for q in bm.faces if q.material_index == 0 and q.calc_area() > 0.008]
            for q in big:
                size = math.sqrt(q.calc_area())
                bmesh.ops.inset_individual(bm, faces=[q], thickness=size * 0.13, depth=0)
                got = bmesh.ops.inset_individual(bm, faces=[q], thickness=0.006, depth=-panel)
                for e in got["faces"]:
                    e.material_index = 2
                q.material_index = 3
        rng = self.b.rng
        tone = rng.uniform(0.82, 1.14)
        for q in bm.faces:
            q.normal_update()
            k = {0: 1.0, 1: 1.22, 2: 0.38, 3: 0.80}[q.material_index] * tone * rng.uniform(0.93, 1.07)
            k *= 0.72 + 0.28 * max(-0.6, q.normal.z)
            n = len(self.v)
            self.v += [x.co.copy() for x in q.verts]
            self.f.append(list(range(n, n + len(q.verts))))
            self.w += [{bone: 1.0}] * len(q.verts)
            self.c += [np.array(col) * k * rng.uniform(0.9, 1.1) for _ in q.verts]
        bm.free()

    def done(self, name: str, mat: str) -> None:
        bm = bmesh.new()
        vs = [bm.verts.new(c) for c in self.v]
        for f in self.f:
            bm.faces.new([vs[i] for i in f])
        bm.verts.index_update()
        o = H._new_object(name, bm, [mat], self.b.arm)
        for p in o.data.polygons:
            p.use_smooth = False
        K._paint(o, np.clip(self.c, 0.002, 1))
        if self.b.arm:
            H._skin(o, self.b.arm, self.w)
        F._box_uv(o, 1.1)
        if mat in GROOVES:
            _groove_uv(o)


GROOVES = ("foe_glow_gold", "foe_glow_drall", "relay_glow")   # 셰이더 rune_groove가 홈의 깊이를 셈하는 면


def _groove_uv(o) -> None:
    """면마다 UV = 면 안의 자리(0~1), 둘째 UV = (반폭, 반높이) m. 여덟모 끝면은 둥근 홈이라 (1 + 반지름, 0)."""
    me = o.data
    second = me.uv_layers.new(name="groove").data
    first = me.uv_layers[0].data
    for q in me.polygons:
        pts = [me.vertices[i].co for i in q.vertices]
        mid = sum(pts, Vector()) / len(pts)
        edges = [pts[(i + 1) % len(pts)] - pts[i] for i in range(len(pts))]
        u = max(edges, key=lambda e: e.length).normalized()
        v = q.normal.cross(u).normalized()
        at = [((c - mid).dot(u), (c - mid).dot(v)) for c in pts]
        hu, hv = (max(max(abs(a[k]) for a in at), 1e-5) for k in (0, 1))
        disc = len(pts) == 8 and max(hu, hv) < 1.4 * min(hu, hv)
        if disc:
            hu = hv = max(c.length for c in (x - mid for x in pts))
        for li, a in zip(q.loop_indices, at):
            first[li].uv = (a[0] / hu * 0.5 + 0.5, a[1] / hv * 0.5 + 0.5)
            second[li].uv = (1.0 + hu, 0.0) if disc else (hu, hv)


X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def colossus(b: G.Body) -> None:
    st, iron, gold = Masonry(b), Masonry(b), Masonry(b)

    def rod(kit, bone, a, c, r0, r1, col, seg=1):
        d = (Vector(c) - Vector(a)).normalized()
        u = d.cross(Vector((0.2, 0.3, 1)) if abs(d.z) < 0.9 else X).normalized()
        kit.block(bone, [(a, r0, r0), (c, r1, r1)], u, d.cross(u), 0.58, 0.0 if kit is gold else 0.004, col)

    ALY, GLD = (0.085, 0.075, 0.060), (1, 1, 1)
    # 골반과 허리: 돌 받침, 앞뒤로 드리운 긴 판, 허리는 합금 축
    st.block("pelvis", [((0, 0.03, 0.885), 0.115, 0.095), ((0, 0.03, 0.97), 0.205, 0.145), ((0, 0.03, 1.045), 0.185, 0.130)], X, Y, panel=0.008)
    for y, ln in ((-0.155, 0.40), (0.20, 0.46)):
        st.block("pelvis", [((0, y, 1.0), 0.085, 0.030), ((0, y * 1.12, 0.86), 0.105, 0.032), ((0, y * 1.22, 1.0 - ln), 0.040, 0.018)], X, Y, panel=0.007)
        gold.block("pelvis", [((0, y * 1.02 + (0.034 if y > 0 else -0.034), 0.95), 0.007, 0.004), ((0, y * 1.2 + (0.028 if y > 0 else -0.028), 0.70), 0.004, 0.004)], X, Y, bevel=0)
    rod(iron, "spine_01", (0, 0.02, 1.02), (0, 0.0, 1.20), 0.105, 0.095, ALY)
    for z in (1.075, 1.135):
        gold.block("spine_01", [((0, 0.012, z - 0.007), 0.118, 0.112), ((0, 0.012, z + 0.007), 0.118, 0.112)], X, Y, 0.55, 0)
    st.block("spine_02", [((0, 0.0, 1.165), 0.130, 0.105), ((0, 0.0, 1.215), 0.190, 0.145), ((0, 0.0, 1.285), 0.215, 0.160)], X, Y, panel=0.007)
    # 가슴: 가운데가 갈라져 핵이 드러난 두 덩이 + 등판 + 어깨 들보
    st.block("spine_03", [((0, 0.05, 1.30), 0.185, 0.115), ((0, 0.05, 1.42), 0.250, 0.150), ((0, 0.05, 1.55), 0.215, 0.120)], X, Y, col=SLATE)
    for x in (1, -1):
        st.block("spine_03", [((x * 0.150, -0.07, 1.300), 0.080, 0.090), ((x * 0.185, -0.085, 1.42), 0.125, 0.115), ((x * 0.180, -0.03, 1.555), 0.110, 0.105)], X, Y, 0.34, 0.012, panel=0.010)
        st.block("spine_03", [((x * 0.135, 0.17, 1.27), 0.090, 0.055), ((x * 0.165, 0.205, 1.42), 0.135, 0.075), ((x * 0.140, 0.165, 1.58), 0.110, 0.060)], X, Y, 0.34, 0.012, panel=0.010)
        # 가슴에서 어깨로 뻗는 금 홈
        gold.block("spine_03", [((x * 0.075, -0.196, 1.40), 0.006, 0.006), ((x * 0.215, -0.198, 1.475), 0.005, 0.005)], Z, Y, bevel=0)
        gold.block("spine_03", [((x * 0.075, -0.196, 1.385), 0.006, 0.006), ((x * 0.205, -0.190, 1.335), 0.005, 0.005)], Z, Y, bevel=0)
        # 들보와 솟은 굴뚝
        st.block("spine_03", [((x * 0.10, 0.07, 1.565), 0.055, 0.085), ((x * 0.25, 0.08, 1.585), 0.050, 0.100)], Z, Y, panel=0.006)
        rod(iron, "spine_03", (x * 0.13, 0.20, 1.54), (x * 0.155, 0.31, 1.76), 0.045, 0.038, ALY)
        gold.block("spine_03", [((x * 0.1555, 0.312, 1.762), 0.026, 0.026), ((x * 0.156, 0.314, 1.768), 0.026, 0.026)], X, Y, 0.55, 0)
    # 핵: 합금 테와 여섯모 빛
    iron.block("spine_03", [((0, -0.135, 1.40), 0.092, 0.092), ((0, -0.195, 1.40), 0.075, 0.075)], X, Z, 0.58, 0.006, ALY)
    gold.block("spine_03", [((0, -0.190, 1.40), 0.054, 0.054), ((0, -0.206, 1.40), 0.042, 0.042)], X, Z, 0.58, 0)
    # 머리: 어깨 사이에 묻힌 쐐기, 얼굴은 세로로 갈라진 빛 한 줄과 좌우 눈금
    rod(iron, "neck_01", (0, 0.045, 1.52), (0, 0.02, 1.64), 0.085, 0.070, ALY)
    st.block("Head", [((0, 0.0, 1.615), 0.062, 0.070), ((0, 0.0, 1.70), 0.092, 0.105), ((0, 0.03, 1.80), 0.078, 0.095), ((0, 0.075, 1.865), 0.040, 0.050)], X, Y, 0.42, 0.007)
    for x in (1, -1):
        st.block("Head", [((x * 0.052, -0.088, 1.605), 0.030, 0.030), ((x * 0.058, -0.112, 1.70), 0.044, 0.030), ((x * 0.050, -0.075, 1.80), 0.038, 0.030)], X, Y, 0.3, 0.005)
        gold.block("Head", [((x * 0.030, -0.146, 1.722), 0.008, 0.004), ((x * 0.086, -0.128, 1.738), 0.006, 0.004)], Z, Y, bevel=0)
        st.block("Head", [((x * 0.085, 0.03, 1.72), 0.055, 0.024), ((x * 0.150, 0.09, 1.86), 0.012, 0.008)], Y, X, 0.3, 0.004)
    gold.block("Head", [((0, -0.112, 1.62), 0.006, 0.010), ((0, -0.128, 1.70), 0.009, 0.010), ((0, -0.095, 1.80), 0.006, 0.010)], X, Y, bevel=0)

    for s, x in (("l", 1), ("r", -1)):
        q = lambda a, y, z: (x * a, y, z)   # noqa: E731
        up, lo, hd = f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}"
        # 어깨: 겹친 두 판이 지붕처럼 덮는다
        rod(iron, up, q(0.17, 0.07, 1.46), q(0.45, 0.07, 1.46), 0.080, 0.062, ALY)
        st.block(f"clavicle_{s}", [(q(0.175, 0.07, 1.545), 0.150, 0.060), (q(0.29, 0.07, 1.565), 0.190, 0.080), (q(0.365, 0.07, 1.515), 0.165, 0.055)], Y, Z, 0.4, 0.013, panel=0.011)
        st.block(up, [(q(0.235, 0.07, 1.485), 0.135, 0.075), (q(0.33, 0.07, 1.475), 0.150, 0.095), (q(0.405, 0.07, 1.455), 0.115, 0.070)], Y, Z, 0.4, 0.010, panel=0.008)
        gold.block(f"clavicle_{s}", [(q(0.300, -0.118, 1.560), 0.034, 0.004), (q(0.300, -0.124, 1.560), 0.034, 0.004)], X, Z, bevel=0)
        # 팔뚝: 손 쪽으로 커지는 돌 망치 세 덩이, 틈마다 금빛
        rod(iron, lo, q(0.43, 0.07, 1.46), q(0.70, 0.07, 1.46), 0.072, 0.080, ALY)
        for a, c, r0, r1 in ((0.455, 0.520, 0.092, 0.112), (0.538, 0.612, 0.118, 0.140), (0.630, 0.725, 0.146, 0.162)):
            st.block(lo, [(q(a, 0.07, 1.46), r0, r0 * 0.94), (q((a + c) / 2, 0.07, 1.46), r1 * 1.03, r1 * 0.98), (q(c, 0.07, 1.46), r1, r1 * 0.94)], Y, Z, 0.45, 0.010, panel=0.008)
            gold.block(lo, [(q(c + 0.002, 0.07, 1.46), r1 * 0.86, r1 * 0.82), (q(c + 0.016, 0.07, 1.46), r1 * 0.86, r1 * 0.82)], Y, Z, 0.45, 0)
        # 주먹: 네 손가락 덩이와 엄지
        st.block(hd, [(q(0.735, 0.07, 1.455), 0.112, 0.088), (q(0.80, 0.07, 1.45), 0.128, 0.094), (q(0.845, 0.07, 1.45), 0.118, 0.080)], Y, Z, 0.35, 0.010)
        for n, y in (("index", -0.015), ("middle", 0.042), ("ring", 0.099), ("pinky", 0.155)):
            for k, (a, c, r) in enumerate(((0.845, 0.895, 0.030), (0.900, 0.945, 0.027), (0.950, 0.990, 0.023))):
                st.block(f"{n}_0{k + 1}_{s}", [(q(a, y, 1.45), r, r * 1.35), (q(c, y, 1.45), r * 0.92, r * 1.2)], Y, Z, 0.35, 0.005)
        st.block(f"thumb_01_{s}", [(q(0.745, -0.02, 1.42), 0.034, 0.036), (q(0.80, -0.085, 1.385), 0.028, 0.030)], Vector((x * 0.6, 0.6, 0)), Z, 0.35, 0.005)
        # 다리
        th, ca, ft = f"thigh_{s}", f"calf_{s}", f"foot_{s}"
        rod(iron, th, q(0.095, 0.04, 0.99), q(0.092, 0.04, 0.53), 0.070, 0.055, ALY)
        st.block(th, [(q(0.128, 0.035, 0.93), 0.082, 0.095), (q(0.125, 0.03, 0.80), 0.100, 0.115), (q(0.105, 0.03, 0.63), 0.075, 0.088)], X, Y, 0.36, 0.010, panel=0.008)
        st.block(ca, [(q(0.092, -0.035, 0.63), 0.050, 0.045), (q(0.092, -0.060, 0.55), 0.072, 0.055), (q(0.092, -0.030, 0.46), 0.045, 0.040)], X, Y, 0.4, 0.007)   # 무릎
        gold.block(ca, [(q(0.092, 0.05, 0.505), 0.066, 0.060), (q(0.092, 0.05, 0.490), 0.066, 0.060)], X, Y, 0.5, 0)
        rod(iron, ca, q(0.092, 0.05, 0.53), q(0.09, 0.09, 0.08), 0.052, 0.050, ALY)
        st.block(ca, [(q(0.092, 0.055, 0.475), 0.070, 0.074), (q(0.094, 0.070, 0.33), 0.096, 0.108), (q(0.092, 0.080, 0.135), 0.118, 0.124), (q(0.092, 0.085, 0.095), 0.105, 0.112)], X, Y, 0.36, 0.010, panel=0.009)
        st.block(ft, [(q(0.092, 0.155, 0.045), 0.080, 0.045), (q(0.092, 0.02, 0.058), 0.105, 0.058), (q(0.092, -0.085, 0.045), 0.098, 0.045)], X, Z, 0.35, 0.009)
        for k in (-1, 0, 1):
            st.block(f"ball_{s}", [(q(0.092 + 0.062 * k, -0.080, 0.040), 0.028, 0.040), (q(0.092 + 0.074 * k, -0.185, 0.026), 0.022, 0.026)], X, Z, 0.35, 0.005)

    # 등의 해 고리: 한 조각이 빠진 돌 고리, 넷마다 빛 마디
    c, tilt = Vector((0, 0.40, 1.62)), Matrix.Rotation(-0.75, 3, "X")
    n, r = 18, 0.52
    for i in range(n):
        if i == 13:
            continue
        a = math.tau * (i + 0.5) / n
        out, along = tilt @ Vector((math.cos(a), 0, math.sin(a))), tilt @ Vector((-math.sin(a), 0, math.cos(a)))
        half = math.pi / n * r * 0.86
        dep = tilt @ Y
        st.block("spine_03", [(c + out * r - along * half, 0.052, 0.040), (c + out * r * 1.012, 0.060, 0.044), (c + out * r + along * half, 0.052, 0.040)], out, dep, 0.3, 0.007, panel=0.006)
        if i % 3 == 0:
            for side in (1, -1):
                gold.block("spine_03", [(c + out * r + dep * side * 0.041 - along * half * 0.55, 0.013, 0.004), (c + out * r + dep * side * 0.041 + along * half * 0.55, 0.013, 0.004)], out, dep, bevel=0)
        if i % 6 == 1:
            st.block("spine_03", [(c + out * (r + 0.05), 0.030, 0.026), (c + out * (r + 0.19), 0.006, 0.006)], along, dep, 0.3, 0.004)   # 햇살
    for x in (1, -1):
        rod(iron, "spine_03", (x * 0.12, 0.22, 1.42), c + tilt @ Vector((x * 0.40, 0, -0.33)), 0.026, 0.022, ALY)
    st.done("Colossus_Stone", "boss_stone")
    iron.done("Colossus_Joint", ALLOY)
    gold.done("Colossus_Light", GOLD)


# ==================================================================== 교대 없는 문지기 드랄

PLATE = np.array((0.225, 0.240, 0.225))
COAT = ((0.120, 0.124, 0.076), (0.27, 0.25, 0.16))         # 비바람에 바랜 초소 외투
LIME = "foe_glow_drall"
WOOD = np.array((0.205, 0.190, 0.155))
DRALL_SCALE = 2.5                                             # balance enemies.gatebearer.scale와 같게


def gate_leaf(put, stone, alloy, light) -> None:
    """부러진 성문 한 짝. put(폭, 높이, 앞) → 자리. 폭 0.84 · 높이 1.50, 바깥 = 앞(+)."""
    W, D, U = put(1, 0, 0) - put(0, 0, 0), put(0, 0, 1) - put(0, 0, 0), put(0, 1, 0) - put(0, 0, 0)
    for z0, z1, w0, w1, tilt in ((-0.75, -0.30, 0.40, 0.40, 0), (-0.28, 0.20, 0.40, 0.40, 0), (0.22, 0.58, 0.40, 0.33, -0.05), (0.60, 0.75, 0.25, 0.12, -0.13)):   # 위로 갈수록 부서졌다
        stone([(put(0, z0, 0), w0, 0.042), (put(tilt, z1, 0), w1, 0.042)], W, D, 0.12, 0.010)
    for x in (-0.40, 0.40):
        alloy([(put(x, -0.77, 0.005), 0.040, 0.062), (put(x, 0.56 if x < 0 else 0.24, 0.005), 0.040, 0.062)], W, D, 0.3, 0.007)
    for z in (-0.74, -0.29, 0.21):
        alloy([(put(-0.43, z, 0.02), 0.036, 0.050), (put(0.43, z, 0.02), 0.036, 0.050)], U, D, 0.3, 0.006)
    n = 10
    for i in range(n):                                                                               # 신호등 고리
        a = math.tau * (i + 0.5) / n
        q = lambda k, r=0.150: put(math.cos(k) * r, -0.04 + math.sin(k) * r, 0.055)   # noqa: E731
        alloy([(q(a - 0.27), 0.024, 0.020), (q(a + 0.27), 0.024, 0.020)], U * math.sin(a) + W * math.cos(a), D, 0.3, 0.004)
    light([(put(0, -0.04, 0.046), 0.088, 0.088), (put(0, -0.04, 0.062), 0.070, 0.070)], W, U, 0.58, 0)
    for x in (-0.20, 0.0, 0.20):
        light([(put(x, -0.68, 0.047), 0.010, 0.004), (put(x, -0.37, 0.047), 0.010, 0.004)], W, D, 0.2, 0)
        light([(put(x, 0.02, -0.047), 0.010, 0.004), (put(x, 0.17, -0.047), 0.010, 0.004)], W, D, 0.2, 0)    # 뒷면: 던져서 엎어져 돌 때도 보인다
        light([(put(x, -0.70, -0.047), 0.010, 0.004), (put(x, -0.55, -0.047), 0.010, 0.004)], W, D, 0.2, 0)
    for z in (-0.52, 0.38):                                                                           # 뜯긴 경첩
        alloy([(put(-0.47, z - 0.07, 0), 0.050, 0.050), (put(-0.47, z + 0.07, 0), 0.050, 0.050)], W, D, 0.5, 0.008)


def gatebearer(b: G.Body) -> None:
    """한 번도 교대하지 못한 보초: 성문에서 뜯어 낸 쇠판을 몸에 덧댄 거구, 무거운 초소 외투, 머리 뒤로 펼친 신호 날개,
    왼손에 성문 한 짝, 오른손에 빗장 들보."""
    f = K.Flesh()
    f.ball("spine_03", (0, 0.045, 1.40), (0.215, 0.140, 0.15), 0.07)
    f.ball("spine_02", (0, 0.02, 1.24), (0.170, 0.130, 0.13), 0.07)
    f.ball("spine_01", (0, 0.02, 1.10), (0.160, 0.130, 0.11), 0.06)
    f.ball("pelvis", (0, 0.03, 0.98), (0.165, 0.125, 0.10), 0.05)
    f.rod("neck_01", (0, 0.05, 1.50), (0, 0.02, 1.64), 0.082, 0.070, 0.04)
    b.limbs(f, 0.070, 0.090, 1.35)
    f.ball("Head", (0, 0.0, 1.70), (0.080, 0.096, 0.100), 0.03)

    def skin(p, ao):
        coat = np.clip((0.225 - np.abs(p[:, 0])) / 0.02, 0, 1)[:, None]                              # 몸통 = 외투 윗자락, 팔 = 누빈 속옷과 장갑
        c = (np.array((0.075, 0.073, 0.064)) * (1 - coat) + np.array((0.098, 0.103, 0.062)) * coat) * (1 + 0.35 * G.R._noise(p, 3, (12, 25, 44))[:, None])
        return c * ao[:, None] ** 1.2
    f.relief = lambda p: 0.004 * np.sin(p[..., 0] * 105) * (np.abs(p[..., 0]) > 0.2) * (np.abs(p[..., 0]) < 0.68) + 0.004 * np.sin(p[..., 2] * 90) * (np.abs(p[..., 0]) < 0.2)
    b.skin("Drall_Body", f, (-0.98, -0.28, -0.02), (0.98, 0.28, 1.86), 0.0145, 8000, skin, "boss_cloth", 0.018)
    # 외투는 허벅지에서 뜯겨 나가고 등 뒤에 좁은 두 폭만 길게 남았다: 땅까지 닿는 종 모양 자락은 멀리서 드레스로 보였다(g1.3.564)
    b.robe("Drall_Coat", 0.50, math.tau - 0.50, 1.06, 0.60, (0.200, 0.165), (0.262, 0.235), 7, 0.016, COAT[0], COAT[1], 0.15, 72)
    b.robe("Drall_Tail_l", 2.42, 3.02, 1.07, 0.16, (0.212, 0.178), (0.330, 0.360), 1.2, 0.016, COAT[0], COAT[1], 0.24, 16)
    b.robe("Drall_Tail_r", 3.26, 3.86, 1.07, 0.30, (0.212, 0.178), (0.330, 0.350), 1.2, 0.016, COAT[0], COAT[1], 0.30, 16)
    b.robe("Drall_Tabard", -0.24, 0.24, 1.05, 0.50, (0.205, 0.172), (0.270, 0.255), 0.9, 0.010, (0.150, 0.135, 0.085), (0.32, 0.29, 0.19), 0.10, 12)

    pl, dk, li = Masonry(b), Masonry(b), Masonry(b)
    DK = (0.075, 0.078, 0.082)
    # 가슴판 두 겹과 등판
    for x in (1, -1):
        pl.block("spine_03", [((x * 0.105, -0.085, 1.300), 0.080, 0.055), ((x * 0.128, -0.110, 1.42), 0.115, 0.060), ((x * 0.115, -0.055, 1.545), 0.095, 0.055)], X, Y, 0.35, 0.008, PLATE, 0.007)
        pl.block("spine_03", [((x * 0.110, 0.155, 1.26), 0.085, 0.045), ((x * 0.130, 0.185, 1.42), 0.120, 0.050), ((x * 0.110, 0.140, 1.565), 0.090, 0.045)], X, Y, 0.35, 0.008, PLATE, 0.007)
        li.block("spine_03", [((x * 0.040, -0.168, 1.34), 0.006, 0.004), ((x * 0.150, -0.176, 1.455), 0.006, 0.004)], Z, Y, bevel=0)
    for k in range(3):
        pl.block("spine_02" if k < 2 else "spine_01", [((-0.150 - 0.008 * k, -0.075, 1.262 - 0.066 * k), 0.036, 0.045), ((0, -0.128 - 0.006 * k, 1.262 - 0.066 * k), 0.038, 0.030), ((0.150 + 0.008 * k, -0.075, 1.262 - 0.066 * k), 0.036, 0.045)], Z, Y, 0.35, 0.006, PLATE)
    dk.block("spine_03", [((0, 0.05, 1.53), 0.165, 0.130), ((0, 0.045, 1.605), 0.130, 0.110)], X, Y, 0.45, 0.008, DK)      # 목을 두른 깃
    # 허리띠와 신호등 상자
    dk.block("pelvis", [((0, 0.02, 1.030), 0.212, 0.178), ((0, 0.02, 1.075), 0.206, 0.172)], X, Y, 0.55, 0.006, (0.10, 0.075, 0.05))
    pl.block("pelvis", [((0, -0.178, 1.005), 0.060, 0.028), ((0, -0.178, 1.10), 0.060, 0.028)], X, Y, 0.3, 0.006, PLATE)
    li.block("pelvis", [((0, -0.205, 1.035), 0.030, 0.006), ((0, -0.205, 1.070), 0.030, 0.006)], X, Y, 0.3, 0)
    for x, a in ((1, 0.20), (-1, 0.18)):
        dk.block("pelvis", [((x * a, 0.02, 0.90), 0.036, 0.055), ((x * a, 0.02, 1.02), 0.036, 0.055)], X, Y, 0.3, 0.006, (0.10, 0.075, 0.05))
    # 머리: 눈 자리에 가로로 뚫린 신호 틈, 뒤로 펼친 날개 일곱
    pl.block("Head", [((0, -0.005, 1.615), 0.070, 0.090), ((0, -0.010, 1.70), 0.098, 0.122), ((0, 0.02, 1.80), 0.086, 0.110), ((0, 0.04, 1.845), 0.050, 0.070)], X, Y, 0.42, 0.007, PLATE)
    dk.block("Head", [((-0.080, -0.118, 1.712), 0.020, 0.018), ((0, -0.136, 1.712), 0.020, 0.018), ((0.080, -0.118, 1.712), 0.020, 0.018)], Z, Y, 0.2, 0, DK)
    for x in (-0.050, 0.0, 0.050):
        li.block("Head", [((x - 0.013, -0.156 + abs(x) * 0.25, 1.712), 0.011, 0.005), ((x + 0.013, -0.156 + abs(x) * 0.25, 1.712), 0.011, 0.005)], Z, Y, 0.3, 0)
    pl.block("Head", [((0, -0.128, 1.675), 0.055, 0.020), ((0, -0.120, 1.60), 0.036, 0.022)], X, Y, 0.35, 0.005, PLATE)
    for k in range(7):
        a = math.radians(-66 + 22 * k)
        d = Vector((math.sin(a), 0.42, math.cos(a))).normalized()
        side = Vector((math.cos(a), 0, -math.sin(a)))
        c, ln = Vector((0, 0.075, 1.74)), 0.36 - 0.035 * abs(k - 3) - (0.12 if k == 5 else 0)          # 하나는 부러졌다
        pl.block("Head", [(c + d * 0.05, 0.022, 0.012), (c + d * ln * 0.75, 0.046, 0.014), (c + d * ln, 0.018, 0.008)], side, d.cross(side), 0.3, 0.004, PLATE * 0.8)
        if k != 5:
            li.block("Head", [(c + d * ln * 0.45, 0.007, 0.017), (c + d * ln * 0.80, 0.010, 0.017)], side, d.cross(side), 0.3, 0)
    for s, x in (("l", 1), ("r", -1)):
        q = lambda a, y, z: (x * a, y, z)   # noqa: E731
        up, lo = f"upperarm_{s}", f"lowerarm_{s}"
        # 어깨: 성문 경첩판을 겹쳐 얹었다(왼쪽이 더 크다)
        g = 1.12 if s == "l" else 1.0
        pl.block(f"clavicle_{s}", [(q(0.155, 0.07, 1.545), 0.130 * g, 0.035), (q(0.265, 0.07, 1.575), 0.170 * g, 0.045), (q(0.350, 0.07, 1.530), 0.150 * g, 0.032)], Y, Z, 0.4, 0.009, PLATE, 0.008)
        pl.block(up, [(q(0.235, 0.07, 1.500), 0.120 * g, 0.062), (q(0.335, 0.07, 1.490), 0.132 * g, 0.072), (q(0.420, 0.07, 1.465), 0.100, 0.052)], Y, Z, 0.4, 0.008, PLATE, 0.006)
        li.block(f"clavicle_{s}", [(q(0.262, -0.105 * g, 1.578), 0.030, 0.004), (q(0.262, -0.112 * g, 1.578), 0.030, 0.004)], X, Z, bevel=0)
        # 팔뚝판과 손목
        pl.block(lo, [(q(0.455, 0.07, 1.465), 0.070, 0.068), (q(0.530, 0.07, 1.470), 0.098, 0.092), (q(0.665, 0.07, 1.462), 0.074, 0.070)], Y, Z, 0.42, 0.008, PLATE, 0.006)
        li.block(lo, [(q(0.500, 0.07, 1.566), 0.006, 0.005), (q(0.630, 0.07, 1.545), 0.006, 0.005)], Y, Z, bevel=0)
        dk.block(lo, [(q(0.668, 0.07, 1.46), 0.066, 0.062), (q(0.700, 0.07, 1.46), 0.066, 0.062)], Y, Z, 0.5, 0.005, DK)
        # 허벅지에 겹쳐 늘어뜨린 경첩판, 문설주처럼 굵은 정강이와 쇠장화: 자락이 걷혔으니 다리가 무게를 진다
        th, ca, ft = f"thigh_{s}", f"calf_{s}", f"foot_{s}"
        pl.block(th, [(q(0.158, 0.020, 0.985), 0.070, 0.120), (q(0.196, 0.018, 0.860), 0.056, 0.138), (q(0.206, 0.018, 0.790), 0.040, 0.118)], X, Y, 0.35, 0.008, PLATE, 0.007)
        pl.block(th, [(q(0.128, 0.005, 0.800), 0.088, 0.108), (q(0.124, 0.000, 0.700), 0.096, 0.114), (q(0.104, 0.005, 0.620), 0.074, 0.088)], X, Y, 0.38, 0.008, PLATE * 0.85, 0.006)
        li.block(th, [(q(0.253, 0.018, 0.945), 0.004, 0.034), (q(0.253, 0.018, 0.850), 0.004, 0.034)], X, Y, bevel=0)
        pl.block(ca, [(q(0.098, -0.040, 0.625), 0.066, 0.050), (q(0.098, -0.075, 0.540), 0.088, 0.056), (q(0.096, -0.040, 0.450), 0.060, 0.044)], X, Y, 0.4, 0.007, PLATE)
        pl.block(ca, [(q(0.098, 0.050, 0.475), 0.084, 0.092), (q(0.102, 0.062, 0.340), 0.112, 0.120), (q(0.098, 0.078, 0.110), 0.100, 0.110)], X, Y, 0.38, 0.009, PLATE, 0.008)
        dk.block(ca, [(q(0.100, 0.070, 0.235), 0.112, 0.120), (q(0.100, 0.072, 0.200), 0.112, 0.120)], X, Y, 0.38, 0.006, DK)
        li.block(ca, [(q(0.102, -0.062, 0.400), 0.007, 0.005), (q(0.102, -0.054, 0.270), 0.007, 0.005)], X, Y, bevel=0)
        dk.block(ft, [(q(0.094, 0.160, 0.046), 0.080, 0.046), (q(0.094, 0.02, 0.062), 0.098, 0.062), (q(0.094, -0.09, 0.046), 0.094, 0.046)], X, Z, 0.35, 0.008, DK)
        dk.block(f"ball_{s}", [(q(0.094, -0.085, 0.046), 0.096, 0.046), (q(0.094, -0.200, 0.030), 0.070, 0.030)], X, Z, 0.35, 0.007, DK)
    # 빗장 들보: 두 홈을 판 각재, 쇠테 셋, 끝에 부러진 쇠 덩이
    grip = F._hand_grip(b.arm, "r")
    at = lambda y, z=0.0: grip + Vector((0, -y, z))   # noqa: E731
    dk.block("hand_r", [(at(-0.24), 0.036, 0.036), (at(0.78), 0.048, 0.048)], X, Z, 0.25, 0.007, (0.125, 0.105, 0.080), 0.008)
    for y in (-0.22, 0.16, 0.44):
        pl.block("hand_r", [(at(y - 0.028), 0.058, 0.058), (at(y + 0.028), 0.058, 0.058)], X, Z, 0.35, 0.006, PLATE)
    pl.block("hand_r", [(at(0.66), 0.075, 0.075), (at(0.72), 0.098, 0.110), (at(0.94), 0.092, 0.120), (at(1.02), 0.060, 0.050)], X, Z, 0.3, 0.012, PLATE, 0.010)
    for x in (1, -1):
        li.block("hand_r", [(at(0.76) + Vector((x * 0.097, 0, 0)), 0.014, 0.005), (at(0.90) + Vector((x * 0.095, 0, 0)), 0.014, 0.005)], Z, X, 0.3, 0)
    pl.done("Drall_Plate", ALLOY)
    dk.done("Drall_Dark", ALLOY)
    li.done("Drall_Signal", LIME)

    # 왼손의 성문: 내려놓을 때 끄는 마디라 이름을 지킨다(enemy_view Drall_Gate)
    c = F._hand_grip(b.arm, "l") + F.SHIELD_N * 0.09 - F.SHIELD_S * 0.12
    put = lambda w, h, d: c + F.SHIELD_S * w + F.SHIELD_U * h + F.SHIELD_N * d   # noqa: E731
    kits = [Masonry(b), Masonry(b), Masonry(b)]
    gate_leaf(put, lambda s, u, v, ch, bv: kits[0].block("hand_l", s, u, v, ch, bv, WOOD, 0.010),
              lambda s, u, v, ch, bv: kits[1].block("hand_l", s, u, v, ch, bv, PLATE), lambda s, u, v, ch, bv: kits[2].block("hand_l", s, u, v, ch, bv))
    for k, (kit, m) in enumerate(zip(kits, ("boss_iron", "boss_iron", LIME))):
        kit.done(f"Gate_{k}", m)
    join(["Gate_0", "Gate_1", "Gate_2"], "Drall_Gate")


def door(path: str) -> None:
    """바닥에 세우고 던지는 문짝(env/bw_leaf.glb). 게임 안 크기 그대로, 아래가 조금 땅에 묻힌다."""
    b = G.Body(os.path.join(os.path.dirname(path), "..", "characters", "foe_gatebearer.glb"))
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    b.arm = None
    put = lambda w, h, d: Vector((w, -d, h + 0.72)) * DRALL_SCALE   # noqa: E731
    big = lambda s: [(c, u * DRALL_SCALE, v * DRALL_SCALE) for c, u, v in s]   # noqa: E731
    kits = [Masonry(b), Masonry(b), Masonry(b)]
    gate_leaf(put, lambda s, u, v, ch, bv: kits[0].block("", big(s), u, v, ch, bv * 2, WOOD, 0.022),
              lambda s, u, v, ch, bv: kits[1].block("", big(s), u, v, ch, bv * 2, PLATE), lambda s, u, v, ch, bv: kits[2].block("", big(s), u, v, ch, bv))
    for k, (kit, m) in enumerate(zip(kits, ("boss_iron", "boss_iron", "relay_glow"))):
        kit.done(f"Gate_{k}", m)
    join(["Gate_0", "Gate_1", "Gate_2"], "bw_leaf")
    b.write(path)


def join(names: list, to: str) -> None:
    """메시 여럿을 한 마디로(재질은 그대로 여럿)."""
    bpy.ops.object.select_all(action="DESELECT")
    for n in names:
        bpy.data.objects[n].select_set(True)
    o = bpy.data.objects[names[0]]
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()
    o.name = o.data.name = to


BODIES = {"colossus": colossus, "gatebearer": gatebearer}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[1:])
    for n in (a.only.split(",") if a.only else BODIES):
        path = os.path.join(a.chars, f"foe_{n}.glb")
        b = G.Body(path)
        BODIES[n](b)
        b.write(path)
        if n == "gatebearer":
            door(os.path.join(a.chars, "..", "env", "bw_leaf.glb"))


if __name__ == "__main__":
    main()
