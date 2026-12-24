"""수도원 구역과 망명 성채·들판의 빈 구역마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」, 시트 06 「제 물건 없음」 스무 곳).

수도원은 재를 거두고 이름을 적고 등을 지키던 이들의 일, 우물 밑과 곳간은 숨긴 것, 들판 둘은 지나던 이들의 일이다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_abbey.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import ring  # noqa: E402
from field_kit import CLOTH, IRON, PALE, Piece, ROPE, Vector, WOOD, blades, heap, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from own_bulwark import ALLOY, DARK, GROOVE, KEEP, RUST, crate_box, wheel  # noqa: E402

TAU = math.tau
ABBEY, BLACK, ASH, CLAY, LINEN, WAX, GLASS = "abbey_stone", "abbey_black", "ash_pile", "urn_clay", "abbey_cloth", "wax", "levy_dead_glass"


def jar(p, c, r, h, mat=CLAY, lid=None, seal=False):
    """목이 좁은 항아리."""
    x, y, z = c
    prof = ((0, .62), (.12, .82), (.42, 1.0), (.7, .86), (.86, .52), (.92, .5), (1.0, .6))
    p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * r * prof[round(v * 6)][1], y + math.sin(u * TAU) * r * prof[round(v * 6)][1], z + h * prof[round(v * 6)][0])), 14, 6, mat)
    if lid:
        p.tube([(x, y, z + h * .99), (x, y, z + h * 1.06)], r * .62, lid, n=12)
    else:
        p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * r * .56 * v, y + math.sin(u * TAU) * r * .56 * v, z + h * .97)), 12, 2, DARK)
    if seal:
        p.box((x, y - r * .9, z + h * .55), (r * .5, .05, r * .5), "salt_red", (0, .78, 0), .02)


# ================================================================ 수도원 바깥
def oa_staves():
    """순례자 길: 여기부터 짚고 온 지팡이를 두고 걷는다. 돌 고리에 꽂힌 지팡이 스물과 이름 끈."""
    p, g = Piece(), random.Random(1)
    p.tube([(0, 0, -.1), (0, 0, .45)], .95, ABBEY, n=16, taper=.94), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .8 * v, math.sin(u * TAU) * .8 * v, .46)), 16, 2, ASH)
    for i in range(20):
        a, d = g.uniform(0, TAU), g.uniform(.1, .7)
        x, y, h = math.cos(a) * d, math.sin(a) * d, g.uniform(1.5, 2.3)
        t = (x + math.cos(a) * d * .5 + g.uniform(-.2, .2), y + math.sin(a) * d * .5, .4 + h)
        pole(p, (x, y, .3), t, .028, seed=i, n=5)
        if i % 3 == 0:
            ring(p, (t[0], t[1], t[2] - .05), .09, .02, WOOD, 9)
        if i % 2:
            c = Vector((x, y, .3)).lerp(Vector(t), .75)
            p.box(c + Vector((0, -.05, -.14)), (.08, .015, .34), (PALE, LINEN, "salt_red")[i % 3], (0, g.uniform(-.2, .2), 0), .004)
    p.save("oa_staves")


def oa_roundwin():
    """무너진 담길: 담에서 통째로 빠져 비스듬히 선 둥근 창. 살 여섯 가운데 둘이 떨어졌고 발치에 재가 쌓였다."""
    p = Piece()
    t = .22
    def at(a, r):
        return Vector((math.cos(a) * r, math.sin(a) * r * t, 1.35 + math.sin(a) * r * .97))
    p.tube([at(TAU * k / 28 * .93 + .5, 1.45) for k in range(29)], .24, ABBEY, n=6), p.tube([at(TAU * k / 14, .42) for k in range(15)], .11, ABBEY, n=6)
    for k in range(6):
        if k not in (1, 4):
            a = TAU * k / 6 + .3
            p.tube([at(a, .42), at(a, 1.4)], .085, ABBEY, n=5)
    heap(p, (.3, .2, 0), 1.9, 1.1, .5, ASH, 3)
    for i in range(6):
        stone(p, (-1.9 + i * .75, -.7 - (i % 2) * .35, .1), (.55, .4, .32), i, i * 50, mat=ABBEY)
    p.save("oa_roundwin")


def oa_ashbeds():
    """재 묘지: 몸 대신 재를 부어 둔 네모 돌 틀 넷. 틀 머리마다 이름 대신 등 접시 하나."""
    p, g = Piece(), random.Random(3)
    for i in range(4):
        x, y = -1.5 + (i % 2) * 2.0 + g.uniform(-.05, .05), -.85 + (i // 2) * 1.8
        for s in (-1, 1):
            p.box((x + s * .72, y, .18), (.18, 1.35, .42), ABBEY, (0, 0, 0), .03), p.box((x, y + s * .62, .18), (1.4, .18, .42), ABBEY, (0, 0, 0), .03)
        heap(p, (x, y, .12), .66, .54, .3, ASH, i, nu=14, nv=4)
        p.box((x, y + .8, .42), (.42, .34, .84), ABBEY, (0, 0, 0), .05), p.tube([(x, y + .78, .84), (x, y + .78, .93)], .12, IRON, n=10, taper=1.35)
        if i == 2:
            p.tube([(x + .1, y - .1, .3), (x + .5, y - .5, .55)], .02, WOOD, n=5), p.box((x + .55, y - .55, .58), (.3, .03, .14), WOOD, (0, 0, .8), .01)
    p.save("oa_ashbeds")


def oa_turnbox():
    """문간채: 얼굴을 보지 않고 물건을 주고받던 돌림 통. 담 창에 박힌 나무 통이 반쯤 돌아가 있다."""
    p = Piece()
    p.box((-1.15, 0, 1.15), (.7, .7, 2.3), ABBEY, (0, 0, 0), .06), p.box((1.15, 0, 1.15), (.7, .7, 2.3), ABBEY, (0, 0, 0), .06), p.box((0, 0, 2.5), (3.1, .8, .4), ABBEY, (0, 0, 0), .06), p.box((0, 0, .35), (1.7, .9, .7), ABBEY, (0, 0, 0), .05)
    for z in (.76, 1.5, 2.2):
        p.tube([(0, 0, z - .03), (0, 0, z + .03)], .72, WOOD, n=20)
    for k in range(9):
        a = TAU * k / 14 - .9 + math.pi * .1
        p.box((math.cos(a) * .7, math.sin(a) * .7, 1.48), (.05, .31, 1.44), WOOD, (0, 0, a), .01)
    p.tube([(0, 0, .7), (0, 0, 2.3)], .06, IRON, n=8), jar(p, (-.28, -.32, .79), .16, .36), p.box((.1, -.4, 1.58), (.34, .24, .1), LINEN, (0, 0, .3), .03)
    p.tube([(-1.15, -.36, 1.9), (-1.15, -.5, 1.88)], .02, IRON, n=5), ring(p, (-1.15, -.5, 1.72), .15, .025, IRON, 12)
    p.save("oa_turnbox")


def oa_herbs():
    """뒤뜰 약초밭: 약초를 거꾸로 말리던 틀. 다발 열둘이 바스러졌고 발치에 절구가 놓였다."""
    p, g = Piece(), random.Random(5)
    for x in (-1.5, 1.5):
        pole(p, (x, .5, 0), (x, 0, 2.2), .06, seed=int(x + 3)), pole(p, (x, -.5, 0), (x, 0, 2.2), .06, seed=int(x + 7))
    for y, z in ((0, 2.15), (-.25, 1.25), (.25, 1.25)):
        pole(p, (-1.7, y, z), (1.7, y, z + .02), .035, seed=int(z * 9 + y * 5), cut=False)
    for i in range(12):
        x = -1.35 + (i % 6) * .54
        y, z = (0, 2.12) if i < 6 else (-.25, 1.22)
        k = g.uniform(.5, .72)
        p.tube([(x, y, z), (x, y - .02, z - .16)], .035, ROPE, n=5)
        for j in range(9):
            a = TAU * j / 9
            p.tube([(x, y - .02, z - .12), (x + math.cos(a) * .1, y - .02 + math.sin(a) * .08, z - k * .6), (x + math.cos(a) * .15, y - .02 + math.sin(a) * .12, z - k)], .016, "herb_dry" if i % 3 else "leaf_ash", n=4, taper=1.6)
    p.tube([(.6, -.9, 0), (.6, -.9, .3)], .2, ABBEY, n=10, taper=1.3), p.tube([(.55, -.85, .2), (.75, -1.0, .6)], .045, WOOD, n=6), jar(p, (1.05, -.8, 0), .17, .36), jar(p, (.15, -1.05, 0), .13, .28, lid=LINEN)
    p.save("oa_herbs")


def oa_kneelstep():
    """무너진 순례 계단: 무릎으로 오르던 층계 한 토막. 디딤마다 무릎 자국 둘이 파였고 어긋나 주저앉았다."""
    p = Piece()
    for i in range(5):
        z, y = .16 + i * .3, -1.1 + i * .52
        r = (.02 * (i % 2), .03 * (-1) ** i, .02 * i - .03)
        p.box((.05 * (-1) ** i, y, z), (2.7, .62, .34), ABBEY, r, .05)
        for s in (-.42, .42):
            p.sheet(lambda u, v, s=s, y=y, z=z: Vector((s + math.cos(u * TAU) * .2 * v, y - .06 + math.sin(u * TAU) * .16 * v, z + .192)), 12, 2, GROOVE)
    for s in (-1, 1):
        for i in range(3):
            stone(p, (s * (1.6 + .2 * (i % 2)), -.9 + i * .8, .2 + i * .15), (.6, .7, .5 + i * .3), 10 + i + s, i * 40, mat=ABBEY)
    p.box((-.7, -1.6, .06), (.5, .34, .1), LINEN, (0, 0, .4), .04)
    p.save("oa_kneelstep")


def oa_press():
    """방앗간과 양조장: 짜는 틀. 굵은 나사가 통 위에 걸린 채 굳었고, 흐르던 홈에 마른 자국이 남았다."""
    p = Piece()
    for x in (-1.0, 1.0):
        p.box((x, 0, 1.4), (.28, .34, 2.8), WOOD, (0, 0, 0), .04)
    p.box((0, 0, 2.55), (2.6, .42, .36), WOOD, (0, 0, 0), .04), p.box((0, 0, .2), (2.6, 1.3, .24), WOOD, (0, 0, 0), .04)
    p.tube([(0, 0, 1.35), (0, 0, 3.2)], .13, IRON, n=10)
    p.tube([(math.cos(k * .7) * .15, math.sin(k * .7) * .15, 1.5 + k * .022) for k in range(76)], .03, IRON, n=4)
    p.tube([(-.95, -.25, 1.75), (.95, .25, 1.8)], .05, WOOD, n=6), p.tube([(0, 0, 1.24), (0, 0, 1.38)], .55, WOOD, n=16)
    for k in range(18):
        a = TAU * k / 18
        p.box((math.cos(a) * .66, math.sin(a) * .66, .75), (.05, .18, .85), WOOD, (0, 0, a), .01)
    for z in (.5, 1.0):
        ring(p, (0, 0, z), .7, .03, RUST, 18, "z")
    p.box((0, -.85, .3), (.24, .6, .06), IRON, (.2, 0, 0), .01), p.tube([(0, -1.35, 0), (0, -1.35, .42)], .28, WOOD, n=12, taper=1.12), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .28 * v, -1.35 + math.sin(u * TAU) * .28 * v, .36)), 12, 2, "kp_pool")
    p.save("oa_press")


def oa_waterdivide():
    """계단밭: 층마다 물을 나누던 돌 물받이. 이가 여섯인 턱을 지나 여섯 홈으로 갈리지만 둘만 젖어 있다."""
    p = Piece()
    p.box((0, .7, .5), (2.4, 1.1, .9), ABBEY, (0, 0, 0), .07), p.box((0, .72, .93), (2.0, .75, .05), "kp_pool", (0, 0, 0), 0), p.box((0, 1.2, 1.15), (.5, .5, 1.1), ABBEY, (0, 0, 0), .06), p.box((0, .95, 1.3), (.22, .3, .12), DARK, (0, 0, 0), 0)
    for s in (-1, 1):
        p.box((s * 1.13, .7, 1.02), (.16, 1.1, .2), ABBEY, (0, 0, 0), .03)
    for i in range(7):
        p.box((-1.05 + i * .35, .22, 1.05), (.12, .16, .26), ABBEY, (0, 0, 0), .02)
    for i in range(6):
        x = -.875 + i * .35
        q = x * 1.7
        for s in (-1, 1):
            p.tube([(x + s * .1, .1, .5), (q + s * .1, -.7, .26), (q * 1.12 + s * .1, -1.6, .1)], .055, ABBEY, n=5)
        p.tube([(x, .1, .44), (q, -.7, .2), (q * 1.12, -1.6, .04)], .085, "kp_pool" if i in (1, 4) else ASH, n=5)
    p.save("oa_waterdivide")


def oa_chimney():
    """순례자 여관터: 집은 다 무너지고 굴뚝과 아궁이만 섰다. 솥이 걸린 채, 선반에 그릇 다섯이 그대로다."""
    p = Piece()
    p.box((0, .2, .8), (2.1, 1.1, 1.6), ABBEY, (0, 0, 0), .07), p.box((0, .3, 2.3), (1.2, .85, 1.7), ABBEY, (0, 0, 0), .06), p.box((.03, .3, 3.4), (.85, .7, .7), ABBEY, (.03, .05, 0), .06)
    p.box((0, -.36, .62), (1.2, .1, 1.0), DARK, (0, 0, 0), 0), p.box((0, -.42, 1.28), (1.7, .26, .2), WOOD, (0, 0, 0), .03)
    p.tube([(0, -.42, 1.15), (0, -.42, .85)], .015, IRON, n=4), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .3 * math.sin(.4 + v * 1.4), -.45 + math.sin(u * TAU) * .3 * math.sin(.4 + v * 1.4), .85 - .42 * (1 - v))), 12, 4, IRON)
    for i in range(5):
        p.tube([(-.62 + i * .31, -.45, 1.38), (-.62 + i * .31, -.45, 1.5)], .07, CLAY, n=9, taper=1.4)
    heap(p, (0, -.75, 0), .8, .4, .14, ASH, 5)
    for i in range(7):
        stone(p, (-1.9 + i * .65, .9 + (i % 3) * .2, .15), (.6, .45, .4), 30 + i, i * 60, mat=ABBEY)
    pole(p, (1.3, -.5, 0), (2.3, .7, .8), .08, seed=8)
    p.save("oa_chimney")


# ================================================================ 수도원 탑과 저장고
def oa_oilhoist():
    """나선 계단방: 등 기름을 꼭대기까지 올리던 통 줄. 고리 줄에 매달린 기름통 여섯이 멈춰 있다."""
    p = Piece()
    for z in (.45, 3.2):
        wheel(p, (0, 0, z), .55, "y", WOOD, 6, .06)
    for s in (-1, 1):
        p.box((s * .85, 0, 1.75), (.16, .3, 3.5), WOOD, (0, 0, 0), .03), p.box((s * .85, 0, .08), (.3, 1.1, .16), WOOD, (0, 0, 0), .02)
        p.tube([(s * .55, -.02, .45), (s * .55, -.02, 3.2)], .025, ROPE, n=5)
        for k in range(3):
            z = .85 + k * .85 + (.4 if s > 0 else 0)
            p.tube([(s * .55, -.16, z - .16), (s * .55, -.16, z + .14)], .14, RUST if (k + s) % 2 else IRON, n=9, taper=1.12), ring(p, (s * .55, -.16, z + .2), .1, .014, IRON, 9)
    p.box((0, 0, 3.5), (1.9, .3, .16), WOOD, (0, 0, 0), .02), p.tube([(.0, -.1, 3.2), (.0, -.5, 3.2), (.35, -.5, 3.2)], .035, IRON, n=5)
    p.save("oa_oilhoist")


def oa_sight():
    """바깥 난간: 해가 지나던 길을 재던 겨눔 고리. 큰 고리 둘을 맞추어 보면 빈 하늘만 들어온다."""
    p = Piece()
    p.box((0, .1, .5), (2.6, .5, 1.0), ABBEY, (0, 0, 0), .06), p.box((0, .1, 1.06), (2.8, .66, .14), ABBEY, (0, 0, 0), .04)
    p.tube([(-.6, .1, 1.1), (-.6, .1, 1.7)], .07, ALLOY, n=8), ring(p, (-.6, .1, 2.25), .56, .055, ALLOY, 26, "x"), p.tube([(.75, .1, 1.1), (.75, .1, 1.5)], .06, ALLOY, n=8), ring(p, (.75, .1, 1.72), .24, .04, ALLOY, 18, "x")
    p.tube([(-.6, .1, 2.25), (.75, .1, 1.72)], .012, IRON, n=4)
    for k in range(13):
        a = math.pi * k / 12
        p.box((-.6, .1 + math.cos(a) * .66, 2.25 + math.sin(a) * .66), (.05, .025, .12 if k % 3 else .2), ALLOY, (-a + math.pi / 2, 0, 0), 0)
    for k in range(7):
        p.box((-1.0 + k * .33, -.24, 1.08), (.03, .1, .02), GROOVE, (0, 0, 0), 0)
    p.save("oa_sight")


def oa_basketline():
    """끊긴 다리: 다리가 끊긴 뒤 건너편과 바구니로 주고받던 줄. 줄은 한쪽만 매여 허공으로 처졌다."""
    p = Piece()
    for s in (-1, 1):
        pole(p, (s * .7, .5, 0), (0, .3, 2.5), .085, seed=s + 2)
    pole(p, (0, 1.6, 0), (0, .3, 2.5), .085, seed=6), wheel(p, (0, .05, 2.25), .3, "x", WOOD, 5, .045)
    p.tube([(0, -.25, 2.2), (.1, -1.0, 1.5), (.15, -1.7, .7), (.1, -2.2, .08), (.5, -2.4, .05)], .03, ROPE, n=5), p.tube([(0, .35, 2.25), (0, .9, 1.2), (.1, 1.3, .3)], .03, ROPE, n=5)
    c = (.12, -1.35, .62)
    p.tube([(c[0], c[1], c[2]), (c[0], c[1], c[2] + .36)], .34, "tent_rope", n=12, taper=1.15)
    for k in range(3):
        ring(p, (c[0], c[1], c[2] + .03 + k * .15), .36 + k * .02, .026, WOOD, 14, "z")
    p.tube([(c[0] - .35, c[1], c[2] + .36), (c[0], c[1] + .02, c[2] + .75), (c[0] + .35, c[1], c[2] + .36)], .025, ROPE, n=4), p.box((c[0], c[1], c[2] + .38), (.3, .22, .14), LINEN, (0, .1, .4), .04)
    stone(p, (-.9, .9, .3), (.8, .7, .6), 12, 20, mat=ABBEY), stone(p, (1.0, 1.2, .2), (.7, .6, .45), 13, 50, mat=ABBEY)
    p.save("oa_basketline")


def oa_ashsled():
    """저장고 현관: 재 단지를 실어 나르던 썰매. 단지 여섯 가운데 하나가 굴러 깨지며 재를 쏟았다."""
    p = Piece()
    for x in (-.55, .55):
        p.tube([(x, 1.2, .08), (x, -1.0, .08), (x, -1.45, .3), (x, -1.55, .55)], .07, WOOD, n=6)
    for k in range(6):
        p.box((0, 1.0 - k * .38, .24), (1.4, .28, .07), WOOD, (0, 0, .02 * (-1) ** k), .01)
    for i in range(5):
        jar(p, (-.33 + (i % 2) * .66, .8 - (i // 2) * .75, .28), .3, .72, lid=ABBEY if i != 3 else None)
    p.sheet(lambda u, v: Vector((1.5 + math.cos(u * TAU * .7) * .3 * (.6 + .4 * math.sin(v * 3)), -.6 - .35 + v * .7, .28 + math.sin(u * TAU * .7) * .28)), 10, 5, CLAY), heap(p, (1.75, -.95, 0), .75, .5, .16, ASH, 6)
    p.tube([(-.55, -1.5, .5), (0, -1.9, .3), (.55, -1.5, .5)], .028, ROPE, n=5), p.tube([(0, -1.9, .3), (.1, -2.5, .05)], .028, ROPE, n=5)
    p.save("oa_ashsled")


def oa_sealedstack():
    """봉인된 곳간: 줄로 묶고 밀랍 패를 매단 궤 더미. 누가 한 궤의 줄만 잘라 뚜껑을 조금 밀어 두었다."""
    p = Piece()
    for i, (x, y, z, s, a) in enumerate(((-.8, .2, 0, (1.3, .9, .8), .05), (.75, .15, 0, (1.4, .9, .75), -.06), (-.05, .25, .8, (1.35, .85, .7), .1), (1.95, -.35, 0, (.9, .8, .6), .5))):
        p.box((x, y, z + s[2] / 2), s, WOOD, (0, 0, a), .03)
        if i == 3:
            p.box((x + .15, y - .12, z + s[2] + .06), (s[0] + .06, s[1] + .06, .09), WOOD, (.05, .06, a + .25), .02), p.box((x, y, z + s[2] + .005), (s[0] * .85, s[1] * .8, .01), DARK, (0, 0, a), 0), p.tube([(x - .5, y - .5, .05), (x - .8, y - .7, .03), (x - .4, y - .9, .03)], .022, ROPE, n=4)
            continue
        for k in (-.3, .3):
            c, sn = math.cos(a), math.sin(a)
            p.box((x + c * s[0] * k, y + sn * s[0] * k, z + s[2] / 2), (.045, s[1] + .05, s[2] + .05), ROPE, (0, 0, a), .01)
            q = (x + c * s[0] * k + sn * (s[1] / 2 + .05), y + sn * s[0] * k - c * (s[1] / 2 + .05), z + s[2] * .55)
            p.tube([q, (q[0] + .01 * sn, q[1] - .05, q[2])], .13, "salt_red", n=10), p.box((q[0], q[1] - .06, q[2]), (.05, .02, .14), GROOVE, (0, .5, 0), 0)
    p.save("oa_sealedstack")


def oa_namedrum():
    """명부 방: 이름 패를 꿰어 돌려 보던 통. 층층이 걸린 얇은 패 수백 장 가운데 한 줄이 통째로 뽑혔다."""
    p, g = Piece(), random.Random(15)
    p.tube([(0, 0, 0), (0, 0, .2)], .7, ABBEY, n=14, taper=.9), p.tube([(0, 0, .2), (0, 0, 2.6)], .09, IRON, n=8)
    for r in range(5):
        z = .5 + r * .45
        ring(p, (0, 0, z + .36), .62, .03, IRON, 20, "z")
        for k in range(22):
            if r == 2 and 12 < k < 20:
                continue
            a = TAU * k / 22
            p.box((math.cos(a) * .7, math.sin(a) * .7, z + .16 + g.uniform(-.012, .012)), (.22, .02, .32), PALE if (k * 7 + r) % 5 else ALLOY, (g.uniform(-.12, .12), 0, a + g.uniform(-.15, .15)), .004)
    p.tube([(0, 0, 2.6), (0, 0, 2.72)], .5, WOOD, n=16, taper=.8)
    for k in range(4):
        a = TAU * k / 4 + .4
        p.tube([(math.cos(a) * .4, math.sin(a) * .4, 2.66), (math.cos(a) * .85, math.sin(a) * .85, 2.66)], .035, WOOD, n=5)
    for k in range(6):
        p.box((-.4 + k * .2, -1.1 + g.uniform(-.2, .2), .03), (.22, .32, .02), PALE, (g.uniform(-.1, .1), g.uniform(-.1, .1), g.uniform(0, 3)), .004)
    p.save("oa_namedrum")


def oa_wellfall():
    """우물 밑: 위에서 떨어진 두레박 다섯과 끊어진 줄, 소원 삼아 던진 얇은 판돈이 물웅덩이에 가라앉았다."""
    p, g = Piece(), random.Random(16)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * v * (1.75 + .25 * math.sin(u * 19)), math.sin(u * TAU) * v * (1.25 + .2 * math.sin(u * 13 + 1)), .03)), 26, 2, "kp_pool")
    for i, (x, y, a, r) in enumerate(((-.9, .3, .4, 1.2), (.1, .7, 2.2, 1.45), (.95, .2, 4.0, 1.3), (-.2, -.3, 5.2, 1.5), (1.5, .9, 1.0, 0))):
        d = Vector((math.cos(a) * math.sin(r), math.sin(a) * math.sin(r), math.cos(r)))
        c = Vector((x, y, .24 if r else 0))
        p.tube([c, c + d * .46], .21, WOOD, n=11, taper=1.2), p.tube([c + d * .455, c + d * .47], .225, DARK, n=11)
        for t in (.1, .36):
            q = c + d * t
            p.tube([q, q + d * .04], .225 + t * .08, RUST, n=11)
    p.tube([(-.2, .2, .06), (.4, .0, .08), (.6, -.6, .06), (-.3, -.9, .06), (-1.1, -.5, .06), (-1.3, .4, .06)], .032, ROPE, n=5), p.tube([(.3, .9, .1), (.2, .8, 1.6), (.22, .8, 3.0)], .032, ROPE, n=5, taper=.7)
    for k in range(22):
        a, d = g.uniform(0, TAU), g.uniform(.2, 1.2)
        p.tube([(math.cos(a) * d * 1.2, math.sin(a) * d * .85, .035), (math.cos(a) * d * 1.2, math.sin(a) * d * .85, .05)], .05, ALLOY, n=7)
    for i in range(6):
        a = TAU * i / 6 + .3
        stone(p, (math.cos(a) * 2.0, math.sin(a) * 1.5, .15), (.6, .5, .45), 40 + i, i * 60, mat=BLACK)
    p.save("oa_wellfall")


# ================================================================ 망명 성채
def oa_drying():
    """군사 숙소: 젖은 갑옷을 말리는 쇠 화덕. 둘레 틀에 겉옷과 장갑, 가죽끈을 걸었다."""
    p = Piece()
    p.tube([(0, 0, .25), (0, 0, 1.1)], .36, IRON, n=12), p.tube([(0, 0, 1.1), (0, 0, 1.3)], .36, IRON, n=12, taper=.5), p.tube([(0, .05, 1.3), (0, .05, 2.6), (0, .35, 2.9)], .1, IRON, n=8), p.box((0, -.34, .6), (.3, .06, .26), "ember_heart", (0, 0, 0), .01), p.box((-.24, -.42, .6), (.05, .26, .32), IRON, (0, 0, .3), .01)
    for a in (.8, 2.4, 3.9):
        p.tube([(math.cos(a) * .3, math.sin(a) * .3, 0), (math.cos(a) * .3, math.sin(a) * .3, .3)], .03, IRON, n=5)
    for s in (-1, 1):
        for y in (-.5, .6):
            pole(p, (s * 1.05, y, 0), (s * 1.05, y, 1.5), .04, seed=int(y * 9 + s + 9))
        pole(p, (s * 1.05, -.6, 1.46), (s * 1.05, .7, 1.48), .035, seed=s + 4, cut=False)
        for k in range(3):
            y = -.38 + k * .42
            p.sheet(lambda u, v, y=y, s=s, k=k: Vector((s * 1.05 + (.07 if v > .5 else -.07) * (1 if abs(v - .5) > .1 else 0), y + (u - .5) * .36, 1.5 - abs(v - .5) * 2 * (.75 + .15 * (k % 2)))), 6, 8, ("levy_cloth", "banner_cloth", "hide")[k])
    p.save("oa_drying")


def oa_measurejar():
    """곳간: 겨울 몫을 재는 큰 독 셋. 배에 다달이 줄어든 금을 새겼고 마지막 금이 바닥에 가깝다."""
    p = Piece()
    for i, x in enumerate((-1.15, 0, 1.1)):
        h = 1.55 - .12 * i
        jar(p, (x, .1 * (i % 2), 0), .54, h, lid=WOOD if i != 1 else None)
        for k in range(7 - i):
            z = h * (.72 - k * .085)
            p.box((x + .1, .1 * (i % 2) - .545 + abs(k - 3) * .012, z), (.3 if k % 3 else .44, .04, .025), GROOVE, (0, 0, 0), 0)
    p.tube([(.05, -.2, 1.3), (.2, -.45, 1.75)], .025, WOOD, n=5), p.tube([(.75, -.75, 0), (.75, -.75, .2)], .16, WOOD, n=10, taper=1.15), p.box((-.5, -.75, .16), (.6, .42, .32), "sack_linen", (0, 0, .2), .12)
    p.save("oa_measurejar")


# ================================================================ 들판 둘
def oa_tollpost():
    """끊긴 상단길: 상단마다 지난 날을 매듭지어 걸던 기둥. 끈 매듭이 촘촘하다가 위쪽에서 뚝 끊긴다."""
    p, g = Piece(), random.Random(19)
    pole(p, (0, 0, -.2), (.1, .02, 3.4), .13, seed=4), stone(p, (0, 0, .15), (1.2, 1.0, .45), 50, 10)
    for s, z in ((-1, 3.0), (1, 2.55), (-1, 2.1)):
        p.tube([(0, 0, z), (s * 1.15, -.04, z + .08)], .045, WOOD, n=6)
        for k in range(6 if z < 2.9 else 2):
            x, ln = s * (.25 + k * .16), g.uniform(.5, .95)
            p.tube([(x, -.05, z + .03), (x + g.uniform(-.04, .04), -.07, z - ln)], .016, ROPE, n=4)
            for j in range(int(ln / .13)):
                p.box((x, -.06, z - .1 - j * .13), (.06, .05, .05), (ROPE, "salt_red", PALE)[(j + k) % 3], (.5, .5, 0), .01)
    p.box((.35, -.75, .22), (.9, .6, .4), WOOD, (0, .15, .4), .03), p.box((.2, -.8, .46), (.95, .62, .06), WOOD, (0, .5, .4), .02)
    for k in range(3):
        p.tube([(-1.0 + k * .22, -.7, .1), (-.7 + k * .22, -.1, .12)], .1, ("levy_cloth", "hide", "tent_cloth")[k], n=8)
    p.save("oa_tollpost")


def oa_signalmast():
    """하늬재 선발대: 여왕의 선발대가 성채에 소식을 보내는 접는 등대. 가리개 셋으로 빛을 끊어 말한다."""
    p = Piece()
    for k in range(3):
        a = TAU * k / 3 + .5
        pole(p, (math.cos(a) * .95, math.sin(a) * .95, 0), (0, 0, 2.0), .05, seed=k)
    p.tube([(0, 0, 1.7), (0, 0, 3.1)], .05, IRON, n=7), p.box((0, 0, 3.15), (.5, .4, .05), IRON, (0, 0, 0), .01), p.box((0, 0, 3.75), (.56, .46, .07), IRON, (0, 0, 0), .02), p.tube([(0, 0, 3.2), (0, 0, 3.6)], .12, "ember_heart", n=8)
    for x in (-.24, .24):
        for y in (-.19, .19):
            p.box((x, y, 3.45), (.035, .035, .56), IRON, (0, 0, 0), 0)
    for k in range(3):
        p.box((0, -.3 - k * .05, 3.3 + k * .16), (.5, .03, .13), IRON, (.9, 0, 0), .005)
    p.tube([(.27, -.25, 3.4), (.45, -.3, 2.4), (.4, -.35, 1.2)], .016, ROPE, n=4)
    p.box((-.85, -.7, .25), (.75, .5, .5), WOOD, (0, 0, .3), .03), p.box((-.85, -.7, .52), (.5, .36, .03), PALE, (0, 0, .5), .005), p.tube([(-.6, -.6, .52), (-.6, -.6, .7)], .05, IRON, n=7)
    p.save("oa_signalmast")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("oa_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
