"""솟구친 돌판 덩어리 굽기(g1.3.56 이펙트 기준 — 재료 '부서진 땅'): Blender로 깨진 땅 덩어리 4종을 만들어 glb 하나로.

g1.3.56 첫 시범에서 볼록 다각형 판이 나무판처럼 보였다 → 진짜 깨진 돌처럼:
  잘게 나눈 공(icosphere)을 납작·길쭉하게 → 두 겹 잡음으로 울퉁불퉁 → 윗면을 평평하게 잘라 '원래 땅 겉'(y 0)을 만들고
  → 평면 줄이기(Decimate planar)로 깨진 면처럼 각지게. 면마다 평평한 그늘.
게임(ground_impact.gd)이 물체 좌표 삼면 투영 흙·돌 질감을 입히고, 땅속이던 아랫단은 달궈졌다 식게 칠한다.
실행: /tmp/bpyenv/bin/python -I tools/fx/build_slabs.py --out assets/fx/slab_chunks.glb
"""
import argparse
import math
import random
import sys

import bpy
import bmesh

ap = argparse.ArgumentParser()
ap.add_argument("--out", required=True)
args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(5)


def make(name, seed, sx, sy, sz):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=1.0, location=(0, 0, 0))
    ob = bpy.context.active_object
    ob.name = name
    ob.scale = (sx, sy, sz)
    bpy.ops.object.transform_apply(scale=True)
    for i, (ttype, size, strength) in enumerate((("VORONOI", 0.55, 0.22), ("CLOUDS", 0.22, 0.08))):
        tex = bpy.data.textures.new("%s_t%d" % (name, i), type=ttype)
        tex.noise_scale = size
        if ttype == "VORONOI":
            tex.distance_metric = "DISTANCE"
        m = ob.modifiers.new("disp%d" % i, "DISPLACE")
        m.texture = tex
        m.strength = strength
        m.mid_level = 0.5
        m.texture_coords = "LOCAL"
        tex_off = random.uniform(-5, 5)
        ob.location = (tex_off, 0, 0)
        bpy.context.view_layer.update()
        with bpy.context.temp_override(object=ob, active_object=ob):
            bpy.ops.object.modifier_apply(modifier=m.name)
        ob.location = (0, 0, 0)
    # 윗면을 평평하게 잘라 '원래 땅 겉'(z 0 → 게임 y 0)을 만든다
    top = sz * 0.35
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, top), plane_no=(0, 0, 1), clear_outer=True)
    edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    for v in bm.verts:
        v.co.z -= top                 # 윗면 = 0
        if abs(v.co.z) < 1e-4:        # 윗면을 살짝 울퉁불퉁하게
            v.co.z += random.uniform(-0.015, 0.015)
    bm.to_mesh(ob.data)
    bm.free()
    m = ob.modifiers.new("dec", "DECIMATE")
    m.decimate_type = "DISSOLVE"
    m.angle_limit = math.radians(9.0)
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.object.modifier_apply(modifier="dec")
    m = ob.modifiers.new("tri", "TRIANGULATE")
    with bpy.context.temp_override(object=ob, active_object=ob):
        bpy.ops.object.modifier_apply(modifier="tri")
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


obs = [
    make("slab_a", 1, 0.72, 0.42, 0.3),
    make("slab_b", 2, 0.6, 0.36, 0.34),
    make("slab_c", 3, 0.85, 0.34, 0.26),
    make("slab_d", 4, 0.48, 0.4, 0.32),
]
for i, ob in enumerate(obs):
    ob.location = (i * 2.5, 0, 0)
    print(ob.name, len(ob.data.polygons), "faces")
bpy.ops.export_scene.gltf(filepath=args.out, export_format="GLB", use_selection=False, export_apply=True,
                          export_normals=True, export_materials="NONE", export_yup=True)
print("saved", args.out)
