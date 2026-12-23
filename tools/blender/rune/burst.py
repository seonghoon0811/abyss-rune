"""폭발의 룬 — 안에서 터져 네 쪽으로 벌어진 둥근 돌 껍질 + 흰 핵.

/tmp/bpyenv/bin/python -I tools/blender/rune/burst.py <out_prefix> [OPEN=0.35] [SEED=3] [LIT=1] [RES=768]
빛은 깊게 판 홈 안·껍질 단면에서만 난다(바깥 테두리 빛 없음).
출력: <out_prefix>.png (빛), <out_prefix>_off.png (빛 끔), <out_prefix>.glb (LIT=1일 때만)
"""
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix, noise

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT = args[0]
kv = dict(a.split('=') for a in args[1:])
OPEN = float(kv.get('OPEN', 0.6))      # 조각이 벌어지는 정도
SEED = int(kv.get('SEED', 3))
RES = int(kv.get('RES', 768))
TILT = float(kv.get('TILT', 1.0))       # 조각 기울기 배
CORD = int(kv.get('CORD', 1))
random.seed(SEED)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

# ---------- 재질 ----------
def node_mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    return m, nt, out

def stone_mat():
    m, nt, out = node_mat('stone')
    n = nt.nodes; l = nt.links
    bs = n.new('ShaderNodeBsdfPrincipled')
    tc = n.new('ShaderNodeTexCoord')
    nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 9; nz.inputs['Detail'].default_value = 8
    nz2 = n.new('ShaderNodeTexNoise'); nz2.inputs['Scale'].default_value = 38; nz2.inputs['Detail'].default_value = 4
    vor = n.new('ShaderNodeTexVoronoi'); vor.inputs['Scale'].default_value = 14
    l.new(tc.outputs['Object'], nz.inputs['Vector']); l.new(tc.outputs['Object'], nz2.inputs['Vector']); l.new(tc.outputs['Object'], vor.inputs['Vector'])
    ramp = n.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.35; ramp.color_ramp.elements[0].color = (0.020, 0.019, 0.018, 1)
    ramp.color_ramp.elements[1].position = 0.75; ramp.color_ramp.elements[1].color = (0.085, 0.078, 0.070, 1)
    l.new(nz.outputs['Fac'], ramp.inputs['Fac'])
    # 그을음: 아래쪽이 더 검게
    sep = n.new('ShaderNodeSeparateXYZ'); l.new(tc.outputs['Object'], sep.inputs['Vector'])
    mr = n.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = -1; mr.inputs['From Max'].default_value = 0.6
    mr.inputs['To Min'].default_value = 0.45; mr.inputs['To Max'].default_value = 1.0
    l.new(sep.outputs['Z'], mr.inputs['Value'])
    mul = n.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs['Factor'].default_value = 1
    l.new(ramp.outputs['Color'], mul.inputs[6]); l.new(mr.outputs['Result'], mul.inputs[7])
    l.new(mul.outputs[2], bs.inputs['Base Color'])
    bs.inputs['Roughness'].default_value = 0.78
    bump = n.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.55; bump.inputs['Distance'].default_value = 0.02
    add = n.new('ShaderNodeMath'); add.operation = 'ADD'
    l.new(nz2.outputs['Fac'], add.inputs[0]); l.new(vor.outputs['Distance'], add.inputs[1])
    l.new(add.outputs[0], bump.inputs['Height'])
    l.new(bump.outputs['Normal'], bs.inputs['Normal'])
    # 홈: 점 속성 g(0 = 겉, 1 = 홈 바닥). 바닥일수록 금빛 흰, 입술은 식은 붉은 잿불, 겉은 빛 없음
    at = n.new('ShaderNodeAttribute'); at.attribute_name = 'g'
    pw = n.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 3.0
    l.new(at.outputs['Fac'], pw.inputs[0])
    es = n.new('ShaderNodeMath'); es.operation = 'MULTIPLY'; es.inputs[1].default_value = GROOVE_E
    l.new(pw.outputs[0], es.inputs[0])
    gr = n.new('ShaderNodeValToRGB'); cr = gr.color_ramp
    cr.elements[0].position = 0.3; cr.elements[0].color = (0.25, 0.03, 0.005, 1)
    e = cr.elements.new(0.75); e.color = (1.0, 0.30, 0.05, 1)
    cr.elements[1].position = 1.0; cr.elements[1].color = (1.0, 0.62, 0.25, 1)
    l.new(at.outputs['Fac'], gr.inputs['Fac'])
    l.new(gr.outputs['Color'], bs.inputs['Emission Color']); l.new(es.outputs[0], bs.inputs['Emission Strength'])
    l.new(bs.outputs[0], out.inputs[0])
    return m

def alloy_mat():
    """검은 합금 — 껍질 안쪽 면, 정밀하게 깎은 쇠."""
    m, nt, out = node_mat('alloy')
    bs = nt.nodes.new('ShaderNodeBsdfPrincipled')
    bs.inputs['Base Color'].default_value = (0.03, 0.028, 0.027, 1)
    bs.inputs['Metallic'].default_value = 0.9; bs.inputs['Roughness'].default_value = 0.38
    nt.links.new(bs.outputs[0], out.inputs[0]); return m

def glow_mat(name, lit, k_in=1.0, R0=0.70, R1=1.0):
    """반지름이 작을수록(안쪽일수록) 흰 금 → 바깥으로 붉은 잿불로 식는 빛. 단면·홈 바닥에 씀."""
    m, nt, out = node_mat(name)
    n = nt.nodes; l = nt.links
    bs = n.new('ShaderNodeBsdfPrincipled'); bs.inputs['Roughness'].default_value = 0.6
    bs.inputs['Base Color'].default_value = (0.05, 0.03, 0.02, 1)
    tc = n.new('ShaderNodeTexCoord')
    vl = n.new('ShaderNodeVectorMath'); vl.operation = 'LENGTH'
    l.new(tc.outputs['Object'], vl.inputs[0])
    mr = n.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = R0; mr.inputs['From Max'].default_value = R1
    l.new(vl.outputs['Value'], mr.inputs['Value'])
    ramp = n.new('ShaderNodeValToRGB'); cr = ramp.color_ramp
    cr.elements[0].position = 0.0; cr.elements[0].color = (1.0, 0.78, 0.45, 1)     # 금빛 흰
    e = cr.elements.new(0.45); e.color = (1.0, 0.42, 0.10, 1)                       # 잿불 주황
    cr.elements[1].position = 1.0; cr.elements[1].color = (0.35, 0.05, 0.01, 1)     # 식은 붉은 잿불
    l.new(mr.outputs['Result'], ramp.inputs['Fac'])
    st = n.new('ShaderNodeMapRange'); st.inputs['From Min'].default_value = R0; st.inputs['From Max'].default_value = R1
    st.inputs['To Min'].default_value = 2.6 * k_in * lit; st.inputs['To Max'].default_value = 0.0
    l.new(vl.outputs['Value'], st.inputs['Value'])
    # 불씨처럼 고르지 않게
    nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 22
    l.new(tc.outputs['Object'], nz.inputs['Vector'])
    mm = n.new('ShaderNodeMath'); mm.operation = 'MULTIPLY'
    nm = n.new('ShaderNodeMapRange'); nm.inputs['To Min'].default_value = 0.35; nm.inputs['To Max'].default_value = 1.4
    l.new(nz.outputs['Fac'], nm.inputs['Value'])
    l.new(st.outputs['Result'], mm.inputs[0]); l.new(nm.outputs['Result'], mm.inputs[1])
    l.new(ramp.outputs['Color'], bs.inputs['Emission Color'])
    l.new(mm.outputs[0], bs.inputs['Emission Strength'])
    l.new(bs.outputs[0], out.inputs[0]); return m

def magma_mat(lit):
    """핵을 싼 갈라진 덩어리: 검은 돌 사이 금에서만 빛."""
    m, nt, out = node_mat('magma'); n = nt.nodes; l = nt.links
    bs = n.new('ShaderNodeBsdfPrincipled'); bs.inputs['Base Color'].default_value = (0.03, 0.025, 0.022, 1)
    bs.inputs['Roughness'].default_value = 0.7
    tc = n.new('ShaderNodeTexCoord')
    vo = n.new('ShaderNodeTexVoronoi'); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value = 3.2
    nzv = n.new('ShaderNodeTexNoise'); nzv.inputs['Scale'].default_value = 3.0
    mixv = n.new('ShaderNodeMix'); mixv.data_type = 'VECTOR'; mixv.inputs['Factor'].default_value = 0.35
    l.new(tc.outputs['Object'], nzv.inputs['Vector']); l.new(tc.outputs['Object'], mixv.inputs[4]); l.new(nzv.outputs['Color'], mixv.inputs[5])
    l.new(mixv.outputs[1], vo.inputs['Vector'])
    mr = n.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = 0.0; mr.inputs['From Max'].default_value = 0.045
    mr.inputs['To Min'].default_value = 7.0 * lit; mr.inputs['To Max'].default_value = 0.0
    l.new(vo.outputs['Distance'], mr.inputs['Value'])
    rp = n.new('ShaderNodeValToRGB'); cr = rp.color_ramp
    cr.elements[0].color = (1.0, 0.85, 0.6, 1); cr.elements[1].color = (1.0, 0.35, 0.06, 1)
    mr2 = n.new('ShaderNodeMapRange'); mr2.inputs['From Max'].default_value = 0.045
    l.new(vo.outputs['Distance'], mr2.inputs['Value']); l.new(mr2.outputs['Result'], rp.inputs['Fac'])
    l.new(rp.outputs['Color'], bs.inputs['Emission Color']); l.new(mr.outputs['Result'], bs.inputs['Emission Strength'])
    l.new(bs.outputs[0], out.inputs[0]); return m

def plain(name, col, rough=0.8, emit=None, es=0.0):
    m, nt, out = node_mat(name)
    bs = nt.nodes.new('ShaderNodeBsdfPrincipled')
    bs.inputs['Base Color'].default_value = (*col, 1); bs.inputs['Roughness'].default_value = rough
    if emit:
        bs.inputs['Emission Color'].default_value = (*emit, 1); bs.inputs['Emission Strength'].default_value = es
    nt.links.new(bs.outputs[0], out.inputs[0]); return m

LIT = float(kv.get('LIT', 1))
GROOVE_E = float(kv.get('GE', 1.6)) * LIT
M_STONE = stone_mat(); M_ALLOY = alloy_mat()
M_RIM = glow_mat('rim', LIT, 0.7, 0.76, 0.88)
M_CORE = plain('core', (1, 0.95, 0.85), 0.3, (1.0, 0.93, 0.80), 12.0 * LIT) if LIT else plain('core_off', (0.06, 0.055, 0.05), 0.9)
M_CORD = plain('cord', (0.16, 0.095, 0.055), 0.85)

# ---------- 껍질 나누기 ----------
# 네 씨앗: 크기가 모두 다르게(가중 보로노이). 한 쌍의 경계가 가장 길게 = 큰 두 조각을 마주 붙임.
CAMV = Vector((3.6, -6.2, 3.4)).normalized()
_u = Vector((0, 0, 1)); _t1 = CAMV.cross(_u).normalized(); _t2 = CAMV.cross(_t1).normalized()
seeds = []
# 네 조각이 카메라 쪽 한 점에서 만나게 → 벌어진 틈으로 핵이 보임
thetas = [math.radians(a) for a in (15, 118, 205, 292)]
rhos = [math.radians(r) for r in (78, 92, 70, 85)]
weights = [0.30, 0.16, 0.02, -0.10]
for th, rh in zip(thetas, rhos):
    th += random.uniform(-.2, .2)
    d = (_t1 * math.cos(th) + _t2 * math.sin(th)).normalized()
    seeds.append((CAMV * math.cos(rh) + d * math.sin(rh)).normalized())

bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=7, radius=1.0)
bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()

# ---------- 홈 (불리언 없이 점을 안으로 밀어 판다 — 금을 건너 이웃 조각까지 이어짐) ----------
import numpy as np
def arc_pts(ax, t1, t2, rho, a0, a1, step=0.006):
    n = max(4, int(abs(a1 - a0) * math.sin(rho) / step))
    a = np.linspace(a0, a1, n)
    dd = np.outer(np.cos(a), t1) + np.outer(np.sin(a), t2)
    return np.cos(rho) * np.array(ax) + dd * math.sin(rho)
def seg_pts(pa, pb, step=0.006):
    n = max(4, int((Vector(pa) - Vector(pb)).length / step))
    t = np.linspace(0, 1, n)[:, None]
    q = np.array(pa) * (1 - t) + np.array(pb) * t
    return q / np.linalg.norm(q, axis=1, keepdims=True)
paths = []   # (점들, 반폭, 깊이, 끝 가늘게)
for i, s0 in enumerate(seeds):
    ax = s0.lerp(CAMV, 0.42).normalized()
    up = Vector((0, 0, 1)) if abs(ax.z) < 0.8 else Vector((1, 0, 0))
    t1 = ax.cross(up).normalized(); t2 = ax.cross(t1).normalized()
    pc = CAMV - ax * CAMV.dot(ax)
    ba = math.atan2(pc.dot(t2), pc.dot(t1)) + random.uniform(-.4, .4)
    r1 = math.radians(random.uniform(17, 21)); r2 = r1 + math.radians(random.uniform(10, 12))
    paths.append((arc_pts(ax, t1, t2, r1, ba - 2.1, ba + 2.1), 0.040, 0.085))
    if i < 2: paths.append((arc_pts(ax, t1, t2, r2, ba - 1.3 + 0.5 * (i % 2), ba + 1.5), 0.020, 0.05))
    for k in (-1, 1):
        a = ba + k * random.uniform(0.6, 0.9)
        dd = t1 * math.cos(a) + t2 * math.sin(a)
        pa = ax * math.cos(r1) + dd * math.sin(r1); r3 = r2 + math.radians(24)
        pb = ax * math.cos(r3) + dd * math.sin(r3)
        paths.append((seg_pts(pa, pb), 0.015, 0.04))
    # 가는 새김: 큰 도관 안쪽에 나란한 짧은 금
    if i == 0: paths.append((arc_pts(ax, t1, t2, r1 - math.radians(5), ba - 0.5, ba + 0.35), 0.008, 0.02))
V = np.array([v.co.normalized() for v in bm.verts])
disp = np.zeros(len(V)); G = np.zeros(len(V))
for P, w, dp in paths:
    dmin = np.full(len(V), 9.0)
    for c in range(0, len(P), 256):
        Q = P[c:c + 256]
        d = np.sqrt(((V[:, None, :] - Q[None, :, :]) ** 2).sum(-1)).min(1)
        dmin = np.minimum(dmin, d)
    prof = np.clip(1.5 * (1 - dmin / w), 0, 1)          # 평평한 바닥 + 비스듬한 벽(끌 자국)
    disp = np.maximum(disp, prof * dp); G = np.maximum(G, prof)
gl = bm.verts.layers.float.new('g')
for k, v in enumerate(bm.verts):
    v.co = Vector(V[k]) * (1.0 - disp[k]); v[gl] = float(G[k])
def owner(p):
    q = p + noise.noise_vector(p * 2.3) * 0.16 + noise.noise_vector(p * 7.0) * 0.04
    best, bi = 1e9, 0
    for i, s in enumerate(seeds):
        d = (q.normalized() - s).length - weights[i]
        if d < best: best, bi = d, i
    return bi
own = [owner(f.calc_center_median()) for f in bm.faces]
from collections import Counter
for _ in range(3):
    nb = []
    for f in bm.faces:
        c = Counter(own[g.index] for e in f.edges for g in e.link_faces if g is not f)
        top, cnt = c.most_common(1)[0]
        nb.append(top if cnt >= 2 and top != own[f.index] else own[f.index])
    own = nb

pieces = []
for i, s in enumerate(seeds):
    b2 = bm.copy(); b2.faces.ensure_lookup_table()
    kill = [f for f, o in zip(b2.faces, own) if o != i]
    bmesh.ops.delete(b2, geom=kill, context='FACES')
    me = bpy.data.meshes.new(f'shell{i}'); b2.to_mesh(me); b2.free()
    ob = bpy.data.objects.new(f'shell{i}', me); sc.collection.objects.link(ob)
    me.materials.append(M_STONE); me.materials.append(M_ALLOY); me.materials.append(M_RIM)
    for p in me.polygons: p.use_smooth = True
    sol = ob.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = 0.24; sol.offset = -1; sol.use_even_offset = False; sol.use_quality_normals = True
    sol.material_offset = 1; sol.material_offset_rim = 2; sol.use_rim = True
    pieces.append((ob, s, i))

for ob, s, i in pieces:
    bpy.context.view_layer.objects.active = ob
    for md in list(ob.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
# ---------- 벌리기 ----------
amt = [0.5, 0.75, 1.0, 0.6]
for ob, s, i in pieces:
    d = s * OPEN * amt[i]
    ax = s.cross(Vector((0, 0, 1))).normalized() if abs(s.z) < .95 else Vector((1, 0, 0))
    ob.matrix_world = Matrix.Translation(d) @ Matrix.Rotation(OPEN * 0.35 * TILT * random.uniform(.6, 1.2), 4, ax)

# ---------- 핵 ----------
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=0.36)
core = bpy.context.active_object; core.name = 'core'; core.data.materials.append(M_CORE)
bpy.ops.object.shade_smooth()
# 핵 바깥 얇은 잿불 껍데기(속에서 타는 덩어리처럼)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=0.5)
emb = bpy.context.active_object; emb.name = 'core_shell'
emb.data.materials.append(magma_mat(LIT))
d = emb.modifiers.new('disp', 'DISPLACE'); tex = bpy.data.textures.new('cn', 'CLOUDS'); tex.noise_scale = 0.25; d.texture = tex; d.strength = 0.08
if LIT:
    bpy.ops.object.light_add(type='POINT', location=(0, 0, 0)); pl = bpy.context.active_object
    pl.data.energy = 120; pl.data.color = (1.0, 0.55, 0.22); pl.data.shadow_soft_size = 0.3

# ---------- 감은 끈 (세라가 지녀 온 손때) ----------
if CORD:
    ob, s, i = pieces[0]
    up = Vector((0, 0, 1)); t1 = s.cross(up).normalized(); t2 = s.cross(t1).normalized()
    for k in range(3):
        cu = bpy.data.curves.new(f'cord{k}', 'CURVE'); cu.dimensions = '3D'
        sp = cu.splines.new('NURBS'); N = 40; sp.points.add(N - 1)
        c0 = ob.matrix_world.translation + s * (0.62 + k * 0.05)
        ang_span = math.radians(150)
        for j in range(N):
            a = -ang_span / 2 + ang_span * j / (N - 1)
            dirv = (s * math.cos(a) + t1 * math.sin(a)).normalized()
            p = ob.matrix_world.translation + dirv * 1.035 + t2 * (k * 0.07 - 0.07 + 0.012 * math.sin(j * 1.3))
            sp.points[j].co = (*p, 1)
        sp.use_endpoint_u = True; cu.bevel_depth = 0.022; cu.bevel_resolution = 2
        co = bpy.data.objects.new(f'cord{k}', cu); sc.collection.objects.link(co); co.data.materials.append(M_CORD)

# ---------- 조명·카메라 ----------
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.012, 0.012, 0.013, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 1.0
def area(loc, energy, col, size):
    bpy.ops.object.light_add(type='AREA', location=loc); L = bpy.context.active_object
    L.data.energy = energy; L.data.color = col; L.data.size = size
    L.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
area((-4, -5, 5), 450, (0.95, 0.92, 0.88), 4)     # 키
area((5, 2, 1.5), 120, (0.85, 0.85, 0.9), 3)      # 옆 보조(차갑지 않게 거의 흰)
area((0, 6, 4), 160, (1.0, 0.9, 0.8), 3)          # 뒤 윤곽 — 돌 결만 살림
cam_d = bpy.data.cameras.new('cam'); cam_d.lens = 85
cam = bpy.data.objects.new('cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam
cam.location = Vector((3.6, -6.2, 3.4)) * float(kv.get('CAMD', 1.15))
cam.rotation_euler = (Vector((0, 0, 0.05)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
cam_d.ortho_scale = 4

sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
sc.cycles.samples = int(kv.get('SAMPLES', 96)); sc.cycles.use_denoising = True
sc.render.resolution_x = sc.render.resolution_y = RES
sc.render.film_transparent = bool(int(kv.get('TRANS', 0)))
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
sc.render.image_settings.file_format = 'PNG'
sc.render.filepath = OUT + '.png'
bpy.ops.render.render(write_still=True)
if int(kv.get('GLB', 0)):
    bpy.ops.export_scene.gltf(filepath=OUT + '.glb', export_format='GLB', use_selection=False, export_lights=False, export_cameras=False)
print('done', OUT)
