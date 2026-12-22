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
               "lamp": B.TARGETS, "lampkeeper": B.LAMPKEEPER_TARGETS, "garrison": B.GARRISON_TARGETS,
               "garrison_archer": B.GARRISON_TARGETS, "faceless": B.GARRISON_TARGETS, "gatebearer": B.DRALL_TARGETS}
GHOUL_M = {"skin": "ghoul_skin", "cloth": "ghoul_rags", "leather": "foe_leather", "eyes": "ghoul_eyes", "hair": "ghoul_rags",
           "coat": "ghoul_rags"}
RAIDER_M = dict(MH.MATS["raider"])
FOE_MATS = {"gatekeeper": GHOUL_M, "morc": dict(GHOUL_M, cloth="raider_cloth", coat="raider_leather", hair="raider_cloth"),
            "priest": GHOUL_M, "xbow": RAIDER_M, "lamp": GHOUL_M, "lampkeeper": GHOUL_M,
            "garrison": GHOUL_M, "garrison_archer": GHOUL_M, "faceless": GHOUL_M, "gatebearer": GHOUL_M}
# 옷 갈래(mh_human 옵션): 문지기 = 긴 수의 + 깊은 두건, 모르크 = 앞치마, 사제 = 긴 수의 + 두건, 석궁수 = 두건 + 외투
FOE_OPTS = {"gatekeeper": dict(robe=True, hood=True, deep=True, coat=False, apron=False),
            "morc": dict(robe=False, hood=False, deep=False, coat=False, apron=True),
            "priest": dict(robe=True, hood=True, deep=False, coat=False, apron=False),
            "xbow": dict(robe=False, hood=True, deep=False, coat=True, apron=False),
            "lamp": dict(robe=True, hood=True, deep=False, coat=False, apron=False),
            "lampkeeper": dict(robe=True, hood=True, deep=True, coat=False, apron=False),
            # 잠식된 수비대: 바랜 수비대 외투(앞트임 긴 외투) — 궁수만 두건·어깨 망토
            "garrison": dict(robe=False, hood=False, deep=False, coat=True, apron=False),
            "garrison_archer": dict(robe=False, hood=True, deep=False, coat=True, apron=False),
            "faceless": dict(robe=False, hood=False, deep=False, coat=True, apron=False),
            "gatebearer": dict(robe=False, hood=False, deep=False, coat=True, apron=False)}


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


# ------------------------------------------------------------------ 잠식된 수비대(무너진 외성 보루, 지상 던전 기준서 v1 5장)
# 교대가 끝났다는 말을 듣지 못한 수비대가 망자가 됨. 주워 입은 고대 흰빛 합금판(금빛 회로)이 룬 감염으로 몸에 녹아 붙었다:
# 판 아래 가장자리가 흘러내려 살 속으로 파고들고, 맞닿은 틈에서 룬 결정이 돋는다. 중세 판금·문장 금지 → 판은 모양 없는 휜 조각.

def _patch(bm, f, nu: int, nv: int, th: float, mat: int, lo=None, hi=None) -> None:
    """두께 있는 휜 판: f(u, v) → (자리, 바깥 법선), u·v ∈ [0, 1]. lo·hi(열마다 v 범위)로 가장자리를 들쭉날쭉하게.
    바깥 면 = 자리 + 법선×th, 안 면 = 자리, 네 옆면으로 닫음(면 방향은 _obj가 맞춤)."""
    lo = lo or [0.0] * (nu + 1)
    hi = hi or [1.0] * (nu + 1)
    outer, inner = [], []
    for j in range(nv + 1):
        ro, ri = [], []
        for i in range(nu + 1):
            p, n = f(i / nu, lo[i] + (hi[i] - lo[i]) * j / nv)
            ro.append(bm.verts.new(p + n * th))
            ri.append(bm.verts.new(p))
        outer.append(ro)
        inner.append(ri)
    faces = []
    for j in range(nv):
        for i in range(nu):
            faces.append(bm.faces.new((outer[j][i], outer[j][i + 1], outer[j + 1][i + 1], outer[j + 1][i])))
            faces.append(bm.faces.new((inner[j][i], inner[j + 1][i], inner[j + 1][i + 1], inner[j][i + 1])))

    def strip(a, b) -> None:
        for k in range(len(a) - 1):
            faces.append(bm.faces.new((a[k], a[k + 1], b[k + 1], b[k])))
    strip(outer[0], inner[0])
    strip(inner[nv], outer[nv])
    strip([r[0] for r in inner], [r[0] for r in outer])
    strip([r[nu] for r in outer], [r[nu] for r in inner])
    for fc in faces:
        fc.material_index = mat


def _melt(nu: int, seed: int, drip: float, jag: float, drops: int = 3) -> tuple[list, list]:
    """녹아 흘러내린 아래 가장자리(lo: v가 0 아래로 내려감) + 깨진 위 가장자리(hi). drip·jag = v 단위."""
    rng = random.Random(seed)
    lo = [-rng.uniform(0.0, drip * 0.15) for _ in range(nu + 1)]
    for _ in range(drops):
        c = rng.randrange(1, nu)
        ln = rng.uniform(0.55, 1.0) * drip
        lo[c] -= ln
        lo[c - 1] -= ln * 0.3
        lo[c + 1] -= ln * 0.3
    hi = [1.0 - rng.uniform(0.0, jag) for _ in range(nu + 1)]
    return lo, hi


def _around(a: Vector, b: Vector, ref: Vector, r_fn, ang0: float, ang1: float, sink: float = 0.0):
    """뼈 a→b 축 둘레의 휜 면: u = 각(ref 방향이 0, 축×ref 쪽이 +), v = a(0)→b(1). r_fn(각, v) = 반지름.
    sink: 아래 가장자리(v<0.25, 흘러내린 끝)와 양옆 끝이 살 속으로 파고드는 깊이(m)."""
    L = (b - a).length
    dn = (b - a).normalized()
    e1 = (ref - dn * ref.dot(dn)).normalized()
    e2 = dn.cross(e1)

    def f(u: float, v: float):
        ang = ang0 + (ang1 - ang0) * u
        radial = e1 * math.cos(ang) + e2 * math.sin(ang)
        s = sink * min(1.0, max(0.0, (0.25 - v) / 0.45)) + sink * 0.6 * max(0.0, 0.12 - min(u, 1.0 - u)) / 0.12
        return a + dn * (v * L) + radial * (r_fn(ang, v) - s), radial
    return f


def _dome(c: Vector, up: Vector, front: Vector, rad, az0: float, az1: float, el0: float, el1: float, sink: float = 0.0):
    """구면 조각(어깨·머리): u = 방위각(front가 0, up×front 쪽 +), v = 높이각 el0(0)→el1(1). rad = 숫자 또는 rad(방위각, 높이각)."""
    up = up.normalized()
    e1 = (front - up * front.dot(up)).normalized()
    e2 = up.cross(e1)
    rf = rad if callable(rad) else (lambda _az, _el: rad)

    def f(u: float, v: float):
        az = az0 + (az1 - az0) * u
        el = el0 + (el1 - el0) * v
        d = (e1 * math.cos(az) + e2 * math.sin(az)) * math.cos(el) + up * math.sin(el)
        s = sink * min(1.0, max(0.0, (0.25 - v) / 0.45)) + sink * 0.5 * max(0.0, 0.1 - min(u, 1.0 - u)) / 0.1
        return c + d * (rf(az, el) - s), d
    return f


def _sub(f, u0: float, u1: float, v0: float, v1: float, lift: float):
    """판 f의 한 조각(금빛 회로 선을 판 바깥 면 위로 lift만큼 띄워 얹을 때)."""
    def g(u: float, v: float):
        p, n = f(u0 + (u1 - u0) * u, v0 + (v1 - v0) * v)
        return p + n * lift, n
    return g


def _ring(body, z: float, xmax: float = 0.3, dz: float = 0.025) -> tuple[float, float, float]:
    """몸 가로 단면(높이 z): (가운데 y, 반너비 x, 반두께 y)."""
    vs = [v.co for v in body.data.vertices if abs(v.co.z - z) < dz and abs(v.co.x) < xmax]
    y0, y1 = min(c.y for c in vs), max(c.y for c in vs)
    return (y0 + y1) * 0.5, max(abs(c.x) for c in vs), (y1 - y0) * 0.5


def _limb_r(body, a: Vector, b: Vector, t: float, band: float = 0.03) -> float:
    """팔·다리 굵기(뼈 a→b의 t 자리 둘레 몸 꼭짓점까지 거리의 75% 값)."""
    L = (b - a).length
    dn = (b - a).normalized()
    ds = []
    for v in body.data.vertices:
        w = v.co - a
        k = w.dot(dn)
        if abs(k - t * L) < band:
            pr = (w - dn * k).length
            if pr < 0.16:
                ds.append(pr)
    ds.sort()
    return ds[int(len(ds) * 0.75)] if ds else 0.06


def _torso_plate(bm, body, z0: float, z1: float, ang0: float, ang1: float, margin: float, th: float, seed: int,
                 lines: int = 2, gold: int = 1) -> tuple:
    """몸통을 두른 녹아든 판(가슴·등): 높이 z0~z1의 몸 단면 타원 + margin(외투 위로). 반환 = (면 함수, 아래 가장자리 lo)."""
    cy0, rx0, ry0 = _ring(body, z0)
    cy1, rx1, ry1 = _ring(body, z1)

    def r_fn(ang: float, v: float) -> float:
        k = min(1.0, max(0.0, v))
        rx, ry = rx0 + (rx1 - rx0) * k, ry0 + (ry1 - ry0) * k
        return 1.0 / math.sqrt((math.cos(ang) / ry) ** 2 + (math.sin(ang) / rx) ** 2) + margin
    cy = (cy0 + cy1) * 0.5
    f = _around(Vector((0, cy, z0)), Vector((0, cy, z1)), Vector((0, -1, 0)), r_fn, ang0, ang1, sink=margin * 0.8)
    nu = 14
    lo, hi = _melt(nu, seed, 0.6, 0.12)
    _patch(bm, f, nu, 5, th, 0, lo, hi)
    span = z1 - z0
    for k in range(lines):   # 가로 금빛 회로 + 짧은 세로 가지
        v = 0.3 + 0.38 * k
        _patch(bm, _sub(f, 0.12, 0.88 - 0.1 * k, v - 0.006 / span, v + 0.006 / span, th), 10, 1, 0.003, gold)
        u = 0.35 + 0.25 * k
        _patch(bm, _sub(f, u - 0.012, u + 0.012, v, v + 0.22, th), 1, 3, 0.003, gold)
    return f, lo


def _fuse_shards(bm, f, lo: list, nu: int, seed: int, n: int, size: float = 1.0) -> None:
    """판과 살이 맞닿은 아래 가장자리에서 돋은 룬 결정(흘러내린 끝 가까이)."""
    rng = random.Random(seed)
    for _ in range(n):
        i = rng.randrange(1, nu)
        p, nrm = f(i / nu, lo[i] + 0.04)
        d = nrm * 0.8 + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(-0.5, 0.2)))
        G._shard(bm, p, rng.uniform(0.06, 0.11) * size, rng.uniform(0.014, 0.022) * size, d, rng)


def _shoulder_cap(bm, arm, body, side: str, margin: float, th: float, seed: int, big: float = 1.0, gold: int = 1):
    """어깨에 녹아 붙은 둥근 판(위팔 머리를 덮고 위팔 따라 흘러내림)."""
    a, b = _bone(arm, f"upperarm_{side}")
    sx = 1.0 if side == "l" else -1.0
    out_d = (b - a).normalized()
    # 반지름 = 위팔 가운데 굵기 × 1.45 + 외투 위 띄움(12-22 첫 판: 어깨 쪽 굵기를 재면 몸통 꼭짓점까지 들어가 0.3m짜리 고리가 됐다)
    r = _limb_r(body, a, b, 0.5) * 1.45 + margin * 0.75
    c = a + out_d * 0.03 + Vector((0, 0, -0.01))
    f = _dome(c, Vector((0, 0, 1)), Vector((sx, 0, 0)), r * big, -1.4, 1.4, -0.2, 1.35, sink=margin * 0.6)
    nu = 12
    lo, hi = _melt(nu, seed, 0.35, 0.05, 2)
    _patch(bm, f, nu, 4, th, 0, lo, hi)
    _patch(bm, _sub(f, 0.2, 0.8, 0.45, 0.47, th), 8, 1, 0.003, gold)
    return f, lo


def _forearm_plate(bm, arm, body, side: str, margin: float, th: float, seed: int, gold: int = 1, t0: float = 0.2, t1: float = 0.78):
    """아래팔을 반쯤 감은 판(바깥·위쪽): 손목 쪽 끝이 흘러내림."""
    a, b = _bone(arm, f"lowerarm_{side}")
    r = _limb_r(body, a, b, 0.5) + margin
    p0, p1 = a.lerp(b, t1), a.lerp(b, t0)   # v=0이 손목 쪽(흘러내림)
    f = _around(p0, p1, Vector((0, 0, 1)), lambda _a, _v: r, -2.0, 2.0, sink=margin * 0.6)
    nu = 10
    lo, hi = _melt(nu, seed, 0.3, 0.08, 2)
    _patch(bm, f, nu, 3, th, 0, lo, hi)
    _patch(bm, _sub(f, 0.25, 0.75, 0.55, 0.58, th), 6, 1, 0.003, gold)
    return f, lo


def _head_frame(arm, body) -> tuple:
    hb = "Head" if "Head" in arm.data.bones else "head"
    head, _ = _bone(arm, hb)
    top = max(v.co.z for v in body.data.vertices)
    hc = Vector((0.0, 0.0, (head.z + top) * 0.5 + 0.01))
    cy, rx, ry = _ring(body, hc.z, 0.15, 0.02)
    hc.y = cy
    return hb, hc, rx, ry, top


def _spear(bm, grip: Vector, fwd: Vector, back: float, length: float, seed: int) -> None:
    """수비대 장창: 검은 합금 자루 + 잎 모양 흰빛 합금 날(가운데 금빛 홈) + 날 밑 일식 고리. 재질 0 자루 · 1 날 · 2 금."""
    tip = grip + fwd * length
    _cyl(bm, grip - fwd * back, tip, 0.018, 0.016, 8, 0)
    _cyl(bm, grip - fwd * back - fwd * 0.05, grip - fwd * back, 0.012, 0.024, 8, 1)   # 물미
    base = tip
    side = Vector((1, 0, 0)) if abs(fwd.x) < 0.9 else Vector((0, 0, 1))
    up = fwd.cross(side).normalized()
    side = up.cross(fwd).normalized()
    pts = [(0.0, 0.0), (0.04, 0.035), (0.14, 0.05), (0.3, 0.03), (0.42, 0.0)]
    rows = []
    for t, w in pts:
        c = base + fwd * t
        rows.append([bm.verts.new(c + side * w), bm.verts.new(c + up * 0.008), bm.verts.new(c - side * w), bm.verts.new(c - up * 0.008)])
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k])).material_index = 1
    _cyl(bm, base + fwd * 0.02, base + fwd * 0.3, 0.004, 0.003, 4, 2)   # 가운데 금빛 홈(앞뒤로 비침)
    for i in range(10):   # 날 밑 일식 고리
        t0, t1 = math.tau * i / 10, math.tau * (i + 1) / 10
        _cyl(bm, base + (side * math.cos(t0) + up * math.sin(t0)) * 0.045, base + (side * math.cos(t1) + up * math.sin(t1)) * 0.045,
             0.007, 0.007, 4, 1)


def _hand_grip(arm, side: str) -> Vector:
    ha, _ = _bone(arm, f"hand_{side}")
    mid_f, _ = _bone(arm, f"middle_01_{side}")
    return ha.lerp(mid_f, 0.55)


PLATE_MATS = ["foe_alloy", "foe_glow_gold"]
# 왼손 방패·성문 짝 방향: 칼 서기(sword_idle 0.45초)에서 세계 앞·위를 향하는 왼주먹의 쉬는 자세 방향(tests/bone_axes.gd 12-22).
# 걷기·달리기에선 손이 내려가 옆에 든 모양이 된다(방패 전용 서기 동작은 아직 없음).
SHIELD_N = Vector((0.84, -0.30, 0.45)).normalized()
SHIELD_U = (Vector((-0.54, -0.49, 0.68)) - SHIELD_N * Vector((-0.54, -0.49, 0.68)).dot(SHIELD_N)).normalized()
SHIELD_S = SHIELD_U.cross(SHIELD_N).normalized()   # 세계 왼쪽(+x)으로 감 → 몸 가운데로 옮길 땐 −


def _cap_w(side: str) -> dict:
    """어깨 판 무게: 빗장뼈·위팔 반반(위팔에만 붙이면 팔을 내린 칼 서기에서 판이 옆으로 누워 고리처럼 보였다)."""
    return {f"clavicle_{side}": 0.5, f"upperarm_{side}": 0.5}


def extras_garrison(arm, body) -> list:
    """녹아든 병사(수비대 망자 기본 근접): 가슴을 비스듬히 두른 합금판 · 왼어깨 큰 판 · 오른 아래팔 판 · 머리 뒤를 덮은 판 +
    장창(T자 쉬는 자세에서 쥔 칼 방향 = 앞 −y, 앞 1.45m·뒤 0.45m). 판은 외투(3.2cm) 위로 띄움."""
    out = []
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    bm = bmesh.new()
    rb = bmesh.new()
    f, lo = _torso_plate(bm, body, s1.z + 0.04, s3.z + 0.1, -0.9, 1.5, 0.05, 0.02, 11)
    _fuse_shards(rb, f, lo, 14, 12, 4)
    out.append(_obj("Garrison_Chest", bm, PLATE_MATS, arm, {"spine_02": 0.5, "spine_03": 0.5}))
    bm = bmesh.new()
    f, lo = _shoulder_cap(bm, arm, body, "l", 0.05, 0.018, 13, 1.15)
    out.append(_obj("Garrison_Shoulder_l", bm, PLATE_MATS, arm, _cap_w("l")))
    _fuse_shards(rb, f, lo, 12, 14, 2, 0.8)
    bm = bmesh.new()
    f, lo = _forearm_plate(bm, arm, body, "r", 0.045, 0.015, 15)
    out.append(_obj("Garrison_Arm_r", bm, PLATE_MATS, arm, {"lowerarm_r": 1.0}))
    # 머리: 왼쪽 뒤통수~정수리에만 녹아 붙은 판 조각(투구가 아니라 조각 — 12-22 첫 판의 둥근 투구는 기사처럼 읽혔다).
    # 오른쪽은 맨머리, 얼굴은 드러남(감염자 호박빛 눈)
    hb, hc, rx, ry, top = _head_frame(arm, body)
    bm = bmesh.new()
    hf = _dome(hc, Vector((0, 0, 1)), Vector((0, 1, 0)), lambda az, el: (rx * abs(math.sin(az)) + ry * abs(math.cos(az))) * 0.98 + 0.012,
               -0.5, 2.0, -0.2, 1.45, sink=0.01)
    lo2, hi2 = _melt(10, 16, 0.35, 0.1, 2)
    _patch(bm, hf, 10, 4, 0.014, 0, lo2, hi2)
    _patch(bm, _sub(hf, 0.3, 0.75, 0.55, 0.58, 0.014), 6, 1, 0.003, 1)
    out.append(_obj("Garrison_Helm", bm, PLATE_MATS, arm, {hb: 1.0}))
    out.append(_obj("Garrison_Shards", rb, ["ghoul_rune"], arm, {"spine_03": 1.0}))
    bm = bmesh.new()
    _spear(bm, _hand_grip(arm, "r"), Vector((0, -1, 0)), 0.45, 1.45, 17)
    out.append(_obj("Garrison_Spear", bm, ["foe_iron", "foe_alloy", "foe_glow_gold"], arm, {"hand_r": 1.0}))
    return out


def _bow(bm, grip: Vector, fwd: Vector, along: Vector, half: float) -> None:
    """고대 합금 활: 손잡이(검은 석재) + 위아래 날개(흰빛 합금, 끝이 앞으로 휨) + 시위. along = 날개 방향, fwd = 겨누는 쪽.
    재질 0 석재 · 1 합금 · 2 금빛 · 3 시위(가죽)."""
    _box(bm, grip, Vector((0.035, 0.035, 0.14)) if abs(along.z) > 0.9 else Vector((0.035, 0.14, 0.035)), Matrix.Identity(3), 0, bevel=0.006)
    for s in (1, -1):
        pts = []
        for k in range(7):
            t = k / 6
            # 손잡이 → 날개 중간까지는 뒤로 젖고(시위 쪽), 끝은 앞으로 휨(되굽은 활)
            back = -0.12 * math.sin(t * math.pi * 0.8) + 0.06 * max(0.0, t - 0.75) / 0.25
            pts.append(grip + along * s * (0.06 + t * half) + fwd * back)
        for p0, p1 in zip(pts, pts[1:]):
            _cyl(bm, p0, p1, 0.024, 0.017, 6, 1)   # 12-22: 0.016은 쿼터뷰 거리에서 실처럼 사라졌다
        _cyl(bm, pts[2], pts[4], 0.027, 0.027, 6, 2)   # 날개 가운데 금빛 회로 띠
    t_up = grip + along * (0.06 + half) + fwd * 0.06
    t_dn = grip - along * (0.06 + half) + fwd * 0.06
    nock = grip - fwd * 0.16
    _cyl(bm, t_up, nock, 0.003, 0.003, 4, 3)
    _cyl(bm, nock, t_dn, 0.003, 0.003, 4, 3)


def extras_garrison_archer(arm, body) -> list:
    """수비대 궁수: 두건·어깨 망토·외투 + 오른어깨 판 · 왼 아래팔(활 팔) 판 · 등 화살통 + 왼손 고대 합금 활(T자에서 날개 = 위아래 z,
    겨누는 쪽 = 왼팔이 뻗은 +x — 활 겨눔 동작에서 세로로 섬)."""
    out = []
    bm = bmesh.new()
    rb = bmesh.new()
    f, lo = _shoulder_cap(bm, arm, body, "r", 0.06, 0.016, 21)
    _fuse_shards(rb, f, lo, 12, 22, 2, 0.8)
    out.append(_obj("Archer_Shoulder_r", bm, PLATE_MATS, arm, _cap_w("r")))
    bm = bmesh.new()
    f, lo = _forearm_plate(bm, arm, body, "l", 0.045, 0.014, 23)
    out.append(_obj("Archer_Bracer_l", bm, PLATE_MATS, arm, {"lowerarm_l": 1.0}))
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    bm = bmesh.new()
    f, lo = _torso_plate(bm, body, s3.z - 0.02, s3.z + 0.12, -1.3, -0.1, 0.05, 0.016, 24, lines=1)
    _fuse_shards(rb, f, lo, 14, 25, 2, 0.8)
    out.append(_obj("Archer_Chest", bm, PLATE_MATS, arm, {"spine_03": 1.0}))
    out.append(_obj("Archer_Shards", rb, ["ghoul_rune"], arm, {"spine_03": 1.0}))
    grip = _hand_grip(arm, "l")
    bm = bmesh.new()
    # 활 겨눔·사냥꾼 서기/걷기/달리기(h_*)에서 왼주먹의 쉬는 자세 −y가 세계 위, +x가 겨누는 앞(tests/bone_axes.gd 12-22)
    _bow(bm, grip, Vector((1, 0, 0)), Vector((0, 1, 0)), 0.6)
    out.append(_obj("Archer_Bow", bm, ["foe_stone", "foe_alloy", "foe_glow_gold", "foe_leather"], arm, {"hand_l": 1.0}))
    # 등 화살통(오른 어깨 뒤로 비스듬히): 가죽 통 + 합금 띠 + 화살 깃 여섯
    back_y = max(v.co.y for v in body.data.vertices if abs(v.co.z - s3.z) < 0.08 and abs(v.co.x) < 0.1)
    bm = bmesh.new()
    tilt = Matrix.Rotation(math.radians(-25), 3, "Y")
    qc = Vector((-0.02, back_y + 0.09, s3.z - 0.05))
    a, b = qc - tilt @ Vector((0, 0, 0.26)), qc + tilt @ Vector((0, 0, 0.2))
    _cyl(bm, a, b, 0.055, 0.06, 8, 0)
    for k in (0.15, 0.85):
        p = a.lerp(b, k)
        _cyl(bm, p - tilt @ Vector((0, 0, 0.015)), p + tilt @ Vector((0, 0, 0.015)), 0.064, 0.064, 8, 1)
    for i in range(6):
        p = b + tilt @ Vector((math.cos(i * 1.1) * 0.03, math.sin(i * 1.1) * 0.03, 0.0))
        _cyl(bm, p - tilt @ Vector((0, 0, 0.05)), p + tilt @ Vector((0, 0, 0.13)), 0.005, 0.005, 4, 2)
        _box(bm, p + tilt @ Vector((0, 0, 0.1)), Vector((0.004, 0.03, 0.06)), tilt, 3)
    out.append(_obj("Archer_Quiver", bm, ["foe_leather", "foe_alloy", "foe_iron", "ghoul_rags"], arm, {"spine_03": 1.0}))
    return out


def _slab_shield(bm, c: Vector, normal: Vector, up: Vector, w: float, h: float, t: float, broken: float, seed: int) -> None:
    """고대 석재 방패·성문 짝: 검은 석재 판 + 흰빛 합금 테 + 금빛 회로(세로 셋·가로 둘). broken > 0이면 위 한쪽 모서리가 부서짐
    (판을 세로 띠 여섯으로 나눠 한쪽으로 갈수록 낮고 들쭉날쭉하게). 재질 0 석재 · 1 합금 · 2 빛 회로."""
    n = normal.normalized()
    u = up.normalized()
    s = u.cross(n).normalized()
    rot = Matrix((s, u, n)).transposed()   # 지역 x = 옆, y = 위, z = 앞(바깥)
    rng = random.Random(seed)
    cols = 6 if broken <= 0.0 else 11
    tops = []
    for i in range(cols):
        k = i / (cols - 1)
        cut = broken * max(0.0, (k - 0.35) / 0.65) ** 1.1 * h
        # 부서진 쪽은 띠마다 높이를 크게 흔들어 계단이 아니라 깨진 금으로 읽히게(12-22 2판: 고른 계단 = 막대그래프)
        tops.append(h * 0.5 - cut + (rng.uniform(-0.09, 0.06) * h if cut > 0.01 else 0.0))
    cw = w / cols
    for i in range(cols):
        x = -w * 0.5 + cw * (i + 0.5)
        y0, y1 = -h * 0.5, tops[i]
        if broken > 0.0 and tops[i] < h * 0.5 - 0.01:
            # 깨진 띠 끝: 비스듬히 잘린 쐐기(옆 띠 쪽으로 기울어짐)
            vs = _box(bm, c + rot @ Vector((x, (y0 + y1) * 0.5, 0)), Vector((cw * 1.002, y1 - y0, t)), rot, 0)
            tilt = rng.uniform(-0.6, 0.6) * cw
            for v in vs:
                loc = rot.transposed() @ (v.co - c)
                if loc.y > (y0 + y1) * 0.5:
                    v.co += rot @ Vector((0, tilt * (1 if loc.x > x else -1) * 0.5, 0))
        else:
            _box(bm, c + rot @ Vector((x, (y0 + y1) * 0.5, 0)), Vector((cw * 1.002, y1 - y0, t)), rot, 0)
    # 합금 테: 아래 · 양옆 · 남은 위 테
    _box(bm, c + rot @ Vector((0, -h * 0.5, 0)), Vector((w + 0.03, 0.045, t + 0.02)), rot, 1, bevel=0.006)
    _box(bm, c + rot @ Vector((-w * 0.5, 0, 0)), Vector((0.045, h, t + 0.02)), rot, 1, bevel=0.006)
    right_top = tops[-1]
    _box(bm, c + rot @ Vector((w * 0.5, (-h * 0.5 + right_top) * 0.5, 0)), Vector((0.045, right_top + h * 0.5, t + 0.02)), rot, 1, bevel=0.006)
    keep = sum(1 for tp in tops if tp > h * 0.5 - 0.02)
    if keep:
        tw = cw * keep
        _box(bm, c + rot @ Vector((-w * 0.5 + tw * 0.5, h * 0.5, 0)), Vector((tw + 0.03, 0.045, t + 0.02)), rot, 1, bevel=0.006)
    # 가운데 합금 띠(가로) + 금빛 회로(앞면에서 2mm 솟음): 세로 셋, 가로 둘(부서진 데서 끊김)
    _box(bm, c + rot @ Vector((0, -h * 0.08, 0)), Vector((w, 0.035, t + 0.014)), rot, 1)
    zf = t * 0.5 + 0.002
    for i, x in enumerate((-w * 0.28, 0.0, w * 0.28)):
        col = min(cols - 1, int((x + w * 0.5) / cw))
        y1 = min(h * 0.42, tops[col] - 0.03)
        _box(bm, c + rot @ Vector((x, (-h * 0.42 + y1) * 0.5, zf)), Vector((0.012, y1 + h * 0.42, 0.004)), rot, 2)
    for y in (h * 0.22, -h * 0.3):
        xs = [(-w * 0.5 + cw * (i + 0.5)) for i in range(cols) if tops[i] > y + 0.04]
        if xs:
            _box(bm, c + rot @ Vector(((xs[0] + xs[-1]) * 0.5, y, zf)), Vector((xs[-1] - xs[0] + cw * 0.6, 0.012, 0.004)), rot, 2)
    # 일식 고리(잃은 해 문양) 가운데 위
    rc = c + rot @ Vector((-w * 0.12, h * 0.18, zf))
    for i in range(12):
        a0, a1 = math.tau * i / 12, math.tau * (i + 1) / 12
        _cyl(bm, rc + rot @ Vector((math.cos(a0) * w * 0.14, math.sin(a0) * w * 0.14, 0)),
             rc + rot @ Vector((math.cos(a1) * w * 0.14, math.sin(a1) * w * 0.14, 0)), 0.008, 0.008, 4, 2)


def extras_faceless(arm, body) -> list:
    """얼굴 없는 방패병: 얼굴을 덮어 녹아 붙은 매끈한 합금 가면(눈구멍 없음, 가운데 금빛 세로 선 하나) · 정수리 판 · 두 어깨 판 · 가슴판 +
    왼손 고대 석재 방패(0.62×1.1, T자에서 왼주먹 앞 +x를 향함) · 오른손 부러진 짧은 합금 날."""
    out = []
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    rb = bmesh.new()
    bm = bmesh.new()
    f, lo = _torso_plate(bm, body, s1.z + 0.02, s3.z + 0.12, -1.35, 1.35, 0.05, 0.022, 31)
    _fuse_shards(rb, f, lo, 14, 32, 3)
    out.append(_obj("Faceless_Chest", bm, PLATE_MATS, arm, {"spine_02": 0.5, "spine_03": 0.5}))
    for side, seed in (("l", 33), ("r", 34)):
        bm = bmesh.new()
        f, lo = _shoulder_cap(bm, arm, body, side, 0.05, 0.02, seed, 1.1)
        out.append(_obj(f"Faceless_Shoulder_{side}", bm, PLATE_MATS, arm, _cap_w(side)))
    hb, hc, rx, ry, top = _head_frame(arm, body)
    bm = bmesh.new()
    # 가면: 얼굴 앞 반구(턱 아래 ~ 이마 위), 아래 끝은 목으로 흘러내림 — 눈·코·입이 모두 덮임
    mf = _dome(hc + Vector((0, 0.0, -0.01)), Vector((0, 0, 1)), Vector((0, -1, 0)),
               lambda az, el: (rx * abs(math.sin(az)) + ry * abs(math.cos(az))) * 1.0 + 0.016 - 0.01 * math.sin(el),
               -1.35, 1.35, -1.0, 1.2, sink=0.008)
    lo2, hi2 = _melt(12, 35, 0.25, 0.0, 3)
    _patch(bm, mf, 12, 6, 0.012, 0, lo2, hi2)
    _patch(bm, _sub(mf, 0.493, 0.507, 0.25, 0.9, 0.012), 1, 6, 0.003, 1)   # 가운데 금빛 세로 선
    hf = _dome(hc, Vector((0, 0, 1)), Vector((0, 1, 0)), lambda az, el: (rx * abs(math.sin(az)) + ry * abs(math.cos(az))) * 0.98 + 0.012,
               -1.9, 1.9, 0.0, 1.4, sink=0.008)
    lo3, hi3 = _melt(10, 36, 0.3, 0.0, 2)
    _patch(bm, hf, 10, 3, 0.012, 0, lo3, hi3)
    out.append(_obj("Faceless_Mask", bm, PLATE_MATS, arm, {hb: 1.0}))
    _fuse_shards(rb, mf, lo2, 12, 37, 2, 0.6)
    out.append(_obj("Faceless_Shards", rb, ["ghoul_rune"], arm, {"spine_03": 1.0}))
    grip = _hand_grip(arm, "l")
    bm = bmesh.new()
    _slab_shield(bm, grip + SHIELD_N * 0.07 - SHIELD_S * 0.08, SHIELD_N, SHIELD_U, 0.62, 1.1, 0.05, 0.0, 38)
    out.append(_obj("Faceless_Shield", bm, ["foe_stone", "foe_alloy", "foe_glow_gold"], arm, {"hand_l": 1.0}))
    grip = _hand_grip(arm, "r")
    bm = bmesh.new()
    fwd = Vector((0, -1, 0))
    _cyl(bm, grip - fwd * 0.12, grip + fwd * 0.06, 0.018, 0.018, 6, 0)
    _box(bm, grip + fwd * 0.08, Vector((0.12, 0.03, 0.03)), Matrix.Identity(3), 1, bevel=0.005)
    _box(bm, grip + fwd * 0.34, Vector((0.06, 0.48, 0.012)), Matrix.Identity(3), 1, bevel=0.004)
    _box(bm, grip + fwd * 0.32, Vector((0.008, 0.4, 0.016)), Matrix.Identity(3), 2)
    out.append(_obj("Faceless_Blade", bm, ["foe_iron", "foe_alloy", "foe_glow_gold"], arm, {"hand_r": 1.0}))
    return out


def extras_gatebearer(arm, body) -> list:
    """교대 없는 문지기 드랄(보스, 고유 색 = 보초 신호 연둣빛): 키 크고 어깨 넓은 병사 몸 + 외투 + 녹아든 판(가슴·두 어깨 크게·아래팔) +
    정수리에서 뒤로 솟은 검은 석재 볏(위에서 내려다보는 카메라에 가장 먼저 읽히는 실루엣) + 왼손 부러진 합금 성문 한 짝
    (0.66×1.25, 위 오른쪽 모서리가 부서짐) + 오른손 부러진 성문 빗장(합금 들보). 문지기(두건·등 비석·사슬)와 겹치는 것은 쓰지 않는다."""
    out = []
    s3, _ = _bone(arm, "spine_03")
    s1, _ = _bone(arm, "spine_01")
    rb = bmesh.new()
    G3 = ["foe_alloy", "foe_glow_drall"]
    bm = bmesh.new()
    f, lo = _torso_plate(bm, body, s1.z - 0.02, s3.z + 0.14, -1.5, 1.5, 0.05, 0.026, 41, lines=2)
    _fuse_shards(rb, f, lo, 14, 42, 4)
    out.append(_obj("Drall_Chest", bm, G3, arm, {"spine_02": 0.5, "spine_03": 0.5}))
    for side, seed in (("l", 43), ("r", 44)):
        bm = bmesh.new()
        f, lo = _shoulder_cap(bm, arm, body, side, 0.05, 0.026, seed, 1.35)
        # 어깨 판 위 겹판(위로 솟은 턱): 넓은 어깨가 위에서도 읽히게
        a, b = _bone(arm, f"upperarm_{side}")
        sx = 1.0 if side == "l" else -1.0
        ridge = a + (b - a).normalized() * 0.02 + Vector((0, 0, 0.13))
        _box(bm, ridge, Vector((0.06, 0.2, 0.05)), Matrix.Rotation(math.radians(-20 * sx), 3, "Y"), 0, bevel=0.01)
        out.append(_obj(f"Drall_Shoulder_{side}", bm, G3, arm, _cap_w(side)))
        _fuse_shards(rb, f, lo, 12, seed + 10, 2)
    for side, seed in (("l", 45), ("r", 46)):
        bm = bmesh.new()
        _forearm_plate(bm, arm, body, side, 0.045, 0.02, seed)
        out.append(_obj(f"Drall_Arm_{side}", bm, G3, arm, {f"lowerarm_{side}": 1.0}))
    hb, hc, rx, ry, top = _head_frame(arm, body)
    bm = bmesh.new()
    hf = _dome(hc, Vector((0, 0, 1)), Vector((0, 1, 0)), lambda az, el: (rx * abs(math.sin(az)) + ry * abs(math.cos(az))) * 0.98 + 0.013,
               -2.2, 2.2, -0.3, 1.4, sink=0.01)
    lo2, hi2 = _melt(12, 47, 0.3, 0.0, 2)
    _patch(bm, hf, 12, 4, 0.016, 0, lo2, hi2)
    # 볏: 이마 위에서 뒤통수 너머로 굽어 솟은 검은 석재 지느러미(합금 테 + 연둣빛 회로)
    pts = []
    for k in range(9):
        t = k / 8
        ang = math.radians(25 + 165 * t)   # 이마 위(25°)에서 뒤통수 아래(190°)까지 — 얼굴 앞으로는 내려오지 않게
        pts.append(hc + Vector((0, -math.cos(ang) * (ry + 0.01), math.sin(ang) * (ry + 0.01) + 0.01)))
    heights = [0.07, 0.15, 0.22, 0.27, 0.28, 0.25, 0.19, 0.12, 0.05]
    vs = []
    for p, hgt in zip(pts, heights):
        outward = (p - hc).normalized()
        vs.append((p, p + outward * hgt))
    for (a0, a1), (b0, b1) in zip(vs, vs[1:]):
        q = [bm.verts.new(a0 + Vector((0.034, 0, 0))), bm.verts.new(b0 + Vector((0.034, 0, 0))),
             bm.verts.new(b1 + Vector((0.014, 0, 0))), bm.verts.new(a1 + Vector((0.014, 0, 0)))]
        r = [bm.verts.new(a0 + Vector((-0.034, 0, 0))), bm.verts.new(b0 + Vector((-0.034, 0, 0))),
             bm.verts.new(b1 + Vector((-0.014, 0, 0))), bm.verts.new(a1 + Vector((-0.014, 0, 0)))]
        bm.faces.new(q).material_index = 2
        bm.faces.new(list(reversed(r))).material_index = 2
        bm.faces.new((q[2], q[3], r[3], r[2])).material_index = 0   # 바깥 날 = 합금 테
        bm.faces.new((q[0], q[1], r[1], r[0])).material_index = 2
    for (p0, p1), (p2, p3) in zip(vs, vs[1:]):
        for sx in (1, -1):   # 볏 양옆 연둣빛 회로
            _cyl(bm, p0.lerp(p1, 0.55) + Vector((0.026 * sx, 0, 0)), p2.lerp(p3, 0.55) + Vector((0.026 * sx, 0, 0)), 0.006, 0.006, 4, 1)
    out.append(_obj("Drall_Crest", bm, ["foe_alloy", "foe_glow_drall", "foe_stone"], arm, {hb: 1.0}))
    out.append(_obj("Drall_Shards", rb, ["ghoul_rune"], arm, {"spine_03": 1.0}))
    grip = _hand_grip(arm, "l")
    bm = bmesh.new()
    gc = grip + SHIELD_N * 0.09 - SHIELD_S * 0.12
    _slab_shield(bm, gc, SHIELD_N, SHIELD_U, 0.66, 1.25, 0.07, 0.45, 48)
    # 문짝 경첩 고리 둘(문이었다는 표시): 오른쪽(몸 가운데 쪽) 세로 테에
    for k in (-0.42, 0.3):
        p = gc - SHIELD_S * 0.36 + SHIELD_U * k
        _cyl(bm, p - SHIELD_U * 0.05, p + SHIELD_U * 0.05, 0.032, 0.032, 8, 1)
    out.append(_obj("Drall_Gate", bm, ["foe_stone", "foe_alloy", "foe_glow_drall"], arm, {"hand_l": 1.0}))
    grip = _hand_grip(arm, "r")
    bm = bmesh.new()
    fwd = Vector((0, -1, 0))
    # 빗장 들보(앞 0.78·뒤 0.17): 검은 석재 몸 + 흰빛 합금 띠 셋 + 연둣빛 회로 — 합금 아래팔 판과 한 덩이로 읽히지 않게 몸은 어둡게(12-22 2판)
    _box(bm, grip + fwd * 0.3, Vector((0.085, 0.95, 0.085)), Matrix.Identity(3), 1, bevel=0.01)
    for k in (-0.05, 0.42, 0.7):
        _box(bm, grip + fwd * k, Vector((0.1, 0.05, 0.1)), Matrix.Identity(3), 0, bevel=0.008)
    _box(bm, grip + fwd * 0.3 + Vector((0, 0, 0.044)), Vector((0.012, 0.7, 0.004)), Matrix.Identity(3), 2)
    # 부러진 끝: 비스듬히 깨진 조각
    _box(bm, grip + fwd * 0.8 + Vector((0.01, 0, 0.0)), Vector((0.07, 0.08, 0.06)), Matrix.Rotation(0.5, 3, "X"), 1, bevel=0.006)
    out.append(_obj("Drall_Bar", bm, ["foe_alloy", "foe_stone", "foe_glow_drall"], arm, {"hand_r": 1.0}))
    return out


EXTRAS = {"gatekeeper": extras_gatekeeper, "morc": extras_morc, "priest": extras_priest, "xbow": extras_xbow,
          "lamp": extras_lamp, "lampkeeper": extras_lampkeeper, "garrison": extras_garrison,
          "garrison_archer": extras_garrison_archer, "faceless": extras_faceless, "gatebearer": extras_gatebearer}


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
