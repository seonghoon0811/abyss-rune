"""폐허·잔해·룬 유물 조각 만들기 — Blender(bpy)로 실행한다. build_assets.py build --only ruins 가 부른다.

  <bpy python> -I ruins_kit.py --out <폴더> [--preview <png 폴더>] [--only 이름,이름]

지도 기준서·그래픽 개편 계획 3-1(디아블로4 방식): 폐허는 '무너지는 중'의 단계로 보여 준다
(지붕 없는 벽 → 반쯤 남은 벽 → 주춧돌만). 모양은 전부 여기서 직접 짓는다(닫힌 덩어리 + 높이 지도 교집합으로 부수기).
- ruin_wall_tall / ruin_wall_half / ruin_wall_low: 부서진 벽 3단계(성벽 두께 · 집 벽 두께)
- ruin_wall_window: 창 구멍이 난 집 벽, ruin_corner: ㄱ자로 남은 집 모서리
- ruin_tower: 무너진 감시탑(속이 빈 원통 벽, 한쪽이 크게 터짐, 문 구멍·화살 구멍)
- rubble_a / rubble_b: 흙더미 + 무너진 돌덩이(둥근 무더기 · 벽 따라 긴 무더기)
- ruin_beam: 불탄 각목(지붕이 무너져 떨어진 들보)
- curb_stones: 길가 돌 한 줄(4m, 다듬은 돌 6~8개, 빠진 자리 있음)
- rune_stone: 꺼진 룬 비석(아트 규칙 0-4: 회색 돌 + 금, 룬 문법 = 태양핵 + 줄기 + 가지 + 솔렌 빛살)
- conduit_frag: 옛 룬 수로 조각(깎은 돌로 쌓은 낮은 홈통, 두 동강, 홈 바닥에 꺼져 가는 룬 줄) — g1.3.33
- rune_lamp: camp_kit.make_rune_lantern(돌무더기에 박은 나무 기둥 + 팔에 매단 쇠 등, 켜면 "안전한 원" 빛 — 아트 규칙 0-6)
- statue_buried: 반쯤 묻혀 기운 석상(두건 쓴 기사가 대검을 세워 쥔 모습, 한쪽 어깨가 깨짐)
- palisade / camp_gate / camp_tent: 잿불 야영지(폐허 자재로 지은 요새) — 돌 기초 + 말뚝 담, 나무 망루 문, 천막
재질은 이름만 붙인 단색이다. 게임(EnvKit.MATS)이 이름을 보고 세계 좌표 삼면 투영 질감으로 바꿔 끼운다
→ 돌 크기가 조각 크기와 상관없이 같고, 흙더미는 바닥 흙과 같은 질감이라 땅에 녹아든다. 질감 파일은 따로 없다.
좌표: Blender Z 위. 조각마다 바닥 가운데가 원점(밑면 z = 0)이라 게임에서 땅에 바로 놓는다.
결과는 glTF로 쓰고, 면 줄이기는 build_assets.py가 한다.
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

# 재질 이름 → 미리보기 색(r, g, b), 금속, 거칠기. 게임에서는 이름으로 찾아 바꿔 끼운다(EnvKit.MATS).
MATS = {
    "ruin_stone": ((0.36, 0.35, 0.33), 0.0, 0.9),     # 쌓은 돌벽
    "ruin_block": ((0.4, 0.39, 0.37), 0.0, 0.9),      # 무너진 돌덩이·길가 돌
    "ruin_dirt": ((0.25, 0.23, 0.21), 0.0, 1.0),      # 흙더미(바닥 흙과 같은 질감)
    "ruin_wood": ((0.09, 0.075, 0.065), 0.0, 0.85),   # 불탄 나무
    "rune_slab": ((0.42, 0.4, 0.38), 0.0, 0.85),      # 꺼진 룬 돌 #6b6760
    "rune_glyph": ((0.2, 0.19, 0.18), 0.0, 0.9),      # 새긴 획 안쪽(켜진 비석은 여기가 빛난다)
    "rune_crack": ((0.04, 0.04, 0.04), 0.0, 1.0),     # 금 안쪽
    "conduit_groove": ((0.08, 0.075, 0.09), 0.0, 0.2),
    "lamp_iron": ((0.06, 0.06, 0.065), 0.6, 0.5),     # 등불 쇠 받침
    "lamp_crystal": ((0.2, 0.2, 0.22), 0.0, 0.3),     # 등불 룬 결정(켜진 등불은 게임이 빛나는 재질로 바꾼다)
    "statue_stone": ((0.45, 0.44, 0.42), 0.0, 0.9),   # 석상 돌
    "tent_cloth": ((0.3, 0.28, 0.26), 0.0, 0.95),     # 야영지 천막 천(잿빛 거친 천)
    "tent_inner": ((0.05, 0.045, 0.04), 0.0, 1.0),    # 천막 안쪽(그늘진 천·깔개)
    "tent_rope": ((0.3, 0.28, 0.25), 0.0, 1.0),       # 밧줄
    "tent_dirt": ((0.2, 0.18, 0.16), 0.0, 1.0),       # 흙 튄 천막 아랫단(g1.3.18)
    "fur": ((0.16, 0.14, 0.13), 0.0, 1.0),            # 짐승 털가죽(천막 용마루에 걸침, g1.3.18)
    "bone": ((0.5, 0.47, 0.41), 0.0, 0.7),            # 짐승 뼈(부적 장식, g1.3.18)
    "wood_cut": ((0.5, 0.38, 0.26), 0.0, 0.85),       # 장작 자른 면(g1.3.24)
    "hide": ((0.42, 0.29, 0.2), 0.0, 0.95),           # 무두질한 가죽(천막·덮개·풀무) #6a4a34
    "plank": ((0.3, 0.24, 0.19), 0.0, 0.9),           # 켠 판자(지붕·윗벽·문) #4f3b2a
    "roof_plank": ((0.3, 0.24, 0.19), 0.0, 0.9),      # 지붕 판자(g1.3.44: 집 안에 들어가면 게임이 이것만 옅게 지운다)
    "roof_hide": ((0.42, 0.29, 0.2), 0.0, 0.95),      # 지붕 가죽 덧댐(〃)
    "roof_wood": ((0.09, 0.075, 0.065), 0.0, 0.85),   # 용마루·서까래(〃)
    "rune_ember": ((1.0, 0.55, 0.2), 0.0, 0.5),       # 룬 횃불 기둥의 빛나는 홈(게임: 빛나는 재질)
    "forge_coal": ((1.0, 0.35, 0.08), 0.0, 0.8),      # 달군 숯(게임: 빛나는 재질)
    "ember_bed": ((0.5, 0.14, 0.04), 0.0, 0.9),       # 화톳불 속 숯(게임: 숯불 셰이더 — 검은 숯 + 빛나는 금)
    "ember_ash": ((0.3, 0.29, 0.27), 0.0, 0.95),      # 숯불 밑 재 둔덕(게임: 숯불 셰이더 재 바닥 — 가운데가 달아오름, g1.3.99)
    "rune_faint": ((0.6, 0.32, 0.12), 0.0, 0.7),      # 불가에 세운 룬 선돌의 홈(게임: 희미하게 빛나는 재질)
    "window_glow": ((1.0, 0.7, 0.4), 0.0, 0.8),       # 창·문 안 촛불 빛(게임: 빛나는 재질)
    "water": ((0.03, 0.035, 0.04), 0.0, 0.1),         # 고인 물
    "flag_stone": ((0.34, 0.33, 0.31), 0.0, 0.9),     # 옛길 판석(돌 질감만, 줄눈 없음)
    "grass_dry": ((0.36, 0.34, 0.27), 0.0, 1.0),      # 마른 풀(잿빛 노랑)
    "grass_dead": ((0.25, 0.24, 0.21), 0.0, 1.0),     # 죽은 풀(짙은 잿빛)
    "rubble_stone": ((0.42, 0.41, 0.39), 0.0, 0.92),  # 흙더미 위 깨진 돌(줄눈 없는 돌 질감, g1.3.3)
    "wax": ((0.62, 0.58, 0.5), 0.0, 0.6),             # 묘역 초(누런 잿빛 밀랍)
    "candle_flame": ((1.0, 0.81, 0.48), 0.0, 0.5),    # 촛불 끝(게임: 빛나는 재질 #ffcf7a)
    "banner_cloth": ((0.2, 0.19, 0.21), 0.0, 1.0),    # 옛 왕국 깃발 천(바랜 잿빛 남색, g1.3.6)
    "ash_body": ((0.5, 0.48, 0.46), 0.0, 0.95),       # 재로 굳은 몸 껍질(g1.3.39)
    "ash_pile": ((0.42, 0.41, 0.4), 0.0, 1.0),        # 몸 밑으로 흘러내린 재 가루(g1.3.39)
}
M: dict = {}


# ------------------------------------------------------------------ 공통

def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _import(path: str) -> list:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def _apply_xform(o) -> None:
    o.data.transform(o.matrix_world)
    o.matrix_world = Matrix.Identity(4)


def _ground_center(o) -> None:
    """바닥 가운데를 원점으로(밑면 z = 0)."""
    vs = [v.co for v in o.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    o.data.transform(Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z)))


def _size(o) -> Vector:
    """메시 꼭짓점으로 잰 크기(o.dimensions는 장면을 다시 계산하기 전에는 옛 값이라 쓰지 않는다)."""
    vs = [v.co for v in o.data.vertices]
    return Vector((max(v.x for v in vs) - min(v.x for v in vs), max(v.y for v in vs) - min(v.y for v in vs),
                   max(v.z for v in vs) - min(v.z for v in vs)))


def _link(name: str, bm) -> bpy.types.Object:
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def _cube_uv(o, scale: float = 0.25) -> None:
    """면마다 가장 가까운 축으로 평면 투영(UV 1 = 1/scale m). 부서진 면·돌덩이용."""
    me = o.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    mw = o.matrix_world
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            co = mw @ me.vertices[me.loops[li].vertex_index].co
            a, b = [(co.y, co.z), (co.x, co.z), (co.x, co.y)][ax]
            uv[li].uv = (a * scale, b * scale)


def _bool(o, cutter, op: str) -> None:
    m = o.modifiers.new("b", "BOOLEAN")
    m.operation = op
    m.object = cutter
    m.solver = "EXACT"
    m.use_hole_tolerant = True
    if hasattr(m, "material_mode"):
        m.material_mode = "TRANSFER"
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)


def _heightfield(name: str, x0: float, x1: float, y0: float, y1: float, nx: int, ny: int, hfun, mats: list,
                 zbot: float = -2.0):
    """위가 h(x, y)인 닫힌 덩어리. 벽·탑과 교집합해서 윗단을 부순다."""
    bm = bmesh.new()
    top, bot = {}, {}
    for i in range(nx + 1):
        for j in range(ny + 1):
            x = x0 + (x1 - x0) * i / nx
            y = y0 + (y1 - y0) * j / ny
            top[i, j] = bm.verts.new((x, y, hfun(x, y)))
            bot[i, j] = bm.verts.new((x, y, zbot))
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((top[i, j], top[i + 1, j], top[i + 1, j + 1], top[i, j + 1]))
            bm.faces.new((bot[i, j], bot[i, j + 1], bot[i + 1, j + 1], bot[i + 1, j]))
    for i in range(nx):
        bm.faces.new((bot[i, 0], bot[i + 1, 0], top[i + 1, 0], top[i, 0]))
        bm.faces.new((bot[i, ny], top[i, ny], top[i + 1, ny], bot[i + 1, ny]))
    for j in range(ny):
        bm.faces.new((bot[0, j], top[0, j], top[0, j + 1], bot[0, j + 1]))
        bm.faces.new((bot[nx, j], bot[nx, j + 1], top[nx, j + 1], top[nx, j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link(name, bm)
    for m in mats:
        o.data.materials.append(m)
    _cube_uv(o, 0.25)
    return o


def _profile(rng: random.Random, length: float, h_lo: float, h_hi: float):
    """벽 윗단 높이 h(x): 돌 줄(약 0.35m) 단위로 계단처럼 꺾이고, 양 끝은 더 낮게 무너진다."""
    n = rng.randint(3, 5)
    xs = sorted(rng.uniform(-length / 2 + 0.6, length / 2 - 0.6) for _ in range(n - 1))
    xs = [-length / 2 - 1] + xs + [length / 2 + 1]
    levels = [rng.uniform(h_lo, h_hi) for _ in range(n)]
    course = 0.35

    def h(x: float, y: float) -> float:
        k = max(i for i in range(n) if x >= xs[i]) if x >= xs[0] else 0
        base = levels[k]
        # 이웃 칸과의 경계는 비스듬히(무너진 비탈)
        if k + 1 < n:
            t = (x - (xs[k + 1] - 0.5)) / 0.5
            if t > 0:
                base = base + (levels[k + 1] - base) * min(1.0, t)
        end = min(x + length / 2, length / 2 - x)
        if end < 1.0:
            base *= 0.55 + 0.45 * max(0.0, end)
        base = math.floor(base / course) * course + course * 0.5
        base += 0.18 * noise.noise(Vector((x * 1.3, y * 1.7, base)))
        return max(0.15, base)
    return h


# ------------------------------------------------------------------ 벽·탑

def _closed(name: str, verts_lo: list, z0: float, z1: float, mat: str):
    """바닥 다각형(반시계, (x, y) 목록)을 z0~z1로 세운 닫힌 기둥."""
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, z0)) for x, y in verts_lo]
    hi = [bm.verts.new((x, y, z1)) for x, y in verts_lo]
    bm.faces.new(lo[::-1])
    bm.faces.new(hi)
    n = len(verts_lo)
    for i in range(n):
        bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link(name, bm)
    o.data.materials.append(M[mat])
    return o


def _box_cutter(name: str, center, size, rot: Matrix | None = None):
    c = bmesh.new()
    bmesh.ops.create_cube(c, size=1.0)
    m = Matrix.Translation(center) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(c, matrix=m, verts=c.verts[:])
    o = _link(name, c)
    o.data.materials.append(M["ruin_stone"])
    return o


def make_wall(out_name: str, length: float, thick: float, h_lo: float, h_hi: float, seed: int,
              window: bool = False):
    """부서진 벽: 닫힌 돌벽 덩어리 + 밑단 기초 돌을 높이 지도 덩어리와 교집합 → 윗단·양 끝이 무너진 모양.
    window면 창 구멍 하나(창턱 1.1m, 높이 1.1m)를 뚫는다."""
    rng = random.Random(seed)
    L, T = length / 2, thick / 2
    o = _closed(out_name, [(-L, -T), (L, -T), (L, T), (-L, T)], 0.0, h_hi + 1.0, "ruin_stone")
    base = _closed("base", [(-L - 0.06, -T - 0.08), (L + 0.06, -T - 0.08), (L + 0.06, T + 0.08), (-L - 0.06, T + 0.08)],
                   0.0, 0.4, "ruin_stone")
    _bool(o, base, "UNION")
    if window:
        x = rng.uniform(-L * 0.35, L * 0.35)
        _bool(o, _box_cutter("win", (x, 0, 1.65), (0.85, thick * 3, 1.1)), "DIFFERENCE")
    t = T + 0.4
    cut = _heightfield("cut", -L, L, -t, t, int(length * 3), 4, _profile(rng, length, h_lo, h_hi), [M["ruin_stone"]])
    _bool(o, cut, "INTERSECT")
    _cube_uv(o, 0.4)
    _ground_center(o)
    return o


def make_corner(seed: int):
    """ㄱ자로 남은 집 모서리: 모서리가 가장 높고(오래 버팀) 팔 끝으로 갈수록 무너진다."""
    rng = random.Random(seed)
    t, lx, ly = 0.38, 4.6, 3.6
    o = _closed("ruin_corner", [(-t, -t), (lx, -t), (lx, t), (t, t), (t, ly), (-t, ly)], 0.0, 5.0, "ruin_stone")
    base = _closed("base", [(-t - 0.08, -t - 0.08), (lx + 0.04, -t - 0.08), (lx + 0.04, t + 0.08), (t + 0.08, t + 0.08),
                            (t + 0.08, ly + 0.04), (-t - 0.08, ly + 0.04)], 0.0, 0.4, "ruin_stone")
    _bool(o, base, "UNION")
    _bool(o, _box_cutter("win", (2.6, 0, 1.7), (0.8, 2.0, 1.0)), "DIFFERENCE")
    breaks = [rng.uniform(0.3, 0.6) for _ in range(3)]

    def h(x: float, y: float) -> float:
        d = max(x, y)                       # 모서리에서 떨어진 거리
        arm = lx if x > y else ly
        f = max(0.0, 1.0 - d / arm)
        base_h = 0.5 + 3.4 * f ** (0.7 + breaks[0])
        base_h += 0.6 * noise.noise(Vector((x * 0.8, y * 0.8, seed)))
        base_h = math.floor(base_h / 0.35) * 0.35 + 0.17
        return max(0.25, base_h + 0.12 * noise.noise(Vector((x * 2.1, y * 2.1, 3.0))))
    cut = _heightfield("cut", -t - 0.5, lx + 0.5, -t - 0.5, ly + 0.5, 22, 18, h, [M["ruin_stone"]])
    _bool(o, cut, "INTERSECT")
    _cube_uv(o, 0.4)
    o.data.transform(Matrix.Translation((-lx / 2 + 0.5, -ly / 2 + 0.5, 0)))  # 게임에서 돌리기 쉽게 가운데 근처로
    _ground_center(o)
    return o


def _ring(name: str, r_out: float, r_in: float, z0: float, z1: float, sides: int, mat: str):
    bm = bmesh.new()
    rings = []
    for r in (r_out, r_in):
        lo, hi = [], []
        for k in range(sides):
            a = math.tau * k / sides
            lo.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z0)))
            hi.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z1)))
        rings.append((lo, hi))
    (olo, ohi), (ilo, ihi) = rings
    for k in range(sides):
        n = (k + 1) % sides
        bm.faces.new((olo[k], olo[n], ohi[n], ohi[k]))      # 바깥 벽
        bm.faces.new((ilo[n], ilo[k], ihi[k], ihi[n]))      # 안쪽 벽
        bm.faces.new((ohi[k], ohi[n], ihi[n], ihi[k]))      # 위
        bm.faces.new((olo[n], olo[k], ilo[k], ilo[n]))      # 아래
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link(name, bm)
    o.data.materials.append(M[mat])
    return o


def make_tower(seed: int):
    """무너진 감시탑: 속이 빈 원통 벽(바깥 지름 6.6m, 벽 두께 0.85m), 한쪽이 바닥까지 터짐, 문 구멍(-y 쪽)·화살 구멍.
    위에서 내려다보는 시점이라 안쪽(무너진 바닥)이 보이게 지붕·윗층은 없다."""
    rng = random.Random(seed)
    r_out, r_in = 3.3, 2.45
    o = _ring("ruin_tower", r_out, r_in, 0.0, 9.0, 28, "ruin_stone")
    plinth = _ring("plinth", r_out + 0.18, r_in - 0.05, 0.0, 0.55, 28, "ruin_stone")
    _bool(o, plinth, "UNION")
    floor = _closed("floor", [(math.cos(math.tau * k / 20) * (r_in + 0.05), math.sin(math.tau * k / 20) * (r_in + 0.05))
                              for k in range(20)], 0.0, 0.18, "ruin_stone")
    _bool(o, floor, "UNION")
    _bool(o, _box_cutter("door", (0, -r_out + 0.2, 1.1), (1.3, 2.4, 2.2)), "DIFFERENCE")
    for a in (0.9, 2.3, 4.0):
        rot = Matrix.Rotation(a + math.pi / 2, 4, "Z")
        _bool(o, _box_cutter("slit", (math.cos(a) * r_out, math.sin(a) * r_out, 4.3), (0.18, 2.4, 1.1), rot), "DIFFERENCE")
    breach = math.radians(rng.uniform(20, 70))   # +x·+y 사이(게임에서 카메라 반대쪽으로 돌려 놓는다)

    def h(x: float, y: float) -> float:
        a = math.atan2(y, x)
        d = abs((a - breach + math.pi) % math.tau - math.pi)
        base = 5.6 + 2.8 * (0.5 + 0.5 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 0.3))))
        if d < 0.75:  # 크게 터진 곳
            base = 0.9 + (base - 0.9) * (d / 0.75) ** 1.6
        base = math.floor(base / 0.35) * 0.35 + 0.17
        return base + 0.22 * noise.noise(Vector((x * 0.9, y * 0.9, 2.0)))
    cut = _heightfield("cut", -r_out - 0.6, r_out + 0.6, -r_out - 0.6, r_out + 0.6, 30, 30, h, [M["ruin_stone"]])
    _bool(o, cut, "INTERSECT")
    _cube_uv(o, 0.4)
    _ground_center(o)
    return o


# ------------------------------------------------------------------ 잔해

def _block(bm, rng: random.Random, at: Vector, size: Vector, rot: Matrix) -> None:
    """모서리를 깎은 돌덩이 하나를 bm에 더한다."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.scale(b, vec=size, verts=b.verts[:])
    bmesh.ops.bevel(b, geom=b.edges[:], offset=min(size) * 0.18, segments=1, affect="EDGES")
    for v in b.verts:
        v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * min(size) * 0.06
    bmesh.ops.transform(b, matrix=Matrix.Translation(at) @ rot, verts=b.verts[:])
    me = bpy.data.meshes.new("tmp_block")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def _rock(bm, rng: random.Random, at: Vector, size: Vector, rot: Matrix) -> None:
    """깨진 돌 조각 하나(g1.3.3): 각진 상자 대신 울퉁불퉁한 덩어리 — 깎인 면이 여러 개라 어둠 속에서도 주사위처럼 안 보인다.
    20면체를 잡음으로 밀고 당긴 뒤 아래는 납작하게(땅에 박힌 쪽)."""
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=1, radius=0.5)
    off = Vector((rng.uniform(0, 50), rng.uniform(0, 50), rng.uniform(0, 50)))
    for v in b.verts:
        n = noise.noise(v.co * 2.6 + off)
        v.co *= 1.0 + 0.32 * n
        # 큰 깨진 면: 한두 방향으로 평평하게 잘린 듯
        if v.co.z < -0.18:
            v.co.z = -0.18 - (v.co.z + 0.18) * 0.25
        v.co.x *= size.x
        v.co.y *= size.y
        v.co.z *= size.z
    bmesh.ops.transform(b, matrix=Matrix.Translation(at) @ rot, verts=b.verts[:])
    me = bpy.data.meshes.new("tmp_rock")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def make_rubble(out_name: str, rx: float, ry: float, height: float, count: int, seed: int):
    rng = random.Random(seed)
    stone_mat, dirt_mat = M["rubble_stone"], M["ruin_dirt"]
    # 흙더미: 원판을 부풀린 모양(가장자리는 땅 아래로)
    bm = bmesh.new()
    rings, segs = 6, 20
    center = bm.verts.new((0, 0, height * 0.55))
    prev = None
    first_ring = None
    for r in range(1, rings + 1):
        t = r / rings
        ring = []
        for s in range(segs):
            a = math.tau * s / segs
            wob = 1 + 0.18 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, seed * 0.1)))
            x, y = math.cos(a) * rx * t * wob, math.sin(a) * ry * t * wob
            z = height * 0.55 * (1 - t ** 1.6) - 0.08 * t + 0.06 * noise.noise(Vector((x, y, 1.0)))
            ring.append(bm.verts.new((x, y, z)))
        if prev is None:
            first_ring = ring
            for s in range(segs):
                bm.faces.new((center, ring[s], ring[(s + 1) % segs]))
        else:
            for s in range(segs):
                bm.faces.new((prev[s], ring[s], ring[(s + 1) % segs], prev[(s + 1) % segs]))
        prev = ring
    del first_ring
    mound = _link(out_name, bm)
    mound.data.materials.append(dirt_mat)
    mound.data.materials.append(stone_mat)
    for p in mound.data.polygons:
        p.use_smooth = True
        p.material_index = 0
    _cube_uv(mound, 0.33)
    # 돌덩이: 더미 위에 흩어 놓는다(무더기 높이를 따라)
    bm = bmesh.new()
    for _ in range(count):
        a = rng.uniform(0, math.tau)
        t = math.sqrt(rng.uniform(0, 1))
        x, y = math.cos(a) * rx * t, math.sin(a) * ry * t
        ground = height * (1 - t ** 1.6) * rng.uniform(0.35, 1.0)
        s = rng.uniform(0.22, 0.6) * (1.25 - t * 0.5)
        size = Vector((s * rng.uniform(1.0, 1.9), s * rng.uniform(0.7, 1.2), s * rng.uniform(0.5, 0.9)))
        rot = (Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X")
               @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "Y"))
        # 3개 중 2개는 깨진 돌 덩어리, 1개는 무너진 벽의 다듬은 돌(모서리 깎은 상자)
        if rng.random() < 0.67:
            _rock(bm, rng, Vector((x, y, ground - size.z * 0.15)), size * 1.15, rot)
        else:
            _block(bm, rng, Vector((x, y, ground)), size, rot)
    stones = _link(out_name + "_stones", bm)
    stones.data.materials.append(dirt_mat)
    stones.data.materials.append(stone_mat)
    for p in stones.data.polygons:
        p.material_index = 1
    _cube_uv(stones, 0.5)
    # 하나로 합친다
    with bpy.context.temp_override(active_object=mound, selected_editable_objects=[mound, stones],
                                   selected_objects=[mound, stones]):
        bpy.ops.object.join()
    return mound


# ------------------------------------------------------------------ 룬 유물

def _flat_mat(name: str, color, metal: float, rough: float):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return m


def _stroke_cutter(x0: float, z0: float, x1: float, z1: float, y: float, width: float = 0.05, depth: float = 0.05):
    c = bmesh.new()
    ln = math.hypot(x1 - x0, z1 - z0)
    bmesh.ops.create_cube(c, size=1.0)
    bmesh.ops.scale(c, vec=Vector((ln + width * 0.8, depth, width)), verts=c.verts[:])
    ang = math.atan2(z1 - z0, x1 - x0)
    bmesh.ops.transform(c, matrix=Matrix.Translation(((x0 + x1) / 2, y, (z0 + z1) / 2)) @ Matrix.Rotation(-ang, 4, "Y"),
                        verts=c.verts[:])
    o = _link("stroke", c)
    o.data.materials.append(M["rune_glyph"])
    return o


def make_rune_stone(seed: int):
    """꺼진 룬 비석(높이 약 2.1m): 둥근 머리 돌판, 앞면(-y)에 새긴 룬, 위에서 아래로 갈라진 금, 깨진 귀퉁이.
    룬 문법(아트 규칙 0-4) = 태양핵(●) 1 + 세로 줄기 + 가지 3 + 계열 표식(솔렌 = 핵에서 뻗는 빛살).
    새긴 면은 rune_glyph 재질이라 게임에서 켜진 비석만 그 면을 빛나게 할 수 있다."""
    rng = random.Random(seed)
    w, h, d = 1.1, 2.2, 0.36
    bm = bmesh.new()
    pts = [(-w / 2, 0), (w / 2, 0), (w / 2, h - w / 2)]
    for k in range(1, 12):
        a = math.pi * k / 12
        pts.append((math.cos(a) * w / 2, h - w / 2 + math.sin(a) * w / 2 * 0.8))
    pts.append((-w / 2, h - w / 2))
    front = [bm.verts.new((x, -d / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, d / 2, z)) for x, z in pts]
    bm.faces.new(front[::-1])
    bm.faces.new(back)
    n = len(pts)
    for i in range(n):
        bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.04, segments=2, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link("rune_stone", bm)
    o.data.materials.append(M["rune_slab"])
    y = -d / 2
    core = (0.0, 1.52)
    strokes = [((0, 0.42), (0, 1.38)),                          # 줄기
               ((0, 1.12), (0.27, 0.9)), ((0, 0.86), (-0.26, 0.66)), ((0, 0.6), (0.22, 0.46)),   # 가지 3
               ((0.12, 1.62), (0.24, 1.74)), ((-0.12, 1.62), (-0.24, 1.74)), ((0, 1.67), (0, 1.84)),  # 솔렌 빛살
               ((0.15, 1.5), (0.3, 1.5)), ((-0.15, 1.5), (-0.3, 1.5))]
    for (x0, z0), (x1, z1) in strokes:
        _bool(o, _stroke_cutter(x0, z0, x1, z1, y), "DIFFERENCE")
    # 태양핵: 동그랗게 판 자리
    c = bmesh.new()
    bmesh.ops.create_cone(c, cap_ends=True, segments=16, radius1=0.085, radius2=0.085, depth=0.1)
    bmesh.ops.transform(c, matrix=Matrix.Translation((core[0], y, core[1])) @ Matrix.Rotation(math.pi / 2, 4, "X"),
                        verts=c.verts[:])
    cut = _link("core", c)
    cut.data.materials.append(M["rune_glyph"])
    _bool(o, cut, "DIFFERENCE")
    # 금: 위에서 아래로 지그재그 쐐기(룬을 가로지른다)
    c = bmesh.new()
    zs = [h + 0.1, 1.7, 1.3, 1.0, 0.7]
    xs = [0.2, 0.28, 0.06, 0.16, 0.05]
    top = [(x + rng.uniform(-0.03, 0.03), z) for x, z in zip(xs, zs)]
    vs_f = [c.verts.new((x - 0.014, -d, z)) for x, z in top] + [c.verts.new((x + 0.014, -d, z)) for x, z in top[::-1]]
    vs_b = [c.verts.new((v.co.x, d, v.co.z)) for v in vs_f]
    c.faces.new(vs_f)
    c.faces.new(vs_b[::-1])
    m = len(vs_f)
    for i in range(m):
        c.faces.new((vs_f[i], vs_b[i], vs_b[(i + 1) % m], vs_f[(i + 1) % m]))
    bmesh.ops.recalc_face_normals(c, faces=c.faces[:])
    cut = _link("crack", c)
    cut.data.materials.append(M["rune_crack"])
    _bool(o, cut, "DIFFERENCE")
    # 깨진 귀퉁이
    c = bmesh.new()
    bmesh.ops.create_cube(c, size=0.55)
    bmesh.ops.transform(c, matrix=Matrix.Translation((-w / 2, 0, h * 0.64)) @ Matrix.Rotation(0.7, 4, "Y")
                        @ Matrix.Rotation(0.4, 4, "X"), verts=c.verts[:])
    cut = _link("chip", c)
    cut.data.materials.append(M["rune_slab"])
    _bool(o, cut, "DIFFERENCE")
    _cube_uv(o, 0.6)
    # 살짝 기울고 땅에 조금 묻힘
    o.data.transform(Matrix.Rotation(math.radians(-6), 4, "X") @ Matrix.Rotation(math.radians(4), 4, "Y"))
    o.data.transform(Matrix.Translation((0, 0, -0.14)))
    return o


def make_conduit(seed: int):
    """옛 룬 수로 조각(g1.3.33): 깎은 돌로 쌓은 낮은 홈통(폭 1.3m·높이 0.75m)이 두 동강 나 한쪽은 주저앉았다.
    홈 바닥을 따라 꺼져 가는 룬 줄(희미한 호박빛)이 끊겼다 이어진다. g1.3.17의 '검은 관 + 흰 합금 띠'는
    쇠 파이프처럼 보여 컨셉(폐허 자재·고대 왕국 석조)과 어긋났다(성훈 님 12-16 09:45)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    BL = 0.74   # 돌 한 덩이 길이

    def piece(x0: float, n: int, xf: Matrix, gaps: set):
        for k in range(n):
            x = x0 + BL * (k + 0.5)
            jit = Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "X")
            # 바닥 돌(홈 바닥)
            _box_into(bm, xf @ Vector((x, 0, 0.175)), (BL - 0.03, 1.3, 0.35), xf.to_3x3().to_4x4() @ jit, 0, 0.04)
            # 양쪽 벽 돌: 가끔 빠지고, 가끔 윗부분이 깨져 낮다
            for side in (-1, 1):
                if (k, side) in gaps:
                    continue
                h = 0.42 * (rng.uniform(0.55, 0.85) if rng.random() < 0.3 else 1.0)
                off = Vector((rng.uniform(-0.03, 0.03), side * (0.5 + rng.uniform(-0.02, 0.02)), 0.35 + h * 0.5))
                rot = Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "Z") @ Matrix.Rotation(side * rng.uniform(0.0, 0.06), 4, "X")
                _box_into(bm, xf @ (Vector((x, 0, 0)) + off), (BL - 0.05, 0.3, h), xf.to_3x3().to_4x4() @ rot, 0, 0.04)
            # 홈 바닥 룬 줄(끊겼다 이어짐)
            for seg in range(2):
                if rng.random() < 0.45:
                    continue
                ln = BL * rng.uniform(0.15, 0.32)
                sx = x + (seg - 0.5) * BL * 0.5 + rng.uniform(-0.06, 0.06)
                _box_into(bm, xf @ Vector((sx, rng.uniform(-0.04, 0.04), 0.353)), (ln, 0.045, 0.008),
                          xf.to_3x3().to_4x4() @ Matrix.Rotation(rng.uniform(-0.25, 0.25), 4, "Z"), 1)

    # 앞 조각: 바르게 놓임(돌 3개) · 뒤 조각: 끊긴 끝이 땅에 주저앉고 살짝 비틀림(돌 2개)
    piece(-1.85, 3, Matrix.Identity(4), {(2, 1)})
    tilt = Matrix.Translation((0.55, 0.06, -0.16)) @ Matrix.Rotation(0.1, 4, "Y") @ Matrix.Rotation(-0.12, 4, "Z")
    piece(0.0, 2, tilt, {(0, -1)})
    # 떨어져 나간 벽 돌·부스러기
    for at, sz, rz in (((0.25, 0.95, 0.16), (0.62, 0.34, 0.3), 0.5), ((-0.3, -1.05, 0.14), (0.55, 0.32, 0.28), -0.3),
                       ((1.95, 0.6, 0.12), (0.4, 0.3, 0.24), 0.9)):
        _block(bm, rng, Vector(at), Vector(sz), Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "X"))
    for f in bm.faces:
        if f.material_index not in (0, 1):
            f.material_index = 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link("conduit_frag", bm)
    o.data.materials.append(M["rubble_stone"])   # 줄눈 없는 큰 돌(벽돌 무늬 ruin_block은 돌 하나가 잔 벽돌로 보였다)
    o.data.materials.append(M["conduit_groove"])
    _cube_uv(o, 0.5)
    _ground_center(o)
    o.data.transform(Matrix.Translation((0, 0, -0.08)))   # 땅에 조금 묻힘
    return o


def make_beam(seed: int):
    """불탄 들보: 3.6m 각목, 한쪽 끝은 비스듬히 부러짐. 무너진 집 안팎에 기대거나 눕혀 놓는다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    _block(bm, rng, Vector((0, 0, 0.13)), Vector((3.6, 0.26, 0.26)), Matrix.Identity(4))
    o = _link("ruin_beam", bm)
    o.data.materials.append(M["ruin_wood"])
    for k, (x, ang) in enumerate(((1.75, 0.6), (-1.8, -0.3))):
        rot = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(0.35 * (k + 1), 4, "Y")
        _bool(o, _box_cutter("snap", (x + (0.25 if x > 0 else -0.25), 0, 0.13), (0.6, 0.6, 0.6), rot), "DIFFERENCE")
    o.data.materials[0] = M["ruin_wood"]
    for p in o.data.polygons:
        p.material_index = 0
    _cube_uv(o, 1.0)
    _ground_center(o)
    return o


def make_curb(seed: int):
    """길가 돌 한 줄(x 방향 4m): 다듬은 돌 6~8개, 높이·기울기가 조금씩 다르고 한두 개는 빠져 있다.
    길 가장자리를 따라 이어 놓으면 '돌로 쌓은 길'의 테두리가 된다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    x = -2.0
    while x < 2.0:
        ln = rng.uniform(0.42, 0.66)
        if rng.random() > 0.14:
            wid = rng.uniform(0.3, 0.4)
            hgt = rng.uniform(0.2, 0.34)
            rot = (Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.1, 0.1), 4, "X")
                   @ Matrix.Rotation(rng.uniform(-0.06, 0.06), 4, "Y"))
            _block(bm, rng, Vector((x + ln / 2, rng.uniform(-0.04, 0.04), hgt / 2 - 0.1)), Vector((ln, wid, hgt)), rot)
        x += ln + rng.uniform(0.02, 0.06)
    o = _link("curb_stones", bm)
    o.data.materials.append(M["ruin_block"])
    _cube_uv(o, 0.8)
    return o


# ------------------------------------------------------------------ 등불 기둥·석상

def _lathe(bm, prof: list, sides: int, sx: float, sy: float, mat: int, fold=None, cap_top=True):
    """회전체: prof = [(z, r)...] 아래→위. sx·sy = 단면 타원 비율, fold(θ, z) = 반지름 덧셈(옷 주름)."""
    rings = []
    for z, r in prof:
        ring = []
        for k in range(sides):
            t = math.tau * k / sides
            rr = r + (fold(t, z) if fold else 0.0)
            ring.append(bm.verts.new((math.cos(t) * rr * sx, math.sin(t) * rr * sy, z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            f = bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
            f.material_index = mat
            f.smooth = True
    f = bm.faces.new(rings[0][::-1])
    f.material_index = mat
    if cap_top:
        f = bm.faces.new(rings[-1])
        f.material_index = mat
    return rings


def _box_into(bm, center, size, rot: Matrix, mat: int, bevel: float = 0.0) -> None:
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.scale(b, vec=Vector(size), verts=b.verts[:])
    if bevel > 0:
        bmesh.ops.bevel(b, geom=b.edges[:], offset=bevel, segments=1, affect="EDGES")
    bmesh.ops.transform(b, matrix=Matrix.Translation(center) @ rot, verts=b.verts[:])
    for f in b.faces:
        f.material_index = mat
    me = bpy.data.meshes.new("tmp_box")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


# ------------------------------------------------------------------ 잿불 야영지(바이블 3-2: 폐허 자재로 지은 요새)

def _stake(bm, rng: random.Random, x: float, y: float, h: float, r: float, mat: int) -> None:
    """끝을 깎은 말뚝 하나(팔각, 살짝 기움)."""
    prof = [(0.0, r), (h * 0.5, r * rng.uniform(0.95, 1.05)), (h, r * 0.92), (h + 0.32, 0.025)]
    rings = _lathe(bm, prof, 7, 1.0, 1.0, mat, cap_top=True)
    tilt = Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "X") @ Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Y")
    for ring in rings:
        for v in ring:
            v.co = (tilt @ v.co) + Vector((x, y, 0.0))


def make_palisade(seed: int):
    """야영지 담 한 칸(x 방향 4m, 앞 = -y): 무너진 성채 돌로 쌓은 낮은 기초 + 끝을 깎은 말뚝 줄 + 묶은 띠 두 줄.
    폐허 자재로 지은 요새(바이블 3-2) — 돌은 옛 성벽 돌(ruin_block), 말뚝은 그을린 나무(ruin_wood)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    x = -2.0
    while x < 2.0:  # 기초 돌
        ln = rng.uniform(0.45, 0.75)
        hgt = rng.uniform(0.38, 0.55)
        rot = Matrix.Rotation(rng.uniform(-0.06, 0.06), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "X")
        _block(bm, rng, Vector((x + ln / 2, rng.uniform(-0.05, 0.05), hgt / 2 - 0.08)), Vector((ln, 0.75, hgt)), rot)
        x += ln + rng.uniform(0.0, 0.04)
    n = 15
    for k in range(n):
        sx = -2.0 + (k + 0.5) * 4.0 / n + rng.uniform(-0.03, 0.03)
        _stake(bm, rng, sx, rng.uniform(-0.04, 0.04), rng.uniform(2.5, 3.1), rng.uniform(0.11, 0.14), 1)
    for z in (1.05, 2.05):  # 묶은 띠(앞에서 말뚝을 가로지르는 각목)
        _box_into(bm, (0, -0.15, z + rng.uniform(-0.05, 0.05)), (4.05, 0.1, 0.14),
                  Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Y"), 1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link("palisade", bm)
    o.data.materials.append(M["ruin_block"])
    o.data.materials.append(M["ruin_wood"])
    _cube_uv(o, 0.7)
    return o


def make_camp_gate(seed: int):
    """야영지 문(g1.3.89, 폭 약 6.2m, 높이 약 6m, 앞 = -y): 시안 b01 s101(돌 아치 담)·s202(돌 요새) — 2판(작은 돌 기초 위
    나무 망루 둘 + 들보)은 비계처럼 읽혔다 → 쌓은 돌 문탑 둘 + 그 사이 돌 아치(쐐기돌) + 아치 위 걷는 길·성가퀴 +
    안쪽으로 열린 판자 문 두 짝 + 아치 밑 매단 룬 등불 틀 + 문 양옆 횃불 받침(불꽃·빛은 게임이 붙인다: 받침 위치
    (±1.45, -0.85, 2.55), 룬 등불 (0, -0.55, 3.17) — map_view._build_camp와 맞춤). 문 사이(폭 2.8m)로 오간다."""
    import camp_kit as C   # camp_kit가 이 파일을 불러 쓰므로 여기서만
    rng = random.Random(seed)
    bm = bmesh.new()
    BL, WD, IR, CR = 0, 1, 2, 3
    th = 1.6
    h = 4.6
    for side in (-1, 1):
        cx = side * 2.25
        # 문탑: 굽 + 쌓은 돌(속이 찬 덩어리) — 모서리 큰 돌
        C._course_wall(bm, rng, Vector((cx - 0.95, 0)), Vector((cx + 0.95, 0)), th + 0.2, -0.05, 0.45, BL, course=0.5)
        C._course_wall(bm, rng, Vector((cx - 0.85, 0)), Vector((cx + 0.85, 0)), th, 0.45, h, BL, course=0.38)
        z = 0.45
        k = 0
        while z < h - 0.1:
            hh = min(0.44, h - z)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    long_x = (k + (sx > 0)) % 2 == 0
                    sz = (0.6, 0.44, hh) if long_x else (0.44, 0.6, hh)
                    C._blk(bm, rng, (cx + sx * (0.85 - sz[0] / 2 + 0.03), sy * (th / 2 - sz[1] / 2 + 0.03), z + hh / 2),
                           (sz[0], sz[1], hh), Matrix.Identity(4), BL)
            z += hh
            k += 1
        # 성가퀴(탑 위 네 귀퉁이 + 앞뒤)
        for sy in (-1, 1):
            x = cx - 0.85
            while x < cx + 0.75:
                C._blk(bm, rng, (x + 0.24, sy * (th / 2 - 0.15), h + 0.36), (0.48, 0.3, 0.72 * rng.uniform(0.92, 1.04)),
                       Matrix.Identity(4), BL)
                x += 0.82
        # 불 켜진 화살 구멍(앞면, 바깥쪽 탑 높이 3.4)
        C._box(bm, (cx + side * 0.35, -th / 2 - 0.02, 3.4), (0.13, 0.04, 0.6), Matrix.Identity(4), CR)
        # 횃불 받침(쇠 바구니): 문 쪽 탑 앞 모서리
        bx = side * 1.45
        _box_into(bm, (bx, -0.72 - 0.08, 2.45), (0.06, 0.24, 0.06), Matrix.Identity(4), IR)
        _box_into(bm, (bx, -0.85, 2.55), (0.2, 0.2, 0.16), Matrix.Identity(4), IR)
    # 돌 아치: 문탑 안쪽 면(±1.4) 사이, 기둥선 높이 3.0 → 꼭대기 4.4 (쐐기돌 11개, 깊이 = 탑 두께)
    r_in, r_out = 1.4, 2.0
    zs = 3.0
    n = 11
    for kk in range(n):
        a0 = math.pi * kk / n
        a1 = math.pi * (kk + 1) / n
        am = (a0 + a1) / 2
        rm = (r_in + r_out) / 2
        c = Vector((math.cos(am) * rm, 0, zs + math.sin(am) * rm * 0.72))
        rot = Matrix.Rotation(-(am - math.pi / 2), 4, "Y")
        ln = 2 * rm * math.sin((a1 - a0) / 2) - 0.03
        C._blk(bm, rng, (c.x, c.y, c.z), (ln, th - 0.04, r_out - r_in), rot, BL)
    # 아치 위 벽(아치 등과 탑 사이를 채움) + 걷는 길 판 + 앞뒤 성가퀴
    C._course_wall(bm, rng, Vector((-1.42, 0)), Vector((1.42, 0)), th - 0.1, zs + 1.0, h, BL, course=0.34)
    for sxx in (-1, 1):
        C._course_wall(bm, rng, Vector((sxx * 1.42, 0)), Vector((sxx * 0.95, 0)), th - 0.1, zs, zs + 1.0, BL, course=0.33)
    for kk in range(12):
        x = -1.4 + (kk + 0.5) * (2.8 / 12)
        _box_into(bm, (x, 0, h + 0.03), (2.8 / 12 - 0.015, th - 0.5, 0.05), Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z"), WD)
    for sy in (-1, 1):
        x = -1.35
        while x < 1.3:
            C._blk(bm, rng, (x + 0.24, sy * (th / 2 - 0.15), h + 0.34), (0.48, 0.3, 0.68 * rng.uniform(0.9, 1.04)),
                   Matrix.Identity(4), BL)
            x += 0.84
    # 아치 꼭대기에서 매단 룬 등불 틀(사슬 + 쇠 틀 + 호박 결정)
    _box_into(bm, (0, -0.55, 3.88), (0.04, 0.04, 0.88), Matrix.Identity(4), IR)
    _box_into(bm, (0, -0.55, 3.32), (0.3, 0.3, 0.06), Matrix.Identity(4), IR)
    _box_into(bm, (0, -0.55, 3.02), (0.3, 0.3, 0.06), Matrix.Identity(4), IR)
    for px in (-0.13, 0.13):
        for py in (-0.13, 0.13):
            _box_into(bm, (px, -0.55 + py, 3.17), (0.035, 0.035, 0.34), Matrix.Identity(4), IR)
    c = Vector((0, -0.55, 3.17))
    top = bm.verts.new(c + Vector((0, 0, 0.14)))
    bot = bm.verts.new(c - Vector((0, 0, 0.12)))
    mid = [bm.verts.new(c + Vector((math.cos(a) * 0.07, math.sin(a) * 0.07, 0))) for a in (math.tau * k / 6 for k in range(6))]
    for k in range(6):
        f = bm.faces.new((mid[k], mid[(k + 1) % 6], top))
        f.material_index = CR
        f = bm.faces.new((mid[(k + 1) % 6], mid[k], bot))
        f.material_index = CR
    # 판자 문 두 짝: 경첩(±1.3)에서 바깥(-y)으로 92° 활짝 열림
    for side in (-1, 1):
        hinge = Vector((side * 1.3, -th / 2 + 0.15, 0))
        ang = side * math.radians(92)
        rot = Matrix.Rotation(ang, 4, "Z")
        for k in range(6):
            w = 1.3 / 6
            x_local = -side * (k + 0.5) * w
            hgt = 3.05 + rng.uniform(-0.12, 0.08)
            ctr = hinge + rot @ Vector((x_local, 0, 0))
            _box_into(bm, (ctr.x, ctr.y, hgt / 2 + 0.05), (w - 0.015, 0.08, hgt), rot, WD)
        for z in (0.7, 2.4):
            ctr = hinge + rot @ Vector((-side * 0.65, 0.07, 0))
            _box_into(bm, (ctr.x, ctr.y, z), (1.25, 0.06, 0.16), rot, WD)
            ctr2 = hinge + rot @ Vector((-side * 0.65, 0.1, 0))
            _box_into(bm, (ctr2.x, ctr2.y, z), (1.2, 0.02, 0.06), rot, IR)   # 쇠 띠
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = _link("camp_gate", bm)
    for m in ("ruin_block", "ruin_wood", "lamp_iron", "lamp_crystal"):
        o.data.materials.append(M[m])
    _cube_uv(o, 0.7)
    return o


def _rod(bm, p0: Vector, p1: Vector, t: float, mat: int) -> None:
    """두 점 사이 가는 막대(밧줄·끈): 단면 t × t 상자."""
    d = p1 - p0
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    _box_into(bm, (p0 + p1) / 2, (t, t, d.length), rot, mat)


def _tube_line(bm, pts: list, radii: list, sides: int, mat: int) -> None:
    """점 줄을 따라가는 굵기가 바뀌는 관(끝은 막음). 둥근 천 말이·끈."""
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        b = d.cross(a)
        rings.append([bm.verts.new(p + (a * math.cos(math.tau * k / sides) + b * math.sin(math.tau * k / sides)) * radii[i])
                      for k in range(sides)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            f = bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
            f.material_index = mat
            f.smooth = True
            c = sum((v.co for v in f.verts), Vector()) / 4
            f.normal_update()
            mid = (sum((v.co for v in r0), Vector()) + sum((v.co for v in r1), Vector())) / (2 * sides)
            if f.normal.dot(c - mid) < 0:
                f.normal_flip()
    for ring, sgn in ((rings[0], -1), (rings[-1], 1)):
        f = bm.faces.new(ring)
        f.material_index = mat
        f.normal_update()
        end = (pts[-1] - pts[-2]) if sgn > 0 else (pts[0] - pts[1])
        if f.normal.dot(end) < 0:
            f.normal_flip()


def _face_out(bm, verts, out: Vector, mat: int):
    """면을 만들고 바깥(out) 쪽을 보게 뒤집는다(열린 천이라 recalc_face_normals를 쓸 수 없다)."""
    f = bm.faces.new(verts)
    f.normal_update()
    if f.normal.dot(out) < 0:
        f.normal_flip()
    f.material_index = mat
    f.smooth = mat == 0
    return f


def make_tent(seed: int):
    """야영지 천막(3.2 × 2.6m, 높이 2.05m, 입구 = -y): 앞뒤 기둥 + 용마루, 기둥 사이로 처진 두 장의 천(아래 단은
    말뚝 사이가 들려 물결), 뒤 막이, 앞은 왼쪽 자락만 내리고 오른쪽은 말아 묶어 어두운 안이 보인다.
    밧줄 6가닥이 말뚝으로 당긴다. 천은 안팎 두 겹(안쪽은 어두운 천 — 열린 입구로 들여다보이는 곳).
    천은 잿빛 거친 천(tent_cloth) — 불빛을 받으면 따뜻하게, 아니면 잿빛(아트 규칙 0장).
    g1.3.18: 밋밋한 판 두 장처럼 보이던 것 → 말뚝 쪽으로 당겨 생긴 세로 주름, 흙 튄 아랫단(tent_dirt),
    덧댄 가죽 조각(hide), 용마루에 걸친 짐승 털가죽(fur, 끝이 들쭉날쭉), 아랫단을 누른 돌, 안에 말아 둔 깔개,
    입구 용마루 끝에 매단 룬 부적(희미한 호박빛 — '룬의 힘으로 버티는 시대')."""
    rng = random.Random(seed)
    bm = bmesh.new()
    L, W, H = 3.2, 2.6, 2.05
    ny, nz = 16, 6
    for y in (-L / 2, L / 2):
        _box_into(bm, (0, y, (H + 0.2) / 2), (0.075, 0.075, H + 0.2), Matrix.Identity(4), 1)
    _box_into(bm, (0, -0.1, H + 0.03), (0.08, L + 0.6, 0.08), Matrix.Identity(4), 1)   # 앞으로 0.4m 내민 용마루
    ph = {-1: rng.uniform(0, math.tau), 1: rng.uniform(0, math.tau)}

    def surf(side: int, tj: float, t: float) -> Vector:
        """천 겉면(흔들림 없는 매끈한 면) — 덧댄 조각·털가죽·돌이 여기에 붙는다."""
        ridge = H - 0.07 * math.sin(math.pi * tj)
        hem = 0.04 + 0.11 * abs(math.sin(2 * math.pi * tj))       # 말뚝(앞·가운데·뒤) 사이가 들린다
        belly = 0.08 * math.sin(math.pi * t) * math.sin(math.pi * tj)  # 기둥 사이 천이 안으로 처진다
        # 세로 주름: 말뚝이 당기는 아랫단 쪽으로 갈수록 깊다(한 칸 사이 4번 접힘)
        fold = 0.05 * t ** 1.3 * math.sin(2 * math.pi * tj * 4 + ph[side]) * (0.55 + 0.45 * abs(math.sin(2 * math.pi * tj)))
        x = side * (W / 2) * t - side * belly * 0.7 + side * fold
        z = ridge * (1 - t) + hem * t - belly * 0.6 + fold * 0.25
        return Vector((x, -L / 2 + L * tj, z))

    def cloth(side: int, j: int, k: int) -> Vector:
        p = surf(side, j / ny, k / nz)
        if 0 < k < nz and 0 < j < ny:
            p.x += side * rng.uniform(-0.008, 0.008)
            p.z += rng.uniform(-0.008, 0.008)
        return p

    outers = {}
    for side in (-1, 1):
        grid = [[cloth(side, j, k) for k in range(nz + 1)] for j in range(ny + 1)]
        outer = [[bm.verts.new(p) for p in row] for row in grid]
        inner = [[bm.verts.new(p - Vector((side * 0.02, 0, 0.014))) for p in row] for row in grid]
        outers[side] = grid
        out = Vector((side, 0, 1.2)).normalized()
        for j in range(ny):
            for k in range(nz):
                mat = 5 if k == nz - 1 else 0          # 맨 아랫단 = 흙 튄 천
                _face_out(bm, (outer[j][k], outer[j + 1][k], outer[j + 1][k + 1], outer[j][k + 1]), out, mat)
                _face_out(bm, (inner[j][k], inner[j + 1][k], inner[j + 1][k + 1], inner[j][k + 1]), -out, 2)
        # 아래 단 두께(안팎을 잇는 좁은 띠)
        for j in range(ny):
            _face_out(bm, (outer[j][nz], outer[j + 1][nz], inner[j + 1][nz], inner[j][nz]), Vector((0, 0, -1)), 5)

    def gable(y: float, out_y: float, half: str) -> None:
        """앞·뒤 막이(삼각). half = 'both' | 'left'. 가운데가 살짝 안으로 처진다. 안팎 두 겹. 아랫단은 흙 튄 천."""
        rows, cols = 4, 6
        for mat, off, face in ((0, 0.0, out_y), (2, -0.02 * out_y, -out_y)):
            apex = bm.verts.new((0.0, y + off, H))
            pts = [[apex] * (cols + 1)]
            for r in range(1, rows + 1):
                t = r / rows
                z = H * (1 - t) + 0.04 * t
                xl = -(W / 2) * t
                xr = 0.0 if half == "left" else (W / 2) * t
                row = []
                for c in range(cols + 1):
                    u = c / cols
                    sag = 0.05 * math.sin(math.pi * u) * math.sin(math.pi * t)
                    row.append(bm.verts.new((xl + (xr - xl) * u, y + off - out_y * sag, z)))
                pts.append(row)
            for r in range(rows):
                m = 5 if (mat == 0 and r == rows - 1) else mat
                for c in range(cols):
                    if r == 0:
                        vs = (apex, pts[1][c], pts[1][c + 1])
                    else:
                        vs = (pts[r][c], pts[r][c + 1], pts[r + 1][c + 1], pts[r + 1][c])
                    _face_out(bm, vs, Vector((0, face, 0)), m)
        if half == "left":
            # 내린 자락 끝(가운데 세로 단)을 굵은 띠로
            _rod(bm, Vector((0.0, y - 0.01 * out_y, H - 0.05)), Vector((-0.02, y - 0.01 * out_y, 0.06)), 0.035, 0)

    gable(L / 2, 1.0, "both")
    gable(-L / 2, -1.0, "left")
    # 오른쪽 자락: 말아서 기둥 옆에 묶었다(가운데가 불룩한 천 말이 + 끈 두 가닥)
    top = Vector((0.1, -L / 2 - 0.05, H - 0.1))
    bot = Vector((W / 2 - 0.1, -L / 2 - 0.06, 0.2))
    pts = [top.lerp(bot, i / 6) + Vector((0, -0.015 * math.sin(math.pi * i / 6), 0)) for i in range(7)]
    _tube_line(bm, pts, [0.05 + 0.045 * math.sin(math.pi * i / 6) for i in range(7)], 7, 0)
    for t in (0.3, 0.7):
        q = top.lerp(bot, t)
        d = (bot - top).normalized()
        nrm = d.cross(Vector((0, 1, 0))).normalized()
        _rod(bm, q + nrm * 0.1 + Vector((0, -0.02, 0)), q - nrm * 0.1 + Vector((0, -0.02, 0)), 0.02, 3)
    # 안 바닥(깔개): 열린 입구로 보이는 어두운 바닥 + 입구 안쪽에 말아 둔 털 깔개
    fl = [bm.verts.new(p) for p in ((-W / 2 + 0.1, -L / 2 + 0.05, 0.02), (W / 2 - 0.1, -L / 2 + 0.05, 0.02),
                                     (W / 2 - 0.1, L / 2 - 0.05, 0.02), (-W / 2 + 0.1, L / 2 - 0.05, 0.02))]
    _face_out(bm, fl, Vector((0, 0, 1)), 2)
    roll = [Vector((0.05 + 0.9 * i / 5, -L / 2 + 0.55 + 0.05 * math.sin(i), 0.13)) for i in range(6)]
    _tube_line(bm, roll, [0.1, 0.12, 0.125, 0.125, 0.12, 0.1], 7, 6)
    _rod(bm, roll[2] + Vector((0, -0.13, 0.0)), roll[2] + Vector((0, 0.13, 0.0)), 0.02, 3)

    def patch(side: int, j0: float, k0: float, dj: float, dk: float, lift: float) -> None:
        """덧댄 가죽 조각: 천 겉면을 따라 휜 네모(바깥으로 살짝 띄운다)."""
        out = Vector((side, 0, 1.2)).normalized()
        n_j, n_k = 3, 2
        vs = [[bm.verts.new(surf(side, (j0 + dj * a / n_j) / ny, (k0 + dk * b / n_k) / nz) + out * lift)
               for b in range(n_k + 1)] for a in range(n_j + 1)]
        for a in range(n_j):
            for b in range(n_k):
                _face_out(bm, (vs[a][b], vs[a + 1][b], vs[a + 1][b + 1], vs[a][b + 1]), out, 4)

    for side in (-1, 1):
        for _ in range(2):
            patch(side, rng.uniform(1.0, ny - 4.0), rng.uniform(1.2, 3.0), rng.uniform(1.6, 2.6), rng.uniform(0.9, 1.4),
                  0.026)
    # 용마루에 걸친 짐승 털가죽: 한쪽은 길게, 한쪽은 짧게 흘러내리고 끝이 들쭉날쭉
    j_a, j_b = 0.52, 0.86
    reach = {-1: 0.42, 1: 0.3}
    cols, rows = 7, 10
    fur = []
    for ci in range(cols + 1):
        tj = j_a + (j_b - j_a) * ci / cols
        row = []
        for ri in range(rows + 1):
            u = -1 + 2 * ri / rows
            side = -1 if u < 0 else 1
            rag = 0.0
            if ri in (0, rows):
                rag = rng.uniform(-0.06, 0.06)
            t = max(0.0, abs(u) * (reach[side] + rag))
            p = surf(side, tj, t) + Vector((side * 0.045 * min(1.0, t * 6), 0, 0.055 + 0.01 * noise.noise(Vector((tj * 9, u * 5, 0.3)))))
            if ci in (0, cols):
                p.y += rng.uniform(-0.05, 0.05)
            row.append(bm.verts.new(p))
        fur.append(row)
    for ci in range(cols):
        for ri in range(rows):
            _face_out(bm, (fur[ci][ri], fur[ci + 1][ri], fur[ci + 1][ri + 1], fur[ci][ri + 1]), Vector((0, 0, 1)), 6)
    # 아랫단을 누른 돌(바람에 들리지 않게)
    for side in (-1, 1):
        for tj in (0.18, 0.38, 0.64, 0.83):
            tj += rng.uniform(-0.04, 0.04)
            p = surf(side, tj, 1.0)
            before = set(bm.faces)
            _rock(bm, rng, Vector((p.x + side * 0.1, p.y, 0.07)),
                  Vector((rng.uniform(0.3, 0.4), rng.uniform(0.26, 0.36), rng.uniform(0.18, 0.24))),
                  Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
            for f in set(bm.faces) - before:
                f.material_index = 7
    # 밧줄 + 말뚝
    ropes = [(Vector((0, -L / 2 - 0.3, H + 0.1)), Vector((0, -L / 2 - 1.25, 0.03))),
             (Vector((0, L / 2, H + 0.16)), Vector((0, L / 2 + 1.15, 0.03)))]
    for side in (-1, 1):
        for yy in (-L / 4, L / 4):
            ropes.append((surf(side, 0.125 if yy < 0 else 0.875, 1 / 3) + Vector((side * 0.02, 0, 0)),
                          Vector((side * (W / 2 + 0.85), yy * 1.15, 0.03))))
    for p0, p1 in ropes:
        _rod(bm, p0, p1, 0.022, 3)
        tilt = Matrix.Rotation(rng.uniform(-0.25, 0.25), 4, "X") @ Matrix.Rotation(rng.uniform(-0.25, 0.25), 4, "Y")
        _box_into(bm, (p1.x, p1.y, 0.08), (0.05, 0.05, 0.26), tilt, 1)
    # 입구 용마루 끝의 룬 부적: 끈에 매단 새긴 돌 조각(희미한 호박빛) + 아래 짐승 뼈 두 개
    tip = Vector((0.0, -L / 2 - 0.36, H - 0.01))
    charm = tip + Vector((0, 0, -0.42))
    _rod(bm, tip, charm + Vector((0, 0, 0.05)), 0.012, 3)
    _box_into(bm, charm, (0.075, 0.03, 0.11), Matrix.Rotation(0.15, 4, "Z"), 8, bevel=0.01)
    for dx in (-0.035, 0.035):
        _rod(bm, charm + Vector((dx * 0.5, 0, -0.05)), charm + Vector((dx, -0.01, -0.2)), 0.018, 9)
    o = _link("camp_tent", bm)
    for m in ("tent_cloth", "ruin_wood", "tent_inner", "tent_rope", "hide", "tent_dirt", "fur", "rubble_stone",
              "rune_faint", "bone"):
        o.data.materials.append(M[m])
    _cube_uv(o, 0.6)
    for p in o.data.polygons:
        p.use_smooth = p.material_index in (0, 4, 5, 6)
    return o


def make_statue(seed: int):
    """반쯤 묻힌 석상: 두건 쓴 기사가 대검을 몸 앞에 세워 두 손으로 쥔 모습(옛 성채의 수호상).
    땅에 0.7m 묻히고 비스듬히 기울었으며, 오른 어깨가 깨져 나갔다. 회전체 옷(세로 주름) + 상자 팔·검."""
    rng = random.Random(seed)
    bm = bmesh.new()

    def fold(t: float, z: float) -> float:
        k = max(0.0, 1.0 - z / 1.6)
        return 0.035 * math.sin(t * 9 + 0.6) * k + 0.015 * math.sin(t * 17) * k

    prof = [(0.0, 0.62), (0.4, 0.6), (0.9, 0.52), (1.3, 0.45), (1.7, 0.5), (2.0, 0.53), (2.14, 0.4),
            (2.22, 0.2), (2.3, 0.2), (2.42, 0.27), (2.62, 0.28), (2.78, 0.22), (2.88, 0.1), (2.92, 0.02)]
    _lathe(bm, prof, 20, 1.18, 0.74, 0, fold)
    # 받침돌
    _box_into(bm, (0, 0, -0.1), (1.7, 1.3, 0.5), Matrix.Identity(4), 0, 0.05)
    # 대검: 칼날(아래 끝은 받침에 닿음) · 코등이 · 손잡이 · 두 손
    yf = -0.62
    _box_into(bm, (0, yf, 0.85), (0.16, 0.06, 1.3), Matrix.Identity(4), 0, 0.01)
    _box_into(bm, (0, yf, 1.53), (0.62, 0.1, 0.09), Matrix.Identity(4), 0, 0.015)
    _box_into(bm, (0, yf, 1.72), (0.07, 0.07, 0.32), Matrix.Identity(4), 0, 0.01)
    _box_into(bm, (0, yf - 0.02, 1.68), (0.2, 0.15, 0.2), Matrix.Identity(4), 0, 0.04)
    # 팔: 어깨 → 손(앞 가운데)
    for side in (-1, 1):
        sh = Vector((side * 0.5, -0.05, 1.98))
        hand = Vector((side * 0.06, yf + 0.06, 1.7))
        mid = (sh + hand) / 2
        rot = (hand - sh).to_track_quat("Z", "Y").to_matrix().to_4x4()
        _box_into(bm, mid, (0.2, 0.18, (hand - sh).length + 0.08), rot, 0, 0.05)
        _box_into(bm, sh + Vector((0, 0, 0.02)), (0.34, 0.36, 0.22), Matrix.Rotation(side * 0.2, 4, "Y"), 0, 0.06)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # 두건 속 얼굴 자리: 어두운 판(불리언 없이 — 겹친 덩어리라 깎으면 모양이 깨진다)
    _box_into(bm, (0, -0.205, 2.54), (0.2, 0.03, 0.22), Matrix.Identity(4), 1)
    o = _link("statue_buried", bm)
    o.data.materials.append(M["statue_stone"])
    o.data.materials.append(M["rune_crack"])
    _cube_uv(o, 0.6)
    # 기울이고 묻기(땅 밑 면은 남는다 — 몇십 개라 그대로 둔다)
    o.data.transform(Matrix.Rotation(math.radians(rng.uniform(7, 11)), 4, "Y")
                     @ Matrix.Rotation(math.radians(rng.uniform(-5, 5)), 4, "X"))
    o.data.transform(Matrix.Translation((0, 0, -0.7)))
    vs = [v.co for v in o.data.vertices]
    cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2
    cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
    o.data.transform(Matrix.Translation((-cx, -cy, -0.05)))
    return o


# ------------------------------------------------------------------ 확인·내보내기

def preview(objs: list, folder: str) -> None:
    """조각마다 게임 카메라와 비슷한 비스듬한 위(앞 왼쪽 위)에서 한 장씩 그린다: <폴더>/<이름>.png."""
    os.makedirs(folder, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.render.resolution_x, sc.render.resolution_y = 900, 640
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.06, 0.065, 1)
    cam = bpy.data.objects.new("PCam", bpy.data.cameras.new("PCam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 35
    for i, (loc, e) in enumerate((((-20, -30, 30), 60000), ((30, 10, 20), 25000))):
        lo = bpy.data.objects.new(f"PL{i}", bpy.data.lights.new(f"PL{i}", "POINT"))
        lo.data.energy = e
        lo.location = loc
        sc.collection.objects.link(lo)
    for o in objs:
        for other in objs:
            other.hide_render = other is not o
        dims = _size(o)
        r = max(dims.x, dims.y, dims.z * 1.4, 2.0)
        ctr = Vector((0, 0, dims.z * 0.4))
        cam.location = ctr + Vector((-0.55, -0.85, 0.75)).normalized() * r * 1.55
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(folder, o.name + ".png")
        bpy.ops.render.render(write_still=True)
    for o in objs:
        o.hide_render = False


def export(o, out_dir: str) -> None:
    import weather  # g1.3.79: 결 방향 UV·가림·덩어리 색 차이(꼭짓점 색 Col) — 찰흙처럼 보이던 건물
    weather.weather(o)
    for ob in bpy.data.objects:
        ob.select_set(ob == o)
    bpy.context.view_layer.objects.active = o
    path = os.path.join(out_dir, o.name, o.name + ".gltf")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True,
                              export_animations=False, export_skins=False, export_yup=True,
                              export_image_format="JPEG", export_texture_dir="textures", export_cameras=False,
                              export_lights=False, export_vertex_color="ACTIVE")
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print(f"조각 {o.name:14s} 삼각형 {tris:6d} · 크기 {tuple(round(v, 1) for v in _size(o))}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[1:])
    _reset()
    for name, (col, metal, rough) in MATS.items():
        M[name] = _flat_mat(name, (*col, 1.0), metal, rough)
    makers = {
        "ruin_wall_tall": lambda: make_wall("ruin_wall_tall", 6.0, 1.2, 3.0, 5.6, 1),
        "ruin_wall_half": lambda: make_wall("ruin_wall_half", 6.0, 0.75, 1.3, 2.9, 2),
        "ruin_wall_low": lambda: make_wall("ruin_wall_low", 5.0, 0.75, 0.35, 1.0, 3),
        "ruin_wall_window": lambda: make_wall("ruin_wall_window", 5.0, 0.75, 2.2, 3.8, 9, window=True),
        "ruin_corner": lambda: make_corner(10),
        "ruin_tower": lambda: make_tower(4),
        "rubble_a": lambda: make_rubble("rubble_a", 1.6, 1.4, 0.9, 22, 5),
        "rubble_b": lambda: make_rubble("rubble_b", 3.0, 1.1, 0.7, 30, 6),
        "ruin_beam": lambda: make_beam(11),
        "curb_stones": lambda: make_curb(12),
        "rune_stone": lambda: make_rune_stone(7),
        "conduit_frag": lambda: make_conduit(8),
        "statue_buried": lambda: make_statue(14),
        "palisade": lambda: make_palisade(15),
        "camp_gate": lambda: make_camp_gate(16),
        "camp_tent": lambda: make_tent(17),
    }
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # -I(격리)로 돌아 스크립트 폴더가 경로에 없다
    import camp_kit  # 야영지 건물·시설(같은 재질 표·도구를 쓴다)
    makers.update(camp_kit.makers(sys.modules[__name__]))
    import crypt_kit  # 묘역 던전 꾸밈(묘비·봉분·촛불·돌널·부러진 기둥·흙더미·기운 벽)
    makers.update(crypt_kit.makers(sys.modules[__name__], camp_kit))
    import road_kit  # 길가 이야기 소품(부서진 수레·돌탑·사당·찢긴 깃발·순례자의 짐, g1.3.6)
    makers.update(road_kit.makers(sys.modules[__name__], camp_kit))
    import ash_kit  # 재로 굳은 시체(쓰러짐·무릎 꿇음·기어감·웅크림, g1.3.39)
    makers.update(ash_kit.makers(sys.modules[__name__], a.out))
    import runetech_kit  # 고대 룬 공학 유적·빛나는 자연(g1.3.59 판타지 배경 시범)
    makers.update(runetech_kit.makers(sys.modules[__name__]))
    import world_kit  # 지상 확장·여러 지하·작은 심연(g1.3.61)
    makers.update(world_kit.makers(sys.modules[__name__], runetech_kit))
    import camp_kit2  # 잿불 야영지 2판(g1.3.77): 고대 룬 고리 위 요새 — 같은 이름은 덮어씀
    makers.update(camp_kit2.makers(sys.modules[__name__], camp_kit, runetech_kit))
    import ring_kit  # 고대 룬 고리·룬 핵 화톳불·룬 선돌 3판(g1.3.84): 돌덩이·판 홈·스캔 바위 — 같은 이름은 덮어씀
    makers.update(ring_kit.makers(sys.modules[__name__], camp_kit, camp_kit2, runetech_kit, a.out))
    import castle_kit  # 무너진 성(g1.3.95, 시안 a05): 큰 탑·작은 탑·뾰족 아치 성벽
    makers.update(castle_kit.makers(sys.modules[__name__], camp_kit, camp_kit2))
    import tree_kit  # 이끼 낀 거목(g1.3.96, 시안 a02): 판뿌리·땅 위 뿌리·쿠션 이끼
    makers.update(tree_kit.makers(sys.modules[__name__]))
    import cliff_kit  # 광맥 절벽(g1.3.97, 시안 a08): 세로 결 바위 기둥 무더기 + 주황 광맥
    makers.update(cliff_kit.makers(sys.modules[__name__]))
    only = [s for s in a.only.split(",") if s] or list(makers)
    made = [makers[k]() for k in only]
    for o in made:
        export(o, a.out)
    if a.preview:
        preview(made, a.preview)


if __name__ == "__main__":
    main()
