"""왕의 길 역참(12-23 성훈 님 「뭔 배경이야? 퀄리티 처참해」): 짐승을 갈아 매고 소식을 넘기던 자리라는 것이 한눈에 보이게.

ps_stalls   짐승 매던 칸 다섯: 고대 합금 갈비에 판지붕을 얹었다. 오른쪽 두 칸은 지붕이 내려앉았다. 칸마다 돌 구유
ps_mast     소식 기둥: 돌 받침 위 합금 기둥에 둥근 등판 셋. 켜진 수로 다음 역참에 알렸다. 모두 꺼졌고 하나는 매달려 있다
ps_gate     역참 문: 통돌 두 기둥과 부러져 걸린 들보, 옆에 짐 무게를 재던 돌 저울대
ps_trough   긴 돌 물통. 바닥에 진흙만 남았다

    python3 tools/assets/station_kit.py
"""
import math
import os
import random
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mono_kit as M  # noqa: E402
from army_kit import Piece  # noqa: E402
from mono_kit import R, T, block  # noqa: E402

WOOD, PLANK, RIB, IRON, STONE, GLASS, DIRT, ROPE = "ruin_wood", "roof_slate", "alloy_worn", "lamp_iron", "mono_stone", "levy_dead_glass", "ruin_dirt", "tent_rope"


def stone(p, m, size, seed, **kw):
    k = p._m(STONE)
    block(p.bm, m, size, seed, mat=k, **kw)


def trough_at(p, x, y, ln, seed, yaw=0):
    m = T((x, y, 0)) @ R(yaw, "Z")
    for dy, sx, sy in ((.3, ln / 2, .085), (-.3, ln / 2, .085)):
        stone(p, m @ T((0, dy, .32)), (sx, sy, .34), seed + int(dy > 0), step=.34, rough=.025, cuts=2)
    for dx in (-1, 1):
        stone(p, m @ T((dx * (ln / 2 - .08), 0, .32)), (.09, .3, .33), seed + 3 + dx, step=.34, rough=.02, cuts=1)
    p.box((x, y, .2), (ln - .2, .5, .16) if not yaw else (ln - .2, .5, .16), DIRT, rot=(0, 0, math.radians(yaw)), bevel=0)


def stalls():
    p = Piece()
    r = random.Random(4)
    n, w, dep = 5, 2.3, 3.6
    x0 = -n * w / 2
    for i in range(n + 1):                                            # 갈비: 뒤 기둥에서 휘어 앞으로 내민다
        x = x0 + i * w
        down = i >= 4
        top = 2.95 if not down else 1.5
        pts = [(x, dep / 2, 0), (x, dep / 2, 1.9 if not down else 1.2), (x, dep / 2 - .5, top - .25), (x, .3, top), (x, -dep / 2, top - .45 - (.55 if down else 0))]
        p.tube(pts, .085, RIB, 6)
        if not down:
            p.box((x, -dep / 2 + .1, 1.2), (.16, .16, 2.4), WOOD, rot=(0, r.uniform(-.03, .03), 0))
        if i < n:                                                     # 칸막이 난간
            for z in (.55, 1.05):
                if r.random() < .85:
                    p.box((x, .35, z), (.09, 2.5, .13), WOOD, rot=(r.uniform(-.05, .05), 0, 0))
    for z in range(5):                                                # 뒷벽: 가로 판자, 군데군데 빠졌다
        for i in range(n):
            if r.random() < .82:
                p.box((x0 + (i + .5) * w, dep / 2 + .05, .28 + z * .4), (w + r.uniform(-.1, .12), .06, .35), WOOD, rot=(0, r.uniform(-.02, .02), 0))
    for i in range(n):                                                # 지붕 판돌: 겹쳐 얹었고 이 빠졌다
        for j in range(4):
            down = i >= 3
            if r.random() < (.12 if not down else .45):
                continue
            y = dep / 2 - .35 - j * .93
            z = (2.78, 3.0, 2.92, 2.68)[j] if not down else (1.55, 1.35, .98, .62)[j] - (i - 3) * .15
            tilt = (-.42, -.06, .16, .3)[j] + (.12 if down else 0)
            p.box((x0 + (i + .5) * w + r.uniform(-.05, .05), y, z), (w - .04 + r.uniform(0, .14), 1.04, .07), PLANK, rot=(tilt, r.uniform(-.03, .03) + (.16 if down else 0), r.uniform(-.03, .03)))
    for i in range(3):
        trough_at(p, x0 + (i + .5) * w, dep / 2 - .6, 1.7, 200 + i * 9)
        p.box((x0 + (i + .5) * w + r.uniform(-.3, .3), .1, .05), (1.7, 1.9, .1), "grass_dry", rot=(0, 0, r.uniform(-.2, .2)), bevel=.04)
    for x, y, a in ((3.6, -1.9, .3), (4.9, -1.4, 1.2), (2.2, -2.2, -.4)):
        p.box((x, y, .1), (1.5, .9, .07), PLANK, rot=(.05, .1, a))
    p.save("ps_stalls", (PLANK, WOOD, DIRT))


def mast():
    p = Piece()
    for i, (z, s) in enumerate(((.25, 1.15), (.72, .8))):
        stone(p, T((0, 0, z)) @ R(i * 24, "Z"), (s, s, .3), 230 + i, step=.3, rough=.06, cuts=6)
    p.tube([(0, 0, .8), (.02, 0, 3.2), (.1, 0, 6.6)], .15, RIB, 8, taper=.6)
    for z, side in ((6.2, 1), (4.95, -1), (3.7, 1)):
        c = (.09 + side * .95, 0, z)
        hang = z == 4.95
        if hang:
            c = (-.62, -.05, 4.05)
        p.tube([(.07, 0, z), (.07 + side * .5, 0, z + .05)] + ([] if hang else [(c[0], 0, z)]), .05, RIB, 5)
        rows = []
        for k in range(18):                                           # 등판 테
            a, b = math.tau * k / 18, math.tau * (k + 1) / 18
            m = (a + b) / 2
            p.box((c[0] + math.cos(m) * .56, c[1], c[2] + math.sin(m) * .56), (.21, .17, .12), RIB, rot=(0, -(m + math.pi / 2), 0), bevel=0)
        p.box(c, (.74, .06, .74), GLASS, rot=(0, .6 if hang else .2, 0), bevel=.02)
        p.box((c[0], c[1], c[2]), (.12, .2, 1.05), IRON, bevel=.02)
        if hang:
            p.tube([(-.43, 0, 5.0), (-.6, -.02, 4.6)], .03, IRON, 4)
    for a in range(3):                                                # 버팀줄
        t = a * 2.1 + .5
        p.tube([(.05, 0, 3.4), (math.cos(t) * 2.3, math.sin(t) * 2.3, 0)], .025, ROPE, 4)
        p.box((math.cos(t) * 2.3, math.sin(t) * 2.3, .12), (.1, .1, .3), WOOD)
    p.save("ps_mast", (ROPE,))


def gate():
    p = Piece()
    for s, h in ((-1, 2.0), (1, 1.75)):
        stone(p, T((s * 4.6, 0, h - .2)) @ R(-s * 1.4, "Y"), (.62, .7, h), 240 + s, step=.27, rough=.11, cuts=9, k=1.1)
        stone(p, T((s * 4.6, 0, .22)), (.95, 1.0, .3), 250 + s, step=.3, rough=.06, cuts=5)
        p.box((s * 3.95, -.1, 2.0), (.1, .5, .9), IRON)                    # 문짝 걸던 쇠
    stone(p, T((-2.9, -.05, 3.55)) @ R(17, "Y"), (2.2, .5, .36), 255, step=.3, rough=.09, cuts=6)     # 부러져 비스듬히 걸린 들보
    stone(p, T((3.3, -1.5, .4)) @ R(28, "Z") @ R(8, "Y"), (1.3, .48, .36), 256, step=.3, rough=.09, cuts=6)
    p.tube([(-6.6, -.4, 0), (-6.6, -.4, 1.9)], .11, RIB, 6)             # 짐 저울
    p.tube([(-7.7, -.4, 2.12), (-5.5, -.4, 1.72)], .06, RIB, 5)
    for x, z in ((-7.7, 2.1), (-5.5, 1.7)):
        for d in (-.28, .28):
            p.tube([(x, -.4, z), (x + d, -.4, z - 1.1)], .016, ROPE, 3)
        p.box((x, -.4, z - 1.12), (.74, .64, .05), IRON)
    stone(p, T((-5.5, -.4, .77)), (.2, .18, .16), 258, step=.4, rough=.03, cuts=2)
    p.save("ps_gate", (ROPE,))


def trough():
    p = Piece()
    trough_at(p, -1.35, 0, 2.5, 260), trough_at(p, 1.35, .08, 2.5, 270)
    stone(p, T((0, .75, .55)), (.3, .24, .62), 280, step=.3, rough=.04, cuts=4)
    p.tube([(0, .6, .95), (0, .2, 1.0), (0, .05, .8)], .05, RIB, 6)
    p.save("ps_trough", ())


if __name__ == "__main__":
    stalls(), mast(), gate(), trough()
