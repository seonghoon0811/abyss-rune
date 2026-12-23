"""던전의 큰 돌(12-23, 그림 R03): 통돌 기둥과 룬 문.

mono_a·b·c     산에서 떼어 낸 채로 세운 통돌 기둥. 정 자국 없이 결대로 쪼개진 면. a 곧은 것 · b 허리가 파인 것 · c 부러진 것
mono_fallen    쓰러져 두 동강 난 기둥
mono_hearth    기둥 발치의 불 돌: 윗면을 파낸 통돌. 불은 게임(MapView)이 붙인다
mono_gate      통돌 두 다리 위에 돌 토막을 돌려 얹은 문. 가운데에 사람 키 두 배의 돌 룬이 박혀 있다(선이 아니라 토막을 끼운 것)
mono_step      문 앞의 낮은 돌단(밟고 지나간다)
재질: mono_stone 돌 · mono_core 룬 속에 물린 빛바랜 쇠

    python3 tools/assets/mono_kit.py
"""
import math
import os
import random

import bpy
import bmesh
from mathutils import Matrix, Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "env")


def chips(p, k, seed):
    """결대로 쪼개진 면: 가장 가까운 알갱이마다 제 기울기를 가진 평면만큼 밀어낸다."""
    q = p * k + Vector((seed * 7.1, seed * 3.3, seed * 5.7))
    c = noise.voronoi(q)[1][0]
    n = noise.cell_vector(c * 13.7) - Vector((.5, .5, .5))
    return (q - c).dot(n) + noise.cell(c * 5.1) * .22


def block(bm, m, size, seed, step=.3, rough=.12, cuts=6, k=1.0, waist=None, mat=0):
    """통돌 하나. size = 반 치수, waist(z -1..1) = 그 높이의 굵기 배율."""
    rng = random.Random(seed)
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=2.0)
    for v in b.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    lo = min(size)
    for _ in range(cuts):                                             # 모서리를 비스듬히 떼어 낸다
        e = Vector((rng.choice((-1, 1)), rng.choice((-1, 1)), rng.uniform(-1, 1)))
        n = Vector((e.x * rng.uniform(.4, 1), e.y * rng.uniform(.4, 1), rng.uniform(-.25, .35))).normalized()
        far = Vector([math.copysign(s, c) for s, c in zip(size, n)])     # 그쪽으로 가장 먼 귀에서 조금만 들어와 친다
        co = far - n * lo * rng.uniform(.15, .5)
        cut = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=co, plane_no=n, clear_outer=True)
        ed = [g for g in cut["geom_cut"] if isinstance(g, bmesh.types.BMEdge)]
        if ed:
            bmesh.ops.contextual_create(b, geom=ed)
    bmesh.ops.triangulate(b, faces=b.faces[:])
    for _ in range(7):
        long = [e for e in b.edges if e.calc_length() > step * 1.5]
        if not long:
            break
        bmesh.ops.subdivide_edges(b, edges=long, cuts=1)
        bmesh.ops.triangulate(b, faces=b.faces[:])
    b.normal_update()
    move = {}
    for v in b.verts:
        p = v.co.copy()
        d = chips(Vector((p.x, p.y, p.z * .5)), k, seed) * rough * 1.9 + chips(p, k * 2.9, seed + 9) * rough * .75 + noise.noise(p * 3.1 + Vector((seed, 0, 0))) * rough * .3
        q = p + v.normal * d
        if waist:
            w = waist(p.z / size[2])
            q.x *= w
            q.y *= w
        move[v] = q
    for v, q in move.items():
        v.co = m @ q
    for f in b.faces:
        f.material_index = mat
    me = bpy.data.meshes.new("t")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)


T = Matrix.Translation


def R(a, ax):
    return Matrix.Rotation(math.radians(a), 4, ax)


def save(name, bm, mats=("mono_stone",)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:                                                # 면이 보는 쪽으로 펴 바른다(1 = 1m)
        n = f.normal
        a = max(range(3), key=lambda i: abs(n[i]))
        i, j = ((1, 2), (0, 2), (0, 1))[a]
        for l in f.loops:
            l[uv].uv = (l.vert.co[i], l.vert.co[j])
        f.smooth = False
    bm.to_mesh(me)
    bm.free()
    for x in mats:
        me.materials.append(bpy.data.materials.new(x))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)
    print(name, "삼각형", len(me.polygons), [round(x, 2) for x in o.dimensions], flush=True)


def feet(bm, r, n, seed):
    """발치에 떨어진 조각."""
    rng = random.Random(seed)
    for i in range(n):
        a = rng.uniform(0, math.tau)
        s = rng.uniform(.14, .34)
        d = r * rng.uniform(.9, 1.35)
        block(bm, T((math.cos(a) * d, math.sin(a) * d, s * .3)) @ R(rng.uniform(0, 360), "Z") @ R(rng.uniform(-14, 14), "X"),
              (s * 1.3, s, s * .55), seed + i, step=.4, rough=.05, cuts=3)


def pillar(name, size, seed, waist, lean=0.0, top=None):
    bm = bmesh.new()
    block(bm, T((0, 0, size[2] - .25)) @ R(lean, "Y"), size, seed, step=.2, rough=.2, cuts=16, k=.95, waist=waist)
    if top:
        block(bm, top[0], top[1], seed + 40, step=.22, rough=.16, cuts=6, k=1.1)
    feet(bm, max(size[0], size[1]) + .1, 6, seed + 60)
    save(name, bm)


def gate():
    bm = bmesh.new()
    for s in (-1, 1):                                                 # 두 다리: 통돌 하나씩
        block(bm, T((s * 2.75, 0, 1.75)) @ R(-s * 1.5, "Y"), (.68, .74, 1.95), 11 + s, step=.24, rough=.15, cuts=8, k=1.1)
        block(bm, T((s * 2.7, 0, 3.72)), (.9, .86, .24), 21 + s, step=.24, rough=.07, cuts=3)
    n = 9
    for i in range(n):                                                # 돌려 얹은 토막. 하나는 빠졌고 하나는 내려앉았다
        if i == 6:
            continue
        a = math.radians(9 + (i + .5) * 162 / n)
        d = 2.72 - (.16 if i == 5 else 0)
        block(bm, T((math.cos(a) * d, 0, 3.8 + math.sin(a) * d)) @ Matrix.Rotation(math.pi / 2 - a, 4, "Y") @ R(6 if i == 5 else 0, "Y"),
              (.49, .6, .5), 31 + i, step=.3, rough=.08, cuts=4)
    # 돌 룬: 기둥 하나에 위로 벌린 두 팔, 그 끝에서 안으로 꺾인 마디. 토막마다 두께 40cm
    post = [(0, .55, .27, .7, 0), (0, 1.9, .24, .68, 2), (.02, 3.2, .25, .66, -2), (0, 4.45, .22, .62, 1), (0, 5.45, .2, .42, 0)]
    for i, (x, z, w, h, r) in enumerate(post):
        block(bm, T((x, 0, z)) @ R(r, "Y"), (w * 1.35, .31, h), 51 + i, step=.24, rough=.08, cuts=3, k=1.6)
    for s in (-1, 1):
        for i, (x, z, r, h) in enumerate(((.55, 3.95, 42, .62), (1.32, 4.72, 48, .56), (1.72, 5.2, -24, .34))):
            if s > 0 and i == 2:
                continue                                              # 오른쪽 끝마디는 떨어져 나갔다
            block(bm, T((s * x, 0, z)) @ R(s * r, "Y"), (.25, .29, h), 61 + i + s * 7, step=.24, rough=.075, cuts=3, k=1.6)
    for x, z, r, h in ((0, 2.55, 0, 2.3), (.75, 4.15, 44, .95), (-.75, 4.15, -44, .95)):    # 마디를 꿰는 쇠심: 토막 사이 틈으로만 보인다
        block(bm, T((x, 0, z)) @ R(r, "Y"), (.12, .13, h), 71, step=.6, rough=.0, cuts=0, mat=1)
    block(bm, T((2.0, -1.2, .3)) @ R(35, "Z") @ R(24, "X"), (.5, .55, .46), 81, step=.3, rough=.1, cuts=5)   # 빠져 떨어진 토막
    block(bm, T((1.2, -1.75, .12)) @ R(-50, "Z"), (.3, .2, .17), 83, step=.3, rough=.05, cuts=3)
    save("mono_gate", bm, ("mono_stone", "mono_core"))


def hearth():
    """불 돌: 통돌 윗면에 불씨 담을 자리를 팠다."""
    bm = bmesh.new()
    for i, (x, y, sx, sy) in enumerate(((0, .62, .95, .26), (0, -.62, .92, .26), (.72, 0, .25, .42), (-.72, 0, .25, .42))):
        block(bm, T((x, y, .3)), (sx, sy, .4), 91 + i, step=.26, rough=.05, cuts=3, k=1.4)
    block(bm, T((0, 0, .1)), (.7, .6, .28), 97, step=.4, rough=.04, cuts=0)
    save("mono_hearth", bm)


def step():
    bm = bmesh.new()
    rng = random.Random(5)
    for i in range(9):
        x = (i % 5 - 2) * 1.35 + rng.uniform(-.2, .2) + (.6 if i > 4 else 0)
        y = (.55 if i > 4 else -.55) + rng.uniform(-.15, .15)
        block(bm, T((x, y, .02)) @ R(rng.uniform(-9, 9), "Z"), (.78, .62, .13), 101 + i, step=.45, rough=.035, cuts=3)
    save("mono_step", bm)


def fallen():
    bm = bmesh.new()
    block(bm, T((-1.5, 0, .55)) @ R(9, "Z") @ R(88, "Y"), (.72, .8, 1.5), 111, step=.22, rough=.17, cuts=9, k=.95)
    block(bm, T((1.75, .35, .48)) @ R(-14, "Z") @ R(94, "Y"), (.68, .74, 1.3), 113, step=.22, rough=.17, cuts=9, k=.95)
    feet(bm, 1.1, 7, 117)
    save("mono_fallen", bm)


if __name__ == "__main__":
    pillar("mono_a", (.92, .8, 2.9), 3, lambda z: 1.12 - .12 * z)
    pillar("mono_b", (.98, .84, 2.75), 5, lambda z: 1.08 - .2 * math.exp(-((z - .25) / .3) ** 2) + .1 * max(0, z), lean=2)
    pillar("mono_c", (.95, .82, 1.35), 8, lambda z: 1.1 - .1 * z, lean=-3,
           top=(T((1.75, .5, .42)) @ R(20, "Z") @ R(80, "Y"), (.62, .7, .8)))
    gate()
    hearth()
    step()
    fallen()
