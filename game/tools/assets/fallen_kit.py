"""들밑 마을(12-23): 땅이 꺼질 때 마을째 내려앉은 자리. 집이 선 땅덩이가 통째로 떨어져 기울었다.

uv_house_a   긴 집이 땅덩이와 함께 왼쪽으로 기울어 한쪽 벽이 묻혔다(집 = 거점의 st_house_long)
uv_house_b   둥근 집이 뒤로 기울어 반쯤 묻혔다(집 = town_house_a)
uv_house_c   지붕이 날아간 둥근 벽(집 = st_house_stub)
uv_street    판돌 길 한 조각이 등대를 세운 채 들려 있다
uv_clod      마른 풀과 울타리를 인 채 뿌리째 떨어진 흙덩이
uv_shack     떨어진 문짝과 지붕 판을 맞대어 지은 움집. 사람이 산다
uv_table     문짝 밥상과 솥, 앉는 자리

    python3 tools/assets/fallen_kit.py
"""
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from army_kit import Piece  # noqa: E402
from mathutils import Matrix  # noqa: E402
from mono_kit import R, T, block  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "env")
DIRT, STONE, GRASS, WOOD, SLATE, IRON, RIB, ROPE, EMBER, CLOTH = "ruin_dirt", "mono_stone", "grass_dry", "ruin_wood", "roof_slate", "lamp_iron", "alloy_worn", "tent_rope", "ember_heart", "tent_cloth"


def clod(p, m, size, seed, grass=30, stones=6):
    """떨어진 땅덩이: 위는 평평한 풀밭, 옆은 층진 흙과 박힌 돌, 끊긴 뿌리."""
    r = random.Random(seed)
    block(p.bm, m, size, seed, step=.42, rough=.3, cuts=9, k=.8, waist=lambda z: 1.0 if z > .3 else .8 + .2 * (z + 1) / 1.3, mat=p._m(DIRT))
    sx, sy, sz = size
    for i in range(stones):
        a = r.uniform(0, math.tau)
        s = r.uniform(.16, .42)
        block(p.bm, m @ T((math.cos(a) * sx * .93, math.sin(a) * sy * .93, r.uniform(-.7, .5) * sz)) @ R(r.uniform(0, 90), "Z"), (s * 1.2, s, s * .8), seed + 50 + i, step=.4, rough=.06, cuts=4, mat=p._m(STONE))
    for i in range(grass):
        x, y = r.uniform(-.92, .92) * sx, r.uniform(-.92, .92) * sy
        if abs(x / sx) < .6 and abs(y / sy) < .6 and grass > 20:
            continue
        for j in range(4):
            a = r.uniform(0, math.tau)
            b = m @ T((x + math.cos(a) * .08, y + math.sin(a) * .08, sz - .08))
            tip = m @ T((x + math.cos(a) * r.uniform(.12, .34), y + math.sin(a) * r.uniform(.12, .34), sz + r.uniform(.25, .6)))
            p.tube([tuple(b.translation), tuple(tip.translation)], .03, GRASS, 3, taper=.15)
    for i in range(9):                                                # 끊긴 뿌리
        a = r.uniform(0, math.tau)
        pts = [m @ T((math.cos(a) * sx * k, math.sin(a) * sy * k, sz * z)) for k, z in ((.8, .4), (1.02, .2), (1.1, -.3), (1.06, -.8))]
        p.tube([tuple(q.translation) for q in pts], .05, WOOD, 4, taper=.3)


def with_house(name, src, tilt, slab, seed, k=1.0, drop=0.0):
    p = Piece()
    clod(p, tilt @ T((0, 0, -slab[2] + .02)), slab, seed)
    r = random.Random(seed + 1)
    for i in range(9):                                                # 떨어질 때 밀려 올라온 둘레의 흙과 돌
        a = r.uniform(0, math.tau)
        s = r.uniform(.3, .75)
        block(p.bm, T((math.cos(a) * slab[0] * 1.02, math.sin(a) * slab[1] * 1.04, .02)) @ R(r.uniform(0, 90), "Z") @ R(r.uniform(-18, 18), "X"), (s * 1.4, s, s * .6), seed + 80 + i, step=.4, rough=.1, cuts=4, mat=p._m(DIRT if i % 3 else STONE))
    p.save(name)
    base = bpy.context.view_layer.objects.active
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, src + ".glb"))
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    for o in new:
        o.matrix_world = tilt @ T((0, 0, drop)) @ Matrix.Scale(k, 4) @ o.matrix_world
        for s in o.material_slots:                                    # Blender가 붙인 .001을 떼어 게임 재질 이름과 맞춘다
            n = s.material.name.split(".")[0]
            s.material = bpy.data.materials.get(n) or s.material
    bpy.ops.object.select_all(action="DESELECT")
    for o in new + [base]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = base
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    while len(o.data.uv_layers) > 1:
        o.data.uv_layers.remove(o.data.uv_layers[-1])
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
    print(name, "합침 삼각형", len(o.data.polygons), [round(v, 2) for v in o.dimensions], [m.name for m in o.data.materials])


def street():
    p = Piece()
    m = T((0, 0, .35)) @ R(-13, "Y") @ R(5, "X")
    clod(p, m @ T((0, 0, -.75)), (3.0, 2.3, .75), 700, grass=14, stones=4)
    r = random.Random(7)
    for i in range(5):
        for j in range(4):
            if r.random() < .12:
                continue
            block(p.bm, m @ T((-2.3 + i * 1.12 + (j % 2) * .4 - .2, -1.55 + j * 1.03, .03 + r.uniform(-.03, .05))) @ R(r.uniform(-3, 3), "Z"), (.52, .48, .1), 720 + i * 9 + j, step=.4, rough=.03, cuts=3, mat=p._m(STONE))
    b = m @ T((1.9, 1.5, 0))
    pts = [(b @ T((0, 0, z)) @ T((x, 0, 0))).translation for x, z in ((0, 0), (0, 2.4), (-.1, 3.5), (-.6, 4.0), (-1.15, 3.9))]
    p.tube([tuple(q) for q in pts], .1, RIB, 7, taper=.7)
    c = (b @ T((-1.2, 0, 3.6))).translation
    p.box(tuple(c), (.42, .42, .5), IRON, rot=(0, .2, 0), bevel=.05)
    for i in range(4):
        a = r.uniform(3.4, 6)
        block(p.bm, T((math.cos(a) * 3.3, math.sin(a) * 2.7, .1)) @ R(r.uniform(0, 90), "Z") @ R(r.uniform(-20, 20), "X"), (.5, .46, .1), 760 + i, step=.4, rough=.03, cuts=3, mat=p._m(STONE))
    p.save("uv_street", (GRASS,))


def lump():
    p = Piece()
    m = T((0, 0, .7)) @ R(16, "X") @ R(9, "Y")
    clod(p, m, (2.3, 1.9, .95), 800, grass=44, stones=7)
    for x in (-1.5, -.5, .5, 1.5):                                    # 이고 떨어진 울타리
        q = m @ T((x, .9, .9))
        t = m @ T((x + .05, .9, 1.95))
        p.tube([tuple(q.translation), tuple(t.translation)], .06, WOOD, 5)
    for z in (1.3, 1.65):
        a, b = m @ T((-1.7, .9, z)), m @ T((1.1, .9, z + .05))
        p.tube([tuple(a.translation), tuple(b.translation)], .045, WOOD, 4)
    p.save("uv_clod", (GRASS,))


def shack():
    p = Piece()
    r = random.Random(9)
    for x in (-1.9, 1.9):
        p.tube([(x, 1.3, 0), (x, 1.15, 1.7)], .09, WOOD, 6)
        p.tube([(x, -1.1, 0), (x, -1.0, 2.35)], .09, WOOD, 6)
        p.tube([(x, 1.5, 1.6), (x, -1.4, 2.5)], .07, WOOD, 5)
    p.tube([(-2.2, -1.0, 2.35), (2.2, -1.0, 2.35)], .08, WOOD, 6)
    for i in range(6):                                                # 지붕: 떨어진 지붕 판과 문짝
        p.box((-1.95 + i * .78, 0, 2.16 + r.uniform(0, .05)), (.74, 3.1, .06), (SLATE, WOOD, SLATE)[i % 3], rot=(-.3, r.uniform(-.03, .03), r.uniform(-.04, .04)))
    for i in range(9):
        p.box((-1.95 + i * .49, 1.38, .85), (.45, .07, 1.7), WOOD, rot=(-.06, 0, r.uniform(-.04, .04)))
    for s in (-1, 1):
        for i in range(4):
            if s > 0 and i == 0:
                continue
            p.box((s * 1.98, -.75 + i * .6, 1.0), (.07, .54, 2.0), (WOOD, SLATE)[i % 2], rot=(0, r.uniform(-.04, .04), 0))

    def cloth(u, v):
        return (-1.85 + u * 1.35 + .05 * math.sin(v * 9), -1.12 + .1 * math.sin(u * 14) * v, 2.3 - v * 2.0)
    p.sheet(cloth, 12, 6, CLOTH)
    p.box((.7, .5, .12), (1.9, .95, .22), CLOTH, rot=(0, 0, .06), bevel=.07)      # 잠자리
    p.box((1.35, .5, .3), (.42, .7, .16), CLOTH, rot=(0, 0, .1), bevel=.06)
    p.tube([(.9, -1.0, 2.3), (.9, -1.02, 1.95)], .02, IRON, 4)
    p.box((.9, -1.02, 1.76), (.24, .24, .34), IRON, bevel=.03)
    p.box((.9, -1.15, 1.76), (.16, .03, .2), EMBER, bevel=0)
    p.box((.9, -.89, 1.76), (.16, .03, .2), EMBER, bevel=0)
    p.save("uv_shack", (CLOTH,))


def table():
    p = Piece()
    r = random.Random(12)
    for x in (-1.3, 0, 1.3):
        block(p.bm, T((x, 0, .22)), (.24, .4, .24), 900 + int(x * 3), step=.4, rough=.04, cuts=4, mat=p._m(STONE))
    for i in range(3):
        p.box((-1.35 + i * 1.32, 0, .52), (1.26, 1.05, .08), WOOD, rot=(0, 0, r.uniform(-.05, .05)), bevel=.02)
    for i in range(7):
        x, y = r.uniform(-1.7, 1.7), r.uniform(-.35, .35)
        p.tube([(x, y, .56), (x, y, .66)], .12, (IRON, STONE)[i % 2], 9, taper=1.25)
    p.tube([(.2, .02, .56), (.2, .02, .9)], .24, IRON, 12, taper=1.15)
    for x, y, a in ((-1.2, -1.05, .1), (.2, -1.15, -.1), (1.3, -1.0, .2), (-.9, 1.05, 0), (.8, 1.1, .1)):
        block(p.bm, T((x, y, .16)) @ R(math.degrees(a), "Z"), (.36, .22, .17), 930 + int(x * 10), step=.4, rough=.04, cuts=3, mat=p._m(STONE))
    p.save("uv_table")


if __name__ == "__main__":
    with_house("uv_house_a", "st_house_long", T((0, 0, .15)) @ R(9, "Y") @ R(-4, "X"), (5.6, 4.2, 1.3), 600)
    with_house("uv_house_b", "town_house_a", T((0, 0, -.25)) @ R(-10, "X") @ R(-6, "Y"), (5.4, 5.2, 1.4), 630, k=.86, drop=-.7)
    with_house("uv_house_c", "st_house_stub", T((0, 0, .5)) @ R(-11, "Y") @ R(7, "X"), (4.6, 4.2, 1.2), 660)
    street(), lump(), shack(), table()
