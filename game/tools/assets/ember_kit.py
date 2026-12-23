"""바닥 화로와 지하 바위(12-23, 그림 R03).

ember_slab    고대 난방 구멍: 검은 통돌 고리(여덟 토막, 하나는 빠지고 둘은 들려 있다) 안에 사람들이 불씨를 담아 쓴다.
              불씨 바닥·불·불빛은 게임(MapView)이 붙인다.
cave_rock_*   굴 벽 발치의 모난 바위 · cave_flat_*  바닥에서 켜켜이 드러난 낮은 암반(밟고 지나간다)
재질은 이름만(EnvKit.MATS가 질감을 끼운다).

    python3 tools/assets/ember_kit.py
"""
import math
import os
import random

import bpy
import bmesh
from mathutils import Matrix, Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "env")


def rock(bm, at, size, seed, cuts=11, flat=False, yaw=0.0, tilt=0.0):
    """덩어리를 여러 면으로 쳐 내 깨진 돌 면을 만든다. flat = 위는 거의 평평하고 옆만 깨짐."""
    rng = random.Random(seed)
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=2.0)
    for _ in range(cuts):
        a = rng.uniform(0, math.tau)
        up = rng.uniform(-.1, .25) if flat else rng.uniform(-.2, 1.1)
        n = Vector((math.cos(a), math.sin(a), up)).normalized()
        geom = b.verts[:] + b.edges[:] + b.faces[:]
        cut = bmesh.ops.bisect_plane(b, geom=geom, plane_co=n * rng.uniform(.68, 1.02), plane_no=n, clear_outer=True)
        edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            bmesh.ops.contextual_create(b, geom=edges)
    if not flat:
        bmesh.ops.triangulate(b, faces=b.faces[:])
        bmesh.ops.subdivide_edges(b, edges=[e for e in b.edges if e.calc_length() > .55], cuts=1)
    bmesh.ops.triangulate(b, faces=b.faces[:])
    off = Vector((seed * 3.7, seed * 1.9, seed * 5.3))
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt, 4, "X")
    for v in b.verts:
        v.co += noise.noise_vector(v.co * 1.9 + off) * .09
        v.co = m @ Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    me = bpy.data.meshes.new("t")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)


def wedge(bm, a0, a1, r0, r1, h, seed, lift=0.0, out=0.0, tip=0.0):
    """고리 한 토막: 안쪽이 낮게 닳고 윗모서리가 깨진 통돌."""
    off = Vector((seed * 4.1, seed * 2.3, 0))
    n = 5
    rows = []
    prof = [(r0, 0.0), (r0 + .03, h * .72), (r0 + .13, h * .94), (r1 - .1, h), (r1, h * .8), (r1 + .05, 0.0)]
    mid = (a0 + a1) / 2
    d = Vector((math.cos(mid), math.sin(mid), 0))
    side = Vector((-d.y, d.x, 0))
    turn = Matrix.Rotation(tip, 4, side)
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        row = []
        for r, z in prof:
            p = Vector((math.cos(a) * r, math.sin(a) * r, z))
            chip = max(0, noise.noise(p * 3.1 + off)) * (.16 if z > h * .5 else .04)
            if i in (0, n):
                chip *= 1.7
            p -= (Vector((math.cos(a), math.sin(a), 0)) * .35 * (1 if r > (r0 + r1) / 2 else -1) + Vector((0, 0, 1))) * chip
            piv = d * r1
            p = piv + turn @ (p - piv) + d * out + Vector((0, 0, lift))
            row.append(bm.verts.new(p))
        rows.append(row)
    for i in range(n):
        for k in range(len(prof) - 1):
            bm.faces.new((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[n])


def save(name, bm, mat):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    uv = me.uv_layers.new()
    for p in me.polygons:
        p.use_smooth = False
        a = max(range(3), key=lambda k: abs(p.normal[k]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (c[(a + 1) % 3] * .5, c[(a + 2) % 3] * .5)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
    print(name, "삼각형", len(me.polygons), [round(v, 2) for v in ob.dimensions])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    step = math.tau / 8
    for i in range(8):
        if i == 6:
            continue                                                  # 빠진 토막 자리로 재와 불씨가 흘러나온다
        gap = .035 + .02 * (i % 3)
        lift, out, tip = {2: (.02, .1, -.16), 5: (0, .16, .2)}.get(i, (0, 0, 0))
        wedge(bm, i * step + gap, (i + 1) * step - gap, .74, 1.2, .42 + .05 * math.sin(i * 2.1), i + 1, lift, out, tip)
    rock(bm, (.55, -1.62, .1), (.4, .26, .2), 21, 8, yaw=.5, tilt=.25)
    rock(bm, (-.1, -1.42, .06), (.17, .13, .11), 22, 7)
    rock(bm, (-1.5, .42, .07), (.2, .15, .13), 23, 7, yaw=1.1)
    save("ember_slab", bm, "hearth_rock")

    for i, (n, s) in enumerate((("a", (.62, .46, .42)), ("b", (.5, .5, .55)), ("c", (.75, .38, .34)))):
        bm = bmesh.new()
        rock(bm, (0, 0, s[2] * .55), s, 40 + i, 13)
        rock(bm, (s[0] * .75, s[1] * .7, s[2] * .22), (s[0] * .4, s[1] * .42, s[2] * .4), 50 + i, 9, yaw=.7)
        save("cave_rock_" + n, bm, "under_rock")
    for i, n in enumerate("abc"):
        rng = random.Random(70 + i)
        bm = bmesh.new()
        for k in range(3):                                            # 켜가 한 단씩 물러나며 포개진다
            q = 1 - k * .24
            rock(bm, (rng.uniform(-.22, .22) * k, rng.uniform(-.16, .16) * k, .05 + k * .07), (.95 * q, .66 * q, .075), 80 + i * 9 + k, 12, True, rng.uniform(-.3, .3))
        for k in range(3):
            a = rng.uniform(0, math.tau)
            rock(bm, (math.cos(a) * 1.05, math.sin(a) * .8, .04), (.2, .14, .07), 120 + i * 5 + k, 8, yaw=a)
        save("cave_flat_" + n, bm, "under_rock")


if __name__ == "__main__":
    main()
