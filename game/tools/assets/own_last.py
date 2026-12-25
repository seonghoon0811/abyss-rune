"""아직 제 물건이 없던 구역의 하나뿐인 물건 스물(12-26, 기획서 29 「제 물건 규칙」, 시트 06 「제 물건 없음」 스물한 곳).

그 방에 처음 온 사람이 무엇을 하던 곳인지 알 만한 것 하나씩이다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_last.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, ring  # noqa: E402
from field_kit import CHAR, IRON, PALE, Piece, ROPE, SOIL, Vector, WOOD, heap, pole, stone  # noqa: E402
from low_kit import FROST  # noqa: E402
from own_abbey import CLAY, LINEN, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, RUST, wheel  # noqa: E402
from own_deep import PLATE, ROCK, TOMB  # noqa: E402
from rift_kit import shard  # noqa: E402

TAU = math.tau
CLOTH = "levy_cloth"


def dish(p, c, r, h, mat, fill=None):
    """얕은 그릇. fill = 담긴 것의 재질."""
    x, y, z = c
    prof = ((0, .55), (.35, .8), (1, 1), (1, .9), (.4, .7))
    p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * r * prof[round(v * 4)][1], y + math.sin(u * TAU) * r * prof[round(v * 4)][1], z + h * prof[round(v * 4)][0])), 16, 4, mat)
    if fill:
        p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * r * .86 * v, y + math.sin(u * TAU) * r * .86 * v, z + h * (.72 + .2 * (1 - v)))), 14, 2, fill)


def bell(p, c, r, h, mat):
    """종. c = 입의 가운데."""
    x, y, z = c
    prof = ((0, 1.12), (.12, .9), (.45, .74), (.85, .58), (1, .2))
    p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * r * prof[round(v * 4)][1], y + math.sin(u * TAU) * r * prof[round(v * 4)][1], z + h * prof[round(v * 4)][0])), 18, 4, mat)


# ================================================================ 들판·대성당·도시 어귀
def ol_checkbar():
    """징발군 보루 초소: 길을 막던 통나무 차단봉. 한쪽 끝에 돌 자루를 달아 한 손으로 들었다. 반쯤 들린 채 멎었다."""
    p = Piece()
    for y in (-.3, .3):
        pole(p, (-1.5, y, 0), (-1.5, y, 1.75), .1, seed=int(y * 10) + 5)
    p.tube([(-1.5, -.45, 1.35), (-1.5, .45, 1.35)], .06, IRON, n=8)
    pole(p, (-2.7, 0, 1.0), (3.0, 0, 2.95), .13, seed=3, n=9)
    for k in range(3):
        t = .42 + k * .2
        p.box((-2.7 + 5.7 * t, 0, 1.0 + 1.95 * t), (.34, .3, .3), CLOTH, (0, -.33, 0), .03)
    stone(p, (-2.62, 0, .55), (.62, .55, .6), 7, 20), ring(p, (-2.62, 0, .9), .2, .03, ROPE, 12, "x")
    pole(p, (2.9, .1, 0), (2.9, .1, 1.1), .1, seed=8), p.box((2.9, .1, 1.16), (.4, .3, .1), WOOD, (0, 0, 0), .02)
    p.box((1.6, .9, .35), (.95, .6, .7), WOOD, (0, 0, .2), .03), p.box((1.6, .9, .73), (1.05, .7, .06), WOOD, (0, 0, .2), .02)
    for k in range(3):
        p.box((1.42 + k * .2, .86, .79 + k * .015), (.26, .34, .02), PALE, (0, 0, .2 + k * .3), 0)
    p.save("ol_checkbar")


def ol_clapper():
    """종탑 밑방: 떨어진 종혀. 사람 키 두 배의 쇠 추를 받침목 둘에 뉘고 두드리는 끝을 천으로 감아 두었다."""
    p = Piece()
    for x in (-1.5, 1.1):
        p.box((x, 0, .22), (.32, 1.7, .44), WOOD, (0, 0, .04), .04)
        for s in (-1, 1):
            p.box((x, s * .5, .54), (.3, .22, .24), WOOD, (s * .5, 0, 0), .03)
    p.tube([(-2.5, 0, .82), (-.6, 0, .84), (1.4, 0, .9)], .17, IRON, n=12, taper=1.25)
    ring(p, (-2.72, 0, .82), .27, .08, IRON, 16, "y")
    p.sheet(lambda u, v: Vector((1.3 + v * 1.25, math.cos(u * TAU) * .56 * math.sin(.25 + v * 2.65), .92 + math.sin(u * TAU) * .56 * math.sin(.25 + v * 2.65))), 18, 9, IRON)
    for k in range(5):
        x, r = 1.55 + k * .17, .6 * math.sin(.25 + (.2 + k * .136) * 2.65) + .02
        p.tube([(x + math.sin(a) * .05, math.cos(a) * r, .92 + math.sin(a) * r) for a in (TAU * i / 18 for i in range(19))], .075, LINEN, n=5)
    p.sheet(lambda u, v: Vector((1.95 + (u - .5) * .5, -.5 - v * .55, .75 * (1 - v) ** 1.6 + .03 + .03 * math.sin(u * 9))), 6, 8, LINEN)
    p.save("ol_clapper")


def ol_pebbles():
    """첫째 참: 오르는 이가 조약돌을 옮겨 담던 돌 통 둘. 왼쪽은 비었고 오른쪽은 넘쳐 바닥까지 흘렀다."""
    p = Piece()
    for s in (-1, 1):
        x = s * 1.05
        for a, b, c, d in ((0, -.55, 1.5, .16), (0, .55, 1.5, .16), (-.67, 0, .16, 1.0), (.67, 0, .16, 1.0)):
            p.box((x + a, b, .45), (c, d, .9), PLATE, (0, 0, 0), .03)
        p.box((x, 0, .12 if s < 0 else .62), (1.2, .95, .1), DARK if s < 0 else ROCK, (0, 0, 0), 0)
    g = random.Random(4)
    for k in range(64):
        a, r = g.uniform(0, TAU), g.uniform(0, .62)
        up = k < 40
        c = (1.05 + math.cos(a) * r * (.9 if up else 1.9), math.sin(a) * r * .7 if up else -.75 - abs(math.sin(a)) * r * .9, .72 + (.62 - r) * .45 if up else .07)
        p.box(c, (g.uniform(.13, .2), g.uniform(.11, .16), g.uniform(.09, .13)), (ROCK, TOMB, "rubble_stone")[k % 3], (g.uniform(-.4, .4), g.uniform(-.4, .4), a), .035)
    for k in range(2):
        p.box((-1.25 + k * .5, .1, .21), (.16, .13, .1), ROCK, (0, 0, k), .03)
    p.box((0, .75, 1.0), (.5, .14, 2.0), PLATE, (0, 0, 0), .04)
    for k in range(7):
        p.box((0, .67, .5 + k * .2), (.3 - (k % 2) * .1, .03, .035), DARK, (0, 0, 0), 0)
    p.save("ol_pebbles")


def ol_lampgraves():
    """교단 성소 길목: 끈 등을 묻은 자리. 두 줄로 봉긋한 흙마다 등갓을 거꾸로 박아 표로 삼았다. 한 자리는 파헤쳐졌다."""
    p = Piece()
    for k in range(6):
        x, y = -1.9 + (k % 3) * 1.9, (.75, -.75)[k // 3]
        if k == 4:
            heap(p, (x + .65, y - .25, 0), .5, .42, .3, SOIL, 9), p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * .45 * v, y + math.sin(u * TAU) * .32 * v, .03)), 12, 2, DARK)
            p.box((x + .1, y - .55, .07), (.75, .12, .05), WOOD, (0, .06, .5), .02)
            continue
        heap(p, (x, y, 0), .68, .48, .26, SOIL, k + 1)
        t = (k % 3 - 1) * .09
        prof = ((0, .1), (.3, .2), (.75, .27), (1, .13))
        p.sheet(lambda u, v, x=x, y=y, t=t: Vector((x + math.cos(u * TAU) * prof[round(v * 3)][1] + t * v, y + math.sin(u * TAU) * prof[round(v * 3)][1], .18 + v * .55)), 10, 3, ALLOY)
        ring(p, (x + t, y, .78), .13, .03, IRON, 10, "y")
    for x in (-2.9, 2.9):
        p.box((x, 0, .28), (.24, .34, .56), TOMB, (0, .05 * x, 0), .05)
    p.save("ol_lampgraves")


# ================================================================ 요새·수로·성소
def ol_turntable():
    """수레 갈림목: 짐 수레를 통째로 돌리던 궤도 돌림판. 여덟 사람이 밀던 막대가 꽂힌 채다."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, .16)], 2.3, PLATE, n=28), ring(p, (0, 0, .15), 2.3, .09, IRON, 32, "z"), ring(p, (0, 0, .17), 1.2, .05, DARK, 24, "z")
    for y in (-.55, .55):
        p.box((0, y, .23), (4.3, .13, .13), IRON, (0, 0, 0), .02)
    for k in range(9):
        p.box((-1.9 + k * .475, 0, .19), (.2, 1.5, .06), WOOD, (0, 0, 0), .01)
    for k, a in enumerate((.9, 2.25, 4.0, 5.35)):
        c, s = math.cos(a), math.sin(a)
        p.box((c * 2.12, s * 2.12, .28), (.3, .3, .26), IRON, (0, 0, a), .03)
        pole(p, (c * 1.95, s * 1.95, .34), (c * 3.15, s * 3.15, .62 if k else .1), .055, seed=k)
    p.tube([(0, 0, .16), (0, 0, .34)], .3, BRASS, n=14)
    p.save("ol_turntable")


def ol_loadgauge():
    """첫 짐이 지나는 길: 짐의 높이와 폭을 재던 틀. 짐이 크면 매달린 쇠막대가 부딪쳐 종이 울렸다. 막대 하나는 첫 짐에 걸려 휘었다."""
    p = Piece()
    for s in (-1, 1):
        p.box((s * 1.75, 0, .16), (.7, .9, .32), PLATE, (0, 0, 0), .04), p.box((s * 1.75, 0, 1.75), (.2, .26, 3.0), IRON, (0, 0, 0), .02)
        pole(p, (s * 1.75, .62, .1), (s * 1.75, .06, 2.2), .06, seed=s + 4)
        for k in range(4):
            p.box((s * 1.64, -.16, .8 + k * .55), (.16, .05, .06), BRASS, (0, 0, 0), 0)
    p.box((0, 0, 3.32), (4.1, .3, .22), IRON, (0, 0, 0), .03)
    for k in range(7):
        x = -1.2 + k * .4
        p.tube([(x, 0, 3.22), (x, 0, 3.0)], .018, ROPE, n=5)
        end = Vector((x + (.34 if k == 5 else 0), -.05 if k != 5 else -.42, 2.2 + (.16 if k == 5 else 0)))
        p.tube([(x, 0, 3.02), (x, -.02 if k != 5 else -.1, 2.6), end], .035, RUST if k % 3 else IRON, n=6)
    bell(p, (1.45, -.2, 2.78), .15, .26, BRASS), p.tube([(1.45, -.2, 3.04), (1.45, 0, 3.22)], .02, IRON, n=5)
    p.box((-1.75, -.18, 1.55), (.52, .05, .7), WOOD, (0, 0, 0), .01)
    for k in range(3):
        p.box((-1.75, -.215, 1.75 - k * .2), (.4, .02, .13), PALE, (0, 0, .04 * (k - 1)), 0)
    p.save("ol_loadgauge")


def ol_ninetags():
    """아홉째 짐의 길: 짐이 떠날 때마다 표를 뒤집어 걸던 판. 여덟은 뒤집혔고 아홉째만 앞을 보인 채 남았다."""
    p = Piece()
    for x in (-1.7, 1.7):
        p.box((x, 0, 1.2), (.18, .2, 2.4), IRON, (0, 0, 0), .02), p.box((x, 0, .12), (.5, .9, .24), PLATE, (0, 0, 0), .03)
    p.box((0, .02, 2.42), (3.7, .24, .16), IRON, (0, 0, 0), .02), p.box((0, .05, .62), (3.3, .14, .12), WOOD, (0, 0, 0), .02)
    for k in range(9):
        x, last = -1.4 + k * .35, k == 8
        p.tube([(x, -.08, 2.38), (x, -.12, 2.18)], .014, IRON, n=5)
        z = 1.74 if not last else 1.62
        p.box((x, -.13 if not last else -.2, z), (.27, .05, .82 if not last else 1.0), WOOD if not last else BRASS, (0, .03 * ((k * 7) % 3 - 1), 0), .015)
        if last:
            for j in range(9):
                p.box((x - .07 + (j % 3) * .07, -.235, 1.86 - (j // 3) * .17), (.035, .02, .12), DARK, (0, 0, 0), 0)
        else:
            p.box((x, -.165, z), (.17, .02, .05), CHAR, (0, .7, 0), 0)
    p.box((-1.0, -.75, .24), (1.5, .5, .1), WOOD, (0, 0, .08), .02)
    for x in (-1.6, -.42):
        p.box((x, -.72, .1), (.12, .42, .2), WOOD, (0, 0, .08), .02)
    jar(p, (-1.3, -.75, .29), .11, .26), jar(p, (1.35, -.6, 0), .2, .44)
    p.save("ol_ninetags")


def ol_conduitcradle():
    """도관 다섯의 벽: 갈아 끼우려고 내려놓은 여섯째 도관. 톱니 받침에 얹혔고 이음 고리와 조이개가 곁에 있다."""
    p = Piece()
    for x in (-1.6, 1.6):
        p.box((x, 0, .18), (.34, 1.7, .36), WOOD, (0, 0, 0), .03)
        for s in (-1, 1):
            p.box((x, s * .62, .48), (.3, .34, .34), WOOD, (s * .6, 0, 0), .03)
    p.sheet(lambda u, v: Vector((-2.7 + v * 5.4, math.cos(u * TAU) * .52, .9 + math.sin(u * TAU) * .52)), 20, 6, ALLOY)
    p.sheet(lambda u, v: Vector((2.68 - v * 5.36, math.cos(u * TAU) * .4, .9 + math.sin(u * TAU) * .4)), 20, 3, DARK)
    for x in (-2.7, -.9, .9, 2.7):
        ring(p, (x, 0, .9), .54, .08, BRASS if abs(x) > 2 else IRON, 22, "x")
    ring(p, (.6, -1.25, .1), .55, .09, BRASS, 22, "z")
    for k in range(8):
        a = TAU * k / 8
        p.box((.6 + math.cos(a) * .55, -1.25 + math.sin(a) * .55, .19), (.12, .12, .1), IRON, (0, 0, a), .02)
    p.tube([(-1.2, -1.2, .07), (.0 - .2, -1.45, .07)], .05, IRON, n=6), ring(p, (-1.35, -1.17, .07), .17, .045, IRON, 12, "z", .75, .8)
    p.save("ol_conduitcradle")


def ol_wickbale():
    """모은 심지의 벽: 사람들에게서 거둔 심지를 다발로 묶어 층층이 쌓은 시렁. 아래 두 칸은 이미 꽉 찼다."""
    p = Piece()
    g = random.Random(6)
    for x in (-2.0, 0, 2.0):
        p.box((x, .1, 1.35), (.14, .7, 2.7), WOOD, (0, 0, 0), .02)
    for z in (.12, .95, 1.78, 2.6):
        p.box((0, .1, z), (4.2, .74, .09), WOOD, (0, 0, 0), .02)
    for row, (z, n) in enumerate(((.17, 9), (1.0, 9), (1.83, 4))):
        for k in range(n):
            x = -1.75 + k * .43 + (.12 if k > 4 else 0)
            for q in range(2 if row < 2 else 1):
                y, r = .1 + g.uniform(-.05, .05), g.uniform(.15, .18)
                c = Vector((x + q * .05, y, z + r + q * .3))
                p.tube([c + Vector((0, -.42, 0)), c + Vector((g.uniform(-.03, .03), .36, 0))], r, LINEN, n=9, taper=.95)
                p.tube([c + Vector((0, -.43, 0)), c + Vector((0, -.4, 0))], r * .8, CHAR, n=9), ring(p, c + Vector((0, -.2, 0)), r + .012, .022, ROPE, 10, "y", sides=4)
    heap(p, (1.0, -.85, 0), .75, .45, .32, LINEN, 5)
    for k in range(14):
        a = g.uniform(0, TAU)
        c = Vector((1.0 + math.cos(a) * g.uniform(.2, .7), -.85 + math.sin(a) * g.uniform(.1, .42), .2))
        p.tube([c, c + Vector((math.cos(a) * .18, math.sin(a) * .14, .05)), c + Vector((math.cos(a) * .34, math.sin(a) * .22, -.13))], .025, LINEN, n=4)
    p.save("ol_wickbale")


def ol_linecell():
    """창살 없는 감방: 벽도 문도 없이 바닥에 놓은 돌 한 줄이 감방이다. 안에 자리와 그릇, 줄 밖에 한 번도 안 신은 신."""
    p = Piece()
    g = random.Random(8)
    for k in range(26):
        t = k / 26
        a = t * TAU
        x, y = max(-1, min(1, math.cos(a) * 1.35)) * 1.75, max(-1, min(1, math.sin(a) * 1.35)) * 1.35
        p.box((x, y, .09), (g.uniform(.24, .34), g.uniform(.2, .27), g.uniform(.15, .22)), ("salt_white", TOMB)[k % 2], (0, 0, a + g.uniform(-.2, .2)), .05)
    p.sheet(lambda u, v: Vector((-1.15 + u * 1.0, -.75 + v * 1.7, .05 + .025 * math.sin(u * 7 + v * 5))), 7, 9, LINEN), p.box((-.65, .85, .12), (.72, .3, .16), CLOTH, (0, 0, .1), .06)
    dish(p, (.75, .45, 0), .24, .16, CLAY), jar(p, (1.15, .75, 0), .2, .5)
    for k in range(18):
        p.box((.35 + (k % 6) * .17, -.45 - (k // 6) * .22, .02), (.035, .16, .02), DARK, (0, 0, .5 if k % 6 == 5 else 0), 0)
    for s in (-1, 1):
        p.box((.2 + s * .12, -1.78, .07), (.13, .34, .12), WOOD, (0, 0, s * .08), .04)
    p.save("ol_linecell")


# ================================================================ 저수조·묘역
def ol_twochairs():
    """두 가지 키의 벽: 한 상에 나란히 앉던 두 의자. 하나는 사람 아이 것, 하나는 거인 아이 것이라 다리가 네 배 길다."""
    p = Piece()
    for x, k in ((-1.25, .55), (1.0, 1.75)):
        for a in (-1, 1):
            for b in (-1, 1):
                pole(p, (x + a * .42 * k, b * .4 * k, 0), (x + a * .38 * k, b * .36 * k, (.8 if b < 0 else 1.75) * k), .055 * k, seed=int(k * 9) + a + b * 3)
        p.box((x, 0, .82 * k), (.95 * k, .9 * k, .1 * k), WOOD, (0, 0, 0), .02)
        for z in (1.2, 1.55):
            p.box((x, .37 * k, z * k), (.82 * k, .07 * k, .18 * k), WOOD, (-.05, 0, 0), .02)
        p.sheet(lambda u, v, x=x, k=k: Vector((x + (u - .5) * .8 * k, (v - .5) * .75 * k, .88 * k + .03 * k * math.sin(u * 3.1) * math.sin(v * 3.1))), 6, 6, CLOTH)
    dish(p, (-1.25, -.75, 0), .16, .1, CLAY), dish(p, (1.0, -1.35, 0), .48, .3, CLAY)
    for k in range(6):
        ice = (1.0 + (k - 2.5) * .28, -.72, 1.36)
        p.tube([ice, (ice[0], ice[1] - .02, 1.36 - .2 - (k * 37 % 5) * .06)], .035, FROST, n=5, taper=.15)
    p.save("ol_twochairs")


def ol_coldgauge():
    """식힘 책임의 방: 물의 차기를 재던 놋쇠 기둥. 눈금판 셋의 바늘이 모두 맨 끝을 넘어 부러졌고 아래쪽은 얼음에 잡혔다."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, .3)], .95, PLATE, n=8), p.tube([(0, 0, .3), (0, 0, .46)], .7, IRON, n=16)
    p.tube([(0, 0, .4), (0, 0, 3.3)], .2, BRASS, n=14), p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .34 * math.cos(v * 1.5707), math.sin(u * TAU) * .34 * math.cos(v * 1.5707), 3.3 + .4 * math.sin(v * 1.5707))), 14, 5, BRASS)
    for k, (z, x) in enumerate(((1.25, -.5), (2.0, .48), (2.75, -.42))):
        p.tube([(0, -.05, z), (x, -.12, z)], .06, BRASS, n=7)
        p.tube([(x, -.02, z), (x, -.22, z)], .4, IRON, n=20), p.tube([(x, -.22, z), (x, -.235, z)], .34, PALE, n=20), ring(p, (x, -.24, z), .37, .04, BRASS, 20, "y")
        for j in range(9):
            a = -.5 + j * .52
            p.box((x + math.cos(a) * .27, -.245, z + math.sin(a) * .27), (.075, .02, .025), DARK, (0, -a, 0), 0)
        p.tube([(x, -.26, z), (x + .2, -.26, z - .14)], .022, RUST, n=5)
    g = random.Random(2)
    for k in range(16):
        a, h = TAU * k / 16 + g.uniform(-.1, .1), g.uniform(.45, 1.15)
        c = Vector((math.cos(a) * g.uniform(.3, .75), math.sin(a) * g.uniform(.3, .75), .1))
        p.tube([c, c + Vector((math.cos(a) * .12, math.sin(a) * .12, h))], g.uniform(.09, .15), FROST, n=5, taper=.12)
    p.save("ol_coldgauge")


def ol_lidbridge():
    """갈라진 바닥: 관 뚜껑 셋을 잇대어 놓은 다리. 가운데가 부러져 줄로 묶어 버텼고, 난간은 상여 막대다."""
    p = Piece()
    for x, r in ((-2.3, .06), (2.3, -.05)):
        stone(p, (x, 0, .22), (1.0, 2.0, .5), int(x * 3) + 9, 0, mat=TOMB, tilt=(0, r * 60))
    for x, z, t in ((-1.45, .52, .03), (0, .46, -.06), (1.45, .5, -.02)):
        p.box((x, 0, z), (1.62, 1.15, .15), TOMB, (0, t, x * .02), .04), p.box((x, 0, z + .09), (1.2, .7, .05), TOMB, (0, t, x * .02), .02)
    for x in (-.78, -.66, .7, .82):
        p.tube([(x, math.cos(a) * .64, .5 + math.sin(a) * .16) for a in (TAU * i / 14 for i in range(15))], .035, ROPE, n=5)
    for s in (-1, 1):
        for x in (-2.2, 2.2):
            pole(p, (x, s * .72, .2), (x, s * .78, 1.35), .055, seed=int(x + s * 4) + 9)
        p.tube([(-2.2, s * .78, 1.28), (0, s * .8, .98 if s > 0 else .8), (2.2, s * .78, 1.28)], .03, ROPE, n=5)
    p.save("ol_lidbridge")


# ================================================================ 수도원·광산
def ol_ashoven():
    """곳간과 부엌: 돌 화덕. 아가리에 넣다 만 빵 판이 걸쳤고 식은 덩이 여섯에 재가 앉았다."""
    p = Piece()
    p.box((0, .5, .4), (2.6, 2.0, .8), "rubble_stone", (0, 0, 0), .06)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * 1.2 * math.cos(v * 1.5707) ** .8, .5 + math.sin(u * TAU) * .92 * math.cos(v * 1.5707) ** .8, .78 + 1.0 * math.sin(v * 1.5707))), 20, 7, CLAY)
    p.box((0, -.42, 1.08), (.95, .16, .56), DARK, (0, 0, 0), .02)
    for k in range(9):
        a = math.pi * k / 8
        p.box((math.cos(a) * .58, -.48, .98 + math.sin(a) * .46), (.24, .26, .17), "rubble_stone", (0, -a + 1.57, 0), .03)
    p.tube([(.55, 1.0, 1.4), (.55, 1.05, 2.6)], .24, CLAY, n=10, taper=.85), ring(p, (.55, 1.05, 2.6), .22, .05, DARK, 12, "z")
    p.box((0, -1.05, .86), (.62, 1.0, .05), WOOD, (.03, 0, 0), .02), pole(p, (0, -1.5, .84), (.05, -3.0, .06), .035, seed=2)
    for k in range(6):
        x, y = -.18 + (k % 2) * .34, -1.4 + (k // 2) * .33
        p.sheet(lambda u, v, x=x, y=y: Vector((x + math.cos(u * TAU) * .15 * math.cos(v * 1.5707), y + math.sin(u * TAU) * .14 * math.cos(v * 1.5707), .89 + .11 * math.sin(v * 1.5707))), 10, 4, "bark_dry")
    heap(p, (-1.0, -.85, 0), .55, .4, .26, SOIL, 3)
    for k in range(4):
        pole(p, (1.0 + (k % 2) * .18, -.95 + k * .06, .09 + k * .1), (1.9, -.75 + k * .04, .09 + k * .1), .08, "bark_dry", seed=k)
    p.save("ol_ashoven")


def ol_readpulpit():
    """식당: 밥 먹는 동안 한 사람이 글을 읽어 주던 높은 자리. 네 단 계단과 난간, 펼친 채 남은 책."""
    p = Piece()
    for x in (-.65, .65):
        for y in (-.5, .6):
            p.box((x, y, .95 if y > 0 else 1.2), (.14, .14, 1.9 if y > 0 else 2.4), WOOD, (0, 0, 0), .02)
    p.box((0, .05, 1.38), (1.5, 1.3, .1), WOOD, (0, 0, 0), .02)
    for x in (-.68, .68):
        p.box((x, .05, 1.92), (.07, 1.15, .72), WOOD, (0, 0, 0), .02)
    p.box((0, -.53, 1.92), (1.4, .07, .74), WOOD, (0, 0, 0), .02), p.box((0, -.52, 2.42), (.95, .55, .06), WOOD, (.42, 0, 0), .02)
    for s in (-1, 1):
        p.box((s * .19, -.56, 2.49), (.36, .44, .05), PALE, (.42, s * -.08, 0), .01)
    for k in range(4):
        p.box((0, .95 + (3 - k) * .34, .17 + k * .33), (1.0, .36, .08), WOOD, (0, 0, 0), .02)
    for x in (-.52, .52):
        p.tube([(x, 2.25, .04), (x, .7, 1.4)], .06, WOOD, n=6)
    for k in range(3):
        p.box((0, -.575, 1.72 + k * .18), (.9 - k * .2, .02, .05), DARK, (0, 0, 0), 0)
    p.save("ol_readpulpit")


def ol_burnledger():
    """원장의 집: 장부를 태우던 무쇠 화로. 반은 재가 됐고 반은 바닥에 쏟아져 읽을 수 있다."""
    p = Piece()
    g = random.Random(5)
    for k in range(4):
        a = TAU * k / 4 + .78
        p.tube([(math.cos(a) * .45, math.sin(a) * .45, .5), (math.cos(a) * .62, math.sin(a) * .62, 0)], .05, IRON, n=6)
    dish(p, (0, 0, .42), .78, .5, IRON, CHAR), ring(p, (0, 0, .92), .78, .05, IRON, 22, "z")
    for k in range(9):
        a = g.uniform(0, TAU)
        p.box((math.cos(a) * .35, math.sin(a) * .3, .9 + k * .012), (.36, .28, .035), (CHAR, PALE)[k % 3 == 0], (g.uniform(-.5, .5), g.uniform(-.5, .5), a), .01)
    for k, (x, y, t) in enumerate(((1.15, -.3, .3), (1.3, .25, 1.2), (.85, -.85, 2.0), (1.55, -.75, .8), (-1.05, -.6, .5))):
        p.box((x, y, .05), (.52, .4, .1), "bark_dry", (0, 0, t), .02), p.box((x, y, .105), (.47, .35, .02), PALE, (0, 0, t), 0)
    for k in range(4):
        p.box((-1.2 + k * .015, .45, .07 + k * .13), (.56, .42, .12), ("bark_dry", CLOTH)[k % 2], (0, 0, .1 * k), .02)
    p.tube([(.5, .75, .05), (-.25, 1.15, .07)], .025, IRON, n=5), ring(p, (.58, .7, .05), .08, .02, IRON, 8, "z")
    p.save("ol_burnledger")


def ol_tagboard():
    """갱구와 도르래: 들어갈 때 제 이름표를 거는 판. 나온 사람은 떼어 간다. 마흔 자리에 스물하나가 아직 걸려 있다."""
    p = Piece()
    for x in (-1.6, 1.6):
        pole(p, (x, 0, 0), (x, .05, 2.6), .1, seed=int(x * 3) + 6), p.box((x, .0, .05), (.4, .8, .1), WOOD, (0, 0, 0), .02)
    p.box((0, 0, 1.55), (3.1, .1, 1.7), WOOD, (0, 0, 0), .02), p.box((0, -.05, 2.55), (3.5, .6, .07), WOOD, (.25, 0, 0), .02)
    g = random.Random(3)
    left = set(g.sample(range(40), 21))
    for k in range(40):
        x, z = -1.35 + (k % 10) * .3, 2.2 - (k // 10) * .4
        p.tube([(x, -.04, z), (x, -.14, z + .02)], .017, IRON, n=5)
        if k in left:
            p.box((x, -.12, z - .13), (.15, .025, .22), (BRASS, ALLOY)[k % 3 == 0], (0, g.uniform(-.12, .12), 0), .01)
    for k in range(5):
        p.box((.2 + k * .24, -.55 - (k % 2) * .25, .03), (.15, .22, .025), BRASS, (0, 0, k * 1.1), .01)
    dish(p, (-1.0, -.6, 0), .3, .22, IRON, DARK)
    p.save("ol_tagboard")


# ================================================================ 작은 심연
def ol_slingseat():
    """더 깊은 결정 틈: 사람 하나를 앉혀 아래로 내리던 줄 의자. 세 다리 틀과 도르래, 빈 의자가 틈 위에 걸렸다."""
    p = Piece()
    top = Vector((0, 0, 3.1))
    for k in range(3):
        a = TAU * k / 3 + .5
        pole(p, (math.cos(a) * 1.7, math.sin(a) * 1.5, 0), top + Vector((-math.cos(a) * .15, -math.sin(a) * .15, .25)), .09, seed=k)
    p.tube([top + Vector((0, 0, x)) for x in (-.12, .12)], .24, ROPE, n=8), wheel(p, (0, 0, 2.72), .2, "y", IRON, 5, .04)
    for s in (-1, 1):
        p.tube([(0, 0, 2.55), (s * .42, 0, 1.55), (s * .42, 0, 1.0)], .028, ROPE, n=5)
    p.box((0, 0, .97), (1.0, .42, .07), WOOD, (0, 0, .1), .02), p.box((0, .2, 1.35), (.95, .04, .22), CLOTH, (0, 0, .1), .01)
    p.tube([(.18, 0, 2.72), (1.0, .55, 1.5), (1.85, 1.0, .45)], .03, ROPE, n=5)
    p.tube([(1.55, 1.05, .45), (2.2, .95, .45)], .3, WOOD, n=12), p.tube([(1.5, 1.06, .45), (2.25, .94, .45)], .34, ROPE, n=12, taper=.98)
    for s in (0, 1):
        p.box((1.5 + s * .78, 1.05 - s * .12, .35), (.08, .7, .7), WOOD, (0, 0, -.15), .02)
    g = random.Random(7)
    for k in range(7):
        a = TAU * k / 7
        shard(p, (math.cos(a) * 1.05, math.sin(a) * .85, 0), g.uniform(.45, .95), g.uniform(.1, .17), 18, math.degrees(a) + 90, seed=k)
    p.save("ol_slingseat")


def ol_scalenest():
    """비늘의 둥지: 떨어진 결정 비늘을 물어다 둥글게 엮은 둥지. 가운데가 눌려 있고 광부의 투구 하나가 섞였다."""
    p = Piece()
    g = random.Random(11)
    for row in range(3):
        r0, n = 2.3 - row * .36, 24 - row * 4
        for k in range(n):
            a = TAU * k / n + row * .13 + g.uniform(-.06, .06)
            if .1 < (a - 4.45) % TAU < .5 and row:                          # 어미가 드나든 틈
                continue
            shard(p, (math.cos(a) * r0, math.sin(a) * r0 * .86, .02 + row * .16), g.uniform(.75, 1.05), g.uniform(.27, .36), 62 - row * 17 + g.uniform(-7, 7), math.degrees(a) + 90, ("crystal_violet", "rift_rock", "rift_rock")[(k + row) % 3], flat=.24, seed=k + row * 40)
    heap(p, (0, 0, 0), 1.45, 1.2, .3, "rift_rock", 4, dent=.7)
    p.sheet(lambda u, v: Vector((.55 + math.cos(u * TAU) * .24 * math.cos(v * 1.5707), -.35 + math.sin(u * TAU) * .27 * math.cos(v * 1.5707), .3 + .24 * math.sin(v * 1.5707))), 12, 5, IRON), ring(p, (.55, -.35, .31), .29, .025, BRASS, 14, "z")
    p.save("ol_scalenest")


def ol_peddler():
    """행상인의 짐: 사람 키보다 높이 쌓아 진 지게. 솥과 자루와 두루마리가 주인 없이 작대기 하나에 기대어 섰다."""
    p = Piece()
    for s in (-1, 1):
        pole(p, (s * .45, .1, 0), (s * .32, .5, 2.9), .075, seed=s + 3), pole(p, (s * .4, .2, .95), (s * .42, -.75, 1.2), .05, seed=s + 7)
    for z in (.7, 1.3, 1.9, 2.5):
        p.box((0, .12 + z * .13, z), (.85, .08, .09), WOOD, (0, 0, 0), .01)
    pole(p, (.05, -1.5, 0), (0, .3, 1.95), .05, seed=5)
    p.box((0, -.3, 1.5), (1.15, .75, .62), WOOD, (.12, 0, 0), .03)
    for x in (-.35, .35):
        p.box((x, -.3, 1.5), (.09, .79, .66), IRON, (.12, 0, 0), .01)
    for k, (x, z, r) in enumerate(((-.3, 2.05, .32), (.33, 2.08, .3), (0, 2.5, .34))):
        p.sheet(lambda u, v, x=x, z=z, r=r: Vector((x + math.cos(u * TAU) * r * math.sin(.3 + v * 2.6), -.2 + math.sin(u * TAU) * r * .9 * math.sin(.3 + v * 2.6), z - r * .8 * math.cos(.3 + v * 2.6))), 12, 7, (LINEN, CLOTH, LINEN)[k])
    for k in range(4):
        p.tube([(-.75, -.1 - k * .02, 2.75 + k * .16), (.75, -.05, 2.78 + k * .15)], .08, (PALE, CLOTH, "bark_dry", PALE)[k], n=9)
    dish(p, (-.72, -.35, 1.35), .26, .22, IRON), jar(p, (.78, -.3, 1.15), .17, .42)
    for s in (-1, 1):
        p.tube([(s * .5, .2, 3.05), (s * .35, -.55, 2.5), (s * .5, -.68, 1.3)], .025, ROPE, n=5)
    bell(p, (-.62, -.7, 1.0), .1, .17, BRASS), p.box((1.05, -.75, .22), (.6, .5, .44), WOOD, (0, 0, .4), .03), jar(p, (-1.0, -.6, 0), .24, .55)
    p.save("ol_peddler")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("ol_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
