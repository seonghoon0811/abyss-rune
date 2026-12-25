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
from low_kit import ALLOY, BAND, BRASS, CAST, DARK, DEAD, DUST, GLASS, PLATE, RED, RUST, SALT, SHADE, SOOT, WALL, WHITE, chip  # noqa: E402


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


ALL = [v for k, v in list(globals().items()) if k.startswith("se_")]
if __name__ == "__main__":
    want = sys.argv[1:]
    for f in ALL:
        if not want or f.__name__ in want:
            f()
