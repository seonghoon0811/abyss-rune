"""서쪽 길과 골짜기에만 있는 물건 둘(12-24, 시트 09 q_c01·q_c02).

  fw_post 옛길 기둥: 길잡이들이 등을 걸던 쇠기둥. 등은 떼어 가고 못만 남았다.
  fw_hut 골짜기 움막: 성채를 나온 병사가 수레 널과 제 방패로 지은 움막. 앞은 -Y.

    python3 tools/assets/west_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, ROPE, Vector, pole, stone  # noqa: E402
from heama_kit import CLOTH, GROOVE, IRON, WOOD, mass  # noqa: E402


def fw_post():
    p = Piece()
    mass(p, (0, 0, -.2), (.9, .9, .6), .1, seed=3)
    p.box((.02, 0, 1.75), (.24, .24, 2.8), IRON, (0, .025, .1), .03)
    p.box((.06, 0, 3.2), (.4, .4, .16), IRON, (0, .025, .1), .03)
    for z in (2.72, 2.5):
        p.tube([(.04, -.1, z), (.05, -.36, z + .03)], .026, IRON, n=5)                 # 등을 걸던 못 둘
    for k in range(4):
        p.box((-.045 + k * .045, -.135, 1.5), (.016, .02, .24), GROOVE, (0, 0, .1), 0)  # 몇째 기둥인지 센 금
    p.tube([(.05, -.34, 2.74), (.09, -.36, 2.45), (.04, -.35, 2.2)], .014, ROPE, n=4)   # 잘린 끈
    p.save("fw_post")


def fw_hut():
    p, g = Piece(), random.Random(5)
    for s in (-1, 1):
        for y in (-1.3, 1.5):
            pole(p, (s * 1.9, y, -.2), (s * 1.7, y, 1.7), .09, seed=int(s * 3 + y))
        for k in range(7):
            p.box((s * 1.95, 0, .16 + k * .24), (.07, 3.0 + g.uniform(-.2, .3), .21), WOOD, (g.uniform(-.03, .03), s * -.06, g.uniform(-.02, .02)), .015)
    for k in range(7):
        p.box((0, 1.6, .16 + k * .24), (3.8, .07, .21), WOOD, (0, g.uniform(-.02, .02), 0), .015)
    pole(p, (0, -1.6, 2.55), (0, 1.9, 2.5), .08, seed=9)
    for s in (-1, 1):                                                                 # 지붕: 널 위에 여섯째 성채의 긴 방패를 뒤집어 덮었다
        p.box((s * 1.12, .1, 2.08), (2.5, 3.4, .06), WOOD, (0, s * .42, 0), .02)
        for k in range(3):
            p.box((s * 1.1, -1.05 + k * 1.15, 2.17), (1.7, .9, .07), IRON, (.03 * (k - 1), s * .42, 0), .05), p.box((s * 1.1, -1.05 + k * 1.15, 2.23), (.34, .3, .06), IRON, (0, s * .42, .2), .05)
    p.box((-1.15, -1.32, .9), (1.4, .07, 1.7), WOOD, (0, 0, 0), .02)
    p.sheet(lambda u, v: Vector((-.4 + u * 1.75, -1.4 - .06 * math.sin(u * 9), 1.95 - v * 1.75)), 9, 5, CLOTH)
    p.box((1.55, -1.32, .9), (.6, .07, 1.7), WOOD, (0, 0, 0), .02)
    for i in range(7):
        a = math.pi * (.95 + i * .18)
        stone(p, (math.cos(a) * 2.7, math.sin(a) * 2.2, .05), (.5, .4, .34), 60 + i, i * 50)
    p.save("fw_hut", both=(CLOTH,))


ALL = {k: v for k, v in list(globals().items()) if k.startswith("fw_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
