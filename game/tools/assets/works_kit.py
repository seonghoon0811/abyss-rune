"""가라앉은 룬 공방의 기계(12-23 성훈 님 「작업물 대다수가 너무 개판」 · 직접 보니 공방이 빈 홀에 돌무더기뿐이었다).
명판의 네 공정(분쇄, 정제, 각인, 조립)이 기계만 보고도 읽히게 짓는다. 사람 키의 두 배 넘게 크게(참고: 드워프 대장간 분석, 80.lv).

wk_crush    분쇄: 돌 굴대 둘이 맞물린 틀. 위에 원석 받이, 밑에 부순 돌
wk_refine   정제: 굴대에 매달려 기운 큰 도가니와 받는 홈. 속에 식지 않은 불씨
wk_engrave  각인: 휘어 내려온 큰 팔 끝의 바늘과, 그 밑에 눕힌 돌판에 반쯤 박힌 룬 덩이
wk_rig      조립: 문틀 같은 매달개에 사슬로 매단 파수병의 몸통과 팔. 조립하다 멈췄다
wk_line     공정을 잇는 홈: 굳은 빛이 식어 붙은 돌 홈통(이어 놓는다, 6m)
wk_rack     다 새긴 룬 돌판을 세워 둔 큰 시렁
wk_counter  접수대: 통돌 계산대와 쌓인 서류판, 번호 추

    python3 tools/assets/works_kit.py
"""
import math
import os
import random
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from army_kit import Piece  # noqa: E402
from mono_kit import R, T, block  # noqa: E402

STONE, RIB, IRON, PLATE, EMBER, CORE, DUST = "mono_stone", "alloy_worn", "lamp_iron", "alloy_plate", "ember_heart", "mono_core", "ruin_dirt"


def stone(p, m, size, seed, **kw):
    kw.setdefault("step", .34)
    block(p.bm, m, size, seed, mat=p._m(STONE), **kw)


def drum(p, a, b, r, mat, n=16, ribs=0, rib_mat=RIB, bump=0.0):
    """a에서 b까지 굴대. 테 ribs개, bump = 이빨 높이."""
    p.tube([a, b], r, mat, n)
    ax, ay, az = a
    bx, by, bz = b
    for i in range(ribs):
        t = (i + .5) / ribs
        c = (ax + (bx - ax) * t, ay + (by - ay) * t, az + (bz - az) * t)
        d = .07
        L = math.dist(a, b)
        u = ((bx - ax) / L, (by - ay) / L, (bz - az) / L)
        p.tube([tuple(c[k] - u[k] * d for k in range(3)), tuple(c[k] + u[k] * d for k in range(3))], r * 1.06, rib_mat, n)
    if bump:
        for i in range(7):
            for j in range(9):
                t = math.tau * j / 9 + i * .35
                x = ax + (bx - ax) * (i + .5) / 7
                p.box((x, ay + math.cos(t) * r, az + math.sin(t) * r), (.26, .2, .2), IRON, rot=(t, 0, 0), bevel=.03)


def chain(p, a, b, sag=0.0, r=.045):
    n = max(3, int(math.dist(a, b) / .24))
    for i in range(n):
        t = (i + .5) / n
        c = [a[k] + (b[k] - a[k]) * t for k in range(3)]
        c[2] -= math.sin(math.pi * t) * sag
        up = .15 if i % 2 else 0
        v = ((b[0] - a[0]) / n * .72, (b[1] - a[1]) / n * .72, (b[2] - a[2]) / n * .72)
        p.box(c, (max(abs(v[0]), .06 + up), max(abs(v[1]), .06 + (.15 - up)), max(abs(v[2]), .06)), IRON, bevel=.02)


def rune_lump(p, at, k, rot=(0, 0, 0), mat=CORE, hot=False):
    """돌에 박힌 두께 있는 룬 덩이(폭발 룬 3D 판의 재질 기준): 굵은 줄기와 벌린 가지, 속에만 불씨."""
    m = T(at) @ R(rot[2], "Z") @ R(rot[1], "Y") @ R(rot[0], "X")
    for x, y, a, ln, w in ((0, 0, 0, 1.5, .24), (.34, .38, -42, .8, .19), (-.34, .38, 42, .8, .19), (.28, -.42, 48, .56, .16)):
        q = m @ T((x * k, y * k, 0)) @ R(a, "Z")
        c = q.translation
        e = q.to_euler()
        p.box(c, (w * k, ln * k, .22 * k), mat, rot=(e.x, e.y, e.z), bevel=.05 * k)
        if hot:
            c2 = (q @ T((0, 0, .1 * k))).translation
            p.box(c2, (w * k * .3, ln * k * .62, .06 * k), EMBER, rot=(e.x, e.y, e.z), bevel=0)


def ribs_frame(p, x, half, h, r=.15):
    """휘어 올라 만나는 합금 갈비 한 짝(고대 양식: 곧은 기둥이 아니라 이어지는 곡선)."""
    pts = [(x, -half, 0), (x, -half * 1.04, h * .4), (x, -half * .86, h * .78), (x, -half * .4, h * .97), (x, 0, h), (x, half * .4, h * .97), (x, half * .86, h * .78), (x, half * 1.04, h * .4), (x, half, 0)]
    p.tube(pts, r, RIB, 8)
    for y in (-half, half):
        stone(p, T((x, y, .2)), (.42, .42, .34), int(x * 10 + y * 7) + 90, rough=.05, cuts=4)


def crush():
    p = Piece()
    r = random.Random(1)
    for s in (-1, 1):
        stone(p, T((s * 2.0, 0, 1.25)), (.42, 1.35, 1.35), 300 + s, rough=.08, cuts=6)
        p.tube([(s * 2.35, -.72, 1.5), (s * 2.62, -.72, 1.5)], .3, IRON, 10)
        p.tube([(s * 2.35, .72, 1.5), (s * 2.62, .72, 1.5)], .3, IRON, 10)
        p.box((s * 2.52, 0, 1.5), (.09, 1.9, .24), RIB)
    for y in (-.72, .72):
        drum(p, (-1.6, y, 1.5), (1.6, y, 1.5), .6, STONE, 14, 0, bump=1)
    for s in (-1, 1):                                                 # 원석 받이: 벌어진 합금 판 넷
        p.box((0, s * 1.15, 2.75), (3.7, .08, 1.35), PLATE, rot=(-s * .62, 0, 0))
        p.box((s * 1.95, 0, 2.8), (.08, 2.3, 1.2), PLATE, rot=(0, s * .4, 0))
    for i in range(9):
        a = .2 + r.random() * .2
        stone(p, T((r.uniform(-1.3, 1.3), r.uniform(-.5, .5), 2.55 + r.random() * .3)) @ R(r.uniform(0, 90), "Z"), (a * 1.2, a, a), 310 + i, step=.4, rough=.06, cuts=4)
    for i in range(12):
        a = .08 + r.random() * .14
        stone(p, T((r.uniform(-1.7, 1.7), r.uniform(-1.0, 1.9), a * .6)) @ R(r.uniform(0, 90), "Z"), (a * 1.3, a, a), 330 + i, step=.5, rough=.03, cuts=3)
    p.save("wk_crush", (PLATE,))


def refine():
    p = Piece()
    for s in (-1, 1):
        stone(p, T((s * 2.15, .1, 1.3)) @ R(-s * 3, "Y"), (.4, .62, 1.45), 350 + s, rough=.08, cuts=7)
        p.tube([(s * 1.4, 0, 2.35), (s * 2.7, 0, 2.35)], .2, IRON, 10)
    tilt = math.radians(-34)
    n = 20

    def pot(k):
        def f(u, v):                                                  # 기운 도가니: 두꺼운 돌 사발
            t = u * math.tau
            z = v * 1.9 - 1.1
            rr = (.55 + .85 * math.sin(min(1, v * 1.15) * math.pi / 2)) * k
            x, y = math.cos(t) * rr, math.sin(t) * rr
            y2 = y * math.cos(tilt) - z * math.sin(tilt)
            z2 = y * math.sin(tilt) + z * math.cos(tilt)
            return (x, y2 * 1.0, z2 + 2.35)
        return f
    p.sheet(pot(1.0), n, 7, IRON)
    p.sheet(pot(.88), n, 7, CORE)
    for v in (.45, .97):                                              # 테
        pts = [pot(1.03)(i / n, v) for i in range(n + 1)]
        p.tube(pts, .08, RIB, 6)
    f = pot(.8)
    c = [sum(f(i / n, .62)[k] for i in range(n)) / n for k in range(3)]
    p.tube([(c[0], c[1], c[2]), (c[0], c[1] - math.sin(-tilt) * .05, c[2] + .05)], .9, "fy_melt", 14)      # 식지 않은 속
    for s in (-1, 1):
        stone(p, T((s * .62, -2.1, .3)), (.2, 1.5, .34), 360 + s, rough=.04, cuts=3)
    p.box((0, -2.1, .2), (1.0, 3.0, .14), CORE)
    p.box((0, -2.0, .25), (.84, 2.7, .04), EMBER, bevel=0)
    r, y = random.Random(6), -3.4                                      # 굳어 가는 쇳물: 겹쳐 뜬 껍질, 불빛은 벌어진 틈에서만
    while y < -.7:
        d = r.uniform(.22, .5)
        x = -.44
        while x < .4:
            w = r.uniform(.24, .46)
            p.box((x + w / 2, y + d / 2 + r.uniform(-.04, .04), .3 + r.uniform(0, .03)), (w * .95, d * .93, .08), CORE, rot=(r.uniform(-.1, .1), r.uniform(-.1, .1), r.uniform(-.14, .14)), bevel=.02)
            x += w
        y += d
    p.tube([(0, 2.2, 0), (0, 2.0, 2.2), (0, 1.5, 3.9), (0, .4, 4.5)], .13, RIB, 7)
    chain(p, (0, .4, 4.45), (0, .55, 3.0))
    p.save("wk_refine", (IRON, CORE))


def engrave():
    p = Piece()
    stone(p, T((0, 0, .55)), (1.75, 1.35, .6), 370, rough=.09, cuts=9)
    stone(p, T((0, -.05, 1.3)) @ R(-9, "X"), (1.3, 1.0, .2), 371, step=.26, rough=.05, cuts=7)
    rune_lump(p, (0, -.05, 1.5), .92, rot=(-9, 0, 0), hot=True)
    p.tube([(0, 2.5, 0), (0, 2.65, 1.6), (0, 2.35, 3.1), (0, 1.4, 4.0), (0, .3, 3.95), (0, -.15, 3.5)], .24, RIB, 10, taper=.7)      # 큰 팔
    stone(p, T((0, 2.5, .4)), (.8, .7, .6), 372, rough=.08, cuts=6)
    for z, y in ((1.6, 2.65), (3.1, 2.35), (4.0, 1.4)):
        p.tube([(-.36, y, z), (.36, y, z)], .33, IRON, 10)
    p.tube([(0, -.15, 3.55), (0, -.2, 2.9)], .3, IRON, 8, taper=.6)
    p.tube([(0, -.2, 2.95), (0, -.22, 1.75)], .1, PLATE, 6, taper=.15)      # 바늘
    for s in (-1, 1):
        p.tube([(s * .1, 1.5, 3.95), (s * .75, .8, 3.0), (s * .95, .5, 1.6)], .055, IRON, 5)
    p.save("wk_engrave")


def rig():
    p = Piece()
    for x in (-2.3, 2.3):
        ribs_frame(p, x, 1.7, 5.0, .15)
    p.tube([(-2.9, 0, 4.98), (2.9, 0, 4.98)], .17, RIB, 8)
    stone(p, T((0, 0, 2.75)) @ R(6, "Y"), (.86, .56, .82), 380, step=.24, rough=.06, cuts=11, waist=lambda z: .74 + .3 * max(0, z + .4))      # 몸통
    p.box((0, -.5, 2.95), (.62, .22, .62), IRON, rot=(0, .1, 0), bevel=.08)
    p.box((0, -.62, 2.95), (.28, .08, .28), EMBER, rot=(0, .1, 0), bevel=0)
    for s in (-1, 1):
        p.tube([(s * .75, 0, 3.3), (s * 1.12, 0, 3.3)], .24, IRON, 9)
        chain(p, (s * .5, 0, 4.85), (s * .55, 0, 3.55))
    stone(p, T((1.45, 0, 2.55)) @ R(-7, "Y"), (.3, .3, .72), 382, step=.24, rough=.05, cuts=7)      # 끼운 팔
    stone(p, T((1.55, -.05, 1.5)) @ R(-4, "Y"), (.34, .36, .42), 383, step=.24, rough=.05, cuts=7)
    chain(p, (-1.75, .2, 4.85), (-1.75, .2, 2.5))                     # 아직 끼우지 않은 팔
    stone(p, T((-1.75, .2, 1.75)) @ R(4, "Y"), (.3, .3, .72), 384, step=.24, rough=.05, cuts=7)
    stone(p, T((0, .1, .3)), (1.4, 1.1, .32), 385, rough=.07, cuts=7)
    stone(p, T((-.75, -1.55, .36)) @ R(30, "Z") @ R(82, "X"), (.36, .36, .7), 386, step=.24, rough=.05, cuts=6)      # 바닥에 놓인 다리
    stone(p, T((.5, -1.75, .3)) @ R(-24, "Z"), (.34, .5, .3), 387, step=.24, rough=.05, cuts=6)
    p.save("wk_rig")


def line():
    p = Piece()
    for s in (-1, 1):
        for i in range(3):
            stone(p, T((-2 + i * 2.0, s * .62, .2)), (.97, .2, .26), 400 + i * 3 + s, step=.36, rough=.035, cuts=3)
    p.box((0, 0, .1), (6.0, 1.05, .12), CORE, bevel=0)
    r = random.Random(3)
    x = -2.9
    while x < 2.7:                                                    # 식어 굳은 빛: 터진 껍질, 틈에만 불씨
        w = r.uniform(.4, .8)
        p.box((x + w / 2, r.uniform(-.04, .04), .19), (w * .93, .92, .1), CORE, rot=(r.uniform(-.03, .03), r.uniform(-.05, .05), r.uniform(-.06, .06)), bevel=.03)
        if r.random() < .45:
            p.box((x + w, 0, .17), (.05, .8, .06), EMBER, bevel=0)
        x += w
    p.save("wk_line")


def rack():
    p = Piece()
    for x in (-2.6, 0, 2.6):
        p.tube([(x, .5, 0), (x, .62, 2.0), (x, .35, 3.3), (x, -.35, 3.6)], .12, RIB, 7)
        p.tube([(x, -.55, 0), (x, -.5, 1.2), (x, .1, 2.0)], .09, RIB, 6)
    r = random.Random(8)
    for z, d in ((.42, -.1), (1.92, .15)):
        p.box((0, d, z), (5.6, 1.0, .14), IRON)
        x = -2.4
        i = 0
        while x < 2.4:
            if r.random() < .82:
                lean = r.uniform(-9, 9)
                h = r.uniform(.5, .62)
                stone(p, T((x, d, z + h + .08)) @ R(lean, "Y") @ R(-10, "X"), (.3, .13, h), 420 + int(z * 10) + i, step=.3, rough=.03, cuts=4)
                if r.random() < .75:
                    rune_lump(p, (x, d - .22, z + h + .1), .46, rot=(80, lean, 0), mat=RIB)
            x += r.uniform(.72, .9)
            i += 1
    p.save("wk_rack")


def counter():
    p = Piece()
    stone(p, T((0, 0, .5)), (2.7, .5, .55), 440, rough=.06, cuts=8)
    stone(p, T((0, -.08, 1.12)), (2.95, .68, .13), 441, step=.3, rough=.03, cuts=5)
    r = random.Random(5)
    for x, k in ((-2.2, 7), (-1.5, 4), (.4, 9), (1.9, 5)):            # 쌓인 서류판
        for i in range(k):
            p.box((x + r.uniform(-.05, .05), r.uniform(-.1, .1), 1.28 + i * .075), (.5, .38, .06), PLATE if i % 3 else CORE, rot=(0, 0, r.uniform(-.2, .2)), bevel=.012)
    p.tube([(-.55, .2, 1.2), (-.55, .2, 2.7), (-.55, -.2, 2.95)], .06, RIB, 6)      # 번호 추
    chain(p, (-.55, -.2, 2.9), (-.55, -.2, 2.3), r=.03)
    p.box((-.55, -.2, 2.02), (.5, .09, .56), IRON, bevel=.03)
    p.box((-.55, -.26, 2.02), (.09, .05, .34), PLATE, bevel=0)
    for i in range(5):
        p.box((r.uniform(-2.6, 2.6), -r.uniform(.8, 1.7), .05), (.5, .38, .05), PLATE, rot=(0, 0, r.uniform(0, 3)), bevel=.012)
    p.save("wk_counter")


if __name__ == "__main__":
    crush(), refine(), engrave(), rig(), line(), rack(), counter()
