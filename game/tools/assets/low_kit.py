"""새 땅마다 길섶에 깔리는 낮은 조각(12-24, 기획서 29 「한 가지가 셋에 하나를 넘지 않게」).

협곡·하늘못·잔광 도시·기관 홀·저수조·두 균열·요새는 낮은 조각이 한 가지뿐이라 한 구역 물건의 40~74%가 같은 모델이었다.
땅마다 넷에서 여섯을 새로 만들고, 어느 구역에 무엇을 섞을지는 tools/maps/low_mix.py가 정한다. 크기는 갈음하는 원래 조각에 맞춘다.
수천 번 놓이므로 삼각형을 300 안팎으로 묶는다.

    python3 tools/assets/low_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import CHAR, CLOTH, IRON, PALE, Piece, ROPE, SOIL, STRAW, Vector, WOOD, blades, heap, pole  # noqa: E402
from own_bulwark import ALLOY, DARK, PLATE, RUST  # noqa: E402
from mathutils import Euler, Matrix  # noqa: E402

TAU = math.tau
RED, SALT, WHITE, SHADE, GLASS, DUST = "canyon_rock", "salt_red", "hm_white", "hm_shade", "hm_glass", "hm_dust"
WALL, SOOT, BAND, ROCK = "gl_wall", "gl_soot", "alloy_worn", "under_rock"
BRASS, CAST, DEAD, FROST = "cg_brass", "cg_stone", "cg_soot", "cg_frost"


def chip(p, c, s, mat, rot=(0, 0, 0), g=None):
    """모난 돌판 하나: 네 귀를 옆으로 밀고 윗면을 기울인 여섯 면. 면마다 평평하다(귀를 따로 밀면 면이 접혀 구긴 종이로 보였다)."""
    n = len(p.bm.verts)
    p.box((0, 0, 0), s, mat, bevel=0)
    p.bm.verts.ensure_lookup_table()
    new = p.bm.verts[n:]
    if g:
        push = [(g.uniform(-.16, .16), g.uniform(-.16, .16), g.uniform(-.12, .12)) for _ in new]
        tilt_x, tilt_y = push[0][2] * 1.6, push[1][2] * 1.6
        for v in new:
            up, a, b = v.co.z > 0, v.co.x / s[0], v.co.y / s[1]       # a·b = ±.5: 어느 귀인가
            corner = push[(2 if a > 0 else 0) + (1 if b > 0 else 0)]
            v.co += Vector((corner[0] * s[0], corner[1] * s[1], (a * tilt_x + b * tilt_y) * s[2] if up else 0))
    turn = Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4()
    for v in new:
        v.co = turn @ v.co


def scatter(p, g, n, rx, ry, lo, hi, mats, flat=.35, lean=.35):
    for k in range(n):
        a, d = g.uniform(0, TAU), g.uniform(0, 1) ** .7
        s = g.uniform(lo, hi) * (1.15 - .5 * d)
        chip(p, (math.cos(a) * d * rx, math.sin(a) * d * ry, s * flat * .4), (s, s * g.uniform(.6, .95), s * flat), mats[k % len(mats)], (g.uniform(-lean, lean), g.uniform(-lean, lean), g.uniform(0, TAU)), g)


# ================================================================ 사슬 협곡(원래 조각 폭 1.8m)
def lw_c_scree():
    """흘러내린 자갈 부채: 벼랑 쪽은 굵고 길 쪽은 잘다."""
    p, g = Piece(), random.Random(1)
    heap(p, (0, .15, 0), .8, .6, .16, SOIL, 2, 0, 12, 3)
    for k in range(20):
        t = k / 19
        s = .34 - .22 * t
        chip(p, (g.uniform(-.35, .35) * (1 + 1.6 * t), .6 - 1.4 * t, s * .3 + .1 * (1 - t)), (s, s * .8, s * .55), RED, (g.uniform(-.6, .6), g.uniform(-.6, .6), g.uniform(0, 6)), g)
    p.save("lw_c_scree")


def lw_c_fins():
    """바람에 깎여 선 얇은 켜: 붉은 판이 책장처럼 비스듬히 섰다."""
    p, g = Piece(), random.Random(2)
    for k in range(6):
        h = (.45, .8, .62, .95, .5, .3)[k]
        chip(p, (-.7 + k * .27, .1 * math.sin(k * 2), h * .42), (.13, .75 - .06 * k, h), RED, (0, .3, .16), g)
    heap(p, (0, 0, 0), .9, .55, .1, SOIL, 4, 0, 12, 2)
    p.save("lw_c_fins")


def lw_c_drift():
    """붉은 모래 자락: 바람이 민 쪽으로 꼬리가 길고 등에 잔물결이 가로로 졌다(가운데가 봉긋한 원뿔은 작은 화산으로 보였다)."""
    p = Piece()

    def f(u, v):
        a = u * TAU
        jag = 1 + .1 * math.sin(a * 3 + 1) + .07 * math.sin(a * 7)
        x, y = math.cos(a) * v * jag * (1.15 if math.cos(a) > 0 else .8), math.sin(a) * v * jag * .72
        crest = math.exp(-((x + .28 - .35 * y * y) / (.62 if x > -.28 else .26)) ** 2)      # 바람받이는 길고 뒤쪽은 가파르다
        return Vector((x, y, .24 * crest * (1 - v ** 2) + .014 * math.sin(x * 21 + y * 5) * (1 - v) - .02 * v))
    p.sheet(f, 22, 7, SALT)
    p.save("lw_c_drift")


def lw_c_links():
    """삭은 사슬 고리: 반쯤 묻힌 고리 셋. 하나는 벌어졌다."""
    p = Piece()
    for k, (x, y, a, t, part) in enumerate(((-.45, .1, .3, .5, 1.0), (.1, -.1, 1.5, 1.2, 1.0), (.6, .2, .1, .35, .78))):
        n = 12
        pts = []
        for j in range(int(n * part) + 1):
            b = TAU * j / n
            q = Vector((math.cos(b) * .4, math.sin(b) * .25 * math.cos(t), math.sin(b) * .25 * math.sin(t) + .1))
            pts.append(Vector((x + q.x * math.cos(a) - q.y * math.sin(a), y + q.x * math.sin(a) + q.y * math.cos(a), q.z)))
        p.tube(pts, .07, RUST, n=5)
    heap(p, (0, .05, 0), .85, .5, .1, SOIL, 6, 0, 12, 2)
    p.save("lw_c_links")


def lw_c_thorn():
    """마른 가시덤불: 켜 틈에서 자라다 말랐다."""
    p, g = Piece(), random.Random(5)
    chip(p, (0, .1, .1), (.8, .55, .26), RED, (.1, .1, .4), g)
    for k in range(13):
        a = TAU * k / 13 + g.uniform(-.2, .2)
        r, h = g.uniform(.45, .85), g.uniform(.25, .6)
        m = Vector((math.cos(a) * r * .5, math.sin(a) * r * .5, h))
        p.tube([(0, .1, .15), m, m + Vector((math.cos(a + .5) * .3, math.sin(a + .5) * .3, -.12))], .022, "bark_dry", n=3, taper=.3)
        p.tube([m, m + Vector((math.cos(a - .8) * .25, math.sin(a - .8) * .25, .14))], .014, "bark_dry", n=3, taper=.3)
    p.save("lw_c_thorn")


def lw_c_cut():
    """떼다 만 돌: 쐐기 구멍이 줄지은 네모 돌과 쪼갠 조각."""
    p, g = Piece(), random.Random(6)
    chip(p, (-.2, .1, .24), (1.0, .7, .5), RED, (.04, .06, .15), g)
    for k in range(5):
        p.box((-.55 + k * .18, -.16 + k * .027, .51), (.06, .07, .02), DARK, (0, 0, .15), 0)
    chip(p, (.62, -.15, .13), (.5, .6, .26), RED, (.2, -.2, .7), g), chip(p, (.35, -.62, .07), (.4, .25, .14), RED, (0, .1, 1.2), g), chip(p, (-.6, -.6, .06), (.3, .22, .12), RED, (0, 0, .4), g)
    p.save("lw_c_cut")


# ================================================================ 하늘못·하마르(원래 조각 폭 2m)
def lw_h_tiles():
    """쏟아진 지붕 판: 흰 비늘 판이 미끄러져 겹쳤다."""
    p, g = Piece(), random.Random(11)
    for k in range(15):
        t = k / 14
        chip(p, (-.8 + 1.6 * t + g.uniform(-.1, .1), .3 * math.sin(k * 2.3), .06 + .22 * math.sin(math.pi * t)), (.42, .34, .05), WHITE if k % 3 else SHADE, (g.uniform(-.25, .25), -.35 + g.uniform(-.15, .15), g.uniform(-.5, .5)))
    p.save("lw_h_tiles")


def lw_h_steps():
    """부러진 문턱 계단: 흰 돌 두 단이 한쪽으로 주저앉았다."""
    p, g = Piece(), random.Random(12)
    chip(p, (0, .15, .12), (1.7, .8, .26), WHITE, (.05, .1, .04), g), chip(p, (-.15, .3, .34), (1.15, .5, .24), WHITE, (.05, .1, .04), g)
    for x, y in ((.7, -.55), (-.5, -.6), (.95, .1)):
        chip(p, (x, y, .08), (.34, .24, .16), SHADE, (.2, .2, x), g)
    p.save("lw_h_steps")


def lw_h_drift():
    """창턱까지 밀린 잿빛 먼지: 부러진 널판에 기대 쌓였다."""
    p = Piece()
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * v * .98, math.sin(u * TAU) * v * .65 + .1, .3 * (1 - v ** 1.5) * (1 + .4 * math.sin(u * TAU)))), 16, 4, DUST)
    p.box((0, .5, .24), (1.5, .06, .5), WOOD, (-.3, .06, .05), 0), p.box((.5, -.35, .08), (.7, .16, .05), WOOD, (0, .1, .6), 0)
    p.save("lw_h_drift")


def lw_h_rail():
    """휜 난간: 발코니에서 떨어진 합금 난간 한 토막."""
    p = Piece()
    f = lambda t, h: Vector((-.95 + 1.9 * t, .25 * math.sin(t * 5) + h * .55, .06 + h * .34 + .12 * math.sin(t * 4)))
    for h in (0, 1.0):
        p.tube([f(k / 6, h) for k in range(7)], .035, ALLOY, n=5)
    for k in range(8):
        if k != 5:
            p.tube([f(k / 7, 0), f(k / 7, 1.0)], .02, ALLOY, n=4)
    p.save("lw_h_rail")


def lw_h_awning():
    """내려앉은 차양: 가게 천이 살대째 떨어져 접혔다."""
    p = Piece()
    p.sheet(lambda u, v: Vector((-.85 + 1.7 * u, -.55 + 1.1 * v, .06 + .2 * abs(math.sin(u * 9 + v * 2)) * (1 - .5 * v) + .1 * v)), 14, 5, CLOTH)
    p.tube([(-.95, .55, .12), (0, .6, .3), (.95, .5, .1)], .035, WOOD, n=5), p.tube([(-.7, -.6, .05), (-.55, .55, .2)], .025, WOOD, n=4), p.tube([(.6, -.65, .05), (.5, .55, .22)], .025, WOOD, n=4)
    p.save("lw_h_awning", (CLOTH,))


def lw_h_planter():
    """깨진 화분: 문간에 두던 네모 화분이 갈라져 마른 흙이 쏟아졌다."""
    p, g = Piece(), random.Random(16)
    for x, y, w, d, r in ((-.42, .1, .06, .8, .1), (.42, .1, .06, .8, -.25), (0, .5, .9, .06, 0)):
        chip(p, (x, y, .24), (w, d, .48), WHITE, (0, r, 0))
    chip(p, (.2, -.6, .05), (.6, .4, .06), WHITE, (.1, 0, .5)), heap(p, (0, -.05, 0), .6, .7, .32, SOIL, 3, 0, 12, 3)
    for k in range(6):
        a = TAU * k / 6
        p.tube([(.05, .1, .25), (math.cos(a) * .18, .1 + math.sin(a) * .18, .55), (math.cos(a) * .4, .1 + math.sin(a) * .35, .5)], .016, "bark_dry", n=3, taper=.4)
    p.save("lw_h_planter")


# ================================================================ 잔광 도시(원래 조각 폭 4.8m)
def lw_g_beams():
    """떨어진 들보: 집을 잇던 들보 넷이 엇걸렸고 하나에 창틀이 붙어 있다."""
    p, g = Piece(), random.Random(21)
    for a, b, r in (((-2.1, -.6, .2), (1.6, .5, .45), .16), ((-1.2, 1.0, .15), (1.9, -.7, .6), .14), ((-.4, -1.1, .12), (.9, 1.2, .8), .13), ((.2, .9, .15), (2.2, .8, .2), .12)):
        a, b = Vector(a), Vector(b)
        p.tube([a, b], r, WOOD, n=5)
    p.box((-1.2, -.3, .5), (.9, .1, 1.0), BAND, (.5, .2, .3), 0), p.box((-1.2, -.36, .5), (.7, .06, .8), DARK, (.5, .2, .3), 0)
    scatter(p, g, 9, 1.8, 1.0, .3, .6, (SOOT, WALL))
    p.save("lw_g_beams")


def lw_g_chimney():
    """누운 굴뚝: 거꾸로 매달렸던 굴뚝이 부러져 세 토막으로 누웠다."""
    p, g = Piece(), random.Random(22)
    for x, y, z, ln, w in ((-1.5, .1, .42, 1.1, .1), (-.1, -.1, .4, 1.0, -.2), (1.35, .25, .36, .8, .5)):
        c, s = math.cos(w), math.sin(w)
        p.tube([(x - c * ln / 2, y - s * ln / 2, z), (x + c * ln / 2, y + s * ln / 2, z)], .42, SOOT, n=9), p.tube([(x + c * ln / 2, y + s * ln / 2, z), (x + c * (ln / 2 + .02), y + s * (ln / 2 + .02), z)], .3, DARK, n=9)
        p.tube([(x - c * ln / 2, y - s * ln / 2, z), (x - c * (ln / 2 - .12), y - s * (ln / 2 - .12), z)], .48, BAND, n=9)
    scatter(p, g, 10, 2.1, 1.1, .2, .45, (SOOT, WALL, ROCK))
    p.save("lw_g_chimney")


def lw_g_silt():
    """흙탕 둔덕: 물이 빠지며 남긴 검은 흙에 문짝 하나가 반쯤 잠겼다."""
    p, g = Piece(), random.Random(23)
    heap(p, (0, 0, 0), 2.2, 1.35, .5, SOIL, 4, .2, 18, 5)
    p.box((-.5, -.1, .42), (1.0, 1.8, .09), WOOD, (.25, -.18, .5), 0)
    for k in range(7):
        a = TAU * k / 7
        chip(p, (math.cos(a) * 1.7, math.sin(a) * 1.0, .14), (.4, .3, .22), ROCK, (0, 0, a), g)
    p.tube([(.9, .3, .3), (1.2, .1, .75), (1.5, .2, .6)], .05, "bark_dry", n=4)
    p.save("lw_g_silt")


def lw_g_balcony():
    """떨어진 발코니: 바닥판이 뒤집혀 난간 살이 위로 섰다."""
    p, g = Piece(), random.Random(24)
    chip(p, (0, 0, .35), (2.9, 1.3, .2), WALL, (.12, .1, .1))
    for k in range(8):
        x = -1.25 + k * .36
        if k not in (3, 6):
            p.tube([(x, -.5, .4), (x + .05, -.62, 1.05 - .04 * k)], .028, IRON, n=4)
    p.tube([(-1.3, -.62, 1.05), (-.2, -.64, .98), (.2, -.75, .7)], .04, IRON, n=5)
    scatter(p, g, 9, 2.1, 1.1, .25, .5, (WALL, SOOT))
    p.save("lw_g_balcony")


def lw_g_drip():
    """물때 기둥: 공동 천장에서 떨어진 물이 키운 낮은 돌순."""
    p, g = Piece(), random.Random(25)
    for x, y, r, h in ((-1.3, .2, .5, .95), (-.5, -.3, .4, .6), (.35, .25, .6, 1.2), (1.2, -.2, .42, .7), (1.8, .4, .3, .45)):
        p.sheet(lambda u, v, x=x, y=y, r=r, h=h: Vector((x + math.cos(u * TAU) * r * (1 - v) ** .7 * (1 + .12 * math.sin(u * TAU * 3 + v * 5)), y + math.sin(u * TAU) * r * (1 - v) ** .7 * (1 + .12 * math.sin(u * TAU * 3 + v * 5)), h * v)), 9, 5, ROCK)
    heap(p, (0, 0, 0), 2.2, 1.1, .2, ROCK, 5, 0, 16, 3)
    p.save("lw_g_drip")


# ================================================================ 룬 기관 홀·거상 공장(원래 조각 폭 3.1m)
def lw_m_plates():
    """들린 바닥 철판: 두 장이 말려 올라가 밑의 관이 보인다."""
    p, g = Piece(), random.Random(31)
    p.box((0, 0, .03), (2.6, 1.4, .06), DARK, (0, 0, 0), 0)
    for y in (-.35, .05, .4):
        p.tube([(-1.3, y, .12), (1.3, y, .12)], .09, BRASS if y > 0 else DEAD, n=6)
    p.sheet(lambda u, v: Vector((-1.4 + 1.2 * u, -.7 + 1.4 * v, .16 + .6 * (1 - u) ** 2 * (0.6 + .4 * v))), 6, 3, PLATE), p.sheet(lambda u, v: Vector((.35 + 1.1 * u, -.7 + 1.4 * v, .16 + .5 * u ** 2)), 6, 3, PLATE)
    p.save("lw_m_plates", (PLATE,))


def lw_m_rods():
    """쇠막대 묶음: 고리를 만들려고 잘라 둔 막대. 끈이 풀려 흩어졌다."""
    p, g = Piece(), random.Random(32)
    for k in range(12):
        y, z = -.45 + (k % 6) * .17, .08 + (k // 6) * .15
        a = g.uniform(-.06, .06) + (.5 if k in (5, 11) else 0)
        p.tube([(-1.35, y - a * 1.3, z), (1.35 - g.uniform(0, .3), y + a * 1.3, z)], .075, RUST if k % 4 else BRASS, n=6)
    p.box((-.6, -.05, .2), (.1, 1.1, .4), IRON, (0, 0, .05), 0)
    p.save("lw_m_rods")


def lw_m_slag():
    """쇳물 찌꺼기: 식으며 부푼 검은 덩이."""
    p, g = Piece(), random.Random(33)
    heap(p, (0, 0, 0), 1.45, .85, .42, DEAD, 3, 0, 16, 4)
    for k in range(9):
        a, d = g.uniform(0, TAU), g.uniform(.1, .85)
        r = g.uniform(.16, .34)
        c = Vector((math.cos(a) * d * 1.2, math.sin(a) * d * .7, .36 * (1 - d) + .04))
        p.sheet(lambda u, v, c=c, r=r: c + Vector((math.cos(u * TAU) * math.cos(v * 1.571) * r, math.sin(u * TAU) * math.cos(v * 1.571) * r * .8, math.sin(v * 1.571) * r * .7)), 7, 3, DEAD if k % 3 else CAST)
    p.save("lw_m_slag")


def lw_m_cable():
    """풀린 쇠줄 타래: 끌어 올리던 줄이 통에서 풀려 똬리를 틀었다."""
    p = Piece()
    p.tube([(math.cos(k * .62) * (.55 + .028 * k), -.05 + math.sin(k * .62) * (.42 + .02 * k), .07 + .05 * math.sin(k * .9) + .05 * (k // 10)) for k in range(36)] + [(1.5, -.4, .06)], .05, IRON, n=4)
    p.tube([(-1.2, .3, .3), (-.75, .45, .3)], .3, WOOD, n=9), p.tube([(-1.25, .28, .3), (-1.2, .3, .3)], .42, RUST, n=10), p.tube([(-.75, .45, .3), (-.7, .47, .3)], .42, RUST, n=10)
    p.save("lw_m_cable")


def lw_m_casing():
    """갈라진 겉껍데기: 거상 정강이 덮개 반쪽이 엎어져 있다."""
    p, g = Piece(), random.Random(35)
    p.sheet(lambda u, v: Vector((-1.35 + 2.7 * u, -math.cos(math.pi * v) * (.7 - .16 * u), math.sin(math.pi * v) * (.62 - .14 * u) + .02)), 10, 7, CAST)
    for x in (-1.1, .1, 1.1):
        r = .72 - .06 * (x + 1.35)
        p.tube([(x, -math.cos(math.pi * k / 8) * r, math.sin(math.pi * k / 8) * (r - .06) + .02) for k in range(9)], .05, BRASS, n=4)
    scatter(p, g, 6, 1.4, .9, .15, .3, (CAST, RUST))
    p.save("lw_m_casing", (CAST,))


# ================================================================ 얼음 저수조(원래 조각 폭 3.1m)
def lw_i_drift():
    """성에 밭: 바닥에 붙은 얇은 성에 껍질 위로 서리 날이 한쪽 바람을 보고 섰다(둥근 둔덕은 반죽 덩어리로 보였다)."""
    p, g = Piece(), random.Random(61)
    for x, y, w, d, seed in ((-.35, .05, .95, .62, 1.0), (.6, -.12, .8, .5, 2.6), (.1, .42, .55, .3, 4.1)):
        def crust(u, v, x=x, y=y, w=w, d=d, seed=seed):
            a = u * TAU
            jag = 1 + .16 * math.sin(a * 5 + seed) + .12 * math.sin(a * 11 + seed * 3)                 # 손가락처럼 뻗은 가장자리
            return Vector((x + math.cos(a) * v * w * jag, y + math.sin(a) * v * d * jag, .05 * (1 - v ** 3) + .012 * math.sin(a * 4 + v * 9)))
        p.sheet(crust, 24, 2, FROST)
    for k in range(40):
        w, r = g.uniform(0, TAU), g.random() ** .8
        x, y, h = math.cos(w) * r * 1.35, math.sin(w) * r * .85, g.uniform(.1, .3) * (1.15 - .7 * r)
        chip(p, (x, y, h * .4), (.03, g.uniform(.06, .16), h), "cs_ice" if k % 4 == 0 else FROST, (g.uniform(-.25, .25), g.uniform(.25, .75), g.uniform(-.5, .5)))
    p.save("lw_i_drift")


def lw_i_burst():
    """터진 관 토막: 얼며 갈라진 관에서 얼음이 삐져나왔다."""
    p, g = Piece(), random.Random(42)
    p.tube([(-1.45, .1, .38), (-.2, 0, .38)], .36, ALLOY, n=10), p.tube([(.35, -.05, .38), (1.45, .15, .38)], .36, ALLOY, n=10)
    for k in range(11):
        a = TAU * k / 11
        q = Vector((.08, 0, .38))
        e = Vector((g.uniform(-.5, .5), math.cos(a), math.sin(a) + .25)).normalized()
        p.tube([q, q + e * g.uniform(.45, .8)], .13, "cs_ice", n=5, taper=.1)
    p.save("lw_i_burst")


def lw_i_floe():
    """들린 얼음 판: 밟혀 깨진 판이 겹쳐 섰다."""
    p, g = Piece(), random.Random(43)
    for k in range(9):
        a = TAU * k / 9
        chip(p, (math.cos(a) * .85, math.sin(a) * .5, .18), (.75, .6, .1), "cs_ice" if k % 3 else "cs_deep", (math.sin(a) * .5, -math.cos(a) * .5, a), g)
    p.save("lw_i_floe")


# ================================================================ 잿불 삼킨 균열(궤짝 폭 1m 안팎)·외곽 요새
def lw_a_stool():
    """넘어진 걸상: 재로 빚은 걸상이 다리째 바스러졌다."""
    p, g = Piece(), random.Random(51)
    p.box((0, .05, .3), (.5, .07, .5), "em_burnt", (.1, .1, .3), 0)
    for x, z in ((-.18, .12), (.18, .12), (-.18, .5), (.16, .48)):
        p.tube([(x, .05, z), (x + .05, -.42, z - .04)], .035, "em_burnt", n=4)
    heap(p, (.1, -.2, 0), .5, .4, .1, "ash_pile", 2, 0, 10, 2)
    p.save("lw_a_stool")


def lw_a_dishes():
    """재 접시 더미: 높이가 다른 접시 두 무더기와 깨진 하나."""
    p, g = Piece(), random.Random(52)
    for x, y, n in ((-.2, .1, 6), (.24, -.05, 3)):
        for k in range(n):
            p.tube([(x + g.uniform(-.03, .03), y, .03 + k * .055), (x, y, .07 + k * .055)], .17, "em_wall", n=9, taper=1.25)
    for k in range(4):
        chip(p, (-.1 + k * .13, -.4 + .05 * (k % 2), .025), (.13, .1, .03), "em_wall", (.2, .1, k), g)
    p.save("lw_a_dishes")


def lw_a_bricks():
    """무너진 재 벽돌: 집 귀퉁이가 쏟아졌다. 하나는 창 모양이 남았다."""
    p, g = Piece(), random.Random(53)
    for k in range(13):
        a, d = g.uniform(0, TAU), g.uniform(0, 1) ** .7
        p.box((math.cos(a) * d * .5, math.sin(a) * d * .4, .07 + .22 * (1 - d) * (k % 3) / 2), (.27, .15, .13), "em_wall" if k % 3 else "em_burnt", (g.uniform(-.3, .3), g.uniform(-.3, .3), g.uniform(0, 3)), 0)
    p.box((.1, .1, .42), (.3, .07, .34), "em_wall", (.3, .2, .4), 0), p.box((.12, .055, .42), (.16, .05, .2), DARK, (.3, .2, .4), 0)
    p.save("lw_a_bricks")


def lw_b_wickbox():
    """심지 상자: 요새로 날마다 오던 심지. 뚜껑이 열리고 다발이 삐져나왔다."""
    p = Piece()
    p.box((0, .05, .2), (.9, .5, .4), PLATE, (0, 0, 0), .02), p.box((0, .36, .52), (.9, .06, .46), PLATE, (-.35, 0, 0), .01), p.box((0, .05, .41), (.8, .4, .02), DARK, (0, 0, 0), 0)
    for k in range(5):
        p.tube([(-.3 + k * .15, .02, .38), (-.3 + k * .15, -.05, .55), (-.3 + k * .15, -.25 - .06 * (k % 2), .5)], .05, PALE, n=5)
    p.save("lw_b_wickbox")


def lw_b_drum():
    """기름 통: 옆으로 누워 마개가 빠졌고 검은 얼룩이 굳었다."""
    p = Piece()
    p.tube([(-.42, .1, .3), (0, .1, .3), (.42, .1, .3)], .3, ALLOY, n=11)
    for x in (-.4, 0, .4):
        p.tube([(x - .025, .1, .3), (x + .025, .1, .3)], .325, RUST, n=11)
    p.tube([(.43, .02, .2), (.47, .02, .2)], .06, DARK, n=6), p.sheet(lambda u, v: Vector((.62 + math.cos(u * TAU) * .3 * v, -.05 + math.sin(u * TAU) * .24 * v, .02 * (1 - v))), 10, 2, DARK)
    p.save("lw_b_drum")


def lw_b_shields():
    """이 빠진 방패 더미: 고치려고 모아 둔 것."""
    p, g = Piece(), random.Random(63)
    for k in range(6):
        w = g.uniform(-.5, .5)
        def f(u, v, k=k, w=w):
            x, y = (u - .5) * .62, (v - .5) * .95
            return Vector((x * math.cos(w) - y * math.sin(w), x * math.sin(w) + y * math.cos(w), .06 + k * .085 + .07 * (1 - (2 * u - 1) ** 2)))
        p.sheet(f, 5, 4, ALLOY if k % 2 else RUST)
    p.save("lw_b_shields", (ALLOY, RUST))


# ================================================================ 울리는 균열(원래 조각 폭 3.8m)
def lw_e_gnaw():
    """갉힌 바위: 물결무늬로 파먹혀 버섯처럼 남은 돌."""
    p, g = Piece(), random.Random(71)
    for x, y, r, h in ((-1.0, .1, .55, .8), (.35, .2, .7, 1.05), (1.35, -.2, .4, .5)):
        p.sheet(lambda u, v, x=x, y=y, r=r, h=h: Vector((x + math.cos(u * TAU) * r * ((.95, .7, .5, .62, .9, .8, 0)[round(v * 6)]) * (1 + .1 * math.sin(u * TAU * 5)), y + math.sin(u * TAU) * r * .85 * ((.95, .7, .5, .62, .9, .8, 0)[round(v * 6)]), h * (0, .12, .35, .6, .75, .95, 1.0)[round(v * 6)])), 11, 6, "rift_rock")
    scatter(p, g, 7, 1.7, .9, .14, .3, ("rift_rock",))
    p.save("lw_e_gnaw")


def lw_e_comb():
    """떨어진 벌집 조각: 여섯 모 방이 부서져 눕고 하나에 애벌레 껍질이 남았다."""
    p, g = Piece(), random.Random(72)
    for k in range(9):
        x, y = -1.1 + (k % 5) * .55 + .27 * (k // 5), -.25 + (k // 5) * .5
        z = .1 + .12 * math.sin(k * 1.7)
        p.tube([(x, y, z), (x + .05, y - .04, z + .28)], .29, "ec_shell", n=6), p.tube([(x + .05, y - .04, z + .28), (x + .052, y - .041, z + .285)], .22, DARK if k != 3 else "ec_wing", n=6)
    p.save("lw_e_comb")


def lw_e_legs():
    """떨어진 다리 무더기: 허물 벗은 자리에 다리만 모였다."""
    p, g = Piece(), random.Random(73)
    for k in range(11):
        a, d = g.uniform(0, TAU), g.uniform(.1, .8)
        c = Vector((math.cos(a) * d * 1.3, math.sin(a) * d * .7, .05))
        w = g.uniform(0, TAU)
        e = Vector((math.cos(w), math.sin(w), 0))
        p.tube([c, c + e * .4 + Vector((0, 0, .32)), c + e * .95 + Vector((0, 0, .03))], .055, "ec_shell" if k % 3 else "ec_wing", n=5, taper=.35)
    p.save("lw_e_legs")


def lw_e_silt():
    """날개 가루: 부서진 날개가 가루로 쌓인 얕은 자락."""
    p, g = Piece(), random.Random(74)
    for x, y, w, d in ((-.7, .1, .7, .5), (.35, -.2, .85, .5), (.95, .3, .5, .35)):
        heap(p, (x, y, 0), w, d, .13, "ash_pile", 5, 0, 12, 3)
    for k in range(46):
        w, r = g.uniform(0, TAU), g.random() ** .7
        c = Vector((math.cos(w) * r * 1.6, math.sin(w) * r * .9, .03 + .12 * (1 - r)))
        a, long, tilt = g.uniform(0, TAU), g.uniform(.25, .62), g.uniform(-.05, .4)
        p.sheet(lambda u, v, c=c, a=a, long=long, tilt=tilt: c + Vector((math.cos(a), math.sin(a), tilt)) * u * long
                + Vector((-math.sin(a), math.cos(a), 0)) * (v - .5) * long * .42 * math.sin(math.pi * (.12 + .8 * u)), 3, 1, "ec_wing")
    p.save("lw_e_silt", ("ec_wing",))


# ================================================================ 왕실 묘역(원래 관 2.5 x 1.2m)
def lw_t_cracked():
    """금 간 관: 뚜껑이 두 동강 나 한쪽이 안으로 내려앉았다."""
    p, g = Piece(), random.Random(81)
    p.box((0, 0, .34), (2.4, 1.05, .68), "tb_stone", (0, 0, 0), .03), p.box((0, 0, .69), (2.0, .75, .02), DARK, (0, 0, 0), 0)
    chip(p, (-.68, 0, .76), (1.15, 1.15, .14), "tb_lid", (0, .0, .02), g), chip(p, (.62, .02, .68), (1.1, 1.1, .14), "tb_lid", (0, .2, -.03), g)
    p.save("lw_t_cracked")


def lw_t_shroud():
    """천을 덮은 관: 뚜껑을 못 올린 이들은 천으로 덮고 네 귀에 돌을 얹었다."""
    p, g = Piece(), random.Random(82)
    p.box((0, 0, .32), (2.3, .95, .64), "tb_stone", (0, 0, 0), .03)
    def f(u, v):
        x, y = (u - .5) * 2.5, (v - .5) * 1.7
        over = max(0, abs(y) - .5)
        return Vector((x, math.copysign(min(abs(y), .5 + over * .18), y), .68 - over * 1.35 + .012 * math.sin(u * 40) * over * 3))
    p.sheet(f, 14, 8, "abbey_cloth")
    for x in (-1.05, 1.05):
        for y in (-.36, .36):
            chip(p, (x, y, .74), (.2, .17, .13), "tb_lid", (0, 0, x + y), g)
    p.save("lw_t_shroud", ("abbey_cloth",))


def lw_t_tools():
    """새기다 만 관: 이름 자리에 정과 망치가 놓였고 돌가루가 쌓였다."""
    p, g = Piece(), random.Random(83)
    p.box((0, 0, .34), (2.4, 1.05, .68), "tb_stone", (0, 0, 0), .03), p.box((0, 0, .76), (2.5, 1.18, .16), "tb_lid", (0, 0, 0), .03), p.box((-.1, -.1, .845), (1.1, .4, .015), DARK, (0, 0, 0), 0)
    p.tube([(.25, -.15, .88), (.6, .05, .9)], .025, IRON, n=5), p.tube([(.7, -.3, .87), (1.0, -.05, .9)], .03, WOOD, n=5), p.box((1.02, -.03, .92), (.12, .22, .12), IRON, (0, 0, .7), 0)
    heap(p, (-.5, -.72, 0), .55, .25, .12, "ash_pile", 3, 0, 10, 2)
    p.save("lw_t_tools")


# ================================================================ 길섶을 두른 것(원래 턱돌 4.1 x 0.45m). 땅마다 둘
def lw_c_edge():
    """길가에 뉜 사슬: 끊어진 사슬을 길 끝에 늘어놓아 밤에 발로 길을 안다."""
    p = Piece()
    for k in range(9):
        x, y = -1.85 + k * .46, .07 * math.sin(k * 1.9)
        if k == 6:
            continue
        flat = k % 2 == 0
        p.tube([(x + math.cos(TAU * j / 8) * .3, y + math.sin(TAU * j / 8) * (.15 if flat else .05), .07 + (0 if flat else .1 + math.sin(TAU * j / 8) * .1)) for j in range(9)], .05, RUST, n=4)
    p.save("lw_c_edge")


def lw_c_pegs():
    """줄 친 말뚝: 벼랑 끝을 알리려고 박은 쐐기에 줄이 늘어졌다."""
    p, g = Piece(), random.Random(92)
    xs = (-1.95, -.95, .1, 1.1, 1.95)
    for k, x in enumerate(xs):
        p.tube([(x, 0, 0), (x + g.uniform(-.1, .1), g.uniform(-.06, .06), .62 - .22 * (k == 3))], .06, "bark_dry", n=5, taper=.7)
    for a, b in zip(xs[:3], xs[1:3]):
        p.tube([(a, 0, .5), ((a + b) / 2, .05, .24), (b, 0, .5)], .018, ROPE, n=3)
    p.tube([(xs[2], 0, .5), (.5, .12, .04), (.95, .2, .03)], .018, ROPE, n=3)
    p.save("lw_c_pegs")


def lw_h_kerb():
    """흰 보도 턱: 물길을 낀 긴 돌 넷. 하나는 솟고 하나는 빠졌다."""
    p, g = Piece(), random.Random(93)
    for x, w, z, r in ((-1.5, 1.05, .1, .02), (-.42, 1.0, .16, -.12), (1.62, .8, .09, .05)):
        chip(p, (x, 0, z), (w, .34, .26), WHITE, (0, r, 0)), p.box((x, .2, .03), (w, .1, .06), SHADE, (0, 0, 0), 0)
    chip(p, (.62, -.16, .08), (.5, .3, .2), WHITE, (.3, .2, .7), g), chip(p, (1.02, .1, .05), (.22, .18, .12), SHADE, (.1, .2, .2), g)
    p.save("lw_h_kerb")


def lw_h_bollards():
    """길가 낮은 기둥: 둥근 흰 머리 셋. 하나는 부러져 누웠다."""
    p = Piece()
    for x in (-1.75, -.3, 1.8):
        p.tube([(x, 0, 0), (x, 0, .42), (x, 0, .46), (x, 0, .58)], .13, WHITE, n=8), p.tube([(x, 0, .4), (x, 0, .45)], .155, ALLOY, n=8)
    p.tube([(1.1, 0, 0), (1.1, 0, .14)], .13, SHADE, n=8), p.tube([(.45, -.12, .12), (.95, .04, .12)], .13, WHITE, n=8)
    p.save("lw_h_bollards")


def lw_g_ridge():
    """용마루 토막: 떨어진 지붕의 등줄기 기와를 길가에 줄지어 세웠다."""
    p, g = Piece(), random.Random(95)
    for k in range(9):
        x = -1.9 + k * .47
        p.sheet(lambda u, v, x=x: Vector((x + (u - .5) * .42, -.17 * math.cos(math.pi * v), .22 * math.sin(math.pi * v) + (.05 if k % 4 == 1 else 0))), 1, 5, SOOT if k % 3 else BAND)
    p.save("lw_g_ridge", (SOOT, BAND))


def lw_g_planks():
    """널로 막은 길섶: 흙탕이 넘지 않게 문짝을 켜 세운 널과 말뚝."""
    p, g = Piece(), random.Random(96)
    for x, w, r in ((-1.45, 1.15, .03), (-.3, 1.1, -.05), (.9, 1.2, .02)):
        p.box((x, .04, .16), (w, .05, .3), WOOD, (.12, r, 0), 0)
    for x in (-1.95, -.88, .27, 1.48):
        p.tube([(x, -.03, 0), (x, -.05, .42)], .04, "bark_dry", n=4)
    heap(p, (1.75, .02, 0), .32, .2, .12, SOIL, 2, 0, 8, 2)
    p.save("lw_g_planks")


def lw_m_track():
    """부품 수레 길: 바닥에 박은 홈 쇠 두 줄과 받침."""
    p = Piece()
    for y in (-.17, .17):
        p.box((0, y, .06), (4.1, .07, .1), RUST, (0, 0, 0), 0)
    for k in range(6):
        p.box((-1.75 + k * .7, 0, .025), (.16, .5, .05), CAST, (0, 0, .03 * (k % 3 - 1)), 0)
    p.save("lw_m_track")


def lw_m_feed():
    """바닥 급유 관: 낮은 안장에 얹힌 가는 관. 이음 하나가 벌어졌다."""
    p = Piece()
    p.tube([(-2.05, 0, .2), (-.6, 0, .2), (.35, 0, .2)], .085, BRASS, n=7), p.tube([(.55, .04, .14), (1.3, .02, .19), (2.05, 0, .2)], .085, BRASS, n=7)
    for x in (-1.6, -.4, 1.0, 1.8):
        p.box((x, 0, .07), (.16, .34, .14), CAST, (0, 0, 0), 0)
    for x in (-1.0, .3, .6):
        p.tube([(x - .04, 0, .19), (x + .04, 0, .19)], .125, RUST, n=8)
    p.save("lw_m_feed")


# ================================================================ 잠긴 수로(원래 통 폭 0.75m)
def lw_w_yoke():
    """물지게: 바가지 달린 항아리 둘과 어깨에 메던 막대."""
    p = Piece()
    for x in (-.3, .3):
        p.tube([(x, .05, 0), (x, .05, .14), (x, .05, .3), (x, .05, .4)], .2, "urn_clay", n=9, taper=.6), p.tube([(x, .05, .4), (x, .05, .402)], .1, DARK, n=8)
    p.tube([(-.62, -.22, .04), (0, -.26, .07), (.62, -.2, .04)], .03, WOOD, n=5)
    p.save("lw_w_yoke")


def lw_w_net():
    """건져 둔 그물: 막힌 흐름목에서 걷어 던져 놓은 그물. 코가 보이게 펴진 자락과 한쪽으로 접힌 주름, 부표 셋."""
    p, g = Piece(), random.Random(102)

    def lie(u, v):
        """그물 위의 한 점(u, v = 0~1): 한 귀가 접혀 솟고 가장자리는 들쭉날쭉하다."""
        x, y = (u - .5) * 1.25 + .1 * math.sin(v * 7 + 1), (v - .5) * .95 + .09 * math.sin(u * 9)
        fold = math.exp(-((u * .8 + v - .75) / .13) ** 2)
        return Vector((x - fold * .1, y + fold * .08, .02 + .2 * fold * (.5 + .5 * math.sin(u * 5)) + .015 * math.sin(u * 23 + v * 17)))
    n = 8
    for k in range(n + 1):
        t = k / n
        p.tube([lie(i / 7, min(1, max(0, t + .05 * math.sin(i * 2 + k)))) for i in range(8)], .011, ROPE, n=3)
        p.tube([lie(min(1, max(0, t + .05 * math.sin(i * 2.3 + k))), i / 7) for i in range(8)], .011, ROPE, n=3)
    for u, v in ((.04, .2), (.03, .72), (.5, .97)):
        p.tube([lie(u, v) + Vector((-.07, 0, .05)), lie(u, v) + Vector((.07, .03, .05))], .055, "bark_dry", n=6)
    p.save("lw_w_net")


def lw_w_valve():
    """떼어 낸 물마개: 손잡이 바퀴가 달린 마개 하나가 모로 누웠다."""
    p = Piece()
    p.tube([(-.35, 0, .24), (.05, 0, .24)], .24, ALLOY, n=10), p.tube([(-.38, 0, .24), (-.35, 0, .24)], .3, RUST, n=10), p.tube([(.05, 0, .24), (.42, 0, .26)], .045, IRON, n=6)
    p.tube([(.42, math.cos(TAU * k / 10) * .24, .26 + math.sin(TAU * k / 10) * .24) for k in range(11)], .03, RUST, n=4)
    for a in (0, TAU / 3, TAU / 1.5):
        p.tube([(.42, 0, .26), (.42, math.cos(a) * .24, .26 + math.sin(a) * .24)], .02, RUST, n=4)
    p.save("lw_w_valve")


# ================================================================ 들판(썩은 건초·자루·이랑을 갈음, g1.3.771). 원래 크기: 건초 폭 3m, 자루 1.6m, 이랑 4m
def lathe(p, m, prof, mat, n=11, wob=0.0):
    """돌려 깎은 몸: prof = [(높이, 반지름)], m = 놓는 자리. wob = 둘레의 울퉁불퉁함."""
    ring = [[p.bm.verts.new(m @ Vector((math.cos(TAU * k / n) * r * (1 + wob * math.sin(k * 2.7 + z * 9)), math.sin(TAU * k / n) * r * (1 + wob * math.cos(k * 1.9 + z * 7)), z))) for k in range(n)] for z, r in prof]
    i = p._m(mat)
    for a, b in zip(ring, ring[1:]):
        for k in range(n):
            f = p.bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
            f.material_index, f.smooth = i, True
    for row in (ring[0][::-1], ring[-1]):
        p.bm.faces.new(row).material_index = i


def at(x, y, z, rx=0.0, ry=0.0, rz=0.0, k=1.0):
    return Matrix.Translation((x, y, z)) @ Euler((rx, ry, rz)).to_matrix().to_4x4() @ Matrix.Scale(k, 4)


def lw_f_slump():
    """주저앉은 건초: 가운데 막대가 쓰러지며 한쪽이 무너져 속의 썩은 켜가 드러났다."""
    p = Piece()
    heap(p, (-.35, 0, 0), 1.1, .95, 1.0, STRAW, 21, 0, 14, 5)
    heap(p, (.75, -.2, 0), .8, .8, .3, SOIL, 22, 0, 12, 3)
    pole(p, (.1, .1, .3), (1.35, -.55, .16), .05, seed=3)
    for k in range(9):
        a = -1.2 + k * .3
        blades(p, (.3 + .75 * math.cos(a), .75 * math.sin(a) - .1, .03), 4, .34, .3, STRAW, 30 + k, .016, (.6 * math.cos(a), .6 * math.sin(a)))
    p.save("lw_f_slump")


def lw_f_bales():
    """둥글게 말아 묶은 짚단 셋: 둘은 나란히, 하나는 굴러 나와 풀렸다."""
    p = Piece()
    for x, y, a, r in ((-.55, .3, .1, .5), (.55, .4, -.1, .46), (.35, -.75, 1.0, .42)):
        m = at(x, y, r * .84, math.pi / 2, 0, a)                          # 눕힌 몸: 끝이 헐겁게 벌어지고 묶은 데가 잘록하다
        lathe(p, m, ((-.5, r * .72), (-.46, r * 1.02), (-.24, r * .84), (0, r * .97), (.24, r * .84), (.46, r * 1.03), (.5, r * .7)), STRAW, 11, .05)
        for t in (-.24, .24):
            p.tube([m @ Vector((math.cos(TAU * k / 10) * r * .9, math.sin(TAU * k / 10) * r * .9, t)) for k in range(11)], .024, ROPE, n=3)
        for k in range(9):                                                # 끝에서 삐져나온 짚
            q = m @ Vector((math.cos(k * 2.4) * r * .7, math.sin(k * 2.4) * r * .7, .47))
            w = m.to_3x3() @ Vector((math.cos(k * 2.4) * .16, math.sin(k * 2.4) * .16, .2))
            p.tube([q, q + w * .6, q + w + Vector((0, 0, -.05))], .017, STRAW, n=3, taper=.4)
    heap(p, (-.55, -.65, 0), .6, .45, .12, STRAW, 24, 0, 11, 2)
    for k in range(7):
        blades(p, (-.9 + k * .3, -1.0 + .1 * math.sin(k * 2), .02), 3, .3, .25, STRAW, 60 + k, .015, (.2, -.6))
    p.save("lw_f_bales")


def lw_f_burnt():
    """타다 만 건초: 겉은 숯이 되어 꺼졌고 버팀 막대 셋만 뾰족하게 남았다."""
    p, g = Piece(), random.Random(23)
    heap(p, (0, 0, 0), 1.35, 1.2, .42, CHAR, 25, .5, 15, 5)
    heap(p, (.55, .45, .08), .55, .45, .42, STRAW, 26, 0, 10, 3)
    for a in (.3, 2.4, 4.4):
        pole(p, (math.cos(a) * .75, math.sin(a) * .75, 0), (math.cos(a) * .12, math.sin(a) * .12, g.uniform(.9, 1.45)), .055, CHAR, int(a * 9), cut=False)
    pole(p, (-1.2, -.5, .07), (.2, -1.15, .1), .05, CHAR, 5, cut=False)
    p.save("lw_f_burnt")


def lw_f_rick():
    """건초 시렁: 세 발 틀에 걸어 말리던 풀이 아랫단만 남고 흘러내렸다."""
    p = Piece()
    top = Vector((0, .05, 1.75))
    feet = [Vector((math.cos(a) * 1.05, math.sin(a) * .95, 0)) for a in (1.57, 3.67, 5.76)]
    for k, f in enumerate(feet):
        pole(p, f, top + (top - f) * .1, .05, seed=k)
    for h in (.32, .62):
        q = [f.lerp(top, h) for f in feet]
        for k in range(3):
            pole(p, q[k] + (q[k] - q[(k + 1) % 3]) * .1, q[(k + 1) % 3] + (q[(k + 1) % 3] - q[k]) * .1, .034, seed=9 + k, cut=False)
    for k in range(3):                                                    # 가로대마다 걸쳐 늘어진 풀
        a, b = feet[k].lerp(top, .32), feet[(k + 1) % 3].lerp(top, .32)
        out = ((a + b) / 2 - Vector((0, 0, (a.z + b.z) / 2))).normalized()
        fall = (1.0, .75, .4)[k]

        def f(u, v, a=a, b=b, out=out, fall=fall):
            t = .08 + .84 * u * (.6 + .4 * fall)
            side = math.sin(v * math.pi)                                    # 안쪽 자락에서 가로대를 넘어 바깥 자락까지
            return a.lerp(b, t) + out * ((v - .35) * .5 + .05 * math.sin(u * 19)) + Vector((0, 0, .06 + .1 * side - (.42 + .13 * math.sin(u * 13 + k)) * abs(v - .5) * 2))
        p.sheet(f, 9, 5, STRAW)
    heap(p, (.1, -.15, 0), .85, .7, .22, STRAW, 27, 0, 12, 3)
    p.save("lw_f_rick")


def lw_f_burst():
    """터진 자루: 하나는 옆구리가 갈라져 낟알이 쏟아졌고 하나는 납작하게 비었다."""
    p = Piece()

    BAG = ((0, .2), (.05, .29), (.22, .33), (.42, .27), (.56, .12), (.6, .09), (.7, .17))
    lathe(p, at(-.38, .24, 0, .06, .1), BAG, CLOTH, 11, .06)
    p.tube([(-.32 + math.cos(TAU * k / 8) * .11, .21 + math.sin(TAU * k / 8) * .11, .58) for k in range(9)], .02, ROPE, n=3)
    lathe(p, at(.28, .12, .2, 0, math.pi / 2, .15), ((-.05, .14), (0, .22), (.2, .24), (.4, .17), (.55, .09), (.66, .15)), CLOTH, 11, .1)
    heap(p, (-.05, -.32, 0), .5, .36, .14, STRAW, 28, 0, 13, 3)
    p.sheet(lambda u, v: Vector((.45 + (u - .5) * .6, -.45 + (v - .5) * .5, .035 + .05 * math.sin(u * 9) * math.sin(v * 7) ** 2)), 6, 5, CLOTH)
    p.save("lw_f_burst")


def lw_f_creel():
    """벗어 둔 지게: 가지 진 다리 둘에 가로대, 작대기에 기대 섰고 바구니가 얹혔다."""
    p = Piece()
    for s in (-1, 1):
        pole(p, (s * .24, -.05, 0), (s * .13, .28, 1.25), .035, seed=2 + s)
        pole(p, (s * .21, .05, .4), (s * .24, -.5, .56), .028, seed=5 + s)
    for h in (.35, .75, 1.08):
        pole(p, (-.24, .28 * h / 1.25 - .04, h), (.24, .28 * h / 1.25 - .04, h), .024, seed=int(h * 9), cut=False)
    pole(p, (.05, .95, 0), (.0, .24, 1.1), .025, seed=8)
    p.tube([(0, -.24, .5), (0, -.24, .58), (0, -.22, .95)], .22, ROPE, n=10, taper=1.3)
    for z, r in ((.62, .245), (.78, .265), (.94, .285)):
        p.tube([(math.cos(TAU * k / 10) * r, -.23 + math.sin(TAU * k / 10) * r, z) for k in range(11)], .018, WOOD, n=3)
    heap(p, (0, -.22, .9), .25, .25, .16, STRAW, 29, 0, 9, 2)
    p.save("lw_f_creel")


def lw_f_jars():
    """묻어 두던 단지: 하나는 서고, 하나는 모로 눕고, 하나는 깨져 조각만 남았다."""
    p, g = Piece(), random.Random(25)
    prof = ((0, .13), (.12, .24), (.3, .28), (.44, .2), (.52, .13), (.57, .16), (.53, .1), (.3, .08))   # 끝의 둘은 아가리 속
    lathe(p, at(-.42, .12, -.03, .05, .08, 0, 1.2), prof, "urn_clay")
    lathe(p, at(.1, -.1, .24, 1.5, 0, .9), prof, "urn_clay")
    heap(p, (.62, .28, 0), .36, .3, .09, SOIL, 31, .6, 11, 3)
    for k in range(8):
        a = TAU * k / 8
        chip(p, (.62 + math.cos(a) * .26, .28 + math.sin(a) * .22, .07), (.2, .035, .17), "urn_clay", (g.uniform(-.7, .7), .2, a + 1.57), g)
    p.save("lw_f_jars")


def lw_f_saltcake():
    """긁어모은 소금: 덩이로 굳은 소금 무지와 꽂아 둔 고무래, 옮기다 만 멍석."""
    p, g = Piece(), random.Random(26)
    heap(p, (-.2, .1, 0), .62, .52, .42, "salt_lick", 32, 0, 13, 4)
    for k in range(9):
        a = g.uniform(0, TAU)
        chip(p, (-.2 + math.cos(a) * .66, .1 + math.sin(a) * .54, .06), (.2, .15, .12), "salt_lick", (g.uniform(-.5, .5), g.uniform(-.5, .5), a), g)
    pole(p, (-.1, .12, .2), (.5, .5, 1.15), .024, seed=4)
    p.box((.52, .51, 1.17), (.42, .05, .14), WOOD, (.3, .5, .55), .01)
    p.sheet(lambda u, v: Vector((.55 + (u - .5) * .75, -.42 + (v - .5) * .5, .03 + .1 * max(0, u - .75) * 4 * math.sin(v * 3) + .01 * math.sin(v * 40))), 7, 6, ROPE)
    p.save("lw_f_saltcake")


def lw_f_furrow():
    """갈다 만 밭: 이랑 셋이 가다 끊기고 끝에 쟁기가 박혀 있다."""
    p, g = Piece(), random.Random(27)
    for r, end in enumerate((1.7, 1.0, .1)):
        y = -.8 + r * .8

        def f(u, v, y=y, end=end, r=r):
            x = -1.9 + (end + 1.9) * u
            fade = min(1, u * 9, (1 - u) * 5)
            return Vector((x, y + (v - .5) * .62 + .04 * math.sin(x * 4 + r), (.2 + .05 * math.sin(x * 7 + r * 2)) * math.sin(v * math.pi) ** .8 * fade - .02))
        p.sheet(f, 18, 5, SOIL)
        for k in range(5):
            chip(p, (-1.5 + k * (end + 1.6) / 5, y + g.uniform(-.38, .38), .06), (.17, .13, .11), SOIL, (g.uniform(0, 1), g.uniform(0, 1), k), g)
    pole(p, (.15, .8, .12), (1.75, .95, .62), .055, seed=6)               # 성에(긴 나무)
    pole(p, (.42, .82, .1), (-.35, .98, .95), .042, seed=7)               # 손잡이
    p.box((.35, .8, .12), (.5, .2, .035), IRON, (.35, .45, .1), 0)
    pole(p, (-.42, .74, .9), (-.3, 1.2, .93), .024, seed=8, cut=False)
    p.save("lw_f_furrow")


def lw_f_vines():
    """말라 죽은 덩굴 시렁: 기운 말뚝에 줄을 매고, 줄마다 마른 덩굴이 늘어졌다."""
    p, g = Piece(), random.Random(28)
    for y in (-.6, .6):
        tops = []
        for i in range(4):
            x = -1.75 + i * 1.17
            lean = g.uniform(-.16, .16) if i != 2 else .55
            pole(p, (x, y, -.05), (x + lean, y + g.uniform(-.08, .08), 1.05 - abs(lean) * .4), .036, seed=i + int(y * 10))
            tops.append(Vector((x + lean * .92, y, .95 - abs(lean) * .4)))
        for a, b in zip(tops, tops[1:]):
            m = (a + b) / 2 - Vector((0, 0, .13))
            p.tube([a, m, b], .013, ROPE, n=3)
            for k in range(4):
                q = a.lerp(b, (k + .5) / 4) - Vector((0, 0, .1))
                d = g.uniform(.3, .75)
                p.tube([q + Vector((.05, 0, .04)), q + Vector((-.05, g.uniform(-.12, .12), -d * .5)), q + Vector((g.uniform(-.15, .15), g.uniform(-.1, .1), -d))], .02, "bark_dry", n=3, taper=.3)
                p.tube([q, q + Vector((.14, .07, -.18)), q + Vector((.1, .15, -.36))], .013, "bark_dry", n=3, taper=.4)
        heap(p, (0, y, 0), 1.8, .22, .1, SOIL, 33 + int(y * 10), 0, 14, 2)
    p.save("lw_f_vines")


# ================================================================ 버섯밭 두렁(건초 자리)
def lw_g_compost():
    """버섯 거름: 나무 토막 틀 안에 켜켜이 쌓은 검은 흙과 짚, 한쪽 틀이 터졌다."""
    p, g = Piece(), random.Random(41)
    for h in range(3):
        for s in (-1, 1):
            if not (h == 2 and s == 1):
                pole(p, (-1.05, s * .72, .12 + h * .22), (1.05, s * .72, .12 + h * .22), .095, "bark_dry", h * 2 + s, cut=False)
            pole(p, (s * .9, -.85, .22 + h * .22), (s * .9, .85, .22 + h * .22), .085, "bark_dry", h * 3 + s, cut=False)
    heap(p, (0, 0, .1), 1.05, .85, .72, SOIL, 42, 0, 14, 4)
    heap(p, (.25, 1.0, 0), .6, .4, .2, SOIL, 43, 0, 11, 3)
    for k in range(8):
        blades(p, (g.uniform(-.6, .6), g.uniform(-.5, .5), .55), 3, .22, .22, STRAW, 70 + k, .014, (g.uniform(-.8, .8), g.uniform(-.8, .8)))
    p.save("lw_g_compost")


def lw_g_racks():
    """버섯 말리는 채반: 낮은 틀에 채반 셋, 하나는 엎어졌다."""
    p, g = Piece(), random.Random(44)
    for x in (-1.0, 0, 1.0):
        pole(p, (x, -.4, 0), (x, -.36, .62), .035, seed=int(x * 3) + 9), pole(p, (x, .4, 0), (x, .42, .78), .035, seed=int(x * 3) + 14)
    for y, z in ((-.36, .56), (.41, .72)):
        pole(p, (-1.15, y, z), (1.15, y, z), .03, seed=int(z * 20), cut=False)
    for x in (-.55, .5):
        c = Vector((x, .02, .69))
        p.tube([c + Vector((0, 0, -.03)), c + Vector((0, 0, .03))], .43, ROPE, n=14)
        p.tube([c + Vector((math.cos(TAU * k / 14) * .44, math.sin(TAU * k / 14) * .44, .05 + .08 * math.sin(TAU * k / 14))) for k in range(15)], .028, WOOD, n=4)
        for k in range(7):
            a, d = g.uniform(0, TAU), g.uniform(.05, .33)
            q = c + Vector((math.cos(a) * d, math.sin(a) * d, .03 + .08 * math.sin(a) * d))
            p.tube([q, q + Vector((0, 0, .05))], .075, "gl_cap", n=6, taper=.4)
    p.tube([(.9, -.95, .06), (.93, -.93, .12)], .4, ROPE, n=14)
    p.save("lw_g_racks")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("lw_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
