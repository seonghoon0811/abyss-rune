"""되풀이가 가장 많던 셋(돌무더기 3,589 · 울타리 2,300 · 그루터기 2,500)을 땅마다 다른 것으로 가른다(12-24, 기획서 29).

무너진 돌무더기는 **무엇이 무너졌는지**로 다섯: 벽돌 담, 큰 판석, 갈라진 바위 결, 타고 남은 집, 깨진 비석.
울타리는 셋: 섶 울, 기둥만 남은 것, 덧대어 고친 것. 그루터기는 둘: 도끼로 벤 것, 뿌리째 넘어간 것.
크기는 옛 모델(rubble_a 3.5m, town_fence 5.4m)과 같다. 바꾸어 놓는 규칙은 tools/maps/debris.py.

    python3 tools/assets/debris_kit.py [이름…]
"""
import math
import random
import sys

import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import (ALLOY, BARK, CHAR, CLOTH, CUT, IRON, Piece, REED, ROPE, SOIL, STONE, Vector, WOOD, blades, heap, pole, stone)  # noqa: E402

DIRT = "ruin_dirt"


def scatter(g, rx, ry):
    a, d = g.uniform(0, math.tau), math.sqrt(g.random())
    return math.cos(a) * rx * d, math.sin(a) * ry * d, d


def rb_brick():
    """벽돌 담이 넘어진 것: 몇 줄은 아직 붙은 채 누웠고 나머지는 낱장으로 흩어졌다."""
    p, g = Piece(), random.Random(2)
    heap(p, (0, 0, 0), 1.65, 1.25, .26, DIRT, 3)
    for cx, cy, z, yaw, tl, rows in ((-.45, .1, .3, 14, .3, 4), (.75, -.25, .22, -28, -.2, 3)):
        for r in range(rows):
            for i in range(4 - (r == rows - 1)):
                u, v = (i - 1.5 + .5 * (r % 2)) * .3, (r - rows / 2) * .17
                a = math.radians(yaw)
                p.box((cx + u * math.cos(a) - v * math.sin(a), cy + u * math.sin(a) + v * math.cos(a), z + v * tl + g.uniform(-.01, .01)), (.28, .15, .14), "ash_brick", rot=(tl, 0, a), bevel=.012)
    for i in range(34):
        x, y, d = scatter(g, 1.6, 1.25)
        p.box((x, y, .3 * (1 - d) + .07), (.28, .14, .1) if i % 4 else (.15, .14, .1), "ash_brick", rot=(g.uniform(-.5, .5), g.uniform(-.5, .5), g.uniform(0, 3)), bevel=.012)
    p.save("rb_brick")


def rb_slab():
    """큰 건물의 판석이 떨어져 깨진 것: 넓은 조각 넷이 서로 기대고 틈에 잔 조각."""
    p, g = Piece(), random.Random(4)
    heap(p, (0, 0, 0), 1.55, 1.2, .16, DIRT, 5)
    for x, y, z, s, yaw, tl in ((-.6, .15, .3, (1.5, 1.05, .2), 20, (16, -8)), (.6, .3, .36, (1.3, .95, .2), -35, (-12, 14)), (.2, -.62, .2, (1.05, .7, .18), 65, (10, 6)), (-1.15, -.6, .13, (.7, .55, .17), 10, (4, 0))):
        stone(p, (x, y, z), s, int(x * 10) + 40, yaw, .05, tilt=tl)
    for i in range(12):
        x, y, d = scatter(g, 1.6, 1.25)
        stone(p, (x, y, .08), (g.uniform(.16, .4), g.uniform(.14, .3), .12), 60 + i, g.uniform(0, 180), .14)
    p.save("rb_slab")


def rb_shale():
    """들과 벼랑의 바위가 결을 따라 갈라져 내린 것: 얇은 조각이 한쪽으로 겹쳐 누웠다."""
    p, g = Piece(), random.Random(6)
    for i in range(17):
        t = i / 16
        x = -1.35 + 2.6 * t + g.uniform(-.12, .12)
        y = g.uniform(-.75, .75) * (1 - .4 * abs(t - .5))
        s = g.uniform(.5, 1.0) * (1.1 - .5 * abs(t - .45))
        stone(p, (x, y, .16 + .12 * math.sin(math.pi * t)), (s, s * g.uniform(.6, .9), g.uniform(.1, .17)), 80 + i, g.uniform(-30, 30), .1, "under_rock", tilt=(g.uniform(-8, 8), -g.uniform(24, 44)))
    for i in range(12):
        x, y, d = scatter(g, 1.65, 1.3)
        stone(p, (x, y, .04), (g.uniform(.12, .3), .16, .07), 120 + i, g.uniform(0, 180), .16, "under_rock")
    p.save("rb_shale")


def rb_burnt():
    """타고 남은 집: 숯이 된 들보가 재 위에 엇갈려 누웠다."""
    p, g = Piece(), random.Random(8)
    heap(p, (0, 0, 0), 1.6, 1.25, .22, CHAR, 7)
    for i, (x, y, yaw, ln) in enumerate(((-.2, .1, 24, 2.6), (.3, -.2, -38, 2.2), (-.5, .45, 72, 1.7), (.7, .35, 8, 1.5), (-.7, -.5, -12, 1.4))):
        a = math.radians(yaw)
        d = Vector((math.cos(a), math.sin(a), 0)) * ln / 2
        z = .2 + .07 * i
        pole(p, Vector((x, y, z - .08)) - d, Vector((x, y, z + g.uniform(0, .16))) + d, .085, "bark_char", seed=i, n=6, taper=.6, cut=False)
    for i in range(9):
        x, y, d = scatter(g, 1.5, 1.2)
        stone(p, (x, y, .1), (g.uniform(.2, .42), .28, .2), 140 + i, g.uniform(0, 180))
    for i in range(5):
        x, y, d = scatter(g, 1.1, .8)
        p.tube([(x, y, .24), (x + g.uniform(-.2, .2), y + .1, .3)], .02, IRON, n=4)
    p.save("rb_burnt")


def rb_grave():
    """깨진 비석과 석상 조각: 둥근 머리 하나, 글이 갈린 판 둘, 받침."""
    p, g = Piece(), random.Random(10)
    heap(p, (0, 0, 0), 1.5, 1.15, .2, DIRT, 9)
    stone(p, (-.55, .1, .36), (.78, 1.25, .17), 1, 24, .05, tilt=(12, -20))
    for i in range(5):
        a = math.radians(24)
        u, v = 0, -.42 + i * .16
        p.box((-.55 + u * math.cos(a) - v * math.sin(a), .1 + v * math.cos(a), .46 + v * .2), (.46 - .05 * (i % 2), .03, .012), "mono_core", rot=(.2, .34, a), bevel=0)
    stone(p, (.6, -.25, .26), (.75, .7, .17), 2, -18, .06, tilt=(-14, 10))
    stone(p, (.75, .55, .22), (.8, .55, .4), 3, 40, .08)
    stone(p, (-.2, -.8, .2), (.42, .4, .42), 4, 0, .3)
    for i in range(11):
        x, y, d = scatter(g, 1.6, 1.25)
        stone(p, (x, y, .07), (g.uniform(.14, .32), .2, .12), 160 + i, g.uniform(0, 180))
    p.save("rb_grave")


def rail(p, y, z, x0, x1, seed, dz=0.0, mat=WOOD, r=.045):
    pole(p, (x0, y, z), (x1, y, z + dz), r, mat, seed=seed, n=5, cut=False)


def fn_wattle():
    """섶 울: 말뚝 사이로 가지를 엮었다. 가운데가 배를 내밀고 끝이 풀렸다."""
    p, g = Piece(), random.Random(12)
    xs = [-2.6 + i * .58 for i in range(10)]
    belly = lambda x: -.22 * math.cos(x / 2.7 * math.pi / 2)
    for i, x in enumerate(xs):
        pole(p, (x, belly(x) * .2, -.1), (x + g.uniform(-.05, .05), belly(x), 1.0 + g.uniform(-.12, .16)), .036, BARK, seed=i, n=5)
    for j in range(9):
        z = .07 + j * .105
        e = 10 if j < 6 else 10 - g.randint(2, 5)
        p.tube([(xs[i], belly(xs[i]) * (.2 + .8 * z) + (.045 if (i + j) % 2 else -.045), z + g.uniform(-.02, .02)) for i in range(e)], .024, BARK, n=4, taper=.8)
    p.save("fn_wattle")


def fn_bare():
    """기둥만 남은 울타리: 가로대는 땔감으로 뽑아 가고 홈만 남았다. 하나는 땅에 떨어져 있다."""
    p, g = Piece(), random.Random(14)
    for i in range(4):
        x = -2.5 + i * 1.7
        ly = (.05, .3, -.12, .06)[i]
        h = (1.15, 1.0, .55, 1.2)[i]
        pole(p, (x, 0, -.12), (x + .04, ly, h), .085, seed=i, n=8)
        for z in (.42, .84):
            if z < h - .1:
                p.box((x + .02, ly * z / h - .078, z), (.09, .03, .11), CUT, rot=(-ly * .5, 0, 0), bevel=0)
    rail(p, .02, .84, -2.6, -.75, 5, -.05)
    rail(p, -.55, .06, -.3, 1.6, 6, .02)
    for i in range(9):
        blades(p, (-2.5 + (i % 4) * 1.7 + g.uniform(-.2, .2), g.uniform(-.15, .2), 0), 5, .4, .14, REED, i, .01)
    p.save("fn_bare")


def fn_mended():
    """덧대어 고친 울타리: 수레 널과 쇠판과 줄로 구멍을 막았다. 사람이 아직 쓰는 땅."""
    p, g = Piece(), random.Random(16)
    for i in range(4):
        pole(p, (-2.55 + i * 1.72, 0, -.12), (-2.53 + i * 1.72, g.uniform(-.05, .05), 1.2), .075, seed=i, n=7)
    for i in range(3):
        for z in (.42, .88):
            rail(p, -.06, z, -2.65 + i * 1.72, -.8 + i * 1.72, i * 3 + int(z * 9), g.uniform(-.05, .05))
    for i, (x, h) in enumerate(((-.62, 1.02), (-.32, .9), (-.02, 1.08))):
        p.box((x, -.13, h / 2 + .04), (.25, .04, h), WOOD, rot=(0, g.uniform(-.05, .05), 0))
    p.box((1.62, -.14, .62), (.8, .025, .6), ALLOY, rot=(0, .06, 0))
    for x in (-2.53, -.81, .91, 2.6):
        for z in (.42, .88):
            p.tube([(x + math.cos(a) * .1, -.03 + math.sin(a) * .13, z + g.uniform(-.02, .02)) for a in (math.tau * k / 8 for k in range(9))], .014, ROPE, n=4)
    p.tube([(1.3, -.17, .92), (1.45, -.3, .6), (1.4, -.28, .4)], .05, CLOTH, n=5)
    p.save("fn_mended")


def sp_axed():
    """도끼로 벤 그루터기: 비스듬한 두 면과 뜯긴 마루, 둘레에 나무 부스러기."""
    p, g = Piece(), random.Random(18)
    n = 16
    rad = [.38 * g.uniform(.9, 1.1) for _ in range(n)]

    def side(u, v):
        i = int(round(u * n)) % n
        a = math.tau * i / n
        fl = 1 + .75 * (1 - v) ** 3 * (1 if i % 3 == 0 else .35)
        top = .42 + .2 * math.cos(a - .6) + (.1 if i % 5 == 0 else 0)
        return Vector((math.cos(a) * rad[i] * fl, math.sin(a) * rad[i] * fl, -.06 + (top + .06) * v))
    p.sheet(side, n, 5, BARK)
    p.sheet(lambda u, v: Vector((side(u, 1).x * v, side(u, 1).y * v, side(u, 1).z * v + (.44 + .05) * (1 - v))), n, 2, CUT)
    for i in range(5):
        a = math.tau * i / 5 + .3
        p.tube([(math.cos(a) * .4, math.sin(a) * .4, .08), (math.cos(a + .15) * .75, math.sin(a + .15) * .75, .03), (math.cos(a) * 1.0, math.sin(a) * 1.0, -.06)], .085, BARK, n=6, taper=.35)
    for i in range(16):
        x, y, d = scatter(g, 1.0, .9)
        p.box((x, y, .025), (g.uniform(.08, .16), .05, .015), CUT, rot=(g.uniform(-.3, .3), 0, g.uniform(0, 3)), bevel=0)
    p.save("sp_axed", both=(BARK, CUT))


def sp_uprooted():
    """뿌리째 넘어간 밑동: 흙을 문 뿌리판이 서고 밑에 구덩이가 남았다. 넘어간 쪽 = 바람이 분 쪽."""
    p, g = Piece(), random.Random(20)
    p.tube([(.05, 0, .5), (.7, .02, .42), (1.35, .05, .33)], .23, BARK, n=10, taper=.85)
    p.tube([(1.35, .05, .33), (1.44, .05, .32)], .19, CUT, n=10, taper=.8)
    for i in range(13):
        a = math.tau * i / 13 + g.uniform(-.1, .1)
        k = g.uniform(.5, .85)
        c, s = math.cos(a), math.sin(a)
        p.tube([(.05, c * .12, .5 + s * .12), (-.1, c * k * .6, .5 + s * k * .6), (-.2 + g.uniform(-.15, .1), c * k, max(.03, .5 + s * k))], .07, BARK, n=5, taper=.25)
    for i in range(6):
        a = math.tau * i / 6
        stone(p, (-.1, math.cos(a) * .28, .5 + math.sin(a) * .25), (.24, .36, .34), i + 5, 0, .25, SOIL)
    heap(p, (-.65, 0, 0), .55, .75, .13, SOIL, 11, .8)
    p.save("sp_uprooted")


if __name__ == "__main__":
    for f in (rb_brick, rb_slab, rb_shale, rb_burnt, rb_grave, fn_wattle, fn_bare, fn_mended, sp_axed, sp_uprooted):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
