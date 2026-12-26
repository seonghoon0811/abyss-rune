"""빛 결정 숲(r2)에만 있는 물건 스물여섯(12-24, 기획서 29 「주인 없는 빛을 먹고 숲이 사람 쪽으로 걸어오는 곳」).

땅속 고대 도관이 새는 자리 위에 숲이 섰다. 뿌리가 빛을 빨아올리며 해마다 스무 걸음씩 넓어져, 옛 집과 길을 뿌리째 들어 올렸다.
그래서 이 숲의 것은 모두 새는 도관 쪽(모델에서는 +X)으로 기울고, 사람 것은 뿌리에 들리거나 감겼다.
빛은 새는 도관·결정·그 빛을 마신 어린 잎에만 있다. 줄기와 이끼는 스스로 빛나지 않는다.

    python3 tools/assets/forest_kit.py [이름…]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import (ALLOY, BARK, CLOTH, CUT, IRON, Piece, REED, ROPE, SOIL, STONE, Vector, WOOD, blades, heap, noise, pole, stone)  # noqa: E402

MOSS, LEAF, LUMEN, LEAK, CRYSTAL, HIDE, ROCK, BRICK = "wood_moss", "leaf_wood", "leaf_lumen", "leak_teal", "crystal_teal", "hide", "field_rock", "ash_brick"
TORN, DARK, BOARD = "wood_torn", "den_dark", "parchment"


# ---------------------------------------------------------------- 손
def limb(p, pts, r0, r1, mat=BARK, n=8, moss=0.0, seed=0, thick=.05):
    """굵기가 고르지 않은 뿌리·가지. moss = 등에 앉은 이끼의 폭(0이면 없음)."""
    pts = [Vector(q) for q in pts]
    fine = []
    for i in range(len(pts) - 1):                                      # 꺾인 데 없이
        a, b, c, d = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
        for k in range(3):
            t = k / 3
            fine.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    fine.append(pts[-1])
    m = len(fine) - 1

    def rad(v, a):
        return (r0 + (r1 - r0) * v) * (1 + .2 * noise.noise(Vector((math.cos(a) * 1.3 + seed, math.sin(a) * 1.3, v * 7 + seed * 2))))

    def frame(v):
        i = min(m - 1, int(v * m))
        c = fine[i].lerp(fine[i + 1], v * m - i)
        d = (fine[min(m, i + 1)] - fine[max(0, i - (1 if i == m - 1 else 0))]).normalized()
        s = d.cross(Vector((0, 0, 1)))
        s = s.normalized() if s.length > .08 else Vector((1, 0, 0))
        return c, s, s.cross(d).normalized()

    def f(u, v):
        c, s, up = frame(v)
        a = u * math.tau
        return c + (s * math.cos(a) + up * math.sin(a)) * rad(v, a)
    p.sheet(f, n, m, mat)
    if moss:
        def g(u, v):
            c, s, up = frame(v)
            a = math.pi / 2 + (u - .5) * math.pi * moss * (1 + .5 * noise.noise(Vector((v * 6, seed, 3))))
            puff = thick * math.sin(math.pi * u) * (.7 + .8 * noise.noise(Vector((u * 3, v * 11, seed + 5))) + .4)
            return c + (s * math.cos(a) + up * math.sin(a)) * (rad(v, a) - .015 + puff)
        p.sheet(g, 5, m, MOSS)
    return fine


def bole(p, h, r, seed, lean=(.5, 0), fins=5, moss=1.0, top=.55, nz=11):
    """줄기: 밑동이 판뿌리로 벌어지고 도관 쪽(+X)으로 기운다. 껍질 틈에 이끼 띠."""
    g = random.Random(seed)
    A = [math.tau * i / fins + g.uniform(-.3, .3) for i in range(fins)]

    def mid(z):
        k = max(0, z / h)
        return Vector((lean[0] * k ** 1.5 + .14 * math.sin(z * .55 + seed), lean[1] * k ** 1.5 + .12 * math.sin(z * .45 + seed * 2), z))

    def rad(a, z):
        k = max(0, z / h)
        q = r * (1 - (1 - top) * k)
        fin = max(math.cos((a - b + math.pi) % math.tau - math.pi) for b in A) ** 7 if z < h * .5 else 0
        flare = math.exp(-max(0, z) / (r * 1.5))
        return q * (1 + 1.25 * fin * flare + .3 * flare + .13 * noise.noise(Vector((math.cos(a) * 2 + seed, math.sin(a) * 2, z * .6))))

    def f(u, v):
        a, z = u * math.tau, -.25 + (h + .25) * v ** 1.45
        return mid(z) + Vector((math.cos(a), math.sin(a), 0)) * rad(a, z)
    p.sheet(f, 20, nz, BARK)
    for i, a in enumerate(A):                                          # 땅 위로 기는 뿌리
        L, w = r * g.uniform(4.2, 6.8), g.choice((-1, 1)) * g.uniform(.35, .8)

        def at(d, turn, z, a=a):
            return (math.cos(a + turn) * d, math.sin(a + turn) * d, z)
        q = [at(r * 1.1, 0, r * .62), at(r * 1.9, .06 * w, r * .24), at(L * .5, .3 * w, .1), at(L * .72, .05 * w, .13), at(L * .9, w * .75, .03), at(L, w * 1.05, -.12)]
        limb(p, q, r * .36, r * .07, seed=seed + i, n=7, moss=.8 if i % 2 == 0 else 0, thick=.06)
        if i % 2:                                                      # 갈라진 잔뿌리
            limb(p, [q[2], at(L * .66, -.2 * w, .07), at(L * .85, -.5 * w, -.1)], r * .15, r * .05, seed=seed + i, n=5)
    if moss:
        for i in range(3):                                             # 줄기에 붙은 이끼 띠: 카메라 쪽(남동) 둘, 북 하나
            a0, w, hi = -.8 + i * 1.9 + g.uniform(-.3, .3), g.uniform(.35, .6) * moss, h * g.uniform(.25, .5)

            def m(u, v, a0=a0, w=w, hi=hi, i=i):
                z = -.05 + hi * v
                a = a0 + (u - .5) * w * 2 * (1 - .75 * v) * (1 + .5 * noise.noise(Vector((v * 5, i, seed))))
                q = rad(a, z) - .02 + .07 * math.sin(math.pi * u) * (1 - v * .7)
                return mid(z) + Vector((math.cos(a), math.sin(a), 0)) * q
            p.sheet(m, 4, 8, MOSS)
    return mid, rad


def frond(p, at, a, L, h, w, mat=LEAF, seed=0, n=9, droop=.75):
    """고사리 잎 한 장: 휜 잎줄기 양쪽으로 깃처럼 갈라진 조각. 끝으로 갈수록 짧고 처진다."""
    at = Vector(at)
    d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    k = p._m(mat)

    def mid(v):
        return at + d * L * v + Vector((0, 0, h * math.sin(min(1, v * 1.25) * math.pi * .62) - droop * h * v ** 3)) + s * .05 * math.sin(v * 3 + seed)
    p.tube([mid(v) for v in (0, .3, .6, .85, 1)], .012, mat, n=3, taper=.3)
    for i in range(n):
        v = .16 + .82 * i / n
        q = 1.25 * w * math.sin(math.pi * min(1, .2 + v * .8)) ** .7 + .02
        for e in (-1, 1):
            c, g = mid(v), L * .055
            tip = c + s * e * q + d * q * .45 + Vector((0, 0, -.3 * q))
            m = c.lerp(tip, .45) + Vector((0, 0, .02))
            f = p.bm.faces.new([p.bm.verts.new(x) for x in (c, m - d * g, tip, m + d * g)])
            f.material_index, f.smooth = k, True


def leaves(p, pts, n, size, mat, seed):
    """가지에 달린 잎: 짧고 처진 조각."""
    g = random.Random(seed)
    for _ in range(n):
        i = g.randrange(1, len(pts))
        at = Vector(pts[i - 1]).lerp(Vector(pts[i]), g.random())
        a, L = g.uniform(0, math.tau), size * g.uniform(.7, 1.3)
        d, s = Vector((math.cos(a), math.sin(a), g.uniform(-.7, .1))), Vector((-math.sin(a), math.cos(a), 0))
        p.sheet(lambda u, v, at=at, d=d, s=s, L=L: at + d * L * v + s * (u - .5) * L * .55 * math.sin(math.pi * (.1 + .85 * v)) + Vector((0, 0, -.18 * L * v * v)), 1, 3, mat)


def shard(p, at, d, L, r, mat=CRYSTAL, n=6, seed=0):
    """결정 하나: 모난 기둥과 뾰족한 끝."""
    g = random.Random(seed)
    at, d = Vector(at), Vector(d).normalized()
    s = d.cross(Vector((0, 0, 1)))
    s = s.normalized() if s.length > .1 else Vector((1, 0, 0))
    t = d.cross(s)
    A = [math.tau * i / n + g.uniform(-.16, .16) for i in range(n)]
    k = p._m(mat)
    rows = [[p.bm.verts.new(at + d * z + (s * math.cos(a) + t * math.sin(a)) * q) for a in A] for z, q in ((0, r * .8), (L * .3, r), (L * g.uniform(.74, .84), r * .8))]
    tip = p.bm.verts.new(at + d * L + s * r * g.uniform(-.3, .3))
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            p.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])).material_index = k
    for i in range(n):
        p.bm.faces.new((rows[-1][i], rows[-1][(i + 1) % n], tip)).material_index = k


def ashlar(p, at, size, seed, yaw):
    """잰 듯 깎은 돌(많이 쌓을 것이라 성기게)."""
    g = random.Random(seed)
    p.box(at, [v * g.uniform(.94, 1.0) for v in size], STONE, (g.uniform(-.02, .02), g.uniform(-.02, .02), math.radians(yaw)), .045)


# ---------------------------------------------------------------- 나무와 덤불
def wd_tree_a():
    p, g = Piece(), random.Random(1)
    mid, _ = bole(p, 11, .62, 21, (1.5, .2))
    for z, a in ((6.4, .4), (7.8, -1.2), (9.0, 1.9)):
        q = [mid(z), mid(z) + Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, .9)), mid(z) + Vector((math.cos(a) * 2.8 + .5, math.sin(a) * 2.6, 1.3))]
        limb(p, q, .2, .06, n=6, moss=.7, seed=z)
        leaves(p, q, 30, .21, LEAF, int(z * 10))
    p.save("wd_tree_a", both=(LEAF,))


def wd_tree_b():
    """두 갈래로 자란 나무: 한 갈래가 빛 쪽으로 눕듯이 기울었다."""
    p = Piece()
    mid, _ = bole(p, 10, .54, 22, (.4, -.6), fins=6)
    q = [mid(1.6), (1.1, .1, 3.0), (2.3, .3, 5.2), (3.6, .2, 7.6)]
    limb(p, q, .36, .16, n=9, moss=.75, seed=4)
    leaves(p, q[2:], 26, .21, LEAF, 3)
    q = [mid(7), mid(7) + Vector((-.6, 1.2, 1)), mid(7) + Vector((-.2, 2.5, 1.5))]
    limb(p, q, .17, .05, n=5, seed=5)
    leaves(p, q, 26, .21, LEAF, 4)
    p.save("wd_tree_b", both=(LEAF,))


def wd_tree_c():
    """덩굴이 감아 오른 굵은 나무."""
    p, g = Piece(), random.Random(3)
    mid, rad = bole(p, 12, .8, 23, (1.1, .5), fins=7)
    for k in (0, 1):
        q = [mid(z) + Vector((math.cos(k * 3 + z * .75), math.sin(k * 3 + z * .75), 0)) * (rad(k * 3 + z * .75, z) + .04) for z in (.1, 1, 2, 3, 4, 5, 6, 7)]
        limb(p, q, .1, .05, n=5, seed=k)
        leaves(p, q, 26, .17, LEAF, 30 + k)
    p.save("wd_tree_c", both=(LEAF,))


def wd_sapling():
    """빛을 마신 어린나무 셋: 가늘고 한쪽으로 휘었고, 끝 잎만 옅게 켜졌다."""
    p, g = Piece(), random.Random(4)
    for i, (x, y, h) in enumerate(((0, 0, 2.7), (.55, .4, 2.0), (-.45, .35, 1.6))):
        q = [(x, y, -.1), (x + .08, y, h * .4), (x + .3 * h * .5, y + .05, h * .8), (x + .5 * h * .62, y + .1, h)]
        limb(p, q, .05, .018, n=5, seed=i)
        leaves(p, q[1:3], 16, .19, LEAF, 40 + i)
        leaves(p, q[2:], 12, .17, LUMEN, 50 + i)
    p.save("wd_sapling", both=(LEAF, LUMEN))


def wd_fern():
    p, g = Piece(), random.Random(5)
    for i in range(11):
        frond(p, (g.uniform(-.08, .08), g.uniform(-.08, .08), 0), math.tau * i / 11 + g.uniform(-.2, .2), g.uniform(.75, 1.15), g.uniform(.45, .75), .15, seed=i)
    for i in range(3):                                                 # 아직 말린 새순
        a = g.uniform(0, math.tau)
        p.tube([(0, 0, 0), (math.cos(a) * .1, math.sin(a) * .1, .4), (math.cos(a) * .2, math.sin(a) * .2, .6), (math.cos(a) * .3, math.sin(a) * .3, .55), (math.cos(a) * .24, math.sin(a) * .24, .47)], .02, LUMEN, n=4, taper=.6)
    p.save("wd_fern", both=(LEAF,))


def wd_fern_b():
    """넓게 깔린 고사리 떼."""
    p, g = Piece(), random.Random(6)
    for x, y, k in ((0, 0, 1), (.95, .4, .75), (-.8, .5, .8), (.25, -.85, .65)):
        for i in range(8):
            frond(p, (x, y, 0), math.tau * i / 8 + g.uniform(-.3, .3), k * g.uniform(.7, 1.05), k * g.uniform(.4, .6), .14 * k, seed=i, n=7)
    p.save("wd_fern_b", both=(LEAF,))


def wd_mossbed():
    """이끼 방석: 땅에 눌어붙은 낮은 덩이. 둥근 돌로 읽히지 않게 낮고 넓으며, 짧은 이끼 순이 결을 흐린다."""
    p, g = Piece(), random.Random(7)
    beds = ((0, 0, 1.0, .17), (.95, .4, .7, .12), (-.8, .5, .65, .1), (.3, -.8, .6, .09))
    for i, (x, y, r, h) in enumerate(beds):
        heap(p, (x, y, -.04), r, r * .8, h, MOSS, 60 + i, 0, 14, 5)
    for i in range(150):
        x, y, r, h = beds[g.choice((0, 0, 0, 1, 1, 2, 2, 3))]
        a, k = g.uniform(0, math.tau), math.sqrt(g.random()) * 1.05
        at = Vector((x + math.cos(a) * r * k, y + math.sin(a) * r * .8 * k, h * max(0, 1 - k * k) - .05))
        t, L = g.uniform(0, math.tau), g.uniform(.09, .2)
        d, w = Vector((math.cos(t) * .5, math.sin(t) * .5, 1)) * L, Vector((-math.sin(t), math.cos(t), 0)) * L * .32
        p.sheet(lambda u, v, at=at, d=d, w=w: at + d * v + w * (u - .5) * (1 - .8 * v), 1, 1, LEAF)
    p.save("wd_mossbed", both=(LEAF,))


def wd_fallen():
    """넘어진 거목: 밑동 뿌리판이 벽처럼 섰고 등에 이끼와 어린나무가 자란다. 길이 9m."""
    p, g = Piece(), random.Random(8)
    q = [(-4.4, 0, .75), (-2, .1, .72), (1, -.05, .66), (4.6, .15, .5)]
    limb(p, q, .82, .5, n=14, moss=1.0, seed=8, thick=.12)
    for i in range(11):                                                # 뿌리판
        a = math.tau * i / 11 + g.uniform(-.2, .2)
        L = g.uniform(1.1, 1.9)
        y, z = math.cos(a), math.sin(a)
        if .8 + z * L < 0:
            L = .8 / -z
        limb(p, [(-4.2, y * .4, .8 + z * .4), (-4.6, y * L * .6, .8 + z * L * .6), (-4.55 + g.uniform(-.3, .3), y * L, .8 + z * L)], .24, .05, n=5, seed=i)
    heap(p, (-4.3, 0, 0), 1.3, 1.7, .5, SOIL, 9, 0, 14, 4)
    p.sheet(lambda u, v: Vector((-4.42 - .12 * math.sin(v * 3), math.cos(u * math.tau) * v * 1.15, .85 + math.sin(u * math.tau) * v * .95)), 14, 3, SOIL)
    for x in (-1.6, 1.3, 2.6):
        qq = [(x, 0, 1.4), (x + .1, 0, 2.0), (x + .4, .05, 2.6)]
        limb(p, qq, .035, .014, n=4, seed=x)
        leaves(p, qq, 7, .26, LUMEN if x > 2 else LEAF, int(x * 10))
    p.save("wd_fallen", both=(LEAF, LUMEN, SOIL))


# ---------------------------------------------------------------- 뿌리
def wd_rootwall():
    """땅에서 솟아 얽힌 뿌리 울(폭 5m, 높이 1.7m): 이 숲의 담."""
    p, g = Piece(), random.Random(9)
    for i in range(5):                                                 # 길게 누운 굵은 뿌리: 서로 위아래로 넘나든다
        y, h = -.5 + i * .25, (.5, 1.25, .85, 1.5, .6)[i]
        q = [(-2.9 - .2 * i, y, -.3)] + [(-2.0 + k * 1.0, y * math.cos(k * 1.7 + i) + .12, h * (.55 + .45 * math.sin(k * 1.35 + i * 2.1))) for k in range(5)] + [(2.8 + .15 * i, -y, -.3)]
        limb(p, q, g.uniform(.24, .34), g.uniform(.14, .2), n=8, moss=.95 if i in (1, 3, 4) else 0, seed=i * 1.7, thick=.08)
    for i in range(9):                                                 # 그 사이를 꿰는 가는 뿌리
        x = -2.3 + i * .57
        q = [(x, g.choice((-.6, .6)), -.2), (x + .2, .3 * (-1) ** i, g.uniform(.3, .7)), (x + g.uniform(.3, .8), -.32 * (-1) ** i, g.uniform(.7, 1.45)), (x + g.uniform(.6, 1.3), g.uniform(-.2, .2), g.uniform(.2, .7))]
        limb(p, q, .1, .035, n=5, seed=i)
    heap(p, (0, 0, -.08), 2.7, .8, .42, SOIL, 10, 0, 16, 4)
    p.save("wd_rootwall", both=(MOSS,))


def wd_rootarch():
    """길 위로 넘어간 뿌리 아치(안쪽 폭 5m, 높이 3.6m)."""
    p, g = Piece(), random.Random(10)
    for i, (y, r, h) in enumerate(((0, .42, 3.9), (.5, .27, 3.5), (-.42, .22, 4.2))):
        k = i * .22
        limb(p, [(-3.4 - k, y, -.3), (-2.95 - k, y * .9, 1.6), (-1.6, y * .6, h * .93), (.3, y * .2, h), (1.9, y * .6, h * .86), (2.95 + k, y, 1.5), (3.6 + k, y * 1.3, -.3)], r, r * .7, n=9, moss=.9, seed=11 + i, thick=.09)
    for x, z in ((-1.5, 3.3), (-.4, 3.55), (.7, 3.5), (1.6, 3.2)):     # 늘어진 잔뿌리
        q = [(x, .1, z), (x + .05, .12, z - .5), (x + .12, .1, z - g.uniform(.7, 1.1))]
        p.tube(q, .025, BARK, n=4, taper=.4)
        leaves(p, q, 3, .22, LUMEN, int(x * 10) + 20)
    p.save("wd_rootarch", both=(LUMEN, MOSS))


def _brickwall(p, g, a, b, h, seed, lift, broken=.0):
    """벽돌 담 한 면. lift(x, y, z) = 뿌리가 들어 올린 기울기."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    d = (b - a).normalized()
    s = Vector((-d.y, d.x, 0))
    L = (b - a).length
    k = max(3, int(L / .5))

    def top(u):
        return h * (1 - broken * max(0, .5 + .9 * noise.noise(Vector((u * 5, seed, 0)))))
    for side in (-1, 1):
        p.sheet(lambda u, v, side=side: lift(a + d * L * u + s * side * .14 + Vector((0, 0, top(u) * v))), k, 3, BRICK)
    p.sheet(lambda u, v: lift(a + d * L * u + s * (v - .5) * .28 + Vector((0, 0, top(u)))), k, 1, BRICK)
    for u in (0, 1):
        p.sheet(lambda w, v, u=u: lift(a + d * L * u + s * (w - .5) * .28 + Vector((0, 0, top(u) * v))), 1, 3, BRICK)


def wd_house():
    """뿌리에 들린 집: 벽돌집 한 채가 도관 쪽으로 열두 도 기운 채 뿌리 위에 떠 있다. 문은 허리 높이에 매달렸다."""
    p, g = Piece(), random.Random(12)
    ang = math.radians(12)

    def lift(q):
        q = Vector(q)
        x, z = q.x * math.cos(ang) + q.z * math.sin(ang), -q.x * math.sin(ang) + q.z * math.cos(ang)
        return Vector((x, q.y, z + .85))
    W, D, H = 2.3, 1.8, 2.3
    _brickwall(p, g, (-W, D), (W, D), H, 1, lift, .15), _brickwall(p, g, (-W, -D), (-W, D), H, 2, lift, .2), _brickwall(p, g, (W, D), (W, -D), H, 3, lift, .55)
    _brickwall(p, g, (-W, -D), (-.55, -D), H, 4, lift, .1), _brickwall(p, g, (.45, -D), (W, -D), H * .75, 5, lift, .6)
    p.sheet(lambda u, v: lift((-W + 2 * W * u, -D + 2 * D * v, .02)), 4, 3, "plank")
    p.sheet(lambda u, v: lift((-W + 2 * W * u, -D + 2 * D * v, -.22)), 4, 3, SOIL)
    p.box(lift((-.05, -D, H * .92)), (1.3, .22, .2), WOOD, (0, ang, 0))
    p.box(lift((-.62, -D - .4, .95)), (.08, .85, 1.75), "plank", (0, ang, .15))       # 열린 문짝
    for x in (-1.7, -.6, .5):                                          # 남은 서까래와 떨어지다 걸린 지붕
        p.tube([lift((x, -D - .3, H + .05)), lift((x + .08, 0, H + .75)), lift((x + .1, D + .3, H + .1))], .08, WOOD, n=6)
    p.sheet(lambda u, v: lift((-W - .3 + 2.6 * u, -D * .1 + (D + .5) * v, H + .85 - .72 * v + .06 * noise.noise(Vector((u * 4, v * 4, 1))))), 5, 4, "roof_hide")
    for i, (x, y, a) in enumerate(((-2.4, -1.4, 3.6), (-2.3, 1.2, 2.5), (-1.0, -2.0, 4.6), (.8, -1.9, 4.9), (2.2, -1.0, 5.8), (2.1, 1.3, .6), (0, 1.9, 1.5))):
        c, s = math.cos(a), math.sin(a)                                # 집을 움켜쥔 뿌리
        z = lift((x, y, 0)).z
        limb(p, [(x + c * 1.5, y + s * 1.5, -.25), (x + c * .75, y + s * .75, z * .55), (x + c * .1, y + s * .1, z - .05), (x + c * .12, y + s * .12, z + 1.0), (x * .92, y * .92, z + 1.7)], .3, .07, n=7, moss=.75 if i % 2 else 0, seed=i + 13)
    limb(p, [(-1.2, 0, -.3), (-.5, .1, .5), (.6, .2, .35), (1.6, .1, -.2)], .5, .3, n=9, seed=33)
    for i in range(12):
        a, d = g.uniform(3.4, 6.2), g.uniform(2.5, 3.6)
        p.box((math.cos(a) * d, math.sin(a) * d * .85, .06), (.3, .16, .13), BRICK, rot=(g.uniform(-.3, .3), g.uniform(-.3, .3), g.uniform(0, 3)))
    p.save("wd_house", both=(BRICK, "plank", "roof_hide", SOIL))


def wd_paving():
    """뿌리가 밑에서 밀어 올린 옛 길: 판석이 지붕처럼 갈라져 섰다."""
    p, g = Piece(), random.Random(14)
    limb(p, [(-2.3, -.6, -.2), (-1, -.2, .22), (.3, .1, .3), (1.5, .4, .18), (2.4, .9, -.2)], .24, .15, n=8, moss=.8, seed=15)
    for i in range(6):
        for s in (-1, 1):
            x = -1.7 + i * .68
            t = max(0, 1 - abs(x) / 2.2)
            stone(p, (x, .1 + x * .24 + s * (.46 + .06 * t), .06 + .2 * t), (.62, .78, .13), 70 + i * 2 + s, 14 + g.uniform(-6, 6), .06, tilt=(-s * 34 * t + g.uniform(-4, 4), g.uniform(-5, 5)))
    for i in range(5):
        blades(p, (g.uniform(-1.6, 1.6), g.uniform(-.5, .8), .1), 4, .3, .12, REED, 90 + i, .008)
    p.save("wd_paving", both=(MOSS,))


# ---------------------------------------------------------------- 사람 자리
def wd_sign():
    """덧쓴 경고판: 해마다 물러난 자리에 다시 세우며 판자를 겹쳐 박았다. 맨 밑 판은 뿌리가 물었다."""
    p, g = Piece(), random.Random(16)
    pole(p, (-.5, 0, -.2), (-.42, .03, 2.2), .075, WOOD, 1), pole(p, (.55, .02, -.2), (.6, 0, 2.0), .07, WOOD, 2)
    for i, (z, w, a) in enumerate(((.55, 1.5, .05), (.95, 1.35, -.07), (1.33, 1.6, .03), (1.72, 1.3, -.05))):
        p.box((.05 + g.uniform(-.06, .06), -.1 - .02 * (i % 2), z), (w, .05, .33), "plank", (0, a, 0), .008)
        for k in range(g.choice((4, 5, 6))):                           # 먹으로 그은 글: 짧은 획
            x = -w * .38 + k * w * .16
            p.box((.05 + x, -.135 - .02 * (i % 2), z + g.uniform(-.03, .03)), (.03, .012, g.uniform(.1, .2)), "char_stalk", (0, a + g.uniform(-.5, .5), 0), 0)
            p.box((.05 + x + .04, -.135 - .02 * (i % 2), z + g.uniform(-.06, .06)), (.1, .012, .025), "char_stalk", (0, a + g.uniform(-.2, .2), 0), 0)
    limb(p, [(-1.1, -.3, -.15), (-.6, -.24, .4), (.1, -.22, .62), (.7, -.2, .5), (1.1, -.3, -.12)], .1, .05, n=6, moss=.7, seed=17)
    p.tube([(-.42, .0, 2.1), (-.42, -.35, 2.16)], .02, IRON, n=5)       # 덮개를 씌운 등
    p.box((-.42, -.36, 1.92), (.16, .16, .24), IRON), p.sheet(lambda u, v: Vector((-.42 + math.cos(u * math.tau) * (.05 + .15 * v), -.36 + math.sin(u * math.tau) * (.05 + .15 * v), 2.12 - .42 * v)), 8, 3, CLOTH)
    p.save("wd_sign", both=(CLOTH, MOSS))


def wd_bridle():
    """굴레 걸이: 짐승 머리 크기로 엮은 가죽 굴레를 크기대로 걸었다. 입마개에 피리 구멍이 뚫린 뼈가 달렸다."""
    p, g = Piece(), random.Random(18)
    for x in (-1.25, 1.25):
        pole(p, (x, 0, -.2), (x + .04, 0, 1.95), .075, WOOD, int(x * 9)), pole(p, (x, .55, -.1), (x + .02, .02, 1.3), .05, WOOD, int(x * 7))
    pole(p, (-1.5, 0, 1.85), (1.5, .02, 1.8), .06, WOOD, 5)
    for i, x in enumerate((-.95, -.4, .15, .62, 1.0)):
        k = (1.25, 1.0, 1.1, .7, .5)[i]
        z = 1.72 - .42 * k
        for j in range(3):
            q = [(x + math.cos(a) * .2 * k, -.06 + math.sin(a) * .1 * k - j * .05, z - (j - 1) * .2 * k + math.sin(a) * .05) for a in (math.tau * t / 8 for t in range(9))]
            p.tube(q, .018, HIDE, n=4)
        for s in (-1, 1):
            p.tube([(x, 0, 1.8), (x + s * .16 * k, -.05, z + .26 * k), (x + s * .19 * k, -.1, z - .22 * k), (x + s * .05, -.12, z - .5 * k)], .015, HIDE, n=4)
        p.tube([(x - .13 * k, -.16, z - .24 * k), (x + .13 * k, -.16, z - .2 * k)], .028, "bone", n=6)
    p.save("wd_bridle")


def wd_pen():
    """길들이는 우리: 산 나무를 휘어 묶은 살. 한쪽이 안에서 밖으로 부러졌다. 지름 4.4m."""
    p, g = Piece(), random.Random(19)
    for i in range(17):
        a = math.tau * i / 17
        c, s = math.cos(a), math.sin(a)
        if i in (12, 13, 14):
            p.tube([(c * 2.2, s * 2.2, -.15), (c * 2.3, s * 2.3, .45), (c * 2.5, s * 2.5, .62)], .07, TORN, n=5, taper=.7)
            p.tube([(c * 2.6, s * 2.6, .07), (c * 3.9, s * 3.9 + (i - 13) * .4, .1)], .06, BARK, n=5, taper=.5)
            continue
        limb(p, [(c * 2.2, s * 2.2, -.2), (c * 2.35, s * 2.35, .9), (c * 1.9, s * 1.9, 1.9), (c * 1.0, s * 1.0, 2.55)], .075, .035, n=5, seed=i)
    for z, r in ((.6, 2.32), (1.3, 2.25), (2.0, 1.85)):
        p.tube([(math.cos(a) * r, math.sin(a) * r, z + .04 * math.sin(a * 5)) for a in (math.tau * (t - 1.9) / 17 for t in range(1, 15 + 1))], .035, ROPE, n=4)
    heap(p, (0, .2, -.02), 1.3, 1.1, .1, "hay_straw", 20, .4, 14, 3)
    p.save("wd_pen")


def wd_hut():
    """도브의 움막: 두 뿌리 사이에 서까래를 걸고 가죽을 덮었다. 창에는 가죽을 세 겹 대고 못을 박아 빛이 새지 않는다. 앞에 덫이 걸려 있다."""
    p, g = Piece(), random.Random(21)
    for s in (-1, 1):
        limb(p, [(s * 2.7, 1.9, -.3), (s * 2.5, 1.5, 1.7), (s * 2.1, .4, 2.3), (s * 2.3, -1.4, 1.0), (s * 2.6, -2.5, -.3)], .42, .24, n=9, moss=.85, seed=22 + s, thick=.09)
    for i in range(6):
        x = -1.9 + i * .76
        pole(p, (x, -1.35, 1.75), (x + .03, 1.7, 2.55), .06, WOOD, i)
    p.sheet(lambda u, v: Vector((-2.2 + 4.4 * u, -1.6 + 3.5 * v, 1.84 + .82 * v - .1 * math.sin(u * math.pi * 5) ** 2 + .05 * noise.noise(Vector((u * 6, v * 5, 3))))), 15, 6, "roof_hide")
    for x in (-2.0, -.6, .55, 2.0):
        pole(p, (x, -1.35, -.2), (x, -1.32, 1.8), .075, WOOD, int(x * 10))
    for a, b in ((-2.0, -.6), (.55, 2.0)):                             # 널벽
        for i in range(5):
            p.box(((a + b) / 2, -1.36, .18 + i * .35), (b - a, .06, .33), "plank", (0, g.uniform(-.015, .015), 0), .008)
    for i, z in enumerate((1.1, 1.13, 1.08)):                          # 창을 막은 가죽 세 겹
        p.sheet(lambda u, v, i=i, z=z: Vector((.95 + .72 * u - i * .05, -1.42 - .025 * i - .02 * math.sin(u * 6), z + .34 - .68 * v + .03 * math.sin(u * 5 + i))), 4, 3, HIDE if i != 1 else "fur")
    p.sheet(lambda u, v: Vector((-.55 + .75 * u, -1.38 - .07 * math.sin(u * 9), 1.75 - 1.6 * v)), 8, 4, HIDE)      # 문 가죽
    p.sheet(lambda u, v: Vector((-2.1 + 4.2 * u, 1.5, .0 + 2.4 * v)), 2, 2, SOIL)
    p.box((.2, -1.2, .9), (1.1, .02, 1.7), DARK, bevel=0)
    pole(p, (2.35, -1.9, 1.5), (3.4, -2.2, 1.45), .045, WOOD, 40), pole(p, (3.35, -2.2, -.2), (3.38, -2.2, 1.55), .06, WOOD, 41)
    for x in (2.65, 3.0):                                              # 걸린 덫
        for s in (-1, 1):
            p.tube([(x + s * .16 * math.cos(a), -2.05, 1.05 + .2 * math.sin(a)) for a in (math.pi * t / 5 - math.pi / 2 for t in range(6))], .018, IRON, n=4)
        p.tube([(x, -2.05, 1.45), (x, -2.05, 1.25)], .012, IRON, n=4)
    stone(p, (-1.5, -2.2, .16), (.5, .42, .34), 44, 20)
    for i in range(3):
        pole(p, (-2.6 + i * .12, -2.3, .06 + i * .02), (-1.9 + i * .1, -2.9, .08), .055, BARK, i + 50)
    p.save("wd_hut", both=("roof_hide", HIDE, "fur", SOIL, MOSS))


def wd_trap():
    """통나무 떨어뜨림 덫: 기둥 둘 사이에 매단 통나무, 밑에 미끼 자리. 그을음을 발라 빛나지 않는다."""
    p, g = Piece(), random.Random(24)
    for x in (-1.2, 1.2):
        pole(p, (x, -.35, -.2), (x * .97, .02, 2.3), .07, BARK, int(x * 5)), pole(p, (x, .4, -.2), (x * .97, 0, 2.35), .07, BARK, int(x * 6))
    pole(p, (-1.45, 0, 2.2), (1.45, 0, 2.18), .075, BARK, 7)
    limb(p, [(-1.1, 0, 1.35), (0, .02, 1.38), (1.1, 0, 1.32)], .24, .22, "bark_char", 9, seed=25)
    for x in (-.8, .8):
        p.tube([(x, 0, 2.2), (x, .02, 1.55)], .02, ROPE, n=4)
    p.tube([(1.1, 0, 2.1), (1.35, -.5, 1.1), (1.0, -.9, .12), (.1, -.2, .1)], .012, ROPE, n=4)
    p.box((0, -.1, .05), (.5, .3, .05), WOOD), p.box((.03, -.12, .11), (.2, .13, .08), HIDE)
    p.save("wd_trap")


def wd_walk():
    """사냥꾼의 나무다리: 나무 몸통에 두른 마루(높이 4m)와 줄사다리, 난간. 밑으로 지나다닌다."""
    p, g = Piece(), random.Random(26)
    bole(p, 11, .6, 27, (.3, .1), fins=5)
    for i in range(20):                                                # 둘러 깐 널
        a = math.tau * i / 20
        if i in (15, 16):
            continue
        p.box((math.cos(a) * 1.45, math.sin(a) * 1.45, 4.05 + g.uniform(-.02, .02)), (1.55, .5, .07), "plank", (0, 0, a + g.uniform(-.03, .03)), .006)
    for i in range(6):
        a = math.tau * i / 6 + .2
        c, s = math.cos(a), math.sin(a)
        p.tube([(c * .55, s * .55, 2.7), (c * 2.0, s * 2.0, 4.0)], .07, WOOD, n=6)
        pole(p, (c * 2.1, s * 2.1, 3.95), (c * 2.12, s * 2.12, 5.0), .05, WOOD, i)
    for z in (4.5, 4.92):
        p.tube([(math.cos(a) * 2.12, math.sin(a) * 2.12, z + .03 * math.sin(a * 6)) for a in (math.tau * t / 20 - .9 for t in range(17))], .022, ROPE, n=4)
    for s in (-.2, .2):
        p.tube([(s, -2.05, 4.05), (s * 1.1, -2.1, 2), (s * 1.2, -2.2, .05)], .02, ROPE, n=4)
    for i in range(10):
        pole(p, (-.24, -2.08 - .01 * i, 3.75 - i * .38), (.24, -2.08 - .01 * i, 3.74 - i * .38), .022, WOOD, i)
    p.save("wd_walk", both=(MOSS,))


def wd_walk_cut():
    """끊긴 다리 끝: 줄 난간과 발판이 늘어져 땅에 끌린다. 끝 판자에 화살을 꽂아 길을 가리켰다."""
    p, g = Piece(), random.Random(28)
    for y in (-.45, .45):
        p.tube([(-2.4, y, 3.9), (-1.6, y, 2.6), (-.6, y * 1.05, 1.2), (.6, y * 1.1, .25), (1.7, y * 1.3, .06)], .025, ROPE, n=4)
        p.tube([(-2.4, y * 1.2, 4.7), (-1.5, y * 1.25, 3.3), (-.4, y * 1.3, 1.6), (.9, y * 1.5, .3), (1.9, y * 1.9, .05)], .02, ROPE, n=4)
    for i in range(15):
        if i in (4, 9, 10):
            continue
        t = i / 14
        x = -2.3 + 4.0 * t
        z = 3.8 * (1 - t) ** 1.5 + .06
        p.box((x, g.uniform(-.05, .05), z), (.2, 1.0, .05), "plank", (g.uniform(-.1, .1), .9 * (1 - t) if t < .75 else g.uniform(-.1, .1), g.uniform(-.1, .1)), .005)
    pole(p, (-2.5, -.6, -.2), (-2.42, -.6, 4.9), .1, BARK, 3), pole(p, (-2.5, .6, -.2), (-2.42, .6, 4.9), .1, BARK, 4)
    p.tube([(1.3, .05, .1), (1.75, .2, .75)], .012, WOOD, n=4)
    p.save("wd_walk_cut")


def wd_weave():
    """푸른숨 마을의 집: 산 가지를 엮어 자라게 한 둥근 집. 창도 등도 없고, 문턱에 이끼를 길렀다."""
    p, g = Piece(), random.Random(29)

    def dome(a, k, r=2.4, h=3.0):
        q = r * math.cos(k * math.pi / 2) ** .62
        return Vector((math.cos(a) * q, math.sin(a) * q, h * math.sin(k * math.pi / 2)))
    p.sheet(lambda u, v: dome(-math.pi / 2 + .36 + u * (math.tau - .72), v * .97) * .95, 26, 7, "daub")
    p.sheet(lambda u, v: dome(-math.pi / 2 - .37 + .74 * u, .44 + v * .53) * .95, 5, 4, "daub")
    p.sheet(lambda u, v: Vector((-.9 + 1.8 * u, -1.95, 1.75 * v)), 2, 2, DARK)
    limb(p, [dome(-math.pi / 2 + .02, k) for k in (.42, .6, .8, .97)], .07, .04, n=5, seed=77)
    for i in range(22):
        a = -math.pi / 2 + .36 + (math.tau - .72) * i / 21
        sw = .5 if i % 2 else -.5
        limb(p, [dome(a + sw * k, k) + Vector((0, 0, -.2 if k == 0 else 0)) for k in (0, .25, .5, .75, .97)], .075, .04, n=5, seed=i, moss=.8 if i % 5 == 0 else 0)
    for k in (.16, .36, .58):
        q = [dome(-math.pi / 2 + .36 + (math.tau - .72) * i / 24, k + .02 * math.sin(i * 2.4)) * 1.02 for i in range(25)]
        p.tube(q, .035, BARK, n=4)
    limb(p, [(-.85, -2.25, -.2), (-.75, -2.4, 1.3), (0, -2.45, 2.05), (.75, -2.4, 1.3), (.85, -2.25, -.2)], .13, .11, n=7, moss=.8, seed=30)
    p.sheet(lambda u, v: Vector((-.62 + .6 * u, -2.3 - .06 * math.sin(u * 8), 1.75 - 1.6 * v)), 6, 3, CLOTH)
    heap(p, (0, -2.7, -.02), .9, .45, .12, MOSS, 31, 0, 12, 3)
    for i in range(5):
        a = g.uniform(0, math.tau)
        q = [dome(a, .9), dome(a, .97) + Vector((.2, 0, .5)), dome(a, .97) + Vector((.5, 0, .9))]
        limb(p, q, .03, .012, n=4, seed=i)
        leaves(p, q, 6, .3, LEAF, 70 + i)
    p.save("wd_weave", both=("daub", CLOTH, LEAF, MOSS))


def wd_mossrack():
    """이끼 말리는 시렁: 층층이 이끼를 널고, 맨 아래 칸에 갓 뜯은 것이 옅게 켜져 있다."""
    p, g = Piece(), random.Random(32)
    for x in (-1.0, 1.0):
        for y in (-.35, .35):
            pole(p, (x, y, -.15), (x + g.uniform(-.03, .03), y, 1.75), .045, WOOD, int(x * 9 + y * 5))
    for i, z in enumerate((.45, .95, 1.45)):
        for y in (-.3, 0, .3):
            pole(p, (-1.15, y, z), (1.15, y, z + .01), .024, WOOD, i * 3 + int(y * 10))
        for k in range(4):
            x = -.8 + k * .53
            m = LUMEN if i == 0 and k < 2 else MOSS if i < 2 else "leaf_dull"
            p.sheet(lambda u, v, x=x, z=z, k=k: Vector((x - .22 + .44 * u, -.36 + .72 * v, z + .04 + .05 * math.sin(math.pi * u) * math.sin(math.pi * v) + .03 * noise.noise(Vector((u * 5 + k, v * 5, z))) - .25 * max(0, abs(v - .5) - .36))), 4, 5, m)
    p.save("wd_mossrack", both=(MOSS, LUMEN, "leaf_dull"))


# ---------------------------------------------------------------- 빛
def wd_crystal():
    """빛 결정: 터진 도관 토막에서 자라 나와 한쪽으로 기울었다. 사람 키 절반을 넘는다."""
    p, g = Piece(), random.Random(33)
    for i, (x, y, dx, dy, L, r) in enumerate(((0, 0, .45, .05, 2.0, .3), (.3, .3, .8, .3, 1.35, .2), (-.3, .1, .05, .25, 1.45, .22), (.15, -.35, .6, -.55, 1.15, .18), (-.25, -.3, -.2, -.5, .85, .15), (.55, -.05, 1.2, 0, .9, .14))):
        shard(p, (x, y, -.1), (dx, dy, 1), L, r, seed=i)
    for i in range(7):
        a = math.tau * i / 7
        stone(p, (math.cos(a) * .72, math.sin(a) * .66, .1), (g.uniform(.35, .55), .36, g.uniform(.24, .4)), 80 + i, g.uniform(0, 180), .14, ROCK, (g.uniform(-15, 15), 0))
    p.tube([(-1.3, -.2, .16), (-.55, -.1, .2)], .22, ALLOY, n=10), p.tube([(-1.32, -.2, .16), (-1.22, -.2, .16)], .25, ALLOY, n=10)
    p.save("wd_crystal")


def wd_crystal_cloth():
    """덮은 빛 결정: 무두질한 가죽을 씌우고 줄로 동여맸다. 밑단으로만 빛이 샌다."""
    p, g = Piece(), random.Random(34)
    shard(p, (.35, -.45, -.05), (.7, -.6, .8), .55, .13, seed=2), shard(p, (-.4, -.5, -.05), (-.5, -.6, .8), .45, .11, seed=3)

    def f(u, v):
        a = u * math.tau
        k = v ** .8
        r = .1 + .78 * k + .09 * math.sin(a * 7) * k
        z = 1.95 * (1 - k ** 1.6) + .12 + .05 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, v * 4)))
        return Vector((math.cos(a) * r + .72 * (1 - k), math.sin(a) * r, z))
    p.sheet(f, 28, 8, HIDE)
    for z, r, x in ((.62, .8, .16), (1.15, .56, .34)):
        p.tube([(x + math.cos(a) * r, math.sin(a) * r, z + .05 * math.sin(a * 2)) for a in (math.tau * t / 14 for t in range(15))], .024, ROPE, n=4)
    for i in range(7):
        a = math.tau * i / 7
        stone(p, (math.cos(a) * .98, math.sin(a) * .92, .1), (.34, .3, .24), 90 + i, g.uniform(0, 180), .14, ROCK)
    p.save("wd_crystal_cloth", both=(HIDE,))


def wd_leak():
    """땅 금: 밑의 도관이 터져 갈라진 틈. 틈 벽에만 빛이 배어 나온다. 길이 5m, 걸어서 넘는다."""
    p, g = Piece(), random.Random(35)
    line = [Vector((-2.6 + i * .52, .55 * noise.noise(Vector((i * .7, 3, 1))) * 1.3, 0)) for i in range(11)]
    for s in (-1, 1):
        def lip(u, v, s=s):
            i = min(9, int(u * 10))
            q = line[i].lerp(line[i + 1], u * 10 - i)
            w = .2 * math.sin(math.pi * u) ** .5 + .02
            hgt = (.16 * math.sin(math.pi * u) + .05 * noise.noise(Vector((u * 9, s, 2)))) * (1 - v) ** 1.3
            return q + Vector((0, s * (w + .75 * v * (1 + .3 * noise.noise(Vector((u * 6, s, 7))))), hgt - .03 * v))
        p.sheet(lip, 20, 3, ROCK)
        p.sheet(lambda u, v, s=s: lip(u, 0) + Vector((0, -s * .12 * v, -.35 * v)), 20, 2, LEAK)
    p.sheet(lambda u, v: line[min(9, int(u * 10))].lerp(line[min(9, int(u * 10)) + 1], u * 10 - min(9, int(u * 10))) + Vector((0, (v - .5) * .3 * math.sin(math.pi * u), -.02)), 20, 1, LEAK)
    for i in range(6):
        u = g.uniform(.15, .85)
        q = line[int(u * 10)]
        shard(p, (q.x, q.y + g.choice((-1, 1)) * .3, .02), (.5, g.uniform(-.4, .4), 1), g.uniform(.22, .45), .06, seed=i + 60)
    p.save("wd_leak", both=(LEAK, ROCK))


def wd_lampstub():
    """옛 등탑 받침: 숲이 삼키기 전에 섰던 등탑의 밑동. 지금은 못에 비친 모습으로만 온전하다."""
    p, g = Piece(), random.Random(36)
    for r, z, h, n in ((2.4, .1, .35, 12), (2.0, .45, .4, 10)):
        for i in range(n):
            a = math.tau * i / n
            if (i * 7 + n) % 11 == 0:
                continue
            ashlar(p, (math.cos(a) * r * .82, math.sin(a) * r * .82, z), (r * .52, r * .5, h), 100 + i + n, math.degrees(a))
    for i in range(9):
        a = math.tau * i / 9
        for k in range((5, 4, 3, 1, 0, 1, 3, 4, 5)[i]):
            ashlar(p, (math.cos(a) * 1.15, math.sin(a) * 1.15, .85 + k * .42), (.44, .8, .42), 130 + i * 6 + k, math.degrees(a) + g.uniform(-2, 2))
    limb(p, [(2.6, .6, -.2), (1.8, .9, .8), (1.0, 1.4, 1.9), (0, 1.5, 2.6), (-1.0, 1.3, 2.2), (-1.6, .8, 1.0)], .22, .1, n=7, moss=.8, seed=37)
    limb(p, [(-2.4, -1.4, -.2), (-1.5, -1.3, .8), (-.5, -1.5, 1.1), (.8, -1.6, .5), (1.8, -1.9, -.1)], .2, .09, n=7, moss=.8, seed=38)
    p.save("wd_lampstub", both=(MOSS,))


def wd_tablet():
    """뿌리가 감싼 고대 새김: 이음매 없는 검은 판돌을 뿌리가 손처럼 움켜쥐었다. 새김은 한쪽 결만 살아 있다."""
    p, g = Piece(), random.Random(39)
    p.box((0, 0, 1.35), (2.3, .42, 3.0), "ring_stone", (math.radians(-6), 0, 0), .05)
    for i in range(5):                                                 # 판 앞면의 얕은 새김: 끊긴 고리 획
        r = .28 + i * .16
        a0 = g.uniform(.2, 1.4)
        q = [(math.cos(a) * r, -.235 - .1 * (1.5 + math.sin(a) * r - 1.35), 1.5 + math.sin(a) * r) for a in (a0 + t * (1.2 + g.uniform(.2, 1.6)) / 8 * 2.4 for t in range(9))]
        for a, b in zip(q, q[1:]):
            p.tube([a, b], .022, LEAK if i in (1, 3) else "menhir_groove", n=4)
    for i, (x, s) in enumerate(((-1.5, 1), (-.75, 1), (.1, 1), (.9, 1), (1.55, -1))):
        h = (2.3, 3.0, 2.9, 2.6, 1.9)[i]
        limb(p, [(x * 1.5, 1.7, -.2), (x * 1.3, .85, h * .6), (x * 1.1, .3, h + .3), (x, -.36, h), (x * .95 + .1 * s, -.42, h * .55), (x * 1.1 + .16 * s, -.62, .12), (x * 1.4, -1.5, -.2)], .2, .09, n=7, moss=.7 if i % 2 else 0, seed=40 + i)
    heap(p, (0, -.2, -.05), 2.0, .9, .3, SOIL, 41, 0, 14, 3)
    p.save("wd_tablet", both=(MOSS,))


ALL = (wd_tree_a, wd_tree_b, wd_tree_c, wd_sapling, wd_fern, wd_fern_b, wd_mossbed, wd_fallen, wd_rootwall, wd_rootarch, wd_house, wd_paving, wd_sign, wd_bridle, wd_pen, wd_hut, wd_trap,
       wd_walk, wd_walk_cut, wd_weave, wd_mossrack, wd_crystal, wd_crystal_cloth, wd_leak, wd_lampstub, wd_tablet)

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
