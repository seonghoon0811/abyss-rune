"""균열의 가운데 층 여섯(rift_more.py)의 구역마다 하나뿐인 물건 마흔여덟(12-25, 기획서 29 「제 물건 규칙」).

  oq_ 속삭이는 균열: 목소리를 흉내 내는 것에게 들키지 않으려고 말을 버린 사람들의 흔적(줄 신호·손짓 판·귀마개).
  ox_ 결정 균열: 캔 자리에 다시 차오르는 결정을 욕심내어 파고든 광부와, 결정을 먹는 포식자의 흔적.
  oy_ 잿불 삼킨 균열: 재가 흉내 낸 장날. 이름과 얼굴을 사고판다.   oz_ 울리는 균열: 떼가 나가고 빈 벌집.
앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_floor.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import ring  # noqa: E402
from field_kit import CLOTH, IRON, PALE, Piece, ROPE, SOIL, Vector, WOOD, heap, pole, stone  # noqa: E402
from glim_kit import chain, ladder  # noqa: E402
from last_kit import ASHY, GONE, SHELL, WING  # noqa: E402
from own_abbey import ASH, CLAY, LINEN, WAX, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, PLATE, RUST, wheel  # noqa: E402
from own_rift import CHALK, OLD, ROCK, TEAL, VIO, lamp, roll  # noqa: E402
from own_swallow import seat  # noqa: E402
from rift_kit import T, rock, shard, slab  # noqa: E402

TAU, V = math.tau, Vector
LAMP, RED, DEADGLASS, BONE, HIDE = "ember_heart", "salt_red", "levy_dead_glass", "bone", "hide"


def cloth(p, fn, nu, nv, mat):
    """양면으로 보일 천: 얇은 두 겹을 맞붙여 안팎이 뒤집히지 않게 한다."""
    k = p._m(mat)
    g = [[p.bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    b = [[p.bm.verts.new(v.co + V((.012, .012, -.018))) for v in row] for row in g]
    def face(*q):
        f = p.bm.faces.new(q)
        f.material_index, f.smooth = k, True
    for i in range(nu):
        for j in range(nv):
            face(g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]), face(b[i][j + 1], b[i + 1][j + 1], b[i + 1][j], b[i][j])
    edge = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    for q, w in zip(edge, edge[1:] + edge[:1]):
        face(g[w[0]][w[1]], g[q[0]][q[1]], b[q[0]][q[1]], b[w[0]][w[1]])


def hang(p, x, y, z, w, h, mat, blow=0.0, seed=0):
    """위가 묶여 늘어진 천 한 폭."""
    cloth(p, lambda u, v: V((x + (u - .5) * w * (1 - .1 * v), y - blow * v * v + .05 * math.sin(u * 11 + v * 4 + seed) * v, z - h * v * (1 - .12 * math.sin(u * 7 + seed)))), 7, 5, mat)


def frame(p, w, h, th=.11, y=0.0, mat=WOOD, x=0.0):
    for s in (-1, 1):
        p.box((x + s * w / 2, y, h / 2), (th, th, h), mat, (0, s * .015, 0), .015)
    p.box((x, y, h), (w + th * 2.4, th * 1.1, th), mat, (0, .012, 0), .015)


def drum(p, c, r, h, mat, seed=0, dome=.35, mouth=None, lean=(0, 0), n=18, m=10):
    """위가 둥근 통(고치·껍질). mouth = (각도, 너비, 아래, 위) 뚫린 자리."""
    c = V(c)
    def f(u, v):
        a = u * TAU
        q = math.sin(min(1, v * 1.08 + .12) * math.pi / 2) if v < .5 else math.cos(max(0, (v - (1 - dome)) / dome) * math.pi / 2 * .94) if v > 1 - dome else 1
        w = 1 + .06 * math.sin(a * 3 + seed) + .05 * math.sin(v * 9 + a * 2 + seed)
        return c + V((math.cos(a) * r * q * w + lean[0] * v, math.sin(a) * r * q * w + lean[1] * v, h * v))
    p.sheet(f, n, m, mat)
    if mouth:
        a0, wide, z0, z1 = mouth
        o = c + V((math.cos(a0) * r * .97 + lean[0] * .5, math.sin(a0) * r * .97 + lean[1] * .5, (z0 + z1) / 2))
        t = V((-math.sin(a0), math.cos(a0), 0))
        out = V((math.cos(a0), math.sin(a0), 0))
        pts = [o + t * math.cos(k * TAU / 12) * wide / 2 + V((0, 0, math.sin(k * TAU / 12) * (z1 - z0) / 2)) for k in range(12)]
        p.tube([o - out * .12, o + out * .1], wide * .46, DARK, n=12) if abs((z1 - z0) - wide) < .3 else p.box(o, (wide * .8, .2, (z1 - z0) * .86), DARK, (0, 0, a0 + math.pi / 2), .08)
        p.tube([q + out * .08 for q in pts + pts[:1]], .07, mat, n=5)


def save(p, name):
    p.save(name)


# ================================================================ 부르는 벼랑
def oq_lastrope():
    """밧줄 끝: 바위에 박은 쇠못 셋에 감아 내리던 밧줄. 두 가닥은 팽팽한데 한 가닥은 끝이 쓸려 풀렸다."""
    p = Piece()
    rock(p, T((0, .5, .4)), (1.5, .8, .8), 3), stone(p, (0, -.55, .1), (2.6, .9, .25), 4, 0, .06, ROCK)
    for k, x in enumerate((-.8, 0, .8)):
        p.tube([(x, .1, .95), (x, -.05, 1.55)], .06, IRON, n=7), ring(p, (x, -.08, 1.45), .13, .03, IRON, 12, "x")
        if k != 1:
            p.tube([(x, -.1, 1.35), (x * .95, -.6, .75), (x * .9, -1.05, .25), (x * .88, -1.25, -.1)], .04, ROPE, n=6)
        else:
            p.tube([(x, -.1, 1.35), (x + .1, -.45, .7), (x + .3, -.85, .27), (x + .75, -.95, .25)], .04, ROPE, n=6)
            for j in range(5):
                p.tube([(x + .75, -.95, .25), (x + .95, -.95 + (j - 2) * .07, .25 + .03 * (j % 2))], .012, ROPE, n=4)
    for r in range(4):
        ring(p, (1.55, -.4, .06 + r * .07), .32 - .03 * r, .04, ROPE, 18, "z")
    save(p, "oq_lastrope")


def oq_handline():
    """부르는 벼랑길: 벼랑 쪽으로 기운 손잡이 말뚝. 줄에 묶은 천이 모두 틈 쪽으로 끌린다."""
    p = Piece()
    P = [(-2.0 + k * 1.0, .1 * math.sin(k * 2), 1.15 - .05 * (k % 2)) for k in range(5)]
    for k, (x, y, z) in enumerate(P):
        pole(p, (x, y + .35, -.1), (x, y, z), .06, seed=k), stone(p, (x, y + .38, .08), (.4, .36, .22), k + 5, k * 30, mat=ROCK)
    for a, b in zip(P, P[1:]):
        a, b = V(a) - V((0, 0, .08)), V(b) - V((0, 0, .08))
        p.tube([a, a.lerp(b, .5) + V((0, -.08, -.14)), b], .028, ROPE, n=5)
        for j in (.3, .7):
            q = a.lerp(b, j) + V((0, -.06, -.12))
            cloth(p, lambda u, v, q=q: q + V(((u - .5) * .16, -.55 * v, -.16 * v + .05 * math.sin(v * 6 + u * 3))), 2, 6, RED if j < .5 else LINEN)
    save(p, "oq_handline")


def oq_brokenbridge():
    """마주 선 벼랑길: 끊어 버린 다리. 도끼로 찍은 줄 끝과 매달린 널 다섯이 남았다."""
    p = Piece()
    for x in (-.8, .8):
        pole(p, (x, .3, -.1), (x * 1.04, .2, 1.7), .11, seed=int(x * 9 + 9)), p.tube([(x, .22, 1.45), (x, .1, 1.45)], .15, ROPE, n=9)
        p.tube([(x, .1, 1.4), (x * .98, -.5, 1.0), (x * .95, -.95, .35), (x * .9, -1.1, .05)], .045, ROPE, n=6)
    for k in range(5):
        t = k / 5
        p.box((.05 * (k % 2), -.35 - .7 * t, 1.0 - .9 * t), (1.55 - .1 * (k % 3), .07, .24), WOOD, (-.5 - .2 * t, .06 * (k % 3 - 1), .03 * k), .01)
    p.box((1.35, -.3, .12), (.85, .08, .07), WOOD, (0, -.12, .5), .01), p.box((1.7, -.12, .18), (.12, .06, .28), IRON, (0, .1, .5), .01)
    stone(p, (0, .75, .25), (2.6, .7, .6), 9, 0, .1, ROCK)
    save(p, "oq_brokenbridge")


def oq_boots():
    """대답한 사람들: 한가운데를 보고 벗어 둔 신 스물세 켤레의 원. 신만 남고 주인은 걸어 들어갔다."""
    p, g = Piece(), random.Random(4)
    for k in range(23):
        a = TAU * k / 23
        r = 1.75 + .12 * (k % 3)
        for s in (-1, 1):
            c = V((math.cos(a) * r, math.sin(a) * r * .85, 0)) + V((-math.sin(a), math.cos(a), 0)) * s * .09
            d = V((-math.cos(a), -math.sin(a), 0))
            p.box(c + V((0, 0, .05)) + d * .05, (.27, .1, .09), HIDE if k % 4 else DARK, (0, 0, a), .02), p.box(c + V((0, 0, .16)) - d * .06, (.11, .105, .2), HIDE if k % 4 else DARK, (0, g.uniform(-.12, .12), a), .02)
    p.sheet(lambda u, v: V((math.cos(u * TAU) * 1.0 * v, math.sin(u * TAU) * .85 * v, .02 + .05 * (1 - v))), 18, 3, DARK)
    for k in range(6):
        a = TAU * k / 6 + .3
        p.tube([(math.cos(a) * .95, math.sin(a) * .8, .03), (math.cos(a) * .4, math.sin(a) * .34, .05)], .05, ROCK, n=5, taper=.4)
    save(p, "oq_boots")


def oq_scraped():
    """이름을 지운 방: 이름을 긁어 낸 돌벽. 부를 이름이 남지 않게 하려던 것인데 맨 아래 한 줄은 못 지웠다."""
    p = Piece()
    for k, (x, h) in enumerate(((-1.2, 2.3), (0, 2.6), (1.2, 2.1))):
        stone(p, (x, .3, h / 2), (1.16, .45, h), 11 + k, 0, .05, OLD)
        for r in range(6):
            z = h - .4 - r * .28
            if r < 5:
                p.box((x, .055, z), (.85 - .1 * (r % 3), .03, .17), PALE, (0, .05 * (r % 2) - .02, 0), 0)
            else:
                for j in range(5):
                    p.box((x - .32 + j * .16, .055, z), (.05, .03, .16 - .05 * (j % 2)), DARK, (0, .3 * (j % 3 - 1), 0), 0)
    heap(p, (-.1, -.2, 0), 1.6, .35, .16, ASH, 5), p.tube([(.9, -.5, .06), (1.3, -.55, .06)], .035, IRON, n=6), p.box((.4, -.55, .08), (.34, .12, .12), WOOD, (0, 0, .4), .02), p.box((.52, -.5, .1), (.12, .24, .14), IRON, (0, 0, .4), .02)
    save(p, "oq_scraped")


def oq_lampcluster():
    """등을 매단 턱: 삼발이에 한데 매단 등 일곱. 하나만 켜서 여섯 배로 아꼈다."""
    p = Piece()
    top = V((0, .1, 2.7))
    for k in range(3):
        a = TAU * k / 3 + .5
        pole(p, (math.cos(a) * 1.1, .1 + math.sin(a) * .95, 0), top + V((math.cos(a) * -.1, 0, 0)), .065, seed=k)
    p.tube([top - V((0, 0, .12)), top + V((0, 0, .1))], .13, ROPE, n=9), chain(p, top, (0, .1, 1.9), .09, .025), ring(p, (0, .1, 1.85), .5, .03, IRON, 18, "z")
    for k in range(7):
        a = TAU * k / 6
        x, y, z = (math.cos(a) * .5, .1 + math.sin(a) * .5, 1.35 - .1 * (k % 2)) if k < 6 else (0, .1, 1.05)
        p.tube([(x, y, 1.85), (x, y, z + .4)], .012, IRON, n=4), lamp(p, (x, y, z), k == 6)
    p.tube([(0, .1, 1.85), (0, .1, 1.45)], .012, IRON, n=4), jar(p, (-.75, -.6, 0), .17, .42, lid=LINEN), jar(p, (-1.1, -.4, 0), .13, .33)
    save(p, "oq_lampcluster")


def oq_twoshadow():
    """겹친 그림자의 마당: 선돌 하나에 그림자 자국 셋. 하나는 돌의 것이고 둘은 임자가 없다."""
    p = Piece()
    stone(p, (0, .4, 1.5), (.75, .5, 3.1), 21, 8, .07, OLD, (3, 2)), stone(p, (0, .45, .15), (1.4, 1.0, .35), 22, 0, .1, ROCK)
    def stain(yaw, ln, w, z, head):
        c, s = math.cos(yaw), math.sin(yaw)
        at = lambda u, v: V((u * c - v * s, .1 + u * s + v * c, z))
        k = p._m(DARK)
        pts = [(0, -w), (ln, -w * .8), (ln, w * .8), (0, w)] if not head else [(0, -.09), (ln * .45, -.12), (ln * .5, -.3), (ln * .8, -.24), (ln * .84, -.09), (ln, -.13), (ln * 1.04, 0), (ln, .13), (ln * .84, .09), (ln * .8, .24), (ln * .5, .3), (ln * .45, .12), (0, .09)]
        vs = [p.bm.verts.new(at(*q)) for q in pts]
        lo = [p.bm.verts.new(v.co - V((0, 0, .03))) for v in vs]
        for f in (p.bm.faces.new(vs), p.bm.faces.new(lo[::-1]), *(p.bm.faces.new((vs[i - 1], lo[i - 1], lo[i], vs[i])) for i in range(len(vs)))):
            f.material_index = k
    stain(-2.2, 2.6, .3, .035, False), stain(-1.35, 2.2, 0, .04, True), stain(-.5, 2.4, 0, .045, True)
    save(p, "oq_twoshadow")


def oq_breath():
    """숨구멍: 아래에서 바람이 치받는 구멍. 둘레 돌이 들려 벌어지고 매어 둔 천이 위로 선다."""
    p = Piece()
    for k in range(10):
        a = TAU * k / 10
        slab(p, (math.cos(a) * 1.35, math.sin(a) * 1.15, 0), 1.0, .9 + .35 * (k % 3), .3, -.5, math.degrees(a) + 90, 30 + k, .5, jag=.35, nu=7, nv=6)
    p.tube([(0, 0, .02), (0, 0, .06)], 1.0, DARK, n=18)
    for k in range(4):
        a = TAU * k / 4 + .6
        x, y = math.cos(a) * 1.2, math.sin(a) * 1.0
        pole(p, (x, y, .3), (x * .95, y * .95, 1.35), .04, seed=k)
        cloth(p, lambda u, v, x=x, y=y, k=k: V((x * (.95 - .25 * v) + (u - .5) * .2, y * (.95 - .25 * v), 1.3 + 1.05 * v + .06 * math.sin(v * 9 + k))), 2, 8, LINEN if k % 2 else RED)
    save(p, "oq_breath")


# ================================================================ 귀를 막은 마을
def oq_milestone():
    """내려앉은 들머리: 마을 어귀 표석과 울타리 한 토막. 흙덩이째 꺼져 표석은 기울었고 잘린 뿌리가 옆으로 삐져나왔다."""
    p = Piece()
    heap(p, (0, .2, 0), 1.9, 1.3, .7, SOIL, 6), stone(p, (-.45, .1, 1.1), (.75, .4, 1.5), 31, 6, .06, OLD, (0, 12))
    for k in range(3):
        p.box((-.5 + .05 * k, -.12, 1.5 - k * .28), (.42 - .08 * k, .04, .07), DARK, (0, .2, .1), 0)
    for k in range(3):
        pole(p, (.45 + k * .5, .35, .35 - .1 * k), (.5 + k * .55, .3, 1.35 - .16 * k), .05, seed=k)
    for z in (.65, 1.05):
        p.tube([(.35, .3, z + .12), (1.75, .3, z - .3)], .04, WOOD, n=6)
    for k in range(7):
        a = -2.7 + k * .4
        p.tube([(math.cos(a) * 1.4, .2 + math.sin(a) * .95, .3), (math.cos(a) * 1.9, .2 + math.sin(a) * 1.3, .2 - .02 * k), (math.cos(a + .1) * 2.2, .2 + math.sin(a + .1) * 1.5, .05)], .045, "bark_char", n=5, taper=.3)
    save(p, "oq_milestone")


def oq_stuffedwin():
    """귀를 막은 집들: 이불과 옷으로 틀어막고 널을 엇댄 창. 틈마다 헝겊을 쑤셔 넣었다."""
    p, g = Piece(), random.Random(8)
    for x, w, z, h in ((-1.35, .9, 1.1, 2.2), (1.35, .9, 1.0, 2.0), (0, 1.8, .4, .8), (0, 1.8, 2.05, .45)):
        stone(p, (x, .3, z), (w, .5, h), int(x * 3 + z * 10) + 20, 0, .06, OLD)
    for k in range(13):
        x, z = -.62 + (k % 5) * .31, .98 + (k // 5) * .33
        p.tube([(x - .16, .12, z), (x, .02 - .05 * (k % 2), z + g.uniform(-.05, .05)), (x + .17, .14, z + .03)], .16, (LINEN, CLOTH, HIDE, RED)[k % 4 if k != 7 else 3], n=8)
    for a, z in ((.42, 1.35), (-.38, 1.4), (.05, 1.75)):
        p.box((0, -.13, z), (2.2, .05, .2), WOOD, (0, a, 0), .01)
        for s in (-1, 1):
            p.tube([(s * .95 * math.cos(a), -.19, z - s * .95 * math.sin(a)), (s * .95 * math.cos(a), -.14, z - s * .95 * math.sin(a))], .035, IRON, n=6)
    jar(p, (1.2, -.5, 0), .2, .45, lid=WAX), p.box((-.9, -.55, .09), (.5, .35, .16), LINEN, (0, 0, .3), .05)
    save(p, "oq_stuffedwin")


def oq_drywell():
    """두레박 없는 우물: 물이 빠진 우물에 판 피난 굴. 두레박을 떼고 사다리를 걸었고, 물통은 엎어 앉을 자리로 썼다."""
    p = Piece()
    for r in range(3):
        for k in range(12):
            a = TAU * (k + .5 * (r % 2)) / 12
            stone(p, (math.cos(a) * 1.05, .1 + math.sin(a) * 1.0, .16 + r * .28), (.55, .3, .27), r * 12 + k, math.degrees(a) + 90, .05, OLD)
    p.tube([(0, .1, .5), (0, .1, .56)], .88, DARK, n=16)
    for s in (-.24, .24):
        pole(p, (s, -.5, .3), (s, -.85, 2.1), .045, seed=int(s * 9 + 7))
    for k in range(5):
        p.tube([(-.28, -.56 - .06 * k, .65 + k * .32), (.28, -.56 - .06 * k, .65 + k * .32)], .03, WOOD, n=6)
    for k in range(3):
        a = 2.5 + k * .55
        x, y = math.cos(a) * 1.8, -.2 + math.sin(a) * .4 - k * .35
        p.tube([(x, y, 0), (x, y, .4)], .24, WOOD, n=11, taper=.82), ring(p, (x, y, .12), .235, .018, IRON, 14, "z"), ring(p, (x, y, .32), .21, .018, IRON, 14, "z")
    lamp(p, (1.3, -.8, 0))
    save(p, "oq_drywell")


def oq_naildoor():
    """못질한 곳간: 안에서 못질하고 살림을 쌓아 막은 문. 바깥에서 긁은 자국이 문살 사이로 보인다."""
    p, g = Piece(), random.Random(12)
    frame(p, 2.1, 2.5, .2, .35)
    for k in range(6):
        p.box((-.85 + k * .34, .38, 1.2), (.31, .07, 2.35), WOOD, (0, g.uniform(-.012, .012), 0), .01)
    for z, a in ((.7, .06), (1.35, -.12), (1.95, .1)):
        p.box((0, .27, z), (2.3, .07, .2), WOOD, (0, a, 0), .01)
        for j in range(5):
            p.tube([(-.95 + j * .47, .2, z - (-.95 + j * .47) * a), (-.95 + j * .47, .25, z - (-.95 + j * .47) * a)], .03, IRON, n=6)
    p.box((-.4, -.25, .45), (1.3, .6, .9), WOOD, (0, .03, .06), .03), p.box((-.4, -.27, .92), (1.4, .66, .06), CLOTH, (0, .03, .06), .02), p.box((.65, -.3, .28), (.6, .5, .55), WOOD, (0, 0, -.3), .02), p.box((-.5, -.25, 1.2), (.7, .45, .5), WOOD, (0, -.06, .3), .02)
    seat(p, .75, -.95, 2.6, .5, WOOD)
    for k in range(3):
        p.box((.3 + k * .09, .325, 1.62 - .02 * k), (.025, .02, .5), DARK, (0, .15, 0), 0)
    save(p, "oq_naildoor")


def oq_signboard():
    """두 번 부르는 마당: 말 대신 쓰던 손짓 판. 손 모양 아홉에 뜻이 하나씩이고 한 칸은 두 손으로 귀를 막았다."""
    p = Piece()
    for x in (-1.25, 1.25):
        pole(p, (x, .15, -.1), (x, .1, 2.55), .08, seed=int(x * 4 + 9))
    p.box((0, .05, 1.55), (2.6, .09, 1.7), WOOD, (-.04, 0, 0), .02)
    for r in range(3):
        for c in range(3):
            x, z = -.82 + c * .82, 2.08 - r * .53
            p.box((x, -.005, z), (.68, .03, .45), PALE if (r, c) != (2, 2) else RED, (-.04, .03 * (c - 1), 0), .01)
            for s in ((0,) if (r, c) != (2, 2) else (-1, 1)):
                h = x + s * .19
                p.box((h, -.03, z - .06), (.13, .02, .13), DARK, (0, 0, 0), 0)
                up = 1 + (r * 3 + c) % 4
                for f in range(4):
                    ln = .15 if f < up else .05
                    p.box((h - .05 + f * .034, -.03, z + ln / 2), (.024, .02, ln), DARK, (0, (f - 1.5) * .12, 0), 0)
                p.box((h + (.09 if s <= 0 else -.09), -.03, z - .03), (.09, .02, .03), DARK, (0, -.5 if s <= 0 else .5, 0), 0)
    p.box((.95, -.35, .2), (.5, .3, .35), WOOD, (0, 0, .3), .02), p.tube([(.8, -.35, .4), (1.05, -.3, .42)], .03, CHALK, n=6)
    save(p, "oq_signboard")


def oq_sharedhearth():
    """불씨를 나눈 부엌: 화덕 하나에서 집마다 나눠 가던 불씨 항아리 여섯. 다섯은 식었고 하나에만 불씨가 산다."""
    p = Piece()
    stone(p, (0, .55, .45), (2.2, .9, .9), 41, 0, .06, OLD), stone(p, (0, .75, 1.35), (1.1, .6, 1.1), 42, 0, .06, OLD), p.box((0, .09, .42), (.75, .06, .5), DARK, (0, 0, 0), .02), p.box((0, .04, .24), (.6, .16, .08), LAMP, (0, 0, 0), .02)
    p.tube([(-.65, .45, .92), (-.65, .45, 1.2)], .28, IRON, n=12, taper=1.1), ring(p, (-.65, .45, 1.2), .31, .025, IRON, 14, "z")
    p.box((0, -.6, .42), (2.6, .45, .06), WOOD, (0, 0, .02), .01)
    for x in (-1.15, 1.15):
        p.box((x, -.6, .2), (.07, .4, .4), WOOD, (0, 0, 0), .01)
    for k in range(6):
        x = -1.05 + k * .42
        jar(p, (x, -.6, .45), .15, .3), p.tube([(x, -.6, .68), (x, -.6, .73)], .085, LAMP if k == 4 else ASH, n=9), p.box((x, -.76, .6), (.12, .02, .09), PALE, (0, 0, 0), 0)
    save(p, "oq_sharedhearth")


def oq_tinline():
    """손짓하는 골목: 발목 높이 줄에 숟가락과 깡통을 매단 경보. 목소리를 믿을 수 없어 쇳소리로 알렸다."""
    p, g = Piece(), random.Random(15)
    P = [V((-2.0, .3, .55)), V((-.7, -.2, .5)), V((.7, .25, .5)), V((2.0, -.15, .55))]
    for k, q in enumerate(P):
        pole(p, (q.x, q.y, -.1), (q.x, q.y, 1.0), .055, seed=k), stone(p, (q.x + .05, q.y + .1, .08), (.35, .3, .2), k + 50, k * 40, mat=ROCK)
    for a, b in zip(P, P[1:]):
        p.tube([a, a.lerp(b, .5) - V((0, 0, .07)), b], .014, ROPE, n=4)
        for j in range(1, 6):
            q = a.lerp(b, j / 6) - V((0, 0, .06))
            if j % 2:
                p.tube([q - V((0, 0, .08)), q - V((0, 0, .24))], .055, RUST, n=8), p.tube([q, q - V((0, 0, .08))], .008, ROPE, n=3)
            else:
                p.box(q - V((0, 0, .18)), (.025, .02, .28), ALLOY, (0, g.uniform(-.2, .2), 0), 0), p.box(q - V((0, 0, .34)), (.075, .03, .1), ALLOY, (0, 0, 0), .01)
    hang(p, -2.0, .24, 1.0, .3, .3, RED), hang(p, 2.0, -.21, 1.0, .3, .3, LINEN)
    save(p, "oq_tinline")


def oq_lonedoor():
    """문만 남은 집터: 벽은 꺼지고 문틀과 댓돌만 섰다. 문은 이쪽에서 세 번 두드린 자리가 닳았다."""
    p = Piece()
    for k in range(8):
        a = TAU * k / 8
        stone(p, (math.cos(a) * 1.9, .7 + math.sin(a) * 1.3, .14), (.8, .4, .34 + .15 * (k % 3)), k + 60, math.degrees(a) + 90, .08, OLD)
    frame(p, 1.25, 2.35, .18, -.4), p.box((.22, -.62, 1.13), (1.1, .07, 2.15), WOOD, (0, 0, -.42), .015), p.box((-.18, -.52, 1.35), (.16, .03, .16), PALE, (0, 0, -.42), .02), p.tube([(.58, -.86, 1.1), (.62, -.94, 1.1)], .05, IRON, n=8)
    stone(p, (0, -.95, .1), (1.5, .55, .22), 70, 0, .05, OLD), p.box((-.35, -1.0, .24), (.26, .1, .08), HIDE, (0, 0, 1.4), .02), p.box((-.18, -1.02, .24), (.26, .1, .08), HIDE, (0, 0, 1.7), .02)
    save(p, "oq_lonedoor")


# ================================================================ 맷돌 굴
def ox_faultrail():
    """어긋난 갱 바닥: 땅이 한 자 어긋나 끊긴 광차 선로. 위쪽 선로에 매달린 광차가 그대로 멈췄다."""
    p = Piece()
    stone(p, (-1.3, 0, .1), (2.3, 1.9, .3), 5, 0, .08, ROCK), stone(p, (1.3, .35, .4), (2.2, 1.9, .9), 6, 0, .08, ROCK)
    for s in (-.45, .45):
        p.box((-1.3, s, .32), (2.3, .07, .09), RUST, (0, 0, 0), .01), p.box((1.2, .35 + s, .94), (2.6, .07, .09), RUST, (0, .1, 0), .01)
    for k in range(4):
        p.box((-2.2 + k * .6, 0, .26), (.16, 1.3, .07), WOOD, (0, 0, .03 * k), .01), p.box((.45 + k * .55, .35, .89 - k * .02), (.16, 1.3, .07), WOOD, (0, 0, -.03 * k), .01)
    p.box((.35, .35, 1.42), (1.25, .85, .65), PLATE, (0, .42, 0), .05), p.box((.42, .35, 1.7), (1.05, .68, .2), DARK, (0, .42, 0), .02)
    for s in (-1, 1):
        for x in (-.05, .75):
            p.tube([(x, .35 + s * .4, 1.12 - x * .25), (x, .35 + s * .52, 1.12 - x * .25)], .17, IRON, n=10)
    for k in range(5):
        shard(p, (-.5 + .15 * k, -.5 + .2 * (k % 3), .25), .3, .07, 60, k * 70, TEAL, seed=k)
    save(p, "ox_faultrail")


def ox_cutstep():
    """깎아 낸 결정밭: 결정을 층층이 썬 자리. 쐐기 한 줄이 박힌 채고, 가장 오래된 단에는 새 결정이 도로 돋았다."""
    p = Piece()
    for k, (y, h) in enumerate(((.9, 2.0), (.2, 1.35), (-.5, .7))):
        p.box((.1 * k, y, h / 2), (2.7 - .2 * k, .75, h), TEAL, (0, .02 * k, .03 * k), .04)
        for j in range(5):
            p.box((-1.0 + j * .5, y - .385, h * .55), (.02, .02, h * .8), DARK, (0, 0, 0), 0)
    for k in range(6):
        p.tube([(-1.0 + k * .4, -.05, 1.3), (-1.0 + k * .4, -.05, 1.62)], .055, IRON, n=6, taper=1.3)
    for k in range(7):
        shard(p, (-1.0 + k * .33, .95 + .1 * (k % 2), 1.95), .4 + .16 * (k % 3), .09, (k - 3) * 6, k * 50, TEAL, seed=k + 9)
    pole(p, (1.55, -.7, 0), (1.45, .0, 1.4), .045, seed=3), p.box((1.45, .02, 1.42), (.18, .5, .18), IRON, (.4, 0, 0), .03)
    save(p, "ox_cutstep")


def ox_rig():
    """부러진 채굴대: 삼발이에 매단 굴착 봉이 결정에 물려 휘었다. 도르래 줄은 끊기고 손잡이 넷이 멈춘 자리에 있다."""
    p = Piece()
    top = V((0, .2, 3.3))
    for k in range(3):
        a = TAU * k / 3 + .55
        p.tube([(math.cos(a) * 1.45, .2 + math.sin(a) * 1.2, 0), top], .08, WOOD, n=7), p.tube([(math.cos(a) * 1.45, .2 + math.sin(a) * 1.2, 0), (math.cos(a) * 1.4, .2 + math.sin(a) * 1.16, .12)], .14, IRON, n=8)
    p.tube([top - V((0, 0, .2)), top + V((0, 0, .12))], .17, IRON, n=9), wheel(p, (0, .2, 2.75), .3, "y", IRON, 5, .04)
    p.tube([(0, .2, 2.5), (.02, .2, 1.7), (.25, .1, 1.1), (.15, .05, .5), (0, 0, .1)], .1, ALLOY, n=9)
    for k in range(4):
        a = TAU * k / 4 + .3
        p.tube([(.05, .2, 1.65), (.05 + math.cos(a) * .85, .2 + math.sin(a) * .8, 1.62)], .04, WOOD, n=6)
    for k in range(9):
        a = TAU * k / 9
        shard(p, (math.cos(a) * .35, math.sin(a) * .32, 0), .7 + .3 * (k % 3), .13, 20, math.degrees(a) + 90, TEAL, seed=k + 20)
    p.tube([(.3, .2, 2.75), (.45, .0, 1.9), (.6, -.4, 1.2), (.8, -.8, .05), (1.2, -.9, .05)], .03, ROPE, n=5)
    save(p, "ox_rig")


def ox_swirl():
    """소리가 도는 굴: 한 방향으로 누워 돌아가는 결정의 소용돌이. 가운데 돌은 소리에 갈려 반들반들하다."""
    p = Piece()
    for r, n, ln in ((.75, 8, .8), (1.3, 12, 1.05), (1.85, 15, .7)):
        for k in range(n):
            a = TAU * k / n + r
            shard(p, (math.cos(a) * r, math.sin(a) * r * .9, .05), ln * (.85 + .3 * ((k * 7) % 5) / 5), .1 + .04 * (k % 2), 58, math.degrees(a) + 180, TEAL if (k + n) % 6 else VIO, seed=k + n)
    p.sheet(lambda u, v: V((math.cos(u * TAU) * .42 * math.sin(v * math.pi), math.sin(u * TAU) * .4 * math.sin(v * math.pi), .3 - .35 * math.cos(v * math.pi))), 14, 8, OLD)
    save(p, "ox_swirl")


def ox_wrapped():
    """재워 둔 결정의 방: 가죽으로 싸맨 결정을 재운 선반. 하나만 싸개가 풀려 있고 그 앞에 귀마개가 있다."""
    p = Piece()
    for x in (-1.3, 1.3):
        for y in (.05, .65):
            p.box((x, y, 1.0), (.1, .1, 2.0), WOOD, (0, 0, 0), .015)
    for z in (.35, 1.0, 1.65):
        p.box((0, .35, z), (2.8, .75, .07), WOOD, (0, 0, 0), .01)
    for r, z in enumerate((.39, 1.04)):
        for k in range(4):
            x = -.95 + k * .63
            if (r, k) == (1, 2):
                shard(p, (x, .3, z), .55, .13, 6, 0, TEAL, seed=4), hang(p, x, .02, z + .02, .5, .3, HIDE)
                continue
            p.tube([(x, .32, z), (x, .32, z + .2), (x + .02, .32, z + .42), (x, .32, z + .52)], .19, HIDE if (k + r) % 3 else CLOTH, n=9, taper=.55)
            for q in (.14, .32):
                ring(p, (x, .32, z + q), .185 - q * .12, .015, ROPE, 12, "z")
    for k in range(3):
        roll(p, (-.8 + k * .75, .35, 1.69), 0, HIDE)
    p.tube([(.3, -.45, .04), (.5, -.55, .04)], .05, WAX, n=8), p.tube([(.6, -.4, .04), (.75, -.3, .04)], .05, WAX, n=8)
    save(p, "ox_wrapped")


def ox_inverted():
    """거꾸로 자란 숲: 바위 아치에서 아래로만 자란 결정. 가장 긴 것이 바닥을 뚫고 도로 솟았다."""
    p = Piece()
    for s in (-1, 1):
        rock(p, T((s * 1.75, .2, 1.1)), (.6, .7, 1.4), 7 + s), rock(p, T((s * 1.1, .2, 2.6)), (.9, .65, .5), 9 + s)
    rock(p, T((0, .2, 2.95)), (1.1, .6, .4), 14)
    for k in range(11):
        x = -1.3 + k * .26
        ln = (2.75 if k == 6 else .7 + .5 * ((k * 5) % 4) / 2)
        shard(p, (x, .1 + .15 * (k % 3), 2.7 - .25 * abs(x)), ln, .13 + .05 * (k == 6), 180 + 4 * (k % 3 - 1), 0, TEAL if k % 4 else VIO, seed=k + 40)
    for k in range(6):
        a = TAU * k / 6
        shard(p, (.27 + math.cos(a) * .3, .1 + math.sin(a) * .28, 0), .5, .09, 35, math.degrees(a) + 90, TEAL, seed=k + 60)
    save(p, "ox_inverted")


def ox_sacks():
    """빼돌린 자루: 바닥 돌을 들추고 숨긴 자루 일곱. 자루마다 이름표를 달리 달았는데 매듭은 모두 한 사람 솜씨다."""
    p = Piece()
    for k, (x, y, w) in enumerate(((-1.35, .1, .7), (1.35, .1, .7), (0, 1.0, 2.2), (0, -.8, 2.2))):
        stone(p, (x, y, .16), (w, 1.7 if k < 2 else .5, .36), k + 80, 0, .06, ROCK)
    p.box((0, .1, .04), (2.0, 1.3, .06), DARK, (0, 0, 0), 0), stone(p, (1.0, 1.15, 1.0), (1.8, .22, 1.5), 86, -12, .05, OLD, (-18, 0))
    for k in range(7):
        x, y, z = -.75 + (k % 4) * .48 + .2 * (k // 4), .3 - .42 * (k // 4), .08 + .14 * (k // 4)
        p.tube([(x, y, z), (x, y, z + .16), (x + .02, y, z + .36), (x, y - .02, z + .5)], .23, (HIDE, CLOTH, LINEN)[k % 3], n=9, taper=.5), ring(p, (x, y - .01, z + .44), .1, .02, ROPE, 10, "z"), p.box((x + .05, y - .22, z + .3), (.16, .02, .1), PALE, (.2, .2 * (k % 3 - 1), 0), 0)
        if k in (2, 5):
            shard(p, (x, y, z + .42), .26, .06, 12, k * 30, VIO, seed=k)
    save(p, "ox_sacks")


def ox_millstone():
    """맷돌 밑: 결정이 결정을 갈아 만든 둥근 판. 위짝이 비껴 멈췄고 홈에 고운 가루가 찼다."""
    p = Piece()
    def disc(c, r, h, tilt, mat, n=26):
        prof = ((0, .0), (0, .92), (.15, 1.0), (.85, 1.0), (1, .92), (1, .0))
        p.sheet(lambda u, v: V(c) + V((math.cos(u * TAU) * r * prof[round(v * 5)][1], math.sin(u * TAU) * r * prof[round(v * 5)][1], h * prof[round(v * 5)][0] + math.cos(u * TAU) * r * prof[round(v * 5)][1] * tilt)), n, 5, mat)
    disc((0, .1, 0), 1.95, .5, 0, OLD), disc((.28, .3, .52), 1.5, .6, .07, TEAL)
    for k in range(10):
        a = TAU * k / 10
        p.box((.28 + math.cos(a) * .85, .3 + math.sin(a) * .85, 1.13 + math.cos(a) * .06), (1.0, .07, .04), DARK, (0, -.07 * math.cos(a), a), 0)
    ring(p, (0, .1, .5), 1.78, .08, "chalk_line", 30, "z"), p.tube([(.28, .3, 1.0), (.3, .3, 1.9)], .13, VIO, n=6, taper=.5)
    heap(p, (-1.5, -1.3, 0), .7, .45, .22, "chalk_line", 9)
    save(p, "ox_millstone")


# ================================================================ 갈비 굴
def ox_crushprop():
    """눌린 어귀: 내려앉은 천장을 버틴 채 터진 동바리 셋. 기둥이 세로로 갈라져 불룩해졌다."""
    p, g = Piece(), random.Random(31)
    stone(p, (0, .2, 1.75), (3.6, 1.5, .5), 91, 0, .12, ROCK, (0, 7))
    for k, x in enumerate((-1.2, .05, 1.2)):
        h = 1.62 - x * .14
        for j in range(6):
            a = TAU * j / 6 + k
            p.tube([(x + math.cos(a) * .07, .2 + math.sin(a) * .07, 0), (x + math.cos(a) * (.14 + .13 * g.random()), .2 + math.sin(a) * .2, h * .45), (x + math.cos(a) * .07, .2 + math.sin(a) * .07, h)], .055, WOOD, n=5)
        p.box((x, .2, h - .03), (.6, .5, .1), WOOD, (0, .12, 0), .02), ring(p, (x, .2, h * .72), .19, .025, IRON, 12, "z")
    for k in range(6):
        stone(p, (g.uniform(-1.6, 1.6), -.75 + g.uniform(-.2, .2), .12), (.4, .32, .26), k + 95, k * 50, mat=ROCK)
    save(p, "ox_crushprop")


def ox_ribs():
    """갈비 굴: 벽을 따라 활처럼 휘어 자란 결정 갈비 네 쌍. 바닥의 등뼈 한 줄에서 갈라져 나왔다."""
    p = Piece()
    for k in range(9):
        shard(p, (-1.9 + k * .48, .2, .0), .34 + .1 * (k % 2), .16, 0, k * 37, VIO, seed=k)
    for k in range(4):
        x = -1.6 + k * 1.05
        for s in (-1, 1):
            h = 2.3 - .25 * abs(k - 1.5)
            pts = [(x, .2 + s * .1, .1), (x + .05, .2 + s * .85, .5), (x + .1, .2 + s * 1.15, 1.2), (x + .16, .2 + s * .95, h * .8), (x + .25, .2 + s * .45, h)]
            p.tube(pts, .15, TEAL, n=6, taper=.25)
    save(p, "ox_ribs")


def ox_plates():
    """공명판 창고: 두께 차례로 세운 결정 판 열둘. 얇은 쪽 셋은 저절로 울려 깨졌다."""
    p = Piece()
    for y in (-.45, .65):
        p.box((0, y, .16), (3.4, .16, .2), WOOD, (0, 0, 0), .02)
    for x in (-1.75, 1.75):
        p.box((x, .1, .6), (.14, 1.5, 1.2), WOOD, (0, 0, 0), .02)
    for k in range(12):
        x = -1.45 + k * .265
        w, h = .16 - .011 * k, 1.75 - .03 * k
        if k > 8:
            h *= (.35, .6, .25)[k - 9]
        p.box((x, .1, .25 + h / 2), (w, 1.05, h), TEAL, (0, .05 * (k % 2), .02), .01 if w > .05 else 0)
    for k in range(6):
        p.box((1.0 + .22 * (k % 4), -.8 - .15 * (k % 2), .03), (.3, .2, .03), TEAL, (.05, .1, k * .8), 0)
    pole(p, (-1.55, -.75, 0), (-1.1, -.55, .85), .03, seed=4), p.tube([(-1.12, -.62, .86), (-1.05, -.45, .88)], .09, HIDE, n=8)
    save(p, "ox_plates")


def ox_gauge():
    """울림을 재는 방: 울리면 흔들리는 추와 눈금 활. 추가 멈추지 않고 그은 홈이 눈금판 밖까지 나갔다."""
    p = Piece()
    frame(p, 2.2, 2.7, .13, .35)
    p.tube([(0, .3, 2.65), (.42, .22, .85)], .015, IRON, n=4), p.tube([(.42, .22, .9), (.44, .22, .62), (.46, .22, .5)], .15, IRON, n=10, taper=.2)
    ring(p, (0, .1, 1.95), 1.5, .05, WOOD, 22, "y", .3, math.pi * 1.2)
    for k in range(13):
        a = math.pi * (1.22 + .56 * k / 12)
        p.tube([(math.cos(a) * 1.42, .06, 1.95 + math.sin(a) * 1.42), (math.cos(a) * (1.25 if k % 3 == 0 else 1.33), .06, 1.95 + math.sin(a) * 1.33)], .018, PALE, n=4)
    p.box((0, -.25, .08), (3.0, .8, .14), OLD, (0, 0, 0), .03)
    for k in range(5):
        p.box((0, -.05 - .1 * k, .155), (1.0 + .5 * k, .03, .02), DARK, (0, 0, .02), 0)
    p.box((-1.35, -.5, .35), (.55, .4, .7), WOOD, (0, 0, .2), .03), p.box((-1.35, -.52, .72), (.42, .32, .04), PALE, (0, 0, .3), .005)
    save(p, "ox_gauge")


def ox_eatencart():
    """삼켜진 수레길: 결정이 자라 광차를 세로로 들어 올린 자리. 바퀴가 허공에 걸렸고 실린 짐이 쏟아지다 굳었다."""
    p = Piece()
    p.box((0, .3, 1.75), (1.0, 1.35, .75), PLATE, (1.05, .1, .2), .05), p.box((.02, -.12, 1.72), (.8, 1.1, .1), DARK, (1.05, .1, .2), .02)
    for s in (-1, 1):
        for q in (0, 1):
            wheel(p, (s * .58, .62 + .25 * q, 1.35 + .85 * q), .22, "x", IRON, 5, .035)
    for k in range(13):
        a = TAU * k / 13
        r = .5 + .3 * (k % 2)
        shard(p, (math.cos(a) * r, .3 + math.sin(a) * r * .8, 0), 1.2 + .55 * ((k * 5) % 4) / 2, .17, 9, math.degrees(a) - 90, TEAL if k % 5 else VIO, seed=k + 3)
    for k in range(7):
        stone(p, (-.4 + .16 * k, -.55 - .06 * (k % 3), .25 + .2 * (k % 3)), (.28, .25, .24), k + 30, k * 40, mat=VIO if k % 3 == 0 else ROCK)
    save(p, "ox_eatencart")


def ox_husk():
    """허물 벗은 자리: 포식자가 벗어 둔 등껍질. 마디 여섯이 이어진 채 배 쪽으로 갈라졌다."""
    p = Piece()
    for k in range(6):
        x, r = -1.75 + k * .68, .95 - .09 * abs(k - 2)
        def seg(u, v, x=x, r=r, k=k):
            a = math.pi * (.02 + .96 * u)
            q = r * (1 + .1 * v)
            return V((x + v * .72, .1 + math.cos(a) * q, math.sin(a) * q * (.95 - .05 * k) + .02 * math.sin(a * 9)))
        cloth(p, seg, 14, 3, SHELL)
        for s in (-1, 1):
            p.tube([(x + .5, .1 + s * r, .1), (x + .75, .1 + s * (r + .35), .45), (x + .8, .1 + s * (r + .6), .02)], .07, SHELL, n=5, taper=.35)
        shard(p, (x + .4, .1, r * .85), .45 - .04 * k, .1, -25, 90, VIO, seed=k)
    save(p, "ox_husk")


def ox_bonepit():
    """물든 뼈 구덩이: 결정이 밴 고기만 골라 먹고 뱉은 뼈 더미. 큰 갈비 사이로 자줏빛 결정이 돋았다."""
    p, g = Piece(), random.Random(36)
    heap(p, (0, .1, 0), 1.7, 1.2, .55, BONE, 8)
    for k in range(18):
        a, d = g.uniform(0, TAU), g.uniform(.3, 1.6)
        c = V((math.cos(a) * d, .1 + math.sin(a) * d * .7, .55 * (1 - (d / 1.8) ** 1.7) + .05))
        w = V((g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(-.1, .4))).normalized() * g.uniform(.2, .42)
        p.tube([c - w, c - w * .8, c + w * .8, c + w], .045, BONE, n=6)
    for k in range(5):
        x = -.9 + k * .42
        p.tube([(x, .55, .3), (x + .05, .35, 1.25 - .1 * abs(k - 2)), (x + .1, -.35, 1.35 - .1 * abs(k - 2)), (x + .12, -.75, .75)], .065, BONE, n=6, taper=.4)
    for k in range(6):
        shard(p, (-.8 + k * .33, .15 + .2 * (k % 2), .4), .55 + .2 * (k % 3), .1, (k - 2) * 8, k * 60, VIO, seed=k + 70)
    save(p, "ox_bonepit")


def ox_leanto():
    """남은 자의 움막: 큰 결정 판을 기대어 세운 움막. 가죽 문발이 걸렸고 밖에 신 한 켤레가 말라 있다."""
    p = Piece()
    for k in range(5):
        x = -1.2 + k * .6
        p.box((x, .75, 1.0), (.62, .11, 2.35), TEAL if k % 2 else OLD, (-.62, .03 * (k % 3 - 1), 0), .03)
    for x in (-1.4, 1.4):
        pole(p, (x, -.55, 0), (x, -.1, 1.9), .06, seed=int(x * 5 + 9))
    p.tube([(-1.55, -.1, 1.88), (1.55, -.1, 1.88)], .055, WOOD, n=7), hang(p, -.75, -.14, 1.88, 1.2, 1.6, HIDE, .1), hang(p, .75, -.14, 1.88, .95, .9, CLOTH, .1, 3)
    roll(p, (.5, .5, 0), .1, LINEN), lamp(p, (.75, -.4, 0), True)
    for s in (0, 1):
        p.box((-1.15 + .17 * s, -.85, .06), (.1, .27, .1), HIDE, (0, 0, .15), .02)
    save(p, "ox_leanto")


def ox_clawsill():
    """둥지로 내려가는 목: 드나들며 발톱으로 판 문턱. 골이 넷씩 여러 겹이고 양옆에 벗겨진 비늘이 쌓였다."""
    p = Piece()
    for s in (-1, 1):
        slab(p, (s * 1.75, .3, 0), 1.2, 2.5, .5, -.8 * s, 90, 45 + s, .6, jag=.3, nu=8, nv=9)
    stone(p, (0, .1, .22), (3.0, 1.6, .5), 47, 0, .1, ROCK, (-7, 0))
    for j in range(3):
        for k in range(4):
            x = -1.05 + j * .8 + k * .13
            p.tube([(x + .1, .75, .56), (x, .1, .5), (x - .08, -.6, .36)], .035, DARK, n=4)
    for k in range(9):
        x = (-1.3 if k % 2 else 1.25) + .1 * (k % 3)
        cloth(p, lambda u, v, x=x, k=k: V((x + (u - .5) * .4 * math.sin(math.pi * (.15 + .8 * v)), -.75 - .1 * (k // 2) + (v - .5) * .45, .05 + .05 * (k // 2) + .07 * math.sin(math.pi * u))), 4, 4, SHELL if k % 3 else VIO)
    save(p, "ox_clawsill")


# ================================================================ 장날의 광장
def oy_lightstair():
    """불빛이 새는 계단: 어디에도 닿지 않는 층계. 디딤마다 틈으로 불빛이 새고, 올라가면 한 칸이 더 생겨 있다."""
    p = Piece()
    for k in range(8):
        w = 1.9 - .05 * k
        p.box((-1.4 + k * .4, .2, .14 + k * .28), (.46, w, .2), ASHY, (.02 * (k % 2), 0, .02 * (k % 3 - 1)), .03), p.box((-1.4 + k * .4, .2, .02 + k * .28), (.34, w * .86, .1), LAMP, (0, 0, 0), 0)
        if k:
            p.box((-1.32 + k * .4, .75, k * .14), (.2, .22, k * .28), GONE, (0, 0, 0), .02)
    for s in (-1, 1):
        p.tube([(-1.6, .2 + s * .95, 1.0), (1.5, .2 + s * .8, 3.1)], .05, GONE, n=6)
        for k in range(0, 8, 2):
            p.tube([(-1.4 + k * .4, .2 + s * .9, .2 + k * .28), (-1.4 + k * .4, .2 + s * .9, 1.12 + k * .27)], .035, GONE, n=5)
    save(p, "oy_lightstair")


def oy_pricepole():
    """장날의 광장: 값을 거는 기둥. 줄 여섯에 이름표가 빽빽한데 가운데 줄은 새 이름표를 걸 자리만 비었다."""
    p = Piece()
    stone(p, (0, 0, .25), (1.5, 1.5, .5), 5, 0, .06, ASHY), p.tube([(0, 0, .4), (.03, 0, 2.4), (-.02, 0, 4.2)], .16, GONE, n=9, taper=.6), ring(p, (0, 0, 3.7), .5, .05, GONE, 18, "z")
    for k in range(6):
        a = TAU * k / 6 + .25
        e = V((math.cos(a) * 2.2, math.sin(a) * 1.9, 1.1))
        s = V((math.cos(a) * .5, math.sin(a) * .5, 3.7))
        pole(p, (e.x, e.y, 0), e, .05, GONE, k), p.tube([s, s.lerp(e, .5) - V((0, 0, .25)), e], .02, ROPE, n=4)
        for j in range(7):
            if k == 4 and j in (2, 3, 4):
                continue
            q = s.lerp(e, (j + 1) / 8) - V((0, 0, .25 * math.sin(math.pi * (j + 1) / 8) + .16))
            p.box(q, (.2, .025, .26), ASHY if j % 3 else PALE, (.1 * (j % 3 - 1), .15 * (j % 2), a + 1.57), .01)
    save(p, "oy_pricepole")


def oy_scales():
    """저울집 골목: 사람 키보다 큰 저울. 한쪽에 등, 한쪽에 재로 뜬 얼굴을 올려 얼굴 쪽이 가볍다."""
    p = Piece()
    stone(p, (0, .2, .2), (1.2, .8, .4), 7, 0, .06, ASHY), p.tube([(0, .2, .3), (0, .2, 2.75)], .12, GONE, n=9, taper=.7)
    a, b = V((-1.45, .2, 2.35)), V((1.45, .2, 2.95))
    p.tube([a, V((0, .2, 2.7)), b], .07, GONE, n=7), p.tube([(0, .12, 2.7), (0, .28, 2.7)], .16, IRON, n=10)
    for e, z in ((a, .85), (b, 1.55)):
        for k in range(3):
            w = TAU * k / 3
            p.tube([e, (e.x + math.cos(w) * .5, e.y + math.sin(w) * .45, z)], .014, IRON, n=4)
        p.sheet(lambda u, v, e=e, z=z: V((e.x + math.cos(u * TAU) * .55 * math.sin(v * math.pi) , e.y + math.sin(u * TAU) * .5 * math.sin(v * math.pi), z - .1 - .1 * math.cos(v * math.pi) * (1 if v < .5 else -.4))), 16, 6, RUST)
    lamp(p, (a.x, .2, .82), True)
    p.sheet(lambda u, v: V((b.x + math.cos(u * TAU) * .2 * math.sin(v * math.pi), .2 + math.sin(u * TAU) * .12 * math.sin(v * math.pi), 1.78 - .26 * math.cos(v * math.pi))), 12, 8, ASHY)
    for s in (-1, 1):
        p.box((b.x + s * .075, .085, 1.84), (.065, .04, .03), DARK, (0, 0, 0), 0)
    p.box((b.x, .08, 1.66), (.09, .04, .02), DARK, (0, 0, 0), 0)
    save(p, "oy_scales")


def oy_tagwall():
    """이름표 가게: 못마다 이름표가 걸린 진열벽. 팔린 것은 구멍이 둘이고, 맨 아래 하나만 구멍이 없다."""
    p, g = Piece(), random.Random(44)
    p.box((0, .25, 1.35), (3.2, .22, 2.6), ASHY, (-.03, 0, 0), .05), p.box((0, .05, 2.75), (3.6, .75, .14), GONE, (.16, 0, 0), .04)
    for r in range(6):
        for c in range(9):
            x, z = -1.36 + c * .34, 2.3 - r * .34
            if g.random() < .14 and (r, c) != (5, 6):
                p.tube([(x, .1, z + .08), (x, .02, z + .1)], .015, IRON, n=4)
                continue
            p.box((x, .09, z), (.25, .03, .2), RED if (r, c) == (5, 6) else (PALE, ASHY, GONE)[(r * 5 + c) % 3], (0, g.uniform(-.12, .12), 0), .01)
            for h in (() if (r, c) == (5, 6) else (-.06, .06) if (r + c) % 2 else (0,)):
                p.box((x + h, .07, z + .055), (.03, .02, .03), DARK, (0, 0, 0), 0)
    p.box((0, -.55, .45), (2.6, .55, .9), GONE, (0, 0, .02), .05), p.box((0, -.56, .93), (2.8, .7, .07), ASHY, (0, 0, .02), .02), p.box((-.7, -.6, 1.02), (.4, .3, .12), PALE, (0, 0, .3), .01)
    save(p, "oy_tagwall")


def oy_tollgate():
    """값을 치르는 문: 손을 대야 도는 문. 기둥 판에 손바닥이 겹겹이 찍혔고 하나만 아직 뜨겁다."""
    p = Piece()
    for x in (-1.5, 1.5):
        stone(p, (x, .1, 1.5), (.75, .7, 3.0), int(x * 4) + 12, 0, .06, ASHY), p.box((x, -.28, 1.35), (.52, .06, .8), GONE, (0, 0, 0), .02)
        for k in range(3):
            hot = x > 0 and k == 1
            z = 1.6 - k * .25
            p.box((x + .05 * (k - 1), -.32, z - .03), (.12, .03, .12), LAMP if hot else DARK, (0, 0, 0), 0)
            for f in range(4):
                p.box((x + .05 * (k - 1) - .048 + f * .032, -.32, z + .08), (.02, .03, .1), LAMP if hot else DARK, (0, 0, 0), 0)
    p.box((0, .1, 3.1), (3.9, .55, .35), GONE, (0, -.02, 0), .05), p.tube([(0, .1, 0), (0, .1, 1.35)], .1, IRON, n=9)
    for k in range(4):
        a = TAU * k / 4 + .35
        for z in (.55, 1.15):
            p.tube([(0, .1, z), (math.cos(a) * .95, .1 + math.sin(a) * .95, z)], .045, IRON, n=6)
    save(p, "oy_tollgate")


def oy_innbar():
    """문 닫은 여관: 걸상을 뒤집어 올린 긴 상. 걸상 다섯은 올렸는데 하나는 아직 빼 놓고 잔을 놓았다."""
    p = Piece()
    p.box((0, .2, .5), (3.2, .6, 1.0), GONE, (0, 0, 0), .04), p.box((0, .18, 1.04), (3.5, .85, .1), ASHY, (0, 0, 0), .03)
    for k in range(5):
        x = -1.35 + k * .55
        p.box((x, .2, 1.13), (.38, .38, .06), GONE, (0, 0, .1 * (k % 3 - 1)), .02)
        for a in (-.13, .13):
            for b in (-.13, .13):
                p.tube([(x + a, .2 + b, 1.15), (x + a * 1.3, .2 + b * 1.3, 1.65)], .028, GONE, n=5)
    p.box((1.35, -.75, .55), (.4, .4, .07), GONE, (0, 0, .4), .02)
    for a in (-.14, .14):
        for b in (-.14, .14):
            p.tube([(1.35 + a, -.75 + b, .53), (1.35 + a * 1.3, -.75 + b * 1.3, 0)], .03, GONE, n=5)
    p.tube([(1.45, .0, 1.09), (1.45, .0, 1.3)], .075, RUST, n=9, taper=1.15)
    save(p, "oy_innbar")


def oy_lampstack():
    """안 팔린 등: 값이 안 매겨져 쌓아 둔 등 더미. 유리마다 안쪽에서 문지른 손자국이 있다."""
    p = Piece()
    for r, n in enumerate((5, 4, 3, 1)):
        for k in range(n):
            for d in range(2 if r < 2 else 1):
                x, y, z = (k - (n - 1) / 2) * .52, .3 - d * .5 + .1 * r, r * .5
                top = r == 3
                p.box((x, y, z + .03), (.36, .36, .06), IRON, (0, 0, .1 * (k % 3 - 1)), .01), p.tube([(x, y, z + .06), (x, y, z + .4)], .145, LAMP if top else DEADGLASS, n=8), p.box((x, y, z + .43), (.36, .36, .06), IRON, (0, 0, .1 * (k % 3 - 1)), .01)
                if not d and not top:
                    p.box((x + .02, y - .15, z + .2), (.09, .02, .1), PALE, (0, .3, 0), 0)
    p.box((0, .05, -.02), (3.0, 1.4, .06), GONE, (0, 0, 0), .01), p.box((1.65, -.7, .25), (.5, .06, .4), ASHY, (-.2, 0, -.2), .02)
    save(p, "oy_lampstack")


# ================================================================ 빈 고치 굴
def oz_chewstep():
    """갉힌 계단: 떼가 갉아 낸 수로 층계. 디딤돌 끝마다 이빨 자국이 물결로 났고 아래로 갈수록 얇다."""
    p, g = Piece(), random.Random(51)
    for k in range(5):
        w = 2.8 - .2 * k
        n = 9
        p.box((0, 1.12 - (4 - k) * .45, .06 + k * .135), (w * .9, .5, .12 + k * .27), ROCK, (0, 0, 0), .04)
        for j in range(n):
            if g.random() < .05 + .07 * (4 - k):
                continue
            x = -w / 2 + w * (j + .5) / n
            d = .62 - .22 * abs(math.sin(j * 1.9 + k))
            p.box((x, .95 - (4 - k) * .45 - (.62 - d) / -2, .12 + k * .27), (w / n * 1.02, d, .27), OLD, (.03 * (j % 2), .03 * (j % 3 - 1), 0), .03)
    for k in range(12):
        stone(p, (g.uniform(-1.6, 1.6), -1.15 + g.uniform(-.25, .2), .06), (.2, .16, .12), k, k * 40, mat=OLD)
    p.tube([(-1.75, .9, .2), (-1.75, .95, 1.9)], .3, ALLOY, n=10, taper=.55)
    save(p, "oz_chewstep")


def oz_cocoon():
    """첫째 방: 어른이 서서 들어갈 빈 고치. 세로로 찢고 나간 틈이 벌어졌고 안쪽에 켜가 여섯이다."""
    p = Piece()
    drum(p, (0, .3, 0), 1.05, 3.1, WING, 1, .4, (-math.pi / 2, .8, .3, 2.2))
    for s in (-1, 1):
        cloth(p, lambda u, v, s=s: V((s * (.42 + .5 * u), -.72 - .35 * math.sin(u * 2.2), .35 + 1.85 * v + .06 * math.sin(v * 14 + s))), 4, 8, SHELL)
    for k in range(9):
        a = TAU * k / 9
        p.tube([(math.cos(a) * 1.75, .3 + math.sin(a) * 1.4, 0), (math.cos(a) * 1.15, .3 + math.sin(a) * 1.05, .5), (math.cos(a) * 1.0, .3 + math.sin(a) * .95, 1.3)], .07, SHELL, n=5, taper=.4)
    save(p, "oz_cocoon")


def oz_cocoonrow():
    """둘째 방: 뚜껑이 밀려난 작은 고치 여덟의 줄. 하나만 뚜껑이 닫혔고 겉이 눌려 있다."""
    p = Piece()
    for r in range(2):
        for k in range(4):
            x, y, z = -1.35 + k * .88 + .3 * r, .55 - .1 * r, .1 + r * .85
            shut = (r, k) == (0, 2)
            p.sheet(lambda u, v, x=x, y=y, z=z: V((x + math.cos(u * TAU) * .4 * (math.sin(v * math.pi / 2) ** .7 if v < 1 else 1), y + .85 - 1.45 * v, z + .4 + math.sin(u * TAU) * .4 * math.sin(v * math.pi / 2) ** .7)), 12, 6, WING)
            p.tube([(x, y - .6, z + .4), (x, y - .56, z + .4)], .37, SHELL if shut else DARK, n=12), ring(p, (x, y - .6, z + .4), .39, .055, SHELL, 14, "y")
            if not shut and (k + r) % 2 == 0:
                p.tube([(x + .1, -1.0 - .1 * k, .05), (x + .13, -1.02 - .1 * k, .12)], .32, SHELL, n=11)
    save(p, "oz_cocoonrow")


def oz_lungwall():
    """숨 쉬는 벽의 방: 얇은 막이 갈비 사이마다 부푼 벽. 바람이 드나들어 숨 쉬는 것처럼 보인다."""
    p = Piece()
    X = [-1.9, -1.0, 0, 1.0, 1.9]
    for k, x in enumerate(X):
        h = 2.9 - .22 * abs(k - 2) ** 1.5
        p.tube([(x * 1.1, -.35, 0), (x * 1.04, .1, h * .35), (x, .35, h * .75), (x * .9, .1, h)], .12, SHELL, n=7, taper=.6)
    for k in range(4):
        a, b = X[k], X[k + 1]
        cloth(p, lambda u, v, a=a, b=b, k=k: V((a + (b - a) * u, .25 - (.5 if k % 2 else -.05) * math.sin(math.pi * u) * math.sin(math.pi * v), .15 + (2.55 - .2 * abs(k - 1.5)) * v)), 7, 8, WING)
    for k in range(6):
        p.tube([(-1.8 + k * .7, .0, .5 + .3 * (k % 3)), (-1.5 + k * .7, -.02, 1.3 + .2 * (k % 2))], .025, "crystal_violet", n=4)
    save(p, "oz_lungwall")


def oz_sealcap():
    """봉한 방: 밀랍으로 막은 여섯 모 방 열여섯. 넷은 창끝을 박아 다시 못 열게 했다."""
    p = Piece()
    for r in range(5):
        for k in range(4 - (r % 2)):
            x, z = -1.2 + k * .8 + (r % 2) * .4, .5 + r * .62
            ring(p, (x, .2, z), .43, .1, SHELL, 6, "y", 1.0, TAU / 12), p.tube([(x, .32, z), (x, .1, z), (x, .02, z)], .38, WAX, n=6, taper=.8)
            if (r * 3 + k) % 4 == 1:
                p.tube([(x, .1, z), (x + .12, -.55, z + .16)], .03, WOOD, n=6), p.tube([(x + .02, .02, z + .02), (x + .04, -.1, z + .05)], .06, IRON, n=6)
    p.box((0, .5, 1.7), (3.4, .35, 3.2), SHELL, (0, 0, 0), .12)
    save(p, "oz_sealcap")


def oz_waxfall():
    """밀랍이 굳은 방: 벽에서 흘러내리다 굳은 밀랍 폭포. 긁어 가던 주걱과 통이 그대로 묻혔다."""
    p = Piece()
    def f(u, v):
        x = (u - .5) * 3.2
        lump = .16 * abs(math.sin(u * 19)) + .1 * math.sin(u * 7)
        y = .7 - .35 * v - 1.05 * max(0, v - .72) / .28 * (.7 + .4 * math.sin(u * 11)) - lump * (.4 + v)
        return V((x * (1 + .12 * v), y, 2.8 * (1 - v) ** 1.0 * (1 - .12 * math.sin(u * 9)) + .03))
    cloth(p, f, 34, 14, WAX)
    for k in range(7):
        p.tube([(-1.4 + k * .46, .3, 2.5 - .1 * (k % 3)), (-1.42 + k * .46, .05, 1.6), (-1.42 + k * .46, -.12, .9 + .3 * (k % 2))], .09, WAX, n=6, taper=.35)
    p.tube([(.7, -.75, .0), (.72, -.85, .42)], .26, WOOD, n=11, taper=1.1), p.tube([(.72, -.86, .38), (.72, -.87, .45)], .24, WAX, n=11), p.tube([(-.7, -.95, .1), (-.55, -.5, .65)], .035, WOOD, n=6), p.box((-.74, -1.08, .06), (.2, .26, .03), IRON, (.2, 0, -.3), .01)
    save(p, "oz_waxfall")


def oz_hideout():
    """숨은 이의 고치: 누운 고치의 입구를 외투로 가린 잠자리. 안에서 등 하나를 천으로 싸 빛을 죽였다."""
    p = Piece()
    p.sheet(lambda u, v: V((-1.5 + 3.0 * v, .3 + math.cos(u * TAU) * .95 * math.sin(math.pi * (.12 + .76 * v)) ** .6, .85 + math.sin(u * TAU) * .88 * math.sin(math.pi * (.12 + .76 * v)) ** .6)), 18, 10, WING)
    for x in (-.8, 0, .8):
        ring(p, (x, .3, .85), .93, .05, SHELL, 20, "x")
    p.box((.3, -.62, .75), (1.0, .12, 1.1), DARK, (0, 0, 0), .05), p.tube([(-.3, -.75, 1.4), (.9, -.75, 1.42)], .035, WOOD, n=6), hang(p, .3, -.78, 1.4, 1.1, 1.05, CLOTH, .08)
    p.box((1.35, -.8, .22), (.5, .35, .42), HIDE, (0, 0, .3), .07), lamp(p, (-.6, -.95, 0)), hang(p, -.6, -1.02, .42, .34, .3, LINEN)
    for k in range(4):
        stone(p, (-1.2 + k * .8, .3, .06), (.4, 1.1, .22), k + 4, 0, .1, ROCK)
    save(p, "oz_hideout")


def oz_burst():
    """뚫고 나간 벽: 안에서 밖으로 터진 벌집 벽. 여섯 모 방이 찢겨 젖혀지고 부스러기가 한쪽으로만 튀었다."""
    p, g = Piece(), random.Random(58)
    for r in range(6):
        for k in range(6 - (r % 2)):
            x, z = -2.0 + k * .8 + (r % 2) * .4, .35 + r * .6
            d = math.hypot(x * .9, z - 1.5)
            if d < 1.0:
                continue
            out = max(0, 1.9 - d) * .75
            ring(p, (x, .5 - out, z), .43, .1 - .03 * (d < 1.6), SHELL, 6, "y", 1.0 if d > 1.7 else .7, TAU / 12 + r), p.tube([(x, .62 - out, z), (x, .66 - out, z)], .36, DARK if (r + k) % 3 else WAX, n=6)
    for k in range(22):
        a, d = -math.pi / 2 + g.uniform(-.7, .7), g.uniform(.5, 1.7)
        p.box((math.cos(a) * d, math.sin(a) * d + .1, .04), (g.uniform(.12, .35), g.uniform(.08, .2), .05), SHELL if k % 3 else WING, (g.uniform(-.2, .2), g.uniform(-.2, .2), g.uniform(0, 3)), .01)
    save(p, "oz_burst")


ALL = {k: v for k, v in list(globals().items()) if k[:3] in ("oq_", "ox_", "oy_", "oz_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
