"""대공동 1의 던전 셋에만 있는 물건(12-24, 시트 06 던전_흐름 fort·aqueduct·shrine).

  외곽 요새: 아무도 눕지 않는 침상, 거울 벽, 갈림목 손잡이, 짐이 다니는 궤도  /  잠긴 수로: 관이 겹친 벽, 물마개, 위로 떨어지는 물, 잠긴 지붕
  교단 성소: 마을 이름을 단 심지의 벽, 먹이 그릇, 등을 가둔 칸, 도관도, 거꾸로 묻힌 탑, 그늘 천
벽에 붙는 것은 앞이 -Y.

    python3 tools/assets/keep_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, ROPE, Vector  # noqa: E402
from glim_kit import BAND, OUT, SOOT, WALL, WIN, chain, pane, rubble  # noqa: E402
from heama_kit import CHALK, CLOTH, GROOVE, IRON, PAPER, RING, WOOD, mass  # noqa: E402

TAU = math.tau
DULL, PLATE, WATER, HOOD, OIL = "crystal_dead", "crown_plate", "kp_water", "kp_hood", "hide"


def lamp(p, x, y, z, r=.13, lit=False):
    """손등 하나."""
    p.tube([(x, y, z), (x, y, z + .08)], r * 1.15, BAND, n=6), p.tube([(x, y, z + .34), (x, y, z + .42)], r, BAND, n=6)
    for q in range(4):
        a = TAU * q / 4 + .4
        p.tube([(x + math.cos(a) * r * .9, y + math.sin(a) * r * .9, z + .06), (x + math.cos(a) * r * .9, y + math.sin(a) * r * .9, z + .36)], .013, IRON, n=3)
    p.tube([(x, y, z + .1), (x, y, z + .28)], r * .4, "ember_heart" if lit else DULL, n=6, taper=.6)


# ---------------------------------------------------------------- 외곽 요새
def kp_bay():
    """요새 벽: 두꺼운 쇠판을 겹쳐 박은 칸. 위에 창 하나, 아래에 화살 틈. 폭 5m."""
    p = Piece()
    mass(p, (0, .5, -.3), (5.2, 1.2, 5.6), .2, mat=SOOT, seed=1)
    for s in (-1, 1):
        mass(p, (s * 2.35, .2, -.2), (.7, 1.2, 5.9), .12, mat=PLATE, seed=2 + s)
    for z in (1.0, 2.6, 4.4):
        p.box((0, -.14, z), (4.2, .12, .22), IRON, (0, 0, 0), .02)
        for k in range(7):
            p.tube([(-1.8 + k * .6, -.18, z), (-1.8 + k * .6, -.26, z)], .055, BAND, n=6)
    p.box((0, -.13, 1.8), (.16, .06, 1.1), OUT, (0, 0, 0), 0), pane(p, 0, -.14, 3.5, .7, .7, False)
    p.save("kp_bay")


def kp_bunk():
    """침상: 세 층, 이불은 네 귀가 맞게 접혔고 아무도 누운 자국이 없다. 옆에 내기 표를 꽂은 판."""
    p, g = Piece(), random.Random(3)
    for x in (-1.1, 1.1):
        for y in (-.45, .45):
            p.box((x, y, 1.3), (.09, .09, 2.7), IRON, (0, 0, 0), .01)
    for k in range(3):
        z = .4 + k * .85
        p.box((0, 0, z), (2.3, 1.0, .07), IRON, (0, 0, 0), .01), p.box((0, 0, z + .09), (2.1, .86, .12), CLOTH, (0, 0, 0), .03), p.box((-.8, 0, z + .2), (.42, .6, .14), PAPER, (0, 0, 0), .04), p.box((.75, 0, z + .19), (.5, .8, .1), "levy_cloth", (0, 0, 0), .02)
    p.box((1.62, .2, 1.3), (.7, .06, 1.0), WOOD, (0, 0, 0), .01)
    for r in range(4):
        for k in range(3):
            p.box((1.42 + k * .2, .155, 1.0 + r * .2), (.13, .015, .14), PAPER, (0, g.uniform(-.15, .15), 0), 0)
    p.save("kp_bunk")


def kp_mirror():
    """거울 벽: 병사들이 방패를 비춰 닦던 은판. 허리 아래로만 반들거리고 방패 셋이 기대 있다."""
    p = Piece()
    mass(p, (0, .4, -.2), (4.8, .6, 3.4), .15, mat=SOOT, seed=5)
    p.box((0, .06, 1.5), (4.2, .06, 2.4), "hm_glass", (0, 0, 0), .01), p.box((0, .02, 2.75), (4.4, .12, .12), BAND, (0, 0, 0), .02)
    for i, x in enumerate((-1.3, .1, 1.4)):
        p.box((x, -.32, .72), (.78, .09, 1.35), PLATE, (math.radians(-13), 0, .05 * (i - 1)), .04), p.box((x, -.39, .72), (.16, .06, 1.2), BAND, (math.radians(-13), 0, .05 * (i - 1)), .02)
    p.box((.75, -.6, .1), (.5, .3, .06), CLOTH, (0, 0, .4), .02)
    p.save("kp_mirror")


def kp_lever():
    """갈림목 손잡이: 어른 키의 쇠 손잡이와 두 길을 새긴 판. 바닥 궤도가 여기서 갈라진다."""
    p = Piece()
    mass(p, (0, 0, -.1), (1.5, 1.0, .6), .12, mat=SOOT)
    p.tube([(0, 0, .5), (.55, 0, 2.2)], .07, IRON, n=7), p.tube([(.55, -.28, 2.2), (.55, .28, 2.2)], .06, WOOD, n=7)
    for k in range(9):
        a = math.radians(40 + k * 12.5)
        p.box((math.cos(a) * .55, -.2, .5 + math.sin(a) * .55), (.1, .12, .12), BAND, (0, -a, 0), .01)
    p.box((0, -.56, .8), (1.1, .05, .5), BAND, (math.radians(-25), 0, 0), .01)
    for s in (-1, 1):
        p.box((s * .22, -.6, .84), (.05, .03, .36), GROOVE, (math.radians(-25), s * .5, 0), 0)
    p.save("kp_lever")


def kp_rail():
    """짐 궤도 한 토막 6m: 바닥에 묻힌 두 줄 쇠와 갈비 받침. 밟고 지나간다."""
    p, g = Piece(), random.Random(6)
    for s in (-1, 1):
        p.box((0, s * 1.1, .05), (6.0, .16, .1), IRON, (0, 0, 0), .02), p.box((0, s * 1.1, .105), (6.0, .07, .02), BAND, (0, 0, 0), 0)
    for k in range(7):
        p.box((-2.6 + k * .87, 0, .015), (.3, 2.9, .05), SOOT, (0, 0, g.uniform(-.03, .03)), .01)
    p.save("kp_rail")


def kp_pots():
    """부엌: 닦아 엎어 둔 죽 냄비 셋과 식은 화덕, 셋째 날까지만 적힌 식단 판."""
    p = Piece()
    mass(p, (0, .3, -.1), (3.8, 1.1, 1.0), .1, mat=SOOT)
    for i, x in enumerate((-1.2, 0, 1.2)):
        p.sheet(lambda u, v, x=x: Vector((x + math.cos(u * TAU) * [.44, .47, .4, .01][round(v * 3)], .3 + math.sin(u * TAU) * [.44, .47, .4, .01][round(v * 3)], .9 + [0, .1, .5, .56][round(v * 3)])), 16, 3, IRON)
        p.box((x, -.27, .4), (.6, .06, .4), OUT, (0, 0, 0), 0)
    p.box((0, .82, 1.9), (2.0, .06, .9), WOOD, (0, 0, 0), .01)
    for r in range(3):
        p.box((-.2, .78, 2.15 - r * .22), (1.3 - r * .15, .015, .05), CHALK, (0, 0, 0), 0)
    p.save("kp_pots")


def kp_sample():
    """사슬 표본: 받침에 세운 집만 한 고리 하나. 병사 손 닿는 높이만 반들거린다."""
    p = Piece()
    mass(p, (0, 0, -.1), (2.6, 1.6, .7), .14, mat=SOOT)
    for s in (-1, 1):
        p.box((s * 1.05, 0, .9), (.3, 1.0, 1.0), IRON, (0, s * .2, 0), .04)
    p.tube([(math.cos(a) * .95, 0, 2.35 + math.sin(a) * 1.7) for a in (TAU * k / 28 for k in range(29))], .3, RING, n=10)
    p.tube([(math.cos(a) * .95, 0, 2.35 + math.sin(a) * 1.7) for a in (math.radians(195 + k * 6) for k in range(6))], .315, BAND, n=10)
    p.save("kp_sample")


# ---------------------------------------------------------------- 잠긴 수로
def kp_pipes():
    """수로 벽: 굵기가 다른 관이 겹쳐 지나가고 아래에 물때가 층층이 앉았다. 폭 5m."""
    p, g = Piece(), random.Random(8)
    mass(p, (0, .7, -.3), (5.2, 1.0, 5.2), .25, mat="under_rock", seed=8)
    for z, r, y in ((.7, .42, -.05), (1.9, .3, .02), (2.7, .52, -.1), (4.1, .34, 0)):
        p.tube([(-2.6, y, z), (0, y - .05, z + g.uniform(-.06, .06)), (2.6, y, z)], r, BAND if r < .4 else IRON, n=12)
        for x in (-1.5, 1.2):
            p.tube([(x, y, z), (x + .24, y, z)], r * 1.2, IRON, n=12)
    p.tube([(.4, -.1, .7), (.45, -.35, 1.6), (.4, -.1, 2.7)], .16, BAND, n=9)
    for k in range(4):
        p.box((0, -.36, .25 + k * .22), (5.0, .1, .035), CHALK, (0, 0, g.uniform(-.01, .01)), 0)
    p.save("kp_pipes")


def kp_valve():
    """물마개: 벽에서 나온 굵은 관과 두 손으로 돌리는 바퀴. 이음매에서 물이 샌다."""
    p = Piece()
    mass(p, (0, .6, -.2), (2.8, 1.0, 2.6), .2, mat=SOOT, seed=9)
    p.tube([(0, .3, 1.3), (0, -.5, 1.3)], .55, IRON, n=14), p.tube([(0, -.42, 1.3), (0, -.56, 1.3)], .66, BAND, n=14)
    c = Vector((0, -.9, 1.3))
    p.tube([c + Vector((math.cos(a) * .7, 0, math.sin(a) * .7)) for a in (TAU * k / 20 for k in range(21))], .06, BAND, n=6)
    for k in range(3):
        a = math.pi * k / 3 + .2
        d = Vector((math.cos(a) * .7, 0, math.sin(a) * .7))
        p.tube([c + d, c - d], .04, IRON, n=5)
    p.tube([(0, -.5, 1.3), (0, -1.0, 1.3)], .1, IRON, n=8), p.tube([(.3, -.55, .85), (.34, -.75, .3), (.35, -.9, .02)], .05, WATER, n=6)
    p.sheet(lambda u, v: Vector((.3 + math.cos(u * TAU) * .8 * v, -.95 + math.sin(u * TAU) * .5 * v, .02)), 16, 1, WATER)
    p.save("kp_valve")


def kp_upfall():
    """위로 떨어지는 물: 바닥 구멍에서 솟아 천장으로 쏟아지는 물기둥. 둘레 물방울이 모두 위로 맺혔다."""
    p, g = Piece(), random.Random(10)
    p.tube([(math.cos(a) * 1.35, math.sin(a) * 1.35, .1) for a in (TAU * k / 20 for k in range(21))], .24, SOOT, n=8)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU + v * 1.4) * (1.0 - .45 * math.sin(v * 2.6)) * (1 + .1 * math.sin(u * TAU * 5)), math.sin(u * TAU + v * 1.4) * (1.0 - .45 * math.sin(v * 2.6)) * (1 + .1 * math.sin(u * TAU * 5)), v * 7.5)), 30, 14, WATER)
    for i in range(26):
        a, r, z = g.uniform(0, TAU), g.uniform(1.1, 2.2), g.uniform(.4, 6)
        p.tube([(math.cos(a) * r, math.sin(a) * r, z), (math.cos(a) * r, math.sin(a) * r, z + .22)], .045, WATER, n=5, taper=.3)
    p.save("kp_upfall")


def kp_roof():
    """잠긴 아랫거리의 지붕: 물 위로 나온 지붕마루와 굴뚝 하나. 창 하나에 아직 불이 비친다."""
    p = Piece()
    for s in (-1, 1):
        p.box((0, s * 1.05, .55), (4.4, 2.35, .16), SOOT, (s * math.radians(-27), 0, 0), .03)
        for k in range(5):
            p.box((-1.8 + k * .9, s * 1.08, .66), (.08, 2.3, .06), BAND, (s * math.radians(-27), 0, 0), 0)
    p.box((0, 0, 1.12), (4.6, .3, .16), BAND, (0, 0, 0), .03)
    mass(p, (1.4, .3, .5), (.6, .6, 1.5), .08, mat=WALL), mass(p, (-1.1, -1.0, .1), (1.1, .9, 1.0), .08, mat=WALL), pane(p, -1.1, -1.47, .68, .5, .5, True)
    p.save("kp_roof")


def kp_boots():
    """파수 다섯의 자리: 장화 다섯 켤레와 못에 건 이름표 다섯, 접은 물지기 장부."""
    p = Piece()
    mass(p, (0, .5, -.1), (3.2, .5, 1.9), .1, mat=SOOT)
    p.box((0, .22, 1.35), (2.8, .06, .14), WOOD, (0, 0, 0), .01)
    for i in range(5):
        x = -1.1 + i * .55
        p.tube([(x, .2, 1.35), (x, .1, 1.35)], .02, IRON, n=4), p.box((x, .12, 1.16), (.18, .02, .26), BAND, (0, .1 * (i - 2) * .3, 0), .01)
        for s in (-.1, .1):
            p.tube([(x + s, -.15, .04), (x + s, -.15, .46)], .085, OIL, n=8), p.box((x + s, -.27, .07), (.15, .34, .13), OIL, (0, 0, 0), .04)
    p.box((1.9, -.1, .2), (.5, .4, .4), WOOD, (0, 0, .2), .02), p.box((1.9, -.12, .43), (.36, .28, .06), PAPER, (0, 0, .3), .01)
    p.save("kp_boots")


# ---------------------------------------------------------------- 교단 성소
def kp_drape():
    """성소 벽: 등을 끈 뒤 그을음 위에 내려 건 그늘 천 다섯 폭. 끝단이 바닥에 끌린다. 폭 4.6m."""
    p, g = Piece(), random.Random(12)
    mass(p, (0, .7, -.3), (4.8, .7, 5.0), .2, mat=SOOT, seed=12)
    p.tube([(-2.4, .1, 4.5), (2.4, .1, 4.5)], .06, IRON, n=6)
    for i in range(5):
        x, k = -1.85 + i * .93, g.uniform(0, 6)
        p.sheet(lambda u, v, x=x, k=k: Vector((x + (u - .5) * (.94 + .12 * v), .1 - .14 * v + math.sin(u * 13 + k) * (.05 + .1 * v), 4.5 - v * (4.5 + (.0 if u else 0)) + .02)), 16, 9, HOOD)
    p.save("kp_drape", both=(HOOD,))


def kp_wicks():
    """모은 심지의 벽: 마을마다 뽑아 온 심지를 이름표와 함께 걸었다. 칸 하나가 비어 있다. 폭 5m."""
    p, g = Piece(), random.Random(13)
    mass(p, (0, .4, -.2), (5.0, .6, 3.5), .15, mat=SOOT, seed=13)
    for r in range(4):
        z = 3.0 - r * .74
        p.box((0, .02, z), (4.6, .1, .07), WOOD, (0, 0, 0), .01)
        for k in range(15):
            x = -2.15 + k * .307
            if (r, k) == (2, 9):
                continue
            p.tube([(x, -.02, z), (x + g.uniform(-.03, .03), -.05, z - g.uniform(.26, .42))], .022, "char_stalk", n=5)
            p.box((x, -.055, z - .12), (.13, .015, .08), PAPER, (0, g.uniform(-.3, .3), 0), 0)
    p.save("kp_wicks")


def kp_basin():
    """먹이 그릇: 끈 불을 담아 짐승에게 먹이는 넓은 쇠 그릇. 남은 불씨가 옅게 붉다."""
    p, g = Piece(), random.Random(14)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * [.5, 1.15, 1.25, 1.05, .01][round(v * 4)], math.sin(u * TAU) * [.5, 1.15, 1.25, 1.05, .01][round(v * 4)], [0, .4, .55, .5, .3][round(v * 4)])), 20, 4, IRON)
    for i in range(16):
        a, r = g.uniform(0, TAU), g.uniform(0, .8)
        p.box((math.cos(a) * r, math.sin(a) * r, .42), (.2, .16, .12), "ember_heart" if i % 4 == 0 else "char_stalk", (0, 0, a), .03)
    chain(p, (1.2, .2, .4), (2.4, .7, .05), .1, .03)
    p.save("kp_basin")


def kp_cell():
    """등을 가둔 칸: 창살도 없는 감방에 훔친 등 서른을 세 단으로 앉혔다. 하나도 켜 있지 않다."""
    p = Piece()
    mass(p, (0, 1.2, -.2), (4.6, .6, 3.2), .15, mat=SOOT, seed=15)
    for s in (-1, 1):
        mass(p, (s * 2.2, .3, -.2), (.5, 2.0, 2.6), .12, mat=SOOT, seed=16 + s)
    for r in range(3):
        p.box((0, .8 - r * .5, .95 - r * .42), (3.8, .5, .1), WOOD, (0, 0, 0), .01)
        for k in range(10):
            lamp(p, -1.7 + k * .378, .8 - r * .5, 1.0 - r * .42, .11)
    p.save("kp_cell")


def kp_chart():
    """도관도: 벽 하나를 채운 흰 선 그림. 잿불 야영지 자리에 새 못이 박혔다. 앞에 먹 그릇과 발판."""
    p, g = Piece(), random.Random(17)
    mass(p, (0, .4, -.2), (5.0, .6, 3.7), .15, mat=SOOT, seed=17)
    for i in range(5):
        x = -1.9 + i * .95
        pts = [(x + g.uniform(-.2, .2) * k, .07, .5 + k * .5) for k in range(6)]
        p.tube(pts, .022, CHALK, n=4)
        for k in (1, 3, 4):
            q = pts[k]
            p.tube([q, (q[0] + .3, .07, q[2] + .18), (q[0] + .45, .07, q[2] + .5)], .014, CHALK, n=4), p.box((q[0], .06, q[2]), (.12, .03, .12), CHALK, (0, .78, 0), 0)
    p.tube([(.5, .1, 2.2), (.5, -.08, 2.2)], .035, BAND, n=6)
    p.box((-.6, -.6, .3), (1.3, .5, .07), WOOD, (0, 0, .05), .01), p.box((-1.1, -.6, .14), (.08, .44, .3), WOOD, (0, 0, .05), .01), p.box((-.1, -.6, .14), (.08, .44, .3), WOOD, (0, 0, .05), .01)
    p.tube([(1.0, -.5, 0), (1.0, -.5, .2)], .17, IRON, n=10)
    p.save("kp_chart")


def kp_tower():
    """거꾸로 묻힌 탑: 천장에서 내려온 탑이 꼭대기부터 바닥에 박혔다. 창이 아래로 갈수록 촘촘하다."""
    p, g = Piece(), random.Random(18)
    for k, (r0, r1, z0, z1) in enumerate(((1.1, 1.7, 0, 1.8), (1.9, 2.1, 1.8, 4.4), (2.3, 2.5, 4.4, 7.4))):
        p.sheet(lambda u, v, a=r0, b=r1, z0=z0, z1=z1: Vector((math.cos(u * TAU) * (a + (b - a) * v), math.sin(u * TAU) * (a + (b - a) * v), z0 + (z1 - z0) * v)), 10, 3, WALL if k else SOOT)
        p.sheet(lambda u, v, b=r1, z1=z1: Vector((math.cos(u * TAU) * (b + .14), math.sin(u * TAU) * (b + .14), z1 - .12 + v * .26)), 10, 1, BAND)
        for i in range(5 - k):
            a = -math.pi / 2 + (i - (4 - k) / 2) * .62
            r = (r0 + r1) / 2 - .02
            p.box((math.cos(a) * r, math.sin(a) * r, (z0 + z1) / 2), (.5, .16, .85), BAND, (0, 0, a + math.pi / 2), .02), p.box((math.cos(a) * (r + .07), math.sin(a) * (r + .07), (z0 + z1) / 2), (.34, .08, .66), OUT, (0, 0, a + math.pi / 2), 0)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * 2.55 * v, math.sin(u * TAU) * 2.55 * v, 7.5)), 10, 1, SOOT)
    rubble(p, 4.6, 4.2, g, 11, .8, 18)
    p.save("kp_tower")


def kp_last():
    """마지막 등의 받침: 허리 높이 돌대에 등 하나. 둘레 바닥에 무릎 꿇은 자국이 닳아 반들거린다."""
    p = Piece()
    mass(p, (0, 0, -.1), (1.0, 1.0, 1.15), .14, mat=WALL), p.box((0, 0, 1.07), (1.15, 1.15, .1), BAND, (0, 0, 0), .02)
    lamp(p, 0, 0, 1.12, .24, True)
    for k in range(6):
        a = TAU * k / 6
        for s in (-.13, .13):
            p.box((math.cos(a) * 1.25 - math.sin(a) * s, math.sin(a) * 1.25 + math.cos(a) * s, .012), (.32, .15, .02), BAND, (0, 0, a), .005)
    p.save("kp_last")


def kp_pallet():
    """불 안 켜는 침소: 바닥에 나란히 깐 짚자리 넷, 머리맡마다 뒤집어 둔 등."""
    p, g = Piece(), random.Random(20)
    for i in range(4):
        x = -1.8 + i * 1.2
        p.box((x, 0, .06), (.9, 2.0, .12), "soil_tilled", (0, 0, g.uniform(-.05, .05)), .03), p.box((x, -.25, .15), (.86, 1.3, .1), HOOD, (0, 0, g.uniform(-.06, .06)), .04), p.box((x, .8, .16), (.5, .28, .12), CLOTH, (0, 0, g.uniform(-.2, .2)), .05)
        p.tube([(x + .3, 1.2, 0), (x + .3, 1.2, .3)], .13, BAND, n=6, taper=.8)
    p.save("kp_pallet")


def _shaft(p, rows, mat, n=8):
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * rows[round(v * (len(rows) - 1))][0], math.sin(u * TAU) * rows[round(v * (len(rows) - 1))][0], rows[round(v * (len(rows) - 1))][1])), n, len(rows) - 1, mat)


def kp_post():
    """요새 기둥: 쇠띠 셋을 두른 네모 기둥. 허리에 칸 번호판."""
    p = Piece()
    mass(p, (0, 0, -.2), (1.5, 1.5, 6.0), .16, mat=SOOT, seed=21)
    for z in (.5, 2.4, 4.6):
        p.box((0, 0, z), (1.64, 1.64, .26), IRON, (0, 0, 0), .03)
    p.box((0, -.8, 1.5), (.6, .06, .42), BAND, (0, 0, 0), .02), p.box((0, -.84, 1.5), (.3, .03, .07), GROOVE, (0, 0, 0), 0)
    p.save("kp_post")


def kp_riser():
    """수로 기둥: 바닥에서 천장으로 오르는 굵은 관 둘과 받침. 이음매마다 물때가 흘렀다."""
    p = Piece()
    for x, y, r in ((-.35, 0, .62), (.5, .25, .4)):
        p.tube([(x, y, -.1), (x, y, 6.2)], r, BAND, n=14)
        for z in (.4, 2.2, 4.2):
            p.tube([(x, y, z), (x, y, z + .26)], r * 1.18, IRON, n=14)
    p.box((-.3, -.63, 1.5), (.12, .06, 1.2), CHALK, (0, 0, 0), 0), mass(p, (0, .1, -.1), (2.1, 1.7, .4), .12, mat="under_rock")
    p.save("kp_riser")


def kp_stub():
    """성소 기둥: 거꾸로 세운 기둥. 위가 굵고 바닥에서 가장 가늘다. 허리마다 등을 떼어 낸 고리."""
    p = Piece()
    _shaft(p, ((.62, -.1), (.62, .1), (.5, .2), (.62, 1.6), (.8, 3.2), (1.05, 5.0), (1.3, 5.6), (1.3, 6.2)), SOOT, 10)
    for a in (0, TAU / 4, TAU / 2, TAU * 3 / 4):
        x, y = math.cos(a) * .82, math.sin(a) * .82
        p.tube([(x * .85, y * .85, 2.3), (x * 1.25, y * 1.25, 2.35), (x * 1.25, y * 1.25, 2.1)], .025, IRON, n=5)
    p.save("kp_stub")


def kp_shallow():
    """얕은 물: 바닥에 고인 검은 물 한 자락(지름 10m쯤). 밟고 지나간다."""
    p, g = Piece(), random.Random(22)
    q = [4.4 + g.uniform(-.9, .9) for _ in range(18)]
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * q[round(u * 18) % 18] * v * 1.15, math.sin(u * TAU) * q[round(u * 18) % 18] * v * .9, .045 - .035 * v ** 6)), 18, 4, "kp_pool")
    p.save("kp_shallow")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("kp_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
