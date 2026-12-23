"""바닥 화로 ember_slab(12-23, 그림 R03): 거칠게 떼어 낸 넓적한 돌 한 덩이 위를 네모나게 파고 불씨를 담았다.
불·불빛·재 바닥은 게임(MapView)이 붙인다. 재질 ruin_block은 이름만(EnvKit.MATS가 질감을 끼운다).

    python3 tools/assets/ember_kit.py      → assets/env/ember_slab.glb
"""
import os
import random

import bpy
import bmesh
from mathutils import Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "env")


def block(bm, at, size, seed, cuts=7, rough=0.055, pan=None):
    """깨진 돌 한 덩이: 모서리는 떨어져 나가고 면은 켜켜이 뜯겼다. pan = (반폭 x, 반폭 y, 깊이) 윗면을 파냄."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.subdivide_edges(b, edges=b.edges[:], cuts=cuts, use_grid_fill=True)
    off = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    for v in b.verts:
        q = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        near = sum(1 for a in range(3) if abs(abs(v.co[a]) - .5) < .02)          # 모서리일수록 많이 떨어져 나간다
        chip = max(0.0, noise.noise(q * 1.7 + off)) * (0.0, 0.0, 0.24, 0.42)[near]
        step = round((noise.noise(Vector((q.x * .8, q.y * .8, q.z * 5)) + off) * .5 + .5) * 4) / 4 - .5   # 켜(층)
        d = q.normalized() if q.length > 0.01 else Vector((0, 0, 1))
        q -= d * chip
        if abs(v.co.z) < .49:
            flat = Vector((q.x, q.y, 0))
            q += flat.normalized() * step * rough * 2.2
        q += noise.noise_vector(q * 3.1 + off) * rough * .6
        if pan and v.co.z > .49 and abs(q.x) < pan[0] and abs(q.y) < pan[1]:
            q.z -= pan[2]
        v.co = q + Vector(at)
    me = bpy.data.meshes.new("t")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(1223)
    bm = bmesh.new()
    block(bm, (0, 0, .2), (1.75, 1.35, .56), 1, 11, pan=(.56, .4, .16))
    for i, (x, y, s) in enumerate(((-1.05, .42, .42), (.98, -.5, .36), (.55, .92, .26), (-.62, -.86, .3), (1.16, .36, .2))):
        block(bm, (x, y, s * .16), (s * rng.uniform(1.1, 1.6), s, s * .7), 10 + i, 3, .04)
    me = bpy.data.meshes.new("ember_slab")
    bm.to_mesh(me)
    me.materials.append(bpy.data.materials.new("ruin_block"))
    ob = bpy.data.objects.new("ember_slab", me)
    bpy.context.scene.collection.objects.link(ob)
    uv = me.uv_layers.new()
    for p in me.polygons:
        p.use_smooth = False
        a = max(range(3), key=lambda k: abs(p.normal[k]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (c[(a + 1) % 3] * .5, c[(a + 2) % 3] * .5)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ember_slab.glb"), export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
    print("ember_slab 삼각형", sum(len(p.vertices) - 2 for p in me.polygons), [round(v, 2) for v in ob.dimensions])


main()
