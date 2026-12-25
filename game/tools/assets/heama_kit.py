"""무너진 나라의 터(r4 해마루)에만 있는 물건(12-24, 기획서 29 「불이 꺼져 비운 도시」).

등탑 스물이 한 해에 꺼져 구만 명이 짐을 싸서 떠났다. 부서진 것이 아니라 비었고, 비고 나서 대성당 밑으로 땅이 주저앉아 가게 줄이 통째로 기울었다.
벽은 이음매 없는 흰 석재에 모서리가 둥글고, 층마다 가로로 긴 유리창이 깨져 있다. 문은 잠겼고 차양은 접혀 묶였다.
뾰족한 아치·목골조·색유리·성상은 쓰지 않는다. 앞은 -Y.

    python3 tools/assets/heama_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, ROPE, Vector, heap, noise, pole, stone  # noqa: E402

WHITE, SHADE, GLASS, SHUT, DARK, GROOVE, CLOTH = "hm_white", "hm_shade", "hm_glass", "alloy_worn", "den_dark", "menhir_groove", "hm_cloth"
IRON, WOOD, PAPER, CHALK, RING, ASH = "iron_dark", "ruin_wood", "parchment", "chalk_line", "ring_stone", "hm_dust"


# ---------------------------------------------------------------- 손
def mass(p, c, size, r=.45, rot=(0, 0, 0), mat=WHITE, worn=0.0, seed=0):
    """둥근 모서리의 흰 덩이(붓으로 민 듯 이음매가 없다). c = 바닥 가운데. worn = 윗모서리가 떨어져 나간 몫."""
    w, d, h = size
    o = Vector((seed * 2.3, seed * 1.7, 0))
    rows = [(0, 1.0), (.5, 1.0), (.94, 1.0), (.985, .985), (1.0, .95)]
    k = 7
    m = p._m(mat)
    ring = []
    cx, sx, cy, sy = math.cos(rot[0]), math.sin(rot[0]), math.cos(rot[1]), math.sin(rot[1])

    def put(x, y, z):                                                  # 기울기: rot[0] 앞뒤, rot[1] 옆
        y, z = y * cx - z * sx, y * sx + z * cx
        x, z = x * cy + z * sy, -x * sy + z * cy
        return p.bm.verts.new((c[0] + x, c[1] + y, c[2] + z))
    for v, s in rows:
        q = []
        for qx, qy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for i in range(k):
                a = math.radians(a0 + 90 * i / (k - 1))
                x = (qx * (w / 2 - r) + math.cos(a) * r) * s
                y = (qy * (d / 2 - r) + math.sin(a) * r) * s
                bite = worn * max(0, noise.noise(Vector((x * .5, y * .5, 0)) + o) + .15) * h if v > .5 else 0
                q.append(put(x, y, h * v - bite))
        ring.append(q)
    n = len(ring[0])
    for a, b in zip(ring, ring[1:]):
        for i in range(n):
            f = p.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
            f.material_index, f.smooth = m, True
    p.bm.faces.new(ring[-1]).material_index = m
    p.bm.faces.new(ring[0][::-1]).material_index = m


def shard(p, a, b, c, th=.02):
    k = p._m(GLASS)
    a, b, c = Vector(a), Vector(b), Vector(c)
    n = (b - a).cross(c - a)
    n = n.normalized() * th if n.length > 1e-6 else Vector((0, 0, th))
    t, u = [p.bm.verts.new(v + n) for v in (a, b, c)], [p.bm.verts.new(v - n) for v in (a, b, c)]
    p.bm.faces.new(t).material_index = k
    p.bm.faces.new(u[::-1]).material_index = k
    for i in range(3):
        p.bm.faces.new((t[i], u[i], u[(i + 1) % 3], t[(i + 1) % 3])).material_index = k


def strip(p, x, y, z, w, h, g, whole=.3):
    """가로로 긴 창: 어두운 속, 얇은 흰 턱, 테에 남은 깨진 유리. whole = 성한 칸의 몫."""
    p.box((x, y + .06, z), (w, .16, h), DARK, (0, 0, 0), 0)
    p.box((x, y - .1, z - h / 2 - .06), (w + .3, .34, .12), WHITE, (0, 0, 0), .03)
    n = max(2, round(w / .9))
    for i in range(n):
        x0 = x - w / 2 + w * i / n
        x1 = x0 + w / n - .06
        if g.random() < whole:
            p.box(((x0 + x1) / 2, y - .04, z), (x1 - x0, .03, h * .94), GLASS, (0, 0, 0), 0)
            continue
        for _ in range(g.randrange(2, 4)):                             # 아래나 위에 이빨처럼 남은 조각
            up = g.random() < .35
            q = g.uniform(x0, x1 - .2)
            e = z + h / 2 if up else z - h / 2
            shard(p, (q, y - .04, e), (min(x1, q + g.uniform(.2, .5)), y - .04, e), (q + g.uniform(0, .3), y - .05, e + (-1 if up else 1) * h * g.uniform(.3, .8)), .012)
        p.box((x1 + .03, y - .02, z), (.05, .06, h), SHUT, (0, 0, 0), 0)


def shopfront(p, x, y, w, g, open_=0):
    """가게 앞: 내려 잠근 덧문, 접어 묶은 차양, 이름을 떼어 낸 간판 자리, 닳은 문턱. open_ = 덧문이 들린 높이."""
    p.box((x, y + .05, 1.35), (w, .2, 2.7), DARK, (0, 0, 0), 0)
    for i in range(9):
        z = .16 + open_ + i * .29
        if z < 2.65:
            p.box((x, y - .06, z), (w - .14, .05, .26), SHUT, (math.radians(-9), 0, 0), .0)
    for s in (-1, 1):
        p.box((x + s * (w / 2 + .06), y - .08, 1.4), (.16, .26, 2.8), WHITE, (0, 0, 0), .04)
    p.box((x, y - .1, .06), (w + .2, .6, .14), SHADE, (0, 0, 0), .04)
    p.box((x - w * .28, y - .13, .5), (.2, .08, .26), IRON, (0, 0, 0), .02)          # 자물쇠
    p.tube([(x - w / 2 - .1, y - .42, 2.95), (x, y - .44, 2.9), (x + w / 2 + .1, y - .42, 2.95)], .15, CLOTH, n=8)                # 접어 묶은 차양
    for s in (-.35, 0, .35):
        q = Vector((x + s * w, y - .43, 2.91))
        p.tube([q + Vector((0, math.cos(a) * .17, math.sin(a) * .17)) for a in (math.tau * k / 8 for k in range(9))], .018, ROPE, n=4)
    for s in (-1, 1):
        p.tube([(x + s * (w / 2 - .05), y, 3.1), (x + s * (w / 2 + .02), y - .44, 2.96)], .03, IRON, n=5)
    p.box((x, y - .06, 3.45), (w * .8, .12, .44), SHADE, (0, 0, 0), .04)
    p.box((x + w * g.uniform(-.1, .1), y - .125, 3.45), (w * .36, .02, .2), GROOVE, (0, 0, 0), 0)


def door(p, x, y, g):
    """살림집 문: 통판 하나가 축으로 돈다. 가로지른 빗장과 분필로 적은 날짜."""
    p.box((x, y + .06, 1.2), (1.3, .2, 2.4), DARK, (0, 0, 0), 0)
    p.box((x, y - .05, 1.18), (1.12, .1, 2.3), SHUT, (0, 0, math.radians(g.uniform(-3, 3))), .03)
    p.box((x, y - .14, 1.25), (1.6, .08, .16), IRON, (0, math.radians(4), 0), .02)
    for i in range(3):
        p.box((x - .2 + i * .17, y - .115, 1.75 - .04 * i), (.1, .012, .03), CHALK, (0, .2, 0), 0)
    for i in range(2):
        p.box((x, y - .35 - .35 * i, .22 - .13 * i), (1.7, .4, .16), SHADE, (0, 0, 0), .03)


def flute(p, x, y, z0, z1, w=.12):
    """세로 홈: 빛이 오르내리던 길. 지금은 식었다."""
    p.box((x, y - .005, (z0 + z1) / 2), (w, .05, z1 - z0), GROOVE, (0, 0, 0), 0)


# ---------------------------------------------------------------- 거리를 막는 집들
def hm_row_a():
    """가게 줄: 세 칸. 가운데가 한 뼘 꺼져 간판 줄이 어긋났다. 폭 11m."""
    p, g = Piece(), random.Random(1)
    for i, (x, w, h, dz) in enumerate(((-3.7, 3.8, 6.9, 0), (.1, 3.7, 6.2, -.28), (3.8, 3.7, 7.6, .05))):
        mass(p, (x, 1.7, dz - .4), (w, 4.2, h + .4), .5, mat=WHITE if i != 1 else SHADE, worn=.06, seed=i)
        shopfront(p, x, -.42, 2.7, g, .5 if i == 2 else 0)
        strip(p, x, -.42, 4.75 + dz, 2.7, .95, g)
        flute(p, x + w / 2 - .5, -.42, 4.0, h - .5)
    for i in range(5):
        shard(p, (g.uniform(-4, 4), -1.2, .03), (g.uniform(-4, 4), -1.5, .03), (g.uniform(-4, 4), -1.1, .05))
    p.save("hm_row_a", both=(CLOTH,))


def hm_row_b():
    """살림집 줄: 둥근 모퉁이 탑과 낮은 집. 층마다 긴 창, 문은 빗장을 질렀다."""
    p, g = Piece(), random.Random(2)
    mass(p, (-3.2, 1.9, -.4), (4.6, 4.4, 9.0), 1.7, worn=.08, seed=4)
    mass(p, (2.3, 1.7, -.4), (6.4, 4.0, 6.2), .55, mat=SHADE, worn=.05, seed=5)
    mass(p, (3.4, 2.2, 5.6), (3.6, 2.8, 2.4), .5, worn=.1, seed=6)
    door(p, -3.2, -.34, g), door(p, 1.0, -.34, g)
    for z in (3.6, 6.3):
        strip(p, -3.2, -.33, z, 1.7, .9, g, .4)
    strip(p, 3.6, -.33, 1.7, 2.4, 1.0, g), strip(p, 2.3, -.33, 4.1, 5.0, .9, g, .4), strip(p, 3.4, .78, 6.9, 2.5, .7, g)
    flute(p, 5.0, -.33, .3, 5.2), flute(p, -1.3, -.31, .3, 5.4)
    p.save("hm_row_b")


def hm_row_c():
    """주저앉은 집: 한쪽이 길 밑으로 꺼져 지붕이 비스듬히 눕고, 갈라진 벽 속으로 빈 방이 보인다."""
    p, g = Piece(), random.Random(3)
    mass(p, (-2.6, 1.8, -1.6), (5.2, 4.2, 6.2), .5, (0, math.radians(11), 0), worn=.12, seed=7)
    mass(p, (3.0, 1.9, -.6), (4.6, 4.0, 4.0), .5, (0, math.radians(-6), 0), SHADE, worn=.3, seed=8)
    p.box((.55, -.1, 1.5), (.9, .8, 3.4), DARK, (0, math.radians(6), 0), 0)
    for i in range(7):
        p.box((-.6 + i * .42 + g.uniform(-.2, .2), -1.1 - .3 * (i % 3), .2 + .1 * (i % 2)), (g.uniform(.7, 1.5), g.uniform(.5, 1.0), g.uniform(.24, .4)), WHITE if i % 3 else SHADE, (g.uniform(-.5, .5), g.uniform(-.5, .5), g.uniform(0, 3)), .08)
    strip(p, 3.2, -.2, 1.7, 2.4, .8, g, .1)
    p.save("hm_row_c")


def turned(p, quarter, build):
    """build(p)가 앞(-Y)에 지은 것을 세로축으로 quarter번 90도 돌려 붙인다. 네 면이 다 보이는 집에 쓴다."""
    old = set(p.bm.verts)
    build(p)
    c, s = round(math.cos(math.pi / 2 * quarter)), round(math.sin(math.pi / 2 * quarter))
    for v in p.bm.verts:
        if v not in old:
            x, y, z = v.co
            v.co = (x * c - y * s, x * s + y * c, z)


def hm_block():
    """뒷줄 높은 집: 층층 창과 옥상의 식은 빛받이. 길 뒤로 솟아 도시를 채운다. 아무 방향으로나 서므로 네 면에 다 창이 있다."""
    p, g = Piece(), random.Random(4)
    mass(p, (0, 0, -.4), (5.2, 5.2, 9.4), .9, worn=.2, seed=9), mass(p, (.6, .3, 8.2), (3.4, 3.0, 3.2), .8, mat=SHADE, worn=.25, seed=10)

    def side(q, k):
        for z in (2.6, 5.0, 7.3):
            strip(q, 0, -2.62, z, 3.4, .9, g, .35)
        for x in (-1.95, 1.95):
            flute(q, x, -2.6, .4, 7.6)
        if k % 2 == 0:
            door(q, -.9, -2.6, g)
        for z in (3.8, 6.15):                                          # 층 사이 턱: 넓은 흰 벽이 한 판으로 읽히지 않게
            q.box((0, -2.63, z), (3.6, .16, .16), SHADE, (0, 0, 0), .04)
        for _ in range(3):                                             # 벽이 떨어져 속이 드러난 자리와 발치에 쌓인 조각
            q.box((g.uniform(-1.6, 1.6), -2.6, g.uniform(1.0, 8.0)), (g.uniform(.3, .8), .05, g.uniform(.25, .6)), GROOVE, (0, g.uniform(-.6, .6), 0), 0)
            q.box((g.uniform(-2.2, 2.2), -g.uniform(2.9, 3.5), .1), (g.uniform(.4, .9), g.uniform(.3, .7), g.uniform(.2, .45)), WHITE, (g.uniform(-.4, .4), g.uniform(-.4, .4), g.uniform(0, 3)), .05)
    for k in range(4):
        turned(p, k, lambda q, k=k: side(q, k))
    p.tube([(-1.6, 0, 8.6), (-1.6, 0, 11.2)], .16, SHADE, n=8), p.tube([(-1.6 + math.cos(a) * .7, math.sin(a) * .7, 11.3) for a in (math.tau * k / 14 for k in range(15))], .1, SHUT, n=6)
    p.save("hm_block")


def hm_slab():
    """길가에 떨어진 흰 판 조각."""
    p, g = Piece(), random.Random(5)
    for i in range(6):
        a, r = g.uniform(0, math.tau), g.uniform(0, .95)
        p.box((math.cos(a) * r, math.sin(a) * r, .1 + .1 * (i % 3)), (g.uniform(.5, 1.3), g.uniform(.4, .9), g.uniform(.14, .3)), WHITE if i % 3 else SHADE, (g.uniform(-.35, .35), g.uniform(-.35, .35), g.uniform(0, 3)), .05)
    p.save("hm_slab")


def hm_shard():
    """깨진 창유리 더미: 크고 납작한 조각이 겹쳐 하늘빛을 되비춘다."""
    p, g = Piece(), random.Random(6)
    for i in range(26):
        a, r = g.uniform(0, math.tau), g.uniform(0, 1.0) ** .7 * 1.1
        c = Vector((math.cos(a) * r, math.sin(a) * r, .03 + .05 * g.random()))
        q = [c + Vector((math.cos(b) * s, math.sin(b) * s, g.uniform(-.03, .14))) for b, s in ((a + k * 2.1 + g.uniform(-.4, .4), g.uniform(.16, .42)) for k in range(3))]
        shard(p, *q, .012)
    for i in range(4):                                                 # 몇 장은 서 있다
        x, y = g.uniform(-.7, .7), g.uniform(-.5, .5)
        shard(p, (x - .22, y, 0), (x + .25, y + .1, 0), (x + g.uniform(-.1, .2), y + .1, g.uniform(.35, .7)), .014)
    p.save("hm_shard")


# ---------------------------------------------------------------- 거리의 살림
def hm_lamp():
    """꺼진 거리 등: 흰 기둥 속이 갈라져 위가 비었다. 기름 등이 아니라 등탑의 빛을 나눠 받던 그릇."""
    p = Piece()
    p.tube([(0, 0, -.3), (0, 0, .5), (0, 0, 3.0), (.06, 0, 3.9)], .24, WHITE, n=12, taper=.62)
    p.tube([(math.cos(a) * .42, math.sin(a) * .42, .12) for a in (math.tau * k / 14 for k in range(15))], .1, SHADE, n=6)
    p.sheet(lambda u, v: Vector((.06 + math.cos(u * math.tau * .72 + .9) * (.17 + .24 * math.sin(math.pi * v * .8)), math.sin(u * math.tau * .72 + .9) * (.17 + .24 * math.sin(math.pi * v * .8)), 3.85 + v * .95)), 14, 6, WHITE)
    p.tube([(.06, 0, 3.9), (.06, 0, 4.35)], .07, GROOVE, n=6, taper=.4)
    for a in (0, 2.1, 4.2):
        p.tube([(math.cos(a) * .2, math.sin(a) * .2, .6), (math.cos(a) * .165, math.sin(a) * .165, 3.0)], .022, GROOVE, n=4)
    p.save("hm_lamp", both=(WHITE,))


def hm_ledger():
    """외상 장부를 펴 둔 가게 앞 상: 접은 의자 둘, 엎어 둔 잔, 돌로 눌러 놓은 장부."""
    p, g = Piece(), random.Random(8)
    mass(p, (0, 0, -.05), (2.0, .8, .85), .16)
    p.box((-.1, -.02, .845), (.62, .42, .05), PAPER, (0, 0, .1), .01), p.box((.2, -.02, .86), (.03, .42, .03), IRON, (0, 0, .1), 0)
    for i in range(5):
        p.box((-.24 + .02 * i, -.14 + i * .07, .874), (.22, .014, .006), GROOVE, (0, 0, .1), 0)
    stone(p, (.12, .12, .91), (.16, .12, .09), 3, 20, mat=RING)
    for x in (.55, .72):
        p.tube([(x, .1, .81), (x, .1, .95)], .055, SHADE, n=8, taper=.8)
    for i in range(2):                                                 # 벽에 기대 접은 의자
        for s in (-.22, .22):
            p.tube([(1.45 + i * .28, s, 0), (1.25 + i * .28, s, 1.05)], .028, SHUT, n=5)
        p.box((1.35 + i * .28, 0, .55), (.05, .46, .4), WOOD, (0, math.radians(-11), 0), .01)
    p.save("hm_ledger")


def hm_packs():
    """두고 간 짐: 네모반듯하게 접어 끈으로 맨 이불과 상자. 이름 적은 나무패가 달렸다. 데리러 온다고 줄을 맞춰 놓았다."""
    p, g = Piece(), random.Random(9)
    for i, (x, w, h, m) in enumerate(((-1.1, .8, .5, CLOTH), (-.2, .7, .62, WOOD), (.6, .8, .42, CLOTH), (1.35, .55, .7, WOOD))):
        p.box((x, g.uniform(-.04, .04), h / 2), (w, .6, h), m, (0, 0, g.uniform(-.05, .05)), .07 if m == CLOTH else .02)
        for k in (-.2, .2):
            p.box((x + k * w, 0, h / 2), (.03, .63, h + .03), ROPE, (0, 0, 0), 0)
        p.box((x, -.33, h * .55), (.16, .015, .1), PAPER, (0, g.uniform(-.2, .2), 0), 0)
    p.box((-1.05, 0, .66), (.62, .5, .3), CLOTH, (0, 0, .08), .06)
    p.save("hm_packs")


def hm_crack():
    """내려앉은 금: 길바닥이 한 뼘 어긋나 갈라졌다. 틈에 흰 판이 물렸다. 길이 6m."""
    p, g = Piece(), random.Random(10)
    for i in range(9):
        x = -2.8 + i * .7
        y = .3 * math.sin(i * 1.7)
        p.box((x, y + .5, .07), (.78, .95, .2), SHADE, (math.radians(-7), 0, g.uniform(-.12, .12)), .03)
        p.box((x, y - .02, .02), (.74, .16, .05), DARK, (0, 0, g.uniform(-.12, .12)), 0)
        if i % 3 == 1:
            p.box((x, y - .3, .1), (.5, .34, .14), WHITE, (.3, .1, g.uniform(0, 3)), .03)
    p.save("hm_crack")


# ---------------------------------------------------------------- 문 · 등탑 · 대성당
def hm_gate():
    """해마루 성문: 길 양쪽에 선 높은 흰 판 둘. 마주 닫히던 것이 하나는 열린 채, 하나는 뒤로 넘어가 어깨에 기댔다. 폭 16m."""
    p, g = Piece(), random.Random(11)
    for s in (-1, 1):
        mass(p, (s * 7.6, .4, -.5), (3.6, 4.0, 10.5 - (1.4 if s > 0 else 0)), 1.0, worn=.1, seed=20 + s)
        flute(p, s * 7.6 - .5, -1.61, .5, 8.2, .16), flute(p, s * 7.6 + .5, -1.61, .5, 7.2, .16)
        mass(p, (s * 10.6, 1.0, -.5), (3.2, 2.6, 5.6), .8, mat=SHADE, worn=.25, seed=24 + s)
    mass(p, (-5.0, .4, -.3), (.8, 5.6, 7.6), .3, mat=SHADE, seed=30)                     # 열린 문짝(길 옆으로 섰다)
    mass(p, (5.7, 1.4, -.2), (4.8, .8, 8.2), .3, (math.radians(-13), math.radians(9), 0), SHADE, worn=.06, seed=31)
    for x in (-6.4, 6.4):
        p.tube([(x + math.cos(a) * .55, -1.72, 4.6 + math.sin(a) * .55) for a in (math.tau * k / 18 for k in range(19))], .09, SHUT, n=6)
    for i in range(6):
        p.box((g.uniform(4.2, 8.0), g.uniform(-3.2, -2.0), .2), (g.uniform(.7, 1.6), g.uniform(.6, 1.0), g.uniform(.25, .5)), WHITE, (g.uniform(-.4, .4), g.uniform(-.4, .4), g.uniform(0, 3)), .07)
    p.save("hm_gate")


def tower(p, h, lean, seed):
    """등탑 몸: 아래가 넓고 위로 좁아지는 흰 관. 앞에 심지방 문, 허리에 빛이 오르던 홈 넷."""
    lx, ly = lean
    f = lambda a, v, k=1.0: Vector((math.cos(a) * (3.1 - 1.5 * v ** .8) * k + lx * h * v, math.sin(a) * (3.1 - 1.5 * v ** .8) * k + ly * h * v, -.6 + (h + .6) * v))
    p.sheet(lambda u, v: f(u * math.tau, v), 28, 12, WHITE)
    for a in (-math.pi / 2 - .75, -math.pi / 2 + .75, .4, math.pi - .4):
        p.tube([f(a, v / 10, 1.004) for v in range(1, 11)], .085, GROOVE, n=5)
    for v in (.32, .66):
        p.tube([f(math.tau * k / 24, v, 1.02) for k in range(25)], .13, SHADE, n=6)
    return f


def hm_tower():
    """꺼진 등탑: 높이 17m라 꼭대기는 화면 위로 사라진다. 발치의 심지방 문은 뜯겼고 손잡이가 바깥벽을 돌아 오른다."""
    p, g = Piece(), random.Random(12)
    f = tower(p, 17.0, (0, 0), 1)
    p.box((0, -2.98, 1.4), (1.7, .5, 2.9), DARK, (math.radians(-6), 0, 0), 0)
    for s in (-1, 1):
        p.box((s * 1.02, -3.08, 1.45), (.34, .5, 3.1), SHADE, (math.radians(-6), 0, 0), .06)
    p.box((1.9, -3.7, .14), (1.5, 2.6, .16), SHUT, (0, .08, .5), .03)
    for i in range(26):                                                # 바깥벽을 돌아 오르는 디딤
        v = .06 + i * .034
        a = -.9 + i * .3
        q, o = f(a, v, 1.0), f(a, v, 1.18)
        p.tube([q, o], .07, SHUT, n=5)
    mass(p, (0, 0, -.5), (8.0, 8.0, .75), 3.0, mat=SHADE)
    for k in range(3):                                                 # 뽑아 간 심지: 잘린 도막
        p.tube([(-2.4 + k * .5, -4.4 - .3 * k, .16), (-1.2 + k * .4, -4.9 - .2 * k, .18)], .11, ROPE, n=6)
    p.save("hm_tower", both=())


def hm_tower_lean():
    """기운 등탑: 구덩이 쪽으로 스무 도 누웠다. 들린 밑동에 흙과 판돌이 매달렸고 쇠 버팀 셋이 휘었다."""
    p, g = Piece(), random.Random(13)
    f = tower(p, 15.0, (.38, .06), 2)
    p.box((-.4, -3.0, 1.3), (1.6, .6, 2.7), DARK, (0, math.radians(20), 0), 0)
    heap(p, (-3.6, -.6, -.1), 2.6, 3.0, 1.4, ASH, 40)
    for i in range(7):
        p.box((-4.6 + i * .5, g.uniform(-2.8, 1.5), .5 + .2 * (i % 3)), (g.uniform(.8, 1.6), g.uniform(.7, 1.2), .28), WHITE, (g.uniform(-.5, .5), math.radians(-24) + g.uniform(-.2, .2), g.uniform(-.6, .6)), .06)
    for y in (-2.2, 0, 2.2):
        q = f(-.3 + y * .2, .5, 1.0)
        p.tube([(q.x + 3.4, y * 1.3, -.2), (q.x + 2.4, y * 1.15, 2.6), q], .14, IRON, n=6)
    p.save("hm_tower_lean")


def hm_minster():
    """룬 대성당 밑동(솔렌): 겹겹이 접힌 흰 판이 서로에게 기대 섰고, 가운데로 내려가는 큰 문이 있다. 위는 화면 밖. 폭 24m."""
    p, g = Piece(), random.Random(14)
    for i in range(7):                                                 # 접힌 층: 바깥으로 갈수록 낮고 더 기운다
        for s in (-1, 1):
            x = s * (3.6 + i * 1.45)
            mass(p, (x, .3 + i * .5, -.6), (1.15, 4.6 - i * .3, 15.0 - i * 1.7), .28, (0, math.radians(-s * (1.5 + i * 1.3)), 0), WHITE if i % 2 else SHADE, worn=.04, seed=40 + i)
            if i % 2 == 0:
                flute(p, x - s * (.02 * i), -2.02 + i * .65, .6, 11.0 - i * 1.6, .14)
    p.box((0, .8, 4.6), (6.4, .8, 9.8), DARK, (0, 0, 0), 0)
    for k in range(4):                                                 # 문 위에 층층이 걸린 판: 위층 바닥이 아래층 천장
        mass(p, (0, .1 - k * .22, 6.2 + k * 1.9), (6.9 + k * .3, 2.4, .7), .2, (math.radians(4 + 3 * k), 0, 0), WHITE if k % 2 else SHADE, seed=60 + k)
    for k in range(5):                                                 # 넓은 디딤
        mass(p, (0, -3.0 - k * .95, .62 - k * .2), (8.6 + k * 1.5, 1.6, .22), .1, mat=SHADE if k % 2 else WHITE)
    for s in (-1, 1):                                                  # 종이 울릴 때만 켜지는 글자 벽
        p.box((s * 5.0, -3.4, 1.5), (1.7, .5, 3.4), RING, (0, 0, math.radians(s * 9)), .07)
        for r in range(5):
            for c in range(3):
                p.box((s * 5.0 - .45 + c * .45, -3.68 + s * (c - 1) * .07, .65 + r * .45), (g.uniform(.14, .32), .04, .06), GROOVE, (0, g.choice((0, .7, -.7)), math.radians(s * 9)), 0)
    p.save("hm_minster")


def hm_bell():
    """떨어진 종 조각: 어른 키만 한 은빛 테두리가 바닥에 박혔다. 안쪽에 글자 홈이 돈다."""
    p, g = Piece(), random.Random(15)
    R = 1.75
    q = lambda a, v: Vector((math.cos(a) * R * (1 - .3 * v ** 2), .55 * v * 2.0, math.sin(a) * R * (1 - .3 * v ** 2) + .5))
    p.sheet(lambda u, v: q(-.35 + u * 2.9 + .12 * math.sin(v * 9), v), 22, 6, "hm_bell")
    p.tube([q(-.35 + 2.9 * k / 20, 0) for k in range(21)], .16, "hm_bell", n=7)
    for k in range(9):
        a = .1 + k * .24
        p.tube([q(a, .35) * .985, q(a + .1, .55) * .985], .04, GROOVE, n=4)
    for i in range(5):
        p.box((g.uniform(-1.8, 1.8), g.uniform(-1.3, -.5), .1), (g.uniform(.3, .7), g.uniform(.2, .5), .1), "hm_bell", (g.uniform(-.4, .4), g.uniform(-.4, .4), g.uniform(0, 3)), .02)
    heap(p, (0, .4, -.05), 2.3, 1.2, .35, ASH, 44)
    p.save("hm_bell", both=("hm_bell",))


# ---------------------------------------------------------------- 구역마다 하나뿐인 것
def hm_school():
    """종 없는 학교의 셈 벽: 켜진 등탑 수를 날마다 적던 검은 판. 스물에서 시작해 지운 자국이 쌓였다. 앞에 낮은 돌 걸상 여섯."""
    p, g = Piece(), random.Random(16)
    mass(p, (0, .5, -.2), (5.4, .6, 3.2), .2)
    p.box((0, .17, 1.65), (4.6, .08, 2.0), "hm_slate", (0, 0, 0), .02)
    for r in range(4):
        for k in range(5 - (r > 1) - (r > 2) * 2):                     # 묶음 다섯 금(줄이 갈수록 준다)
            x, z = -1.95 + k * .88, 2.35 - r * .44
            for i in range(4):
                p.box((x + i * .1, .12, z), (.026, .012, .28), CHALK, (0, g.uniform(-.06, .06), 0), 0)
            p.box((x + .15, .118, z), (.44, .012, .026), CHALK, (0, .5, 0), 0)
    for i in range(6):
        mass(p, (-1.9 + (i % 3) * 1.9 + g.uniform(-.1, .1), -1.5 - (i // 3) * 1.1, -.05), (.75, .42, .42), .15, mat=SHADE)
    p.box((1.6, -.35, .16), (.3, .22, .05), PAPER, (0, 0, .4), 0), p.box((-2.2, .1, .72), (.8, .2, .06), WOOD, (0, 0, 0), .01)
    p.save("hm_school")


def hm_kiln():
    """유리 공방의 식은 가마: 둥근 흰 몸에 입 셋. 불다 만 유리 방울이 대롱 끝에 그대로 굳었다."""
    p, g = Piece(), random.Random(17)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * 2.1 * math.cos(v * 1.45) ** .55, .6 + math.sin(u * math.tau) * 1.8 * math.cos(v * 1.45) ** .55, -.2 + 3.0 * math.sin(v * 1.5))), 24, 9, SHADE)
    p.tube([(0, .8, 2.6), (0, .9, 5.2)], .5, WHITE, n=12, taper=.75)
    for x, r in ((-1.15, .1), (0, 0), (1.15, -.1)):
        y = -1.16 + abs(x) * .28
        p.tube([(x + math.cos(a) * .42, y - .05, 1.05 + math.sin(a) * .42) for a in (math.tau * k / 14 for k in range(15))], .1, SHUT, n=6)
        p.box((x, y + .1, 1.05), (.7, .3, .7), DARK, (0, 0, r), .2)
    for i, (x, y, a) in enumerate(((-1.8, -1.6, .5), (1.4, -1.9, -.4), (2.0, -1.4, .2))):
        t = Vector((x + math.sin(a) * 1.5, y - .3, .32))
        p.tube([(x, y, 1.15), t], .025, IRON, n=5)
        p.sheet(lambda u, v, t=t: t + Vector((math.cos(u * math.tau) * .24 * math.sin(math.pi * v), math.sin(u * math.tau) * .24 * math.sin(math.pi * v), .3 * (v - .6))), 12, 7, GLASS)
        for s in (-.18, .18):
            p.tube([(x + s, y - .1, -.1), (x, y, 1.12)], .03, SHUT, n=4)
    p.save("hm_kiln")


def hm_panes():
    """세워 둔 판유리 걸이: 키 큰 유리 다섯 장. 셋은 성하고, 비친 거리에만 문이 하나 더 있다고들 한다."""
    p, g = Piece(), random.Random(18)
    for y in (-.5, .5):
        p.box((0, y, .1), (3.6, .14, .2), WOOD, (0, 0, 0), .02), p.box((0, y * .5, 2.3), (3.6, .08, .1), WOOD, (0, 0, 0), .01)
    for x in (-1.75, 1.75):
        pole(p, (x, .25, -.1), (x, .25, 2.45), .07, seed=int(x * 4))
    for i in range(5):
        x = -1.4 + i * .7
        if i in (1, 3):
            shard(p, (x, -.5, .2), (x, .5, .2), (x + .03, .3, g.uniform(.9, 1.5)), .016), shard(p, (x, -.5, .2), (x + .02, -.45, .8), (x, .1, .2), .016)
        else:
            p.box((x, 0, 1.2), (.03, 1.05, 2.0), GLASS, (0, math.radians(g.uniform(2, 6)), 0), 0)
    p.save("hm_panes")


def hm_crowntent():
    """잿빛 왕관의 막: 뼈대 없이 방패 같은 합금 판을 맞대 세운 세모 막. 서른 해 같은 자리라 판이 땅에 뿌리박혔다."""
    p, g = Piece(), random.Random(19)
    for s in (-1, 1):
        for i in range(4):
            p.box((-1.95 + i * 1.3, s * .92, 1.12), (1.24, .08, 2.6), "crown_plate", (math.radians(s * 41), 0, g.uniform(-.02, .02)), .03)
            p.tube([(-1.95 + i * 1.3 - .4, s * 1.62, .42), (-1.95 + i * 1.3 - .4, s * .3, 1.9)], .035, IRON, n=4)
    p.tube([(-2.7, 0, 2.08), (2.7, 0, 2.08)], .09, IRON, n=6)
    p.box((2.5, 0, .9), (.06, 1.5, 1.7), DARK, (0, 0, 0), 0)
    for i in range(5):
        heap(p, (-2.2 + i * 1.1, -2.0, -.04), .7, .35, .2, ASH, 70 + i, nu=10, nv=3)
    p.save("hm_crowntent")


def hm_standard():
    """왕관의 깃발: 바람을 거슬러 뻣뻣이 선 쇠 깃발. 천이 아니라 얇은 합금 비늘이고 끝에 꺼진 검은 룬 돌."""
    p, g = Piece(), random.Random(20)
    p.tube([(0, 0, -.3), (0, 0, 5.0)], .075, IRON, n=8, taper=.8)
    for r in range(6):
        for c in range(4):
            p.box((.28 + c * .36 + .06 * r, .05 * math.sin(c + r * .7), 4.6 - r * .36), (.4, .025, .42), "crown_plate", (math.radians(g.uniform(-8, 8)), math.radians(-7), math.radians(8 * math.sin(c * 1.3))), .01)
    stone(p, (0, 0, 5.2), (.3, .26, .44), 5, 0, mat=RING)
    for a in range(5):
        t = math.tau * a / 5
        stone(p, (math.cos(t) * .4, math.sin(t) * .4, .1), (.45, .4, .32), a, a * 60, mat=SHADE)
    p.save("hm_standard")


def hm_ration():
    """배급대: 긴 흰 상과 됫박, 줄을 세우던 쇠 난간, 표를 꽂은 판. 표는 삼천오백 자리인데 다 비었다."""
    p, g = Piece(), random.Random(21)
    mass(p, (0, .3, -.05), (4.4, .9, 1.0), .18)
    p.box((0, 1.2, 1.7), (4.0, .1, 2.0), WOOD, (0, 0, 0), .02)
    for r in range(6):
        for c in range(14):
            if g.random() < .7:
                p.box((-1.8 + c * .28, 1.13, .95 + r * .29), (.15, .02, .17), PAPER if g.random() < .25 else SHUT, (0, g.uniform(-.1, .1), 0), 0)
    for x in (-1.2, -.6, .3):
        p.tube([(x, .2, .95), (x, .2, 1.2)], .15, SHUT, n=10, taper=1.12)
    for i in range(3):
        for x in (-2.4 + i * 1.6, -1.2 + i * 1.6):
            p.tube([(x, -1.2 - .1 * i, -.2), (x, -1.2 - .1 * i, .95)], .045, IRON, n=5)
        p.tube([(-2.4 + i * 1.6, -1.2 - .1 * i, .92), (-1.2 + i * 1.6, -1.2 - .1 * i, .92)], .04, IRON, n=5)
    p.box((1.5, .25, 1.1), (.5, .5, .28), CLOTH, (0, 0, .2), .07)
    p.save("hm_ration")


def hm_well():
    """마른 우물: 둥근 흰 테와 도르래 대신 도는 고리. 두레박이 걸린 채 줄이 아래로 팽팽하다."""
    p, g = Piece(), random.Random(22)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * (1.5 - .32 * (v > .5) * 1.0), math.sin(u * math.tau) * (1.5 - .32 * (v > .5)), [-.3, .85, .95, .85, -.4][round(v * 4)])), 26, 4, WHITE)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * 1.16 * v, math.sin(u * math.tau) * 1.16 * v, .1)), 20, 1, DARK)
    p.tube([(math.cos(a) * 1.7, 0, 1.2 + math.sin(a) * 1.7) for a in (math.radians(-25 + 230 * k / 20) for k in range(21))], .12, SHADE, n=8)
    p.tube([(0, 0, 2.85), (0, 0, .15)], .025, ROPE, n=4), p.tube([(0, 0, 1.55), (0, 0, 1.95)], .22, SHUT, n=10, taper=1.15)
    for i in range(6):
        a = 2.6 + i * .5
        stone(p, (math.cos(a) * 2.0, math.sin(a) * 2.0, .08), (.6, .4, .26), i, i * 40, mat=SHADE)
    p.save("hm_well")


def hm_hoist():
    """발굴지의 들것: 구덩이 가에 세운 삼각 버팀과 고리, 번호표를 단 검은 판돌 하나가 매달렸다."""
    p, g = Piece(), random.Random(23)
    top = Vector((0, 0, 4.6))
    for a in (.4, 2.5, 4.6):
        pole(p, (math.cos(a) * 2.2, math.sin(a) * 2.2, -.2), top, .12, seed=int(a * 10))
    p.tube([top, (0, 0, 2.6)], .03, IRON, n=4)
    p.box((0, 0, 1.9), (1.5, .4, 1.3), RING, (.1, .12, .3), .06), p.box((.1, -.24, 1.9), (.5, .03, .3), PAPER, (.1, .1, .3), 0)
    for i in range(7):                                                 # 줄지은 번호표
        p.box((-2.6 + i * .5, -2.3, .3), (.04, .04, .7), WOOD, (0, g.uniform(-.1, .1), 0), 0), p.box((-2.6 + i * .5, -2.33, .6), (.3, .025, .2), PAPER, (0, g.uniform(-.15, .15), 0), 0)
    heap(p, (2.6, .8, -.08), 1.9, 1.4, .9, ASH, 46)
    p.save("hm_hoist")


def hm_shelter():
    """순례자 쉼터: 빈 가게의 벽 둘을 막아 만든 곳. 천장 대신 접은 차양을 이어 걸고, 안쪽에 자리 넷과 물 항아리."""
    p, g = Piece(), random.Random(24)
    mass(p, (0, 2.0, -.3), (7.4, 1.0, 3.9), .35, worn=.15, seed=50), mass(p, (-3.6, .2, -.3), (1.0, 4.0, 3.5), .35, mat=SHADE, worn=.2, seed=51)
    p.sheet(lambda u, v: Vector((-3.3 + 6.6 * u, 1.7 - 3.4 * v, 3.2 - .5 * v - .35 * math.sin(math.pi * u) * math.sin(math.pi * v) + .04 * math.sin(u * 30))), 20, 8, CLOTH)
    for x in (-3.2, 0, 3.2):
        pole(p, (x, -1.75, -.2), (x, -1.7, 2.75), .08, SHUT, seed=int(x * 2) + 7, cut=False)
    for i in range(4):
        p.box((-2.3 + i * 1.35, .7, .12), (1.0, 1.8, .2), CLOTH, (0, 0, g.uniform(-.05, .05)), .06), p.box((-2.3 + i * 1.35, 1.35, .28), (.6, .35, .16), CLOTH, (0, 0, 0), .05)
    for x in (2.9, 3.4):
        p.tube([(x, .9, 0), (x, .9, .35), (x, .9, .75)], .24, SHADE, n=10, taper=.7)
    p.save("hm_shelter", both=(CLOTH,))


def hm_oarhouse():
    """물가 집: 낮은 흰 집 벽에 노 넷이 걸렸다. 노마다 이름을 깎았고, 배 한 척은 마른 물길에 얹혀 있다."""
    p, g = Piece(), random.Random(25)
    mass(p, (0, 1.6, -.3), (5.6, 3.4, 3.6), .5, worn=.05, seed=52)
    door(p, 1.7, -.13, g), strip(p, -1.2, -.13, 2.75, 2.6, .5, g, .6)
    for i in range(4):
        x = -2.2 + i * .62
        p.tube([(x, -.24, .3), (x + .05, -.26, 2.0)], .035, WOOD, n=6), p.box((x + .06, -.27, 2.22), (.2, .04, .62), WOOD, (0, .03, 0), .015)
        p.box((x + .02, -.285, 1.2), (.05, .02, .3), CHALK, (0, 0, 0), 0)
    p.box((-1.3, -.2, 1.62), (2.4, .08, .08), SHUT, (0, 0, 0), .01)
    p.box((-3.6, -1.6, .28), (.9, 2.6, .08), WOOD, (0, math.radians(8), .4), .02)
    p.save("hm_oarhouse")


ALL = [f for n, f in list(globals().items()) if n.startswith("hm_") and callable(f)]

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
