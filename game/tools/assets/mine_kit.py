"""무너진 룬 광산의 제 물건(기획서 29: 산이 내려앉는 것을 버팀목이 겨우 막고 있는 곳).

세어 보니 광산 열일곱 구역에 제 물건이 하나뿐이고 나머지는 광석 더미와 레일이었다(시트 06 구역_차림).
나무는 모두 파낸 쪽(뒤, +Y)으로 8도쯤 휘었다. 사람이 나중에 다시 세운 것만 곧다.

  mk_crib      통목을 우물 정 자로 쌓은 버팀 기둥. 맨 위 칸이 눌려 터졌다
  mk_props     버팀목 셋이 내려앉은 천장 판을 받친다. 가운데가 부러졌다
  mk_slabfall  천장 판이 통째로 떨어져 버팀목을 깔고 앉았다
  mk_winch     손으로 돌리는 큰 감개와 밧줄(갱구·승강장)
  mk_dam       판자 물막이와 새는 물길 나무홈
  mk_face      계단으로 깎아 들어간 막장: 정 자국, 박힌 쐐기, 드러난 광맥
  mk_tally     금 셋 새긴 벽: 날을 센 자국이 빼곡한 선 돌
  mk_board     갱에 든 사람 표: 이름 쇠패를 건 판자, 안 걷어 간 패
  mk_chute     광석을 흘려 내리는 나무 미끄럼틀
  mk_plate     두드려 알리는 쇠판과 망치
  mk_skip      레일을 벗어나 엎어진 광차
  mk_kegrack   화약통 선반과 모래 자루 담

    python3 tools/assets/mine_kit.py [이름…]
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from army_kit import Piece  # noqa: E402
from mono_kit import T, block  # noqa: E402

ROCK, WOOD, CUT, IRON, ORE, ROPE = "under_rock", "ruin_wood", "wood_cut", "iron_dark", "crystal_teal", "levy_cloth"


def gem(p, at, d, ln, r):
    """광석 한 알: 여섯모 기둥에 뾰족한 끝. 광산의 다른 광맥(ore_vein)과 같은 푸른 광석이라야 한 광산으로 읽힌다."""
    at, d = Vector(at), Vector(d).normalized()
    p.tube([at - d * ln * .3, at + d * ln * .62], r, ORE, n=6, taper=.82)
    p.tube([at + d * ln * .62, at + d * ln], r * .82, ORE, n=6, taper=.06)
LEAN = math.radians(8)   # 파낸 쪽으로 휜 각(시트 06 지역_특색 mine.lean_deg)


def rock(p, at, size, seed, rough=.14, rot=None):
    block(p.bm, T(at) @ (rot or Matrix.Identity(4)), [v / 2 for v in size], seed, step=max(.16, max(size) / 12), rough=rough, cuts=7, mat=p._m(ROCK))


def post(p, x, y, h, r, seed, lean=LEAN, top=None):
    """껍질 벗긴 통나무 버팀목: 살짝 휘고 위아래 끝이 눌려 벌어졌다."""
    g = random.Random(seed)
    b = g.uniform(-.06, .06)
    pts = [(x + math.sin(t * math.pi) * b, y + math.tan(lean) * h * t ** 1.4, -.12 + (h + .12) * t) for t in (0, .2, .45, .7, 1)]
    p.tube(pts, r, WOOD, n=9, taper=.92)
    e = pts[-1]
    p.box((e[0], e[1], e[2] + .05), (r * 3.6, r * 3.0, .1), CUT, rot=(0, g.uniform(-.08, .08), g.uniform(-.2, .2)))   # 머리에 끼운 쐐기 판
    return Vector(e)


def rubble(p, n, r0, r1, seed, y0=0.0):
    g = random.Random(seed)
    for i in range(n):
        a, d, s = g.uniform(0, math.tau), g.uniform(r0, r1), g.uniform(.12, .38)
        rock(p, (math.cos(a) * d, y0 + math.sin(a) * d * .7, s * .22), (s * 1.3, s, s * .8), seed * 31 + i, .18, Matrix.Rotation(g.uniform(0, 3), 4, "Z"))


def crib():
    p, g = Piece(), random.Random(3)
    z, k = .12, 0
    while z < 2.75:
        sq = 1.0 if z < 2.2 else .72                                  # 위쪽은 눌려 납작
        off = math.tan(LEAN) * z
        for s in (-1, 1):
            j = g.uniform(-.07, .07)
            ln = g.uniform(1.75, 2.05)
            a = (-ln / 2 + j, s * .58 + off, z) if k % 2 == 0 else (s * .58, -ln / 2 + j + off, z)
            b = (ln / 2 + j, s * .58 + off + g.uniform(-.04, .04), z + g.uniform(-.03, .03)) if k % 2 == 0 else (s * .58 + g.uniform(-.04, .04), ln / 2 + j + off, z)
            p.tube([a, tuple((u + v) / 2 for u, v in zip(a, b)), b], .13 * (1 if sq == 1 else .9), WOOD, n=8)
        z += .235 * sq
        k += 1
    y = math.tan(LEAN) * 2.8
    rock(p, (0, y, 3.02), (2.5, 2.1, .5), 7, .16, Matrix.Rotation(-LEAN * .8, 4, "X"))
    for i in range(5):                                               # 터져 나온 나무 가시
        a = g.uniform(-.8, .8)
        p.tube([(a, -.62 + y, 2.55), (a + g.uniform(-.2, .2), -.95 + y, 2.4 - g.uniform(0, .3))], .035, CUT, n=5, taper=.2)
    rock(p, (0, .08, .55), (.95, .9, .95), 11, .2)                       # 속을 채운 돌
    rock(p, (.05, .2, 1.4), (.9, .85, .8), 12, .2)
    rubble(p, 7, 1.2, 1.7, 4)
    p.save("mk_crib")


def props():
    p, g = Piece(), random.Random(9)
    for i, x in enumerate((-1.75, 1.6)):
        post(p, x, -.2, 2.35 - i * .18, .15, 20 + i)
        post(p, x * .82, .9, 2.4 - i * .18, .13, 30 + i)
    # 가운데 것은 부러졌다: 아래 토막은 서고 위 토막은 옆으로 누웠다
    p.tube([(-.1, -.1, -.1), (-.04, .0, .6), (.05, .1, 1.05)], .16, WOOD, n=9)
    for i in range(6):
        a = i * 1.05
        p.tube([(.05 + math.cos(a) * .08, .1 + math.sin(a) * .08, 1.0), (.07 + math.cos(a) * .12, .13 + math.sin(a) * .12, 1.2 + g.uniform(0, .25))], .035, CUT, n=4, taper=.15)
    p.tube([(.2, -.35, 1.25), (.75, -.8, .62), (1.1, -1.15, .13)], .14, WOOD, n=9)
    m = Matrix.Rotation(math.radians(-6), 4, "X") @ Matrix.Rotation(math.radians(4.5), 4, "Y")
    rock(p, (0, .55, 2.72), (4.6, 2.3, .5), 41, .15, m)                   # 내려앉은 천장 판
    rock(p, (-.9, .75, 3.1), (2.2, 1.6, .5), 42, .2, m)
    for a, b in (((-2.1, -.35, 2.4), (2.0, -.35, 2.16)), ((-2.0, 1.1, 2.5), (1.9, 1.15, 2.25))):
        p.tube([a, tuple((u + v) / 2 - (.07 if k == 2 else 0) for k, (u, v) in enumerate(zip(a, b))), b], .13, WOOD, n=8)
    rubble(p, 6, .7, 1.8, 6, .2)
    p.save("mk_props")


def slabfall():
    p, g = Piece(), random.Random(17)
    rock(p, (.1, .3, .85), (3.9, 2.8, .72), 51, .16, Matrix.Rotation(math.radians(17), 4, "Y") @ Matrix.Rotation(math.radians(-9), 4, "X"))
    rock(p, (-1.5, -.7, .3), (1.5, 1.1, .6), 52, .2, Matrix.Rotation(.5, 4, "Z"))
    rock(p, (1.7, 1.1, .35), (1.3, 1.0, .7), 53, .2, Matrix.Rotation(-.4, 4, "Z"))
    for i, (a, b) in enumerate((((-2.2, -.5, .1), (1.5, -1.45, .32)), ((-.3, -1.7, .12), (.3, 1.2, .5)), ((1.2, -1.6, .1), (2.35, .2, 1.5)))):
        p.tube([a, tuple((u + v) / 2 + (.05 if k == 2 else 0) for k, (u, v) in enumerate(zip(a, b))), b], .15, WOOD, n=9)
        for j in range(4):
            q = Vector(b) + Vector((g.uniform(-.1, .1), g.uniform(-.1, .1), g.uniform(-.05, .1)))
            p.tube([b, q + (Vector(b) - Vector(a)).normalized() * g.uniform(.15, .35)], .04, CUT, n=4, taper=.15)
    p.box((-.7, -1.55, .2), (.5, .08, .06), IRON, rot=(0, .1, .6))         # 깔린 곡괭이: 머리와 자루
    p.tube([(-.75, -1.6, .17), (-.45, -2.05, .06)], .025, WOOD, n=6)
    rubble(p, 9, 1.5, 2.3, 8)
    p.save("mk_slabfall")


def winch():
    p = Piece()
    for s in (-1, 1):                                                 # 가위 다리 둘
        for d in (-.75, .75):
            p.tube([(s * 1.15, d, -.1), (s * 1.12, d * .1, 1.55)], .095, WOOD, n=8)
        p.box((s * 1.13, 0, 1.52), (.2, .42, .24), WOOD)
        p.box((s * 1.14, 0, .28), (.12, 1.5, .14), WOOD)
        p.box((s * 1.25, 0, 1.52), (.04, .3, .3), IRON)
    p.tube([(-1.45, 0, 1.52), (1.45, 0, 1.52)], .05, IRON, n=8)
    p.tube([(-.85, 0, 1.52), (.85, 0, 1.52)], .26, WOOD, n=14)            # 감개
    for i in range(15):                                               # 감긴 밧줄
        x = -.62 + i * .085
        ring = [(x + .01 * math.sin(a), math.cos(a) * .3, 1.52 + math.sin(a) * .3) for a in (math.tau * k / 14 for k in range(15))]
        p.tube(ring, .036, ROPE, n=5)
    for s in (-1, 1):                                                 # 네 갈래 손잡이
        for k in range(4):
            a = k * math.pi / 2 + .4
            p.tube([(s * 1.42, 0, 1.52), (s * 1.42, math.cos(a) * .62, 1.52 + math.sin(a) * .62)], .035, WOOD, n=6)
    p.tube([(-.6, -.29, 1.5), (-.62, -1.0, .9), (-.7, -1.5, .1), (-.4, -1.75, .05), (-.1, -1.55, .05), (-.4, -1.35, .06), (-.65, -1.6, .08)], .036, ROPE, n=5)
    p.box((.85, -1.1, .2), (.75, .6, .4), WOOD, rot=(0, 0, .3))            # 내리던 나무 통
    p.box((.85, -1.1, .4), (.8, .65, .05), IRON, rot=(0, 0, .3))
    rubble(p, 5, 1.6, 2.0, 5)
    p.save("mk_winch")


def dam():
    p, g = Piece(), random.Random(23)
    for i, x in enumerate((-2.1, -.7, .75, 2.1)):
        post(p, x, .15, 1.9 + (i % 2) * .2, .14, 60 + i, LEAN * .7)
        p.tube([(x, -1.05, 0), (x, .2, 1.25)], .09, WOOD, n=7)             # 앞에서 괸 버팀
    for r in range(6):                                                # 판자 여섯 켜: 저마다 길이가 다르고 하나는 터졌다
        z = .16 + r * .27
        if r == 3:
            p.box((-1.45, .33 + z * .1, z), (1.7, .07, .25), WOOD, rot=(.1, .03, 0))
            p.box((1.65, .33 + z * .1, z), (1.5, .07, .25), WOOD, rot=(.1, -.05, 0))
        else:
            p.box((g.uniform(-.15, .15), .33 + z * .1, z), (g.uniform(4.3, 4.9), .07, .25), WOOD, rot=(.1, g.uniform(-.015, .015), 0))
    for i in range(9):                                                # 뒤에 밀려온 흙돌
        rock(p, (-2.1 + i * .52, .85 + g.uniform(-.1, .15), .45 + g.uniform(-.1, .35)), (.75, .7, .8), 70 + i, .2, Matrix.Rotation(g.uniform(0, 3), 4, "Z"))
    for s in (-1, 1):                                                 # 터진 데로 새는 물을 받는 나무 홈
        p.box((.15 + s * .2, -.75, .62), (.05, 2.1, .24), WOOD, rot=(.24, 0, 0))
    p.box((.15, -.75, .54), (.4, 2.1, .05), WOOD, rot=(.24, 0, 0))
    p.box((.15, -1.7, .14), (.6, .2, .28), WOOD)
    p.save("mk_dam")


def face():
    p, g = Piece(), random.Random(31)
    for r in range(3):                                                # 세 단으로 깎아 들어간 벽
        w, h, y = 4.3 - r * .55, 1.05, .1 + r * .62
        for i in range(3):
            rock(p, ((i - 1) * w / 3 + g.uniform(-.08, .08), y + .35 + g.uniform(-.08, .08), .42 + r * .92), (w / 3 + .12, 1.0, h + g.uniform(0, .2)), 80 + r * 5 + i, .1)
    for i in range(26):                                               # 정으로 쫀 홈
        r = g.randrange(3)
        x, y, z = g.uniform(-1.7, 1.7) * (1 - r * .12), -.4 + r * .62, .2 + r * .92 + g.uniform(0, .6)
        p.box((x, y - .02, z), (.05, .1, .26), "mono_core", rot=(0, .5 + g.uniform(-.2, .2), 0), bevel=0)
    a = [(-1.7, -.44, .35), (-1.1, -.46, .55), (-.6, -.45, .85), (-.1, .1, 1.15), (.4, .14, 1.5), (.8, .2, 1.75), (1.05, .72, 2.1), (1.35, .8, 2.5)]
    a = [(x, y + .07, z) for x, y, z in a]                              # 돌 속에 반쯤 묻힌다
    for (x0, y0, z0), (x1, y1, z1) in zip(a, a[1:]):                    # 광맥 = 이어진 줄이 아니라 갈라진 틈에 알알이 박힌 광석
        for i in range(g.randint(3, 5)):
            t, big = g.random(), g.random() < .3
            gem(p, (x0 + (x1 - x0) * t + g.uniform(-.13, .13), y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + g.uniform(-.12, .12)),
                (g.uniform(-.7, .7), -1, g.uniform(-.2, .9)), g.uniform(.34, .5) if big else g.uniform(.14, .26), .085 if big else g.uniform(.03, .055))
    for x, z, r in ((-.85, .72, .2), (.15, 1.36, -.15), (1.2, 2.3, .1)):    # 박아 둔 쇠 쐐기
        y = -.62 if z < 1 else (-.02 if z < 2 else .6)
        p.tube([(x, y, z + .05), (x + r * .2, y + .3, z)], .04, IRON, n=6, taper=.6)
    p.tube([(1.75, -.75, .02), (1.6, -.35, 1.15)], .028, WOOD, n=6)         # 기대 놓은 곡괭이
    p.tube([(1.22, -.42, 1.02), (1.6, -.35, 1.17), (1.95, -.32, 1.0)], .035, IRON, n=6, taper=.6)
    rubble(p, 8, 1.2, 2.0, 13, -.5)
    p.save("mk_face")


def face_b():
    """다 파먹은 막장: 광석은 빠지고 구멍만 남았다. 기댄 사다리와 걸어 둔 자루."""
    p, g = Piece(), random.Random(47)
    for x, y, z, w, d, h, sd in ((-1.45, .7, 1.0, 1.7, 1.6, 2.2, 1), (1.5, .8, .8, 1.5, 1.5, 1.8, 2), (.1, 1.35, 1.35, 1.9, .9, 2.9, 3), (-.2, .5, 2.35, 3.2, 1.5, .9, 4), (-2.1, .1, .3, .9, .9, .8, 5)):
        rock(p, (x, y, z), (w, d, h), 160 + sd, .14)
    rock(p, (.12, .93, .85), (1.35, .1, 1.7), 170, .05)                  # 안쪽으로 파 들어간 구멍의 뒷벽
    for i in range(16):                                               # 광석을 빼낸 자국
        p.box((g.uniform(-.45, .7), .84, g.uniform(.25, 1.6)), (g.uniform(.08, .2), .09, g.uniform(.08, .2)), "mono_core", rot=(0, g.uniform(-1, 1), 0), bevel=0)
    for i in range(4):                                                # 못 캐고 남은 알
        gem(p, (g.uniform(-.4, .6), .8, g.uniform(.3, 1.5)), (g.uniform(-.5, .5), -1, .4), g.uniform(.14, .3), g.uniform(.03, .06))
    a, b = Vector((1.15, -.75, .0)), Vector((1.5, .3, 2.35))              # 사다리
    for s in (-.24, .24):
        p.tube([a + Vector((s, 0, 0)), b + Vector((s, 0, 0))], .045, WOOD, n=6)
    for i in range(7):
        c = a.lerp(b, .1 + i * .13)
        if i != 4:                                                    # 한 칸은 부러졌다
            p.tube([c - Vector((.3, 0, 0)), c + Vector((.3, 0, 0))], .032, CUT if i == 5 else WOOD, n=6)
    p.tube([(-.95, -.3, .26), (-.6, -.42, .3), (-.3, -.3, .2)], .2, ROPE, n=8, taper=.7)      # 반쯤 찬 자루
    rubble(p, 10, .9, 1.9, 14, -.5)
    p.save("mk_face_b")


def tally():
    p, g = Piece(), random.Random(37)
    m = Matrix.Rotation(-LEAN, 4, "X")
    rock(p, (0, .3, 1.15), (2.6, .7, 2.7), 91, .07, m)
    rock(p, (-1.5, .35, .5), (.9, .7, 1.2), 92, .16, m)
    rock(p, (1.45, .4, .4), (.8, .7, 1.0), 93, .16, m)

    def cut(x, z, ln, w, a, mat):
        y = -.07 + math.tan(LEAN) * (z - 1.15)
        p.box((x, y, z), (w, .09, ln), mat, rot=(-LEAN, a, 0), bevel=0)
    for i in range(3):                                                # 크게 새긴 금 셋: 돌가루가 허옇게 남았다
        cut(-.42 + i * .42, 1.62 + g.uniform(-.05, .05), .95, .1, .12 + g.uniform(-.06, .06), "mono_core")
        cut(-.42 + i * .42 + .06, 1.61, .86, .05, .12, ROPE)
    for r in range(3):                                                # 밑에 날을 센 잔금. 셋째 줄은 하다 말았다
        for i in range(14 if r < 2 else 5):
            cut(-.95 + i * .14 + g.uniform(-.015, .015), .95 - r * .28, .17, .026, g.uniform(-.15, .15), "mono_core")
    p.tube([(-.2, -.6, .04), (.05, -.55, .05)], .025, IRON, n=6)            # 떨어진 정
    p.box((.35, -.7, .06), (.2, .1, .1), IRON, rot=(0, 0, .4))
    rubble(p, 5, 1.2, 1.7, 15)
    p.save("mk_tally")


def board():
    p, g = Piece(), random.Random(41)
    for x in (-.95, .95):
        post(p, x, 0, 2.0, .09, 100 + int(x * 10), 0)                    # 사람이 다시 세운 것이라 곧다
    for r in range(4):
        p.box((0, -.06, .85 + r * .29), (2.05, .06, .27), WOOD, rot=(0, g.uniform(-.012, .012), 0))
    p.box((0, -.1, 2.1), (2.4, .5, .05), WOOD, rot=(.22, 0, 0))              # 비 막이가 아니라 떨어지는 잔돌 막이
    for r in range(4):
        for i in range(8):
            x, z = -.82 + i * .235, .92 + r * .29
            p.tube([(x, -.09, z + .05), (x, -.15, z + .05)], .012, IRON, n=5)
            if (r * 8 + i) % 3 != 1 and not (r == 3 and i < 5):              # 못 걷어 간 이름패
                p.box((x, -.14, z - .02), (.1, .015, .13), "lamp_iron", rot=(0, g.uniform(-.25, .25), 0), bevel=0)
    for i in range(4):                                                # 밑에 벗어 둔 가죽 모자와 등
        x = -.7 + i * .45
        p.tube([(x, -.45, .02), (x, -.45, .1), (x, -.45, .18)], .15, "ash_cloth" if i % 2 else ROPE, n=10, taper=.55)
    p.save("mk_board")


def chute():
    p, g = Piece(), random.Random(43)
    a, b = Vector((0, 1.9, 2.5)), Vector((0, -1.5, .55))
    d, ang = b - a, math.atan2(1.95, 3.4)
    c, ln = (a + b) / 2, d.length
    p.box(c, (.95, ln, .06), WOOD, rot=(ang, 0, 0))
    for s in (-1, 1):
        p.box(c + Vector((s * .5, 0, .16)), (.06, ln, .38), WOOD, rot=(ang, 0, 0))
        for t in (.08, .5, .85):
            q = a.lerp(b, t)
            p.tube([(s * .72, q.y + .05, -.1), (s * .5, q.y, q.z - .02)], .08, WOOD, n=7)
    for t in (.08, .5, .85):
        q = a.lerp(b, t)
        p.box((0, q.y, q.z - .1), (1.25, .12, .12), WOOD)
    for i in range(12):                                               # 걸려 멈춘 광석
        q = a.lerp(b, g.uniform(.25, .98))
        s = g.uniform(.16, .3)
        rock(p, (g.uniform(-.3, .3), q.y, q.z + s * .4), (s, s, s), 110 + i, .2)
    for i in range(10):
        s = g.uniform(.2, .45)
        rock(p, (g.uniform(-.8, .8), -2.0 + g.uniform(-.45, .4), s * .3), (s * 1.2, s, s), 130 + i, .2)
    for i in range(4):
        x, y = g.uniform(-.6, .6), -2.0 + g.uniform(-.4, .3)
        gem(p, (x, y, .2), (g.uniform(-1, 1), -.6, 1), .3, .06)
    p.save("mk_chute")


def plate():
    p = Piece()
    for s in (-1, 1):
        post(p, s * .95, 0, 2.3, .1, 140 + s, LEAN * .5)
        p.tube([(s * .95, -.6, 0), (s * .95, .06, .95)], .06, WOOD, n=7)
    p.tube([(-1.25, .17, 2.36), (1.25, .17, 2.32)], .1, WOOD, n=8)
    for s in (-1, 1):
        p.tube([(s * .45, .15, 2.28), (s * .43, .1, 1.95)], .02, IRON, n=5)
    # 두드려 우그러진 쇠판: 앞뒤 두 장
    def f(u, v, off):
        x, z = (u - .5) * 1.3, 1.95 - v * 1.15
        r = math.hypot(x - .05, z - 1.35)
        return Vector((x, .08 + off + .12 * math.exp(-(r / .28) ** 2) + .02 * math.sin(x * 9), z))
    p.sheet(lambda u, v: f(u, v, 0), 14, 12, "alloy_worn")
    p.sheet(lambda u, v: f(1 - u, v, .035), 14, 12, "alloy_worn")
    p.tube([(.55, -.35, .02), (.75, -.12, .95)], .03, WOOD, n=6)             # 기대 놓은 망치
    p.box((.77, -.1, 1.0), (.34, .16, .16), IRON, rot=(0, .1, .3))
    rubble(p, 4, 1.0, 1.4, 19)
    p.save("mk_plate", both=("alloy_worn",))


def skip():
    p, g = Piece(), random.Random(47)
    m = T((.1, .1, .62)) @ Matrix.Rotation(math.radians(24), 4, "Z") @ Matrix.Rotation(math.radians(104), 4, "X")

    def q(x, y, z):
        return m @ Vector((x, y, z))

    def panel(c, su, sv, mat):                                        # 통의 한 면(두께 있는 판)
        p.sheet(lambda u, v: q(*(Vector(c) + Vector(su) * (u - .5) + Vector(sv) * (v - .5))), 2, 2, mat)
    for s in (-1, 1):
        panel((0, s * .52, .55), (1.7, 0, 0), (0, s * .16, .8), IRON)
        panel((s * .88, 0, .55), (0, 1.05, 0), (s * .14, 0, .8), IRON)
        for k in (-.55, .55):                                         # 바퀴
            ring = [q(k + math.cos(a) * .24, s * .46, .02 + math.sin(a) * .24) for a in (math.tau * i / 12 for i in range(13))]
            p.tube(ring, .045, IRON, n=6)
            p.tube([q(k - .2, s * .46, .02), q(k + .2, s * .46, .02)], .03, IRON, n=5)
            p.tube([q(k, s * .46, -.18), q(k, s * .46, .22)], .03, IRON, n=5)
        p.tube([q(-1.05, s * .3, .12), q(1.05, s * .3, .12)], .06, WOOD, n=6)
    panel((0, 0, .16), (1.7, 0, 0), (0, 1.0, 0), IRON)
    rim = [q(-.96, -.62, .95), q(.96, -.62, .95), q(.96, .62, .95), q(-.96, .62, .95), q(-.96, -.62, .95)]
    p.tube(rim, .04, IRON, n=6)
    for i in range(14):                                               # 쏟아진 광석이 부채꼴로 퍼짐
        s = g.uniform(.16, .42)
        a, d = g.uniform(-2.5, -.6), g.uniform(.7, 2.1)
        rock(p, (math.cos(a) * d, math.sin(a) * d * .8, s * .32), (s * 1.2, s, s), 150 + i, .2)
    for i in range(3):
        a, d = -1.0 - i * .5, 1.1 + i * .2
        gem(p, (math.cos(a) * d, math.sin(a) * d * .8, .2), (g.uniform(-1, 1), -.6, 1), .34, .07)
    p.save("mk_skip", both=(IRON,))


def kegrack():
    p, g = Piece(), random.Random(53)
    for x in (-1.5, 0, 1.5):
        for y in (0, .7):
            p.box((x, y, .85), (.12, .12, 1.75), WOOD)
    for z in (.28, 1.05):
        p.box((0, .1, z), (3.2, .1, .1), WOOD)
        p.box((0, .6, z), (3.2, .1, .1), WOOD)
        for i in range(5):
            x = -1.22 + i * .61
            if z > 1 and i in (1, 4):
                continue                                              # 약탈단이 빼 간 자리
            pts, rr = [(x, -.12, z + .33), (x, .1, z + .33), (x, .35, z + .33), (x, .6, z + .33), (x, .82, z + .33)], .25
            p.tube(pts, rr, WOOD, n=12)
            for y in (0, .7):
                p.tube([(x + math.cos(a) * .262, y, z + .33 + math.sin(a) * .262) for a in (math.tau * k / 12 for k in range(13))], .02, IRON, n=4)
            p.tube([(x, -.14, z + .33), (x, -.18, z + .33)], .035, CUT, n=6)
    for r in range(3):                                                # 앞에 쌓은 모래 자루 담
        for i in range(5 - r):
            x = -1.05 + r * .28 + i * .55
            p.tube([(x - .24, -.95, .13 + r * .21), (x - .1, -.95, .15 + r * .21), (x + .1, -.95, .15 + r * .21), (x + .24, -.95, .13 + r * .21)], .135, ROPE, n=8)
    p.save("mk_kegrack")


if __name__ == "__main__":
    for f in (crib, props, slabfall, winch, dam, face, face_b, tally, board, chute, plate, skip, kegrack):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
