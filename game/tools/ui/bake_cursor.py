"""마우스 커서 굽기: 떼어 낸 검은 룬석 조각을 블렌더로 렌더링 → assets/ui/cursor.png (한 줄, 상태 여섯).

준비: python3 -m venv v && v/bin/pip install bpy numpy pillow   (블렌더를 따로 깔지 않아도 된다)
실행: v/bin/python game/tools/ui/bake_cursor.py <출력 png>

좌표: 100×100 칸, 왼쪽 위가 (0,0), 끝점(누르는 자리)은 늘 TIP. 상태 순서 = CursorArt.STATES.
상태는 색만이 아니라 겉모양이 다르다(어두운 화면·색약에서도 갈리게). 붉은색은 적의 공격에만 쓰므로 여기 없다.
"""
import math, random, sys
import bpy, mathutils
import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1]
RES = 640          # 그리는 크기(칸 하나)
CELL = 128         # 저장하는 크기(칸 하나). 게임이 다시 줄여 쓴다
TIP = (5.0, 5.0)

WHITE = (0.80, 0.93, 1.0)
AMBER = (1.0, 0.56, 0.17)
PALE = (1.0, 0.84, 0.56)

# 조각의 둘레(시계 방향, 화면 좌표). 깬 돌이라 양쪽이 다르다
HEAD = [(5, 5), (17, 9), (27, 17), (35, 20), (46, 30), (57, 36), (62, 44), (50, 45), (40, 51)]
TAIL = [(45, 61), (54, 73), (59, 87), (50, 94), (44, 86), (37, 74), (30, 60)]
LEFT = [(23, 63), (17, 73), (10, 70), (12, 54), (8, 42), (9, 27), (5, 16)]
RIDGE = [(13, 15), (23, 32), (32, 48), (39, 66), (47, 85)]


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = 48
    s.cycles.use_denoising = False
    s.render.resolution_x = s.render.resolution_y = RES
    s.render.film_transparent = True
    s.view_settings.view_transform = 'Standard'
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.42, 0.52, 0.68, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 0.35
    cam = bpy.data.cameras.new('c')
    cam.type = 'ORTHO'
    cam.ortho_scale = 10.0
    co = bpy.data.objects.new('c', cam)
    co.location = (5, -5, 20)
    s.collection.objects.link(co)
    s.camera = co
    for loc, e, size, col in [((-6, 3, 4.5), 1500, 2.0, (1.0, 0.95, 0.88)), ((13, -12, 2.2), 420, 3.0, (0.55, 0.72, 1.0))]:
        l = bpy.data.lights.new('l', 'AREA')
        l.energy = e
        l.size = size
        l.color = col
        o = bpy.data.objects.new('l', l)
        o.location = loc
        o.rotation_euler = (mathutils.Vector((3.5, -4, 0)) - mathutils.Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        s.collection.objects.link(o)


def stone(dead=False):
    m = bpy.data.materials.new('stone')
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n['Principled BSDF']
    b.inputs['Roughness'].default_value = 0.62 if dead else 0.34
    noise = n.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 1.7
    noise.inputs['Detail'].default_value = 7
    ramp = n.new('ShaderNodeValToRGB')
    lo, hi = ((0.2, 0.2, 0.205, 1), (0.42, 0.41, 0.4, 1)) if dead else ((0.03, 0.033, 0.04, 1), (0.125, 0.13, 0.145, 1))
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = lo, hi
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.35, 0.72
    bump = n.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.35
    bump.inputs['Distance'].default_value = 0.25
    geo = n.new('ShaderNodeTexCoord')
    l.new(geo.outputs['Object'], noise.inputs['Vector'])
    l.new(noise.outputs['Fac'], ramp.inputs['Fac'])
    l.new(ramp.outputs['Color'], b.inputs['Base Color'])
    l.new(noise.outputs['Fac'], bump.inputs['Height'])
    l.new(bump.outputs['Normal'], b.inputs['Normal'])
    return m


def light_mat(col, power):
    m = bpy.data.materials.new('light')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (0, 0, 0, 1)
    b.inputs['Emission Color'].default_value = (*col, 1)
    b.inputs['Emission Strength'].default_value = power
    return m


def P(p, z=0.0):
    return (p[0] / 10.0, -p[1] / 10.0, z)


def add_mesh(verts, faces, mat, bevel=0.0):
    me = bpy.data.meshes.new('m')
    me.from_pydata(verts, [], faces)
    me.materials.append(mat)
    o = bpy.data.objects.new('m', me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    if bevel:
        bv = o.modifiers.new('b', 'BEVEL')
        bv.width = bevel
        bv.segments = 1
        bv.limit_method = 'ANGLE'
        bv.angle_limit = math.radians(25)
    return o


def knapped(outline, ridge, mat, top=1.25, edge=0.2, seed=1):
    """깬 돌: 둘레 → 중간 테(깎인 면이 하나씩 다른 높이) → 능선. 면이 각각 다른 빛을 받는다."""
    r = random.Random(seed)
    n = len(outline)

    def near(p):
        best, bd = None, 1e9
        for a, b in zip(ridge, ridge[1:]):
            ax, ay = a
            dx, dy = b[0] - ax, b[1] - ay
            t = max(0, min(1, ((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy)))
            q = (ax + dx * t, ay + dy * t)
            d = math.dist(p, q)
            if d < bd:
                best, bd = q, d
        return best
    v, f = [], []
    for p in outline:
        v.append(P(p, -0.25))
    for p in outline:
        v.append(P(p, edge * r.uniform(0.5, 1.2)))
    for p in outline:
        q = near(p)
        k = r.uniform(0.38, 0.6)
        v.append(P((p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k), top * r.uniform(0.35, 0.9)))
    for p in outline:
        q = near(p)
        v.append(P((q[0] + r.uniform(-.6, .6), q[1] + r.uniform(-.6, .6)), top * r.uniform(0.92, 1.05)))
    for i in range(n):
        j = (i + 1) % n
        for k in range(3):
            a, b, c, d = k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i
            f += [(a, b, c), (a, c, d)] if (i + k) % 2 else [(a, b, d), (b, c, d)]
    f.append(tuple(range(n)))
    return add_mesh(v, f, mat, 0.03)


def stroke(pts, widths, mat, z=0.95, depth=0.12, core=True):
    """파인 획: 끝이 뾰족하게 가늘어지는 빛."""
    L, R = [], []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        d = math.hypot(dx, dy) or 1
        w = widths[i] / 2
        L.append((p[0] - dy / d * w, p[1] + dx / d * w))
        R.append((p[0] + dy / d * w, p[1] - dx / d * w))
    ring = L + R[::-1]
    n = len(ring)
    v = [P(p, z) for p in ring] + [P(p, z - depth) for p in ring]
    m = len(pts)
    f = [(i, i + 1, n - 2 - i, n - 1 - i) for i in range(m - 1)]
    f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    o = add_mesh(v, f, mat)
    if core and mat.name.startswith('light'):   # 획 한가운데는 더 희게(색이 있는 빛도 속은 흰빛)
        c = mat.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value
        hot = light_mat([x + (1 - x) * .75 for x in c[:3]], 1.0)
        stroke(pts, [w * .42 for w in widths], hot, z + .04, .02, False)
    return o


def chip(c, r, mat, seed, z=0.5, squash=1.0, rot=0.0):
    rr = random.Random(seed)
    k = rr.choice([5, 6])
    o = []
    for i in range(k):
        a = math.tau * i / k + rr.uniform(-.25, .25)
        x, y = math.cos(a) * r * rr.uniform(.8, 1.1), math.sin(a) * r * squash * rr.uniform(.8, 1.1)
        o.append((c[0] + x * math.cos(rot) - y * math.sin(rot), c[1] + x * math.sin(rot) + y * math.cos(rot)))
    return knapped(o, [(c[0] - .5, c[1]), (c[0] + .5, c[1] + .3)], mat, top=z, edge=0.12, seed=seed)


def body(st, lit, dead=False):
    knapped(HEAD + TAIL + LEFT, RIDGE, st, seed=4)
    if dead:
        return
    stroke([(9, 10), (16, 21), (24, 34), (32, 49), (38, 63)], [1.6, 4.6, 6.4, 5.4, 1.2], lit, z=1.5, depth=.5)
    stroke([(25, 35), (34, 34), (43, 37)], [3.6, 3.6, 0.8], lit, z=1.3, depth=.6)      # 새긴 획: 갈래
    stroke([(29, 43), (22, 48), (17, 56)], [3.2, 3.2, 0.8], lit, z=1.3, depth=.6)


def build(state):
    reset()
    st = stone(state == 'blocked')
    if state == 'normal':
        body(st, light_mat(WHITE, 1.0))
    elif state == 'enemy':
        # 두 날로 갈라져 속의 흰빛이 드러남 + 옆으로 튀어 나온 날 하나
        lit = light_mat((0.95, 0.98, 1.0), 1.0)
        knapped([(5, 5), (28, 13), (47, 23), (72, 34), (76, 41), (56, 44), (44, 45), (33, 38), (18, 22)], [(16, 13), (36, 27), (60, 38)], st, seed=7)
        knapped([(5, 5), (13, 28), (20, 46), (29, 58), (38, 74), (46, 94), (39, 93), (28, 78), (18, 74), (11, 82), (7, 64), (6, 30)], [(8, 20), (13, 44), (22, 66), (38, 86)], st, seed=9)
        stroke([(7, 7), (17, 23), (30, 41), (44, 58), (58, 76)], [1.5, 7.0, 10.5, 7.5, 0.8], lit, z=0.55)
        stroke([(33, 44), (45, 50), (62, 54)], [4.5, 4.6, 0.6], lit, z=0.5)
    elif state == 'talk':
        # 옆에 등불: 돌 고리 조각 셋이 호박빛을 감쌈(말소리가 번지듯 바깥으로 벌어짐)
        body(st, light_mat(AMBER, 1.0))
        c = (78, 24)
        lit = light_mat(AMBER, 1.0)
        stroke([(79, 9), (81, 17), (78, 27), (79, 37)], [1.0, 9.0, 12.0, 2.0], lit, z=0.6)
        for i, a0 in enumerate([-60, 60, 180]):
            o = []
            for t in range(6):
                a = math.radians(a0 - 42 + 84 * t / 5)
                o.append((c[0] + math.cos(a) * 19, c[1] + math.sin(a) * 20))
            for t in range(6)[::-1]:
                a = math.radians(a0 - 34 + 68 * t / 5)
                o.append((c[0] + math.cos(a) * 12.5, c[1] + math.sin(a) * 13))
            mid = [(c[0] + math.cos(math.radians(a0 + d)) * 16, c[1] + math.sin(math.radians(a0 + d)) * 16.5) for d in (-30, 0, 30)]
            knapped(o, mid, st, top=0.95, edge=0.2, seed=20 + i)
    elif state == 'pickup':
        # 갈고리처럼 굽은 돌 둘이 빛 덩이를 집음
        body(st, light_mat(PALE, 1.0))
        chip((79, 23), 9.5, light_mat(PALE, 1.0), 31, z=0.55)
        knapped([(66, 4), (72, 8), (66, 17), (65, 28), (71, 40), (66, 44), (58, 33), (58, 14)], [(66, 9), (61, 22), (66, 38)], st, top=0.95, seed=32)
        knapped([(92, 4), (86, 8), (92, 17), (93, 28), (87, 40), (92, 44), (99, 33), (99, 14)], [(92, 9), (96, 22), (92, 38)], st, top=0.95, seed=33)
    elif state == 'open':
        # 벌어지는 돌문 두 짝, 틈으로 빛
        body(st, light_mat(PALE, 1.0))
        stroke([(79, 3), (79, 14), (79, 30), (79, 46)], [5, 10, 11, 7], light_mat(PALE, 1.0), z=0.3)
        knapped([(61, 6), (71, 2), (75, 5), (72, 24), (75, 43), (71, 47), (61, 43)], [(67, 9), (67, 25), (67, 40)], st, top=0.95, seed=41)
        knapped([(97, 6), (87, 2), (83, 5), (87, 24), (83, 43), (87, 47), (97, 43)], [(91, 9), (91, 25), (91, 40)], st, top=0.95, seed=42)
    elif state == 'blocked':
        # 빛이 꺼지고 허리가 부러짐
        knapped(HEAD[:7] + [(47, 46), (38, 43), (30, 49), (21, 46), (10, 54), (6, 25)], [(13, 15), (23, 30), (30, 40)], st, seed=4)
        knapped([(16, 60), (27, 54), (35, 59), (46, 54), (54, 66), (67, 84), (61, 92), (52, 89), (42, 75), (32, 70), (20, 76)], [(26, 64), (41, 65), (58, 84)], st, seed=6)
        chip((60, 57), 4.5, st, 51, z=0.4)
        stroke([(12, 14), (18, 24), (25, 37)], [1.0, 3.6, 1.0], light_mat((0.02, 0.02, 0.025), 0.0), z=1.0)
    p = f'/tmp/cur/{state}.png'
    bpy.context.scene.render.filepath = p
    bpy.ops.render.render(write_still=True)
    return Image.open(p).convert('RGBA')


def finish(im):
    """어디서나 보이게: 돌 가장자리 닳은 밝은 테(안쪽) + 바깥 검은 그림자 + 새어 나온 빛."""
    a = np.asarray(im).astype(np.float32) / 255
    rgb, al = a[..., :3], a[..., 3]
    A = Image.fromarray((al * 255).astype(np.uint8))
    k = RES / 100.0
    inner = np.asarray(A.filter(ImageFilter.MinFilter(int(k * 1.7) | 1)).filter(ImageFilter.GaussianBlur(k * .35))).astype(np.float32) / 255
    rng = np.random.default_rng(3)
    nz = Image.fromarray((rng.random((26, 26)) * 255).astype(np.uint8)).resize((RES, RES), Image.BICUBIC)
    wear = np.clip((np.asarray(nz) / 255 - 0.3) * 1.8, 0.4, 1)
    rim = np.clip(al - inner, 0, 1) * wear
    lum = rgb.max(-1)
    glow = np.clip((lum - 0.8) / 0.2, 0, 1) * al
    rgb = rgb * (1 - rim[..., None] * .85) + np.array([0.78, 0.79, 0.78]) * rim[..., None] * .85
    halo = np.stack([np.asarray(Image.fromarray((np.clip(rgb[..., c] * glow, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(k * 3.0))) for c in range(3)], -1) / 255.0
    rgb = np.clip(rgb + halo * .35, 0, 1)
    dark = np.asarray(A.filter(ImageFilter.MaxFilter(int(k * 4.6) | 1)).filter(ImageFilter.GaussianBlur(k * 1.0))).astype(np.float32) / 255 * .88
    ha = np.clip(halo.max(-1) * 1.1, 0, .8)
    back = dark + ha * (1 - dark)
    out_a = al + back * (1 - al)
    bc = halo * (1 - al)[..., None]
    out = (rgb * al[..., None] + bc) / np.maximum(out_a, 1e-4)[..., None]
    return Image.fromarray((np.dstack([np.clip(out, 0, 1), out_a]) * 255).astype(np.uint8))


STATES = ['normal', 'enemy', 'talk', 'pickup', 'open', 'blocked']
sheet = Image.new('RGBA', (CELL * len(STATES), CELL))
for i, s in enumerate(STATES):
    im = finish(build(s))
    # 미리 곱한 채로 줄여야 테두리에 어두운 때가 끼지 않는다
    sheet.paste(im.convert('RGBa').resize((CELL, CELL), Image.LANCZOS).convert('RGBA'), (i * CELL, 0))
sheet.save(OUT)
