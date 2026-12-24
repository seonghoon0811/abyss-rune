"""생명의 빛을 담는 물건(옛 붉은 물약병 자리) 굽기 — 블렌더 렌더 + 빛 번짐.
재질 = 이음매 없는 검은 돌 + 흰빛 합금 가는 테 + 따뜻한 흰빛(붉은 액체·유리병·쇠 고리 금지).

  /tmp/bpyenv/bin/python -I game/tools/ui/bake_vessel.py <나올 폴더> [breath shard ring] [--px 512] [--fill 1.0]
  ... bake_vessel.py <assets/ui 폴더> tiles          # 칸 그림 breath_tiles.png(왼쪽 = 빛 없음, 오른쪽 = 가득 — 게임이 찬 만큼 잘라 겹침)
  ... bake_vessel.py <assets/fx 폴더> glb            # 붓는 순간 몸 곁에 뜨는 모델 breath_lamp.glb(half_l half_r light ring)
breath = 숨등(두 쪽 돌 사이에 뜬 빛), shard = 룬 결정 묶음, ring = 거두는 고리.
"""
import math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector
from PIL import Image
from scipy import ndimage as ndi

args = sys.argv[1:]
OUT = args.pop(0)
PX, FILL = 512, 1.0
if "--px" in args:
    i = args.index("--px"); PX = int(args[i + 1]); del args[i:i + 2]
if "--fill" in args:
    i = args.index("--fill"); FILL = float(args[i + 1]); del args[i:i + 2]
KINDS = args or ["breath", "shard", "ring"]
os.makedirs(OUT, exist_ok=True)
WARM = (1.0, 0.86, 0.62)
LIT = True
ORTHO, KEY = 2.75, 1.0


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = PX
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.021, 0.025, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"; cam.data.ortho_scale = ORTHO
    cam.location = (0, -6, 1.5)
    cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam); sc.camera = cam
    for loc, e, col, size in [((-3, -3, 3.2), 330, (1, .88, .72), 1.6), ((3, 2.2, 2.4), 420, (.7, .85, 1), 1.2), ((2.5, -4, -1), 45, (.9, .92, 1), 3)]:
        d = bpy.data.lights.new("a", "AREA"); d.energy = e * KEY; d.color = col; d.size = size
        o = bpy.data.objects.new("a", d); o.location = loc
        o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    return sc


def mat(name, base, metal, rough, bump=0.0, scale=10.0, emit=0.0, core=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    if emit:
        p.inputs["Emission Color"].default_value = (*WARM, 1)
        p.inputs["Emission Strength"].default_value = emit
    if bump:
        tc = nt.nodes.new("ShaderNodeTexCoord"); n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = 9
        b = nt.nodes.new("ShaderNodeBump"); b.inputs["Strength"].default_value = bump; b.inputs["Distance"].default_value = 0.06
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"]); nt.links.new(n.outputs["Fac"], b.inputs["Height"])
        nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
    if core:
        # 빛 덩이: 마주 보는 면은 흰빛 심, 비스듬한 면과 아래쪽은 호박빛 + 속에서 이는 결
        lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.45
        tc = nt.nodes.new("ShaderNodeTexCoord"); n = nt.nodes.new("ShaderNodeTexNoise")
        mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (5, 5, 1.6)
        n.inputs["Detail"].default_value = 5; n.inputs["Distortion"].default_value = 1.5
        nt.links.new(tc.outputs["Object"], mp.inputs[0]); nt.links.new(mp.outputs[0], n.inputs["Vector"])
        a = nt.nodes.new("ShaderNodeMath"); a.operation = "MULTIPLY_ADD"; a.inputs[1].default_value = 2.4; a.inputs[2].default_value = -1.0
        b = nt.nodes.new("ShaderNodeMath"); b.operation = "ADD"
        nt.links.new(n.outputs["Fac"], a.inputs[0]); nt.links.new(a.outputs[0], b.inputs[0]); nt.links.new(lw.outputs["Facing"], b.inputs[1])
        r = nt.nodes.new("ShaderNodeValToRGB"); e = r.color_ramp.elements
        e[0].position = .12; e[0].color = (1.0, .9, .7, 1); e[1].position = .95; e[1].color = (.42, .13, .025, 1)
        q = e.new(.5); q.color = (.95, .56, .22, 1)
        nt.links.new(b.outputs[0], r.inputs[0]); nt.links.new(r.outputs[0], p.inputs["Emission Color"])
        p.inputs["Base Color"].default_value = (.05, .03, .01, 1)
    return m


def obj(bm, m, bevel=0.0, smooth=False):
    me = bpy.data.meshes.new("m"); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("o", me); me.materials.append(m)
    bpy.context.scene.collection.objects.link(o)
    if bevel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 3; b.limit_method = "ANGLE"; b.angle_limit = 0.5
    if smooth:
        for f in me.polygons: f.use_smooth = True
    return o


def band(inner, outer, y0, y1, m, bevel=0.03):
    """안쪽·바깥쪽 xz 점이 짝을 이루는 굽은 토막."""
    bm = bmesh.new()
    V = [[bm.verts.new((x, y, z)) for x, z in line] for y in (y0, y1) for line in (inner, outer)]
    fi, fo, bi, bo = V
    n = len(inner)
    for i in range(n - 1):
        for a, b in ((fi, fo), (bo, bi), (fo, bo), (bi, fi)):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bm.faces.new((fi[0], fo[0], bo[0], bi[0])); bm.faces.new((fi[-1], fo[-1], bo[-1], bi[-1]))
    return obj(bm, m, bevel)


def resample(pts, n):
    pts = np.array(pts, float); d = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
    t = np.linspace(0, d[-1], n)
    return list(zip(np.interp(t, d, pts[:, 0]), np.interp(t, d, pts[:, 1])))


def tube(pts, r, m, closed=False):
    c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 3
    s = c.splines.new("POLY"); s.points.add(len(pts) - 1); s.use_cyclic_u = closed
    for q, p in zip(s.points, pts): q.co = (*p, 1)
    o = bpy.data.objects.new("c", c); c.materials.append(m); bpy.context.scene.collection.objects.link(o)
    return o


def spindle(h, r, m, sides=6, z=0.0, waist=0.12, rot=0.3):
    """양끝이 뾰족한 결정/빛 덩이. waist = 가장 굵은 자리 높이(가운데에서 위로)."""
    bm = bmesh.new()
    rings = [(-0.5, 0.0), (-0.12 + waist * 0, r), (waist, r * 0.94), (0.5, 0.0)]
    bot = bm.verts.new((0, 0, z - h / 2)); top = bm.verts.new((0, 0, z + h / 2)); loops = []
    for t, rr in rings[1:3]:
        loops.append([bm.verts.new((rr * math.cos(rot + k * math.tau / sides), rr * math.sin(rot + k * math.tau / sides), z + t * h)) for k in range(sides)])
    for k in range(sides):
        j = (k + 1) % sides
        bm.faces.new((bot, loops[0][j], loops[0][k])); bm.faces.new((loops[0][k], loops[0][j], loops[1][j], loops[1][k])); bm.faces.new((loops[1][k], loops[1][j], top))
    return obj(bm, m, 0.012)


def mats():
    return (mat("stone", (.034, .034, .037), .45, .4, .4, 7), mat("alloy", (.8, .77, .7), 1, .24, .08, 30),
            mat("light", (1, .9, .7), 0, .3, emit=2.1, core=True), mat("groove", (1, .9, .7), 0, .3, emit=2.4),
            mat("dead", (.03, .03, .032), .3, .22, .25, 9))


def breath():
    st, al, li, gr, de = mats()
    if not LIT: gr = de
    halves = {}
    for s in (-1, 1):
        n0 = set(bpy.data.objects)
        # 바깥은 각지고 안쪽은 휜 돌 반쪽. 왼쪽이 조금 높고 오른쪽 아래가 깨져 있다.
        inner = [(s * (0.30 + 0.30 * math.cos(a) ** 0.8), 0.98 * math.sin(a)) for a in np.linspace(-1.36, 1.36, 15)]
        outer = [(0.42, 1.16), (0.74, .84), (.93, .34), (.93, -.3), (.72, -.82), (.38, -1.16)]
        if s > 0: outer = [(0.40, 1.1), (0.72, .8), (.93, .34), (.93, -.2), (.80, -.42), (.84, -.55), (.66, -.86), (.36, -1.12)]
        outer = [(s * x, z) for x, z in resample(outer, len(inner))][::-1]
        dz = 0.05 * -s
        o = band(inner, outer, -.23, .23, st, .045); o.location.z = dz
        e = [(x + s * .035, -.245, z * .96 + dz) for x, z in inner]
        tube(e, .017, al)
        # 룬 홈: 바깥 면을 따라 꺾이는 가는 빛 길
        g = [(.60, .70), (.78, .32), (.78, .02), (.68, -.10)]
        tube([(s * x, -.238, z + dz) for x, z in g], .012 if ORTHO > 2.5 else .02, gr)
        tube([(s * .74, -.238, -.30 + dz), (s * .64, -.238, -.58 + dz)], .012 if ORTHO > 2.5 else .02, gr)
        halves["half_l" if s < 0 else "half_r"] = [o for o in bpy.data.objects if o not in n0]
    h = 1.72 * max(FILL, .12) ** .6
    if LIT:
        halves["light"] = [spindle(h, (.235 if ORTHO > 2.5 else .3) * (0.45 + .55 * FILL), li, 6, z=-.86 + h / 2 + (1 - FILL) * .08)]
    # 빛을 묶는 기운 합금 고리(가늘게, 앞뒤로 빛을 돈다)
    ring = [Euler((math.radians(16), math.radians(-14), 0)).to_matrix() @ Vector((.43 * math.cos(a), .43 * math.sin(a), 0)) for a in np.linspace(0, math.tau, 65)[:-1]]
    halves["ring"] = [tube([(p.x, p.y, p.z - .02) for p in ring], .02, al, True)]
    return halves


def shard():
    st, al, li, gr, de = mats()
    ang = np.linspace(0, math.tau, 9)[:-1] + math.pi / 8
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=.98, radius2=.86, depth=.26, matrix=Matrix.Translation((0, 0, -.86)))
    obj(bm, st, .03)
    tube([(.80 * math.cos(a), .80 * math.sin(a), -.725) for a in ang], .016, al, True)
    spec = [(0, -.12, 1.75, .25, 0, 0), (-.46, .02, 1.3, .2, -17, 5), (.46, .0, 1.38, .2, 16, 4), (-.22, .34, 1.45, .17, -8, -8), (.27, .36, 1.2, .17, 9, -8), (.68, -.25, .7, .13, 32, 12)]
    lit = round(FILL * 5)
    for i, (x, y, h, r, ry, rx) in enumerate(spec):
        o = spindle(h, r, li if i < min(lit, 3) else de, 6, z=h / 2 - .2, rot=i, waist=.2)
        o.location = (x, y, -.75); o.rotation_euler = (math.radians(rx), math.radians(ry), 0)


def ring():
    st, al, li, gr, de = mats()
    # 네모 단면의 끊긴 돌 고리 세 토막, 틈으로 빛이 빨려 든다
    for a0, a1 in [(100, 205), (222, 318), (335, 400)]:
        n = 14; aa = [math.radians(a0 + (a1 - a0) * k / n) for k in range(n + 1)]
        band([(.72 * math.cos(a), .72 * math.sin(a)) for a in aa], [(1.08 * math.cos(a), 1.08 * math.sin(a)) for a in aa], -.17, .17, st, .035)
        tube([(.75 * math.cos(a), -.185, .75 * math.sin(a)) for a in aa], .016, al)
        tube([(.92 * math.cos(a), -.178, .92 * math.sin(a)) for a in aa[3:-3]], .013, gr)
    random.seed(4)
    # 감겨 드는 빛 줄기
    for k in range(5):
        a = k * math.tau / 5 + .5; pts = []
        for t in np.linspace(0, 1, 26):
            r = .66 * (1 - t) + .1; q = a + t * 2.3
            pts.append((r * math.cos(q), -.02 + .05 * math.sin(q * 2), r * math.sin(q)))
        o = tube(pts, .022, li)
        for i, p in enumerate(o.data.splines[0].points): p.radius = .25 + 1.5 * i / 25
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=.17 * (.5 + .5 * FILL)); obj(bm, li, smooth=True)


def bloom(path):
    """밝은 자리의 빛을 둘레로 번지게(투명 바탕 위로도)."""
    im = np.asarray(Image.open(path), np.float32) / 255
    rgb, a = im[..., :3] * im[..., 3:], im[..., 3]
    lum = np.clip(rgb.min(2) * 1.0 - .55, 0, 1) * 2.2
    k = PX / 512
    g = sum(ndi.gaussian_filter(lum, s * k) * w for s, w in ((5, .5), (16, .55), (44, .8)))
    glow = g[..., None] * np.array([1.0, .74, .42])
    out = 1 - (1 - np.clip(rgb, 0, 1)) * (1 - np.clip(glow, 0, 1))
    al = np.maximum(a, np.clip(glow.max(2) * 1.05, 0, 1))
    y, x = np.mgrid[0:PX, 0:PX] / PX - .5
    al *= np.clip((.5 - np.maximum(abs(x), abs(y))) * 14, 0, 1)   # 네모 가장자리에서 빛이 잘리지 않게
    c = np.where(al[..., None] > 1e-3, out / np.maximum(al[..., None], 1e-3), 0)
    Image.fromarray((np.clip(np.dstack([c, al]), 0, 1) * 255).astype(np.uint8)).save(path)


def render(path):
    sc = bpy.context.scene; sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bloom(path)


def tiles():
    """칸 그림: 그을린 돌 바탕 위 숨등. 빛 없음/가득 두 장이 똑같은 자리라 게임이 아래에서부터 찬 만큼만 겹친다."""
    global LIT, ORTHO, KEY
    ORTHO, KEY = 2.4, 1.9
    n = PX; y, x = np.mgrid[0:n, 0:n] / n - .5; rr = np.hypot(x, y) * 2
    rng = np.random.default_rng(7)
    grain = sum(ndi.zoom(rng.random((k, k)), n / k, order=1)[:n, :n] * w for k, w in ((8, .5), (32, .3), (64, .2)))
    out = Image.new("RGBA", (n * 2, n))
    for i, lit in enumerate((False, True)):
        LIT = lit; reset(); breath(); p = os.path.join(OUT, "_t.png"); render(p)
        bg = np.array([.075, .068, .062]) * (.6 + .8 * grain)[..., None] * np.clip(1.25 - rr * .75, 0, 1)[..., None]
        if lit: bg += np.array([1, .72, .42]) * (np.clip(1 - rr, 0, 1) ** 2 * .3)[..., None]
        b = Image.fromarray((np.clip(np.dstack([bg, np.ones_like(rr)]), 0, 1) * 255).astype(np.uint8))
        b.alpha_composite(Image.open(p)); out.paste(b, (i * n, 0)); os.remove(p)
    out.resize((512, 256), Image.LANCZOS).save(os.path.join(OUT, "breath_tiles.png"))


def glb():
    reset(); parts = breath()
    for name, obs in parts.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            if o.type == "CURVE": o.data.bevel_resolution = 1
            o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.convert(target="MESH")
        if len(obs) > 1: bpy.ops.object.join()
        bpy.context.view_layer.objects.active.name = name
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type == "MESH": o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "breath_lamp.glb"), use_selection=True, export_apply=True)


for kind in KINDS:
    if kind in ("tiles", "glb"): globals()[kind](); continue
    reset(); globals()[kind](); render(os.path.join(OUT, f"{kind}.png"))
