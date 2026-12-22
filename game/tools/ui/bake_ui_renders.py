"""창 그림 굽기(블렌더 렌더) — UI·UX 기준서 v2 「잿빛 판화, 룬의 빛」, 12-22 성훈 님 「AI 티」 지적 뒤.
코드로 긋는 선·실루엣 대신 실제 모델을 빛으로 찍은 그림을 쓴다(참고: 라스트 에포크·디아4·로아 장비 그림은 렌더/채색 그림).
재질 = 검은 돌빛 합금(이음매 없음) + 흰빛 합금 테 + 룬 홈 빛. 쇠·리벳·가죽 끈(중세) 금지.

  /tmp/bpyenv/bin/python -I game/tools/ui/bake_ui_renders.py items mats altar slab plaque
나오는 것(assets/ui/):
  equip_renders.png  — 장비 그림 4×3 칸(칸 256, 차례 = InfoWindow.GLYPH_ORDER: helm armor gloves boots amulet ring greatsword bow staff …)
  mat_renders.png    — 재료 그림 4칸(칸 256: light cinder dust carve_shard)
  altar_base.png / altar_glow.png — 바닥 룬 받침(빛 붓는 자리) 바탕 + 빛 홈만(게임이 빛 색으로 물들여 더함)
  slab_panel.png     — 깨진 검은 돌판(짐 자리)
  plaque.png         — 큰 단추 돌 패
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(GAME, "assets", "ui")
TMP = "/tmp/ui_bake"
os.makedirs(TMP, exist_ok=True)


# ------------------------------------------------------------------ 장면

def reset(res=(256, 256), samples=48):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.012, 0.014, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    return sc


def light(kind, loc, rot, energy, color=(1, 1, 1), size=1.0):
    d = bpy.data.lights.new(kind + str(len(bpy.data.lights)), kind)
    d.energy = energy
    d.color = color
    if kind == "AREA":
        d.size = size
    o = bpy.data.objects.new(d.name, d)
    o.location = loc
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    bpy.context.scene.collection.objects.link(o)
    return o


def camera(loc, look, ortho=0.0, lens=50):
    d = bpy.data.cameras.new("cam")
    if ortho > 0:
        d.type = "ORTHO"
        d.ortho_scale = ortho
    else:
        d.lens = lens
    o = bpy.data.objects.new("cam", d)
    o.location = loc
    bpy.context.scene.collection.objects.link(o)
    dirv = Vector(look) - Vector(loc)
    o.rotation_euler = dirv.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = o
    return o


def studio(warm=1.0):
    """장비 그림 조명: 왼쪽 위 따뜻한 등불 빛 + 오른쪽 뒤 차가운 테두리 빛 + 약한 채움."""
    light("AREA", (-2.2, -2.6, 3.0), (52, 0, -40), 260 * warm, (1.0, 0.82, 0.62), 2.0)
    light("AREA", (2.6, 2.0, 1.8), (70, 0, 130), 220, (0.62, 0.8, 1.0), 1.4)
    light("AREA", (0.5, -3.0, -0.6), (100, 0, 10), 40, (0.9, 0.9, 1.0), 3.0)


# ------------------------------------------------------------------ 재질

def mat_principled(name, base, metal, rough, emit=None, emit_k=0.0, bump=0.0, scale=18.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    if emit is not None:
        p.inputs["Emission Color"].default_value = (*emit, 1)
        p.inputs["Emission Strength"].default_value = emit_k
    if bump > 0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = 8.0
        b = nt.nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
        nt.links.new(n.outputs["Fac"], b.inputs["Height"])
        nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
        # 닳은 자국: 거칠기 얼룩
        n2 = nt.nodes.new("ShaderNodeTexNoise")
        n2.inputs["Scale"].default_value = scale * 0.35
        r = nt.nodes.new("ShaderNodeMapRange")
        r.inputs["To Min"].default_value = max(0.05, rough - 0.15)
        r.inputs["To Max"].default_value = min(1.0, rough + 0.2)
        nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])
        nt.links.new(n2.outputs["Fac"], r.inputs["Value"])
        nt.links.new(r.outputs["Result"], p.inputs["Roughness"])
    return m


def edge_wear(m, k=0.6):
    """모서리 닳음 — 튀어나온 모서리에 바탕 합금 빛이 드러남(Geometry Pointiness)."""
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    g = nt.nodes.new("ShaderNodeNewGeometry")
    r = nt.nodes.new("ShaderNodeMapRange")
    r.inputs["From Min"].default_value = 0.5
    r.inputs["From Max"].default_value = 0.56
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = p.inputs["Base Color"].default_value
    mix.inputs[7].default_value = (0.5, 0.48, 0.45, 1)
    nt.links.new(g.outputs["Pointiness"], r.inputs["Value"])
    mr = nt.nodes.new("ShaderNodeMath")
    mr.operation = "MULTIPLY"
    mr.inputs[1].default_value = k
    nt.links.new(r.outputs["Result"], mr.inputs[0])
    nt.links.new(mr.outputs[0], mix.inputs[0])
    nt.links.new(mix.outputs[2], p.inputs["Base Color"])
    return m


def mats():
    return {
        "black": edge_wear(mat_principled("black", (0.035, 0.036, 0.04), 0.55, 0.38, bump=0.25, scale=22)),
        "alloy": mat_principled("alloy", (0.78, 0.75, 0.69), 1.0, 0.26, bump=0.08, scale=40),
        "teal": mat_principled("teal", (0.1, 0.4, 0.38), 0.0, 0.3, (0.37, 0.95, 0.86), 9.0),
        "ember": mat_principled("ember", (0.4, 0.2, 0.05), 0.0, 0.3, (1.0, 0.6, 0.25), 9.0),
        "stone": mat_principled("stone", (0.09, 0.088, 0.085), 0.0, 0.78, bump=0.6, scale=9),
        "cloth": mat_principled("cloth", (0.06, 0.055, 0.05), 0.0, 0.9, bump=0.3, scale=60),
    }


# ------------------------------------------------------------------모양 도우미

def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def mesh_obj(name, bm, mat, smooth=True, bevel=0.0, subsurf=0):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = link(bpy.data.objects.new(name, me))
    o.data.materials.append(mat)
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
    if subsurf:
        s = o.modifiers.new("s", "SUBSURF")
        s.levels = subsurf
        s.render_levels = subsurf
    return o


def prim(kind, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), bevel=0.0, subsurf=0, **kw):
    bm = bmesh.new()
    if kind == "cube":
        bmesh.ops.create_cube(bm, size=1.0)
    elif kind == "cyl":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=kw.get("seg", 32), radius1=kw.get("r1", 0.5), radius2=kw.get("r2", 0.5), depth=1.0)
    elif kind == "sphere":
        bmesh.ops.create_uvsphere(bm, u_segments=kw.get("seg", 32), v_segments=kw.get("seg", 32) // 2, radius=0.5)
    elif kind == "torus":
        R, r = kw.get("R", 0.5), kw.get("r", 0.08)
        segs, sides = kw.get("seg", 48), 12
        verts = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ring = []
            for j in range(sides):
                b = 2 * math.pi * j / sides
                ring.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
            verts.append(ring)
        for i in range(segs):
            for j in range(sides):
                bm.faces.new([verts[i][j], verts[(i + 1) % segs][j], verts[(i + 1) % segs][(j + 1) % sides], verts[i][(j + 1) % sides]])
    o = mesh_obj(kind, bm, mat, True, bevel, subsurf)
    o.location = loc
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    o.scale = scale
    return o


def extrude_outline(pts, depth, mat, bevel=0.02, name="ext"):
    """2D 윤곽(x, y) → z 두께로 뽑은 판(앞이 +z)."""
    bm = bmesh.new()
    bot = [bm.verts.new((x, y, 0)) for x, y in pts]
    top = [bm.verts.new((x, y, depth)) for x, y in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        bm.faces.new([bot[i], bot[(i + 1) % n], top[(i + 1) % n], top[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = mesh_obj(name, bm, mat, False, bevel)
    return o


def groove_line(a, b, mat, w=0.02, z=0.0):
    """빛 홈 한 줄(얇은 막대) — a, b = (x, y, z)."""
    va, vb = Vector(a), Vector(b)
    d = vb - va
    o = prim("cube", mat, loc=tuple((va + vb) / 2), scale=(d.length, w, w))
    o.rotation_euler = Vector((1, 0, 0)).rotation_difference(d.normalized()).to_euler()
    return o


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ------------------------------------------------------------------ 장비 그림

def item_helm(M):
    # 매끈한 투구: 눌린 구 + 흰빛 합금 이마 띠 + 눈 틈 빛 + 정수리 지느러미(룬 홈)
    prim("sphere", M["black"], (0, 0, 0.05), scale=(0.95, 1.05, 1.1), subsurf=1)
    prim("cyl", M["black"], (0, 0, -0.42), scale=(0.98, 1.08, 0.5), r1=0.5, r2=0.47, subsurf=1)
    prim("torus", M["alloy"], (0, 0, 0.02), (0, 0, 0), (0.98, 1.08, 1.0), R=0.49, r=0.025)
    prim("cube", M["teal"], (0, -0.52, -0.12), scale=(0.5, 0.05, 0.035))
    prim("cube", M["alloy"], (0, -0.04, 0.5), (8, 0, 0), (0.05, 0.85, 0.28), bevel=0.01)
    groove_line((0, -0.38, 0.47), (0, 0.32, 0.56), M["teal"], 0.018)
    prim("cube", M["alloy"], (0, -0.535, -0.32), scale=(0.04, 0.03, 0.34))


def item_armor(M):
    # 흉갑: 위가 넓은 판(사다리꼴) + 어깨 둥근 판 + 가운데 흰빛 합금 등줄 + 룬 홈
    pts = [(-0.55, 0.62), (0.55, 0.62), (0.62, 0.3), (0.46, -0.65), (0.0, -0.78), (-0.46, -0.65), (-0.62, 0.3)]
    o = extrude_outline(pts, 0.32, M["black"], 0.05, "chest")
    o.rotation_euler = Euler((math.radians(90), 0, 0))
    o.location = (0, 0.16, 0)
    s = o.modifiers.new("s", "SUBSURF")
    s.levels = s.render_levels = 1
    for sx in (-1, 1):
        prim("sphere", M["black"], (sx * 0.62, 0, 0.52), scale=(0.5, 0.48, 0.34), subsurf=1)
        prim("torus", M["alloy"], (sx * 0.62, 0, 0.52), (90, 0, 90), (0.35, 1.0, 0.5), R=0.5, r=0.03)
    prim("cube", M["alloy"], (0, -0.18, -0.05), scale=(0.07, 0.05, 1.2), bevel=0.01)
    groove_line((-0.35, -0.17, 0.3), (-0.12, -0.17, -0.45), M["teal"], 0.02)
    groove_line((0.35, -0.17, 0.3), (0.12, -0.17, -0.45), M["teal"], 0.02)
    prim("cyl", M["teal"], (0, -0.2, 0.2), (90, 0, 0), (0.16, 0.16, 0.04))


def item_gloves(M):
    prim("cyl", M["black"], (0, 0, -0.55), scale=(0.55, 0.45, 0.5), r1=0.5, r2=0.44, subsurf=1)
    prim("torus", M["alloy"], (0, 0, -0.32), scale=(1.1, 0.9, 1), R=0.25, r=0.025)
    prim("cube", M["black"], (0, 0, 0.0), scale=(0.52, 0.3, 0.5), bevel=0.06, subsurf=1)
    for i, x in enumerate((-0.2, -0.07, 0.07, 0.2)):
        L = (0.34, 0.4, 0.38, 0.3)[i]
        prim("cyl", M["black"], (x, -0.02, 0.25 + L / 2), scale=(0.11, 0.12, L), subsurf=1)
        prim("cube", M["alloy"], (x, -0.09, 0.3), scale=(0.09, 0.02, 0.05), bevel=0.005)
    prim("cyl", M["black"], (0.33, -0.05, 0.05), (0, 40, 0), (0.12, 0.13, 0.32), subsurf=1)
    groove_line((-0.2, -0.16, -0.18), (0.2, -0.16, -0.18), M["teal"], 0.018)


def item_boots(M):
    _boots(M)
    piv = bpy.data.objects.new("bp", None)
    link(piv)
    for o in list(bpy.context.scene.objects):
        if o.parent is None and o.type == "MESH":
            o.parent = piv
    piv.rotation_euler = Euler((0, 0, math.radians(-70)))


def _boots(M):
    prim("cyl", M["black"], (0, 0.05, 0.2), scale=(0.42, 0.46, 0.9), r1=0.5, r2=0.55, subsurf=1)
    prim("cube", M["black"], (0, -0.22, -0.3), scale=(0.44, 0.78, 0.26), bevel=0.08, subsurf=1)
    prim("torus", M["alloy"], (0, 0.05, 0.62), scale=(0.9, 1.0, 1), R=0.25, r=0.025)
    prim("cube", M["alloy"], (0, -0.24, -0.45), scale=(0.46, 0.82, 0.04), bevel=0.01)
    groove_line((0, -0.18, 0.55), (0, -0.2, -0.05), M["teal"], 0.02)
    prim("cube", M["alloy"], (0, -0.62, -0.2), (0, 0, 0), (0.3, 0.05, 0.2), bevel=0.02)


def item_amulet(M):
    prim("torus", M["alloy"], (0, 0, 0.25), (90, 0, 0), (1, 1, 1), R=0.5, r=0.018, seg=64)
    pts = [(0, 0.42), (0.26, 0.0), (0, -0.5), (-0.26, 0.0)]
    o = extrude_outline(pts, 0.1, M["black"], 0.02, "pend")
    o.rotation_euler = Euler((math.radians(90), 0, 0))
    o.location = (0, 0.05, -0.32)
    prim("torus", M["alloy"], (0, -0.06, -0.32), (90, 0, 0), (0.55, 0.9, 1), R=0.3, r=0.02)
    prim("sphere", M["teal"], (0, -0.08, -0.3), scale=(0.15, 0.1, 0.2))


def item_ring(M):
    prim("torus", M["alloy"], (0, 0, -0.08), (72, 0, 0), (1, 1, 1), R=0.42, r=0.09)
    prim("torus", M["black"], (0, 0, -0.08), (72, 0, 0), (1, 1, 1), R=0.42, r=0.07)
    prim("cube", M["black"], (0, -0.12, 0.38), (18, 0, 45), (0.28, 0.28, 0.16), bevel=0.04)
    prim("sphere", M["teal"], (0, -0.15, 0.44), scale=(0.16, 0.16, 0.12))


def item_staff(M):
    prim("cyl", M["black"], (0, 0, -0.25), (0, 0, 0), (0.07, 0.07, 1.6), seg=16)
    for z in (-0.6, 0.0, 0.45):
        prim("torus", M["alloy"], (0, 0, z), scale=(1, 1, 1), R=0.05, r=0.018)
    prim("torus", M["alloy"], (0, 0, 0.78), (90, 0, 0), (1, 1, 1), R=0.24, r=0.03)
    prim("sphere", M["teal"], (0, 0, 0.78), scale=(0.18, 0.18, 0.26))
    for a in (-35, 35):
        prim("cube", M["black"], (math.sin(math.radians(a)) * 0.2, 0, 0.58), (0, a, 0), (0.05, 0.05, 0.34), bevel=0.01)


def item_glb(M, path, fit=1.6, rot=(0, 0, 0)):
    bpy.ops.import_scene.gltf(filepath=path)
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    size = max(hi - lo)
    root = bpy.data.objects.new("root", None)
    link(root)
    for o in objs:
        if o.parent is None:
            o.parent = root
    root.scale = (fit / size,) * 3
    root.location = -((lo + hi) / 2) * (fit / size)
    piv = bpy.data.objects.new("piv", None)
    link(piv)
    root.parent = piv
    piv.rotation_euler = Euler([math.radians(a) for a in rot])


def bake_items():
    order = ["helm", "armor", "gloves", "boots", "amulet", "ring", "greatsword", "bow", "staff"]
    for k in order:
        reset((256, 256), 64)
        M = mats()
        studio()
        if k == "greatsword":
            item_glb(M, os.path.join(GAME, "assets/weapons/greatsword.glb"), 2.1, (0, 0, 0))
        elif k == "bow":
            item_glb(M, os.path.join(GAME, "assets/weapons/bow.glb"), 2.0, (0, 0, 0))
        else:
            globals()["item_" + k](M)
        if k in ("helm", "armor", "gloves", "amulet", "ring"):
            piv = bpy.data.objects.new("turn", None)
            link(piv)
            for o in list(bpy.context.scene.objects):
                if o.parent is None and o.type in ("MESH", "EMPTY") and o is not piv:
                    o.parent = piv
            piv.rotation_euler = Euler((math.radians(-8), 0, math.radians(-28)))
        if k in ("greatsword", "bow", "staff"):
            # 무기는 대각선(왼쪽 아래 → 오른쪽 위)으로 눕힘
            for o in bpy.context.scene.objects:
                if o.parent is None and o.type in ("MESH", "EMPTY") and o.name not in ("cam",):
                    pass
            piv = bpy.data.objects.new("tilt", None)
            link(piv)
            for o in list(bpy.context.scene.objects):
                if o.parent is None and o.type in ("MESH", "EMPTY") and o is not piv:
                    o.parent = piv
            longest = 0
            # glb는 길이 축이 다를 수 있어 가장 긴 축을 세로(z)로 돌린 뒤 45° 기울임
            piv.rotation_euler = Euler((0, math.radians(-42), 0))
        camera((0.0, -4.2, 0.35), (0, 0, 0), ortho=2.3 if k not in ("greatsword", "bow", "staff") else 2.5)
        render(f"{TMP}/item_{k}.png")
    # 묶기 4×3(칸 256) — 차례 = GLYPH_ORDER
    from PIL import Image
    atlas = Image.new("RGBA", (1024, 768), (0, 0, 0, 0))
    for i, k in enumerate(order):
        im = Image.open(f"{TMP}/item_{k}.png")
        atlas.paste(im, ((i % 4) * 256, (i // 4) * 256))
    atlas.save(os.path.join(OUT, "equip_renders.png"))
    print("items ok")


# ------------------------------------------------------------------ 재료 그림

def bake_mats():
    from PIL import Image
    order = ["light", "cinder", "dust", "carve_shard"]
    for k in order:
        reset((256, 256), 64)
        M = mats()
        studio()
        rnd = random.Random(7)
        if k == "light":
            m = mat_principled("amber", (1.0, 0.55, 0.2), 0.0, 0.08, (1.0, 0.55, 0.2), 1.2)
            m.node_tree.nodes["Principled BSDF"].inputs["Transmission Weight"].default_value = 0.6
            for i, (x, z, r, h, a) in enumerate([(0, 0, 0.22, 1.3, 8), (-0.28, -0.2, 0.14, 0.8, -24), (0.27, -0.25, 0.12, 0.7, 28)]):
                prim("cyl", m, (x, 0, z), (0, a, 0), (1, 1, h), seg=6, r1=r, r2=0.0)
                prim("cyl", m, (x, 0, z - h * 0.5), (180, a, 0), (1, 1, 0.3), seg=6, r1=r, r2=0.0)
            prim("cyl", M["stone"], (0, 0, -0.62), scale=(1.0, 0.8, 0.12), r1=0.5, r2=0.42, subsurf=1)
        elif k == "cinder":
            o = prim("sphere", M["black"], (0, 0, 0), scale=(0.9, 0.8, 0.7), subsurf=2)
            d = o.modifiers.new("d", "DISPLACE")
            t = bpy.data.textures.new("n", "VORONOI")
            t.noise_scale = 0.35
            d.texture = t
            d.strength = 0.18
            m = o.data.materials[0] = mat_principled("cin", (0.04, 0.035, 0.03), 0.0, 0.7, (1.0, 0.45, 0.12), 0.0)
            nt = m.node_tree
            v = nt.nodes.new("ShaderNodeTexVoronoi")
            v.feature = "DISTANCE_TO_EDGE"
            v.inputs["Scale"].default_value = 5.0
            r = nt.nodes.new("ShaderNodeMapRange")
            r.inputs["From Min"].default_value = 0.0
            r.inputs["From Max"].default_value = 0.05
            r.inputs["To Min"].default_value = 14.0
            r.inputs["To Max"].default_value = 0.0
            nt.links.new(v.outputs["Distance"], r.inputs["Value"])
            nt.links.new(r.outputs["Result"], nt.nodes["Principled BSDF"].inputs["Emission Strength"])
        elif k == "dust":
            prim("cyl", M["stone"], (0, 0, -0.55), scale=(1.3, 1.1, 0.1), r1=0.5, r2=0.44, subsurf=1)
            for i in range(90):
                a = rnd.uniform(0, 6.28)
                rr = rnd.uniform(0, 0.55) ** 0.8
                h = (0.55 - rr) * 0.9
                prim("sphere", M["teal"] if rnd.random() < 0.55 else M["alloy"], (math.cos(a) * rr, math.sin(a) * rr * 0.8, -0.48 + rnd.uniform(0, h)),
                     scale=(rnd.uniform(0.03, 0.07),) * 3, seg=8)
        else:
            pts = [(-0.5, 0.42), (0.1, 0.55), (0.55, 0.2), (0.42, -0.5), (-0.15, -0.58), (-0.58, -0.1)]
            o = extrude_outline(pts, 0.18, M["stone"], 0.04, "shard")
            o.rotation_euler = Euler((math.radians(70), 0, math.radians(15)))
            o.location = (0, 0, -0.05)
            for a, b in [((-0.25, -0.05), (0.25, -0.05)), ((0, -0.32), (0, 0.25)), ((-0.15, 0.2), (0.2, -0.25))]:
                g = groove_line((a[0], a[1], 0.19), (b[0], b[1], 0.19), M["teal"], 0.025)
                g.parent = o
        camera((0.0, -4.2, 1.4), (0, 0, -0.1), ortho=1.6)
        bpy.context.scene.view_settings.exposure = -0.5
        render(f"{TMP}/mat_{k}.png")
    atlas = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
    for i, k in enumerate(order):
        atlas.paste(Image.open(f"{TMP}/mat_{k}.png"), (i * 256, 0))
    atlas.save(os.path.join(OUT, "mat_renders.png"))
    print("mats ok")


# ------------------------------------------------------------------ R02(룬 문법) 선 — 받침 새김용

def r02_lines(seed, h=1.0):
    rng = random.Random(seed * 7919 + 17)
    ring = h * (0.22 + rng.random() * 0.08)
    lines = []
    lens = [0.92, 0.6 + rng.random() * 0.28, 0.8 + rng.random() * 0.12, 0.6 + rng.random() * 0.28]
    for i in range(4):
        if i > 0 and rng.random() < 0.22:
            continue
        a = -math.pi / 2 + math.pi / 2 * i
        d = (math.cos(a), math.sin(a))
        L = min(h * lens[i], h * 0.92)
        lines.append([(d[0] * ring, d[1] * ring), (d[0] * L, d[1] * L)])
        if rng.random() < 0.55:
            m = ring + (L - ring) * (0.45 + rng.random() * 0.2)
            s = (-d[1] * h * 0.11, d[0] * h * 0.11)
            lines.append([(d[0] * m + s[0], d[1] * m + s[1]), (d[0] * m - s[0], d[1] * m - s[1])])
    for i in range(4):
        if rng.random() < 0.45:
            continue
        a = -math.pi / 4 + math.pi / 2 * i
        d = (math.cos(a), math.sin(a))
        r1 = h * (0.55 + rng.random() * 0.2)
        sg = 1 if rng.random() < 0.5 else -1
        p1 = (d[0] * ring, d[1] * ring)
        p2 = (d[0] * r1, d[1] * r1)
        hk = (p2[0] - d[1] * sg * h * 0.16 + d[0] * h * 0.04, p2[1] + d[0] * sg * h * 0.16 + d[1] * h * 0.04)
        lines.append([p1, p2, hk])
    circ = [(math.cos(t * math.pi / 16) * ring, math.sin(t * math.pi / 16) * ring) for t in range(33)]
    lines.append(circ)
    return lines


# ------------------------------------------------------------------ 바닥 룬 받침(빛 붓는 자리)

def altar_scene(glow_pass):
    reset((1024, 480), 96 if not glow_pass else 32)
    M = mats()
    hold = bpy.data.materials.new("hold")
    hold.use_nodes = True
    nt = hold.node_tree
    nt.nodes.remove(nt.nodes["Principled BSDF"])
    hn = nt.nodes.new("ShaderNodeHoldout")
    nt.links.new(hn.outputs[0], nt.nodes["Material Output"].inputs[0])
    white = mat_principled("w", (0, 0, 0), 0, 1, (1, 1, 1), 6.0)
    groove_off = mat_principled("goff", (0.02, 0.02, 0.022), 0.2, 0.6)
    rough = mat_principled("altarst", (0.045, 0.044, 0.042), 0.0, 0.82, bump=0.9, scale=6)
    nt2 = rough.node_tree
    vor = nt2.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 3.0
    mr = nt2.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Max"].default_value = 0.03
    bp = nt2.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.6
    nt2.links.new(vor.outputs["Distance"], mr.inputs["Value"])
    nt2.links.new(mr.outputs["Result"], bp.inputs["Height"])
    old = nt2.nodes["Principled BSDF"].inputs["Normal"].links
    if old:
        nt2.links.new(old[0].from_socket, bp.inputs["Normal"])
    nt2.links.new(bp.outputs["Normal"], nt2.nodes["Principled BSDF"].inputs["Normal"])
    stone = rough if not glow_pass else hold
    gm = white if glow_pass else groove_off
    # 받침 두 단(낮은 원기둥) + 가장자리 흰빛 합금 띠(얇게, 닳음)
    prim("cyl", stone, (0, 0, -0.16), scale=(2.3, 2.3, 0.2), seg=96, r1=0.5, r2=0.5, bevel=0.03)
    prim("cyl", stone, (0, 0, 0.0), scale=(2.0, 2.0, 0.14), seg=96, r1=0.5, r2=0.49, bevel=0.025)
    prim("torus", M["alloy"] if not glow_pass else hold, (0, 0, 0.07), R=0.985, r=0.012, seg=128)
    # 고리 홈 둘(빛 도는 길)
    for R in (0.9, 0.62):
        prim("torus", gm, (0, 0, 0.068), R=R, r=0.012 if R > 0.8 else 0.008, seg=128)
    # 가운데 R02 새김
    for ln in r02_lines(4, 0.55):
        for a, b in zip(ln[:-1], ln[1:]):
            groove_line((a[0], a[1], 0.07), (b[0], b[1], 0.07), gm, 0.018)
    # 빛 단계 홈 15(가장자리) — 다섯째마다 마름모
    for i in range(1, 16):
        a = math.pi / 2 - 2 * math.pi * i / 15
        x, y = math.cos(a) * 1.08, math.sin(a) * 1.08
        hole = mat_principled("hole", (0.004, 0.004, 0.004), 0.0, 1.0)
        if i % 5 == 0:
            prim("cube", hole if not glow_pass else hold, (x, y, -0.064), (0, 0, math.degrees(a) + 45), (0.085, 0.085, 0.004))
        else:
            prim("cyl", hole if not glow_pass else hold, (x, y, -0.064), scale=(0.045, 0.045, 0.004), seg=16)
    light("AREA", (-2.5, -1.5, 3.0), (40, 0, -60), 160, (1.0, 0.85, 0.7), 3.0)
    light("AREA", (2.0, 2.5, 1.2), (75, 0, 140), 90, (0.6, 0.75, 1.0), 2.0)
    light("POINT", (0, -0.2, 0.9), (0, 0, 0), 25, (1.0, 0.6, 0.3))
    camera((0, -4.6, 1.75), (0, 0, -0.08), lens=58)


def bake_altar():
    from PIL import Image, ImageFilter
    altar_scene(False)
    render(f"{TMP}/altar_base.png")
    altar_scene(True)
    render(f"{TMP}/altar_glow_raw.png")
    g = Image.open(f"{TMP}/altar_glow_raw.png").convert("RGBA")
    a = g.split()[3]
    lum = g.convert("L")
    core = Image.merge("RGBA", (lum, lum, lum, lum))
    bloom = core.filter(ImageFilter.GaussianBlur(10))
    out = Image.alpha_composite(bloom, core)
    out.save(os.path.join(OUT, "altar_glow.png"))
    Image.open(f"{TMP}/altar_base.png").save(os.path.join(OUT, "altar_base.png"))
    print("altar ok")


# ------------------------------------------------------------------ 깨진 돌판(짐 자리) · 단추 판

def broken_outline(w, h, seed, step=0.35, jag=0.06):
    rnd = random.Random(seed)
    corners = [(-w / 2, h / 2), (w / 2, h / 2), (w / 2, -h / 2), (-w / 2, -h / 2)]
    pts = []
    for i in range(4):
        a, b = corners[i], corners[(i + 1) % 4]
        L = math.dist(a, b)
        dx, dy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        nx, ny = dy, -dx
        cut = rnd.uniform(0.12, 0.3)
        n = max(2, int(L / step))
        for k in range(n):
            t = cut + (L - 2 * cut) * k / n
            j = rnd.uniform(-jag, jag * 0.4)
            pts.append((a[0] + dx * t + nx * j, a[1] + dy * t + ny * j))
    return pts


def bake_slab():
    from PIL import Image, ImageDraw, ImageFilter
    reset((752, 1600), 64)
    bpy.context.scene.view_settings.exposure = -0.6
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=120, y_segments=250, size=0.5)
    m = mat_principled("slabst", (0.06, 0.058, 0.056), 0.0, 0.75, bump=0.7, scale=4)
    nt = m.node_tree
    tcn = nt.nodes.new("ShaderNodeTexCoord")
    ncol = nt.nodes.new("ShaderNodeTexNoise")
    ncol.inputs["Scale"].default_value = 2.5
    ncol.inputs["Detail"].default_value = 10.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (0.018, 0.018, 0.019, 1)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (0.075, 0.072, 0.068, 1)
    nt.links.new(tcn.outputs["Object"], ncol.inputs["Vector"])
    nt.links.new(ncol.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 1.6
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Max"].default_value = 0.02
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 1.0
    nt.links.new(vor.outputs["Distance"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], bp.inputs["Height"])
    pb = nt.nodes["Principled BSDF"]
    old = pb.inputs["Normal"].links
    if old:
        nt.links.new(old[0].from_socket, bp.inputs["Normal"])
    nt.links.new(bp.outputs["Normal"], pb.inputs["Normal"])
    o = mesh_obj("slab", bm, m, True)
    o.scale = (3.76, 7.98, 1)
    d = o.modifiers.new("d", "DISPLACE")
    t = bpy.data.textures.new("n", "CLOUDS")
    t.noise_scale = 1.2
    d.texture = t
    d.strength = 0.08
    light("AREA", (-4, 4, 1.6), (-65, -45, 0), 900, (1.0, 0.88, 0.76), 3.0)
    light("AREA", (3, -5, 2), (60, 30, 0), 40, (0.6, 0.7, 0.9), 4.0)
    camera((0, 0, 10), (0, 0, 0), ortho=8.0)
    render(f"{TMP}/slab_raw.png")
    im = Image.open(f"{TMP}/slab_raw.png").convert("RGBA")
    W, H = im.size
    sx, sy = W / 3.76, H / 7.98
    pts = [((x + 1.88) * sx, (3.99 - y) * sy) for x, y in broken_outline(3.66, 7.9, 3)]
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(0.8))
    # 깨진 날: 안쪽 어둠 + 위·왼쪽 빛받이 한 줄
    edge = Image.new("L", (W, H), 0)
    ImageDraw.Draw(edge).line(pts + [pts[0]], fill=255, width=10)
    edge = edge.filter(ImageFilter.GaussianBlur(8))
    dark = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dark.putalpha(edge.point(lambda v: int(v * 0.75)))
    out = Image.alpha_composite(im, dark)
    hl = Image.new("L", (W, H), 0)
    ImageDraw.Draw(hl).line(pts + [pts[0]], fill=120, width=2)
    lit = Image.new("RGBA", (W, H), (190, 182, 170, 0))
    lit.putalpha(hl)
    out = Image.alpha_composite(out, lit)
    out.putalpha(mask)
    out.save(os.path.join(OUT, "slab_panel.png"))
    print("slab ok")


def bake_plaque():
    reset((640, 140), 64)
    M = mats()
    w, h, c = 3.2, 0.7, 0.14
    pts = [(-w / 2 + c, h / 2), (w / 2 - c, h / 2), (w / 2, h / 2 - c), (w / 2, -h / 2 + c), (w / 2 - c, -h / 2), (-w / 2 + c, -h / 2), (-w / 2, -h / 2 + c), (-w / 2, h / 2 - c)]
    rim = extrude_outline(pts, 0.08, M["alloy"], 0.015, "rim")
    inner = [(x * 0.975, y * 0.88) for x, y in pts]
    face = extrude_outline(inner, 0.12, mat_principled("pf", (0.03, 0.03, 0.029), 0.2, 0.6, bump=0.7, scale=10), 0.02, "face")
    bpy.context.scene.view_settings.exposure = -0.4
    light("AREA", (-2, 2, 3), (-30, -30, 0), 260, (1.0, 0.88, 0.74), 3.0)
    light("AREA", (2, -2, 2), (40, 30, 0), 60, (0.6, 0.7, 0.9), 3.0)
    camera((0, 0, 6), (0, 0, 0), ortho=3.3)
    render(os.path.join(OUT, "plaque.png"))
    print("plaque ok")


# ------------------------------------------------------------------ 작은 부품: 결정(빛 색) · 나눔 장식 · 칸 홈

def bake_bits():
    from PIL import Image
    # 결정: 흰 결정 하나(게임이 빛 색으로 물들임)
    reset((192, 192), 64)
    M = mats()
    studio()
    cm = mat_principled("cr", (0.9, 0.9, 0.92), 0.0, 0.05, (1, 1, 1), 0.6)
    cm.node_tree.nodes["Principled BSDF"].inputs["Transmission Weight"].default_value = 0.7
    prim("cyl", cm, (0, 0, 0.45 - 0.12), (0, 0, 15), (1, 1, 0.9), seg=6, r1=0.24, r2=0.0)
    prim("cyl", cm, (0, 0, -0.15 - 0.12), (180, 0, 15), (1, 1, 0.3), seg=6, r1=0.24, r2=0.0)
    camera((0, -4.2, 1.0), (0, 0, -0.05), ortho=1.35)
    bpy.context.scene.view_settings.exposure = -0.3
    render(os.path.join(OUT, "crystal.png"))
    # 나눔 장식: 가늘고 긴 흰빛 합금 줄 + 가운데 R02 마름모 마디(디아4·라엪 머리 나눔줄 원리)
    reset((1024, 64), 48)
    M = mats()
    prim("cube", M["alloy"], (0, 0, 0), scale=(15.0, 0.06, 0.04), bevel=0.01)
    prim("cube", M["alloy"], (0, 0, 0.02), (0, 0, 45), (0.42, 0.42, 0.06), bevel=0.02)
    prim("cube", mat_principled("rb", (0.02, 0.02, 0.022), 0.5, 0.3), (0, 0, 0.05), (0, 0, 45), (0.3, 0.3, 0.06), bevel=0.01)
    prim("cube", M["teal"], (0, 0, 0.08), (0, 0, 45), (0.1, 0.1, 0.04))
    for x in (-0.75, 0.75):
        prim("cube", M["alloy"], (x, 0, 0.02), (0, 0, 45), (0.18, 0.18, 0.04), bevel=0.01)
    light("AREA", (0, 1.2, 2.5), (-25, 0, 0), 260, (1.0, 0.9, 0.78), 14.0)
    light("POINT", (0, -0.4, 0.8), (0, 0, 0), 30, (1.0, 0.92, 0.8))
    camera((0, 0, 6), (0, 0, 0), ortho=16.0)
    render(f"{TMP}/rule_raw.png")
    im = Image.open(f"{TMP}/rule_raw.png").convert("RGBA")
    W, H = im.size
    a = im.split()[3]
    fade = Image.linear_gradient("L").rotate(90, expand=True).resize((W // 2, H))
    ramp = Image.new("L", (W, H), 0)
    ramp.paste(fade, (0, 0))
    ramp.paste(fade.transpose(Image.FLIP_LEFT_RIGHT), (W // 2, 0))
    from PIL import ImageChops
    im.putalpha(ImageChops.multiply(a, ramp.point(lambda v: min(255, int(v * 1.6)))))
    im.save(os.path.join(OUT, "rule_ornament.png"))
    # 칸 홈: 돌에 파인 네모 구멍(위에서)
    reset((128, 128), 48)
    M = mats()
    st = mat_principled("cst", (0.05, 0.048, 0.046), 0.0, 0.75, bump=0.6, scale=12)
    pts = [(-0.5 + 0.08, 0.5), (0.5 - 0.08, 0.5), (0.5, 0.5 - 0.08), (0.5, -0.5 + 0.08), (0.5 - 0.08, -0.5), (-0.5 + 0.08, -0.5), (-0.5, -0.5 + 0.08), (-0.5, 0.5 - 0.08)]
    extrude_outline(pts, 0.06, st, 0.03, "rim")
    inner = [(x * 0.86, y * 0.86) for x, y in pts]
    hole = extrude_outline(inner, 0.08, mat_principled("ch", (0.008, 0.008, 0.009), 0.0, 0.9), 0.02, "hole")
    hole.location.z = -0.05
    light("AREA", (-1.5, 1.5, 2), (-35, -35, 0), 60, (1.0, 0.9, 0.8), 2.0)
    camera((0, 0, 4), (0, 0, 0), ortho=1.02)
    render(os.path.join(OUT, "cell_socket.png"))
    print("bits ok")


if __name__ == "__main__":
    want = sys.argv[1:] or ["items"]
    if "items" in want:
        bake_items()
    if "mats" in want:
        bake_mats()
    if "altar" in want:
        bake_altar()
    if "slab" in want:
        bake_slab()
    if "plaque" in want:
        bake_plaque()
    if "bits" in want:
        bake_bits()
