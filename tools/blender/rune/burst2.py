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

import os
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tex')
def img(nt, name, cs='sRGB', vec=None, blend=0.25):
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(TEX, name + '.jpg'))
    t.image.colorspace_settings.name = cs; t.projection = 'BOX'; t.projection_blend = blend
    if vec is not None: nt.links.new(vec, t.inputs['Vector'])
    return t

def shell_mat(name, kind):
    """kind: 'out' 겉돌(홈·상감) / 'rim' 깨진 단면(겉돌 → 흰 합금 띠 → 속돌 → 안쪽 잿불) / 'in' 안쪽 검은 합금."""
    m, nt, out = node_mat(name)
    n = nt.nodes; l = nt.links
    bs = n.new('ShaderNodeBsdfPrincipled')
    tc = n.new('ShaderNodeTexCoord')
    mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.7, 1.7, 1.7)
    l.new(tc.outputs['Object'], mp.inputs['Vector'])
    dif = img(nt, 'ancient_stone_diff', vec=mp.outputs[0])
    arm = img(nt, 'ancient_stone_arm', 'Non-Color', mp.outputs[0])
    # 큰 얼룩(그을음·손때)
    nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 3.5; nz.inputs['Detail'].default_value = 6
    l.new(tc.outputs['Object'], nz.inputs['Vector'])
    soot = n.new('ShaderNodeMapRange'); soot.inputs['To Min'].default_value = 0.45; soot.inputs['To Max'].default_value = 1.0
    l.new(nz.outputs['Fac'], soot.inputs['Value'])
    hsv = n.new('ShaderNodeHueSaturation'); hsv.inputs['Saturation'].default_value = 0.35
    l.new(dif.outputs['Color'], hsv.inputs['Color'])
    mul = n.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs['Factor'].default_value = 1
    l.new(hsv.outputs['Color'], mul.inputs[6]); l.new(soot.outputs['Result'], mul.inputs[7])
    sep = n.new('ShaderNodeSeparateColor'); l.new(arm.outputs['Color'], sep.inputs['Color'])
    rr = n.new('ShaderNodeMapRange'); rr.inputs['To Min'].default_value = 0.55; rr.inputs['To Max'].default_value = 0.95
    l.new(sep.outputs['Green'], rr.inputs['Value'])
    # 결 높이: 스캔 질감 밝기 + 잘게 깨진 자국
    bw = n.new('ShaderNodeRGBToBW'); l.new(dif.outputs['Color'], bw.inputs['Color'])
    vor = n.new('ShaderNodeTexVoronoi'); vor.inputs['Scale'].default_value = 22; vor.feature = 'DISTANCE_TO_EDGE'
    l.new(tc.outputs['Object'], vor.inputs['Vector'])
    vmr = n.new('ShaderNodeMapRange'); vmr.inputs['From Max'].default_value = 0.04
    l.new(vor.outputs['Distance'], vmr.inputs['Value'])
    hadd = n.new('ShaderNodeMath'); hadd.operation = 'MULTIPLY_ADD'; hadd.inputs[1].default_value = 0.25
    l.new(vmr.outputs['Result'], hadd.inputs[0]); l.new(bw.outputs['Val'], hadd.inputs[2])
    bump = n.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.8; bump.inputs['Distance'].default_value = 0.015
    l.new(hadd.outputs[0], bump.inputs['Height']); l.new(bump.outputs['Normal'], bs.inputs['Normal'])
    base_col = mul.outputs[2]; rough = rr.outputs['Result']
    # 흰 합금(상감) 색
    alloy = (0.42, 0.40, 0.38, 1)
    emis_col = None; emis_str = None; metal = None
    if kind == 'out':
        at = n.new('ShaderNodeAttribute'); at.attribute_name = 'g'
        # 홈 입술(얕은 벽) = 흰 합금 상감, 홈 바닥 = 빛
        lip = n.new('ShaderNodeMapRange'); lip.inputs['From Min'].default_value = 0.01; lip.inputs['From Max'].default_value = 0.04
        lip2 = n.new('ShaderNodeMapRange'); lip2.inputs['From Min'].default_value = 0.10; lip2.inputs['From Max'].default_value = 0.06
        l.new(at.outputs['Fac'], lip.inputs['Value']); l.new(at.outputs['Fac'], lip2.inputs['Value'])
        lm = n.new('ShaderNodeMath'); lm.operation = 'MULTIPLY'
        l.new(lip.outputs['Result'], lm.inputs[0]); l.new(lip2.outputs['Result'], lm.inputs[1])
        mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; l.new(lm.outputs[0], mx.inputs['Factor'])
        l.new(base_col, mx.inputs[6]); mx.inputs[7].default_value = alloy
        base_col = mx.outputs[2]; metal = lm.outputs[0]
        rmx = n.new('ShaderNodeMix'); rmx.data_type = 'FLOAT'; l.new(lm.outputs[0], rmx.inputs['Factor'])
        l.new(rough, rmx.inputs[2]); rmx.inputs[3].default_value = 0.45; rough = rmx.outputs[0]
        pw = n.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 1.6
        l.new(at.outputs['Fac'], pw.inputs[0])
        es0 = n.new('ShaderNodeMath'); es0.operation = 'MULTIPLY'; es0.inputs[1].default_value = GROOVE_E
        l.new(pw.outputs[0], es0.inputs[0])
        nzg = n.new('ShaderNodeTexNoise'); nzg.inputs['Scale'].default_value = 5.5; nzg.inputs['Detail'].default_value = 3
        l.new(tc.outputs['Object'], nzg.inputs['Vector'])
        gm = n.new('ShaderNodeMapRange'); gm.inputs['From Min'].default_value = 0.38; gm.inputs['From Max'].default_value = 0.62
        gm.inputs['To Min'].default_value = 0.12; gm.inputs['To Max'].default_value = 1.35
        l.new(nzg.outputs['Fac'], gm.inputs['Value'])
        es = n.new('ShaderNodeMath'); es.operation = 'MULTIPLY'
        l.new(es0.outputs[0], es.inputs[0]); l.new(gm.outputs['Result'], es.inputs[1])
        gr = n.new('ShaderNodeValToRGB'); cr = gr.color_ramp
        cr.elements[0].position = 0.35; cr.elements[0].color = (0.30, 0.035, 0.005, 1)
        e = cr.elements.new(0.72); e.color = (1.0, 0.27, 0.03, 1)
        cr.elements[1].position = 1.0; cr.elements[1].color = (1.0, 0.55, 0.16, 1)
        l.new(at.outputs['Fac'], gr.inputs['Fac'])
        emis_col = gr.outputs['Color']; emis_str = es.outputs[0]
    elif kind == 'rim':
        vl = n.new('ShaderNodeVectorMath'); vl.operation = 'LENGTH'; l.new(tc.outputs['Object'], vl.inputs[0])
        # 흰 합금 띠 r 0.905~0.93
        b1 = n.new('ShaderNodeMapRange'); b1.inputs['From Min'].default_value = 0.895; b1.inputs['From Max'].default_value = 0.905
        b2 = n.new('ShaderNodeMapRange'); b2.inputs['From Min'].default_value = 0.935; b2.inputs['From Max'].default_value = 0.925
        l.new(vl.outputs['Value'], b1.inputs['Value']); l.new(vl.outputs['Value'], b2.inputs['Value'])
        bm_ = n.new('ShaderNodeMath'); bm_.operation = 'MULTIPLY'
        l.new(b1.outputs['Result'], bm_.inputs[0]); l.new(b2.outputs['Result'], bm_.inputs[1])
        mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; l.new(bm_.outputs[0], mx.inputs['Factor'])
        l.new(base_col, mx.inputs[6]); mx.inputs[7].default_value = alloy
        base_col = mx.outputs[2]; metal = bm_.outputs[0]
        # 안쪽(r<0.86)일수록 달아오름
        st = n.new('ShaderNodeMapRange'); st.inputs['From Min'].default_value = 0.77; st.inputs['From Max'].default_value = 0.87
        st.inputs['To Min'].default_value = 2.2 * LIT; st.inputs['To Max'].default_value = 0.0
        l.new(vl.outputs['Value'], st.inputs['Value'])
        nz3 = n.new('ShaderNodeTexNoise'); nz3.inputs['Scale'].default_value = 30
        l.new(tc.outputs['Object'], nz3.inputs['Vector'])
        nm = n.new('ShaderNodeMapRange'); nm.inputs['To Min'].default_value = 0.2; nm.inputs['To Max'].default_value = 1.5
        l.new(nz3.outputs['Fac'], nm.inputs['Value'])
        sm = n.new('ShaderNodeMath'); sm.operation = 'MULTIPLY'
        l.new(st.outputs['Result'], sm.inputs[0]); l.new(nm.outputs['Result'], sm.inputs[1])
        gr = n.new('ShaderNodeValToRGB'); cr = gr.color_ramp
        cr.elements[0].color = (1.0, 0.5, 0.14, 1); cr.elements[1].color = (0.45, 0.05, 0.01, 1)
        cm = n.new('ShaderNodeMapRange'); cm.inputs['From Min'].default_value = 0.77; cm.inputs['From Max'].default_value = 0.87
        l.new(vl.outputs['Value'], cm.inputs['Value']); l.new(cm.outputs['Result'], gr.inputs['Fac'])
        emis_col = gr.outputs['Color']; emis_str = sm.outputs[0]
    l.new(base_col, bs.inputs['Base Color']); l.new(rough, bs.inputs['Roughness'])
    if metal is not None: l.new(metal, bs.inputs['Metallic'])
    if emis_col is not None:
        l.new(emis_col, bs.inputs['Emission Color']); l.new(emis_str, bs.inputs['Emission Strength'])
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
    vo = n.new('ShaderNodeTexVoronoi'); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value = 3.6
    nzv = n.new('ShaderNodeTexNoise'); nzv.inputs['Scale'].default_value = 3.0
    mixv = n.new('ShaderNodeMix'); mixv.data_type = 'VECTOR'; mixv.inputs['Factor'].default_value = 0.4
    l.new(tc.outputs['Object'], nzv.inputs['Vector']); l.new(tc.outputs['Object'], mixv.inputs[4]); l.new(nzv.outputs['Color'], mixv.inputs[5])
    l.new(mixv.outputs[1], vo.inputs['Vector'])
    mr = n.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = 0.0; mr.inputs['From Max'].default_value = 0.16
    mr.inputs['To Min'].default_value = 1.8 * lit; mr.inputs['To Max'].default_value = 0.0
    l.new(vo.outputs['Distance'], mr.inputs['Value'])
    mr2 = n.new('ShaderNodeMapRange'); mr2.inputs['From Max'].default_value = 0.05
    l.new(vo.outputs['Distance'], mr2.inputs['Value'])
    mc = n.new('ShaderNodeMix'); mc.data_type = 'RGBA'
    mc.inputs[6].default_value = (1.0, 0.62, 0.28, 1); mc.inputs[7].default_value = (1.0, 0.28, 0.03, 1)
    l.new(mr2.outputs['Result'], mc.inputs['Factor'])
    sq = n.new('ShaderNodeMath'); sq.operation = 'POWER'; sq.inputs[1].default_value = 2.0
    l.new(mr.outputs['Result'], sq.inputs[0])
    l.new(mc.outputs[2], bs.inputs['Emission Color']); l.new(sq.outputs[0], bs.inputs['Emission Strength'])
    l.new(bs.outputs[0], out.inputs[0]); return m

def plain(name, col, rough=0.8, emit=None, es=0.0):
    m, nt, out = node_mat(name)
    bs = nt.nodes.new('ShaderNodeBsdfPrincipled')
    bs.inputs['Base Color'].default_value = (*col, 1); bs.inputs['Roughness'].default_value = rough
    if emit:
        bs.inputs['Emission Color'].default_value = (*emit, 1); bs.inputs['Emission Strength'].default_value = es
    nt.links.new(bs.outputs[0], out.inputs[0]); return m

LIT = float(kv.get('LIT', 1))
GROOVE_E = float(kv.get('GE', 3.0)) * LIT
M_STONE = shell_mat('stone', 'out'); M_ALLOY = alloy_mat()
M_RIM = shell_mat('rim', 'rim')
M_CORE = plain('core', (1, 0.95, 0.85), 0.3, (1.0, 0.93, 0.80), 12.0 * LIT) if LIT else plain('core_off', (0.06, 0.055, 0.05), 0.9)
M_CORD = plain('cord', (0.13, 0.08, 0.05), 0.9)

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
    vv = Vector(V[k]); bumpy = 1.0 + 0.018 * noise.noise(vv * 2.2) + 0.006 * noise.noise(vv * 9.0)
    v.co = vv * (bumpy - disp[k]); v[gl] = float(G[k])
def owner(p):
    q = p + noise.noise_vector(p * 2.3) * 0.16 + noise.noise_vector(p * 7.0) * 0.04
    best, bi = 1e9, 0
    for i, s in enumerate(seeds):
        d = (q.normalized() - s).length - weights[i]
        if d < best: best, bi = d, i
    return bi
own = []
from collections import Counter
for _ in range(0):
    nb = []
    for f in bm.faces:
        c = Counter(own[g.index] for e in f.edges for g in e.link_faces if g is not f)
        top, cnt = c.most_common(1)[0]
        nb.append(top if cnt >= 2 and top != own[f.index] else own[f.index])
    own = nb

# ---------- 깨진 조각: 두꺼운 껍질(겉구 − 속구)을 울퉁불퉁한 깨짐면으로 잘라 냄 ----------
# 겉구 = 홈 판 bm, 속구 = 반지름 0.76 구(검은 합금 안면). 이웃 두 조각은 같은 깨짐면을 나눠 가져 꼭 맞물린다.
me_out = bpy.data.meshes.new('outer'); bm.to_mesh(me_out); bm.free()
for p_ in me_out.polygons: p_.use_smooth = True
me_out.materials.append(M_STONE)
def make_obj(me, name):
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); return ob
outer = make_obj(me_out, 'outer')
bin_ = bmesh.new(); bmesh.ops.create_icosphere(bin_, subdivisions=5, radius=0.76)
for v in bin_.verts: v.co = v.co * (1.0 + 0.01 * noise.noise(v.co * 4))
bmesh.ops.reverse_faces(bin_, faces=bin_.faces)  # 안쪽을 보게 하지 않음(불리언이 판단) — 아래서 다시 뒤집음
bmesh.ops.reverse_faces(bin_, faces=bin_.faces)
me_in = bpy.data.meshes.new('inner'); bin_.to_mesh(me_in); bin_.free(); me_in.materials.append(M_ALLOY)
for p_ in me_in.polygons: p_.use_smooth = True
inner = make_obj(me_in, 'inner')
def apply_bool(ob, other, op):
    md = ob.modifiers.new('b', 'BOOLEAN'); md.operation = op; md.object = other; md.solver = 'EXACT'; md.material_mode = 'TRANSFER'
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.modifier_apply(modifier=md.name)
apply_bool(outer, inner, 'DIFFERENCE')
inner.hide_render = True

def crack_slab(nrm, c, side, seed):
    """nrm·x = c 근처의 울퉁불퉁한 면에서 side 쪽으로 두께 3인 판. 이웃끼리 같은 면(같은 잡음)."""
    bmc = bmesh.new()
    bmesh.ops.create_grid(bmc, x_segments=120, y_segments=120, size=1.6)
    up = Vector((0, 0, 1)) if abs(nrm.z) < 0.9 else Vector((1, 0, 0))
    u = nrm.cross(up).normalized(); w = nrm.cross(u).normalized()
    for v in bmc.verts:
        x, y = v.co.x, v.co.y
        pw_ = u * x + w * y
        h = 0.085 * noise.noise(pw_ * 2.2 + Vector((seed, 0, 0))) + 0.03 * noise.noise(pw_ * 7.5 + Vector((0, seed, 0))) \
            + 0.01 * noise.noise(pw_ * 22.0)
        v.co = pw_ + nrm * (c + h)
    # side 쪽으로 밀어 두꺼운 판
    ext = bmesh.ops.extrude_face_region(bmc, geom=bmc.faces[:])
    for e in ext['geom']:
        if isinstance(e, bmesh.types.BMVert): e.co += nrm * 3.0 * side
    bmesh.ops.recalc_face_normals(bmc, faces=bmc.faces[:])
    mc = bpy.data.meshes.new('slab'); bmc.to_mesh(mc); bmc.free(); mc.materials.append(M_RIM)
    return make_obj(mc, 'slab')

pieces = []
for i, s in enumerate(seeds):
    ob = outer.copy(); ob.data = outer.data.copy(); ob.name = f'shell{i}'; sc.collection.objects.link(ob)
    for j, sj in enumerate(seeds):
        if j == i: continue
        a_, b_ = min(i, j), max(i, j)
        nrm = (seeds[a_] - seeds[b_]).normalized()           # a 쪽을 향함
        c = -(weights[a_] - weights[b_]) * 0.35
        slab = crack_slab(nrm, c, 1 if i == a_ else -1, a_ * 7.3 + b_ * 1.9)
        apply_bool(ob, slab, 'INTERSECT')
        bpy.data.objects.remove(slab)
    for m_ in (M_ALLOY, M_RIM):
        if m_.name not in [mm.name for mm in ob.data.materials if mm]: ob.data.materials.append(m_)
    pieces.append((ob, s, i))
bpy.data.objects.remove(outer); bpy.data.objects.remove(inner)

# ---------- 벌리기 ----------
amt = [0.5, 0.75, 1.0, 0.6]
for ob, s, i in pieces:
    d = s * OPEN * amt[i]
    ax = s.cross(Vector((0, 0, 1))).normalized() if abs(s.z) < .95 else Vector((1, 0, 0))
    ob.matrix_world = Matrix.Translation(d) @ Matrix.Rotation(OPEN * 0.35 * TILT * random.uniform(.6, 1.2), 4, ax)

# ---------- 핵 ----------
CORE = int(kv.get('CORE', 2))
if CORE == 1:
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

else:
    # 핵 2판: 공이 아니라 터진 덩어리. 속 = 희게 달아오른 울퉁불퉁한 심, 겉 = 검게 식은 두꺼운 딱지.
    # 딱지는 진짜로 쪼개져 들떠 있고(틈 = 지운 면 + 두께), 틈 벽은 안쪽부터 흰빛 → 금 → 주황 → 검붉은 잿불로 식는다.
    # 카메라 쪽 한 칸은 터져 나가 속이 드러나고, 그 조각 몇 개가 껍질 쪽으로 떠 있다.
    rng = random.Random(SEED * 31 + 7)
    def lump(ob, amp, sc_, seed):
        for v in ob.data.vertices:
            p_ = v.co.normalized()
            n1 = noise.noise(p_ * sc_ + Vector((seed, seed * 0.7, 1.3)))
            n2 = noise.noise(p_ * sc_ * 2.7 + Vector((2.1, seed, 0.4)))
            v.co = v.co * (1 + amp * n1 + amp * 0.35 * n2)
    # 속 심
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=0.33)
    core = bpy.context.active_object; core.name = 'core_heart'
    lump(core, 0.16, 2.2, 3.0); bpy.ops.object.shade_smooth()
    def heart_mat(lit):
        """녹은 심: 굳어 가는 검붉은 잔금 사이로 금빛, 가장 깊고 카메라 쪽 몇 곳만 흰빛."""
        m, nt, out = node_mat('heart'); n = nt.nodes; l = nt.links
        bs = n.new('ShaderNodeBsdfPrincipled'); bs.inputs['Base Color'].default_value = (0.04, 0.03, 0.025, 1)
        bs.inputs['Roughness'].default_value = 0.5
        tc = n.new('ShaderNodeTexCoord')
        nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 4.0; nz.inputs['Detail'].default_value = 8
        l.new(tc.outputs['Object'], nz.inputs['Vector'])
        hw = n.new('ShaderNodeMix'); hw.data_type = 'VECTOR'; hw.inputs['Factor'].default_value = 0.45
        l.new(tc.outputs['Object'], hw.inputs[4]); l.new(nz.outputs['Color'], hw.inputs[5])
        hv = n.new('ShaderNodeTexVoronoi'); hv.feature = 'DISTANCE_TO_EDGE'; hv.inputs['Scale'].default_value = 4.5
        l.new(hw.outputs[1], hv.inputs['Vector'])
        hm = n.new('ShaderNodeMapRange'); hm.inputs['From Min'].default_value = 0.0; hm.inputs['From Max'].default_value = 0.18
        l.new(hv.outputs['Distance'], hm.inputs['Value'])          # 0 = 굳은 잔금, 1 = 칸 가운데(뜨거움)
        nrm = n.new('ShaderNodeVectorMath'); nrm.operation = 'NORMALIZE'; l.new(tc.outputs['Object'], nrm.inputs[0])
        dp = n.new('ShaderNodeVectorMath'); dp.operation = 'DOT_PRODUCT'; dp.inputs[1].default_value = tuple(burst_dir)
        l.new(nrm.outputs[0], dp.inputs[0])
        # fac = 0.5*칸 + 0.35*잡음 + 0.25*터진 쪽
        f1 = n.new('ShaderNodeMath'); f1.operation = 'MULTIPLY_ADD'; f1.inputs[1].default_value = 0.5
        l.new(hm.outputs['Result'], f1.inputs[0])
        f2 = n.new('ShaderNodeMath'); f2.operation = 'MULTIPLY_ADD'; f2.inputs[1].default_value = 0.35
        l.new(nz.outputs['Fac'], f2.inputs[0]); l.new(f2.outputs[0], f1.inputs[2])
        f3 = n.new('ShaderNodeMath'); f3.operation = 'MULTIPLY'; f3.inputs[1].default_value = 0.25
        l.new(dp.outputs['Value'], f3.inputs[0]); l.new(f3.outputs[0], f2.inputs[2])
        ramp = n.new('ShaderNodeValToRGB'); r = ramp.color_ramp
        r.elements[0].position = 0.35; r.elements[0].color = (0.18, 0.015, 0.004, 1)
        r.elements.new(0.52).color = (0.85, 0.16, 0.015, 1)
        r.elements.new(0.68).color = (1.0, 0.42, 0.06, 1)
        r.elements.new(0.82).color = (1.0, 0.68, 0.22, 1)
        r.elements[-1].position = 0.97; r.elements[-1].color = (1.0, 0.93, 0.8, 1)
        l.new(f1.outputs[0], ramp.inputs['Fac'])
        cl = n.new('ShaderNodeMath'); cl.operation = 'SUBTRACT'; cl.inputs[1].default_value = 0.3; cl.use_clamp = True
        l.new(f1.outputs[0], cl.inputs[0])
        pw = n.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 2.2
        l.new(cl.outputs[0], pw.inputs[0])
        st = n.new('ShaderNodeMath'); st.operation = 'MULTIPLY'; st.inputs[1].default_value = float(kv.get('HE', 4.0)) * 4.0 * lit
        l.new(pw.outputs[0], st.inputs[0])
        bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.6; l.new(hm.outputs['Result'], bp.inputs['Height'])
        l.new(bp.outputs[0], bs.inputs['Normal'])
        l.new(ramp.outputs['Color'], bs.inputs['Emission Color']); l.new(st.outputs[0], bs.inputs['Emission Strength'])
        l.new(bs.outputs[0], out.inputs[0]); return m
    burst_dir = (CAMV + Vector((0.25, 0.1, 0.35))).normalized()
    core.data.materials.append(heart_mat(LIT))

    def crust_out_mat(lit):
        """식은 딱지 겉: 검은 현무암 결(스캔 돌을 더 어둡고 거칠게) + 아주 가는 잔금에 검붉은 잿불."""
        m, nt, out = node_mat('crust_out'); n = nt.nodes; l = nt.links
        bs = n.new('ShaderNodeBsdfPrincipled')
        tc = n.new('ShaderNodeTexCoord')
        mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (3.2, 3.2, 3.2); l.new(tc.outputs['Object'], mp.inputs['Vector'])
        dif = img(nt, 'ancient_stone_diff', vec=mp.outputs[0]); nor = img(nt, 'ancient_stone_nor', 'Non-Color', mp.outputs[0])
        dk = n.new('ShaderNodeMix'); dk.data_type = 'RGBA'; dk.blend_type = 'MULTIPLY'; dk.inputs['Factor'].default_value = 1
        l.new(dif.outputs['Color'], dk.inputs[6]); dk.inputs[7].default_value = (0.22, 0.2, 0.19, 1)
        l.new(dk.outputs[2], bs.inputs['Base Color']); bs.inputs['Roughness'].default_value = 0.82
        nm = n.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 1.4; l.new(nor.outputs['Color'], nm.inputs['Color'])
        # 굳은 용암 주름(큰 결)
        nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 9; nz.inputs['Detail'].default_value = 10; nz.inputs['Distortion'].default_value = 1.2
        l.new(tc.outputs['Object'], nz.inputs['Vector'])
        bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.6; bp.inputs['Distance'].default_value = 0.02
        l.new(nz.outputs['Fac'], bp.inputs['Height']); l.new(nm.outputs[0], bp.inputs['Normal']); l.new(bp.outputs[0], bs.inputs['Normal'])
        # 잔금 잿불
        vo = n.new('ShaderNodeTexVoronoi'); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value = 7
        l.new(tc.outputs['Object'], vo.inputs['Vector'])
        mr = n.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = 0.0; mr.inputs['From Max'].default_value = 0.025
        mr.inputs['To Min'].default_value = 0.0; mr.inputs['To Max'].default_value = 0.0
        l.new(vo.outputs['Distance'], mr.inputs['Value'])
        nz2 = n.new('ShaderNodeTexNoise'); nz2.inputs['Scale'].default_value = 4
        l.new(tc.outputs['Object'], nz2.inputs['Vector'])
        gate = n.new('ShaderNodeMapRange'); gate.inputs['From Min'].default_value = 0.58; gate.inputs['From Max'].default_value = 0.68
        l.new(nz2.outputs['Fac'], gate.inputs['Value'])
        mu = n.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'; l.new(mr.outputs['Result'], mu.inputs[0]); l.new(gate.outputs['Result'], mu.inputs[1])
        bs.inputs['Emission Color'].default_value = (0.75, 0.10, 0.015, 1); l.new(mu.outputs[0], bs.inputs['Emission Strength'])
        l.new(bs.outputs[0], out.inputs[0]); return m

    def crack_mat(lit):
        """틈 벽·딱지 안쪽: 깊을수록(반지름이 작을수록) 뜨겁게 — 흰 → 금 → 주황 → 검붉은 잿불."""
        m, nt, out = node_mat('crack'); n = nt.nodes; l = nt.links
        bs = n.new('ShaderNodeBsdfPrincipled'); bs.inputs['Base Color'].default_value = (0.04, 0.03, 0.025, 1)
        bs.inputs['Roughness'].default_value = 0.6
        tc = n.new('ShaderNodeTexCoord')
        ln = n.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; l.new(tc.outputs['Object'], ln.inputs[0])
        nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 18; l.new(tc.outputs['Object'], nz.inputs['Vector'])
        jit = n.new('ShaderNodeMath'); jit.operation = 'MULTIPLY_ADD'; jit.inputs[1].default_value = 0.05
        l.new(nz.outputs['Fac'], jit.inputs[0]); l.new(ln.outputs['Value'], jit.inputs[2])
        t = n.new('ShaderNodeMapRange'); t.inputs['From Min'].default_value = 0.41; t.inputs['From Max'].default_value = 0.53
        l.new(jit.outputs[0], t.inputs['Value'])
        ramp = n.new('ShaderNodeValToRGB'); r = ramp.color_ramp
        r.elements[0].position = 0.0; r.elements[0].color = (1.0, 0.62, 0.22, 1)
        r.elements.new(0.22).color = (1.0, 0.40, 0.06, 1)
        r.elements.new(0.55).color = (0.8, 0.14, 0.015, 1)
        r.elements[-1].position = 0.9; r.elements[-1].color = (0.35, 0.03, 0.005, 1)
        l.new(t.outputs['Result'], ramp.inputs['Fac'])
        st = n.new('ShaderNodeFloatCurve'); l.new(t.outputs['Result'], st.inputs['Value'])
        cv = st.mapping.curves[0]; cv.points[0].location = (0, 1); cv.points[1].location = (1, 0.0)
        cv.points.new(0.35, 0.35); cv.points.new(0.7, 0.06); st.mapping.update()
        sm = n.new('ShaderNodeMath'); sm.operation = 'MULTIPLY'; sm.inputs[1].default_value = float(kv.get('CRKE', 4.0)) * lit
        l.new(st.outputs['Value'], sm.inputs[0])
        l.new(ramp.outputs['Color'], bs.inputs['Emission Color']); l.new(sm.outputs[0], bs.inputs['Emission Strength'])
        l.new(bs.outputs[0], out.inputs[0]); return m

    # 딱지: 껍질과 같은 방법(잡음 판 불리언)으로 진짜 쪼갠다. 바깥 덩어리 − 안 덩어리 = 두꺼운 딱지,
    # 칸마다 이웃과의 울퉁불퉁한 경계 판으로 INTERSECT → 깨진 면은 틈 재질(깊을수록 뜨거움).
    R_CR = 0.50
    M_COUT = crust_out_mat(LIT); M_CRK = crack_mat(LIT)
    def lumpy_obj(name, r, sub, mat):
        bmq = bmesh.new(); bmesh.ops.create_icosphere(bmq, subdivisions=sub, radius=r)
        for v in bmq.verts:
            p_ = v.co.normalized()
            v.co = v.co * (1 + 0.09 * noise.noise(p_ * 2.2 + Vector((3.0, 2.1, 1.3))) + 0.03 * noise.noise(p_ * 6.0 + Vector((2.1, 3.0, 0.4))))
        mq = bpy.data.meshes.new(name); bmq.to_mesh(mq); bmq.free(); mq.materials.append(mat)
        for p_ in mq.polygons: p_.use_smooth = True
        return make_obj(mq, name)
    c_out = lumpy_obj('crust_out', R_CR, 5, M_COUT)
    c_in = lumpy_obj('crust_in', R_CR - 0.08, 4, M_CRK)
    apply_bool(c_out, c_in, 'DIFFERENCE'); bpy.data.objects.remove(c_in)
    NC = int(kv.get('CELLS', 10))
    cs = []
    ga = math.pi * (3 - math.sqrt(5))
    for k in range(NC):
        y = 1 - 2 * (k + 0.5) / NC; rr = math.sqrt(1 - y * y); th = ga * k
        v = Vector((math.cos(th) * rr, y, math.sin(th) * rr)) + Vector((rng.gauss(0, .15), rng.gauss(0, .15), rng.gauss(0, .15)))
        cs.append(v.normalized())
    burst_dir = (CAMV + Vector((0.25, 0.1, 0.35))).normalized()
    bi = max(range(NC), key=lambda k: cs[k].dot(burst_dir)); cs[bi] = burst_dir
    def small_slab(nrm, side, seed):
        bmc = bmesh.new(); bmesh.ops.create_grid(bmc, x_segments=90, y_segments=90, size=0.75)
        up = Vector((0, 0, 1)) if abs(nrm.z) < 0.9 else Vector((1, 0, 0))
        u = nrm.cross(up).normalized(); w = nrm.cross(u).normalized()
        for v in bmc.verts:
            pw_ = u * v.co.x + w * v.co.y
            h = 0.04 * noise.noise(pw_ * 4.5 + Vector((seed, 0, 0))) + 0.014 * noise.noise(pw_ * 14.0 + Vector((0, seed, 0)))
            v.co = pw_ + nrm * h
        ext = bmesh.ops.extrude_face_region(bmc, geom=bmc.faces[:])
        for e in ext['geom']:
            if isinstance(e, bmesh.types.BMVert): e.co += nrm * 1.5 * side
        bmesh.ops.recalc_face_normals(bmc, faces=bmc.faces[:])
        mc = bpy.data.meshes.new('cslab'); bmc.to_mesh(mc); bmc.free(); mc.materials.append(M_CRK)
        return make_obj(mc, 'cslab')
    plates = []
    for i in range(NC):
        ob = c_out.copy(); ob.data = c_out.data.copy(); ob.name = f'core_plate{i}'; sc.collection.objects.link(ob)
        for j in range(NC):
            if j == i or cs[i].dot(cs[j]) < -0.1: continue     # 먼 칸은 경계가 닿지 않음
            a_, b_ = min(i, j), max(i, j)
            nrm = (cs[a_] - cs[b_]).normalized()
            slab = small_slab(nrm, 1 if i == a_ else -1, a_ * 5.1 + b_ * 2.3)
            apply_bool(ob, slab, 'INTERSECT'); bpy.data.objects.remove(slab)
        if M_CRK.name not in [m_.name for m_ in ob.data.materials if m_]: ob.data.materials.append(M_CRK)
        plates.append(ob)
    bpy.data.objects.remove(c_out)
    def ax_of(v_): return v_.cross(Vector((0, 0, 1))).normalized() if abs(v_.z) < .95 else Vector((1, 0, 0))
    for i, ob in enumerate(plates):
        lift = rng.uniform(0.03, 0.055) + 0.05 * max(0.0, cs[i].dot(burst_dir)) ** 2
        ang = rng.uniform(-0.08, 0.08)
        if i == bi: lift, ang = float(kv.get('BLIFT', 0.2)), float(kv.get('BANG', 0.75))
        ck = cs[i] * R_CR
        mv = cs[i] * lift
        if i == bi:   # 뚜껑처럼 위로 젖혀져 날아가 속이 카메라 쪽으로 드러남
            mv = (cs[i] * 0.45 + Vector((0, 0, 1)) + _t1 * float(kv.get('BSIDE', 0.0))).normalized() * lift
        ob.matrix_world = Matrix.Translation(mv) @ Matrix.Translation(ck) @ Matrix.Rotation(ang, 4, ax_of(cs[i])) @ Matrix.Translation(-ck)
    # 터져 나간 칸의 조각들: 속 쪽 면이 아직 달아오른 작은 딱지 덩이
    tb = burst_dir.cross(Vector((0, 0, 1))).normalized(); tc2 = burst_dir.cross(tb).normalized()
    for k in range(int(kv.get('FRAGS', 4))):
        a_ = rng.uniform(0, 2 * math.pi); rad = rng.uniform(0.22, 0.34)
        pos = burst_dir * rng.uniform(0.66, 0.95) + (tb * math.cos(a_) + tc2 * math.sin(a_)) * rad
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rng.uniform(0.025, 0.06), location=pos)
        fr = bpy.context.active_object; fr.name = f'core_frag{k}'
        fr.scale = (1.0, rng.uniform(.5, .8), rng.uniform(.3, .55)); fr.rotation_euler = (rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3))
        lump(fr, 0.25, 3.0, k)
        fr.data.materials.append(crust_out_mat(LIT))
    if LIT and int(kv.get('CLIGHT', 1)):
        bpy.ops.object.light_add(type='POINT', location=burst_dir * 0.2); pl = bpy.context.active_object
        pl.data.energy = 0.0; pl.data.color = (1.0, 0.6, 0.25); pl.data.shadow_soft_size = 0.25
        bpy.ops.object.light_add(type='POINT', location=burst_dir * 0.62); pl2 = bpy.context.active_object
        pl2.data.energy = 60; pl2.data.color = (1.0, 0.45, 0.12); pl2.data.shadow_soft_size = 0.2

if int(kv.get('ONLYCORE', 0)):
    for ob_, _s, _i in pieces: ob_.hide_render = True

# ---------- 감은 끈 (세라가 지녀 온 손때) ----------
if CORD:
    ob, s, i = pieces[0]
    c0 = ob.matrix_world.translation
    up = Vector((0, 0, 1)); t1 = s.cross(up).normalized(); t2 = s.cross(t1).normalized()
    for k in range(3):
        base = []
        N = 220; span = math.radians(165)
        for j in range(N):
            a = -span / 2 + span * j / (N - 1)
            dirv = (s * math.cos(a) + t1 * math.sin(a)).normalized()
            off = t2 * (k * 0.062 - 0.062 + 0.01 * math.sin(j * 0.11 + k))
            base.append(c0 + (dirv + off).normalized() * 1.03)
        for q in range(2):   # 두 가닥 꼬임
            cu = bpy.data.curves.new(f'cord{k}{q}', 'CURVE'); cu.dimensions = '3D'
            sp = cu.splines.new('POLY'); sp.points.add(N - 1)
            for j in range(N):
                B = base[j]; T = (base[min(j + 1, N - 1)] - base[max(j - 1, 0)]).normalized()
                outv = (B - c0).normalized(); side = T.cross(outv).normalized()
                ph = j * 0.85 + q * math.pi
                p = B + (outv * math.cos(ph) + side * math.sin(ph)) * 0.011
                sp.points[j].co = (*p, 1)
            cu.bevel_depth = 0.0125; cu.bevel_resolution = 3; cu.use_fill_caps = True
            co = bpy.data.objects.new(f'cord{k}{q}', cu); sc.collection.objects.link(co); co.data.materials.append(M_CORD)

if CORD:
    # 매듭: 끈 셋이 모이는 곳에 뭉친 덩이, 해진 끝 몇 가닥
    a = math.radians(70)
    kp = c0 + (s * math.cos(a) + t1 * math.sin(a)).normalized() * 1.05
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.055, location=kp)
    kn = bpy.context.active_object; kn.scale = (1.0, 0.7, 0.8); kn.data.materials.append(M_CORD)
    dk = kn.modifiers.new('d', 'DISPLACE'); tx = bpy.data.textures.new('kn', 'CLOUDS'); tx.noise_scale = 0.03; dk.texture = tx; dk.strength = 0.02
    outv = (kp - c0).normalized()
    for f in range(5):
        cu = bpy.data.curves.new(f'fray{f}', 'CURVE'); cu.dimensions = '3D'
        sp = cu.splines.new('POLY'); sp.points.add(5)
        dirf = (outv * 0.6 + Vector((random.gauss(0, .5), random.gauss(0, .5), -0.8))).normalized()
        for j in range(6):
            p = kp + dirf * (0.025 * j) + Vector((0, 0, -0.004 * j * j))
            sp.points[j].co = (*p, 1); sp.points[j].radius = 1.0 - j / 6
        cu.bevel_depth = 0.006; cu.bevel_resolution = 1
        fo = bpy.data.objects.new(f'fray{f}', cu); sc.collection.objects.link(fo); fo.data.materials.append(M_CORD)

# ---------- 불씨 (틈에서 새어 나옴) ----------
if LIT:
    M_SPARK = plain('spark', (1, 0.6, 0.2), 0.5, (1.0, 0.42, 0.08), 18.0)
    for k in range(int(kv.get('SPARKS', 24))):
        d = (CAMV * random.uniform(0.2, 1.0) + Vector((random.gauss(0, .6), random.gauss(0, .6), random.gauss(0, .6)))).normalized()
        r = random.uniform(0.6, 1.15) * (1 + OPEN * 0.5)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.004, 0.013), location=d * r)
        sp_ = bpy.context.active_object; sp_.data.materials.append(M_SPARK)

# ---------- 조명·카메라 ----------
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.012, 0.012, 0.013, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 1.0
def area(loc, energy, col, size):
    bpy.ops.object.light_add(type='AREA', location=loc); L = bpy.context.active_object
    L.data.energy = energy; L.data.color = col; L.data.size = size
    L.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
area((-4, -5, 5), 900, (0.95, 0.92, 0.88), 4)     # 키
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
sc.view_settings.view_transform = kv.get('VT', 'Khronos PBR Neutral')
if sc.view_settings.view_transform == 'AgX': sc.view_settings.look = 'AgX - Medium High Contrast'
sc.render.image_settings.file_format = 'PNG'
sc.render.filepath = OUT + '.png'
bpy.ops.render.render(write_still=True)
if int(kv.get('GLB', 0)):
    bpy.ops.export_scene.gltf(filepath=OUT + '.glb', export_format='GLB', use_selection=False, export_lights=False, export_cameras=False)
print('done', OUT)
