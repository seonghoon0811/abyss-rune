"""들판의 흙더미·돌무더기·드러난 바위(12-23 「땅도 작업해」).

전의 흙더미와 돌무더기는 삼각형 700개짜리 미끈한 언덕이라 찰흙으로 보였다. 흙은 덩이져 무너져 내리고, 돌은 모난 면으로 깨져 흙에 박힌다.
dirt_heap · rubble_a · rubble_b  이름과 크기는 그대로(지도와 막힘 자리가 이 크기를 쓴다)
crag_a/b/c   비스듬히 드러난 켜진 암반. 벼랑·고원·숲에서 큰 덩어리로 선다

    python3 tools/assets/heap_kit.py
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ember_kit import OUT, rock  # noqa: E402


def mound(bm, at, rx, ry, h, seed, n=30):
    """덩이진 흙: 가운데가 높고 자락이 길게 흩어진다. 삽날에 밀린 고랑과 흙덩이가 겉에 남는다."""
    off = Vector((seed * 7.3, seed * 3.1, 0))
    grid = {}
    for j in range(n + 1):
        for i in range(n + 1):
            x, y = i / n * 2 - 1, j / n * 2 - 1
            p = Vector((x * rx, y * ry, 0))
            edge = 1 + .28 * noise.noise(Vector((math.atan2(y, x) * 1.3, seed, 0)) + off)
            d = min(1.0, math.hypot(x, y) / (.94 * edge))
            z = h * (1 - d) ** 1.35 * (1 + .3 * noise.noise(p * .7 + off))
            clod = noise.fractal(p * 2.1 + off, .9, 2.0, 3) * .11 + abs(noise.noise(p * 4.6 + off)) * .07
            z += clod * min(1, (1 - d) * 5)
            grid[i, j] = (bm.verts.new((at[0] + p.x, at[1] + p.y, z - (.06 if d >= 1 else 0))), d)
    for j in range(n):
        for i in range(n):
            q = [grid[i, j], grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]]
            if min(v[1] for v in q) < 1:
                bm.faces.new([v[0] for v in q])
    for v in [v for v in bm.verts if not v.link_faces]:
        bm.verts.remove(v)


def stones(bm, spots, seed, flat=.7):
    r = random.Random(seed)
    for k, (x, y, z, w) in enumerate(spots):
        rock(bm, (x, y, z), (w * r.uniform(.8, 1.2), w * r.uniform(.6, .9), w * flat * r.uniform(.7, 1.1)), seed * 31 + k, r.randint(7, 10), w < .26, yaw=r.uniform(0, 6.28), tilt=r.uniform(-.4, .4))


def save(name, parts):
    """parts = [(bm, 재질, 매끈한가)]"""
    me = bpy.data.meshes.new(name)
    all_ = bmesh.new()
    for k, (bm, mat, smooth) in enumerate(parts):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        t = bpy.data.meshes.new("t")
        bm.to_mesh(t)
        bm.free()
        n = len(all_.faces)
        all_.from_mesh(t)
        all_.faces.ensure_lookup_table()
        for f in all_.faces[n:]:
            f.material_index = k
            f.smooth = smooth
        me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    all_.to_mesh(me)
    all_.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    uv = me.uv_layers.new()
    for p in me.polygons:
        a = max(range(3), key=lambda k: abs(p.normal[k]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (c[(a + 1) % 3] * .5, c[(a + 2) % 3] * .5)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
    print(name, "삼각형", len(me.polygons), [round(v, 2) for v in ob.dimensions])


def ring(r, n, rx, ry, z, w0, w1):
    return [(math.cos(a) * rx * q, math.sin(a) * ry * q, z, r.uniform(w0, w1)) for a, q in ((r.uniform(0, 6.28), r.uniform(.45, 1)) for _ in range(n))]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    r = random.Random(5)
    d, s = bmesh.new(), bmesh.new()
    mound(d, (0, 0), 3.1, 2.3, 1.35, 3, 26)
    stones(s, [(1.5, -.8, .35, .34), (-1.2, .9, .4, .28), (.3, -1.5, .22, .22)] + ring(r, 16, 2.7, 2.0, .06, .06, .17), 11)
    save("dirt_heap", [(d, "ruin_dirt", True), (s, "rubble_stone", False)])
    d, s = bmesh.new(), bmesh.new()
    mound(d, (0, 0), 1.75, 1.4, .42, 8, 15)
    stones(s, [(0, 0, .42, .62), (-.85, .35, .28, .44), (.85, -.3, .26, .48), (.2, .8, .2, .34), (-.4, -.75, .2, .36)] + ring(r, 22, 1.7, 1.35, .07, .07, .22), 12)
    save("rubble_a", [(d, "ruin_dirt", True), (s, "rubble_stone", False)])
    d, s = bmesh.new(), bmesh.new()
    mound(d, (0, 0), 3.0, 1.1, .36, 9, 17)
    stones(s, [(-1.9, .1, .32, .5), (-.8, -.2, .42, .62), (.5, .2, .36, .54), (1.6, -.1, .3, .46), (2.3, .3, .18, .3)] + ring(r, 30, 2.95, 1.05, .07, .07, .22), 13)
    save("rubble_b", [(d, "ruin_dirt", True), (s, "rubble_stone", False)])
    for i, n in enumerate("abc"):                                     # 한쪽으로 기운 켜가 줄지어 땅을 뚫고 나온다
        q = random.Random(90 + i)
        d, s = bmesh.new(), bmesh.new()
        mound(d, (0, 0), 2.3, 1.7, .34, 20 + i, 16)
        # 큰 덩이 셋이 서로 파고들고, 그 앞뒤로 떨어져 나온 판이 기댄다
        for k, (x, y, w, dp, h) in enumerate((((-.5, .1, 1.15, .8, 1.5), (.75, -.15, .8, .7, 1.0), (.1, .75, .9, .45, .6)),
                                              ((.2, .1, .95, .85, 2.2), (-.85, -.1, .75, .65, 1.35), (1.0, .35, .6, .6, .85)),
                                              ((-.7, 0, 1.0, .75, 1.0), (.55, .2, 1.05, .7, 1.35), (1.5, -.2, .5, .5, .6)))[i]):
            rock(s, (x, y, h * .36), (w, dp, h * .66), 200 + i * 20 + k, 15, yaw=q.uniform(-.5, .5), tilt=q.uniform(-.12, .12))
        for k in range(3):
            an = q.uniform(0, 6.28)
            rock(s, (math.cos(an) * 1.5, math.sin(an) * 1.0, .16), (q.uniform(.4, .7), q.uniform(.3, .5), .12), 260 + i * 9 + k, 9, True, an, q.uniform(-.35, .35))
        stones(s, ring(q, 12, 2.2, 1.6, .1, .1, .32), 40 + i)
        save("crag_" + n, [(d, "ruin_dirt", True), (s, "field_rock", False)])


if __name__ == "__main__":
    main()
