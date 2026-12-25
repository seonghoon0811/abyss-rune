"""새 땅 넷의 길 턱(12-25, g1.3.657): 걷는 곳이 끝나는 줄을 땅마다 제 것으로 막는다.

무너진 나라·협곡·잔광 도시·기관 홀에는 제 턱이 없어 map_view의 틈 메우기가 둥근 바위를 목걸이처럼 늘어놓았다.
한 토막이 길이 4m(x), 깊이 1m, 높이 1m 안팎이고 양 끝을 낮춰 이어 놓으면 한 줄로 읽힌다. 수백 번 놓이므로 삼각형 400 안팎.

    python3 tools/assets/edge_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import IRON, Piece, SOIL, Vector, WOOD, heap  # noqa: E402
from low_kit import ALLOY, BAND, BRASS, CAST, DARK, DEAD, DUST, GLASS, PLATE, RED, RUST, SALT, SHADE, SOOT, TAU, WALL, WHITE, chip  # noqa: E402


def rubble(p, g, n, mats, lo=.18, hi=.5, deep=.75):
    """턱 앞뒤에 흘러내린 조각."""
    for k in range(n):
        s = g.uniform(lo, hi)
        side = 1 if k % 2 else -1
        chip(p, (g.uniform(-1.9, 1.9), side * g.uniform(.3, deep), s * .22), (s, s * g.uniform(.6, .95), s * .5), mats[k % len(mats)], (g.uniform(-.4, .4), g.uniform(-.4, .4), g.uniform(0, 6)), g)


# ================================================================ 무너진 나라의 터
def se_h_wall():
    """무너진 외벽의 밑단: 흰 겉판 안쪽에 합금 살이 드러났다."""
    p, g = Piece(), random.Random(1)
    for k, h in enumerate((.42, .95, 1.25, .7, 1.05, .5)):
        x = -1.68 + k * .67
        chip(p, (x, .06, h * .5), (.7, .2, h), WHITE, (.03, 0, g.uniform(-.05, .05)), g)
        chip(p, (x, -.16, h * .4), (.68, .24, h * .8), SHADE, (0, 0, 0), g)
    for x, h in ((-1.05, 1.35), (-.3, 1.7), (.55, 1.2), (1.0, 1.45)):
        p.tube([(x, -.04, .3), (x + .03, -.05, h * .8), (x + .2, -.16, h)], .028, ALLOY, n=4)
    rubble(p, g, 9, (WHITE, SHADE))
    p.save("se_h_wall")


def se_h_slab():
    """길로 넘어온 정면 판: 창 구멍 둘이 뚫린 외벽 판이 잔해에 기대 누웠다."""
    p, g = Piece(), random.Random(2)
    t = (-.62, .05, .04)
    for x, w in ((-1.55, .5), (-.35, .5), (.85, .5), (1.6, .35)):
        chip(p, (x, 0, .5), (w, .16, 1.25), WHITE, t, g)
    for x in (-.95, .25):
        p.box((x, -.24, .16), (.75, .16, .32), WHITE, t, 0), p.box((x, .3, .92), (.75, .16, .22), WHITE, t, 0)
        p.box((x, .06, .5), (.72, .03, .62), GLASS, (t[0], t[1], .2), 0)
    chip(p, (-.6, .5, .28), (1.5, .6, .56), SHADE, (.1, .1, .2), g), chip(p, (1.0, .5, .24), (1.2, .55, .48), SHADE, (0, -.1, -.2), g)
    rubble(p, g, 8, (SHADE, WHITE), .15, .38)
    p.save("se_h_slab")


def se_h_rail():
    """보도 턱과 휜 난간: 턱돌이 이 빠진 채 이어지고 난간이 바깥으로 누웠다."""
    p, g = Piece(), random.Random(3)
    for k in range(6):
        if k != 3:
            chip(p, (-1.65 + k * .67, 0, .15), (.62, .4, .3), WHITE, (g.uniform(-.06, .06), g.uniform(-.06, .06), g.uniform(-.07, .07)), g)
    f = lambda x, h: Vector((x, .1 + h * .35 * (1 + .5 * math.sin(x * 1.7)), .28 + h * .75 - .12 * h * math.sin(x * 1.7)))
    for h in (.45, 1.0):
        p.tube([f(-1.9 + .38 * k, h) for k in range(11)], .035, ALLOY, n=5)
    for k in range(7):
        x = -1.8 + k * .6
        p.tube([f(x, 0), f(x, 1.0)], .045 if k % 3 == 0 else .024, ALLOY, n=4)
    heap(p, (.5, .45, 0), 1.0, .5, .3, DUST, 4, 0, 12, 3)
    rubble(p, g, 8, (WHITE, SHADE), .15, .4)
    p.save("se_h_rail")


# ================================================================ 사슬 황무지
def _course(p, g, x0, x1, y, z, h, deep, gap=0.0):
    """큼직한 바위 한 켜: 모서리를 크게 어긋내고 하나하나 조금씩 돌려 놓는다. 고르게 잘라 쌓으면 널빤지 더미로 보인다."""
    x = x0
    while x < x1 - .35:
        w = min(g.uniform(.8, 1.5), x1 - x)
        if g.random() >= gap:
            n = len(p.bm.verts)
            k = g.uniform(.75, 1.25)
            chip(p, (x + w / 2, y + g.uniform(-.1, .1), z + h * k / 2), (w * 1.12, deep * g.uniform(.85, 1.15), h * k), RED, (g.uniform(-.1, .1), g.uniform(-.12, .12), g.uniform(-.22, .22)), g)
            p.bm.verts.ensure_lookup_table()
            top = z + h * k * .6
            for v in p.bm.verts[n:]:                                   # 윗귀를 깎아 낸다
                if v.co.z > top:
                    v.co += Vector((g.uniform(-.14, .14), g.uniform(-.12, .16), g.uniform(-.16, .05)))
        x += w


def se_c_ledge():
    """켜가 드러난 붉은 바위 턱: 벽과 같은 바위가 낮게 이어진다."""
    p, g = Piece(), random.Random(11)
    _course(p, g, -2.0, 2.0, 0, 0, .55, 1.0), _course(p, g, -1.7, 1.8, .12, .5, .36, .75, .15), _course(p, g, -1.2, 1.3, .2, .82, .22, .5, .35)
    rubble(p, g, 5, (RED,), .16, .4, .85)
    p.save("se_c_ledge")


def se_c_slump():
    """주저앉은 턱: 바위 하나가 길 쪽으로 넘어지고 켜가 한 장씩 미끄러졌다."""
    p, g = Piece(), random.Random(12)
    _course(p, g, -2.0, 2.0, 0, 0, .42, 1.0), _course(p, g, -1.9, -.3, .1, .4, .5, .8)
    for k in range(3):
        chip(p, (.55 + .3 * k, -.28 + .1 * k, .3 + .17 * k), (1.1 - .15 * k, .75, .16), RED if k != 1 else SALT, (.38, .1 * k, .25 * k - .2), g)
    rubble(p, g, 6, (RED,), .16, .45, .9)
    p.save("se_c_slump")


def se_c_hook():
    """사슬 꿴 턱: 낮은 바위에 박은 쇠못 셋을 사슬 한 줄이 잇는다."""
    p, g = Piece(), random.Random(13)
    _course(p, g, -2.0, 2.0, 0, 0, .5, .95), _course(p, g, -1.8, 1.8, .15, .45, .22, .6, .5)
    pegs = [(-1.4, .05), (0, .12), (1.4, .02)]
    for x, y in pegs:
        p.tube([(x, y, .3), (x + .04, y, 1.2)], .07, RUST, n=6), p.box((x + .04, y, 1.2), (.24, .24, .07), RUST, (0, 0, .4), 0)
    for (x0, y0), (x1, y1) in zip(pegs, pegs[1:]):
        for k in range(9):
            t = (k + .5) / 9
            c = Vector((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 1.05 - .28 * math.sin(math.pi * t)))
            p.box(tuple(c), (.19, .1 if k % 2 else .035, .035 if k % 2 else .1), RUST, (0, .5 * math.cos(math.pi * t), 0), 0)
    rubble(p, g, 5, (RED,), .16, .36, .85)
    p.save("se_c_hook")


# ================================================================ 잔광 도시
def se_g_wall():
    """천장에서 떨어진 집의 벽: 위아래가 뒤집혀 처마가 바닥에 박혔다."""
    p, g = Piece(), random.Random(21)
    for k, h in enumerate((.55, 1.1, .8, 1.3, .6)):
        chip(p, (-1.6 + k * .8, 0, h * .5), (.83, .34, h), WALL, (g.uniform(-.06, .06), g.uniform(-.05, .05), g.uniform(-.06, .06)), g)
    p.box((0, -.1, .14), (3.7, .5, .12), BAND, (0, .02, .02), 0), p.box((.75, -.19, .82), (.5, .06, .62), DARK, (0, 0, 0), 0), p.box((.75, -.21, .82), (.06, .06, .66), BAND, (0, 0, 0), 0)
    p.tube([(-1.8, .15, .25), (-.2, .3, .95)], .09, WOOD, n=5)
    rubble(p, g, 9, (SOOT, WALL))
    p.save("se_g_wall")


def se_g_beams():
    """떨어진 들보로 쌓인 턱: 굵은 들보 셋이 길을 따라 누웠고 틈에 벽 조각이 끼었다."""
    p, g = Piece(), random.Random(22)
    for a, b, r in (((-2.0, -.15, .2), (1.7, .1, .24), .19), ((-1.5, .35, .22), (2.0, .3, .2), .18), ((-1.2, .05, .52), (1.9, .2, .6), .16)):
        p.tube([Vector(a), (Vector(a) + Vector(b)) / 2 + Vector((0, .04, .03)), Vector(b)], r, WOOD, n=6)
    for x in (-1.1, .3, 1.3):
        p.box((x, .05, .42), (.1, .62, .5), IRON, (.1, .05, .03), 0)
    for x in (-.5, .9):
        chip(p, (x, .1, .55), (.6, .5, .6), WALL, (.3, .3, x), g)
    rubble(p, g, 9, (SOOT, WALL), .16, .42)
    p.save("se_g_beams")


def se_g_bank():
    """흙탕 둑: 물이 밀어 놓은 흙에 문짝과 널이 박혔다."""
    p, g = Piece(), random.Random(23)
    heap(p, (-.7, .1, 0), 1.35, .62, .6, SOIL, 5, 0, 16, 4), heap(p, (.9, .05, 0), 1.2, .6, .5, SOIL, 6, 0, 16, 4)
    p.box((-.6, .1, .62), (.85, .07, 1.0), WOOD, (-.45, .35, .1), 0), p.box((-.6, .05, .62), (.6, .03, .06), IRON, (-.45, .35, .1), 0)
    for x, a in ((.35, .5), (.75, .2), (1.3, -.35)):
        p.box((x, .1, .5), (.2, .05, 1.0), WOOD, (.2, a, .3 * a), 0)
    rubble(p, g, 9, (WALL, SOOT), .16, .42)
    p.save("se_g_bank")


# ================================================================ 룬 기관 홀
def _ring(p, x, y, z, r, mat, w=.12, n=10):
    p.tube([(x - w / 2, y, z), (x + w / 2, y, z)], r, mat, n=n)


def se_m_pipe():
    """바닥 관로: 굵은 관 둘이 받침 위로 지나가고 이음매 하나가 터졌다."""
    p, g = Piece(), random.Random(31)
    p.tube([(-2.0, .12, .42), (.55, .12, .42)], .3, CAST, n=10), p.tube([(.95, .16, .36), (2.0, .12, .42)], .3, CAST, n=10)
    p.tube([(-2.0, -.32, .2), (2.0, -.32, .2)], .13, BRASS, n=7)
    for x in (-1.5, -.3, 1.45):
        _ring(p, x, .12, .42, .37, BRASS), p.box((x, .1, .1), (.3, .95, .2), CAST, (0, 0, 0), 0)
    _ring(p, .55, .12, .42, .4, DEAD, .08), _ring(p, .98, .16, .36, .4, DEAD, .08)
    for k in range(5):
        chip(p, (.55 + .13 * k, -.55 + .12 * math.sin(k * 2), .06), (.24, .16, .06), PLATE, (.3 * math.sin(k), .3, k), g)
    p.save("se_m_pipe")


def se_m_plinth():
    """기관을 떼어 간 받침: 네모 대좌에 볼트 구멍과 끊긴 축만 남았다."""
    p, g = Piece(), random.Random(32)
    for x, w, h in ((-1.3, 1.25, .5), (.05, 1.3, .72), (1.35, 1.2, .46)):
        chip(p, (x, 0, h / 2), (w, .85, h), CAST, (0, 0, 0), None), p.box((x, 0, h + .03), (w * .86, .68, .07), DEAD, (0, 0, 0), 0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                p.tube([(x + sx * w * .34, sy * .25, h + .05), (x + sx * w * .34, sy * .25, h + .17)], .045, BRASS, n=6)
    p.tube([(.05, 0, .75), (.05, 0, 1.12)], .17, BRASS, n=9), p.tube([(.05, 0, 1.1), (.14, .02, 1.32)], .07, IRON, n=6)
    for k in range(4):
        chip(p, (-1.7 + k * 1.1, -.62, .07), (.34, .2, .12), DEAD, (.2, .2, k), g)
    p.save("se_m_plinth")


def se_m_tray():
    """줄 묶음 받침: 옆으로 넘어진 틀에서 굵은 줄 넷이 흘러나왔다."""
    p, g = Piece(), random.Random(33)
    for y, z in ((-.32, .5), (.32, .56)):
        p.box((0, y, z), (3.8, .07, .2), CAST, (.05, .02, 0), 0)
    for k in range(6):
        x = -1.7 + k * .68
        p.box((x, 0, .46), (.09, .68, .06), CAST, (.09, 0, 0), 0)
        if k % 2 == 0:
            p.box((x, -.3, .22), (.12, .1, .46), IRON, (0, 0, 0), 0), p.box((x, .3, .25), (.12, .1, .5), IRON, (0, 0, 0), 0)
    for j in range(4):
        y = -.2 + .13 * j
        end = (1.9, y, .58) if j % 2 else (1.5, -.75 - .1 * j, .06)
        p.tube([(-2.0, y, .58), (-1.0, y + .04, .56), (.1, y - .03, .6), (.9, y - .1 * (1 - j % 2) * 3, .55 if j % 2 else .4), end], .062, DEAD if j != 2 else BRASS, n=5)
    chip(p, (-.8, -.72, .1), (.7, .4, .18), PLATE, (.2, .1, .3), g), chip(p, (.7, .7, .1), (.5, .35, .16), PLATE, (-.2, .1, 1.3), g)
    p.save("se_m_tray")


# ================================================================ 턱 너머의 터(폭 8~10m, 높이 1m 아래)
# 카메라 쪽 턱 너머에는 키 큰 것을 못 세워(주인공을 가린다) 맨땅만 남았다. 그래서 길 양옆이 집이 있던 자리로 읽히지 않았다.
def se_h_lot_a():
    """무너진 집터: 방 둘의 바닥판과 벽 밑단, 문간 계단, 넘어진 칸막이."""
    p, g = Piece(), random.Random(41)
    for i in range(6):
        for j in range(4):
            if (i, j) in ((0, 3), (5, 0), (3, 1)):
                continue
            chip(p, (-3.5 + i * 1.4, -2.1 + j * 1.4, .1 + g.uniform(-.03, .03)), (1.36, 1.36, .16), SHADE if (i + j) % 3 == 0 else WHITE, (g.uniform(-.05, .05), g.uniform(-.05, .05), 0), g if g.random() < .3 else None)
    for x, y, w, d, h in ((-4.2, -1.6, .3, 1.8, .9), (-4.2, .6, .3, 2.2, .55), (-2.4, 2.8, 3.2, .3, .8), (1.2, 2.8, 2.4, .3, .45), (4.2, 1.4, .3, 2.6, .7), (.7, 1.6, .24, 2.0, .6), (.7, -1.9, .24, 1.2, .35), (-2.7, -2.9, 2.6, .3, .4)):
        n = max(2, int(max(w, d) / .8))
        for k in range(n):
            t = (k + .5) / n - .5
            hh = h * g.uniform(.55, 1.2)
            chip(p, (x + (w * t if w > d else 0), y + (d * t if d > w else 0), .1 + hh / 2), (w / n * 1.06 if w > d else w, d / n * 1.06 if d > w else d, hh), WHITE, (0, 0, g.uniform(-.05, .05)), g)
    for k in range(3):
        chip(p, (1.6, -3.0 - .32 * k, .22 - .07 * k), (1.5, .36, .16), WHITE, (0, 0, .02 * k), None)
    chip(p, (2.5, .4, .35), (1.9, 1.3, .12), SHADE, (.28, .12, .5), g), p.tube([(-3.2, 1.5, .3), (-1.0, -.6, .55)], .09, ALLOY, n=5)
    for k in range(12):
        s = g.uniform(.2, .5)
        chip(p, (g.uniform(-3.8, 3.8), g.uniform(-2.6, 2.6), .2 + s * .2), (s, s * .8, s * .5), WHITE if k % 2 else SHADE, (g.uniform(-.4, .4), g.uniform(-.4, .4), g.uniform(0, 6)), g)
    p.save("se_h_lot_a")


def se_h_lot_b():
    """가게 앞뜰: 둥글게 깐 보도에 마른 나무 화단, 긴 걸상, 떨어진 간판 틀."""
    p, g = Piece(), random.Random(42)
    for ring, (r, n) in enumerate(((1.7, 9), (2.7, 14), (3.7, 18))):
        for k in range(n):
            if g.random() < .16 + .08 * ring:
                continue
            a = TAU * k / n + .1 * ring
            chip(p, (math.cos(a) * r, math.sin(a) * r * .85, .06), (.92, TAU * r / n * .84, .12), SHADE if (k + ring) % 4 == 0 else WHITE, (g.uniform(-.04, .04), g.uniform(-.04, .04), a), None)
    for k in range(8):
        a = TAU * k / 8
        if k != 2:
            chip(p, (math.cos(a) * .95, math.sin(a) * .8, .24), (.26, .74, .48), WHITE, (0, 0, a), g)
    heap(p, (0, 0, 0), .85, .7, .42, SOIL, 7, 0, 12, 3)
    p.tube([(0, 0, .3), (.08, .05, .8), (.02, .1, 1.05)], .13, "bark_dry", n=6, taper=.7), p.tube([(.06, .06, .8), (.5, .3, 1.0)], .05, "bark_dry", n=4, taper=.4)
    for a in (.8, 2.7, 4.6):
        c, q = Vector((math.cos(a) * 3.0, math.sin(a) * 2.5, .4)), a + math.pi / 2
        p.box(tuple(c), (1.7, .42, .1), WHITE, (.0, .0 if a != 2.7 else .22, q), 0)
        for t in (-.6, .6):
            p.box((c.x + math.cos(q) * t, c.y + math.sin(q) * t, .18), (.16, .36, .36), SHADE, (0, 0, q), 0)
    for k in range(4):                                                 # 떨어진 간판: 휜 널 넷과 위아래 테
        p.box((-3.9 + .13 * k, 1.42 + .2 * k, .2 + .05 * (k % 2)), (1.8 - .22 * (k % 3), .22, .05), ALLOY if k % 2 else BAND, (.05 * k, .04 * k, .6 + .05 * (k % 2)), 0)
    p.tube([(-4.7, 1.0, .2), (-3.0, 2.2, .45)], .05, ALLOY, n=5)
    p.save("se_h_lot_b")


def se_c_lot_a():
    """너럭바위: 켜가 계단처럼 물러나고 갈라진 틈으로 광맥 한 줄이 지난다."""
    p, g = Piece(), random.Random(43)
    for n, (w, d, h, z) in enumerate(((8.6, 5.6, .34, 0), (6.4, 4.0, .3, .3), (3.8, 2.4, .26, .56))):
        y = -d / 2
        while y < d / 2 - .3:
            dd = min(g.uniform(1.0, 1.8), d / 2 - y)
            x = -w / 2 * g.uniform(.85, 1.0)
            while x < w / 2 - .5:
                ww = min(g.uniform(1.2, 2.4), w / 2 - x)
                chip(p, (x + ww / 2 + .5 * n, y + dd / 2 + .3 * n, z + h / 2), (ww * .99, dd * 1.02, h * g.uniform(.8, 1.35)), RED if (n + int(x)) % 4 else SALT, (g.uniform(-.04, .04), g.uniform(-.05, .05), g.uniform(-.1, .1)), g)
                x += ww
            y += dd
    p.tube([(-3.9, -1.9, .33), (-2.0, -1.3, .4), (-.9, -1.6, .42), (.8, -1.75, .4), (2.6, -2.3, .36)], .07, "canyon_vein", n=4, taper=.4)
    p.save("se_c_lot_a")


def se_c_lot_b():
    """버린 채굴터: 파다 만 구덩이에 널다리, 버럭 더미, 사슬 감개."""
    p, g = Piece(), random.Random(44)
    heap(p, (-2.6, 1.0, 0), 1.9, 1.4, .9, "canyon_dust", 8, 0, 16, 5)
    for k in range(18):
        a = TAU * k / 18
        s = g.uniform(.5, .9)
        chip(p, (1.4 + math.cos(a) * 2.1, -.4 + math.sin(a) * 1.7, s * .22), (s, s * .8, s * .6), RED, (g.uniform(-.3, .3), g.uniform(-.3, .3), a), g)
    p.disc((1.4, -.4, .03), 1.9, DARK, 14) if hasattr(p, "disc") else p.box((1.4, -.4, .02), (2.9, 2.3, .03), DARK, (0, 0, 0), 0)
    for k, y in enumerate((-.75, -.42, -.05)):
        p.box((1.4, y, .5 + .03 * k), (4.8, .3, .07), WOOD, (.03 * k, .03, .04 * k - .05), 0)
    p.tube([(-1.0, -2.1, .5), (.0, -2.3, .5)], .34, WOOD, n=10)
    for x, y in ((-1.05, -2.09), (.05, -2.31)):
        p.tube([(x, y, .5), (x + .08, y - .016, .5)], .55, RUST, n=10)
    for k in range(5):
        a = -.8 + .18 * k
        p.tube([(a + .1, -2.12 - .035 * k + math.cos(TAU * j / 8) * .4, .5 + math.sin(TAU * j / 8) * .4) for j in range(9)], .05, RUST, n=4)
    for k in range(8):
        s = g.uniform(.2, .45)
        chip(p, (-2.6 + g.uniform(-2, 1.4), -.6 + g.uniform(-.6, .5), s * .25), (s, s * .8, s * .5), RED, (g.uniform(-.5, .5), g.uniform(-.5, .5), k), g)
    p.save("se_c_lot_b")


def se_g_lot_a():
    """떨어진 지붕: 천장 도시의 지붕 한 채가 통째로 내려앉아 깨졌다."""
    p, g = Piece(), random.Random(45)
    for i in range(6):
        for j in range(4):
            if (i, j) in ((5, 3), (0, 0), (2, 2)):
                continue
            z = .28 + .5 * (1 - abs(j - 1.5) / 1.5) + .06 * math.sin(i * 2.1)
            chip(p, (-3.4 + i * 1.36, -2.0 + j * 1.36, z), (1.34, 1.42, .12), SOOT if (i * j) % 3 else WALL, ((.36 if j < 2 else -.36), g.uniform(-.07, .07), g.uniform(-.03, .03)), None)
    p.tube([(-4.0, -.02, .93), (-1.2, .03, 1.0)], .11, BAND, n=5), p.tube([(-.5, .0, .95), (3.6, -.1, .85)], .11, BAND, n=5)
    p.box((2.2, .9, .8), (.8, .8, .9), WALL, (.25, .1, .1), 0), p.box((2.24, .82, 1.2), (.5, .5, .1), DARK, (.25, .1, .1), 0)
    for a, b in (((-4.4, -2.6, .15), (-1.5, -2.9, .3)), ((.6, 2.9, .12), (4.2, 2.5, .5)), ((3.9, -2.4, .1), (4.6, .4, .4))):
        p.tube([a, b], .13, WOOD, n=5)
    for k in range(10):
        a, s = TAU * k / 10, g.uniform(.3, .65)
        chip(p, (math.cos(a) * 4.4, math.sin(a) * 2.9, s * .22), (s, s * .8, s * .5), WALL if k % 2 else SOOT, (g.uniform(-.4, .4), g.uniform(-.4, .4), a), g)
    p.save("se_g_lot_a")


def se_g_lot_b():
    """물에 쓸린 뒤뜰: 쓰러진 버섯 시렁 둘, 엎어진 통, 진흙에 박힌 울."""
    p, g = Piece(), random.Random(46)
    heap(p, (-1.5, .8, 0), 2.6, 1.6, .38, SOIL, 9, 0, 18, 4), heap(p, (2.4, -1.0, 0), 1.9, 1.3, .3, SOIL, 10, 0, 16, 4)
    for cx, cy, yaw, tip in ((-1.6, .7, .3, .5), (2.0, 1.2, -.5, .25)):
        c, s = math.cos(yaw), math.sin(yaw)
        q = lambda x, y, z: (cx + x * c - y * s, cy + x * s + y * c, z)
        for lv in range(3):
            p.box(q(0, -.5 + lv * .55, .35 + .16 * lv * tip * 2), (2.6, .5, .06), WOOD, (tip, .04, yaw), 0)
        for x in (-1.25, 1.25):
            p.tube([q(x, -.9, .2), q(x, 1.0, .75 * tip * 2)], .05, WOOD, n=4)
        for k in range(5):
            x, y = g.uniform(-1.1, 1.1), g.uniform(-.6, .7)
            p.tube([q(x, y, .4), q(x + .03, y, .62)], .05, "gl_stem", n=5), p.tube([q(x + .03, y, .6), q(x + .04, y, .68)], .15, "gl_cap", n=7, taper=.3)
    for x, y, a in ((.2, -1.9, .4), (3.4, -.4, 1.9)):
        p.tube([(x, y, .32), (x + math.cos(a) * .9, y + math.sin(a) * .9, .3)], .32, WOOD, n=9)
        for t in (.2, .7):
            p.tube([(x + math.cos(a) * t, y + math.sin(a) * t, .32), (x + math.cos(a) * (t + .07), y + math.sin(a) * (t + .07), .32)], .35, IRON, n=9)
    for k in range(9):
        x = -4.0 + k * .55
        if k != 5:
            p.box((x, -2.3 + .15 * math.sin(k), .35), (.14, .06, .8), WOOD, (g.uniform(-.35, .1), g.uniform(-.25, .25), .1), 0)
    p.save("se_g_lot_b")


def se_m_lot_a():
    """누운 큰 톱니: 축에서 빠진 톱니바퀴 하나가 바닥판을 깨고 드러누웠다."""
    p, g = Piece(), random.Random(47)
    f = lambda r, a, z: Vector((math.cos(a) * r, math.sin(a) * r, z + .16 + .09 * math.cos(a - .7) * r / 3))
    for r0, r1, z in ((2.35, 3.2, .3), (.35, .95, .42)):
        p.sheet(lambda u, v: f(r0 + (r1 - r0) * v, u * TAU, z), 28, 1, CAST), p.sheet(lambda u, v: f(r1, u * TAU, z - .42 * v), 28, 1, CAST), p.sheet(lambda u, v: f(r0, u * TAU, z - .42 * (1 - v)), 28, 1, CAST)
    for k in range(20):
        a = TAU * k / 20
        if k not in (3, 4, 11):
            c = f(3.42, a, .1)
            p.box(tuple(c), (.52, .5, .4), CAST, (0, 0, a), 0)
    for k in range(5):
        a = TAU * k / 5 + .3
        if k != 2:
            p.tube([f(.9, a, .25), f(2.4, a, .18)], .19, CAST, n=6)
    p.sheet(lambda u, v: f(.36, u * TAU, .42 - .1 * v), 12, 1, BRASS), p.tube([f(2.72, TAU * k / 28, .34) for k in range(29)], .05, BRASS, n=4)
    for x, y, a in ((3.6, 2.2, .4), (-3.7, -1.9, 1.2), (4.2, -1.6, 2.2), (-3.9, 2.0, .2)):
        chip(p, (x, y, .16), (1.5, 1.1, .1), PLATE, (.16, .14, a), g)
    chip(p, (.9, 1.6, .16), (.6, .5, .36), CAST, (.2, .3, 1), g), chip(p, (3.2, -3.0, .16), (.55, .5, .36), CAST, (.3, .1, 2), g)
    p.save("se_m_lot_a")


def se_m_lot_b():
    """들어낸 기계 자리: 받침 여섯과 쇠창살 덮은 배수로, 끊긴 관 끝들."""
    p, g = Piece(), random.Random(48)
    for i in range(3):
        for j in range(2):
            x, y, h = -2.8 + i * 2.8, -1.5 + j * 3.0, (.5, .34, .62, .4, .55, .3)[i + 3 * j]
            p.box((x, y, h / 2), (1.9, 1.5, h), CAST, (0, 0, .03 * (i - j)), 0), p.box((x, y, h + .03), (1.5, 1.1, .06), DEAD, (0, 0, .03 * (i - j)), 0)
            for sx in (-1, 1):
                p.tube([(x + sx * .6, y, h + .05), (x + sx * .6, y, h + .2)], .06, BRASS, n=6)
            if (i + j) % 2 == 0:
                p.tube([(x, y + .2, h), (x, y + .2, h + .4), (x + .1, y - .15, h + .5)], .13, CAST, n=7), p.tube([(x + .1, y - .13, h + .5), (x + .12, y - .2, h + .5)], .18, BRASS, n=8)
    p.box((0, 0, .03), (8.4, .9, .05), DARK, (0, 0, 0), 0)
    for k in range(22):
        if k not in (8, 9, 10):
            p.box((-4.1 + k * .39, 0, .08), (.07, .96, .06), IRON, (0, 0, 0), 0)
    for y in (-.5, .5):
        p.box((0, y, .1), (8.5, .1, .12), CAST, (0, 0, 0), 0)
    p.box((.3, .95, .25), (1.2, .96, .06), IRON, (.35, .1, .2), 0)
    p.tube([(-4.6, 2.2, .2), (-1.0, 2.55, .2), (1.6, 2.5, .2)], .15, BRASS, n=7), p.tube([(4.4, -2.7, .22), (.6, -2.65, .2)], .17, CAST, n=7)
    p.save("se_m_lot_b")


ALL = [v for k, v in list(globals().items()) if k.startswith("se_")]
if __name__ == "__main__":
    want = sys.argv[1:]
    for f in ALL:
        if not want or f.__name__ in want:
            f()
