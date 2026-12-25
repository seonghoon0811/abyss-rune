"""기관 홀의 던전 셋에만 있는 물건(12-24, 기획서 29, 시트 06 던전_흐름 foundry·cistern·tomb).

  fy_ 거상 공장: 사람보다 큰 것을 짓던 데라 손·팔·어깨가 따로 굴러다닌다. 쇠와 그을음, 식어 가는 쇳물만 붉다.
  cs_ 얼음 갇힌 저수조: 물이 찬 채 얼었다. 얼음 속에 사람이 서 있고, 벽에는 두 가지 키를 잰 금이 있다.
  tb_ 무너진 왕실 묘역: 백성마다 관이 하나씩이고 왕의 관이 가장 낮다. 흙빛 돌과 바랜 천.
앞은 -Y.

    python3 tools/assets/realm_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cog_kit import BRASS, DEAD, FROST, LAMP, STONE, gear, ring  # noqa: E402
from field_kit import Piece, ROPE, Vector, pole, stone  # noqa: E402
from glim_kit import chain  # noqa: E402
from heama_kit import CHALK, CLOTH, GROOVE, IRON, PAPER, WOOD, mass  # noqa: E402

ICE, DEEPICE, MAN, TOMB, LID, GLOW = "cs_ice", "cs_deep", "cs_man", "tb_stone", "tb_lid", "rune_groove_glow"
TAU = math.tau


def hand(p, o, s, m=STONE, curl=.5, up=True):
    """거상의 손. o = 손목, s = 크기, curl = 굽은 만큼."""
    o = Vector(o)
    z = Vector((0, 0, 1)) if up else Vector((0, -1, 0))
    f = Vector((0, -1, 0)) if up else Vector((0, 0, -1))
    p.tube([o, o + z * s * .5], s * .42, m, n=10), p.tube([o + z * s * .34, o + z * s * .44], s * .5, BRASS, n=12)
    mass(p, tuple(o + z * s * .45 + (Vector((0, 0, 0)) if up else Vector((0, 0, -s * .22)))), (s * 1.15, s * .44, s * 1.0) if up else (s * 1.15, s * 1.0, s * .44), s * .1, mat=m)
    base = o + z * s * (1.4 if up else .95)
    for k in range(4):
        a = base + Vector((s * (-.42 + k * .28), 0, 0))
        b = a + z * s * .42 + f * s * .5 * curl
        c = b + z * s * .42 * (1 - curl) + f * s * .45 * curl
        p.tube([a, b], s * .13, m, n=8), p.tube([b, c], s * .115, m, n=8, taper=.8)
        p.tube([b - z * s * .04, b + z * s * .04], s * .145, BRASS, n=8)
    a = o + z * s * .8 + Vector((s * .55, 0, 0))
    p.tube([a, a + Vector((s * .32, 0, 0)) + z * s * .28, a + Vector((s * .36, 0, 0)) + z * s * .55 + f * s * .3 * curl], s * .14, m, n=8, taper=.8)


def body(p, c, h=1.65, m=MAN, face=0.0, arm=0):
    """얼음 속에 선 사람 하나(윤곽만)."""
    c = Vector(c)
    fx = Vector((math.cos(face), math.sin(face), 0))
    for s in (-1, 1):
        p.tube([c + fx * .1 * s, c + fx * .09 * s + Vector((0, 0, h * .5))], .075, m, n=6, taper=1.25)
        q = c + fx * .2 * s + Vector((0, 0, h * .8))
        p.tube([q, q + Vector((0, -.05, -h * .2)), q + (Vector((0, -.26, .06)) if arm else Vector((0, -.06, -h * .4)))], .048, m, n=5)
    p.tube([c + Vector((0, 0, h * .48)), c + Vector((0, 0, h * .66)), c + Vector((0, 0, h * .84))], .165, m, n=8, taper=1.0)
    p.tube([c + Vector((0, 0, h * .84)), c + Vector((0, 0, h * .9))], .06, m, n=6), p.tube([c + Vector((0, 0, h * .88)), c + Vector((0, 0, h))], .105, m, n=8)


# ================================================================ 거상 공장
def fy_bay():
    """공장 벽 한 칸 5m: 그을린 통돌에 놋쇠 띠와 굵은 리벳, 가운데에 매달던 갈고리 홈."""
    p = Piece()
    mass(p, (0, .5, -.3), (5.2, 1.2, 6.0), .2, mat=STONE, seed=1)
    for z in (1.0, 4.7):
        p.box((0, -.14, z), (5.0, .14, .42), BRASS, (0, 0, 0), .03)
        for k in range(6):
            p.tube([(-2.1 + k * .84, -.2, z), (-2.1 + k * .84, -.27, z)], .09, IRON, n=7)
    for s in (-1, 1):
        p.box((s * 2.35, -.12, 2.8), (.4, .3, 3.4), DEAD, (0, 0, 0), .05)
    p.box((0, -.12, 2.85), (1.5, .06, 2.7), "den_dark", (0, 0, 0), 0), p.tube([(0, -.2, 4.2), (0, -.35, 3.5), (.2, -.4, 3.2), (.36, -.35, 3.45)], .08, IRON, n=6)
    p.save("fy_bay")


def fy_pillar():
    """공장의 기둥: 천장을 받치는 거상의 손. 마흔한 개가 모두 같은 자세다."""
    p = Piece()
    mass(p, (0, 0, -.2), (1.9, 1.9, .8), .16, mat=DEAD), p.tube([(0, 0, .5), (0, 0, 3.4)], .62, STONE, n=12, taper=.86)
    for z in (1.0, 2.9):
        ring(p, (0, 0, z), .68, .1, BRASS, 16, "z")
    hand(p, (0, 0, 3.2), 1.5, curl=.35)
    p.save("fy_pillar")


def fy_hand():
    """들리는 손: 바닥 홈에서 손목까지 나와 쥐려다 멎은 손. 손바닥이 사람 셋 몫이다."""
    p = Piece()
    ring(p, (0, 0, .1), 1.5, .2, DEAD, 22, "z"), hand(p, (0, 0, -.3), 1.9, curl=.75)
    p.save("fy_hand")


def fy_palm():
    """손금 읽는 벽: 벽에 붙여 세운 손바닥. 손금마다 만든 날과 만든 수가 새겨져 있다."""
    p = Piece()
    mass(p, (0, .45, -.2), (4.4, 1.0, 5.4), .22, mat=DEAD, seed=2), mass(p, (0, -.05, .3), (2.6, .5, 2.9), .3, mat=STONE, seed=3)
    for k in range(4):
        x = -.95 + k * .64
        p.tube([(x, -.1, 3.0), (x * 1.05, -.12, 4.0), (x * 1.08, -.1, 4.8 - abs(k - 1.4) * .22)], .27, STONE, n=8, taper=.86), p.tube([(x * 1.05, -.12, 3.95), (x * 1.05, -.12, 4.08)], .3, BRASS, n=8)
    p.tube([(1.3, -.1, 1.3), (1.9, -.15, 2.1), (2.0, -.2, 2.9)], .3, STONE, n=8, taper=.8)
    for q in (((-1.0, 2.6), (-.2, 2.2), (.9, 2.5)), ((-1.0, 2.0), (0, 1.7), (.7, 1.1)), ((.8, 2.3), (.25, 1.7), (.2, .8))):
        p.tube([(x, -.33, z) for x, z in q], .045, GROOVE, n=4)
    p.save("fy_palm")


def fy_bowls():
    """마지막 조의 상: 긴 쇠상에 밥그릇 마흔둘. 하나만 엎어 놓았다."""
    p = Piece()
    p.box((0, 0, .72), (5.2, 1.1, .12), IRON, (0, 0, 0), .03)
    for s in (-2.2, 0, 2.2):
        p.box((s, 0, .34), (.3, .8, .7), DEAD, (0, 0, 0), .04)
    for r in range(3):
        for k in range(14):
            p.tube([(-2.4 + k * .37, -.36 + r * .36, .78), (-2.4 + k * .37, -.36 + r * .36, .88)], .085, BRASS if (r * 14 + k) % 5 else CHALK, n=8, taper=1.45 if (r, k) != (1, 9) else .6)
    p.save("fy_bowls")


def fy_furnace():
    """불 없는 용광로: 배가 부른 큰 솥. 아가리는 식었고 밑바닥 틈에서만 붉은 것이 비친다."""
    p = Piece()
    rows = ((2.5, 0), (3.0, 1.2), (2.9, 2.8), (2.0, 4.4), (1.5, 5.2), (1.75, 5.7), (1.3, 5.75), (1.1, 5.0))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * rows[round(v * 7)][0], .6 + math.sin(u * TAU) * rows[round(v * 7)][0], rows[round(v * 7)][1])), 26, 7, DEAD)
    for z, r in ((.5, 2.85), (2.0, 3.08), (3.7, 2.5)):
        ring(p, (0, .6, z), r, .16, BRASS, 30, "z")
    p.box((0, -2.25, 1.1), (1.7, .7, 1.7), STONE, (0, 0, 0), .08), p.box((0, -2.62, 1.05), (1.0, .06, 1.0), "den_dark", (0, 0, 0), 0)
    for k in range(5):
        p.box((-.36 + k * .18, -2.66, .74), (.08, .04, .26), LAMP, (0, 0, 0), 0)
    p.tube([(1.6, .2, 4.9), (2.9, 0, 6.2), (3.0, .3, 7.8)], .42, DEAD, n=10)
    p.save("fy_furnace", both=(DEAD,))


def fy_channel():
    """쇳물 길 한 토막 4m: 굳은 껍데기 사이로 아직 붉은 금이 간 홈."""
    p, g = Piece(), random.Random(5)
    for s in (-1, 1):
        p.box((0, s * .8, .12), (4.0, .3, .3), STONE, (0, 0, 0), .04)
    p.sheet(lambda u, v: Vector(((u - .5) * 4, (v - .5) * 1.36, .1)), 2, 1, "fy_melt")
    for i in range(9):
        c = (-1.8 + i * .45, g.uniform(-.22, .22), .1)
        stone(p, c, (g.uniform(.4, .56), g.uniform(.86, 1.12), .16), 30 + i, g.uniform(-14, 14), mat=DEAD)
    p.save("fy_channel")


def fy_hung():
    """매달린 팔: 천장 사슬에 걸려 팔꿈치에서 굽은 채 손이 바닥 가까이 내려온 팔 하나."""
    p = Piece()
    for s in (-1, 1):
        chain(p, (s * .5, .3, 7.6), (s * .35, .3, 5.6), .16, .05)
    p.tube([(0, .3, 5.7), (0, .2, 3.9)], .58, STONE, n=10), ring(p, (0, .25, 5.2), .62, .1, BRASS, 16, "z"), p.tube([(-.6, .2, 3.8), (.6, .2, 3.8)], .5, BRASS, n=12)
    p.tube([(0, .2, 3.8), (0, -.5, 2.4)], .48, STONE, n=10, taper=.86)
    for k in range(4):
        x = -.42 + k * .28
        p.tube([(x, -.65, 1.9), (x * 1.1, -.9, 1.35), (x * 1.1, -.8, .85)], .13, STONE, n=7, taper=.85)
    mass(p, (0, -.62, 1.7), (1.2, .5, .9), .14, mat=STONE)
    p.save("fy_hung")


def fy_mold():
    """거푸집: 사람 모양이 파인 돌 두 짝. 한 짝은 섰고 한 짝은 앞에 누웠다."""
    p = Piece()
    mass(p, (0, .5, -.1), (1.9, .6, 2.9), .12, mat=STONE, seed=7), mass(p, (.2, -1.1, -.1), (1.8, 1.9, .5), .12, (0, 0, .12), mat=STONE, seed=8)
    for c, r in (((0, .19, 2.25), .24), ((0, .19, 1.5), .42), ((-.24, .19, .7), .17), ((.24, .19, .7), .17)):
        p.box(c, (r * 1.8, .03, r * 2.0 if r > .2 else 1.0), "den_dark", (0, 0, 0), 0)
    for s in (-1, 1):
        p.box((s * .55, .19, 1.45), (.2, .03, .9), "den_dark", (0, s * .12, 0), 0)
    p.save("fy_mold")


def fy_shoulder():
    """돌아가는 어깨: 옆으로 누운 큰 관절. 톱니 안에 공이 물려 있고 팔이 끼울 자리가 비었다."""
    p = Piece()
    mass(p, (0, .6, -.2), (5.4, 2.2, 1.5), .22, mat=DEAD)
    gear(p, (0, 0, 3.1), 2.2, 16, w=.7)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * math.sin(v * math.pi) * 1.3, -.35 - math.cos(v * math.pi) * -1.0, 3.1 + math.sin(u * TAU) * math.sin(v * math.pi) * 1.3)), 18, 8, STONE)
    p.tube([(0, -1.2, 3.1), (0, -1.5, 3.1)], .7, BRASS, n=14), p.tube([(0, -1.48, 3.1), (0, -1.53, 3.1)], .52, "den_dark", n=14)
    p.save("fy_shoulder")


def fy_board():
    """명령판: 공장마다 선 놋쇠 판. 마지막 줄은 반만 새겨졌다."""
    p = Piece()
    mass(p, (0, .2, -.1), (2.4, .6, .7), .1, mat=STONE), p.box((0, .1, 1.7), (2.2, .16, 2.2), BRASS, (-.12, 0, 0), .03)
    for r in range(6):
        p.box((-.1 if r < 5 else -.55, -.03 - r * .032 + .1, 2.5 - r * .3), (1.7 if r < 5 else .7, .03, .09), GROOVE if r < 5 else GLOW, (-.12, 0, 0), 0)
    p.save("fy_board")


# ================================================================ 얼음 갇힌 저수조
def cs_bay():
    """저수조 벽 한 칸 5m: 물 자국 진 검은 돌에 얼음이 흘러내려 굳었다."""
    p, g = Piece(), random.Random(21)
    mass(p, (0, .5, -.3), (5.2, 1.2, 5.6), .22, mat=STONE, seed=11)
    for i in range(13):
        x, z = -2.4 + i * .4, g.uniform(3.4, 5.3)
        p.tube([(x, -.12, z), (x + g.uniform(-.1, .1), -.22, z * .5), (x + g.uniform(-.1, .1), -.16, g.uniform(.1, 1.8))], g.uniform(.13, .26), ICE, n=6, taper=.3)
    p.save("cs_bay")


def cs_pillar():
    """언 물기둥: 떨어지던 물이 그대로 섰다. 속에 사람 그림자 하나가 비친다."""
    p, g = Piece(), random.Random(22)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * (.95 + .35 * (2 * v - 1) ** 2 + .07 * math.sin(u * TAU * 5 + v * 9)), math.sin(u * TAU) * (.95 + .35 * (2 * v - 1) ** 2 + .07 * math.sin(u * TAU * 5 + v * 9)), v * 6.2)), 22, 9, ICE)
    body(p, (0, -.95, .25), 1.7, face=.3)
    for i in range(7):
        a = TAU * i / 7 + g.uniform(-.2, .2)
        p.tube([(math.cos(a) * 1.25, math.sin(a) * 1.25, -.1), (math.cos(a) * 1.1, math.sin(a) * 1.1, g.uniform(.5, 1.1))], .2, FROST, n=5, taper=.2)
    p.save("cs_pillar")


def cs_plug():
    """물마개: 바닥 구멍을 막은 큰 놋쇠 마개와 손바퀴. 둘레에 물이 얼어 턱이 졌다."""
    p = Piece()
    p.tube([(0, 0, -.1), (0, 0, .35)], 1.15, STONE, n=18), p.tube([(0, 0, .3), (0, 0, .55)], .85, BRASS, n=18), p.tube([(0, 0, .5), (0, 0, 1.25)], .13, IRON, n=8)
    ring(p, (0, 0, 1.25), .62, .075, BRASS, 20, "z")
    for a in (0, 1.05, 2.1):
        d = Vector((math.cos(a), math.sin(a), 0)) * .62
        p.tube([Vector((0, 0, 1.25)) - d, Vector((0, 0, 1.25)) + d], .045, BRASS, n=5)
    for i in range(9):
        a = TAU * i / 9
        stone(p, (math.cos(a) * 1.45, math.sin(a) * 1.45, .05), (.6, .5, .3), 50 + i, math.degrees(a), mat=ICE)
    p.save("cs_plug")


def cs_growth():
    """두 가지 키의 벽: 왼쪽은 사람 아이, 오른쪽은 거인 아이의 자란 키를 해마다 그은 벽."""
    p = Piece()
    mass(p, (0, .4, -.2), (4.6, .7, 4.8), .16, mat=STONE, seed=13)
    for k in range(9):
        p.box((-1.2, .03, .8 + k * .12), (.7, .03, .03), CHALK, (0, 0, 0), 0), p.box((1.1, .03, 1.1 + k * .36), (.9, .03, .04), CHALK, (0, 0, 0), 0)
    for x, z in ((-1.75, .75), (.5, 1.05)):
        p.box((x, .03, z + 1.0), (.03, .03, 2.0 if x < 0 else 3.6), CHALK, (0, 0, 0), 0)
    p.save("cs_growth")


def cs_raft():
    """얼음 뗏목: 물 위에 뜬 두꺼운 얼음 판. 가장자리가 갈라졌다."""
    p = Piece()
    q = [(math.cos(TAU * i / 9) * (2.1 + .35 * math.sin(i * 2.7)), math.sin(TAU * i / 9) * (1.7 + .3 * math.cos(i * 1.9))) for i in range(9)]
    p.sheet(lambda u, v: Vector((q[round(u * 9) % 9][0] * [0, .96, 1, .92][round(v * 3)], q[round(u * 9) % 9][1] * [0, .96, 1, .92][round(v * 3)], [.24, .24, .16, -.2][round(v * 3)])), 9, 3, ICE)
    p.save("cs_raft")


def cs_ice():
    """바닥 얼음: 밟는 자리에 얇게 언 물. 금이 별 모양으로 갔다."""
    p, g = Piece(), random.Random(24)
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * 3.1 * v * (1 + .12 * math.sin(u * TAU * 3 + 1)), math.sin(u * TAU) * 2.5 * v * (1 + .1 * math.sin(u * TAU * 4)), .035 - .03 * v)), 26, 2, DEEPICE)
    for k in range(6):
        a, r = TAU * k / 6 + g.uniform(-.3, .3), g.uniform(1.0, 2.1)
        p.tube([(.3, -.2, .036), (.3 + math.cos(a) * r * .5, -.2 + math.sin(a + .2) * r * .5, .034), (.3 + math.cos(a) * r, -.2 + math.sin(a) * r * .8, .02)], .016, FROST, n=3)
    p.save("cs_ice")


def cs_hand():
    """깨어난 거인의 손: 얼음을 깨고 팔꿈치까지 나온 산 사람의 손. 거상의 손과 달리 살이다."""
    p, g = Piece(), random.Random(25)
    for i in range(12):
        a = TAU * i / 12
        stone(p, (math.cos(a) * 1.6, math.sin(a) * 1.4, .2), (.9, .7, g.uniform(.6, 1.4)), 60 + i, g.uniform(0, 360), mat=ICE)
    p.tube([(0, .3, -.2), (0, .1, 1.6), (0, -.1, 2.5)], .52, MAN, n=12, taper=.78), mass(p, (0, -.2, 2.3), (1.25, .5, 1.15), .2, mat=MAN)
    for k in range(4):
        x = -.45 + k * .3
        p.tube([(x, -.2, 3.35), (x * 1.15, -.55, 3.95), (x * 1.1, -.95, 3.9)], .135, MAN, n=7, taper=.8)
    p.tube([(.6, -.2, 2.7), (1.05, -.45, 3.1), (1.0, -.8, 3.35)], .15, MAN, n=7, taper=.8)
    p.save("cs_hand")


def cs_plates():
    """식힘 책임의 쇠 장: 못에 꿴 얇은 쇠 장부. 줄을 새기다 만 정이 끼어 있다."""
    p = Piece()
    mass(p, (0, .3, -.1), (3.0, .7, 1.0), .1, mat=STONE)
    for k in range(9):
        p.box((-1.2 + k * .3, .1, 1.55), (.05, .8, 1.2), BRASS if k % 3 else IRON, (0, 0, .06 * math.sin(k * 2)), .01)
    p.tube([(-1.45, .1, 2.0), (1.45, .1, 2.0)], .04, IRON, n=6), p.tube([(.62, -.4, 1.05), (.75, -.75, 1.35)], .035, IRON, n=5)
    p.save("cs_plates")


def cs_wall23():
    """스물셋의 벽: 맑은 얼음 속에 사람 스물셋이 두 줄로 섰다. 하나만 등을 돌렸다."""
    p, g = Piece(), random.Random(26)
    mass(p, (0, 1.6, -.3), (13.4, .9, 6.0), .2, mat=STONE, seed=17)
    for i in range(23):
        r = i // 12
        body(p, (-5.7 + (i % 12) * 1.03 + r * .5, .55 + r * .45, .3 + r * .45), g.uniform(1.45, 1.78), face=(math.pi if i == 16 else g.uniform(-.25, .25)), arm=i % 5 == 0)
    p.sheet(lambda u, v: Vector(((u - .5) * 13, .15 + .1 * math.sin(u * 17) * math.sin(v * 5), v * 5.4)), 24, 5, "cs_clear")
    for i in range(16):
        x = -6.3 + i * .84
        p.tube([(x, .2, 5.6), (x, .05, g.uniform(4.0, 4.8))], .2, ICE, n=5, taper=.1)
    for x in (-6.6, 6.6):
        mass(p, (x, .7, -.2), (.8, 1.6, 5.8), .3, mat=ICE, seed=18)
    p.save("cs_wall23", both=("cs_clear",))


def cs_well():
    """단지기의 우물: 돌 테 우물과 엎어진 물단지 셋. 두레박줄이 언 채 섰다."""
    p = Piece()
    rows = ((1.25, 0), (1.25, .8), (.95, .85), (.92, .2))
    p.sheet(lambda u, v: Vector((math.cos(u * TAU) * rows[round(v * 3)][0], math.sin(u * TAU) * rows[round(v * 3)][0], rows[round(v * 3)][1])), 20, 3, STONE), p.tube([(0, 0, .3), (0, 0, .34)], .95, DEEPICE, n=18)
    for s in (-1, 1):
        pole(p, (s * 1.3, 0, -.1), (s * 1.2, 0, 2.6), .08, seed=s + 4)
    pole(p, (-1.35, 0, 2.5), (1.35, 0, 2.5), .07, seed=7), p.tube([(0, 0, 2.5), (.05, 0, .5)], .035, FROST, n=5)
    for x, y, r in ((1.9, -.5, 1.5), (-1.9, -.3, 0), (2.3, .5, 0)):
        p.tube([(x, y, .3 if r else 0), (x + (.7 if r else 0), y, .3 if r else .75)], .3, "kp_pool", n=12, taper=.7)
    p.save("cs_well")


# ================================================================ 왕실 묘역
def tb_bay():
    """묘역 벽 한 칸 5m: 관 여섯이 든 벽감. 이름 줄마다 새긴 획이 다르다."""
    p, g = Piece(), random.Random(31)
    mass(p, (0, .8, -.3), (5.2, 1.0, 5.8), .16, mat=TOMB, seed=21)
    for z in (0, 1.75, 3.5):
        p.box((0, .05, z + .1), (5.0, .9, .22), TOMB, (0, 0, 0), .04)
        for s in (-1, 1):
            p.box((s * 1.2, .24, z + .92), (2.1, .3, 1.35), "den_dark", (0, 0, 0), 0), p.box((s * 1.2, .02, z + .52), (1.86, .56, .58), LID, (0, 0, 0), .05), p.box((s * 1.2, -.02, z + .86), (1.98, .66, .12), TOMB, (0, 0, g.uniform(-.03, .03)), .03)
            p.box((s * 1.2, -.27, z + .52), (g.uniform(.7, 1.3), .02, .07), GROOVE, (0, 0, 0), 0)
    for x in (-2.45, 0, 2.45):
        p.box((x, .02, 2.7), (.28, .8, 5.6), TOMB, (0, 0, 0), .05)
    p.save("tb_bay")


def tb_pillar():
    """묘역의 기둥: 여섯 모 돌기둥. 허리까지 이름이 새겨졌고 위로 갈수록 빈다."""
    p = Piece()
    mass(p, (0, 0, -.2), (2.0, 2.0, .7), .14, mat=TOMB), p.tube([(0, 0, .4), (0, 0, 6.4)], .78, TOMB, n=6)
    for k in range(6):
        a = TAU * k / 6 + TAU / 12
        c = Vector((math.cos(a), math.sin(a), 0)) * .69
        for r in range(9 - k % 3):
            p.box(c + Vector((0, 0, .8 + r * .24)), (.02, .46 - (r * k % 4) * .06, .05), GROOVE, (0, 0, a), 0)
    ring(p, (0, 0, 3.4), .84, .08, BRASS, 6, "z")
    p.save("tb_pillar")


def tb_coffin():
    """닫힌 관: 낮은 돌관. 뚜껑 가운데 이름 한 줄과 작은 홈 하나."""
    p = Piece()
    p.box((0, 0, .1), (2.5, 1.2, .2), TOMB, (0, 0, 0), .04), p.box((0, 0, .5), (2.2, .92, .64), LID, (0, 0, 0), .05), p.box((0, 0, .9), (2.36, 1.06, .2), TOMB, (0, 0, 0), .05)
    p.box((-.1, -.02, 1.005), (1.2, .1, .02), GROOVE, (0, 0, 0), 0), p.tube([(.86, 0, .98), (.86, 0, 1.01)], .11, "den_dark", n=8)
    p.save("tb_coffin")


def tb_open():
    """열린 관: 뚜껑이 옆으로 밀려 바닥에 걸쳤다. 속에는 갠 이불뿐이다."""
    p = Piece()
    p.box((0, 0, .1), (2.5, 1.2, .2), TOMB, (0, 0, 0), .04)
    for s in (-1, 1):
        p.box((0, s * .42, .5), (2.2, .1, .64), LID, (0, 0, 0), .03), p.box((s * 1.06, 0, .5), (.1, .92, .64), LID, (0, 0, 0), .03)
    p.box((0, 0, .26), (2.0, .76, .06), "den_dark", (0, 0, 0), 0), p.box((-.55, 0, .36), (.7, .6, .18), CLOTH, (0, 0, .06), .06)
    p.box((.2, -.98, .5), (2.36, 1.02, .18), TOMB, (.72, .04, .1), .05)
    p.save("tb_open")


def tb_door():
    """묘역의 돌문: 위로 끌어올리는 한 짝 돌문. 사슬 둘이 틀 위로 이어지고, 문에는 아직 눕지 못한 사람 수를 새기는 칸이 있다."""
    p = Piece()
    for s in (-1, 1):
        mass(p, (s * 4.4, .3, -.3), (2.2, 2.4, 8.2), .2, mat=TOMB, seed=s + 24), chain(p, (s * 1.6, -.2, 7.4), (s * 1.6, -.2, 5.2), .2, .06)
    mass(p, (0, .3, 6.6), (11.0, 2.2, 1.6), .22, mat=TOMB, seed=27), mass(p, (0, .5, 2.4), (6.6, .7, 3.4), .12, mat=LID, seed=28)
    for r in range(3):
        for k in range(4):
            p.box((-1.5 + k * 1.0, .1, 4.9 - r * .62), (.5, .04, .09), GROOVE, (0, 0, (r + k) % 2 * .0), 0)
    p.box((0, .5, 1.2), (6.4, .3, 2.4), "den_dark", (0, 0, 0), 0)
    p.save("tb_door")


def tb_seats():
    """왕들의 자리: 돌의자 여섯과 그 끝의 작은 나무 의자 하나. 방석이 하나 떨어져 있다."""
    p = Piece()
    for k in range(6):
        x = -3.6 + k * 1.3
        p.box((x, .2, .3), (.95, .8, .6), TOMB, (0, 0, 0), .05), p.box((x, .55, 1.2), (.95, .2, 1.9), TOMB, (0, 0, 0), .06), p.box((x, .43, 1.75), (.4, .03, .4), GROOVE if k != 3 else "den_dark", (0, 0, 0), 0)
        if k != 4:
            p.box((x, .12, .65), (.75, .6, .1), CLOTH, (0, 0, .05 * k), .04)
    p.box((4.2, .1, .4), (.5, .45, .07), WOOD, (0, 0, .2), .01), p.box((4.24, .32, .75), (.48, .06, .7), WOOD, (0, 0, .2), .01)
    for x, y in ((4.0, -.08), (4.4, 0), (4.02, .28), (4.42, .34)):
        p.tube([(x, y, 0), (x, y, .4)], .03, WOOD, n=5)
    p.box((1.8, -.7, .06), (.75, .6, .1), CLOTH, (0, 0, .7), .04)
    p.save("tb_seats")


def tb_oaths():
    """맹세문의 기록고: 눕혀 쌓은 쇠 장 서가. 한 칸이 비었고 한 장은 이름이 긁혔다."""
    p, g = Piece(), random.Random(33)
    mass(p, (0, .5, -.2), (5.0, .9, 4.6), .12, mat=TOMB, seed=29)
    for r in range(4):
        p.box((0, .0, .5 + r * 1.0), (4.8, .8, .12), TOMB, (0, 0, 0), .03)
        for k in range(9):
            if (r, k) != (2, 5):
                p.box((-2.1 + k * .52, -.05, .94 + r * 1.0 - g.uniform(0, .06)), (.07 + .05 * (k % 2), .62, .74), BRASS if (k + r) % 3 else IRON, (0, g.uniform(-.09, .09), 0), .01)
    p.save("tb_oaths")


def tb_child():
    """아이들 칸: 짧은 관 넷과 그 앞에 하나씩 놓인 것. 신발, 공, 나무 새, 빈 접시."""
    p = Piece()
    for k in range(4):
        x = -2.4 + k * 1.6
        p.box((x, .3, .3), (1.15, .7, .46), LID, (0, 0, 0), .05), p.box((x, .3, .58), (1.25, .8, .14), TOMB, (0, 0, 0), .04), p.box((x, .28, .655), (.5, .07, .015), GROOVE, (0, 0, 0), 0)
    for s in (0, .16):
        p.box((-2.5 + s, -.5, .06), (.1, .24, .1), WOOD, (0, 0, .1), .03)
    p.sheet(lambda u, v: Vector((-.8 + math.cos(u * TAU) * math.sin(v * math.pi) * .16, -.5 + math.sin(u * TAU) * math.sin(v * math.pi) * .16, .16 - math.cos(v * math.pi) * .16)), 12, 6, CLOTH)
    p.tube([(.65, -.5, .12), (.95, -.5, .16)], .08, WOOD, n=6, taper=.5), p.box((.78, -.5, .18), (.12, .34, .02), WOOD, (.1, 0, 0), 0), p.tube([(2.4, -.5, .02), (2.4, -.5, .06)], .13, BRASS, n=12, taper=1.3)
    p.save("tb_child")


def tb_patch():
    """메운 벽: 갈라진 틈을 돌로 채운 자리. 돌 사이로 자줏빛이 한 줄 샌다."""
    p, g = Piece(), random.Random(35)
    for s in (-1, 1):
        mass(p, (s * 2.3, .4, -.3), (2.2, 1.1, 5.4), .4, mat=TOMB, seed=s + 36)
    p.box((0, .7, 2.4), (2.8, .1, 4.8), "rift_seam", (0, 0, 0), 0)
    for r in range(9):
        for k in range(4):
            if (r, k) not in ((6, 2), (7, 1), (3, 3)):
                stone(p, (-1.15 + k * .74 + (r % 2) * .2, .3, .25 + r * .55), (.78, .6, .56), r * 5 + k, g.uniform(-8, 8), mat=LID)
    p.box((1.0, -.8, .16), (.5, .3, .32), TOMB, (0, 0, .4), .03), p.box((1.6, -.7, .1), (.7, .5, .2), IRON, (0, 0, .1), .02)
    p.save("tb_patch")


def tb_king():
    """바르곤의 관: 묘역에서 가장 낮고 장식 없는 관. 뚜껑이 열린 채이고 곁에 정과 망치, 등 하나."""
    p = Piece()
    p.box((0, 0, .06), (4.6, 3.0, .14), TOMB, (0, 0, 0), .04)
    for s in (-1, 1):
        p.box((0, s * .62, .42), (3.0, .16, .62), LID, (0, 0, 0), .04), p.box((s * 1.45, 0, .42), (.16, 1.3, .62), LID, (0, 0, 0), .04)
    p.box((0, 0, .18), (2.8, 1.1, .04), "den_dark", (0, 0, 0), 0), p.box((.1, 1.25, .62), (3.1, 1.3, .2), TOMB, (-.6, 0, .03), .05)
    p.tube([(-1.7, -.9, .2), (-1.2, -1.0, .2)], .04, IRON, n=5), p.tube([(-1.5, -1.25, .2), (-1.0, -1.2, .2)], .035, WOOD, n=5), p.box((-1.0, -1.2, .22), (.16, .3, .16), IRON, (0, 0, .1), .02)
    p.box((1.8, -1.0, .2), (.34, .34, .12), IRON, (0, 0, 0), .02), p.tube([(1.8, -1.0, .26), (1.8, -1.0, .62)], .12, LAMP, n=8), p.box((1.8, -1.0, .66), (.32, .32, .08), IRON, (0, 0, 0), .02)
    p.save("tb_king")


ALL = {k: v for k, v in list(globals().items()) if k[:3] in ("fy_", "cs_", "tb_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
