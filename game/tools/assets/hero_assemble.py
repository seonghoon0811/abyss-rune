"""주인공(광전사·남) 몸 조립 — Blender(bpy)로 실행한다. build_assets.py build --only hero 가 부른다.

  <bpy python> -I hero_assemble.py --outfit <Male_Ranger.gltf> --body <Superhero_Male_FullBody.gltf>
                                    --hair-dir <머리카락 gltf 폴더> --out <hero_m.glb> [--preview <png 폴더>]

아트 규칙 3-1 광전사: 넓은 역삼각형 · 대검(g1.3.53부터 등 방패 없음) · 기운 망토 · 주워 입은 강철 조각 · 방랑자 차림.
- 옷: Quaternius Modular Character Outfits(Ranger) — 두건은 사냥꾼 실루엣이라 뺀다. 어깨 갑옷은 한쪽뿐이라
  거울로 하나 더 만들어 양어깨에 둔다(넓은 역삼각형).
- 머리: Quaternius Universal Base Characters 몸에서 목 위만 잘라 옷 뼈대에 다시 잇는다(두 뼈대는 이름·관절 위치가 같다).
- 망토·방패·흉갑: 여기서 직접 만든다. 망토는 어깨에서 늘어지게(위에서부터 가장 튀어나온 곳을 따라 내려감),
  방패는 연형(위 둥글고 아래 뾰족) 나무판 + 쇠 테두리 + 성채 문장 돋을새김, 금이 아래 판에서 갈라져 있다.
  흉갑은 조끼 가슴에 광선을 쏴 곡면을 따 만든 강철 한 장(가운데 등줄).
- 재질은 이름만 붙인다(hero_outfit·hero_skin·hero_face·hero_hair·hero_eyes·hero_cloak·hero_wood·hero_iron).
  질감 연결과 색 바꾸기는 build_assets.py가 한다.
뼈 이름은 UAL과 같다(root, pelvis, spine_01~03, neck_01, Head, clavicle_l …).
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector

NECK_CUT = 1.46        # 머리 메시를 이 높이(m) 아래로 자른다 — 옷 깃(1.60)이 목을 덮는다
HEAD_HALF_X = 0.14     # 머리·목 옆 폭(m) — 귀는 0.09, 어깨 살은 옷이 덮는다
CLOAK_TOP = 1.47       # 어깨 쪽 윗단 높이. 가운데(목 뒤)는 CLOAK_COLLAR까지 올라와 목덜미를 덮는다
CLOAK_COLLAR = 1.56
CLOAK_BOTTOM = 0.66
CLOAK_HALF_TOP = 0.19
CLOAK_HALF_BOTTOM = 0.27
CLOAK_GAP = 0.03       # 몸에서 띄우는 거리(m)
CLOAK_BONE_ROWS = (0.22, 0.5, 0.78, 1.0)   # 망토 뼈 관절 높이(t: 윗단 0 → 아랫단 1)
CLOAK_CHAIN_S = (-0.72, 0.0, 0.72)          # 망토 뼈 줄 위치(s: 오른쪽 -1 → 왼쪽 1)
CLOAK_CHAIN_NAMES = ("r", "c", "l")
SHIELD_Z = 1.12        # 방패 기준점(윤곽 원점) 높이
SHIELD_SLANT = 16      # 등에 비스듬히 멘 각도(°) — 아래 끝이 한쪽으로
KITE_W = 0.58          # 연형 방패 폭 · 위 아치 꼭대기 · 아치 시작 · 옆이 좁아지기 시작 · 아래 끝(기준점에서 m)
KITE_TOP, KITE_CORNER, KITE_SHOULDER, KITE_TIP = 0.40, 0.27, 0.10, -0.55
KITE_BULGE = 0.055     # 몸을 감싸는 곡면 깊이
KITE_RIM = 0.032       # 쇠 테두리 폭
PLATE_TOP, PLATE_NOTCH, PLATE_BOTTOM, PLATE_POINT = 1.468, 0.035, 1.27, 0.025  # 흉갑 윤곽(m)
PLATE_HW_TOP, PLATE_HW_BOTTOM = 0.158, 0.125
PLATE_GAP, PLATE_THICK, PLATE_RIDGE = 0.006, 0.010, 0.017
DECIMATE = {"Male_Ranger_Feet_Boots": 0.38, "Male_Ranger_Arms_Bracer": 0.6}
MATERIAL_OF = {"MI_Ranger": "hero_outfit", "MI_Regular_Male": "hero_skin", "MI_Superhero_Male": "hero_face",
               "MI_Hair_1": "hero_hair", "MI_Hair_2": "hero_hair", "MI_Eyes": "hero_eyes"}


def _import(path: str) -> list:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    junk = [o for o in new if o.name.startswith("Icosphere")]  # 원본 장면의 빛 표시용 공
    for o in junk:
        bpy.data.objects.remove(o)
    return [o for o in new if o not in junk]


def _rebind(objs: list, arm) -> list:
    """다른 파일에서 들여온 메시를 주인공 뼈대에 잇고, 딸려 온 뼈대는 지운다."""
    meshes = []
    for o in objs:
        if o.type != "MESH":
            continue
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.object = arm
        mw = o.matrix_world.copy()
        o.parent = arm
        o.matrix_world = mw
        meshes.append(o)
    for o in objs:
        if o.type == "ARMATURE":
            bpy.data.objects.remove(o)
    return meshes


def _keep_head(o, z: float, half_x: float) -> None:
    """몸 전체 메시에서 머리·목만 남긴다: z 아래와 옆(|x| > half_x)을 지운다.
    옆을 안 자르면 T자세 팔 윗부분(어깨~손등)이 남아 소매·팔찌를 뚫고 살색 얼룩으로 보인다(g1.1.8까지의 팔 얼룩)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [v for v in bm.verts if (o.matrix_world @ v.co).z < z or abs((o.matrix_world @ v.co).x) > half_x]
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def _swap_side(name: str) -> str:
    if name.endswith("_l"):
        return name[:-2] + "_r"
    if name.endswith("_r"):
        return name[:-2] + "_l"
    return name


def _mirror_copy(o, arm):
    """왼쪽 어깨 갑옷을 거울로 뒤집어 오른쪽 것을 만든다(꼭짓점 그룹 이름도 _l ↔ _r)."""
    c = o.copy()
    c.data = o.data.copy()
    c.name = o.name + "_Mirror"
    bpy.context.scene.collection.objects.link(c)
    bm = bmesh.new()
    bm.from_mesh(c.data)
    for v in bm.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(c.data)
    bm.free()
    names = [g.name for g in c.vertex_groups]
    for g in c.vertex_groups:
        g.name = "__tmp_" + g.name
    for g, n in zip(c.vertex_groups, names):
        g.name = _swap_side(n)
    c.parent = arm
    return c


def _join_skinned(arm, ratio: float = 1.0):
    """뼈대에 붙은 메시를 모두 한 덩어리로 합친다(g1.3.7 그리기 호출 줄이기): 게임은 메시 조각마다가 아니라
    재질마다 한 번 그린다 → 사람 하나 그리기 호출 10~14번 → 재질 수(4~5번). ratio < 1이면 합친 뒤 면 수를 줄인다."""
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if len(meshes) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        with bpy.context.temp_override(active_object=meshes[0], selected_editable_objects=meshes, object=meshes[0]):
            bpy.ops.object.join()
    body = next(o for o in bpy.data.objects if o.type == "MESH")
    body.parent = arm
    if not any(m.type == "ARMATURE" for m in body.modifiers):
        body.modifiers.new("arm", "ARMATURE").object = arm
    if ratio < 1.0:
        _decimate(body, ratio)
    return body


def _decimate(o, ratio: float) -> None:
    m = o.modifiers.new("dec", "DECIMATE")
    m.ratio = ratio
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_move_to_index(modifier="dec", index=0)
        bpy.ops.object.modifier_apply(modifier="dec")


def _points(objs: list) -> list:
    pts = []
    for o in objs:
        mw = o.matrix_world
        pts += [mw @ v.co for v in o.data.vertices]
    return pts


def _back_profile(pts: list, x: float, z: float, band: float = 0.05, dz: float = 0.07) -> float:
    """높이 z 둘레(±dz)에서 몸의 등 쪽(+Y) 끝. 망토·방패가 이보다 바깥을 지나야 몸을 뚫지 않는다."""
    best = -1.0
    for p in pts:
        if abs(p.x - x) < band and abs(p.z - z) <= dz and p.y > best:
            best = p.y
    return best


def _skin(o, arm, weights: list[dict[str, float]]) -> None:
    groups = {}
    for vi, w in enumerate(weights):
        total = sum(w.values())
        for bone, val in w.items():
            if bone not in groups:
                groups[bone] = o.vertex_groups.new(name=bone)
            groups[bone].add([vi], val / total, "REPLACE")
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    o.parent = arm


def _material(name: str, double_sided: bool = False):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_backface_culling = not double_sided
    return m


def _new_object(name: str, bm, mat_names: list[str], arm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for mn in mat_names:
        o.data.materials.append(_material(mn, double_sided=(mn in ("hero_cloak", "hero_fur"))))
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def _tent(x: float, mid: float, half: float) -> float:
    return max(0.0, 1.0 - abs(x - mid) / half)


def _cloak_weights(t: float, s: float) -> dict[str, float]:
    """망토 꼭짓점(t = 위 0 → 아랫단 1, s = 오른쪽 -1 → 왼쪽 1)의 뼈 무게.
    어깨 쪽(t < CLOAK_BONE_ROWS[0])은 등뼈·빗장뼈에 붙고, 그 아래는 망토 뼈 세 줄(오른쪽·가운데·왼쪽) × 세 마디가
    나눠 갖는다 — 줄은 s로, 마디는 t로 이웃끼리 부드럽게 섞는다(관절에서 반반). 망토 뼈는 게임에서 스프링 뼈로
    흔들린다(CharacterModel). 다리 뼈는 쓰지 않는다(다리와 부딪힘은 게임의 충돌 캡슐이 막는다)."""
    rows = CLOAK_BONE_ROWS
    w: dict[str, float] = {}
    seg = [(rows[k] + rows[k + 1]) / 2 for k in range(len(rows) - 1)]
    half = [(rows[k + 1] - rows[k]) for k in range(len(rows) - 1)]
    top_mid = rows[0] - half[0] / 2
    w_top = 1.0 if t <= top_mid else _tent(t, top_mid, half[0])
    if w_top > 0:
        w["spine_03"] = w_top
        if abs(s) > 0.6 and t < 0.3:
            w["clavicle_l" if s > 0 else "clavicle_r"] = (abs(s) - 0.6) * 1.5 * (1 - t / 0.3) * w_top
    cols = CLOAK_CHAIN_S
    col_w = {}
    for ci, cs in enumerate(cols):
        gap = (cols[1] - cols[0])
        if (ci == 0 and s <= cs) or (ci == len(cols) - 1 and s >= cs):
            col_w[ci] = 1.0
        else:
            col_w[ci] = _tent(s, cs, gap)
    for k in range(len(seg)):
        rw = _tent(t, seg[k], half[k]) if not (k == len(seg) - 1 and t >= seg[k]) else 1.0
        if rw <= 0:
            continue
        for ci, cw in col_w.items():
            if cw > 0:
                w[f"cloak_{CLOAK_CHAIN_NAMES[ci]}_{k + 1}"] = w.get(f"cloak_{CLOAK_CHAIN_NAMES[ci]}_{k + 1}", 0.0) + rw * cw
    return w


def _add_cloak_bones(arm, grid: list, nc: int, nr: int) -> None:
    """망토 뼈 세 줄(cloak_r/c/l_1~3)을 spine_03 아래에 더한다. 관절 = 망토 격자 위의 점(줄 s, 마디 t)."""
    inv = arm.matrix_world.inverted()
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for ci, cs in enumerate(CLOAK_CHAIN_S):
        k = round((cs + 1) / 2 * nc)
        prev = eb["spine_03"]
        for b in range(len(CLOAK_BONE_ROWS) - 1):
            i0, i1 = (round(CLOAK_BONE_ROWS[b] * nr), round(CLOAK_BONE_ROWS[b + 1] * nr))
            bone = eb.new(f"cloak_{CLOAK_CHAIN_NAMES[ci]}_{b + 1}")
            bone.head = inv @ grid[i0][k]
            bone.tail = inv @ grid[i1][k]
            bone.parent = prev
            bone.use_connect = b > 0
            bone.roll = 0.0
            prev = bone
    bpy.ops.object.mode_set(mode="OBJECT")


def build_cloak(body_pts: list, arm):
    """기운 망토: 어깨에서 늘어진 한 장. 아랫단은 해지고 찢어졌다."""
    rng = random.Random(5)
    nr, nc = 18, 14
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    weights = []
    center = []  # 가운데 세로줄 (높이, 등 쪽 위치) — 방패를 망토 위에 얹을 때 쓴다
    bottom_jag = [rng.uniform(-0.05, 0.03) for _ in range(nc + 1)]
    for k in (2, 6, 9, 12):  # 찢어진 곳: 아랫단을 위로 끌어올린다
        bottom_jag[k] += rng.uniform(0.07, 0.13)
    prev_y = None
    for i in range(nr + 1):
        t = i / nr
        row = []
        half = CLOAK_HALF_TOP + (CLOAK_HALF_BOTTOM - CLOAK_HALF_TOP) * math.sqrt(t)
        ys, zs = [], []
        for k in range(nc + 1):
            s = k / nc * 2 - 1  # -1 … 1 (오른쪽 → 왼쪽)
            x = s * half
            top = CLOAK_TOP + (CLOAK_COLLAR - CLOAK_TOP) * max(0.0, 1 - abs(s) * 1.6)
            z_row = top + (CLOAK_BOTTOM - top) * t
            zs.append(z_row)
            y = _back_profile(body_pts, x, z_row) + CLOAK_GAP
            # 양옆은 몸을 감싸듯 앞으로 둥글게(윗단은 어깨를, 아랫단은 다리 옆을)
            y -= (s * s) * (0.09 * (1 - t) ** 2 + 0.07 * t)
            ys.append(y)
        # 옆으로 매끄럽게(3칸 평균) + 위 줄보다 갑자기 안으로 꺾이지 않게(늘어진 천은 천천히 몸 쪽으로 돌아온다)
        ys = [sum(ys[max(0, k - 1):k + 2]) / len(ys[max(0, k - 1):k + 2]) for k in range(nc + 1)]
        if prev_y is not None:
            ys = [max(y, py - 0.012) for y, py in zip(ys, prev_y)]
        prev_y = ys
        for k in range(nc + 1):
            s = k / nc * 2 - 1
            z = zs[k]
            if i == nr:
                z += bottom_jag[k]
            elif i == nr - 1:
                z += bottom_jag[k] * 0.35
            # 천 주름: 세로 골
            y = ys[k] + 0.012 * math.sin(s * 9.0 + 1.3) * t
            row.append(bm.verts.new((s * half, y, z)))
            weights.append(_cloak_weights(t, s))
        grid.append(row)
        center.append((zs[nc // 2], ys[nc // 2]))
    for i in range(nr):
        for k in range(nc):
            bm.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]))
    bm.verts.index_update()
    for f in bm.faces:
        for loop in f.loops:
            idx = loop.vert.index
            i, k = divmod(idx, nc + 1)
            loop[uv].uv = (k / nc, 1 - i / nr)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # 바깥(등 뒤, +Y)을 보게
    if bm.faces[0].normal.y < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    grid_co = [[v.co.copy() for v in row] for row in grid]
    o = _new_object("Hero_Cloak", bm, ["hero_cloak"], arm)
    _add_cloak_bones(arm, grid_co, nc, nr)
    _skin(o, arm, weights)
    return center


def _oriented_face(bm, vs, outward_from: Vector):
    """면 법선이 기준점(조각의 가운데)에서 멀어지게 감는다 — 볼록한 조각(상자·돋을새김)에 쓴다."""
    f = bm.faces.new(vs)
    f.normal_update()
    c = sum((v.co for v in vs), Vector()) / len(vs)
    if f.normal.dot(c - outward_from) < 0:
        f.normal_flip()
    return f


def _kite_outline() -> list:
    """연(鳶)형 방패 윤곽(x, z), 방패 기준점 원점. 위는 둥근 아치, 옆은 곧게 내려오다 아래 끝에서 뾰족하게 모인다."""
    hw = KITE_W / 2
    pts = []
    n_side = 14
    for i in range(n_side + 1):  # 아래 끝 → 오른쪽 옆(포물선: 끝에서 뾰족, 어깨에서 매끄럽게 이어짐)
        u = 1 - i / n_side
        pts.append((hw * (1 - u * u), KITE_SHOULDER - u * (KITE_SHOULDER - KITE_TIP)))
    for z in (KITE_SHOULDER + (KITE_CORNER - KITE_SHOULDER) * k / 3 for k in (1, 2, 3)):
        pts.append((hw, z))
    n_arc = 16
    for i in range(1, n_arc):  # 위 아치(타원 반)
        a = math.pi * i / n_arc
        pts.append((hw * math.cos(a), KITE_CORNER + (KITE_TOP - KITE_CORNER) * math.sin(a)))
    for z in (KITE_CORNER - (KITE_CORNER - KITE_SHOULDER) * k / 3 for k in (0, 1, 2)):
        pts.append((-hw, z))
    for i in range(n_side):
        u = i / n_side
        pts.append((-hw * (1 - u * u), KITE_SHOULDER - u * (KITE_SHOULDER - KITE_TIP)))
    return pts


def _inset(pts: list, d: float, max_miter: float = 2.2) -> list:
    """닫힌 볼록 윤곽을 안쪽으로 d만큼 줄인다(꼭짓점마다 이웃 두 변의 안쪽 법선 평균, 뾰족한 끝은 길이 제한)."""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    sgn = 1.0 if area > 0 else -1.0  # 반시계면 안쪽 = 왼쪽

    def inward(a, b):
        ex, ez = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(ex, ez) or 1.0
        return (-ez / ln * sgn, ex / ln * sgn)

    out = []
    for i in range(n):
        n1 = inward(pts[i - 1], pts[i])
        n2 = inward(pts[i], pts[(i + 1) % n])
        mx, mz = n1[0] + n2[0], n1[1] + n2[1]
        ln = math.hypot(mx, mz) or 1.0
        mx, mz = mx / ln, mz / ln
        cos_half = max(1.0 / max_miter, mx * n1[0] + mz * n1[1])
        out.append((pts[i][0] + mx * d / cos_half, pts[i][1] + mz * d / cos_half))
    return out


def _kite_front(x: float, z: float) -> float:
    """방패 앞면 높이(y): 세로축을 감싸는 원통 곡면 + 위아래로 살짝 둥긂."""
    hx = x / (KITE_W / 2)
    hz = (z - 0.0) / 0.55
    return KITE_BULGE * (1 - hx * hx) + 0.012 * (1 - min(1.0, hz * hz))


def build_shield(cloak_line: list, arm):
    """등에 멘 금 간 연형 방패(높이 0.95m): 나무판 + 쇠 테두리 + 성채 문장(성벽·성문·등불 탑) 돋을새김.
    아트 규칙 3-1 광전사 「금 간 방패」, 세계관: 무너진 성채의 생존자 — 문장은 성채와 꺼지지 않는 등불.
    금은 아래쪽 나무판에서 테두리 쪽으로 갈라지고, 쇠 테두리가 판을 붙잡고 있다."""
    rng = random.Random(9)
    thick = 0.024
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    mats = {"hero_wood": 0, "hero_iron": 1}
    outline = _kite_outline()
    rim_in = _inset(outline, KITE_RIM)
    na = len(outline)
    cen = (0.0, 0.03)
    rings = [0.14, 0.3, 0.48, 0.66, 0.82, 1.0]
    nr = len(rings)

    def W(k: int, i: int) -> tuple:  # 나무판 고리 k(0 = 가운데 점) · 둘레 i의 (x, z)
        if k == 0:
            return cen
        r = rings[k - 1]
        q = rim_in[i % na]
        return (cen[0] + (q[0] - cen[0]) * r, cen[1] + (q[1] - cen[1]) * r)

    def V(xz, y_off: float) -> Vector:
        return Vector((xz[0], _kite_front(*xz) + y_off, xz[1]))

    def uv_of(co: Vector):
        return (0.5 + co.x / KITE_W, 0.5 + co.z / 0.95)

    main_faces = []

    def quad(pts, mat: str):
        vs = [bm.verts.new(p) for p in pts]
        f = bm.faces.new(vs)
        f.material_index = mats[mat]
        for loop in f.loops:
            loop[uv].uv = uv_of(loop.vert.co)
        main_faces.append(f)
        return f

    # 금: 아래 왼쪽 판에서 안쪽으로 지그재그(고리마다 빈 칸 하나) — 문장(가운데 위)과 겹치지 않게 고리 3까지만
    target = min(range(na), key=lambda i: (outline[i][0] + 0.2) ** 2 + (outline[i][1] + 0.3) ** 2)
    crack = set()
    a = target
    for k in range(nr, 2, -1):
        crack.add((k, a))
        if k in (nr, nr - 2):
            crack.add((k, (a + 1) % na))  # 테두리 쪽은 더 벌어졌다
        a = (a + rng.choice((-1, 0, 1))) % na

    def cell(k: int, i: int, back: bool):
        """고리 k-1 → k 사이, 둘레 i → i+1 칸(k = 1이면 가운데 세모)."""
        y = -thick if back else 0.0
        if k == 1:
            pts = [V(W(0, 0), y), V(W(1, i), y), V(W(1, i + 1), y)]
        else:
            pts = [V(W(k - 1, i), y), V(W(k, i), y), V(W(k, i + 1), y), V(W(k - 1, i + 1), y)]
        quad(pts, "hero_wood")

    for back in (False, True):
        for k in range(1, nr + 1):
            for i in range(na):
                if (k, i) not in crack:
                    cell(k, i, back)
    # 금의 옆벽(나무 두께가 보이게): 빈 칸의 네 변 중 이웃이 차 있는 쪽마다
    for k, i in crack:
        edges = [((k - 1, i), (k, i), (k, i - 1)), ((k - 1, i + 1), (k, i + 1), (k, i + 1)),
                 ((k - 1, i), (k - 1, i + 1), (k - 1, i)), ((k, i), (k, i + 1), (k + 1, i))]
        for (ka, ia), (kb, ib), nb in edges:
            nbk, nbi = nb
            if (nbk, nbi % na) in crack:
                continue
            pa, pb = W(ka, ia), W(kb, ib)
            quad([V(pa, 0.0), V(pb, 0.0), V(pb, -thick), V(pa, -thick)], "hero_wood")
    # 쇠 테두리: 앞(들림) · 안쪽 턱 · 바깥 벽 · 뒤
    lift = 0.009
    for i in range(na):
        p0, p1 = outline[i], outline[(i + 1) % na]
        q0, q1 = rim_in[i], rim_in[(i + 1) % na]
        quad([V(q0, lift), V(p0, lift), V(p1, lift), V(q1, lift)], "hero_iron")
        quad([V(q0, 0.0), V(q0, lift), V(q1, lift), V(q1, 0.0)], "hero_iron")
        quad([V(p0, lift), V(p0, -thick), V(p1, -thick), V(p1, lift)], "hero_iron")
        quad([V(p0, -thick), V(q0, -thick), V(q1, -thick), V(p1, -thick)], "hero_iron")
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    main_faces = [f for f in bm.faces if f.is_valid]
    bmesh.ops.recalc_face_normals(bm, faces=main_faces)
    # 앞면이 +Y(바깥)를 보는지 확인 — 가운데 나무판 기준
    probe = min(main_faces, key=lambda f: (f.calc_center_median() - V(cen, 0.0)).length)
    if probe.normal.y < 0:
        bmesh.ops.reverse_faces(bm, faces=main_faces)
    # 성채 문장(쇠 돋을새김): 성벽(가운데 성문) + 흉벽 + 가운데 등불 탑 + 꺼지지 않는 등불
    relief = 0.007

    def box2d(x0: float, x1: float, z0: float, z1: float, segs: int = 1):
        """앞면 곡면을 따라 붙는 납작한 상자(x는 segs칸으로 나눠 곡면을 따라간다)."""
        xs = [x0 + (x1 - x0) * j / segs for j in range(segs + 1)]
        top = [[bm.verts.new(V((x, z), relief)) for x in xs] for z in (z0, z1)]
        bot = [[bm.verts.new(V((x, z), -0.003)) for x in xs] for z in (z0, z1)]
        c = V(((x0 + x1) / 2, (z0 + z1) / 2), -0.02)
        faces = []
        for j in range(segs):
            faces.append(_oriented_face(bm, [top[0][j], top[0][j + 1], top[1][j + 1], top[1][j]], c))
            faces.append(_oriented_face(bm, [top[0][j], top[0][j + 1], bot[0][j + 1], bot[0][j]], c))
            faces.append(_oriented_face(bm, [top[1][j], top[1][j + 1], bot[1][j + 1], bot[1][j]], c))
        faces.append(_oriented_face(bm, [top[0][0], top[1][0], bot[1][0], bot[0][0]], c))
        faces.append(_oriented_face(bm, [top[0][-1], top[1][-1], bot[1][-1], bot[0][-1]], c))
        for f in faces:
            f.material_index = mats["hero_iron"]
            for loop in f.loops:
                loop[uv].uv = uv_of(loop.vert.co)

    wall_lo, wall_hi = -0.075, 0.025
    box2d(-0.165, -0.034, wall_lo, wall_hi, 4)
    box2d(0.034, 0.165, wall_lo, wall_hi, 4)
    box2d(-0.034, 0.034, wall_hi - 0.035, wall_hi, 1)   # 성문 위 상인방(아래는 문 — 나무가 보인다)
    for xc in (-0.148, -0.098, 0.098, 0.148):           # 성벽 흉벽
        box2d(xc - 0.016, xc + 0.016, wall_hi, wall_hi + 0.032)
    box2d(-0.046, 0.046, wall_hi, 0.19, 2)              # 등불 탑
    for xc in (-0.034, 0.0, 0.034):
        box2d(xc - 0.011, xc + 0.011, 0.19, 0.214)
    # 등불(마름모): 탑 위에 뜬 불꽃 — 4개의 세모 판
    lc, lz, lw, lh = 0.0, 0.262, 0.026, 0.036
    tip_pts = [(lc, lz + lh), (lc + lw, lz), (lc, lz - lh), (lc - lw, lz)]
    top = [bm.verts.new(V(p, relief + 0.002)) for p in tip_pts]
    bot = [bm.verts.new(V(p, -0.003)) for p in tip_pts]
    c = V((lc, lz), -0.02)
    faces = [_oriented_face(bm, top, c)]
    for j in range(4):
        faces.append(_oriented_face(bm, [top[j], top[(j + 1) % 4], bot[(j + 1) % 4], bot[j]], c))
    for f in faces:
        f.material_index = mats["hero_iron"]
        for loop in f.loops:
            loop[uv].uv = uv_of(loop.vert.co)
    # 등에 붙이기: 앞면(+Y)이 뒤를 보게, 망토 가운데 줄 위에 얹는다. 위·아래 두 점을 잇는 기울기 + 사이에서 망토가
    # 그 선보다 튀어나온 만큼 더 띄운다. 뒤판 가운데(오목한 곳)가 망토에 닿는다.
    z_top, z_bot = SHIELD_Z + KITE_TOP, SHIELD_Z + KITE_TIP

    def cloak_y(z: float) -> float:
        pts = sorted(cloak_line)
        for (z0, y0), (z1, y1) in zip(pts, pts[1:]):
            if z0 <= z <= z1:
                return y0 + (y1 - y0) * (z - z0) / max(1e-6, z1 - z0)
        return pts[0][1] if z < pts[0][0] else pts[-1][1]

    y_top, y_bot = cloak_y(z_top), cloak_y(z_bot)
    bulge = max(cloak_y(z_bot + (z_top - z_bot) * f / 10) - (y_bot + (y_top - y_bot) * f / 10) for f in range(11))
    tilt = math.atan2(y_bot - y_top, z_top - z_bot)
    rot = Matrix.Rotation(tilt, 4, "X") @ Matrix.Rotation(math.radians(SHIELD_SLANT), 4, "Y")
    back_center = _kite_front(0.0, 0.0) - thick  # 뒤판 가운데(가장 몸 쪽) y
    y_c = (y_top + y_bot) / 2 + max(0.0, bulge) - back_center + 0.012
    loc = Matrix.Translation((0.0, y_c, SHIELD_Z))
    bmesh.ops.transform(bm, matrix=loc @ rot, verts=bm.verts[:])
    o = _new_object("Hero_Shield", bm, ["hero_wood", "hero_iron"], arm)
    for p in o.data.polygons:
        p.use_smooth = p.material_index == 0
    _skin(o, arm, [{"spine_03": 1.0}] * len(o.data.vertices))
    return o


def build_breastplate(body_objs: list, arm):
    """주워 입은 강철 흉갑(아트 규칙 3-1 「주워 입은 강철 조각」): 조끼 가슴 위에 얹은 한 장.
    앞에서 몸에 광선을 쏴 곡면을 따고(가장 튀어나온 곳 기준 + 부드럽게), 가운데 세로 등줄을 세운다.
    윤곽은 깨끗한 곡선(목 쪽 오목, 아래 가운데 살짝 뾰족). 무게(뼈)는 가까운 몸 꼭짓점 4개 평균을 받는다."""
    from mathutils.bvhtree import BVHTree
    from mathutils.kdtree import KDTree
    src = bmesh.new()
    vert_w: list[dict[str, float]] = []
    for o in body_objs:
        me = o.data.copy()
        me.transform(o.matrix_world)
        names = {g.index: g.name for g in o.vertex_groups}
        for v in me.vertices:
            vert_w.append({names[g.group]: g.weight for g in v.groups if g.weight > 0.01 and g.group in names})
        src.from_mesh(me)
        bpy.data.meshes.remove(me)
    src.verts.ensure_lookup_table()
    tree = BVHTree.FromBMesh(src)
    kd = KDTree(len(src.verts))
    for i, v in enumerate(src.verts):
        kd.insert(v.co, i)
    kd.balance()
    ns, nt = 22, 14

    def outline(s: float, t: float) -> tuple:
        z_top = PLATE_TOP - PLATE_NOTCH * (1 - s * s) ** 2
        z_bot = PLATE_BOTTOM - PLATE_POINT * (1 - abs(s)) ** 1.5
        hw = PLATE_HW_TOP + (PLATE_HW_BOTTOM - PLATE_HW_TOP) * t
        return s * hw, z_top + (z_bot - z_top) * t

    raw = [[0.0] * (ns + 1) for _ in range(nt + 1)]
    for j in range(nt + 1):
        for i in range(ns + 1):
            x, z = outline(i / ns * 2 - 1, j / nt)
            hit = tree.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))
            raw[j][i] = hit[0].y if hit[0] is not None else -0.03
    # 가장 튀어나온 곳(앞 = -y) 3×3 → 부드럽게(평균) → 다시 몸을 뚫지 않게 둘 중 더 앞
    def nb(g, j, i):
        return [g[jj][ii] for jj in range(max(0, j - 1), min(nt, j + 1) + 1) for ii in range(max(0, i - 1), min(ns, i + 1) + 1)]
    mn = [[min(nb(raw, j, i)) for i in range(ns + 1)] for j in range(nt + 1)]
    sm = mn
    for _ in range(3):
        sm = [[sum(nb(sm, j, i)) / len(nb(sm, j, i)) for i in range(ns + 1)] for j in range(nt + 1)]
    surf = [[min(sm[j][i], mn[j][i]) for i in range(ns + 1)] for j in range(nt + 1)]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    front, back = [], []
    weights = []
    for layer, off in ((front, PLATE_GAP + PLATE_THICK), (back, PLATE_GAP)):
        for j in range(nt + 1):
            row = []
            for i in range(ns + 1):
                s = i / ns * 2 - 1
                x, z = outline(s, j / nt)
                ridge = lip = 0.0
                if layer is front:
                    ridge = PLATE_RIDGE * max(0.0, 1 - abs(x) / 0.1) ** 1.3  # 가운데 등줄 → 두 면이 V로 빛을 받는다
                    edge = min(j, nt - j, i, ns - i)
                    lip = (0.0045, 0.0015)[edge] if edge < 2 else 0.0      # 말아 올린 가장자리(테)
                v = bm.verts.new((x, surf[j][i] - off - ridge - lip, z))
                row.append(v)
                acc: dict[str, float] = {}
                for _co, idx, dist in kd.find_n(Vector((x, surf[j][i], z)), 4):
                    for bone, w in vert_w[idx].items():
                        acc[bone] = acc.get(bone, 0.0) + w / (dist + 0.01)
                weights.append(acc or {"spine_03": 1.0})
            layer.append(row)
    faces_front, faces_side = [], []
    for j in range(nt):
        for i in range(ns):
            faces_front.append(bm.faces.new((front[j][i], front[j + 1][i], front[j + 1][i + 1], front[j][i + 1])))
            faces_front.append(bm.faces.new((back[j][i], back[j][i + 1], back[j + 1][i + 1], back[j + 1][i])))
    ring = ([(0, i) for i in range(ns + 1)] + [(j, ns) for j in range(1, nt + 1)] +
            [(nt, i) for i in range(ns - 1, -1, -1)] + [(j, 0) for j in range(nt - 1, 0, -1)])
    for (j0, i0), (j1, i1) in zip(ring, ring[1:] + ring[:1]):
        faces_side.append(bm.faces.new((front[j0][i0], front[j1][i1], back[j1][i1], back[j0][i0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.verts.index_update()
    mid = front[nt // 2][ns // 2]
    probe = min(faces_front, key=lambda f: (f.calc_center_median() - mid.co).length)
    if probe.normal.y > 0:  # 앞(-Y)을 보게
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = (0.5 + loop.vert.co.x * 2.2, loop.vert.co.z * 2.2)
    bm.faces.index_update()
    side_ids = {f.index for f in faces_side}
    o = _new_object("Hero_Breastplate", bm, ["hero_iron"], arm)
    for p in o.data.polygons:
        p.use_smooth = p.index not in side_ids
    _skin(o, arm, weights)
    return o


PAULDRON_SCALE = 1.22   # 견갑을 키워 어깨를 넓힌다(넓은 역삼각형 — g1.2.4)
MANTLE_SPAN = (-64.0, 244.0)   # 털가죽이 두르는 각(°, +X에서 반시계, 앞 = -90°) — 가슴 앞은 비워 흉갑이 보이게
MANTLE_NECK = (0.0, 0.035)     # 목 가운데(x, y)
MANTLE_IN = (0.105, 0.09)      # 목 둘레 반지름(x, y)
MANTLE_OUT = (0.3, 0.21)       # 아랫단 반지름(x, y) — 견갑 위까지(앞쪽은 0.15로 줄임)


def _grow(o, k: float, push: float = 0.0) -> None:
    """메시를 무게 중심 기준으로 k배(바깥(x 방향)으로 push m 더 민다). 무게(뼈)는 그대로."""
    me = o.data
    c = sum((v.co for v in me.vertices), Vector()) / max(1, len(me.vertices))
    side = 1.0 if c.x >= 0 else -1.0
    for v in me.vertices:
        v.co = c + (v.co - c) * k + Vector((side * push, 0, 0))


def build_mantle(body_objs: list, arm):
    """어깨 털가죽(광전사: 「넓은 역삼각형」 · 짐승 가죽을 두른 방랑 전사 — g1.2.4): 목 둘레에서 견갑 바깥까지 덮는
    두툼한 털 고리. 가슴 앞은 비워 흉갑이 보인다. 위에서 몸·견갑에 광선을 쏴 그 위에 얹고(뚫지 않게), 몸 밖으로
    나간 곳은 아래로 처진다. 아랫단은 털 뭉치처럼 들쭉날쭉. 무게는 가까운 몸 꼭짓점을 따르되 팔 뼈는 쇄골·가슴으로
    옮긴다(팔을 들어도 털이 찢어지지 않게)."""
    from mathutils.bvhtree import BVHTree
    from mathutils.kdtree import KDTree
    src = bmesh.new()
    vert_w: list[dict[str, float]] = []
    for o in body_objs:
        me = o.data.copy()
        me.transform(o.matrix_world)
        names = {g.index: g.name for g in o.vertex_groups}
        for v in me.vertices:
            vert_w.append({names[g.group]: g.weight for g in v.groups if g.weight > 0.01 and g.group in names})
        src.from_mesh(me)
        bpy.data.meshes.remove(me)
    src.verts.ensure_lookup_table()
    tree = BVHTree.FromBMesh(src)
    kd = KDTree(len(src.verts))
    for i, v in enumerate(src.verts):
        kd.insert(v.co, i)
    kd.balance()
    rng = random.Random(7)
    ns, nt = 30, 7
    a0, a1 = (math.radians(a) for a in MANTLE_SPAN)
    grid = []
    for i in range(ns + 1):
        th = a0 + (a1 - a0) * i / ns
        col = []
        z_prev = None
        tuft = rng.uniform(0.0, 1.0)
        for j in range(nt + 1):
            t = j / nt
            rx = MANTLE_IN[0] + (MANTLE_OUT[0] - MANTLE_IN[0]) * t
            ry_out = MANTLE_OUT[1] if math.sin(th) > 0 else 0.15     # 앞쪽은 어깨 위에만(가슴으로 흘러내리지 않게)
            ry = MANTLE_IN[1] + (ry_out - MANTLE_IN[1]) * t
            x = MANTLE_NECK[0] + math.cos(th) * rx
            y = MANTLE_NECK[1] + math.sin(th) * ry
            hit = tree.ray_cast(Vector((x, y, 2.2)), Vector((0, 0, -1)))
            z_body = hit[0].z if hit[0] is not None and hit[0].z > 1.2 else None
            if z_body is not None:
                z = z_body + 0.022 + 0.03 * t
                if z_prev is not None:
                    z = min(z, z_prev + 0.01)   # 바깥으로 갈수록 올라가지 않게(목 둘레가 가장 높다)
            else:
                z = (z_prev if z_prev is not None else 1.5) - 0.02 - 0.03 * t
            if j == 0:
                z += 0.035                       # 목 둘레는 말아 올린 털(두툼한 깃)
            if j == nt:
                z -= rng.uniform(0.02, 0.07) * (0.6 + 0.8 * tuft)   # 아랫단 털 뭉치
                x += math.cos(th) * 0.015
                y += math.sin(th) * 0.015
            z_prev = z
            col.append(Vector((x, y, z)))
        grid.append(col)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    verts = [[bm.verts.new(p) for p in col] for col in grid]
    weights = []
    for col in grid:
        for p in col:
            acc: dict[str, float] = {}
            for _co, idx, dist in kd.find_n(p, 6):
                for bone, w in vert_w[idx].items():
                    if bone.startswith(("upperarm", "lowerarm", "hand")):
                        side = bone[-1]
                        acc["clavicle_" + side] = acc.get("clavicle_" + side, 0.0) + 0.5 * w / (dist + 0.01)
                        acc["spine_03"] = acc.get("spine_03", 0.0) + 0.5 * w / (dist + 0.01)
                    elif bone.startswith(("Head", "neck", "spine", "clavicle")):
                        acc[bone] = acc.get(bone, 0.0) + w / (dist + 0.01)
            weights.append(acc or {"spine_03": 1.0})
    for i in range(ns):
        for j in range(nt):
            f = bm.faces.new((verts[i][j], verts[i + 1][j], verts[i + 1][j + 1], verts[i][j + 1]))
            for loop, (ui, vj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                loop[uv].uv = (ui / ns * 3.0, 1.0 - vj / nt)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # 바깥(위)을 보게
    up = sum((f.normal.z for f in bm.faces), 0.0)
    if up < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    o = _new_object("Hero_Mantle", bm, ["hero_fur"], arm)
    _skin(o, arm, weights)
    return o


def assemble(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    outfit = _import(a.outfit)
    arm = next(o for o in outfit if o.type == "ARMATURE")
    arm.name = "Armature"
    for o in [o for o in outfit if "Hood" in o.name]:
        bpy.data.objects.remove(o)  # 두건 = 사냥꾼 실루엣
    body_parts = [o for o in bpy.data.objects if o.type == "MESH" and o.name in
                  ("Male_Ranger_Body", "Male_Ranger_Body_Belt_1", "Male_Ranger_Body_Belt_2", "Male_Ranger_Legs")]
    pauldron = bpy.data.objects["Male_Ranger_Acc_Pauldron"]
    _grow(pauldron, PAULDRON_SCALE, 0.012)
    mirror = _mirror_copy(pauldron, arm)
    head_objs = _import(a.body)
    head_meshes = _rebind(head_objs, arm)
    for o in head_meshes:
        if o.name.startswith("SuperHero"):
            _keep_head(o, NECK_CUT, HEAD_HALF_X)
            o.name = "Hero_Head"
    for hair in a.hair:
        _rebind(_import(os.path.join(a.hair_dir, hair + ".gltf")), arm)
    for name, ratio in DECIMATE.items():
        _decimate(bpy.data.objects[name], ratio)
    pts = _points(body_parts)
    build_cloak(pts, arm)   # g1.3.53: 등 방패 뺌(성훈 님 12-16 「대검 쓰는 캐릭터에 방패는 안 쓴다」) — build_shield는 남겨 둠
    build_breastplate([bpy.data.objects[n] for n in ("Male_Ranger_Body", "Male_Ranger_Body_Belt_1")], arm)
    build_mantle(body_parts + [pauldron, mirror] + [o for o in head_meshes if o.name == "Hero_Head"], arm)
    # 재질 이름 정리(질감은 build_assets.py가 붙인다)
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            if slot.material is None:
                continue
            base = slot.material.name.split(".")[0]
            if base in MATERIAL_OF:
                slot.material = _material(MATERIAL_OF[base])
    # g1.3.16: 조각(몸·띠·다리·어깨받이·머리·머리카락·망토·방패·흉갑·견갑 …) 17개를 한 덩어리로 → 게임은 재질마다 한 번
    # 그림(19번 → 재질 수). 주인공은 늘 화면 가운데라 면 수는 줄이지 않는다
    _join_skinned(arm)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"주인공 조립: 메시 {sum(1 for o in bpy.data.objects if o.type == 'MESH')}개 · 삼각형 약 {tris}")
    if a.preview:
        preview(a.preview, a.tex)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def preview(folder: str, tex: str | None) -> None:
    """확인용 그림(Cycles CPU): 앞·뒤·옆. tex 폴더가 있으면 색 질감을 붙여 본다."""
    os.makedirs(folder, exist_ok=True)
    if tex:
        for m in bpy.data.materials:
            p = os.path.join(tex, m.name + "_diff.jpg")
            if not m.name.startswith("hero_") or not os.path.exists(p):
                continue
            m.use_nodes = True
            nt = m.node_tree
            bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
            im = nt.nodes.new("ShaderNodeTexImage")
            im.image = bpy.data.images.load(p)
            nt.links.new(im.outputs[0], bsdf.inputs["Base Color"])
            if m.name == "hero_iron":
                bsdf.inputs["Metallic"].default_value = 0.8
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.render.resolution_x, sc.render.resolution_y = 520, 820
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.05, 0.055, 1)
    cam = bpy.data.objects.new("PCam", bpy.data.cameras.new("PCam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for i, (loc, e) in enumerate((((-2, -3, 3), 400), ((3, 2, 2.5), 300), ((-1, 3, 2), 300))):
        lo = bpy.data.objects.new(f"PL{i}", bpy.data.lights.new(f"PL{i}", "AREA"))
        lo.data.energy, lo.data.size = e, 2
        lo.location = loc
        sc.collection.objects.link(lo)
        lo.rotation_euler = (Vector((0, 0, 1.2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    for name, loc in (("front", (0.5, -4.3, 1.4)), ("back", (-0.8, 4.3, 1.5)), ("side", (4.3, 0.6, 1.4))):
        cam.location = loc
        cam.rotation_euler = (Vector((0, 0, 0.95)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.name.startswith("PL") or o.name == "PCam":
            bpy.data.objects.remove(o)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--outfit", required=True)
    ap.add_argument("--body", required=True)
    ap.add_argument("--hair-dir", required=True)
    ap.add_argument("--hair", nargs="*", default=["Hair_SimpleParted"])
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    ap.add_argument("--tex", default="")
    assemble(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
