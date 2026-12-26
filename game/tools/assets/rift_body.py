"""균열의 어미의 겉몸(g1.3.471): 뼈대는 그대로 두고 살을 새로 빚는다. creature_kit.build_rift_mother가 부른다.

전에는 매끈한 자주 덩이와 막대를 이어 붙여 플라스틱 인형 같았다. 지금은
  등 = 검게 굳은 껍질이 마디마다 겹치고 닳은 가장자리가 희끗하다 · 배 = 알이 비쳐 불거진 창백한 살과 핏줄
  다리 = 굵은 넓적다리에서 침처럼 가늘어지는 마디, 가시와 빳빳한 털 · 낫 = 날과 등이 있는 굽은 결정 날
빚는 법은 beast_kit(근육 덩이 → 거리장 → 겉면 → 정점 색)과 같다.
"""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector

import beast_kit as K
import beast_variants as V
import ghoul_assemble as G
import hero_assemble as H
import mh_foes as F

SHELL, RIDGE = np.array((0.026, 0.023, 0.030)), np.array((0.34, 0.285, 0.235))     # 껍질, 닳은 가장자리
SKIN, SKIN_LOW = np.array((0.27, 0.185, 0.175)), np.array((0.34, 0.265, 0.235))    # 살, 배 밑의 얇은 살
VEIN, HORN = np.array((0.060, 0.022, 0.055)), np.array((0.30, 0.265, 0.225))
BRISTLE = ((0.02, 0.016, 0.02), (0.17, 0.13, 0.14))
BELLY = np.array((0.0, 0.86, 0.95))
SEG = 5.2        # 배 껍질의 마디 수(1m에)


def _step(x, a: float, b: float):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _noise(p, seed: int, freqs=(5, 9, 15)):
    rng = np.random.default_rng(seed)
    return sum(np.sin(p @ (rng.normal(size=3) * w) + rng.uniform(0, 6)) for w in freqs) / len(freqs)


def _cover(p):
    """등 껍질이 덮은 몫(0 = 드러난 살). 가장자리는 들쭉날쭉하다."""
    line = np.where(p[..., 1] > 0.3, 1.09, 0.84) + 0.07 * _noise(p, 3, (7, 12))
    return _step(p[..., 2], line - 0.05, line + 0.05)


def _band(p):
    """마디 안의 자리(0 앞 ~ 1 뒤). 옆으로 갈수록 뒤로 휜다."""
    return ((p[..., 1] - 0.5 * np.abs(p[..., 0]) ** 1.5 + 10.0) * SEG) % 1.0


def _vein(p):
    return _step(0.13 - np.abs(_noise(p, 11, (4, 7, 11))), 0.0, 0.11)


def _relief(p):
    """껍질: 마디 뒤쪽이 들려 다음 마디를 덮고, 등줄기가 솟고, 잔주름이 진다. 살: 핏줄이 불거진다."""
    c, b = _cover(p), _band(p)
    keel = np.exp(-(p[..., 0] / 0.05) ** 2)
    shell = 0.045 * b ** 2.2 + 0.03 * keel * b + 0.006 * np.sin(p[..., 0] * 60 + 3 * _noise(p, 5))
    return c * (shell + 0.012) + (1 - c) * 0.014 * _vein(p)


def _color(p, ao):
    c, b = _cover(p)[:, None], _band(p)[:, None]
    shell = SHELL * (1 + 0.5 * _noise(p, 7, (9, 17, 31))[:, None]) + (RIDGE - SHELL) * _step(b, 0.72, 0.98) * 0.85
    shell = shell * (0.45 + 0.55 * _step(b, 0.0, 0.22))
    low = _step(-p[:, 2:3], -0.95, -0.55)
    skin = SKIN + (SKIN_LOW - SKIN) * low
    skin = skin * (1 + 0.22 * _noise(p, 8, (6, 13))[:, None])
    skin = skin + (VEIN - skin) * _vein(p)[:, None] * 0.6
    return (skin * (1 - c) + shell * c) * ao[:, None]


def _sculpt(name: str, f, arm, lo, hi, cell: float, tris: int, color, soft: float = 0.03, mat: str = "beast_chitin"):
    verts, faces = K.surface(f, lo, hi, cell)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts.tolist(), [], faces.tolist())
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("Dec", "DECIMATE")
    m.ratio = min(1.0, tris / (len(faces) * 2))
    bpy.ops.object.modifier_apply(modifier="Dec")
    p = np.array([v.co for v in o.data.vertices])
    nor = K._normal(f, p)
    ao = np.clip(f.field(p + nor * 0.09) / 0.09, 0.0, 1.0) * 0.65 + 0.35
    K._paint(o, np.clip(color(p, ao), 0.003, 1))
    H._skin(o, arm, f.weights(p, soft))
    o.data.materials.append(H._material(mat))
    for q in o.data.polygons:
        q.use_smooth = True
    F._box_uv(o, 1.5)
    return o


def _torso(arm) -> None:
    f = K.Flesh()
    f.ball("body", (0, -0.1, 0.80), (0.37, 0.46, 0.25), 0.08)
    f.ball("body", (0, -0.30, 0.93), (0.25, 0.27, 0.17), 0.09, 12)
    f.ball("body", (0, 0.30, 0.80), (0.15, 0.2, 0.15), 0.1)                       # 잘록한 허리
    f.ball("abdomen", BELLY, (0.53, 0.74, 0.43), 0.09, -6)
    f.ball("abdomen", (0, 1.18, 0.82), (0.42, 0.44, 0.36), 0.1)                   # 아래로 처진 알집
    rng = random.Random(5)
    for x in (1, -1):
        for y in (-0.36, -0.08, 0.18):                                            # 다리 밑동의 살 주머니
            f.ball("body", (x * 0.31, y, 0.72), (0.13, 0.12, 0.12), 0.06)
        for k in range(9):                                                        # 배 옆과 밑에 불거진 알
            a, y = rng.uniform(1.55, 2.6), 0.5 + 0.1 * k
            r = rng.uniform(0.085, 0.135)
            ring = math.sqrt(max(0.05, 1 - ((y - 0.95) / 0.74) ** 2))
            f.ball("abdomen", (x * math.sin(a) * 0.50 * ring, y, 0.90 + math.cos(a) * 0.42 * ring), (r, r, r), 0.045)
    # 머리: 낮고 넓은 쐐기, 눈두덩과 턱뿌리
    f.ball("head", (0, -0.62, 0.81), (0.27, 0.27, 0.18), 0.07, -10)
    f.ball("head", (0, -0.80, 0.77), (0.19, 0.15, 0.115), 0.05)
    for x in (1, -1):
        f.ball("head", (x * 0.15, -0.76, 0.90), (0.11, 0.14, 0.05), 0.03, -12)
        f.ball("head", (x * 0.13, -0.80, 0.70), (0.075, 0.12, 0.075), 0.04)
        f.rod("head", (x * 0.12, -0.84, 0.70), (x * 0.17, -1.02, 0.60), 0.055, 0.035, 0.03)
    f.relief = _relief
    _sculpt("Mother_Body", f, arm, (-0.72, -1.12, 0.3), (0.72, 1.78, 1.5), 0.02, 9000, _color)
    _eggs(arm, f)
    _hair(arm, f)


def _eggs(arm, f) -> None:
    """얇은 살 밑에서 비치는 새끼 넷, 이마의 눈 여섯."""
    bm = bmesh.new()
    for x, y, z, r in ((0.5, 0.95, 0.92, 0.075), (-0.5, 1.12, 0.93, 0.07), (0.4, 1.32, 0.92, 0.055), (-0.5, 0.74, 0.90, 0.05),
            (0.47, 0.66, 0.88, 0.045), (-0.36, 1.42, 0.90, 0.045), (0.5, 1.13, 0.80, 0.04), (0.08, 1.6, 0.92, 0.06)):
        c = Vector((x, y, z))
        n = Vector(K._normal(f, np.array([c]))[0])
        c = c - n * float(f.field(np.array([c]))[0]) - n * r * 0.55
        res = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=r)
        for v in res["verts"]:
            v.co = c + Vector((v.co.x, v.co.y * 1.3, v.co.z))
    V._skinned("Mother_Brood", bm, ["glow_twist"], arm, "abdomen")
    bm = bmesh.new()
    for x in (1, -1):
        for dx, y, z, r in ((0.06, -0.945, 0.815, 0.024), (0.125, -0.92, 0.825, 0.019), (0.185, -0.865, 0.83, 0.014)):
            res = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=r)
            for v in res["verts"]:
                v.co += Vector((x * dx, y, z))
    V._skinned("Mother_Eyes", bm, ["glow_twist"], arm, "head")


def _hair(arm, f) -> None:
    """껍질 가장자리 밑에서 비어져 나온 빳빳한 털."""
    rng = random.Random(8)
    body = bpy.data.objects["Mother_Body"]
    p = np.array([q.center for q in body.data.polygons])
    edge = np.abs(_cover(p) - 0.5) < 0.42
    polys = [q for q, e in zip(body.data.polygons, edge) if e and q.center.y > -0.7]
    bm, col = bmesh.new(), {}
    for q in rng.choices(polys, [q.area for q in polys], k=430):
        n = Vector(q.normal)
        flow = Vector((n.x * 0.5, 0.75, -0.9))
        flow = (flow - n * flow.dot(n)).normalized()
        h = rng.uniform(0.07, 0.17)
        K._tuft(bm, col, None, Vector(q.center) - n * 0.01, flow, n, h, h * 0.05, rng.uniform(0.35, 0.9), *BRISTLE)
    _tufts("Mother_Hair", bm, col, arm, f)


def _tufts(name: str, bm, col, arm, f) -> None:
    bm.verts.index_update()
    cols = [col[v] for v in bm.verts]
    o = H._new_object(name, bm, ["beast_tuft"], arm)
    o.data.materials[0].use_backface_culling = False
    K._paint(o, cols)
    p = np.array([v.co for v in o.data.vertices])
    w = f.weights(p.reshape(-1, 5, 3)[:, :2].mean(1), 0.03)
    H._skin(o, arm, [w[i // 5] for i in range(len(p))])
    F._box_uv(o, 3.2)


def _limb_color(a, b, c):
    """마디 다리: 관절은 살빛, 마디 가운데는 검은 껍질, 끝은 닳아 희끗하다."""
    a, b, c = (np.array(x) for x in (a, b, c))

    def color(p, ao):
        d = np.minimum(np.linalg.norm(p - a, axis=1), np.linalg.norm(p - b, axis=1))[:, None]
        k = _step(d, 0.028, 0.062)
        shell = SHELL * (1.25 + 0.5 * _noise(p, 7, (11, 23))[:, None])
        shell = shell + (RIDGE - shell) * _step(-np.linalg.norm(p - c, axis=1)[:, None], -0.4, -0.05) * 0.6
        ring = np.sin(np.linalg.norm(p - a, axis=1) * 55)[:, None]
        return (SKIN * 0.7 * (1 - k) + shell * (1 + 0.35 * ring) * k) * ao[:, None]
    return color


def _box(f_pts, pad: float):
    q = np.array(f_pts)
    return q.min(0) - pad, q.max(0) + pad


def _leg(arm, i: int, rng) -> None:
    a, b = arm.data.bones[f"leg_{i}_a"], arm.data.bones[f"leg_{i}_b"]
    hip, kn, ft = (np.array(v) for v in (a.head_local, a.tail_local, b.tail_local))
    f = K.Flesh()
    na, nb = a.name, b.name
    out = (kn - hip) * (1, 1, 0)
    out = out / np.linalg.norm(out)
    f.ball(na, hip, (0.1, 0.1, 0.1), 0.04)
    f.rod(na, hip, hip + (kn - hip) * 0.5, 0.062, 0.092, 0.03)                     # 불룩한 넓적다리
    f.rod(na, hip + (kn - hip) * 0.5, kn, 0.092, 0.05, 0.03)
    f.ball(na, kn, (0.045, 0.045, 0.045), 0.02)
    f.rod(na, kn - (kn - hip) * 0.2, kn - (kn - hip) * 0.05, 0.05, 0.082, 0.02)
    f.rod(na, kn - (kn - hip) * 0.1, kn + out * 0.05 + (0, 0, 0.13), 0.055, 0.006, 0.03)     # 무릎 위로 솟은 뿔
    sh = kn + (ft - kn) * 0.34
    f.rod(nb, kn + (ft - kn) * 0.05, kn + (ft - kn) * 0.12, 0.07, 0.05, 0.02)
    f.rod(nb, kn, sh, 0.045, 0.074, 0.025)
    f.rod(nb, sh, ft, 0.074, 0.006, 0.025)
    for k in range(4):                                                             # 정강이 가시
        t = 0.22 + 0.16 * k
        q = kn + (ft - kn) * t
        f.rod(nb, q, q + out * 0.11 + (0, 0, -0.07), 0.026, 0.004, 0.015)
    for k in range(2):
        q = hip + (kn - hip) * (0.45 + 0.28 * k)
        f.rod(na, q, q + out * -0.03 + (0, 0, 0.15), 0.03, 0.004, 0.018)
    lo, hi = _box((hip, kn, ft), 0.17)
    _sculpt(f"Mother_Leg{i}", f, arm, lo, hi, 0.0145, 900, _limb_color(hip, kn, ft), 0.02)
    bm, col = bmesh.new(), {}
    for k in range(34):
        t = rng.uniform(0.15, 0.95)
        s0, s1, r = (hip, kn, 0.075) if k % 2 else (kn, sh, 0.065)
        d = Vector(s1 - s0).normalized()
        n = d.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))).normalized()
        h = rng.uniform(0.06, 0.12)
        K._tuft(bm, col, None, Vector(s0 + (s1 - s0) * t) + n * r * 0.8, d, n, h, h * 0.05, rng.uniform(0.5, 1.1), *BRISTLE)
    _tufts(f"Mother_LegHair{i}", bm, col, arm, f)


def _scythe(arm, s: str, sx: int, rng) -> None:
    a, b = arm.data.bones[f"arm_{s}"], arm.data.bones[f"claw_{s}"]
    sh, el, tip = (np.array(v) for v in (a.head_local, a.tail_local, b.tail_local))
    f = K.Flesh()
    f.ball(a.name, sh, (0.15, 0.15, 0.14), 0.05)
    f.rod(a.name, sh, sh + (el - sh) * 0.45, 0.095, 0.115, 0.04)
    f.rod(a.name, sh + (el - sh) * 0.45, el, 0.115, 0.06, 0.04)
    f.ball(a.name, el, (0.06, 0.06, 0.06), 0.02)
    f.rod(a.name, el - (el - sh) * 0.2, el - (el - sh) * 0.06, 0.07, 0.105, 0.02)
    f.rod(a.name, el - (el - sh) * 0.1, el + (sx * 0.05, 0.1, 0.17), 0.07, 0.006, 0.03)
    w = el + (tip - el) * 0.36
    f.rod(b.name, el + (tip - el) * 0.04, el + (tip - el) * 0.1, 0.092, 0.065, 0.02)
    f.rod(b.name, el, w, 0.06, 0.1, 0.03)
    f.rod(b.name, w, el + (tip - el) * 0.52, 0.1, 0.05, 0.03)
    for k in range(3):
        q = sh + (el - sh) * (0.35 + 0.25 * k)
        f.rod(a.name, q, q + (sx * 0.12, 0.04, 0.1), 0.034, 0.004, 0.02)
    lo, hi = _box((sh, el, w), 0.24)
    _sculpt(f"Mother_Arm_{s}", f, arm, lo, hi, 0.016, 1300, _limb_color(sh, el, tip), 0.02)
    # 낫날: 등은 두껍고 날은 얇게, 안쪽으로 굽는다. 끝은 뼈 끝과 맞는다
    bm = bmesh.new()
    d = Vector(tip - el).normalized()
    inner = Vector((0, 0.35, -1.0))
    inner = (inner - d * inner.dot(d)).normalized()
    flat = d.cross(inner).normalized()
    root, ln, rows = Vector(el + (tip - el) * 0.26), float(np.linalg.norm(tip - el)) * 0.74, []
    for i in range(11):
        t = i / 10
        c = root + d * ln * t - inner * 0.13 * math.sin(t * math.pi)               # 등 쪽으로 휜 활
        wide = 0.135 * (1 - t) ** 0.65 + 0.004
        notch = 0.022 if i in (3, 5, 7) else 0.0
        th = 0.034 * (1 - t * 0.8)
        rows.append([bm.verts.new(c - inner * wide * 0.55), bm.verts.new(c + flat * th), bm.verts.new(c + inner * (wide - notch)), bm.verts.new(c - flat * th)])
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    V._skinned(f"Mother_Blade_{s}", bm, ["crystal_twist"], arm, b.name)


def _growths(arm, rng) -> None:
    """껍질을 뚫고 나온 균열 결정: 배 왼쪽에 큰 무리, 나머지는 작게(고르지 않게). 이마에 뒤로 누운 뿔, 아래턱 넷."""
    def grow(label, bone, c, n, h, d, wide):
        bm = bmesh.new()
        for i in range(n):
            q = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
            k = rng.uniform(0.35, 0.85) if i else 1.15
            G._shard(bm, Vector(c) + q * wide * 0.5, h * k, h * k * 0.13, (Vector(d) + q * 0.4).normalized(), rng)
        V._skinned(label, bm, ["crystal_twist"], arm, bone)
    grow("Mother_Growth_A", "abdomen", (0.24, 0.92, 1.24), 12, 0.8, (0.5, 0.35, 1.0), 0.26)
    grow("Mother_Growth_B", "abdomen", (-0.26, 1.3, 1.14), 7, 0.5, (-0.5, 0.7, 0.8), 0.16)
    grow("Mother_Growth_C", "abdomen", (-0.2, 0.55, 1.24), 4, 0.28, (-0.4, 0.1, 1.0), 0.1)
    grow("Mother_Growth_D", "body", (0.12, -0.12, 1.02), 5, 0.3, (0.3, 0.4, 1.0), 0.12)
    for x in (1, -1):
        bm = bmesh.new()
        K._horn(bm, [Vector((x * (0.15 + 0.2 * t), -0.72 + 0.6 * t, 0.92 + 0.32 * math.sin(t * 2.3))) for t in (i / 9 for i in range(10))], 0.055)
        K._horn(bm, [Vector((x * (0.17 + 0.11 * math.sin(t * 3.0) - 0.13 * t), -0.97 - 0.33 * t, 0.62 - 0.17 * t)) for t in (i / 7 for i in range(8))], 0.046)
        K._horn(bm, [Vector((x * (0.07 - 0.03 * t), -0.88 - 0.14 * t, 0.70 - 0.13 * t)) for t in (i / 5 for i in range(6))], 0.022)
        o = V._skinned(f"Mother_Fangs_{x}", bm, ["beast_chitin"], arm, "head")   # 뿌리는 검고 끝만 닳아 뼈 빛이 난다
        p = np.array([v.co for v in o.data.vertices])
        k = _step(np.concatenate([np.repeat(np.arange(n), 7) / (n - 1) for n in (10, 8, 6)]), 0.3, 1.0)[:, None]
        K._paint(o, SHELL + (HORN - SHELL) * k)
        for c in o.data.color_attributes[0].data:   # 알파 0 = 알이 비치는 막이 아니라 뼈(foe_hide의 sac)
            c.color = (*c.color[:3], 0.0)
        for q in o.data.polygons:
            q.use_smooth = True


def build(arm) -> None:
    rng = random.Random(31)
    _torso(arm)
    for i in range(6):
        _leg(arm, i, rng)
    for s, sx in (("l", 1), ("r", -1)):
        _scythe(arm, s, sx, rng)
    _growths(arm, rng)
