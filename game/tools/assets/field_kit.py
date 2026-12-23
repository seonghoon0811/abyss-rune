"""들판 구역마다 하나씩만 있는 물건(12-24, 기획서 29 제 물건 규칙).

이름은 다른데 놓인 물건이 울타리·그루터기·돌뿐이던 구역 스물한 곳에, 그 구역에서 **그때 사람이 하던 일**이 남긴 것을 하나씩 만든다.
앞은 -Y. 놓는 곳과 수는 tools/maps/zone_own.py.

    python3 tools/assets/field_kit.py [이름…]
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from army_kit import Piece  # noqa: E402
from mono_kit import T, block  # noqa: E402

STONE, WOOD, CUT, IRON, ROPE, CLOTH, STRAW, REED, SOIL, CHAR, ALLOY, BARK, PALE = (
    "rubble_stone", "ruin_wood", "wood_cut", "iron_dark", "tent_rope", "levy_cloth", "hay_straw", "hay_dry", "soil_tilled", "char_stalk", "alloy_worn", "tree_bark", "parchment")


def R(deg, ax="Z"):
    return Matrix.Rotation(math.radians(deg), 4, ax)


def stone(p, at, size, seed, yaw=0, rough=.16, mat=STONE, tilt=(0, 0)):
    """통돌. size = 온 치수."""
    block(p.bm, T(at) @ R(yaw) @ R(tilt[0], "X") @ R(tilt[1], "Y"), [v / 2 for v in size], seed, step=max(.13, max(size) / 10), rough=rough, cuts=6, mat=p._m(mat))


def pole(p, a, b, r, mat=WOOD, seed=0, n=7, taper=.88, cut=True):
    """껍질 벗긴 막대. 살짝 휜다. cut = 윗머리에 벤 자국."""
    g = random.Random(seed + int(r * 1000))
    a, b = Vector(a), Vector(b)
    ln = (b - a).length
    w = Vector((g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(-.4, .4))) * ln * .018
    p.tube([a, a.lerp(b, .35) + w, a.lerp(b, .7) + w * .7, b], r, mat, n=n, taper=taper)
    if cut:
        d = (b - a).normalized()
        p.tube([b - d * .01, b + d * r * .5], r * taper * .94, CUT, n=n, taper=.7)


def heap(p, at, rx, ry, h, mat, seed, dent=0.0, nu=16, nv=5):
    """흙더미·짚더미: 가장자리가 울퉁불퉁한 봉긋한 덩이. dent = 가운데가 파인 몫."""
    o = Vector((seed * 3.7, seed * 1.3, 0))
    c = Vector(at)

    def f(u, v):
        a = u * math.tau
        e = 1 + .22 * noise.noise(Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, 0)) + o)
        q = v * e
        z = h * (1 - v ** 1.7) * (1 + .35 * noise.noise(Vector((math.cos(a) * v * 2.4, math.sin(a) * v * 2.4, 5)) + o))
        z -= h * dent * max(0, 1 - v * 2.2)
        return c + Vector((math.cos(a) * rx * q, math.sin(a) * ry * q, z - .05 * v))
    p.sheet(f, nu, nv, mat)


def blades(p, at, n, h, spread, mat, seed, r=.012, lean=(0, 0)):
    """짚·갈대 한 움큼."""
    g = random.Random(seed)
    for _ in range(n):
        a, d = g.uniform(0, math.tau), g.uniform(0, 1)
        x, y = at[0] + math.cos(a) * d * spread * .3, at[1] + math.sin(a) * d * spread * .3
        k = h * g.uniform(.7, 1.1)
        dx, dy = math.cos(a) * d * spread + lean[0] * k, math.sin(a) * d * spread + lean[1] * k
        p.tube([(x, y, at[2]), (x + dx * .4, y + dy * .4, at[2] + k * .6), (x + dx, y + dy, at[2] + k * (.92 - .1 * d))], r, mat, n=3, taper=.35)


def sheaf(p, at, h, r, seed, lean=(0, 0), mat=STRAW):
    """묶은 볏단."""
    x, y, z = at
    ex, ey = lean
    p.tube([(x, y, z), (x + ex * .4, y + ey * .4, z + h * .42), (x + ex, y + ey, z + h * .8)], r, mat, n=8, taper=1.12)
    blades(p, (x + ex * .8, y + ey * .8, z + h * .66), 22, h * .46, r * 1.9, mat, seed, .016, lean)
    p.tube([(x + ex * .38 + math.cos(a) * r * 1.09, y + ey * .38 + math.sin(a) * r * 1.09, z + h * .42) for a in (math.tau * k / 9 for k in range(10))], .022, ROPE, n=4)


def loop(p, c, r, th, mat, ax="Z", n=12, m=5, sq=1.0):
    pts = []
    for k in range(n + 1):
        a = math.tau * k / n
        q = Vector((math.cos(a) * r, math.sin(a) * r * sq, 0))
        pts.append(Vector(c) + (R(90, ax).to_3x3() @ q if ax != "Z" else q))
    p.tube(pts, th, mat, n=m)


# ---------------------------------------------------------------- 묵은 밭 셋과 장원(기획서 29 §2-4)
def reaped():
    """북쪽 묵은 밭: 서둘러 베다 만 줄. 볏단이 한 줄로 서고 낫이 꽂힌 채 끝난다. 뒤쪽은 벤 그루, 앞쪽은 쓰러진 이삭."""
    p, g = Piece(), random.Random(3)
    for i in range(5):
        x = -2.7 + i * 1.12
        sheaf(p, (x, .1 + g.uniform(-.1, .1), -.02), g.uniform(1.15, 1.35), .2, i, (g.uniform(-.12, .12), g.uniform(-.1, .1)))
    sheaf(p, (2.55, -.5, .14), 1.2, .19, 9, (1.0, .15))                    # 묶다 만 단은 넘어져 있다
    for r in range(3):                                                # 벤 그루 석 줄
        for i in range(16):
            blades(p, (-2.9 + i * .37 + g.uniform(-.06, .06), .85 + r * .42, 0), 4, .2, .05, STRAW, r * 40 + i, .012)
    for i in range(26):                                               # 베다 만 앞줄은 이삭째 앞으로 누웠다
        blades(p, (-2.8 + i * .2, -.95 + g.uniform(-.15, .15), 0), 4, .85, .12, STRAW, 200 + i, .012, (.12, -.75))
    x, y = 1.75, -.35                                                 # 꽂힌 낫
    p.tube([(x, y, -.05), (x + .12, y - .04, .9)], .026, WOOD, n=6)
    p.tube([(x + .12, y - .04, .88), (x + .3, y - .12, 1.12), (x + .1, y - .22, 1.32), (x - .28, y - .26, 1.3)], .03, IRON, n=4, taper=.25)
    p.save("fd_reaped")


def fences():
    """남쪽 묵은 밭: 등이 약해지는 만큼 안쪽으로 옮긴 울타리 세 겹. 바깥 둘은 버려져 누웠고 안쪽 한 겹만 섰다."""
    p, g = Piece(), random.Random(5)
    for row, y in enumerate((-1.5, 0, 1.45)):
        for i in range(4):
            x = -2.6 + i * 1.72 + g.uniform(-.1, .1)
            if row == 2:
                pole(p, (x, y, -.15), (x + .05, y + .06, 1.2), .07, seed=i)
            else:                                                     # 넘어진 말뚝과 빈 구멍 둘레의 흙
                heap(p, (x, y + .1, 0), .24, .2, .09, SOIL, row * 7 + i, .9, 9, 4)
                pole(p, (x + .05, y, .1), (x + g.uniform(-.2, .4), y - 1.0, .12 + g.uniform(0, .1)), .066, seed=row * 5 + i)
        for i in range(3):
            for h in ((.45, .9) if row == 2 else (.35, .75)):
                x = -2.65 + i * 1.72
                if row == 2:
                    pole(p, (x - .1, y - .07, h + g.uniform(-.05, .05)), (x + 1.85, y - .06, h + g.uniform(-.06, .06)), .045, seed=i + int(h * 10), cut=False)
                elif g.random() < .8:
                    pole(p, (x, y - h, .16), (x + 1.7, y - h + g.uniform(-.25, .25), .13), .042, seed=row * 9 + i + int(h * 10), cut=False)
    for i in range(18):
        blades(p, (g.uniform(-2.8, 2.8), g.uniform(-2.0, 1.1), 0), 5, .34, .16, REED, 60 + i, .01)
    p.save("fd_fences")


def seedpit():
    """남쪽 묵은 들: 씨앗을 묻고 떠난 구덩이. 넓은 돌로 덮고, 돌아올 해를 금으로 새긴 말뚝을 세웠다."""
    p, g = Piece(), random.Random(7)
    heap(p, (0, 0, 0), 1.5, 1.3, .3, SOIL, 2)
    for i in range(9):
        a = math.tau * i / 9 + .2
        stone(p, (math.cos(a) * 1.02, math.sin(a) * .9, .2), (g.uniform(.4, .6), .34, .34), 20 + i, math.degrees(a) + 90, .2)
    stone(p, (0, .02, .42), (1.75, 1.5, .2), 31, 12, .045, tilt=(4, -3))
    stone(p, (.15, -.1, .6), (.62, .5, .28), 32, 40, .2)
    pole(p, (1.35, .6, -.1), (1.42, .72, 1.65), .075, seed=1)
    p.box((1.41, .6, 1.24), (.4, .05, .5), WOOD, rot=(-.08, .04, .1))
    for i in range(7):                                                # 해를 센 금
        p.box((1.27 + i * .046, .565, 1.26 + g.uniform(-.02, .02)), (.014, .03, .26 if i < 6 else .14), CUT, rot=(-.08, g.uniform(-.1, .1), .1), bevel=0)
    p.tube([(-1.3, -.5, .12), (-1.15, -.75, .15), (-.9, -.85, .1)], .15, CLOTH, n=8, taper=.6)      # 비어 버린 씨앗 자루
    for i in range(10):
        a = g.uniform(0, math.tau)
        blades(p, (math.cos(a) * 1.5, math.sin(a) * 1.35, 0), 5, .3, .14, REED, i, .01)
    p.save("fd_seedpit")


def debt():
    """버려진 장원: 빚으로 넘어간 땅. 빚을 적은 판, 뜯어 간 문틀 자리에 남은 돌 문지방."""
    p, g = Piece(), random.Random(9)
    stone(p, (0, .5, .1), (2.6, .7, .26), 1, 0, .07)                     # 문지방
    for s in (-1, 1):
        stone(p, (s * 1.25, .55, .42), (.5, .62, .9 if s < 0 else .6), 4 + s, 0, .1)
        for i in range(3):                                            # 문틀을 뜯어낸 홈과 부러진 못
            p.tube([(s * 1.0, .42 + i * .1, .5 + i * .1), (s * .9, .36 + i * .1, .53 + i * .1)], .014, IRON, n=4)
    pole(p, (-1.9, -.5, -.1), (-1.94, -.46, 1.9), .07, seed=2)
    pole(p, (-.75, -.45, -.1), (-.7, -.42, 1.8), .07, seed=3)
    p.box((-1.32, -.52, 1.36), (1.46, .07, .82), WOOD, rot=(-.05, .035, .02))
    for i, w in enumerate((1.0, .82, 1.06, .6, .9)):                   # 읽을 수 없게 지운 줄
        p.box((-1.32 - (1.1 - w) / 2, -.565, 1.63 - i * .125), (w, .012, .05), PALE if i != 3 else CUT, rot=(-.05, .035, .02), bevel=0)
    p.box((-1.0, -.6, 1.18), (.34, .02, .3), CLOTH, rot=(-.1, .5, .02), bevel=0)
    pole(p, (.9, -.9, .1), (2.6, -.55, .13), .09, seed=6)              # 떼어 놓고 못 가져간 문설주
    p.box((1.6, -1.3, .1), (1.5, .5, .07), WOOD, rot=(.05, .02, .35))
    p.save("fd_debt")


# ---------------------------------------------------------------- 야영지 둘레(ash_01)
def dike():
    """북쪽 밭둑: 섶을 엮어 막은 흙둑이 터진 자리. 기운 쪽 = 물이 빠져나간 앞쪽."""
    p, g = Piece(), random.Random(11)
    for x, l, h, s in ((-2.0, 1.5, 1.15, 1), (2.1, 1.3, 1.0, 2), (-.2, .9, .35, 3)):
        heap(p, (x, .5, 0), l, 1.05, h, SOIL, s, 0, 18, 6)
    for x0, x1, k in ((-3.1, -.75, 7), (1.1, 3.1, 6)):                   # 섶 울: 말뚝 사이로 가지를 엮었다
        for i in range(k):
            x = x0 + (x1 - x0) * i / (k - 1)
            lean = -.5 * max(0, 1 - abs(x) / 2.2)
            pole(p, (x, -.4, -.1), (x + g.uniform(-.05, .05), -.42 + lean, 1.0 + g.uniform(-.12, .1)), .045, seed=i + int(x0), n=5)
        for j in range(7):
            z = .1 + j * .12
            pts = []
            for i in range(k):
                x = x0 + (x1 - x0) * i / (k - 1)
                pts.append((x, -.4 - .5 * max(0, 1 - abs(x) / 2.2) * z + (.05 if (i + j) % 2 else -.05), z + g.uniform(-.02, .02)))
            p.tube(pts, .026, BARK, n=4, taper=.7)
    for i in range(7):                                                # 터진 데로 쓸려 나온 가지와 흙
        a = g.uniform(-2.4, -.7)
        pole(p, (g.uniform(-.6, .8), -.3, .1), (math.cos(a) * g.uniform(1, 1.9), -.4 + math.sin(a) * 1.4, .06), .03, BARK, seed=i, n=4, cut=False)
    heap(p, (.2, -1.35, 0), 1.3, .8, .16, SOIL, 8)
    p.tube([(1.5, -1.2, .0), (1.62, -.5, 1.1)], .028, WOOD, n=6)
    p.box((1.48, -1.28, .05), (.26, .05, .34), IRON, rot=(-.5, 0, .1))       # 꽂아 둔 삽
    p.save("fd_dike")


def blind():
    """사냥꾼 솔숲: 짐승 길을 내려다보는 다락. 솔가지로 앞을 가렸다."""
    p, g = Piece(), random.Random(13)
    leg = [((-1.0, -.8), (-.72, -.55)), ((1.0, -.8), (.72, -.55)), ((-1.0, .8), (-.72, .55)), ((1.0, .8), (.72, .55))]
    for i, (a, b) in enumerate(leg):
        pole(p, (*a, -.1), (*b, 2.9 if i > 1 else 3.05), .085, BARK, seed=i)
    for z in (.85, 1.7):
        for (a, b), (c, d) in ((leg[0], leg[1]), (leg[2], leg[3]), (leg[0], leg[2]), (leg[1], leg[3])):
            t = z / 3
            q = lambda e, f: (e[0] + (f[0] - e[0]) * t, e[1] + (f[1] - e[1]) * t, z)
            pole(p, q(a, b), q(c, d), .045, BARK, seed=int(z * 10), n=5, cut=False)
    for i in range(9):
        pole(p, (-.95 + i * .235, -.9, 1.95 + g.uniform(-.01, .02)), (-.95 + i * .235, .85, 1.95), .06, seed=i, n=5)
    for i in range(34):                                               # 앞과 옆을 가린 솔가지
        s = i % 3
        x, y = (g.uniform(-.9, .9), -.75) if s else (g.choice((-.82, .82)), g.uniform(-.7, .4))
        z = g.uniform(2.05, 2.5)
        for k in range(5):
            p.tube([(x, y, z), (x + g.uniform(-.24, .24), y - g.uniform(0, .2), z + g.uniform(.1, .5))], .022, "leaf_ash", n=3, taper=.2)
    pole(p, (-.8, .6, 2.88), (.8, .6, 2.88), .045, BARK, n=5)
    p.box((0, .15, 3.02), (1.9, 1.3, .05), BARK, rot=(.16, 0, 0))          # 껍질 지붕
    for s in (-.2, .2):
        pole(p, (.35 + s, 1.55, 0), (.35 + s, .86, 2.15), .035, seed=int(s * 10), n=5)
    for i in range(6):
        t = .12 + i * .15
        p.tube([(.12, 1.55 - .69 * t, 2.15 * t), (.58, 1.55 - .69 * t, 2.15 * t)], .025, WOOD, n=5)
    p.save("fd_blind")


def firebreak():
    """불 놓은 밭: 맞불을 놓고 지키던 자리. 젖은 자루를 맨 불 두드리개와 물통, 그을린 도랑."""
    p, g = Piece(), random.Random(17)
    for i in range(7):                                                # 도랑 둑: 파 올린 흙
        heap(p, (-2.6 + i * .87, -1.0 + .12 * math.sin(i), 0), .62, .42, .32, SOIL, 30 + i)
        heap(p, (-2.6 + i * .87, -1.75 + .1 * math.sin(i * 2), 0), .55, .34, .18, CHAR, 50 + i)
    pole(p, (-1.7, .3, -.1), (-1.66, .34, 1.35), .065, seed=1)
    pole(p, (1.3, .3, -.1), (1.34, .28, 1.35), .065, seed=2)
    pole(p, (-1.85, .32, 1.22), (1.5, .3, 1.24), .05, seed=3)
    for i in range(6):                                                # 기대 놓은 두드리개
        x = -1.4 + i * .5 + g.uniform(-.06, .06)
        a, b = Vector((x, -.35, .06)), Vector((x + g.uniform(-.12, .12), .5, 1.75))
        p.tube([a, b], .024, WOOD, n=5)
        c = a.lerp(b, .93)
        for k in range(5):
            e = (k - 2) * .1
            p.tube([c, c + Vector((e, .03, -.16)), c + Vector((e * 1.5, .1, -.46 + g.uniform(-.06, .06)))], .045, CLOTH, n=5, taper=.6)
    for r in range(12):                                               # 물통(널을 둘러 짠)
        a = math.tau * r / 12
        p.box((2.15 + math.cos(a) * .4, .1 + math.sin(a) * .4, .32), (.05, .21, .66), WOOD, rot=(0, .06, a), bevel=0)
    for z in (.16, .5):
        loop(p, (2.15, .1, z), .425, .018, IRON)
    p.sheet(lambda u, v: Vector((2.15 + math.cos(u * math.tau) * .38 * v, .1 + math.sin(u * math.tau) * .38 * v, .5)), 12, 1, "pail_water")
    p.save("fd_firebreak")


def watchpit():
    """초소 너머 들: 순찰이 밤을 새우던 구덩이. 흙 자루를 두르고, 앞에는 깡통을 단 줄을 쳐 소리로 안다."""
    p, g = Piece(), random.Random(19)
    for r in range(3):
        k = 11 - r
        for i in range(k):
            a = math.radians(-160 + 140 * (i + .5 * (r % 2)) / (k - 1))
            x, y = math.cos(a) * 1.5, math.sin(a) * 1.35
            t = Vector((-math.sin(a), math.cos(a), 0)) * .22
            c = Vector((x, y, .13 + r * .21))
            p.tube([c - t * 1.1, c - t * .5, c + t * .5, c + t * 1.1], .14, CLOTH, n=7)
    heap(p, (0, -2.0, 0), 2.0, .6, .34, SOIL, 4)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * 1.25 * v, .1 + math.sin(u * math.tau) * 1.0 * v, .03)), 14, 1, SOIL)
    p.box((.2, .35, .24), (.9, .3, .08), WOOD, rot=(0, .02, .2))
    p.box((-.1, .35, .1), (.1, .28, .24), WOOD, rot=(0, 0, .2))
    p.box((.52, .4, .1), (.1, .28, .24), WOOD, rot=(0, 0, .2))
    for x in (-2.5, -.8, .9, 2.5):
        pole(p, (x, -2.9, -.1), (x + .05, -2.95, .72), .035, seed=int(x * 3), n=5)
    pts = [(-2.5 + i * .5, -2.94, .62 - .1 * math.sin(math.pi * ((i * .5) % 1.7) / 1.7)) for i in range(11)]
    p.tube(pts, .01, IRON, n=3)
    for i in range(1, 10, 1):
        x, y, z = pts[i]
        p.tube([(x, y, z - .04), (x + .02, y, z - .17)], .042, ALLOY, n=6)
    p.save("fd_watchpit")


# ---------------------------------------------------------------- 늦불 마을 둘레와 성벽(ash_02)
def mirror():
    """늦불 보리밭: 등불 하나로 더 넓은 밭을 살리려고 세운 빛받이. 고대 합금 판을 닦아 곡식 쪽으로 기울였다."""
    p, g = Piece(), random.Random(23)
    pole(p, (-.95, .1, -.1), (-.9, .16, 1.9), .07, seed=1)
    pole(p, (.95, .1, -.1), (.92, .16, 1.85), .07, seed=2)
    pole(p, (0, 1.25, 0), (0, .25, 1.45), .05, seed=3)
    pole(p, (-1.05, .14, 1.0), (1.05, .15, 1.0), .05, seed=4)

    def pan(u, v):                                                    # 안으로 살짝 오목하고 가장자리가 우그러졌다
        x, z = (u - .5) * 1.7, (v - .5) * 1.25
        d = .16 * (x * x / .72 + z * z / .39) + .03 * noise.noise(Vector((x * 3, z * 3, 2)))
        return Vector((x, .02 - d, 1.32)) + Vector((0, -math.sin(.42) * -z * -1, math.cos(.42) * z))
    p.sheet(pan, 12, 9, "rt_alloy")
    rim = [pan(u, 0) for u in (0, .25, .5, .75, 1)] + [pan(1, v) for v in (.25, .5, .75, 1)] + [pan(u, 1) for u in (.75, .5, .25, 0)] + [pan(0, v) for v in (.75, .5, .25, 0)]
    p.tube(rim, .03, IRON, n=5)
    p.tube([(.86, .0, .8), (.98, -.1, .45), (.9, -.05, .06)], .014, ROPE, n=4)      # 각을 바꾸는 줄과 돌추
    stone(p, (.9, -.06, .1), (.26, .22, .22), 5)
    p.tube([(-.55, -.7, .05), (-.3, -.75, .07), (-.1, -.65, .04)], .06, CLOTH, n=6)      # 닦던 천
    p.save("fd_mirror", both=("rt_alloy",))


def crushed():
    """무너진 성벽 밑: 떨어진 성벽 돌 하나가 피난 수레를 깔고 앉았다."""
    p, g = Piece(), random.Random(29)
    stone(p, (.35, .35, 1.0), (2.7, 1.9, 1.7), 1, 14, .08, tilt=(-13, 9))
    stone(p, (-1.75, .8, .4), (1.3, 1.1, .85), 2, 40, .12, tilt=(8, 0))
    stone(p, (2.0, 1.0, .35), (1.0, .9, .7), 3, 70, .14)
    for i in range(5):                                                # 돌 밑에서 튀어나온 바닥 널
        a = math.radians(-120 + i * 22)
        c = Vector((-.3 + math.cos(a) * .9, -.35 + math.sin(a) * .5, .3))
        p.box(c + Vector((math.cos(a) * .5, math.sin(a) * .5, .06 * (i % 3))), (1.5, .24, .05), WOOD, rot=(g.uniform(-.2, .2), -.18 + .06 * i, a))
    for x, y, tl in ((-1.25, -.95, 62), (1.65, -.9, 20)):                  # 짓눌려 벌어진 바퀴 둘
        m = T((x, y, .34 if tl < 40 else .5)) @ R(20) @ R(tl, "X")
        pts = [m @ Vector((math.cos(a) * .52, math.sin(a) * .52, 0)) for a in (math.tau * k / 14 for k in range(15))]
        p.tube(pts, .05, WOOD, n=6)
        for k in range(7):
            if k != 3:
                a = math.tau * k / 7
                p.tube([m @ Vector((0, 0, 0)), m @ Vector((math.cos(a) * .5, math.sin(a) * .5, 0))], .026, WOOD, n=4)
        p.tube([m @ Vector((0, 0, -.12)), m @ Vector((0, 0, .12))], .09, IRON, n=7)
    for i, (x, y) in enumerate(((-.5, -1.35), (.15, -1.55), (.7, -1.25))):     # 쏟아진 살림
        p.tube([(x - .2, y, .16), (x, y + .03, .2), (x + .22, y - .03, .13)], .17, CLOTH, n=7, taper=.75)
    p.tube([(1.0, -1.65, .02), (1.0, -1.65, .28)], .15, ALLOY, n=9, taper=1.25)
    for i in range(8):
        a = g.uniform(0, math.tau)
        stone(p, (math.cos(a) * 2.0, math.sin(a) * 1.7, .08), (g.uniform(.2, .45), .25, .22), 40 + i, g.uniform(0, 180))
    p.save("fd_crushed")


def boardwalk():
    """갈대 습지: 갈대 베는 이들이 놓은 널길. 끝이 내려앉아 물에 잠겼고 갈대 단이 쌓여 있다."""
    p, g = Piece(), random.Random(31)
    dip = lambda x: .42 - .4 * max(0, (x - .9) / 2.1) ** 1.6
    for i in range(6):
        x = -2.8 + i * 1.12
        for y in (-.62, .62):
            pole(p, (x, y, -.2), (x + g.uniform(-.06, .06), y * 1.02, dip(x) + (.45 if i in (0, 3) else .1)), .06, seed=i * 2 + int(y > 0), n=6)
        pole(p, (x, -.72, dip(x) - .05), (x, .72, dip(x) - .05), .045, seed=i, n=5, cut=False)
    for i in range(19):
        x = -2.95 + i * .32
        if i in (12, 15):
            continue
        z = dip(x)
        p.box((x, g.uniform(-.05, .05), z + .03), (.27, g.uniform(1.15, 1.35), .05), WOOD, rot=(g.uniform(-.03, .03), math.atan2(dip(x) - dip(x + .1), .1), g.uniform(-.05, .05)))
    for i, (y, z) in enumerate(((-.28, .62), (.12, .62), (-.08, .92))):      # 널 위에 쌓은 갈대 단
        p.tube([(-2.6, y, z), (-1.9, y + .02, z + .02), (-1.1, y, z)], .19, REED, n=8)
        blades(p, (-1.1, y, z), 14, .1, .5, REED, i, .014, (4.5, 0))
        for x in (-2.3, -1.45):
            p.tube([(x, y + math.cos(a) * .2, z + math.sin(a) * .2) for a in (math.tau * k / 8 for k in range(9))], .016, ROPE, n=4)
    for i in range(16):
        blades(p, (g.uniform(-3, 3), g.choice((-1, 1)) * g.uniform(.95, 1.5), 0), 6, g.uniform(.9, 1.5), .22, REED, 70 + i, .013)
    p.save("fd_boardwalk")


def trough():
    """돌담 목장: 통돌을 판 여물통 셋과 꼴 시렁. 짐승은 끌려가고 목줄만 남았다."""
    p, g = Piece(), random.Random(37)
    for i, x in enumerate((-1.75, 0, 1.75)):
        w, d, h = 1.5, .66, .5
        tl = 9 if i == 2 else 0                                       # 끝의 것은 한쪽이 꺼졌다
        q = T((x, 0, .26 - (.08 if tl else 0))) @ R(g.uniform(-3, 3)) @ R(tl, "Y")
        for c, s in (((0, -.27, 0), (w, .15, h)), ((0, .27, 0), (w, .15, h)), ((-.67, 0, 0), (.18, .6, h)), ((.67, 0, 0), (.18, .6, h)), ((0, 0, -.16), (w - .1, .6, .2))):
            c2 = q @ Vector(c)
            stone(p, c2, s, 50 + i * 5 + int(c[0] * 3), math.degrees(q.to_euler().z), .05, tilt=(0, tl))
        loop(p, q @ Vector((0, -.38, .05)), .09, .018, IRON, "X", 9, 4)
        p.tube([q @ Vector((0, -.4, -.03)), q @ Vector((.1, -.62, -.2)), (x + .35, -.95, .03), (x + .6, -.85, .03)], .02, ROPE, n=4)
    pole(p, (-2.5, .85, -.1), (-2.5, 1.0, 1.7), .07, seed=1)
    pole(p, (2.5, .85, -.1), (2.45, 1.0, 1.6), .07, seed=2)
    pole(p, (-2.6, .95, 1.55), (2.6, .95, 1.48), .05, seed=3)
    pole(p, (-2.6, .72, .8), (2.6, .72, .78), .05, seed=4)
    for i in range(15):
        x = -2.4 + i * .34
        if i not in (6, 11):
            pole(p, (x, .7, .78), (x + .04, .98, 1.55), .02, seed=i, n=4, cut=False)
    for i in range(18):                                               # 시렁에 남은 묵은 꼴
        blades(p, (g.uniform(-2.3, 2.3), .95, .75), 5, .5, .25, STRAW, i, .012, (0, -.2))
    p.save("fd_trough")


# ---------------------------------------------------------------- 숲과 여울(ash_03)
def mapboard():
    """하늬재 선발대: 들판을 다시 재는 측량 자리. 기운 판 위의 지도와 눈금 막대, 줄자."""
    p, g = Piece(), random.Random(41)
    for a in (90, 215, 325):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        pole(p, (c * .75, s * .6, -.05), (c * .12, s * .1, 1.0), .035, seed=a, n=6)
    p.box((0, -.02, 1.08), (1.35, .95, .05), WOOD, rot=(.32, 0, 0))
    p.box((-.02, -.05, 1.112), (1.16, .78, .008), PALE, rot=(.32, 0, .03), bevel=0)
    ln = lambda pts, r=.008: p.tube([(x, y * math.cos(.32), 1.125 + y * math.sin(.32)) for x, y in pts], r, IRON, n=3)
    ln([(-.5, -.2), (-.3, .05), (0, .0), (.2, .2), (.48, .18)])
    ln([(-.35, -.32), (-.1, -.2), (.15, -.28), (.42, -.1)])
    ln([(.02, -.3), (.06, .02), (-.05, .3)])
    for x, y in ((-.3, .05), (.2, .2), (.15, -.28)):
        p.tube([(x, y * .95, 1.12 + y * .33), (x, y * .95, 1.2 + y * .33)], .014, CUT, n=5)
    for i, (x, y, ex) in enumerate(((-1.35, .1, .06), (-1.15, .3, -.05), (1.3, .2, .1))):      # 눈금 막대: 밝고 어두운 마디
        for k in range(6):
            t = lambda q: (x + ex * q, y, -.1 + 2.1 * q)
            p.tube([t(k / 6), t((k + 1) / 6)], .032, PALE if k % 2 else IRON, n=6)
    for k in range(3):
        loop(p, (.85, -.75, .05 + k * .045), .2 - k * .015, .028, ROPE, n=11)
    p.box((-.75, -.7, .17), (.55, .36, .32), WOOD, rot=(0, 0, .3))
    p.save("fd_mapboard")


def ropeford():
    """돌여울: 줄을 잡고 건너던 여울목. 말뚝 넷에 건 줄 하나는 끊겼고, 디딤돌에 뗏목 조각이 걸렸다."""
    p, g = Piece(), random.Random(43)
    for i in range(7):
        stone(p, (-2.7 + i * .9, .15 * math.sin(i * 1.7), .06), (.72, .62, .36), 60 + i, g.uniform(0, 90), .16)
    tops = []
    for i in range(4):
        x = -2.7 + i * 1.8
        lean = (0, .05, .5, .1)[i]
        pole(p, (x, .85, -.2), (x + lean, .9, 1.35 - lean * .3), .085, seed=i)
        tops.append(Vector((x + lean * .85, .9, 1.12 - lean * .3)))
        loop(p, tops[-1], .1, .025, ROPE, n=9)
    for a, b, ok in ((0, 1, 1), (1, 2, 1), (2, 3, 0)):
        q = [tops[a].lerp(tops[b], t) - Vector((0, 0, .28 * math.sin(math.pi * t))) for t in (0, .2, .4, .6, .8, 1)]
        if ok:
            p.tube(q, .024, ROPE, n=5)
        else:
            p.tube([tops[a], tops[a] + Vector((.12, -.1, -.6)), (tops[a].x + .35, .55, .05), (tops[a].x + .8, .4, .04)], .024, ROPE, n=5)
            p.tube([tops[b], tops[b] + Vector((-.05, -.05, -.7))], .024, ROPE, n=5, taper=.5)
    for i in range(5):                                                # 걸린 뗏목 조각
        y = -.75 - i * .24
        pole(p, (-1.2 + g.uniform(-.2, .1), y, .3 - i * .05), (1.0 + g.uniform(-.5, .3), y + .1, .16), .11, BARK, seed=i, n=7)
    for x in (-.8, .5):
        p.tube([(x, -.6, .4), (x + .02, -1.2, .3), (x + .05, -1.85, .16)], .03, ROPE, n=5)
    p.save("fd_ropeford")


# ---------------------------------------------------------------- 불탄 산등성이(ash_07)
def felled():
    """불탄 산등성이: 불길을 끊으려고 일부러 넘어뜨린 나무들. 한쪽만 숯이 됐고 도끼는 박힌 채다."""
    p, g = Piece(), random.Random(47)
    for i, (y, z, ln, r) in enumerate(((-.5, .24, 5.6, .26), (.15, .24, 5.0, .24), (-.15, .66, 4.6, .22))):
        x0 = -2.7 + g.uniform(0, .4)
        a, b = Vector((x0, y, z)), Vector((x0 + ln, y + g.uniform(-.35, .35), z + g.uniform(-.04, .06)))
        c = a.lerp(b, .52)
        p.tube([a, a.lerp(b, .25) + Vector((0, 0, .03)), c], r, BARK, n=10, taper=.92)
        p.tube([a - (b - a).normalized() * .03, a], r * .97, CUT, n=10)
        p.tube([c, c.lerp(b, .5) - Vector((0, 0, .03)), b], r * .9, CHAR, n=9, taper=.5)        # 불이 닿은 반쪽
        for k in range(5):                                            # 치다 만 가지
            t = .3 + k * .14
            q, d = a.lerp(b, t), Vector((g.uniform(-.1, .5), g.choice((-1, 1)) * g.uniform(.2, .6), g.uniform(.15, .7)))
            p.tube([q, q + d * .6, q + d * g.uniform(.8, 1.3)], .055, BARK if t < .5 else CHAR, n=5, taper=.4)
    for x, y in ((-3.1, .7), (-2.9, -1.3)):                               # 벤 그루
        p.tube([(x, y, -.05), (x, y, .3)], .3, BARK, n=10, taper=.88)
        p.tube([(x, y, .29), (x, y, .34)], .26, CUT, n=10, taper=.9)
    p.tube([(-1.5, -1.0, .95), (-1.42, -.35, 1.0)], .026, WOOD, n=6)         # 박힌 도끼
    p.box((-1.41, -.27, .95), (.06, .26, .3), IRON, rot=(.25, 0, 0))
    for i in range(9):
        heap(p, (.6 + g.uniform(-.6, 2.4), g.uniform(-1.3, 1.1), 0), g.uniform(.25, .55), .3, .1, CHAR, 80 + i, 0, 9, 3)
    p.save("fd_felled")


# ---------------------------------------------------------------- 물 먹은 땅(ash_08)
def jetty():
    """가라앉은 나루: 물이 차올라 못 쓰게 된 잔교. 앞쪽부터 비틀려 가라앉았고 배를 끌던 감개가 남았다."""
    p, g = Piece(), random.Random(53)
    m = lambda x, y, z=0: Vector((x, y + .1 * x, .85 - .055 * max(0, x + 3) ** 1.45 - .1 * y * max(0, x + .5) + z))
    for i in range(6):
        x = -2.9 + i * 1.2
        for y in (-.8, .8):
            q = m(x, y)
            pole(p, (q.x, q.y, -.25), (q.x + .05 * i, q.y, max(.25, q.z) + g.uniform(.1, .55)), .1, seed=i * 2 + (y > 0), n=8)
    for y in (-.7, .7):
        p.tube([m(x, y, -.1) for x in (-3.1, -1.5, 0, 1.5, 2.7)], .07, WOOD, n=6)
    for i in range(20):
        x = -3.1 + i * .3
        if i in (9, 13, 14, 17):
            continue
        a, b = m(x, -.9), m(x, .9)
        c = (a + b) / 2
        p.box(c, (.26, 1.75 + g.uniform(-.15, .15), .055), WOOD, rot=(math.atan2(b.z - a.z, 1.8), .055 * 1.45 * max(0, x + 3) ** .45, .1 + g.uniform(-.05, .05)))
    c = m(-2.5, 0, .42)                                               # 감개
    p.tube([c + Vector((0, -.45, 0)), c + Vector((0, .45, 0))], .15, WOOD, n=9)
    for k in range(5):
        loop(p, c + Vector((0, -.26 + k * .13, 0)), .18, .04, ROPE, "X", 10, 4)
    for s in (-.5, .5):
        p.box(c + Vector((0, s, -.18)), (.3, .08, .62), WOOD)
        for a in (0, 60, 120):
            d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a)))) * .42
            p.tube([c + Vector((0, s * 1.15, 0)) - d, c + Vector((0, s * 1.15, 0)) + d], .025, WOOD, n=5)
    p.tube([c + Vector((.18, .1, 0)), m(-1.2, .1, .12), m(.4, -.1, .08), m(1.9, -.3, .06)], .035, ROPE, n=5)
    loop(p, m(1.2, .45, .1), .24, .04, ROPE, n=11)
    p.save("fd_jetty")


def waterlift():
    """물 먹은 들: 밭에서 물을 퍼내던 밟아 돌리는 물사다리. 멈춘 뒤로 물이 이겼다."""
    p, g = Piece(), random.Random(59)
    a, b = Vector((-2.6, 0, .1)), Vector((1.0, 0, 1.45))                  # 비스듬한 물길 통
    d = (b - a).normalized()
    ang = -math.atan2(b.z - a.z, b.x - a.x)
    for y, h in ((-.36, .4), (.36, .4)):
        p.box((a + b) / 2 + Vector((0, y, .12)), ((b - a).length, .05, h), WOOD, rot=(0, ang, 0))
    p.box((a + b) / 2 + Vector((0, 0, -.06)), ((b - a).length, .72, .05), WOOD, rot=(0, ang, 0))
    for i in range(10):                                               # 물을 밀어 올리던 판
        q = a.lerp(b, .05 + i * .1)
        if i != 6:
            p.box(q + Vector((0, 0, .15)), (.04, .62, .32), CUT if i % 3 == 0 else WOOD, rot=(0, ang + g.uniform(-.1, .1), 0))
    p.tube([a + Vector((0, 0, .18)), b + Vector((0, 0, .2))], .03, IRON, n=5)
    c = b + Vector((.15, 0, .2))
    p.tube([c + Vector((0, -1.35, 0)), c + Vector((0, 1.0, 0))], .09, WOOD, n=8)
    for k in range(6):                                                # 발판
        t = math.tau * k / 6 + .2
        e = Vector((math.cos(t), 0, math.sin(t))) * .42
        for y in (-1.15, -.75):
            p.tube([c + Vector((0, y, 0)), c + Vector((0, y, 0)) + e], .03, WOOD, n=5)
        p.box(c + Vector((0, -.95, 0)) + e, (.14, .5, .06), WOOD, rot=(0, -t, 0))
    for y in (-1.4, 1.05):
        pole(p, (c.x - .45, y, -.1), (c.x, y, c.z), .06, seed=int(y * 5), cut=False)
        pole(p, (c.x + .45, y, -.1), (c.x, y, c.z), .06, seed=int(y * 7), cut=False)
        pole(p, (c.x, y, c.z - .1), (c.x, y, 2.75), .05, seed=int(y * 3))
    pole(p, (c.x, -1.5, 2.55), (c.x, 1.15, 2.5), .045, seed=8)            # 붙잡던 가로대
    heap(p, (1.9, .1, 0), .9, 1.1, .4, SOIL, 6)
    for i in range(14):
        blades(p, (g.uniform(-2.9, .4), g.choice((-1, 1)) * g.uniform(.5, .9), 0), 5, .6, .16, REED, i, .012)
    p.save("fd_waterlift")


# ---------------------------------------------------------------- 강둑(ash_09)
def fishweir():
    """강둑 갈대밭: 물살을 모아 고기를 잡던 발. 갈대로 엮은 날개 둘과 통발. 강이 물러나 마른 땅에 섰다."""
    p, g = Piece(), random.Random(61)
    for s in (-1, 1):
        n = 9
        at = lambda i: (s * (.35 + 2.4 * i / (n - 1)), .9 - 2.3 * i / (n - 1))
        for i in range(n):
            x, y = at(i)
            pole(p, (x, y, -.15), (x + s * .04, y - .08, 1.05 - .03 * i + g.uniform(-.1, .1)), .035, seed=i + 20 * (s > 0), n=5)
        for j in range(8):
            z = .08 + j * .115
            e = n if j < 5 or s < 0 else 6                             # 한쪽 날개는 윗단이 뜯겼다
            p.tube([(at(i)[0], at(i)[1] + (.04 if (i + j) % 2 else -.04), z + g.uniform(-.015, .015)) for i in range(e)], .024, REED, n=4)
    for i in range(9):                                                # 통발: 갈비와 고리
        t = math.tau * i / 9
        p.tube([(math.cos(t) * .34, .85, .36 + math.sin(t) * .34), (math.cos(t) * .3, 1.5, .36 + math.sin(t) * .3), (math.cos(t) * .08, 2.2, .34 + math.sin(t) * .08)], .016, REED, n=4)
    for y, r in ((.85, .35), (1.15, .33), (1.5, .3), (1.85, .19)):
        p.tube([(math.cos(t) * r, y, .36 + math.sin(t) * r) for t in (math.tau * k / 12 for k in range(13))], .018, WOOD, n=4)
    for i in range(3):
        stone(p, ((i - 1) * .5, -.3 - .4 * (i % 2), .06), (.4, .34, .2), i, i * 50)
    for i in range(12):
        blades(p, (g.uniform(-2.8, 2.8), g.uniform(-1.6, 1.8), 0), 5, g.uniform(.6, 1.1), .18, REED, i, .012)
    p.save("fd_fishweir")


# ---------------------------------------------------------------- 처음 걷는 서쪽 길(ash_10)
def harness():
    """빼앗긴 수레: 짐승을 풀 새도 없이 끊어 간 멍에와 줄, 뜯긴 룬 상자. 상자 안은 비었다."""
    p, g = Piece(), random.Random(67)
    p.tube([(-1.5, .15, .16), (-.7, .3, .28), (0, .18, .2), (.7, .3, .28), (1.4, .2, .15)], .085, WOOD, n=8)       # 멍에
    for x in (-.7, .7):
        p.tube([(x - .26, .26, .26), (x - .24, -.3, .08), (x, -.5, .06), (x + .24, -.3, .08), (x + .26, .26, .26)], .035, IRON, n=6)
        q = [(x, .3, .28), (x + .15, .9, .05), (x - .1, 1.4, .04), (x + .25, 1.8, .05)]
        p.tube(q, .035, ROPE, n=5, taper=.8)
        for k in range(4):                                            # 칼에 끊겨 풀린 끝
            p.tube([q[-1], Vector(q[-1]) + Vector((g.uniform(-.12, .16), .16, g.uniform(-.02, .05)))], .01, ROPE, n=3)
    m = T((1.75, -.75, .26)) @ R(24)
    for c, s in (((0, 0, -.2), (.95, .6, .06)), ((0, -.29, 0), (.95, .05, .4)), ((0, .29, 0), (.95, .05, .4)), ((-.46, 0, 0), (.05, .6, .4)), ((.46, 0, 0), (.05, .6, .4))):
        p.box(m @ Vector(c), s, WOOD, rot=(0, 0, math.radians(24)))
    for x in (-.3, 0, .3):                                            # 룬을 끼우던 홈이 셋 다 비었다
        loop(p, m @ Vector((x, 0, -.1)), .11, .025, ALLOY, n=9)
    p.box(m @ Vector((-.1, -.85, -.18)), (.98, .62, .05), WOOD, rot=(.12, .05, math.radians(60)))
    for x in (-.35, .35):
        p.box(m @ Vector((x, -.32, .12)), (.08, .02, .22), IRON, rot=(.5, 0, math.radians(24)), bevel=0)
    p.tube([(.55, -1.0, .03), (1.05, -1.25, .04)], .025, IRON, n=5)             # 상자를 뜯은 쇠 지레
    p.save("fd_harness")


def lookout():
    """불빛이 보이는 언덕: 걷던 이들이 야영지 불빛을 보며 쉬던 자리. 돌 걸상이 모두 한쪽을 본다."""
    p, g = Piece(), random.Random(71)
    for i in range(5):
        a = math.radians(205 + i * 32.5)
        x, y = -math.cos(a) * 1.75, -math.sin(a) * 1.15 - .2
        yaw = math.degrees(math.atan2(y + .2, x)) - 90
        stone(p, (x, y, .22), (.95, .46, .42), 10 + i, yaw, .09)
        if i in (1, 2, 3):
            stone(p, (x * 1.18, y * 1.24 + .06, .52), (.9, .2, .85), 20 + i, yaw, .1, tilt=(-9, 0))
    stone(p, (0, -1.25, .55), (.42, .32, 1.25), 31, 8, .08)                # 가슴 높이 돌: 손이 닿은 윗면이 반들거린다
    stone(p, (0, -1.26, 1.2), (.6, .46, .14), 32, 8, .05)
    p.box((.02, -1.36, 1.29), (.05, .3, .05), ALLOY, rot=(0, 0, .14))          # 불빛 쪽을 가리키는 쇠 바늘
    p.tube([(-.02, -1.52, 1.29), (.06, -1.72, 1.29)], .05, ALLOY, n=5, taper=.05)
    for i in range(3):                                                # 쉬어 간 이들이 두고 간 지팡이
        p.tube([(-.95 + i * .22, .75, 0), (-.8 + i * .18, 1.05, 1.35 + i * .1)], .025, WOOD, n=5)
    p.tube([(.5, .1, .1), (.72, .05, .13), (.9, .16, .08)], .1, CLOTH, n=7, taper=.7)
    p.save("fd_lookout")


def rangepost():
    """야영지 서쪽 빈 길: 활터처럼 비워 둔 땅의 거리 말뚝. 마디 수가 문까지의 거리다. 둘레의 나무는 모두 베었다."""
    p, g = Piece(), random.Random(73)
    pole(p, (0, 0, -.1), (.04, .05, 2.35), .1, seed=1, n=9)
    for k in range(3):                                                # 흰 재를 바른 마디
        z = 1.45 + k * .28
        p.tube([(.025, .03, z), (.03, .035, z + .15)], .112, PALE, n=9)
    p.box((.04, -.09, 2.2), (.46, .05, .24), ALLOY, rot=(-.15, .03, 0))           # 등빛을 되쏘는 쇠판
    for i in range(6):
        a = math.tau * i / 6
        stone(p, (math.cos(a) * .3, math.sin(a) * .3, .1), (.32, .26, .28), i, g.uniform(0, 90))
    for i, (x, y, r) in enumerate(((-1.3, -.5, .24), (1.2, .5, .28), (.8, -1.1, .2), (-.9, .95, .22))):
        p.tube([(x, y, -.05), (x + .02, y, .2)], r, BARK, n=9, taper=.88)
        p.tube([(x + .02, y, .19), (x + .02, y, .23)], r * .87, CUT, n=9, taper=.9)
    for i in range(7):
        x, y = -1.6 + i * .52, -1.65 + .12 * (i % 2)
        pole(p, (x, y + .3, -.05), (x + .05, y - .22, .72), .04, seed=i, n=5, taper=.35, cut=False)         # 바깥으로 뉘어 박은 말뚝
    p.save("fd_rangepost")


if __name__ == "__main__":
    for f in (reaped, fences, seedpit, debt, dike, blind, firebreak, watchpit, mirror, crushed, boardwalk, trough, mapboard, ropeford, felled, jetty, waterlift, fishweir, harness, lookout, rangepost):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
