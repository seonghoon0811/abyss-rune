"""대공동 2 · 고대 룬 기관 홀에만 있는 물건(12-24, 기획서 29, 시트 06 g_*).

도시 하나가 쓸 것을 다 만들던 홀이다. 만들 것이 없는데도 기관은 멈추는 법을 몰라 빈 띠를 돌린다. 사람 것은 발굴꾼이 들고 온 천막과 손등뿐이라 작고, 기관은 모두 사람의 몇 배다.
검은 통돌과 닳은 놋쇠. 앞은 -Y.

    python3 tools/assets/cog_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, ROPE, Vector, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from heama_kit import CHALK, CLOTH, GROOVE, IRON, PAPER, RING, WOOD, mass, turned  # noqa: E402

STONE, BRASS, DEAD, FROST, GLOW, LAMP = "cg_stone", "cg_brass", "cg_soot", "cg_frost", "rune_groove_glow", "ember_heart"
TAU = math.tau


def ring(p, c, r, th, m, n=26, axis="y", part=1.0, a0=0.0, sides=8):
    """고리(또는 그 토막). axis = 구멍이 난 쪽."""
    c = Vector(c)
    f = {"y": lambda a: Vector((math.cos(a), 0, math.sin(a))), "z": lambda a: Vector((math.cos(a), math.sin(a), 0)), "x": lambda a: Vector((0, math.cos(a), math.sin(a)))}[axis]
    k = max(3, int(n * part))
    p.tube([c + f(a0 + TAU * part * i / k) * r for i in range(k + 1)], th, m, n=sides)


def gear(p, c, r, teeth, m=BRASS, w=.5):
    """앞을 보는 톱니바퀴."""
    c = Vector(c)
    ring(p, c, r * .86, r * .12, m, 28)
    for k in range(teeth):
        a = TAU * k / teeth
        p.box(c + Vector((math.cos(a) * r, 0, math.sin(a) * r)), (r * .2, w, r * .22), m, (0, -a, 0), .02)
    for k in range(5):
        a = TAU * k / 5 + .3
        p.tube([c, c + Vector((math.cos(a) * r * .84, 0, math.sin(a) * r * .84))], r * .075, m, n=6)
    p.tube([c - Vector((0, w * .7, 0)), c + Vector((0, w * .7, 0))], r * .2, IRON, n=12)


# ---------------------------------------------------------------- 막는 것
def cg_row_a():
    """기관 벽 가: 큰 톱니 둘이 맞물린 채 멈춘 틀. 폭 10m."""
    p = Piece()
    mass(p, (0, .9, -.4), (10, 1.6, 8.2), .3, mat=STONE, seed=1)
    for x in (-4.7, -.2, 4.7):
        mass(p, (x, 0, -.3), (.9, 1.8, 8.6), .16, mat=DEAD, seed=2)
    gear(p, (-2.5, -.35, 4.0), 1.95, 14), gear(p, (2.0, -.35, 3.1), 1.35, 10), gear(p, (3.4, -.45, 5.3), 1.1, 9, IRON)
    for z in (.7, 7.3):
        p.box((0, -.1, z), (9.6, .4, .3), BRASS, (0, 0, 0), .04)
    p.save("cg_row_a")


def cg_row_b():
    """기관 벽 나: 굵은 관 여섯이 위로 오르고 눈금창이 하나씩. 폭 10m."""
    p, g = Piece(), random.Random(2)
    mass(p, (0, 1.1, -.4), (10, 1.3, 8.0), .3, mat=STONE, seed=4)
    for i in range(6):
        x, r = -4.1 + i * 1.64, .62 if i % 2 else .46
        p.tube([(x, 0, -.3), (x, 0, 7.9)], r, DEAD if i % 2 else BRASS, n=14)
        for z in (1.0, 4.0, 6.6):
            p.tube([(x, 0, z), (x, 0, z + .3)], r * 1.17, IRON, n=14)
        z = 2.4 + g.uniform(-.2, .4)
        p.tube([(x, -r + .05, z), (x, -r - .1, z)], .26, BRASS, n=14), p.tube([(x, -r - .09, z), (x, -r - .12, z)], .2, "kp_pool", n=14)
    p.save("cg_row_b")


def cg_row_c():
    """기관 벽 다: 칸칸이 빈 부품 선반. 한 칸에만 덜 만든 것이 앉아 있다. 폭 10m."""
    p, g = Piece(), random.Random(3)
    mass(p, (0, 1.3, -.4), (10, 1.0, 7.4), .3, mat=STONE, seed=6)
    for k in range(4):
        p.box((0, .3, 1.0 + k * 1.9), (9.8, 1.4, .24), DEAD, (0, 0, 0), .04), p.box((0, -.42, 1.0 + k * 1.9), (9.8, .1, .3), BRASS, (0, 0, 0), .02)
    for i in range(6):
        p.box((-4.8 + i * 1.92, .3, 3.6), (.26, 1.3, 7.4), DEAD, (0, 0, 0), .04)
    for r, k in ((0, 1), (0, 4), (1, 3), (2, 0)):
        c = (-3.84 + k * 1.92, .2, 1.75 + r * 1.9)
        ring(p, c, .5, .13, BRASS, 16), p.box((c[0], c[1], c[2] - .55), (.9, .7, .1), IRON, (0, 0, 0), .02)
    p.save("cg_row_c")


def cg_back():
    """벽 너머의 큰 것: 천장으로 뻗은 거상의 팔 하나. 손가락이 펴진 채 멎었다."""
    p = Piece()
    p.tube([(0, 0, -.5), (.4, 0, 4.0), (0, .2, 7.0)], 1.5, STONE, n=12, taper=.8)
    for z, r in ((1.2, 1.7), (4.0, 1.55), (6.6, 1.4)):
        ring(p, (.2, .05, z), r, .22, BRASS, 20, "z")
    mass(p, (0, .2, 7.0), (2.8, 1.2, 2.4), .3, mat=STONE, seed=7)
    for k in range(4):
        x = -1.05 + k * .7
        p.tube([(x, .2, 9.2), (x * 1.15, 0, 10.5), (x * 1.25, -.5, 11.6)], .32, STONE, n=8, taper=.8), p.tube([(x * 1.14, .02, 10.4), (x * 1.15, 0, 10.6)], .37, BRASS, n=8)
    p.tube([(1.4, .1, 7.6), (2.3, -.3, 8.4), (2.6, -.8, 9.2)], .36, STONE, n=8, taper=.8)
    p.save("cg_back")


def cg_low():
    """낮은 것: 버린 부품. 이 빠진 톱니와 관 토막."""
    p, g = Piece(), random.Random(8)
    ring(p, (-.5, 0, .28), .8, .15, BRASS, 18, "z", .8, .4)
    p.tube([(.2, .5, .22), (1.5, .1, .25)], .24, DEAD, n=12), p.box((.7, -.5, .18), (.7, .4, .34), IRON, (.1, .1, .6), .04)
    for i in range(6):
        s = g.uniform(.25, .5)
        stone(p, (g.uniform(-1.4, 1.5), g.uniform(-.8, .8), s * .3), (s, s, s * .8), 80 + i, g.uniform(0, 360), mat=(STONE, DEAD)[i % 2])
    p.save("cg_low")


# ---------------------------------------------------------------- 홀의 것
def cg_belt():
    """만드는 줄: 아무것도 싣지 않은 채 흐르는 띠 한 토막 8m. 판마다 부품 자리만 파여 있다."""
    p = Piece()
    for s in (-1, 1):
        p.box((0, s * .95, .5), (8.0, .22, .5), DEAD, (0, 0, 0), .04), p.box((0, s * .95, .78), (8.0, .28, .08), BRASS, (0, 0, 0), .02)
        for x in (-3.4, 0, 3.4):
            p.box((x, s * .95, .15), (.4, .4, .5), IRON, (0, 0, 0), .04)
    for k in range(9):
        p.box((-3.6 + k * .9, 0, .68), (.8, 1.66, .1), IRON, (0, 0, 0), .02), p.box((-3.6 + k * .9, 0, .735), (.36, .7, .02), "den_dark", (0, 0, 0), 0)
    for x in (-3.9, 3.9):
        p.tube([(x, -.84, .52), (x, .84, .52)], .24, BRASS, n=12)
    p.save("cg_belt")


def cg_arm():
    """조립 팔: 굽은 채 없는 부품을 집고 있는 쇠팔."""
    p = Piece()
    mass(p, (0, .4, -.1), (1.5, 1.5, 1.0), .16, mat=STONE), p.tube([(0, .4, .8), (0, .4, 1.3)], .5, BRASS, n=14)
    p.tube([(0, .4, 1.2), (.5, .4, 3.0)], .24, DEAD, n=9), p.tube([(.5, .1, 3.0), (.5, .7, 3.0)], .36, BRASS, n=12), p.tube([(.5, .4, 3.0), (.2, -1.0, 2.5)], .2, DEAD, n=9)
    p.tube([(.2, -.8, 2.55), (.2, -1.2, 2.4)], .27, BRASS, n=10)
    for a in (0, TAU / 3, TAU * 2 / 3):
        x, z = math.cos(a) * .2, math.sin(a) * .2
        p.tube([(.2 + x, -1.1, 2.4 + z), (.2 + x * 1.9, -1.4, 2.1 + z * 1.4), (.2 + x * .5, -1.6, 1.85 + z * .4)], .055, IRON, n=5)
    p.save("cg_arm")


def cg_parts():
    """버린 부품의 산: 같은 고리와 톱니 수십이 비탈로 쌓였다."""
    p, g = Piece(), random.Random(9)
    mass(p, (0, .4, -.8), (2.6, 1.7, 1.75), .6, mat=DEAD, seed=9)
    for i in range(24):
        a, r = g.uniform(0, TAU), g.uniform(.2, 1.9)
        z = max(.12, 1.25 - r * .62)
        c = (math.cos(a) * r, .3 + math.sin(a) * r * .75, z)
        if i % 3:
            ring(p, c, g.uniform(.25, .42), .07, BRASS if i % 2 else IRON, 12, "z" if i % 4 else "y")
        else:
            p.box(c, (.5, .34, .24), IRON, (g.uniform(-.5, .5), g.uniform(-.5, .5), a), .03)
    p.save("cg_parts")


def cg_pylon():
    """승강 기둥: 넷이 함께 어둠 위로 사라지는 굵은 기둥. 톱니 홈이 끝까지 파였다."""
    p = Piece()
    mass(p, (0, 0, -.2), (2.2, 2.2, 1.3), .2, mat=STONE), mass(p, (0, 0, .9), (1.35, 1.35, 10.5), .14, mat=DEAD)

    def teeth(q):
        for k in range(20):
            q.box((0, -.7, 1.4 + k * .5), (.62, .16, .22), BRASS, (0, 0, 0), .02)
    for k in range(4):                                                 # 아무 방향으로나 서므로 네 면에 다
        turned(p, k, teeth)
    p.save("cg_pylon")


def cg_plate():
    """승강판: 반쯤 올라왔다 도로 내려앉은 여덟모 판. 가운데 손잡이 자리."""
    p = Piece()
    for r, h, m in ((4.4, .22, DEAD), (3.7, .36, STONE)):
        q = [(math.cos(math.radians(22.5 + 45 * j)) * r, math.sin(math.radians(22.5 + 45 * j)) * r) for j in range(8)]
        p.sheet(lambda u, v, q=q, h=h: Vector((q[round(u * 8) % 8][0] * [0, .98, 1, 1][round(v * 3)], q[round(u * 8) % 8][1] * [0, .98, 1, 1][round(v * 3)], [h, h, h - .05, -.1][round(v * 3)])), 8, 3, m)
    ring(p, (0, 0, .37), 2.4, .05, BRASS, 32, "z"), p.tube([(0, 0, .3), (0, 0, .9)], .3, BRASS, n=10), p.tube([(0, 0, .9), (0, 0, .93)], .2, "den_dark", n=10)
    p.save("cg_plate")


def cg_finger():
    """손가락 하나: 바닥에 누운 거상의 손가락. 마디 하나가 어른 키만 하다."""
    p = Piece()
    for a, b, r in (((-2.6, 0, .95), (-.7, 0, 1.05), .95), ((-.5, 0, 1.05), (1.3, 0, .95), .85), ((1.5, 0, .9), (2.9, 0, .55), .72)):
        p.tube([a, b], r, STONE, n=12, taper=.92)
    for x, r in ((-.6, 1.05), (1.4, .92)):
        p.tube([(x - .14, 0, 1.0), (x + .14, 0, 1.0)], r, BRASS, n=14)
    p.box((2.75, 0, 1.0), (.7, .8, .1), BRASS, (0, .42, 0), .04), p.box((-1.6, -.95, 1.1), (.7, .06, 1.1), "den_dark", (0, 0, 0), 0), p.box((-1.6, -.93, 1.1), (.9, .05, 1.3), BRASS, (0, 0, 0), .02)
    p.save("cg_finger")


def cg_frame():
    """고리 틀: 집만 한 사슬 고리를 붓던 빈 틀. 벌어진 두 짝이 마주 섰다."""
    p = Piece()
    mass(p, (0, .5, -.2), (6.0, 2.0, .9), .2, mat=STONE)
    for s in (-1, 1):
        q = [(s * (.5 + math.sin(a) * 2.3), .4, 3.6 - math.cos(a) * 3.0) for a in (math.pi * k / 14 for k in range(15))]
        p.tube(q, .62, DEAD, n=8), p.tube([(x + s * .12, y - .5, z) for x, y, z in q], .13, BRASS, n=6)
        p.box((s * 3.3, .5, 1.6), (.5, .9, 3.4), IRON, (0, s * .12, 0), .06)
    p.save("cg_frame")


def cg_horn():
    """이름을 부르는 나팔: 벽 기둥에 달린 놋쇠 나팔 셋과 이름판. 하나는 아직 옅게 데워져 있다."""
    p = Piece()
    mass(p, (0, .4, -.2), (1.5, 1.0, 4.4), .16, mat=STONE)
    for z, s, x in ((3.4, 1.0, 0), (2.5, .75, -.35), (2.5, .75, .4)):
        rows = ((.07, .1), (.1, -.25), (.2, -.55), (.42, -.85), (.46, -.88))
        p.sheet(lambda u, v, rows=rows, z=z, s=s, x=x: Vector((x + math.cos(u * TAU) * rows[round(v * 4)][0] * s, rows[round(v * 4)][1] * s, z + math.sin(u * TAU) * rows[round(v * 4)][0] * s)), 16, 4, BRASS)
    p.box((0, -.13, 1.4), (1.1, .06, 1.0), BRASS, (0, 0, 0), .02)
    for r in range(5):
        p.box((-.06, -.17, 1.72 - r * .16), (.8 if r != 3 else .3, .02, .05), GROOVE if r != 3 else GLOW, (0, 0, 0), 0)
    p.save("cg_horn", both=(BRASS,))


def cg_frostpipe():
    """성에 낀 관로: 굵은 관이 누웠고 이음매마다 서리가 꽃처럼 피었다. 길이 6m. 밑에 언 바닥은 지도가 깐다(tools/maps/water.py)."""
    p, g = Piece(), random.Random(12)
    p.tube([(-3, 0, .8), (3, 0, .85)], .72, DEAD, n=14)
    for x in (-2.0, .2, 2.3):
        p.tube([(x, 0, .8), (x + .3, 0, .8)], .86, BRASS, n=14)
        for i in range(12):
            a = g.uniform(-.4, math.pi + .4)
            r = .86
            c = Vector((x + g.uniform(-.2, .5), math.cos(a) * r, .82 + math.sin(a) * r))
            p.tube([c, c + Vector((g.uniform(-.12, .12), math.cos(a) * .4, math.sin(a) * .4))], .08, FROST, n=5, taper=.15)
    for x in (-1.6, 1.4):
        p.box((x, 0, .1), (.4, 1.5, .4), IRON, (0, 0, 0), .04)
    p.save("cg_frostpipe")


def cg_reason():
    """이유 새김: 고리의 치수와 무게를 새긴 놋쇠 판. 마지막 줄만 손톱으로 긁은 글씨다."""
    p = Piece()
    mass(p, (0, .3, -.1), (3.0, .7, 2.6), .14, mat=STONE), p.box((0, -.08, 1.45), (2.5, .07, 1.8), BRASS, (0, 0, 0), .03)
    ring(p, (-.72, -.13, 1.6), .42, .035, GROOVE, 22)
    for r in range(6):
        p.box((.5, -.12, 2.1 - r * .22), (1.0 - (r % 3) * .15, .02, .06), GROOVE, (0, 0, 0), 0)
    p.box((-.1, -.12, .75), (1.6, .015, .03), CHALK, (0, .03, 0), 0)
    p.save("cg_reason")


def cg_gate():
    """공장 문: 거상이 드나들던 높이의 문. 두 짝이 옆으로 물러나다 사람 하나 들 틈만 남기고 멎었다. 위에 문을 끌던 톱니 둘."""
    p = Piece()
    for s in (-1, 1):
        mass(p, (s * 5.2, .4, -.3), (1.8, 2.2, 9.4), .2, mat=STONE, seed=s + 3), mass(p, (s * 2.7, .2, 0), (3.4, .6, 7.6), .1, mat=DEAD, seed=s + 6)
        for z in (1.2, 3.8, 6.4):
            p.box((s * 2.7, -.14, z), (3.2, .12, .4), BRASS, (0, 0, 0), .03)
        gear(p, (s * 2.6, -.3, 8.3), 1.0, 10)
    mass(p, (0, .5, 7.5), (12.0, 1.4, 1.7), .2, mat=STONE, seed=9), p.box((0, .3, .02), (9, .5, .1), BRASS, (0, 0, 0), .02)
    p.save("cg_gate")


# ---------------------------------------------------------------- 발굴꾼
def cg_tent():
    """발굴꾼 천막: 부품 상자와 관 토막에 천을 걸친 낮은 막. 앞에 노란 손등 하나."""
    p = Piece()
    for s in (-1, 1):
        pole(p, (s * 1.5, .9, -.1), (s * 1.4, .8, 2.2), .05, seed=s + 2), p.box((s * 1.6, -1.0, .35), (.5, .5, .7), IRON, (0, 0, .1 * s), .04)
    p.sheet(lambda u, v: Vector(((u - .5) * 3.6, 1.1 - v * 2.3, 2.3 - v * 1.4 - .22 * math.sin(u * math.pi) * (1 - abs(v * 2 - 1)))), 12, 8, CLOTH)
    p.box((-.4, .2, .12), (1.7, .8, .16), CLOTH, (0, 0, .05), .05), p.box((.8, -.6, .28), (.3, .3, .1), IRON, (0, 0, 0), .02), p.tube([(.8, -.6, .3), (.8, -.6, .66)], .12, LAMP, n=8), p.box((.8, -.6, .7), (.3, .3, .07), IRON, (0, 0, 0), .02)
    p.save("cg_tent", both=(CLOTH,))


def cg_tally():
    """셈 벽: 하루에 하나씩 그린 웃는 얼굴 백. 갈수록 입이 곧아진다."""
    p, g = Piece(), random.Random(14)
    mass(p, (0, .4, -.2), (4.6, .6, 3.2), .15, mat=STONE)
    for r in range(6):
        for k in range(15):
            x, z = -1.95 + k * .28, 2.65 - r * .4
            ring(p, (x, .08, z), .1, .012, CHALK, 9, sides=3)
            c = .045 * (1 - (r * 15 + k) / 80)
            p.tube([(x - .045, .07, z - .02), (x, .07, z - .03 - c), (x + .045, .07, z - .02)], .01, CHALK, n=3)
    p.save("cg_tally")


def cg_desk():
    """나눔 장부: 부품 상자를 엎은 상에 저울과 장부, 나란히 놓인 몫 다섯."""
    p = Piece()
    p.box((0, 0, .42), (2.2, .9, .84), IRON, (0, 0, 0), .05), p.box((-.6, -.05, .89), (.6, .44, .08), PAPER, (0, 0, .15), .01)
    p.tube([(.35, .1, .84), (.35, .1, 1.5)], .03, BRASS, n=6), p.tube([(-.05, .1, 1.48), (.75, .1, 1.44)], .02, BRASS, n=5)
    for x, z in ((-.05, 1.15), (.75, 1.1)):
        p.tube([(x, .1, z), (x, .1, z + .03)], .16, BRASS, n=12), p.tube([(x, .1, z), (x, .1, z + .34)], .008, IRON, n=3)
    for k in range(5):
        p.box((-.8 + k * .4, -.34, .9), (.22, .18, .1), CLOTH, (0, 0, k * .3), .04)
    p.save("cg_desk")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("cg_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
