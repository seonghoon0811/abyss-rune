"""로아풍 선택 화면·게임 거리 사진: 덩어리 머리 + 기본 방랑자 옷 + 팔 내린 자세 + 조명.
쓰기: TEXDIR=... (mh_render 환경값 그대로) python mh_render.py 로 만든 재질이 필요해서,
이 스크립트는 mh_render.py 안에서 SELECT=1 일 때 불린다(렌더 직전).
"""
import bpy, math, random, os
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

def build(sc, face, eye_z, eyeL):
    rnd = random.Random(7)
    # ---- 0. MH 머리 카드 빼기
    for o in [o for o in bpy.data.objects if o.name.startswith('Hair_')]:
        bpy.data.objects.remove(o, do_unlink=True)
    # ---- 1. 팔 내리기
    arm = bpy.data.objects.get('root.001')
    if arm:
        bpy.context.view_layer.objects.active = arm
        for side, sg in (('l', 1), ('r', -1)):
            pb = arm.pose.bones.get('upperarm_' + side); lb = arm.pose.bones.get('lowerarm_' + side)
            if not pb or not lb: continue
            bpy.context.view_layer.update()
            h = pb.head.copy(); e = lb.head.copy()
            cur = (e - h).normalized(); tgt = Vector((0.2 * sg, 0.03, -1)).normalized()
            q = cur.rotation_difference(tgt)
            pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ pb.matrix
            bpy.context.view_layer.update()
            # 팔꿈치 살짝 굽힘
            h2 = lb.head.copy(); hd = arm.pose.bones['hand_' + side].head.copy()
            cur2 = (hd - h2).normalized(); tgt2 = Vector((0.12 * sg, -0.25, -1)).normalized()
            q2 = cur2.rotation_difference(tgt2)
            lb.matrix = Matrix.Translation(h2) @ q2.to_matrix().to_4x4() @ Matrix.Translation(-h2) @ lb.matrix
            bpy.context.view_layer.update()
    # ---- 2. 옷
    body = bpy.data.objects.get('BodyMesh_9.001')
    clothes = []
    if body:
        me = body.data; n = len(me.vertices)
        co = np.empty(n * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
        nr = np.empty(n * 3); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3)
        Mw = np.array(body.matrix_world); W = (np.c_[co, np.ones(n)] @ Mw.T)[:, :3]
        gi = {g.index: g.name for g in body.vertex_groups}
        wsum = {}
        def grp(keys):
            out = np.zeros(n)
            for v in me.vertices:
                s = 0.0
                for g in v.groups:
                    nm = gi[g.group]
                    if any(nm.startswith(k) for k in keys): s += g.weight
                out[v.index] = s
            return out
        hand = grp(('hand', 'pinky', 'ring', 'middle', 'index', 'thumb', 'wrist'))
        foot = grp(('foot', 'ball', 'littletoe', 'ringtoe', 'middletoe', 'bigtoe', 'indextoe', 'ankle'))
        z = W[:, 2]
        def make(name, mask, off, col, rough=0.6, sheen=0.0):
            ob = body.copy(); ob.data = me.copy(); ob.name = name; sc.collection.objects.link(ob)
            m2 = ob.data
            c2 = co + nr * off
            m2.vertices.foreach_set('co', c2.ravel())
            import bmesh
            bm = bmesh.new(); bm.from_mesh(m2); bm.verts.ensure_lookup_table()
            kill = [bm.verts[i] for i in np.where(~mask)[0]]
            bmesh.ops.delete(bm, geom=kill, context='VERTS'); bm.to_mesh(m2); bm.free()
            mat = bpy.data.materials.new(name + '_m'); mat.use_nodes = True
            b = mat.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1)
            b.inputs['Roughness'].default_value = rough
            try: b.inputs['Sheen Weight'].default_value = sheen
            except Exception: pass
            m2.materials.clear(); m2.materials.append(mat)
            for p in m2.polygons: p.use_smooth = True
            clothes.append(ob); return ob
        def smooth(ob, f=2.0, it=12):
            m = ob.modifiers.new('ls', 'LAPLACIANSMOOTH'); m.lambda_factor = f; m.iterations = it; m.use_volume_preserve = True
            ob.modifiers.move(len(ob.modifiers) - 1, 0)
        sh = make('cl_shirt', (z > 0.88) & (z < 1.47) & (hand < 0.15), 0.006, (0.03, 0.032, 0.04), 0.7, 0.3)
        coat = make('cl_coat', (z > 0.9) & (z < 1.46) & (hand < 0.02) & ~((np.abs(W[:, 0]) > 0.3) & (z < 1.2)), 0.016, (0.075, 0.05, 0.035), 0.55, 0.2)
        pa = make('cl_pants', (z > 0.3) & (z < 0.99) & (foot < 0.2) & (hand < 0.01) & (np.abs(W[:, 0]) < 0.3), 0.014, (0.045, 0.04, 0.038), 0.75, 0.2)
        bo = make('cl_boots', (z < 0.47) & (hand < 0.01), 0.022, (0.05, 0.032, 0.022), 0.42)
        # 긴 겉옷 자락: 허리 단면에서 무릎까지 원뿔
        import bmesh
        sl = W[(np.abs(z - 0.93) < 0.012) & (hand < 0.01) & (np.abs(W[:, 0]) < 0.3)]
        cy = (sl[:, 1].max() + sl[:, 1].min()) / 2; rx = np.abs(sl[:, 0]).max() + 0.04; ry = (sl[:, 1].max() - sl[:, 1].min()) / 2 + 0.04
        bm = bmesh.new(); rings = []
        for k, (zz, fl) in enumerate(((0.95, 1.0), (0.8, 1.12), (0.62, 1.3), (0.5, 1.42))):
            ring_ = []
            for i in range(48):
                a = 2 * math.pi * i / 48
                open_ = 1.0
                ring_.append(bm.verts.new((math.cos(a) * rx * fl, cy + math.sin(a) * ry * fl * (1.0 if math.sin(a) > 0 else 0.92), zz)))
            rings.append(ring_)
        for r0, r1 in zip(rings[:-1], rings[1:]):
            for i in range(48):
                j = (i + 1) % 48
                # 앞쪽 가운데는 터서 다리가 보이게
                a = 2 * math.pi * (i + 0.5) / 48
                if math.sin(a) < -0.93: continue
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
        skm = bpy.data.meshes.new('skirt'); bm.to_mesh(skm); bm.free()
        sk = bpy.data.objects.new('cl_skirt', skm); sc.collection.objects.link(sk)
        for p_ in skm.polygons: p_.use_smooth = True
        sk.data.materials.append(coat.data.materials[0])
        so = sk.modifiers.new('so', 'SOLIDIFY'); so.thickness = 0.006
        ss_ = sk.modifiers.new('sub', 'SUBSURF'); ss_.levels = 2; ss_.render_levels = 2
        clothes.append(sk)
        def ring(name, zc, rx, ry, thick, h, col, rough=0.5, yoff=0.0):
            bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=thick, major_segments=48, minor_segments=12, location=(0, yoff, zc))
            t = bpy.context.active_object; t.name = name; t.scale = (rx, ry, h)
            mat = bpy.data.materials.new(name + '_m'); mat.use_nodes = True
            b = mat.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough
            t.data.materials.append(mat); bpy.ops.object.shade_smooth(); clothes.append(t); return t
        ring('cl_belt', 0.955, rx + 0.005, ry + 0.005, 0.035, 0.6, (0.05, 0.03, 0.018), 0.4, yoff=cy)
        nl = W[:0] if True else W[(np.abs(z - 1.49) < 0.008) & (np.abs(W[:, 0]) < 0.09)]
        if len(nl):
            ring('cl_scarf', 1.47, np.abs(nl[:, 0]).max() + 0.03, (nl[:, 1].max() - nl[:, 1].min()) / 2 + 0.03, 0.35, 0.6,
                 (0.22, 0.07, 0.06), 0.85, yoff=(nl[:, 1].max() + nl[:, 1].min()) / 2)
    # ---- 3. 덩어리 머리
    me = face.data
    sa = me.attributes.get('scalp')
    fco = np.array([face.matrix_world @ v.co for v in me.vertices])
    mi = np.empty(len(me.polygons), dtype=np.int32); me.polygons.foreach_get('material_index', mi)
    headmat = [i for i, m in enumerate(me.materials) if m and m.name.startswith(('skin', 'head'))]
    polys = [list(p.vertices) for p, m in zip(me.polygons, mi) if m in headmat or True and m == 0]
    bvh = BVHTree.FromPolygons([Vector(v) for v in fco], polys)
    sv = np.zeros(len(me.vertices))
    if sa:
        d = np.empty(len(me.vertices) * 4); sa.data.foreach_get('color', d); sv = d.reshape(-1, 4)[:, 0]
    ztop = fco[:, 2].max(); front_y = eyeL[1]
    cand = np.where((sv > 0.4) | ((fco[:, 2] > eye_z + 0.075) & (fco[:, 1] > front_y + 0.015)))[0]
    cand = [i for i in cand if fco[i, 2] > eye_z + 0.035]
    rnd.shuffle(cand)
    roots = []
    for i in cand:
        p = fco[i]
        if all(np.linalg.norm(p - r) > 0.0062 for r in roots[-900:]):
            roots.append(p)
        if len(roots) > 2200: break
    C = Vector((0.025, fco[:, 1].mean() + 0.025, ztop))
    verts = []; faces = []; ttv = []
    for r in roots:
        p = Vector(r); hit = bvh.find_nearest(p)
        if hit[0] is None: continue
        q0, n0 = hit[0], hit[1]
        rel = p - C
        front = p.y < front_y + 0.05
        side = abs(p.x) > 0.055 and not front
        back = p.y > fco[:, 1].mean() + 0.02
        if front: stopz = eye_z + 0.03 - 0.03 * max(0.0, min(1.0, (0.04 - p.x) / 0.08)) + rnd.uniform(-0.008, 0.008)
        elif back: stopz = eye_z - 0.07 + rnd.uniform(-0.01, 0.02)
        else: stopz = eye_z + 0.012 + rnd.uniform(-0.01, 0.01)
        w0 = rnd.uniform(0.016, 0.026)
        pts = []; nrm = []
        d = Vector(rel); d.z = min(d.z, 0) - 0.02
        if front: d += Vector((-1.1, -0.5, -0.25))
        elif not back: d += Vector((-0.25 * (1 if p.x > 0 else -1) * 0, 0.15, 0))
        step = 0.0065
        for k in range(32):
            hit = bvh.find_nearest(p)
            if hit[0] is None: break
            q, nn = hit[0], hit[1]
            t = k / 31
            off = 0.006 + 0.014 * math.sin(min(1, t * 1.6) * math.pi / 2) - 0.004 * t
            p = q + nn * off
            pts.append(p.copy()); nrm.append(nn.copy())
            if p.z < stopz and k > 3: break
            g = Vector((0, 0, -1)) * (0.4 + 1.2 * t)
            dd = (d.normalized() + g)
            dd = dd - nn * dd.dot(nn)
            if dd.length < 1e-6: break
            d = dd.normalized()
            p = p + d * step
        if len(pts) < 4: continue
        L = len(pts); base = len(verts)
        prof = [(math.cos(a), math.sin(a) * 0.32) for a in np.linspace(0, 2 * math.pi, 7)[:-1]]
        for i, (pp, nn) in enumerate(zip(pts, nrm)):
            tng = (pts[min(i + 1, L - 1)] - pts[max(i - 1, 0)]).normalized()
            s = tng.cross(nn).normalized()
            u = i / (L - 1)
            w = w0 * (0.85 + 0.5 * math.sin(min(1, u * 2.2) * math.pi / 2)) * (1 - u) ** 0.9 + 0.0008
            for a, b in prof:
                verts.append(pp + s * (a * w) + nn * (b * w)); ttv.append(u)
        for i in range(L - 1):
            for j in range(6):
                a = base + i * 6 + j; b = base + i * 6 + (j + 1) % 6
                faces.append((a, b, b + 6, a + 6))
    hm = bpy.data.meshes.new('hairclumps'); hm.from_pydata([tuple(v) for v in verts], [], faces); hm.update()
    for p in hm.polygons: p.use_smooth = True
    at = hm.attributes.new('tt', 'FLOAT', 'POINT'); at.data.foreach_set('value', np.array(ttv, dtype=np.float32))
    ho = bpy.data.objects.new('HairClumps', hm); sc.collection.objects.link(ho)
    mat = bpy.data.materials.new('hairc'); mat.use_nodes = True; nt = mat.node_tree; b = nt.nodes['Principled BSDF']
    a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'tt'
    ramp = nt.nodes.new('ShaderNodeValToRGB'); ramp.color_ramp.elements[0].color = (0.006, 0.005, 0.005, 1); ramp.color_ramp.elements[1].color = (0.022, 0.017, 0.015, 1)
    nt.links.new(a.outputs['Fac'], ramp.inputs[0]); nt.links.new(ramp.outputs[0], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.33; b.inputs['Specular IOR Level'].default_value = 0.6
    try: b.inputs['Coat Weight'].default_value = 0.25; b.inputs['Coat Roughness'].default_value = 0.25
    except Exception: pass
    hm.materials.append(mat)
    sub = ho.modifiers.new('sub', 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
    print('HAIR clumps', len(roots), 'verts', len(verts))
    return clothes


def stage(sc, cen):
    # 바닥·배경
    bpy.ops.mesh.primitive_circle_add(vertices=64, radius=14, fill_type='NGON', location=(0, 0, 0))
    fl = bpy.context.active_object
    m = bpy.data.materials.new('floor'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (0.004, 0.004, 0.005, 1); b.inputs['Roughness'].default_value = 0.9
    fl.data.materials.append(m)
    w = sc.world; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.02, 0.025, 0.035, 1); bg.inputs[1].default_value = 1.0
    for l in [o for o in bpy.data.objects if o.type == 'LIGHT']: bpy.data.objects.remove(l, do_unlink=True)
    def light(name, loc, energy, size, col):
        L = bpy.data.lights.new(name, 'AREA'); L.energy = energy; L.size = size; L.color = col
        ob = bpy.data.objects.new(name, L); sc.collection.objects.link(ob); ob.location = loc
        ob.rotation_euler = (Vector((0, 0, 1.1)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    light('key', (-1.6, -2.2, 2.6), 420, 1.6, (1.0, 0.9, 0.8))
    light('fill', (2.0, -1.8, 1.4), 90, 2.5, (0.75, 0.82, 1.0))
    light('rim', (1.2, 2.2, 2.4), 520, 1.0, (0.6, 0.75, 1.0))
    light('rim2', (-1.4, 2.0, 2.0), 300, 1.0, (1.0, 0.7, 0.45))
