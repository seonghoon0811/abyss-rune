"""건물·폐허 모델 '찰흙' 없애기(g1.3.79) — ruins_kit.export()가 모든 조각을 내보내기 직전에 부른다.

성훈 님 12-17 16:34 「건물들도 아직까지 애매한 찰흙 같아」. 원인(g1.3.78 진단):
  ① 나무 기둥·들보에 나무껍질(bark) 질감 — 깎은 목재가 통나무 껍질로 덮여 덩어리로 읽혔다.
  ② 모든 재질이 세계 좌표 삼면 투영 — 판자·들보의 결이 부품 방향을 따르지 않고 비스듬히 지나갔다.
  ③ 같은 재질 부품은 모두 같은 색 — 판자 하나하나·돌 하나하나가 구분되지 않았다.
  ④ 부품이 맞닿은 곳·땅에 닿는 아랫단에 그늘이 없다(밝기가 고르면 찰흙 모형처럼 보인다).
여기서 하는 일(디아블로4·POE2의 손으로 칠한 건물 질감을 '자동으로' 흉내):
  - 나무 부품(WOOD): 덩어리(island)마다 긴 축을 찾아(PCA) 결이 그 축을 따르게 UV를 다시 편다(마구리 면은 나이테 쪽).
    UV 1 = 1m(판자 질감은 판 여러 장이 1.4m라 0.7). 덩어리마다 UV를 어긋나게 둬 같은 무늬가 되풀이되지 않게.
  - 꼭짓점 색 "Col"(선형 실수, 게임 셰이더가 ALBEDO에 곱함) = 가림(AO) × 덩어리 색 차이.
      가림: 꼭짓점마다 면 법선 쪽 반구로 광선 12줄(모델 자신만 — 땅에 닿는 곳은 셰이더의 아랫단 때가 화소마다), 0.7m 안에 막힌 몫만큼 어둡게(최대 0.55).
      색 차이: 나무 판자·들보마다 밝기 0.74~1.0 + 따뜻함/차가움 조금, 돌 덩이마다 0.82~1.0, 천 0.86~1.0. 단색·빛 재질은 가림만.
  - 아랫단 때(땅에 튄 흙)는 게임 셰이더가 화소마다(세계 높이 0.7m 아래 세운 면) — 꼭짓점이 적은 상자에선 꼭짓점 색으로 못 그린다.
"""
from __future__ import annotations

import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# 결 방향 UV를 펴는 나무 재질 → 1m에 질감 몇 장
WOOD = {"ruin_wood": 1.0, "roof_wood": 1.0, "plank": 0.7, "roof_plank": 0.7}
# 덩어리마다 색 차이를 주는 재질 → (밝기 최소, 최대, 색 흔들기)
VARY = {
    "ruin_wood": (0.74, 1.0, 0.06), "roof_wood": (0.74, 1.0, 0.06), "plank": (0.72, 1.0, 0.07), "roof_plank": (0.72, 1.0, 0.07),
    "wood_cut": (0.8, 1.0, 0.04),
    "ruin_stone": (0.82, 1.0, 0.03), "ruin_block": (0.8, 1.0, 0.03), "rubble_stone": (0.82, 1.0, 0.03),
    "keep_block": (0.68, 1.0, 0.035),   # g1.3.95 무너진 성: 오래된 성돌은 덩이마다 얼룩이 더 크다(시안 a05)
    "statue_stone": (0.88, 1.0, 0.02), "flag_stone": (0.82, 1.0, 0.03), "rune_slab": (0.84, 1.0, 0.02),
    "roof_slate": (0.78, 1.0, 0.03), "rt_stone": (0.84, 1.0, 0.02), "rt_floor": (0.8, 1.0, 0.02),
    "ring_stone": (0.78, 1.0, 0.025),
    "cliff_stone": (0.72, 1.0, 0.03),   # g1.3.97 광맥 절벽: 기둥마다 얼룩(시안 a08 — 어떤 기둥은 더 검다)
    "tent_cloth": (0.86, 1.0, 0.04), "hide": (0.84, 1.0, 0.05), "roof_hide": (0.84, 1.0, 0.05),
    "banner_cloth": (0.86, 1.0, 0.03), "fur": (0.86, 1.0, 0.03), "tent_dirt": (0.88, 1.0, 0.03),
    "soil_tilled": (0.86, 1.0, 0.03), "alloy_worn": (0.86, 1.0, 0.0), "roof_alloy": (0.86, 1.0, 0.0),
    # g1.3.131 시대 양식: 주운 판마다 바랜 정도가 다르고, 회벽은 칸마다 덧바른 때가 다르다
    "ash_brick": (0.84, 1.0, 0.03), "lime_plaster": (0.88, 1.0, 0.02), "alloy_plate": (0.76, 1.0, 0.02), "ash_cloth": (0.86, 1.0, 0.03),
}
# 가림을 건너뛰는 재질(빛나는 것·숨기는 촛불 끝 — 빛이 어두워지면 안 됨)
NO_AO = {"candle_flame", "rune_ember", "forge_coal", "rt_circuit", "rt_core", "rift_glow", "window_glow", "lamp_crystal",
         "rune_floor_glow", "rune_groove_glow", "rune_faint", "crystal_teal", "crystal_violet", "shroom_cap", "ore_glow"}
# 매끈한 몸(거목 줄기·뿌리, g1.3.96): 면마다 가림을 따로 재면 둥근 관에 면 조각 얼룩이 진다 → 꼭짓점 법선으로 한 번 재서 같이 쓴다
SMOOTH_AO = {"tree_bark"}
AO_RAYS = 12
AO_DIST = 0.7
AO_STRENGTH = 0.55
AO_CURVE = 1.25   # 조금 막힌 곳은 덜 어둡게(맞닿은 틈만 짙게)


def _hemi(n: Vector, k: int, rng: random.Random) -> list[Vector]:
    """법선 n 쪽 반구의 코사인 가중 방향 k개(층화)."""
    t = n.orthogonal().normalized()
    b = n.cross(t)
    out = []
    for i in range(k):
        u = (i + rng.random()) / k
        a = math.tau * ((i * 0.618034) % 1.0 + rng.random() * 0.1)
        r = math.sqrt(u)
        z = math.sqrt(max(0.0, 1.0 - u))
        out.append((t * (math.cos(a) * r) + b * (math.sin(a) * r) + n * z).normalized())
    return out


def weather(o) -> None:
    me = o.data
    if len(me.polygons) == 0:
        return
    names = [m.name if m else "" for m in me.materials]
    rng = random.Random(sum(ord(c) * (i + 1) for i, c in enumerate(o.name)))
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.transform(o.matrix_world)   # 세계 좌표에서 계산(땅 z=0) — 끝나면 되돌린다
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    nf = len(bm.faces)
    mat_of = [names[f.material_index] if f.material_index < len(names) else "" for f in bm.faces]

    # 덩어리: 꼭짓점을 같이 쓰는 같은 재질 면끼리(합집합 찾기). 같은 자리 꼭짓점이 갈라져 있으면 자리로 잇는다
    parent = list(range(nf))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    by_pos: dict = {}
    for f in bm.faces:
        for v in f.verts:
            k = (round(v.co.x * 1000), round(v.co.y * 1000), round(v.co.z * 1000), mat_of[f.index])
            j = by_pos.setdefault(k, f.index)
            a, b = find(j), find(f.index)
            if a != b:
                parent[b] = a
    islands: dict[int, list] = {}
    for f in bm.faces:
        islands.setdefault(find(f.index), []).append(f)

    # 따로 쌓은 돌 하나(1.3m 안쪽 덩어리)에 '쌓은 돌벽' 질감(ruin_stone)이면 돌 안에 작은 돌·줄눈이 비쳐 베개처럼 보인다
    # → 통돌 재질(ruin_block)로. 벽 한 판 통째인 덩어리(폐허 벽)는 그대로 돌벽 질감.
    blk = bpy.data.materials.get("ruin_block")
    if blk is not None and "ruin_stone" in names:
        bi = names.index("ruin_block") if "ruin_block" in names else -1
        for faces in islands.values():
            if mat_of[faces[0].index] != "ruin_stone":
                continue
            ps = [v.co for f in faces for v in f.verts]
            ext = max(max(p[i] for p in ps) - min(p[i] for p in ps) for i in range(3))
            if ext > 1.3:
                continue
            if bi < 0:
                me.materials.append(blk)
                names.append("ruin_block")
                bi = len(names) - 1
            for f in faces:
                f.material_index = bi
                mat_of[f.index] = "ruin_block"

    uv_l = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
    col_l = bm.loops.layers.float_color.get("Col") or bm.loops.layers.float_color.new("Col")
    wear_l = bm.faces.layers.float.get("wear")   # 닳은 모서리(named_kit, g1.3.489) → 꼭짓점 색 알파 0 = 닳음(relic.gdshader)
    bvh = BVHTree.FromBMesh(bm)

    for faces in islands.values():
        mat = mat_of[faces[0].index]
        # --- 결 방향 UV(나무)
        if mat in WOOD:
            pts = np.array([v.co[:] for f in faces for v in f.verts], dtype=np.float64)
            c = pts.mean(axis=0)
            w, vecs = np.linalg.eigh(np.cov((pts - c).T) + np.eye(3) * 1e-9)
            e0 = Vector(vecs[:, 2]).normalized()   # 가장 긴 축 = 결
            e1 = Vector(vecs[:, 1]).normalized()
            e2 = Vector(vecs[:, 0]).normalized()
            s = WOOD[mat]
            off = (rng.random() * 7.0, rng.random() * 7.0)
            for f in faces:
                n = f.normal
                if abs(n.dot(e0)) > 0.75:      # 마구리(자른 면): 나이테 쪽
                    ua, va = e1, e2
                else:
                    ua, va = n.cross(e0).normalized(), e0
                for lp in f.loops:
                    p = lp.vert.co
                    lp[uv_l].uv = (p.dot(ua) * s + off[0], p.dot(va) * s + off[1])
        # --- 덩어리 색 차이
        lo, hi, hue = VARY.get(mat, (1.0, 1.0, 0.0))
        v = rng.uniform(lo, hi)
        h = rng.uniform(-hue, hue)
        tint = Vector((v * (1.0 + h), v, v * (1.0 - h)))
        tint = Vector([min(1.0, x) for x in tint])
        # --- 가림(꼭짓점·면 법선마다)
        do_ao = mat not in NO_AO
        if mat in SMOOTH_AO:
            moss_l = bm.verts.layers.float.get("moss")   # 거목 이끼 몫(tree_kit) → 꼭짓점 색 알파(게임 셰이더가 이끼를 덮는 자리)
            seen: dict = {}
            for f in faces:
                for lp in f.loops:
                    vv = lp.vert
                    if vv.index not in seen:
                        vn = vv.normal
                        hit = 0
                        for d in _hemi(vn, AO_RAYS, rng):
                            loc, _nn, _i, _dist = bvh.ray_cast(vv.co + vn * 0.02, d, AO_DIST * 1.6)
                            if loc is not None:
                                hit += 1
                        seen[vv.index] = 1.0 - AO_STRENGTH * (hit / AO_RAYS) ** AO_CURVE
                    ao = seen[vv.index]
                    a = vv[moss_l] if moss_l is not None else 1.0
                    lp[col_l] = (tint.x * ao, tint.y * ao, tint.z * ao, a)
            continue
        for f in faces:
            n = f.normal
            dirs = _hemi(n, AO_RAYS, rng) if do_ao else []
            for lp in f.loops:
                ao = 1.0
                if dirs:
                    # 꼭짓점을 면 가운데 쪽으로 조금 당겨 시작(모서리 이웃 면에 바로 맞지 않게)
                    p0 = lp.vert.co.lerp(f.calc_center_median(), 0.08) + n * 0.012
                    hit = 0
                    for d in dirs:
                        loc, _nn, _i, dist = bvh.ray_cast(p0, d, AO_DIST)
                        if loc is not None:
                            hit += 1
                    ao = 1.0 - AO_STRENGTH * (hit / len(dirs)) ** AO_CURVE
                lp[col_l] = (tint.x * ao, tint.y * ao, tint.z * ao, 1.0 - f[wear_l] if wear_l is not None else 1.0)

    bm.transform(o.matrix_world.inverted())
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    attr = me.color_attributes.get("Col")
    if attr is not None:
        me.color_attributes.active_color = attr
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
