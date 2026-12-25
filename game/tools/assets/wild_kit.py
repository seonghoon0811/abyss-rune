"""들판에서 다음으로 많이 되풀이되던 다섯(길 턱돌 1,506 · 쓰러진 통나무 1,436 · 마른 나무 3,978 · 큰 바위 1,293 · 흙더미 1,220)을
땅이 겪은 일에 맞는 것으로 가른다(12-24, 기획서 29).

길 턱돌 넷: 바퀴에 깎인 것, 캐 간 자리, 가라앉아 기운 것, 옛 룬 길의 합금 테.
통나무 넷: 세로로 쪼개진 것, 톱질한 토막, 속이 썩어 꺼진 것, 물에 밀려와 엉킨 것.
나무 넷: 바람에 누워 자란 것, 벼락에 갈라진 것, 타고 남은 기둥, 해마다 가지를 베던 버들.
바위 셋: 두 동강, 켜로 벗겨진 것, 물에 닳은 것. 흙더미 셋: 파다 만 구덩이, 재, 짐승 굴.
크기는 옛 모델과 같게 맞춘다. 바꾸어 놓는 규칙은 tools/maps/debris.py.

    python3 tools/assets/wild_kit.py [이름…]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import (ALLOY, BARK, CLOTH, IRON, Piece, REED, ROPE, SOIL, STONE, STRAW, Vector, WOOD, blades, heap, noise, pole, stone)  # noqa: E402

DIRT, FIELD, ROCK, DARK = "ruin_dirt", "field_rock", "under_rock", "den_dark"
CHAR, CUT = "bark_char", "wood_torn"


# ---------------------------------------------------------------- 길 턱돌(4.1m 한 줄)
def cb_rut():
    """바퀴가 타 넘던 턱돌: 길 쪽 모서리가 둥글게 닳고 가운데 둘은 바깥으로 밀려났다."""
    p, g = Piece(), random.Random(1)
    x = -2.0
    for i in range(6):
        w = g.uniform(.5, .82)
        push = (0, .04, .2, .26, .05, 0)[i]
        stone(p, (x + w / 2, push, .1), (w - .05, .34, .34), 10 + i, g.uniform(-3, 3) + push * 40, .07, tilt=(-14 - 30 * push, g.uniform(-3, 3)))
        x += w
    for i in range(7):                                                # 깨져 나온 모서리 조각
        stone(p, (g.uniform(-1.6, 1.6), -g.uniform(.25, .5), .02), (g.uniform(.08, .17), .1, .07), 30 + i, g.uniform(0, 180), .2)
    p.save("cb_rut")


def cb_dug():
    """턱돌을 캐 간 자리: 돌 앉았던 홈이 비었고, 못 든 큰 돌 둘과 지렛대가 남았다."""
    p, g = Piece(), random.Random(2)
    for i in range(5):                                                # 홈 양쪽으로 밀려 올라온 흙
        heap(p, (-1.65 + i * .74, (.27 if i % 2 else -.25), 0), .46, .17, .11, SOIL, 40 + i, 0, 10, 3)
    stone(p, (-1.6, 0, .1), (.78, .32, .32), 5, 3, .07)
    stone(p, (1.35, .12, .2), (.82, .34, .3), 6, -24, .07, tilt=(20, 12))
    p.tube([(.55, -.32, .03), (1.15, -.02, .16), (1.95, .38, .36)], .028, WOOD, n=6)
    p.save("cb_dug")


def cb_sunk():
    """밑흙이 물러 가라앉은 턱돌: 줄이 물결처럼 꺼지고 끝 둘은 거의 잠겼다."""
    p, g = Piece(), random.Random(3)
    x = -2.0
    for i in range(7):
        w = g.uniform(.46, .68)
        z = .1 - .15 * (i / 6) ** 1.5 - .05 * math.sin(i * 1.7)
        stone(p, (x + w / 2, .07 * math.sin(i * 1.3), z), (w - .04, .33, .32), 50 + i, g.uniform(-8, 8), .1, tilt=(g.uniform(6, 22), g.uniform(-9, 9)))
        x += w
    for i in range(9):
        blades(p, (g.uniform(-1.9, 2.0), g.uniform(.12, .32), 0), 4, .3, .1, REED, 60 + i, .009)
    p.save("cb_sunk")


def cb_alloy():
    """옛 룬 길의 테: 돌 홈에 물린 합금 띠. 한 마디는 뜯겨 휘었고 한 마디는 없다."""
    p, g = Piece(), random.Random(4)
    for i, (x, w) in enumerate(((-1.55, .95), (-.55, .95), (.45, .95), (1.5, 1.0))):
        stone(p, (x, 0, .06), (w, .42, .24), 70 + i, g.uniform(-2, 2), .06, tilt=(0, g.uniform(-3, 3)))
        if i < 2:
            p.box((x, 0, .2), (w * .98, .15, .05), ALLOY, rot=(0, 0, g.uniform(-.02, .02)), bevel=.012)
    p.tube([(.05, .02, .19), (.4, .03, .23), (.72, .1, .4), (.9, .2, .62)], .05, ALLOY, n=4, taper=.8)
    for x in (-1.9, -1.08, -.12):
        p.tube([(x, 0, .2), (x, 0, .25)], .035, IRON, n=6)
    p.save("cb_alloy")


# ---------------------------------------------------------------- 쓰러진 통나무(3.05m)
def trunk(p, x0, x1, r, seed, z=None, k=.85, sag=0.0, n=9, open_=False, arc=1.0):
    """누운 줄기: 굵기가 들쑥날쑥한 껍질. arc < 1 이면 위가 트인 홈통."""
    o = Vector((seed * 2.3, seed, 0))
    z = r * .82 if z is None else z

    def f(u, v):
        a = math.tau * u if arc >= 1 else -math.pi / 2 + (u - .5) * math.tau * arc
        q = r * (1 + (k - 1) * v) * (1 + .16 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, v * 5)) + o))
        return Vector((x0 + (x1 - x0) * v, math.cos(a) * q + .08 * math.sin(v * 4 + seed), z + math.sin(a) * q - sag * math.sin(math.pi * v)))
    p.sheet(f, n, 9, BARK)
    if arc >= 1:
        for v in (0, 1):
            c = sum((f(i / n, v) for i in range(n)), Vector()) / n
            p.sheet(lambda u, w, v=v, c=c: c + (f(u, v) - c) * w + Vector(((-.05 if v == 0 else .05) * (1 - w), 0, 0)), n, 1, CUT)
    return f


def lg_split():
    """벼락이나 추위에 세로로 쪼개진 통나무: 흰 속이 드러난 두 쪽이 벌어져 누웠다."""
    p, g = Piece(), random.Random(5)
    for s in (1, -1):
        def half(u, v, s=s):                                          # 반달 단면: 둥근 쪽은 껍질
            a = math.pi * u
            r = .24 * (1 - .2 * v) * (1 + .12 * noise.noise(Vector((u * 3, v * 5, s * 4))))
            gap = .05 + .3 * v ** 1.6
            return Vector((-1.5 + 3.0 * v, s * (gap + math.sin(a) * r), .17 - math.cos(a) * r * .9 - .05 * s))
        p.sheet(half, 7, 8, BARK)
        p.sheet(lambda u, v, s=s: half(0, v).lerp(half(1, v), u) + Vector((0, s * .03 * noise.noise(Vector((u * 5, v * 9, s))), 0)), 3, 8, CUT)
    for i in range(9):                                                # 찢긴 결과 가시
        x = g.uniform(-1.2, 1.5)
        p.tube([(x, g.uniform(-.1, .1), .1), (x + g.uniform(.3, .6), g.uniform(-.14, .14), g.uniform(.18, .4))], .018, CUT, n=3, taper=.2)
    p.save("lg_split", both=(BARK, CUT))


def lg_sawn():
    """톱질해 놓고 못 가져간 토막 셋과 톱밥."""
    p, g = Piece(), random.Random(6)
    heap(p, (-.45, 0, 0), .5, .42, .05, CUT, 7, 0, 12, 3)
    trunk(p, -1.5, -.52, .23, 1, k=.96)
    trunk(p, -.36, .5, .22, 2, k=.96)
    trunk(p, .74, 1.5, .2, 3, k=.94)
    for i in range(6):
        p.box((g.uniform(-.9, 1.2), g.choice((-1, 1)) * g.uniform(.32, .5), .02), (.14, .06, .02), CUT, rot=(0, 0, g.uniform(0, 3)), bevel=0)
    p.save("lg_sawn", both=(BARK, CUT))


def lg_hollow():
    """속이 썩어 등이 꺼진 통나무: 홈통처럼 트이고 안에 흙과 마른 풀이 찼다."""
    p, g = Piece(), random.Random(7)
    trunk(p, -1.5, 1.45, .3, 4, z=.26, k=.72, n=12, arc=.66)
    p.sheet(lambda u, v: Vector((-1.45 + 2.8 * v, (u - .5) * .42 * (1 - .25 * v), .13 + .05 * noise.noise(Vector((u * 3, v * 6, 2))))), 3, 8, SOIL)
    for i in range(8):
        blades(p, (-1.2 + i * .33, g.uniform(-.07, .07), .12), 4, .26, .1, REED, 80 + i, .009)
    for x, s in ((-.6, 1), (.55, -1)):
        p.tube([(x, s * .22, .3), (x + .12, s * .42, .4), (x + .16, s * .55, .52)], .06, BARK, n=5, taper=.5)
    p.save("lg_hollow", both=(BARK,))


def lg_drift():
    """물이 밀어다 놓은 나무: 껍질이 벗겨진 줄기에 잔가지와 갈대가 걸려 엉켰다."""
    p, g = Piece(), random.Random(8)
    p.tube([(-1.5, .1, .1), (-.8, 0, .2), (.1, .06, .17), (.9, -.02, .24), (1.5, .1, .3)], .17, WOOD, n=8, taper=.6)
    p.tube([(-1.2, -.42, .08), (-.2, -.22, .3), (.8, .3, .34), (1.2, .5, .26)], .1, WOOD, n=6, taper=.5)
    for i in range(12):
        x, y = g.uniform(-1.1, 1.1), g.uniform(-.3, .3)
        a = g.uniform(-.7, .7) + (math.pi if g.random() < .4 else 0)
        L = g.uniform(.4, .8)
        p.tube([(x, y, g.uniform(.05, .25)), (x + math.cos(a) * L * .5, y + math.sin(a) * L * .5, g.uniform(.2, .42)), (x + math.cos(a) * L, y + math.sin(a) * L, g.uniform(.05, .4))], .03, WOOD, n=4, taper=.4)
    for i in range(9):
        blades(p, (g.uniform(-1.0, 1.0), g.uniform(-.25, .1), .12), 5, .5, .2, REED, 90 + i, .01, (.7, -.1))
    p.save("lg_drift")


# ---------------------------------------------------------------- 선 나무(6m 안팎)
def bough(p, g, at, d, ln, r, depth, mat, pull=(0, 0, 0), n=8, bare=.35, wob=.16):
    """줄기나 가지 하나와 그 곁가지. pull = 자라면서 끌려가는 쪽(바람)."""
    at, d, pull = Vector(at), Vector(d).normalized(), Vector(pull)
    pts, dirs, k = [at], [d], 6 if depth else 4
    for i in range(k):
        d = (d + Vector((g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(-.5, .6))) * wob + pull / k).normalized()
        at = at + d * ln / k
        pts.append(at)
        dirs.append(d)
    p.tube(pts, r, mat, n=n, taper=.42 if depth else .25)
    if not depth:
        return pts
    for i in range(2, k + 1):
        if i / k < bare:
            continue
        for _ in range(2 if i == k else g.choice((1, 1, 2))):
            side = dirs[i].cross(Vector((g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(-.3, .3))))
            if side.length < .1:
                continue
            q = (dirs[i] * g.uniform(.45, .8) + side.normalized() * g.uniform(.6, 1.0) + Vector((0, 0, .15))).normalized()
            bough(p, g, pts[i] - dirs[i] * r * .2, q, ln * g.uniform(.34, .52), r * (1 - .55 * i / k) * .62, depth - 1, mat, pull * .8, max(4, n - 2), .4, wob * 1.2)
    return pts


def roots(p, g, r, mat, n=5, reach=.85):
    for i in range(n):
        a = math.tau * i / n + g.uniform(-.3, .3)
        k = reach * g.uniform(.75, 1.15)
        c, s = math.cos(a), math.sin(a)
        p.tube([(c * r * .3, s * r * .3, .5), (c * r * 1.1, s * r * 1.1, .14), (c * k, s * k, -.08)], r * .52, mat, n=5, taper=.3)


def tr_wind():
    """바람받이에서 자란 나무: 줄기부터 가지 끝까지 한쪽(+X)으로 누웠고, 바람 맞는 쪽 가지는 하나도 없다."""
    p, g = Piece(), random.Random(11)
    pts = [Vector(q) for q in ((0, 0, -.15), (.05, .02, .9), (.3, .05, 1.9), (.8, .02, 2.8), (1.45, -.06, 3.5), (2.1, 0, 3.95))]
    p.tube(pts, .3, BARK, n=9, taper=.4)
    roots(p, g, .3, BARK, 6)
    for i, (k, ln) in enumerate(((2, 1.5), (3, 1.9), (3, 1.6), (4, 1.9), (4, 1.5), (5, 1.7), (5, 1.4))):
        bough(p, g, pts[k], (1, g.uniform(-.6, .6), g.uniform(.25, .75)), ln, .13 - .01 * k, 1, BARK, (.9, 0, -.12), 6, .3, .13)
    p.tube([pts[2], pts[2] + Vector((-.2, .1, .16)), pts[2] + Vector((-.32, .12, .3))], .07, BARK, n=5, taper=.7)
    p.save("tr_wind")


def tr_bolt():
    """벼락에 갈라진 나무: 줄기가 허리에서 세로로 찢겨 한쪽은 섰고 한쪽은 꺾여 땅에 닿았다. 찢긴 속이 희다."""
    p, g = Piece(), random.Random(12)
    p.tube([(0, 0, -.15), (.02, 0, .8), (-.03, .02, 1.6)], .36, BARK, n=9, taper=.86)
    roots(p, g, .36, BARK, 5)
    bough(p, g, (-.12, 0, 1.45), (-.22, .08, 1), 3.9, .22, 2, BARK, (-.15, 0, .1), 7, .45, .1)
    fall = [(.16, 0, 1.5), (.6, .04, 1.95), (1.25, .1, 1.7), (1.95, .18, .85), (2.4, .2, .14)]
    p.tube(fall, .19, BARK, n=7, taper=.5)
    for k in (2, 3):
        bough(p, g, fall[k], (.5, g.choice((-1, 1)), .35), 1.1, .07, 0, BARK, (0, 0, -.3), 4)
    p.sheet(lambda u, v: Vector((-.12 + .3 * u + .06 * noise.noise(Vector((u * 4, v * 6, 1))), -.3 + .08 * v + .06 * math.sin(u * math.pi) * -1, .55 + 1.75 * v - .55 * abs(u - .4) * v)), 4, 7, CUT)   # 찢긴 속살
    for i in range(6):
        x = g.uniform(-.1, .2)
        p.tube([(x, -.16, 1.45), (x + g.uniform(-.06, .1), -.18, 1.8 + g.uniform(.1, .5))], .04, CUT, n=3, taper=.15)
    p.save("tr_bolt", both=(CUT,))


def tr_char():
    """타고 남은 나무: 숯이 된 기둥과 굵은 가지 밑동만. 속이 비어 위가 뚫렸다."""
    p, g = Piece(), random.Random(13)
    o = Vector((3, 1, 0))

    def f(u, v):
        a = u * math.tau
        r = .33 * (1 - .38 * v) * (1 + .22 * noise.noise(Vector((math.cos(a) * 1.8, math.sin(a) * 1.8, v * 4)) + o)) + .16 * (1 - v) ** 6
        top = 3.7 + 1.0 * noise.noise(Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, 9)) + o)
        return Vector((.16 * math.sin(v * 2.4) + math.cos(a) * r, .08 * v + math.sin(a) * r, -.15 + (top + .15) * v))
    p.sheet(f, 14, 11, CHAR)
    for z, a, L in ((1.7, .6, 1.0), (2.35, 3.5, 1.35), (2.9, 1.9, .8), (3.2, 5.1, .95)):
        c, s = math.cos(a), math.sin(a)
        p.tube([(.12 + c * .1, s * .1, z), (.12 + c * L * .5, s * L * .5, z + .35), (.12 + c * L, s * L, z + .85)], .11, CHAR, n=6, taper=.35)
    roots(p, g, .33, CHAR, 5, .7)
    heap(p, (.1, 0, 0), .85, .75, .1, CHAR, 5, 0, 12, 3)
    for i in range(3):
        a = 2.1 * i + .4
        p.tube([(math.cos(a) * .6, math.sin(a) * .6, .07), (math.cos(a + .4) * 1.5, math.sin(a + .4) * 1.5, .08)], .06, CHAR, n=5, taper=.4)
    p.save("tr_char", both=(CHAR,))


def tr_pollard():
    """울타리감으로 해마다 가지를 베던 버들: 굵고 짧은 줄기에 주먹 같은 머리, 거기서 솟은 회초리 가지. 벨 사람이 없어 길게 자라 말랐다."""
    p, g = Piece(), random.Random(14)
    p.tube([(0, 0, -.15), (.06, .02, .7), (-.03, .04, 1.45), (.04, 0, 2.05)], .38, BARK, n=10, taper=.86)
    roots(p, g, .38, BARK, 6, .8)
    for i in range(6):
        a = math.tau * i / 6
        c, s = math.cos(a), math.sin(a)
        p.tube([(c * .1, s * .1, 1.95), (c * .3, s * .3, 2.2), (c * .36, s * .36, 2.42)], .23, BARK, n=6, taper=.8)
        if i % 2:
            p.tube([(c * .36, s * .36, 2.4), (c * .37, s * .37, 2.47)], .13, CUT, n=6, taper=.85)
    for i in range(19):                                               # 회초리: 굵기도 길이도 제각각, 끝은 무게로 처졌다
        a = math.tau * i / 19 + g.uniform(-.25, .25)
        c, s = math.cos(a), math.sin(a)
        L, out, bend = g.uniform(1.3, 3.4), g.uniform(.3, 1.3), g.uniform(-.35, .35)
        q = [Vector((c * .28, s * .28, 2.3))]
        for k, z in ((.3, .4), (.62, .74), (.86, .95), (1.0, .98)):
            q.append(Vector((c * (.3 + out * k) - s * bend * k * k, s * (.3 + out * k) + c * bend * k * k, 2.32 + L * z - out * .35 * k ** 3)))
        r = g.uniform(.03, .062)
        p.tube(q, r, BARK, n=4, taper=.25)
        if L > 2:
            e = q[2] + (q[3] - q[2]) * .3
            p.tube([e, e + Vector((-s * .25 + c * .1, c * .25 + s * .1, .35)), e + Vector((-s * .34 + c * .16, c * .34 + s * .16, .75))], r * .5, BARK, n=3, taper=.3)
    p.save("tr_pollard")


# ---------------------------------------------------------------- 큰 바위(2.5m)
def bo_split():
    """얼었다 녹으며 두 동강 난 바위: 틈이 곧고 안쪽 면은 새로 깨져 평평하다."""
    p, g = Piece(), random.Random(21)
    stone(p, (-.62, .05, .62), (1.05, 1.75, 1.5), 1, 6, .2, FIELD, tilt=(0, -9))
    stone(p, (.6, -.08, .5), (1.05, 1.55, 1.25), 2, -7, .2, FIELD, tilt=(4, 13))
    for i in range(8):
        stone(p, (g.uniform(-.25, .3), g.uniform(-1.05, 1.05), .05), (g.uniform(.14, .32), .2, .15), 10 + i, g.uniform(0, 180), .18, FIELD)
    p.save("bo_split")


def bo_scale():
    """켜로 벗겨지는 바위: 낮은 덩이에서 얇은 판이 비늘처럼 미끄러져 내렸다."""
    p, g = Piece(), random.Random(22)
    stone(p, (-.25, .1, .42), (1.7, 1.6, .95), 3, 12, .16, ROCK, tilt=(0, 10))
    for i in range(6):
        t = i / 5
        s = 1.25 - .5 * t
        stone(p, (-.15 + 1.05 * t, -.1 + g.uniform(-.2, .2), .88 - .72 * t), (s, s * g.uniform(.75, 1.0), .15), 20 + i, 12 + g.uniform(-16, 16), .1, ROCK, tilt=(g.uniform(-4, 4), 14 + 20 * t))
    p.save("bo_scale")


def bo_worn():
    """물에 굴러 닳은 바위 셋: 모서리가 없고 밑에 자갈이 끼었다."""
    p, g = Piece(), random.Random(23)

    def egg(at, s, seed):
        o = Vector((seed * 4.1, seed, 2))

        def f(u, v):
            a, b = u * math.tau, (v - .5) * math.pi
            d = Vector((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)))
            q = 1 + .17 * noise.noise(d * 1.3 + o)
            return Vector((at[0] + d.x * s[0] * q, at[1] + d.y * s[1] * q, at[2] + d.z * s[2] * q))
        p.sheet(f, 16, 10, FIELD)
    egg((-.35, .1, .46), (.86, .74, .62), 1)
    egg((.68, -.28, .28), (.56, .48, .4), 2)
    egg((.42, .68, .18), (.4, .34, .27), 3)
    for i in range(14):
        a = g.uniform(0, math.tau)
        egg((math.cos(a) * g.uniform(.8, 1.2), math.sin(a) * g.uniform(.75, 1.05), .03), (g.uniform(.07, .15), g.uniform(.06, .11), .06), 10 + i) if i < 7 else None
    p.save("bo_worn")


# ---------------------------------------------------------------- 흙더미(3.4m)
def ht_pit():
    """파다 만 구덩이: 한쪽에 퍼 올린 흙, 꽂아 둔 나무 삽."""
    p, g = Piece(), random.Random(31)
    heap(p, (.55, .1, 0), 1.1, 1.0, .62, SOIL, 31, 0, 18, 6)
    heap(p, (-.95, -.05, 0), .8, .85, .2, SOIL, 32, 1.9, 16, 7)
    for i in range(9):
        a = g.uniform(0, math.tau)
        stone(p, (.5 + math.cos(a) * 1.1, math.sin(a) * 1.0, .04), (g.uniform(.12, .25), .17, .13), 40 + i, g.uniform(0, 180), .2, SOIL)
    p.sheet(lambda u, v: Vector((-.95 + math.cos(u * math.tau) * .4 * v, -.05 + math.sin(u * math.tau) * .42 * v, .05)), 12, 1, DARK)
    p.tube([(.1, -.35, .3), (-.03, -.5, 1.42)], .028, WOOD, n=6)
    p.box((-.03, -.5, 1.42), (.24, .04, .04), WOOD, rot=(.13, 0, 0), bevel=.01)
    p.save("ht_pit")


def ht_ash():
    """버린 재 더미: 켜켜이 부은 재 위로 덜 탄 장작과 깨진 그릇."""
    p, g = Piece(), random.Random(32)
    heap(p, (0, 0, 0), 1.55, 1.3, .34, "ash_drift", 33, 0, 18, 5)
    heap(p, (.3, .15, .1), .9, .75, .4, CHAR, 34, 0, 14, 4)
    for i in range(9):
        a, d = g.uniform(0, math.tau), g.uniform(.1, 1.0)
        x, y = math.cos(a) * d, math.sin(a) * d
        z = .5 * (1 - d) + .1
        pole(p, (x, y, z), (x + g.uniform(-.4, .4), y + g.uniform(-.4, .4), z + g.uniform(-.03, .16)), .045, CHAR, i, 5, .7, False)
    p.save("ht_ash")


def ht_den():
    """짐승이 판 굴: 둥글게 부푼 흙 앞면에 어두운 입, 앞으로 긁어낸 흙이 부채처럼 퍼졌다. 입은 -Y."""
    p, g = Piece(), random.Random(33)
    heap(p, (0, .35, 0), 1.45, 1.15, .82, SOIL, 35, 0, 20, 7)
    heap(p, (.1, -1.05, 0), .95, .7, .13, SOIL, 36, 0, 16, 4)
    c, up = Vector((0, -.5, .36)), Vector((0, .62, .78))              # 앞비탈에 비스듬히 난 입
    out = Vector((0, -.78, .62))
    ring = [c + Vector((math.cos(a) * .46, 0, 0)) + up * math.sin(a) * .36 + out * .06 for a in (math.tau * k / 14 for k in range(15))]
    p.sheet(lambda u, v: c + out * .1 + (ring[int(round(u * 14))] - out * .06 - c) * v, 14, 1, DARK)
    for i in range(14):                                               # 입가로 밀려 나온 흙 입술
        a, b = ring[i], ring[i + 1]
        r = .13 if 1 < i < 6 else .09
        p.tube([a, a.lerp(b, .5) + out * g.uniform(0, .05), b], r * g.uniform(.85, 1.2), SOIL, n=6, taper=1.0)
    for i in range(5):
        x = -.26 + i * .13
        q = c + Vector((x, 0, 0)) + up * .36 + out * .14
        p.tube([q, q + out * .12 - up * .12, q + out * .1 - up * g.uniform(.22, .34)], .014, BARK, n=3, taper=.4)
    p.save("ht_den", both=(DARK,))


def char_tuft(name, seed, embers):
    """불탄 그루 한 포기(폭 0.7m). 검은 대가 가늘어지며 휘고, 몇은 끝이 꺾여 늘어졌다. 밑동의 재 속에 아직 붉은 데가 있을 수 있다.
    예전 것은 네모난 막대를 직각으로 이어 붙여 게임에서 스테이플러 심으로 보였다(12-24)."""
    p, g = Piece(), random.Random(seed)
    for i in range(17):
        a, d = g.uniform(0, math.tau), g.uniform(.01, .2)
        c, s = math.cos(a), math.sin(a)
        h, out = g.uniform(.12, .46), g.uniform(.02, .16)
        b = Vector((c * d, s * d, -.02))
        q = [b, b + Vector((c * out * .3, s * out * .3, h * .55)), b + Vector((c * out, s * out, h))]
        if i % 5 == 0:                                                # 꺾여 늘어진 끝
            q.append(q[-1] + Vector((c * .07, s * .07, -.03 - h * .22)))
        p.tube(q, g.uniform(.011, .02), "char_stalk", n=3, taper=.3)
    heap(p, (0, 0, 0), .2, .18, .04, "char_stalk", seed, 0, 8, 2)
    for i in range(embers):
        a = g.uniform(0, math.tau)
        p.box((math.cos(a) * .15, math.sin(a) * .15, .035), (g.uniform(.02, .04), .013, .01), "cinder", rot=(0, 0, a), bevel=0)
    p.save(name)


def ld_char():
    char_tuft("ld_char", 31, 0)


def ld_char_b():
    char_tuft("ld_char_b", 37, 3)


# ---------------------------------------------------------------- 한 구역에만 쓰는 것 넷
def fd_flume():
    """물레방아 들의 나무 물길: 가위다리 셋에 얹은 홈통. 가운데 이음이 빠져 한쪽이 땅에 처박혔고 물때만 남았다."""
    p, g = Piece(), random.Random(41)

    def trough(a, b, w=.42, h=.24):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        yaw, tilt = math.atan2(d.y, d.x), -math.asin(d.z)
        side = Vector((-math.sin(yaw), math.cos(yaw), 0))
        mid, L = (a + b) / 2, (b - a).length
        p.box(mid, (L, w, .045), WOOD, rot=(0, tilt, yaw), bevel=.01)
        for q in (1, -1):
            p.box(mid + side * q * w / 2 + Vector((0, 0, h / 2)), (L * g.uniform(.94, 1.0), .045, h), WOOD, rot=(q * -.12, tilt, yaw), bevel=.01)
        for t in (.12, .5, .88):                                      # 위를 잡아 주는 살
            p.box(a.lerp(b, t) + Vector((0, 0, h + .03)), (.05, w + .16, .045), WOOD, rot=(0, tilt, yaw), bevel=0)
        p.sheet(lambda u, v: a.lerp(b, v) + side * (u - .5) * w * .8 + Vector((0, 0, .035 + .02 * noise.noise(Vector((u * 3, v * 7, 1))))), 2, 8, SOIL)

    def legs(x, h, lean=0.0):
        for q in (1, -1):
            pole(p, (x + lean, q * .55, -.08), (x, q * .16, h), .05, seed=int(x * 10) + q, n=6)
        p.box((x, 0, h - .02), (.07, .56, .07), WOOD, bevel=.01)
        p.box((x + lean * .6, 0, h * .42), (.045, .9, .05), WOOD, rot=(.1, 0, 0), bevel=0)
    legs(-2.45, 1.12), legs(-.75, 1.02, .05)
    trough((-2.8, 0, 1.15), (-.35, .02, 1.03))
    trough((.05, .1, .78), (2.35, .32, .06))                           # 빠져 내려앉은 토막
    pole(p, (.1, .62, .04), (1.0, .75, .1), .05, seed=8), pole(p, (.25, -.5, .05), (.9, -.95, .06), .05, seed=9)
    for i in range(7):
        blades(p, (g.uniform(1.6, 2.7), g.uniform(-.2, .7), 0), 5, .42, .16, REED, 40 + i, .01)
    p.save("fd_flume")


def fd_rack():
    """돌담 목장의 여물 시렁: 갈래진 다리에 비스듬한 살. 먹다 남은 건초가 한쪽에만 걸렸고 앞땅이 발굽에 파였다."""
    p, g = Piece(), random.Random(42)
    for x in (-1.15, 1.15):
        for q in (1, -1):
            pole(p, (x, q * .1, .28), (x + g.uniform(-.04, .04), q * .62, 1.42), .055, seed=int(x * 9) + q, n=6)
            pole(p, (x, q * .5, -.08), (x, -q * .06, .46), .05, seed=int(x * 5) + q, n=6)
    for q in (1, -1):
        pole(p, (-1.35, q * .6, 1.36), (1.35, q * .6, 1.34), .045, seed=20 + q, cut=False)
        for i in range(10):
            if q < 0 and i in (3, 7):
                continue
            x = -1.05 + i * .235
            p.tube([(x, q * .1, .32), (x + g.uniform(-.03, .03), q * .6, 1.38)], .02, WOOD, n=4)
    pole(p, (-1.3, 0, .3), (1.3, 0, .28), .06, seed=30, cut=False)
    for i in range(20):
        blades(p, (g.uniform(-1.0, .25), g.uniform(-.16, .16), g.uniform(.4, .75)), 6, .55, .28, STRAW, 50 + i, .012)
    for i in range(16):
        a = g.uniform(0, math.tau)
        blades(p, (g.uniform(-1.3, .9), math.sin(a) * .8, 0), 3, .22, .2, STRAW, 80 + i, .01)
    for q in (1, -1):
        heap(p, (0, q * .85, 0), 1.35, .3, .07, SOIL, 60 + q, .8, 14, 3)
    p.save("fd_rack")


def fd_salt():
    """돌담 목장의 소금 돌: 짐승이 핥아 허리가 잘록해진 덩이를 낮은 받침돌에 얹어 두었다. 둘레가 맨땅이 되도록 밟혔다."""
    p, g = Piece(), random.Random(43)
    heap(p, (0, 0, 0), 1.25, 1.1, .05, SOIL, 70, 0, 16, 3)
    stone(p, (0, 0, .16), (.95, .8, .34), 1, 12, .1)

    def lick(u, v):                                                   # 혀 자국으로 파인 옆면
        a = u * math.tau
        r = .3 * (1 - .42 * math.sin(math.pi * min(1, v * 1.05)) * (.6 + .4 * abs(math.sin(a * 1.5)))) * (1 if v < 1 else 0)
        return Vector((math.cos(a) * r, math.sin(a) * r * .85, .32 + .62 * v + (.04 if v >= 1 else 0)))
    p.sheet(lick, 18, 9, "salt_lick")
    for i in range(4):
        a = g.uniform(0, math.tau)
        stone(p, (math.cos(a) * .7, math.sin(a) * .65, .03), (.16, .13, .09), 10 + i, g.uniform(0, 180), .2, "salt_lick")
    p.save("fd_salt")


def fd_sledge():
    """끊긴 상단길의 끌썰매: 바퀴가 다 나가자 문짝과 채를 엮어 끌고 가다 줄이 끊긴 자리에 버렸다. 뒤로 끌린 자국 두 줄."""
    p, g = Piece(), random.Random(44)
    for q in (1, -1):
        p.tube([(-1.35, q * .5, .07), (.6, q * .5, .07), (1.15, q * .46, .2), (1.4, q * .42, .46)], .06, WOOD, n=6, taper=.8)
        for i in range(3):                                            # 끌린 자국 양옆으로 밀린 흙
            heap(p, (-1.9 - i * .62, q * (.5 + .13 * (1 if i % 2 else -1)), 0), .42, .09, .06, SOIL, 80 + i * 3 + q, 0, 8, 2)
    for i in range(6):
        p.box((-1.15 + i * .36, g.uniform(-.03, .03), .17), (.27, 1.2 + g.uniform(-.12, .12), .045), WOOD, rot=(g.uniform(-.03, .03), g.uniform(-.03, .03), g.uniform(-.05, .05)), bevel=.008)
    p.box((-.72, -.06, .4), (.72, .66, .42), "ruin_wood", rot=(0, .03, .16), bevel=.02)
    for z in (.3, .5):
        p.box((-.72, -.06, z), (.75, .69, .04), IRON, rot=(0, .03, .16), bevel=0)
    for i, (x, y, s) in enumerate(((.05, .24, .3), (.12, -.24, .26), (-.1, .05, .24))):
        heap(p, (x, y, .19 if i < 2 else .42), s, s * .8, .34, CLOTH, 90 + i, 0, 10, 5)
    p.tube([(1.3, .42, .4), (1.75, .3, .06), (2.2, .42, .03), (2.55, .2, .03)], .022, ROPE, n=5)
    p.tube([(1.3, -.42, .4), (1.6, -.55, .06), (1.95, -.42, .03)], .022, ROPE, n=5)
    p.tube([(-1.0, -.42, .2), (-.75, -.1, .66), (-.5, .36, .2)], .02, ROPE, n=5)
    p.save("fd_sledge")


# ---------------------------------------------------------------- 큰 잔해(옛 rubble_b 6m를 가른 셋)
def rg_stair():
    """무너진 집의 계단: 다섯 단이 통째로 기울어 남고 나머지는 앞으로 쏟아졌다."""
    p, g = Piece(), random.Random(51)
    heap(p, (0, .1, 0), 2.7, 1.6, .24, DIRT, 51, 0, 20, 5)
    for i in range(5):
        stone(p, (-.9 + .1 * i, .75 - .36 * i, .72 - .15 * i), (2.0 - .1 * (i % 2), .5, .24), 10 + i, -8, .035, tilt=(4, 6))
    stone(p, (-1.95, .3, .5), (.34, 1.5, .9), 20, -10, .06, tilt=(0, -9))     # 옆막이 돌
    for i in range(15):
        x, y = g.uniform(.2, 2.6), g.uniform(-1.3, 1.2)
        stone(p, (x, y, .14), (g.uniform(.25, .6), g.uniform(.2, .4), g.uniform(.16, .24)), 30 + i, g.uniform(0, 180), .08, tilt=(g.uniform(-22, 22), g.uniform(-15, 15)))
    p.save("rg_stair")


def rg_vault():
    """떨어진 둥근 지붕: 휜 늑골 둘이 등을 보이며 눕고 사이에 얇은 지붕 조각. 늑골 속 합금 심이 드러났다."""
    p, g = Piece(), random.Random(52)
    heap(p, (0, 0, 0), 2.7, 1.6, .2, DIRT, 53, 0, 20, 5)
    for k, (y, a0, n) in enumerate(((-.62, .55, 6), (.7, .8, 5))):
        for i in range(n):
            a = a0 + i * .3
            stone(p, (math.cos(a) * -2.0 + .1 * k, y + g.uniform(-.05, .05), math.sin(a) * 1.35 - .5), (.62, .36, .36), 60 + k * 9 + i, 0, .05, tilt=(g.uniform(-4, 4), math.degrees(math.pi / 2 - a) * -1))
        a = a0 + n * .3 - .1
        q = Vector((math.cos(a) * -2.0 + .1 * k, y, math.sin(a) * 1.35 - .5))
        p.tube([q, q + Vector((.3, 0, -.12)), q + Vector((.52, .05, -.34))], .035, ALLOY, n=5)
    for i in range(6):
        stone(p, (g.uniform(-1.6, 1.8), g.uniform(-.45, .5), .3), (g.uniform(.5, .95), g.uniform(.4, .7), .12), 80 + i, g.uniform(0, 180), .06, tilt=(g.uniform(-28, 28), g.uniform(-20, 20)))
    for i in range(12):
        x, y = g.uniform(-2.5, 2.6), g.choice((-1, 1)) * g.uniform(.8, 1.4)
        stone(p, (x, y, .08), (g.uniform(.18, .4), .24, .16), 90 + i, g.uniform(0, 180), .12)
    p.save("rg_vault")


def rg_floor():
    """내려앉은 위층 바닥: 판석이 붙은 채 비스듬히 걸쳤고 들보 끝이 밑에서 삐져나왔다."""
    p, g = Piece(), random.Random(53)
    heap(p, (-.4, .1, 0), 2.6, 1.6, .26, DIRT, 55, 0, 20, 5)
    n = Vector((.3, -.12, 1)).normalized()
    ux = Vector((1, 0, -.3)).normalized()
    uy = n.cross(ux)
    for i in range(4):
        for j in range(3):
            if (i, j) in ((3, 0), (3, 2), (0, 0)):
                continue
            c = Vector((-1.45, -.05, .78)) + ux * (i * .78) + uy * ((j - 1) * .78)
            stone(p, c + n * g.uniform(-.02, .03), (.74, .74, .16), 100 + i * 4 + j, g.uniform(-2, 2), .03, tilt=(-7 + g.uniform(-2, 2), 17 + g.uniform(-2, 2)))
    for j in (-.6, .15, .8):
        pole(p, (-1.95, j, .74), (.75, j + .05, .02), .085, "ruin_wood", int(j * 10) + 40, 6, .95)
    for i in range(14):
        x, y = g.uniform(.6, 2.4), g.uniform(-1.3, 1.3)
        stone(p, (x, y, .1), (g.uniform(.2, .5), g.uniform(.2, .4), .17), 120 + i, g.uniform(0, 180), .1, tilt=(g.uniform(-18, 18), 0))
    p.save("rg_floor")


ALL = (fd_flume, fd_rack, fd_salt, fd_sledge, rg_stair, rg_vault, rg_floor, ld_char, ld_char_b, cb_rut, cb_dug, cb_sunk, cb_alloy, lg_split, lg_sawn, lg_hollow, lg_drift, tr_wind, tr_bolt, tr_char, tr_pollard, bo_split, bo_scale, bo_worn, ht_pit, ht_ash, ht_den)

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
