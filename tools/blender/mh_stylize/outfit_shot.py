"""게임 주인공 옷(hero_mh.glb: 누빔 웃옷·두건 깃·무릎 보호대·장화)에 로아풍 칠한 메타휴먼 머리를 얹는다.
mh_render.py 안에서 OUTFIT=1 일 때 불린다."""
import bpy, math, os
import numpy as np
from mathutils import Vector, Matrix

HERO = os.environ.get('HERO_GLB', '/home/user/abyss-rune/game/assets/characters/hero_mh.glb')
COL = {'hero_tunic': ((0.028, 0.038, 0.045), 0.75, 0), 'hero_trousers': ((0.018, 0.016, 0.015), 0.8, 0),
       'hero_leather': ((0.055, 0.03, 0.016), 0.45, 0), 'hero_strap': ((0.025, 0.016, 0.01), 0.5, 0),
       'hero_cowl': ((0.07, 0.03, 0.025), 0.85, 0), 'hero_iron': ((0.2, 0.2, 0.22), 0.4, 0.85),
       'hero_cloak': ((0.07, 0.055, 0.05), 0.85, 0), 'hero_mh_skin': ((0.62, 0.43, 0.34), 0.5, 0)}

def arms_down(arm, upn='upperarm_', lon='lowerarm_', hn='hand_', spread=0.2):
    bpy.context.view_layer.objects.active = arm
    for side, sg in (('l', 1), ('r', -1)):
        pb = arm.pose.bones.get(upn + side); lb = arm.pose.bones.get(lon + side); hb = arm.pose.bones.get(hn + side)
        if not pb or not lb: continue
        bpy.context.view_layer.update()
        h = pb.head.copy(); e = lb.head.copy()
        q = (e - h).normalized().rotation_difference(Vector((spread * sg, 0.03, -1)).normalized())
        pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ pb.matrix
        bpy.context.view_layer.update()
        if hb:
            h2 = lb.head.copy(); hd = hb.head.copy()
            q2 = (hd - h2).normalized().rotation_difference(Vector((0.1 * sg, -0.22, -1)).normalized())
            lb.matrix = Matrix.Translation(h2) @ q2.to_matrix().to_4x4() @ Matrix.Translation(-h2) @ lb.matrix
            bpy.context.view_layer.update()

def build(sc, face, eye_z, eyeL):
    dg = bpy.context.evaluated_depsgraph_get()
    mharm = bpy.data.objects.get('root.001')
    mh_neck = (mharm.matrix_world @ mharm.pose.bones['neck_01'].head) if mharm else None
    mh_head = (mharm.matrix_world @ mharm.pose.bones['head'].head) if mharm else None
    # 머리 쪽 물체를 굳혀서(변형 적용) 따로 떼어 냄
    heads = []
    for o in list(bpy.data.objects):
        if o.type != 'MESH' or o.name.startswith('BodyMesh') or o.name.startswith('cl_'): continue
        ev = o.evaluated_get(dg); me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
        mw = o.matrix_world.copy()
        o.modifiers.clear(); o.parent = None; o.data = me; o.matrix_world = mw
        heads.append(o)
    for o in list(bpy.data.objects):
        if o.name.startswith('BodyMesh') or o.type == 'ARMATURE': bpy.data.objects.remove(o, do_unlink=True)
    top = max((o.matrix_world @ v.co).z for o in heads for v in o.data.vertices if 'Hair' not in o.name)
    # 게임 주인공 옷
    bpy.ops.import_scene.gltf(filepath=HERO)
    for o in list(bpy.data.objects):
        if o.name.startswith('Icosphere'): bpy.data.objects.remove(o, do_unlink=True)
    harm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    hb = harm.pose.bones
    h_neck = harm.matrix_world @ hb['neck_01'].head; h_head = harm.matrix_world @ hb['Head'].head
    hero = [o for o in bpy.data.objects if o.type == 'MESH' and o not in heads][0]
    hv = np.array([hero.matrix_world @ v.co for v in hero.data.vertices])
    mats = [m.name for m in hero.data.materials]
    pm = np.array([p.material_index for p in hero.data.polygons])
    skin_i = mats.index('hero_mh_skin') if 'hero_mh_skin' in mats else -1
    h_top = hv[:, 2].max()
    # 크기: 머리뼈~정수리 길이를 맞춤
    s = float(os.environ.get('HEAD_S', 0)) or (h_top - h_head.z) / (top - mh_head.z)
    print('OUTFIT s', s, 'mh_head', mh_head, 'h_head', h_head, 'h_top', h_top, 'mh_top', top)
    T = Matrix.Translation(h_head + Vector((0, float(os.environ.get('HEAD_DY', 0.0)), float(os.environ.get('HEAD_DZ', 0.0))))) @ Matrix.Scale(s, 4) @ Matrix.Translation(-mh_head)
    for o in heads: o.matrix_world = T @ o.matrix_world
    # 옛 머리 지우기: 머리카락·눈 재질 면, 목 위 피부 면
    import bmesh
    bm = bmesh.new(); bm.from_mesh(hero.data); bm.faces.ensure_lookup_table()
    cut = h_neck.z + 0.4 * (h_head.z - h_neck.z)
    kill = []
    Mw = hero.matrix_world
    for f in bm.faces:
        nm = mats[f.material_index]
        if nm in ('hero_mh_hair', 'hero_mh_eyes'): kill.append(f); continue
        if nm == 'hero_mh_skin' and (Mw @ f.calc_center_median()).z > cut: kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context='FACES'); bm.to_mesh(hero.data); bm.free()
    # MH 얼굴 목 아래는 깃 속으로 — 너무 내려온 곳 잘라 냄
    for o in heads:
        if 'Hair' in o.name: continue
        bm = bmesh.new(); bm.from_mesh(o.data)
        dv = [v for v in bm.verts if (o.matrix_world @ v.co).z < h_neck.z - 0.03]
        bmesh.ops.delete(bm, geom=dv, context='VERTS'); bm.to_mesh(o.data); bm.free()
    # 칠한 듯한 단색 재질
    for i, m in enumerate(hero.data.materials):
        c = COL.get(m.name)
        if not c: continue
        nm = bpy.data.materials.new(m.name + '_p'); nm.use_nodes = True
        b = nm.node_tree.nodes['Principled BSDF']
        b.inputs['Base Color'].default_value = (*c[0], 1); b.inputs['Roughness'].default_value = c[1]; b.inputs['Metallic'].default_value = c[2]
        if m.name == 'hero_mh_skin':
            b.inputs['Subsurface Weight'].default_value = 0.2; b.inputs['Subsurface Radius'].default_value = (0.8, 0.3, 0.2)
        hero.data.materials[i] = nm
    arms_down(harm)
    return h_head.z + 0.08
