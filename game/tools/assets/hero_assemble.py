"""주인공(광전사·남) 몸 조립 — Blender(bpy)로 실행한다. build_assets.py build --only hero 가 부른다.

  <bpy python> -I hero_assemble.py --outfit <Male_Ranger.gltf> --body <Superhero_Male_FullBody.gltf>
                                    --hair-dir <머리카락 gltf 폴더> --out <hero_m.glb> [--preview <png 폴더>]

아트 규칙 3-1 광전사: 넓은 역삼각형 · 등에 멘 금 간 방패 + 대검 · 기운 망토 · 주워 입은 강철 조각 · 방랑자 차림.
- 옷: Quaternius Modular Character Outfits(Ranger) — 두건은 사냥꾼 실루엣이라 뺀다. 어깨 갑옷은 한쪽뿐이라
  거울로 하나 더 만들어 양어깨에 둔다(넓은 역삼각형).
- 머리: Quaternius Universal Base Characters 몸에서 목 위만 잘라 옷 뼈대에 다시 잇는다(두 뼈대는 이름·관절 위치가 같다).
- 망토·방패: 여기서 직접 만든다. 망토는 어깨에서 늘어지게(위에서부터 가장 튀어나온 곳을 따라 내려감),
  방패는 둥근 나무판 + 쇠 테두리 + 가운데 쇠 돌기, 금(틈)이 테두리에서 가운데로 갈라져 있다.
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
CLOAK_TOP = 1.47       # 어깨 쪽 윗단 높이. 가운데(목 뒤)는 CLOAK_COLLAR까지 올라와 목덜미를 덮는다
CLOAK_COLLAR = 1.56
CLOAK_BOTTOM = 0.66
CLOAK_HALF_TOP = 0.19
CLOAK_HALF_BOTTOM = 0.27
CLOAK_GAP = 0.03       # 몸에서 띄우는 거리(m)
SHIELD_R = 0.27
SHIELD_Z = 1.25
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


def _cut_below(o, z: float) -> None:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [v for v in bm.verts if (o.matrix_world @ v.co).z < z]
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
        o.data.materials.append(_material(mn, double_sided=(mn == "hero_cloak")))
    for p in o.data.polygons:
        p.use_smooth = True
    return o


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
            w: dict[str, float] = {}
            if t < 0.3:
                w["spine_03"] = 1.0
                if abs(s) > 0.6:
                    w["clavicle_l" if s > 0 else "clavicle_r"] = (abs(s) - 0.6) * 1.5 * (1 - t / 0.3)
            elif t < 0.6:
                a = (t - 0.3) / 0.3
                w["spine_03"] = 1 - a
                w["spine_02"] = a
            elif t < 0.85:
                a = (t - 0.6) / 0.25
                w["spine_02"] = 1 - a
                w["spine_01"] = a * 0.6
                w["pelvis"] = a * 0.4
            else:
                a = (t - 0.85) / 0.15
                w["spine_01"] = 0.5 * (1 - a)
                w["pelvis"] = 0.5 + 0.25 * a
                w["thigh_l" if s > 0 else "thigh_r"] = 0.25 * a * abs(s)
            weights.append(w)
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
    o = _new_object("Hero_Cloak", bm, ["hero_cloak"], arm)
    _skin(o, arm, weights)
    return center


def build_shield(cloak_line: list, arm):
    """등에 멘 금 간 방패: 나무판(앞·뒤) + 쇠 테두리 + 가운데 쇠 돌기. 틈 한 줄과 떨어져 나간 테두리 한 곳."""
    rng = random.Random(9)
    na, nrad = 36, 6
    thick = 0.03
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    mats = {"hero_wood": 0, "hero_iron": 1}
    radii = [0.065 + (SHIELD_R - 0.04 - 0.065) * r / (nrad - 1) for r in range(nrad)]
    # 틈: 테두리에서 가운데 쪽으로 지그재그 — 고리마다 비울 칸 하나
    crack = {}
    a0 = int(na * 0.62)
    for r in range(nrad - 1, 1, -1):
        crack[r] = (a0 + rng.choice((-1, 0, 0, 1))) % na
        a0 = crack[r]
    chip = {(nrad - 1, (int(na * 0.18) + d) % na) for d in (0, 1)}

    def dome(rad: float) -> float:
        return 0.045 * (1 - (rad / SHIELD_R) ** 2)

    def P(rad: float, a: float, back: bool) -> Vector:
        x, z = rad * math.cos(a), rad * math.sin(a)
        y = (dome(rad) if not back else 0.0) + (0.0 if not back else -thick)
        return Vector((x, y, z))

    def quad(pts, mat: str, flip: bool):
        vs = [bm.verts.new(p) for p in pts]
        if flip:
            vs.reverse()
        f = bm.faces.new(vs)
        f.material_index = mats[mat]
        for loop, p in zip(f.loops, [v.co for v in vs]):
            loop[uv].uv = (0.5 + p.x / (2 * SHIELD_R), 0.5 + p.z / (2 * SHIELD_R))
        return f

    for back in (False, True):
        for r in range(nrad - 1):
            for a in range(na):
                if not back and (crack.get(r + 1) == a or (r + 1, a) in chip):
                    continue
                if back and (crack.get(r + 1) == a or (r + 1, a) in chip):
                    continue
                a1, a2 = 2 * math.pi * a / na, 2 * math.pi * (a + 1) / na
                quad([P(radii[r], a1, back), P(radii[r + 1], a1, back), P(radii[r + 1], a2, back),
                      P(radii[r], a2, back)], "hero_wood", not back)
    # 틈의 옆벽(나무 두께가 보이게)
    for r, a in list(crack.items()) + list(chip):
        if r < 1:
            continue
        for side in (a, a + 1):
            ang = 2 * math.pi * side / na
            quad([P(radii[r - 1], ang, False), P(radii[r], ang, False), P(radii[r], ang, True),
                  P(radii[r - 1], ang, True)], "hero_wood", side == a)
    # 쇠 테두리(바깥 고리, 떨어져 나간 곳 빼고) — 앞·바깥·뒤 세 면
    r_in, r_out = radii[-1], SHIELD_R
    for a in range(na):
        if (nrad - 1, a) in chip or crack.get(nrad - 1) == a:
            continue
        a1, a2 = 2 * math.pi * a / na, 2 * math.pi * (a + 1) / na
        lift = 0.012
        f1 = [P(r_in, a1, False) + Vector((0, lift, 0)), P(r_out, a1, False) + Vector((0, lift, 0)),
              P(r_out, a2, False) + Vector((0, lift, 0)), P(r_in, a2, False) + Vector((0, lift, 0))]
        quad(f1, "hero_iron", True)
        quad([P(r_out, a1, False) + Vector((0, lift, 0)), P(r_out, a1, True), P(r_out, a2, True),
              P(r_out, a2, False) + Vector((0, lift, 0))], "hero_iron", True)
        quad([P(r_in, a1, True), P(r_out, a1, True), P(r_out, a2, True), P(r_in, a2, True)], "hero_iron", False)
    # 가운데 쇠 돌기(반구)
    nb, rb = 12, 0.085
    for i in range(4):
        for a in range(nb):
            t1, t2 = i / 4 * math.pi / 2, (i + 1) / 4 * math.pi / 2
            a1, a2 = 2 * math.pi * a / nb, 2 * math.pi * (a + 1) / nb

            def B(t, aa):
                return Vector((rb * math.cos(t) * math.cos(aa), dome(0) + 0.005 + 0.06 * math.sin(t),
                               rb * math.cos(t) * math.sin(aa)))
            quad([B(t1, a1), B(t2, a1), B(t2, a2), B(t1, a2)], "hero_iron", True)
    # 쇠 띠 두 줄(가로질러 나무판을 묶음)
    for zc in (-0.13, 0.13):
        half = math.sqrt(max(0.0, r_in ** 2 - zc ** 2))
        for j in range(8):
            x1 = -half + 2 * half * j / 8
            x2 = -half + 2 * half * (j + 1) / 8
            y1 = dome(math.hypot(x1, zc)) + 0.006
            y2 = dome(math.hypot(x2, zc)) + 0.006
            quad([Vector((x1, y1, zc - 0.022)), Vector((x2, y2, zc - 0.022)), Vector((x2, y2, zc + 0.022)),
                  Vector((x1, y1, zc + 0.022))], "hero_iron", False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # 등에 붙이기: 앞면(+Y 돔)이 뒤를 보게. 망토 가운데 줄 위에 얹는다(위·아래 두 점을 잇는 기울기 + 사이에서 망토가
    # 그 선보다 튀어나온 만큼 더 띄움).
    z_top, z_bot = SHIELD_Z + SHIELD_R, SHIELD_Z - SHIELD_R

    def cloak_y(z: float) -> float:
        pts = sorted(cloak_line)
        for (z0, y0), (z1, y1) in zip(pts, pts[1:]):
            if z0 <= z <= z1:
                return y0 + (y1 - y0) * (z - z0) / max(1e-6, z1 - z0)
        return pts[0][1] if z < pts[0][0] else pts[-1][1]

    y_top, y_bot = cloak_y(z_top), cloak_y(z_bot)
    bulge = max(cloak_y(z_bot + (z_top - z_bot) * f / 10) - (y_bot + (y_top - y_bot) * f / 10) for f in range(11))
    tilt = math.atan2(y_bot - y_top, z_top - z_bot)
    rot = Matrix.Rotation(tilt, 4, "X") @ Matrix.Rotation(math.radians(14), 4, "Y")
    y_c = (y_top + y_bot) / 2 + max(0.0, bulge) + thick + 0.012
    loc = Matrix.Translation((0.0, y_c, SHIELD_Z))
    bmesh.ops.transform(bm, matrix=loc @ rot, verts=bm.verts[:])
    o = _new_object("Hero_Shield", bm, ["hero_wood", "hero_iron"], arm)
    for p in o.data.polygons:
        p.use_smooth = False
    _skin(o, arm, [{"spine_03": 1.0}] * len(o.data.vertices))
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
    _mirror_copy(pauldron, arm)
    head_objs = _import(a.body)
    head_meshes = _rebind(head_objs, arm)
    for o in head_meshes:
        if o.name.startswith("SuperHero"):
            _cut_below(o, NECK_CUT)
            o.name = "Hero_Head"
    for hair in a.hair:
        _rebind(_import(os.path.join(a.hair_dir, hair + ".gltf")), arm)
    for name, ratio in DECIMATE.items():
        _decimate(bpy.data.objects[name], ratio)
    pts = _points(body_parts)
    build_shield(build_cloak(pts, arm), arm)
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
    ap.add_argument("--hair", nargs="*", default=["Hair_SimpleParted", "Hair_Beard"])
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    ap.add_argument("--tex", default="")
    assemble(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
