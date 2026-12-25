"""거상 공장·얼음 저수조·왕실 묘역의 방마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」. 「제 물건 없음」이던 열네 곳).

공장은 팔을 만들던 차례, 저수조는 식힘 책임이 지키던 일, 묘역은 묻힌 이들이 살아서 하던 일이다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_works.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, DEAD, FROST, gear, ring  # noqa: E402
from field_kit import CLOTH, IRON, PALE, Piece, ROPE, SOIL, Vector, WOOD, heap, loop, pole, stone  # noqa: E402
from glim_kit import CAP, SHROOM, chain  # noqa: E402
from own_abbey import ASH, CLAY, LINEN, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, PLATE, RUST, helmet, wheel  # noqa: E402
from realm_kit import DEEPICE, ICE, LID, TOMB, hand  # noqa: E402
from rift_kit import shard  # noqa: E402

TAU = math.tau
CAST = "cg_stone"


# ================================================================ 거상 공장
def ow_pallets():
    """부품 적재 문: 어깨 공이 다섯을 실은 채 멎은 짐판. 맨 앞 칸은 비었고 받은 사람 도장이 찍혀 있다."""
    p = Piece()
    p.box((0, 0, .3), (4.0, 1.7, .14), PLATE, (0, 0, 0), .02)
    for x in (-1.6, 0, 1.6):
        p.tube([(x, -.95, .16), (x, .95, .16)], .15, IRON, n=10)
    for k in range(6):
        x, y = -1.3 + (k % 3) * 1.3, .42 if k < 3 else -.42
        loop(p, (x, y, .4), .34, .05, RUST)
        if k != 5:
            p.sheet(lambda u, v, x=x, y=y: Vector((x + math.cos(u * TAU) * math.sin(v * math.pi) * .4, y + math.sin(u * TAU) * math.sin(v * math.pi) * .4, .78 - math.cos(v * math.pi) * .4)), 14, 7, BRASS if k % 2 else DEAD)
    p.box((1.3, -.42, .4), (.34, .24, .02), PALE, (0, 0, .2), 0), p.box((1.3, -.42, .415), (.13, .13, .01), "salt_red", (0, 0, .2), 0)
    chain(p, (-2.0, 0, .35), (-3.0, -.5, .08), .1, .03)
    p.save("ow_pallets")


def ow_handtest():
    """첫 번째 손: 처음 만든 손의 쥐는 힘을 재던 틀. 거상의 손이 쇠공을 쥐려다 놓쳐 공이 앞에 굴렀다."""
    p = Piece()
    p.box((0, .3, .2), (2.6, 1.8, .4), CAST, (0, 0, 0), .05), p.tube([(0, .4, .35), (0, .4, .6)], .62, BRASS, n=16)
    hand(p, (0, .4, .5), .95, CAST, .75)
    for s in (-1, 1):
        p.box((s * 1.1, .4, 1.3), (.16, .3, 2.2), IRON, (0, 0, 0), .02), p.tube([(s * 1.05, .4, 1.05), (s * .45, .4, 1.05)], .07, RUST, n=7)
    p.sheet(lambda u, v: Vector((.5 + math.cos(u * TAU) * math.sin(v * math.pi) * .42, -1.25 + math.sin(u * TAU) * math.sin(v * math.pi) * .42, .4 - math.cos(v * math.pi) * .42)), 16, 8, IRON)
    p.save("ow_handtest")


def ow_handrack():
    """마흔한 개의 손: 완성한 손을 걸어 두던 걸이. 마흔두 자리에 하나가 비었고 그 밑에 이름표가 떨어졌다."""
    p = Piece()
    for x in (-1.75, 1.75):
        p.box((x, .2, 1.4), (.18, .3, 2.8), IRON, (0, 0, 0), .02), p.box((x, .2, .06), (.3, 1.3, .12), IRON, (0, 0, 0), .02)
    for r in range(3):
        z = 2.65 - r * .88
        p.box((0, .2, z), (3.6, .12, .12), PLATE, (0, 0, 0), .02)
        for k in range(7):
            x = -1.44 + k * .48
            p.tube([(x, .14, z), (x, -.02, z - .05)], .025, IRON, n=5)
            if (r, k) == (2, 4):
                continue
            p.tube([(x, 0, z - .06), (x, 0, z - .22)], .07, BRASS, n=8), p.box((x, 0, z - .33), (.2, .09, .22), CAST, (0, 0, 0), .02)
            for f in range(4):
                p.tube([(x - .075 + f * .05, 0, z - .42), (x - .08 + f * .053, -.03, z - .56), (x - .08 + f * .053, -.09, z - .64)], .021, CAST, n=5, taper=.8)
            p.tube([(x + .1, 0, z - .28), (x + .17, -.04, z - .42)], .024, CAST, n=5, taper=.8)
    p.box((.5, -.6, .02), (.3, .16, .02), BRASS, (0, 0, .5), 0)
    p.save("ow_handrack")


# ================================================================ 얼음 저수조
def ow_ropeice():
    """성에 낀 갱도: 저수조로 내려가던 이들이 허리를 잇던 줄. 말뚝에서 풀려 나간 채 고리 다섯이 얼어 섰다."""
    p = Piece()
    pole(p, (-1.7, .1, 0), (-1.7, .1, 1.3), .1, seed=1), loop(p, (-1.7, .1, .9), .13, .04, ROPE), loop(p, (-1.7, .1, .82), .14, .04, ROPE)
    pts = [(-1.6, 0, .86)]
    for k in range(5):
        x = -.95 + k * .72
        y = .22 * math.sin(k * 2.1)
        pts += [(x - .3, y, .52), (x, y, .82)]
        loop(p, (x, y, .82), .24, .035, ROPE, n=12)
        for j in range(6):
            a = TAU * j / 6
            q = Vector((x + math.cos(a) * .24, y + math.sin(a) * .24, .8))
            p.tube([q, q - Vector((0, 0, .2 + .13 * ((j * k) % 3)))], .028, ICE, n=5, taper=.1)
        shard(p, (x, y, 0), .74, .1, 4, 40 * k, ICE, 6, seed=k)
    p.tube(pts, .03, ROPE, n=5), heap(p, (-1.7, .1, 0), .45, .4, .16, FROST, 2)
    p.save("ow_ropeice")


def ow_plugkeys():
    """첫 물마개: 마개를 돌리던 어른 키의 열쇠 셋. 맞는 자리가 저마다 달라 끝 모양이 다르다."""
    p = Piece()
    p.box((0, .3, .12), (2.6, .6, .24), PLATE, (0, 0, 0), .03), p.box((0, .42, 1.05), (2.6, .12, .12), IRON, (0, 0, 0), .02)
    for s in (-1, 1):
        p.box((s * 1.2, .42, .6), (.12, .14, 1.0), IRON, (0, 0, 0), .02)
    for k, x in enumerate((-.8, 0, .8)):
        p.tube([(x, -.02, .24), (x, .33, 2.0)], .065, BRASS, n=8), p.tube([(x - .42, .33, 2.0), (x + .42, .33, 2.0)], .05, BRASS, n=7)
        for s in (-1, 1):
            p.tube([(x + s * .4, .33, 2.0), (x + s * .52, .33, 2.0)], .075, WOOD, n=7)
        if k == 0:
            p.box((x, -.04, .34), (.32, .32, .2), BRASS, (-.2, 0, .78), .02)
        elif k == 1:
            p.tube([(x, -.06, .24), (x, -.02, .44)], .19, BRASS, n=3)
        else:
            p.box((x, -.04, .34), (.42, .12, .2), BRASS, (-.2, 0, 0), .02), p.box((x, -.04, .34), (.12, .42, .2), BRASS, (-.2, 0, 0), .02)
        for j in range(4):
            q = Vector((x - .3 + j * .2, .33, 1.96))
            p.tube([q, q - Vector((0, 0, .12 + .08 * ((j + k) % 3)))], .02, ICE, n=4, taper=.1)
    p.save("ow_plugkeys")


def ow_frozenfall():
    """언 물기둥 숲: 떨어지던 물동이가 물줄기째 언 자리. 쏟아진 물이 휘어 선 채로 동이를 붙들고 있다."""
    p = Piece()
    pts = [Vector((-.9, .2, 2.5)), Vector((-.45, .1, 2.35)), Vector((-.05, 0, 1.75)), Vector((.12, -.05, .9)), Vector((.15, -.05, 0))]
    for k in range(7):
        a = TAU * k / 7
        o = Vector((math.cos(a) * .15, math.sin(a) * .15, 0))
        p.tube([q + o * (.6 + .5 * i) for i, q in enumerate(pts)], .11, ICE, n=6, taper=1.4)
    for k in range(9):
        a = TAU * k / 9
        shard(p, (.15 + math.cos(a) * .55, -.05 + math.sin(a) * .5, 0), .5 + .1 * (k % 3), .12, 38, math.degrees(a) + 90, ICE, seed=k)
    p.tube([(-1.35, .3, 2.75), (-.85, .2, 2.45)], .27, WOOD, n=12, taper=1.15), ring(p, (-1.2, .27, 2.66), .3, .025, IRON, 12, "x")
    p.box((-1.75, .3, 1.35), (.14, .14, 2.7), IRON, (0, 0, 0), .02), p.tube([(-1.75, .3, 2.7), (-1.35, .3, 2.95)], .04, IRON, n=5)
    p.save("ow_frozenfall")


def ow_slidesled():
    """배수 미끄럼길: 연장을 싣고 미끄러져 내려가던 쇠판. 뒤에 매달던 갈고리가 얼음을 긁다 멎었다."""
    p = Piece()
    p.sheet(lambda u, v: Vector(((u - .5) * 2.6, (v - .5) * 1.1, .1 + max(0, u - .75) ** 2 * 7 + .02 * math.sin(v * 9))), 14, 4, ALLOY)
    for s in (-1, 1):
        p.tube([(-1.2, s * .55, .16), (.6, s * .55, .16), (1.3, s * .5, .58)], .045, IRON, n=6)
    p.box((-.5, .1, .3), (.9, .6, .34), WOOD, (0, 0, .1), .03), p.tube([(-.9, -.2, .52), (.3, .25, .56)], .035, WOOD, n=5), p.box((.3, .25, .58), (.12, .42, .09), IRON, (0, 0, .35), .01)
    chain(p, (-1.3, 0, .16), (-2.2, .2, .1), .09, .025)
    p.tube([(-2.2, .2, .1), (-2.45, .25, .22), (-2.62, .28, .02)], .05, IRON, n=6, taper=.4)
    for s in (-1, 0, 1):
        p.box((-3.1, .3 + s * .14, .02), (1.0, .05, .03), FROST, (0, 0, .08), 0)
    p.save("ow_slidesled", (ALLOY,))


def ow_coldthrone():
    """얼음 군주의 저수조: 식힘 책임이 끝까지 앉아 있던 손잡이 앞 자리. 등받이까지 얼음이 자라 사람 모양으로 비었다."""
    p = Piece()
    p.box((0, .5, .45), (1.6, 1.2, .9), PLATE, (0, 0, 0), .05), p.box((0, 1.05, 1.6), (1.6, .2, 1.6), PLATE, (-.06, 0, 0), .04)
    for k in range(13):
        a = -math.pi * (.02 + .96 * k / 12)
        x, h = math.cos(a) * 1.15, 1.35 + .95 * math.sin(math.pi * k / 12)
        shard(p, (x, .75 - .35 * abs(x), .05 if abs(x) > .7 else .9), h, .2, 7 * abs(x), 90 * (1 if x < 0 else -1), ICE, seed=k)
    p.box((0, .2, .96), (.62, .6, .07), DEEPICE, (0, 0, 0), .02), p.box((0, .9, 1.55), (.6, .06, 1.1), DEEPICE, (-.06, 0, 0), .02)
    p.tube([(0, -.8, 0), (0, -.8, 1.0)], .09, BRASS, n=8), wheel(p, (0, -.8, 1.05), .5, "z", BRASS, 6, .045)
    p.save("ow_coldthrone")


# ================================================================ 왕실 묘역
def ow_breadgrave():
    """빵 굽는 이들의 구역: 화덕 문을 그대로 묘비로 세웠다. 반죽 밀대와 나무 삽을 십자로 걸고 돌빵 셋을 올렸다."""
    p = Piece()
    p.box((0, .3, .15), (2.4, 1.3, .3), TOMB, (0, 0, 0), .04)
    p.tube([(0, .25, 1.05), (0, .65, 1.05)], .92, LID, n=20), p.box((0, .45, .5), (1.84, .4, .6), LID, (0, 0, 0), .02)
    p.tube([(0, .2, .95), (0, .26, .95)], .58, DARK, n=16), p.box((0, .23, .62), (1.16, .07, .66), DARK, (0, 0, 0), 0)
    p.tube([(-.75, .1, .45), (.75, .1, 1.75)], .055, WOOD, n=7), p.box((.86, .1, 1.86), (.34, .05, .42), WOOD, (0, .86, 0), .02), p.tube([(.7, .12, .5), (-.7, .12, 1.7)], .075, WOOD, n=8)
    for k in range(3):
        x = -.6 + k * .6
        p.sheet(lambda u, v, x=x: Vector((x + math.cos(u * TAU) * .22 * math.sin(v * math.pi / 2), -.2 + math.sin(u * TAU) * .16 * math.sin(v * math.pi / 2), .3 + math.cos(v * math.pi / 2) * .17)), 10, 4, CLAY)
    p.save("ow_breadgrave")


def ow_mushgrave():
    """버섯밭지기 구역: 관 뚜껑에 흙을 담아 심은 버섯밭. 묻힌 뒤에도 밭은 돌보기로 했으나 줄이 끊겨 말랐다."""
    p, g = Piece(), random.Random(3)
    p.box((0, 0, .3), (3.0, 1.3, .6), TOMB, (0, 0, 0), .05), p.box((0, 0, .66), (3.2, 1.5, .14), LID, (0, 0, 0), .03), p.box((0, 0, .75), (2.8, 1.1, .06), SOIL, (0, 0, 0), .01)
    for r in range(3):
        for k in range(8):
            x, y = -1.22 + k * .35, -.36 + r * .36
            h, t = g.uniform(.14, .34), g.uniform(-.1, .1)
            q = Vector((x, y, .77))
            p.tube([q, q + Vector((t, t * .4, h))], .035, SHROOM, n=5)
            p.tube([q + Vector((t, t * .4, h - .02)), q + Vector((t * 1.2, t * .5, h + .08))], .11 + h * .12, CAP, n=9, taper=.2)
    p.tube([(-1.75, .3, 0), (-1.75, .3, 1.2)], .03, WOOD, n=5), p.box((-1.75, .22, .08), (.3, .05, .22), IRON, (0, 0, 0), .01), jar(p, (1.85, -.4, 0), .2, .5)
    p.save("ow_mushgrave")


def ow_lidlift():
    """왕이 덮는 관: 백성의 관 뚜껑은 왕이 덮었다. 뚜껑을 내리던 낮은 손틀에 금빛 없이 닳은 손잡이 하나뿐이다."""
    p = Piece()
    p.box((0, 0, .4), (1.2, 2.6, .8), TOMB, (0, 0, 0), .05), p.box((0, 0, .82), (.86, 2.2, .04), DARK, (0, 0, 0), 0)
    p.box((.1, .05, 1.5), (1.4, 2.8, .18), LID, (.04, .05, .03), .04)
    for x in (-1.15, 1.15):
        p.box((x, 0, 1.35), (.16, .26, 2.7), WOOD, (0, 0, 0), .02), p.box((x, 0, .05), (.24, 1.2, .1), WOOD, (0, 0, 0), .02)
    p.box((0, 0, 2.7), (2.6, .28, .2), WOOD, (0, 0, 0), .02), p.tube([(-1.5, 0, 2.2), (1.35, 0, 2.2)], .1, WOOD, n=9)
    for y in (-.9, .9):
        p.tube([(0, 0, 2.2), (.05, y, 1.6)], .025, ROPE, n=5)
    p.tube([(-1.5, 0, 2.2), (-1.5, -.45, 2.0)], .035, IRON, n=5), p.tube([(-1.7, -.45, 2.0), (-1.45, -.45, 2.0)], .05, LINEN, n=7)
    p.save("ow_lidlift")


def ow_shieldgrave():
    """병사들의 구역: 방패를 맞붙여 세운 합장 묘. 여섯 장이 서로 기대고 가운데 투구 하나가 얹혔다."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, .3)], 1.35, TOMB, n=18, taper=.95)
    for k in range(6):
        a = TAU * k / 6 + .26
        co, si = math.cos(a), math.sin(a)
        def f(u, v, co=co, si=si):
            w, z = (u - .5) * .92 * (1 if v > .35 else .45 + v * 1.57), .28 + v * 1.35
            r = .95 - v * .52 + .12 * (1 - (2 * u - 1) ** 2)
            return Vector((co * r - si * w, si * r + co * w, z))
        p.sheet(f, 6, 6, ALLOY if k % 2 else RUST)
        p.tube([(co * .92, si * .92, 1.0), (co * .82, si * .82, 1.02)], .13, IRON, n=9)
    helmet(p, (0, 0, 1.68), 1.3, ALLOY, .3), p.tube([(0, 0, .3), (0, 0, 1.66)], .05, WOOD, n=6)
    p.save("ow_shieldgrave", (ALLOY, RUST))


def ow_twinloom():
    """두 왕비의 구역: 두 왕비가 마주 앉아 짜던 베틀. 천은 양쪽에서 짜 오다 가운데 두 뼘을 남기고 멎었다."""
    p = Piece()
    for s in (-1, 1):
        for y in (-.6, .6):
            p.box((s * 1.45, y, .85), (.12, .12, 1.7), WOOD, (0, 0, 0), .02)
        p.box((s * 1.45, 0, 1.62), (.12, 1.35, .1), WOOD, (0, 0, 0), .02), p.tube([(s * 1.45, -.62, .85), (s * 1.45, .62, .85)], .09, WOOD, n=9)
        p.box((s * 2.05, 0, .42), (.5, .9, .08), LID, (0, 0, 0), .02), p.box((s * 2.05, 0, .19), (.36, .7, .38), TOMB, (0, 0, 0), .02)
        p.sheet(lambda u, v, s=s: Vector((s * (1.42 - u * 1.18), (v - .5) * 1.05, .9 - .03 * math.sin(u * 3))), 8, 4, "salt_red" if s < 0 else LINEN)
    for k in range(15):
        y = -.5 + k * .0714
        p.tube([(-.26, y, .89), (.26, y, .89)], .008, PALE, n=3)
    p.box((.1, -.1, .93), (.3, .07, .05), BRASS, (0, 0, .5), .01), p.box((0, 0, 1.68), (3.0, .1, .08), WOOD, (0, 0, 0), .02)
    p.save("ow_twinloom", ("salt_red", LINEN))


def ow_songstone():
    """노래하는 무덤지기: 노래 차례를 알려 주던 구멍 뚫린 돌판. 구멍마다 갈대 대롱을 꽂았고 셋은 갈라졌다."""
    p = Piece()
    p.box((0, .2, 1.05), (1.9, .3, 1.9), LID, (-.08, 0, .03), .05), p.box((0, .2, .12), (2.3, .8, .24), TOMB, (0, 0, 0), .04)
    for k in range(12):
        x, z = -.65 + (k % 4) * .43, .62 + (k // 4) * .47
        ln = .5 + .1 * ((k * 5) % 6)
        p.tube([(x, .1, z), (x, -.0 - ln * .55, z + .1)], .055, WOOD if k not in (3, 5, 10) else RUST, n=7), p.tube([(x, -.0 - ln * .55, z + .1), (x, -.01 - ln * .56, z + .102)], .038, DARK, n=7)
    p.box((1.35, -.35, .3), (.6, .5, .1), WOOD, (0, 0, -.4), .02)
    for s in (-1, 1):
        p.box((1.35 + s * .2, -.35 - s * .08, .13), (.08, .4, .26), WOOD, (0, 0, -.4), .01)
    p.save("ow_songstone")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("ow_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
