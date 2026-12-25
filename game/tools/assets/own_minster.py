"""룬 대성당의 방마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」. 구역을 다시 세어 「제 물건 없음」이던 여덟 곳).

위 두 층은 살던 이들이 줄을 서고 쉬던 자리, 아래 두 층은 왕을 앉혀 묻던 자리다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_minster.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import CLOTH, IRON, PALE, Piece, ROPE, Vector, WOOD, heap, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from minster_kit import BELL, DULL, PLATE, SILVER, flat_ring, glyphs, ring  # noqa: E402
from own_abbey import ASH, LINEN  # noqa: E402
from own_bulwark import DARK, wheel  # noqa: E402

TAU = math.tau


def om_foldstool():
    """접힌 문간: 문지기의 접는 자리. 은판을 세 번 접어 만든 걸상과 드나든 사람을 새긴 세로 판."""
    p, g = Piece(), random.Random(1)
    for k, (y, z, a) in enumerate(((-.1, .28, .5), (.16, .52, -.5), (.0, .78, .12))):
        p.box((-.5, y, z), (1.0, .72, .09), SILVER if k % 2 else DULL, (a, 0, 0), .02)
    p.box((-.5, .42, 1.25), (1.0, .08, .95), DULL, (-.16, 0, 0), .02)
    p.box((.85, .2, 1.1), (.8, .16, 2.3), PLATE, (0, 0, -.12), .03), glyphs(p, .84, .1, 1.25, .62, 1.7, g, 9, 4, rz=-.12)
    p.box((.85, .2, .06), (1.2, .7, .14), DULL, (0, 0, -.12), .03)
    cloth = (-.5, -.02, .86)
    p.sheet(lambda u, v: Vector((cloth[0] + (u - .5) * .8, cloth[1] - .34 + v * .6, .86 - .42 * max(0, .3 - v) + .02 * math.sin(u * 14))), 10, 5, CLOTH)
    p.save("om_foldstool", (CLOTH,))


def om_props():
    """주저앉은 북쪽 방: 내려온 천장판을 받쳐 둔 버팀대. 부러진 하나 옆에 새로 깎은 것을 기대 놓았다."""
    p = Piece()
    p.box((0, .2, 2.62), (3.6, 2.2, .16), PLATE, (.05, .13, .04), .03), p.box((.3, .3, 2.84), (2.7, 1.7, .14), DULL, (.02, .2, -.1), .03)
    for x, y, h in ((-1.4, -.5, 2.68), (-1.3, .9, 2.7), (1.3, .9, 2.32)):
        pole(p, (x, y, 0), (x * .93, y, h), .12, seed=int(x * 9)), p.box((x, y, .06), (.5, .5, .12), WOOD, (0, 0, .2), .02), p.box((x * .93, y, h - .04), (.6, .34, .1), WOOD, (0, .13, 0), .02)
    pole(p, (1.35, -.55, 0), (1.5, -.75, 1.0), .12, seed=4), pole(p, (1.1, -.4, 2.3), (1.3, -.2, 1.35), .11, seed=5), pole(p, (.3, -1.4, .1), (2.4, -1.2, .12), .11, seed=6)
    heap(p, (-.2, .1, 0), .8, .6, .22, ASH, 3)
    p.save("om_props")


def om_landing():
    """둘째 참: 짐을 바꿔 지던 참. 등짐 받침 셋에 하나만 짐이 남았고 몇 층 왔는지 새긴 둥근 판이 섰다."""
    p, g = Piece(), random.Random(3)
    for k in range(3):
        x = -1.4 + k * 1.05
        p.box((x, .1, .72), (.8, .5, .1), SILVER, (0, 0, 0), .02)
        for s in (-1, 1):
            p.box((x + s * .32, .1, .35), (.09, .42, .7), DULL, (0, s * .08, 0), .02)
        p.box((x, .36, 1.05), (.8, .07, .6), DULL, (-.12, 0, 0), .02)
    p.box((-.35, .06, 1.06), (.6, .42, .56), CLOTH, (0, 0, .06), .09)
    for x in (-.52, -.18):
        p.box((x, .06, 1.06), (.06, .46, .6), ROPE, (0, 0, .06), 0)
    p.tube([(1.75, .25, 0), (1.75, .25, 1.0)], .12, DULL, n=8), p.tube([(1.75, .16, 1.6), (1.75, .32, 1.6)], .62, PLATE, n=20), ring(p, (1.75, .14, 1.6), .56, .05, SILVER)
    for k in range(9):
        a = TAU * k / 9
        glyphs(p, 1.75 + math.cos(a) * .4, .13, 1.6 + math.sin(a) * .4, .15, .15, g, 1, 1, fill=1)
    p.save("om_landing")


def om_ropewell():
    """셋째 참: 종 아래로 떨어진 추. 바닥 판이 둥글게 움푹 꺼졌고 추는 옆으로 누웠다."""
    p, g = Piece(), random.Random(4)
    flat_ring(p, (0, 0), 1.35, 1.6, 0, .1, DULL)
    for k in range(11):
        a = TAU * k / 11 + g.uniform(-.1, .1)
        p.box((math.cos(a) * 1.0, math.sin(a) * 1.0, .1), (.7, .42, .07), SILVER if k % 2 else PLATE, (0, .38, a), .01)
    prof = ((0, .1), (.15, .42), (.5, .62), (.95, .5), (1.25, .2), (1.4, .12))
    p.sheet(lambda u, v: Vector((-.55 + prof[round(v * 5)][0] * 1.2, .05 + math.cos(u * TAU) * prof[round(v * 5)][1], .62 + math.sin(u * TAU) * prof[round(v * 5)][1] + v * .16)), 16, 5, BELL)
    p.tube([(1.1, .05, .8), (1.7, -.4, .1), (2.3, .1, .05), (2.1, .8, .05), (1.4, 1.1, .05)], .06, ROPE, n=6)
    p.save("om_ropewell")


def om_upsteps():
    """뒤집힌 계단참: 천장에서 거꾸로 내려온 층계 끝. 내려선 사람이 디디라고 바닥에서 마주 쌓은 돌 셋."""
    p = Piece()
    for k in range(6):
        p.box((0, .1 + k * .34, 1.75 + k * .3), (2.0, .44, .3), SILVER if k % 2 else DULL, (0, 0, 0), .03)
    for s in (-1, 1):
        p.box((s * 1.06, .95, 2.65), (.12, 2.3, .34), PLATE, (.72, 0, 0), .03)
        for k in range(4):
            p.tube([(s * 1.06, .2 + k * .5, 1.75 + k * .44), (s * 1.06, .2 + k * .5, 1.15 + k * .44)], .035, SILVER, n=6)
        p.tube([(s * 1.06, .1, 1.1), (s * 1.06, 1.8, 2.55)], .05, DULL, n=6)
    for k in range(3):
        stone(p, (0, -.35 + k * .1, .16 + k * .27), (1.7 - k * .35, 1.2 - k * .2, .3), 10 + k, 5 * k, .06, "mono_stone")
    p.save("om_upsteps")


def om_mirrorlamp():
    """거꾸로 선 회랑: 위아래가 같은 등. 서 있는 등과 매달린 등이 심지를 맞대고, 둘 사이만 비었다."""
    p = Piece()
    for s, z in ((1, 0), (-1, 3.4)):
        Z = lambda v: z + s * v
        p.box((0, 0, Z(.1)), (1.2, 1.2, .2), DULL, (0, 0, .78), .04), p.box((0, 0, Z(.27)), (.8, .8, .16), SILVER, (0, 0, .78), .03)
        p.tube([(0, 0, Z(.3)), (0, 0, Z(.8)), (0, 0, Z(1.1))], .13, PLATE, n=10), p.tube([(0, 0, Z(1.1)), (0, 0, Z(1.32))], .2, SILVER, n=12, taper=1.9)
        p.tube([(0, 0, Z(1.3)), (0, 0, Z(1.46))], .05, "ember_heart" if s > 0 else DARK, n=6, taper=.5)
    for k in range(4):
        a = TAU * k / 4
        p.tube([(math.cos(a) * .7, math.sin(a) * .7, .2), (math.cos(a) * .78, math.sin(a) * .78, 1.7), (math.cos(a) * .7, math.sin(a) * .7, 3.2)], .04, DULL, n=6)
    p.save("om_mirrorlamp")


def om_footrests():
    """왕들의 자리: 앉은 왕들의 발받침. 일곱을 줄지어 두었는데 마지막 하나는 이름 새길 자리가 비었다."""
    p, g = Piece(), random.Random(7)
    p.box((0, 0, .06), (4.4, 1.3, .12), DULL, (0, 0, 0), .03)
    for k in range(7):
        x = -1.86 + k * .62
        p.box((x, .1, .28), (.5, .62, .32), SILVER if k < 6 else WOOD, (.12, 0, 0), .04)
        if k < 6:
            glyphs(p, x, -.24, .3, .36, .2, g, 1, 3)
            for s in (-1, 1):
                p.box((x + s * .1, .12, .45), (.13, .34, .03), DARK, (.12, 0, 0), .01)
    p.tube([(1.86, .1, .47), (1.6, .3, .47)], .02, IRON, n=5)
    p.save("om_footrests")


def om_bier():
    """내려앉은 쉼 방: 관을 내려놓고 쉬던 돌 받침. 멜 끈 여섯을 풀어 가지런히 걸어 두었다."""
    p = Piece()
    for x in (-1.15, 1.15):
        p.box((x, .1, .35), (.5, 1.2, .7), PLATE, (0, 0, 0), .04), p.box((x, .1, .74), (.66, 1.4, .1), SILVER, (0, 0, 0), .02)
    p.box((0, .1, .84), (3.0, .16, .12), DULL, (0, .05, 0), .02), p.box((.1, .55, .82), (2.9, .16, .12), DULL, (0, -.03, .04), .02)
    for k in range(6):
        x = -.62 + k * .25
        p.tube([(x, .02, .92), (x, -.08, .9), (x + .02, -.1, .4), (x, -.06, .16)], .035, LINEN, n=5), p.tube([(x, .2, .92), (x, .28, .5)], .035, LINEN, n=5)
    stone(p, (-1.9, .5, .18), (.9, .7, .4), 5, 20, .1, "mono_stone"), p.tube([(-1.9, .5, .4), (-1.9, .5, .62)], .16, DULL, n=10)
    p.save("om_bier")


def om_kneel():
    """기단 어귀: 기단으로 내려가기 전 무기를 두던 돌. 검 다섯이 날을 아래로 꽂혔고 하나는 자루만 남았다."""
    p = Piece()
    stone(p, (0, .1, .3), (3.0, .9, .65), 6, 0, .05, "mono_stone"), p.box((0, .1, .66), (2.8, .7, .08), DULL, (0, 0, 0), .02)
    for k in range(6):
        x, t = -1.15 + k * .46, (.06, -.05, .1, .02, -.09, .04)[k]
        h = 1.0 if k != 4 else .0
        if h:
            p.box((x + t * .4, .1, 1.1), (.1, .03, .85), "alloy_worn", (0, t, 0), .01)
        z = 1.55 if h else .78
        p.box((x + t * .85 * (h and 1), .1, z), (.36, .07, .06), IRON, (0, t, 0), .01), p.tube([(x + t * .9 * (h and 1), .1, z), (x + t * 1.2 * (h and 1), .1, z + .32)], .035, ROPE, n=6)
    p.save("om_kneel")


def om_jack():
    """받치던 층: 기단을 떠받치던 누름쇠. 굵은 나사가 끝까지 올라갔고 윗판이 눌려 휘었다."""
    p = Piece()
    p.box((0, 0, .15), (2.0, 1.6, .3), DULL, (0, 0, 0), .05), p.tube([(0, 0, .3), (0, 0, .95)], .62, PLATE, n=16, taper=.8)
    p.tube([(0, 0, .9), (0, 0, 2.3)], .27, SILVER, n=14)
    for k in range(11):
        p.tube([(0, 0, 1.0 + k * .115), (0, 0, 1.05 + k * .115)], .32, DULL, n=14)
    wheel(p, (0, 0, 1.0), .95, "z", IRON, 6, .05)
    p.sheet(lambda u, v: Vector(((u - .5) * 2.6, (v - .5) * 1.8, 2.42 - .5 * abs(u - .5) ** 1.6)), 12, 4, SILVER), p.sheet(lambda u, v: Vector(((u - .5) * 2.6, (v - .5) * 1.8, 2.28 - .5 * abs(u - .5) ** 1.6)), 12, 4, DULL)
    chain(p, (.9, -.7, .1), (1.7, -.9, .1), .1, .03)
    p.save("om_jack", (SILVER, DULL))


ALL = {k: v for k, v in list(globals().items()) if k.startswith("om_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
