"""외곽 요새·잠긴 수로·꺼진 빛 교단 성소의 방마다 하나뿐인 물건(12-24, 기획서 29 「제 물건 규칙」. 「제 물건 없음」이던 스무 곳).

요새는 병사가 하루에 하던 일, 수로는 물을 재고 다루던 일, 성소는 불을 끄고 기다리는 일이 남긴 것이다. 앞은 -Y. 놓는 곳은 tools/maps/own_room.py.

    python3 tools/assets/own_keep.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, ring  # noqa: E402
from field_kit import CLOTH, IRON, PALE, Piece, ROPE, STRAW, Vector, WOOD, heap, loop, pole, stone  # noqa: E402
from glim_kit import SHROOM, chain  # noqa: E402
from keep_kit import WATER, lamp  # noqa: E402
from own_abbey import ASH, CLAY, LINEN, WAX, jar  # noqa: E402
from own_bulwark import ALLOY, DARK, PLATE, RUST, cloak, helmet, wheel  # noqa: E402

TAU = math.tau
ROCK, HOOD, SOOT, CAP = "under_rock", "kp_hood", "gl_soot", "gl_cap"


def bed(p, x, y, rx, ry, mat, z=.05, n=18):
    """바닥에 얇게 깔린 둥근 자락(물·그을음)."""
    p.sheet(lambda u, v: Vector((x + math.cos(u * TAU) * rx * v * (1 + .07 * math.sin(u * TAU * 3)), y + math.sin(u * TAU) * ry * v * (1 + .07 * math.sin(u * TAU * 3)), z * (1 - v ** 3))), n, 3, mat)


# ================================================================ 외곽 요새
def ok_turnstile():
    """통행 명부 앞: 한 사람씩 지나던 도는 가로대. 살 넷 가운데 하나가 꺾였고 옆에 이름을 묻던 창구가 있다."""
    p = Piece()
    p.box((-.6, 0, .08), (1.9, 1.9, .16), PLATE, (0, 0, 0), .03), p.tube([(-.6, 0, .1), (-.6, 0, 1.35)], .11, ALLOY, n=10)
    for z in (.62, 1.12):
        for k in range(4):
            a = TAU * k / 4 + .5
            e = Vector((-.6 + math.cos(a) * .92, math.sin(a) * .92, z - (.35 if k == 2 else 0)))
            p.tube([(-.6, 0, z), e], .045, ALLOY, n=7)
    p.box((1.35, .1, .7), (.95, .9, 1.4), PLATE, (0, 0, 0), .04), p.box((1.35, -.38, 1.12), (.62, .06, .34), DARK, (0, 0, 0), 0), p.box((1.35, -.5, .9), (.85, .32, .06), ALLOY, (0, 0, 0), .01)
    p.box((1.2, -.52, .95), (.3, .22, .04), PALE, (0, 0, .2), .005)
    for k in range(3):
        p.tube([(1.12 + k * .23, -.4, .97), (1.12 + k * .23, -.4, 1.3)], .015, IRON, n=4)
    p.save("ok_turnstile")


def ok_shutterlamp():
    """불 꺼진 감시로: 벽 밖을 훑던 덧문 달린 큰 등. 등은 식었고 손잡이에 장갑 한 짝이 걸려 있다."""
    p = Piece()
    for k in range(3):
        a = TAU * k / 3 + .5
        p.tube([(math.cos(a) * .95, math.sin(a) * .95, 0), (0, 0, 1.25)], .06, IRON, n=6)
    p.tube([(0, .5, 1.62), (0, -.42, 1.5)], .56, ALLOY, n=16), p.tube([(0, -.4, 1.5), (0, -.5, 1.49)], .62, PLATE, n=16)
    for k in range(5):
        z = 1.05 + k * .21
        w = math.sqrt(max(0, .5 ** 2 - (z - 1.48) ** 2)) * 2
        p.box((0, -.56, z), (w, .04, .19), IRON if k != 1 else DARK, (.5 if k == 3 else 0, 0, 0), .005)
    p.tube([(.5, .3, 1.6), (.95, .3, 1.7), (.95, .3, 1.35)], .035, IRON, n=5), p.box((.95, .3, 1.24), (.16, .09, .26), "hide", (0, .2, 0), .03)
    p.box((-1.2, .2, .25), (.55, .5, .5), WOOD, (0, 0, .3), .03)
    p.save("ok_shutterlamp")


def ok_merlon():
    """외성 난간: 난간 한 칸을 쇠판으로 덧대 고친 자리. 보초가 팔을 괸 데만 반들거리고 물동이와 창이 남았다."""
    p = Piece()
    for x, h in ((-1.55, 1.75), (0, 1.0), (1.55, 1.75)):
        stone(p, (x, .2, h / 2), (1.5, .7, h), int(x * 3) + 9, 0, .04, ROCK)
    p.box((0, -.2, .62), (1.7, .06, .8), PLATE, (0, 0, .02), .01), p.box((0, .2, 1.04), (1.45, .78, .07), ALLOY, (0, 0, 0), .02)
    for x in (-.75, .75):
        for z in (.35, .9):
            p.tube([(x, -.22, z), (x, -.27, z)], .05, IRON, n=6)
    p.tube([(1.0, -.5, 0), (1.25, -.17, 2.5)], .028, WOOD, n=6), p.tube([(1.25, -.17, 2.5), (1.285, -.125, 2.85)], .055, ALLOY, n=5, taper=.1)
    p.tube([(-1.3, -.65, 0), (-1.3, -.65, .42)], .22, WOOD, n=12, taper=1.15), ring(p, (-1.3, -.65, .3), .245, .015, IRON, 12, "z")
    p.save("ok_merlon")


def ok_dutyboard():
    """교대표의 방: 이름 고리를 옮겨 걸던 교대표. 가로 열둘 세로 여섯, 넉 달째 한 줄도 옮기지 않았다."""
    p, g = Piece(), random.Random(4)
    p.box((0, .15, 1.45), (3.4, .1, 1.9), PLATE, (-.06, 0, 0), .02)
    for x in (-1.55, 1.55):
        p.box((x, .25, 1.15), (.14, .16, 2.3), IRON, (0, 0, 0), .02), p.box((x, .2, .05), (.2, .9, .1), IRON, (0, 0, 0), .02)
    for r in range(6):
        z = .72 + r * .29
        p.box((0, .08, z + .1), (3.2, .02, .02), DARK, (-.06, 0, 0), 0)
        for c in range(12):
            x = -1.45 + c * .264
            p.tube([(x, .1, z + .03), (x, .02, z + .05)], .012, IRON, n=4)
            if (c + r * 5) % 7 < 3:
                p.box((x, .03, z - .05), (.13, .025, .16), BRASS if g.random() < .7 else RUST, (0, g.uniform(-.1, .1), 0), .005)
    p.box((.9, -.5, .28), (.8, .45, .1), WOOD, (0, 0, .15), .02)
    for s in (-1, 1):
        p.box((.9 + s * .3, -.5, .12), (.08, .4, .24), WOOD, (0, 0, .15), .01)
    p.save("ok_dutyboard")


def ok_musterstone():
    """안마당: 병사들이 줄을 맞추던 발자리 판. 스무 쌍이 파였고 맨 앞 지휘하던 자리에 부러진 봉이 꽂혔다."""
    p = Piece()
    p.box((0, .3, .05), (4.6, 3.0, .1), PLATE, (0, 0, 0), .03)
    for r in range(4):
        for c in range(5):
            for s in (-1, 1):
                p.box((-1.75 + c * .87 + s * .11, -.65 + r * .66, .105), (.13, .34, .012), DARK, (0, 0, s * -.12), 0)
    p.box((0, -1.55, .16), (1.1, .7, .32), ALLOY, (0, 0, 0), .04), p.tube([(.3, -1.5, .3), (.34, -1.5, 1.15)], .035, WOOD, n=6), p.tube([(.8, -1.6, .13), (1.6, -1.75, .16)], .035, WOOD, n=6), p.tube([(1.6, -1.75, .16), (1.75, -1.78, .17)], .06, BRASS, n=8)
    p.save("ok_musterstone")


# ================================================================ 잠긴 수로
def ok_floodmarks():
    """수문 앞 계단: 물이 찼던 높이를 해마다 새긴 돌기둥. 아래는 이끼, 맨 위 금은 사람 키를 넘는다."""
    p = Piece()
    stone(p, (0, 0, 1.5), (.8, .6, 3.0), 1, 4, .05, "mono_stone"), stone(p, (0, 0, .15), (1.5, 1.3, .35), 2, 10, .08, ROCK)
    for k in range(9):
        z = .55 + k * .25 + .06 * math.sin(k * 2.7)
        p.box((0, -.33, z), (.5 - .16 * (k % 3 > 0), .05, .035), "chalk_line" if k == 8 else DARK, (0, 0, .07), 0)
    p.tube([(-.42, -.1, .6), (-.46, -.1, 2.7)], .05, BRASS, n=7), p.box((-.5, -.2, 1.25), (.2, .1, .14), RUST, (0, 0, 0), .02)
    jar(p, (.95, -.5, 0), .26, .55, CLAY), p.tube([(.95, -.5, .5), (.6, -.6, .9), (.35, -.4, 1.3)], .02, ROPE, n=4)
    p.save("ok_floodmarks")


def ok_stilts():
    """얕은 물길: 물을 건너던 나무 발. 두 켤레는 벽틀에 기대 있고 한 짝은 물에 잠겼다."""
    p = Piece()
    for x in (-1.1, 1.1):
        pole(p, (x, .3, 0), (x, .3, 1.7), .07, seed=int(x * 5))
    pole(p, (-1.25, .3, 1.5), (1.25, .3, 1.5), .06, seed=3)
    for k, x in enumerate((-.75, -.45, .25, .55)):
        pole(p, (x, -.35, 0), (x + .04, .24, 2.15 - .1 * (k % 2)), .04, seed=10 + k), p.box((x + .02, -.28, .62), (.14, .32, .07), WOOD, (.27, 0, 0), .01)
        p.tube([(x + .02, -.3, .66), (x + .1, -.42, .76), (x - .05, -.42, .76), (x + .02, -.3, .66)], .018, "hide", n=4)
    pole(p, (.9, -1.0, .06), (2.4, -.6, .08), .04, seed=20), p.box((1.55, -.83, .12), (.32, .14, .07), WOOD, (0, 0, .26), .01)
    bed(p, 1.5, -.8, 1.1, .5, WATER, .05)
    p.save("ok_stilts")


def ok_floatgauge():
    """배수조: 물 높이를 재던 뜨는 공. 줄에 매인 놋쇠 공이 바닥에 내려앉았고 바늘은 맨 아래를 가리킨다."""
    p = Piece()
    for s in (-1, 1):
        p.box((s * .85, 0, 1.4), (.18, .22, 2.8), ALLOY, (0, 0, 0), .03), p.box((s * .85, 0, .08), (.6, .8, .16), PLATE, (0, 0, 0), .03)
    p.box((0, 0, 2.8), (2.1, .3, .22), PLATE, (0, 0, 0), .03), wheel(p, (0, 0, 2.5), .3, "y", BRASS, 5, .04)
    p.sheet(lambda u, v: Vector((-.3 + math.cos(u * TAU) * math.sin(v * math.pi) * .48, math.sin(u * TAU) * math.sin(v * math.pi) * .48, .47 - math.cos(v * math.pi) * .46)), 16, 8, BRASS), ring(p, (-.3, 0, .47), .49, .03, IRON, 20, "z")
    p.tube([(-.3, 0, .9), (-.3, 0, 2.5)], .02, ROPE, n=4), p.tube([(.3, 0, 2.5), (.3, 0, 1.0)], .02, ROPE, n=4), p.box((.3, 0, .9), (.2, .2, .32), IRON, (0, 0, 0), .03)
    p.box((.85, -.14, 1.4), (.12, .03, 2.2), "chalk_line", (0, 0, 0), 0)
    for k in range(9):
        p.box((.85, -.16, .5 + k * .24), (.12, .02, .025), DARK, (0, 0, 0), 0)
    p.box((.62, -.16, .52), (.36, .03, .06), RUST, (0, 0, 0), 0)
    p.save("ok_floatgauge")


def ok_mushsled():
    """버섯 밭둑: 물 위로 끌던 버섯 썰매. 배처럼 바닥이 막혔고 갓을 담은 바구니 넷이 실렸다."""
    p, g = Piece(), random.Random(9)
    def hull(u, v):
        x = (u - .5) * 2.8
        w = .62 * (1 - abs(2 * u - 1) ** 4 * .55)
        a = (v - .5) * math.pi
        return Vector((x, math.sin(a) * w, .1 + (1 - math.cos(a)) * .34 + abs(2 * u - 1) ** 3 * .22))
    p.sheet(hull, 14, 8, WOOD)
    for k in range(4):
        x = -.82 + k * .54
        p.tube([(x, 0, .14), (x, 0, .55)], .25, STRAW, n=12, taper=1.12), loop(p, (x, 0, .55), .28, .03, STRAW)
        for j in range(5):
            a = TAU * j / 5 + k
            q = Vector((x + math.cos(a) * .13, math.sin(a) * .13, .56 + g.uniform(0, .05)))
            p.tube([q, q + Vector((0, 0, .1)), q + Vector((0, 0, .16))], .1, CAP if j % 3 else SHROOM, n=8, taper=.3)
    p.tube([(1.4, 0, .5), (1.9, -.3, .2), (2.3, -.1, .05)], .03, ROPE, n=5), pole(p, (-1.6, -.8, .05), (.7, -.85, .08), .035, seed=4)
    p.save("ok_mushsled", (WOOD,))


def ok_strainer():
    """막힌 흐름목: 떠내려온 것을 거르던 갈퀴 창살. 신발과 바가지, 끊어진 난간이 한꺼번에 걸려 물이 멎었다."""
    p = Piece()
    for x in (-1.5, 1.5):
        p.box((x, 0, 1.0), (.24, .34, 2.0), ALLOY, (0, 0, 0), .03)
    p.box((0, 0, 1.95), (3.2, .26, .16), ALLOY, (0, 0, 0), .02)
    for k in range(11):
        p.tube([(-1.3 + k * .26, -.12, 0), (-1.3 + k * .26, .1, 1.95)], .03, RUST, n=5)
    heap(p, (0, -.45, 0), 1.35, .5, .62, "soil_tilled", 4, 0, 18, 5)
    pole(p, (-1.2, -.55, .3), (.6, -.3, 1.25), .06, seed=6), pole(p, (.9, -.7, .1), (.1, -.25, 1.5), .05, seed=7), p.box((.8, -.6, .62), (1.1, .1, .16), WOOD, (.2, -.5, .2), .02)
    for x, y, z in ((-.7, -.78, .42), (.15, -.85, .34)):
        p.box((x, y, z), (.13, .32, .09), "hide", (.3, 0, .4), .03), p.tube([(x, y + .1, z), (x, y + .12, z + .2)], .07, "hide", n=7)
    p.sheet(lambda u, v: Vector((.55 + math.cos(u * TAU) * .16 * v, -.92 + math.sin(u * TAU) * .1 * v, .42 - .1 * (1 - v) ** 2)), 10, 3, CLAY)
    p.save("ok_strainer", (CLAY,))


def ok_bentpipe():
    """휘어진 도관 굴: 안에서 밀려 부푼 도관. 가운데가 배처럼 불렀고 터진 자리의 쇠가 꽃잎처럼 바깥으로 젖혀졌다."""
    p = Piece()
    prof = [(-1.9, .42), (-1.3, .43), (-.8, .56), (-.3, .85), (.2, .88), (.7, .62), (1.2, .44), (1.9, .42)]
    p.sheet(lambda u, v: Vector((prof[round(v * 7)][0], .1 + math.cos(u * TAU) * prof[round(v * 7)][1], 1.0 + math.sin(u * TAU) * prof[round(v * 7)][1])), 20, 7, ALLOY)
    for x, r in ((-1.75, .5), (-1.2, .5), (1.25, .5), (1.75, .5)):
        ring(p, (x, .1, 1.0), r, .06, PLATE, 18, "x")
    for k in range(7):
        a = TAU * k / 7
        c = Vector((-.05, -.62, 1.25))
        e = Vector((math.cos(a), 0, math.sin(a)))
        p.tube([c + e * .22, c + e * .38 + Vector((0, -.12, .05)), c + e * .5 + Vector((0, -.34, .08))], .09, RUST, n=5, taper=.3)
    p.tube([(-.05, -.7, 1.25), (-.05, -.66, 1.25)], .27, DARK, n=12)
    for x in (-1.5, 1.5):
        p.box((x, .1, .28), (.3, 1.0, .56), ROCK, (0, 0, 0), .04)
    bed(p, -.05, -1.1, .9, .5, WATER, .05)
    p.save("ok_bentpipe")


def ok_moltpipe():
    """포식자의 도관: 짐승이 벗은 허물이 터진 도관 어귀에 걸렸다. 비늘 자국이 난 껍질이 두 바퀴 감겼다."""
    p = Piece()
    p.tube([(-1.6, .8, 1.15), (-.4, .8, 1.15)], 1.1, ALLOY, n=20), p.tube([(-.42, .8, 1.15), (-.37, .8, 1.15)], .95, DARK, n=20), ring(p, (-.4, .8, 1.15), 1.1, .1, PLATE, 22, "x"), ring(p, (-1.4, .8, 1.15), 1.14, .08, PLATE, 22, "x")
    pts = [(-.5, .7, .6), (.3, .5, .4), (1.2, .7, .34), (1.7, .1, .3), (1.2, -.6, .27), (.2, -.8, .24), (-.8, -.7, .2), (-1.5, -.9, .12), (-2.0, -.8, .05)]
    p.tube(pts, .4, "ec_wing", n=10, taper=.16)
    for k in range(7):
        a, b = Vector(pts[k]), Vector(pts[k + 1])
        for t in (.25, .7):
            c = a.lerp(b, t)
            r = .42 * (1 - .105 * (k + t)) + .02
            d = (b - a).normalized()
            p.tube([c - d * .03, c + d * .03], r, "ec_shell", n=10)
    p.save("ok_moltpipe")


# ================================================================ 꺼진 빛 교단 성소
def ok_footbath():
    """신발 벗는 문간: 발을 씻던 낮은 돌 대야와 수건 걸이. 물은 말랐고 바닥에 재 앙금이 앉았다."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, .4)], .95, "gl_wall", n=18, taper=1.08), bed(p, 0, 0, .8, .8, ASH, .02), loop(p, (0, 0, .42), .93, .09, SOOT, n=20, m=6)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * .84 * v, math.sin(u * TAU) * .84 * v, .41)), 18, 2, ASH)
    for x in (-1.0, 1.0):
        pole(p, (x, 1.1, 0), (x, 1.1, 1.35), .05, seed=int(x * 4))
    pole(p, (-1.15, 1.1, 1.3), (1.15, 1.1, 1.3), .04, seed=8)
    for k in range(4):
        cloak(p, (-.72 + k * .48, 1.1, 1.31), .32, .62, k + 3, LINEN)
    p.box((1.35, -.35, .16), (.7, .45, .1), WOOD, (0, 0, .4), .02), p.box((1.35, -.35, .07), (.55, .35, .12), WOOD, (0, 0, .4), .01)
    p.save("ok_footbath", (LINEN,))


def ok_twolamps():
    """두 등의 방: 나란히 선 등 둘. 하나는 천으로 싸서 껐고 하나는 심지째 뽑아 받침에 뉘어 놓았다."""
    p = Piece()
    p.box((0, .1, .16), (2.8, 1.1, .32), "gl_wall", (0, 0, 0), .05), p.box((0, .1, .36), (2.5, .85, .08), SOOT, (0, 0, 0), .02)
    for x in (-.8, .8):
        p.tube([(x, .1, .4), (x, .1, 1.5)], .09, ALLOY, n=9), p.tube([(x, .1, 1.5), (x, .1, 1.62)], .3, ALLOY, n=12)
    p.tube([(-.8, .1, 1.6), (-.8, .1, 2.2)], .24, "levy_dead_glass", n=10)
    p.sheet(lambda u, v: Vector((-.8 + math.cos(u * TAU) * (.05 + .34 * min(1, v * 1.6)) * (1 + .1 * math.sin(u * 25) * v), .1 + math.sin(u * TAU) * (.05 + .34 * min(1, v * 1.6)) * (1 + .1 * math.sin(u * 25) * v), 2.45 - v * 1.1)), 20, 6, HOOD), loop(p, (-.8, .1, 1.62), .37, .025, ROPE)
    for k in range(5):
        a = TAU * k / 5
        p.tube([(.8 + math.cos(a) * .22, .1 + math.sin(a) * .22, 1.6), (.8 + math.cos(a) * .22, .1 + math.sin(a) * .22, 2.2)], .018, IRON, n=4)
    p.tube([(.8, .1, 2.2), (.8, .1, 2.3)], .27, ALLOY, n=12, taper=.5), p.tube([(.45, -.25, .43), (1.15, -.22, .43)], .05, WAX, n=6), p.tube([(1.15, -.22, .43), (1.32, -.2, .44)], .03, DARK, n=5)
    p.save("ok_twolamps", (HOOD,))


def ok_kneestep():
    """기도하는 층계: 무릎 천을 깐 층계 한 토막. 칸마다 접힌 천이 놓였는데 가운데 칸 천은 닳아 구멍이 났다."""
    p = Piece()
    for k in range(4):
        p.box((0, -.9 + k * .6, .14 + k * .14), (3.0, .62, .28 + k * .28), "gl_wall" if k % 2 else SOOT, (0, 0, 0), .03)
        for j in range(3):
            x = -1.0 + j
            p.box((x, -.92 + k * .6, .31 + k * .28), (.62, .42, .07), HOOD if (j + k) % 3 else LINEN, (0, 0, .05 * (-1) ** (j + k)), .03)
            if j == 1:
                p.box((x, -.94 + k * .6, .35 + k * .28), (.3, .2, .01), DARK, (0, 0, .3), 0)
    p.save("ok_kneestep")


def ok_nightbell():
    """불 안 켜는 침소: 어두울 때 길을 찾던 줄. 말뚝마다 매듭 수를 달리해 손끝으로 제 자리를 알았다."""
    p = Piece()
    pts = []
    for k in range(5):
        x, y = -1.8 + k * .9, .35 * math.sin(k * 1.7)
        pole(p, (x, y, 0), (x, y, 1.05), .055, seed=k), p.tube([(x, y, 0), (x, y, .1)], .2, "gl_wall", n=10), pts.append((x, y))
        for j in range(k + 1):
            loop(p, (x, y, .92 - j * .1), .075, .025, ROPE, n=8, m=4)
    for (a, b), (c, d) in zip(pts, pts[1:]):
        p.tube([(a, b, .97), ((a + c) / 2, (b + d) / 2, .8), (c, d, .97)], .025, ROPE, n=5)
    for k in range(3):
        x = -1.35 + k * .9
        p.tube([(x, (pts[k][1] + pts[k + 1][1]) / 2, .8), (x, (pts[k][1] + pts[k + 1][1]) / 2, .55)], .06, BRASS, n=7, taper=1.5)
    p.save("ok_nightbell")


def ok_snuffers():
    """층계 밑: 불 끄는 긴 갓대를 꽂아 두던 통. 키가 다른 갓대 일곱이 꽂혔고 하나는 바닥에 넘어졌다."""
    p, g = Piece(), random.Random(17)
    p.tube([(0, 0, 0), (0, 0, .75)], .42, SOOT, n=14, taper=1.1), loop(p, (0, 0, .75), .46, .04, IRON), loop(p, (0, 0, .25), .44, .03, IRON)
    def stick(a, b):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        p.tube([a, b], .025, WOOD, n=5), p.tube([b - d * .05, b + d * .22], .13, BRASS, n=9, taper=.25)
    for k in range(7):
        a = TAU * k / 7
        stick((math.cos(a) * .15, math.sin(a) * .15, .1), (math.cos(a) * .55, math.sin(a) * .5, 1.7 + .13 * (k * 3 % 7)))
    stick((-1.8, -.7, .05), (.1, -.95, .14))
    p.save("ok_snuffers")


def ok_shadowwall():
    """그림자 사제의 방: 등이 있던 마지막 날의 그림자를 숯으로 따라 그린 벽. 사람 다섯이 손을 잡았다."""
    p = Piece()
    p.box((0, .2, 1.4), (3.8, .3, 2.8), "gl_wall", (0, 0, 0), .05), p.box((0, .2, .1), (4.1, .6, .2), SOOT, (0, 0, 0), .03)
    H = [1.7, 1.95, 1.15, 1.8, 2.15]
    X = [-1.35 + k * .68 for k in range(5)]
    for x, h in zip(X, H):
        def shade(u, v, x=x, h=h):
            w = ((0, .13), (.2, .15), (.42, .17), (.62, .22), (.78, .2), (.84, .06), (.88, .1), (.94, .11), (1, .04))[round(v * 8)]
            return Vector((x + (u - .5) * 2 * w[1], .035, .25 + w[0] * h))
        p.sheet(shade, 2, 8, DARK)
    for (a, h), (b, k) in zip(zip(X, H), zip(X[1:], H[1:])):
        p.box(((a + b) / 2, .035, .25 + min(h, k) * .5), (b - a - .1, .012, .055), DARK, (0, 0, 0), 0)
        p.tube([(a + .15, .035, .25 + h * .72), ((a + b) / 2, .035, .25 + min(h, k) * .5)], .03, DARK, n=4), p.tube([(b - .15, .035, .25 + k * .72), ((a + b) / 2, .035, .25 + min(h, k) * .5)], .03, DARK, n=4)
    p.tube([(-1.5, -.4, 0), (-1.5, -.4, .1)], .2, CLAY, n=10, taper=1.3)
    for k in range(3):
        p.tube([(-1.6 + k * .1, -.45, .1), (-1.5 + k * .1, -.32, .24)], .025, "char_stalk", n=5)
    p.save("ok_shadowwall")


def ok_hushpost():
    """침묵의 열주: 입을 가리던 천을 묶어 두는 돌기둥. 들어선 사람 수만큼 띠가 겹겹이 감겨 배가 불렀다."""
    p, g = Piece(), random.Random(19)
    p.box((0, 0, .15), (1.4, 1.4, .3), "gl_wall", (0, 0, 0), .05), p.tube([(0, 0, .3), (0, 0, 2.7)], .4, SOOT, n=14), p.box((0, 0, 2.75), (1.0, 1.0, .2), "gl_wall", (0, 0, 0), .04)
    for k in range(17):
        z, r = .75 + k * .095, .43 + .12 * math.sin(math.pi * k / 16) + g.uniform(0, .03)
        t = g.uniform(-.05, .05)
        p.tube([(math.cos(a) * r, math.sin(a) * r, z + t * math.cos(a)) for a in (TAU * j / 14 for j in range(15))], .055, (LINEN, HOOD, CLOTH)[k % 3], n=5)
        if k % 3 == 0:
            a = -TAU / 4 + g.uniform(-.7, .7)
            q = Vector((math.cos(a) * (r + .05), math.sin(a) * (r + .05), z))
            for s in (-1, 1):
                p.tube([q, q + Vector((s * .08, -.05, -.16)), q + Vector((s * .1, -.04, -.36))], .028, (LINEN, HOOD, CLOTH)[k % 3], n=4)
    p.save("ok_hushpost")


def ok_solenseat():
    """사제장의 성소: 솔렌이 올 자리로 비워 둔 거인의 걸상. 어른 셋이 앉을 너비에 방석을 새로 깔아 두었다."""
    p = Piece()
    p.box((0, .3, .2), (3.6, 2.2, .4), SOOT, (0, 0, 0), .06), p.box((0, .35, .95), (2.9, 1.5, 1.1), "gl_wall", (0, 0, 0), .07), p.box((0, 1.1, 2.4), (2.9, .34, 2.4), "gl_wall", (-.08, 0, 0), .06)
    for s in (-1, 1):
        p.box((s * 1.55, .35, 1.6), (.36, 1.5, .4), SOOT, (0, 0, 0), .05)
    p.box((0, .2, 1.6), (2.4, 1.15, .22), HOOD, (0, 0, .01), .09), p.box((.1, .85, 2.2), (1.7, .2, .9), LINEN, (-.18, 0, .02), .09)
    for k in range(6):
        lamp(p, -1.5 + k * .6, -.62, .4, .12)
    p.save("ok_solenseat")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("ok_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
