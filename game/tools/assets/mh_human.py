"""사람 적(사슬 약탈단) 몸을 실사 원본에서(g1.3.66) — Blender(bpy)로 실행.

  <bpy python> -I mh_human.py --mh <MakeHuman data 폴더> --ref <옛 ghoul_m.glb(뼈대·무게 기준)> --out <새 glb> [--hood] [--preview <폴더>]

왜: 그래픽 진단 원인 4 「사람·크리처는 CC0 마네킹을 바꿔 입힌 것」, 세계관 v0.7 「룬을 악용하는 인간 조직」이 지상·지하에 —
약탈자·노예상이 야영지 사람(Quaternius 저다각 몸)을 그대로 빌려 써서 적인데도 장난감처럼 보였다.

무엇을(감염자 g1.3.65와 같은 방법 — mh_ghoul.py 도구를 같이 씀):
- 몸 = MakeHuman 기본 몸 + 다부진 남성 모양(근육 중간~최대) + 찌푸린 얼굴(mh_base.RAIDER_TARGETS).
- 옷 = MakeHuman 타이츠 도우미 껍질 → 긴 소매 웃옷·바지(손은 드러냄), 치마 도우미 → 허리에서 무릎까지 늘어진 가죽 앞뒤 자락(찢긴 단),
  무릎 아래 몸 면 → 장화(재질만 바꿈). --hood면 머리·목 둘레(얼굴 앞은 비움)를 띄워 두건.
- 뼈대·무게 = 옛 감염자와 같은 뼈대(주인공 뼈대) → 사람 동작(regular_a·heavy_a·걷기)을 그대로 쓴다.
재질: raider_skin · raider_cloth · raider_leather · raider_eyes (질감은 mh_skin_tex.py가 3D 자리에서 굽는다).

g1.3.87 야영지 사람 옷(컨셉 대조표 6줄 · 시안 j01 세라 · j03 가면 행상인 · i02b·i04b·i05b 방랑자): 예전 야영지 사람은
타이츠 껍질을 1cm 띄운 '쫄쫄이' 몸이었다 → 옷 모양을 시안대로 갈래를 나눈다.
- 모든 야영지 사람: 바지는 무릎께가 불룩하고 장화 속으로 들어가게, 소매는 팔꿈치 아래가 헐렁하게(lift가 마디를 따라 달라짐).
- --coat(방랑자 긴 외투): 종아리 중간까지 오는 앞트임 외투(camp_coat — 기름 먹인 갈색 천) + 가슴 V트임 + 두툼한 목도리 + 어깨에서
  반대 허리로 내려가는 가죽끈.
- --robe(긴 옷): 발목까지 오는 긴 옷 + 아래로 넓어지는 종 소매. kind elder_f(세라)는 늙은 여자 몸 + 등으로 넘긴 두건(고깔 주름) + 흰 머리.
- --deep(행상인): 얼굴 앞으로 튀어나온 깊은 두건 + 허리까지 오는 겹 망토 + 무릎까지 오는 앞트임 덧옷.
- --apron(대장장이): 가슴~무릎 가죽 앞치마.
"""
from __future__ import annotations

import argparse
import math
import os
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402
import mh_ghoul as MG  # noqa: E402
from mh_base import CAMP_F_TARGETS, CAMP_M_TARGETS, ELDER_F_TARGETS, RAIDER_TARGETS, fitted_body  # noqa: E402

DECIMATE = 0.42
# 몸 종류별 재질 이름(g1.3.68 야영지 사람 추가). 야영지 사람은 게임이 사람마다 색을 곱하는 이름을 쓴다:
# 옷 = npc_cloth*(tint_cloth), 살갗 = hero_skin·머리카락 = hero_hair(tint_look).
# g1.3.87: 외투(coat) = camp_coat — 게임이 사람마다 따로 물들인다(tint_coat). 안에 입은 옷·목도리는 npc_cloth(tint_cloth).
_CAMP = {"skin": "hero_skin", "cloth": "npc_cloth_mh", "leather": "camp_leather", "eyes": "camp_eyes", "hair": "hero_hair",
         "coat": "camp_coat"}
MATS = {
    "raider": {"skin": "raider_skin", "cloth": "raider_cloth", "leather": "raider_leather", "eyes": "raider_eyes", "hair": "raider_cloth",
               "coat": "raider_leather"},
    "camp_m": _CAMP,
    "camp_f": _CAMP,
    "elder_f": _CAMP,
}
EXTRA = None   # g1.3.129 mh_foes.py: 종류마다 덧붙이는 것(석판·투구·무기 …) — (뼈대, 몸) → 쉬는 자세로 뼈에 붙인 메시 목록
KIND_TARGETS = {"raider": RAIDER_TARGETS, "camp_m": CAMP_M_TARGETS, "camp_f": CAMP_F_TARGETS, "elder_f": ELDER_F_TARGETS}


def _kd(o):
    o.data.update()
    kd = KDTree(len(o.data.vertices))
    for v in o.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    return kd


def _float_off(shell, body, kd, gap: float) -> None:
    """껍질을 가장 가까운 몸 꼭짓점 법선 쪽으로 gap만큼 띄운다(도우미 껍질 면 방향은 믿을 수 없음)."""
    for v in shell.data.vertices:
        co, i, _d = kd.find(v.co)
        nb = body.data.vertices[i].normal
        v.co = v.co + nb * max(0.0, gap - (v.co - co).dot(nb))


def _float_fn(shell, body, kd, gap) -> None:
    """_float_off의 자리마다 다른 띄움(gap(꼭짓점) m) — 헐렁한 소매·불룩한 바지(g1.3.87)."""
    for v in shell.data.vertices:
        co, i, _d = kd.find(v.co)
        nb = body.data.vertices[i].normal
        g = gap(v.co)
        v.co = v.co + nb * max(0.0, g - (v.co - co).dot(nb))


def _float_radial(o, body, kd, cy: float, gap: float, min_gap: float = 0.012) -> None:
    """치마·외투 자락(g1.3.87): 몸 법선 쪽으로 띄우면 두 다리 사이 가운데 꼭짓점이 안쪽 허벅지 법선(옆)으로 밀려 서로 엇갈려
    면이 뒤집혔다(긴 옷 앞 가운데 구멍) → 몸 가운데 세로축에서 바깥으로 띄우고, 몸에 너무 가까운 곳만 법선으로 조금 더."""
    for v in o.data.vertices:
        d = Vector((v.co.x, v.co.y - cy, 0.0))
        if d.length > 1e-4:
            v.co += d.normalized() * gap
    _float_off(o, body, kd, min_gap)


def _snap_boundary(o, fn) -> None:
    """열린 가장자리 꼭짓점을 fn(자리) → 새 자리(None이면 그대로)로 — 면을 지워 낸 트임의 계단 모양을 곧은 선으로."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for v in bm.verts:
        if v.is_boundary:
            q = fn(v.co.copy())
            if q is not None:
                v.co = q
    bm.to_mesh(o.data)
    bm.free()


def _seg(p, a, b):
    """점 p와 선분 a-b 사이 거리, 선분 위 비율 t(0~1)."""
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-9, ab.length_squared)))
    return (p - (a + ab * t)).length, t


def _limb_t(p, j: dict, limb: str):
    """팔(limb "arm": 어깨 0 → 팔꿈치 1 → 손목 2) · 다리("leg": 엉덩이 0 → 무릎 1 → 발목 2) 위 자리와 거리. 가까운 쪽 팔다리."""
    names = {"arm": ("shoulder", "elbow", "hand"), "leg": ("upper-leg", "knee", "ankle")}[limb]
    best = (9.0, 0.0)
    for s in ("l", "r"):
        a, b, c = (j[f"joint-{s}-{n}"] for n in names)
        d1, t1 = _seg(p, a, b)
        d2, t2 = _seg(p, b, c)
        cand = (d1, t1) if d1 < d2 else (d2, 1.0 + t2)
        if cand[0] < best[0]:
            best = cand
    return best[1], best[0]


def _smooth(e0: float, e1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def _on_arm(p, j: dict) -> float:
    """팔 위인 정도(0 몸통 ~ 1 팔): 어깨 관절보다 바깥 + 팔 선에 가까움. 겨드랑이 몸통 옆면은 0 쪽으로 부드럽게."""
    sx = abs(j["joint-l-shoulder"].x)
    _t, d = _limb_t(p, j, "arm")
    return _smooth(sx - 0.05, sx + 0.01, abs(p.x)) * _smooth(0.11, 0.07, d)


def _subdivide(o, cuts: int = 1) -> None:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    bm.to_mesh(o.data)
    bm.free()


def _hem(o, hem_z: float, seed: int, amp: float = 0.025) -> None:
    """천 아랫단을 들쭉날쭉하게(닳은 단): hem_z 둘레 아래 면을 지운다."""
    ph = [seed * 1.7, seed * 2.9, seed * 0.6]
    _delete_faces(o, lambda c: c.z < hem_z + amp * (math.sin(math.atan2(c.y, c.x) * 7 + ph[0]) * 0.6
                                                    + math.sin(math.atan2(c.y, c.x) * 13 + ph[1]) * 0.4))


def _delete_faces(o, pred) -> None:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [f for f in bm.faces if pred(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(o.data)
    bm.free()


def _hood(body, joints: dict, name: str, mat: str = "raider_cloth", lift0: float = 0.028):
    """머리·목 둘레 껍질(얼굴 앞은 비움) → 두건. 몸 면을 복사해 바깥으로 띄운다."""
    neck_z = joints["neck"].z
    head = joints["head"]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    keep = set()
    for f in bm.faces:
        c = f.calc_center_median()
        if c.z < neck_z - 0.05:
            continue
        d = c - head
        face_front = f.normal.y < -0.15 and abs(d.x) < 0.095 and (head.z - 0.1) < c.z < (head.z + 0.09)   # 턱 ~ 눈썹 위, 볼까지
        if not face_front:
            keep.add(f)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
    bm.normal_update()
    for v in bm.verts:
        lift = lift0 + 0.02 * max(0.0, (v.co.z - head.z) / 0.15)   # 정수리 쪽을 더 띄워 천이 뜬 듯
        v.co += v.normal * lift
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(H._material(mat))
    return o


def _deep_hood(joints: dict, name: str, mat: str, deep: float = 0.07):
    """깊은 두건(g1.3.87 가면 행상인, 시안 j03): 머리를 넉넉히 감싸는 타원 자루 + 위 뒤로 솟은 고깔 + 얼굴 앞으로 deep(m)
    내민 타원 테 — 얼굴이 그늘 속에 묻히고 가면만 떠 보이게. 몸 면을 띄운 두건은 귀·눈구석 굴곡이 구김 꽃으로 남아
    테를 내밀면 천이 얼굴을 가로질렀다 → 몸과 따로 짓는다. 아래는 목 밑까지 내려 어깨 망토 속으로 들어간다."""
    head = joints["head"]
    neck_z = joints["neck"].z
    c = Vector((head.x, head.y, head.z + 0.025))   # MakeHuman 머리 관절 = 코 높이, 코끝은 관절 앞 12cm · 정수리 +16cm
    rad = Vector((0.13, 0.165, 0.165))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=1.0)
    kill = []
    for f in bm.faces:
        n = f.calc_center_median()
        z = c.z + n.z * rad.z
        if n.y < -0.5 and head.z - 0.125 < z < head.z + 0.11 and abs(n.x) < 0.75:
            kill.append(f)   # 얼굴 구멍
        elif n.z < -0.55:
            kill.append(f)   # 자루 밑(목)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    mx, mz = head.x, head.z + 0.005
    rx, rz = 0.1, 0.125
    y_rim = head.y - 0.125 - deep * 0.75   # 코끝보다 약 5cm 앞
    for v in bm.verts:
        n = v.co.copy()
        if v.is_boundary and n.y < -0.3 and n.z > -0.5:   # 얼굴 구멍 가장자리 → 얼굴 앞 타원 테(위는 뾰족)
            th = math.atan2(n.x, n.z)
            v.co = Vector((mx + rx * math.sin(th), y_rim + 0.0125 * (1.0 - math.cos(th)),
                           mz + rz * math.cos(th) + 0.035 * max(0.0, math.cos(th)) ** 8))
            continue
        low = _smooth(0.0, -0.55, n.z)
        k = 1.0 - 0.3 * low   # 아래로 갈수록 목 쪽으로 오므림
        p = Vector((c.x + n.x * rad.x * k, c.y + n.y * rad.y * k, c.z + n.z * rad.z * (1.0 + 0.6 * low)))
        tip = _smooth(0.55, 1.0, n.z) * _smooth(-0.6, 0.5, n.y)   # 위 뒤 고깔 끝
        p.z += 0.06 * tip ** 2
        p.y += 0.035 * tip ** 2
        v.co = p
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(H._material(mat, True))
    me.uv_layers.new(name="UVMap")
    return o


def _hair(body, joints: dict, name: str, mat: str, long: bool = False):
    """짧은 머리(g1.3.68 야영지 남자): 정수리·뒤통수·귀 위 옆머리 면을 복사해 조금 띄운 껍질(이마 선·귀·얼굴은 비움).
    long(g1.3.87 세라, 시안 j01): 뒤로 빗어 넘겨 목덜미에서 묶은 긴 머리 — 뒤쪽을 목 아래까지, 뒤통수를 더 부풀린다."""
    head = joints["head"]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    keep = set()
    for f in bm.faces:
        c = f.calc_center_median()
        n = f.normal
        dz = c.z - head.z
        if dz < -0.06:
            continue
        top = dz > 0.075 and not (n.y < -0.35 and dz < 0.1)             # 정수리(이마 선 앞쪽은 남김)
        back = dz > (-0.16 if long else -0.045) and n.y > 0.3             # 뒤통수 ~ 목덜미 위(긴 머리는 목 아래까지)
        side = dz > 0.03 and abs(n.x) > 0.55 and n.y > -0.25            # 귀 위 옆머리
        if top or back or side:
            keep.add(f)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
    bm.normal_update()
    for v in bm.verts:
        lift = 0.007 + 0.012 * max(0.0, min(1.0, (v.co.z - head.z - 0.04) / 0.08))
        if long:   # 목덜미 묶음: 뒤통수 아래를 동그랗게 부풀림
            lift += 0.022 * _smooth(0.07, 0.0, abs(v.co.z - (head.z - 0.07))) * _smooth(head.y, head.y + 0.06, v.co.y)
        v.co += v.normal * lift
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(H._material(mat))
    return o


def _long_skirt(o, top_z: float, hem_z: float, cx: float, cy: float, flare: float = 0.32) -> None:
    """치마 도우미(허리~무릎)를 발목 위까지 늘이고 아래로 갈수록 퍼지게(g1.3.68 야영지 여자)."""
    zs = [v.co.z for v in o.data.vertices]
    z0, z1 = min(zs), max(zs)
    # 도우미 아랫단은 두 다리 사이 가운데가 위로 파여 있다 → 둘레 각도마다 가장 낮은 곳을 단으로 보고 늘인다
    # (한 값 z0으로 늘이면 앞뒤 가운데 단에 V자 홈이 남았다, g1.3.87)
    nb = 48
    low = [z1] * nb
    ang = [int((math.atan2(v.co.y - cy, v.co.x - cx) + math.pi) / math.tau * nb) % nb for v in o.data.vertices]
    for v, b in zip(o.data.vertices, ang):
        low[b] = min(low[b], v.co.z)
    low = [min(low[(b + k) % nb] for k in range(-3, 4)) for b in range(nb)]
    for v, b in zip(o.data.vertices, ang):
        if v.co.z > top_z:
            continue
        zb = min(low[b], top_z - 0.05)
        t = (top_z - v.co.z) / max(1e-4, top_z - zb)
        nz = top_z - (top_z - hem_z) * t
        k = 1.0 + flare * max(0.0, min(1.0, t)) ** 1.6
        v.co.x = cx + (v.co.x - cx) * k
        v.co.y = cy + (v.co.y - cy) * k
        v.co.z = nz


def _shell(body, name: str, mat: str, keep, lift) -> object:
    """몸 면 일부(keep(면 가운데, 법선))를 복사해 바깥으로 띄운 껍질(lift(꼭짓점) m)."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median(), f.normal)], context="FACES")
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * lift(v.co)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.clear()
    o.data.materials.append(H._material(mat))
    return o


def _smooth_weights(o, w: list, iters: int = 12) -> list:
    """자락 무게 고르기(g1.3.87): 다리 사이 가운데 꼭짓점이 가장 가까운 옛 몸 점에 따라 왼발·오른발 무게를 번갈아 받아
    쉬는 자세로 펼 때 면이 접혔다(긴 옷 앞 가운데 단의 구멍) → 이웃 꼭짓점과 무게를 섞어 가운데는 두 다리가 반반."""
    nb = [[] for _ in o.data.vertices]
    for e in o.data.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    for _ in range(iters):
        new = []
        for i, wi in enumerate(w):
            if not nb[i]:
                new.append(wi)
                continue
            acc = {k: 0.5 * x for k, x in wi.items()}
            for j in nb[i]:
                for k, x in w[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.5 * x / len(nb[i])
            top = sorted(acc.items(), key=lambda t: -t[1])[:4]
            tot = sum(x for _, x in top)
            new.append({k: x / tot for k, x in top})
        w = new
    return w


def _flare_sleeves(o, arm, amount: float) -> None:
    """종 소매(g1.3.87 세라·행상인): 쉬는 자세(T자)에서 아래팔 소매를 팔 축에서 바깥으로 벌린다. A자 자세에서 벌리면
    손목 안쪽 천이 엉덩이에 더 가까워져 엉덩이 무게를 받는다(팔을 들면 천이 허리까지 늘어남) → 무게를 옮긴 뒤 여기서 벌린다."""
    mw = arm.matrix_world
    for s in ("l", "r"):
        b = arm.data.bones[f"lowerarm_{s}"]
        e, w = mw @ b.head_local, mw @ b.tail_local
        ax = (w - e).normalized()
        for v in o.data.vertices:
            d, t = _seg(v.co, e, w)
            if d > 0.13 or t <= 0.0 or (v.co - e).dot(ax) < 0.0:
                continue
            r = v.co - (e + (w - e) * t)
            r -= ax * r.dot(ax)
            if r.length < 1e-5:
                continue
            v.co += r.normalized() * amount * _smooth(0.1, 1.0, t) ** 1.5


def build(a) -> None:
    kind = a.kind
    M = MATS[kind]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = H._import(a.ref)
    arm = next(o for o in objs if o.type == "ARMATURE")
    arm.name = "Armature"
    ref_body = next(o for o in objs if o.type == "MESH" and o.vertex_groups)
    for o in [o for o in objs if o.type == "MESH" and o is not ref_body]:
        bpy.data.objects.remove(o)
    for m in list(bpy.data.materials):
        if m.name.startswith("ghoul_"):
            m.name = "_ref_" + m.name
    Vb, VT, faces = fitted_body(a.mh, 1.8, KIND_TARGETS[kind])
    pel = MG.joint(Vb, faces, "joint-pelvis")
    ref_pel = arm.matrix_world @ arm.data.bones["pelvis"].head_local
    Vb[:, 1] += ref_pel.y - pel.y
    joints = {n: MG.joint(Vb, faces, n) for _, a1, b1 in MG.LIMBS for n in (a1, b1)}
    joints["neck"] = MG.joint(Vb, faces, "joint-neck")
    joints["head"] = MG.joint(Vb, faces, "joint-head")
    for s in ("l", "r"):
        joints[f"hand_{s}"] = MG.joint(Vb, faces, f"joint-{s}-hand")
    body = MG.build_mesh("Raider_Body", Vb, VT, MG.group_faces(faces, "body"), M["skin"])
    eyes = MG.build_mesh("Raider_Eyes", Vb, VT, MG.group_faces(faces, "helper-l-eye") + MG.group_faces(faces, "helper-r-eye"), M["eyes"])
    suit = MG.build_mesh("Raider_Suit", Vb, VT, MG.group_faces(faces, "helper-tights"), M["cloth"])
    # 자락: 약탈단 = 가죽 앞뒤 자락, 야영지 남자 = 웃옷 아랫단(천), 야영지 여자 = 발목까지 긴 치마(천)
    flap = MG.build_mesh("Raider_Flap", Vb, VT, MG.group_faces(faces, "helper-skirt"), M["leather"] if kind == "raider" else M["cloth"])
    kd = _kd(body)
    hl, hr = joints["hand_l"], joints["hand_r"]
    knee_z = joints["joint-l-knee"].z
    ankle_z = joints["joint-l-ankle"].z
    hip_z = joints["joint-l-upper-leg"].z
    waist_z = hip_z + 0.12
    neck_z = joints["neck"].z
    neck = joints["neck"]
    cy = ref_pel.y
    camp = kind != "raider"
    robe = a.robe or kind == "elder_f"

    def suit_gap(co) -> float:
        """웃옷·바지 띄움(g1.3.87): 예전엔 어디나 1.1cm라 몸에 붙은 쫄쫄이였다 → 무릎께 불룩한 바지(장화 속으로 들어감)·
        팔꿈치 아래 헐렁한 소매·허리띠 위로 몰린 웃옷 주름. 종 소매(긴 옷)의 크게 벌어진 끝은 쉬는 자세에서 따로(_flare_sleeves)."""
        if not camp:
            return 0.011
        ta, _d = _limb_t(co, joints, "arm")
        w_arm = _on_arm(co, joints)
        tl, _dl = _limb_t(co, joints, "leg")
        on_leg = _smooth(hip_z - 0.02, hip_z - 0.12, co.z)
        sleeve = 0.011 * _smooth(0.5, 1.4, ta) * (1.0 - 0.6 * _smooth(1.75, 2.0, ta))
        trouser = 0.017 * math.sin(math.pi * max(0.0, min(1.0, (tl - 0.25) / 1.3)))
        blouse = 0.008 * _smooth(0.09, 0.0, abs(co.z - (waist_z + 0.05))) * (1.0 - w_arm)
        return 0.011 + w_arm * sleeve + on_leg * trouser + blouse

    _float_fn(suit, body, kd, suit_gap)
    if camp:
        _float_radial(flap, body, kd, cy, 0.03)
    else:
        _float_off(flap, body, kd, 0.03)
    if (kind == "camp_f" and not a.coat) or robe:
        # 저고리·긴 옷 윗도리: 허리 아래(치마 속)·손은 비움 / 치마·긴 옷: 발목 위까지
        _delete_faces(suit, lambda c: (c - hl).length < 0.075 or (c - hr).length < 0.075 or c.z < hip_z + 0.02)
        _subdivide(flap)
        if robe:   # 긴 옷(세라·행상인): 발끝을 덮을 듯 발목까지, 아래로 넓게(시안 j01·j03)
            _long_skirt(flap, max(v.co.z for v in flap.data.vertices) - 0.02, ankle_z - 0.01, 0.0, cy,
                        0.46 if kind == "elder_f" else 0.4)
            _hem(flap, ankle_z + 0.005, 3, 0.012)
        else:
            _long_skirt(flap, max(v.co.z for v in flap.data.vertices) - 0.02, ankle_z + 0.07, 0.0, cy)
        boot_z = ankle_z + 0.09
    else:
        # 웃옷·바지: 손(손목 7cm 앞)·장화 속(발목 + 13cm 아래)은 비움
        _delete_faces(suit, lambda c: (c - hl).length < 0.075 or (c - hr).length < 0.075 or c.z < ankle_z + 0.13)
        if kind == "raider":
            MG.tear(flap, knee_z + 0.05, 5, 0.75)   # 가죽 자락: 무릎 조금 위에서 찢긴 단
            boot_z = knee_z - 0.04
        elif a.coat:
            # 방랑자 긴 외투 자락(시안 i04b·i05b): 종아리 중간까지, 앞트임(아래로 갈수록 벌어짐), 닳은 단
            flap.data.materials[0] = H._material(M["coat"])
            _subdivide(flap)
            top = max(v.co.z for v in flap.data.vertices) - 0.02
            hem = (knee_z + ankle_z) * 0.5 - 0.03
            _long_skirt(flap, top, hem, 0.0, cy, 0.24)
            split = lambda z: 0.012 + 0.075 * _smooth(top, hem, z)   # noqa: E731
            _delete_faces(flap, lambda c: c.y < cy - 0.02 and abs(c.x) < split(c.z))
            _snap_boundary(flap, lambda q: Vector((math.copysign(split(q.z), q.x), q.y, q.z))
                           if q.y < cy - 0.02 and abs(q.x) < split(q.z) + 0.03 and q.z > hem + 0.04 else None)
            _hem(flap, hem + 0.01, 7)
            boot_z = (knee_z + ankle_z) * 0.5
        else:
            MG.tear(flap, (hip_z + knee_z) * 0.5 + 0.02, 9, 0.95)   # 웃옷 아랫단: 넓적다리 중간(구멍은 거의 없이)
            boot_z = (knee_z + ankle_z) * 0.5
    # 장화: 무릎(약탈단)·종아리 중간(야영지 남자)·발목(여자) 아래 몸 면을 가죽 재질로
    body.data.materials.append(H._material(M["leather"]))
    boots = 0
    for p in body.data.polygons:
        c = p.center
        if c.z < boot_z + 0.02 * math.sin(c.x * 60):
            p.material_index = 1
            boots += 1
    print("장화 면", boots, "/", len(body.data.polygons), "무릎", round(knee_z, 3))
    for o in (suit, flap):
        MG.rag_uv(o)
        o.data.materials[0].use_backface_culling = False
    # 허리띠(가죽): 허리 둘레 6cm 띠 — 치마·외투 자락 위에
    belt_lift = 0.045 if ((kind == "camp_f" and not a.coat) or robe) else (0.042 if a.coat else 0.022)
    belt = _shell(body, "Raider_Belt", M["leather"], lambda c, n: abs(c.z - waist_z) < 0.035 and abs(c.x) < 0.3,
                  lambda co: belt_lift)
    parts = [body, eyes, suit, flap, belt]
    front_v = lambda c, n, w: n.y < -0.3 and abs(c.x) < w   # noqa: E731 — 앞면 가운데
    if a.coat:
        # 외투 윗도리: 몸통(허리 ~ 목 아래) + 팔(손목 조금 위까지, 셔츠 소맷부리가 보이게), 가슴 V트임(안 셔츠가 보임)
        def coat_keep(c, n) -> bool:
            ta, _d = _limb_t(c, joints, "arm")
            on_arm = _on_arm(c, joints)
            if (c - hl).length < 0.1 or (c - hr).length < 0.1:
                return False
            if on_arm > 0.5:
                return ta < 1.82
            if not (waist_z - 0.05 < c.z < neck_z - 0.02):
                return False
            return not front_v(c, n, 0.016 + 0.07 * _smooth(waist_z, neck_z - 0.04, c.z))
        coat = _shell(body, "Camp_Coat", M["coat"], coat_keep,
                      lambda co: 0.032 + 0.01 * _on_arm(co, joints) * _smooth(0.6, 1.6, _limb_t(co, joints, "arm")[0]))
        vw = lambda z: 0.016 + 0.07 * _smooth(waist_z, neck_z - 0.04, z)   # noqa: E731
        _snap_boundary(coat, lambda q: Vector((math.copysign(vw(q.z), q.x), q.y, q.z))
                       if q.y < cy - 0.05 and abs(q.x) < vw(q.z) + 0.045 and waist_z - 0.02 < q.z < neck_z - 0.04 else None)
        parts.append(coat)
        # 두툼한 목도리: 목 둘레 ~ 어깨 위(턱 밑 앞쪽은 낮게)
        parts.append(_shell(body, "Camp_Cowl", M["cloth"],
                            lambda c, n: (neck_z - 0.1 < c.z < neck_z + (0.0 if n.y < -0.2 else 0.05)) and abs(c.x) < 0.15,
                            lambda co: 0.04 + 0.022 * _smooth(0.07, 0.0, abs(co.z - (neck_z - 0.035)))))
        # 가죽끈: 한쪽 어깨에서 반대 허리로(앞·뒤로 감김)
        sx = 1.0 if kind == "camp_m" else -1.0
        p0 = Vector((0.13 * sx, 0.0, neck_z - 0.05))
        p1 = Vector((-0.14 * sx, 0.0, waist_z - 0.02))

        def strap(c, n) -> bool:
            q = Vector((c.x, 0.0, c.z))
            d, t = _seg(q, p0, p1)
            return d < 0.02 and 0.0 < t < 1.0 and _on_arm(c, joints) < 0.3
        parts.append(_shell(body, "Camp_Strap", M["leather"], strap, lambda co: 0.046))
    if a.apron:
        # 대장장이 가죽 앞치마: 가슴받이(앞면) + 허리에서 무릎 아래까지 늘어진 앞자락(치마 도우미 앞 반쪽)
        parts.append(_shell(body, "Camp_Bib", M["leather"],
                            lambda c, n: waist_z - 0.03 < c.z < neck_z - 0.13 and front_v(c, n, 0.13), lambda co: 0.034))
        apron = MG.build_mesh("Camp_Apron", Vb, VT, MG.group_faces(faces, "helper-skirt"), M["leather"])
        _float_radial(apron, body, kd, cy, 0.05)
        _delete_faces(apron, lambda c: c.y > cy - 0.03)
        _subdivide(apron)
        _long_skirt(apron, max(v.co.z for v in apron.data.vertices) - 0.02, knee_z - 0.06, 0.0, cy, 0.1)
        _hem(apron, knee_z - 0.05, 11, 0.012)
        apron.data.materials[0].use_backface_culling = False
        parts.append(apron)
    if kind == "camp_m" and not a.hood and not a.coat and not a.apron:
        # 가죽 조끼(광부·상인 등): 허리 ~ 가슴 위, 팔 구멍 밖은 빼고
        parts.append(_shell(body, "Camp_Vest", M["leather"],
                            lambda c, n: waist_z - 0.02 < c.z < neck_z - 0.07 and abs(c.x) < 0.165,
                            lambda co: 0.024))
    if kind == "camp_m" and not a.hood:
        parts.append(_hair(body, joints, "Camp_Hair", M["hair"]))
    if kind == "camp_f":
        parts.append(_hood(body, joints, "Camp_Scarf", M["cloth"], 0.02))   # 머릿수건(머리카락은 그 안)
    if kind == "elder_f":
        # 세라(시안 j01): 흰 머리를 뒤로 넘겨 묶고, 등으로 넘긴 두건이 목·어깨에 겹겹이 고깔 주름 + 허리 가죽 주머니
        parts.append(_hair(body, joints, "Camp_Hair", M["hair"], long=True))

        def cowl_keep(c, n) -> bool:
            back = c.y > neck.y + 0.02
            lo = neck_z - (0.3 if back else 0.17)
            hi = neck_z + (0.05 if back else (-0.015 if n.y < -0.2 else 0.03))
            return lo < c.z < hi and abs(c.x) < 0.2 + (0.0 if back else 0.02)

        def cowl_lift(co) -> float:
            back = _smooth(neck.y, neck.y + 0.08, co.y)
            roll = _smooth(0.08, 0.0, abs(co.z - (neck_z - 0.05)))
            return 0.03 + 0.03 * roll + 0.035 * back * _smooth(neck_z - 0.3, neck_z - 0.05, co.z)
        parts.append(_shell(body, "Camp_Cowl", M["cloth"], cowl_keep, cowl_lift))
        pouch_at = Vector((0.12, cy - 0.07, waist_z - 0.075))
        parts.append(_shell(body, "Camp_Pouch", M["leather"], lambda c, n: (c - pouch_at).length < 0.06,
                            lambda co: 0.05 + 0.02 * _smooth(0.06, 0.0, (co - pouch_at).length)))
    if a.hood:
        parts.append(_deep_hood(joints, "Raider_Hood", M["cloth"]) if a.deep else _hood(body, joints, "Raider_Hood", M["cloth"]))
        # 어깨 망토(두건에 붙은 천): 목 아래 ~ 가슴 위(행상인은 허리 가까이 + 위팔까지 덮는 겹 망토), 단은 들쭉날쭉
        drop = 0.44 if a.deep else 0.26

        def mant_keep(c, n) -> bool:
            edge = neck_z - drop + 0.04 * math.sin(math.atan2(c.y, c.x) * 7)
            if not (edge < c.z < neck_z + 0.01):
                return False
            if a.deep:
                ta, _d = _limb_t(c, joints, "arm")
                return _on_arm(c, joints) < 0.5 or ta < 0.75
            return abs(c.x) < 0.27
        mant = _shell(body, "Raider_Mantle", M["cloth"], mant_keep,
                      lambda co: (0.05 if a.deep else 0.032) + 0.012 * max(0.0, (co.z - (neck_z - 0.2)) / 0.2))
        parts.append(mant)
    if a.deep:
        # 무릎까지 오는 앞트임 덧옷(긴 옷 위, 외투 천) — 시안 j03의 겹옷
        over = MG.build_mesh("Camp_Over", Vb, VT, MG.group_faces(faces, "helper-skirt"), M["coat"])
        _float_radial(over, body, kd, cy, 0.05)
        _subdivide(over)
        otop = max(v.co.z for v in over.data.vertices) - 0.02
        _long_skirt(over, otop, knee_z - 0.08, 0.0, cy, 0.34)
        _delete_faces(over, lambda c: c.y < cy - 0.02 and abs(c.x) < 0.02 + 0.09 * _smooth(otop, knee_z, c.z))
        _hem(over, knee_z - 0.07, 5)
        over.data.materials[0].use_backface_culling = False
        parts.append(over)
    for o in parts[4:]:
        MG.rag_uv(o)
    H._decimate(body, DECIMATE)
    for o in parts[2:]:
        if len(o.data.polygons) > 600:
            H._decimate(o, 0.5)   # 옷 껍질도 몸과 비슷한 촘촘함으로
    MG.pose_to_mh(arm, joints)
    pts, ws = MG.posed_reference(ref_body, arm)
    bpy.data.objects.remove(ref_body)
    for o in parts:
        w = MG.transfer_weights(o, pts, ws)
        if o.name.split(".")[0] in ("Raider_Flap", "Camp_Apron", "Camp_Over") and camp:
            w = _smooth_weights(o, w)
        if o is eyes:
            w = [{"Head": 1.0} for _ in w]
        MG.unpose(o, arm, w)
        H._skin(o, arm, w)
    if robe:
        _flare_sleeves(suit, arm, 0.085 if kind == "elder_f" else 0.07)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    for m in list(bpy.data.materials):
        if m.name.startswith("_ref_"):
            bpy.data.materials.remove(m)
    if EXTRA is not None:
        EXTRA(arm, body)
    H._join_skinned(arm, 1.0)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"{kind}(실사 원본{' · 두건' if a.hood else ''}{' · 외투' if a.coat else ''}{' · 긴 옷' if robe else ''}) 조립: 삼각형 약 {tris}")
    if a.preview:
        MG.preview(a.preview, arm)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mh", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--hood", action="store_true")
    ap.add_argument("--coat", action="store_true", help="방랑자 긴 외투(g1.3.87)")
    ap.add_argument("--robe", action="store_true", help="발목까지 긴 옷 + 종 소매(g1.3.87, elder_f는 늘)")
    ap.add_argument("--deep", action="store_true", help="깊은 두건 + 겹 망토 + 덧옷(가면 행상인, --hood와 함께)")
    ap.add_argument("--apron", action="store_true", help="대장장이 가죽 앞치마(g1.3.87)")
    ap.add_argument("--kind", default="raider", choices=sorted(MATS))
    ap.add_argument("--preview", default="")
    build(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
