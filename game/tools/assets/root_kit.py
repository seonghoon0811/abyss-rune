"""샘굴의 보스 「뿌리의 어미 짐승」 싸움에 서는 뿌리 기둥 둘(시트 05 보스_고유규칙 「새끼가 우는 자리」).

천장에서 내려온 뿌리와 땅에서 오른 뿌리가 한데 꼬여 굳은 기둥이라 들이받아도 한 번은 버틴다.
    ro_pillar  온전한 기둥(높이 5.2m)
    ro_stump   두 번 받혀 부러진 밑동

    /tmp/bv/bin/python tools/assets/root_kit.py [이름…]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from forest_kit import BARK, LEAF, LUMEN, MOSS, SOIL, TORN, Piece, Vector, heap, leaves, limb  # noqa: E402


def _strands(p, g, top, n=7, torn=False):
    for i in range(n):
        a0 = math.tau * i / n
        turn = 2.1 + g.uniform(-.25, .25)
        h = top * g.uniform(.62, 1.05) if torn else top
        q = []
        for k in range(9):
            t = k / 8
            z = -.3 + (h + .3) * t
            u = z / 5.2
            r = .46 + .75 * max(0.0, .28 - u) ** 1.1 * 2.4 + (.9 * max(0.0, u - .72) * 1.9 if not torn else 0) + .05 * math.sin(k * 1.9 + i)
            a = a0 + turn * u
            q.append((math.cos(a) * r, math.sin(a) * r, z))
        limb(p, q, g.uniform(.24, .34), g.uniform(.13, .2), n=8, moss=.8 if i % 2 == 0 else 0, seed=i * 1.3, thick=.07)
        if torn:                                                       # 부러진 끝: 허연 속살이 가시처럼 갈라졌다
            e = Vector(q[-1])
            for j in range(4):
                d = Vector((g.uniform(-.14, .14), g.uniform(-.14, .14), g.uniform(.22, .5)))
                p.tube([e - Vector((0, 0, .08)), e + d], .06, TORN, n=4, taper=.15)


def ro_pillar():
    p, g = Piece(), random.Random(70)
    _strands(p, g, 5.2)
    for i in range(8):                                                 # 바닥으로 퍼진 잔뿌리
        a = math.tau * i / 8 + g.uniform(-.2, .2)
        L = g.uniform(1.0, 1.6)
        limb(p, [(math.cos(a) * .5, math.sin(a) * .5, .5), (math.cos(a) * .95, math.sin(a) * .95, .2), (math.cos(a + .2) * L, math.sin(a + .2) * L, -.12)], .15, .05, n=6, moss=.6 if i % 3 == 0 else 0, seed=i + 20)
    heap(p, (0, 0, -.06), 1.25, 1.2, .3, SOIL, 71, 0, 16, 4)
    for i in range(6):
        a = math.tau * i / 6 + .3
        r, z = 1.0, g.uniform(3.6, 4.6)
        q = [(math.cos(a) * r, math.sin(a) * r, z), (math.cos(a) * r * 1.05, math.sin(a) * r * 1.05, z - .5), (math.cos(a) * r, math.sin(a) * r, z - g.uniform(.8, 1.3))]
        p.tube(q, .025, BARK, n=4, taper=.4)
        leaves(p, q, 3, .22, LUMEN if i % 2 else LEAF, i + 80)
    p.save("ro_pillar", both=(LUMEN, LEAF, MOSS))


def ro_stump():
    p, g = Piece(), random.Random(70)
    _strands(p, g, 1.25, torn=True)
    for i in range(8):
        a = math.tau * i / 8 + g.uniform(-.2, .2)
        L = g.uniform(1.0, 1.6)
        limb(p, [(math.cos(a) * .5, math.sin(a) * .5, .5), (math.cos(a) * .95, math.sin(a) * .95, .2), (math.cos(a + .2) * L, math.sin(a + .2) * L, -.12)], .15, .05, n=6, moss=.6 if i % 3 == 0 else 0, seed=i + 20)
    heap(p, (0, 0, -.06), 1.25, 1.2, .3, SOIL, 71, 0, 16, 4)
    for i in range(5):                                                 # 떨어져 누운 토막
        a = g.uniform(0, math.tau)
        c = Vector((math.cos(a) * g.uniform(1.2, 1.9), math.sin(a) * g.uniform(1.2, 1.9), .12))
        t = g.uniform(0, math.tau)
        d = Vector((math.cos(t), math.sin(t), .1)) * g.uniform(.4, .8)
        limb(p, [c - d, c + Vector((0, 0, .08)), c + d], .13, .09, n=7, moss=.6 if i % 2 else 0, seed=i + 50)
    p.save("ro_stump", both=(MOSS,))


ALL = (ro_pillar, ro_stump)

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
