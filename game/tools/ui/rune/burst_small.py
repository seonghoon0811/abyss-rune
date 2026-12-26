"""폭발의 룬 원본(묶음 여러 개, 5MB)을 다른 열한 룬과 같은 규칙으로 줄인다: 정점 색 R = 빛, G = 켜지는 단/3, 재질 g_core·g_stone·g_alloy.
/tmp/bpyenv/bin/python -I burst_small.py <burst-원본.glb> <burst.glb> [삼각형 수]"""
import bpy, sys
import numpy as np
src, out = sys.argv[1], sys.argv[2]; TRIS = int(sys.argv[3]) if len(sys.argv) > 3 else 5200
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
KIND = {'heart': 'core', 'crack': 'core', 'alloy': 'alloy', 'rim': 'alloy', 'cord': 'alloy'}
new = {}
for k, (c, m, r) in {'core': ((1, .62, .25), 0, .6), 'stone': ((.10, .095, .09), 0, .75), 'alloy': ((.17, .16, .15), .85, .4)}.items():
    t = bpy.data.materials.new('g_' + k); t.use_nodes = True; b = t.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = m; b.inputs['Roughness'].default_value = r; new[k] = t
import bmesh
obs = []
for o in list(bpy.context.scene.objects):
    # 불티·올 풀린 실은 게임 크기에서 안 보이므로 뺌
    if o.type != 'MESH' or o.data.materials[0].name.startswith('spark') or o.name.startswith('fray') or (o.name.startswith('Icosphere')):
        if o.type == 'MESH': bpy.data.objects.remove(o)
        continue
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(o.data); bm.free()
    o.data.polygons.foreach_set('use_smooth', np.ones(len(o.data.polygons), bool)); obs.append(o)
heart = next(o for o in obs if o.name == 'core_heart')
hp = np.array([heart.matrix_world @ v.co for v in heart.data.vertices]); hc = hp.mean(0); hr = np.linalg.norm(hp - hc, axis=1).mean()
tot = {}
grp = lambda o: 'shell' if o.name.startswith('shell') else 'cord' if o.name.startswith('cord') else 'core'
for o in obs: tot[grp(o)] = tot.get(grp(o), 0) + len(o.data.polygons)
share = {'shell': .70, 'cord': .08, 'core': .22}
for o in obs:
    me = o.data
    P = np.array([o.matrix_world @ v.co for v in me.vertices]); d = np.maximum(np.linalg.norm(P - hc, axis=1) - hr, 0)
    names = [m.name.split('.')[0] for m in me.materials]
    mi = np.zeros(len(me.polygons), np.int32); me.polygons.foreach_get('material_index', mi)
    R = np.exp(-d / .16) * .55
    G = np.full(len(P), 1 / 3, np.float32)
    if o.name == 'core_heart' or 'crack' in names or o.name.startswith('core_frag'):
        for p, k in zip(me.polygons, mi):
            if names[k] in ('crack', 'heart') : R[list(p.vertices)] = 1.0
            elif o.name.startswith('core_frag'): R[list(p.vertices)] = .75
    if 'rim' in names:      # 껍질이 깨진 안쪽 면 = 단이 오르면 달아오름
        for p, k in zip(me.polygons, mi):
            if names[k] == 'rim':
                v = list(p.vertices); R[v] = np.maximum(R[v], .3 * np.exp(-d[v] / .6)); G[v] = 2 / 3
    c = np.stack([R, G, np.zeros(len(P)), np.ones(len(P))], 1).astype(np.float32)
    me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', c.ravel()); me.color_attributes.render_color_index = 0
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    for i, n in enumerate(names):
        me.materials[i] = new[KIND.get(n, 'core' if o.name.startswith('core_frag') else 'stone')]
    md = o.modifiers.new('d', 'DECIMATE'); md.ratio = min(1.0, TRIS * share[grp(o)] / tot[grp(o)]); o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_yup=True)
