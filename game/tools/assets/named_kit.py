"""네임드가 지닌 물건(g1.3.210) — abbey_kit.makers()가 더한다. 수도원의 이름 있는 망자마다 하던 일의 물건을 몸에 지고 있다.

좌표: 원점 = 등뼈(spine_03, 땅에서 약 1.31m), 앞 = -y, 등 = +y, 위 = +z. 어깨 약 z 0.14, 정수리 약 z 0.5, 등 겉면 약 y 0.13.
멀리서 실루엣으로 읽혀야 하므로 몸보다 넓거나 높게, 덩어리는 둘셋으로."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

import abbey_kit as A

UP = Vector((0, 0, 1))
def V(*a): return Vector(a)
def _beam(bm, p, q, w, h, m): A.C._beam(bm, V(*p), V(*q), w, h, m)
def _at(bm, before, m): A._xf(bm, before, m)
def _rot(ax, d): return Matrix.Rotation(math.radians(d), 4, ax)
def _T(*p): return Matrix.Translation(p)


def _straps(bm, m=None):                      # 앞가슴을 가로지르는 끈 둘(짐이 떠 보이지 않게)
    m = A.WD if m is None else m
    for s in (-1, 1):
        pts = [(s * .15, .12, .13), (s * .15, .02, .2), (s * .14, -.12, .1), (s * .1, -.16, -.12), (s * .16, .02, -.3), (s * .12, .12, -.25)]
        for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .05, .02, m)


def nm_millstone(s):
    bm = bmesh.new(); b = set(bm.verts)
    A._tube(bm, [(-.09, .5), (-.07, .54), (.07, .54), (.09, .5)], A.ST, 20)
    A._hoop(bm, .1, .17, .08, .12, A.IR, 8); A._hoop(bm, .53, .57, -.03, .03, A.IR, 16)
    for k in range(10): d = V(math.cos(math.tau * k / 10), math.sin(math.tau * k / 10), 0); A.C._beam(bm, d * .2 + UP * .092, d * .47 + UP * .092, .025, .02, A.DK)
    _at(bm, b, _T(.05, .3, .02) @ _rot('Y', 8) @ _rot('X', -82)); _straps(bm)
    _beam(bm, (-.5, .2, .16), (.5, .2, .2), .07, .07, A.WD)
    return A._done('nm_millstone', bm)


def nm_pot(s):
    bm = bmesh.new(); b = set(bm.verts); rng = random.Random(s)
    A._tube(bm, [(-.36, .16), (-.28, .34), (-.05, .4), (.18, .36), (.24, .4), (.28, .4)], A.IR, 16, (0, 0), True, False)
    A._tube(bm, [(.19, .34), (.2, .02)], A.AS, 14)
    for a in (0, math.pi): _beam(bm, (math.cos(a) * .38, 0, .12), (math.cos(a) * .52, 0, .16), .05, .05, A.IR)
    for k in range(5): A.K2._rock(bm, rng, V(rng.uniform(-.2, .2), rng.uniform(-.2, .2), .22), V(.08, .07, .05), A.WA)
    _at(bm, b, _T(0, .44, .1) @ _rot('X', -14))
    _straps(bm)   # 국자는 손에(nm_h_ladle)
    return A._done('nm_pot', bm)


def nm_ledger(s):
    """돌 명부 셋을 부챗살로 진 서기: 셈 금이 금빛으로."""
    bm = bmesh.new(); rng = random.Random(s)
    for i, (x, a, h) in enumerate(((-.3, 24, .95), (.3, -24, .88), (0, 0, 1.15))):
        b = set(bm.verts); A._box(bm, (0, 0, h / 2), (.36, .06, h), A.BK if i == 2 else A.ST, 0, .02)
        for r in range(int(h / .13) - 1):
            for c in range(rng.randint(2, 5)): x0 = -.13 + c * .055; A.T._strip(bm, V(x0, .034, .1 + r * .13), V(x0, .034, .18 + r * .13), V(0, 1, 0), .016, A.GG if i == 2 else A.CI)
        _at(bm, b, _T(x * .5, .2 + .05 * (i == 2), -.32) @ _rot('Y', -a) @ _rot('X', -7))
    _straps(bm, A.GC); _beam(bm, (-.3, .19, 0), (.3, .19, 0), .05, .04, A.AL)
    return A._done('nm_ledger', bm)


def nm_climber(s):
    """담을 넘으려던 순례자: 등에 말뚝 다발과 밧줄 똬리."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(6):
        a = math.radians(-50 + 20 * k); l = rng.uniform(.75, 1.05); _beam(bm, (math.sin(a) * -.12, .18, -.28), (math.sin(a) * l, .24 + rng.uniform(-.04, .05), -.28 + math.cos(a) * l), .045, .045, A.WD)
        _beam(bm, (math.sin(a) * l, .24, -.28 + math.cos(a) * l), (math.sin(a) * (l + .16), .24, -.28 + math.cos(a) * (l + .16)), .03, .03, A.IR)
    for k in range(3):
        b = set(bm.verts); A._hoop(bm, .17, .215, -.02, .02, A.GC, 14); _at(bm, b, _T(.02 * k, .27 + .035 * k, -.12) @ _rot('X', 84 + 5 * k))
    _straps(bm, A.GC)
    return A._done('nm_climber', bm)


def nm_crowpole(s):
    """까마귀 먹이꾼의 깃 어깨 덧옷(먹이 장대는 g1.3.405부터 손에 쥔다 — nm_h_crowpole)."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):                                                                         # 깃 어깨 덧옷
        a = math.radians(-80 + 20 * k); _beam(bm, (math.sin(a) * .16, .1, .16), (math.sin(a) * .46, .22, .1 - .2 * math.cos(a) + rng.uniform(-.05, .05)), .1, .02, A.BK)
    _straps(bm)
    return A._done('nm_crowpole', bm)


def nm_gravestone(s):
    bm = bmesh.new()
    for x, a, h, m in ((-.2, 9, 1.05, A.ST), (.24, -13, .85, A.RS)):
        b = set(bm.verts); A._box(bm, (0, 0, h / 2), (.42, .13, h), m, 0, .04); A._eclipse(bm, _T(0, .07, h * .72) @ _rot('X', -90), .13)
        for r in range(3): A.T._strip(bm, V(-.13, .068, .16 + r * .09), V(.13 - .05 * r, .068, .16 + r * .09), V(0, 1, 0), .02, A.DK)
        _at(bm, b, _T(x, .22, -.42) @ _rot('Y', a) @ _rot('X', -6))
    for z in (-.18, .14): _beam(bm, (-.46, .3, z), (.48, .3, z + .03), .035, .02, A.IR)
    _straps(bm, A.IR)   # 삽은 손에(nm_h_shovel)
    return A._done('nm_gravestone', bm)


def nm_halo(s):
    """떨어진 고리등이 어깨에 걸린 채: 켜진 초 여덟."""
    bm = bmesh.new(); rng = random.Random(s); b = set(bm.verts)
    A._hoop(bm, .66, .78, -.04, .05, A.AL, 16)
    for k in range(4): d = V(math.cos(math.tau * (k + .5) / 4), math.sin(math.tau * (k + .5) / 4), 0); A.C._beam(bm, d * .2, d * .68, .06, .04, A.AL)
    for k in range(9):
        a = math.tau * k / 9; x, y = math.cos(a) * .72, math.sin(a) * .72; A._tube(bm, [(.05, .05), (.08, .07)], A.IR, 7, (x, y)); A._candle(bm, x, y, .08, rng.uniform(.1, .24), k % 4 != 3)
    _at(bm, b, _T(0, .03, .2) @ _rot('X', -9) @ _rot('Y', 7))
    p = V(.5, .5, .2)
    for k in range(8): q = p + V(rng.uniform(-.02, .03), .015, -.1); A.C._beam(bm, p, q, .03, .05 if k % 2 else .025, A.IR); p = q
    return A._done('nm_halo', bm)


def nm_wick(s):
    """심지 다발 여섯이 공작 꼬리처럼 펼쳐지고 끝마다 불씨."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):
        a = math.radians(-72 + 18 * k); l = 1.0 - .1 * abs(k - 4) / 2; p = V(math.sin(a) * .1, .18, -.1)
        for i in range(4):
            q = V(math.sin(a) * l * (i + 1) / 4, .18 + .1 * math.sin(i * .9), -.1 + math.cos(a) * l * (i + 1) / 4 - .02 * i * i); A.C._beam(bm, p, q, .06 - .008 * i, .06 - .008 * i, A.PA if k % 2 else A.WX); p = q
        A._tube(bm, [(p.z, .012), (p.z + .06, .035), (p.z + .15, .004)], A.FL, 6, (p.x, p.y))
    b = set(bm.verts); A._hoop(bm, .13, .2, -.03, .04, A.AL, 12); _at(bm, b, _T(0, .2, -.05) @ _rot('X', 90))
    for k in range(5): _beam(bm, (-.2 + .1 * k, .17, -.18), (-.24 + .12 * k, .24, -.75 - .06 * (k % 2)), .05, .03, A.PA)
    _straps(bm, A.GC)
    return A._done('nm_wick', bm)


def nm_watchlamp(s):
    """꺼지지 않은 파수 등불: 등 뒤 합금 늑골 끝에 걸린 큰 등."""
    bm = bmesh.new()
    pts = [(0, .16, -.3), (0, .32, .3), (0, .34, .85), (0, .16, 1.2), (0, -.12, 1.3)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .1, .08, A.AL)
    _beam(bm, (0, -.12, 1.3), (0, -.12, 1.16), .02, .02, A.IR); at = (0, -.12)
    A._tube(bm, [(1.1, .2), (1.16, .13)], A.AL, 8, at); A._tube(bm, [(.72, .18), (.78, .2)], A.AL, 8, at); A._tube(bm, [(.79, .08), (.94, .14), (1.08, .07)], A.EM, 8, at)
    for k in range(6): a = math.tau * k / 6; _beam(bm, (math.cos(a) * .17, -.12 + math.sin(a) * .17, .78), (math.cos(a) * .17, -.12 + math.sin(a) * .17, 1.1), .025, .025, A.AL)
    for z in (-.1, .16): _beam(bm, (-.3, .2, z), (.3, .2, z), .08, .05, A.AL)
    for x in (-.3, .3): _beam(bm, (x, .2, -.12), (x * 1.5, .12, .3), .08, .06, A.AL)
    _straps(bm, A.GC)
    return A._done('nm_watchlamp', bm)


def nm_yoke(s):
    """재 통을 양쪽에 멘 멜대."""
    bm = bmesh.new(); rng = random.Random(s); _beam(bm, (-.95, .1, .2), (.95, .1, .24), .08, .07, A.WD)
    for x, sc in ((-.86, 1.35), (.86, 1.2)):
        for d in (-.12, .12): _beam(bm, (x, .1, .2), (x + d, .1, -.2), .02, .02, A.GC)
        A._urn(bm, rng, x, .1, -.78, sc); A._heap(bm, rng, (x, .1), .17, .17, .1)
    A._tube(bm, [(-.3, .2), (.1, .24), (.3, .14), (.34, .17)], A.UR, 12, (0, .36)); _straps(bm, A.GC)
    return A._done('nm_yoke', bm)


def nm_ember(s):
    """갈라진 가슴에서 타는 불씨: 앞가슴 숯덩이와 등을 뚫고 나온 숯 가시."""
    bm = bmesh.new(); rng = random.Random(s)
    A._tube(bm, [(-.2, .02), (-.1, .13), (.02, .16), (.12, .1), (.18, .02)], A.EM, 8, (0, -.16))
    for k in range(8):
        a = math.tau * k / 8 + .2; d = V(math.cos(a), 0, math.sin(a)); A.K2._rock(bm, rng, d * .2 + V(0, -.17, -.02), V(.1, .09, .1), A.BK)
    for k in range(9):
        x = -.4 + .1 * k; h = .75 - 1.1 * abs(x) + rng.uniform(-.06, .1); lean = x * .7
        _beam(bm, (x * .7, .12, .02), (x + lean * .3, .26, .1 + h * .55), .13, .11, A.BK); _beam(bm, (x + lean * .3, .26, .1 + h * .55), (x + lean * .7, .36, .12 + h), .07, .06, A.BK)
        if k % 2 == 0: _beam(bm, (x * .8, .22, .06), (x + lean * .3, .325, .1 + h * .5), .035, .03, A.EM)
    for x in (-.42, .42): A.K2._rock(bm, rng, V(x, 0, .17), V(.19, .17, .13), A.BK); A.K2._rock(bm, rng, V(x, 0, .25), V(.07, .07, .05), A.EM)
    return A._done('nm_ember', bm)


def nm_quarry(s):
    """반쯤 새긴 돌이 어깨와 등에 자란 석공: 끝나지 않은 룬 하나가 금빛."""
    bm = bmesh.new(); rng = random.Random(s); b = set(bm.verts)
    A._box(bm, (0, 0, .5), (.82, .24, 1.05), A.RS, 0, .06); A._box(bm, (.1, .02, 1.05), (.5, .2, .3), A.RS, .1, .05)
    for r0, r1, z0 in ((.2, .25, 0),): A._hoop(bm, r0, r1, 0, .02, A.GG, 14); _hs = [v for v in bm.verts if v not in b and abs(v.co.z) <= .03 and v.co.xy.length <= .27 and v.co.xy.length >= .15]
    for v in _hs: v.co = V(v.co.x, .125 + v.co.z, .62 + v.co.y)
    A.T._strip(bm, V(0, .13, .3), V(0, .13, .78), V(0, 1, 0), .045, A.GG); A.T._strip(bm, V(-.22, .13, .3), V(-.05, .13, .4), V(0, 1, 0), .035, A.DK)
    _at(bm, b, _T(0, .3, -.45) @ _rot('X', -10) @ _rot('Y', 5))
    for x, k in ((-.46, 1.15), (.46, .95)):
        for i in range(3): A.K2._rock(bm, rng, V(x + rng.uniform(-.06, .06), rng.uniform(-.05, .08), .1 + .1 * i), V(.24 * k, .2 * k, .13 * k), A.RS)
    _straps(bm, A.IR)
    return A._done('nm_quarry', bm)


def nm_urns26(s):
    """이름 스물여섯을 새긴 작은 단지들이 등에 산처럼: 앞섶까지 줄줄이."""
    bm = bmesh.new(); rng = random.Random(s); n = 0
    for z in (-.34, -.02, .3, .62): _beam(bm, (-.52 + .1 * max(z, 0), .26, z), (.52 - .1 * max(z, 0), .26, z), .05, .3, A.WD)
    for x in (-.5, .5): _beam(bm, (x, .26, -.36), (x * .82, .26, .95), .06, .06, A.WD)
    for z, c in ((-.33, 7), (-.0, 7), (.32, 6), (.64, 4)):
        for k in range(c): A._urn(bm, rng, (k - (c - 1) / 2) * .145, .26 + (.05 if k % 2 else -.05), z, .52); n += 1
    for k in range(2): A._urn(bm, rng, -.2 + .4 * k, -.18, -.36, .42); n += 1
    assert n == 26, n
    _straps(bm)
    return A._done('nm_urns26', bm)


def nm_glass(s):
    """등에 박힌 등불 유리 조각들(굶주린 순례자 엘다): 손이 안 닿는 자리라 아무도 빼 주지 못했다. 빛 도는 큰 조각 셋 + 잔 조각."""
    bm = bmesh.new(); rng = random.Random(s)
    big = ((-.16, .02, -34, 1.1, .3), (.1, .1, 12, 1.35, .34), (.3, -.1, 48, .92, .26), (-.3, -.2, -66, .72, .2), (.02, -.26, -8, .6, .2))
    for i, (x, z, a, h, w) in enumerate(big + tuple((rng.uniform(-.28, .28), rng.uniform(-.34, .14), rng.uniform(-80, 80), rng.uniform(.26, .42), .1) for _ in range(6))):
        b = set(bm.verts); t = .035 if i < 5 else .02; o = rng.uniform(-.25, .25) * w
        A.K2._loft(bm, [[V(-w * .3, -t, -.08), V(w * .3, -t, -.08), V(w * .3, t, -.08), V(-w * .3, t, -.08)], [V(-w * .5, -t, h * .4), V(w * .5, -t, h * .3), V(w * .5, t, h * .3), V(-w * .5, t, h * .4)], [V(o - .01, -t * .4, h), V(o + .02, -t * .4, h * .96), V(o + .02, t * .4, h * .96), V(o - .01, t * .4, h)]], A.LC if i in (0, 1, 2) else A.CI)
        if i < 5: _beam(bm, (-w * .5, 0, h * .36), (o, 0, h), .03, .09, A.AL)   # 창틀이 딸려 온 가장자리
        _at(bm, b, _T(x, .13, z) @ _rot('Y', a) @ _rot('X', -52 + rng.uniform(-8, 8)))
    return A._done('nm_glass', bm)


def nm_debts(s):
    """빚 받는 네드: 외상 막대(눈금 새긴 나무쪽) 다발을 부채처럼 지고, 허리께에 쇠돈 꾸러미."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):
        a = math.radians(-64 + 16 * k); l = rng.uniform(.8, 1.1); d = V(math.sin(a), 0, math.cos(a)); c = V(0, .2 + .02 * (k % 2), -.3)
        A.C._beam(bm, c + d * .2, c + d * l, .1, .035, A.WD if k % 3 else A.PA)
        for n in range(rng.randint(3, 7)): q = c + d * (l - .08 - n * .07); A.T._strip(bm, q - d.cross(V(0, 1, 0)) * .04 + V(0, .024, 0), q + d.cross(V(0, 1, 0)) * .04 + V(0, .024, 0), V(0, 1, 0), .018, A.DK)
    b = set(bm.verts); A._hoop(bm, .3, .34, -.03, .03, A.IR, 8); _at(bm, b, _T(0, .24, -.16) @ _rot('X', 88))
    for x in (-.3, .34):                                                                     # 돈 꾸러미: 가운데 뚫린 쇠돈을 줄에 꿴 것
        for n in range(11): b = set(bm.verts); A._tube(bm, [(-.012, .072), (.012, .072)], A.AL if n % 4 else A.GG, 8); _at(bm, b, _T(x + math.sin(n * .5) * .03, .24, -.2 - n * .036) @ _rot('X', rng.uniform(-14, 14)))
    _straps(bm)
    return A._done('nm_debts', bm)


def nm_candles(s):
    """촛농 사제: 어깨에서 머리 뒤까지 층층이 켠 초, 굳은 촛농이 등을 타고 흘러내린다."""
    bm = bmesh.new(); rng = random.Random(s)
    for r, z, n, y in ((.52, .06, 9, .16), (.4, .3, 7, .24), (.24, .54, 5, .3)):
        for k in range(n):
            a = math.radians(-78 + 156 * k / (n - 1)); x = math.sin(a) * r; zz = z + math.cos(a) * .1
            A._tube(bm, [(zz - .1, .05), (zz - .03, .1), (zz, .1)], A.WX, 8, (x, y)); A._candle(bm, x, y, zz, rng.uniform(.14, .34), k != n // 2 - 1)
        for k in range(n - 1):
            a0, a1 = (math.radians(-78 + 156 * q / (n - 1)) for q in (k, k + 1)); _beam(bm, (math.sin(a0) * r, y, z + math.cos(a0) * .1 - .05), (math.sin(a1) * r, y, z + math.cos(a1) * .1 - .05), .06, .06, A.IR)
    for k in range(13):                                                                        # 흘러내려 굳은 촛농 줄기
        x = -.42 + k * .07 + rng.uniform(-.02, .02); l = rng.uniform(.3, .85); A._tube(bm, [(.1 - l, .012), (.1 - l * .85, .04), (.02, .035), (.12, .055)], A.WX, 6, (x, .19 + rng.uniform(-.02, .04)))
    return A._done('nm_candles', bm)


# --- 던지고 굴리고 솟는 것(g1.3.212): 기술이 실제로 날리는 물건. 원점 = 물건 한가운데(솟는 비석은 땅), 원판은 눕힌 채(축 = 위)
def nm_t_mill(s):
    bm = bmesh.new()
    A._tube(bm, [(-.09, .5), (-.07, .54), (.07, .54), (.09, .5)], A.ST, 20)
    A._hoop(bm, .1, .17, -.12, .12, A.IR, 8); A._hoop(bm, .53, .57, -.03, .03, A.IR, 16)
    for k in range(10):
        d = V(math.cos(math.tau * k / 10), math.sin(math.tau * k / 10), 0)
        for z in (-.092, .092): A.C._beam(bm, d * .2 + UP * z, d * .47 + UP * z, .025, .02, A.DK)
    return A._done('nm_t_mill', bm)


def nm_t_ring(s):
    bm = bmesh.new(); rng = random.Random(s)
    A._hoop(bm, .66, .78, -.04, .05, A.AL, 16)
    for k in range(4): d = V(math.cos(math.tau * (k + .5) / 4), math.sin(math.tau * (k + .5) / 4), 0); A.C._beam(bm, d * .2, d * .68, .06, .04, A.AL)
    for k in range(9): a = math.tau * k / 9; x, y = math.cos(a) * .72, math.sin(a) * .72; A._tube(bm, [(.05, .05), (.08, .07)], A.IR, 7, (x, y)); A._candle(bm, x, y, .08, rng.uniform(.1, .24), k % 4 != 3)
    return A._done('nm_t_ring', bm)


def nm_t_stone(s):
    bm = bmesh.new(); A._box(bm, (0, 0, .45), (.46, .15, 1.1), A.ST, 0, .05); A._eclipse(bm, _T(0, .08, .72) @ _rot('X', -90), .13)
    for r in range(3): A.T._strip(bm, V(-.13, .078, .2 + r * .09), V(.13 - .05 * r, .078, .2 + r * .09), V(0, 1, 0), .02, A.DK)
    return A._done('nm_t_stone', bm)


def nm_t_urn(s):
    bm = bmesh.new(); A._urn(bm, random.Random(s), 0, 0, -.2, 1.5)
    return A._done('nm_t_urn', bm)


def nm_t_block(s):
    """다 깎지 못한 룬 벽돌: 한쪽만 다듬어진 돌."""
    bm = bmesh.new(); rng = random.Random(s); A._box(bm, (0, 0, 0), (.62, .5, .5), A.ST, 0, .05)
    for k in range(5): A.K2._rock(bm, rng, V(rng.uniform(-.25, .25), rng.uniform(-.2, .2), rng.uniform(-.25, -.1)), V(.22, .2, .16), A.RS)
    return A._done('nm_t_block', bm)


# ---------------------------------------------------------------- 손에 쥔 것(g1.3.405, 성훈 님 12-23 「무기를 정말 들고 있는걸로 가야」)
# 원점 = 오른손이 쥐는 자리, 자루 = +z, 머리가 보는 쪽 = -y(게임에서 +Y·+Z). 몸가짐의 tr·th가 이 틀을 돌린다.

def nm_h_crowpole(s):
    """까마귀 먹이 장대: 굽은 장대 끝 고리에 매단 천 조각과 뼈."""
    bm = bmesh.new(); rng = random.Random(s)
    pts = [(0, .02, -.92), (0, 0, 0), (0, .03, .62), (0, -.08, .98), (0, -.32, 1.1)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .045, .045, A.WD)
    for z in (-.09, .09): A._tube(bm, [(z - .02, .034), (z + .02, .034)], A.GC, 8)
    b = set(bm.verts); A._hoop(bm, .18, .22, -.02, .02, A.IR, 12); _at(bm, b, _T(0, -.36, .9) @ _rot('Y', 90))
    for k in range(6): A._box(bm, (0, -.2 - k * .064, .7 - .04 * (k % 2)), (.012, .05, rng.uniform(.22, .4)), A.GC if k % 2 else A.PA, 0)
    return A._done('nm_h_crowpole', bm)


def nm_h_ladle(s):
    """솥 젓던 긴 국자."""
    bm = bmesh.new()
    _beam(bm, (0, 0, -.4), (0, 0, .82), .042, .042, A.WD)
    for z in (-.36, .74): A._tube(bm, [(z - .03, .032), (z + .03, .032)], A.IR, 8)
    b = set(bm.verts); A._tube(bm, [(-.09, .05), (-.04, .15), (.07, .18)], A.IR, 12, (0, 0), True, False); _at(bm, b, _T(0, -.1, .9) @ _rot('X', 62))
    return A._done('nm_h_ladle', bm)


def nm_h_shovel(s):
    """묘 파는 삽: 넓은 쇠 날."""
    bm = bmesh.new()
    _beam(bm, (0, 0, -.62), (0, 0, .7), .05, .05, A.WD); _beam(bm, (-.1, 0, -.63), (.1, 0, -.63), .045, .045, A.WD)
    A._tube(bm, [(.6, .04), (.76, .05)], A.IR, 8)
    A._box(bm, (0, -.02, .92), (.3, .035, .36), A.IR, 0, .012); _beam(bm, (0, -.03, 1.08), (0, -.05, 1.24), .2, .03, A.IR); _beam(bm, (0, -.05, .76), (0, -.05, 1.06), .04, .03, A.IR)
    return A._done('nm_h_shovel', bm)


def nm_h_lamppole(s):
    """등불지기의 장대: 머리 위에서 앞으로 굽고, 끝 고리(0, -.36, .98)에 등불(nm_h_lamp)이 매달린다."""
    bm = bmesh.new()
    pts = [(0, .02, -.95), (0, 0, 0), (0, .03, .72), (0, -.08, 1.04), (0, -.36, 1.04)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .045, .045, A.WD)
    for z in (-.86, -.1, .1, .5): A._tube(bm, [(z - .025, .034), (z + .025, .034)], A.AL, 8)
    b = set(bm.verts); A._hoop(bm, .03, .045, -.01, .01, A.AL, 8); _at(bm, b, _T(0, -.36, 1.0) @ _rot('Y', 90))
    return A._done('nm_h_lamppole', bm)


def nm_h_lamp(s):
    """장대 끝 등불: 원점 = 매달린 점, 아래로 늘어진다. 합금 틀 안에 식은 푸른 불."""
    bm = bmesh.new()
    for k in range(3): _beam(bm, (0, 0, -.04 * k), (0, 0, -.04 * k - .035), .024 if k % 2 else .01, .01 if k % 2 else .024, A.IR)
    A._tube(bm, [(-.2, .13), (-.12, .03)], A.AL, 8); A._tube(bm, [(-.52, .11), (-.48, .13)], A.AL, 8)
    for k in range(4): a = math.tau * (k + .5) / 4; _beam(bm, (math.cos(a) * .11, math.sin(a) * .11, -.48), (math.cos(a) * .11, math.sin(a) * .11, -.2), .018, .018, A.AL)
    A._tube(bm, [(-.46, .05), (-.34, .085), (-.22, .03)], A.LC, 6)
    return A._done('nm_h_lamp', bm)


MAKERS = [nm_millstone, nm_pot, nm_ledger, nm_climber, nm_crowpole, nm_gravestone, nm_halo, nm_wick, nm_watchlamp, nm_yoke, nm_ember, nm_quarry, nm_urns26, nm_t_mill, nm_t_ring, nm_t_stone, nm_t_urn, nm_t_block, nm_glass, nm_debts, nm_candles, nm_h_crowpole, nm_h_ladle, nm_h_shovel, nm_h_lamppole, nm_h_lamp]
def makers() -> dict: return {f.__name__: (lambda f=f, i=i: f(900 + i)) for i, f in enumerate(MAKERS)}
