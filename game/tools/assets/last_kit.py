"""7막의 땅 셋에만 있는 물건(12-24, 기획서 29, 시트 06 던전_흐름 rift_ember·rift_echo, 시트 09 q_m17·q_m19).

  em_ 잿불 삼킨 균열: 꺼진 등의 불빛이 모여 저녁 거리의 흉내를 낸다. 집은 앞면뿐이고 뒤가 없다. 켜진 것은 문간의 등뿐이다.
  ec_ 울리는 균열: 룬을 갉는 떼가 도관과 새김을 먹어 치운 굴. 벽이 벌집이고, 봉인으로 간 발자국과 짐이 남았다.
  sl_ 봉인과 문 앞 비탈: 여덟 사슬이 잡은 둥근 문. 톱 자국 난 사슬 하나, 나라마다 다른 못 여섯, 문 앞에 누워 자는 사람들.
앞은 -Y.

    python3 tools/assets/last_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, DEAD, LAMP, ring  # noqa: E402
from field_kit import Piece, ROPE, Vector, pole, stone  # noqa: E402
from mathutils import noise  # noqa: E402
from glim_kit import chain  # noqa: E402
from heama_kit import CHALK, CLOTH, GROOVE, IRON, PAPER, WOOD, mass  # noqa: E402

ASHY, GONE, SEAM, SHELL, WING, SEAL, NAIL = "em_wall", "em_burnt", "rift_seam", "ec_shell", "ec_wing", "sl_stone", "sl_nail"
TAU = math.tau


def front(p, x, w, h, lit=None, door=0.0, seed=0, z=0.0, up=1):
    """집 앞면 한 채(뒤가 없다). lit = 켜진 창 번호들, up = -1이면 거꾸로 걸린 집."""
    Z = lambda v: z + up * v
    mass(p, (x, .3, min(Z(-.2), Z(h))), (w, .5, h + .2), .08, mat=ASHY, seed=seed)
    p.box((x, .1, Z(h + .1)), (w + .5, 1.2, .24), GONE, (.16 * up, 0, 0), .04)
    if door is not None:
        p.box((x + door, .02, Z(1.05)), (1.05, .1, 2.1), "den_dark", (0, 0, 0), 0)
        for s in (-1, 1):
            p.box((x + door + s * .62, -.02, Z(1.1)), (.18, .22, 2.3), GONE, (0, 0, 0), .03)
        p.box((x + door, -.02, Z(2.28)), (1.5, .24, .2), GONE, (0, 0, 0), .03)
    k = 0
    for r in range(max(1, int((h - 2.6) / 1.5) + 1)):
        for s in (-1, 1):
            c = (x + s * w * .27, .0, Z(3.15 + r * 1.5))
            if 3.15 + r * 1.5 > h - .5:
                continue
            p.box(c, (.78, .1, .96), "gl_window" if lit and k in lit else "den_dark", (0, 0, 0), 0), p.box((c[0], -.05, c[2] - .54 * up), (.98, .2, .1), GONE, (0, 0, 0), .02), p.box((c[0], -.06, c[2]), (.06, .06, .96), GONE, (0, 0, 0), 0)
            k += 1


# ================================================================ 잿불 삼킨 균열
def em_bay():
    """거리의 벽 한 칸 5m: 재가 뭉쳐 집 앞면 흉내를 낸 것. 창은 모두 꺼졌다."""
    p = Piece()
    front(p, -1.3, 2.4, 5.2, seed=1, door=-.4), front(p, 1.3, 2.5, 4.3, seed=2, door=None)
    p.box((1.3, -.02, 1.2), (.8, .06, 1.0), "den_dark", (0, 0, 0), 0)
    p.save("em_bay")


def em_pillar():
    """거리 모퉁이의 등 기둥: 등이 있던 자리에 재만 엉겨 붙었다."""
    p, g = Piece(), random.Random(3)
    mass(p, (0, 0, -.2), (1.5, 1.5, .8), .14, mat=GONE), p.tube([(0, 0, .5), (.05, 0, 3.0), (-.1, 0, 5.2)], .42, ASHY, n=9, taper=.8)
    for i in range(12):
        a = TAU * i / 12 * 2.3
        stone(p, (math.cos(a) * .42, math.sin(a) * .42, 3.6 + i * .16), (.5, .45, .5), 10 + i, g.uniform(0, 360), mat=GONE)
    p.save("em_pillar")


def em_house():
    """문 켜진 집: 문 위에 등 하나가 켜져 있고 문이 반쯤 열렸다. 앞면 뒤에는 아무것도 없다."""
    p = Piece()
    front(p, 0, 4.4, 5.6, lit=(0, 1, 3), seed=4)
    p.box((.28, -.3, 1.05), (.5, .06, 2.0), WOOD, (0, 0, -.9), .02)
    p.tube([(.95, -.05, 2.5), (.95, -.5, 2.62)], .03, IRON, n=5), p.tube([(.95, -.5, 2.6), (.95, -.5, 2.45)], .012, IRON, n=3), p.box((.95, -.5, 2.42), (.3, .3, .05), IRON, (0, 0, 0), .01), p.tube([(.95, -.5, 2.08), (.95, -.5, 2.4)], .115, LAMP, n=8), p.box((.95, -.5, 2.05), (.3, .3, .05), IRON, (0, 0, 0), .01)
    p.box((-1.4, -.1, 1.7), (.9, .06, .3), PAPER, (0, .06, 0), .01)
    p.save("em_house")


def em_nodoor():
    """문짝 없는 집: 문틀만 셋 겹쳐 섰고 그 너머가 바로 어둠이다."""
    p = Piece()
    front(p, 0, 4.4, 5.0, seed=5)
    for k in range(1, 3):
        for s in (-1, 1):
            p.box((s * .7, -k * 1.1, 1.15), (.16, .16, 2.3), GONE, (0, 0, .1 * k), .02)
        p.box((0, -k * 1.1, 2.3), (1.6, .18, .16), GONE, (0, 0, .1 * k), .02)
    p.save("em_nodoor")


def em_upside():
    """거꾸로 걸린 거리: 머리 위에서 내려온 집 두 채. 지붕이 아래고 문이 위다."""
    p = Piece()
    front(p, -1.7, 3.0, 5.0, seed=6, z=8.2, up=-1, lit=(1,)), front(p, 1.7, 3.0, 4.2, seed=7, z=8.0, up=-1)
    for s in (-1.7, 1.7):
        p.tube([(s, .3, 2.9 if s < 0 else 3.6), (s + .1, .2, 1.2), (s, .3, -.1)], .3, GONE, n=7, taper=1.5)
    p.save("em_upside")


def em_table():
    """차려진 식탁: 그릇 넷에 재가 담겼고 하나는 뒤집혔다. 의자 하나가 밀려났다."""
    p = Piece()
    p.box((0, 0, .74), (1.9, 1.0, .08), WOOD, (0, 0, 0), .02)
    for x, y in ((-.8, -.38), (.8, -.38), (-.8, .38), (.8, .38)):
        p.tube([(x, y, 0), (x, y, .72)], .04, WOOD, n=5)
    for x, y, t in ((-.5, -.25, 1.4), (.5, -.25, 1.4), (-.5, .25, .6), (.5, .25, 1.4)):
        p.tube([(x, y, .78), (x, y, .87)], .1, BRASS, n=9, taper=t)
    for x, y, a in ((-.5, -.85, 0), (.75, -1.15, .7), (-.5, .8, 0), (.5, .8, .1)):
        p.box((x, y, .42), (.42, .42, .05), WOOD, (0, 0, a), .01), p.box((x + math.sin(a) * .2, y - math.cos(a) * .2 * (1 if y < 0 else -1), .72), (.42, .05, .6), WOOD, (0, 0, a), .01)
        for i, j in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            p.tube([(x + i * .16, y + j * .16, 0), (x + i * .16, y + j * .16, .42)], .02, WOOD, n=4)
    p.save("em_table")


def em_bread():
    """굽지 않은 빵 가판: 재로 빚은 덩이가 줄을 맞춰 놓였다."""
    p = Piece()
    p.box((0, 0, .5), (2.6, .9, .9), WOOD, (0, 0, 0), .04)
    for r in range(2):
        for k in range(6):
            p.box((-1.0 + k * .4, -.2 + r * .4, 1.02), (.3, .24, .16), GONE if (r, k) != (0, 4) else CLOTH, (0, 0, .1 * (k % 3)), .07)
    for s in (-1, 1):
        pole(p, (s * 1.25, .4, 0), (s * 1.2, .4, 2.3), .05, seed=s + 5)
    p.sheet(lambda u, v: Vector(((u - .5) * 2.9, .6 - v * 1.5, 2.3 - v * .5 - .1 * math.sin(u * math.pi))), 8, 4, CLOTH)
    p.save("em_bread", both=(CLOTH,))


def em_swallow():
    """불씨 삼킨 자리: 바닥이 배처럼 부풀어 돌판 일곱 장으로 갈라졌다. 틈이 벌어진 깊은 속에서만 삼킨 등불들이 군데군데 비친다."""
    p, g = Piece(), random.Random(8)
    dome = lambda a, t, k: Vector((math.cos(a) * 2.45 * k * math.cos(t), math.sin(a) * 2.05 * k * math.cos(t), 1.3 * k * math.sin(t) - .08))
    p.sheet(lambda u, v: dome(u * TAU, v * 1.57, .86), 22, 7, "canyon_vein")                                    # 속: 불씨를 삼킨 결
    cuts = [TAU * (k + g.uniform(-.22, .22)) / 7 for k in range(7)]
    wob = [[g.uniform(-.13, .13) for _ in range(6)] for _ in range(7)]
    for k in range(7):                                                                                          # 겉: 저마다 다르게 들린 두꺼운 돌판
        a0, a1, up = cuts[k], cuts[(k + 1) % 7] + (TAU if k == 6 else 0), g.uniform(.98, 1.06)
        top = 1.32 if k % 3 else 1.05
        rows = []
        for j in range(6):
            t = top * j / 5
            lo, hi, slit = a0 + wob[k][j], a1 + wob[(k + 1) % 7][j], (.035 + .05 * (j / 5) ** 2) / max(.3, math.cos(t))
            rows.append([[p.bm.verts.new(dome(lo + slit + (hi - lo - 2 * slit) * i / 4, t, up * d + .02 * noise.noise(Vector((i, j, k * 3.1))))) for i in range(5)] for d in (1.0, .84)])
        m = p._m(GONE if k % 2 else ASHY)
        face = lambda *v: setattr(p.bm.faces.new(v), "material_index", m)
        for j in range(5):
            for i in range(4):
                face(rows[j][0][i], rows[j][0][i + 1], rows[j + 1][0][i + 1], rows[j + 1][0][i]), face(rows[j][1][i], rows[j + 1][1][i], rows[j + 1][1][i + 1], rows[j][1][i + 1])
            for i in (0, 4):
                face(rows[j][0][i], rows[j + 1][0][i], rows[j + 1][1][i], rows[j][1][i])
        for j in (0, 5):
            for i in range(4):
                face(rows[j][0][i], rows[j][1][i], rows[j][1][i + 1], rows[j][0][i + 1])
    for i in range(7):
        a, r = g.uniform(0, TAU), g.uniform(2.3, 2.9)
        c = (math.cos(a) * r, math.sin(a) * r * .85, .16)
        p.box(c, (.28, .28, .05), IRON, (.4, .2, a), .01), p.tube([c, (c[0] + .1, c[1], c[2] + .26)], .1, "kp_pool", n=7)
    p.save("em_swallow")


def em_window():
    """하늬재의 창: 홀로 선 가장 큰 창. 안쪽에서 누가 두드린 손자국이 재에 찍혀 있다."""
    p = Piece()
    mass(p, (0, .4, -.2), (5.4, .8, 1.2), .12, mat=ASHY)
    for s in (-1, 1):
        mass(p, (s * 2.2, .4, .9), (.9, .8, 5.4), .12, mat=ASHY, seed=s + 9)
    mass(p, (0, .4, 6.0), (5.4, .9, .8), .14, mat=GONE), p.box((0, .42, 3.5), (3.6, .06, 5.0), "gl_window", (0, 0, 0), 0)
    for x in (-.6, .6):
        p.box((x, .34, 3.5), (.12, .12, 5.0), GONE, (0, 0, 0), .02)
    for z in (2.3, 4.2):
        p.box((0, .34, z), (3.6, .12, .12), GONE, (0, 0, 0), .02)
    for x, z in ((-1.1, 1.7), (-.2, 1.9), (1.0, 1.55)):
        p.box((x, .36, z), (.16, .02, .2), GONE, (0, .1, 0), .03)
        for k in range(4):
            p.box((x - .07 + k * .045, .36, z + .17), (.03, .02, .15), GONE, (0, 0, 0), 0)
    p.save("em_window")


def em_fire():
    """창백한 무리의 불가: 흰 재로 만든 둥근 자리 아홉과 가운데 작은 불. 창 세 자루가 기대어 섰다."""
    p = Piece()
    for i in range(9):
        a = TAU * i / 9
        p.box((math.cos(a) * 1.9, math.sin(a) * 1.7, .1), (.62, .5, .2), CLOTH, (0, 0, a), .08)
    for i in range(8):
        a = TAU * i / 8
        stone(p, (math.cos(a) * .55, math.sin(a) * .55, .06), (.3, .24, .22), 40 + i, i * 40, mat=GONE)
    p.tube([(0, 0, .02), (0, 0, .2)], .42, "fy_melt", n=11, taper=.6)
    for s in (0, .5, 1.0):
        p.tube([(-2.3 + s * .3, .9, 0), (-2.0 + s * .1, 1.2, 2.6)], .028, WOOD, n=5), p.box((-2.0 + s * .1, 1.2, 2.72), (.1, .04, .34), CHALK, (0, .1, 0), .01)
    p.save("em_fire")


def em_signs():
    """길 표지: 화살 셋이 저마다 다른 이름을 가리키는데 이름을 바꿔 단 못 자국이 있다."""
    p = Piece()
    pole(p, (0, 0, -.1), (.06, 0, 3.0), .08, seed=9)
    for z, a, w in ((2.6, .25, 1.5), (2.1, 2.9, 1.3), (1.6, .9, 1.4)):
        d = Vector((math.cos(a), math.sin(a), 0))
        p.box(Vector((0, -.05, z)) + d * w * .5, (w, .05, .3), PAPER, (0, 0, a), .01), p.box(Vector((0, -.08, z)) + d * w * .5, (w * .6, .05, .05), GROOVE, (0, 0, a), 0)
    p.save("em_signs")


# ================================================================ 울리는 균열
def ec_bay():
    """벌집 벽 한 칸 5m: 갉아 낸 바위에 여섯 모 구멍이 줄지었다. 몇은 껍데기로 막혔다."""
    p, g = Piece(), random.Random(21)
    mass(p, (0, .7, -.3), (5.2, 1.0, 5.6), .4, mat="rift_rock", seed=31)
    for r in range(6):
        for k in range(6):
            x, z = -2.1 + k * .84 + (r % 2) * .42, .7 + r * .82
            if x > 2.3 or g.random() < .12:
                continue
            p.tube([(x, .25, z), (x, .02 - g.uniform(0, .16), z)], .42, SHELL, n=6), p.tube([(x, .2, z), (x, -.02, z)], .3, "den_dark" if g.random() < .7 else WING, n=6)
    p.save("ec_bay")


def ec_pillar():
    """갉힌 도관 기둥: 굵은 고대 도관이 허리에서 거의 다 먹혀 가늘게 남았다."""
    p, g = Piece(), random.Random(22)
    p.tube([(0, 0, -.2), (0, 0, 1.4), (.1, 0, 2.4), (.16, .05, 3.2), (.05, 0, 4.2), (0, 0, 6.2)], .9, DEAD, n=14, taper=.9)
    for z in (.4, 5.4):
        ring(p, (0, 0, z), .98, .14, BRASS, 18, "z")
    for i in range(26):
        a, z = g.uniform(0, TAU), g.uniform(1.2, 4.6)
        p.box((math.cos(a) * .84, math.sin(a) * .84, z), (.06, .2, .3), "den_dark", (0, 0, a), .0)
    p.save("ec_pillar")


def ec_eggs():
    """알집: 바닥에 붙은 여섯 모 알집 덩이. 하나는 터져 비었다. 끝에 빛을 두지 않는다(붉은 점은 적의 공격 예고로 읽힌다)."""
    p, g = Piece(), random.Random(23)
    for i in range(11):
        a, r = g.uniform(0, TAU), g.uniform(0, 1.3)
        c, s = Vector((math.cos(a) * r, math.sin(a) * r * .8, 0)), g.uniform(.34, .56)
        rows = ((s * .8, 0), (s, s * .6), (s * .8, s * 1.4), (s * .3, s * 1.8))
        p.sheet(lambda u, v, c=c, rows=rows: c + Vector((math.cos(u * TAU) * rows[round(v * 3)][0], math.sin(u * TAU) * rows[round(v * 3)][0], rows[round(v * 3)][1])), 8, 3, SHELL if i % 4 else WING)
        if i % 5 == 0:
            p.tube([c + Vector((0, 0, s * 1.7)), c + Vector((0, 0, s * 1.84))], s * .24, WING, n=6)
    p.save("ec_eggs")


def ec_husks():
    """벗어 놓은 껍질 더미: 떼가 지나간 골에 쌓인 날개와 껍질."""
    p, g = Piece(), random.Random(24)
    for i in range(34):
        a, r = g.uniform(0, TAU), g.uniform(0, 1.9)
        c = (math.cos(a) * r, math.sin(a) * r * .6, .06 + max(0, .34 - r * .17) * g.random())
        if i % 3:
            p.box(c, (.5, .16, .012), WING, (g.uniform(-.4, .4), g.uniform(-.3, .3), g.uniform(0, 3)), 0)
        else:
            p.box(c, (.3, .2, .13), SHELL, (g.uniform(-.3, .3), g.uniform(-.3, .3), g.uniform(0, 3)), .05)
    p.save("ec_husks")


def ec_spears():
    """이름 매단 창: 땅에 박힌 창 일곱. 자루마다 천 조각이 묶였다."""
    p, g = Piece(), random.Random(25)
    for i in range(7):
        x, y = -1.5 + i * .5, g.uniform(-.6, .6)
        d = Vector((g.uniform(-.25, .25), g.uniform(-.2, .2), 2.5))
        a = Vector((x, y, -.1))
        p.tube([a, a + d], .03, WOOD, n=5), p.box(a + d * 1.06, (.09, .035, .36), CHALK, (0, d.x * .4, 0), .01)
        q = a + d * .74
        p.sheet(lambda u, v, q=q, i=i: q + Vector((.04 + u * .34, .03 * math.sin(u * 5 + i), -v * .2 - u * .1)), 4, 1, CLOTH)
    p.save("ec_spears", both=(CLOTH,))


def ec_pack():
    """행상인의 짐: 벗어 놓은 등짐과 마른 떡, 방울 둘. 신발 끈이 매어진 채 놓였다."""
    p = Piece()
    p.box((0, .2, .5), (.9, .6, 1.0), CLOTH, (.12, 0, .1), .14), p.box((0, -.12, .62), (.7, .1, .5), WOOD, (.12, 0, .1), .04)
    for s in (-1, 1):
        p.tube([(s * .3, -.1, .95), (s * .34, -.36, .5), (s * .3, -.2, .1)], .035, WOOD, n=5)
    p.tube([(.05, .3, 1.0), (.1, .4, 1.9)], .03, WOOD, n=5)
    for x in (.62, .86):
        p.sheet(lambda u, v, x=x: Vector((x + math.cos(u * TAU) * math.sin(v * math.pi) * .1, -.4 + math.sin(u * TAU) * math.sin(v * math.pi) * .1, .1 - math.cos(v * math.pi) * .1)), 10, 5, BRASS)
    for x in (-.7, -.5):
        p.box((x, -.45, .08), (.13, .34, .15), WOOD, (0, 0, .08), .05), p.tube([(x - .05, -.45, .17), (x + .05, -.38, .17)], .012, CHALK, n=3)
    p.box((-.95, -.1, .04), (.34, .2, .06), PAPER, (0, 0, .3), .02)
    p.save("ec_pack")


def ec_mural():
    """창백한 이들의 벽: 해와 집과 사람들을 흰 재로 그린 바위. 떼가 갉다 만 자리가 있다."""
    p, g = Piece(), random.Random(27)
    mass(p, (0, .6, -.3), (7.4, .9, 4.9), .4, mat="rift_rock", seed=33)
    ring(p, (-2.2, .1, 3.5), .55, .05, CHALK, 18)
    for k in range(8):
        a = TAU * k / 8
        p.tube([(-2.2 + math.cos(a) * .7, .1, 3.5 + math.sin(a) * .7), (-2.2 + math.cos(a) * 1.0, .1, 3.5 + math.sin(a) * 1.0)], .035, CHALK, n=4)
    for x in (-.6, .6, 1.7):
        p.tube([(x - .4, .1, 1.3), (x - .4, .1, 2.0), (x, .1, 2.45), (x + .4, .1, 2.0), (x + .4, .1, 1.3)], .04, CHALK, n=4)
    for k in range(9):
        x, h = -3.0 + k * .5, .5 + .16 * (k % 3)
        p.tube([(x, .1, .75), (x, .1, .75 + h)], .035, CHALK, n=4), ring(p, (x, .1, .85 + h), .08, .025, CHALK, 8)
    for i in range(20):
        p.box((2.4 + g.uniform(-.7, .9), .12, g.uniform(.8, 3.9)), (.14, .06, .3), "den_dark", (0, g.uniform(-.6, .6), 0), 0)
    p.save("ec_mural")


def ec_name():
    """이름 돌: 봉인 앞 돌밭에 선 돌. 옛 왕국의 이름 하나가 굵게 새겨졌고 둘레가 갉혔다."""
    p, g = Piece(), random.Random(28)
    mass(p, (0, .1, -.3), (1.9, .8, 3.7), .3, (0, .05, 0), mat=SEAL, seed=35)
    ring(p, (0, -.3, 2.4), .42, .06, GROOVE, 16), p.tube([(0, -.31, 1.9), (0, -.31, 2.9)], .05, GROOVE, n=4), p.tube([(-.3, -.31, 2.15), (.3, -.31, 2.65)], .04, "rune_groove_glow", n=4)
    for i in range(18):
        s = g.choice((-1, 1))
        p.box((s * g.uniform(.6, .92), -.28, g.uniform(.3, 3.2)), (.13, .08, .2), "den_dark", (0, g.uniform(-.8, .8), 0), 0)
    p.save("ec_name")


def ec_hive():
    """군체의 벌집: 천장에서 바닥까지 내려온 둥근 벌집. 아래에 구멍 여덟."""
    p = Piece()
    rows = ((.7, .1), (1.7, .7), (2.2, 2.0), (2.0, 3.6), (1.4, 5.2), (.8, 7.2))
    for r in range(14):
        z = .3 + r * .5
        q = next((a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) for a, b in zip(rows, rows[1:]) if a[1] <= z <= b[1]), .8)
        ring(p, (0, 0, z), q, .3, SHELL if r % 3 else WING, 22, "z")
    for k in range(8):
        a = TAU * k / 8
        p.tube([(math.cos(a) * 1.9, math.sin(a) * 1.9, 1.7), (math.cos(a) * 2.5, math.sin(a) * 2.5, 1.55)], .42, SHELL, n=8), p.tube([(math.cos(a) * 2.44, math.sin(a) * 2.44, 1.56), (math.cos(a) * 2.53, math.sin(a) * 2.53, 1.54)], .3, "den_dark", n=8)
    p.save("ec_hive")


# ================================================================ 봉인과 문 앞 비탈
def sl_seal():
    """봉인된 하강로: 누운 둥근 문. 두 겹 고리 안에 홈이 파였고 빛은 홈 바닥에만 있다. 가운데가 꺼져 있다."""
    p = Piece()
    rows = ((0, .02), (3.0, .1), (3.3, .34), (4.9, .4), (5.2, .2), (7.4, .24), (7.8, -.05))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * rows[round(v * 6)][0], math.sin(u * TAU) * rows[round(v * 6)][0], rows[round(v * 6)][1])), 48, 6, SEAL)
    ring(p, (0, 0, .38), 4.1, .09, GROOVE, 40, "z"), ring(p, (0, 0, .24), 6.3, .07, GROOVE, 48, "z")
    for k in range(8):
        a = TAU * k / 8 + TAU / 16
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([d * 3.4 + Vector((0, 0, .4)), d * 4.8 + Vector((0, 0, .41))], .07, "rune_groove_glow" if k != 5 else "den_dark", n=4), p.tube([d * 5.4 + Vector((0, 0, .24)), d * 7.2 + Vector((0, 0, .25))], .09, GROOVE, n=4)
    p.tube([(0, 0, .03), (0, 0, .06)], 1.6, "den_dark", n=24)
    p.save("sl_seal")


def sl_chain(cut=False, name="sl_chain"):
    """봉인을 잡은 사슬: 집채만 한 닻돌에서 문으로 뻗은 굵은 사슬 9m."""
    p = Piece()
    mass(p, (-4.6, 0, -.3), (2.6, 2.6, 3.4), .3, mat=SEAL, seed=41), ring(p, (-3.3, 0, 1.9), .62, .2, IRON, 16, "y")
    a, b = Vector((-3.0, 0, 1.8)), Vector((4.6, 0, .5))
    n = 8
    for i in range(n):
        if cut and i in (4,):
            continue
        t = (i + .5) / n
        c = a.lerp(b, t) if not (cut and i > 3) else Vector((a.lerp(b, t).x, (i - 4) * .3, .2))
        ring(p, c, .56, .17, BRASS if i % 2 else IRON, 14, "y" if (i % 2 and not (cut and i > 3)) else "z")
    if cut:
        ring(p, a.lerp(b, .56), .56, .17, IRON, 14, "z", .55, .4)
        for k in range(5):
            p.box(a.lerp(b, .5) + Vector((.32, -.42 + k * .05, .18)), (.02, .02, .1), CHALK, (0, 0, .4), 0)
    p.save(name)


def sl_cut():
    """여덟째 사슬: 톱으로 썰다 끊어진 고리. 잘린 끝이 희고 나머지는 바닥에 늘어졌다."""
    sl_chain(True, "sl_cut")


def sl_nail_():
    """봉인의 못: 사람 키 두 배의 못. 머리에 왕국의 표식이 있다."""
    p = Piece()
    p.tube([(0, 0, -.2), (.1, 0, 2.9)], .4, NAIL, n=6, taper=1.25), p.box((.12, 0, 3.05), (1.3, 1.3, .36), NAIL, (0, .03, .2), .1)
    ring(p, (.12, -.66, 2.5), .26, .05, GROOVE, 12), p.box((.12, -.66, 2.5), (.05, .05, .5), GROOVE, (0, .5, 0), 0)
    for i in range(6):
        a = TAU * i / 6
        stone(p, (math.cos(a) * .7, math.sin(a) * .7, .05), (.6, .45, .36), 70 + i, i * 60, mat=SEAL)
    p.save("sl_nail")


# 누워 자는 사람들(sl_sleep, sl_sleep_b)은 진짜 마을 사람 몸으로 바뀌었다 → ash_people.gd --sleep + sleepers.py


def sl_bay():
    """비탈의 벽 한 칸 5m: 봉인을 만든 이들이 세운 이음매 없는 큰 돌판. 여섯 나라의 줄이 층층이 다르다."""
    p = Piece()
    mass(p, (0, .5, -.3), (5.2, 1.1, 6.2), .2, mat=SEAL, seed=46)
    for k in range(6):
        for j in range(3 + k % 3):
            w = 4.6 / (3 + k % 3)
            p.box((-2.3 + w * (j + .5), -.07, .7 + k * .86), (w * .7, .05, .1 + .05 * (k % 2)), GROOVE, (0, .12 * (-1) ** j if k % 2 else 0, 0), 0)
    p.save("sl_bay")


ALL = {k.rstrip("_"): v for k, v in list(globals().items()) if k[:3] in ("em_", "ec_", "sl_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
