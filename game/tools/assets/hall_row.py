"""넓힌 4·5막 던전의 방을 나누는 큰 줄 물건 스물넷(12-25). 폭 5~6m, 앞은 -Y. 줄지어 세우는 곳은 tools/maps/grow.py의 _rows.

방이 두 배로 커지자 벽에 기댄 것과 바닥의 작은 것만으로는 가운데가 텅 비었다. 그 방에서 하던 일이 곧 칸막이가 되게 한다.
  hr_t_ 왕실 묘역: 백성마다 관 하나라 관이 벽을 이룬다.   hr_f_ 거상 공장: 붓고 누르고 거는 틀.
  hr_c_ 저수조: 식히는 통과 관.   hr_a_ 수로: 물을 나르고 막던 돌.   hr_s_ 성소: 끈 등을 걸고 무릎 꿇던 자리.   hr_m_ 대성당: 뽑힌 룬 자리와 의자.

    python3 tools/assets/hall_row.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import ring  # noqa: E402
from field_kit import IRON, Piece, SOIL, Vector, WOOD, heap, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from own_bulwark import wheel  # noqa: E402
from own_floor import cloth  # noqa: E402
from own_rift import roll  # noqa: E402
from rift_kit import shard  # noqa: E402

TAU, V = math.tau, Vector
TB, LID, GRV, DARK = "tb_stone", "tb_lid", "menhir_groove", "den_dark"
CG, BRASS, SOOT, HEART = "cg_stone", "cg_brass", "cg_soot", "ember_heart"
ICE, FROST = "cs_ice", "cg_frost"
WET, ALLOY, CHALK = "under_rock", "alloy_worn", "chalk_line"
GS, STALK, HOOD, PARCH = "gl_soot", "char_stalk", "kp_hood", "parchment"
SIL, DULL, PLT = "ms_silver", "ms_dull", "ms_plate"


def coffin(p, x, y, z, w=1.55, d=.78, h=.55, yaw=0.0, lid=0.0, tilt=0.0, seed=0):
    """돌관 하나: 옆면에 이름 홈 한 줄, 뚜껑은 lid만큼 밀려 있다."""
    c, s = math.cos(yaw), math.sin(yaw)
    p.box((x, y, z + h / 2), (w, d, h), TB, (0, tilt, yaw), .03)
    p.box((x + s * d * .5 * 1.004, y - c * d * .5 * 1.004, z + h * .55), (w * .62, .02, .07), GRV, (0, tilt, yaw), 0)
    if lid > .2:
        p.box((x, y, z + h + .004), (w * .86, d * .72, .01), DARK, (0, tilt, yaw), 0)
    p.box((x + c * lid - s * lid * .3, y + s * lid + c * lid * .3, z + h + .07), (w * 1.04, d * 1.06, .13), LID, (0, tilt + lid * .06, yaw + lid * .25), .035)


# ================================================================ 왕실 묘역
def hr_t_tier():
    """관 선반: 세 칸 두 층. 한 관은 앞으로 반쯤 끌려 나왔고 한 칸은 비었다."""
    p = Piece()
    p.box((0, 0, .1), (5.6, 1.5, .2), TB, (0, 0, 0), .04)
    for x in (-2.7, -.9, .9, 2.7):
        p.box((x, .05, 1.2), (.24, 1.3, 2.1), TB, (0, 0, 0), .04)
    p.box((0, .05, 1.2), (5.6, 1.3, .16), TB, (0, 0, 0), .03), p.box((0, .05, 2.32), (5.8, 1.5, .22), LID, (0, .006, 0), .06), p.box((0, .66, 1.2), (5.4, .1, 2.1), TB, (0, 0, 0), 0)
    for i, x in enumerate((-1.8, 0, 1.8)):
        if i != 1:
            coffin(p, x, 0 if i else -.55, .2, 1.4, .85)
        if i != 2:
            coffin(p, x, 0, 1.28, 1.4, .85)
    p.box((1.8, .58, 1.75), (1.5, .04, .9), DARK, (0, 0, 0), 0), p.box((0, .58, .7), (1.5, .04, .9), DARK, (0, 0, 0), 0)
    p.box((2.0, -1.15, .07), (1.45, .8, .13), LID, (0, 0, .4), .035)
    p.save("hr_t_tier")


def hr_t_steps():
    """식구 자리: 낮은 단 셋에 관 셋. 단마다 이름판이 서 있고 맨 윗자리 뚜껑만 밀려 있다."""
    p = Piece()
    for k, (x, h) in enumerate(((-1.85, .3), (0, .65), (1.85, 1.0))):
        p.box((x, .1, h / 2), (1.84, 1.7, h), TB, (0, 0, 0), .04)
        coffin(p, x, -.1, h, 1.5, .8, lid=.42 if k == 2 else 0)
        p.box((x, .8, h + .75), (1.1, .18, 1.5), LID, (-.03 * k, 0, 0), .05)
        for r in range(4):
            p.box((x - .05 * r, .7, h + 1.2 - r * .22), (.75 - .1 * (r % 3), .02, .06), GRV, (0, 0, 0), 0)
    p.save("hr_t_steps")


def hr_t_fallen():
    """무너진 관 선반: 위층이 한쪽으로 주저앉아 관이 미끄러져 내렸다."""
    p, g = Piece(), random.Random(3)
    p.box((0, 0, .1), (5.4, 1.5, .2), TB, (0, 0, 0), .04)
    p.box((-2.55, .05, 1.2), (.26, 1.3, 2.1), TB, (0, 0, 0), .04), p.box((-.8, .05, 1.0), (.24, 1.3, 1.7), TB, (0, .05, 0), .04), p.box((1.0, .1, .5), (.24, 1.2, .8), TB, (0, -.12, 0), .05)
    p.box((-.4, .05, 1.62), (4.4, 1.3, .18), TB, (0, .28, 0), .03)
    coffin(p, -1.7, 0, .2, 1.4, .85), coffin(p, -1.5, 0, 2.02, 1.4, .85, tilt=.28)
    coffin(p, 1.7, -.75, .06, 1.5, .85, .5, .5, .55), coffin(p, .2, -1.05, .02, 1.4, .8, .5, -.35)
    for k in range(14):
        x = g.uniform(.4, 2.9)
        stone(p, (x, g.uniform(-.6, .8), .1 + .2 * g.random()), (g.uniform(.25, .7), g.uniform(.2, .5), g.uniform(.15, .4)), k, g.uniform(0, 180), .1, TB if k % 3 else LID)
    p.save("hr_t_fallen")


def hr_t_names():
    """이름 벽: 관을 못 받은 이들의 이름판. 몇은 떼어 가 빈 칸만 남았다."""
    p, g = Piece(), random.Random(9)
    p.box((0, .15, .14), (5.7, 1.0, .28), TB, (0, 0, 0), .05), p.box((0, .3, 1.35), (5.4, .5, 2.2), TB, (0, 0, 0), .04), p.box((0, .28, 2.52), (5.7, .75, .2), LID, (0, -.008, 0), .05)
    for r in range(4):
        for k in range(9):
            x, z = -2.36 + k * .59, 2.14 - r * .5
            if g.random() < .22:
                p.box((x, .045, z), (.5, .02, .4), DARK, (0, 0, 0), 0)
                continue
            p.box((x, .02, z), (.51, .1, .42), LID, (0, g.uniform(-.02, .02), 0), .02)
            for q in range(2):
                p.box((x - .03 * q, -.034, z + .07 - q * .14), (.34 - .08 * q, .012, .045), GRV, (0, 0, 0), 0)
    for k in range(5):
        p.box((-2 + k * .95 + g.uniform(-.2, .2), -.55, .05), (.5, .4, .08), LID, (g.uniform(-.1, .1), 0, g.uniform(0, 3)), .02)
    p.save("hr_t_names")


# ================================================================ 거상 공장
def hr_f_pour():
    """붓는 틀: 두 기둥 사이에 쇳물 도가니가 기울어 멎었다. 밑 거푸집에 굳은 쇳물이 남았다."""
    p = Piece()
    for s in (-1, 1):
        p.box((s * 2.35, .1, .2), (1.0, 1.5, .4), CG, (0, 0, 0), .06), p.box((s * 2.35, .1, 2.1), (.5, .6, 3.5), CG, (0, 0, 0), .06)
        ring(p, (s * 2.05, .1, 2.6), .42, .09, BRASS, 18, "x")
    p.box((0, .1, 3.85), (5.4, .7, .42), CG, (0, 0, 0), .07)
    p.tube([(-2.0, .1, 2.6), (2.0, .1, 2.6)], .13, IRON, n=10)
    p.tube([(0, .5, 1.75), (0, .3, 2.05), (0, -.05, 2.6), (0, -.25, 2.95)], .95, SOOT, n=20), p.tube([(0, -.25, 2.95), (0, -.36, 3.12)], 1.06, BRASS, n=20), p.tube([(0, -.36, 3.12), (0, -.37, 3.14)], .84, DARK, n=20)
    p.box((0, -.75, .3), (2.6, 1.2, .6), CG, (0, 0, 0), .05), p.box((0, -.75, .61), (2.1, .75, .02), SOOT, (0, 0, 0), 0)
    p.tube([(0, -.95, 2.6), (.04, -.92, 1.5), (0, -.85, .62)], .1, SOOT, n=8, taper=1.5)
    p.save("hr_f_pour")


def hr_f_finger():
    """손가락 맞추는 대: 거상의 손가락 다섯이 크기대로 누워 있고 마디 하나가 빠져 있다."""
    p = Piece()
    p.box((0, 0, .45), (5.6, 1.7, .14), CG, (0, 0, 0), .04)
    for x in (-2.4, 0, 2.4):
        p.box((x, 0, .2), (.4, 1.4, .4), CG, (0, 0, 0), .04)
    for k in range(5):
        x, r = -2.15 + k * 1.05, .26 + .05 * k
        for j in range(3):
            if (k, j) == (3, 1):
                continue
            y = -.62 + j * .55
            p.tube([(x, y - .2, .52 + r), (x, y + .2, .52 + r)], r * (1.05 - .06 * (2 - j)), SOOT, n=14), ring(p, (x, y + .26, .52 + r), r * .86, .05, BRASS, 16, "y")
        p.tube([(x, -.84, .52 + r), (x, -1.02, .5 + r)], r * .95, BRASS, n=14, taper=.5)
    p.tube([(1.0, -1.35, .33), (1.35, -1.2, .33)], .38, SOOT, n=14)
    p.box((2.5, .95, 1.5), (.18, .18, 2.2), IRON, (0, 0, 0), .02), p.box((1.5, .95, 2.55), (2.2, .16, .16), IRON, (0, 0, 0), .02), chain(p, (.7, .95, 2.5), (.7, .75, 1.35), .12, .035)
    p.save("hr_f_finger")


def hr_f_press():
    """판 누르는 틀: 네 기둥에 걸린 돌덩이가 반쯤 내려온 채 멎었고 밑판에 손바닥 판이 물려 있다."""
    p = Piece()
    p.box((0, .1, .35), (4.6, 1.9, .7), CG, (0, 0, 0), .07)
    for x in (-1.95, 1.95):
        for y in (-.6, .8):
            p.tube([(x, y, .6), (x, y, 3.7)], .16, BRASS, n=12), p.tube([(x, y, 3.6), (x, y, 3.9)], .27, IRON, n=6)
    p.box((0, .1, 3.4), (4.7, 1.9, .36), CG, (0, 0, 0), .07), p.box((0, .1, 1.95), (4.5, 1.8, .85), SOOT, (0, .035, 0), .08)
    p.tube([(0, .1, 2.3), (0, .1, 4.1)], .34, IRON, n=14), wheel(p, (0, .1, 4.15), .95, "z", IRON, 6, .08)
    p.box((0, -.1, .76), (2.4, 1.5, .12), ALLOY, (0, 0, .06), .03)
    for k in range(4):
        p.box((-.75 + k * .5, -1.0, .76), (.34, .7, .1), ALLOY, (.0, 0, .06), .03)
    p.save("hr_f_press")


def hr_f_rack():
    """고리 걸이: 관절 고리를 크기대로 건 틀. 가장 큰 고리는 떨어져 기대 섰다."""
    p = Piece()
    for x in (-2.7, 0, 2.7):
        p.box((x, .25, 1.6), (.26, .3, 3.2), CG, (0, 0, 0), .04), p.box((x, .1, .1), (.6, 1.3, .2), CG, (0, 0, 0), .04)
    for z in (1.5, 3.0):
        p.box((0, .22, z), (5.7, .22, .2), IRON, (0, 0, 0), .03)
    for k, (x, z, r) in enumerate(((-2.0, 2.55, .42), (-1.0, 2.45, .5), (.8, 2.4, .56), (1.95, 2.35, .6), (-1.9, .95, .5), (-.75, .9, .56), (.85, .85, .6))):
        ring(p, (x, -.02 - .02 * (k % 2), z), r, .11, BRASS if k % 3 else SOOT, 24, "y"), p.box((x, .02, z + r), (.12, .3, .1), IRON, (0, 0, 0), 0)
    for t in range(1):
        pts = [(2.0 + math.cos(a) * .95, -.75 + math.sin(a) * .28, 1.02 + math.sin(a) * .92) for a in (TAU * i / 26 for i in range(27))]
        p.tube(pts, .15, SOOT, n=8)
    p.save("hr_f_rack")


# ================================================================ 저수조
def _icicles(p, x0, x1, y, z, n, seed, ln=.7):
    g = random.Random(seed)
    for k in range(n):
        x, h = x0 + (x1 - x0) * (k + g.random() * .6) / n, ln * g.uniform(.3, 1)
        p.tube([(x, y, z + .05), (x + g.uniform(-.03, .03), y, z - h)], .05 + h * .07, ICE, n=6, taper=.08)


def hr_c_tank():
    """식히는 통 셋: 얼음이 배를 밀어 올려 하나는 테가 터졌다."""
    p = Piece()
    p.box((0, .1, .12), (5.7, 1.9, .24), CG, (0, 0, 0), .05)
    for k, x in enumerate((-1.85, 0, 1.85)):
        h = (2.4, 2.7, 2.1)[k]
        p.tube([(x, .1, .2), (x, .1, .5), (x, .1, h * .55), (x, .1, h)], .82, CG if k != 1 else ALLOY, n=20)
        for z in (.45, h * .5, h - .12):
            if (k, z) != (2, h * .5):
                ring(p, (x, .1, z), .84, .06, BRASS, 24, "z")
        p.tube([(x, .1, h - .02), (x, .1, h + (.05, .12, .5)[k]), (x, .1, h + (.08, .2, .85)[k])], .72, ICE, n=16, taper=.7)
        _icicles(p, x - .7, x + .7, -.68, h - .15, 7, k)
    for k in range(5):
        shard(p, (2.3 + .1 * k, -.8 - .08 * k, .0), .7 + .12 * k, .16, .5, 4.3 + k * .35, ICE, seed=k)
    p.save("hr_c_tank")


def hr_c_pipes():
    """언 관 다발: 오르내리는 굽은 관 여섯. 가운데 관이 터져 물이 솟은 모양 그대로 얼었다."""
    p = Piece()
    p.box((0, .4, .2), (5.6, 1.1, .4), CG, (0, 0, 0), .05)
    for k in range(6):
        x, top = -2.35 + k * .94, 2.5 + .35 * (k % 3)
        if k == 3:
            p.tube([(x, .3, .3), (x, .3, 1.4)], .24, ALLOY, n=12), p.tube([(x, .3, 1.35), (x - .1, 0, 1.9), (x - .15, -.5, 2.2), (x - .1, -.95, 1.6), (x, -1.15, .05)], .3, ICE, n=10, taper=1.5)
            continue
        p.tube([(x, .3, .3), (x, .3, top - .3), (x, .38, top - .08), (x, .6, top), (x, 1.0, top)], .24, ALLOY, n=12)
        for z in (.7, 1.7):
            ring(p, (x, .3, z), .26, .05, IRON, 14, "z")
    p.box((0, .12, 1.2), (5.5, .1, .24), IRON, (0, 0, 0), .02), _icicles(p, -2.6, 2.6, .06, 1.12, 20, 4, .55)
    p.save("hr_c_pipes")


def hr_c_fins():
    """식힘 날개: 얇은 돌판 열넷이 촘촘히 섰다. 사이마다 서리가 차고 셋이 부러졌다."""
    p = Piece()
    p.box((0, .1, .22), (5.8, 1.9, .44), CG, (0, 0, 0), .06)
    for k in range(14):
        x = -2.6 + k * .4
        h = 2.6 if k not in (4, 5, 10) else (.9, 1.3, 1.1)[(4, 5, 10).index(k)]
        p.box((x, .1, .4 + h / 2), (.13, 1.6, h), CG, (0, .03 * math.sin(k * 2.1), 0), .02)
        if k < 13:
            p.box((x + .2, .1, .4 + min(h, 1.6) * .3), (.24, 1.35, min(h, 1.6) * .6), ICE, (0, 0, 0), .05)
    p.tube([(-2.85, .1, 2.0), (-1.2, .1, 2.0)], .16, BRASS, n=10), p.tube([(-.4, .1, 2.0), (1.2, .1, 2.0)], .16, BRASS, n=10), p.tube([(1.7, .1, 2.0), (2.85, .1, 2.0)], .16, BRASS, n=10)
    p.box((-.9, -1.3, .1), (1.5, .13, 1.0), CG, (1.45, 0, .4), .02)
    p.save("hr_c_fins")


def hr_c_ice():
    """얼음 쌓은 자리: 톱으로 켠 얼음덩이를 네 단으로 쌓고 짚을 덮었다. 맨 앞 한 덩이에 톱이 박혀 있다."""
    p, g = Piece(), random.Random(6)
    for r in range(3):
        for k in range(5 - r):
            x = -2.2 + k * 1.1 + r * .5
            p.box((x + g.uniform(-.05, .05), .25, .37 + r * .7), (1.02, 1.2, .66), ICE, (0, 0, g.uniform(-.05, .05)), .07)
    p.box((.3, .3, 2.2), (3.0, 1.1, .1), STALK, (0, .02, .05), .03), p.box((-1.9, .3, .78), (.9, 1.0, .08), STALK, (0, -.1, 0), .03)
    p.box((-1.4, -1.0, .33), (1.05, .8, .64), ICE, (0, 0, .3), .07), p.box((-1.5, -1.0, .75), (.04, 1.3, .22), IRON, (0, 0, .3), 0)
    for s in (-1, 1):
        p.tube([(-1.5 - s * .19, -1.0 + s * .62, .7), (-1.5 - s * .19, -1.0 + s * .62, 1.05)], .04, WOOD, n=6)
    p.box((1.6, -.85, .14), (1.9, .7, .1), WOOD, (0, 0, -.1), .02), p.box((1.6, -1.1, .05), (2.1, .1, .1), IRON, (0, 0, -.1), .01), p.box((1.6, -.6, .05), (2.1, .1, .1), IRON, (0, 0, -.1), .01)
    p.save("hr_c_ice")


# ================================================================ 수로
def hr_a_arch():
    """끊긴 물다리: 기둥 셋 위의 물길. 오른쪽 끝이 부러져 물길 속이 보인다."""
    p, g = Piece(), random.Random(2)
    for x, h in ((-2.4, 3.2), (0, 3.2), (2.3, 1.9)):
        for r in range(int(h / .64)):
            p.box((x + g.uniform(-.04, .04), .1 + g.uniform(-.03, .03), .32 + r * .64), (.95 - .03 * r, 1.3, .63), WET, (0, 0, g.uniform(-.04, .04)), .07)
    p.box((-1.15, .1, 3.35), (3.6, 1.5, .3), WET, (0, 0, 0), .05)
    for y in (-.55, .75):
        p.box((-1.25, y, 3.72), (3.4, .22, .5), WET, (0, 0, 0), .04)
    p.box((-1.3, .1, 3.53), (3.2, 1.0, .04), "kp_water", (0, 0, 0), 0)
    p.box((1.5, -.6, .55), (2.1, 1.4, .3), WET, (.2, .5, .3), .05), p.box((1.4, -1.15, .75), (2.0, .22, .45), WET, (.2, .5, .3), .04)
    for k in range(7):
        stone(p, (g.uniform(.8, 3.0), g.uniform(-1.2, 1.0), .16), (g.uniform(.3, .8), g.uniform(.3, .6), g.uniform(.25, .5)), 60 + k, g.uniform(0, 180), .14, WET)
    p.save("hr_a_arch")


def hr_a_gate():
    """물막이 셋: 가운데 판만 올라가 있고 양옆은 내려앉아 물때 줄이 남았다."""
    p = Piece()
    p.box((0, .1, .15), (5.8, 1.3, .3), WET, (0, 0, 0), .05)
    for x in (-2.7, -.9, .9, 2.7):
        p.box((x, .1, 1.7), (.42, 1.0, 3.1), WET, (0, 0, 0), .06)
    p.box((0, .1, 3.3), (5.9, .8, .3), ALLOY, (0, 0, 0), .05)
    for k, x in enumerate((-1.8, 0, 1.8)):
        z = 2.35 if k == 1 else 1.05
        p.box((x, .05, z), (1.36, .14, 1.6), ALLOY, (0, 0, 0), .03)
        for j in (-1, 0, 1):
            p.box((x, -.05, z + j * .55), (1.36, .1, .12), IRON, (0, 0, 0), .01)
        if k != 1:
            p.box((x, -.105, .75), (1.3, .012, .08), CHALK, (0, .02, 0), 0)
        p.tube([(x, .05, z + .8), (x, .05, 3.9)], .07, IRON, n=8), wheel(p, (x, .05, 3.72), .42, "z", IRON, 5, .05)
    p.save("hr_a_gate")


def hr_a_basin():
    """가라앉히는 물통: 칸 넷이 층져 이어진다. 마지막 칸은 깨져 말랐다."""
    p, g = Piece(), random.Random(8)
    for k in range(4):
        x, h = -2.1 + k * 1.4, 1.7 - k * .32
        for s in (-1, 1):
            if not (k == 3 and s < 0):
                p.box((x, .1 + s * .8, h / 2), (1.4, .24, h), WET, (0, 0, 0), .04)
        p.box((x - .62, .1, h / 2 + .05), (.2, 1.7, h + .1), WET, (0, 0, 0), .04)
        p.box((x + .05, .1, h - .28 if k < 3 else .1), (1.2, 1.4, .04), "kp_water" if k < 3 else CHALK, (0, 0, 0), 0)
        if k < 3:
            p.box((x + .68, -.1, h - .2), (.5, .4, .08), ALLOY, (0, .25, 0), .02)
    p.box((2.85, .1, .35), (.2, 1.7, .7), WET, (0, 0, 0), .04)
    for k in range(6):
        stone(p, (1.7 + g.random() * 1.2, -1.0 - g.random() * .5, .1), (.5, .35, .2), 80 + k, g.uniform(0, 180), .1, WET)
    p.save("hr_a_basin")


def hr_a_pipe():
    """터진 큰 도관: 받침 둘에 얹힌 채 옆구리가 벌어졌다. 안쪽에 물때가 두껍다."""
    p = Piece()
    for x in (-1.9, 1.5):
        p.box((x, .1, .3), (.6, 2.0, .6), WET, (0, 0, 0), .05)
    for a, b, r in ((-2.9, -.55, .95), (.95, 2.9, .95)):
        p.tube([(a, .1, 1.35), (b, .1, 1.35)], r, ALLOY, n=22)
        ring(p, (a + .15, .1, 1.35), r + .02, .1, IRON, 24, "x"), ring(p, (b - .15, .1, 1.35), r + .02, .1, IRON, 24, "x")
    for x, s in ((-.545, 1), (.945, -1), (-2.91, -1), (2.91, 1)):
        p.tube([(x, .1, 1.35), (x + .012 * s, .1, 1.35)], .8, DARK, n=20)
    for k, (a, l) in enumerate(((.3, .7), (1.4, .5), (2.6, .75), (3.7, .45), (5.2, .8))):
        for x, q, side, n in ((-.6, a, 1, l), (1.0, a + .5, -1, l * .8)):          # 테두리에 붙은 채 바깥으로 젖혀진 쇠판
            u, t = V((0, math.cos(q), math.sin(q))), V((0, -math.sin(q), math.cos(q)))
            p.sheet(lambda i, j, x=x, side=side, n=n, u=u, t=t: V((x + side * n * i, .1, 1.35)) + u * (.93 + .55 * n * i * i) + t * ((j - .5) * .62 * (1 - .45 * i)), 4, 3, ALLOY)
    heap(p, (.2, -.7, 0), 1.0, .7, .3, CHALK, 4)
    p.save("hr_a_pipe", (ALLOY,))


# ================================================================ 꺼진 빛 교단 성소
def _dead(p, x, y, z, s=1.0):
    p.tube([(x, y, z), (x, y, z + .06 * s)], .13 * s, IRON, n=8), p.tube([(x, y, z + .06 * s), (x, y, z + .3 * s)], .1 * s, "levy_dead_glass", n=8), p.tube([(x, y, z + .3 * s), (x, y, z + .4 * s)], .13 * s, IRON, n=8, taper=.3)


def hr_s_wall():
    """심지 벽: 앞뒤로 못을 박은 검은 판에 거둬 온 심지를 마을마다 한 줄씩 걸었다."""
    p, g = Piece(), random.Random(5)
    p.box((0, .1, .16), (5.6, 1.0, .32), GS, (0, 0, 0), .05), p.box((0, .15, 1.6), (5.2, .26, 2.7), GS, (0, 0, 0), .04), p.box((0, .15, 3.02), (5.6, .5, .18), WOOD, (0, 0, 0), .03)
    for x in (-2.65, 2.65):
        p.box((x, .15, 1.6), (.24, .44, 2.9), WOOD, (0, 0, 0), .03)
    for r in range(4):
        z = 2.7 - r * .62
        p.box((0, -.02, z), (5.0, .07, .07), WOOD, (0, 0, 0), 0), p.box((-2.3, -.04, z - .2), (.4, .02, .22), PARCH, (0, .05, 0), 0)
        for k in range(17):
            if g.random() < .16:
                continue
            x = -1.85 + k * .265
            p.tube([(x, -.06, z), (x + g.uniform(-.03, .03), -.08, z - .24 - g.random() * .2)], .035, STALK if g.random() < .7 else PARCH, n=5, taper=.6)
    p.save("hr_s_wall")


def hr_s_benches():
    """무릎 꿇는 줄: 닳은 받침 두 줄과 이마를 대던 가로대. 자리마다 꺼진 등이 하나씩."""
    p = Piece()
    for y in (-.75, .55):
        p.box((0, y, .16), (5.4, .55, .3), GS, (0, 0, 0), .06)
        for k in range(6):
            p.box((-2.2 + k * .88, y - .02, .325), (.6, .42, .03), HOOD, (0, 0, .04 * (k % 3 - 1)), .01)
        p.box((0, y + .5, .92), (5.5, .16, .14), WOOD, (0, 0, 0), .03)
        for x in (-2.6, 0, 2.6):
            p.box((x, y + .5, .45), (.16, .2, .9), WOOD, (0, 0, 0), .02)
        for k in range(6):
            if (k, y) not in ((2, -.75), (4, .55)):
                _dead(p, -2.2 + k * .88, y + .5, .99, .8)
    p.save("hr_s_benches")


def hr_s_curtain():
    """가림막 셋: 빛이 새지 않게 친 두꺼운 검은 천. 하나는 고리가 뜯겨 반쯤 흘러내렸다."""
    p = Piece()
    for x in (-2.8, -.95, .95, 2.8):
        pole(p, (x, .1, 0), (x, .1, 3.1), .085, seed=int(x * 3 + 20)), p.box((x, .1, .08), (.5, .7, .16), GS, (0, 0, 0), .03)
    p.box((0, .1, 3.05), (5.9, .13, .13), WOOD, (0, 0, 0), .02)
    for k, x in enumerate((-1.87, 0, 1.87)):
        drop = (lambda u: .0) if k != 2 else (lambda u: 1.1 * u * u)
        cloth(p, lambda u, v, x=x, k=k, drop=drop: V((x + (u - .5) * 1.74, .1 + .13 * math.sin(u * 19 + k) * (.35 + v), max(.03, 2.98 - drop(u) - v * (2.85 - .15 * math.sin(u * 5 + k))))), 18, 6, HOOD)
    _dead(p, -.95, -.45, 0, 1.2), _dead(p, 2.4, -.5, 0, 1.0)
    p.save("hr_s_curtain")


def hr_s_lamps():
    """끈 등 선반: 집집마다 거둬 온 등이 층층이 놓였다. 크기와 모양이 다 다르고 몇은 넘어졌다."""
    p, g = Piece(), random.Random(12)
    for x in (-2.7, 0, 2.7):
        p.box((x, .2, 1.3), (.2, 1.0, 2.6), GS, (0, 0, 0), .03)
    for z in (.25, 1.1, 1.95, 2.65):
        p.box((0, .2, z), (5.7, 1.0, .12), WOOD, (0, 0, 0), .02)
    for r, z in enumerate((.31, 1.16, 2.01, 2.71)):
        for k in range(9):
            x, s = -2.4 + k * .6 + g.uniform(-.08, .08), g.uniform(.85, 1.45)
            if abs(x) < .2 or g.random() < .14:
                continue
            _dead(p, x, -.05 + g.uniform(-.12, .15), z, s)
    for k in range(3):
        x = -1.6 + k * 1.5
        p.tube([(x, -.75, .12), (x + .3, -.65, .12)], .11, "levy_dead_glass", n=8), p.tube([(x - .06, -.77, .12), (x, -.75, .12)], .13, IRON, n=8)
    p.save("hr_s_lamps")


# ================================================================ 대성당
def hr_m_screen():
    """갈라 세운 살: 얇은 은빛 살이 물결처럼 선 가림벽. 룬이 있던 가운데 자리 셋이 뽑혀 비었다."""
    p = Piece()
    p.box((0, .1, .2), (5.8, .9, .4), DULL, (0, 0, 0), .06)
    for k in range(19):
        x = -2.7 + k * .3
        y = .1 + .22 * math.sin(k * .7)
        h = 2.6 + .5 * math.sin(k * .7 + 1)
        if k in (8, 9, 10):
            p.box((x, y, .75), (.1, .32, .8), SIL, (0, 0, 0), .02)
            continue
        p.box((x, y, .4 + h / 2), (.1, .32, h), SIL if k % 4 else DULL, (0, 0, .5 * math.cos(k * .7)), .02)
    ring(p, (0, .1, 1.95), .62, .1, DULL, 26, "y"), p.tube([(0, -.02, 1.95), (0, .22, 1.95)], .2, DARK, n=6)
    for a in (.3, 2.8, 4.71):
        p.box((math.cos(a) * .9, .1, 1.95 + math.sin(a) * .9), (.55, .14, .12), DULL, (0, -a, 0), .02)
    p.save("hr_m_screen")


def hr_m_pews():
    """등 높은 의자 줄: 한 덩이 돌판에서 깎은 자리 여섯. 두 자리는 등판이 부러졌다."""
    p = Piece()
    p.box((0, .1, .12), (5.6, 1.4, .24), DULL, (0, 0, 0), .05)
    for k in range(6):
        x = -2.25 + k * .9
        h = 1.9 if k not in (2, 5) else .6
        p.box((x, -.1, .5), (.8, .85, .52), SIL, (0, 0, 0), .05), p.box((x, .45, .75 + h / 2), (.8, .2, h), SIL, (-.07, 0, 0), .06)
        if h > 1:
            p.box((x, .325, 1.85), (.34, .03, .5), GRV, (-.07, 0, 0), 0)
        for s in (-1, 1):
            p.box((x + s * .43, .0, .85), (.08, .8, .28), DULL, (0, 0, 0), .02)
    p.box((-.3, -1.0, .1), (.8, 1.2, .18), SIL, (0, .05, .5), .05), p.box((2.1, .95, .12), (.8, 1.2, .2), SIL, (.1, 0, -.3), .05)
    p.save("hr_m_pews")


def hr_m_fallen():
    """누운 기둥: 토막 넷으로 갈라져 누웠다. 속심 자리가 비어 있다."""
    p, g = Piece(), random.Random(15)
    x = -2.7
    for k, (ln, yaw, dy) in enumerate(((1.5, .05, 0), (1.25, -.12, .1), (1.4, .16, -.15), (.8, -.5, -.35))):
        d = V((math.cos(yaw), math.sin(yaw), 0))
        a = V((x, dy, .82))
        b = a + d * ln
        p.tube([a, b], .82, SIL if k % 2 == 0 else DULL, n=14), p.tube([a - d * .004, a - d * .012], .3, DARK, n=10), p.tube([b + d * .004, b + d * .012], .3, DARK, n=10)
        for q in (.25, .75):
            c = a + (b - a) * q
            ring(p, (c.x, c.y, c.z), .84, .06, PLT, 22, "x")
        x = b.x + .18
    for k in range(9):
        stone(p, (g.uniform(-2.8, 2.8), g.choice((-1.1, 1.05)) + g.uniform(-.2, .2), .12), (g.uniform(.25, .6), g.uniform(.2, .5), g.uniform(.15, .35)), 100 + k, g.uniform(0, 180), .08, SIL)
    p.save("hr_m_fallen")


def hr_m_rune():
    """룬을 뽑아낸 틀: 커다란 쇠판 셋이 기대 섰다. 판마다 룬 모양대로 파낸 구멍과 지렛대 자국이 있다."""
    p = Piece()
    p.box((0, .5, .15), (5.7, .8, .3), DULL, (0, 0, 0), .05)
    for k, x in enumerate((-1.9, 0, 1.9)):
        h, lean = (2.9, 3.3, 2.6)[k], (-.1, -.06, -.16)[k]
        p.box((x, .45, .25 + h / 2), (1.65, .2, h), PLT, (lean, 0, 0), .05)
        zc, yc = .25 + h * .55, .45 + (h * .05) * lean * -1 - .11
        for q in range(5):
            a = TAU * q / 5 + k * .5
            p.box((x + math.cos(a) * .32, yc, zc + math.sin(a) * .42), (.2, .03, .46), DARK, (lean, math.pi / 2 - a, 0), 0)
        ring(p, (x, yc - .01, zc), .72, .05, DULL, 24, "y")
        for s in (-1, 1):
            p.box((x + s * .7, yc - .02, .25 + h - .2), (.14, .06, .14), IRON, (lean, 0, 0), .01)
    p.tube([(1.0, -.9, .06), (2.6, -.6, .06)], .05, IRON, n=7), p.box((-1.2, -.7, .1), (.7, .5, .16), PLT, (0, .06, .4), .03)
    p.save("hr_m_rune")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("hr_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
