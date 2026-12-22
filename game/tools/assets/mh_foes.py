"""사람 뼈대 적 새 몸(g1.3.129) — MakeHuman 실사 몸(mh_human.py 조립을 그대로 씀) + 종류마다 다른 몸매·옷·짊어진 것·든 것.
Blender(bpy)로 실행:

  <bpy python> -I mh_foes.py --mh <MakeHuman data> --ref <옛 ghoul_m.glb> --out <새 glb> --foe gatekeeper|morc|priest|xbow [--preview <폴더>]

왜(성훈 님 12-21 「보스 다 똑같이 생겼고 패턴도 똑같다」 · 몬스터 종류 전수표 v1): 보스 다섯이 모두 같은 감염자 몸에 크기만 키운 것이었다.
사람 뼈대를 쓰는 둘(묘역의 문지기·갱도의 감독관 모르크)과 새 일반 적 둘(룬 사제 망자·석궁수)을 몸매부터 따로 짓는다.
뼈대 = 주인공 뼈대(동작 61 + 전투 스레드의 보스 기술 동작을 그대로 씀). 크기는 게임이 키운다(문지기 약 4.2m = 2.3배).

- gatekeeper 묘역의 문지기(보스, 고유 색 녹회 수의): 늙고 거대한 근육·살집 몸 + 발목까지 겹겹 수의 + 얼굴을 덮는 깊은 두건 +
  등에 사슬로 동여맨 고대 묘문 석판(검은 석재, 꺼진 룬 홈) + 허리에 사슬로 매단 비석 조각 셋 + 팔목 쇠고랑.
- morc 갱도의 감독관 모르크(보스, 고유 색 잿불 호박): 살찐 거구 광부 감독 + 가죽 앞치마 + 쇠 갱도 투구와 깨진 등불 +
  등과 오른팔을 뚫고 바위처럼 돋은 광석 룬 결정 + 오른손에 곡괭이 망치 + 왼팔에 감은 쇠사슬.
- priest 룬 사제 망자(원거리): 앙상한 감염자 몸 + 발목까지 긴 수의 + 두건 + 오른손에 쥔 룬 결정 뭉치(빛 덩이를 쏨).
- xbow 석궁수(사슬 약탈단 원거리): 다부진 사람 몸 + 두건·어깨 망토 + 긴 외투 + 석궁(왼손, 활 쏘는 동작으로 겨눔) + 허리 화살통.
중세 기사·판금·문장은 쓰지 않는다(12-21 「중세 느낌 금지」) — 쇠는 주워 두드린 쇳조각·고랑·사슬뿐, 석판은 고대 검은 석재.
"""
from __future__ import annotations

import math
import os
import random
import sys

import bpy  # noqa: F401  bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ghoul_assemble as G  # noqa: E402
import hero_assemble as H  # noqa: E402
import mh_base as B  # noqa: E402
import mh_human as MH  # noqa: E402

GATE_TARGETS, MORC_TARGETS = B.GATE_TARGETS, B.MORC_TARGETS
FOE_TARGETS = {"gatekeeper": GATE_TARGETS, "morc": MORC_TARGETS, "priest": B.TARGETS, "xbow": B.RAIDER_TARGETS,
               "lamp": B.TARGETS, "lampkeeper": B.LAMPKEEPER_TARGETS}
GHOUL_M = {"skin": "ghoul_skin", "cloth": "ghoul_rags", "leather": "foe_leather", "eyes": "ghoul_eyes", "hair": "ghoul_rags",
           "coat": "ghoul_rags"}
RAIDER_M = dict(MH.MATS["raider"])
FOE_MATS = {"gatekeeper": GHOUL_M, "morc": dict(GHOUL_M, cloth="raider_cloth", coat="raider_leather", hair="raider_cloth"),
            "priest": GHOUL_M, "xbow": RAIDER_M, "lamp": GHOUL_M, "lampkeeper": GHOUL_M}
# 옷 갈래(mh_human 옵션): 문지기 = 긴 수의 + 깊은 두건, 모르크 = 앞치마, 사제 = 긴 수의 + 두건, 석궁수 = 두건 + 외투
FOE_OPTS = {"gatekeeper": dict(robe=True, hood=True, deep=True, coat=False, apron=False),
            "morc": dict(robe=False, hood=False, deep=False, coat=False, apron=True),
            "priest": dict(robe=True, hood=True, deep=False, coat=False, apron=False),
            "xbow": dict(robe=False, hood=True, deep=False, coat=True, apron=False),
            "lamp": dict(robe=True, hood=True, deep=False, coat=False, apron=False),
            "lampkeeper": dict(robe=True, hood=True, deep=True, coat=False, apron=False)}


# ------------------------------------------------------------------ 도구

def _bone(arm, name: str) -> tuple[Vector, Vector]:
    b = arm.data.bones[name]
    return arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local


def _obj(name: str, bm, mats: list[str], arm, weights) -> object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = H._new_object(name, bm, mats, arm)
    for p in o.data.polygons:
        p.use_smooth = False
    _box_uv(o)
    w = weights if isinstance(weights, list) else [weights] * len(o.data.vertices)
    H._skin(o, arm, w)
    return o


def _box_uv(o, k: float = 2.2) -> None:
    """상자 투영 UV(면 법선의 큰 축으로): 1 = 1/k m — 쇠·나무·돌 무늬가 늘어나지 않게."""
    me = o.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                uv[li].uv = (co.y * k, co.z * k)
            elif ax == 1:
                uv[li].uv = (co.x * k, co.z * k)
            else:
                uv[li].uv = (co.x * k, co.y * k)


def _box(bm, c: Vector, size: Vector, rot: Matrix = Matrix.Identity(3), mat: int = 0, bevel: float = 0.0) -> list:
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    for v in vs:
        v.co = c + rot @ Vector((v.co.x * size.x, v.co.y * size.y, v.co.z * size.z))
    faces = list({f for v in vs for f in v.link_faces})
    for f in faces:
        f.material_index = mat
    if bevel > 0.0:
        edges = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
    return vs


def _cyl(bm, a: Vector, b: Vector, r0: float, r1: float, seg: int = 8, mat: int = 0) -> None:
    d = b - a
    q = d.normalized().to_track_quat("Z", "Y").to_matrix()
    ring0 = [bm.verts.new(a + q @ Vector((math.cos(t) * r0, math.sin(t) * r0, 0))) for t in (math.tau * i / seg for i in range(seg))]
    ring1 = [bm.verts.new(a + q @ Vector((math.cos(t) * r1, math.sin(t) * r1, d.length))) for t in (math.tau * i / seg for i in range(seg))]
    for i in range(seg):
        f = bm.faces.new((ring0[i], ring0[(i + 1) % seg], ring1[(i + 1) % seg], ring1[i]))
        f.material_index = mat
    for ring in (ring0, ring1):
        f = bm.faces.new(ring if ring is ring1 else list(reversed(ring)))
        f.material_index = mat


def _chain(bm, pts: list[Vector], link: float = 0.07, thick: float = 0.012, mat: int = 0) -> None:
    """쇠사슬: 점들을 잇는 선을 따라 고리(납작한 팔각 고리)를 번갈아 90° 돌려 놓는다."""
    path = []
    for a, b in zip(pts, pts[1:]):
        n = max(1, int((b - a).length / (link * 0.78)))
        for i in range(n):
            path.append((a.lerp(b, (i + 0.5) / n), (b - a).normalized()))
    for k, (c, d) in enumerate(path):
        q = d.to_track_quat("Y", "Z").to_matrix()
        if k % 2:
            q = q @ Matrix.Rotation(math.pi / 2, 3, "Y")
        ring = []
        for i in range(8):
            t = math.tau * i / 8
            ring.append((Vector((math.sin(t) * link * 0.3, math.cos(t) * link * 0.5, 0.0))))
        # 고리 = 팔각 둘레를 따라 굵기 thick의 사각 단면 관
        outer = [bm.verts.new(c + q @ (p * (1 + thick / (link * 0.3)))) for p in ring]
        inner = [bm.verts.new(c + q @ (p * (1 - thick / (link * 0.3)))) for p in ring]
        up = q @ Vector((0, 0, thick))
        ou = [bm.verts.new(v.co + up) for v in outer]
        iu = [bm.verts.new(v.co + up) for v in inner]
        for i in range(8):
            j = (i + 1) % 8
            for quad in ((outer[i], outer[j], ou[j], ou[i]), (inner[j], inner[i], iu[i], iu[j]),
                         (ou[i], ou[j], iu[j], iu[i]), (outer[j], outer[i], inner[i], inner[j])):
                f = bm.faces.new(quad)
                f.material_index = mat


def _carve_grid(bm, c: Vector, w: float, h: float, depth_dir: Vector, rot: Matrix, mat: int, seed: int) -> None:
    """석판 앞면에 새긴 룬 홈(꺼진 룬): 회로처럼 꺾인 가는 띠 — 판 표면에서 2mm 솟은 얇은 상자로(면 수 적게)."""
    rng = random.Random(seed)
    for _ in range(7):
        x = rng.uniform(-w * 0.4, w * 0.4)
        z = rng.uniform(-h * 0.42, h * 0.3)
        ln = rng.uniform(h * 0.12, h * 0.34)
        _box(bm, c + rot @ Vector((x, 0, z)) + depth_dir * 0.002, Vector((0.006, 0.004, ln * 0.5)), rot, mat)
        bx = rng.choice((-1, 1)) * rng.uniform(w * 0.06, w * 0.18)
        _box(bm, c + rot @ Vector((x + bx * 0.5, 0, z + ln * 0.5)) + depth_dir * 0.002, Vector((abs(bx) * 0.5, 0.004, 0.006)), rot, mat)
    # 가운데 둥근 고리(잃은 해 문양 — 일식 고리): 팔각 띠
    for i in range(12):
        t0, t1 = math.tau * i / 12, math.tau * (i + 1) / 12
        p0 = Vector((math.cos(t0), 0, math.sin(t0))) * w * 0.22
        p1 = Vector((math.cos(t1), 0, math.sin(t1))) * w * 0.22
        mid = (p0 + p1) * 0.5
        seg = (p1 - p0)
        ang = math.atan2(seg.z, seg.x)
        _box(bm, c + rot @ (mid + Vector((0, 0, h * 0.18))) + depth_dir * 0.003, Vector((seg.length * 0.55, 0.004, 0.008)),
             rot @ Matrix.Rotation(-ang, 3, "Y"), mat)


def _shards(bm, specs: list, seed: int) -> None:
    rng = random.Random(seed)
    for base, ln, r, d in specs:
        G._shard(bm, Vector(base), ln, r, Vector(d), rng)


# ------------------------------------------------------------------ 종류별 덧붙임(쉬는 자세 = 주인공 뼈대 T자, 앞 −y)

def extras_gatekeeper(arm, body) -> list:
    out = []
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    back_y = max(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.08 and abs(v.co.x) < 0.1)
    # 등의 묘문 석판(고대 검은 석재 + 흰빛 합금 테 + 녹회빛 룬 홈): 너비 0.8 · 높이 1.36 · 두께 0.13 — 머리 위로
    # 0.3m 솟아 위에서 보는 카메라에도 '비석을 진 자'로 읽히게(12-21 첫 캡처: 작은 석판은 두건 뒤에 숨어 갈색 덩어리만 보였다)
    bm = bmesh.new()
    tilt = Matrix.Rotation(math.radians(-12), 3, "X")
    c = Vector((0.0, back_y + 0.09, s3.z + 0.08))
    _box(bm, c, Vector((0.4, 0.065, 0.68)), tilt, 0, bevel=0.014)
    for zz in (-0.6, 0.0, 0.6):   # 합금 테 셋(위·가운데·아래)
        _box(bm, c + tilt @ Vector((0, 0, zz)), Vector((0.418, 0.074, 0.028)), tilt, 1, bevel=0.006)
    for xx in (-0.405, 0.405):   # 옆 합금 띠
        _box(bm, c + tilt @ Vector((xx, 0, 0)), Vector((0.02, 0.074, 0.69)), tilt, 1)
    # 위 끝 = 뾰족한 머릿돌(고대 비석 갓)
    _box(bm, c + tilt @ Vector((0, 0, 0.74)), Vector((0.3, 0.08, 0.06)), tilt, 0, bevel=0.02)
    _carve_grid(bm, c + tilt @ Vector((0, 0.066, 0)), 0.76, 1.28, tilt @ Vector((0, 1, 0)), tilt, 2, 11)
    _carve_grid(bm, c + tilt @ Vector((0, -0.066, 0)), 0.76, 1.28, tilt @ Vector((0, -1, 0)), tilt, 2, 12)
    out.append(_obj("Gate_Slab", bm, ["foe_stone", "foe_alloy", "foe_glow_gk"], arm, {"spine_03": 1.0}))
    # 어깨 돌 견갑(검은 석재 덩어리 + 합금 테): 위에서 봐도 어깨 폭이 넓게
    for side, sx in (("l", 1), ("r", -1)):
        a, b = _bone(arm, f"upperarm_{side}")
        bm = bmesh.new()
        p = a.lerp(b, 0.15) + Vector((0, 0, 0.1))
        rot = Matrix.Rotation(math.radians(-18 * sx), 3, "Y")
        _box(bm, p, Vector((0.16, 0.17, 0.07)), rot, 0, bevel=0.02)
        _box(bm, p + Vector((0.05 * sx, 0, 0.065)), Vector((0.09, 0.12, 0.03)), rot, 0, bevel=0.012)
        _box(bm, p + rot @ Vector((0.155 * sx, 0, -0.01)), Vector((0.012, 0.175, 0.075)), rot, 1)
        _box(bm, p + rot @ Vector((0, -0.172, 0.0)), Vector((0.12, 0.006, 0.012)), rot, 2)
        out.append(_obj(f"Gate_Pauldron_{side}", bm, ["foe_stone", "foe_alloy", "foe_glow_gk"], arm, {f"upperarm_{side}": 0.6, "spine_03": 0.4}))
    # 석판을 동여맨 사슬: 어깨에서 반대 허리로 X자(앞은 가슴 위를 지남)
    front_y = min(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.06 and abs(v.co.x) < 0.1)
    bm = bmesh.new()
    for sx in (1, -1):
        pts = [Vector((0.17 * sx, back_y + 0.05, s3.z + 0.2)), Vector((0.2 * sx, front_y + 0.03, s3.z + 0.05)),
               Vector((0.0, front_y - 0.035, s3.z - 0.12)), Vector((-0.2 * sx, front_y + 0.04, s1.z + 0.02)),
               Vector((-0.2 * sx, back_y + 0.05, s1.z))]
        _chain(bm, pts, 0.075, 0.012)
    out.append(_obj("Gate_Chain", bm, ["foe_iron"], arm, {"spine_02": 0.5, "spine_03": 0.5}))
    # 허리에 매단 비석 조각 셋(사슬 + 작은 석판): 골반에 붙음
    pel, _ = _bone(arm, "pelvis")
    bm = bmesh.new()
    rng = random.Random(4)
    for i, ang in enumerate((-0.9, 0.35, 1.5)):
        cx, cy = math.sin(ang) * 0.24, -math.cos(ang) * 0.2
        top = Vector((cx, cy, pel.z + 0.12))
        hang = Vector((cx * 1.05, cy * 1.1, pel.z - 0.1 - 0.04 * i))
        _chain(bm, [top, hang], 0.05, 0.008)
        rot = Matrix.Rotation(-ang, 3, "Z") @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 3, "Y")
        _box(bm, hang - Vector((0, 0, 0.1)), Vector((0.07, 0.018, 0.1)), rot, 1, bevel=0.006)
    out.append(_obj("Gate_Tablets", bm, ["foe_iron", "foe_stone"], arm, {"pelvis": 1.0}))
    # 팔목 쇠고랑(두 팔): 손목 위 굵은 쇠 띠 + 끊긴 사슬 두 마디
    for side in ("l", "r"):
        a, b = _bone(arm, f"lowerarm_{side}")
        bm = bmesh.new()
        p = a.lerp(b, 0.78)
        _cyl(bm, p - (b - a).normalized() * 0.045, p + (b - a).normalized() * 0.045, 0.075, 0.072, 10)
        _chain(bm, [p + Vector((0, 0, -0.07)), p + Vector((0.02 if side == "l" else -0.02, 0.0, -0.22))], 0.06, 0.01)
        out.append(_obj(f"Gate_Shackle_{side}", bm, ["foe_iron"], arm, {f"lowerarm_{side}": 1.0}))
    return out


def extras_morc(arm, body) -> list:
    out = []
    head, head_t = _bone(arm, "Head") if "Head" in arm.data.bones else _bone(arm, "head")
    hb = "Head" if "Head" in arm.data.bones else "head"
    top = max(v.co.z for v in body.data.vertices)
    # 갱도 투구: 머리를 덮는 쇠 사발(반구) + 챙 + 앞의 깨진 등불(유리 + 쇠 틀)
    bm = bmesh.new()
    hc = Vector((0.0, head.y + 0.0, top - 0.11))
    r = 0.135
    rings = []
    for k in range(5):
        el = math.radians(-5 + k * 22)
        rings.append([bm.verts.new(hc + Vector((math.cos(t) * math.cos(el) * r * 1.05, math.sin(t) * math.cos(el) * r * 1.12,
                                                math.sin(el) * r + 0.02))) for t in (math.tau * i / 12 for i in range(12))])
    for a, b in zip(rings, rings[1:]):
        for i in range(12):
            bm.faces.new((a[i], a[(i + 1) % 12], b[(i + 1) % 12], b[i]))
    capv = bm.verts.new(hc + Vector((0, 0, r + 0.025)))
    for i in range(12):
        bm.faces.new((rings[-1][i], rings[-1][(i + 1) % 12], capv))
    # 챙(앞으로 조금 더 나옴)
    brim0 = rings[0]
    brim1 = [bm.verts.new(v.co + (v.co - hc).normalized() * 0.045 * (1.6 if v.co.y < hc.y else 1.0) + Vector((0, 0, -0.012)))
             for v in brim0]
    for i in range(12):
        bm.faces.new((brim0[i], brim1[i], brim1[(i + 1) % 12], brim0[(i + 1) % 12]))
    out.append(_obj("Morc_Helmet", bm, ["foe_iron"], arm, {hb: 1.0}))
    bm = bmesh.new()
    lamp = hc + Vector((0.0, -r * 1.12 - 0.03, 0.045))
    _box(bm, lamp, Vector((0.04, 0.03, 0.045)), Matrix.Identity(3), 0, bevel=0.005)
    _box(bm, lamp + Vector((0, -0.028, 0)), Vector((0.03, 0.006, 0.034)), Matrix.Identity(3), 1)
    out.append(_obj("Morc_Lamp", bm, ["foe_iron", "foe_lamp"], arm, {hb: 1.0}))
    # 광석 룬 결정: 등(바위처럼 큰 덩이 넷)·오른 위팔(셋)·오른 아래팔(둘) — 잿불 호박(빛 룬, 결정 셰이더)
    s3, _ = _bone(arm, "spine_03")
    back_y = max(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.08 and abs(v.co.x) < 0.12)
    bm = bmesh.new()
    _shards(bm, [((0.06, back_y - 0.02, s3.z + 0.08), 0.36, 0.075, (0.25, 0.8, 0.55)),
                 ((-0.1, back_y - 0.03, s3.z + 0.02), 0.3, 0.065, (-0.4, 0.85, 0.35)),
                 ((0.13, back_y - 0.04, s3.z - 0.1), 0.24, 0.055, (0.6, 0.7, 0.2)),
                 ((-0.02, back_y - 0.03, s3.z + 0.2), 0.27, 0.05, (0.0, 0.6, 0.85)),
                 ((0.19, back_y - 0.08, s3.z + 0.22), 0.2, 0.045, (0.7, 0.4, 0.7))], 21)
    out.append(_obj("Morc_Ore_Back", bm, ["ghoul_rune"], arm, {"spine_03": 1.0}))
    for bone, specs in (("upperarm_r", [(0.35, 0.065, (0.1, 0.3, 1.0), 0.2), (0.6, 0.05, (0.0, 0.9, 0.6), 0.16),
                                        (0.5, 0.045, (0.0, -0.6, 0.8), 0.14)]),
                        ("lowerarm_r", [(0.3, 0.05, (0.0, 0.5, 1.0), 0.17), (0.65, 0.04, (0.0, 0.9, 0.3), 0.12)])):
        a, b = _bone(arm, bone)
        bm = bmesh.new()
        lst = []
        for t, rr, d, ln in specs:
            p = a.lerp(b, t)
            lst.append(((p.x, p.y, p.z), ln, rr, d))
        _shards(bm, lst, 31 + len(bone))
        out.append(_obj("Morc_Ore_" + bone, bm, ["ghoul_rune"], arm, {bone: 1.0}))
    # 오른손 곡괭이 망치: 자루 1.0m(주먹에서 아래로 0.25 · 위로 0.75) + 쇠 머리(한쪽 곡괭이 날, 한쪽 망치)
    ha, hb2 = _bone(arm, "hand_r")
    mid_f, _ = _bone(arm, "middle_01_r")
    grip = ha.lerp(mid_f, 0.55)
    # T자에서 손은 옆(-x)으로 뻗어 있다: 자루는 주먹을 앞뒤(y)로 꿰뚫게 → 동작에서 휘두르면 칼처럼 앞으로 나옴
    axis = Vector((0.0, -1.0, 0.0))
    bm = bmesh.new()
    _cyl(bm, grip - axis * 0.22, grip + axis * 0.78, 0.022, 0.026, 8, 0)
    head_c = grip + axis * 0.74
    _box(bm, head_c, Vector((0.05, 0.05, 0.05)), Matrix.Identity(3), 1, bevel=0.008)
    _cyl(bm, head_c + Vector((0, 0, 0.04)), head_c + Vector((0, 0, 0.13)), 0.06, 0.058, 8, 1)   # 망치 머리
    _cyl(bm, head_c - Vector((0, 0, 0.04)), head_c - Vector((0, 0.04, 0.3)), 0.04, 0.004, 6, 1)  # 곡괭이 날(조금 굽음)
    out.append(_obj("Morc_Pick", bm, ["foe_wood", "foe_iron"], arm, {"hand_r": 1.0}))
    # 왼팔에 감은 쇠사슬: 아래팔을 나선으로 세 바퀴 + 늘어진 끝
    a, b = _bone(arm, "lowerarm_l")
    d = (b - a).normalized()
    q = d.to_track_quat("Z", "Y").to_matrix()
    pts = [a.lerp(b, 0.15 + 0.7 * t / 24) + q @ Vector((math.cos(t * 0.8) * 0.075, math.sin(t * 0.8) * 0.075, 0)) for t in range(25)]
    pts.append(pts[-1] + Vector((0, 0.02, -0.25)))
    bm = bmesh.new()
    _chain(bm, pts, 0.055, 0.009)
    out.append(_obj("Morc_Chain", bm, ["foe_iron"], arm, {"lowerarm_l": 1.0}))
    return out


def extras_priest(arm, body) -> list:
    # 오른손에 쥔 룬 결정 뭉치(쏘는 빛 덩이의 근원) + 가슴에 박힌 결정 하나
    ha, _ = _bone(arm, "hand_r")
    mid_f, _ = _bone(arm, "middle_01_r")
    c = ha.lerp(mid_f, 0.8)
    bm = bmesh.new()
    _shards(bm, [((c.x, c.y, c.z), 0.15, 0.035, (-0.6, -0.4, 0.7)), ((c.x, c.y, c.z), 0.12, 0.03, (-0.7, 0.3, 0.6)),
                 ((c.x, c.y, c.z), 0.1, 0.026, (-0.8, -0.1, -0.5)), ((c.x, c.y, c.z), 0.09, 0.024, (-0.5, 0.7, -0.2))], 5)
    out = [_obj("Priest_Rune", bm, ["ghoul_rune"], arm, {"hand_r": 1.0})]
    return out


def extras_xbow(arm, body) -> list:
    out = []
    # 석궁: 왼손(활 쥐는 손, bow_aim 동작) — 개머리(나무)가 주먹을 앞뒤로 꿰뚫고 앞으로 0.42, 뒤로 0.3.
    # 활대(쇠 띠, 좌우 0.58)는 앞 끝에서 가로로, 시위(가는 끈)는 활대 양 끝에서 방아쇠 쪽으로.
    ha, _ = _bone(arm, "hand_l")
    mid_f, _ = _bone(arm, "middle_01_l")
    grip = ha.lerp(mid_f, 0.55)
    fwd = Vector((0.0, -1.0, 0.0))
    side = Vector((0.0, 0.0, 1.0))   # T자에서 손바닥 위아래 = 활대가 세로로(bow_aim이 팔을 앞으로 돌리면 가로로 눕지 않게)
    bm = bmesh.new()
    _box(bm, grip + fwd * 0.06, Vector((0.025, 0.36, 0.03)), Matrix.Identity(3), 0, bevel=0.006)
    _box(bm, grip - fwd * 0.26 + Vector((0, 0, -0.03)), Vector((0.03, 0.08, 0.05)), Matrix.Identity(3), 0, bevel=0.006)
    tip = grip + fwd * 0.4
    for s in (1, -1):
        e = tip + side * 0.3 * s + fwd * -0.06
        _cyl(bm, tip, e, 0.014, 0.009, 6, 1)
        _cyl(bm, e, grip - fwd * 0.02, 0.003, 0.003, 4, 2)
    _cyl(bm, tip - fwd * 0.02, tip + fwd * 0.05, 0.02, 0.016, 6, 1)   # 앞 쇠고리(발 거는 등자)
    out.append(_obj("Xbow", bm, ["foe_wood", "foe_iron", "raider_leather"], arm, {"hand_l": 1.0}))
    # 허리 화살통(오른 엉덩이): 가죽 통 + 볼트 깃 다섯
    pel, _ = _bone(arm, "pelvis")
    bm = bmesh.new()
    qc = Vector((-0.2, pel.y + 0.04, pel.z - 0.06))
    tilt = Matrix.Rotation(math.radians(18), 3, "Y")
    _cyl(bm, qc - tilt @ Vector((0, 0, 0.18)), qc + tilt @ Vector((0, 0, 0.14)), 0.05, 0.055, 8, 0)
    for i in range(5):
        p = qc + tilt @ Vector((math.cos(i * 1.3) * 0.025, math.sin(i * 1.3) * 0.025, 0.14))
        _cyl(bm, p, p + tilt @ Vector((0, 0, 0.09)), 0.006, 0.006, 4, 1)
    out.append(_obj("Xbow_Quiver", bm, ["raider_leather", "foe_wood"], arm, {"pelvis": 0.6, "thigh_r": 0.4}))
    return out


def _lantern(bm, c: Vector, w: float, h: float, seed: int, frame: int = 1, core: int = 2) -> None:
    """합금 등불 틀(꺼진 등불 수도원): 아래 받침 + 위 테 + 작은 갓 + 고리, 옆은 기둥 넷만(빛이 보이게 열어 둠),
    가운데 빛 결정 뭉치(식은 푸른 불, 틀 폭의 반쯤을 채움). c = 가운데, w = 폭, h = 높이.
    (12-22 첫 캡처: 위아래 판이 통짜 원판이라 빛이 가려 회색 덩어리로 보였다 → 판은 얇은 테·작게, 결정은 굵게)"""
    lo, hi = c - Vector((0, 0, h * 0.5)), c + Vector((0, 0, h * 0.5))
    _cyl(bm, lo - Vector((0, 0, h * 0.04)), lo, w * 0.56, w * 0.5, 8, frame)
    _cyl(bm, hi, hi + Vector((0, 0, h * 0.04)), w * 0.56, w * 0.42, 8, frame)
    _cyl(bm, hi + Vector((0, 0, h * 0.04)), hi + Vector((0, 0, h * 0.2)), w * 0.3, w * 0.05, 8, frame)   # 작은 갓
    _cyl(bm, hi + Vector((0, 0, h * 0.2)), hi + Vector((0, 0, h * 0.27)), w * 0.08, w * 0.08, 6, frame)
    for i in range(4):
        t = math.tau * (i + 0.5) / 4
        o = Vector((math.cos(t) * w * 0.5, math.sin(t) * w * 0.5, 0))
        _cyl(bm, lo + o, hi + o, w * 0.035, w * 0.035, 5, frame)
    rng = random.Random(seed)
    bm.faces.ensure_lookup_table()
    n0 = len(bm.faces)
    for i in range(6):
        a = rng.uniform(-0.3, 0.3) + i * 1.05
        G._shard(bm, c - Vector((0, 0, h * 0.38)), h * rng.uniform(0.5, 0.72), w * rng.uniform(0.13, 0.18),
                 Vector((math.sin(a) * 0.22, math.cos(a) * 0.22, 1.0)), rng)
    for f in list(bm.faces)[n0:]:   # 방금 만든 결정 면만 core 재질로(_shard는 재질 0으로 만든다)
        f.material_index = core


def extras_lamp(arm, body) -> list:
    """등불지기 망자: 등에 동여맨 장대가 머리 위로 굽어 얼굴 앞에 등불을 매닮(먼저 잡을 표적 — 멀리서 빛으로 읽힘)."""
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    top = max(v.co.z for v in body.data.vertices)
    back_y = max(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.08 and abs(v.co.x) < 0.1)
    face_y = min(v.co.y for v in body.data.vertices if abs(v.co.z - (top - 0.12)) < 0.05)
    bm = bmesh.new()
    x = 0.07
    base = Vector((x, back_y + 0.04, s1.z - 0.05))
    up = Vector((x, back_y + 0.1, top + 0.3))
    bend = Vector((x * 0.6, back_y - 0.02, top + 0.5))
    tip = Vector((0.0, face_y - 0.18, top + 0.48))
    for a, b, r in ((base, up, 0.024), (up, bend, 0.021), (bend, tip, 0.019)):
        _cyl(bm, a, b, r, r * 0.92, 8, 0)
    for k in (0.15, 0.55, 0.9):   # 주워 감은 합금 띠
        p = base.lerp(up, k)
        _cyl(bm, p - Vector((0, 0, 0.03)), p + Vector((0, 0, 0.03)), 0.032, 0.032, 8, 1)
    _chain(bm, [tip, tip - Vector((0, 0, 0.12))], 0.05, 0.008, 1)
    _lantern(bm, tip - Vector((0, 0, 0.3)), 0.24, 0.3, 21)
    out = [_obj("Lamp_Pole", bm, ["foe_wood", "foe_alloy", "foe_lamp_cold"], arm, {"spine_03": 1.0})]
    # 가슴에 X자로 맨 가죽끈(장대를 등에 묶음)
    front_y = min(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.06 and abs(v.co.x) < 0.1)
    bm = bmesh.new()
    for sx in (1, -1):
        _cyl(bm, Vector((0.16 * sx, front_y + 0.02, s3.z + 0.14)), Vector((-0.15 * sx, front_y + 0.03, s1.z - 0.02)), 0.018, 0.018, 4, 0)
    out.append(_obj("Lamp_Strap", bm, ["foe_leather"], arm, {"spine_02": 0.5, "spine_03": 0.5}))
    return out


def extras_lampkeeper(arm, body) -> list:
    """마지막 등불지기 오르엔(보스): 마른 늙은 몸 + 겹겹 재색 수의 + 등에 진 키 큰 합금 등불 틀(머리 위로 0.4m, 빛은 여기서) +
    오른손 긴 합금 지팡이 끝에 매단 작은 등불(휘두르기). 문지기(비석·두꺼운 몸)와 실루엣이 겹치지 않게: 가늘고 길게, 빛은 등 위."""
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    top = max(v.co.z for v in body.data.vertices)
    back_y = max(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.08 and abs(v.co.x) < 0.1)
    out = []
    # 등 틀: 아래 받침(허리) → 기둥 넷이 머리 위로 → 위 판 + 일식 고리(잃은 해 문양). 틀 위 칸(머리 위)에 큰 빛 결정 뭉치.
    # (12-22 첫 캡처: 네모 갓이 회색 큰 마름모로 보였고 판이 기둥보다 좁아 기둥이 떠 보였다 → 갓 대신 고리, 판은 기둥을 덮게)
    bm = bmesh.new()
    cy = back_y + 0.22
    z0, z1 = s1.z - 0.05, top + 0.32
    w, d = 0.22, 0.15
    zm = top - 0.12
    for zz in (z0, zm, z1):
        _box(bm, Vector((0, cy, zz)), Vector((2 * w + 0.06, 2 * d + 0.06, 0.035)), Matrix.Identity(3), 1, bevel=0.008)
    for sx in (1, -1):
        for sy in (1, -1):
            _cyl(bm, Vector((w * sx, cy + d * sy, z0)), Vector((w * sx, cy + d * sy, z1 + 0.06)), 0.02, 0.018, 6, 1)
    ring_c = Vector((0, cy, z1 + 0.2))
    for i in range(16):   # 위 판 위에 세운 합금 고리(지름 0.36, 일식 고리)
        t0, t1 = math.tau * i / 16, math.tau * (i + 1) / 16
        _cyl(bm, ring_c + Vector((math.cos(t0) * 0.15, 0, math.sin(t0) * 0.15)),
             ring_c + Vector((math.cos(t1) * 0.15, 0, math.sin(t1) * 0.15)), 0.018, 0.018, 5, 1)
    _cyl(bm, Vector((0, cy, z1)), ring_c - Vector((0, 0, 0.15)), 0.02, 0.02, 5, 1)
    # 아래 칸 뒤 판: 꺼진 룬 홈을 새긴 고대 검은 석재 조각
    _box(bm, Vector((0, cy + d, (z0 + zm) * 0.5)), Vector((2 * w - 0.02, 0.024, zm - z0 - 0.08)), Matrix.Identity(3), 3, bevel=0.004)
    _carve_grid(bm, Vector((0, cy + d + 0.013, (z0 + zm) * 0.5)), 2 * w - 0.06, zm - z0 - 0.12, Vector((0, 1, 0)), Matrix.Identity(3), 1, 31)
    core_c = Vector((0, cy, (zm + z1) * 0.5 - 0.14))
    rng = random.Random(7)
    bm.faces.ensure_lookup_table()
    n0 = len(bm.faces)
    for i in range(8):
        a = i * 0.8
        G._shard(bm, core_c, rng.uniform(0.42, 0.62), rng.uniform(0.05, 0.075), Vector((math.sin(a) * 0.32, math.cos(a) * 0.22, 1.0)), rng)
    for f in list(bm.faces)[n0:]:
        f.material_index = 2
    # 틀은 허리·등 아래 뼈에 붙임: 가슴 뼈(spine_03)에 붙이면 칼 자세(sword_idle)가 가슴을 틀 때 틀이 30° 넘게 옆으로 누웠다(12-22 캡처)
    out.append(_obj("Keeper_Frame", bm, ["foe_wood", "foe_alloy", "foe_lamp_cold", "foe_stone", "foe_iron"], arm,
                    {"spine_01": 0.6, "spine_02": 0.4}))
    # 어깨 사슬 둘(틀을 메고 있음): 틀 가운데 → 어깨 → 가슴 앞 → 겨드랑이 뒤 — 가슴을 따라감
    bm = bmesh.new()
    front_y = min(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.06 and abs(v.co.x) < 0.1)
    for sx in (1, -1):
        _chain(bm, [Vector((0.12 * sx, cy - d, zm - 0.05)), Vector((0.15 * sx, back_y + 0.02, s3.z + 0.24)),
                    Vector((0.13 * sx, front_y - 0.02, s3.z + 0.1)), Vector((0.2 * sx, front_y + 0.06, s3.z - 0.16)),
                    Vector((0.2 * sx, back_y + 0.04, s3.z - 0.2))], 0.06, 0.01, 0)
    out.append(_obj("Keeper_Chain", bm, ["foe_iron"], arm, {"spine_02": 0.4, "spine_03": 0.6}))
    # 오른손 지팡이(T자 쉬는 자세에서 쥔 칼 방향 = 앞 −y): 앞으로 1.15m, 뒤로 0.35m, 앞 끝에 사슬로 매단 작은 등불
    ha, _ = _bone(arm, "hand_r")
    mid_f, _ = _bone(arm, "middle_01_r")
    grip = ha.lerp(mid_f, 0.55)
    fwd = Vector((0.0, -1.0, 0.0))
    bm = bmesh.new()
    tip = grip + fwd * 1.15
    _cyl(bm, grip - fwd * 0.35, tip, 0.022, 0.018, 8, 0)
    for k in (0.0, 0.45, 0.9):
        p = (grip - fwd * 0.35).lerp(tip, k)
        _cyl(bm, p - fwd * 0.025, p + fwd * 0.025, 0.03, 0.03, 8, 0)
    _cyl(bm, tip, tip + fwd * 0.08 + Vector((0, 0, 0.06)), 0.016, 0.012, 6, 0)   # 끝 갈고리
    hook = tip + fwd * 0.08 + Vector((0, 0, 0.06))
    _chain(bm, [hook, hook - Vector((0, 0, 0.14))], 0.045, 0.007, 0)
    _lantern(bm, hook - Vector((0, 0, 0.27)), 0.16, 0.22, 33, frame=0, core=1)
    out.append(_obj("Keeper_Staff", bm, ["foe_alloy", "foe_lamp_cold"], arm, {"hand_r": 1.0}))
    return out


EXTRAS = {"gatekeeper": extras_gatekeeper, "morc": extras_morc, "priest": extras_priest, "xbow": extras_xbow,
          "lamp": extras_lamp, "lampkeeper": extras_lampkeeper}


class _Args:
    pass


def main() -> None:
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--mh", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--foe", required=True, choices=sorted(EXTRAS))
    ap.add_argument("--preview", default="")
    a0 = ap.parse_args(sys.argv[1:])
    foe = a0.foe
    MH.MATS[foe] = FOE_MATS[foe]
    MH.KIND_TARGETS[foe] = FOE_TARGETS[foe]
    a = _Args()
    a.mh, a.ref, a.out, a.preview, a.kind = a0.mh, a0.ref, a0.out, a0.preview, foe
    for k, v in FOE_OPTS[foe].items():
        setattr(a, k, v)
    MH.EXTRA = lambda arm, body: EXTRAS[foe](arm, body)
    MH.build(a)


if __name__ == "__main__":
    main()
