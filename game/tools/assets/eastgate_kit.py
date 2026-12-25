"""동쪽 관문 터에만 있는 물건 넷(ash_11). 나라의 끝을 표시하던 고대 관문: 문짝이 없고, 두 기둥 사이로 빛의 문턱을 놓아 지나는 사람을 세었다.
해가 떨어진 뒤 문턱이 꺼지자 사람들이 기둥 사이를 판돌과 수레로 막았다. 새 것은 검은 이음매 없는 돌(고대), 덧댄 것은 나무와 쇠(나중 사람)다.

    python3 tools/assets/eastgate_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import CLOTH, IRON, Piece, ROPE, SOIL, STONE, Vector, WOOD, heap, pole, stone  # noqa: E402

RING, GOLD, DARK, OLD = "ring_stone", "rune_groove_glow", "menhir_groove", "wood_torn"


def eg_pylon():
    """관문 기둥: 높이 13m. 앞으로 굽은 검은 판 셋이 겹쳐 서고, 안쪽 면에 사람을 세던 눈금 홈이 줄줄이 패였다. 꼭대기는 부러졌다."""
    p, g = Piece(), random.Random(1)
    for k, (w, d, h, off) in enumerate(((3.6, 1.1, 12.6, 0), (2.5, .9, 10.2, -.95), (1.7, .8, 7.0, -1.7))):
        def blade(u, v, w=w, d=d, h=h, off=off, k=k):
            a = u * math.tau
            sq = lambda c: math.copysign(abs(c) ** .35, c)
            t = 1 - .34 * v
            top = .55 * math.sin(a * 2 + k) * (v > .97)
            return Vector((sq(math.cos(a)) * w / 2 * t, off + sq(math.sin(a)) * d / 2 * t + 1.5 * v ** 2.2, -.4 + (h + .4) * v + top))
        p.sheet(blade, 20, 12, RING)
        p.sheet(lambda u, v, w=w, d=d, h=h, off=off: Vector(((u - .5) * w * .62, off + (v - .5) * d * .6 + 1.5, h + .22 * math.sin(u * 9) - .12)), 6, 2, STONE)
    for i in range(22):                                                # 세던 눈금: 아래쪽 여섯 줄만 아직 금빛이 남았다
        z = 1.1 + i * .38
        y = .56 * (1 - .34 * z / 12.6) + 1.5 * (z / 12.6) ** 2.2
        L = .95 if i % 5 == 0 else .5
        p.box((-.5 + L / 2, y + .02, z), (L, .07, .07), GOLD if i in (0, 3, 5) else DARK, (0, 0, 0), .01)
    for i in range(7):                                                 # 밑동을 받친 돌과 쌓인 흙
        a = math.tau * i / 7
        stone(p, (math.cos(a) * 2.5, math.sin(a) * 1.9 - .4, .15), (1.3, .9, .6), i, math.degrees(a) + 90)
    heap(p, (0, -.4, -.1), 3.1, 2.5, .35, SOIL, 3)
    p.save("eg_pylon")


def eg_bar():
    """문턱을 막은 판돌: 나중 사람들이 기둥 사이에 눕히고 쇠사슬로 맨 고대 판. 가운데가 안쪽으로 부서져 있다."""
    p, g = Piece(), random.Random(2)
    for i, (x, z, w, r) in enumerate(((-2.6, .7, 2.6, 4), (2.5, .75, 2.7, -5), (-2.4, 2.0, 2.3, -3), (2.7, 2.0, 2.1, 6), (.1, .3, 2.2, 14))):
        p.box((x, g.uniform(-.15, .15), z), (w, .7, 1.2), RING, (0, math.radians(r), math.radians(g.uniform(-4, 4))), .06)
    for x in (-3.9, 3.9):
        pole(p, (x, .7, -.3), (x * .97, .5, 3.4), .17, seed=int(x))
        p.tube([(x, .55, 2.6), (x * .6, .62, 1.9), (x * .25, .6, 1.4 if x > 0 else 1.1)], .06, IRON, n=5)
    pole(p, (-4.2, .6, 1.5), (-.9, .75, 1.0), .11, OLD, 7), pole(p, (4.2, .6, 1.5), (1.2, .8, .8), .11, OLD, 8)
    for i in range(6):
        stone(p, (g.uniform(-1.4, 1.4), g.uniform(-2.0, -.8), .1), (g.uniform(.4, .9), g.uniform(.4, .7), g.uniform(.3, .5)), 20 + i, g.uniform(0, 90), mat=RING)
    p.save("eg_bar")


def eg_queue():
    """줄을 서다 버린 짐수레: 굴대가 내려앉았고 짐 위에 천막을 쳐 며칠을 났다. 옆에 줄 세우던 번호 말뚝."""
    p, g = Piece(), random.Random(3)
    for x in (-1.1, 1.1):
        pole(p, (x * .72, -2.2, .75), (x * .72, 2.4, .45), .09, seed=int(x * 5))
    for i in range(7):
        y = -1.9 + i * .62
        p.box((0, y, .84 - y * .065), (1.9, .52, .07), WOOD if i % 3 else OLD, (math.radians(-4), 0, math.radians(g.uniform(-3, 3))), .01)
    for x, y, s in ((-1.12, -1.0, 1), (1.12, -1.0, 1), (1.5, 1.5, 0)):
        c = Vector((x, y, .55 if s else .1))
        ring = [c + (Vector((0, math.cos(a), math.sin(a))) if s else Vector((math.cos(a), math.sin(a), .12 * math.cos(a)))) * .58 for a in (math.tau * k / 14 for k in range(15))]
        p.tube(ring, .06, WOOD, n=5)
        for k in range(0, 14, 2):
            p.tube([c, ring[k]], .035, WOOD, n=4)
    for x, y, z, w in ((-.4, -1.2, 1.15, .8), (.45, -1.1, 1.1, .7), (0, -.3, 1.15, .9)):
        p.box((x, y, z), (w, .7, .6), OLD, (0, 0, g.uniform(-.2, .2)), .02)
    p.sheet(lambda u, v: Vector(((u - .5) * 2.7, -1.7 + v * 3.1, 2.15 - 1.15 * abs(u - .5) * 2 - .35 * v + .1 * math.sin(u * 14 + v * 5))), 12, 8, CLOTH)
    pole(p, (0, -1.7, .8), (0, -1.75, 2.2), .05, seed=5), pole(p, (0, 1.4, 0), (.05, 1.35, 1.85), .05, seed=6)
    pole(p, (-1.9, 1.7, -.2), (-1.95, 1.7, 1.3), .07, seed=9)
    p.box((-1.95, 1.62, 1.05), (.5, .05, .34), OLD, (0, 0, 0), .01)
    for i in range(4):
        p.box((-2.1 + i * .1, 1.58, 1.05), (.025, .02, .2), DARK, (0, 0, 0), .002)
    p.tube([(-1.95, 1.7, .8), (-.8, 2.1, .3), (.6, 2.3, .12), (1.9, 2.0, .05)], .025, ROPE, n=4)
    p.save("eg_queue", both=(CLOTH,))


def eg_ledger():
    """지난 사람을 새기던 낮은 돌상: 둥근 윗면에 칸이 돌아가며 패였고, 마지막 칸 셋은 손톱으로 긁은 자국이다."""
    p, g = Piece(), random.Random(4)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * (1.5 - .5 * math.sin(v * math.pi)), math.sin(u * math.tau) * (1.5 - .5 * math.sin(v * math.pi)), -.2 + v * 1.15)), 18, 6, RING)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * 1.5 * v, math.sin(u * math.tau) * 1.5 * v, .95 - .06 * (1 - v))), 18, 3, RING)
    for i in range(16):
        a = math.tau * i / 16
        p.tube([(math.cos(a) * r, math.sin(a) * r, .955) for r in (.7, 1.38)], .022, GOLD if i in (4, 5) else DARK, n=4)
    for i in range(3):
        stone(p, (1.6 + i * .3, -1.2 + i * .7, .1), (.6, .5, .4), i, i * 40)
    p.save("eg_ledger")


ALL = (eg_pylon, eg_bar, eg_queue, eg_ledger)

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
