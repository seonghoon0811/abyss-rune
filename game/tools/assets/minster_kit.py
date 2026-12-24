"""룬 대성당에만 있는 물건(12-24, 기획서 29 「네 층이 서로 무게로 접혀 든 집」).

은빛 돌판이 위층의 무게에 눌려 안으로 접혔고, 접힌 자리마다 손가락 깊이의 글자가 새겨 있다. 종줄이 층을 뚫고 내려온다.
뾰족한 아치·색유리·성상·촛대는 쓰지 않는다. 창은 유리가 아니라 글자를 뚫은 얇은 은판이다. 앞은 -Y.

    python3 tools/assets/minster_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, ROPE, Vector, heap, stone  # noqa: E402
from heama_kit import CHALK, CLOTH, DARK, GROOVE, IRON, PAPER, RING, SHUT, WOOD, mass  # noqa: E402

SILVER, DULL, PLATE, LIT, BELL, DUST = "ms_silver", "ms_dull", "ms_plate", "rune_groove_glow", "hm_bell", "hm_dust"
TAU = math.tau


# ---------------------------------------------------------------- 손
def glyphs(p, x, y, z, w, h, g, rows, cols, mat=GROOVE, face=-1, rz=0.0, fill=.86):
    """새긴 글자 줄: 칸마다 짧은 획 둘셋. 획은 판 앞면보다 살짝 안쪽에 앉은 어두운 홈이다."""
    cw, ch = w / cols, h / rows
    c, s = math.cos(rz), math.sin(rz)
    for r in range(rows):
        for k in range(cols):
            if g.random() > fill:
                continue
            u, v = -w / 2 + (k + .5) * cw, z - h / 2 + (r + .5) * ch
            at = lambda du, dv: (x + (u + du) * c, y + (u + du) * s, v + dv)
            t = min(cw, ch) * .13
            p.box(at(-cw * .24, 0), (t, .035, ch * .66), mat, (0, 0, rz), 0)
            for _ in range(g.randrange(1, 3)):
                p.box(at(cw * .04, ch * g.uniform(-.28, .28)), (cw * .5, .035, t), mat, (0, g.choice((0, .55, -.55)), rz), 0)


def folds(p, x, z0, z1, n, d, s, seed, w=1.2):
    """접힌 판 기둥: 위 판이 아래 판을 누르며 번갈아 앞뒤로 꺾여 내려온다. s = 기우는 쪽."""
    h = (z1 - z0) / n
    for i in range(n):
        lean = math.radians((9 if i % 2 else -9) * s)
        mass(p, (x + s * .10 * (n - i), .0 + (.16 if i % 2 else -.10), z0 + i * h - .04), (w - .04 * i, d, h + .1), .16, (lean * .5, lean, 0), SILVER if i % 2 else DULL, worn=.03, seed=seed + i)


def ring(p, c, r, th, mat, a0=0.0, a1=TAU, n=28, tilt=0.0, m=7):
    p.tube([(c[0] + math.cos(a) * r, c[1] + math.sin(a) * math.sin(tilt) * r, c[2] + math.sin(a) * math.cos(tilt) * r) for a in (a0 + (a1 - a0) * k / n for k in range(n + 1))], th, mat, n=m)


def flat_ring(p, c, r0, r1, z, h, mat, a0=0.0, a1=TAU, n=36):
    """바닥에 누운 넓은 고리(네모 단면)."""
    prof = [(r0, 0), (r0, h), (r0 + .02, h), (r1 - .03, h), (r1, h - .03), (r1, 0)]                # 모서리마다 점을 겹쳐 판이 볼록해 보이지 않게
    def f(u, v):
        r, k = prof[round(v * 5)]; a = a0 + (a1 - a0) * u
        return Vector((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r, z + k))
    p.sheet(f, n, 5, mat)


# ---------------------------------------------------------------- 층이 접힌 뼈대
def ms_rib():
    """벽 늑재: 바닥에서 솟아 안쪽으로 세 번 접힌 은판. 접힌 등마다 글자 홈이 세로로 지난다. 높이 6m."""
    p, g = Piece(), random.Random(1)
    folds(p, 0, -.2, 6.2, 5, 1.0, 1, 10, 1.5)
    mass(p, (0, -.3, -.1), (2.3, 1.7, .5), .2, mat=DULL)
    for i in range(4):
        p.box((.5 - i * .1, -.72, .9 + i * 1.22), (.09, .06, .8), GROOVE, (0, math.radians(5 if i % 2 else -5), 0), 0)
    p.save("ms_rib")


def ms_fold_gate():
    """접힌 문틀: 양쪽 판이 서로에게 기대 가운데 길을 틔운다. 위에 눌린 판 셋이 겹쳐 얹혔다. 안 폭 5m."""
    p, g = Piece(), random.Random(2)
    for s in (-1, 1):
        folds(p, s * 3.4, -.2, 5.4, 4, 1.5, s, 20 + s, 1.5)
        glyphs(p, s * 3.45, -.98, 1.6, .7, 1.6, g, 4, 2)
    for k in range(3):
        mass(p, (.3 * (k - 1), .1 - .1 * k, 5.1 + k * .72), (8.6 - k * 1.3, 1.7 - .2 * k, .66), .2, (0, math.radians((2.4, -3.2, 1.8)[k]), 0), DULL if k % 2 else SILVER, worn=.05, seed=30 + k)
    p.save("ms_fold_gate")


def ms_pillar():
    """본당 기둥: 무게에 눌려 허리가 접힌 둥근 기둥. 접힌 자리에서 은판이 밀려 나왔다. 높이 7m."""
    p, g = Piece(), random.Random(3)
    def f(u, v):
        a = u * TAU; z = -.2 + 7.2 * v
        r = .92 + .34 * math.exp(-((z - 2.7) / .38) ** 2) - .1 * math.exp(-((z - 3.5) / .5) ** 2) + .22 * math.exp(-((z + .1) / .4) ** 2)
        x = .3 * math.exp(-((z - 2.9) / 1.1) ** 2)
        return Vector((math.cos(a) * r + x, math.sin(a) * r, z))
    p.sheet(f, 22, 26, SILVER)
    mass(p, (0, 0, 6.7), (2.5, 2.3, .6), .4, (0, math.radians(3), 0), DULL)                          # 눌린 머리판
    for k in range(5):
        a = -2.4 + k * .42
        p.box((math.cos(a) * 1.28 + .25, math.sin(a) * 1.28, 2.62 + .05 * (k % 2)), (.6, .16, .34), PLATE, (.35, 0, a + math.pi / 2), .02)
    for k in range(7):
        a = -2.75 + k * .4
        p.box((math.cos(a) * .925, math.sin(a) * .925, 1.45), (.05, .06, 1.5), GROOVE, (0, 0, a + math.pi / 2), 0)
    p.save("ms_pillar")


def ms_window():
    """룬 창: 유리가 없다. 어른 셋 키의 둥근 합금 테에 글자를 뚫은 은판이 걸렸고, 도는 살 셋이 판을 돌린다. 지름 5m."""
    p, g = Piece(), random.Random(4)
    c = (0, 0, 3.5)
    ring(p, c, 2.6, .3, SILVER, m=9), ring(p, c, 2.22, .1, SHUT)
    p.box((0, .28, 3.5), (3.6, .06, 3.6), DARK, (0, 0, 0), 0)
    for r, n, z in ((1.9, 11, .30), (1.25, 7, .26), (.62, 4, .2)):         # 고리마다 뚫린 글자
        for k in range(n):
            a = TAU * k / n + r
            o = Vector((math.cos(a) * r, 0, math.sin(a) * r))
            p.box((o.x, .02, c[2] + o.z), (.5, .06, .5), PLATE, (0, -a, 0), .03)
            p.box((o.x, -.03, c[2] + o.z), (z, .05, .08), LIT, (0, -a, 0), 0)
            p.box((o.x + math.cos(a) * .1, -.03, c[2] + o.z + math.sin(a) * .1), (.08, .05, z * .8), LIT, (0, -a, 0), 0)
    for k in range(3):
        a = TAU * k / 3 + .4
        p.tube([(math.cos(a) * .2, -.1, c[2] + math.sin(a) * .2), (math.cos(a) * 2.5, -.1, c[2] + math.sin(a) * 2.5)], .08, IRON, n=6)
    p.tube([(0, -.24, 3.5), (0, .1, 3.5)], .26, SHUT, n=12)
    for s in (-1, 1):
        mass(p, (s * 2.1, .1, -.2), (1.3, 1.3, 1.9), .2, (0, math.radians(-7 * s), 0), DULL, seed=40 + s)
    p.save("ms_window")


def ms_textwall():
    """글자 벽: 종이 울릴 때만 한 줄씩 켜지던 판. 지금은 가운데 줄 하나만 잿불빛으로 남았다. 폭 4m."""
    p, g = Piece(), random.Random(5)
    mass(p, (0, .2, -.2), (4.2, .5, 3.7), .14, (math.radians(-2), 0, 0), SILVER, worn=.05, seed=7)
    for r in range(7):
        glyphs(p, 0, -.06, .55 + r * .4, 3.6, .3, g, 1, 9, LIT if r == 3 else GROOVE, fill=.9)
    p.save("ms_textwall")


# ---------------------------------------------------------------- 종
def ms_bellrope():
    """종줄 묶음: 천장 구멍에서 내려온 굵은 줄 다섯. 하나는 끊겨 바닥에 감겼고, 줄 끝마다 쇠 손잡이."""
    p, g = Piece(), random.Random(6)
    for i in range(5):
        x, y = (i - 2) * .55, .2 * math.sin(i * 2.1)
        if i == 3:
            p.tube([(x, y, 7.5), (x + .02, y, 5.2)], .07, ROPE, n=6)
            p.tube([(x + math.cos(a) * (.5 - a * .012), y - .7 + math.sin(a) * (.42 - a * .01), .05 + a * .012) for a in (k * .45 for k in range(36))], .06, ROPE, n=5)
            continue
        p.tube([(x, y, 7.5), (x + .03, y + .02, 4), (x, y, 1.25)], .07, ROPE, n=6)
        p.tube([(x - .22, y, 1.2), (x + .22, y, 1.2)], .045, IRON, n=6), p.tube([(x, y, 1.45), (x, y, 1.15)], .1, SHUT, n=8)
    flat_ring(p, (0, 0, 0), 1.5, 1.75, -.02, .1, DULL)
    p.save("ms_bellrope")


def ms_bigbell():
    """큰 종: 어른 넷 키. 테 안쪽을 따라 글자가 세 줄 돈다. 갈라진 금을 쇠 꺾쇠로 물렸고, 종 치는 통나무가 옆에 걸렸다."""
    p, g = Piece(), random.Random(7)
    prof = [(0, 5.9), (.85, 5.85), (1.35, 5.4), (1.5, 4.4), (1.72, 3.0), (2.1, 1.9), (2.5, 1.35), (2.4, 1.3), (1.9, 1.9)]
    def f(u, v):
        t = v * (len(prof) - 1); i = min(len(prof) - 2, int(t)); k = t - i
        r = prof[i][0] * (1 - k) + prof[i + 1][0] * k; z = prof[i][1] * (1 - k) + prof[i + 1][1] * k
        return Vector((math.cos(u * TAU) * r, math.sin(u * TAU) * r, z))
    p.sheet(f, 36, 24, BELL)
    for z, r, n in ((1.72, 2.22, 30), (2.6, 1.86, 24)):
        for k in range(n):
            a = TAU * k / n
            p.box((math.cos(a) * r, math.sin(a) * r, z), (.2 if k % 3 else .07, .08, .3 if k % 2 else .1), GROOVE, (0, 0, a + math.pi / 2), 0)
    p.tube([(-.6, -1.63, 4.0), (-.35, -1.78, 3.1), (-.5, -2.0, 2.2), (-.3, -2.42, 1.4)], .05, DARK, n=5)
    for i, (x, y, z) in enumerate(((-.46, -1.75, 3.5), (-.42, -1.93, 2.55), (-.42, -2.24, 1.75))):
        p.box((x, y, z), (.75, .09, .12), IRON, (0, .1 * i, 0), .02)
    for s in (-1, 1):                                                       # 매단 틀
        folds(p, s * 3.7, -.2, 6.6, 4, 1.3, s, 60 + s, 1.2)
    mass(p, (0, 0, 6.4), (8.8, 1.3, .9), .25, mat=DULL), p.tube([(0, 0, 6.5), (0, 0, 5.8)], .4, IRON, n=10)
    p.tube([(-1.2, -4.6, 2.2), (.2, -2.75, 2.1)], .28, WOOD, n=10)
    for q in ((-.95, -4.25, 2.2), (-.1, -3.15, 2.12)):
        p.tube([q, (q[0], q[1] + .6, 6.6)], .03, ROPE, n=4)
    p.save("ms_bigbell", both=(BELL,))


def ms_smallbell():
    """시각 종: 팔 길이 종 셋이 한 막대에 나란하다. 맨 오른쪽은 혀를 천으로 싸매 두었다."""
    p, g = Piece(), random.Random(8)
    for x in (-1.6, 1.6):
        mass(p, (x, 0, -.1), (.4, .5, 2.9), .1, mat=DULL)
    p.tube([(-1.75, 0, 2.6), (1.75, 0, 2.6)], .08, IRON, n=7)
    for i, x in enumerate((-.95, 0, .95)):
        r = .42 - .05 * i
        p.sheet(lambda u, v, x=x, r=r: Vector((x + math.cos(u * TAU) * r * (.35 + .65 * v ** 1.6), math.sin(u * TAU) * r * (.35 + .65 * v ** 1.6), 2.4 - v * r * 2.0)), 18, 8, BELL)
        p.tube([(x, 0, 2.55), (x, 0, 1.45 + i * .1)], .03, IRON, n=5)
        p.tube([(x, 0, 1.55 + i * .1), (x, 0, 1.35 + i * .1)], .1, CLOTH if i == 2 else IRON, n=8)
    p.save("ms_smallbell", both=(BELL,))


# ---------------------------------------------------------------- 본당 살림
def ms_bench():
    """긴 돌 걸상: 등받이 없이 얇은 은판 하나가 다리 셋에 걸렸다. 가운데가 사람 무게로 닳아 휘었다."""
    p, g = Piece(), random.Random(9)
    p.sheet(lambda u, v: Vector((-2.3 + 4.6 * u, [-.3, -.3, .3, .3, -.3][round(v * 4)], [.42, .56, .56, .42, .42][round(v * 4)] - .07 * math.sin(math.pi * u))), 14, 4, SILVER)
    for s in (-1, 1):
        p.box((s * 2.3, 0, .49), (.05, .62, .14), SILVER, (0, 0, 0), .01)
    for x in (-1.8, 0, 1.8):
        mass(p, (x, 0, -.05), (.34, .5, .44), .08, mat=DULL, seed=int(x * 3))
    p.save("ms_bench")


def ms_store():
    """곳간 칸: 은판 선반 세 단에 배급 자루가 쌓였다. 아랫단은 가득, 윗단은 비었고 칸마다 표가 걸렸다."""
    p, g = Piece(), random.Random(10)
    for x in (-2.2, 0, 2.2):
        p.box((x, .2, 1.5), (.12, 1.1, 3.1), PLATE, (0, 0, 0), .02)
    for z in (.18, 1.2, 2.25, 3.0):
        p.box((0, .2, z), (4.6, 1.1, .08), PLATE, (0, 0, 0), .01)
    for lv, n in ((.22, 7), (1.24, 4), (2.29, 1)):
        for i in range(n):
            x = -1.9 + i * .62 + g.uniform(-.06, .06)
            stone(p, (x, .1 + g.uniform(-.1, .1), lv + .27), (.58, .78, .56), i + int(lv * 9), g.uniform(-15, 15), .08, CLOTH)
            p.tube([(x - .1, .0, lv + .52), (x + .1, .0, lv + .56)], .05, ROPE, n=5)
    for k in range(6):
        p.box((-1.9 + k * .76, -.38, 1.12 if k % 2 else 2.17), (.2, .02, .16), PAPER, (0, g.uniform(-.15, .15), 0), 0)
    p.save("ms_store")


def ms_queue():
    """배급 줄: 긴 은빛 상과 됫박 셋, 저울, 줄을 접어 세우던 낮은 줄 난간. 표를 찍던 쇠도장이 상 끝에 묶였다."""
    p, g = Piece(), random.Random(11)
    mass(p, (0, .4, -.05), (5.0, .95, 1.0), .16, mat=SILVER)
    for x, r in ((-1.7, .2), (-1.1, .16), (-.62, .12)):
        p.tube([(x, .3, .95), (x, .3, .95 + r * 1.8)], r, SHUT, n=12, taper=1.1)
    p.tube([(.9, .4, .95), (.9, .4, 1.95)], .035, IRON, n=6), p.tube([(.35, .4, 1.84), (1.45, .4, 1.96)], .025, IRON, n=5)
    for x, z in ((.35, 1.25), (1.45, 1.37)):
        p.tube([(x, .4, z), (x, .4, z + .05)], .2, SHUT, n=12), p.tube([(x, .4, z + .05), (x, .4, z + .6)], .01, IRON, n=3)
    p.tube([(2.15, .2, .95), (2.15, .2, 1.2)], .07, IRON, n=7), p.tube([(2.15, .2, 1.18), (2.4, -.2, .8), (2.45, -.1, .3)], .015, ROPE, n=4)
    for r in range(2):
        for i in range(4):
            p.tube([(-2.4 + i * 1.6, -1.2 - r * 1.1, -.2), (-2.4 + i * 1.6, -1.2 - r * 1.1, .85)], .05, SHUT, n=6)
            if i:
                p.tube([(-4.0 + i * 1.6, -1.2 - r * 1.1, .8), (-3.2 + i * 1.6, -1.2 - r * 1.1, .62), (-2.4 + i * 1.6, -1.2 - r * 1.1, .8)], .03, ROPE, n=4)
    p.save("ms_queue")


def ms_throne():
    """왕의 나무 의자: 은빛 단 위에 싸구려 나무 의자 하나. 등받이에 잿빛 왕관 비늘 외투가 걸렸고 발치에 빗장 하나."""
    p, g = Piece(), random.Random(12)
    for k in range(3):
        mass(p, (0, 0, -.1 + k * .24), (4.4 - k * .9, 3.4 - k * .7, .34), .3, mat=DULL if k % 2 else SILVER)
    z = .72
    for x in (-.36, .36):
        p.box((x, -.3, z + .24), (.09, .09, .5), WOOD, (0, 0, 0), .01), p.box((x, .32, z + .65), (.09, .09, 1.35), WOOD, (math.radians(-6), 0, 0), .01)
    p.box((0, 0, z + .5), (.86, .78, .07), WOOD, (0, 0, 0), .01)
    for k in range(3):
        p.box((0, .36 + .03 * k, z + .82 + k * .22), (.74, .05, .13), WOOD, (math.radians(-6), 0, 0), .01)
    for r in range(4):
        for c in range(4):
            p.box((-.42 + c * .28, .47 + .03 * r, z + 1.28 - r * .25), (.3, .04, .3), "crown_plate", (math.radians(10), 0, g.uniform(-.1, .1)), 0)
    p.tube([(-1.0, -1.1, z - .2), (.7, -1.35, z - .2)], .07, IRON, n=7)
    p.save("ms_throne")


# ---------------------------------------------------------------- 아래층
def ms_hung():
    """거꾸로 선 회랑 조각: 천장이던 바닥에서 계단과 난간이 거꾸로 매달려 내려왔다. 끝이 눈높이까지 온다."""
    p, g = Piece(), random.Random(13)
    for k in range(7):
        mass(p, (-1.8 + k * .6, 0, 6.6 - k * .46), (.72, 2.2, .5 + k * .46), .1, mat=SILVER if k % 2 else DULL, seed=80 + k)
    for s in (-1, 1):
        for k in range(4):
            p.tube([(-1.6 + k * 1.1, s * .95, 6.1 - k * .85), (-1.6 + k * 1.1, s * .95, 5.1 - k * .85)], .06, SHUT, n=6)
        p.tube([(-1.6, s * .95, 5.1), (1.7, s * .95, 2.55)], .07, SHUT, n=6)
    heap(p, (1.6, 0, -.05), 1.7, 1.3, .3, DUST, 90)
    for i in range(4):
        stone(p, (1.2 + g.uniform(-1, 1), g.uniform(-.9, .9), .16), (.6, .45, .3), i, g.uniform(0, 360), mat=DULL)
    p.save("ms_hung")


def ms_names():
    """왕들의 이름판: 벽에 층층이 박힌 은판 열둘. 하나는 뜯겨 빈칸이고, 하나는 이름이 긁혀 지워졌다. 폭 4.6m."""
    p, g = Piece(), random.Random(14)
    mass(p, (0, .45, -.2), (4.8, .7, 4.3), .16, mat=DULL, worn=.04, seed=9)
    for r in range(3):
        for c in range(4):
            x, z = -1.68 + c * 1.12, .85 + r * 1.2
            if (r, c) == (1, 2):
                p.box((x, .1, z), (.96, .1, 1.0), DARK, (0, 0, 0), 0)
                continue
            p.box((x, .06, z), (.98, .1, 1.04), PLATE, (0, g.uniform(-.015, .015), 0), .03)
            if (r, c) == (0, 1):
                for k in range(7):
                    p.box((x + g.uniform(-.2, .2), -.0, z + g.uniform(-.3, .3)), (.7, .02, .02), DARK, (0, g.uniform(-.5, .5), 0), 0)
            else:
                glyphs(p, x, .015, z, .7, .75, g, 3, 3)
    p.save("ms_names")


def ms_tomb():
    """왕의 자리: 눕히지 않고 앉혀 묻었다. 어른 키 은빛 관이 뒤로 기대섰고 앞판에 무릎 위 두 손 자리가 파였다."""
    p, g = Piece(), random.Random(15)
    mass(p, (0, .2, -.15), (2.1, 2.2, .55), .25, mat=DULL)
    mass(p, (0, .35, .3), (1.45, 1.2, 2.7), .36, (math.radians(8), 0, 0), SILVER, seed=11)
    mass(p, (0, -.5, .3), (1.3, .9, .85), .28, mat=SILVER, seed=12)
    for s in (-1, 1):
        p.box((s * .3, -.62, 1.15), (.26, .5, .05), DARK, (0, 0, s * .16), .02)
    glyphs(p, 0, -.32, 2.15, .8, .8, g, 3, 3)
    p.tube([(-.75, -.7, .5), (0, -1.02, .62), (.75, -.7, .5)], .05, IRON, n=6)
    p.save("ms_tomb")


def ms_lampstore():
    """등잔 고방: 기름 없는 등잔 스물넷이 벽 구멍마다 놓였다. 셋만 아직 바닥에 불씨가 있다. 폭 4m."""
    p, g = Piece(), random.Random(16)
    mass(p, (0, .5, -.2), (4.2, .8, 3.5), .18, mat=DULL, seed=13)
    for r in range(4):
        for c in range(6):
            x, z = -1.6 + c * .64, .6 + r * .74
            p.box((x, .12, z), (.44, .1, .5), DARK, (0, 0, 0), .06)
            p.tube([(x, -.02, z - .2), (x, -.02, z - .06)], .11, SHUT, n=9, taper=1.25)
            if (r, c) in ((1, 1), (2, 4), (0, 3)):
                p.box((x, -.02, z - .04), (.1, .1, .03), "ember_heart", (0, 0, .4), 0)
    p.save("ms_lampstore")


def ms_deadrune():
    """꺼진 고대 룬: 사람 키 두 배의 둥근 돌판이 세 갈래 집게에 물려 섰다. 글자 홈은 깊고 검고, 가운데 심이 뽑혀 구멍이 났다."""
    p, g = Piece(), random.Random(17)
    c = Vector((0, 0, 2.5))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * [0, 1.75, 1.9, 1.9, 1.75, 0][round(v * 5)], [-.3, -.3, -.18, .18, .3, .3][round(v * 5)], 2.5 + math.sin(u * TAU) * [0, 1.75, 1.9, 1.9, 1.75, 0][round(v * 5)])), 34, 5, RING)
    ring(p, (0, -.3, 2.5), 1.45, .09, GROOVE), ring(p, (0, -.3, 2.5), .62, .08, GROOVE, .5, 5.6)
    for a, b in ((.3, 1.5), (2.2, 1.35), (3.9, 1.45), (5.2, 1.2)):
        p.tube([(math.cos(a) * .6, -.3, 2.5 + math.sin(a) * .6), (math.cos(a + .25) * 1.05, -.3, 2.5 + math.sin(a + .25) * 1.05), (math.cos(a) * b, -.3, 2.5 + math.sin(a) * b)], .1, GROOVE, n=5)
    p.box((0, -.2, 2.5), (.52, .3, .52), DARK, (0, math.radians(45), 0), .04)
    for a in (-2.4, -.75, 1.57):
        o = c + Vector((math.cos(a) * 2.1, 0, math.sin(a) * 2.1))
        p.tube([o + Vector((math.cos(a) * .3, 0, math.sin(a) * .3)), o - Vector((math.cos(a) * .35, .32, math.sin(a) * .35))], .17, SHUT, n=7)
    for s in (-1, 1):
        folds(p, s * 1.95, -.2, 1.3, 2, 1.0, s, 100 + s, .9)
    p.save("ms_deadrune")


def ms_plinth():
    """기단의 새김: 세 고리가 겹쳐 돌던 낮은 단. 바깥 고리는 멈췄고 안쪽 글자만 깊은 데서 붉다. 지름 7m, 밟고 지나간다."""
    p, g = Piece(), random.Random(18)
    for r0, r1, h, m in ((2.75, 3.5, .10, SILVER), (1.75, 2.6, .15, DULL), (.0, 1.6, .2, SILVER)):
        flat_ring(p, (0, 0), r0, r1, -.04, h + .04, m)
        n = int((r0 + r1) * 5)
        for k in range(n):
            a, r = TAU * k / n, (r0 + r1) / 2 + .15
            if g.random() < .8:
                p.box((math.cos(a) * r, math.sin(a) * r, h + .0), (.3 if k % 2 else .08, .08 if k % 2 else .32, .02), LIT if m == SILVER and r1 < 2 else GROOVE, (0, 0, a), 0)
    p.save("ms_plinth")


def ms_lift():
    """승강판: 도시 하나가 오르내리던 여덟모 판. 세 귀의 굵은 사슬이 위로 팽팽하고, 남은 한 귀는 사슬이 끊겨 처졌다. 폭 8m."""
    p, g = Piece(), random.Random(19)
    pts = [(math.cos(math.radians(22.5 + 45 * k)) * 4.2, math.sin(math.radians(22.5 + 45 * k)) * 4.2) for k in range(8)]
    p.sheet(lambda u, v: Vector(((lambda q: (q[0] * [0, .97, 1, 1][round(v * 3)], q[1] * [0, .97, 1, 1][round(v * 3)], [.1, .1, .04, -.3][round(v * 3)]))(pts[round(u * 8) % 8]))), 8, 3, PLATE)
    for k in range(8):
        a = math.radians(45 * k)
        p.box((math.cos(a) * 2.6, math.sin(a) * 2.6, .1), (1.9, .12, .04), GROOVE, (0, 0, a), 0)
    ring(p, (0, 0, .1), 1.2, .07, SHUT, tilt=math.pi / 2)
    for i, a in enumerate((math.radians(45), math.radians(135), math.radians(225), math.radians(315))):
        x, y = math.cos(a) * 3.7, math.sin(a) * 3.7
        p.box((x, y, .3), (.7, .7, .5), IRON, (0, 0, a), .06)
        for k in range(3 if i == 3 else 13):
            z = .8 + k * .5
            q = (x + (.2 * k if i == 3 else 0), y, .5 if i == 3 else z)
            ring(p, q, .24, .065, SHUT, n=10, tilt=0 if k % 2 else .0, m=5) if k % 2 else p.tube([(q[0], q[1] + math.cos(t) * .24, q[2] + math.sin(t) * .24) for t in (TAU * j / 10 for j in range(11))], .065, SHUT, n=5)
    p.save("ms_lift")


def ms_winch():
    """승강로 손잡이: 어른 둘이 미는 가로대가 달린 은빛 북. 사슬이 바닥 구멍으로 내려간다. 북에 층수 금이 새겨졌다."""
    p, g = Piece(), random.Random(20)
    mass(p, (0, 0, -.1), (2.4, 2.4, .4), .4, mat=DULL)
    p.tube([(0, 0, .3), (0, 0, 1.3)], .72, SILVER, n=18), p.tube([(0, 0, 1.3), (0, 0, 1.55)], .3, IRON, n=10)
    for k in range(9):
        a = -2.6 + k * .24
        p.box((math.cos(a) * .72, math.sin(a) * .72, .8), (.05, .05, .5 if k % 3 == 0 else .25), GROOVE, (0, 0, a), 0)
    for a in (.4, .4 + math.pi / 2, .4 + math.pi, .4 + math.pi * 1.5):
        p.tube([(math.cos(a) * .2, math.sin(a) * .2, 1.42), (math.cos(a) * 1.9, math.sin(a) * 1.9, 1.38)], .06, WOOD, n=7)
    for k in range(6):
        x = .8 + k * .32
        p.tube([(x + math.cos(t) * .2, -.3 + (math.sin(t) * .14 if k % 2 else 0), .34 - k * .04 + (0 if k % 2 else math.sin(t) * .14)) for t in (TAU * j / 9 for j in range(10))], .045, SHUT, n=5)
    p.save("ms_winch")


def ms_slump():
    """주저앉은 판: 위층에서 내려앉은 은판이 겹겹이 벽에 기대 무너졌다. 틈에 재가 고였다. 폭 4m."""
    p, g = Piece(), random.Random(21)
    for i in range(6):
        mass(p, (-1.5 + i * .6 + g.uniform(-.1, .1), .5 - i * .12, -.2), (1.5, .3, 2.3 - .28 * i), .08, (math.radians(-18 - i * 7), math.radians(g.uniform(-14, 14)), 0), SILVER if i % 2 else DULL, worn=.12, seed=120 + i)
    heap(p, (0, -.7, -.05), 2.2, 1.0, .35, DUST, 95)
    for i in range(6):
        stone(p, (g.uniform(-2, 2), g.uniform(-1.6, -.6), .1), (g.uniform(.3, .6), .35, .22), i, g.uniform(0, 360), mat=DULL)
    p.save("ms_slump")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("ms_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
