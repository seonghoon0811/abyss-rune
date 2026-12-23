"""장비 그림 굽기 2판(12-22, 짐 창 1차 「충격적인 퀄리티」 지적 뒤).

1판(bake_ui_renders.py items)은 부위마다 공 몇 개를 붙인 그림 한 장이라 60칸에 같은 그림이 되풀이되고 무엇인지 안 읽혔다.
2판 원칙(참고: POE2·라스트 에포크는 3D 렌더 장비 그림, 디아4는 채색 그림):
  - 장비마다 다른 모양. 부위마다 2~3 계열(고대 = 이음매 없는 검은 돌빛 합금 + 흰빛 합금 / 지금 = 옛 합금 판을 다시 쓴 생존자 손질 + 감은 천).
  - 실루엣이 칸 크기(60px 안팎)에서 바로 읽히게: 굵은 덩어리 + 45° 깎은 면(빛이 면마다 갈림) + 테두리 빛.
  - 쇠·리벳·가죽 끈(중세) 금지. 빛은 룬 홈에서만, 색은 공명 계열 다섯.
  - 큰 그림(384px)으로 구워 게임·시안에서 줄여 씀. 빛 번짐은 굽고 난 뒤 PIL로.

  /tmp/bpyenv/bin/python -I game/tools/ui/bake_item_icons.py [이름…]
나오는 것: /tmp/item_icons/<이름>.png (투명 바탕) — 시안·게임 묶음 그림은 따로 묶음.
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

OUTDIR = "/tmp/item_icons"
os.makedirs(OUTDIR, exist_ok=True)
RES = 384

GLOW = {   # 공명 계열 다섯(기준서): 잿불·서리·번개·그림자·생명 + 흰빛
    "ember": (1.0, 0.55, 0.18),
    "frost": (0.45, 0.78, 1.0),
    "storm": (0.62, 0.95, 0.9),
    "shade": (0.68, 0.45, 1.0),
    "life": (0.95, 0.92, 0.8),
}


# ------------------------------------------------------------------ 장면

def reset(samples=96):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = RES
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.021, 0.024, 1)
    return sc


def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def light(kind, loc, energy, color=(1, 1, 1), size=1.0, look=(0, 0, 0)):
    d = bpy.data.lights.new(kind + str(len(bpy.data.lights)), kind)
    d.energy = energy
    d.color = color
    if kind == "AREA":
        d.size = size
    o = link(bpy.data.objects.new(d.name, d))
    o.location = loc
    o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def studio():
    """왼쪽 위 따뜻한 등불(주광) + 오른쪽 뒤 차가운 테두리 둘 + 아래 약한 채움 — 면마다 밝기가 갈려 깎은 면이 읽힘."""
    light("AREA", (-2.6, -3.0, 3.4), 520, (1.0, 0.84, 0.66), 1.6)
    light("AREA", (3.0, 2.2, 2.2), 420, (0.66, 0.8, 1.0), 1.0)
    light("AREA", (-2.8, 2.6, 0.4), 220, (0.7, 0.78, 1.0), 1.0)
    light("AREA", (0.6, -3.4, -1.6), 60, (0.95, 0.92, 0.9), 3.0)


def camera(ortho):
    d = bpy.data.cameras.new("cam")
    d.type = "ORTHO"
    d.ortho_scale = ortho
    o = link(bpy.data.objects.new("cam", d))
    o.location = (0, -6, 0)
    o.rotation_euler = Euler((math.radians(90), 0, 0))
    bpy.context.scene.camera = o


# ------------------------------------------------------------------ 재질

def _nodes(m):
    m.use_nodes = True
    return m.node_tree, m.node_tree.nodes["Principled BSDF"]


def m_black(name="black", tint=(0.012, 0.013, 0.016)):
    """이음매 없는 검은 돌빛 합금: 결(층) 아주 옅게 + 거칠기 얼룩 + 튀어나온 모서리 닳음(흰빛 합금이 비침)."""
    m = bpy.data.materials.new(name)
    nt, p = _nodes(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 3.0
    wave.inputs["Distortion"].default_value = 6.0
    wave.inputs["Detail"].default_value = 3.0
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 26.0
    noise.inputs["Detail"].default_value = 10.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    base = nt.nodes.new("ShaderNodeMix")
    base.data_type = "RGBA"
    base.inputs[6].default_value = (*tint, 1)
    base.inputs[7].default_value = (tint[0] * 2.2, tint[1] * 2.2, tint[2] * 2.3, 1)
    wr = nt.nodes.new("ShaderNodeMapRange")
    wr.inputs["From Min"].default_value = 0.55
    wr.inputs["From Max"].default_value = 1.0
    wr.inputs["To Max"].default_value = 0.6
    nt.links.new(wave.outputs["Fac"], wr.inputs["Value"])
    nt.links.new(wr.outputs["Result"], base.inputs[0])
    # 모서리 닳음
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    er = nt.nodes.new("ShaderNodeMapRange")
    er.inputs["From Min"].default_value = 0.6
    er.inputs["From Max"].default_value = 0.75
    er.inputs["To Max"].default_value = 0.5
    edge = nt.nodes.new("ShaderNodeMix")
    edge.data_type = "RGBA"
    edge.inputs[7].default_value = (0.42, 0.4, 0.37, 1)
    nt.links.new(geo.outputs["Pointiness"], er.inputs["Value"])
    nt.links.new(er.outputs["Result"], edge.inputs[0])
    nt.links.new(base.outputs[2], edge.inputs[6])
    nt.links.new(edge.outputs[2], p.inputs["Base Color"])
    rr = nt.nodes.new("ShaderNodeMapRange")
    rr.inputs["To Min"].default_value = 0.16
    rr.inputs["To Max"].default_value = 0.36
    nt.links.new(noise.outputs["Fac"], rr.inputs["Value"])
    nt.links.new(rr.outputs["Result"], p.inputs["Roughness"])
    p.inputs["Metallic"].default_value = 0.85
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.12
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], p.inputs["Normal"])
    return m


def m_alloy(name="alloy", col=(0.8, 0.77, 0.71), rough=0.24):
    """흰빛 합금: 결 방향으로 긁힌 금속(이방성) — 테·날·고리."""
    m = bpy.data.materials.new(name)
    nt, p = _nodes(m)
    p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Metallic"].default_value = 1.0
    p.inputs["Roughness"].default_value = rough
    try:
        p.inputs["Anisotropic"].default_value = 0.6
    except KeyError:
        pass
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 60.0
    n.inputs["Detail"].default_value = 6.0
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1, 1, 30)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
    rr = nt.nodes.new("ShaderNodeMapRange")
    rr.inputs["To Min"].default_value = rough - 0.08
    rr.inputs["To Max"].default_value = rough + 0.14
    nt.links.new(n.outputs["Fac"], rr.inputs["Value"])
    nt.links.new(rr.outputs["Result"], p.inputs["Roughness"])
    return m


def m_glow(name, col, k=4.0):
    m = bpy.data.materials.new(name)
    nt, p = _nodes(m)
    p.inputs["Base Color"].default_value = (*[c * 0.5 for c in col], 1)
    p.inputs["Emission Color"].default_value = (*col, 1)
    p.inputs["Emission Strength"].default_value = k
    p.inputs["Roughness"].default_value = 0.3
    return m


def m_crystal(name, col):
    """룬 결정: 속이 빛나는 유리."""
    m = bpy.data.materials.new(name)
    nt, p = _nodes(m)
    p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Roughness"].default_value = 0.05
    p.inputs["Transmission Weight"].default_value = 0.6
    p.inputs["IOR"].default_value = 1.6
    p.inputs["Emission Color"].default_value = (*col, 1)
    p.inputs["Emission Strength"].default_value = 5.0
    return m


def m_cloth(name="cloth", col=(0.07, 0.062, 0.055)):
    """잿물 들인 짠 천(생존자 손질): 결 무늬 + 거침."""
    m = bpy.data.materials.new(name)
    nt, p = _nodes(m)
    p.inputs["Roughness"].default_value = 0.92
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wv = nt.nodes.new("ShaderNodeTexWave")
    wv.wave_type = "BANDS"
    wv.inputs["Scale"].default_value = 90.0
    wv.inputs["Distortion"].default_value = 1.5
    nt.links.new(tc.outputs["Object"], wv.inputs["Vector"])
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 8.0
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (*col, 1)
    mix.inputs[7].default_value = (col[0] * 1.9, col[1] * 1.8, col[2] * 1.7, 1)
    nt.links.new(n.outputs["Fac"], mix.inputs[0])
    nt.links.new(mix.outputs[2], p.inputs["Base Color"])
    b = nt.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = 0.45
    nt.links.new(wv.outputs["Fac"], b.inputs["Height"])
    nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
    return m


def M(glow="frost"):
    g = GLOW[glow]
    return {
        "black": m_black(),
        "slate": m_black("slate", (0.035, 0.034, 0.036)),
        "alloy": m_alloy(),
        "dull": m_alloy("dull", (0.42, 0.41, 0.4), 0.42),
        "glow": m_glow("glow", g),
        "crystal": m_crystal("crystal", g),
        "cloth": m_cloth(),
        "cloth2": m_cloth("cloth2", (0.11, 0.095, 0.075)),
        "gcol": g,
    }


# ------------------------------------------------------------------ 모양 도우미

def finish(o, mat, chamfer=0.0, seg=1, smooth=False, solid=0.0, sub=0):
    o.data.materials.append(mat)
    if solid:
        s = o.modifiers.new("solid", "SOLIDIFY")
        s.thickness = solid
        s.offset = 0
    if chamfer > 0:
        b = o.modifiers.new("cham", "BEVEL")
        b.width = chamfer
        b.segments = seg
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(30)
        b.harden_normals = True
    if sub:
        s = o.modifiers.new("sub", "SUBSURF")
        s.levels = s.render_levels = sub
    for p in o.data.polygons:
        p.use_smooth = smooth or chamfer > 0
    if chamfer > 0 or smooth:
        o.modifiers.new("wn", "WEIGHTED_NORMAL").keep_sharp = True
    return o


def from_bm(bm, name="m"):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return link(bpy.data.objects.new(name, me))


def slab(pts, depth, mat, chamfer=0.02, ridge=0.0, name="slab", loc=(0, 0, 0), rot=(0, 0, 0)):
    """2D 윤곽(x, z) → y 두께 판. ridge > 0이면 가운데 등줄을 앞뒤로 도드라지게(날 단면이 마름모)."""
    bm = bmesh.new()
    n = len(pts)
    if ridge > 0:
        # 날: 가장자리는 얇고(앞뒤 0) 가운데 등줄이 두꺼운 마름모 단면 — 윤곽 + 가운데 줄로 면을 접음
        cx = sum(p[0] for p in pts) / n
        front = [bm.verts.new((x, -depth * 0.08, z)) for x, z in pts]
        back = [bm.verts.new((x, depth * 0.08, z)) for x, z in pts]
        mid_f = [bm.verts.new((cx + (x - cx) * 0.18, -depth * 0.5 - ridge, z)) for x, z in pts]
        mid_b = [bm.verts.new((cx + (x - cx) * 0.18, depth * 0.5 + ridge, z)) for x, z in pts]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new([front[i], front[j], mid_f[j], mid_f[i]])
            bm.faces.new([back[j], back[i], mid_b[i], mid_b[j]])
            bm.faces.new([front[j], front[i], back[i], back[j]])
        bm.faces.new(mid_f)
        bm.faces.new(list(reversed(mid_b)))
    else:
        f = [bm.verts.new((x, -depth / 2, z)) for x, z in pts]
        b = [bm.verts.new((x, depth / 2, z)) for x, z in pts]
        bm.faces.new(list(reversed(f)))
        bm.faces.new(b)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new([f[i], f[j], b[j], b[i]])
    o = from_bm(bm, name)
    o.location = loc
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    return finish(o, mat, chamfer)


def lathe(prof, mat, seg=10, chamfer=0.012, name="lathe", loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), smooth=False, sub=0):
    """옆모습(r, z) 돌려 깎기 — seg를 적게 두면 깎은 면(각진 고대 합금)."""
    bm = bmesh.new()
    rings = []
    for r, z in prof:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg + math.pi / seg
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            q = [rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]]
            if len(set(v.co.to_tuple(5) for v in q)) >= 3:
                try:
                    bm.faces.new(q)
                except ValueError:
                    pass
    if prof[0][0] > 1e-4:
        bm.faces.new(list(reversed(rings[0])))
    if prof[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    o = from_bm(bm, name)
    o.location = loc
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    o.scale = scale
    return finish(o, mat, chamfer, smooth=smooth, sub=sub)


def box(mat, loc, size, rot=(0, 0, 0), chamfer=0.01, taper=1.0, name="box"):
    """상자(위쪽 면을 taper로 좁힘)."""
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    bm = bmesh.new()
    lo = [bm.verts.new((x * sx, y * sy, -sz)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    hi = [bm.verts.new((x * sx * taper, y * sy * taper, sz)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    bm.faces.new(list(reversed(lo)))
    bm.faces.new(hi)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new([lo[i], lo[j], hi[j], hi[i]])
    o = from_bm(bm, name)
    o.location = loc
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    return finish(o, mat, chamfer)


def tube(pts, r, mat, name="tube", closed=False, res=12):
    """점들을 잇는 둥근 줄(사슬 끈·시위·감은 천·빛 홈)."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 3
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (*p, 1)
    sp.use_cyclic_u = closed
    o = link(bpy.data.objects.new(name, cu))
    o.data.materials.append(mat)
    return o


def groove(pts, mat, w=0.014, y=-0.0):
    """앞면(-y)에 새긴 빛 홈: 납작한 줄."""
    cu = bpy.data.curves.new("gr", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = w
    cu.bevel_resolution = 1
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, (x, z) in enumerate(pts):
        sp.points[i].co = (x, 0, z, 1)
    o = link(bpy.data.objects.new("gr", cu))
    o.data.materials.append(mat)
    o.location = (0, y, 0)
    o.scale = (1, 0.5, 1)
    return o


def glyph(cx, cz, h, seed, mat, y, w=0.01):
    """R02 룬 글자 하나를 앞면에 새김(바탕 룬 문법 — bake_ui_renders.r02_lines와 같은 짜임)."""
    rng = random.Random(seed * 7919 + 17)
    ring = h * (0.22 + rng.random() * 0.08)
    lines = []
    for i in range(4):
        if i > 0 and rng.random() < 0.25:
            continue
        a = -math.pi / 2 + math.pi / 2 * i
        d = (math.cos(a), math.sin(a))
        L = h * (0.6 + rng.random() * 0.32)
        lines.append([(d[0] * ring, d[1] * ring), (d[0] * L, d[1] * L)])
    circ = [(math.cos(t * math.pi / 8) * ring, math.sin(t * math.pi / 8) * ring) for t in range(17)]
    lines.append(circ)
    for ln in lines:
        groove([(cx + x, cz + z) for x, z in ln], mat, w, y)


def group(rot=(0, 0, 0), loc=(0, 0, 0), scale=1.0):
    """지금 장면의 모든 뿌리 물체를 한 손잡이로 묶어 돌림."""
    piv = link(bpy.data.objects.new("piv", None))
    for o in list(bpy.context.scene.objects):
        if o.parent is None and o.type in ("MESH", "CURVE", "EMPTY") and o is not piv:
            o.parent = piv
    piv.rotation_euler = Euler([math.radians(a) for a in rot])
    piv.location = loc
    piv.scale = (scale,) * 3
    return piv


# ------------------------------------------------------------------ 무기

def _grip(m, z0, z1, r=0.045, wrap=True):
    lathe([(0, z0), (r, z0), (r, z1), (0, z1)], m["black"], 8, 0.004)
    if wrap:   # 손잡이에 천을 비스듬히 감음
        n = int((z1 - z0) / 0.035)
        pts = []
        for i in range(n * 10 + 1):
            t = i / 10
            a = t * 2 * math.pi
            pts.append((math.cos(a) * r * 1.08, math.sin(a) * r * 1.08, z0 + (z1 - z0) * i / (n * 10)))
        tube(pts, 0.016, m["cloth2"])


def greatsword_obsidian(m):
    """흑요 대검(고대): 넓은 검은 날 + 마름모 단면 + 가운데 빛 홈과 글자 셋 + 각진 흰빛 날개 손잡이막이."""
    blade = [(-0.16, 0.0), (0.16, 0.0), (0.15, 1.55), (0.1, 1.78), (0.0, 1.98), (-0.1, 1.78), (-0.15, 1.55)]
    slab(blade, 0.06, m["black"], 0.012, ridge=0.01)
    # 날 가장자리 흰빛 합금(얇은 테)
    for sx in (-1, 1):
        edge = [(sx * 0.16, 0.02), (sx * 0.172, 0.02), (sx * 0.162, 1.56), (sx * 0.11, 1.8), (sx * 0.0, 2.0), (sx * 0.1, 1.78), (sx * 0.15, 1.55)]
        slab(edge, 0.03, m["alloy"], 0.004)
    groove([(0, 0.1), (0, 1.55)], m["glow"], 0.016, -0.045)
    for i, z in enumerate((0.45, 0.9, 1.3)):
        glyph(0, z, 0.1, 31 + i, m["glow"], -0.042, 0.006)
    # 손잡이막이: 각진 날개(흰빛 합금) + 가운데 결정
    guard = [(-0.42, -0.02), (-0.2, 0.05), (0.2, 0.05), (0.42, -0.02), (0.36, -0.1), (0.12, -0.08), (0, -0.14), (-0.12, -0.08), (-0.36, -0.1)]
    slab(guard, 0.12, m["alloy"], 0.018)
    box(m["crystal"], (0, -0.065, -0.03), (0.08, 0.04, 0.1), (0, 45, 0), 0.006)
    _grip(m, -0.62, -0.12, 0.045)
    lathe([(0, -0.82), (0.06, -0.78), (0.085, -0.7), (0.06, -0.63), (0.03, -0.6), (0, -0.6)], m["alloy"], 6, 0.006)


def greatsword_ash(m):
    """잿불 대검(지금): 옛 합금 판을 갈아 만든 외날 큰칼 — 등은 두껍고 곧음, 날은 흰빛, 등에 잿불 홈, 천 감은 긴 손잡이."""
    blade = [(-0.12, 0.0), (0.17, 0.0), (0.2, 0.6), (0.19, 1.3), (0.12, 1.75), (-0.12, 1.95), (-0.13, 1.2)]
    slab(blade, 0.05, m["slate"], 0.01, ridge=0.006)
    edge = [(0.16, 0.0), (0.2, 0.0), (0.225, 0.6), (0.215, 1.3), (0.13, 1.78), (-0.12, 1.97), (-0.1, 1.9), (0.11, 1.73), (0.18, 1.3), (0.185, 0.6)]
    slab(edge, 0.026, m["alloy"], 0.004)
    groove([(-0.08, 0.15), (-0.08, 1.4), (-0.05, 1.6)], m["glow"], 0.018, -0.04)
    # 날 뿌리: 다시 쓴 판 두 장을 겹친 자국(깎은 덧판)
    slab([(-0.14, 0.0), (0.18, 0.0), (0.18, 0.28), (-0.14, 0.34)], 0.08, m["dull"], 0.012)
    slab([(-0.3, -0.02), (0.3, -0.02), (0.26, -0.1), (-0.26, -0.1)], 0.1, m["black"], 0.015)
    _grip(m, -0.78, -0.1, 0.042)
    lathe([(0, -0.9), (0.07, -0.86), (0.07, -0.8), (0.04, -0.78), (0, -0.78)], m["dull"], 6, 0.006)


def greatsword_twin(m):
    """두 갈래 대검(고대): 날이 두 줄로 갈라지고 사이에 빛 줄기가 떠 있음."""
    for sx in (-1, 1):
        tine = [(sx * 0.04, 0.0), (sx * 0.17, 0.0), (sx * 0.16, 1.5), (sx * 0.06, 1.92), (sx * 0.035, 1.6)]
        if sx < 0:
            tine = list(reversed(tine))
        slab(tine, 0.055, m["black"], 0.01, ridge=0.006)
        groove([(sx * 0.11, 0.1), (sx * 0.105, 1.45)], m["alloy"], 0.01, -0.04)
    box(m["glow"], (0, 0, 0.95), (0.03, 0.02, 1.8), chamfer=0)
    guard = [(-0.3, 0.0), (0.3, 0.0), (0.24, -0.1), (0.08, -0.14), (-0.08, -0.14), (-0.24, -0.1)]
    slab(guard, 0.14, m["alloy"], 0.02)
    lathe([(0, -0.02), (0.07, 0.0), (0.07, 0.06), (0, 0.08)], m["crystal"], 6, 0.004, loc=(0, -0.08, -0.06), rot=(90, 0, 0))
    _grip(m, -0.6, -0.14, 0.044, wrap=False)
    for z in (-0.5, -0.38, -0.26):
        lathe([(0.05, z - 0.015), (0.05, z + 0.015)], m["alloy"], 8, 0.0)
    lathe([(0, -0.78), (0.05, -0.74), (0.1, -0.68), (0.05, -0.6), (0, -0.6)], m["black"], 4, 0.008)


def bow_alloy(m):
    """흰빛 합금 굽은 활(고대): 검은 팔 + 흰빛 끝 + 손잡이 빛 결정 + 빛 시위."""
    def limb(sx):
        pts = []
        for i in range(13):
            t = i / 12
            z = 0.12 + t * 1.0
            x = 0.12 - 0.42 * math.sin(t * math.pi * 0.62) + 0.22 * max(0, t - 0.8) ** 1.5 * 8
            pts.append((x, z))
        outer = [(x, sx * z) for x, z in pts]
        inner = [(x - 0.07 * (1 - i / 12) - 0.02, sx * z) for i, (x, z) in enumerate(pts)]
        poly = outer + list(reversed(inner))
        if sx < 0:
            poly = list(reversed(poly))
        slab(poly, 0.06, m["black"], 0.01)
        tip = pts[-1]
        slab([(tip[0] - 0.02, sx * (tip[1] - 0.06)), (tip[0] + 0.07, sx * (tip[1] + 0.02)), (tip[0] + 0.02, sx * (tip[1] + 0.12))], 0.05, m["alloy"], 0.006)
        groove([(x - 0.035, sx * z) for x, z in pts[1:-2]], m["glow"], 0.009, -0.035)
        return tip
    t1 = limb(1)
    t2 = limb(-1)
    box(m["black"], (0.1, 0, 0), (0.12, 0.09, 0.3), chamfer=0.02)
    box(m["crystal"], (0.04, -0.05, 0), (0.05, 0.05, 0.12), (0, 45, 0), 0.005)
    tube([(t1[0] + 0.03, 0, t1[1] + 0.04), (t2[0] + 0.03, 0, -t2[1] - 0.04)], 0.006, m["glow"])


def bow_survivor(m):
    """생존자 활(지금): 검은 결 나무 대신 옛 합금 갈비 두 장 겹침 + 천 손잡이 + 잿불 끝 + 흰 시위."""
    def limb(sx):
        pts = []
        for i in range(11):
            t = i / 10
            pts.append((0.1 - 0.34 * math.sin(t * math.pi * 0.55), 0.14 + t * 0.95))
        outer = [(x, sx * z) for x, z in pts]
        inner = [(x - 0.055 * (1 - i / 10) - 0.018, sx * z) for i, (x, z) in enumerate(pts)]
        poly = outer + list(reversed(inner))
        if sx < 0:
            poly = list(reversed(poly))
        slab(poly, 0.05, m["slate"], 0.008)
        slab([(x + 0.012, z) for x, z in poly], 0.025, m["dull"], 0.004)
        return pts[-1]
    t1 = limb(1)
    t2 = limb(-1)
    _grip_h = lathe([(0, -0.17), (0.06, -0.17), (0.06, 0.17), (0, 0.17)], m["cloth2"], 8, 0.0, loc=(0.08, 0, 0))
    for sx in (1, -1):
        tip = t1 if sx > 0 else t2
        box(m["glow"], (tip[0] + 0.01, -0.02, sx * (tip[1] - 0.03)), (0.04, 0.03, 0.05), chamfer=0.004)
    tube([(t1[0] + 0.02, 0, t1[1]), (t2[0] + 0.02, 0, -t2[1])], 0.005, m["alloy"])


def staff_crystal(m):
    """결정 지팡이(고대): 깎은 여섯모 자루 + 위 열린 고리 안에 뜬 결정."""
    lathe([(0, -1.5), (0.05, -1.48), (0.045, 0.6), (0.07, 0.68), (0, 0.7)], m["black"], 6, 0.006)
    for z in (-1.0, -0.2, 0.45):
        lathe([(0.062, z - 0.03), (0.062, z + 0.03)], m["alloy"], 6, 0.004)
    # 위: 두 갈래 흰빛 날개가 결정을 감쌈
    for sx in (-1, 1):
        claw = [(sx * 0.03, 0.62), (sx * 0.2, 0.75), (sx * 0.27, 1.05), (sx * 0.16, 1.32), (sx * 0.14, 1.12), (sx * 0.15, 0.85), (sx * 0.02, 0.72)]
        if sx < 0:
            claw = list(reversed(claw))
        slab(claw, 0.06, m["alloy"], 0.01)
    lathe([(0, 0.82), (0.1, 0.95), (0.1, 1.08), (0, 1.25)], m["crystal"], 6, 0.004)
    glyph(0, 0.1, 0.09, 71, m["glow"], -0.052, 0.006)


def staff_lamp(m):
    """등불 지팡이(점등사, 지금): 끝에 매단 룬 등 — 흰빛 합금 갓 + 빛 심지."""
    lathe([(0, -1.5), (0.045, -1.48), (0.04, 0.8), (0, 0.82)], m["slate"], 6, 0.005)
    tube([(0.0, 0, 0.78), (0.18, 0, 1.0), (0.42, 0, 1.06), (0.5, 0, 0.98)], 0.022, m["dull"])
    lathe([(0.0, 0.5), (0.07, 0.52), (0.14, 0.64), (0.14, 0.82), (0.1, 0.9), (0.04, 0.95), (0, 0.97)], m["alloy"], 6, 0.006, loc=(0.5, 0, 0.0), scale=(1, 1, 1))
    lathe([(0, 0.55), (0.09, 0.62), (0.09, 0.82), (0, 0.88)], m["crystal"], 6, 0.0, loc=(0.5, 0, 0))
    tube([(0.5, 0, 0.97), (0.5, 0, 0.98)], 0.03, m["dull"])
    _grip(m, -0.45, 0.05, 0.05)


# ------------------------------------------------------------------ 투구

def helm_closed(m):
    """닫힌 투구(고대): 이음매 없는 매끈한 머리 + 앞으로 흐르는 얼굴판에 V자 빛 틈 하나 + 뒤로 젖힌 날개 둘."""
    lathe([(0.0, 0.6), (0.2, 0.57), (0.34, 0.44), (0.41, 0.22), (0.42, -0.05), (0.36, -0.3), (0.26, -0.44), (0.0, -0.46)], m["black"], 14, 0.012, scale=(0.9, 1.05, 1.0), smooth=True)
    # 얼굴판: 위가 넓고 턱으로 모이는 곡판(세로로 접힌 두 면)
    face = [(-0.34, 0.3), (0.34, 0.3), (0.3, -0.1), (0.12, -0.42), (0.0, -0.5), (-0.12, -0.42), (-0.3, -0.1)]
    slab(face, 0.1, m["black"], 0.012, ridge=0.04, loc=(0, -0.34, 0))
    groove([(-0.27, 0.12), (0.0, 0.02), (0.27, 0.12)], m["glow"], 0.022, -0.47)
    groove([(0.0, -0.08), (0.0, -0.4)], m["alloy"], 0.012, -0.46)
    # 흰빛 합금 이마 테(얼굴판 위 가장자리)
    slab([(-0.36, 0.34), (0.36, 0.34), (0.34, 0.28), (-0.34, 0.28)], 0.12, m["alloy"], 0.006, loc=(0, -0.34, 0))
    for sx in (-1, 1):
        wing = [(0.0, 0.0), (0.1, 0.08), (0.5, 0.28), (0.62, 0.36), (0.42, 0.14), (0.12, -0.06)]
        slab([(sx * x, z) for x, z in (wing if sx > 0 else list(reversed(wing)))], 0.03, m["alloy"], 0.006, loc=(sx * 0.32, 0.05, 0.12), rot=(0, 0, sx * -55))


def helm_hood(m):
    """두건과 흰빛 가면(지금): 천 두건 안에 옛 합금 얼굴 가면, 가면에 룬 한 줄."""
    lathe([(0.0, 0.66), (0.26, 0.6), (0.44, 0.38), (0.5, 0.05), (0.52, -0.3), (0.58, -0.55), (0.0, -0.58)], m["cloth"], 14, 0.0, smooth=True, sub=1, scale=(0.95, 1.0, 1.0))
    # 두건 앞을 열어 둔 것처럼 어두운 안쪽
    lathe([(0.0, 0.3), (0.26, 0.24), (0.32, 0.0), (0.3, -0.3), (0.0, -0.36)], m["black"], 12, 0.0, smooth=True, loc=(0, -0.3, 0), scale=(1.0, 0.45, 1.0))
    mask = [(-0.24, 0.18), (0.24, 0.18), (0.22, -0.12), (0.1, -0.32), (0.0, -0.35), (-0.1, -0.32), (-0.22, -0.12)]
    slab(mask, 0.05, m["alloy"], 0.012, loc=(0, -0.52, 0))
    for sx in (-1, 1):
        slab([(sx * 0.06, 0.05), (sx * 0.19, 0.08), (sx * 0.17, 0.0), (sx * 0.07, -0.01)], 0.07, m["black"], 0.0, loc=(0, -0.53, 0))
    groove([(0, 0.16), (0, -0.3)], m["glow"], 0.012, -0.56)


def helm_crest(m):
    """볏 반투구(고대): 이마·뺨을 덮는 흰빛 테 + 뒤로 뻗은 검은 볏 셋, 얼굴은 트임."""
    lathe([(0.0, 0.5), (0.2, 0.47), (0.34, 0.34), (0.4, 0.12), (0.41, -0.08), (0.0, -0.08)], m["black"], 10, 0.016, scale=(0.92, 1.05, 1.0))
    for sx in (-1, 1):
        cheek = [(sx * 0.28, 0.06), (sx * 0.4, 0.08), (sx * 0.42, -0.32), (sx * 0.3, -0.42), (sx * 0.26, -0.2)]
        if sx < 0:
            cheek = list(reversed(cheek))
        slab(cheek, 0.12, m["alloy"], 0.012, loc=(0, -0.14, 0))
    lathe([(0.42, 0.02), (0.43, 0.1), (0.4, 0.14)], m["alloy"], 10, 0.0, scale=(0.93, 1.06, 1.0))
    for i, zx in enumerate((-0.18, 0.0, 0.18)):
        fin = [(0, 0.38), (0.12, 0.62 - abs(zx) * 0.5), (0.55, 0.5 - abs(zx)), (0.4, 0.35)]
        slab(fin, 0.035, m["black"], 0.006, loc=(zx, 0.05, 0), rot=(0, 0, 90))
    box(m["crystal"], (0, -0.39, 0.22), (0.06, 0.04, 0.09), (0, 45, 0), 0.005)


# ------------------------------------------------------------------ 갑옷

def _torso(m, mat, depth=0.42, seg=8):
    """몸통 앞판: 넓은 가슴 → 좁은 허리(깎은 면)."""
    prof = [(0.0, 0.72), (0.38, 0.7), (0.52, 0.5), (0.5, 0.15), (0.4, -0.25), (0.42, -0.55), (0.0, -0.6)]
    return lathe(prof, mat, seg, 0.02, scale=(1.0, depth, 1.0))


def armor_cuirass(m):
    """빛 심장 흉갑(고대): 깎은 가슴판 + 어깨 겹판 + 가운데 빛 핵 + 가슴에서 갈라지는 빛 홈."""
    _torso(m, m["black"])
    for sx in (-1, 1):
        for k in range(3):
            z = 0.64 - k * 0.1
            lathe([(0.0, 0.1), (0.2, 0.08), (0.26, -0.02), (0.0, -0.06)], m["alloy" if k == 0 else "black"], 8, 0.008,
                  loc=(sx * (0.5 + k * 0.05), 0, z), rot=(0, sx * (35 + k * 12), 0), scale=(1.0, 1.1, 1.0))
    collar = [(-0.3, 0.72), (0.3, 0.72), (0.2, 0.56), (0.0, 0.5), (-0.2, 0.56)]
    slab(collar, 0.06, m["alloy"], 0.01, loc=(0, -0.32, 0.02))
    box(m["crystal"], (0, -0.43, 0.22), (0.14, 0.06, 0.18), (0, 45, 0), 0.008)
    for sx in (-1, 1):
        groove([(sx * 0.07, 0.2), (sx * 0.28, 0.3), (sx * 0.38, 0.1)], m["glow"], 0.012, -0.42)
        groove([(sx * 0.06, 0.12), (sx * 0.14, -0.3)], m["glow"], 0.012, -0.4)
    for k in range(3):   # 배 겹판
        z = -0.28 - k * 0.11
        slab([(-0.34 + k * 0.02, z), (0.34 - k * 0.02, z), (0.32 - k * 0.02, z - 0.09), (-0.32 + k * 0.02, z - 0.09)], 0.05, m["alloy" if k == 1 else "black"], 0.01, loc=(0, -0.34, 0))


def armor_mantle(m):
    """겹 망토 외투(지금): 잿물 천을 겹쳐 입고 어깨·목에 옛 합금 판을 덧댐."""
    lathe([(0.0, 0.7), (0.32, 0.66), (0.56, 0.45), (0.6, 0.0), (0.62, -0.5), (0.7, -0.78), (0.0, -0.8)], m["cloth"], 16, 0.0, smooth=True, sub=1, scale=(1, 0.5, 1))
    lathe([(0.0, 0.66), (0.3, 0.62), (0.62, 0.36), (0.66, 0.1), (0.0, 0.1)], m["cloth2"], 16, 0.0, smooth=True, sub=1, scale=(1.05, 0.55, 1), loc=(0, -0.02, 0))
    for sx in (-1, 1):
        slab([(0.0, 0.1), (0.24, 0.12), (0.3, -0.06), (0.04, -0.1)], 0.06, m["dull"], 0.012, loc=(sx * 0.42, -0.25, 0.52), rot=(0, sx * 25, 0))
    slab([(-0.22, 0.74), (0.22, 0.74), (0.16, 0.6), (-0.16, 0.6)], 0.08, m["alloy"], 0.01, loc=(0, -0.2, 0))
    tube([(-0.02, -0.34, 0.6), (-0.04, -0.34, 0.1), (0.0, -0.34, -0.4)], 0.012, m["glow"])
    lathe([(0.0, -0.03), (0.05, -0.02), (0.06, 0.02), (0, 0.04)], m["alloy"], 6, 0.004, loc=(0, -0.34, 0.55), rot=(90, 0, 0))


def armor_vest(m):
    """가벼운 덧판 조끼(길잡이 계열): 천 바탕에 깎은 판 다섯 + 비스듬한 띠(천)."""
    _torso(m, m["cloth2"], 0.38, 12)
    plates = [((-0.22, 0.42), 0.26, 0.24), ((0.22, 0.42), 0.26, 0.24), ((-0.18, 0.12), 0.22, 0.22), ((0.18, 0.12), 0.22, 0.22), ((0, -0.2), 0.44, 0.18)]
    for i, ((x, z), w, h) in enumerate(plates):
        slab([(x - w / 2, z + h / 2), (x + w / 2, z + h / 2), (x + w / 2 - 0.03, z - h / 2), (x - w / 2 + 0.03, z - h / 2)], 0.04, m["black" if i < 4 else "alloy"], 0.01, loc=(0, -0.39, 0))
    tube([(-0.45, -0.42, 0.62), (0.0, -0.44, 0.15), (0.42, -0.42, -0.35)], 0.03, m["cloth"])
    groove([(-0.3, 0.42), (-0.14, 0.42)], m["glow"], 0.01, -0.42)
    groove([(0.14, 0.42), (0.3, 0.42)], m["glow"], 0.01, -0.42)


# ------------------------------------------------------------------ 장갑

def _hand(m, plate_mat, finger_mat, knuckle_mat):
    box(plate_mat, (0, 0, 0.18), (0.44, 0.2, 0.36), chamfer=0.03, taper=0.92)
    for i, x in enumerate((-0.15, -0.05, 0.05, 0.15)):
        L = (0.26, 0.32, 0.3, 0.24)[i]
        for k in range(3):   # 마디 셋, 조금씩 굽힘
            seg = L / 3
            z = 0.38 + seg * k + seg / 2
            box(finger_mat, (x, -0.02 - k * 0.025, z), (0.085, 0.1, seg * 0.95), rot=(-10 * k, 0, 0), chamfer=0.012, taper=0.9)
        box(knuckle_mat, (x, -0.1, 0.37), (0.09, 0.04, 0.06), chamfer=0.01)
    for k in range(2):
        box(finger_mat, (0.25 + k * 0.06, -0.05, 0.12 + k * 0.1), (0.09, 0.1, 0.13), rot=(0, -35, 0), chamfer=0.012)


def gloves_gauntlet(m):
    """깎은 판 건틀릿(고대): 손등 판 + 손가락 마디 판 + 팔목 깔때기 + 팔목 빛 홈."""
    _hand(m, m["black"], m["black"], m["alloy"])
    lathe([(0.2, -0.5), (0.26, -0.48), (0.25, -0.05), (0.2, 0.02), (0.0, 0.02)], m["black"], 8, 0.014, scale=(1.05, 0.62, 1))
    lathe([(0.265, -0.3), (0.27, -0.22), (0.25, -0.2)], m["alloy"], 8, 0.0, scale=(1.05, 0.62, 1))
    groove([(-0.18, -0.4), (0.18, -0.4)], m["glow"], 0.012, -0.17)
    glyph(0, 0.18, 0.08, 52, m["glow"], -0.105, 0.006)


def gloves_wrapped(m):
    """감은 천 장갑(지금): 천 손에 옛 합금 손등 판 하나."""
    _hand(m, m["cloth2"], m["cloth"], m["cloth"])
    lathe([(0.18, -0.45), (0.22, -0.43), (0.22, 0.0), (0.0, 0.02)], m["cloth2"], 12, 0.0, smooth=True, scale=(1.05, 0.62, 1))
    for z in (-0.35, -0.25, -0.15):
        tube([(-0.23, -0.12, z), (0.0, -0.15, z + 0.04), (0.23, -0.12, z)], 0.014, m["cloth"])
    slab([(-0.16, 0.3), (0.16, 0.3), (0.14, 0.05), (-0.14, 0.05)], 0.04, m["dull"], 0.008, loc=(0, -0.12, 0))
    box(m["glow"], (0, -0.145, 0.18), (0.16, 0.01, 0.012), chamfer=0)


def gloves_bracer(m):
    """빛 팔찌 토시(고대): 손가락 없는 장갑 + 긴 팔뚝 판, 판에 룬 셋."""
    box(m["cloth2"], (0, 0, 0.16), (0.42, 0.18, 0.3), chamfer=0.03, taper=0.9)
    for i, x in enumerate((-0.15, -0.05, 0.05, 0.15)):
        box(m["cloth2"], (x, -0.01, 0.36), (0.085, 0.1, 0.1), chamfer=0.012)
    lathe([(0.2, -0.7), (0.25, -0.68), (0.24, 0.0), (0.2, 0.04), (0.0, 0.04)], m["black"], 8, 0.014, scale=(1.05, 0.62, 1))
    for z in (-0.6, -0.08):
        lathe([(0.255, z - 0.03), (0.26, z + 0.03)], m["alloy"], 8, 0.0, scale=(1.05, 0.62, 1))
    for i, z in enumerate((-0.47, -0.33, -0.19)):
        glyph(0, z, 0.06, 90 + i, m["glow"], -0.165, 0.006)


# ------------------------------------------------------------------ 신발

def _boot(m, shin_mat, foot_mat, cuff_mat, h=0.9, plate=True):
    lathe([(0.17, -0.25), (0.2, 0.0), (0.21, h * 0.55), (0.24, h * 0.75), (0.0, h * 0.75)], shin_mat, 8, 0.014, scale=(1.0, 0.9, 1.0))
    foot = [(-0.2, -0.25), (0.22, -0.25), (0.26, -0.45), (0.62, -0.48), (0.68, -0.56), (0.62, -0.62), (-0.24, -0.62), (-0.24, -0.4)]
    slab(foot, 0.32, foot_mat, 0.03, rot=(0, 0, 0))
    slab([(-0.25, -0.6), (0.66, -0.6), (0.64, -0.67), (-0.25, -0.67)], 0.34, m["black"], 0.01)
    if plate:
        slab([(0.1, -0.3), (0.3, -0.42), (0.56, -0.45), (0.58, -0.52), (0.2, -0.5)], 0.22, cuff_mat, 0.012, loc=(0, -0.0, 0))
    lathe([(0.25, h * 0.6), (0.26, h * 0.68), (0.23, h * 0.72)], cuff_mat, 8, 0.0, scale=(1.0, 0.9, 1.0))


def boots_greaves(m):
    """정강이 판 장화(고대): 무릎 판 + 정강이 등줄 빛."""
    _boot(m, m["black"], m["black"], m["alloy"])
    slab([(-0.12, 0.72), (0.12, 0.72), (0.14, 0.5), (0.0, 0.42), (-0.14, 0.5)], 0.08, m["alloy"], 0.012, loc=(0, -0.2, 0.08))
    groove([(0.0, 0.42), (0.0, -0.18)], m["glow"], 0.014, -0.2)


def boots_wrapped(m):
    """감은 천 신(지금): 천으로 감은 정강이 + 합금 발등 덧판."""
    _boot(m, m["cloth2"], m["cloth"], m["dull"], 0.8, plate=True)
    for k in range(6):
        z = -0.15 + k * 0.1
        tube([(-0.21, -0.02, z), (0.0, -0.21, z + 0.05), (0.21, -0.02, z)], 0.016, m["cloth"])
    box(m["glow"], (0.4, -0.12, -0.47), (0.12, 0.01, 0.012), chamfer=0)


def boots_light(m):
    """가벼운 장화(길잡이 계열): 짧은 목 + 옆 흰빛 날개."""
    _boot(m, m["slate"], m["slate"], m["alloy"], 0.6, plate=False)
    for sx in (1,):
        slab([(-0.05, 0.3), (-0.3, 0.42), (-0.28, 0.3), (-0.06, 0.12)], 0.04, m["alloy"], 0.006, loc=(0, -0.2, 0))
    groove([(-0.18, -0.5), (0.5, -0.52)], m["glow"], 0.01, -0.17)


# ------------------------------------------------------------------ 목걸이·반지

def _chain(m, r=0.5, z=0.3, n=26):
    for i in range(n):
        a = math.pi * (0.1 + 0.8 * i / (n - 1))
        x = math.cos(a) * r
        zz = z + math.sin(a) * r * 0.75
        lathe([(0.03, -0.006), (0.03, 0.006)], m["alloy"], 6, 0.0, loc=(x, 0, zz), rot=(90 if i % 2 else 0, 0, math.degrees(a)), scale=(1, 0.6, 1))


def amulet_stone(m):
    """룬 돌 목걸이(고대): 마름모 검은 돌 + 흰빛 테 + 가운데 빛 결정."""
    _chain(m, 0.48, 0.2)
    slab([(0, 0.32), (0.26, 0.0), (0, -0.48), (-0.26, 0.0)], 0.1, m["black"], 0.02, loc=(0, 0, -0.1))
    slab([(0, 0.38), (0.31, 0.0), (0, -0.55), (-0.31, 0.0), (-0.27, 0.0), (0, -0.48), (0.27, 0.0), (0, 0.32), (-0.27, 0.0), (-0.31, 0.0)], 0.06, m["alloy"], 0.006, loc=(0, 0, -0.1))
    box(m["crystal"], (0, -0.06, -0.12), (0.1, 0.05, 0.16), (0, 45, 0), 0.006)
    glyph(0, -0.34, 0.06, 13, m["glow"], -0.055, 0.005)


def amulet_vial(m):
    """빛 병 목걸이(지금): 옛 합금 갓을 씌운 작은 빛 병."""
    _chain(m, 0.42, 0.25)
    lathe([(0, -0.5), (0.12, -0.45), (0.16, -0.25), (0.14, -0.05), (0.07, 0.02), (0, 0.03)], m["crystal"], 8, 0.0, smooth=True)
    lathe([(0.0, 0.0), (0.09, 0.0), (0.11, 0.08), (0.06, 0.16), (0.0, 0.18)], m["dull"], 6, 0.006)
    for a in (0, 120, 240):
        x, y = math.cos(math.radians(a)) * 0.165, math.sin(math.radians(a)) * 0.165
        tube([(x * 0.6, y * 0.6, 0.0), (x, y, -0.2), (x * 0.8, y * 0.8, -0.45)], 0.01, m["dull"])


def amulet_disc(m):
    """새김 원판(고대): 흰빛 고리 안 검은 원판에 룬 글자 하나."""
    _chain(m, 0.46, 0.22)
    lathe([(0.0, -0.03), (0.3, -0.03), (0.3, 0.03), (0.0, 0.03)], m["black"], 12, 0.01, loc=(0, 0, -0.18), rot=(90, 0, 0))
    lathe([(0.3, -0.035), (0.34, -0.02), (0.34, 0.02), (0.3, 0.035)], m["alloy"], 12, 0.0, loc=(0, 0, -0.18), rot=(90, 0, 0))
    glyph(0, -0.18, 0.2, 7, m["glow"], -0.04, 0.012)


def ring_gem(m):
    """빛 알 반지(고대): 흰빛 띠 + 깎은 받침 + 큰 결정."""
    lathe([(0.3, -0.06), (0.36, -0.05), (0.36, 0.05), (0.3, 0.06)], m["alloy"], 16, 0.008, rot=(70, 0, 0), smooth=True)
    box(m["black"], (0, -0.08, 0.32), (0.26, 0.2, 0.14), (0, 0, 0), 0.03, 0.7)
    lathe([(0, 0.0), (0.13, 0.03), (0.1, 0.12), (0, 0.18)], m["crystal"], 6, 0.004, loc=(0, -0.08, 0.36))


def ring_groove(m):
    """빛 홈 반지(고대): 깎은 검은 띠에 빛 홈이 돎."""
    lathe([(0.28, -0.1), (0.38, -0.08), (0.4, 0.0), (0.38, 0.08), (0.28, 0.1)], m["black"], 8, 0.01, rot=(68, 0, 0))
    lathe([(0.405, -0.012), (0.405, 0.012)], m["glow"], 32, 0.0, rot=(68, 0, 0), smooth=True)


def ring_twin(m):
    """두 겹 반지(지금): 다시 쓴 합금 띠 둘을 꼬아 맞물림."""
    lathe([(0.3, -0.05), (0.35, -0.04), (0.35, 0.04), (0.3, 0.05)], m["dull"], 12, 0.006, rot=(70, 0, 15), loc=(0, 0, 0.04), smooth=True)
    lathe([(0.3, -0.05), (0.35, -0.04), (0.35, 0.04), (0.3, 0.05)], m["alloy"], 12, 0.006, rot=(70, 0, -15), loc=(0, 0, -0.04), smooth=True)
    box(m["glow"], (0, -0.12, 0.34), (0.08, 0.04, 0.05), (0, 45, 0), 0.004)


# ------------------------------------------------------------------ 목록(이름, 만들기, 계열 빛, 돌림, 화면 넓이)

ITEMS = [
    # 무기는 대각선(왼쪽 아래 → 오른쪽 위)
    ("gs_obsidian", greatsword_obsidian, "frost", (0, -45, 0), 3.1),
    ("gs_ash", greatsword_ash, "ember", (0, -45, 0), 3.1),
    ("gs_twin", greatsword_twin, "storm", (0, -45, 0), 3.0),
    ("bow_alloy", bow_alloy, "frost", (0, -45, 0), 2.9),
    ("bow_survivor", bow_survivor, "ember", (0, -45, 0), 2.7),
    ("staff_crystal", staff_crystal, "shade", (0, -45, 0), 3.2),
    ("staff_lamp", staff_lamp, "ember", (0, -45, 0), 3.2),
    ("helm_closed", helm_closed, "frost", (6, 0, -30), 1.45),
    ("helm_hood", helm_hood, "ember", (6, 0, -25), 1.5),
    ("helm_crest", helm_crest, "storm", (6, 0, -32), 1.55),
    ("armor_cuirass", armor_cuirass, "frost", (4, 0, -22), 1.75),
    ("armor_mantle", armor_mantle, "ember", (4, 0, -20), 1.85),
    ("armor_vest", armor_vest, "storm", (4, 0, -22), 1.7),
    ("gloves_gauntlet", gloves_gauntlet, "frost", (8, -12, -30), 1.6),
    ("gloves_wrapped", gloves_wrapped, "ember", (8, -12, -30), 1.5),
    ("gloves_bracer", gloves_bracer, "shade", (8, -12, -30), 1.7),
    ("boots_greaves", boots_greaves, "frost", (4, 0, -40), 1.75),
    ("boots_wrapped", boots_wrapped, "ember", (4, 0, -40), 1.6),
    ("boots_light", boots_light, "storm", (4, 0, -40), 1.5),
    ("amulet_stone", amulet_stone, "frost", (4, 0, -10), 1.35),
    ("amulet_vial", amulet_vial, "ember", (4, 0, -10), 1.3),
    ("amulet_disc", amulet_disc, "shade", (4, 0, -12), 1.3),
    ("ring_gem", ring_gem, "frost", (6, 0, -20), 1.05),
    ("ring_groove", ring_groove, "storm", (6, 0, -20), 1.0),
    ("ring_twin", ring_twin, "ember", (6, 0, -20), 1.0),
]


def fit_center():
    """물체 전부의 화면 상자 가운데를 0으로 옮김."""
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in bpy.context.scene.objects:
        if o.type in ("MESH", "CURVE"):
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                lo = Vector(map(min, lo, w))
                hi = Vector(map(max, hi, w))
    return (lo + hi) / 2, hi - lo


def bake(name, fn, glow, rot, ortho):
    reset()
    m = M(glow)
    fn(m)
    piv = group(rot)
    c, size = fit_center()
    piv.location = (-c.x, 0, -c.z)
    studio()
    camera(max(size.x, size.z) * 1.1)
    bpy.context.scene.render.filepath = os.path.join(OUTDIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("ok", name)


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    for it in ITEMS:
        if not want or it[0] in want or any(it[0].startswith(w) for w in want):
            bake(*it)
