"""대공동 잔광 도시에만 있는 물건(12-24, 기획서 29 「거꾸로 매달린 도시」).

고대에 천장에 매달아 지은 도시다. 집은 위에서 내려오고, 사람은 줄사다리로 오르내린다. 켜진 불은 사람이 사는 창과 거리 등뿐이고 바닥은 위에서 떨어진 것뿐이다.
벽은 그을린 청회색 회벽에 가장자리를 합금 띠로 물렸다. 집마다 밑동이 좁아지고 끝에 짐 올리는 고리가 달렸다. 앞은 -Y.

    python3 tools/assets/glim_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, ROPE, Vector, heap, pole, stone  # noqa: E402
from heama_kit import CHALK, CLOTH, DARK, GROOVE, IRON, PAPER, RING, SHUT, WOOD, mass, turned  # noqa: E402

WALL, SOOT, BAND, WIN, OUT, GREEN = "gl_wall", "gl_soot", "alloy_worn", "gl_window", "den_dark", "gl_signal"
RUBBLE, SHROOM, CAP = "under_rock", "gl_stem", "gl_cap"
TAU = math.tau


# ---------------------------------------------------------------- 손
def pane(p, x, y, z, w, h, lit, rz=0.0):
    """창 하나: 합금 테, 가로살 하나. 켜진 창은 안쪽이 노랗고 꺼진 창은 덧문이 내려왔다."""
    c, s = math.cos(rz), math.sin(rz)
    p.box((x, y, z), (w + .16, .12, h + .16), BAND, (0, 0, rz), .02)
    p.box((x + s * .07, y - c * .07, z), (w, .06, h), WIN if lit else OUT, (0, 0, rz), 0)
    p.box((x + s * .11, y - c * .11, z), (w, .04, .05), IRON, (0, 0, rz), 0)
    if not lit:
        p.box((x + s * .1, y - c * .1, z + h * .2), (w * .96, .05, h * .6), WOOD, (0, 0, rz), 0)


def house(p, x, y, w, d, z0, z1, g, lit=.45, seed=0, around=False):
    """매달린 집 한 채: 위로 갈수록 넓고, 밑동에서 세 단으로 좁아진다. z0 = 밑동 높이."""
    h = z1 - z0
    for k, (a, b, q) in enumerate(((0, .16, .55), (.14, .38, .8), (.36, 1.0, 1.0))):
        mass(p, (x, y, z0 + h * a), (w * q, d * q, h * (b - a)), .22, mat=SOOT if k == 0 else WALL, seed=seed + k)
        p.box((x, y, z0 + h * b), (w * q + .1, d * q + .1, .12), BAND, (0, 0, 0), .02)
    rows = max(1, int(h * .62 / 1.7))

    def windows(q, cx, cy, wide, deep):
        n = max(1, int(wide / 1.5))
        for r in range(rows):
            for i in range(n):
                if g.random() < .85:
                    pane(q, cx - wide / 2 + (i + .5) * wide / n, cy - deep / 2 - .03, z0 + h * .36 + 1.0 + r * 1.7, .62, .95, g.random() < lit)
    windows(p, x, y, w, d)
    if around:                                                         # 돌아서 서는 집: 옆과 뒤에도 창
        turned(p, 1, lambda q: windows(q, y, -x, d, w))
        turned(p, 2, lambda q: windows(q, -x, -y, w, d))
        turned(p, 3, lambda q: windows(q, -y, x, d, w))
    pane(p, x, y - d * .4 - .03, z0 + h * .27, .55, .6, g.random() < lit)
    p.tube([(x, y, z0 + .05), (x, y, z0 - .55)], .05, IRON, n=5)
    p.tube([(x + math.cos(t) * .2, y, z0 - .72 + math.sin(t) * .2) for t in (TAU * k / 10 for k in range(11))], .04, IRON, n=5)


def ladder(p, x, y, z0, z1, w=.5, sway=.12):
    for s in (-1, 1):
        p.tube([(x + s * w / 2, y, z1), (x + s * w / 2 + sway, y - .05, (z0 + z1) / 2), (x + s * w / 2, y, z0)], .03, ROPE, n=4)
    for k in range(int((z1 - z0) / .34)):
        z = z0 + .2 + k * .34
        q = sway * (1 - abs((z - z0) / (z1 - z0) * 2 - 1))
        p.tube([(x - w / 2 + q, y - .02, z), (x + w / 2 + q, y - .02, z)], .028, WOOD, n=5)


def rubble(p, w, d, g, n, h=.9, seed=0):
    for i in range(n):
        s = g.uniform(.5, 1.5)
        stone(p, (g.uniform(-w / 2, w / 2), g.uniform(-d / 2, d / 2), s * .28 * h), (s, s * .8, s * .75 * h), seed + i, g.uniform(0, 360), mat=(SOOT, WALL, RUBBLE)[i % 3])


def chain(p, a, b, r=.16, th=.045):
    a, b = Vector(a), Vector(b)
    n = max(2, int((b - a).length / (r * 1.55)))
    d = (b - a).normalized()
    u = d.cross(Vector((0, 0, 1)) if abs(d.z) < .8 else Vector((1, 0, 0))).normalized()
    v = d.cross(u)
    for k in range(n + 1):
        c = a.lerp(b, k / n)
        q = u if k % 2 else v
        p.tube([c + d * math.sin(t) * r + q * math.cos(t) * r * .7 for t in (TAU * j / 8 for j in range(9))], th, BAND, n=4)


# ---------------------------------------------------------------- 막는 것: 바닥까지 내려온 집 줄
def row(name, seed, spec, lit):
    p, g = Piece(), random.Random(seed)
    for i, (x, w, z0, z1) in enumerate(spec):
        house(p, x, g.uniform(-.2, .3), w, 3.2, z0, z1, g, lit, seed * 10 + i * 3)
    for a, b in zip(spec, spec[1:]):                                       # 집 사이 줄다리
        x0, x1, z = a[0] + a[1] * .4, b[0] - b[1] * .4, max(a[2], b[2]) + 2.0
        p.tube([(x0, -1.5, z), ((x0 + x1) / 2, -1.55, z - .3), (x1, -1.5, z)], .03, ROPE, n=4)
    w = spec[-1][0] + spec[-1][1] / 2 - spec[0][0] + spec[0][1] / 2
    rubble(p, w, 2.6, g, int(w * 1.5), 1.1, seed)
    p.save(name)


def gl_row_a():
    """매달린 집 줄 가: 세 채. 밑동이 어른 허리까지 내려왔다."""
    row("gl_row_a", 1, ((-3.3, 3.0, 1.0, 8.4), (0, 3.4, .6, 9.2), (3.4, 2.8, 1.5, 8.0)), .4)


def gl_row_b():
    """매달린 집 줄 나: 두 채. 하나는 밑동이 바닥에 닿아 깨졌다."""
    row("gl_row_b", 2, ((-2.3, 3.8, .2, 8.8), (2.2, 3.4, 1.3, 7.6)), .25)


def gl_row_c():
    """매달린 집 줄 다: 좁고 긴 네 채. 창이 거의 다 꺼졌다."""
    row("gl_row_c", 3, ((-4.0, 2.2, 1.6, 8.0), (-1.5, 2.3, .8, 9.0), (1.0, 2.2, 1.9, 8.6), (3.6, 2.4, .5, 7.8)), .12)


def gl_block():
    """뒤쪽에 겹쳐 보이는 큰 덩이: 층층이 창이 난 매달린 구역."""
    p, g = Piece(), random.Random(4)
    for i, (x, y, w, z0, z1) in enumerate(((-2.6, 0, 4.6, 1.5, 11.0), (2.4, .8, 4.8, .6, 12.0))):
        house(p, x, y, w, 4.4, z0, z1, g, .3, 40 + i * 3, True)
    rubble(p, 9, 4, g, 10, 1.3, 40)
    p.save("gl_block")


def gl_low():
    """떨어진 집 조각: 화면 앞쪽을 막는 낮은 더미. 창틀 하나가 하늘을 본다."""
    p, g = Piece(), random.Random(5)
    mass(p, (-.7, .1, -.3), (2.6, 1.8, 1.0), .2, (.18, -.16, 0), WALL, .2, 5)
    p.box((-.6, -.05, .82), (.9, .8, .1), BAND, (.18, -.16, .2), .02), p.box((-.6, -.05, .86), (.66, .56, .1), OUT, (.18, -.16, .2), 0)
    rubble(p, 4.2, 1.8, g, 8, .8, 50)
    p.save("gl_low")


# ---------------------------------------------------------------- 도시의 것
def gl_biglamp():
    """큰 등불: 도시 전체를 비추던 어른 여섯 키의 등. 사슬 넷에 매달려 바닥 가까이 내려왔다. 유리 안의 불은 셋 가운데 하나만 탄다."""
    p, g = Piece(), random.Random(6)
    for z, r, h in ((1.0, 1.5, .5), (6.4, 2.0, .7), (7.1, 1.3, .8)):
        p.sheet(lambda u, v, z=z, r=r, h=h: Vector((math.cos(u * TAU) * r * [.7, 1, 1, .6][round(v * 3)], math.sin(u * TAU) * r * [.7, 1, 1, .6][round(v * 3)], z + h * [0, .15, .85, 1][round(v * 3)])), 8, 3, BAND)
    for k in range(8):
        a = TAU * k / 8
        p.tube([(math.cos(a) * 1.45, math.sin(a) * 1.45, 1.4), (math.cos(a) * 2.05, math.sin(a) * 2.05, 4.0), (math.cos(a) * 1.9, math.sin(a) * 1.9, 6.5)], .11, IRON, n=6)
        if k in (0, 3, 6):
            continue
        b = TAU * (k + .5) / 8
        p.box((math.cos(b) * 1.72, math.sin(b) * 1.72, 4.0), (1.25, .05, 4.4), "hm_glass", (0, 0, b + math.pi / 2), 0)
    for i, (x, y) in enumerate(((0, -.4), (.55, .4), (-.55, .4))):
        p.tube([(x, y, 1.5), (x, y, 3.4 - i * .5)], .28, "crystal_dead" if i else "ember_heart", n=6, taper=.7)
    for k in range(4):
        a = TAU * (k + .5) / 4
        chain(p, (math.cos(a) * .9, math.sin(a) * .9, 7.8), (math.cos(a) * 2.2, math.sin(a) * 2.2, 11.5), .28, .08)
    for k in range(3):
        p.sheet(lambda u, v, k=k: Vector((math.cos(u * TAU) * [0, 3.2 - k * .55, 3.3 - k * .55][round(v * 2)], math.sin(u * TAU) * [0, 3.2 - k * .55, 3.3 - k * .55][round(v * 2)], [.24, .24, -.1][round(v * 2)] + k * .22)), 24, 2, (SOOT, WALL, SOOT)[k])
    p.save("gl_biglamp")


def gl_streetlamp():
    """거리 등: 굽은 합금 기둥이 위에서 내려온 사슬 등을 붙들었다. 유리는 성한데 심이 식었다."""
    p, g = Piece(), random.Random(7)
    mass(p, (0, .3, -.1), (.8, .8, .6), .15, mat=SOOT)
    p.tube([(0, .3, .4), (0, .32, 2.4), (0, .1, 3.3), (0, -.45, 3.6)], .085, IRON, n=7, taper=.8)
    chain(p, (0, -.45, 7.0), (0, -.45, 3.7), .1, .03)
    for z, r in ((3.45, .34), (2.55, .3)):
        p.tube([(0, -.45, z), (0, -.45, z + .14)], r, BAND, n=6)
    for k in range(6):
        a = TAU * k / 6
        p.tube([(math.cos(a) * .27, -.45 + math.sin(a) * .27, 2.6), (math.cos(a) * .31, -.45 + math.sin(a) * .31, 3.5)], .022, IRON, n=4)
    p.tube([(0, -.45, 2.7), (0, -.45, 3.3)], .13, "crystal_dead", n=6, taper=.6)
    p.save("gl_streetlamp")


def gl_wellgrate():
    """우물 창살: 야영지 우물 바닥과 이어진 통로를 막은 굵은 창살. 이쪽에서 걸어 잠갔고 살 둘이 안으로 휘었다."""
    p, g = Piece(), random.Random(8)
    for s in (-1, 1):
        mass(p, (s * 2.3, .3, -.2), (1.3, 1.5, 4.2), .25, mat=SOOT, seed=60 + s)
    mass(p, (0, .3, 3.7), (6.0, 1.6, .9), .25, mat=WALL)
    p.box((0, .8, 1.8), (3.5, .2, 3.9), OUT, (0, 0, 0), 0)
    for k in range(8):
        x = -1.5 + k * .43
        b = .35 if k in (3, 4) else 0
        p.tube([(x, 0, -.1), (x + (b if k == 4 else -b), .1 + b, 1.5), (x, 0, 3.8)], .065, IRON, n=6)
    for z in (.7, 2.6):
        p.box((0, -.02, z), (3.5, .1, .16), BAND, (0, 0, 0), .02)
    p.box((.9, -.16, 1.65), (.7, .22, .5), IRON, (0, 0, 0), .04), p.box((.9, -.29, 1.6), (.1, .04, .2), OUT, (0, 0, 0), 0)
    p.save("gl_wellgrate")


def gl_stairdown():
    """아랫거리로 내려가는 젖은 계단: 물때 낀 돌턱 사이로 검은 물이 찰랑인다. 난간 끝에 물 높이를 적은 나무 자."""
    p, g = Piece(), random.Random(9)
    for k in range(6):
        p.box((0, 1.6 - k * .55, .06 - .02 * k), (3.6, .62, .2), SOOT if k % 2 else RUBBLE, (math.radians(-3), 0, 0), .04)
    p.box((0, 2.6, .02), (3.6, 1.6, .12), OUT, (0, 0, 0), 0)
    for s in (-1, 1):
        mass(p, (s * 2.1, .9, -.2), (.6, 5.0, 1.0), .16, mat=WALL, seed=70 + s)
    mass(p, (0, 3.5, -.2), (4.8, .7, 2.6), .2, mat=SOOT, seed=72)
    p.box((-2.1, -1.4, 1.3), (.16, .07, 2.6), WOOD, (0, .04, 0), .01)
    for k in range(9):
        p.box((-2.1, -1.45, .4 + k * .24), (.12 if k % 3 else .2, .02, .025), CHALK, (0, 0, 0), 0)
    p.save("gl_stairdown")


def gl_ladder():
    """줄사다리 자리: 위 집에서 내린 사다리와 짐 바구니, 밑에 깐 멍석과 벗어 둔 신."""
    p, g = Piece(), random.Random(10)
    ladder(p, -.5, 0, .1, 7.5, .55, .2)
    p.tube([(1.0, 0, 7.5), (1.0, 0, 1.35)], .025, ROPE, n=4)
    p.sheet(lambda u, v: Vector((1.0 + math.cos(u * TAU) * (.42 - .1 * (1 - v)), math.sin(u * TAU) * (.42 - .1 * (1 - v)), .55 + v * .5)), 14, 3, WOOD)
    for a in (0, TAU / 3, TAU * 2 / 3):
        p.tube([(1.0 + math.cos(a) * .4, math.sin(a) * .4, 1.05), (1.0, 0, 1.45)], .018, ROPE, n=4)
    p.box((-.4, -.6, .02), (1.8, 1.2, .04), CLOTH, (0, 0, .12), 0)
    for x in (-.9, -.65):
        p.box((x, -.75, .1), (.13, .32, .1), "hide", (0, 0, .2), .03)
    p.save("gl_ladder", both=(WOOD,))


def gl_stall():
    """버섯 장수의 자리: 뒤집은 문짝 상에 갓을 말려 엮은 줄, 등 하나를 천으로 반쯤 가렸다."""
    p, g = Piece(), random.Random(11)
    p.box((0, 0, .82), (2.6, 1.1, .09), WOOD, (0, 0, .03), .02)
    for x in (-1.0, 1.0):
        mass(p, (x, 0, -.05), (.4, .8, .85), .1, mat=SOOT)
    for s in (-1.35, 1.35):
        pole(p, (s, .5, -.1), (s, .5, 2.5), .05, seed=int(s * 3))
    p.tube([(-1.35, .5, 2.4), (1.35, .5, 2.4)], .03, WOOD, n=5)
    for k in range(7):
        x = -1.1 + k * .37
        n = g.randrange(3, 6)
        p.tube([(x, .5, 2.38), (x, .5, 2.3 - n * .2)], .008, ROPE, n=3)
        for i in range(n):
            p.tube([(x, .5, 2.2 - i * .2), (x, .5, 2.14 - i * .2)], .11, CAP, n=9, taper=.5)
    for i in range(9):
        x, y = g.uniform(-1.1, .6), g.uniform(-.4, .3)
        p.tube([(x, y, .86), (x, y, .98)], .035, SHROOM, n=6), p.tube([(x, y, .97), (x, y, 1.04)], .12, CAP, n=9, taper=.4)
    p.box((1.0, -.1, 1.02), (.24, .24, .32), BAND, (0, 0, .2), .02), p.box((1.0, -.23, 1.02), (.14, .03, .2), "ember_heart", (0, 0, .2), 0), p.box((1.02, .02, 1.2), (.36, .34, .1), CLOTH, (.1, 0, .2), .04)
    p.save("gl_stall")


def gl_mushbed():
    """버섯밭 두렁: 떨어진 집 벽으로 막은 긴 흙판에 갓 버섯이 줄지어 섰다. 켜진 것 셋만 옅게 빛난다."""
    p, g = Piece(), random.Random(12)
    for s in (-1, 1):
        for k in range(3):
            mass(p, (-1.7 + k * 1.7, s * .85, -.1), (1.6, .26, .48 + g.uniform(-.06, .06)), .08, (0, 0, 0), WALL if k % 2 else SOOT, .15, 80 + k)
    heap(p, (0, 0, .02), 2.6, .8, .42, "soil_tilled", 12)
    for i in range(26):
        x, y, h = -2.3 + i * .184 + g.uniform(-.05, .05), (i % 3 - 1) * .36 + g.uniform(-.06, .06), g.uniform(.22, .6)
        p.tube([(x, y, .2), (x + g.uniform(-.04, .04), y, .3 + h)], .045, SHROOM, n=6, taper=.8)
        p.sheet(lambda u, v, x=x, y=y, h=h: Vector((x + math.cos(u * TAU) * .2 * math.sin(v * 1.6), y + math.sin(u * TAU) * .2 * math.sin(v * 1.6), .3 + h + .15 * math.cos(v * 1.6))), 9, 3, "gl_capglow" if i in (5, 6, 18) else CAP)
    p.save("gl_mushbed")


# ---------------------------------------------------------------- 물길과 성소 길목
def gl_conduits():
    """빛 도관 다섯: 벽을 따라 위로 오르는 굵은 관. 하나만 아직 빛이 달리고 나머지는 이음매에서 물이 샌다."""
    p, g = Piece(), random.Random(13)
    mass(p, (0, .7, -.2), (5.2, .8, 6.6), .2, mat=SOOT, seed=90)
    for i in range(5):
        x = -2.0 + i * 1.0
        p.tube([(x, 0, -.2), (x, .02, 3.2), (x, 0, 7.4)], .34, BAND, n=12)
        for z in (.9, 2.9, 4.9):
            p.tube([(x, 0, z), (x, 0, z + .22)], .42, IRON, n=12)
        p.box((x, -.34, 1.95), (.13, .05, 1.5), "rune_groove_glow" if i == 3 else GROOVE, (0, 0, 0), 0), p.box((x, -.34, 3.95), (.13, .05, 1.5), "rune_groove_glow" if i == 3 else GROOVE, (0, 0, 0), 0)
    p.save("gl_conduits")


def gl_sluice():
    """수문: 두 기둥 사이 내려 닫힌 합금 판과 어른 둘이 돌리는 손바퀴. 판에 물 높이 금 세 줄."""
    p, g = Piece(), random.Random(14)
    for s in (-1, 1):
        mass(p, (s * 2.5, .2, -.2), (1.2, 1.6, 4.6), .22, mat=WALL, seed=100 + s)
        p.box((s * 1.86, 0, 2.2), (.16, .5, 4.4), IRON, (0, 0, 0), .02)
    mass(p, (0, .2, 4.2), (6.4, 1.5, .8), .22, mat=SOOT)
    p.box((0, .05, 1.7), (3.6, .22, 3.4), BAND, (0, 0, 0), .04)
    for k, z in enumerate((.9, 1.7, 2.5)):
        p.box((0, -.08, z), (3.2, .03, .06), GROOVE, (0, 0, 0), 0), p.box((-1.2 + k * .2, -.09, z + .18), (.5, .02, .12), CHALK, (0, 0, 0), 0)
    c = Vector((2.5, -.85, 1.7))
    p.tube([c + Vector((math.cos(a) * .75, 0, math.sin(a) * .75)) for a in (TAU * k / 20 for k in range(21))], .06, IRON, n=6)
    for k in range(3):
        a = math.pi * k / 3
        p.tube([c + Vector((math.cos(a) * .75, 0, math.sin(a) * .75)), c - Vector((math.cos(a) * .75, 0, math.sin(a) * .75))], .04, IRON, n=5)
    p.tube([c + Vector((0, -.08, 0)), c + Vector((0, .4, 0))], .13, BAND, n=9)
    p.save("gl_sluice")


def gl_boat():
    """물 파수의 배: 떨어진 처마 판을 두드려 만든 납작한 배. 바닥에 장화 두 켤레와 물 재는 막대."""
    p, g = Piece(), random.Random(15)
    def f(u, v):
        x = -1.9 + 3.8 * u; w = .62 * (1 - abs(u * 2 - 1) ** 2.6) + .05
        a = (v - .5) * 2
        return Vector((x, a * w, .1 + .38 * abs(a) ** 2.2 + .22 * abs(u * 2 - 1) ** 3))
    p.sheet(f, 16, 8, BAND)
    for u in (.3, .62):
        p.box((-1.9 + 3.8 * u, 0, .36), (.24, 1.0, .05), WOOD, (0, 0, 0), .01)
    p.tube([(-1.3, -.2, .3), (1.9, .25, .62)], .03, WOOD, n=5)
    for i in range(4):
        x = .35 + (i // 2) * .5
        p.tube([(x + (i % 2) * .18, .1, .2), (x + (i % 2) * .18, .1, .55)], .075, "hide", n=8)
    p.save("gl_boat", both=(BAND,))


def gl_shoes():
    """벗어 둔 신: 가지런한 스무 켤레가 한쪽을 향했다. 줄 밖에 아이 신 한 켤레, 그 옆에 글씨 쓴 천."""
    p, g = Piece(), random.Random(16)
    for r in range(2):
        for k in range(10):
            for s in (-.08, .08):
                x, y = -2.0 + k * .44 + s, r * .55
                p.box((x, y, .05), (.11, .3, .07), ("hide", IRON, CLOTH)[(k + r) % 3], (0, 0, g.uniform(-.06, .06)), .02), p.box((x, y + .09, .11), (.1, .12, .08), ("hide", IRON, CLOTH)[(k + r) % 3], (0, 0, 0), .02)
    for s in (-.05, .05):
        p.box((1.5 + s, -.75, .035), (.07, .18, .05), "hide", (0, 0, .3), .015)
    p.box((1.9, -.8, .015), (.5, .34, .02), CLOTH, (0, 0, -.2), 0)
    p.save("gl_shoes")


def gl_snuffed():
    """끈 등 받침: 교단이 모아 온 등 열둘. 심을 뽑아 앞에 나란히 뉘었다."""
    p, g = Piece(), random.Random(17)
    for k in range(3):
        mass(p, (0, .9 - k * .55, -.05), (3.6 - k * .3, .6, 1.2 - k * .42), .12, mat=SOOT if k % 2 else WALL, seed=110 + k)
    for r in range(3):
        for i in range(4):
            x, y, z = -1.2 + i * .8, .9 - r * .55, 1.15 - r * .42
            p.tube([(x, y, z), (x, y, z + .1)], .15, BAND, n=6), p.tube([(x, y, z + .38), (x, y, z + .46)], .13, BAND, n=6)
            for q in range(4):
                a = TAU * q / 4 + .4
                p.tube([(x + math.cos(a) * .12, y + math.sin(a) * .12, z + .08), (x + math.cos(a) * .12, y + math.sin(a) * .12, z + .4)], .014, IRON, n=3)
    for i in range(12):
        p.tube([(-1.5 + i * .27, -.75, .03), (-1.45 + i * .27, -1.05, .03)], .022, "char_stalk", n=5)
    p.save("gl_snuffed")


# ---------------------------------------------------------------- 짐 길과 외곽 요새
def gl_wagon():
    """짐 수레: 집만 한 사슬 고리 하나를 뉘어 실은 여덟 바퀴 틀. 덮개가 벗겨져 바닥에 끌린다."""
    p, g = Piece(), random.Random(18)
    p.box((0, 0, 1.05), (6.4, 2.8, .34), IRON, (0, 0, 0), .06)
    for x in (-2.4, -.8, .8, 2.4):
        for s in (-1, 1):
            p.tube([(x, s * 1.42, .62), (x, s * 1.7, .62)], .62, BAND, n=14), p.tube([(x, s * 1.4, .62), (x, s * 1.76, .62)], .16, IRON, n=8)
    p.tube([(math.cos(a) * 2.4, math.sin(a) * 1.05, 1.62) for a in (TAU * k / 26 for k in range(27))], .4, RING, n=10)
    for a in (.5, 2.2, 4.0, 5.6):
        p.tube([(math.cos(a) * 2.4, math.sin(a) * 1.05 - .5, 1.2), (math.cos(a) * 2.4, math.sin(a) * 1.05, 2.1), (math.cos(a) * 2.4, math.sin(a) * 1.05 + .5, 1.2)], .05, ROPE, n=5)
    p.sheet(lambda u, v: Vector((1.0 + u * 2.6, -1.0 - v * 1.7, max(.04, 2.1 - v * 2.6 - .25 * math.sin(u * 7)))), 12, 9, "levy_cloth")
    p.box((3.1, -1.46, 1.35), (.5, .03, .36), PAPER, (0, 0, 0), 0)
    p.save("gl_wagon", both=("levy_cloth",))


def gl_wagon_empty():
    """버려진 열째 짐 틀: 바퀴 둘이 빠져 기운 빈 틀. 고리를 묶던 줄만 남았다."""
    p, g = Piece(), random.Random(19)
    r = math.radians(9)
    p.box((0, 0, .85), (6.2, 2.8, .32), IRON, (0, r, 0), .06)
    for x, s in ((-2.4, 1), (-2.4, -1), (-.8, 1), (.8, -1), (-.8, -1)):
        p.tube([(x, s * 1.42, .62), (x, s * 1.7, .62)], .62, BAND, n=14)
    p.tube([(2.6, -2.4, .12), (2.6, -2.4, .4)], .62, BAND, n=14)
    for i in range(3):
        p.tube([(-1.8 + i * 1.6, -1.3, 1.2 - i * .24), (-1.6 + i * 1.6, -1.9, .3), (-1.0 + i * 1.6, -2.4, .05), (-.4 + i * 1.6, -2.1, .04)], .05, ROPE, n=5)
    p.save("gl_wagon_empty")


def gl_fortgate():
    """외곽 요새 문: 매달린 도시를 등지고 선 두꺼운 벽. 문짝에 안에서 두드린 자국이 났고, 위에 빈 이름칸이 열둘."""
    p, g = Piece(), random.Random(20)
    for s in (-1, 1):
        mass(p, (s * 5.2, .4, -.3), (4.6, 2.6, 7.6), .3, mat=SOOT, seed=120 + s)
        for k in range(3):
            p.box((s * 5.2, -.95, 1.4 + k * 1.9), (3.8, .16, .3), IRON, (0, 0, 0), .03)
    mass(p, (0, .5, 5.0), (6.4, 2.2, 2.2), .3, mat=WALL)
    for i in range(12):
        p.box((-2.55 + (i % 6) * 1.02, -.66, 5.75 + (i // 6) * .62), (.8, .08, .42), BAND if i % 5 else OUT, (0, 0, 0), .02)
    for s in (-1, 1):
        p.box((s * 1.45, .1, 2.4), (2.8, .34, 5.0), "crown_plate", (0, 0, 0), .05)
        for z in (.8, 2.5, 4.2):
            p.box((s * 1.45, -.12, z), (2.7, .1, .24), IRON, (0, 0, 0), .02)
        for i in range(6):
            a = g.uniform(0, TAU)
            p.tube([(s * 1.45 + math.cos(a) * .5, -.1, 1.6 + math.sin(a) * .35), (s * 1.45 + math.cos(a) * .5, -.2, 1.6 + math.sin(a) * .35)], .13, "crown_plate", n=7, taper=.5)
    p.save("gl_fortgate")


def gl_signal():
    """신호 등: 높은 쇠 다리 끝에 덧문 달린 연둣빛 등. 도시 쪽을 겨눴다. 밑에 신호 부호를 적은 판."""
    p, g = Piece(), random.Random(21)
    for a in (.5, 2.6, 4.7):
        p.tube([(math.cos(a) * 1.0, math.sin(a) * 1.0, -.2), (math.cos(a) * .22, math.sin(a) * .22, 4.6)], .07, IRON, n=6)
    for z in (1.5, 3.0):
        q = 1.0 - .78 * z / 4.6
        p.tube([(math.cos(a) * q, math.sin(a) * q, z) for a in (.5, 2.6, 4.7, .5 + TAU)], .035, IRON, n=4)
    p.tube([(0, .35, 5.0), (0, -.45, 5.0)], .5, BAND, n=14), p.tube([(0, -.44, 5.0), (0, -.5, 5.0)], .4, GREEN, n=14)
    for k in range(4):
        p.box((0, -.62, 4.72 + k * .19), (.86, .03, .15), IRON, (math.radians(-38), 0, 0), 0)
    p.box((0, -1.05, .95), (1.1, .06, .8), WOOD, (math.radians(-14), 0, 0), .01)
    for r in range(4):
        for k in range(5):
            p.box((-.4 + k * .2, -1.12 + r * .035, .68 + r * .17), (.12 if (k + r) % 2 else .04, .02, .035), CHALK, (math.radians(-14), 0, 0), 0)
    p.save("gl_signal")


def gl_names():
    """이름표 벽: 병사들의 쇠 이름표 이백이 못에 걸렸다. 가운데 한 줄은 못만 남았다. 폭 5m."""
    p, g = Piece(), random.Random(22)
    mass(p, (0, .4, -.2), (5.2, .6, 3.6), .15, mat=SOOT, seed=130)
    for r in range(10):
        for k in range(20):
            x, z = -2.3 + k * .242, .55 + r * .29
            p.box((x, .07, z + .1), (.03, .08, .03), IRON, (0, 0, 0), 0)
            if r != 5 and g.random() < .93:
                p.box((x, .05, z), (.15, .02, .2), BAND, (0, g.uniform(-.2, .2), 0), 0)
    p.save("gl_names")


def gl_roll():
    """명부대: 비스듬한 쇠 상에 펼친 두꺼운 장부. 펜이 마지막 줄 빈칸 위에 놓였다. 옆에 사람 수를 세는 구슬 줄."""
    p, g = Piece(), random.Random(23)
    mass(p, (0, .1, -.05), (1.7, .9, 1.0), .12, mat=SOOT)
    p.box((0, -.02, 1.08), (1.8, 1.0, .08), IRON, (math.radians(14), 0, 0), .02)
    for s in (-1, 1):
        p.box((s * .36, -.05, 1.17), (.7, .78, .09), PAPER, (math.radians(14), math.radians(s * 4), 0), .01)
        for r in range(7):
            p.box((s * .36, .22 - r * .09, 1.28 - r * .022), (.52 if r < 6 or s < 0 else .16, .015, .012), IRON, (math.radians(14), 0, 0), 0)
    p.tube([(.2, -.35, 1.16), (.55, -.2, 1.26)], .014, WOOD, n=5)
    for s in (-1, 1):
        p.tube([(1.3 + s * .5, .2, -.1), (1.3 + s * .5, .2, 1.9)], .04, IRON, n=5)
    for r in range(4):
        z = .8 + r * .3
        p.tube([(.8, .2, z), (1.8, .2, z)], .012, IRON, n=4)
        for k in range(3 + r):
            p.tube([(.9 + k * .13, .2, z), (.98 + k * .13, .2, z)], .06, BAND, n=7)
    p.save("gl_roll")


def gl_liftfoot():
    """승강로 바닥: 대성당에서 내려온 판이 멎은 자리. 여덟모 받침과 위로 사라지는 사슬 셋, 도시 쪽으로 놓인 디딤판."""
    p, g = Piece(), random.Random(24)
    for k, (r, h, m) in enumerate(((5.0, .16, SOOT), (4.3, .3, "ms_plate"))):
        q = [(math.cos(math.radians(22.5 + 45 * j)) * r, math.sin(math.radians(22.5 + 45 * j)) * r) for j in range(8)]
        p.sheet(lambda u, v, q=q, h=h: Vector((q[round(u * 8) % 8][0] * [0, .98, 1, 1][round(v * 3)], q[round(u * 8) % 8][1] * [0, .98, 1, 1][round(v * 3)], [h, h, h - .05, -.2][round(v * 3)])), 8, 3, m)
    for k in range(8):
        a = math.radians(45 * k)
        p.box((math.cos(a) * 2.7, math.sin(a) * 2.7, .31), (1.9, .12, .03), GROOVE, (0, 0, a), 0)
    for a in (45, 135, 225):
        x, y = math.cos(math.radians(a)) * 3.8, math.sin(math.radians(a)) * 3.8
        p.box((x, y, .55), (.7, .7, .6), IRON, (0, 0, math.radians(a)), .06), chain(p, (x, y, .9), (x, y, 9.5), .24, .07)
    p.save("gl_liftfoot")


def gl_hut():
    """바깥 마을 집: 떨어진 집 하나를 뒤집힌 채로 고쳐 산다. 창이 문이 되었고 지붕이던 데가 바닥이다. 창 하나에 불."""
    p, g = Piece(), random.Random(25)
    mass(p, (0, .6, -.3), (4.4, 3.4, 3.2), .3, (0, math.radians(5), 0), WALL, .08, 140)
    p.box((0, .6, 2.55), (4.6, 3.6, .14), BAND, (0, math.radians(5), 0), .02), p.box((0, .6, 1.0), (4.5, 3.5, .1), BAND, (0, math.radians(5), 0), .02)
    p.box((-1.0, -1.12, .95), (1.1, .14, 1.9), OUT, (0, math.radians(5), 0), 0), p.box((-1.05, -1.2, 1.1), (1.0, .05, 1.5), CLOTH, (0, math.radians(3), 0), 0)
    pane(p, 1.1, -1.12, 1.55, .8, .7, True)
    for i in range(3):
        p.tube([(-1.6 + i * 1.5, .3, 2.6), (-1.5 + i * 1.5, .3, 3.5 + i * .3)], .14, SOOT, n=8, taper=.85)
    p.box((1.6, -1.7, .25), (.9, .5, .5), WOOD, (0, 0, .1), .02), p.tube([(-2.1, -1.4, 0), (-2.1, -1.4, .8)], .28, BAND, n=11)
    p.save("gl_hut")


def gl_fallen():
    """떨어진 거리 토막: 창이 옆으로 누운 집 두 채가 반쯤 박혔다. 등 하나가 아직 창가에 걸렸다."""
    p, g = Piece(), random.Random(26)
    for i, (x, a, w) in enumerate(((-2.4, 24, 4.4), (2.2, -17, 3.8))):
        t = math.radians(a)
        mass(p, (x, .4, -.9), (w, 3.2, 4.4 - i * .8), .25, (math.radians(6), t, 0), WALL if i else SOOT, .12, 150 + i)
        for k in range(3):
            q = Vector((x + (k - 1) * 1.15 * math.cos(t) + 2.0 * math.sin(t), -1.42, 1.5 - (k - 1) * 1.15 * math.sin(t) - i * .3))
            p.box(q, (.8, .16, 1.0), BAND, (0, t, 0), .02), p.box(q + Vector((0, -.07, 0)), (.6, .06, .8), OUT, (0, t, 0), 0)
    p.box((-1.2, -1.75, 1.9), (.26, .26, .4), BAND, (0, .2, 0), .02), p.box((-1.2, -1.9, 1.9), (.15, .03, .25), "ember_heart", (0, .2, 0), 0)
    rubble(p, 8, 2.4, g, 12, .9, 150)
    p.save("gl_fallen")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("gl_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
