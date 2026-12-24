"""외성 보루의 구역마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」, 시트 06 구역_차림 「제 물건 없음」 24곳).

아래는 징발군이 쓰는 것, 위는 하루 스무 번 교대하는 수비대가 쓰던 것, 담 속은 나팔을 부는 기계다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_bulwark.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import ring  # noqa: E402
from field_kit import CLOTH, IRON, PALE, Piece, REED, ROPE, SOIL, STRAW, Vector, WOOD, blades, heap, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402

TAU = math.tau
KEEP, ALLOY, PLATE, RUST, DARK, GROOVE = "abbey_stone", "alloy_worn", "alloy_plate", "scrap_rust", "den_dark", "menhir_groove"


def wheel(p, c, r, axis="x", mat=WOOD, spokes=8, th=.07):
    """살 달린 바퀴. axis = 굴대 쪽."""
    ring(p, c, r, th, mat, 20, axis), ring(p, c, r * .2, th * 1.3, IRON, 10, axis)
    for k in range(spokes):
        a = TAU * k / spokes
        u = {"x": (0, math.cos(a), math.sin(a)), "y": (math.cos(a), 0, math.sin(a)), "z": (math.cos(a), math.sin(a), 0)}[axis]
        p.tube([Vector(c) + Vector(u) * r * .15, Vector(c) + Vector(u) * r], th * .6, mat, n=5)


def coil(p, c, r0, r1, turns, th, mat, axis="y", n=18):
    """말린 태엽."""
    k = int(turns * n)
    pts = []
    for i in range(k + 1):
        a, r = TAU * i / n, r0 + (r1 - r0) * i / k
        x, y = math.cos(a) * r, math.sin(a) * r
        pts.append(Vector(c) + Vector((x, 0, y) if axis == "y" else (x, y, 0)))
    p.tube(pts, th, mat, n=4)


def helmet(p, c, s=1.0, mat=ALLOY, yaw=0.0):
    x, y, z = c
    p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * math.cos(v * 1.5) * .15 * s, y + math.sin(u * TAU) * math.cos(v * 1.5) * .18 * s, z + math.sin(v * 1.5) * .2 * s)), 10, 5, mat)
    ring(p, (x, y, z), .165 * s, .022 * s, IRON, 12, "z")
    p.box((x + math.sin(yaw) * .17 * s, y - math.cos(yaw) * .17 * s, z - .05 * s), (.05 * s, .03, .16 * s), IRON, (0, 0, yaw), .01)


def cloak(p, top, w, h, seed, mat=CLOTH):
    """걸어 둔 겉옷."""
    x, y, z = top
    g = random.Random(seed)
    o = g.uniform(0, 9)
    p.sheet(lambda u, v: Vector((x + (u - .5) * w * (.55 + .55 * v), y - .05 - .09 * math.sin(u * 13 + o) * v - .05 * v, z - v * h * (1 + .05 * math.sin(u * 9 + o)))), 14, 6, mat)


def crate_box(p, c, s, mat=WOOD, yaw=0.0):
    x, y, z = c
    p.box((x, y, z + s[2] / 2), s, mat, (0, 0, yaw), .03)
    for k in (-1, 1):
        p.box((x + math.cos(yaw) * k * s[0] * .36, y + math.sin(yaw) * k * s[0] * .36, z + s[2] / 2), (.07, s[1] + .04, s[2] + .04), IRON, (0, 0, yaw), .01)


# ================================================================ 아래: 징발군이 차지한 마당
def ob_causeway():
    """무너진 둑길: 꺼진 두 판 사이를 널로 이어 수레를 넘기던 자리. 널 위에 바퀴 자국이 파였다."""
    p = Piece()
    stone(p, (-1.9, 0, .12), (2.3, 2.6, .55), 1, 3, .06, KEEP, (0, 9)), stone(p, (2.0, .1, .02), (2.2, 2.5, .5), 2, -4, .06, KEEP, (3, -12))
    for k in range(6):
        p.box((-.0 + (k % 2) * .08, -1.0 + k * .38, .44 + .02 * (k % 3)), (2.9, .3, .08), WOOD, (0, .06, .03 * (-1) ** k), .015)
    for y in (-.55, .55):
        p.box((0, y, .5), (2.7, .12, .03), DARK, (0, .06, 0), 0)
    for x, y in ((-2.7, -1.3), (-2.7, 1.3), (2.8, 1.3)):
        pole(p, (x, y, 0), (x + .1, y, 1.3), .08, seed=int(x * 3)), p.box((x + .1, y, 1.2), (.24, .24, .12), PALE, (0, 0, .2), .02)
    p.tube([(-2.6, -1.3, 1.0), (-2.65, 0, .7), (-2.6, 1.3, 1.0)], .03, ROPE, n=5)
    p.save("ob_causeway")


def ob_ram():
    """아랫문 앞: 문을 부순 쇠망치. 통나무 머리에 고대 판을 접어 씌웠고, 바퀴 하나가 주저앉았다."""
    p = Piece()
    for x in (-.85, .85):
        for y in (-1.3, 1.3):
            if (x, y) != (.85, -1.3):
                wheel(p, (x, y, .5), .5)
    wheel(p, (1.45, -1.55, .08), .5, "z")
    for x in (-.62, .62):
        p.box((x, 0, .62), (.18, 3.3, .18), WOOD, (.05, 0, 0), .02)
        for y in (-1.1, 1.1):
            pole(p, (x, y, .6), (x * .25, y, 2.5), .075, seed=int(y * 5 + x))
    p.tube([(0, -1.35, 2.42), (0, 1.35, 2.5)], .08, WOOD, n=7)
    p.tube([(0, 1.9, 1.35), (0, -1.6, 1.25)], .26, "bark_dry", n=10), p.tube([(0, -1.5, 1.25), (0, -2.0, 1.24), (0, -2.35, 1.22)], .34, ALLOY, n=8, taper=.62)
    for y in (-1.45, -1.0):
        ring(p, (0, y, 1.27), .33, .04, IRON, 14)
    for y in (-.9, 1.0):
        chain(p, (0, y, 2.4), (0, y, 1.6), .08, .022)
    p.save("ob_ram")


def ob_gatewheel():
    """무너진 아랫문: 문을 끌어 올리던 물레. 사슬이 끊기며 큰 바퀴가 틀째로 기울었다."""
    p = Piece()
    for x in (-1.0, 1.0):
        p.box((x, 0, .9), (.42, .8, 1.9), KEEP, (0, .05 * x, 0), .06)
    p.tube([(-1.3, 0, 1.55), (1.3, 0, 1.72)], .13, IRON, n=9)
    wheel(p, (0, 0, 1.62), 1.25, "x", ALLOY, 8, .09), wheel(p, (1.55, 0, 1.75), .7, "x", WOOD, 6, .06)
    for k in range(5):
        a = TAU * k / 5
        p.tube([(1.55, math.cos(a) * .66, 1.75 + math.sin(a) * .66), (1.95, math.cos(a) * .66, 1.75 + math.sin(a) * .66)], .04, WOOD, n=5)
    for i in range(4):
        ring(p, (-.55 + i * .16, 0, 1.6), .24, .06, RUST, 12, "x")
    chain(p, (-.5, -.3, 1.5), (-.8, -1.2, .1), .15, .045), chain(p, (-.8, -1.2, .08), (-2.0, -1.5, .08), .15, .045)
    p.save("ob_gatewheel")


def ob_boots():
    """서쪽 계단 병영: 돌아오지 않은 이들의 장화 여덟 켤레를 벽 밑에 줄 세우고 이름 패를 걸었다."""
    p, g = Piece(), random.Random(4)
    p.box((0, .3, .16), (3.6, .6, .1), WOOD, (0, 0, 0), .02)
    for x in (-1.6, 0, 1.6):
        p.box((x, .3, .06), (.12, .5, .12), WOOD, (0, 0, 0), .01), pole(p, (x, .55, 0), (x, .55, 1.6), .055, seed=int(x + 5))
    p.box((0, .52, 1.45), (3.6, .06, .2), WOOD, (0, 0, .01), .01)
    for i in range(8):
        x = -1.54 + i * .44
        for s in (-1, 1):
            if i == 5 and s > 0:
                continue
            q, t = x + s * .085, g.uniform(-.12, .12)
            p.tube([(q, .34, .22), (q, .35, .42), (q + t * .4, .35 + t * .3, .62)], .072, "tent_dirt", n=8, taper=1.16), p.box((q, .22, .26), (.13, .3, .11), "tent_dirt", (0, 0, t), .035)
        p.box((x, .46, 1.28 + g.uniform(-.03, .03)), (.2, .02, .26), PALE if i % 3 else "char_stalk", (0, g.uniform(-.1, .1), 0), .01)
    p.save("ob_boots")


def ob_tank():
    """깨진 저수통: 두 길 높이 나무통이 터져 앞이 벌어지고, 쇠테가 풀려 바닥에 누웠다."""
    p = Piece()
    n = 22
    for k in range(n):
        a = TAU * k / n - math.pi / 2
        d = min(k, n - k)
        r, lean = 1.45, max(0, 3 - d) * .26
        c, s = math.cos(a), math.sin(a)
        p.box((c * (r + lean * .6), s * (r + lean * .6), 1.3 - lean * .5), (.12, .4, 2.6), WOOD, (0, lean, a), .02) if lean < .7 else p.box((c * 2.3, s * 2.3, .08 + .06 * k), (.4, 2.4, .1), WOOD, (0, 0, .2 + k * .3), .02)
    for z in (.5, 2.2):
        ring(p, (0, 0, z), 1.55, .05, RUST, 24, "z", .74, -math.pi / 2 + TAU * .13)
    ring(p, (1.2, -2.0, .06), .9, .045, RUST, 18, "z", .8), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * 1.36 * v, math.sin(u * TAU) * 1.36 * v, .22)), 18, 2, "kp_pool")
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * v * (1.5 + .3 * math.sin(u * 17)), -2.0 + math.sin(u * TAU) * v * .9, .025)), 18, 2, "kp_pool")
    p.save("ob_tank")


def ob_mannequins():
    """무기고: 갑옷 걸이 셋. 가운데 것만 비었고 양옆은 이 빠진 가슴판과 투구를 걸었다."""
    p = Piece()
    for i, x in enumerate((-1.3, 0, 1.3)):
        pole(p, (x, 0, 0), (x, 0, 1.75), .06, seed=i), p.box((x, 0, .05), (.8, .14, .1), WOOD, (0, 0, .4), .02), p.box((x, 0, .05), (.8, .14, .1), WOOD, (0, 0, -.9), .02), p.box((x, 0, 1.42), (.8, .09, .09), WOOD, (0, 0, 0), .02)
        if i != 1:
            p.sheet(lambda u, v, x=x: Vector((x + math.cos(u * TAU) * (.34 - .1 * abs(v - .3)), math.sin(u * TAU) * .2, .82 + v * .62)), 14, 5, ALLOY if i else RUST), helmet(p, (x, 0, 1.74), 1.15, ALLOY if i else RUST)
            for s in (-1, 1):
                p.sheet(lambda u, v, x=x, s=s: Vector((x + s * (.34 + math.cos(u * math.pi) * .1), math.cos(v * math.pi) * .17, 1.4 + math.sin(u * math.pi) * .1 - .05)), 6, 4, IRON)
    p.box((0, -.25, .3), (.5, .4, .1), IRON, (.1, 0, .3), .03)
    for k in range(6):
        p.tube([(2.15 + k * .07, -.1 + (k % 2) * .12, 0), (2.2 + k * .06, .3, 2.5 + k * .05)], .022, WOOD, n=5), p.tube([(2.2 + k * .06, .3, 2.5 + k * .05), (2.2 + k * .06, .32, 2.8 + k * .05)], .035, IRON, n=4, taper=.1)
    p.save("ob_mannequins")


def ob_scale():
    """고철 야적장: 고철을 달아 셈하던 큰 저울. 한쪽 접시에 문짝 조각과 투구가 쌓였다."""
    p = Piece()
    for s in (-1, 1):
        pole(p, (s * .5, .5 * s, 0), (0, 0, 2.7), .09, seed=s + 2), pole(p, (-s * .5, .5 * s, 0), (0, 0, 2.7), .09, seed=s + 5)
    p.tube([(-1.7, 0, 2.25), (0, 0, 2.62), (1.7, 0, 3.0)], .085, IRON, n=7)
    for x, z, h in ((-1.65, 2.25, .55), (1.65, 3.0, 1.55)):
        for a in range(3):
            q = TAU * a / 3
            p.tube([(x, 0, z), (x + math.cos(q) * .7, math.sin(q) * .7, h)], .022, ROPE, n=4)
        p.sheet(lambda u, v, x=x, h=h: Vector((x + math.cos(u * TAU) * .78 * v, math.sin(u * TAU) * .78 * v, h - .16 * (1 - v * v))), 16, 4, RUST)
    g = random.Random(8)
    for i in range(9):
        p.box((-1.65 + g.uniform(-.45, .45), g.uniform(-.4, .4), .6 + i * .06), (g.uniform(.3, .8), g.uniform(.2, .5), .05), (ALLOY, RUST, IRON)[i % 3], (g.uniform(-.5, .5), g.uniform(-.5, .5), g.uniform(0, 3)), .01)
    helmet(p, (-1.5, -.3, 1.05)), stone(p, (1.65, 0, 1.75), (.5, .5, .42), 5)
    p.save("ob_scale")


def ob_beans():
    """담 뒤 채마밭: 넝쿨 올리던 장대 셋씩 묶은 줄과 마른 콩 넝쿨, 물 주던 통."""
    p, g = Piece(), random.Random(9)
    for i in range(3):
        x = -1.6 + i * 1.5
        heap(p, (x, 0, 0), .75, .65, .16, SOIL, i, nu=12, nv=4)
        for a in range(4):
            q = TAU * a / 4 + .5
            b = (x + math.cos(q) * .5, math.sin(q) * .5, 0)
            pole(p, b, (x - math.cos(q) * .08, -math.sin(q) * .08, 2.2), .032, seed=a + i * 4, cut=False)
            if (a + i) % 4:
                p.tube([(b[0] + (x - b[0]) * t + math.cos(t * 26) * .1, b[1] * (1 - t) + math.sin(t * 26) * .1, 2.0 * t) for t in (k / 16 for k in range(15))], .018, "herb_dry", n=4)
                for k in range(7):
                    t = .15 + k * .11
                    p.box((b[0] + (x - b[0]) * t + g.uniform(-.1, .1), b[1] * (1 - t) + g.uniform(-.1, .1), 2.0 * t), (.13, .03, .2), "leaf_dull", (g.uniform(-.8, .8), g.uniform(-.8, .8), g.uniform(0, 6)), .005)
        ring(p, (x, 0, 2.02), .11, .025, ROPE, 9, "z")
    p.tube([(2.5, .1, 0), (2.5, .1, .7)], .34, WOOD, n=14), ring(p, (2.5, .1, .5), .35, .025, IRON, 14, "z"), p.sheet(lambda u, v: Vector((2.5 + math.cos(u * TAU) * .3 * v, .1 + math.sin(u * TAU) * .3 * v, .71)), 12, 2, "kp_pool")
    p.tube([(2.55, -.4, .05), (2.9, -.7, .9)], .025, WOOD, n=5), p.tube([(2.9, -.7, .9), (3.0, -.78, 1.05)], .1, RUST, n=8, taper=1.4)
    p.save("ob_beans")


# ================================================================ 위: 교대가 끝나지 않는 담 위
def ob_weights():
    """서쪽 계단탑: 승강 줄에 매달린 돌 추 넷. 줄이 하나 끊겨 추가 바닥에 박혔다."""
    p = Piece()
    for x in (-1.3, 1.3):
        p.box((x, 0, 1.75), (.24, .3, 3.5), WOOD, (0, 0, 0), .03), p.box((x, 0, .1), (.6, 1.3, .2), KEEP, (0, 0, 0), .04)
    p.box((0, 0, 3.5), (3.1, .34, .3), WOOD, (0, 0, 0), .03)
    for i, (x, z) in enumerate(((-.85, 1.9), (-.28, 1.2), (.3, 2.2))):
        wheel(p, (x, 0, 3.2), .18, "x", IRON, 4, .035), p.tube([(x, 0, 3.05), (x, 0, z + .4)], .026, ROPE, n=5)
        p.tube([(x, 0, z - .35), (x, 0, z + .35)], .22, KEEP, n=8, taper=.8), ring(p, (x, 0, z + .4), .07, .02, IRON, 8)
        for k in range(i + 1):
            p.box((x, -.215, z - .15 + k * .12), (.2, .03, .04), GROOVE, (0, 0, 0), 0)
    wheel(p, (.85, 0, 3.2), .18, "x", IRON, 4, .035), p.tube([(.85, 0, 3.05), (.88, -.02, 2.7), (.84, 0, 2.5)], .026, ROPE, n=5, taper=.4)
    p.tube([(.75, -.7, -.1), (.95, -.8, .5)], .22, KEEP, n=8, taper=.8)
    for k in range(5):
        stone(p, (.8 + math.cos(k * 1.3) * .5, -.75 + math.sin(k * 1.3) * .4, .05), (.35, .2, .14), 20 + k, k * 70, mat=KEEP)
    p.save("ob_weights")


def ob_turret():
    """무너진 망루: 통째로 넘어져 옆으로 누운 망루 머리. 창틀과 감시 자리가 하늘을 본다."""
    p = Piece()
    n = 12
    for r, y0, y1 in ((1.45, -1.3, .3), (1.25, .3, 1.8)):
        for k in range(n):
            a = TAU * k / n
            if y0 < 0 and k in (3, 4):
                continue
            c = Vector((math.cos(a) * r, (y0 + y1) / 2, 1.05 + math.sin(a) * r))
            if c.z > -.15:
                p.box(c, (r * TAU / n * 1.02, y1 - y0, .3), KEEP, (0, -a + math.pi / 2, 0), .04)
    ring(p, (0, -1.32, 1.05), 1.5, .14, ALLOY, 24), ring(p, (0, .3, 1.05), 1.42, .1, ALLOY, 24)
    for k in range(7):
        a = TAU * k / 7 + .2
        if math.sin(a) > -.6:
            p.box((math.cos(a) * 1.42, -1.75, 1.05 + math.sin(a) * 1.42), (.55, .7, .32), KEEP, (0, -a + math.pi / 2, 0), .05)
    for i in range(7):
        stone(p, (-2.0 + i * .7, -2.2 + (i % 3) * .3, .1), (.6, .45, .4), 40 + i, i * 50, mat=KEEP)
    p.tube([(.4, -1.0, .7), (.6, 1.2, 1.0)], .06, WOOD, n=6)
    p.save("ob_turret")


def ob_dropper():
    """성문 위 다리: 문 앞에 돌을 떨구던 기울임 틀. 돌 셋이 아직 실려 있고 잡이 줄이 매여 있다."""
    p = Piece()
    for x in (-1.1, 1.1):
        pole(p, (x, .7, 0), (x, 0, 1.45), .09, seed=2), pole(p, (x, -.7, 0), (x, 0, 1.45), .09, seed=3), p.box((x, 0, .25), (.12, 1.4, .12), WOOD, (0, 0, 0), .02)
    p.tube([(-1.35, 0, 1.4), (1.35, 0, 1.4)], .075, IRON, n=8)
    for k in range(6):
        p.box((-1.0 + k * .4, .1, 1.58), (.36, 2.3, .09), WOOD, (.3, 0, 0), .015)
    for x in (-1.2, 1.2):
        p.box((x, .1, 1.76), (.09, 2.3, .4), WOOD, (.3, 0, 0), .015)
    p.box((0, 1.22, 2.05), (2.4, .09, .5), WOOD, (.3, 0, 0), .015)
    for i, x in enumerate((-.7, .05, .75)):
        stone(p, (x, .35 + .15 * (i % 2), 2.0), (.68, .7, .62), 50 + i, i * 40, mat=KEEP)
    p.tube([(0, 1.2, 2.2), (.1, 1.6, 1.2), (.2, 1.7, .1), (.7, 1.5, .05), (.9, 1.8, .05)], .035, ROPE, n=5)
    p.save("ob_dropper")


def ob_ballista():
    """동쪽 담 위: 담에 박힌 고대 쇠뇌. 활 팔 하나가 부러졌고 살 홈에 굵은 살이 걸린 채 굳었다."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, .5)], .7, KEEP, n=10, taper=.86), p.tube([(0, 0, .5), (0, 0, 1.05)], .3, IRON, n=10)
    p.box((0, 0, 1.25), (.42, 3.3, .26), ALLOY, (-.12, 0, 0), .05), p.box((0, 0, 1.4), (.14, 3.2, .05), DARK, (-.12, 0, 0), 0)
    for s in (-1, 1):
        q = [(s * .15, -1.2, 1.42), (s * .8, -1.05, 1.5), (s * 1.5, -.55, 1.5)] + ([(s * 2.0, .15, 1.45)] if s < 0 else [])
        p.tube(q, .12, ALLOY, n=6, taper=.55)
    p.box((1.75, -1.3, .1), (.75, .16, .12), ALLOY, (0, .1, .7), .03)
    p.tube([(-1.98, .12, 1.45), (0, .75, 1.32), (.7, 1.1, .7), (.9, 1.3, .1)], .022, ROPE, n=4)
    p.tube([(0, 1.0, 1.4), (0, -2.0, 1.76)], .05, WOOD, n=6), p.tube([(0, -1.95, 1.76), (0, -2.5, 1.82)], .11, IRON, n=4, taper=.05)
    wheel(p, (.45, 1.35, 1.05), .4, "x", IRON, 6, .035)
    for k in range(4):
        p.tube([(-1.3 + k * .13, .9, .06 + .1 * (k == 3)), (-1.6 + k * .13, 2.4, .06 + .1 * (k == 3))], .045, WOOD, n=5)
    p.save("ob_ballista")


def ob_wallmodel():
    """명령을 쥔 방: 담을 본뜬 모형을 올린 상. 초소마다 꽂은 말이 하나씩 넘어져 있다."""
    p, g = Piece(), random.Random(14)
    p.box((0, 0, .82), (3.0, 1.7, .12), WOOD, (0, 0, 0), .02)
    for x in (-1.3, 1.3):
        for y in (-.65, .65):
            p.box((x, y, .4), (.15, .15, .8), WOOD, (0, 0, 0), .02)
    pts = [(-1.25, .3), (-.8, .5), (-.2, .55), (.35, .4), (.8, .5), (1.25, .2)]
    for a, b in zip(pts, pts[1:]):
        c, d = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), math.dist(a, b)
        p.box((*c, 1.0), (d + .05, .13, .24), KEEP, (0, 0, math.atan2(b[1] - a[1], b[0] - a[0])), .01)
    for i, (x, y) in enumerate(pts):
        p.box((x, y, 1.05), (.22, .22, .36), KEEP, (0, 0, .2), .01), p.box((x, y, 1.26), (.27, .27, .05), ALLOY, (0, 0, .2), .01)
    for i in range(12):
        x, y = -1.2 + (i % 6) * .46 + g.uniform(-.06, .06), -.5 + (i // 6) * .4
        p.tube([(x, y, .89), (x, y, 1.1)] if i % 3 else [(x, y, .92), (x + .2, y + .06, .92)], .04, ALLOY if i % 2 else RUST, n=6, taper=.5)
    p.sheet(lambda u, v: Vector((1.0 + u * .7, -.8 + v * .5, .9 + .02 * math.sin(u * 8) - max(0, .25 - v) * 1.2)), 8, 6, PALE)
    p.save("ob_wallmodel")


def ob_dial():
    """위 마당: 하루 스무 번의 교대를 세던 바닥 시계. 말뚝 스무 개에 끼운 고리가 아직 열아홉째에 걸려 있다."""
    p = Piece()
    p.tube([(0, 0, -.1), (0, 0, .2)], 1.75, KEEP, n=30, taper=.97), ring(p, (0, 0, .2), 1.35, .035, GROOVE, 30, "z")
    for k in range(20):
        a = TAU * k / 20 + math.pi / 2
        x, y = math.cos(a) * 1.52, math.sin(a) * 1.52
        p.tube([(x, y, .18), (x, y, .62)], .05, ALLOY, n=6, taper=.8), p.box((math.cos(a) * 1.12, math.sin(a) * 1.12, .205), (.2, .03, .02), GROOVE, (0, 0, a), 0)
        if k == 18:
            ring(p, (x, y, .4), .14, .04, "crown_plate", 12, "z")
    p.tube([(0, 0, .2), (0, 0, .55)], .22, ALLOY, n=10, taper=.7), p.box((.0, .5, .5), (.14, 1.35, .07), ALLOY, (0, 0, .3), .02)
    p.tube([(0, 0, .5), (0, .1, 2.3)], .07, ALLOY, n=6, taper=.6), ring(p, (0, .1, 2.45), .24, .045, ALLOY, 14)
    p.save("ob_dial")


def ob_cloakrow():
    """교대조 막사: 나갈 차례대로 걸어 둔 겉옷과 투구 열. 첫 칸 하나만 비어 있다."""
    p = Piece()
    for x in (-1.9, 1.9):
        p.box((x, 0, 1.05), (.14, .16, 2.1), WOOD, (0, 0, 0), .02), p.box((x, 0, .06), (.16, .9, .12), WOOD, (0, 0, 0), .02)
    p.box((0, 0, 1.75), (3.9, .1, .14), WOOD, (0, 0, 0), .02), p.box((0, .02, 2.1), (3.9, .34, .06), WOOD, (0, 0, 0), .01)
    for i in range(7):
        x = -1.55 + i * .52
        p.tube([(x, -.02, 1.76), (x, -.16, 1.8)], .025, IRON, n=5)
        if i:
            cloak(p, (x, -.1, 1.74), .46, 1.35, i, "banner_cloth"), helmet(p, (x, -.02, 2.15), .95)
    p.save("ob_cloakrow")


def ob_chandelier():
    """지붕 꺼진 큰 홀: 떨어져 한쪽이 찌그러진 큰 고리 등. 등잔 열둘 가운데 여섯이 깨졌다."""
    p = Piece()
    T = lambda a, r=1.7: Vector((math.cos(a) * r, math.sin(a) * r * .94, .42 + math.sin(a + .6) * .34 + (.0 if math.cos(a) < .7 else -.05)))
    p.tube([T(TAU * k / 28) for k in range(29)], .1, ALLOY, n=6), p.tube([T(TAU * k / 20, .8) for k in range(21)], .07, ALLOY, n=6)
    for k in range(6):
        a = TAU * k / 6
        p.tube([T(a, .8), T(a, 1.7)], .055, ALLOY, n=5)
    for k in range(12):
        c = T(TAU * k / 12 + .13)
        p.tube([c, c + Vector((0, 0, .12))], .17, IRON, n=9, taper=1.2)
        if k % 2:
            p.tube([c + Vector((0, 0, .12)), c + Vector((.02, 0, .46))], .11, "levy_dead_glass", n=7, taper=.7)
    for k in range(3):
        a = TAU * k / 3 + .4
        chain(p, T(a, .8), Vector((.35, .5, 1.0 if k else .1)), .1, .03)
    chain(p, (.35, .5, 1.0), (1.5, 1.5, .08), .1, .03), chain(p, (1.5, 1.5, .08), (2.5, 1.2, .08), .1, .03)
    for i in range(6):
        stone(p, (-1.8 + i * .7, 1.7 - (i % 2) * .4, .05), (.5, .35, .3), 60 + i, i * 60, mat=KEEP)
    p.save("ob_chandelier")


def ob_newel():
    """금 간 옥탑 계단: 부러져 선 돌림 계단 한 토막. 기둥에서 디딤돌 일곱이 부챗살로 나오다 끊긴다."""
    p = Piece()
    p.tube([(0, 0, -.1), (0, 0, 1.6), (.08, .04, 2.6)], .3, KEEP, n=10, taper=.96)
    for k in range(8):
        a = -2.4 + k * .46
        z = .16 + k * .29
        L = 1.6 if k < 6 else .8
        p.box((math.cos(a) * (L / 2 + .2), math.sin(a) * (L / 2 + .2), z), (L, .62, .2), KEEP, (0, .03 * (k % 2), a), .04)
    for i in range(5):
        stone(p, (math.cos(1.6 + i * .5) * 1.5, math.sin(1.6 + i * .5) * 1.4, .08), (.8, .5, .22), 70 + i, i * 45, mat=KEEP, tilt=(8, 5))
    p.save("ob_newel")


def ob_lastpost():
    """옥탑: 마지막 보초의 자리. 돌 걸상에 겉옷을 접어 두고 창을 세웠으며, 등받이 돌에 센 날이 빼곡하다."""
    p, g = Piece(), random.Random(17)
    stone(p, (0, 0, .22), (1.0, .7, .46), 80, 0, .05, KEEP), stone(p, (0, .55, .9), (1.7, .35, 2.0), 81, 0, .05, KEEP)
    for r in range(6):
        for k in range(12):
            p.box((-.62 + k * .112 + (k // 4) * .02, .36, .75 + r * .2), (.022, .03, .14), GROOVE, (0, g.uniform(-.12, .12), 0), 0)
    p.box((0, -.04, .52), (.72, .5, .14), "banner_cloth", (0, 0, .06), .05), helmet(p, (.05, -.05, .6), 1.1)
    p.tube([(.95, .15, 0), (1.05, .45, 2.9)], .03, WOOD, n=6), p.tube([(1.05, .45, 2.9), (1.06, .48, 3.3)], .055, IRON, n=4, taper=.05)
    p.box((-1.15, .1, .2), (.42, .42, .4), WOOD, (0, 0, .3), .03), p.tube([(-1.15, .1, .4), (-1.15, .1, .62)], .1, "levy_dead_glass", n=8)
    p.save("ob_lastpost")


# ================================================================ 담 속: 나팔을 부는 기계
def ob_hatch():
    """담 속 어귀: 뜯어 열어 둔 손질 문. 두꺼운 둥근 뚜껑이 경첩에 매달려 있고 손질 연장이 걸렸다."""
    p = Piece()
    p.box((0, .3, 1.4), (3.0, .5, 2.9), "abbey_alloy", (0, 0, 0), .08), ring(p, (-.3, .02, 1.4), .98, .12, ALLOY, 24), p.sheet(lambda u, v: Vector((-.3 + math.cos(u * TAU) * .95 * v, .04, 1.4 + math.sin(u * TAU) * .95 * v)), 24, 2, DARK)
    p.tube([(.92, -.95, 1.4), (1.12, -.9, 1.4)], .98, ALLOY, n=20), ring(p, (1.2, -.88, 1.4), .6, .05, IRON, 18, "x"), p.box((.95, -.05, 1.4), (.3, .5, .3), IRON, (0, 0, .4), .03)
    for k in range(8):
        a = TAU * k / 8
        p.tube([(-.3 + math.cos(a) * 1.16, .06, 1.4 + math.sin(a) * 1.16), (-.3 + math.cos(a) * 1.16, -.04, 1.4 + math.sin(a) * 1.16)], .06, IRON, n=6)
    for i in range(3):
        p.tube([(-1.75 - i * .1, -.2 + i * .1, 0), (-1.6 - i * .12, .02, 1.3 + i * .15)], .03, IRON, n=5), ring(p, (-1.6 - i * .12, .0, 1.4 + i * .15), .1, .03, IRON, 9)
    p.save("ob_hatch")


def ob_manifold():
    """고리 통로: 나팔 관이 갈라지는 자리. 굵은 관 하나가 다섯으로 나뉘고 관마다 여닫는 손바퀴가 붙었다."""
    p = Piece()
    p.tube([(-2.2, .3, 1.0), (2.2, .3, 1.0)], .42, "abbey_alloy", n=14)
    for x in (-2.2, -1.1, 1.1, 2.2):
        ring(p, (x, .3, 1.0), .46, .07, IRON, 16, "x")
    for x in (-1.6, 1.6):
        p.box((x, .3, .3), (.35, .9, .6), KEEP, (0, 0, 0), .05)
    for i in range(5):
        x = -1.6 + i * .8
        h = 2.3 + .25 * (i % 2)
        p.tube([(x, .3, 1.3), (x, .3, 1.9), (x, .3 + .05 * i, h)], .15, "abbey_alloy", n=9), ring(p, (x, .3, 1.75), .19, .04, IRON, 12, "z")
        if i != 3:
            p.tube([(x, .1, 1.75), (x, -.22, 1.75)], .035, IRON, n=5), wheel(p, (x, -.22, 1.75), .24, "y", RUST, 5, .03)
        p.tube([(x, .3 + .05 * i, h), (x, .1 + .05 * i, h + .22), (x, -.15 + .05 * i, h + .25)], .15, "abbey_alloy", n=9, taper=1.7)
    wheel(p, (.8, -.75, .05), .24, "z", RUST, 5, .03)
    p.save("ob_manifold")


def ob_spoil():
    """파먹은 굴: 담 속을 파낸 돌을 담아 나르던 바구니 줄과 도르래, 이빨 자국 난 담돌."""
    p, g = Piece(), random.Random(20)
    for i in range(4):
        x, y = -1.7 + i * .95, -.5 + (i % 2) * .35
        p.tube([(x, y, 0), (x, y, .25), (x, y, .52)], .32, "tent_rope", n=12, taper=1.12)
        for k in range(3):
            ring(p, (x, y, .12 + k * .18), .34 + k * .014, .025, WOOD, 14, "z")
        for k in range(5):
            stone(p, (x + g.uniform(-.2, .2), y + g.uniform(-.2, .2), .5 + g.uniform(0, .14)), (.28, .24, .2), 90 + i * 5 + k, k * 70, mat=KEEP)
    for s in (-1, 1):
        pole(p, (s * .9, .9, 0), (0, .8, 2.7), .075, seed=s + 3)
    pole(p, (0, 1.7, 0), (0, .8, 2.7), .075, seed=9), wheel(p, (0, .7, 2.35), .22, "x", IRON, 4, .04)
    p.tube([(0, .48, 2.35), (0, .3, 1.3)], .025, ROPE, n=4), p.tube([(0, .92, 2.35), (.6, 1.2, 1.0), (.9, 1.0, .05)], .025, ROPE, n=4), p.tube([(0, .3, .95), (0, .3, 1.3)], .26, "tent_rope", n=10, taper=1.1)
    stone(p, (2.1, .7, .6), (1.1, .9, 1.3), 99, 15, .06, KEEP)
    for k in range(4):
        p.tube([(1.75 + k * .18, .2, 1.1), (1.8 + k * .18, .22, .5)], .035, DARK, n=4)
    p.save("ob_spoil")


def ob_springbench():
    """태엽 고치던 방: 작업대에 물린 끊어진 태엽과 벌린 집게, 크기대로 건 태엽 다섯."""
    p = Piece()
    p.box((0, 0, .85), (2.7, .95, .14), WOOD, (0, 0, 0), .02)
    for x in (-1.2, 1.2):
        p.box((x, 0, .4), (.16, .8, .8), WOOD, (0, 0, 0), .02)
    coil(p, (-.6, -.1, 1.38), .08, .46, 4.5, .028, ALLOY), p.box((-.6, -.1, .96), (.3, .3, .12), IRON, (0, 0, 0), .02), p.tube([(-.16, -.1, 1.4), (.15, -.2, 1.2), (.45, -.35, .95)], .028, ALLOY, n=4)
    p.tube([(.55, .2, .95), (.95, -.1, .98), (1.15, -.35, .96)], .03, IRON, n=5), p.tube([(.6, -.15, .95), (.9, .05, .98), (1.2, .0, .96)], .03, IRON, n=5)
    p.box((0, .45, 1.95), (2.7, .08, .12), WOOD, (0, 0, 0), .01)
    for x in (-1.3, 1.3):
        p.box((x, .45, 1.4), (.1, .08, 1.2), WOOD, (0, 0, 0), .01)
    for i in range(5):
        coil(p, (-1.0 + i * .5, .36, 1.72 - i * .02), .03, .1 + i * .035, 3, .016, RUST if i % 2 else ALLOY, n=12)
    p.save("ob_springbench")


def ob_bellows():
    """첫 나팔의 방: 나팔에 바람을 넣던 큰 풀무. 주름 가죽이 찢어졌고, 굽은 나팔이 천장을 본다."""
    p = Piece()
    p.box((-.5, 0, .35), (2.2, 1.3, .16), WOOD, (0, 0, 0), .03), p.box((-.5, 0, 1.55), (2.2, 1.3, .16), WOOD, (0, -.18, 0), .03)
    for k in range(5):
        f = (k + .5) / 5
        z, b = .45 + f * 1.0, .14 * math.sin(f * math.pi) + .5
        for s in (-1, 1):
            p.box((-.5, s * (b + .06 * (k % 2)), z), (1.95, .06, .24), "hide", (.5 * (-1) ** k * s, -.18 * f, 0), .01)
        p.box((-1.5 + .02 * k, 0, z - .03 * k), (.06, 1.0 + .12 * (k % 2), .24), "hide", (0, .5 * (-1) ** k, 0), .01)
    p.tube([(-1.6, 0, 1.75), (-2.5, 0, 1.4), (-2.7, 0, 1.0)], .05, WOOD, n=6), chain(p, (-1.1, 0, 1.7), (-1.1, 0, 2.9), .08, .025)
    p.tube([(.55, 0, .45), (1.2, 0, .5), (1.6, 0, .9), (1.6, 0, 1.6), (1.4, -.1, 2.2)], .13, ALLOY, n=10, taper=1.35), p.tube([(1.4, -.1, 2.2), (1.2, -.3, 2.75), (1.05, -.5, 3.0)], .24, ALLOY, n=14, taper=2.4)
    ring(p, (1.6, 0, 1.2), .2, .04, IRON, 12, "z")
    p.save("ob_bellows")


def ob_mainspring():
    """태엽 방: 사람 키를 넘는 으뜸 태엽. 테 안에서 감긴 채 서 있고, 끝이 갈고리로 담에 물렸다."""
    p = Piece()
    ring(p, (0, 0, 1.75), 1.62, .16, "abbey_alloy", 34), coil(p, (0, 0, 1.75), .24, 1.42, 7, .075, ALLOY, n=22)
    p.tube([(0, -.45, 1.75), (0, .45, 1.75)], .2, IRON, n=10), p.box((0, -.5, 1.75), (.9, .1, .16), IRON, (0, .5, 0), .03)
    for s in (-1, 1):
        p.box((s * 1.2, .0, .25), (.6, 1.1, .5), KEEP, (0, 0, 0), .06), p.box((s * .55, .3, 1.75), (.16, .16, 3.3), IRON, (0, s * .32, 0), .03)
    p.tube([(1.42, 0, 1.75), (1.9, .05, 1.6), (2.2, .1, 1.2)], .07, ALLOY, n=5)
    for k in range(6):
        a = TAU * k / 6 + .3
        p.box((math.cos(a) * 1.62, -.17, 1.75 + math.sin(a) * 1.62), (.3, .08, .24), RUST, (0, -a, 0), .02)
    p.save("ob_mainspring")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("ob_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
