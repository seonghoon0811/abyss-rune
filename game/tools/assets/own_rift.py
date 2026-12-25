"""작은 심연 두 곳의 빈 구역마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」, 시트 06 「제 물건 없음」 스물여섯 곳).

속삭이는 균열: 그림자가 늦고 목소리가 남는 곳. 조사대가 그것을 재고 막고 되짚은 흔적이다.
결정 균열: 소리를 담고 자라는 결정. 자란 모양과, 소리를 재고 달래던 이들의 흔적이다.
앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_rift.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import ring  # noqa: E402
from field_kit import CLOTH, IRON, PALE, Piece, ROPE, Vector, WOOD, heap, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from own_abbey import CLAY, LINEN, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, GROOVE, RUST  # noqa: E402
from rift_kit import R, T, rock, shard, slab  # noqa: E402

import bmesh  # noqa: E402  (bpy 뒤에)
from mathutils import Matrix  # noqa: E402

TAU = math.tau
ROCK, OLD, TEAL, VIO, CHALK, SKIN = "rift_rock", "mono_stone", "crystal_teal", "crystal_violet", "chalk_line", "ash_body"


def roll(p, c, yaw, mat=CLOTH):
    """말아 둔 잠자리."""
    x, y, z = c
    d = Vector((math.cos(yaw), math.sin(yaw), 0)) * .34
    p.tube([Vector((x, y, z + .15)) - d, Vector((x, y, z + .15)) + d], .15, mat, n=10)
    for s in (-.5, .5):
        q = Vector((x, y, z + .15)) + d * s
        p.tube([q - d * .05, q + d * .05], .165, ROPE, n=10)


def lamp(p, c, lit=False):
    x, y, z = c
    p.tube([(x, y, z), (x, y, z + .06)], .11, IRON, n=8), p.tube([(x, y, z + .06), (x, y, z + .27)], .075, "ember_heart" if lit else "levy_dead_glass", n=8), p.tube([(x, y, z + .27), (x, y, z + .33)], .11, IRON, n=8, taper=.6), ring(p, (x, y, z + .39), .07, .012, IRON, 9)


# ================================================================ 속삭이는 균열
def or_lateshadow():
    """그림자가 멈춘 문턱: 문틀은 바로 섰는데 바닥에 탄 그림자는 다른 쪽으로 누웠다. 사람 그림자 하나가 문 앞에 남았다."""
    p = Piece()
    for x in (-.95, .95):
        stone(p, (x, .3, 1.35), (.5, .55, 2.9), 1 + int(x * 2), 0, .06, OLD)
    stone(p, (0, .3, 2.95), (2.7, .65, .5), 4, 2, .06, OLD)
    def shade(pts, z=.03):
        vs = [p.bm.verts.new((x, y, z)) for x, y in pts]
        p.bm.faces.new(vs).material_index = p._m(DARK)
    shade([(-1.2, .1), (-.75, .1), (-2.1, -2.3), (-2.55, -2.2)]), shade([(.75, .1), (1.2, .1), (-.1, -2.4), (-.55, -2.4)]), shade([(-2.75, -2.1), (.1, -2.35), (.0, -2.75), (-2.9, -2.5)])
    shade([(.35, -.3), (.65, -.45), (.75, -1.1), (1.0, -1.5), (.95, -1.9), (.62, -1.95), (.55, -1.55), (.25, -1.15)], .034)
    p.save("or_lateshadow")


def or_firstfire():
    """첫 불자리: 불을 둘러 앉아 밤을 새우던 자리. 잠자리 일곱을 말아 놓았는데 하나만 펴진 채다."""
    p, g = Piece(), random.Random(2)
    for k in range(9):
        a = TAU * k / 9
        stone(p, (math.cos(a) * .5, math.sin(a) * .5, .1), (.26, .2, .2), k, math.degrees(a), mat=ROCK)
    heap(p, (0, 0, 0), .42, .42, .1, "ash_pile", 2, nu=10, nv=3)
    for k in range(4):
        a = k * 1.4
        p.tube([(math.cos(a) * .35, math.sin(a) * .35, .08), (-math.cos(a) * .15, -math.sin(a) * .15, .2)], .045, "bark_char", n=6)
    for k in range(7):
        a = TAU * k / 7 + .5
        x, y = math.cos(a) * 1.55, math.sin(a) * 1.35
        if k == 4:
            p.sheet(lambda u, v, x=x, y=y: Vector((x + (u - .5) * 1.5, y - .15 + (v - .5) * .65, .05 + .05 * math.sin(u * 9) * math.sin(v * 5))), 10, 5, "levy_cloth"), p.box((x - .62, y - .15, .12), (.3, .42, .14), LINEN, (0, 0, .1), .05)
        else:
            roll(p, (x, y, 0), a + 1.57, ("levy_cloth", "hide", CLOTH)[k % 3])
    lamp(p, (.8, -.75, 0)), p.tube([(-.85, .5, 0), (-.8, .45, 1.1)], .025, IRON, n=5)
    p.save("or_firstfire")


def or_plugs():
    """속삭이는 회랑: 소리가 새는 구멍을 헝겊으로 틀어막은 바위 켜. 셋은 다시 뽑혀 바닥에 떨어졌다."""
    p, g = Piece(), random.Random(3)
    slab(p, (0, .2, 0), 4.0, 2.9, .8, .5, 0, 31, .3, jag=.35)
    for i in range(11):
        x, z = -1.45 + (i % 6) * .56 + g.uniform(-.1, .1), .55 + (i // 6) * .8 + g.uniform(-.12, .12)
        y = -.33 - .02 * z
        p.tube([(x, y + .1, z), (x, y - .06, z)], .16, DARK, n=10), ring(p, (x, y - .05, z), .17, .035, ROCK, 11)
        if i in (2, 5, 9):
            continue
        p.tube([(x, y, z), (x, y - .16, z), (x + .02, y - .24, z - .06)], .13, (CLOTH, LINEN, "salt_red")[i % 3], n=8, taper=.8)
    for x in (-.6, .9, 1.4):
        p.box((x, -1.0, .07), (.3, .24, .13), LINEN, (.1, .2, x), .05)
    p.save("or_plugs")


def or_threeways():
    """길이 셋인 마당: 세 길로 풀어 놓은 줄 기둥. 줄마다 매듭 수가 다르고 한 줄은 팽팽히 당겨진 채 끊겼다."""
    p = Piece()
    stone(p, (0, 0, .3), (1.0, .9, .7), 5, 15, mat=OLD), pole(p, (0, 0, .4), (0, 0, 2.7), .1, seed=2)
    for i, a in enumerate((-2.5, -1.2, -.35)):
        d = Vector((math.cos(a), math.sin(a), 0))
        z = 2.3 - i * .35
        for k in range(3):
            q = 1.62
            ring(p, (0, 0, z + k * .05), .125, .022, ROPE, 10, "z")
        e = [Vector((0, 0, z)) + d * .12, Vector((0, 0, z * .55)) + d * 1.1, Vector((0, 0, .12)) + d * 1.9] if i != 1 else [Vector((0, 0, z)) + d * .12, Vector((0, 0, z - .1)) + d * .8, Vector((0, 0, z - .3)) + d * 1.25]
        p.tube(e, .025, ROPE, n=5)
        for k in range(i + 2):
            q = e[0].lerp(e[1], .3 + k * .17)
            p.box(q, (.09, .09, .09), ROPE, (.6, .6, a), .02)
        if i != 1:
            p.tube([e[2] + Vector((0, 0, -.2)), e[2] + Vector((0, 0, .35))], .04, IRON, n=5)
        p.box(Vector((0, 0, z + .12)) + d * .3, (.5, .04, .18), PALE, (0, 0, a), .01)
    p.save("or_threeways")


def or_turnmarks():
    """돌아가의 벽: 되돌아온 사람마다 손바닥을 찍은 돌판. 화살은 모두 온 쪽을 가리키고 맨 아래 손만 앞을 본다."""
    p, g = Piece(), random.Random(5)
    stone(p, (-.1, .3, 1.3), (3.4, .5, 2.7), 7, 0, .05, OLD, (-5, 0))
    def hand(x, z, s, a):
        y = .04 - (z - 1.3) * .087
        p.box((x, y, z), (.17 * s, .02, .19 * s), CHALK, (0, a, 0), 0)
        for k in range(4):
            t = a + (k - 1.5) * .16
            p.box((x + math.sin(t) * .19 * s + (k - 1.5) * .035 * s, y, z + math.cos(t) * .19 * s), (.032 * s, .02, .16 * s), CHALK, (0, t, 0), 0)
        p.box((x + math.cos(a) * .12 * s, y, z + .02 * s), (.12 * s, .02, .035 * s), CHALK, (0, a - .5, 0), 0)
    for i in range(13):
        hand(-1.4 + (i % 7) * .46 + g.uniform(-.06, .06), 2.15 - (i // 7) * .55 + g.uniform(-.08, .08), g.uniform(.9, 1.15), g.uniform(-.3, .3))
    hand(.55, .65, 1.2, 3.0)
    for x, z in ((-1.0, 1.0), (-.1, 1.05), (.95, 1.0)):
        y = .04 - (z - 1.3) * .087
        p.box((x, y, z), (.5, .02, .05), GROOVE, (0, 0, 0), 0)
        for s in (-1, 1):
            p.box((x - .18, y, z + s * .06), (.2, .02, .045), GROOVE, (0, s * -.6, 0), 0)
    p.save("or_turnmarks")


def or_moored():
    """떠 있는 땅 넷: 떠오르는 땅덩이를 쇠사슬로 매어 둔 자리. 덩이는 사람 키 위에 멈췄고 사슬이 팽팽하다."""
    p = Piece()
    rock(p, T((0, .1, 2.6)) @ R(10), (1.35, 1.0, .55), 21), rock(p, T((.1, .1, 2.05)) @ R(30), (.75, .6, .5), 22)
    p.box((-.2, .05, 3.18), (1.7, 1.2, .1), OLD, (.03, .05, .2), .03), p.tube([(.5, .3, 3.2), (.5, .3, 3.9)], .13, OLD, n=8)
    for k in range(4):
        a = TAU * k / 4 + .6
        b = Vector((math.cos(a) * 1.75, math.sin(a) * 1.45, .12))
        chain(p, b, Vector((math.cos(a) * .85, math.sin(a) * .65, 2.4)), .11, .032), stone(p, b, (.55, .5, .35), 23 + k, k * 40, mat=OLD), ring(p, b + Vector((0, 0, .22)), .12, .035, IRON, 9)
    for k in range(5):
        rock(p, T((-.5 + k * .3, -.1 + .15 * (k % 2), 1.1 - k * .1)) @ R(k * 50), (.12, .1, .09), 30 + k)
    p.save("or_moored")


def or_drynotes():
    """조사대의 야영: 젖은 기록을 줄에 널어 말리던 자리. 글자가 번진 종이 열 장과 눌러 둔 돌, 접는 상."""
    p, g = Piece(), random.Random(7)
    for x in (-1.6, 1.6):
        pole(p, (x, .3, 0), (x * 1.02, .3, 1.9), .05, seed=int(x + 4)), p.tube([(x * 1.02, .3, 1.8), (x * 1.5, .6, .05)], .018, ROPE, n=4)
    for y, z in ((.3, 1.8), (.3, 1.2)):
        p.tube([(-1.6, y, z), (0, y, z - .12), (1.6, y, z)], .016, ROPE, n=4)
        for k in range(5):
            x = -1.2 + k * .6
            q = z - .12 * (1 - (x / 1.6) ** 2)
            p.sheet(lambda u, v, x=x, q=q, k=k: Vector((x + (u - .5) * .36, .28 - .05 * math.sin(v * 3 + k), q - v * .46)), 4, 5, PALE)
            for j in range(4):
                p.box((x - .03 * (j % 2), .22, q - .1 - j * .09), (.24 - .05 * (j % 2), .012, .018), GROOVE, (0, 0, 0), 0)
    p.box((0, -.75, .55), (1.3, .7, .06), WOOD, (0, 0, .1), .01)
    for s in (-1, 1):
        p.tube([(s * .5, -1.05, 0), (s * .35, -.45, .54)], .03, WOOD, n=5), p.tube([(s * .5, -.45, 0), (s * .35, -1.05, .54)], .03, WOOD, n=5)
    p.box((-.2, -.75, .6), (.5, .36, .05), PALE, (0, 0, .25), .005), lamp(p, (.4, -.7, .58)), stone(p, (-.25, -.75, .66), (.14, .12, .1), 8)
    p.save("or_drynotes")


def or_descent():
    """틈 아래 바위 턱: 바위에 박은 쇠못과 말아 올린 줄사다리. 내려온 사람 수만큼 못 옆에 금을 그었다."""
    p = Piece()
    stone(p, (0, .4, 1.4), (2.3, 1.1, 2.9), 9, 5, .16, ROCK)
    for i, (x, z) in enumerate(((-.6, 2.3), (.55, 2.35), (0, 1.5), (-.65, .9), (.6, 1.0))):
        p.tube([(x, .0, z), (x, -.42, z + .05)], .045, IRON, n=5), ring(p, (x, -.4, z - .06), .1, .025, IRON, 9, "x")
    for s in (-.6, .55):
        p.tube([(s, -.4, 2.28), (s * .5, -.52, 1.4), (s * .55, -.6, .5)], .026, ROPE, n=5)
    for k in range(5):
        p.tube([(-.36, -.5 - k * .02, 1.75 - k * .28), (.34, -.5 - k * .02, 1.77 - k * .28)], .035, WOOD, n=6)
    ring(p, (.0, -.95, .12), .42, .07, ROPE, 18, "z"), ring(p, (.05, -.93, .24), .38, .07, ROPE, 18, "z")
    for k in range(9):
        p.box((.85 + (k % 5) * .07, -.13, 1.75 - (k // 5) * .25), (.02, .06, .17), CHALK, (0, .1, 0), 0)
    p.save("or_descent")


def or_voicejars():
    """목소리를 모으는 자: 목소리를 담아 천으로 봉한 항아리 원. 한가운데 앉던 자리가 있고 하나가 깨져 열렸다."""
    p = Piece()
    for k in range(9):
        a = TAU * k / 9 + math.pi / 2
        x, y = math.cos(a) * 1.5, math.sin(a) * 1.25
        r = .24 + .07 * (k % 3)
        if k == 5:
            p.sheet(lambda u, v, x=x, y=y: Vector((x + math.cos(u * TAU * .75) * .26, y - .3 + v * .5, .24 + math.sin(u * TAU * .75) * .24)), 10, 4, CLAY)
            for j in range(4):
                p.box((x + .3 - j * .16, y - .35 - .08 * (j % 2), .05), (.16, .12, .04), CLAY, (.3, .2, j), .01)
            continue
        jar(p, (x, y, 0), r, r * 2.5), p.tube([(x, y, r * 2.42), (x, y, r * 2.6)], r * .66, LINEN, n=10, taper=.7), ring(p, (x, y, r * 2.38), r * .62, .018, ROPE, 11, "z"), p.box((x, y - r * .97, r * 1.2), (r * .7, .03, r * .5), PALE, (0, 0, 0), .004)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .5 * v, math.sin(u * TAU) * .42 * v, .05 + .04 * math.sin(u * 20) * v)), 14, 3, "levy_cloth")
    p.save("or_voicejars")


def or_leanrow():
    """그림자 먼저 가는 길: 그림자가 앞서는 만큼을 재던 막대 줄. 갈수록 짧아지고 바닥에 그은 그림자는 갈수록 길다."""
    p = Piece()
    for k in range(7):
        x, h = -2.0 + k * .67, 2.2 - k * .2
        pole(p, (x, .5, -.1), (x + .02 * k, .5, h), .045, seed=k), p.box((x, .48, h - .15), (.12, .1, .05), "salt_red", (0, 0, 0), .005)
        ln = .7 + k * .28
        p.box((x - .04 * k, .45 - ln / 2, .03), (.11, ln, .02), DARK, (0, 0, .03 * k), 0), p.box((x - .07 * k, .45 - ln, .035), (.3, .045, .025), CHALK, (0, 0, .03 * k), 0)
    p.save("or_leanrow")


def or_thread():
    """되짚는 회랑: 제 발로 되짚어 온 길을 실로 감아 남긴 못 판. 실이 같은 못 둘 사이를 수십 번 오갔다."""
    p, g = Piece(), random.Random(11)
    p.box((0, .15, 1.15), (2.8, .16, 2.0), WOOD, (-.12, 0, 0), .02)
    for x in (-1.2, 1.2):
        pole(p, (x, .9, 0), (x, .28, 1.9), .06, seed=int(x + 3)), p.box((x, .12, .12), (.16, .3, .24), WOOD, (0, 0, 0), .02)
    N = [(-1.1, .5), (-.7, 1.5), (-.2, .8), (.1, 1.8), (.45, .65), (.8, 1.45), (1.15, .85)]
    P = lambda i, d=0: Vector((N[i][0] + d, .04 + (N[i][1] - 1.15) * .12 - .1, N[i][1] + d * .5))
    for i in range(7):
        p.tube([P(i) + Vector((0, .12, 0)), P(i) + Vector((0, -.05, 0))], .03, IRON, n=6)
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6)):
        p.tube([P(a), P(b)], .014, "salt_red", n=4)
    for k in range(16):
        p.tube([P(2, g.uniform(-.05, .05)), P(5, g.uniform(-.05, .05))], .013, "salt_red", n=4)
    p.tube([P(6), P(6) + Vector((.1, -.3, -.6)), (1.4, -.7, .05), (1.0, -.95, .04)], .014, "salt_red", n=4), p.tube([(.8, -1.0, .1), (1.0, -.95, .1)], .1, "salt_red", n=9)
    p.save("or_thread")


def or_gathering():
    """심장 앞마당: 바닥의 켜가 한 점으로 끌려가 솟은 자리. 바위 힘줄 여덟이 안으로 말리고 끝이 붉게 죽었다."""
    p = Piece()
    for k in range(9):
        a = TAU * k / 9
        r = 1.75 if k % 2 else 1.35
        slab(p, (math.cos(a) * r, math.sin(a) * r * .9, 0), 1.35, 1.5 if k % 2 else 2.5, .4, 1.3, math.degrees(a) + 90, 60 + k, .62, jag=.3, nu=8, nv=9)
    rock(p, T((0, 0, .3)), (.8, .75, .7), 41), shard(p, (0, 0, .9), 1.5, .17, 4, 0, VIO, seed=3), shard(p, (.15, -.1, .8), .9, .12, 18, 60, VIO, seed=4)
    p.save("or_gathering")


def or_lastlight():
    """빛이 남은 바위 틈: 꺼뜨리지 않은 등 하나. 바람을 막는 돌을 둘러쌓고 심지와 기름을 곁에 재어 두었다."""
    p = Piece()
    for k in range(9):
        a = math.pi * k / 8 + .0
        for r in range(3 - (k in (0, 8))):
            stone(p, (math.cos(a) * 1.05, .1 + math.sin(a) * .85, .18 + r * .3), (.46, .36, .32), k * 4 + r, math.degrees(a) + 90, mat=ROCK)
    stone(p, (0, .15, .2), (.7, .6, .45), 60, 0, .05, OLD), lamp(p, (0, .1, .42), True)
    for i in range(4):
        jar(p, (-1.5 + i * .3, -.6 + .12 * (i % 2), 0), .12, .3, lid=LINEN if i < 3 else None)
    for i in range(6):
        p.tube([(.7 + i * .06, -.75, .03 + .03 * (i % 2)), (.75 + i * .06, -.4, .03 + .03 * (i % 2))], .016, PALE, n=4)
    p.sheet(lambda u, v: Vector((-.1 + (u - .5) * 1.5, -.9 + (v - .5) * .6, .04 + .04 * math.sin(u * 8))), 10, 4, "levy_cloth")
    p.save("or_lastlight")


def or_heartshell():
    """균열의 심장: 심장이 빠져나간 껍질. 갈비처럼 벌어진 켜 일곱이 빈속을 감싸고 안벽이 자줏빛으로 식었다."""
    p = Piece()
    for s in (-1, 1):
        for k in range(3):
            slab(p, (s * 1.45, -.75 + k * .85, 0), 1.0, 2.9 - .3 * abs(k - 1), .42, 1.25, 90 * s + (k - 1) * 12 * s, 80 + k + 5 * s, .6, jag=.3, nu=8, nv=10)
    slab(p, (0, 1.6, 0), 2.6, 2.5, .5, -1.1, 0, 97, .5, jag=.4, nu=12, nv=10)
    p.sheet(lambda u, v: Vector((math.cos(math.pi * (u * 1.2 - .1)) * 1.35, .1 + (v - .5) * 1.9, .15 + (1 - math.sin(math.pi * (u * .9 + .05))) * 1.0)), 14, 6, ROCK)
    for k in range(5):
        shard(p, (-.7 + k * .35, .2 + .3 * (k % 2), .15), .45 + .2 * (k % 3), .1, (k - 2) * 10, k * 40, VIO, seed=k)
    p.save("or_heartshell")


# ================================================================ 결정 균열
def or_echoplates():
    """소리가 늦는 어귀: 소리가 돌아오는 때를 재던 돌판 둘. 망치를 매단 틀이 있고 판에 센 금이 층층이다."""
    p = Piece()
    for s in (-1, 1):
        stone(p, (s * 1.7, .3, 1.2), (.32, 1.5, 2.6), 3 + s, 0, .05, OLD, (0, s * 4))
    pole(p, (-.55, .3, 0), (0, .3, 2.3), .06, seed=1), pole(p, (.55, .3, 0), (0, .3, 2.3), .06, seed=2)
    p.tube([(0, .3, 2.2), (.25, .3, 1.25)], .02, ROPE, n=4), p.tube([(.05, .3, 1.15), (.5, .3, 1.3)], .1, IRON, n=8)
    for s in (-1, 1):
        for k in range(8):
            p.box((s * 1.53, -.2 + (k % 4) * .16, 1.7 - (k // 4) * .35), (.03, .03, .2), CHALK, (0, 0, 0), 0)
    p.box((0, -.75, .2), (.7, .5, .4), WOOD, (0, 0, .2), .03), p.box((0, -.78, .42), (.45, .32, .03), PALE, (0, 0, .3), .005)
    p.save("or_echoplates")


def or_tuning():
    """첫 울리는 결정: 한 뿌리에서 두 갈래로 곧게 자란 결정. 사이를 가죽끈으로 묶어 울림을 재웠다."""
    p = Piece()
    rock(p, T((0, .1, .15)), (1.0, .8, .45), 5)
    for s in (-1, 1):
        shard(p, (s * .38, .1, .3), 3.2 - .25 * (s > 0), .3, 0, 20 * s, TEAL, seed=s + 5, flat=.8), shard(p, (s * .95, -.1, .1), 1.0, .17, 14, -90 * s, TEAL, seed=s + 9)
    for k in range(4):
        z = 1.3 + k * .13
        p.tube([(math.cos(t) * .72, .1 + math.sin(t) * .32, z + .03 * math.sin(t * 2)) for t in (TAU * i / 14 for i in range(15))], .035, "hide", n=5)
    p.tube([(.1, -.25, 1.4), (.2, -.45, .8), (.35, -.6, .1)], .03, "hide", n=4)
    p.save("or_tuning")


def or_lampman():
    """등을 든 사람: 등을 든 채 결정에 갇힌 사람. 허리까지 자라 오른 결정이 팔은 덮지 못했고 등은 아직 켜져 있다."""
    p = Piece()
    p.tube([(-.13, 0, 0), (-.12, 0, .85)], .12, "levy_cloth", n=8), p.tube([(.13, 0, 0), (.12, 0, .85)], .12, "levy_cloth", n=8), p.tube([(0, 0, .82), (0, .02, 1.15), (0, -.02, 1.5)], .23, "levy_cloth", n=10, taper=.95), p.tube([(0, -.02, 1.48), (0, -.03, 1.62)], .085, SKIN, n=8)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * math.sin(v * math.pi) * .125, -.05 + math.sin(u * TAU) * math.sin(v * math.pi) * .15, 1.76 - math.cos(v * math.pi) * .17)), 12, 7, SKIN), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * math.sin(v * 1.9) * .16, .0 + math.sin(u * TAU) * math.sin(v * 1.9) * .18, 1.8 + math.cos(v * 1.9) * .16)), 12, 5, "levy_cloth")
    p.tube([(.23, -.02, 1.42), (.42, -.2, 1.25), (.5, -.5, 1.5)], .075, "levy_cloth", n=7, taper=.8), p.tube([(.5, -.5, 1.5), (.52, -.56, 1.55)], .055, SKIN, n=6), p.tube([(-.23, -.02, 1.42), (-.36, .02, 1.15), (-.34, -.08, .85)], .075, "levy_cloth", n=7, taper=.8)
    lamp(p, (.52, -.6, 1.16), True)
    for k in range(13):
        a = TAU * k / 13
        d = .42 + .12 * (k % 2)
        shard(p, (math.cos(a) * d, .05 + math.sin(a) * d * .9, -.05), .75 + .35 * (k % 3), .15, 10, math.degrees(a) + 90, TEAL, seed=k)
    p.save("or_lampman")


def or_curtain():
    """붉게 우는 굴: 천장에서 흘러 굳은 붉은 결정 발. 가닥 끝마다 방울이 맺혀 바닥에 붉은 접시를 지었다."""
    p, g = Piece(), random.Random(18)
    for s in (-1, 1):
        rock(p, T((s * 1.9, .4, 1.4)) @ R(s * 8), (.4, .55, 1.6), 50 + s)
    rock(p, T((0, .4, 3.05)), (2.1, .5, .35), 53)
    for k in range(15):
        x, z = -1.5 + k * .215, .5 + 1.1 * abs(math.sin(k * 1.7)) + g.uniform(-.1, .1)
        y = .25 + g.uniform(-.18, .1)
        p.tube([(x, y, 2.95), (x + .02, y, (2.95 + z) / 2), (x, y, z)], .085, "salt_red", n=6, taper=.35), p.sheet(lambda u, v, x=x, y=y, z=z: Vector((x + math.cos(u * TAU) * math.sin(v * math.pi) * .055, y + math.sin(u * TAU) * math.sin(v * math.pi) * .055, z - math.cos(v * math.pi) * .08)), 7, 5, "salt_red")
        if k % 3 == 0:
            p.tube([(x, y, 0), (x, y, .14)], .26, "salt_red", n=10, taper=.5)
    p.save("or_curtain")


def or_wordsheets():
    """말들의 회랑: 말소리가 얼어 새겨진 결정 판. 얇은 판 다섯이 책장처럼 서 있고 판마다 줄이 다르다."""
    p, g = Piece(), random.Random(19)
    rock(p, T((0, .1, .05)), (1.9, .8, .3), 60)
    for i in range(5):
        x, h, a = -1.4 + i * .7, 2.4 - .3 * abs(i - 2) + .15 * (i % 2), .1 * (i - 2)
        p.box((x, .1 + .12 * (i % 2), h / 2 + .1), (.58, .09, h), "hm_glass", (-.04, .05 * (i - 2), a), .03)
        for r in range(int(h / .22) - 2):
            for k in range(4):
                if g.random() < .82:
                    p.box((x - .19 + k * .12, .04 + .12 * (i % 2) - .02, .5 + r * .22), (.07, .02, g.uniform(.05, .13)), GROOVE, (-.04, g.choice((0, .8, -.8)), a), 0)
    p.box((1.9, -.6, .06), (.55, .9, .08), "hm_glass", (.05, .08, .6), .02)
    p.save("or_wordsheets")


def or_clutch():
    """결정 알 둥지: 부서진 연장과 갈비를 엮은 둥지. 반투명한 알 여섯이 결정 이 사이에 박혀 있다."""
    p, g = Piece(), random.Random(20)
    for k in range(34):
        a = TAU * k / 34 * 2
        r = 1.35 + .18 * (k % 3)
        b = a + g.uniform(.5, .9)
        p.tube([(math.cos(a) * r, math.sin(a) * r * .85, .1 + .12 * (k % 4)), (math.cos((a + b) / 2) * (r + .12), math.sin((a + b) / 2) * (r + .1) * .85, .25 + .12 * (k % 4)), (math.cos(b) * r, math.sin(b) * r * .85, .15 + .12 * (k % 4))], .05, (WOOD, "bone", RUST)[k % 3], n=5, taper=.7)
    for k in range(6):
        a = TAU * k / 6
        d = .62 if k else 0
        c = (math.cos(a) * d, math.sin(a) * d * .85, .38)
        p.sheet(lambda u, v, c=c, k=k: Vector((c[0] + math.cos(u * TAU) * math.sin(v * math.pi) * .27, c[1] + math.sin(u * TAU) * math.sin(v * math.pi) * .27, c[2] - math.cos(v * math.pi) * .38 * (1 + .1 * (k % 2)))), 12, 8, "hm_glass")
    for k in range(9):
        a = TAU * k / 9 + .2
        shard(p, (math.cos(a) * 1.05, math.sin(a) * .9, .05), .6 + .2 * (k % 2), .1, 16, math.degrees(a) - 90, TEAL, seed=k + 30)
    p.save("or_clutch")


def or_impact():
    """결정 틈 바닥: 위에서 떨어져 거꾸로 박힌 큰 결정. 바닥 돌이 둘레로 들려 일어섰다."""
    p = Piece()
    k0 = T((0, 0, 3.0)) @ R(172, "X")
    p2 = k0.to_translation()
    shard(p, (p2.x, p2.y - .1, 3.1), 3.1, .62, 170, 12, TEAL, seed=8), shard(p, (.7, .3, 2.0), 2.0, .28, 160, 60, TEAL, seed=9)
    for i in range(10):
        a = TAU * i / 10
        c = (math.cos(a) * 1.25, math.sin(a) * 1.1, .15)
        p.box(c, (.75, .55, .2), ROCK, (-.55 * math.sin(a) * -1, -.55 * math.cos(a) * -1 * -1, a * .3), .05)
    for i in range(7):
        a = TAU * i / 7 + .4
        shard(p, (math.cos(a) * 1.8, math.sin(a) * 1.5, .06), .4, .09, 80, math.degrees(a), TEAL, seed=i + 50)
    p.save("or_impact")


def or_bowls():
    """떨어지는 울림: 물방울 소리를 차례로 받던 결정 접시 다섯 층. 위 접시가 넘쳐 아래로 이어진다."""
    p = Piece()
    rock(p, T((.5, .7, .9)) @ R(10), (1.6, .6, 1.2), 70)
    for i in range(5):
        x, y, z, r = 1.2 - i * .62, .35 - i * .2, 1.95 - i * .4, .42 + i * .07
        p.sheet(lambda u, v, x=x, y=y, z=z, r=r: Vector((x + math.cos(u * TAU) * r * math.sin(.3 + v * 1.27), y + math.sin(u * TAU) * r * math.sin(.3 + v * 1.27), z - r * .55 * math.cos(.3 + v * 1.27))), 16, 5, "hm_glass"), p.sheet(lambda u, v, x=x, y=y, z=z, r=r: Vector((x + math.cos(u * TAU) * r * .9 * v, y + math.sin(u * TAU) * r * .9 * v, z - .07)), 14, 2, "kp_water")
        shard(p, (x, y, 0), max(.3, z - r * .5), .12, 0, i * 30, TEAL, seed=i + 60)
    p.save("or_bowls")


def or_muffled():
    """침묵의 방: 천으로 칭칭 감아 울지 못하게 한 결정 기둥 셋. 감은 천이 닳은 데마다 결정이 비집고 나왔다."""
    p = Piece()
    for i, (x, y, h) in enumerate(((-1.15, .1, 2.3), (.1, .4, 3.0), (1.25, -.05, 1.9))):
        shard(p, (x, y, 0), h, .36, 2 * (i - 1), i * 50, TEAL, seed=i + 70)
        n = int(h * .7 / .2)
        for k in range(n):
            z = .25 + k * .2
            r = .43 - .05 * k / n
            p.tube([(x + math.cos(t) * r, y + math.sin(t) * r, z + .05 * math.sin(t + k) + .1 * t / TAU) for t in (TAU * j / 12 for j in range(13))], .085, (LINEN, "levy_cloth", CLOTH)[(k + i) % 3], n=6)
        ring(p, (x, y, h * .45), .5, .025, ROPE, 14, "z"), shard(p, (x + .3, y - .25, h * .4), .4, .08, 60, 30 + i * 70, TEAL, seed=i + 80)
    p.sheet(lambda u, v: Vector((.4 + (u - .5) * 1.2, -.9 + (v - .5) * .4, .05 + .05 * math.sin(u * 11))), 10, 3, LINEN)
    p.save("or_muffled")


def or_captain():
    """조사대장의 자리: 접는 의자와 상, 마지막 장을 편 기록. 그늘막 한쪽이 결정에 꿰여 들렸다."""
    p = Piece()
    P = ((-1.4, -.6, 1.7), (1.3, -.6, 1.75), (1.4, 1.1, 2.3), (-1.4, 1.1, 2.0))
    for i, q in enumerate(P):
        if i != 2:
            pole(p, (q[0] * 1.05, q[1], 0), q, .045, seed=i)
    p.sheet(lambda u, v: Vector(P[0]).lerp(Vector(P[1]), u).lerp(Vector(P[3]).lerp(Vector(P[2]), u), v) + Vector((0, 0, -.22 * math.sin(u * math.pi) * math.sin(v * math.pi))), 10, 8, "levy_cloth")
    shard(p, (1.5, 1.2, 0), 2.9, .26, 3, 0, TEAL, seed=91)
    p.box((-.2, -.35, .62), (1.2, .65, .06), WOOD, (0, 0, .08), .01)
    for s in (-1, 1):
        p.tube([(-.2 + s * .5, -.65, 0), (-.2 + s * .35, -.05, .6)], .03, WOOD, n=5), p.tube([(-.2 + s * .5, -.05, 0), (-.2 + s * .35, -.65, .6)], .03, WOOD, n=5)
    for s in (-1, 1):
        p.box((-.3 + s * .17, -.4, .67), (.33, .42, .03), PALE, (0, s * .1, .12), .004)
    lamp(p, (.25, -.3, .65))
    for s in (-1, 1):
        p.tube([(.75 + s * .22, -1.3, 0), (.75 - s * .22, -1.0, .48)], .025, WOOD, n=5)
    p.box((.75, -1.15, .47), (.5, .42, .03), "hide", (0, 0, .2), .01), p.box((.8, -.93, .82), (.48, .03, .3), "hide", (-.15, 0, .2), .01)
    p.save("or_captain")


def or_grownladder():
    """식은 결정 틈: 오르던 사다리를 결정이 삼킨 자리. 맨 위 세 칸만 남았고 결정은 빛이 다 빠져 허옇다."""
    p = Piece()
    rock(p, T((0, .8, 1.3)), (1.4, .5, 1.6), 95)
    for s in (-.34, .34):
        pole(p, (s, -.55, 0), (s, .3, 3.4), .05, seed=int(s * 9 + 5))
    for k in range(9):
        t = (k + .7) / 9.6
        p.tube([(-.38, -.55 + .85 * t, 3.4 * t), (.38, -.55 + .85 * t, 3.4 * t)], .035, WOOD, n=6)
    for k in range(17):
        a = (k * 2.4) % TAU
        z = .02 + (k % 6) * .33
        shard(p, (math.cos(a) * .42, -.4 + z * .22 + math.sin(a) * .22, z), .55 + .14 * (k % 4), .13, 34, math.degrees(a) + 90, "levy_dead_glass" if k % 4 == 0 else "cs_ice", seed=k + 100)
    p.save("or_grownladder")


def or_scratchpost():
    """결정 숲 빈터: 포식자가 발톱을 갈던 결정 그루. 허리가 파여 가늘어졌고 긁은 골과 빠진 발톱이 남았다."""
    p, g = Piece(), random.Random(26)
    prof = ((0, 1.05), (.3, .9), (.8, .55), (1.4, .42), (1.9, .52), (2.4, .7), (2.9, .5), (3.2, .1))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * prof[round(v * 7)][1] * (1 + .1 * math.sin(u * 31)), math.sin(u * TAU) * prof[round(v * 7)][1] * (1 + .1 * math.sin(u * 31)), prof[round(v * 7)][0])), 11, 7, TEAL)
    for j in range(3):
        for k in range(4):
            a = -2.4 + j * .8 + k * .13
            p.tube([(math.cos(a) * .62, math.sin(a) * .62, 2.05 - .08 * k), (math.cos(a + .1) * .47, math.sin(a + .1) * .47, 1.4 - .08 * k), (math.cos(a + .2) * .66, math.sin(a + .2) * .66, .72 - .05 * k)], .035, DARK, n=4)
    for k in range(3):
        x, y = -1.2 + k * 1.1, -1.15 + .2 * (k % 2)
        p.tube([(x, y, .08), (x + .22, y - .05, .2), (x + .5, y - .02, .1)], .085, "bone", n=7, taper=.25)
    for k in range(8):
        a = TAU * k / 8 + .2
        shard(p, (math.cos(a) * 1.5, math.sin(a) * 1.3, .04), .32, .08, 82, math.degrees(a), TEAL, seed=k + 120)
    p.save("or_scratchpost")


def or_eightbowls():
    """조사대 여덟의 그릇(6막 q_m14b): 씻어서 돌 위에 엎어 둔 그릇 여덟. 하나는 아이 것처럼 작다. 곁에 국자 하나와 솥."""
    p, g = Piece(), random.Random(8)
    stone(p, (0, 0, .06), (1.9, 1.0, .13), 3, 6, mat=ROCK)
    for k in range(8):
        x, y = -.66 + (k % 4) * .44 + g.uniform(-.04, .04), -.2 + (k // 4) * .42 + g.uniform(-.04, .04)
        r = .11 if k == 7 else .165
        prof = ((0, 1.0), (.35, .97), (.75, .72), (.95, .42), (1.0, .36), (1.12, .36), (1.12, .01))
        p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * r * prof[round(v * 6)][1], y + math.sin(u * TAU) * r * prof[round(v * 6)][1], .13 + r * .78 * prof[round(v * 6)][0])), 16, 6, CLAY)
    jar(p, (1.25, .1, 0), .3, .42, IRON, lid=IRON)
    p.tube([(-.75, -.62, .14), (-.2, -.66, .15)], .018, WOOD, n=6), p.tube([(-.2, -.66, .15), (-.1, -.67, .14)], .07, WOOD, n=8, taper=.8)
    p.save("or_eightbowls")


def or_eighthands():
    """벽에 찍힌 손자국(6막 q_m14b): 조사대 여덟이 내려온 날 재로 찍은 손. 밑마다 이름을 긁었고 여덟째는 반만 한 손이다. 뒤로 누운 바위라 위에서 보인다."""
    p, g = Piece(), random.Random(14)
    stone(p, (0, .3, .85), (3.5, .56, 1.9), 9, 0, .05, OLD)
    y = -.02
    for k in range(8):
        kid = k == 7
        s, x, z = (.62 if kid else g.uniform(1.12, 1.3)), -1.2 + (k % 4) * .8 + g.uniform(-.05, .05), 1.2 - (k // 4) * .72 - (.06 if kid else 0) + g.uniform(-.03, .03)
        a = g.uniform(-.22, .22)
        # 손바닥은 납작한 덩이 둘, 손가락은 끝이 둥근 자국(반쯤 묻혀 두께가 안 보인다)
        for dx, dz, r in ((-.03, .0, .085), (.035, .015, .08), (.0, -.045, .075)):
            p.tube([(x + dx * s, y + .03, z + dz * s), (x + dx * s, y - .012, z + dz * s)], r * s, CHALK, n=12)
        for j in range(4):
            t, w = a + (j - 1.5) * .17, (j - 1.5) * .045 * s
            n = (.15, .185, .175, .13)[j] * s
            b0 = Vector((x + w + math.sin(t) * .06 * s, y + .012, z + math.cos(t) * .06 * s))
            p.tube([b0, b0 + Vector((math.sin(t), 0, math.cos(t))) * n], .021 * s, CHALK, n=7, taper=.85)
        b0 = Vector((x + .07 * s, y + .012, z - .02 * s))
        p.tube([b0, b0 + Vector((math.cos(a - .7), 0, math.sin(.7 - a))) * .13 * s], .024 * s, CHALK, n=7, taper=.8)
        for j in range(3 if not kid else 2):
            p.box((x - .1 + j * .11, y - .005, z - .24 * max(s, .8)), (.075, .045, .035), GROOVE, (0, g.uniform(-.1, .1), 0), 0)
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-24), 3, "X"))
    stone(p, (-1.95, .1, .12), (.7, .6, .4), 31, 20, mat=ROCK), stone(p, (1.98, .3, .15), (.7, .7, .45), 32, 50, mat=ROCK)
    p.save("or_eighthands")


def or_ninemolds():
    """아홉 줄의 거푸집(5막 q_m11): 사슬 고리를 붓던 긴 거푸집 아홉. 여덟은 비었고 아홉째에는 식은 쇳물이 반쯤 찼다."""
    p, g = Piece(), random.Random(9)
    for k in range(9):
        x = (k - 4) * 1.02
        p.box((x, 0, .16), (.82, 3.3, .32), ALLOY, bevel=.03)
        for sx in (-.36, .36):
            p.box((x + sx, 0, .4), (.1, 3.3, .2), ALLOY, bevel=.02)
        for sy in (-1.6, 1.6):
            p.box((x, sy, .39), (.6, .1, .19), ALLOY, bevel=0)
        p.box((x, 0, .325), (.62, 3.1, .02), RUST if k == 8 else DARK, bevel=0)
        for j in range(5):
            q = (x, -1.24 + j * .62, .345)
            ring(p, q, .2, .045, GROOVE if k != 8 or j > 2 else IRON, 14, "z")
        p.tube([(x, 1.65, .5), (x, 1.95, .62)], .09, IRON, n=8)
    p.box((2.9, 1.25, .37), (.5, .28, .05), PALE, (0, .1, .4), .01)
    p.tube([(-4.7, 1.95, .62), (4.7, 1.95, .62)], .13, ALLOY, n=10)
    for x in (-4.5, -1.5, 1.5, 4.5):
        p.box((x, 1.95, .3), (.22, .3, .6), OLD, bevel=.03)
    p.save("or_ninemolds")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("or_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
