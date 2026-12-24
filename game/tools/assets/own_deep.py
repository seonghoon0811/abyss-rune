"""묘역·광산·룬 공방의 빈 구역마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」, 시트 06 「제 물건 없음」 스물한 곳).

묘역은 장례를 치르던 차례, 광산은 멈춘 날 하던 일, 공방은 규정이 굴러가던 자리다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_deep.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, ring  # noqa: E402
from field_kit import IRON, PALE, Piece, ROPE, SOIL, Vector, WOOD, heap, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from own_abbey import CLAY, LINEN, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, GROOVE, RUST, wheel  # noqa: E402

TAU = math.tau
TOMB, ROCK, WORK, PLATE = "mono_stone", "under_rock", "rt_stone", "ancient_alloy"


def coffin(p, c, s, yaw=0.0, mat=WOOD, lid=0.0):
    """머리 쪽이 넓은 관. s = (너비, 길이, 높이), lid = 뚜껑이 옆으로 밀린 거리."""
    w, ln, h = s
    x, y, z = c
    co, si = math.cos(yaw), math.sin(yaw)
    def at(u, v, q):
        return (x + u * co - v * si, y + u * si + v * co, z + q)
    out = [(-.32, -.5), (.32, -.5), (.5, .22), (.34, .5), (-.34, .5), (-.5, .22)]
    for (q0, k0), (q1, k1) in (((0, .9), (h, 1.0)),):
        a = [p.bm.verts.new(at(u * w * k0, v * ln, q0)) for u, v in out]
        b = [p.bm.verts.new(at(u * w * k1, v * ln, q1)) for u, v in out]
        for i in range(6):
            p.bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i])).material_index = p._m(mat)
        p.bm.faces.new(b).material_index = p._m(DARK if lid else mat)
    for q0, q1, k in ((h, h + .07, 1.08), (h + .07, h + .13, .9)):
        a = [p.bm.verts.new(at(u * w * k + lid, v * ln * k + lid * .3, q0)) for u, v in out]
        b = [p.bm.verts.new(at(u * w * k * .97 + lid, v * ln * k * .98 + lid * .3, q1)) for u, v in out]
        for i in range(6):
            p.bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i])).material_index = p._m(mat)
        p.bm.faces.new(b).material_index = p._m(mat)
        p.bm.faces.new(a[::-1]).material_index = p._m(mat)


def shroud(p, c, ln, yaw=0.0, mat=LINEN):
    """천에 싼 사람."""
    x, y, z = c
    rows = ((0, .1, .09), (.08, .13, .16), (.2, .1, .11), (.32, .21, .19), (.55, .19, .17), (.8, .13, .13), (.94, .11, .17), (1, .04, .05))
    co, si = math.cos(yaw), math.sin(yaw)
    def f(u, v):
        t, w, h = rows[round(v * 7)]
        a, b = math.cos(u * TAU) * w, (.5 - t) * ln
        return Vector((x + a * co - b * si, y + a * si + b * co, z + h + math.sin(u * TAU) * h))
    p.sheet(f, 12, 7, mat)
    for t, r in ((.2, .125), (.48, .21), (.72, .17)):
        b = (.5 - t) * ln
        p.tube([(x + math.cos(k) * r * co - b * si, y + math.cos(k) * r * si + b * co, z + .16 + math.sin(k) * r * .92) for k in (TAU * i / 12 for i in range(13))], .018, ROPE, n=4)


# ================================================================ 묘역
def oc_bier():
    """무너진 들머리 계단: 관을 메고 내려오다 두고 간 들것. 멜대 하나가 부러져 관이 기울었다."""
    p = Piece()
    pole(p, (-.55, -1.7, .5), (-.5, 1.7, .5), .06, seed=1), pole(p, (.5, -.4, .12), (.52, 1.7, .5), .06, seed=2), pole(p, (.62, -1.75, .06), (.5, -.45, .22), .06, seed=3)
    for y in (-1.0, 0, 1.0):
        p.tube([(-.55, y, .5), (.52, y, .5 if y > 0 else .2)], .045, WOOD, n=6)
    for x, y in ((-.55, -1.1), (-.55, 1.1), (.5, 1.1)):
        p.box((x, y, .24), (.12, .12, .5), WOOD, (0, 0, 0), .02)
    coffin(p, (0, 0, .42), (.8, 1.95, .45), .06)
    for k in range(4):
        p.tube([(-.42, -.7 + k * .45, .95), (0, -.72 + k * .45, 1.03), (.44, -.7 + k * .45, .95)], .02, ROPE, n=4)
    p.box((1.05, -.2, .04), (.6, .9, .05), LINEN, (0, .05, .4), .02), stone(p, (1.3, .9, .2), (.7, .6, .5), 4, 30, mat=TOMB)
    p.save("oc_bier")


def oc_handbells():
    """종지기의 앞방: 장례 차례마다 흔들던 손종 틀. 큰 것부터 작은 것까지 일곱, 가운데 자리만 비었다."""
    p = Piece()
    for x in (-1.45, 1.45):
        p.box((x, 0, .95), (.16, .22, 1.9), WOOD, (0, 0, 0), .03), p.box((x, 0, .06), (.22, .9, .12), WOOD, (0, 0, 0), .02)
    p.box((0, 0, 1.78), (3.1, .14, .16), WOOD, (0, 0, 0), .02), p.box((0, 0, .5), (2.9, .08, .1), WOOD, (0, 0, 0), .01)
    for i in range(7):
        x, r = -1.2 + i * .4, .2 - i * .017
        p.tube([(x, 0, 1.72), (x, 0, 1.5)], .02, ROPE, n=4)
        if i == 3:
            continue
        prof = ((0, .2), (.15, .55), (.6, .7), (.88, .86), (1, 1.12))
        p.sheet(lambda u, v, x=x, r=r: Vector((x + math.cos(u * TAU) * r * prof[round(v * 4)][1], math.sin(u * TAU) * r * prof[round(v * 4)][1], 1.5 - prof[round(v * 4)][0] * r * 2.1)), 12, 4, BRASS), p.tube([(x, 0, 1.4), (x + .02, 0, 1.46 - r * 2.3)], .025, IRON, n=5)
    p.box((.9, -.5, .12), (.5, .34, .24), WOOD, (0, 0, .3), .03)
    p.save("oc_handbells")


def oc_rollers():
    """긴 관 복도: 관을 밀어 넣던 굴림대. 통나무 아홉 위에 돌관 하나가 중간에 멈춰 있다."""
    p = Piece()
    for s in (-1, 1):
        p.box((s * .82, 0, .1), (.16, 4.0, .2), WOOD, (0, 0, 0), .02)
    for k in range(9):
        p.tube([(-.95, -1.8 + k * .45, .27), (.95, -1.8 + k * .45, .27)], .12, "bark_dry", n=9)
    p.box((0, .35, .72), (.98, 2.1, .62), TOMB, (0, 0, .03), .05), p.box((0, .35, 1.09), (1.08, 2.2, .14), TOMB, (0, 0, .03), .04), p.box((0, .35, 1.18), (.62, 1.6, .06), TOMB, (0, 0, .03), .02)
    for s in (-1, 1):
        p.tube([(s * .5, 1.4, .6), (s * .9, 2.1, .25), (s * .7, 2.5, .04)], .035, ROPE, n=5)
    pole(p, (.95, -1.9, .1), (.3, -.85, .75), .055, seed=5)
    p.save("oc_rollers")


def oc_lootpit():
    """도굴꾼의 구멍: 바닥을 뚫고 내려간 구멍과 줄사다리, 챙기다 만 자루."""
    p = Piece()
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .85 * v * (1 + .12 * math.sin(u * 23)), math.sin(u * TAU) * .7 * v * (1 + .12 * math.sin(u * 23)), .035)), 24, 2, DARK)
    for k in range(10):
        a = TAU * k / 10
        stone(p, (math.cos(a) * 1.15, math.sin(a) * .98, .1), (.5, .36, .28), 20 + k, math.degrees(a) + 90, mat=TOMB, tilt=(0, 12))
    for s in (-1, 1):
        pole(p, (s * 1.4, .5, .1), (0, .1, 2.1), .06, seed=s + 5)
    pole(p, (.1, 1.6, .1), (0, .1, 2.1), .06, seed=8)
    for s in (-.18, .18):
        p.tube([(s * .4, .05, 2.05), (s, -.05, 1.3), (s, -.1, .02)], .022, ROPE, n=4)
    for k in range(5):
        p.tube([(-.2, -.06, .2 + k * .28), (.2, -.06, .2 + k * .28)], .028, WOOD, n=5)
    p.tube([(-1.75, -.7, .02), (-1.75, -.7, .35), (-1.72, -.68, .52), (-1.7, -.66, .68)], .3, "sack_linen", n=10, taper=.45), p.tube([(-1.5, -1.05, .07), (-1.1, -1.2, .07)], .06, BRASS, n=8), ring(p, (-1.35, -.75, .06), .12, .025, BRASS, 10, "z"), p.box((1.6, -.8, .1), (.5, .3, .06), BRASS, (.3, .2, .4), .01)
    p.save("oc_lootpit")


def oc_family():
    """식구별 관방: 한 식구를 한 틀에 모신 세 층 관 시렁. 맨 아래 작은 관 옆자리는 아직 비어 있다."""
    p = Piece()
    for x in (-1.35, 1.35):
        for y in (-.4, .75):
            p.box((x, y, 1.35), (.18, .18, 2.7), TOMB, (0, 0, 0), .03)
    for z in (.2, 1.05, 1.9):
        p.box((0, .18, z), (2.9, 1.4, .14), TOMB, (0, 0, 0), .03)
    p.box((0, .18, 2.75), (3.1, 1.6, .18), TOMB, (0, 0, 0), .05)
    for z, items in ((.27, ((-.75, .62, 1.0, .3),)), (1.12, ((-.65, .6, 1.25, .42), (.6, .55, 1.15, .4))), (1.97, ((-.62, .68, 1.3, .46), (.64, .68, 1.3, .46)))):
        for x, w, ln, h in items:
            coffin(p, (x, .1, z), (w, ln, h))
            p.box((x, -.55, z - .12), (.4, .04, .12), PALE, (0, 0, 0), .01)
    p.box((.5, -.55, .16), (.4, .04, .12), PALE, (0, 0, 0), .01)
    p.save("oc_family")


def oc_offering():
    """엘다의 비문 앞: 두고 간 것을 올리는 낮은 돌상. 그릇과 마른 꽃, 돌로 눌러 둔 쪽지가 층층이다."""
    p, g = Piece(), random.Random(6)
    for i, (w, d) in enumerate(((2.6, 1.3), (2.0, .9), (1.3, .5))):
        p.box((0, i * .2, .14 + i * .26), (w, d, .28), TOMB, (0, 0, 0), .04)
    for i in range(9):
        x, r = -1.1 + i * .27, i % 3
        if r == 0:
            p.tube([(x, -.5, .28), (x, -.5, .38)], .08, CLAY, n=9, taper=1.45)
        elif r == 1:
            p.box((x, -.52, .29), (.16, .22, .01), PALE, (0, 0, g.uniform(-.4, .4)), 0), stone(p, (x, -.5, .33), (.1, .1, .08), i, mat=TOMB, rough=.05)
        else:
            for k in range(5):
                p.tube([(x, -.45, .29), (x + g.uniform(-.1, .1), -.5 - .1 * k * .4, .33 + .02 * k), (x + g.uniform(-.14, .14), -.62, .31)], .01, "herb_dry", n=3)
    for i in range(5):
        p.tube([(-.7 + i * .35, -.1, .54), (-.7 + i * .35, -.1, .54 + .08 + .05 * (i % 3))], .05, "wax", n=8)
    jar(p, (-.35, .35, .8), .13, .34), jar(p, (.3, .4, .8), .15, .42, lid=LINEN)
    p.save("oc_offering")


def oc_aqueduct():
    """무너진 물길 방: 기둥 위를 건너던 물길 토막. 가운데 마디가 떨어져 물 자국이 바닥으로 흘렀다."""
    p = Piece()
    for x, h in ((-1.7, 1.7), (1.7, 1.5)):
        p.box((x, .2, h / 2), (.6, .75, h), TOMB, (0, 0, 0), .06)
        for y in (-.25, .65):
            p.box((x, y, h + .3), (1.7, .16, .5), TOMB, (0, .03 * x, 0), .03)
        p.box((x, .2, h + .1), (1.7, .8, .14), TOMB, (0, .03 * x, 0), .02), p.box((x, .2, h + .19), (1.6, .7, .02), "kp_pool", (0, .03 * x, 0), 0)
    for y in (-.75, .1):
        p.box((.1, y, .42), (1.5, .15, .46), TOMB, (.2, .32, .1), .03)
    p.box((.1, -.32, .24), (1.5, .85, .14), TOMB, (.2, .32, .1), .02)
    p.sheet(lambda u, v: Vector((-.6 + math.cos(u * TAU) * v * (1.2 + .2 * math.sin(u * 17)), -.6 + math.sin(u * TAU) * v * .85, .028)), 22, 2, "kp_pool")
    stone(p, (1.0, -1.2, .1), (.5, .4, .3), 9, 20, mat=TOMB)
    p.save("oc_aqueduct")


def oc_bellmold():
    """종 만드는 이의 굴: 갈라 벌려 둔 종 거푸집. 안틀 위에 반쪽만 떨어진 새 종이 거꾸로 엎여 있다."""
    p = Piece()
    prof = ((0, .3), (.1, .55), (.5, .68), (.82, .84), (1, 1.08))
    for s, o in ((-1, -.75), (1, .8)):
        for k0, m in ((1.42, SOIL), (1.0, DARK)):
            p.sheet(lambda u, v, s=s, o=o, k0=k0: Vector((o + s * math.sin(u * math.pi) * prof[round(v * 4)][1] * .8 * k0, .1 + math.cos(u * math.pi) * prof[round(v * 4)][1] * .8 * k0, 1.45 * (1 - prof[round(v * 4)][0]) + (.12 if k0 > 1 else 0))), 12, 4, m)
        for z in (.35, .95):
            p.box((o + s * 1.0, .1, z), (.08, 1.6, .1), WOOD, (0, s * -.12, 0), .01)
    p.sheet(lambda u, v: Vector((.05 + math.cos(u * TAU) * prof[round(v * 4)][1] * .72, -1.35 + math.sin(u * TAU) * prof[round(v * 4)][1] * .72, 1.25 * (1 - prof[round(v * 4)][0]) + .02)), 18, 4, BRASS), p.box((.35, -2.02, .45), (.03, .03, .7), DARK, (.2, .3, 0), 0)
    p.tube([(1.75, -1.0, 0), (1.75, -1.0, .4)], .26, IRON, n=10, taper=1.2), p.tube([(1.75, -1.0, .38), (1.75, -1.0, .4)], .27, BRASS, n=10), p.tube([(1.6, -1.1, .3), (2.2, -1.6, .8)], .025, IRON, n=5)
    p.save("oc_bellmold")


def oc_crawlboard():
    """천장이 낮은 갱: 엎드려 다니던 바퀴 널 셋. 팔꿈치 자리가 파였고 앞에 등 매다는 쇠가 붙었다."""
    p = Piece()
    for i, (x, y, a) in enumerate(((-1.1, 0, .15), (.2, .2, -.1), (1.45, -.2, .5))):
        co, si = math.cos(a), math.sin(a)
        q = lambda u, v, z: (x + u * co - v * si, y + u * si + v * co, z)
        p.box(q(0, 0, .22), (.62, 1.7, .09), WOOD, (0, 0, a), .02), p.box(q(0, .2, .28), (.5, .7, .06), "hide", (0, 0, a), .02)
        for u in (-.34, .34):
            for v in (-.6, .6):
                ring(p, q(u, v, .13), .1, .035, IRON, 10, "x")
        p.tube([q(0, -.85, .24), q(0, -1.0, .5), q(0, -.95, .6)], .022, IRON, n=5)
        if i != 1:
            p.tube([q(0, -.98, .36), q(0, -.98, .5)], .06, "levy_dead_glass", n=7)
        for u in (-.17, .17):
            p.box(q(u, -.35, .27), (.12, .2, .012), GROOVE, (0, 0, a), 0)
    p.tube([(-1.3, -1.1, .05), (-.4, -1.35, .05)], .03, WOOD, n=5), p.tube([(-.4, -1.35, .02), (-.35, -1.1, .1), (-.5, -1.6, .1)], .035, IRON, n=4, taper=.4)
    p.save("oc_crawlboard")


def oc_goingdown():
    """아래층 납골 계단: 내려간 사람과 올라온 사람을 구슬로 세던 셈틀. 내려간 쪽 구슬이 셋 더 많다."""
    p = Piece()
    for x in (-.95, .95):
        p.box((x, 0, .95), (.18, .3, 1.9), TOMB, (0, 0, 0), .04)
    p.box((0, 0, 1.9), (2.3, .36, .22), TOMB, (0, 0, 0), .04), p.box((0, 0, .1), (2.3, .7, .2), TOMB, (0, 0, 0), .04), p.box((0, 0, 1.0), (.09, .2, 1.7), TOMB, (0, 0, 0), .02)
    for r in range(6):
        z = .42 + r * .24
        p.tube([(-.9, 0, z), (.9, 0, z)], .014, IRON, n=4)
        for s in (-1, 1):
            for k in range(5 if s < 0 else (5 if r > 1 else 3)):
                x = s * (.14 + k * .13)
                p.tube([(x - .045, 0, z), (x + .045, 0, z)], .075, CLAY if s < 0 else PALE, n=9)
    p.save("oc_goingdown")


def oc_waiting():
    """반 층 아래 납골 계단: 자리를 기다리는 이들. 돌 벤치에 천으로 싼 셋이 나란히 누웠고 발치마다 패를 달았다."""
    p = Piece()
    p.box((0, .1, .25), (3.2, 2.1, .3), TOMB, (0, 0, 0), .05)
    for x, y in ((-1.4, -.7), (1.4, -.7), (-1.4, .9), (1.4, .9)):
        p.box((x, y, .06), (.3, .3, .14), TOMB, (0, 0, 0), .02)
    for i, x in enumerate((-1.02, 0, 1.0)):
        shroud(p, (x, .15, .4), 1.75 - .25 * (i == 2), .04 * (i - 1))
        p.box((x, -.82, .46), (.16, .02, .22), PALE, (.4, 0, .1), .004)
    p.save("oc_waiting")


def oc_keywall():
    """문지기의 숙소: 관방 이백 개의 열쇠를 건 판. 고리 하나만 비었고 그 밑에 의자가 놓였다."""
    p, g = Piece(), random.Random(12)
    p.box((0, .3, 1.35), (2.9, .12, 1.7), WOOD, (-.06, 0, 0), .02)
    for x in (-1.3, 1.3):
        p.box((x, .4, 1.05), (.14, .16, 2.1), WOOD, (0, 0, 0), .02), p.box((x, .6, .1), (.14, .9, .12), WOOD, (0, 0, 0), .02)
    for r in range(4):
        for k in range(13):
            if (r, k) == (1, 8):
                continue
            x, z = -1.26 + k * .21, 1.98 - r * .4
            p.tube([(x, .22, z), (x, .16, z + .02)], .012, IRON, n=4), ring(p, (x, .17, z - .05), .038, .011, IRON, 8), p.box((x + g.uniform(-.01, .01), .17, z - .17), (.018, .014, .17), RUST if (k + r) % 3 else BRASS, (0, g.uniform(-.12, .12), 0), 0), p.box((x + .025, .17, z - .235), (.045, .014, .035), RUST if (k + r) % 3 else BRASS, (0, 0, 0), 0)
    p.box((.35, -.65, .48), (.5, .46, .07), WOOD, (0, 0, .4), .02), p.box((.48, -.42, .86), (.5, .06, .7), WOOD, (-.08, 0, .4), .02)
    for u, v in ((-.2, -.18), (.2, -.18), (-.2, .18), (.2, .18)):
        p.box((.35 + u * .92 - v * .39, -.65 + u * .39 + v * .92, .23), (.05, .05, .46), WOOD, (0, 0, .4), .01)
    p.save("oc_keywall")


def oc_barricade():
    """안에서 잠근 문: 안쪽에서 버틴 자리. 돌문을 석상 토막과 관 뚜껑, 버팀목 셋으로 막았다."""
    p = Piece()
    p.box((0, .8, 1.4), (2.6, .35, 2.8), TOMB, (0, 0, 0), .05), p.box((0, .6, 1.4), (.05, .06, 2.7), DARK, (0, 0, 0), 0)
    for x, z in ((-.8, 1.9), (0, 1.5), (.85, 2.0)):
        pole(p, (x * 1.2, -1.1, .05), (x, .6, z), .09, seed=int(x * 3 + 9)), stone(p, (x * 1.2, -1.2, .12), (.5, .3, .3), int(x * 5 + 30), mat=TOMB)
    p.box((0, .5, 1.05), (2.9, .16, .22), WOOD, (0, .03, 0), .02), p.box((-.5, .25, .55), (.85, .12, 1.4), TOMB, (.35, .1, 0), .03)
    stone(p, (.65, .1, .3), (.9, .6, .6), 33, 20, mat=TOMB)
    for k in range(9):
        p.box((-.6 + k * .15, .6, .95 + .3 * (k % 3)), (.02, .03, .2), GROOVE, (0, .25 * (-1) ** k, 0), 0)
    p.save("oc_barricade")


def oc_gateseat():
    """문지기의 둥근 방: 한 사람이 오래 앉은 돌 걸상. 앉은 자리와 팔 얹은 자리가 파였고 옆에 식은 화로와 지팡이 자국."""
    p = Piece()
    stone(p, (0, .15, .35), (1.7, 1.2, .75), 40, 0, .04, TOMB), stone(p, (0, .75, 1.2), (1.8, .45, 2.4), 41, 0, .06, TOMB)
    for s in (-1, 1):
        stone(p, (s * .95, .15, .65), (.36, 1.2, 1.2), 42 + s, 0, .04, TOMB), p.sheet(lambda u, v, s=s: Vector((s * .95 + math.cos(u * TAU) * .11 * v, -.1 + math.sin(u * TAU) * .3 * v, 1.27)), 10, 2, GROOVE)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .5 * v, .05 + math.sin(u * TAU) * .38 * v, .745)), 14, 2, GROOVE)
    ring(p, (0, .5, 2.0), .34, .05, GROOVE, 18), p.tube([(1.6, -.35, 0), (1.6, -.35, .5)], .3, IRON, n=10, taper=1.2), heap(p, (1.6, -.35, .48), .32, .32, .1, "ash_pile", 3, nu=10, nv=3)
    for k in range(7):
        p.sheet(lambda u, v, k=k: Vector((-1.25 + math.cos(u * TAU) * .07 * v + (k % 3) * .16, -.5 - (k // 3) * .16 + math.sin(u * TAU) * .07 * v, .025)), 8, 2, DARK)
    p.save("oc_gateseat")


# ================================================================ 광산
def oc_drowncart():
    """가라앉은 광차 길: 물에 테두리까지 잠긴 광차. 휜 쇠길이 물속에서 솟아 있고 광석이 떠내려간 자국이 남았다."""
    p = Piece()
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * v * (2.4 + .3 * math.sin(u * 17)), math.sin(u * TAU) * v * (1.6 + .2 * math.sin(u * 11 + 2)), .035)), 28, 2, "kp_pool")
    for x, s in ((-.62, (.09, 1.7, .62)), (.62, (.09, 1.7, .62))):
        p.box((x, .1, .22 + .16 * (x > 0)), s, IRON, (.12, .2, .1), .02)
    for y in (-.78, .92):
        p.box((0, y, .3 - y * .12), (1.3, .09, .6), IRON, (.12, .2, .1), .02)
    p.box((0, .1, .16), (1.2, 1.6, .06), "kp_pool", (0, 0, .1), 0)
    for i in range(7):
        stone(p, (-.35 + (i % 3) * .34, -.3 + (i // 3) * .42, .3), (.36, .3, .28), 50 + i, i * 50, mat=ROCK)
    for s in (-.4, .4):
        p.tube([(s, -2.3, .06), (s, -1.5, .1), (s + .1, -.9, .45), (s + .3, -.75, .95)], .045, RUST, n=5), p.tube([(s, 1.3, .05), (s, 2.2, .08)], .045, RUST, n=5)
    for y in (-2.2, -1.75, 1.7, 2.1):
        p.box((0, y, .03), (1.3, .2, .08), WOOD, (0, 0, .04), .01)
    p.save("oc_drowncart")


def oc_fallcage():
    """무너진 승강장: 떨어져 찌그러진 승강 바구니. 끊긴 쇠줄이 똬리를 틀고 문이 바깥으로 튕겨 나갔다."""
    p = Piece()
    T = lambda x, y, z: (x + z * .28 + .05 * math.sin(z * 4 + y), y + .1 * math.sin(z * 3 + x * 2), z * (.9 if x > 0 else 1.05))
    for x in (-.8, .8):
        for y in (-.7, .7):
            p.tube([T(x, y, k * .4) for k in range(6)], .06, IRON, n=6)
    for z in (.1, 1.0, 2.0):
        q = [T(-.8, -.7, z), T(.8, -.7, z), T(.8, .7, z), T(-.8, .7, z), T(-.8, -.7, z)]
        p.tube(q, .05, IRON, n=5)
    for k in range(7):
        x = -.6 + k * .2
        p.tube([T(x, .7, .1), T(x, .7, 1.0), T(x, .7, 2.0)], .022, RUST, n=4)
        if k % 2:
            p.tube([T(-.8, -.6 + k * .18, .1), T(-.8, -.6 + k * .18, 2.0)], .022, RUST, n=4)
    p.box((.0, 0, .1), (1.7, 1.5, .1), WOOD, (0, .1, 0), .02), p.box((1.9, -.9, .1), (.9, 1.7, .06), RUST, (.08, .1, .6), .01)
    pts = [(.6, .0, 2.0), (1.1, .4, 1.5), (1.5, .9, .3)] + [(1.6 + math.cos(k * .7) * (.5 - k * .012), 1.0 + math.sin(k * .7) * (.4 - k * .01), .08 + k * .012) for k in range(20)]
    p.tube(pts, .04, RUST, n=5)
    p.save("oc_fallcage")


def oc_rockdrill():
    """모르크의 채굴장: 바위를 부수던 큰 끌 틀. 쇠공이를 들어 올렸다 떨구는 틀이고 바위에 구멍 다섯이 뚫렸다."""
    p = Piece()
    for s in (-1, 1):
        p.box((s * .75, .5, 1.7), (.24, .24, 3.4), WOOD, (.12, 0, 0), .03), pole(p, (s * .75, 1.9, 0), (s * .7, .75, 2.6), .1, seed=s + 3)
    p.box((0, .72, 3.35), (1.9, .3, .26), WOOD, (0, 0, 0), .03), wheel(p, (0, .72, 3.1), .24, "x", IRON, 4, .045)
    p.tube([(0, .2, 1.5), (0, .3, 2.55)], .2, IRON, n=8), p.tube([(0, .2, 1.5), (0, .1, .75)], .13, ALLOY, n=6, taper=.35)
    for z in (1.7, 2.35):
        ring(p, (0, .22 + (z - 1.5) * .1, z), .23, .035, RUST, 12, "z")
    chain(p, (0, .32, 2.55), (0, .5, 3.1), .08, .025), p.tube([(0, .95, 3.1), (.1, 1.6, 1.6), (.2, 2.0, .3), (.6, 1.9, .05)], .03, ROPE, n=5)
    stone(p, (0, -.2, .28), (2.3, 1.5, .8), 60, 10, .12, ROCK)
    for k in range(5):
        x = -.75 + k * .34
        p.tube([(x, -.45, .6), (x, -.45, .72)], .075, DARK, n=8)
    for i in range(5):
        stone(p, (-1.4 + i * .7, -1.25, .1), (.4, .34, .3), 61 + i, i * 60, mat="ore_glow" if i == 3 else ROCK)
    p.save("oc_rockdrill")


# ================================================================ 룬 공방
def oc_ruleracks():
    """규정 보관실: 규정을 새긴 합금 판을 세워 꽂은 틀. 아흔 장 가운데 한 장이 반쯤 뽑혀 있다."""
    p = Piece()
    p.box((0, 0, .2), (3.2, 1.2, .4), WORK, (0, 0, 0), .06), p.box((0, .5, 1.0), (3.2, .16, 1.6), WORK, (0, 0, 0), .04)
    for x in (-1.5, 0, 1.5):
        p.box((x, .05, .9), (.14, 1.0, 1.4), WORK, (0, 0, 0), .03)
    for k in range(26):
        x = -1.36 + k * .108 + (.06 if k > 12 else 0)
        out = -.45 if k == 17 else 0
        p.box((x, -.05 + out, 1.0), (.045, .8, 1.15 - .1 * (k % 3 == 0)), PLATE, (0, 0, 0), .01), p.box((x, -.46 + out, 1.25), (.05, .02, .16), GROOVE if k % 4 else "rt_circuit_dead", (0, 0, 0), 0)
    p.save("oc_ruleracks")


def oc_stamp():
    """허가 도장실: 사람 손 없이 찍던 도장 기계. 도장 머리가 반쯤 내려온 채 멎었고 밑에 덜 찍힌 판이 물렸다."""
    p = Piece()
    p.box((0, .1, .45), (1.9, 1.4, .9), WORK, (0, 0, 0), .08), p.box((0, .75, 1.7), (1.5, .4, 2.6), WORK, (0, 0, 0), .08), p.box((0, .2, 2.85), (1.6, 1.4, .5), WORK, (0, 0, 0), .08)
    p.tube([(0, -.1, 1.55), (0, -.1, 2.65)], .2, PLATE, n=12), p.tube([(0, -.1, 1.3), (0, -.1, 1.56)], .48, PLATE, n=18, taper=.86), ring(p, (0, -.1, 1.31), .34, .03, GROOVE, 18, "z")
    p.box((0, -.1, .94), (1.0, .8, .07), PLATE, (0, 0, .06), .02), ring(p, (.1, -.1, .985), .3, .025, GROOVE, 18, "z", .55)
    for s in (-1, 1):
        p.tube([(s * .55, -.35, .9), (s * .55, -.35, 2.65)], .05, ALLOY, n=6)
    for k in range(6):
        p.box((1.45, .2 + .02 * (k % 2), .06 + k * .075), (.8, .7, .06), PLATE, (0, 0, .05 * (-1) ** k), .01)
    p.box((-1.5, -.2, .05), (.8, .6, .06), PLATE, (.06, .1, .5), .01)
    p.save("oc_stamp")


def oc_deadboard():
    """꺼진 회로실: 뽑혀 나간 회로 칸. 벽만 한 판에 칸 서른 가운데 아홉이 비어 줄이 늘어졌다."""
    p = Piece()
    p.box((0, .4, 1.5), (3.4, .4, 3.0), WORK, (0, 0, 0), .06)
    for r in range(5):
        for k in range(6):
            x, z = -1.3 + k * .52, .5 + r * .5
            if (k * 5 + r * 3) % 10 < 3:
                p.box((x, .19, z), (.4, .06, .38), DARK, (0, 0, 0), 0), p.tube([(x, .16, z), (x + .06, -.05, z - .15), (x + .02 * r, -.1, z - .5)], .018, RUST, n=4)
            else:
                p.box((x, .14, z), (.42, .14, .4), PLATE, (0, 0, 0), .02), p.box((x, .06, z), (.26, .02, .04), "rt_circuit_dead", (0, .0 if k % 2 else 1.57, 0), 0)
    for i, (x, a) in enumerate(((-.9, .3), (-.2, 1.2), (.7, -.4), (1.3, .8))):
        p.box((x, -.75 - .2 * (i % 2), .08), (.42, .4, .14), PLATE, (.1, .05, a), .02)
    p.save("oc_deadboard")


def oc_cradle():
    """파수 거상의 원판: 거상이 서서 힘을 받던 받침. 발 자국 둘 파인 판과 어깨를 물던 집게 팔 둘."""
    p = Piece()
    p.tube([(0, 0, -.05), (0, 0, .28)], 1.7, WORK, n=24, taper=.95), ring(p, (0, 0, .28), 1.4, .04, "rt_circuit_dead", 28, "z")
    for s in (-1, 1):
        p.box((s * .5, -.1, .285), (.55, 1.1, .02), DARK, (0, 0, s * -.08), 0)
        p.tube([(s * 1.5, .6, .1), (s * 1.75, .6, 1.4), (s * 1.6, .5, 2.7), (s * .95, .2, 3.1)], .2, WORK, n=8, taper=.8)
        p.tube([(s * .95, .2, 3.1), (s * .55, -.15, 2.95), (s * .5, -.45, 2.6)], .13, ALLOY, n=7, taper=.6), p.tube([(s * .95, .2, 3.1), (s * .75, .3, 2.6)], .1, ALLOY, n=6, taper=.6), ring(p, (s * 1.72, .6, 1.5), .26, .05, ALLOY, 14, "z")
    p.box((0, 1.25, .8), (1.2, .5, 1.5), WORK, (0, 0, 0), .06)
    for k in range(3):
        p.tube([(-.3 + k * .3, 1.0, 1.2), (-.25 + k * .25, .5, .9), (-.2 + k * .2, .3, .32)], .05, ALLOY, n=5)
    p.save("oc_cradle")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("oc_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
