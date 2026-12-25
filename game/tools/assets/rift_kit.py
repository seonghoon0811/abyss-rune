"""작은 심연 두 곳의 제 물건(12-23 성훈 님 「에셋 몇 개 가지고 와서 복붙」 · 세어 보니 결정 두 가지를 370번까지 되풀이했다).

속삭이는 균열(rift_01) — 땅이 찢기고 말려 귀와 목구멍 꼴이 된 곳
  rf_fin_a·b     찢겨 솟은 얇은 바위 켜. 같은 쪽으로 휘어 눕는다
  rf_ear         소리가 말려 들어간 바위: 켜가 귓바퀴처럼 감긴다
  rf_throat      바닥에서 벌어진 목구멍. 안쪽 켜 사이에 식은 자줏빛
  rf_hung        땅에서 뜯겨 허공에 멈춘 옛 바닥 판과 층계
  rf_twist_wall  비틀려 말린 옛 석벽: 반듯한 돌 켜가 위로 갈수록 돈다
  rf_well        이름 없는 우물: 통돌 테와 안으로 꺼진 켜
  rf_survey      조사대의 말뚝 줄: 매듭 진 줄, 쇠말뚝, 돌에 감은 천
결정 균열(rift_02) — 소리를 담는 결정이 한쪽으로 자란 곳
  rc_blades      칼날 결정 부채
  rc_columns     육각 돌기둥 무리, 끝마다 결정이 물렸다
  rc_geode       갈라진 알돌: 두꺼운 돌 껍질 속에 결정 이
  rc_bell        위로 매달린 방울 결정을 문 휜 바위
  rc_crust       바닥을 덮은 얕은 결정 딱지(밟고 지나간다)
  rc_scale       비늘처럼 겹친 결정 둥지 턱
  rc_eaten       결정에 먹힌 수레와 갱목
  rc_shell       포식자가 벗고 간 허물: 갈비처럼 휜 결정 켜

    python3 tools/assets/rift_kit.py
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from army_kit import Piece  # noqa: E402
from mono_kit import T, block  # noqa: E402

ROCK, BLOCK, VIO, TEAL, WOOD, IRON, CLOTH = "rift_rock", "mono_stone", "crystal_violet", "crystal_teal", "ruin_wood", "lamp_iron", "levy_cloth"


def R(deg, ax="Z"):
    return Matrix.Rotation(math.radians(deg), 4, ax)


def slab(p, at, ln, h, th, lean, yaw, seed, bend=.5, mat=ROCK, jag=.5, nu=18, nv=12):
    """찢긴 바위 켜 한 장: 길이 ln, 높이 h, 두께 th. 위로 갈수록 lean 쪽으로 휘고 윗가장자리는 뜯겨 있다."""
    m = T(at) @ R(yaw, "Z")
    s = Vector((seed * 3.7, seed * 1.9, seed * .7))
    top = [h * (1 - abs(2 * i / nu - 1) ** 2.4 * .72) * (1 - jag * abs(noise.noise(Vector((i * .55, seed, 0))))) for i in range(nu + 1)]
    k = p._m(mat)
    side = []
    for sg in (1, -1):
        g = []
        for i in range(nu + 1):
            row = []
            for j in range(nv + 1):
                t = j / nv
                z = -.25 + (top[i] + .25) * t
                x = (i / nu - .5) * ln * (1 - t * .16)
                y = lean * (max(z, 0) / h) ** 1.7 * h * bend + sg * th * .5 * (1 - t * .82) * (1 - abs(2 * i / nu - 1) ** 3 * .75)
                q = Vector((x, y, z))
                lay = (math.floor(z * 3.4 + noise.noise(q * .9 + s) * 1.6) % 3 - 1) * th * .13                     # 켜마다 나고 든다
                q.y += sg * (lay + noise.noise(q * 2.3 + s) * th * .3)
                q.x += noise.noise(q * 1.7 + s * 2) * .12
                row.append(p.bm.verts.new(m @ q))
            g.append(row)
        side.append(g)
    f_, b_ = side

    def quad(a, b, c, d):
        f = p.bm.faces.new((a, b, c, d))
        f.material_index = k
    for i in range(nu):
        for j in range(nv):
            quad(f_[i][j], f_[i + 1][j], f_[i + 1][j + 1], f_[i][j + 1])
            quad(b_[i][j], b_[i][j + 1], b_[i + 1][j + 1], b_[i + 1][j])
        quad(f_[i][nv], f_[i + 1][nv], b_[i + 1][nv], b_[i][nv])
        quad(f_[i][0], b_[i][0], b_[i + 1][0], f_[i + 1][0])
    for i in (0, nu):
        for j in range(nv):
            quad(f_[i][j], f_[i][j + 1], b_[i][j + 1], b_[i][j])


def shard(p, at, ln, r, tilt, yaw, mat=TEAL, n=6, flat=1.0, seed=0):
    """결정 하나: 모난 몸통, 비스듬한 끝."""
    rng = random.Random(seed + int(ln * 100))
    m = T(at) @ R(yaw, "Z") @ R(tilt, "X")
    k = p._m(mat)
    w = [rng.uniform(.8, 1.18) for _ in range(n)]
    tip = Vector((r * rng.uniform(-.3, .3), r * flat * rng.uniform(-.3, .3), ln))
    rings = []
    for z, q in ((-.18, .82), (ln * .12, 1.0), (ln * rng.uniform(.6, .72), .86)):
        rings.append([p.bm.verts.new(m @ Vector((math.cos(math.tau * i / n) * r * q * w[i], math.sin(math.tau * i / n) * r * q * w[i] * flat, z + (w[i] - 1) * ln * .28 * (z > ln * .3)))) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            p.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])).material_index = k
    t = p.bm.verts.new(m @ tip)
    for i in range(n):
        p.bm.faces.new((rings[-1][i], rings[-1][(i + 1) % n], t)).material_index = k
    p.bm.faces.new(rings[0][::-1]).material_index = k


def rock(p, m, size, seed, mat=ROCK, **kw):
    kw.setdefault("step", .3)
    block(p.bm, m, size, seed, mat=p._m(mat), **kw)


def fin_a():
    p = Piece()
    slab(p, (0, 0, 0), 4.4, 3.7, .46, 1.2, 6, 11, .6)
    slab(p, (-.7, .95, 0), 3.4, 2.6, .38, 1.3, -4, 12, .65)
    slab(p, (.9, -.85, 0), 2.7, 1.5, .34, 1.2, 14, 13, .6)
    rock(p, T((-1.9, -.9, .1)) @ R(30), (.5, .36, .28), 14)
    p.save("rf_fin_a")


def fin_b():
    p = Piece()
    for i, (x, y, l, h, a) in enumerate(((-1.4, .2, 1.8, 2.9, 24), (0, 0, 2.1, 4.3, 0), (1.35, .3, 1.7, 2.3, -22), (.5, -.9, 1.5, 1.2, -8))):
        slab(p, (x, y, 0), l, h, .54, .8, a, 21 + i, .5, jag=.8, nu=8)
    p.save("rf_fin_b")


def ear():
    """귓바퀴: 켜 셋이 한 점을 감고 돈다. 가운데가 비어 어둡다."""
    p = Piece()
    k = p._m(ROCK)
    for li, (r0, h, a0, a1, th) in enumerate(((2.0, 2.9, -30, 235, .5), (1.32, 2.2, -5, 262, .4), (.72, 1.45, 30, 300, .34))):
        n, nv = 22, 7
        rows = []
        for i in range(n + 1):
            t = i / n
            a = math.radians(a0 + (a1 - a0) * t)
            top = h * math.sin(math.pi * (.12 + .8 * t)) ** .8 + .1
            sec = []
            for j in range(nv + 1):
                z = -.2 + (top + .2) * j / nv
                q = Vector((math.cos(a), math.sin(a), z * .9 + li * 9))
                r = r0 * (1 - .13 * t) + math.sin(j / nv * 2.6) * .3 + noise.noise(q * 2.1) * .2
                sec.append((r + th * .5 * (1 - j / nv * .6), z))
            for j in range(nv, -1, -1):
                r, z = sec[j]
                sec.append((r - th * (1 - j / nv * .6), z))
            rows.append([p.bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)) for r, z in sec])
        L = len(rows[0])
        for i in range(n):
            for j in range(L):
                p.bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % L], rows[i][(j + 1) % L])).material_index = k
        p.bm.faces.new(rows[0]).material_index = k
        p.bm.faces.new(rows[-1][::-1]).material_index = k
    rock(p, T((0, 0, -.1)), (.62, .56, .3), 31)
    shard(p, (.05, 0, .1), .8, .13, 12, 40, VIO, seed=3)
    p.save("rf_ear")


def throat():
    p = Piece()
    for ring, (r, h, n, ln) in enumerate(((1.75, 1.15, 9, 1.35), (1.1, .62, 7, 1.0))):
        for i in range(n):
            a = math.tau * (i + ring * .5) / n
            if ring == 0 and i == 7:
                continue                                                # 앞이 트여 속이 보인다
            slab(p, (math.cos(a) * r, math.sin(a) * r, 0), ln, h * (1.25 if math.sin(a) > .2 else .7), .34, -.8 if ring else 1, math.degrees(a) - 90, 40 + ring * 10 + i, .5, nu=6, nv=6)
    for i in range(6):
        a = math.tau * i / 6 + .3
        shard(p, (math.cos(a) * .5, math.sin(a) * .5, -.05), .32 + .1 * (i % 3), .1, 26, math.degrees(a) + 90, VIO, seed=i)
    p.tube([(0, 0, -.02), (0, 0, .035)], 1.0, "void_black", 18)
    p.save("rf_throat")


def hung():
    p = Piece()
    rng = random.Random(5)
    for i in range(5):                                                  # 뜯겨 나가며 멈춘 층계: 디딤돌마다 조금씩 돌아 떠 있다
        rock(p, T((-1.6 + i * .82, .1 * i, .3 + i * .62)) @ R(i * 7 - 10) @ R(rng.uniform(-7, 7), "Y"), (.33, .9, .15), 50 + i, BLOCK, step=.26, rough=.07)
        slab(p, (-1.6 + i * .82, .1 * i, .05 + i * .4), .5, .3, .3, 0, i * 30, 60 + i, 0, nu=4, nv=3)
    rock(p, T((2.5, .6, 3.3)) @ R(24) @ R(12, "X"), (.95, .8, .2), 57, BLOCK, step=.3, rough=.08)
    rock(p, T((2.3, .8, 2.6)) @ R(60), (.4, .34, .3), 58)
    rock(p, T((1.6, .9, 1.2)) @ R(10), (.24, .2, .2), 59)
    slab(p, (.2, .5, 0), 3.8, 1.0, .7, .5, 6, 66, .3)
    p.save("rf_hung")


def twist_wall():
    """옛 석벽: 여덟 켜의 돌이 위로 갈수록 돌아가며 어긋난다."""
    p = Piece()
    rng = random.Random(9)
    for j in range(8):
        for i in range(4 if j % 2 == 0 else 3):
            if j >= 6 and i == 0 or j == 7 and i == 1:
                continue
            x = (i - (1.5 if j % 2 == 0 else 1.0)) * .98
            m = T((math.sin(j * .5) * .16 * j, 0, .2 + j * .43)) @ R(j * 8.5) @ T((x, 0, 0)) @ R(rng.uniform(-3, 3))
            rock(p, m, (.47, .34, .205), 70 + j * 5 + i, BLOCK, step=.3, rough=.05, cuts=3)
    slab(p, (-1.9, .3, 0), 1.8, 2.1, .42, .9, 50, 90, .6, nu=7)
    rock(p, T((1.9, -.8, .15)) @ R(20), (.47, .34, .2), 91, BLOCK, step=.3, rough=.05, cuts=3)
    rock(p, T((1.2, -1.3, .12)) @ R(65) @ R(14, "Y"), (.47, .34, .2), 92, BLOCK, step=.3, rough=.05, cuts=3)
    p.save("rf_twist_wall")


def well():
    p = Piece()
    for i in range(10):
        a = math.tau * i / 10
        if i == 8:
            continue
        rock(p, T((math.cos(a) * 1.4, math.sin(a) * 1.4, .32)) @ R(math.degrees(a) + 90) @ R((i * 37) % 9 - 4, "Y"), (.42, .27, .36 + .05 * (i % 3)), 100 + i, BLOCK, step=.28, rough=.06, cuts=3)
    p.tube([(0, 0, .02), (0, 0, .1)], 1.22, "void_black", 20)
    for i in range(3):                                                  # 테를 뚫고 올라온 켜
        slab(p, (-1.5 + i * .5, 1.75 + .1 * i, 0), 1.3, 1.5 + i * .5, .34, -.9, 14 - i * 12, 111 + i, .55, nu=7)
    for s in (-1, 1):                                                   # 두레박 줄을 걸던 합금 갈비
        p.tube([(s * 1.5, 0, 0), (s * 1.45, 0, 1.3), (s * .95, 0, 2.2), (s * .25, 0, 2.5)], .085, "alloy_worn", 8, .7)
    p.tube([(.3, 0, 2.5), (.26, .02, 1.5), (.2, 0, .5)], .028, CLOTH, 5)
    p.save("rf_well")


def survey():
    p = Piece()
    pts = [(-2.0, .2), (-.6, -.25), (.9, .15), (2.1, -.2)]
    tops = []
    for i, (x, y) in enumerate(pts):
        dx, h = .16 * (i % 2 * 2 - 1), 1.25 - .28 * (i == 2)
        p.tube([(x, y, -.1), (x + dx, y, h)], .05, IRON, 7, .7)
        p.box((x + dx * .95, y, h * .93), (.16, .16, .06), IRON, bevel=.015)
        tops.append((x + dx * .9, y, h * .88))
        rock(p, T((x, y, .04)) @ R(i * 50), (.26, .22, .16), 120 + i, step=.2, rough=.05)
    for a, b in zip(tops, tops[1:]):
        p.tube([tuple(a[k] + (b[k] - a[k]) * t - (.3 * math.sin(math.pi * t) if k == 2 else 0) for k in range(3)) for t in (i / 8 for i in range(9))], .026, CLOTH, 5)
        c = [(a[k] + b[k]) / 2 for k in range(3)]
        p.sheet(lambda u, v, c=c: (c[0] - .14 + u * .28, c[1] + math.sin(v * 5 + u * 2) * .04, c[2] - .28 - v * .5 * (1 - .25 * u)), 3, 5, CLOTH)
    p.save("rf_survey", both=(CLOTH,))


# ------------------------------------------------ 결정 균열
def blades():
    p = Piece()
    for i in range(9):
        t = i / 8 - .5
        shard(p, (t * 2.3, abs(t) * .5, 0), 3.5 * (1 - abs(t) * 1.15) + .5, .34 - abs(t) * .24, -22 - 6 * (i % 2), -t * 62, flat=.34, n=5, seed=i)
    for i in range(5):
        rock(p, T((-1.2 + i * .6, .1 + .2 * (i % 2), .05)) @ R(i * 40), (.46, .4, .3), 130 + i)
    p.save("rc_blades")


def columns():
    p = Piece()
    k = p._m(ROCK)
    for q in range(-2, 3):
        for r in range(-2, 3):
            if abs(q + r) > 2 or (q, r) in ((2, -2), (-2, 0), (2, 0)):
                continue
            x, y = .62 * (q + r / 2) * 1.03, .62 * .87 * r * 1.03
            rnd = noise.cell(Vector((q * 3.3, r * 5.1, 2)))
            h = max(.35, 2.9 - math.hypot(x + .3, y - .35) * 1.35 + rnd * .9)
            tilt = Vector((x * .04, -.05 + y * .04))
            lo, hi = [], []
            for i in range(6):
                a = math.tau * (i + .5) / 6
                c = Vector((math.cos(a) * .345, math.sin(a) * .345, 0))
                lo.append(p.bm.verts.new((x + c.x, y + c.y, -.2)))
                hi.append(p.bm.verts.new((x + c.x * .96 + tilt.x * h, y + c.y * .96 + tilt.y * h, h + c.x * (rnd - .5) * .5)))
            for i in range(6):
                p.bm.faces.new((lo[i], lo[(i + 1) % 6], hi[(i + 1) % 6], hi[i])).material_index = k
            p.bm.faces.new(hi).material_index = k
            if rnd > .5:
                for i in range(3):
                    shard(p, (x + tilt.x * h + (i - 1) * .11, y + tilt.y * h, h - .04), .34 + .3 * (i == 1), .085, 16 * (i - 1), i * 60, seed=i + q * 5)
    rock(p, T((1.5, -1.1, .1)) @ R(20), (.36, .3, .34), 141)
    p.save("rc_columns")


def geode():
    p = Piece()
    rng = random.Random(15)
    k = p._m(ROCK)
    for s, tilt, x in ((1, 34, -1.0), (-1, 58, 1.25)):                    # 갈라진 알돌 반쪽 둘
        m = T((x, .1 * s, .62)) @ R(s * -16) @ R(tilt * s * -1, "Y") @ R(14, "X")
        nu, nv = 20, 7
        g = []
        for j in range(nv * 2 + 1):
            out = j <= nv
            t = (j if out else nv * 2 - j) / nv                          # 0 = 밑, 1 = 갈라진 가장자리
            a = t * math.pi * .5
            row = []
            for i in range(nu):
                b = math.tau * i / nu
                rr = (1.18 if out else .84) * (1 + .09 * noise.noise(Vector((math.cos(b) * 1.6, math.sin(b) * 1.6, t * 2 + s))) + (.06 * math.sin(b * 5 + s) if t > .9 else 0))
                row.append(p.bm.verts.new(m @ Vector((math.cos(b) * math.sin(a) * rr, math.sin(b) * math.sin(a) * rr, -math.cos(a) * rr))))
            g.append(row)
        for j in range(nv * 2):
            for i in range(nu):
                p.bm.faces.new((g[j][i], g[j][(i + 1) % nu], g[j + 1][(i + 1) % nu], g[j + 1][i])).material_index = k
        for i in range(26):                                             # 속에 돋은 결정 이
            b, a = rng.uniform(0, math.tau), rng.uniform(.25, 1.35)
            q = Vector((math.cos(b) * math.sin(a), math.sin(b) * math.sin(a), -math.cos(a))) * .82
            d = (m.to_3x3() @ -q).normalized()
            w = m @ q
            ln = rng.uniform(.22, .5)
            r = rng.uniform(.05, .1)
            u = d.orthogonal().normalized()
            v = d.cross(u)
            kk = p._m(TEAL)
            base = [p.bm.verts.new(w + (u * math.cos(c) + v * math.sin(c)) * r) for c in (math.tau * n / 5 for n in range(5))]
            tip = p.bm.verts.new(w + d * ln)
            for n in range(5):
                p.bm.faces.new((base[n], base[(n + 1) % 5], tip)).material_index = kk
            p.bm.faces.new(base[::-1]).material_index = kk
    rock(p, T((.1, -1.3, .08)) @ R(40), (.34, .26, .2), 151)
    p.save("rc_geode")


def bell():
    p = Piece()
    pts = [(-1.5, 0, -.2), (-1.55, 0, 1.0), (-1.3, 0, 2.2), (-.6, 0, 3.1), (.35, 0, 3.4), (1.1, 0, 3.15)]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        c = [(a[k] + b[k]) / 2 for k in range(3)]
        d = Vector(b) - Vector(a)
        rock(p, T(c) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4(), (.52 - i * .07, .46 - i * .06, d.length * .62), 160 + i, step=.28)
    for i, (x, ln, r) in enumerate(((.95, 1.25, .2), (.45, .85, .15), (.0, .6, .12), (-.4, .4, .09))):
        shard(p, (x, .05 * (i % 2), 3.15 - abs(x - .5) * .1), ln, r, 180, i * 30, seed=i)
    rock(p, T((-1.0, -.6, .1)) @ R(30), (.6, .46, .32), 168)
    for i in range(4):
        shard(p, (.5 + .22 * i, -.1 + .2 * (i % 2), 0), .22 + .1 * (i % 3), .07, 14 * (i - 1.5), i * 50, seed=i + 9)
    p.save("rc_bell")


def crust():
    p = Piece()
    rng = random.Random(17)
    for i in range(44):
        a, r = rng.uniform(0, math.tau), 1.9 * math.sqrt(rng.random())
        h = (.34 - r * .12) * rng.uniform(.6, 1.2) + .05
        shard(p, (math.cos(a) * r, math.sin(a) * r * .75, -.03), h, h * .42, rng.uniform(-30, 30), rng.uniform(0, 360), n=5, seed=i)
    p.save("rc_crust")


def scale():
    p = Piece()
    for ring, (r, n, ln) in enumerate(((2.0, 15, 1.35), (1.62, 12, 1.0), (1.3, 9, .7))):
        for i in range(n):
            a = math.radians(-20 + 220 * i / (n - 1))                   # 앞이 트인 둥지 턱
            shard(p, (math.cos(a) * r, math.sin(a) * r, 0), ln * (1 + .22 * math.sin(i * 2.3)), .36, 34 - ring * 8, math.degrees(a) + 90, flat=.26, n=6, seed=ring * 20 + i, mat=TEAL if (i + ring) % 3 else ROCK)
    for i in range(9):
        a = math.radians(-10 + 25 * i)
        rock(p, T((math.cos(a) * 1.85, math.sin(a) * 1.85, .06)) @ R(math.degrees(a)), (.3, .42, .24), 180 + i, step=.26)
    for i, (x, y) in enumerate(((.1, .1), (-.45, .35), (.5, .4))):
        rock(p, T((x, y, .22)) @ R(i * 60), (.24, .22, .32), 190 + i, BLOCK, step=.14, rough=.02, cuts=0, waist=lambda t: math.sqrt(max(.04, 1 - t * t * .92)))
    p.save("rc_scale")


def eaten():
    p = Piece()
    for x in (-1.5, 1.5):                                               # 갱목 틀: 한쪽 다리가 꺾였다
        p.box((x, .4, 1.25), (.26, .26, 2.6), WOOD, rot=(0, .05 * x, 0), bevel=.03)
    p.box((.05, .4, 2.62), (3.7, .3, .28), WOOD, rot=(0, .05, 0), bevel=.03)
    for s in (-1, 1):                                                   # 기운 광차
        p.box((.1, -.5 + s * .5, .74), (1.5, .08, .66), IRON, rot=(.12 * s + .2, .16, 0), bevel=.02)
    for s in (-1, 1):
        p.box((.1 + s * .76, -.5, .74 - .1 * s), (.08, 1.0, .62), IRON, rot=(.2, .16, 0), bevel=.02)
    p.box((.1, -.52, .46), (1.5, 1.0, .08), IRON, rot=(.2, .16, 0), bevel=.02)
    for s in (-1, 1):
        for t in (-.5, .5):
            p.tube([(.1 + t, -.5 + s * .52, .24), (.1 + t, -.5 + s * .62, .24)], .24, IRON, 12)
    rng = random.Random(8)
    for i in range(24):
        t = i / 23
        shard(p, (-1.9 + t * 3.1 + rng.uniform(-.15, .15), .25 + rng.uniform(-.75, .3), -.05 if i % 3 else .5), (1.75 * (1 - t) ** 1.2 + .3) * rng.uniform(.7, 1.1), .08 + .12 * (1 - t), rng.uniform(-10, 26), -60 + rng.uniform(-30, 30), seed=i)
    for i in range(7):
        shard(p, (-1.45 + .1 * (i % 2), .32, .5 + i * .3), .42, .07, 62, i * 71, seed=i + 40)
    p.save("rc_eaten")


def crack():
    """땅의 균열(길이 7m, x 방향). 아래층으로 내려가는 틈과 작은 심연 바닥에 쓴다(world_kit의 옛 판을 대신한다).
    바닥 면이 땅속을 가리므로 구덩이를 파는 대신 둘레 암반이 밀려 올라와 바깥으로 넘어간 모양으로 만들고,
    틈 안은 거의 검다. 빛나는 판을 깔지 않는다(분홍 종이로 읽힌다). 빛은 틈의 결정과 _rift_flames가 맡는다. 틈의 휜 줄은 map_view._rift_flames와 같은 식이라 바꾸면 함께 고칠 것."""
    p, g = Piece(), random.Random(107)

    def mid(t):
        return -3.5 + 7 * t, math.sin(t * 5.1 + 1.0) * .35, (max(0.0, math.sin(t * math.pi)) ** .7) * .75 + .08

    def strip(t0, t1, k, z, mat, n, jag):                             # 틈을 따라가는 들쭉날쭉한 바닥 띠
        rows = []
        for i in range(n + 1):
            x, y, w = mid(t0 + (t1 - t0) * i / n)
            e = 0.0 if i in (0, n) else 1.0
            rows.append((Vector((x, y - w * k * e * g.uniform(1 - jag, 1 + jag), z)), Vector((x, y + w * k * e * g.uniform(1 - jag, 1 + jag), z))))
        p.sheet(lambda u, v: rows[round(u * n)][0].lerp(rows[round(u * n)][1], v), n, 1, mat)
    strip(.02, .98, 1.15, .03, "rift_void", 24, .12)
    for side in (-1, 1):
        t = .0
        while t < 1:
            x, y, w = mid(t)
            big = math.sin(t * math.pi)
            ln, h = g.uniform(.45, .95), g.uniform(.22, .42) + big * g.uniform(.1, .5)
            rock(p, T((x + g.uniform(-.08, .08), y + side * (w + .22 + h * .25), h * .32)) @ R(g.uniform(-22, 22)) @ R(-side * g.uniform(14, 38), "X"),
                 (ln * .62, .2 + h * .28, h * .8), g.randrange(9999), rough=.2, cuts=8, step=.2)
            t += ln / 7 * .82
        for i in range(15):                                           # 바깥으로 흩어진 잔돌
            x, y, w = mid(g.uniform(.05, .95))
            r = g.uniform(.07, .2)
            rock(p, T((x, y + side * (w + g.uniform(.6, 1.25)), r * .4)) @ R(g.uniform(0, 180)), (r, r * .8, r * .7), g.randrange(9999), rough=.25, step=.12)
    for t, side, ln in ((.2, 1, .5), (.27, -1, .9), (.36, 1, .7), (.5, -1, .55), (.62, 1, 1.05), (.67, 1, .6), (.78, -1, .75)):
        x, y, w = mid(t)
        shard(p, (x, y + side * w * .85, .0), ln, .1 + ln * .05, g.uniform(18, 40), 90 * side + g.uniform(-30, 30), "crystal_violet", seed=int(t * 100))
    p.save("rift_crack", both=("rift_void",))


def shell():
    """벗고 간 허물: 등을 따라 갈라져 벌어진 껍질. 갈비는 가늘고 끝이 부러졌고, 등에는 켜가 뒤로 겹쳐 눕고, 결정은 갈라진 등골에만 돋았다.
    (12-26: 넓은 갈비를 결정과 돌로 번갈아 칠했더니 줄무늬 공으로 보여 다시 지음.)"""
    p, rng = Piece(), random.Random(12)
    n = 11
    line = []
    for i in range(n):
        t = i / (n - 1)
        line.append((-2.05 + 4.2 * t, .22 + 1.55 * math.sin(math.pi * (.12 + .8 * t)) ** 1.2, .1 * math.sin(t * 5)))      # 등골: 앞이 높고 꼬리로 낮아진다
    for s in (-1, 1):                                                   # 갈라진 등골 두 가닥
        p.tube([(x + s * (.13 + .1 * math.sin(math.pi * i / (n - 1))), y, h) for i, (y, h, x) in enumerate(line)], .085, ROCK, n=6, taper=.6)
        for i, (y, h, x) in enumerate(line):
            w = h * rng.uniform(.82, .95) + .12
            stop = rng.choice((1, 1, 1, .72, .5))                       # 어떤 갈비는 중간에서 부러졌다
            pts = []
            for j in range(7):
                q = math.radians(82 - 80 * j / 6 * stop)
                pts.append((x + s * (.12 + w * math.cos(q)), y - .22 * j / 6 + rng.uniform(-.03, .03), max(.02, h * math.sin(q))))
            p.tube(pts, .06, ROCK, n=5, taper=.35)
            for j in range(3):                                          # 등 켜: 뒤로 겹쳐 눕고 옆으로 갈수록 작다
                if rng.random() < .1:
                    continue
                q = math.radians(74 - 25 * j - rng.uniform(0, 6))
                c = Vector((x + s * (.12 + w * math.cos(q)), y - .12, h * math.sin(q) + .02))
                out = Vector((s * math.cos(q) * h, 0, math.sin(q) * w)).normalized()
                side = Vector((s * math.sin(q), 0, -math.cos(q)))
                ln, wd = rng.uniform(.62, .84) * (1 - .1 * j), .42 * (1 - .12 * j) * (.5 + .5 * min(1, h))
                k = p._m(ROCK)
                rim = [(-.62, -.1), (-.8, .4), (-.36, .92), (.1, 1.08), (.5, .84), (.8, .34), (.6, -.1)]
                top, low = [], []
                for u, v in rim:
                    e = c + side * u * wd + Vector((0, 1, 0)) * v * ln + out * (.03 + .15 * v)
                    top.append(p.bm.verts.new(e + out * .03)), low.append(p.bm.verts.new(e - out * .03))
                hi = p.bm.verts.new(c + Vector((0, ln * .4, 0)) + out * .16)
                for a in range(7):
                    b = (a + 1) % 7
                    p.bm.faces.new((top[a], top[b], hi) if s < 0 else (top[b], top[a], hi)).material_index = k
                    p.bm.faces.new((low[a], low[b], top[b], top[a]) if s < 0 else (low[b], low[a], top[a], top[b])).material_index = k
                p.bm.faces.new(low[::-1] if s < 0 else low).material_index = k
    for i, (y, h, x) in enumerate(line[1:-1]):
        shard(p, (x + rng.uniform(-.08, .08), y, h - .12), rng.uniform(.26, .55), .075, rng.uniform(12, 34), rng.uniform(-30, 30), flat=.7, seed=i, mat=TEAL)
    for i in range(12):                                                 # 떨어진 켜 조각
        q = rng.uniform(0, math.tau)
        rock(p, T((math.cos(q) * rng.uniform(1.2, 1.9), math.sin(q) * 1.9, .04)) @ R(rng.uniform(0, 180)), (rng.uniform(.12, .28), .12, .04), 220 + i, step=.3, cuts=4)
    p.save("rc_shell")


if __name__ == "__main__":
    for f in (fin_a, fin_b, ear, throat, hung, twist_wall, well, survey, blades, columns, geode, bell, crust, scale, eaten, shell, crack):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
