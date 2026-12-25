"""사슬 황무지(r3)에만 있는 물건(12-24, 기획서 29 「찢어지는 협곡을 사슬로 묶은 곳」).

땅이 해마다 한 뼘씩 벌어진다. 고대 사람은 벼랑끼리 사슬을 걸어 버티게 했고, 지금은 약탈단이 그 사슬에 사람과 짐을 매단다.
벼랑은 층층이 갈라진 검붉은 바위이고 갈라진 틈으로 주황 광맥이 드러난다. 풀·물·흰 돌은 없다. 앞은 -Y, 당겨지는 쪽은 +X.

    python3 tools/assets/canyon_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import CLOTH, Piece, ROPE, Vector, heap, noise, pole, stone  # noqa: E402

ROCK, VEIN, RUST, IRON, WOOD, OLD, DUST = "canyon_rock", "canyon_vein", "chain_rust", "iron_dark", "ruin_wood", "wood_torn", "canyon_dust"
RING, GLOW, DARK, HIDE, SALT, BOARD = "ring_stone", "rune_groove_glow", "den_dark", "hide", "salt_red", "parchment"


# ---------------------------------------------------------------- 손
def crag(p, at, size, seed, veins=0, lean=(0, 0), nu=30, nv=16):
    """층진 벼랑 덩이: 가로로 갈라진 켜가 들쭉날쭉 나오고, 세로로 찢긴 골이 있다. veins = 골에 드러난 광맥 수."""
    g = random.Random(seed)
    at, (w, d, h) = Vector(at), size
    lay = []
    z = 0.0
    while z < 1.0:                                                     # 켜의 두께와 나온 정도
        t = g.uniform(.07, .19)
        lay.append((z, z + t, g.uniform(-.12, .13)))
        z += t
    cut = [g.uniform(0, math.tau) for _ in range(5)]

    def shape(a, v):
        push = next((q for lo, hi, q in lay if lo <= v < hi), 0)
        sq = lambda c: math.copysign(abs(c) ** .55, c)
        n = noise.noise(Vector((math.cos(a) * 2.2 + seed, math.sin(a) * 2.2, v * 2.4))) * .16 + noise.noise(Vector((math.cos(a) * 6 + seed, math.sin(a) * 6, v * 9))) * .06
        rip = sum(max(0, math.cos(a - c)) ** 60 for c in cut) * .16
        k = 1 + push + n - rip - .16 * v
        return at + Vector((sq(math.cos(a)) * w / 2 * k + lean[0] * v, sq(math.sin(a)) * d / 2 * k + lean[1] * v, -.7 + (h + .7) * v))
    p.sheet(lambda u, v: shape(u * math.tau, v), nu, nv, ROCK)

    def cap(u, v):                                                     # 갈라진 윗면
        q = shape(u * math.tau, .999)
        c = at + Vector((lean[0], lean[1], h * (.97 + .05 * noise.noise(Vector((u * 5, v * 3, seed))))))
        return c.lerp(q, v)
    p.sheet(cap, nu, 3, ROCK)
    for i in range(veins):                                             # 앞면 골을 타고 오르는 광맥
        a0 = -math.pi / 2 + g.uniform(-1.0, 1.0)
        v0, v1 = g.uniform(.0, .25), g.uniform(.55, .95)
        pts = [shape(a0 + .22 * math.sin(k * 1.7 + i) + .05 * k, v0 + (v1 - v0) * k / 8) + Vector((0, -.03, 0)) for k in range(9)]
        p.tube(pts, g.uniform(.09, .17), VEIN, n=5, taper=.45)
        for k in (3, 5):
            q = pts[k]
            p.tube([q, q + Vector((g.choice((-1, 1)) * g.uniform(.5, 1.1), -.05, g.uniform(.2, .8)))], .06, VEIN, n=4, taper=.3)
    return shape


def link(p, c, d, up, L, r, mat=RUST):
    """사슬 고리 하나(길쭉한 고리)."""
    c, d, up = Vector(c), Vector(d).normalized(), Vector(up).normalized()
    pts = []
    k = 12 if L > .8 else 8 if L > .45 else 6                           # 작은 고리는 화면에서 몇 점뿐이라 면을 줄인다
    for i in range(k + 1):
        a = math.tau * i / k
        pts.append(c + d * (math.cos(a) * L * .5 + math.copysign(L * .12, math.cos(a)) * (abs(math.cos(a)) > .3)) + up * math.sin(a) * L * .34)
    p.tube(pts, r, mat, n=6 if L > .8 else 4 if L > .45 else 3)


def chain(p, pts, L, r, mat=RUST):
    """pts를 따라 이어진 사슬. 고리가 번갈아 눕고 선다."""
    pts = [Vector(q) for q in pts]
    seg = [(b - a).length for a, b in zip(pts, pts[1:])]
    n = max(1, round(sum(seg) / (L * .92)))
    for i in range(n):
        s = (i + .5) / n * sum(seg)
        k = 0
        while k < len(seg) - 1 and s > seg[k]:
            s -= seg[k]
            k += 1
        c, d = pts[k].lerp(pts[k + 1], s / seg[k]), (pts[k + 1] - pts[k]).normalized()
        side = d.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > .1 else Vector((1, 0, 0))
        link(p, c, d, side if i % 2 else side.cross(d), L * 1.25, r, mat)


def sag(a, b, drop, n=8):
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, i / n) - Vector((0, 0, drop * math.sin(math.pi * i / n))) for i in range(n + 1)]


# ---------------------------------------------------------------- 벼랑
def cn_wall_a():
    """벼랑 면 가: 폭 10m, 높이 8m. 층진 바위 둘이 어긋나 겹치고 발치에 떨어진 켜가 쌓였다."""
    p, g = Piece(), random.Random(1)
    crag(p, (-2.2, .5, 0), (6.4, 4.0, 8.2), 11, 2, (.5, .5)), crag(p, (3.0, .2, 0), (5.2, 3.6, 6.4), 12, 1, (.4, .4)), crag(p, (.8, -1.5, 0), (2.8, 1.8, 2.6), 13, 0, nu=18, nv=9)
    for i in range(6):
        stone(p, (g.uniform(-4.5, 4.5), g.uniform(-3.0, -1.9), .1), (g.uniform(.7, 1.5), g.uniform(.6, 1.0), g.uniform(.3, .6)), i, g.uniform(0, 90), mat=ROCK)
    p.save("cn_wall_a")


def cn_wall_b():
    """벼랑 면 나: 광맥이 크게 드러난 골. 가운데가 찢어져 안쪽이 주황으로 탄다."""
    p, g = Piece(), random.Random(2)
    crag(p, (-3.0, .4, 0), (4.6, 4.2, 9.0), 21, 2, (.9, .4)), crag(p, (2.6, .4, 0), (5.0, 4.0, 7.6), 22, 2, (.7, .4))
    for i in range(5):                                                 # 찢어진 틈 속의 광맥 덩이
        z = .3 + i * 1.25
        p.tube([(-.5 + .1 * i, .5, z - .5), (-.25 + .12 * i, -.15, z + .2), (-.1 + .15 * i, .3, z + 1.1)], .34 - i * .04, VEIN, n=6, taper=.7)
    heap(p, (0, -1.9, -.05), 2.6, 1.2, .5, DUST, 23)
    for i in range(5):
        stone(p, (g.uniform(-2, 2), g.uniform(-2.6, -1.6), .25), (g.uniform(.4, .8), .5, .4), 30 + i, g.uniform(0, 90), mat=VEIN if i == 2 else ROCK)
    p.save("cn_wall_b")


def cn_wall_c():
    """벼랑 면 다: 낮게 무너진 켜. 판처럼 떨어져 비스듬히 기댔다."""
    p, g = Piece(), random.Random(3)
    crag(p, (-1.0, .9, 0), (8.4, 3.0, 5.0), 31, 1, (.5, .4))
    for i in range(4):
        p.box((-3.2 + i * 2.1, -1.0 - .3 * (i % 2), .75), (1.9, .38, 2.5), ROCK, (math.radians(-28 - i * 4), math.radians(g.uniform(-8, 8)), g.uniform(-.25, .25)), .09)
    heap(p, (.4, -1.8, -.05), 3.8, 1.3, .5, DUST, 33)
    p.save("cn_wall_c")


def cn_stack():
    """외따로 남은 바위 기둥: 사슬이 허리를 감았고, 감긴 데서 갈라졌다."""
    p = Piece()
    shape = crag(p, (0, 0, 0), (3.6, 3.2, 7.4), 41, 2, (.9, 0))
    for z, r in ((3.4, .13), (4.1, .13)):
        ring = [shape(math.tau * i / 16, z / 8.1) for i in range(17)]
        chain(p, [Vector((q.x * 1.04, q.y * 1.04, z + .16 * math.sin(i))) for i, q in enumerate(ring)], .62, .085)
    p.save("cn_stack")


# ---------------------------------------------------------------- 사슬
def cn_bigchain():
    """고대 사슬 한 토막: 고리 하나가 어른 키보다 크다. 벼랑에서 떨어져 길에 누웠고 흙이 반을 덮었다. 길이 12m."""
    p, g = Piece(), random.Random(5)
    for i in range(6):
        x = -5.0 + i * 2.0
        up = Vector((0, .25, 1)) if i % 2 else Vector((0, 1, .18))
        c = Vector((x, .3 * math.sin(i * 1.3), .72 if i % 2 else .3))
        pts = []
        for k in range(17):
            a = math.tau * k / 16
            pts.append(c + Vector((1, .1 * math.sin(i), 0)) * (math.cos(a) * 1.25) + up.normalized() * math.sin(a) * .85)
        p.tube(pts, .23, RUST, n=8)
    for i in range(3):
        heap(p, (-4 + i * 3.6, .1, -.08), 1.7, 1.2, .42, DUST, 50 + i)
    p.save("cn_bigchain")


def cn_anchor():
    """사슬을 문 고대 닻돌: 검은 판돌 셋이 사슬 끝을 물고 벼랑 쪽으로 당겨진다."""
    p = Piece()
    for i, (x, r) in enumerate(((-1.0, 9), (0, -4), (1.0, 6))):
        p.box((x, .2, 1.5), (.62, 2.0, 3.9), RING, (math.radians(-14), 0, math.radians(r)), .08)
    for z in (.9, 1.6, 2.3):
        p.box((0, -.86 + z * .24, z), (2.7, .05, .07), GLOW if z == 1.6 else "menhir_groove", (0, 0, 0), .01)
    chain(p, [(0, -.6, 2.6), (.6, .9, 3.1), (1.8, 3.4, 3.8), (3.0, 5.2, 4.9)], .95, .13)
    for i in range(5):
        stone(p, (-2 + i, -1.3 + .3 * (i % 2), .1), (.8, .6, .4), i, i * 33, mat=ROCK)
    p.save("cn_anchor")


def cn_bridge():
    """줄 다리: 길이 12m, 바닥 4m 위. 사슬 넷에 널을 매달았고 가운데가 처졌다. 양 끝은 바위 턱에 박은 버팀목."""
    p, g = Piece(), random.Random(7)
    for y in (-.85, .85):
        chain(p, sag((-6, y, 5.2), (6, y, 5.2), 1.0), .5, .05), chain(p, sag((-6, y, 4.1), (6, y, 4.1), .85), .5, .055)
        for i in range(1, 9):
            x = -6 + i * 12 / 9
            q = math.sin(math.pi * i / 9)
            p.tube([(x, y, 5.2 - q), (x, y, 4.1 - .85 * q)], .025, RUST, n=4)
        for x in (-6, 6):
            pole(p, (x * 1.02, y * 1.15, -.4), (x, y, 5.7), .15, seed=int(x + y * 3))
    for i in range(25):
        if i in (9, 10, 17):
            continue
        x = -5.8 + i * .483
        p.box((x, g.uniform(-.06, .06), 4.12 - .85 * math.sin(math.pi * (x + 6) / 12)), (.36, 1.9, .06), OLD if i % 4 == 0 else WOOD, (g.uniform(-.05, .05), g.uniform(-.09, .09), g.uniform(-.06, .06)), .01)
    for x in (-6.6, 6.6):
        crag(p, (x, 0, 0), (1.9, 3.0, 4.0), int(x * 3) + 60, 0, nu=16, nv=8)
    p.save("cn_bridge", both=(WOOD,))


def cn_bridge_cut():
    """잘린 줄: 버팀목 하나와 거기서 늘어진 사슬. 끝 고리는 톱으로 반듯하게 잘렸다."""
    p, g = Piece(), random.Random(8)
    for y in (-.85, .85):
        pole(p, (0, y * 1.15, -.4), (-.25, y, 4.6), .16, seed=int(y * 9))
        chain(p, [(-.2, y, 4.2), (.7, y * 1.1, 2.4), (1.3, y * 1.2, .5), (2.6, y * 1.5, .12), (4.0, y * 1.2, .1)], .42, .055)
    pole(p, (-.2, -1.1, 3.9), (-.25, 1.1, 3.9), .12, seed=80)
    for i in range(7):
        x = .5 + i * .55
        p.box((x, g.uniform(-.3, .3), max(.08, 2.7 - i * .75)), (.36, 1.8, .06), WOOD, (g.uniform(-.3, .3), math.radians(62 if i < 4 else 6), g.uniform(-.4, .4)), .01)
    crag(p, (-1.3, 0, 0), (2.0, 3.0, 2.6), 81, 0, nu=16, nv=8)
    p.save("cn_bridge_cut", both=(WOOD,))


def cn_winch():
    """줄을 감는 틀(줄지기의 것): 누운 통에 사슬이 감겼고 손잡이 넷. 한쪽 끝에 이은 자리를 표시한 헝겊."""
    p, g = Piece(), random.Random(9)
    for x in (-1.0, 1.0):
        pole(p, (x, -.7, -.2), (x, 0, 1.35), .1, seed=int(x)), pole(p, (x, .7, -.2), (x, 0, 1.35), .1, seed=int(x) + 4)
    p.tube([(-1.25, 0, 1.15), (1.25, 0, 1.15)], .26, WOOD, n=10)
    for i in range(7):
        x = -.72 + i * .24
        chain(p, [(x, math.cos(a) * .36, 1.15 + math.sin(a) * .36) for a in (math.tau * k / 8 for k in range(9))], .3, .035)
    for a in range(4):
        t = math.tau * a / 4 + .4
        p.tube([(1.3, 0, 1.15), (1.3, math.cos(t) * .8, 1.15 + math.sin(t) * .8)], .045, WOOD, n=5)
    chain(p, [(.2, -.35, 1.1), (.5, -1.2, .4), (1.0, -2.0, .1), (2.0, -2.4, .08)], .36, .045)
    p.sheet(lambda u, v: Vector((.5 + (u - .5) * .24, -1.22 - .1 * v, .5 - .5 * v)), 2, 4, "levy_cloth")
    p.save("cn_winch", both=("levy_cloth",))


# ---------------------------------------------------------------- 사슬 성채와 장터
def cn_cage():
    """매단 우리: 벼랑에서 뻗은 들보 끝 사슬에 걸려 있다. 바닥은 닳았고 문에 값을 적은 판자."""
    p, g = Piece(), random.Random(10)
    pole(p, (0, 1.6, -.4), (0, 1.3, 5.2), .19, seed=1), pole(p, (0, 1.5, 4.9), (0, -1.5, 5.1), .15, seed=2), pole(p, (0, 1.35, 3.4), (0, -.2, 4.9), .1, seed=3)
    chain(p, [(0, -1.2, 4.9), (.05, -1.2, 3.3)], .34, .045)
    for z, r in ((3.2, .3), (2.9, .85), (1.1, .85)):
        p.tube([(math.cos(a) * r, -1.2 + math.sin(a) * r, z) for a in (math.tau * k / 14 for k in range(15))], .05, IRON, n=5)
    for i in range(12):
        a = math.tau * i / 12
        x, y = math.cos(a), math.sin(a)
        p.tube([(x * .3, -1.2 + y * .3, 3.2), (x * .85, -1.2 + y * .85, 2.9), (x * .85, -1.2 + y * .85, 1.1)], .028, IRON, n=4)
    p.sheet(lambda u, v: Vector((math.cos(u * math.tau) * .84 * v, -1.2 + math.sin(u * math.tau) * .84 * v, 1.12)), 12, 2, WOOD)
    p.box((.1, -2.1, 2.0), (.5, .04, .34), BOARD, (0, .1, 0), .01)
    p.save("cn_cage", both=(WOOD,))


def cn_house():
    """사슬에 매달린 집(약탈단의 거처): 벼랑 앞 선반 위에 널로 짠 상자 집, 네 귀가 사슬로 위 바위에 걸렸다. 밑은 광맥 불빛에 그을었다."""
    p, g = Piece(), random.Random(11)
    crag(p, (0, 2.2, 0), (7.0, 3.2, 7.6), 110, 1, (.3, .2))
    for x in (-2.4, 0, 2.4):
        pole(p, (x, .4, 1.2), (x, -2.2, 2.3), .15, seed=int(x) + 9)
    for i in range(12):
        p.box((-2.75 + i * .5, -.75, 2.45), (.46, 3.3, .09), WOOD if i % 3 else OLD, (0, 0, g.uniform(-.03, .03)), .01)
    for side in (-1, 1):
        for i in range(6):
            p.box((side * 2.3, -1.9 + i * .5, 3.55), (.08, .47, 2.1), WOOD, (0, g.uniform(-.03, .03), 0), .01)
    for i in range(9):
        if i in (4, 5):
            continue
        p.box((-2.05 + i * .5, -2.0, 3.55 - (.2 if i == 7 else 0)), (.46, .08, 2.1 - (.4 if i == 7 else 0)), OLD if i % 4 == 0 else WOOD, (0, 0, g.uniform(-.03, .03)), .01)
    p.box((.25, -1.3, 3.5), (.95, .05, 2.0), DARK, (0, 0, 0), .0)
    p.sheet(lambda u, v: Vector(((u - .5) * 5.6, -2.7 + v * 3.6, 4.65 + .75 * v + .12 * math.sin(u * 18) + .1 * math.sin(v * 6 + u * 4))), 16, 6, HIDE)
    for x in (-2.5, 2.5):
        chain(p, [(x, -2.3, 2.5), (x * 1.05, -2.3, 4.7), (x * .8, .6, 7.3)], .4, .055)
    for i in range(5):                                                 # 오르는 발판
        p.box((2.9 + i * .1, -2.6 - i * .5, 2.1 - i * .48), (1.1, .4, .09), OLD, (0, 0, .1), .01)
        pole(p, (2.9 + i * .1, -2.6 - i * .5, -.2), (2.9 + i * .1, -2.6 - i * .5, 2.1 - i * .48), .07, seed=i + 20)
    p.save("cn_house", both=(HIDE,))


def cn_gate():
    """사슬 성채의 문: 두 바위 어깨 사이에 고대 사슬 넷을 엇걸고, 아래만 끊어 사람이 지난다. 폭 12m."""
    p, g = Piece(), random.Random(12)
    crag(p, (-6.6, .2, 0), (4.4, 4.4, 10.0), 121, 2, (1.2, 0)), crag(p, (6.6, .2, 0), (4.4, 4.4, 9.2), 122, 2, (-1.1, 0))
    for a, b, d in (((-5.2, -.6, 8.6), (5.2, -.4, 6.4), .6), ((-5.2, -.2, 6.2), (5.4, -.6, 8.4), .7), ((-5.0, -.5, 7.4), (5.0, -.5, 7.2), 1.3)):
        chain(p, sag(a, b, d), 1.15, .16)
    for x, z in ((-2.6, 5.6), (.4, 5.2), (2.9, 5.9)):                  # 드리운 끊긴 사슬과 빈 쇠고랑
        chain(p, [(x, -.5, z), (x + .05, -.5, z - 1.5)], .4, .055)
        p.tube([(x + math.cos(a) * .2, -.5, z - 1.75 + math.sin(a) * .2) for a in (math.tau * k / 10 for k in range(11))], .04, IRON, n=5)
    for x in (-4.0, 4.0):
        for i in range(4):
            pole(p, (x + i * .16 - .3, -1.0 - .4 * i, -.2), (x * .92 + i * .1, -1.9 - .5 * i, 2.3), .08, seed=int(x) * 3 + i)
    p.save("cn_gate")


def cn_stall():
    """장터 좌판: 사람과 룬을 같은 저울에 달아 판다. 저울 한쪽엔 쇠고랑, 다른 쪽엔 검은 룬 돌."""
    p, g = Piece(), random.Random(13)
    for x in (-1.5, 1.5):
        pole(p, (x, -.6, -.2), (x, -.6, 2.3), .07, seed=int(x * 3)), pole(p, (x, .9, -.2), (x, .9, 2.7), .07, seed=int(x * 3) + 1)
    p.sheet(lambda u, v: Vector(((u - .5) * 3.7, -1.1 + v * 2.3, 2.25 + .45 * v - .28 * math.sin(math.pi * u) + .05 * math.sin(u * 20))), 14, 5, HIDE)
    for i in range(6):
        p.box((-1.25 + i * .5, 0, .82), (.46, 1.1, .07), WOOD if i % 3 else OLD, (0, 0, g.uniform(-.03, .03)), .01)
    for x in (-1.2, 1.2):
        p.box((x, 0, .38), (.14, .9, .8), OLD, (0, 0, 0), .01)
    p.tube([(0, -.1, .85), (0, -.1, 1.75)], .035, IRON, n=5), p.tube([(-.62, -.1, 1.62), (.62, -.1, 1.8)], .028, IRON, n=5)
    for s, z in ((-1, 1.62), (1, 1.8)):
        for k in range(3):
            a = math.tau * k / 3
            p.tube([(s * .62, -.1, z), (s * .62 + math.cos(a) * .2, -.1 + math.sin(a) * .2, z - .45)], .01, IRON, n=3)
        p.sheet(lambda u, v, s=s, z=z: Vector((s * .62 + math.cos(u * math.tau) * .22 * v, -.1 + math.sin(u * math.tau) * .22 * v, z - .5 + .06 * v * v)), 10, 2, IRON)
    stone(p, (.62, -.1, 1.38), (.2, .18, .16), 7, 20, mat=RING)
    p.tube([(-.62 + math.cos(a) * .13, -.1, 1.24 + math.sin(a) * .13) for a in (math.tau * k / 10 for k in range(11))], .03, RUST, n=5)
    for i in range(5):
        stone(p, (-1.1 + i * .22, .2 + .1 * (i % 2), .92), (.17, .15, .13), 20 + i, i * 30, mat=RING)
    chain(p, [(1.0, -.4, .9), (1.4, -.7, .5), (1.8, -1.1, .06), (2.4, -1.0, .05)], .26, .032)
    p.save("cn_stall", both=(HIDE, IRON))


def cn_prices():
    """값표 벽: 벼랑에 널을 박고 사람 값을 분필로 적었다. 줄마다 이름 대신 쓸모, 지운 자국이 겹겹이다."""
    p, g = Piece(), random.Random(14)
    for x in (-1.7, 1.7):
        pole(p, (x, .15, -.3), (x, .1, 2.9), .11, seed=int(x * 2))
    for i in range(6):
        p.box((0, 0, .65 + i * .37), (3.5, .06, .34), WOOD if i % 2 else OLD, (0, 0, 0), .01)
    for r in range(5):
        x = -1.5
        while x < 1.35:
            L = g.uniform(.12, .5)
            p.box((x + L / 2, -.036, .78 + r * .4 + g.uniform(-.02, .02)), (L, .012, .035), "chalk_line", (0, g.uniform(-.05, .05), 0), 0)
            x += L + g.uniform(.07, .22)
    for i in range(3):
        chain(p, [(-1.0 + i, -.1, .55), (-1.0 + i, -.16, .1)], .2, .028)
    p.save("cn_prices")


def cn_scabbard():
    """떨어진 칼집: 어른 키만 한 가죽 칼집이 바위틈에 비스듬히 박혔다. 끈은 칼로 끊은 것."""
    p = Piece()
    crag(p, (.4, .5, 0), (1.8, 1.4, 1.0), 150, 0, nu=16, nv=7)
    p.sheet(lambda u, v: Vector((-.6, -.2, -.1)).lerp(Vector((.35, .1, 1.95)), v) + Vector((math.cos(u * math.tau) * .16 * (.55 + .45 * v), math.sin(u * math.tau) * .06, 0)), 10, 7, HIDE)
    for v in (.12, .62, .95):
        c = Vector((-.6, -.2, -.1)).lerp(Vector((.35, .1, 1.95)), v)
        p.tube([c + Vector((math.cos(a) * .17 * (.55 + .45 * v), math.sin(a) * .075, 0)) for a in (math.tau * k / 10 for k in range(11))], .025, "alloy_worn", n=4)
    p.tube([(.2, 0, 1.6), (.5, -.35, 1.1), (.45, -.6, .5), (.7, -.8, .06), (1.2, -.7, .04)], .022, ROPE, n=4)
    p.save("cn_scabbard")


# ---------------------------------------------------------------- 광산·도관·고개·소금
def cn_hut():
    """버려진 광부 오두막: 벼랑 켜를 파낸 돌집에 널 지붕. 문을 바깥에서 사슬로 감아 놓았다."""
    p, g = Piece(), random.Random(16)
    for side in (-1, 1):
        for i in range(3):
            for z in range(3):
                p.box((side * 2.2, -1.35 + i * 1.3 + .3 * (z % 2), .35 + z * .74), (.7 + g.uniform(-.08, .08), 1.28, .72), ROCK, (g.uniform(-.05, .05), g.uniform(-.05, .05), g.uniform(-.07, .07)), .1)
    for i in range(4):
        for z in range(3):
            x = (-1.85, -.95, .95, 1.85)[i]
            p.box((x, -1.9, .35 + z * .74), (.9 + .1 * (z % 2), .65, .72), ROCK, (g.uniform(-.05, .05), g.uniform(-.05, .05), g.uniform(-.07, .07)), .1)
    p.box((0, -1.9, 2.28), (2.4, .7, .4), RING, (0, .03, 0), .06)
    crag(p, (0, 2.6, 0), (6.2, 2.4, 4.6), 160, 1)
    p.box((0, -1.95, 1.0), (.95, .1, 2.0), OLD, (0, 0, 0), .02)
    for z in (.6, 1.2):
        chain(p, [(-.7, -2.3, z), (0, -2.12, z + .1), (.7, -2.3, z - .05)], .26, .034)
    for i in range(10):
        p.box((-2.5 + i * .56, -.35, 2.75 - .02 * (i % 3)), (.52, 3.9, .08), WOOD if i % 3 else OLD, (math.radians(9), g.uniform(-.04, .04), g.uniform(-.03, .03)), .01)
    for x, y in ((-1.6, -.9), (1.4, .3)):
        stone(p, (x, y, 3.0), (.5, .45, .3), 99, 20, mat=ROCK)
    p.save("cn_hut")


def cn_pipe():
    """끊어진 고대 도관: 지름 3.4m 관이 벼랑에서 나와 허공에서 끊겼다. 끊긴 자리는 당겨져 늘어난 모양. 속은 비었고 바닥에 붉은 먼지."""
    p, g = Piece(), random.Random(17)

    def tube(r, mat, x1):
        def f(u, v):
            a = u * math.tau
            rip = (.9 * max(0, math.sin(a * 3 + 1)) + .5 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 1)))) if v > .93 else 0
            x = -5 + (x1 + 5) * v + rip
            k = r * (1 - .13 * max(0, v - .7) / .3)
            return Vector((x, math.cos(a) * k, 1.45 + math.sin(a) * k))
        p.sheet(f, 22, 10, mat)
    tube(1.75, RING, 4.0), tube(1.5, DARK, 3.9)
    for x in (-3.6, -1.2, 1.2):
        p.tube([(x, math.cos(a) * 1.84, 1.45 + math.sin(a) * 1.84) for a in (math.tau * k / 18 for k in range(19))], .16, "alloy_worn", n=6)
    for a in (.5, 1.2, 2.2):
        p.tube([(-4.8, math.cos(a) * 1.77, 1.45 + math.sin(a) * 1.77), (3.6, math.cos(a) * 1.66, 1.45 + math.sin(a) * 1.66)], .05, "menhir_groove", n=4)
    crag(p, (-5.6, 0, 0), (3.2, 5.6, 5.4), 171, 1)
    heap(p, (3.6, 0, -.05), 2.6, 1.6, .5, DUST, 172)
    for i in range(4):
        p.box((4.6 + i * .7, g.uniform(-1.4, 1.4), .15), (g.uniform(.7, 1.3), g.uniform(.5, .9), .16), RING, (g.uniform(-.3, .3), g.uniform(-.3, .3), g.uniform(0, 3)), .03)
    p.save("cn_pipe", both=(RING, DARK))


def cn_windpole():
    """바람 고개의 울림대: 구멍 뚫린 쇠 관을 사슬에 매달았다. 땅이 움직이면 바람이 없어도 운다."""
    p, g = Piece(), random.Random(18)
    pole(p, (0, 0, -.4), (.35, 0, 4.4), .13, seed=1), pole(p, (.3, 0, 4.1), (1.9, .1, 4.3), .08, seed=2), pole(p, (.3, 0, 4.1), (-1.0, -.1, 4.2), .08, seed=3)
    for x, L in ((-.8, 1.3), (.95, 1.7), (1.35, 1.4), (1.75, 1.05)):
        p.tube([(x, 0, 4.2), (x, 0, 3.75)], .014, IRON, n=3)
        p.tube([(x, 0, 3.75), (x + g.uniform(-.06, .06), g.uniform(-.06, .06), 3.75 - L)], .07, RUST, n=7)
    for i in range(6):
        a = math.tau * i / 6
        stone(p, (math.cos(a) * .55, math.sin(a) * .5, .15), (.6, .5, .45), i, i * 50, mat=ROCK)
    p.save("cn_windpole")


def cn_salt():
    """붉은 소금 턱: 마른 못 바닥이 판째 일어나 겹쳤다. 결이 붉고 끝만 희다."""
    p, g = Piece(), random.Random(19)
    for i in range(9):
        a = g.uniform(0, math.tau)
        r = g.uniform(.2, 1.7)
        w = g.uniform(.8, 1.6)
        n = g.randrange(5, 7)
        c, t = Vector((math.cos(a) * r, math.sin(a) * r, .16 + .1 * (i % 3))), (g.uniform(-.5, .5), g.uniform(-.5, .5))
        k = p._m(SALT)
        q = [c + Vector((math.cos(b) * w * .5, math.sin(b) * w * .45, math.cos(b) * t[0] * w * .5 + math.sin(b) * t[1] * w * .5)) for b in (math.tau * j / n + g.uniform(-.2, .2) for j in range(n))]
        top, low = [p.bm.verts.new(v) for v in q], [p.bm.verts.new(v - Vector((0, 0, .12))) for v in q]
        p.bm.faces.new(top).material_index = k
        for j in range(n):
            p.bm.faces.new((top[j], low[j], low[(j + 1) % n], top[(j + 1) % n])).material_index = k
    p.save("cn_salt")


def cn_dig():
    """파낸 광맥 구덩이: 주황 광맥 한 줄을 따라 사람 허리만큼 팠다. 곡괭이와 사슬 채운 발목 고리가 남았다."""
    p, g = Piece(), random.Random(20)
    heap(p, (0, 0, -.12), 2.7, 1.9, .75, DUST, 200, dent=.8)
    p.tube([(-1.7, .1, .16), (-.8, -.15, .02), (.1, .1, -.02), (1.0, -.05, .06), (1.8, .15, .2)], .15, VEIN, n=6)
    pole(p, (.6, -1.3, .3), (.3, -.2, 1.1), .035, seed=4)
    p.tube([(.02, -.3, 1.02), (.3, -.2, 1.14), (.62, -.12, 1.0)], .04, IRON, n=5)
    chain(p, [(-1.5, -1.2, .5), (-.8, -1.5, .3), (-.1, -1.75, .12)], .24, .03)
    for i in range(5):
        stone(p, (g.uniform(-2.4, 2.4), g.uniform(-1.9, -1.2), .15), (.5, .4, .3), 210 + i, i * 40, mat=VEIN if i == 3 else ROCK)
    p.save("cn_dig")


def cn_rubble():
    """떨어진 켜 조각: 납작한 붉은 바위 여섯이 겹쳤다."""
    p, g = Piece(), random.Random(21)
    for i in range(7):
        a, r = g.uniform(0, math.tau), g.uniform(0, .95)
        p.box((math.cos(a) * r, math.sin(a) * r, .14 + .1 * (i % 3)), (g.uniform(.5, 1.25), g.uniform(.4, .9), g.uniform(.16, .34)), ROCK, (g.uniform(-.3, .3), g.uniform(-.3, .3), g.uniform(0, 3)), .07)
    p.save("cn_rubble")


def cn_vein():
    """틈 바닥에 드러난 광맥 한 줄: 갈라진 켜 사이로 주황이 보인다. 길이 6m."""
    p, g = Piece(), random.Random(22)
    pts = [(-3.0 + i * .75, .55 * math.sin(i * 1.9), .12 + .1 * math.sin(i * 2.3)) for i in range(9)]
    p.tube(pts, .26, VEIN, n=6, taper=.8)
    for i in (2, 4, 6):
        q = Vector(pts[i])
        p.tube([q, q + Vector((g.uniform(-.6, .6), g.choice((-1, 1)) * g.uniform(.7, 1.3), .05))], .13, VEIN, n=5, taper=.4)
    for i in range(12):
        x = -3.0 + i * .55
        p.box((x, .55 * math.sin((x + 3) / .75 * 1.9) + g.choice((-1, 1)) * g.uniform(.5, .85), .16), (g.uniform(.6, 1.1), g.uniform(.4, .7), g.uniform(.25, .5)), ROCK, (g.uniform(-.35, .35), g.uniform(-.35, .35), g.uniform(0, 3)), .06)
    p.save("cn_vein")


def cn_deck():
    """줄 다리 한 칸(길이 4m, 폭 6.4m, 발판 높이 0): 굵은 사슬 둘 위에 널을 걸고 양옆에 허리 높이 사슬을 맸다. +X로 이어 붙인다."""
    p, g = Piece(), random.Random(23)
    for i in range(9):
        p.box((-1.78 + i * .445, g.uniform(-.08, .08), -.04), (.4, 6.4 + g.uniform(-.25, .25), .09), OLD if i % 4 == 1 else WOOD, (g.uniform(-.015, .015), g.uniform(-.02, .02), g.uniform(-.015, .015)), .012)
    for y in (-2.5, 2.5):
        chain(p, [(-2, y, -.24), (2, y, -.24)], .62, .085)
    for y in (-3.3, 3.3):
        p.box((-1.9, y, .42), (.17, .17, 1.3), WOOD, (0, g.uniform(-.05, .05), 0), .02)
        chain(p, sag((-1.9, y, .98), (2.1, y, .98), .26, 5), .5, .055)
    p.save("cn_deck", both=(WOOD,))


ALL = (cn_rubble, cn_vein, cn_deck, cn_wall_a, cn_wall_b, cn_wall_c, cn_stack, cn_bigchain, cn_anchor, cn_bridge, cn_bridge_cut, cn_winch, cn_cage, cn_house, cn_gate, cn_stall, cn_prices, cn_scabbard, cn_hut, cn_pipe,
       cn_windpole, cn_salt, cn_dig)

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
