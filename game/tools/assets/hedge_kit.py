"""들판 밭마다 다른 밭담 여덟과 길표 돌탑 넷(12-26, 기획서 29 「흔한 것은 절반까지」).

묵은 밭·장원·불탄 들이 같은 울타리와 같은 돌탑으로 둘려 있던 것을 가른다. 밭담은 **그 땅에서 무엇이 가장 흔했나**로 정한다:
돌밭은 골라낸 돌, 벤 숲은 그루터기, 고대 잔해 옆은 합금 판. 길이 5.4m·앞 -Y는 town_fence와 같아 그대로 바꾸어 놓을 수 있다.
고르는 규칙은 tools/maps/debris.py의 FENCE·CAIRN.

    python3 tools/assets/hedge_kit.py [이름…]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import ALLOY, BARK, CLOTH, IRON, Piece, R, REED, ROPE, SOIL, STONE, Vector, WOOD, blades, heap, pole  # noqa: E402

from mono_kit import T, block  # noqa: E402

CHARRED, SHALE = "bark_char", "under_rock"


def stone(p, at, size, seed, yaw=0, rough=.16, mat=STONE, tilt=(0, 0)):
    """작은 막돌. 밭담은 한 장에 수백 번 놓이므로 면을 잘게 나누지 않고 깎인 모서리만 남긴다."""
    block(p.bm, T(at) @ R(yaw) @ R(tilt[0], "X") @ R(tilt[1], "Y"), [v / 2 for v in size], seed, step=max(size) * .7, rough=rough, cuts=4, mat=p._m(mat))


def fh_drystone():
    """돌밭: 갈 때마다 나온 돌을 쌓은 허리 높이 밭담. 한쪽이 무너져 앞으로 쏟아졌다."""
    p, g = Piece(), random.Random(3)
    for row in range(4):
        n = 11 - (row > 1) * 2 - (row > 2) * 2
        for i in range(n):
            x = -2.55 + i * .5 + .25 * (row % 2) + g.uniform(-.05, .05)
            stone(p, (x, g.uniform(-.05, .05), .13 + row * .235), (g.uniform(.46, .6), .55 - row * .06, g.uniform(.23, .29)), row * 20 + i, g.uniform(-8, 8), .13)
    for i in range(6):                                                # 맨 위는 세워 얹은 납작돌
        stone(p, (-2.4 + i * .42, 0, 1.02), (.13, .46, .34), 90 + i, g.uniform(-10, 10), .1, tilt=(0, g.uniform(10, 24)))
    for i in range(15):                                               # 쏟아진 돌
        d = g.random()
        stone(p, (2.0 + g.uniform(-.7, .6), -.35 - d * 1.0, .1), (g.uniform(.25, .5), g.uniform(.2, .38), .22), 110 + i, g.uniform(0, 180), .16, tilt=(g.uniform(-20, 20), 0))
    p.save("fh_drystone")


def fh_roots():
    """숲을 베어 낸 밭: 캐낸 그루터기를 옆으로 뉘어 늘어놓은 뿌리 울. 흙이 붙은 뿌리판이 제각각 다른 쪽을 보고 엉켰다."""
    p, g = Piece(), random.Random(5)
    for i, (x, yaw, k, ln) in enumerate(((-2.05, 12, 1.15, 1.0), (-.85, 158, .85, .7), (.45, -24, 1.25, 1.25), (1.95, 201, 1.0, .85))):
        a = math.radians(yaw)
        ax, side = Vector((math.sin(a), -math.cos(a), .12)), Vector((math.cos(a), math.sin(a), 0))
        c = Vector((x, 0, .5 * k))
        pole(p, c - ax * ln * k, c, .2 * k, BARK, seed=i, n=9, taper=1.5, cut=False)
        p.tube([c - ax * (ln * k + .03), c - ax * ln * k], .2 * k, "wood_cut", n=9)
        up = Vector((0, 0, 1))
        p.sheet(lambda u, v: c + (side * math.cos(u * math.tau) + up * math.sin(u * math.tau)) * v * .46 * k * (1 + .22 * math.sin(u * 19 + i)) + ax * (.2 - .22 * v * v) * k, 13, 3, SOIL)
        for j in range(13):
            t = math.tau * j / 13 + g.uniform(-.22, .22)
            d = side * math.cos(t) + up * math.sin(t)
            q = c + d * .3 * k
            e = c + d * g.uniform(.5, .98) * k + ax * g.uniform(-.1, .4) + side * g.uniform(-.2, .2)
            e.z = max(e.z, .02)
            m = q.lerp(e, .55) + ax * g.uniform(0, .16) + up * g.uniform(-.08, .08)
            p.tube([q, m, e], g.uniform(.045, .085) * k, BARK, n=5, taper=.3)
            if j % 2:
                p.tube([m, m + (e - m) * .7 + side * g.uniform(-.25, .25) + up * g.uniform(-.05, .2)], .03, BARK, n=4, taper=.3)
        heap(p, c - Vector((0, 0, c.z)) + ax * .1, .62 * k, .4, .13, SOIL, i + 4, 0, 11, 3)
    p.save("fh_roots")


def fh_plates():
    """장원: 무너진 고대 벽에서 떼어 온 합금 판을 말뚝에 매어 이은 울. 판마다 크기가 다르고 하나는 떨어져 기대어 있다."""
    p, g = Piece(), random.Random(7)
    xs = (-2.6, -1.5, -.55, .55, 1.6, 2.6)
    for i, x in enumerate(xs):
        pole(p, (x, .06, -.1), (x + g.uniform(-.04, .04), .08, 1.35 + g.uniform(-.1, .12)), .07, seed=i, n=7)
    for i, (w, h, t) in ((0, (1.04, 1.0, .03)), (1, (.88, .78, -.05)), (2, (1.02, 1.08, .02)), (4, (.94, .86, .06))):
        c = Vector(((xs[i] + xs[i + 1]) / 2, -.04, h / 2 + .12))
        p.box(c, (w, .05, h), ALLOY, (-.03, t, 0), .02)
        p.box(c + Vector((0, -.035, h * .22)), (w * .86, .03, .07), ALLOY, (-.03, t, 0), .01)          # 판에 남은 옛 골
        for s in (-1, 1):                                             # 구멍에 끈을 꿰어 말뚝에 맸다
            for z in (-.3, .3):
                q = c + Vector((s * w * .47, -.03, z * h))
                p.tube([q, q + Vector((s * .1, -.05, .02)), q + Vector((s * .13, .12, 0))], .02, ROPE, n=4)
    p.box((1.14, -.24, .4), (.86, .05, .82), ALLOY, (-.42, .12, .1), .02)                             # 떨어진 판은 빈 칸에 기대어 섰다
    for i in range(8):
        blades(p, (g.uniform(-2.6, 2.6), g.uniform(-.1, .15), 0), 5, .4, .15, REED, i, .01)
    p.save("fh_plates")


def fh_char():
    """불탄 들: 선 채로 숯이 된 말뚝 울. 짧아진 끝이 뾰족하고 가로대는 타서 끊겼다. 밑에는 재."""
    p, g = Piece(), random.Random(9)
    for i in range(12):
        x = -2.6 + i * .47
        if i in (4, 9):
            continue
        h = (.95, .7, 1.1, .5, 0, .85, .38, 1.02, .66, 0, .9, .55)[i]
        pole(p, (x, 0, -.1), (x + g.uniform(-.09, .09), g.uniform(-.1, .1), h), .075, CHARRED, seed=i, n=7, taper=.35, cut=False)
    for x0, x1, z in ((-2.65, -1.0, .52), (.1, 1.35, .44), (2.0, 2.65, .5)):
        pole(p, (x0, -.08, z), (x1, -.09, z - .08), .045, CHARRED, seed=int(z * 100), n=5, taper=.4, cut=False)
    pole(p, (-1.0, -.55, .1), (.55, -.35, .07), .05, CHARRED, seed=31, n=5, taper=.5, cut=False)
    for i, x in enumerate((-2.0, -.3, 1.5)):
        heap(p, (x, -.05, 0), .7, .3, .05, "ash_drift", i + 2, 0, 12, 3)
    p.save("fh_char")


def fh_drown():
    """물 먹은 들: 물이 밀고 간 쪽으로 다 같이 기운 말뚝. 떠내려온 갈대와 가지가 허리에 걸려 말랐다."""
    p, g = Piece(), random.Random(11)
    xs = [-2.6 + i * .87 for i in range(7)]
    tip = []
    for i, x in enumerate(xs):
        h, k = g.uniform(.95, 1.2), g.uniform(.34, .5)
        pole(p, (x, .15, -.1), (x + .06, .15 - h * k, h), .07, seed=i, n=7)
        tip.append(Vector((x + .04, .15 - h * k * .62, h * .62)))
        heap(p, (x, .22, 0), .24, .2, .08, SOIL, i + 3, 0, 9, 3)
    for a, b in zip(tip, tip[1:]):
        if a.x < 1.4:
            pole(p, a, b, .04, seed=int(a.x * 9), n=5, cut=False)
    for i in range(46):                                               # 걸린 떠내려온 것: 위로 갈수록 성기다
        x, z = g.uniform(-2.7, 1.9), g.uniform(.1, .72) * g.random() ** .3
        y = .22 - z * .42 + g.uniform(.02, .16)
        a = g.uniform(-.35, .35)
        ln = g.uniform(.35, .75)
        p.tube([(x - ln, y, z - a * .3), (x, y + .05, z + .03), (x + ln, y + g.uniform(-.05, .1), z + a * .3)], g.uniform(.012, .03), (REED, REED, BARK)[i % 3], n=4, taper=.6)
    p.save("fh_drown")


def fh_bank():
    """밭둑: 흙을 판자로 막아 올린 낮은 둑. 마른 풀이 등에 앉았고 가운데 물꼬의 판자가 빠졌다."""
    p, g = Piece(), random.Random(13)
    for x, rx in ((-1.65, 1.2), (1.65, 1.2)):
        heap(p, (x, .22, 0), rx, .72, .62, SOIL, int(x * 3) + 9, 0, 22, 6)
        for k in range(3):
            p.box((x + g.uniform(-.04, .04), -.33 + k * .015, .13 + k * .2), (2.0, .055, .185), WOOD, (g.uniform(-.05, .05), g.uniform(-.015, .015), 0), .012)
        for s in (-.85, 0, .85):
            pole(p, (x + s, -.42, -.1), (x + s + .02, -.38, .82 + g.uniform(-.1, .12)), .055, seed=int((x + s) * 10) + 40, n=6)
        for i in range(12):
            blades(p, (x + g.uniform(-.9, .9), .2 + g.uniform(-.25, .3), .42), 5, .42, .16, REED, i + int(x * 20) + 80, .01, (.1, -.12))
    for s in (-.36, .36):
        p.box((s, -.2, .34), (.1, .16, .9), WOOD, (0, s * .2, 0), .015)
    p.box((.2, -.95, .07), (.66, .5, .05), WOOD, (.08, 0, .6), .012)
    for i in range(6):
        stone(p, (g.uniform(-.25, .25), -.3 + i * .16, .05), (.26, .2, .12), i, g.uniform(0, 180))
    p.save("fh_bank")


def fh_thorn():
    """초소 너머 들: 베어 온 가시나무를 말뚝 둘 사이에 눌러 쌓은 울. 지키는 이가 떠난 뒤 말라 엉켰다."""
    p, g = Piece(), random.Random(15)
    for i in range(5):
        x = -2.45 + i * 1.22
        for y in (-.3, .3):
            pole(p, (x, y, -.1), (x + g.uniform(-.05, .05), y * .8, 1.12 + g.uniform(-.1, .1)), .05, seed=i * 3 + int(y * 10), n=6)
        p.tube([(x, -.3, .98), (x + .03, 0, 1.05), (x, .3, .98)], .02, ROPE, n=4)
    for i in range(34):
        x, y, z = g.uniform(-2.4, 2.4), g.uniform(-.24, .24), g.uniform(.08, .95)
        ln, s = g.uniform(.7, 1.15), g.choice((-1, 1))
        a, b = Vector((x - ln * .6 * s, y, z - .05)), Vector((x + ln * .5 * s, y + g.uniform(-.2, .2), z + g.uniform(.05, .3)))
        m = a.lerp(b, .5) + Vector((0, g.uniform(-.1, .1), .1))
        p.tube([a, m, b], .028, BARK, n=4, taper=.4)
        for k in range(4):
            q = m.lerp(b, k / 4)
            p.tube([q, q + Vector((g.uniform(-.1, .2) * s, g.uniform(-.38, .38), g.uniform(-.05, .32)))], .013, BARK, n=3, taper=.25)
    p.save("fh_thorn")


def fh_rope():
    """남쪽 묵은 밭: 나무가 모자라 줄만 석 줄 친 울. 새를 쫓던 헝겊과 쇳조각이 매달렸고 한 칸은 끊겨 늘어졌다."""
    p, g = Piece(), random.Random(17)
    xs = (-2.6, -.9, .85, 2.6)
    for i, x in enumerate(xs):
        t = (-.12, .1, -.05, .16)[i]
        pole(p, (x, 0, -.1), (x + t, .03, 1.3), .075, seed=i, n=8)
        stone(p, (x + .2, -.12, .09), (.34, .3, .24), i + 3, 30 * i), stone(p, (x - .2, .1, .08), (.3, .26, .2), i + 9, 50 * i)
        for z in (.4, .78, 1.12):
            p.tube([(x + t * z / 1.3 + math.cos(a) * .095, math.sin(a) * .095 + .02, z + .02 * math.sin(a)) for a in (math.tau * k / 8 for k in range(9))], .02, ROPE, n=4)
    for i in range(3):
        for z in (.4, .78, 1.12):
            a, b = Vector((xs[i] + .05, -.05, z)), Vector((xs[i + 1] + .05, -.05, z))
            if i == 2 and z > .5:                                     # 끊긴 칸: 말뚝에서 땅으로 늘어진다
                p.tube([a, a + Vector((.18, -.08, -.35 * z)), a + Vector((.3, -.14, -z + .05)), a + Vector((.9, -.35, -z + .03))], .017, ROPE, n=4)
                continue
            sag = .07 + .05 * (z < .5)
            p.tube([a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))) for t in (0, .2, .4, .6, .8, 1)], .017, ROPE, n=4)
            if z > .7:
                for k in range(3):
                    q = a.lerp(b, .22 + .27 * k + (.1 if z > 1 else 0)) - Vector((0, 0, sag * .8))
                    if (k + int(z * 10)) % 3 == 0:
                        p.box(q - Vector((0, .01, .13)), (.1, .012, .16), IRON, (.1, 0, g.uniform(-.6, .6)), 0)
                    else:
                        w = g.uniform(.09, .14)
                        p.sheet(lambda u, v, q=q, w=w, k=k: q + Vector(((u - .5) * w * (1 + .3 * v), -.02 - .08 * v * v + .02 * math.sin(u * 5 + k), -.42 * v)), 3, 4, CLOTH)
    p.save("fh_rope")


# ================================================================ 길표 돌탑
def ca_clear():
    """밭 어귀: 고랑에서 골라낸 돌을 던져 모은 무지. 둥글고 낮으며 손잡이 부러진 삼태기가 얹혔다."""
    p, g = Piece(), random.Random(21)
    heap(p, (0, 0, 0), .95, .8, .6, STONE, 4, 0, 14, 4)
    for i in range(58):
        a, d = i * 2.4, math.sqrt((i + .5) / 58)
        z = .62 * (1 - d ** 1.6)
        stone(p, (math.cos(a) * d * .9, math.sin(a) * d * .75, z + .06), (g.uniform(.26, .42), g.uniform(.22, .34), g.uniform(.18, .26)), i, g.uniform(0, 180), .2, tilt=(g.uniform(-20, 20), g.uniform(-20, 20)))
    c = Vector((.12, -.28, .72))
    p.sheet(lambda u, v: c + Vector((math.cos(u * math.tau) * .3 * (.3 + .7 * v), math.sin(u * math.tau) * .22 * (.3 + .7 * v) - .1 * v, .2 * v * v + .1 * math.sin(u * math.tau) * v)), 14, 4, "hay_straw")
    p.tube([c + Vector((math.cos(a) * .3, math.sin(a) * .22 - .1, .2 + .1 * math.sin(a))) for a in (math.tau * k / 14 for k in range(15))], .025, BARK, n=4)
    p.save("ca_clear")


def ca_slate():
    """바람받이 언덕: 얇은 돌을 백 장 가까이 포갠 가는 탑. 가운데 창으로 다음 탑이 보이게 뚫었다."""
    p, g = Piece(), random.Random(23)
    z = 0.0
    k = 0
    while z < 1.42:
        w, h = .92 - .4 * z / 1.42, g.uniform(.07, .1)
        if .62 < z < .92:                                             # 보는 창: 양옆에만 쌓는다
            for s in (-1, 1):
                stone(p, (s * w * .37, 0, z + h / 2), (w * .3, w * .72, h), k + 60 + s, g.uniform(-9, 9), .08, SHALE)
        else:
            stone(p, (g.uniform(-.03, .03), g.uniform(-.03, .03), z + h / 2), (w, w * .78, h), k, g.uniform(-16, 16), .07, SHALE)
        z, k = z + h * .94, k + 1
    for i in range(8):
        a = g.uniform(0, math.tau)
        stone(p, (math.cos(a) * .66, math.sin(a) * .55, .05), (.36, .28, .07), 90 + i, g.uniform(0, 180), .1, SHALE, tilt=(g.uniform(-14, 14), 0))
    p.save("ca_slate")


def ca_pipe():
    """장원과 물레방아 길: 부러진 고대 관을 세우고 둘레를 돌로 눌렀다. 관 입에 기름 종지를 얹어 밤길을 비췄다(지금은 비었다)."""
    p, g = Piece(), random.Random(25)
    p.tube([(0, 0, 0), (.03, -.02, .7), (.09, -.05, 1.32)], .17, ALLOY, n=12)
    for z in (.42, .95):
        p.tube([(.02 + z * .05 + math.cos(a) * .19, math.sin(a) * .19 - .02, z) for a in (math.tau * k / 12 for k in range(13))], .035, ALLOY, n=5)
    p.sheet(lambda u, v: Vector((.09 + math.cos(u * math.tau) * .21 * (.45 + .55 * v), -.05 + math.sin(u * math.tau) * .21 * (.45 + .55 * v), 1.32 + .11 * v)), 14, 3, IRON)
    p.sheet(lambda u, v: Vector((.09 + math.cos(u * math.tau) * .17 * v, -.05 + math.sin(u * math.tau) * .17 * v, 1.37)), 12, 2, "char_stalk")
    for r in range(3):
        for i in range(9 - r * 2):
            a = math.tau * i / (9 - r * 2) + r * .4
            stone(p, (math.cos(a) * (.55 - r * .13), math.sin(a) * (.5 - r * .12), .1 + r * .17), (.38 - r * .05, .3, .21), r * 12 + i, math.degrees(a) + 90, .15)
    p.save("ca_pipe")


def ca_stake():
    """야영지로 드는 길과 망루 언덕: 돌 대신 말뚝 셋을 세모로 묶어 세우고 흰 헝겊을 감았다. 재가 덮여도 보이라고 키가 크다."""
    p, g = Piece(), random.Random(27)
    top = Vector((0, 0, 1.45))
    for i in range(3):
        a = math.tau * i / 3 + .5
        d = Vector((math.cos(a), math.sin(a), 0))
        pole(p, d * .55 + Vector((0, 0, -.08)), top - d * .16 + Vector((0, 0, .28 + .1 * i)), .05, seed=i, n=7)
        for k in range(3):
            q = d * (.6 + .1 * k) + Vector((-d.y, d.x, 0)) * (k - 1) * .24
            stone(p, (q.x, q.y, .1), (.32, .27, .22), i * 5 + k, g.uniform(0, 180))
    for k in range(5):
        p.tube([(math.cos(a) * .11, math.sin(a) * .11, 1.3 + k * .045 + .02 * math.sin(a)) for a in (math.tau * i / 10 for i in range(11))], .028, "monk_linen" if k % 2 else ROPE, n=4)
    for s, ln in ((-1, .62), (1, .44)):
        p.sheet(lambda u, v, s=s, ln=ln: Vector((s * .1 + s * .22 * v + (u - .5) * .13, -.12 - .12 * v + .03 * math.sin(v * 6 + u), 1.36 - ln * v)), 3, 6, "monk_linen")
    p.save("ca_stake")


ALL = {k: v for k, v in list(globals().items()) if k[:3] in ("fh_", "ca_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
