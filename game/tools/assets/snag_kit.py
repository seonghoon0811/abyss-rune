"""마른 나무와 그루터기 다시(g1.3.674).

들판의 마른 나무 a·b·c(2천 그루)는 말뚝에 막대를 꽂은 꼴이라 어디서 보아도 같은 장난감으로 읽혔고, 그루터기는 하나가 2천 곳에 있었다.
줄기를 뿌리 벌어짐·세로 골·옹이가 있는 한 덩이로 뜨고, 가지는 꺾이며 가늘어져 잔가지까지 간다.
나무 a·b·c는 이름을 그대로 두어 자리를 지키고, 넷(속 빈 것·뒤틀린 것·허리 꺾인 것·한 뿌리 여럿)과 그루터기 셋을 더한다.
나눠 섞는 규칙은 tools/maps/debris.py(갈래)와 tree_mix.py(가까이 선 것끼리).

    python3 tools/assets/snag_kit.py [이름…]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import BARK, Piece, SOIL, Vector, heap, noise  # noqa: E402

CUT, DARK = "wood_torn", "den_dark"


def along(pts, t):
    """점들을 잇는 매끈한 줄(캣멀-롬) 위 t(0~1)의 자리."""
    k = len(pts) - 1
    i = min(int(t * k), k - 1)
    u = t * k - i
    a, b, c, d = (pts[max(0, min(k, i + o))] for o in (-1, 0, 1, 2))
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)


def bole(p, spine, r0, r1, seed, feet=5, flare=1.5, twist=0.0, n=20, m=13, top=None, open_=None, mat=BARK):
    """줄기 한 덩이. feet = 뿌리 수, top = 부러진 윗머리의 들쑥날쑥(m), open_ = (방위, 벌어진 몫, 아래, 위) 썩어 트인 자리."""
    spine = [Vector(q) for q in spine]
    o = Vector((seed * 2.31, seed * .77, 0))
    turn = seed * 1.3

    def f(u, v):
        a = math.tau * u
        c, s = math.cos(a), math.sin(a)
        t = v ** 1.35                                                 # 밑동에 눈금을 모은다
        at = along(spine, t)
        r = r0 + (r1 - r0) * t ** .8
        b = a + twist * t
        r *= 1 + .13 * noise.noise(Vector((math.cos(b) * 2.6, math.sin(b) * 2.6, t * 1.7)) + o) + .06 * math.cos(b * 7 + seed) * (1 - .5 * t)      # 세로 골
        r *= 1 + .22 * max(0, noise.noise(Vector((c * 1.6, s * 1.6, t * 6)) + o * 2) - .25)                                                  # 옹이
        root = (.5 + .5 * math.cos(feet * (a + turn) + 1.4 * math.sin(a + seed))) ** 1.6
        r += r0 * flare * math.exp(-t * (15 if len(spine) > 3 else 4.5)) * (.25 + 1.25 * root)
        z = 0
        if top and v > .8:
            z = (v - .8) / .2 * top * (noise.noise(Vector((c * 2.2, s * 2.2, 5)) + o) + .5 * noise.noise(Vector((c * 6, s * 6, 7)) + o))
        q = at + Vector((c * r, s * r, z))
        if open_:
            mid, wide, lo, hi = open_
            away = abs((a - mid + math.pi) % math.tau - math.pi)
            if lo < t < hi and away < wide:
                k = (1 - (away / wide) ** 2) * math.sin(math.pi * (t - lo) / (hi - lo)) ** .6
                q = q.lerp(at, min(.82, k * 1.1))                      # 안으로 파고든다
        return q
    p.sheet(f, n, m, mat)
    e = [f(i / n, 1) for i in range(n)]
    c = sum(e, Vector()) / n - Vector((0, 0, min(r1 * 1.1, top * 1.5 + .03) if top else r1 * .1))
    p.sheet(lambda u, w: c + (f(u, 1) - c) * w, n, 1, CUT if top else mat)
    return lambda t: along(spine, t)


def limb(p, g, at, d, ln, r, depth, up=.1, crook=.34, n=6, mat=BARK, bare=.3, tip=.3):
    """꺾이며 자란 가지. 마디마다 옆으로 틀고 그 자리에서 곁가지가 난다."""
    at, d = Vector(at), Vector(d).normalized()
    k = 5 if depth else 3
    pts, dirs = [at - d * r * .6], [d]
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > .1 else Vector((1, 0, 0))
    s = g.choice((-1, 1))
    for i in range(k):
        d = (d + side * s * crook * g.uniform(.4, 1.1) + Vector((g.uniform(-.2, .2), g.uniform(-.2, .2), up + g.uniform(-.2, .25)))).normalized()
        s = -s
        at = at + d * ln / k * g.uniform(.8, 1.2)
        pts.append(at)
        dirs.append(d)
    p.tube(pts, r, mat, n=n, taper=tip)
    if not depth:
        return pts
    for i in range(1, k + 1):
        t = i / k
        if t < bare:
            continue
        for w in ((1, -1) if i == k else (g.choice((1, -1)),)):
            out = dirs[i].cross(Vector((g.uniform(-.5, .5), g.uniform(-.5, .5), 1)))
            if out.length < .1:
                continue
            q = dirs[i] * g.uniform(.5, .9) + out.normalized() * w * g.uniform(.5, .95) + Vector((0, 0, g.uniform(-.05, .35)))
            limb(p, g, pts[i], q, ln * g.uniform(.36, .58) * (1.1 - .3 * t), r * (1 - (1 - tip) * t) * .72, depth - 1, up * .7, crook, max(3, n - 2), mat, .3, .22)
    return pts


def around(deg, rise):
    a = math.radians(deg)
    return (math.cos(a), math.sin(a), rise)


def dead_tree_a():
    """우듬지가 부러진 키 큰 나무: 굵은 가지 하나만 멀리 뻗고 반대쪽은 짧다."""
    p, g = Piece(), random.Random(101)
    f = bole(p, ((0, 0, -.15), (.06, .03, 1.2), (-.05, .1, 2.5), (.12, .05, 3.7), (.3, .1, 4.7)), .3, .12, 1, 5, 1.3, .6, top=.5)
    limb(p, g, f(.5), around(20, .55), 2.3, .13, 2, .12)
    limb(p, g, f(.62), around(165, .7), 1.5, .1, 2, .16)
    limb(p, g, f(.76), around(265, .8), 1.4, .085, 1, .18)
    limb(p, g, f(.88), around(70, 1.0), 1.3, .075, 2, .2)
    p.save("dead_tree_a", both=(CUT,))


def dead_tree_b():
    """사람 키에서 두 갈래로 갈라진 나무. 한 갈래가 더 굵고 멀리 기운다."""
    p, g = Piece(), random.Random(102)
    f = bole(p, ((0, 0, -.15), (-.04, .05, .8), (.05, 0, 1.7), (.02, .02, 2.15)), .36, .27, 2, 6, 1.2, -.5, m=11)
    a = limb(p, g, f(.95), (.55, .1, 1), 2.9, .2, 2, .1, .24, 8, bare=.35)
    b = limb(p, g, f(.93), (-.6, -.2, .9), 2.3, .16, 2, .16, .28, 7, bare=.35)
    limb(p, g, a[2], around(-60, .5), 1.2, .08, 1)
    limb(p, g, b[2], around(140, .4), 1.0, .07, 1)
    limb(p, g, f(.62), around(250, .3), .5, .07, 0)                    # 부러져 남은 가지 밑동
    p.save("dead_tree_b")


def dead_tree_c():
    """짧고 굵은 줄기에 넓은 갓: 가지가 옆으로 먼저 나가 하늘로 꺾인다."""
    p, g = Piece(), random.Random(103)
    f = bole(p, ((0, 0, -.15), (.05, -.04, .7), (-.05, .03, 1.6), (.04, .04, 2.4)), .42, .3, 3, 7, 1.1, .8, m=11)
    for i, (deg, ln) in enumerate(((10, 2.5), (85, 1.9), (150, 2.4), (225, 2.1), (300, 2.3))):
        limb(p, g, f(.78 + .05 * (i % 3)), around(deg, .45 + .12 * (i % 2)), ln, .17 - .012 * i, 2, .2, .3, 7, bare=.4)
    limb(p, g, f(.98), (.1, .1, 1), 1.9, .15, 2, .1, .3, 6)
    p.save("dead_tree_c")


def tr_hollow():
    """속이 썩어 앞이 트인 늙은 나무: 껍질만으로 서 있고 산 가지는 뒤쪽 하나였다."""
    p, g = Piece(), random.Random(104)
    f = bole(p, ((0, 0, -.15), (.03, .05, 1.0), (-.08, .12, 2.2), (-.02, .2, 3.3)), .5, .3, 4, 6, 1.0, .3, n=26, m=16, top=1.0, open_=(-math.pi / 2, .85, .04, .74))
    p.sheet(lambda u, v: f(.05 + .66 * v) + Vector(((u - .5) * .42, -.02, 0)), 1, 5, DARK)
    limb(p, g, f(.8), around(75, .9), 2.6, .17, 2, .15, .3, 7)
    limb(p, g, f(.7), around(190, .5), .8, .11, 0)
    limb(p, g, f(.86), around(330, .7), 1.2, .09, 1)
    heap(p, (0, -.62, 0), .5, .36, .1, SOIL, 4, 0, 10, 3)              # 썩어 쏟아진 속
    p.save("tr_hollow", both=(CUT, DARK))


def tr_twist():
    """돌아가며 자란 나무: 줄기의 골이 감겨 오르고 가지는 모두 아래로 처졌다."""
    p, g = Piece(), random.Random(105)
    f = bole(p, ((0, 0, -.15), (.22, .06, .8), (-.12, .24, 1.7), (-.3, -.08, 2.6), (.06, -.22, 3.4), (.22, .02, 4.2)), .33, .1, 5, 5, 1.4, 5.0, n=22, m=18)
    for t, deg, ln in ((.45, 40, 1.7), (.58, 200, 1.9), (.7, 310, 1.5), (.82, 120, 1.4), (.97, 20, 1.2)):
        limb(p, g, f(t), around(deg, .35), ln, .12 - .05 * t, 2, -.16, .36, 6)
    p.save("tr_twist")


def tr_snap():
    """바람에 허리가 꺾인 나무: 윗동이 껍질에 매달린 채 땅에 머리를 박았다."""
    p, g = Piece(), random.Random(106)
    f = bole(p, ((0, 0, -.15), (.04, 0, .9), (-.02, .03, 1.8), (.06, .02, 2.6)), .3, .23, 6, 5, 1.4, .4, top=.7)
    top = f(1)
    lay = [top + Vector((.1, 0, .12)), top + Vector((.55, .06, -.05)), Vector((1.7, .22, 1.35)), Vector((2.7, .3, .5)), Vector((3.4, .42, .12))]
    p.tube([along(lay, i / 8) for i in range(9)], .2, BARK, n=8, taper=.35)
    for t, d, ln in ((.45, (.5, .9, .2), 1.3), (.55, (.4, -.9, .3), 1.2), (.7, (.7, .7, .6), 1.2), (.8, (.8, -.6, .5), 1.0), (.95, (1, .1, .2), .9)):
        limb(p, g, along(lay, t), d, ln, .075, 1, 0, .36, 5)
    for i in range(6):                                                # 찢긴 결
        a = g.uniform(0, math.tau)
        q = top + Vector((math.cos(a) * .15, math.sin(a) * .15, -.1))
        p.tube([q, q + Vector((g.uniform(-.05, .16), g.uniform(-.06, .06), g.uniform(.3, .6)))], .035, CUT, n=3, taper=.15)
    limb(p, g, f(.6), around(200, .6), 1.1, .08, 1)
    p.save("tr_snap", both=(CUT,))


def tr_copse():
    """베인 그루에서 다시 난 줄기 넷: 가늘고 길며 서로 밀어내 바깥으로 벌어졌다. 하나는 부러졌다."""
    p, g = Piece(), random.Random(107)
    bole(p, ((0, 0, -.15), (0, .02, .25), (.02, 0, .5)), .42, .36, 7, 6, .55, m=7, top=.12)
    for i, (deg, lean, h) in enumerate(((15, .5, 5.0), (110, .7, 4.3), (205, .45, 5.4), (290, .8, 1.5))):
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        q = [Vector((c * (.22 + lean * t + .3 * t * t), s * (.22 + lean * t + .3 * t * t), .3 + h * t)) + Vector((g.uniform(-.07, .07), g.uniform(-.07, .07), 0)) for t in (0, .2, .42, .66, .86, 1)]
        p.tube([along(q, j / 9) for j in range(10)], .13 - .012 * i, BARK, n=7, taper=.3 if i < 3 else .8)
        if i == 3:
            p.tube([q[-1], q[-1] + Vector((.03, 0, .3))], .07, CUT, n=4, taper=.1)
            continue
        for t in (.45, .6, .74, .88, .99):
            limb(p, g, along(q, t), around(deg + g.uniform(-100, 100), .8), 1.15 * (1.3 - t), .05 * (1.25 - .6 * t), 1, .12, .3, 4)
    p.save("tr_copse", both=(CUT,))


# ---------------------------------------------------------------- 그루터기(1.6m)
def sp_rot():
    """속이 썩어 사발이 된 그루터기: 한쪽 벽은 무릎까지 남고 한쪽은 땅까지 헐렸다."""
    p = Piece()
    bole(p, ((0, 0, -.15), (0, .01, .2), (.02, 0, .52)), .44, .4, 8, 6, .5, n=24, m=9, top=.55, open_=(-1.2, .7, .3, 1.01))
    heap(p, (.03, -.5, 0), .4, .28, .09, CUT, 8, 0, 10, 3)
    p.save("sp_rot", both=(CUT,))


def sp_shoots():
    """벤 자리에서 새순이 났다가 마른 그루터기."""
    p, g = Piece(), random.Random(109)
    bole(p, ((0, 0, -.15), (.01, 0, .2), (0, .02, .42)), .42, .37, 9, 5, .5, m=8, top=.05)
    for i in range(9):
        a = math.tau * i / 9 + g.uniform(-.2, .2)
        limb(p, g, (math.cos(a) * .36, math.sin(a) * .36, .3), around(math.degrees(a), 1.9), g.uniform(.7, 1.5), .024, 1 if i % 3 == 0 else 0, .12, .16, 3)
    p.save("sp_shoots", both=(CUT,))


def sp_snapped():
    """베지 않고 꺾인 그루터기: 결이 길게 찢겨 창끝처럼 섰다. 넘어간 몸통은 누가 가져갔다."""
    p, g = Piece(), random.Random(110)
    bole(p, ((0, 0, -.15), (.02, .01, .35), (.05, 0, .75)), .38, .3, 10, 6, .6, m=10, top=.45)
    for i in range(11):
        a = math.tau * i / 11 + g.uniform(-.2, .2)
        q = Vector((.05 + math.cos(a) * g.uniform(.08, .26), math.sin(a) * g.uniform(.08, .26), .5))
        p.tube([q, q + Vector((g.uniform(-.03, .06), g.uniform(-.04, .04), g.uniform(.25, .75)))], g.uniform(.04, .075), CUT, n=4, taper=.12)
    for i in range(4):
        x, y = g.uniform(.5, .9), g.uniform(-.5, .5)
        p.tube([(x, y, .03), (x + g.uniform(.2, .45), y + g.uniform(-.2, .2), .05)], .035, CUT, n=3, taper=.3)
    p.save("sp_snapped", both=(CUT,))


if __name__ == "__main__":
    for q in (dead_tree_a, dead_tree_b, dead_tree_c, tr_hollow, tr_twist, tr_snap, tr_copse, sp_rot, sp_shoots, sp_snapped):
        if len(sys.argv) < 2 or q.__name__ in sys.argv[1:]:
            q()
