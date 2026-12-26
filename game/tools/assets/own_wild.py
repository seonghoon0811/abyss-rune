"""샘굴과 여러 땅에 남은 구역마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」. 다시 세어 「제 물건 없음」이던 스무 곳).

샘굴은 물과 뿌리가 한 일, 나머지는 그 자리에서 마지막으로 사람이 하던 일이다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_wild.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, ring  # noqa: E402
from field_kit import BARK, CHAR, CLOTH, IRON, PALE, Piece, ROPE, SOIL, STONE, STRAW, Vector, WOOD, blades, heap, loop, pole, stone  # noqa: E402
from glim_kit import CAP, SHROOM, chain  # noqa: E402
from own_abbey import ASH, CLAY, LINEN, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, PLATE, RUST, cloak, wheel  # noqa: E402
from rift_kit import shard  # noqa: E402

TAU = math.tau
WORN, MOSS, WATER, WHITE, SHADE, GLASS = "mono_stone", "leaf_dull", "kp_water", "hm_white", "hm_shade", "hm_glass"


def mossy(p, at, rx, ry, h, seed):
    heap(p, at, rx, ry, h, MOSS, seed, 0, 14, 4)


def root(p, pts, r, taper=.35):
    p.tube(pts, r, BARK, n=8, taper=taper)


# ================================================================ 뿌리 아래 샘굴
def os_climbwater():
    """물이 오르는 들머리: 뿌리를 타고 거꾸로 오르는 물줄기. 굵은 뿌리 둘이 비틀려 서고 사이로 물이 기어오른다."""
    p = Piece()
    for s in (0, math.pi):
        pts = [(math.cos(s + k * .55) * (.75 - k * .07), math.sin(s + k * .55) * (.6 - k * .05), k * .42 - .1) for k in range(9)]
        root(p, pts, .26, .5)
    p.tube([(math.cos(k * .55 + 1.5) * (.42 - k * .03), math.sin(k * .55 + 1.5) * (.36 - k * .03), k * .42) for k in range(8)], .13, GLASS, n=7, taper=.5)
    for k in range(5):
        a = TAU * k / 5
        root(p, [(math.cos(a) * .6, math.sin(a) * .5, .25), (math.cos(a) * 1.2, math.sin(a) * 1.0, .18), (math.cos(a + .2) * 1.8, math.sin(a + .2) * 1.4, .02)], .13)
    p.save("os_climbwater")


def os_splitstone():
    """물길 갈림: 물이 두 갈래로 갈라 깎은 쐐기 돌. 가운데는 칼날처럼 얇고 양옆은 접시처럼 파였다."""
    p = Piece()
    prof = lambda u, v: Vector(((.12 + .75 * u ** .8) * math.cos(v * math.pi) * (1 - .28 * math.sin(v * math.pi)), -1.7 + u * 3.2, (.35 + 1.25 * math.sin(u * 2.4)) * math.sin(v * math.pi) ** .55))
    p.sheet(prof, 16, 12, WORN)
    for s in (-1, 1):
        for k in range(3):
            p.tube([(s * .25, -1.2 + k * .1, .22 + k * .22), (s * (.62 - k * .06), -.1, .3 + k * .25), (s * (.85 - k * .08), 1.2, .25 + k * .2)], .035, DARK, n=4)
        stone(p, (s * 1.35, .6, .12), (.7, .5, .28), 5 + s, 30, .05, WORN)
    mossy(p, (0, 1.2, .9), .5, .4, .25, 3)
    p.save("os_splitstone", (WORN,))


def os_rootloom():
    """뿌리 장막: 실뿌리를 갈라 땋아 놓은 문발. 누가 지날 자리만큼 양쪽으로 묶어 젖혀 두었다."""
    p, g = Piece(), random.Random(3)
    root(p, [(-2.0, .1, .0), (-1.8, 0, 1.6), (-.9, 0, 2.7), (.9, 0, 2.75), (1.8, 0, 1.6), (2.05, .1, 0)], .2, 1.0)
    for k in range(18):
        x = -1.5 + k * .176
        s = -1 if x < 0 else 1
        pull = s * (.95 + .3 * abs(x))
        p.tube([(x, 0, 2.65 - .12 * abs(x)), (x * .8 + pull * .25, -.05, 1.9), (pull, -.08, 1.15), (pull + g.uniform(-.12, .12), -.05, .1 + g.uniform(0, .3))], .04, BARK, n=5, taper=.5)
    for s in (-1, 1):
        p.tube([(s * 1.1 + math.cos(a) * .26, -.08 + math.sin(a) * .14, 1.15) for a in (TAU * k / 10 for k in range(11))], .04, ROPE, n=5)
    p.save("os_rootloom")


def os_nest():
    """새끼들의 이끼밭: 이끼를 뜯어 둥글게 깐 짐승 보금자리. 새끼 다섯이 누웠던 우묵한 자리와 씹던 뼈가 남았다."""
    p = Piece()
    prof = ((0, 0, .16), (.35, .55, .14), (.6, 1.1, .42), (.8, 1.4, .4), (1, 1.75, .0))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * prof[round(v * 4)][1], math.sin(u * TAU) * prof[round(v * 4)][1] * .85, prof[round(v * 4)][2] * (1 + .2 * math.sin(u * TAU * 5)))), 26, 4, MOSS)
    for k in range(5):
        a = TAU * k / 5
        x, y = math.cos(a) * .55, math.sin(a) * .45
        p.sheet(lambda u, v, x=x, y=y: Vector((x + math.cos(u * TAU) * .33 * v, y + math.sin(u * TAU) * .24 * v, .2 + .015 * v * v)), 10, 2, STRAW), blades(p, (x, y, .2), 7, .12, .3, STRAW, k, .012)
    p.tube([(-.2, .05, .24), (.25, -.05, .26)], .035, "bone", n=6)
    for x in (-.2, .25):
        p.sheet(lambda u, v, x=x: Vector((x + math.cos(u * TAU) * math.sin(v * math.pi) * .06, math.sin(u * TAU) * math.sin(v * math.pi) * .06, .25 + math.cos(v * math.pi) * .05)), 7, 4, "bone")
    root(p, [(1.2, 1.2, 0), (.6, 1.25, .75), (-.5, 1.3, .8), (-1.3, 1.1, 0)], .13, .8)
    p.save("os_nest", (STRAW,))


def os_waterbridge():
    """물길이 엇갈리는 방: 물길 위로 물길을 건네던 속 판 통나무. 이음매에서 새어 이끼 수염이 길게 자랐다."""
    p = Piece()
    for x in (-1.3, 1.3):
        for y in (-.35, .35):
            pole(p, (x + y * .5, y * 1.6, 0), (x - y * .2, -y * .3, 1.35), .08, seed=int(x * 7 + y * 9) + 30)
    p.sheet(lambda u, v: Vector(((u - .5) * 4.2, -math.cos(math.pi * v) * .36, 1.72 - math.sin(math.pi * v) * .36 + .05 * (u - .5))), 10, 8, WOOD)
    p.box((0, 0, 1.6), (4.1, .56, .03), WATER, (0, -.012, 0), 0)
    for k in range(11):
        x = -1.8 + k * .36
        ln = .25 + .3 * ((k * 7) % 5) / 4
        p.sheet(lambda u, v, x=x, ln=ln: Vector((x + (u - .5) * .3 * (1 - v * .7), -.36, 1.62 - v * ln)), 2, 4, MOSS)
    p.save("os_waterbridge", (WOOD, MOSS))


def os_wishjars():
    """고인 물: 흐르지 않는 물에 띄운 등잔 접시들. 심지가 젖어 하나도 켜지지 않았고 가운데 하나는 가라앉았다."""
    p, g = Piece(), random.Random(6)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * 1.9 * v * (1 + .1 * math.sin(u * TAU * 3)), math.sin(u * TAU) * 1.5 * v * (1 + .1 * math.sin(u * TAU * 3)), .06 * (1 - v ** 5))), 26, 4, WATER)
    for k in range(11):
        a, d = TAU * k / 11 * 2.0, .35 + 1.15 * ((k * 4) % 11) / 11
        x, y = math.cos(a) * d, math.sin(a) * d * .78
        p.sheet(lambda u, v, x=x, y=y: Vector((x + math.cos(u * TAU) * .17 * v, y + math.sin(u * TAU) * .17 * v, .06 + .1 * v * v)), 10, 3, CLAY), p.tube([(x, y, .07), (x + .02, y, .17)], .02, PALE, n=4)
    for k in range(7):
        a = TAU * k / 7
        stone(p, (math.cos(a) * 2.0, math.sin(a) * 1.6, .1), (.6, .42, .28), k + 3, math.degrees(a) + 90, .06, WORN)
    p.save("os_wishjars", (CLAY,))


def os_waterwheel():
    """물길: 거꾸로 오르는 물에 맞추어 뒤집어 단 물레. 물받이가 모두 아래를 보고, 마지막으로 뜬 물이 이끼가 됐다."""
    p = Piece()
    wheel(p, (0, -.22, 1.35), 1.2, "y", WOOD, 10, .06), wheel(p, (0, .32, 1.35), 1.2, "y", WOOD, 10, .06)
    for k in range(10):
        a = TAU * k / 10 + .3
        p.box((math.cos(a) * 1.2, .05, 1.35 + math.sin(a) * 1.2), (.34, .56, .05), WOOD, (0, -a + .5, 0), .01)
    for y in (-.6, .7):
        for s in (-1, 1):
            pole(p, (s * .75, y, 0), (0, y, 1.5), .08, seed=int(y * 10) + s + 20)
    p.tube([(0, -.75, 1.35), (0, .85, 1.35)], .09, IRON, n=8)
    for k in range(3):
        mossy(p, (-.6 + k * .55, -.1, .02), .35, .3, .2, k)
    p.save("os_waterwheel")


# ================================================================ 숲·하늘못·잔광 도시
def os_glowcomb():
    """빛나는 이끼 길: 이끼를 빗어 길을 낸 사람의 큰 갈퀴와 빗어 모은 이끼 두 줄. 길은 낮에도 이 줄로 찾는다."""
    p = Piece()
    for s in (-1, 1):
        for k in range(4):
            mossy(p, (s * (1.0 + .1 * (-1) ** k), -1.2 + k * .8, 0), .5, .72, .13, k + s * 5 + 9)
        for k in range(3):
            p.tube([(s * 1.0, -.9 + k * .8, .1), (s * 1.02, -.85 + k * .8, .2)], .035, "gl_capglow", n=5, taper=.5)
    pole(p, (-.35, -1.3, .1), (.3, 1.1, .5), .045, seed=4), p.box((.33, 1.2, .5), (1.0, .1, .09), WOOD, (0, 0, -.27), .01)
    for k in range(8):
        x = -.1 + k * .125
        p.tube([(x, 1.32 - k * .034, .5), (x + .02, 1.4 - k * .034, .22)], .02, "bone", n=5, taper=.4)
    p.save("os_glowcomb")


def os_tithe():
    """왕관의 공물 창고: 공물로 거둔 문패 더미. 집을 통째로 가져올 수 없어 문패를 떼어 무게로 달았다."""
    p, g = Piece(), random.Random(9)
    for k in range(46):
        a, d = g.uniform(0, TAU), g.uniform(0, 1) ** .6
        z = .08 + (1 - d) * .85 * g.uniform(.4, 1)
        p.box((-.6 + math.cos(a) * d * 1.1, math.sin(a) * d * .8, z), (.46, .2, .04), (WHITE, PLATE, WOOD)[k % 3], (g.uniform(-.5, .5), g.uniform(-.5, .5), g.uniform(0, 3)), .005)
    heap(p, (-.6, 0, 0), 1.0, .75, .7, SHADE, 2)
    p.tube([(1.35, .1, 0), (1.35, .1, 1.9)], .06, IRON, n=7), p.tube([(.75, .1, 1.7), (1.95, .1, 1.95)], .04, IRON, n=6), p.tube([(1.35, .1, 0), (1.35, .1, .08)], .35, IRON, n=10)
    for x, z, m in ((.75, 1.7, PLATE), (1.95, 1.95, SHADE)):
        for s in (-1, 1):
            p.tube([(x, .1, z), (x + s * .22, .1, z - .75)], .012, ROPE, n=3)
        p.tube([(x, .1, z - .8), (x, .1, z - .75)], .27, m, n=12)
    p.save("os_tithe")


def os_tiltprop():
    """기운 골목: 기우는 집을 밀어 받치던 활대. 벽에 댄 널판이 두 조각 났고 물방울로 기운 날을 재던 유리관이 걸렸다."""
    p = Piece()
    p.box((-.9, .5, 1.5), (.14, 1.6, 2.4), WOOD, (0, .16, 0), .02), p.box((-.72, .2, 1.1), (.1, 1.5, .5), WHITE, (0, .16, 0), .02)
    for y in (0, .95):
        p.tube([(1.5, y, .1), (.6, y, 1.35), (-.75, y, 1.95)], .1, WOOD, n=8), p.box((1.55, y, .1), (.5, .4, .2), SHADE, (0, 0, .1), .03)
    p.tube([(.95, -.05, .85), (.95, 1.0, .85)], .06, WOOD, n=7), chain(p, (1.45, .5, .25), (-.6, .5, 1.0), .08, .022)
    p.box((1.0, -.5, .7), (.5, .05, .12), BRASS, (0, .12, 0), .01), p.tube([(.8, -.54, .72), (1.2, -.54, .67)], .03, GLASS, n=6), p.tube([(1.0, -.5, 0), (1.0, -.5, .7)], .03, IRON, n=5)
    p.save("os_tiltprop")


def os_backlane():
    """성 뒷길: 밤에 쓰레기를 내리던 줄 통로. 담 위에서 내려온 통 셋 가운데 하나에 사람이 숨어 나간 자국이 있다."""
    p = Piece()
    for x in (-1.3, 1.3):
        p.box((x, .4, 1.5), (.16, .16, 3.0), SHADE, (0, 0, 0), .02)
    p.box((0, .4, 3.0), (3.0, .24, .2), WHITE, (0, 0, 0), .02)
    for x, z, t in ((-.85, 1.2, .1), (0, .02, 0), (.85, 1.9, -.12)):
        p.tube([(x, .4, 2.95), (x + t * .3, .4, z + 1.0)], .025, ROPE, n=4), p.tube([(x + t, .4, z), (x + t * .4, .4, z + .8)], .32, WOOD, n=12, taper=1.12)
        loop(p, (x + t * .7, .4, z + .4), .355, .025, IRON), loop(p, (x + t * .4, .4, z + .8), .36, .03, IRON)
    p.sheet(lambda u, v: Vector((-.1 + (u - .5) * .5, .05 - v * .7, .75 * (1 - v) ** 2 + .05 + .03 * math.sin(u * 11))), 8, 6, CLOTH)
    p.box((.5, -.7, .06), (.13, .3, .1), "hide", (0, 0, .5), .03)
    p.save("os_backlane", (CLOTH,))


def os_lampcrate():
    """꺼진 골목: 등지기가 갈다 만 심지 수레. 새 심지 다발은 가득한데 끄집어 낸 헌 심지가 바닥에 흩어졌다."""
    p, g = Piece(), random.Random(12)
    p.box((0, 0, .62), (1.7, .85, .1), WOOD, (0, .04, 0), .02)
    for s in (-1, 1):
        p.box((0, s * .42, .82), (1.7, .06, .32), WOOD, (0, .04, 0), .01), wheel(p, (.25, s * .52, .4), .4, "y", WOOD, 7, .04)
        p.tube([(-.85, s * .36, .66), (-1.75, s * .3, .5)], .04, WOOD, n=6)
    for k in range(12):
        x, y = -.62 + (k % 6) * .25, -.18 + (k // 6) * .36
        p.tube([(x, y, .66), (x + .02, y, 1.2 + .05 * (k % 3))], .085, PALE, n=7), loop(p, (x + .01, y, .95), .09, .015, ROPE, n=8, m=4)
    for k in range(10):
        a, d = g.uniform(0, TAU), g.uniform(.2, .7)
        q = Vector((.9 + math.cos(a) * d, -.95 + math.sin(a) * d * .5, .04))
        p.tube([q, q + Vector((g.uniform(-.2, .2), g.uniform(-.15, .15), .03)), q + Vector((g.uniform(-.35, .35), g.uniform(-.2, .2), 0))], .025, CHAR, n=4)
    p.save("os_lampcrate")


# ================================================================ 들판에 남은 다섯
def os_levychest():
    """징발군 길목 초소: 룬을 거두던 상. 칸 서른여섯에 뽑은 룬을 끼웠고 그 앞에 두 손을 넣어 고정하던 틀이 있다."""
    p = Piece()
    p.box((0, .3, .8), (2.4, .9, .12), PLATE, (0, 0, 0), .02)
    for x in (-1.05, 1.05):
        p.box((x, .3, .37), (.12, .8, .74), RUST, (0, 0, 0), .02)
    for k in range(36):
        x, y = -1.0 + (k % 12) * .182, .08 + (k // 12) * .22
        p.box((x, y, .87), (.13, .16, .03), DARK, (0, 0, 0), 0)
        if k % 5 not in (1, 3):
            p.box((x, y, .9), (.09, .12, .07), "levy_dead_glass", (0, 0, .1 * (k % 3)), .02)
    for x in (-.35, .35):
        ring(p, (x, -.4, .8), .13, .035, IRON, 12)
    p.box((0, -.4, .62), (1.2, .16, .12), WOOD, (0, 0, 0), .02)
    for x in (-.5, .5):
        p.box((x, -.4, .3), (.1, .14, .6), WOOD, (0, 0, 0), .02)
    p.save("os_levychest")


def os_saltrake():
    """소금 마른 못: 소금을 긁어 모으던 넉가래와 소금 무지 셋. 가장 큰 무지는 반쯤 퍼 간 채 비에 굳었다."""
    p = Piece()
    for x, y, r, h, d in ((-1.1, .2, .85, .8, 0), (.6, .5, 1.0, 1.0, .5), (1.7, -.3, .55, .45, 0)):
        heap(p, (x, y, 0), r, r * .9, h, "ash_white", int(x * 5) + 9, d)
    pole(p, (-.6, -1.2, .06), (.35, -.35, .75), .035, seed=3), p.box((-.68, -1.27, .12), (.9, .06, .24), WOOD, (.2, 0, -.72), .01)
    p.box((1.5, -1.0, .2), (.6, .4, .36), STRAW, (0, 0, .4), .05)
    p.save("os_saltrake")


def os_bigfire():
    """큰 화톳불: 관문이 살아 있을 때 밤마다 피우던 불의 자리. 사람 키 통나무를 세워 묶었고 반은 숯으로 섰다."""
    p, g = Piece(), random.Random(15)
    p.tube([(0, 0, 0), (0, 0, .12)], 1.7, STONE, n=20, taper=.97), heap(p, (0, 0, .1), 1.3, 1.3, .35, ASH, 4)
    for k in range(13):
        a = TAU * k / 13 + g.uniform(-.1, .1)
        h = g.uniform(1.5, 2.6) if k % 3 else g.uniform(.7, 1.2)
        q = 1 - h / 3.2
        p.tube([(math.cos(a) * 1.0, math.sin(a) * 1.0, .15), (math.cos(a) * q, math.sin(a) * q, h)], .13, CHAR, n=7, taper=.7)
    for k in range(5):
        a = TAU * k / 5 + .4
        p.tube([(math.cos(a) * .35, math.sin(a) * .35, .3), (math.cos(a) * .75, math.sin(a) * .75, .36)], .1, CHAR, n=6)
    p.save("os_bigfire")


def os_fallenlens():
    """무너진 망루 언덕: 망루에서 떨어진 멀리 보는 통. 겹통 셋이 빠져 줄지어 굴렀고 유리 하나는 성하다."""
    p = Piece()
    for x0, x1, r, m in ((-1.9, -.7, .42, ALLOY), (-.45, .55, .34, BRASS), (.8, 1.7, .26, ALLOY)):
        y = .1 * math.sin(x0 * 3)
        p.tube([(x0, y, r), (x1, y + .06, r)], r, m, n=14), ring(p, (x0, y, r), r, .05, IRON, 16, "x"), ring(p, (x1, y + .06, r), r, .05, IRON, 16, "x"), p.tube([(x1, y + .06, r), (x1 + .02, y + .06, r)], r * .86, DARK, n=14)
    p.tube([(-1.95, .08, .42), (-1.9, .08, .42)], .37, GLASS, n=14)
    for k in range(3):
        pole(p, (.2 + k * .5, .9, .06), (-.9 + k * .7, 1.3 - .2 * k, .1 + .1 * k), .06, seed=k + 5)
    stone(p, (1.9, .8, .25), (.9, .7, .55), 8, 20)
    p.save("os_fallenlens")


def os_rosterbed():
    """관문지기 숙사: 벽에 세운 접이 침상 여섯 단. 두 단만 내려져 있고 담요에는 관문의 번호가 찍혔다."""
    p = Piece()
    for x in (-1.6, 0, 1.6):
        p.box((x, .4, 1.2), (.12, .12, 2.4), WOOD, (0, 0, 0), .02)
    for c in range(2):
        for r in range(3):
            x, z = -.8 + c * 1.6, .45 + r * .75
            if (c, r) in ((0, 0), (1, 1)):
                p.box((x, 0, z), (1.45, .8, .07), WOOD, (0, 0, 0), .01), p.box((x, -.02, z + .08), (1.38, .74, .09), CLOTH, (0, 0, 0), .03), p.box((x - .5, -.02, z + .15), (.3, .5, .1), LINEN, (0, 0, .08), .04)
                for s in (-1, 1):
                    p.tube([(x + s * .7, -.38, z), (x + s * .7, .36, z + .5)], .012, ROPE, n=3)
            else:
                p.box((x, .3, z + .32), (1.45, .07, .62), WOOD, (0, 0, 0), .01)
                for k in range(3):
                    p.box((x - .3 + k * .3, .26, z + .32), (.05, .02, .3), DARK, (0, 0, 0), 0)
    p.save("os_rosterbed")


# ================================================================ 지하와 광산
def os_canary():
    """광부 야영지: 굴 속 숨을 재던 새장 걸이. 새장 넷은 비었고 하나에만 깃털이 남았다. 문마다 들어간 날을 적었다."""
    p, g = Piece(), random.Random(19)
    pole(p, (-1.3, 0, 0), (-1.3, 0, 2.1), .07, seed=1), pole(p, (1.3, 0, 0), (1.3, 0, 2.1), .07, seed=2), pole(p, (-1.5, 0, 2.05), (1.5, 0, 2.05), .06, seed=3)
    for k in range(5):
        x, z = -1.0 + k * .5, 1.15 + .2 * (k % 2)
        p.tube([(x, 0, 2.05), (x, 0, z + .5)], .012, ROPE, n=3)
        for j in range(8):
            a = TAU * j / 8
            p.tube([(x + math.cos(a) * .18, math.sin(a) * .18, z), (x + math.cos(a) * .18, math.sin(a) * .18, z + .34), (x, 0, z + .5)], .01, IRON, n=3)
        p.tube([(x, 0, z - .02), (x, 0, z + .02)], .2, WOOD, n=10), p.box((x, -.2, z - .1), (.2, .02, .12), PALE, (0, .08, 0), 0)
    for k in range(5):
        p.tube([(1.0 + g.uniform(-.1, .1), g.uniform(-.1, .1), 1.18), (1.0 + g.uniform(-.15, .15), g.uniform(-.12, .12), 1.22)], .02, "salt_red" if k % 2 else PALE, n=4, taper=.2)
    p.box((.4, -.6, .2), (.5, .4, .4), WOOD, (0, 0, .3), .02)
    p.save("os_canary")


def os_sealprops():
    """봉인된 균열 앞: 다가오지 말라고 안쪽을 향해 박은 갱목 창. 끝이 모두 틈을 보고 있고 셋은 안에서 밀려 부러졌다."""
    p = Piece()
    for k in range(9):
        x = -1.8 + k * .45
        b = k in (3, 4, 6)
        e = Vector((x * .92, .55, .85)) if b else Vector((x * .9, 1.15, 1.75))
        p.tube([(x, -.5, 0), e], .1, WOOD, n=7), p.tube([e, e + (e - Vector((x, -.5, 0))).normalized() * (.12 if b else .35)], .095, CHAR if not b else "wood_cut", n=7, taper=.6 if b else .1)
    p.tube([(-2.0, -.1, .42), (2.0, -.1, .42)], .08, WOOD, n=7), p.tube([(-1.6, 1.25, .08), (-.4, 1.45, .1)], .09, WOOD, n=7)
    for x in (-1.2, .2, 1.4):
        loop(p, (x, -.1, .42), .13, .03, ROPE)
    p.box((0, -.75, .55), (.95, .05, .5), WOOD, (-.2, 0, .04), .01), p.box((0, -.79, .56), (.7, .02, .08), "salt_red", (-.2, .3, .04), 0), p.box((0, -.79, .56), (.7, .02, .08), "salt_red", (-.2, -.3, .04), 0)
    p.save("os_sealprops")


def os_counterweight():
    """수직갱 입구: 승강 바구니를 띄우던 맞추. 쇠 상자에 돌을 채웠고 줄이 끊긴 채 턱에 비스듬히 걸렸다."""
    p, g = Piece(), random.Random(21)
    p.box((0, .1, .95), (1.3, 1.0, 1.3), RUST, (.08, .2, .1), .03), p.box((0, .1, .95), (1.38, 1.08, .12), IRON, (.08, .2, .1), .01), p.box((.02, .1, 1.52), (1.05, .8, .16), DARK, (.08, .2, .1), 0)
    for k in range(9):
        stone(p, (-.35 + (k % 3) * .36 + .12, -.15 + (k // 3) * .27, 1.6 + g.uniform(-.03, .1)), (.36, .3, .3), k, g.uniform(0, 300))
    p.tube([(-.4, .1, 1.9), (0.1, .1, 2.25), (.6, .1, 1.7)], .05, IRON, n=6)
    p.tube([(.1, .1, 2.25), (.3, -.1, 2.5), (.7, -.4, 1.8), (1.1, -.6, .6), (1.4, -.4, .08), (1.9, -.8, .05), (1.5, -1.1, .05)], .04, ROPE, n=5)
    for x in (-.7, .8):
        p.box((x, .1, .15), (.3, 1.5, .3), WOOD, (0, 0, .05), .02)
    p.save("os_counterweight")


def os_basketfloor():
    """승강 바구니 바닥: 내린 사람이 등패를 뒤집어 걸던 판. 뒤집힌 패가 스물, 도로 돌려놓은 패는 넷이다."""
    p = Piece()
    p.box((0, .15, 1.35), (1.9, .1, 1.5), WOOD, (-.07, 0, 0), .02)
    for x in (-.85, .85):
        pole(p, (x, .25, 0), (x, .2, 2.2), .06, seed=int(x * 4) + 9)
    for k in range(24):
        x, z = -.75 + (k % 6) * .3, .85 + (k // 6) * .33
        up = k in (2, 7, 9, 16)
        p.tube([(x, .1, z + .14), (x, .04, z + .15)], .012, IRON, n=4), p.tube([(x, .055, z), (x, .035, z)], .1, BRASS if up else "char_stalk", n=10)
    p.tube([(-1.25, -.4, 0), (-1.25, -.4, .5)], .2, WOOD, n=10, taper=1.1), p.tube([(1.2, -.3, .02), (1.2, -.3, .3)], .11, "levy_dead_glass", n=8), p.tube([(1.2, -.3, .3), (1.2, -.3, .36)], .15, IRON, n=8)
    p.save("os_basketfloor")


def os_apprentice():
    """공방장 방 앞: 제자들이 기다리던 걸상과 접수 고리. 걸상 다섯에 고친 물건을 하나씩 안겨 놓고 갔다."""
    p = Piece()
    for k in range(5):
        x = -1.6 + k * .8
        p.tube([(x, .1, .42), (x, .1, .5)], .25, PLATE, n=12), p.tube([(x, .1, 0), (x, .1, .42)], .07, IRON, n=7), p.tube([(x, .1, 0), (x, .1, .05)], .2, IRON, n=10)
        if k == 0:
            wheel(p, (x, .1, .72), .2, "y", BRASS, 6, .025)
        elif k == 1:
            jar(p, (x, .1, .5), .14, .34, BRASS)
        elif k == 2:
            p.box((x, .1, .62), (.3, .24, .22), ALLOY, (0, 0, .3), .03), p.tube([(x, .1, .72), (x, .1, .86)], .05, BRASS, n=7)
        elif k == 3:
            p.tube([(x - .15, .1, .54), (x + .17, .1, .78)], .05, ALLOY, n=7), p.box((x + .2, .1, .8), (.1, .1, .16), IRON, (0, .6, 0), .01)
        else:
            p.box((x, .1, .52), (.26, .2, .03), PALE, (0, 0, .2), 0)
    p.save("os_apprentice")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("os_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
