"""잿불 삼킨 균열·울리는 균열의 방마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」. 「제 물건 없음」이던 스물다섯 곳).

잿불 삼킨 균열은 재가 사람 사는 거리를 흉내 낸 곳이라 물건마다 한 군데씩 틀렸다. 울리는 균열은 떼가 갉고 간 자리와 창백한 이들이 버틴 자리다.
앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_swallow.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import ring  # noqa: E402
from field_kit import IRON, PALE, Piece, ROPE, SOIL, Vector, WOOD, heap, loop, pole, stone  # noqa: E402
from glim_kit import chain, ladder  # noqa: E402
from last_kit import ASHY, GONE, SHELL, WING, front  # noqa: E402
from own_abbey import ASH, LINEN, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, PLATE, RUST, wheel  # noqa: E402
from rift_kit import ROCK, shard  # noqa: E402

TAU = math.tau
LAMP = "ember_heart"


def seat(p, x, y, yaw=0.0, back=.55, mat=GONE):
    """재로 빚은 의자."""
    c, s = math.cos(yaw), math.sin(yaw)
    at = lambda u, v, z: (x + u * c - v * s, y + u * s + v * c, z)
    p.box(at(0, 0, .46), (.5, .48, .07), mat, (0, 0, yaw), .02), p.box(at(0, .22, .46 + back / 2), (.5, .06, back), mat, (0, 0, yaw), .02)
    for u in (-.2, .2):
        for v in (-.19, .19):
            p.box(at(u, v, .22), (.06, .06, .44), mat, (0, 0, yaw), 0)


# ================================================================ 잿불 삼킨 균열
def oe_citygate():
    """켜져 있는 도시: 어느 도시인지 적지 못한 환영 문. 이름 자리에 글자 대신 손자국이 눌렸고 등 하나만 켜졌다."""
    p = Piece()
    for x in (-1.9, 1.9):
        stone(p, (x, .1, 1.7), (.8, .8, 3.4), int(x * 3) + 9, 0, .07, ASHY), p.box((x, .1, 3.45), (1.05, 1.05, .2), GONE, (0, 0, 0), .04)
    p.box((0, .1, 3.1), (3.2, .3, .7), GONE, (0, .03, 0), .04)
    for k in range(4):
        x = -1.0 + k * .66
        p.box((x, -.06, 3.05), (.26, .03, .28), DARK, (0, 0, 0), 0)
        for f in range(4):
            p.box((x - .1 + f * .066, -.06, 3.28), (.04, .03, .18), DARK, (0, 0, 0), 0)
    p.tube([(1.45, -.3, 2.5), (1.45, -.3, 2.72)], .11, LAMP, n=8), p.tube([(1.45, -.3, 2.72), (1.45, -.3, 2.8)], .15, IRON, n=8), p.tube([(1.45, -.3, 2.8), (1.6, 0, 3.0)], .025, IRON, n=4)
    p.save("oe_citygate")


def oe_laundry():
    """첫 골목: 재로 된 빨랫줄. 널린 옷이 모두 한 사람 것이고 소매마다 손이 하나씩 더 달렸다."""
    p = Piece()
    for x in (-1.9, 1.9):
        pole(p, (x, 0, 0), (x * 1.03, 0, 2.3), .07, GONE, int(x * 3) + 7)
    p.tube([(-1.95, 0, 2.2), (0, 0, 2.0), (1.95, 0, 2.2)], .02, ROPE, n=4)
    for k in range(4):
        x = -1.3 + k * .86
        z = 2.03 + .04 * abs(x)
        def shirt(u, v, x=x, z=z):
            return Vector((x + (u - .5) * (.52 + .1 * v), .05 * math.sin(u * 9 + v * 4), z - v * .85))
        p.sheet(shirt, 8, 6, LINEN)
        for s, n in ((-1, 2), (1, 1 + k % 2)):
            for j in range(n):
                q = Vector((x + s * .25, 0, z - .08 - j * .24))
                p.tube([q, q + Vector((s * .16, -.03, -.24)), q + Vector((s * .18, -.03, -.5))], .06, LINEN, n=6), p.tube([q + Vector((s * .18, -.03, -.5)), q + Vector((s * .18, -.04, -.62))], .035, ASHY, n=5)
    p.save("oe_laundry", (LINEN,))


def oe_oven():
    """빵 굽는 집 앞: 식은 화덕. 안에서 구워진 것은 빵이 아니라 작은 집들이다."""
    p = Piece()
    p.sheet(lambda u, v: Vector((math.cos(math.pi * u) * 1.25 * math.cos(v * 1.35), .4 + math.sin(v * 1.35) * .3 * 0 + (v) * .9, .55 + math.sin(math.pi * u) * 1.2 * math.cos(v * 1.35))), 16, 6, ASHY)
    p.box((0, .5, .28), (2.7, 1.8, .56), GONE, (0, 0, 0), .05), p.tube([(0, -.42 + .8, .9), (0, .43, .9)], .75, DARK, n=16)
    p.tube([(0, .7, 1.6), (0, .75, 2.6)], .24, GONE, n=9)
    p.box((0, -.55, .6), (1.7, .7, .07), WOOD, (0, 0, 0), .02)
    for k in range(5):
        x, h = -.62 + k * .31, .2 + .07 * (k % 3)
        p.box((x, -.55, .64 + h / 2), (.22, .24, h), ASHY, (0, 0, .1 * (-1) ** k), .02), p.box((x, -.55, .66 + h), (.27, .16, .16), GONE, (.78, 0, .1 * (-1) ** k), .01), p.box((x, -.68, .72), (.06, .02, .1), DARK if k != 2 else LAMP, (0, 0, .1 * (-1) ** k), 0)
    pole(p, (.95, -.9, 0), (1.35, .1, 1.6), .035, seed=4)
    p.save("oe_oven", (ASHY,))


def oe_fivewell():
    """다섯 창의 마당: 다섯 창이 함께 내려다보는 우물. 두레박 다섯이 저마다 다른 길이로 매달려 닿지 못했다."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, .7)], .95, ASHY, n=16), p.tube([(0, 0, .7), (0, 0, .72)], .72, DARK, n=16), loop(p, (0, 0, .72), .92, .09, GONE, n=18, m=6)
    for k in range(5):
        a = TAU * k / 5 + .3
        x, y = math.cos(a), math.sin(a)
        p.tube([(x * 1.25, y * 1.25, 0), (x * 1.2, y * 1.2, 1.9), (x * .5, y * .5, 2.35)], .06, GONE, n=6)
        z = 1.95 - k * .22
        p.tube([(x * .5, y * .5, 2.33), (x * .5, y * .5, z)], .016, ROPE, n=4), p.tube([(x * .5, y * .5, z - .28), (x * .5, y * .5, z)], .12, WOOD, n=9, taper=1.2)
    p.save("oe_fivewell")


def oe_seventhseat():
    """식탁이 차려진 방: 의자를 쌓아 올린 더미. 식탁보다 의자가 많고 맨 위 의자만 사람 쪽으로 돌아앉았다."""
    p = Piece()
    for x, y, w in ((-1.0, .1, .2), (-.35, .5, 1.8), (.4, .2, -.5), (1.05, .4, 2.6), (.05, -.4, .9)):
        seat(p, x, y, w)
    for x, y, z, w in ((-.55, .2, .62, .7), (.5, .3, .62, 2.2), (0, .3, 1.25, 0)):
        q = Piece.__new__(Piece)
        q.bm, q.mats = p.bm, p.mats
        n = len(p.bm.verts)
        seat(q, x, y, w, .7)
        p.bm.verts.ensure_lookup_table()
        for v in p.bm.verts[n:]:
            v.co.z += z
    p.box((0, .22, 1.78), (.4, .35, .05), LINEN, (0, 0, 0), .02), p.tube([(0, .22, 1.8), (0, .22, 1.95)], .07, LAMP, n=7)
    p.save("oe_seventhseat")


def oe_abbeywindow():
    """수도원의 창: 수도원 둥근 창이 재로 되살아난 것. 살이 여섯이어야 하는데 일곱이고 유리마다 다른 하늘이 비친다."""
    p = Piece()
    p.tube([(0, .32, 1.75), (0, -.02, 1.75)], 1.6, ASHY, n=26), ring(p, (0, -.04, 1.75), 1.5, .13, GONE, 28), p.box((0, .15, .12), (2.6, .9, .24), GONE, (0, 0, 0), .04)
    for k in range(7):
        a, b = TAU * k / 7 + .2, TAU * (k + 1) / 7 + .2
        c = Vector((0, -.05, 1.75))
        f = lambda t, r: Vector((math.cos(t) * r, -.045, 1.75 + math.sin(t) * r))
        p.sheet(lambda u, v, a=a, b=b: f(a + .1 + (b - a - .2) * u, .42 + v * .92), 5, 2, ("gl_window", DARK, "hm_glass", DARK, "crystal_violet", DARK, "hm_glass")[k])
        p.tube([c + (f(a, 1.45) - c) * .2, f(a, 1.45)], .07, GONE, n=6)
    ring(p, (0, -.05, 1.75), .34, .07, GONE, 16)
    p.save("oe_abbeywindow", ("gl_window", DARK, "hm_glass", "crystal_violet"))


def oe_wickbed():
    """등지기의 집: 심지를 이불처럼 덮어 재운 침상. 머리맡 등잔이 사람 베개 자리에 누웠다."""
    p, g = Piece(), random.Random(9)
    p.box((0, 0, .32), (1.2, 2.3, .16), WOOD, (0, 0, 0), .02), p.box((0, 1.15, .75), (1.3, .1, 1.1), GONE, (0, 0, 0), .03), p.box((0, 0, .45), (1.08, 2.1, .14), LINEN, (0, 0, 0), .05)
    for s in (-1, 1):
        for y in (-1.05, 1.05):
            p.box((s * .54, y, .15), (.1, .1, .3), WOOD, (0, 0, 0), .01)
    for k in range(15):
        y = -.95 + k * .098
        p.tube([(-.62, y, .3 + g.uniform(-.1, .05)), (-.5, y, .53), (0, y + g.uniform(-.03, .03), .58), (.5, y, .53), (.62, y, .28 + g.uniform(-.1, .05))], .035, PALE if k % 3 else "char_stalk", n=5)
    p.tube([(0, .62, .62), (0, .95, .62)], .13, "levy_dead_glass", n=9), p.tube([(0, .56, .62), (0, .62, .62)], .17, IRON, n=9), p.tube([(0, .95, .62), (0, 1.02, .62)], .15, IRON, n=9)
    p.save("oe_wickbed")


def oe_longshadow():
    """저녁이 긴 거리: 해 없는 저녁의 그림자 재는 돌. 막대는 짧은데 바닥에 탄 그림자는 세 배로 길고 끝이 갈라졌다."""
    p = Piece()
    p.tube([(-1.6, .4, 0), (-1.6, .4, .25)], .75, ASHY, n=16), p.tube([(-1.6, .4, .25), (-1.6, .4, .32)], .62, GONE, n=16), p.tube([(-1.6, .4, .3), (-1.5, .4, 1.35)], .07, IRON, n=7, taper=.4)
    def shade(u, v):
        w = .09 + .2 * u
        return Vector((-1.0 + u * 3.6, .35 - u * 1.0 + (v - .5) * 2 * w, .03))
    p.sheet(shade, 10, 2, DARK)
    for s in (-1, 1):
        p.sheet(lambda u, v, s=s: Vector((2.55 + u * .8, -.64 + s * (.14 + u * .3) + (v - .5) * .22 * (1 - u), .03)), 4, 2, DARK)
    for k in range(5):
        p.box((-.6 + k * .7, .75 - k * .13, .06), (.1, .26, .12), GONE, (0, 0, .28), .01)
    p.save("oe_longshadow", (DARK,))


def oe_lonedoor():
    """문짝 없는 집: 집에서 떨어져 나와 홀로 선 문짝. 문틀도 없이 섰고 양쪽 다 바깥에서 잠겼다."""
    p = Piece()
    p.box((0, 0, 1.2), (1.15, .12, 2.3), WOOD, (0, 0, 0), .02), p.box((0, 0, .06), (1.7, .8, .12), ASHY, (0, 0, 0), .03)
    for s in (-1, 1):
        for z in (.55, 1.85):
            p.box((0, s * .08, z), (1.1, .04, .14), IRON, (0, 0, 0), .01)
        p.box((0, s * .13, 1.2), (.9, .08, .16), GONE, (0, .04 * s, 0), .02)
        for x in (-.4, .4):
            p.box((x, s * .12, 1.2), (.1, .14, .3), IRON, (0, 0, 0), .01)
        ring(p, (.36 * s, s * .12, .95), .09, .02, IRON, 10)
    p.save("oe_lonedoor")


def oe_shutters():
    """창이 꺼지는 밤: 떨어져 쌓인 덧문 더미. 꺼진 창마다 하나씩 떨어졌고 안쪽에는 손톱 자국이 줄지어 있다."""
    p, g = Piece(), random.Random(14)
    for k in range(9):
        x, y, z = g.uniform(-1.3, 1.3), g.uniform(-.5, .6), .1 + k * .1
        a, b, w = g.uniform(-.25, .25), g.uniform(-.2, .2), g.uniform(-1.2, 1.2)
        p.box((x, y, z), (1.1, 1.5, .07), WOOD if k % 3 else GONE, (a, b, w), .01)
        c, s = math.cos(w), math.sin(w)
        for j in range(4):
            u = -.3 + j * .2
            p.box((x + u * c, y + u * s, z + .045), (.03, .8, .02), DARK, (a, b, w), 0)
    p.box((.2, .75, 1.1), (1.15, .08, 1.7), WOOD, (-.32, 0, .1), .01)
    for j in range(5):
        p.box((-.15 + j * .15, .57, 1.2), (.025, .03, .75), DARK, (-.32, .05, .1), 0)
    p.save("oe_shutters")


def oe_threecairns():
    """이름 없는 갈림길: 지나간 사람이 하나씩 얹고 간 돌탑 셋. 셋이 같은 모양이고 셋 다 맨 위 돌이 젖어 있다."""
    p = Piece()
    for j, x in enumerate((-1.3, 0, 1.3)):
        z = 0
        for k in range(6):
            s = .85 - k * .12
            stone(p, (x + .04 * (-1) ** k, .15 * (j % 2), z + s * .19), (s, s * .85, s * .42), k + 3, 40 * k, .1, ASHY if k < 5 else "kp_hood")
            z += s * .37
    p.tube([(-1.3, .1, .06), (0, -.5, .05), (1.3, .1, .06)], .03, ROPE, n=4)
    p.save("oe_threecairns")


def oe_turnback():
    """갈림길 돌아가는 쪽: 되돌아온 사람이 문질러 지운 화살 돌. 화살 자국 셋이 겹쳤고 발치에 닳은 정이 놓였다."""
    p = Piece()
    stone(p, (0, .1, .95), (1.9, .5, 1.9), 7, 6, .07, ASHY), stone(p, (0, .1, .1), (2.4, 1.0, .3), 8, -4, .1, GONE)
    for k, (a, z) in enumerate(((0, 1.35), (2.7, 1.0), (.6, .65))):
        c = Vector((0, -.19, z))
        e = Vector((math.cos(a), 0, math.sin(a) * .5))
        p.tube([c - e * .5, c + e * .5], .035, DARK if k else GONE, n=4)
        for s in (-1, 1):
            t = Vector((math.cos(a + math.pi + s * .6), 0, math.sin(a + math.pi + s * .6) * .7))
            p.tube([c + e * .5, c + e * .5 + t * .28], .035, DARK if k else GONE, n=4)
    p.tube([(.7, -.65, .05), (1.1, -.75, .07)], .03, IRON, n=5, taper=.5)
    p.save("oe_turnback")


def oe_throat():
    """삼킨 도시의 골목: 등불을 삼키던 목구멍. 가로등 다섯이 통째로 빨려 들어가다 목에 걸려 굽었다."""
    p = Piece()
    prof = ((0, 1.7, .05), (.25, 1.5, .5), (.5, 1.15, .75), (.7, .85, .55), (.85, .7, .2), (1, .6, .02))
    def f(u, v):
        k = round(v * 5)
        a = u * TAU
        r = prof[k][1] * (1 + .06 * math.sin(u * TAU * 5))
        return Vector((math.cos(a) * r, math.sin(a) * r * .8, prof[k][2] * (1 + .15 * math.sin(u * TAU * 3))))
    p.sheet(f, 24, 5, GONE), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .62 * v, math.sin(u * TAU) * .5 * v, .04)), 14, 2, "fy_melt")
    for k in range(5):
        a = TAU * k / 5 + .5
        x, y = math.cos(a), math.sin(a) * .8
        p.tube([(x * .4, y * .4, .1), (x * .75, y * .75, .95), (x * 1.25, y * 1.25, 1.75 + .2 * (k % 2)), (x * 1.6, y * 1.6, 1.8)], .055, IRON, n=6)
        q = Vector((x * 1.6, y * 1.6, 1.55))
        p.tube([q, q + Vector((0, 0, .22))], .12, "levy_dead_glass", n=7), p.tube([q + Vector((0, 0, .22)), q + Vector((0, 0, .3))], .16, IRON, n=7)
    p.save("oe_throat")


# ================================================================ 울리는 균열
def oh_footprints():
    """발자국이 돌아선 곳: 굳은 재 바닥에 남은 발자국 두 줄. 들어간 줄은 깊고 돌아 나온 줄은 뛰어 벌어졌다."""
    p = Piece()
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * 2.5 * v * (1 + .08 * math.sin(u * TAU * 5)), math.sin(u * TAU) * 1.35 * v * (1 + .08 * math.sin(u * TAU * 5)), .1 * (1 - v ** 6))), 28, 6, ASH)
    for k in range(6):
        x = -1.75 + k * .5
        for i, (dx, dz) in enumerate(((0, .22), (.13, .14))):
            p.tube([(x + dx * 0, -.45 + .2 * (k % 2), .095), (x + dx * 0, -.45 + .2 * (k % 2), .115)], .1 - .03 * i, DARK, n=8), p.tube([(x + .16, -.45 + .2 * (k % 2), .095), (x + .16, -.45 + .2 * (k % 2), .112)], .07, DARK, n=8)
    for k in range(4):
        x = 1.3 - k * .95
        p.tube([(x, .5 + .3 * (k % 2), .095), (x, .5 + .3 * (k % 2), .118)], .1, DARK, n=8), p.tube([(x - .19, .5 + .3 * (k % 2), .095), (x - .19, .5 + .3 * (k % 2), .115)], .075, DARK, n=8)
    p.box((1.65, 0, .14), (.4, .3, .16), "hide", (.1, 0, .5), .05), p.tube([(1.85, .1, .16), (2.15, .3, .1)], .03, ROPE, n=4)
    p.save("oh_footprints", (ASH,))


def oh_wingdrift():
    """첫 떼: 바람에 쓸려 벽처럼 쌓인 날개 둔덕. 얇은 날개가 비늘처럼 겹쳤고 가운데 사람 하나가 지나간 틈이 있다."""
    p, g = Piece(), random.Random(2)
    heap(p, (-1.1, .1, 0), 1.0, .7, .7, SHELL, 3), heap(p, (1.15, .1, 0), 1.0, .7, .85, SHELL, 5)
    for k in range(64):
        s = -1 if k % 2 else 1
        a, d = g.uniform(0, TAU), g.uniform(.1, .95)
        x, y = s * 1.12 + math.cos(a) * d * .95, .1 + math.sin(a) * d * .65
        z = .75 * (1 - d ** 1.7) + .04
        w, t = g.uniform(0, TAU), g.uniform(.3, 1.0)
        L = g.uniform(.45, .75)
        e = Vector((math.cos(w), math.sin(w), t)).normalized()
        n = Vector((-math.sin(w), math.cos(w), 0))
        c = Vector((x, y, z))
        p.sheet(lambda u, v, c=c, e=e, n=n, L=L: c + e * L * u + n * (v - .5) * .26 * math.sin(math.pi * min(1, u * .92 + .08)) ** .6, 4, 1, WING)
    p.save("oh_wingdrift", (WING,))


def oh_gnawed():
    """갉아 놓은 도관: 물결무늬로 파먹힌 도관 토막. 아래쪽은 종잇장처럼 얇아졌고 이빨 부스러기가 고였다."""
    p = Piece()
    def f(u, v):
        x, a = (u - .5) * 3.6, v * TAU
        bite = max(0, math.sin(u * 17 + 2 * math.sin(a * 2)) - .15) * .32 * max(0, math.cos(a + 1.9)) ** .6
        r = .78 - bite
        return Vector((x, .1 + math.cos(a) * r, .85 + math.sin(a) * r))
    p.sheet(f, 40, 22, ALLOY)
    for x in (-1.8, 1.8):
        ring(p, (x, .1, .85), .76, .09, PLATE, 20, "x"), p.tube([(x * .985, .1, .85), (x * .99, .1, .85)], .66, DARK, n=18)
    heap(p, (0, -.95, 0), 1.3, .35, .22, RUST, 7)
    for x in (-1.2, 1.2):
        stone(p, (x, .1, .1), (.5, 1.2, .3), int(x * 5) + 9, 0, .08, ROCK)
    p.save("oh_gnawed", (ALLOY,))


def oh_parting():
    """갈라지는 물결: 떼가 둘로 갈라져 비껴간 등 돌. 뒤는 성한데 양옆 돌바닥은 물길처럼 파였다."""
    p = Piece()
    stone(p, (0, .2, .6), (.8, .8, 1.2), 5, 20, .07, ROCK), p.tube([(0, .2, 1.2), (0, .2, 1.28)], .24, IRON, n=9), p.tube([(0, .2, 1.28), (0, .2, 1.62)], .14, "levy_dead_glass", n=8), p.tube([(0, .2, 1.62), (0, .2, 1.74)], .23, IRON, n=9, taper=.4)
    for s in (-1, 1):
        for j in range(2):
            path = [Vector((s * (.35 + j * .5), -1.6, 0)), Vector((s * (.95 + j * .6), -.5, 0)), Vector((s * (1.1 + j * .7), .5, 0)), Vector((s * (.95 + j * .75), 1.7, 0))]
            def bank(u, v, path=path, j=j):
                k = min(2, int(u * 3)); t = u * 3 - k
                c = path[k].lerp(path[k + 1], t)
                return c + Vector(((v - .5) * (.62 - .16 * j), 0, .17 * math.sin(math.pi * v) * math.sin(math.pi * (.08 + .84 * u)) * (1 + .3 * math.sin(u * 21))))
            p.sheet(bank, 15, 5, SOIL)
    p.save("oh_parting")


def oh_lightningrod():
    """메아리 번개 굴: 창 열둘을 엮어 세운 번개 받이. 끝이 녹아 붙었고 둘레 모래가 유리로 굳었다."""
    p, g = Piece(), random.Random(6)
    for k in range(12):
        a = TAU * k / 12
        p.tube([(math.cos(a) * .85, math.sin(a) * .85, 0), (math.cos(a) * .16, math.sin(a) * .16, 1.7), (math.cos(a + 2.6) * .22, math.sin(a + 2.6) * .22, 2.5)], .03, WOOD, n=5)
    p.tube([(0, 0, 1.55), (0, 0, 1.85)], .24, ROPE, n=10), p.tube([(0, 0, 2.3), (.03, 0, 2.75), (-.02, .02, 3.1)], .19, RUST, n=8, taper=.25)
    for k in range(9):
        a = TAU * k / 9 + .2
        shard(p, (math.cos(a) * 1.25, math.sin(a) * 1.15, 0), .3 + g.uniform(0, .3), .09, 50, math.degrees(a) + 90, "hm_glass", 5, seed=k)
    p.save("oh_lightningrod")


def oh_spearcradle():
    """버려진 창의 숲: 부러진 창을 눕힌 창 무덤. 부러진 자루를 가지런히 모아 이름 천을 한 줄로 이었다."""
    p = Piece()
    for x in (-1.2, 1.2):
        pole(p, (x, -.7, 0), (x * .9, -.1, .85), .05, seed=int(x * 5) + 9), pole(p, (x, .5, 0), (x * .9, -.05, .85), .05, seed=int(x * 7) + 9)
    for k in range(10):
        y, z = -.12 + (k % 5) * .06 - .12 * 0, .78 + (k // 5) * .08
        p.tube([(-1.55 + .1 * (k % 3), y - .1, z), (.9 + .14 * (k % 4), y - .1, z)], .026, WOOD, n=5), p.tube([(-1.55 + .1 * (k % 3), y - .1, z), (-1.8 + .1 * (k % 3), y - .1, z)], .05, ALLOY, n=5, taper=.1)
    for k in range(9):
        x = -1.1 + k * .27
        p.sheet(lambda u, v, x=x, k=k: Vector((x + (u - .5) * .15, -.3 - .04 * math.sin(v * 3 + k), .8 - v * (.38 + .1 * (k % 3)))), 2, 4, LINEN if k % 3 else "salt_red")
    p.tube([(-1.2, -.3, .82), (1.2, -.3, .82)], .015, ROPE, n=4)
    p.save("oh_spearcradle", (LINEN, "salt_red"))


def oh_queenegg():
    """알집의 방: 벽만 한 알 하나. 껍질에 방 모양 여섯 모 자국이 눌렸고 옆구리를 안에서 한 번 두드려 금이 갔다."""
    p = Piece()
    def f(u, v):
        a, b = u * TAU, v * math.pi
        r = 1.0 + .03 * math.cos(a * 6) * math.sin(b * 7)
        return Vector((math.cos(a) * math.sin(b) * r, math.sin(a) * math.sin(b) * r * .9, 1.35 - math.cos(b) * 1.35))
    p.sheet(f, 24, 14, WING)
    for k in range(9):
        a = TAU * k / 9
        p.tube([(math.cos(a) * 1.7, math.sin(a) * 1.5, 0), (math.cos(a) * 1.15, math.sin(a) * 1.0, .35), (math.cos(a) * .98, math.sin(a) * .88, 1.0 + .3 * (k % 2))], .16, SHELL, n=6, taper=.3)
    c = Vector((.25, -.94, 1.55))
    for a, ln in ((.3, .5), (1.5, .42), (2.6, .55), (3.9, .4), (5.2, .5)):
        q = c + Vector((math.cos(a) * ln, .06, math.sin(a) * ln))
        p.tube([c, c.lerp(q, .5) + Vector((.04, -.02, .05)), q], .03, DARK, n=4, taper=.4)
    p.save("oh_queenegg")


def oh_locked():
    """두 떼의 다툼: 서로 문 채 굳은 큰 껍질 둘. 뿔이 상대의 등을 꿰었고 다리가 얽혀 떨어지지 않았다."""
    p = Piece()
    for s in (-1, 1):
        def shell(u, v, s=s):
            a, b = u * TAU, v * math.pi
            return Vector((s * (.85 - math.cos(b) * .95), .12 * s + math.cos(a) * math.sin(b) * .55, .62 + .1 * math.sin(b) + math.sin(a) * math.sin(b) * .42))
        p.sheet(shell, 14, 9, SHELL)
        for k in range(4):
            ring(p, (s * (.55 + k * .3), .12 * s, .66), .54 - .07 * k, .035, DARK, 14, "x")
        p.tube([(s * .1, .1 * s, .9), (-s * .4, .02, 1.35), (-s * .85, -.05 * s, 1.0)], .13, WING, n=7, taper=.15)
        for k in range(3):
            for t in (-1, 1):
                x = s * (.4 + k * .45)
                p.tube([(x, .12 * s + t * .45, .5), (x + s * .1, t * .95, .75), (x - s * .1, t * 1.25, .02)], .06, SHELL, n=5, taper=.4)
    p.save("oh_locked")


def oh_echobowl():
    """울림이 돌아오는 자리: 소리를 모으던 엎은 껍질. 큰 껍질을 갈아 접시로 만들고 한가운데 귀 대는 대롱을 꽂았다."""
    p = Piece()
    for k in range(3):
        a = TAU * k / 3 + .5
        p.tube([(math.cos(a) * 1.0, .2 + math.sin(a) * .8, 0), (math.cos(a) * .3, .2 + math.sin(a) * .2, 1.0)], .06, WOOD, n=6)
    c, n = Vector((0, .2, 1.35)), Vector((0, -.72, .69))
    e = Vector((0, .69, .72))
    p.sheet(lambda u, v: c + (Vector((1, 0, 0)) * math.cos(u * TAU) + e * math.sin(u * TAU)) * v * 1.25 + n * (v * v * .42), 22, 6, SHELL)
    p.tube([c + (Vector((1, 0, 0)) * math.cos(a) + e * math.sin(a)) * 1.25 + n * .42 for a in (TAU * k / 22 for k in range(23))], .05, WING, n=5)
    p.tube([c, c + n * .8, c + n * .95 + Vector((.25, 0, -.1))], .05, "bone", n=7)
    p.save("oh_echobowl", (SHELL,))


def oh_feast():
    """탐식 여왕벌: 여왕의 먹이 구덩이. 갉다 만 등불과 투구, 도관 토막이 밀랍에 절어 한 덩이로 굳었다."""
    p, g = Piece(), random.Random(12)
    prof = ((0, .5, .12), (.3, 1.05, .2), (.55, 1.35, .55), (.75, 1.6, .62), (1, 2.0, .02))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * prof[round(v * 4)][1] * (1 + .07 * math.sin(u * TAU * 4)), math.sin(u * TAU) * prof[round(v * 4)][1] * .85, prof[round(v * 4)][2] * (1 + .2 * math.sin(u * TAU * 3)))), 24, 4, "bone"), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .6 * v, math.sin(u * TAU) * .5 * v, .14)), 12, 2, SHELL)
    for k in range(8):
        a, d = g.uniform(0, TAU), g.uniform(.2, .95)
        q = Vector((math.cos(a) * d, math.sin(a) * d * .8, .22 + .1 * (k % 3)))
        w = Vector((g.uniform(-1, 1), g.uniform(-1, 1), .7)).normalized()
        if k % 3 == 0:
            p.tube([q, q + w * .3], .12, "levy_dead_glass", n=7), p.tube([q + w * .3, q + w * .36], .16, IRON, n=7)
        elif k % 3 == 1:
            p.tube([q, q + w * .5], .13, ALLOY, n=8)
        else:
            p.sheet(lambda u, v, q=q: q + Vector((math.cos(u * TAU) * math.cos(v * 1.5) * .2, math.sin(u * TAU) * math.cos(v * 1.5) * .2, math.sin(v * 1.5) * .24)), 9, 4, RUST)
    p.save("oh_feast")


def oh_combladder():
    """세로 벌집: 벌집 벽에 박고 오르던 갈고리 줄. 여섯 모 방에 발을 넣고 올랐고 맨 위 갈고리에 장갑이 남았다."""
    p = Piece()
    for r in range(7):
        for k in range(5):
            x, z = -1.04 + k * .52 + (r % 2) * .26, .32 + r * .44
            if (r, k) in ((6, 0), (6, 4), (5, 4)):
                continue
            ring(p, (x, .1, z), .27, .07, SHELL, 6, a0=TAU / 12), p.tube([(x, .22, z), (x, .24, z)], .24, DARK, n=6)
    p.tube([(-.05, -.02, 3.05), (.1, -.35, 2.0), (-.05, -.3, .9), (.1, -.5, .05), (.6, -.7, .04)], .035, ROPE, n=5)
    for z, x in ((3.05, -.05), (2.0, .1), (1.0, -.04)):
        p.tube([(x, -.32 if z < 3 else -.05, z), (x + .1, -.1, z + .16), (x + .05, .1, z + .1)], .04, IRON, n=5, taper=.5)
    p.box((-.05, -.12, 2.92), (.15, .09, .24), "hide", (0, .1, 0), .03)
    p.save("oh_combladder")


def oh_fulgur():
    """번개가 잦은 비탈: 번개가 돌 속으로 파고든 자리. 나뭇가지처럼 갈라진 유리 관이 바위를 뚫고 솟았다."""
    p, g = Piece(), random.Random(14)
    stone(p, (-.3, .3, .45), (1.7, 1.2, .95), 3, 20, .14, ROCK), stone(p, (.9, -.1, .3), (1.0, .9, .6), 4, -30, .14, ROCK)
    def limb(a, d, ln, r, n):
        b = a + d * ln
        m = a.lerp(b, .5) + Vector((g.uniform(-.1, .1), g.uniform(-.1, .1), 0))
        p.tube([a, m, b], r, "hm_glass", n=6, taper=.7)
        if n:
            for s in (-1, 1):
                e = (d + Vector((s * g.uniform(.4, .8), g.uniform(-.4, .4), g.uniform(-.1, .3)))).normalized()
                limb(b, e, ln * .72, r * .66, n - 1)
    limb(Vector((0, .1, .3)), Vector((.05, 0, 1)), 1.0, .14, 3), limb(Vector((.7, 0, .3)), Vector((.6, -.2, .8)).normalized(), .55, .09, 2)
    p.save("oh_fulgur")


ALL = {k: v for k, v in list(globals().items()) if k[:3] in ("oe_", "oh_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
