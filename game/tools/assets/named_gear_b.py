"""떠도는 사람 아홉의 머리(nm_c_*)·든 것(nm_h_*)·등에 진 것(nm_*, g1.3.556) — named_kit.makers()가 더한다.

들판과 지하 여섯 곳에 같은 「굶주린 순례자 엘다」가 서 있던 자리를 저마다 다른 사람으로 채운다. 좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_gear import _brim, _put, _shaft
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _straps, _T, _tube


def _ring(bm, at, r, w, mat, tilt=90, turn=0, n=16): _put(bm, _T(*at) @ _rot('Z', turn) @ _rot('X', tilt), lambda: _hoop(bm, r - w, r + w, -w, w, mat, n))
def _spin(n, off=0.0): return [(math.sin(math.tau * (k + off) / n), -math.cos(math.tau * (k + off) / n), math.degrees(math.tau * (k + off) / n)) for k in range(n)]


# ------------------------------------------------------------------ 석축을 지키는 것: 허가증을 청하던 문의 기계

def nm_c_lintel(s):
    """얼굴 앞에 창구가 뚫린 돌 문설주를 쓰고, 위에는 꺼진 표시등."""
    bm = bmesh.new()
    for q in (-1, 1): A._box(bm, (q * .19, -.03, .02), (.10, .30, .42), A.ST, 0, .014); A._box(bm, (q * .19, -.19, -.1), (.05, .02, .12), A.IR, 0)
    A._box(bm, (0, -.03, .28), (.60, .34, .14), A.ST, 0, .018); A._box(bm, (0, -.20, .10), (.26, .02, .05), A.IR, 0); A._box(bm, (0, -.20, -.10), (.26, .02, .05), A.IR, 0)
    _tube(bm, [(.35, .09), (.38, .10), (.46, .085), (.50, .03)], A.GG, 12, (0, -.03))
    return _scrap('nm_c_lintel', bm)


def nm_h_boom(s):
    """길을 막던 차단봉: 끝에 쇠판, 밑동에 돌추."""
    bm = bmesh.new(); A._box(bm, (0, 0, .42), (.07, .09, 1.5), A.WD, 0, .01)
    for z in (.1, .42, .74, 1.02): A._box(bm, (0, 0, z), (.082, .102, .09), A.GG, 0)
    A._box(bm, (0, 0, 1.24), (.30, .05, .22), A.IR, 0, .012); A._box(bm, (0, 0, -.42), (.24, .22, .22), A.ST, 0, .02); _hoop(bm, .05, .075, -.27, -.22, A.IR, 12)
    return _scrap('nm_h_boom', bm)


def nm_permits(s):
    """등에 진 통행 패 걸이: 내주지 못한 패가 줄줄이."""
    bm = bmesh.new(); rng = random.Random(s)
    for x in (-.36, .36): _beam(bm, (x, .24, -.5), (x, .26, .62), .06, .06, A.IR)
    for z in (.58, .16, -.26):
        _beam(bm, (-.42, .26, z), (.42, .26, z), .05, .05, A.IR)
        for k in range(6): x = -.31 + .124 * k; _beam(bm, (x, .28, z - .02), (x, .29, z - .1), .012, .012, A.IR); _put(bm, _T(x, .30, z - .2) @ _rot('Y', rng.uniform(-9, 9)), lambda: A._box(bm, (0, 0, 0), (.096, .022, .2), A.PA if rng.random() < .6 else A.WD, 0))
    _straps(bm)
    return _scrap('nm_permits', bm)


# ------------------------------------------------------------------ 외상꾼 하드: 모래를 뿌리고 외상 꼬챙이로 찌른다

def nm_c_goggle(s):
    """모래막이: 겹겹이 감은 천과 둥근 눈막이 둘, 뒤로 날리는 끝자락."""
    bm = bmesh.new()
    for z, r in ((-.12, .15), (-.05, .165), (.09, .165), (.16, .14)): _hoop(bm, r - .03, r, z - .035, z + .035, A.CL, 16)
    _tube(bm, [(.16, .13), (.21, .09), (.23, .02)], A.CL, 14)
    for q in (-1, 1): _put(bm, _T(q * .068, -.15, .02) @ _rot('X', 90), lambda: (_tube(bm, [(0, .062), (.05, .068), (.07, .05)], A.IR, 14), _tube(bm, [(.066, .046), (.076, .044)], A.GG, 14)))
    for q, l in ((-.06, .5), (.07, .38)): _beam(bm, (q, .13, -.05), (q * 2.2, .13 + l * .7, -.05 - l * .5), .11, .014, A.CL)
    return _scrap('nm_c_goggle', bm)


def nm_h_billspike(s):
    """외상 쪽지를 꿰던 긴 쇠꼬챙이."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(-.22, .03), (.02, .032), (.05, .07), (.07, .07), (.08, .02), (1.18, .014), (1.3, .001)], A.IR, 8)
    for k in range(9): z = .16 + .075 * k; _put(bm, _T(rng.uniform(-.02, .02), rng.uniform(-.02, .02), z) @ _rot('Z', rng.uniform(0, 180)) @ _rot('X', rng.uniform(-24, 24)), lambda: A._box(bm, (0, 0, 0), (.21, .15, .006), A.PA, 0))
    return _scrap('nm_h_billspike', bm)


def nm_sandsack(s):
    """허리 뒤 모래 자루 둘과 터진 자리."""
    bm = bmesh.new()
    for q, z, r in ((-1, -.34, 14), (1, -.22, -10)): _put(bm, _T(q * .24, .28, z) @ _rot('Y', r), lambda: (_tube(bm, [(-.24, .08), (-.2, .17), (0, .2), (.16, .15), (.22, .06), (.28, .09)], A.CL, 14), _hoop(bm, .06, .08, .205, .235, A.WD, 12)))
    _beam(bm, (-.24, .2, -.1), (.1, .12, .2), .05, .02, A.CL); _straps(bm)
    return _scrap('nm_sandsack', bm)


# ------------------------------------------------------------------ 관 끄는 자: 임자 없는 관을 지고 관 뚜껑을 휘두른다

def nm_c_shroud(s):
    """얼굴에 못 박은 관 널과 뒤로 넘긴 염포."""
    bm = bmesh.new()
    for x, w, h in ((-.10, .095, .40), (.0, .095, .48), (.10, .095, .36)): A._box(bm, (x, -.175, .02), (w, .026, h), A.WD, 0, .006)
    for z in (-.1, .16): A._box(bm, (0, -.195, z), (.33, .018, .045), A.IR, 0)
    _tube(bm, [(-.02, .155), (.10, .15), (.19, .10), (.22, .02)], A.CL, 16)
    for q in (-1, 0, 1): _beam(bm, (q * .08, .12, .08), (q * .14, .25, -.34), .10, .016, A.CL)
    return _scrap('nm_c_shroud', bm)


def nm_h_lid(s):
    """관 뚜껑에 쇠 손잡이를 박은 것."""
    bm = bmesh.new(); _shaft(bm, -.34, .5, A.IR, .024)
    for z0, z1, w0, w1 in ((.24, .62, .26, .42), (.62, 1.34, .42, .28)): A.K2._loft(bm, [[V(-w0 / 2, -.035, z0), V(w0 / 2, -.035, z0), V(w0 / 2, .035, z0), V(-w0 / 2, .035, z0)], [V(-w1 / 2, -.035, z1), V(w1 / 2, -.035, z1), V(w1 / 2, .035, z1), V(-w1 / 2, .035, z1)]], A.WD, True, True)
    for z, w in ((.40, .36), (.98, .38)): A._box(bm, (0, 0, z), (w, .09, .06), A.IR, 0)
    A._box(bm, (0, -.05, .70), (.09, .02, .26), A.GG, 0)
    return _scrap('nm_h_lid', bm)


def nm_coffin(s):
    """쇠줄로 동여맨 관을 세로로 졌다. 뚜껑이 없어 빈 속이 보인다."""
    bm = bmesh.new(); ring = [(-.18, -.72), (.18, -.72), (.30, .30), (.18, .72), (-.18, .72), (-.30, .30)]
    for y0, y1, k in ((.20, .24, 1.0),): A.K2._loft(bm, [[V(x * k, y0, z) for x, z in ring], [V(x * k, y1, z) for x, z in ring]], A.WD, True, True)
    for (x0, z0), (x1, z1) in zip(ring, ring[1:] + ring[:1]): _beam(bm, (x0, .36, z0), (x1, .36, z1), .035, .28, A.WD)
    for z, w in ((-.4, .27), (.12, .32), (.5, .28)): _beam(bm, (-w, .5, z), (w, .5, z), .05, .025, A.IR)
    _straps(bm, A.IR)
    return _scrap('nm_coffin', bm)


# ------------------------------------------------------------------ 탑의 서기 이온: 사람만 한 펜과 두루마리 통

def nm_c_quills(s):
    """머리 둘레에 부채처럼 꽂은 깃펜과 먹물 가린 눈."""
    bm = bmesh.new(); _hoop(bm, .13, .155, .03, .10, A.GG, 18); _tube(bm, [(.09, .135), (.17, .10), (.20, .02)], A.CL, 14); A._box(bm, (0, -.15, .0), (.24, .02, .06), A.IR, 0)
    for k in range(9):
        a = math.radians(-80 + 20 * k); d = V(math.sin(a), .35, math.cos(a)).normalized(); p = V(math.sin(a) * .13, .06, .08); q = p + d * (.42 if k % 2 else .52)
        A.C._beam(bm, p, q, .012, .012, A.WD); A.C._beam(bm, p + d * .14, q, .062, .008, A.PA)
    return _scrap('nm_c_quills', bm)


def nm_h_pen(s):
    """탑 벽에 이름을 새기던 큰 철필."""
    bm = bmesh.new(); _tube(bm, [(-.7, .012), (-.6, .028), (.5, .034), (.62, .05), (.66, .05)], A.WD, 10); _hoop(bm, .034, .056, .44, .5, A.GG, 12)
    A.K2._loft(bm, [[V(x * w, y * d, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, d in ((.66, .055, .04), (.82, .085, .03), (1.0, .05, .018), (1.16, .004, .004))], A.IR, True, True); _beam(bm, (0, -.032, .8), (0, -.012, 1.1), .012, .014, A.DK)
    _beam(bm, (0, 0, -.62), (.0, .16, -.98), .10, .01, A.PA)
    return _scrap('nm_h_pen', bm)


def nm_scrolls(s):
    """어깨 위로 솟은 두루마리 통 여섯과 풀려 끌리는 명부."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(6): x = -.30 + .12 * k; h = rng.uniform(.5, .86); _put(bm, _T(x, .26 + .05 * (k % 2), -.25) @ _rot('Y', -14 + 5.6 * k), lambda: (_tube(bm, [(0, .062), (h, .062)], A.PA, 10), _tube(bm, [(h, .03), (h + .07, .03)], A.WD, 8), _hoop(bm, .06, .072, h * .4, h * .4 + .05, A.GG, 12)))
    _beam(bm, (-.38, .28, -.12), (.38, .28, -.12), .10, .16, A.IR)
    for k, (y, z) in enumerate(((.38, -.3), (.46, -.62), (.40, -.92))): _beam(bm, (.12 + .02 * k, y, z + .17), (.14 + .02 * k, (.46, .40, .52)[k], z - .16), .24, .01, A.PA)
    _straps(bm)
    return _scrap('nm_scrolls', bm)


# ------------------------------------------------------------------ 재를 뒤집어쓴 순례자 하르: 거대 화로의 재를 긁는다

def nm_c_ashbowl(s):
    """엎어 쓴 재 그릇과 그 위에 쌓인 재."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(.02, .24), (.05, .25), (.14, .21), (.22, .10), (.24, .08)], RU, 18); _hoop(bm, .225, .27, .0, .04, A.IR, 20)
    for _ in range(9): a = rng.uniform(0, math.tau); r = rng.uniform(0, .13); A.K2._rock(bm, rng, V(math.sin(a) * r, math.cos(a) * r, .23), V(.07, .07, .05), A.RS)
    for x, y, d in _spin(7, .5): _beam(bm, (x * .23, y * .23, .02), (x * .25, y * .25, -.16 - .05 * (d % 3 < 1)), .09, .012, A.CL)
    return _scrap('nm_c_ashbowl', bm)


def nm_h_ashrake(s):
    """화로에서 재를 긁어내던 긴 고무래."""
    bm = bmesh.new(); _shaft(bm, -.7, 1.2, A.IR, .02); A._box(bm, (0, -.03, 1.22), (.52, .03, .20), A.IR, 0, .01)
    for q in (-1, 1): _beam(bm, (0, 0, 1.0), (q * .2, -.02, 1.16), .03, .025, A.IR)
    for k in range(5): _beam(bm, (-.2 + .1 * k, -.03, 1.30), (-.2 + .1 * k, -.09, 1.38), .035, .02, RU)
    return _scrap('nm_h_ashrake', bm)


def nm_ashurn(s):
    """재를 담아 옮기던 큰 항아리. 금이 가 재가 샌다."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(-.55, .14), (-.5, .2), (-.2, .3), (.12, .29), (.3, .17), (.36, .16), (.42, .21), (.45, .2)], A.UR, 18, (0, .42))
    for z, r in ((-.22, .31), (.14, .295)): _hoop(bm, r - .01, r + .02, z - .025, z + .025, A.IR, 20, (0, .42))
    for _ in range(8): a = rng.uniform(0, math.tau); A.K2._rock(bm, rng, V(math.sin(a) * .11, .42 + math.cos(a) * .11, .45), V(.09, .09, .06), A.RS)
    _straps(bm)
    return _scrap('nm_ashurn', bm)


# ------------------------------------------------------------------ 갱도의 마지막 광부: 철길 토막을 메로 쓴다

def nm_c_threelamp(s):
    """꺼진 등 셋을 얹은 갱모."""
    bm = bmesh.new(); _brim(bm, .13, .21, .05, RU, .03); _tube(bm, [(.05, .145), (.14, .135), (.21, .08), (.23, .02)], RU, 16); _beam(bm, (0, .02, .2), (0, .02, .33), .05, .05, A.IR)
    for x, y, z in ((-.13, -.10, .2), (.13, -.10, .2), (0, -.05, .36)): _put(bm, _T(x, y, z) @ _rot('X', 78), lambda: (_tube(bm, [(-.05, .05), (.03, .068), (.07, .082)], A.IR, 14), _tube(bm, [(.062, .06), (.07, .06)], A.LC, 14)))
    return _scrap('nm_c_threelamp', bm)


def nm_h_rail(s):
    """뜯은 철길 토막에 침목이 물린 메."""
    bm = bmesh.new()
    for w, y0, y1 in ((.11, -.06, -.04), (.035, -.04, .035), (.075, .035, .065)): A._box(bm, (0, (y0 + y1) / 2, .34), (w, y1 - y0, 1.36), RU, 0, .005)
    A._box(bm, (0, -.04, .84), (.56, .15, .16), A.WD, 0, .014)
    for q in (-1, 1): A._box(bm, (q * .09, .05, .84), (.05, .05, .10), A.IR, 0); A._box(bm, (q * .26, -.04, .84), (.04, .165, .175), A.IR, 0)
    _tube(bm, [(-.16, .05), (.14, .05)], A.CL, 10)
    return _scrap('nm_h_rail', bm)


def nm_axle(s):
    """광차 바퀴 한 쌍을 굴대째 가로로 졌다."""
    bm = bmesh.new(); _put(bm, _T(0, .34, .06) @ _rot('Y', 90), lambda: _tube(bm, [(-.52, .035), (.52, .035)], A.IR, 10))
    for q in (-1, 1):
        def wheel():
            _hoop(bm, .19, .27, -.03, .03, RU, 20); _hoop(bm, .27, .30, -.03, -.005, A.IR, 20); _tube(bm, [(-.05, .07), (.05, .07)], A.IR, 12)
            for k in range(6): a = math.tau * k / 6; _beam(bm, (0, 0, 0), (math.cos(a) * .21, math.sin(a) * .21, 0), .05, .03, RU)
        _put(bm, _T(q * .46, .34, .06) @ _rot('Y', 90 * q), wheel)
    _straps(bm)
    return _scrap('nm_axle', bm)


# ------------------------------------------------------------------ 로엔: 열리지 않는 문을 두드린다

def nm_c_lockface(s):
    """얼굴 자리에 자물쇠판이 박힌 투구, 목덜미에 녹아 붙은 볏."""
    bm = bmesh.new(); _tube(bm, [(-.14, .15), (.04, .155), (.14, .13), (.20, .07), (.21, .02)], A.IR, 16); A._box(bm, (0, -.16, .0), (.24, .03, .30), A.GG, 0, .012); _put(bm, _T(0, -.18, .03) @ _rot('X', 90), lambda: _tube(bm, [(0, .04), (.012, .04)], A.DK, 12)); A._box(bm, (0, -.182, -.05), (.03, .012, .1), A.DK, 0)
    for q in (-1, 1):
        for z in (-.12, .12): A._box(bm, (q * .095, -.18, z), (.03, .02, .03), A.IR, 0)
    for k in range(5): a = math.radians(20 + 32 * k); _beam(bm, (0, -math.cos(a) * .12, .1 + math.sin(a) * .08), (0, -math.cos(a) * .2 + .03, .12 + math.sin(a) * .27), .03, .09, RU)
    return _scrap('nm_c_lockface', bm)


def nm_h_knocker(s):
    """성문 고리를 끝에 단 문빗장 창."""
    bm = bmesh.new(); A._box(bm, (0, 0, .2), (.06, .05, 1.8), A.IR, 0, .008); A._box(bm, (0, 0, 1.05), (.17, .08, .17), A.GG, 0, .02); _ring(bm, (0, -.06, .93), .12, .02, A.IR, 80)
    A.K2._loft(bm, [[V(x * w, y * .02, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in ((1.12, .05), (1.26, .075), (1.52, .004))], A.IR, True, True); A._box(bm, (0, 0, -.66), (.13, .06, .10), RU, 0, .01)
    return _scrap('nm_h_knocker', bm)


def nm_doorleaf(s):
    """떨어져 나간 문짝 위쪽과 부러진 경첩."""
    bm = bmesh.new()
    for k, (z0, z1) in enumerate(((-.52, .62), (-.38, .78), (-.62, .84), (-.44, .7), (-.56, .52))): x = -.32 + .16 * k; A._box(bm, (x, .26, (z0 + z1) / 2), (.15, .05, z1 - z0), A.WD, 0, .008)
    for z in (-.2, .38): _beam(bm, (-.44, .30, z), (.30, .30, z), .08, .03, A.IR); _put(bm, _T(-.46, .30, z), lambda: _tube(bm, [(-.09, .035), (.09, .035)], A.IR, 10))
    _straps(bm, A.IR)
    return _scrap('nm_doorleaf', bm)


# ------------------------------------------------------------------ 물에 잠긴 사공: 노와 그물, 부서진 배의 갈비

def nm_c_net(s):
    """머리에 엉킨 그물과 뜸통 다섯."""
    bm = bmesh.new(); rng = random.Random(s)
    for z, r in ((.17, .10), (.08, .16), (-.03, .18), (-.14, .20)): _hoop(bm, r - .008, r + .008, z - .008, z + .008, A.CL, 14)
    P = [_spin(12, .5 * i) for i in range(4)]
    for i, ((z0, r0), (z1, r1)) in enumerate((((.17, .10), (.08, .16)), ((.08, .16), (-.03, .18)), ((-.03, .18), (-.14, .20)))):
        for k in range(12):
            for j in (k, (k + (1 if i % 2 else -1)) % 12): a, b = P[i % 2][k], P[(i + 1) % 2][j]; _beam(bm, (a[0] * r0, a[1] * r0, z0), (b[0] * r1, b[1] * r1, z1), .01, .01, A.CL)
    for x, y, d in _spin(5, .3): _put(bm, _T(x * .23, y * .21, -.12 + rng.uniform(-.05, .14)) @ _rot('Z', -d) @ _rot('Y', 90), lambda: _tube(bm, [(-.07, .03), (-.05, .055), (.05, .055), (.07, .03)], A.WD, 12))
    return _scrap('nm_c_net', bm)


def nm_h_oar(s):
    """넓은 노. 날에 따개비가 앉았다."""
    bm = bmesh.new(); rng = random.Random(s); _shaft(bm, -.75, .8, A.WD, .026); A.K2._loft(bm, [[V(x * w, y * d, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, d in ((.74, .035, .026), (.9, .11, .022), (1.35, .14, .016), (1.45, .10, .012))], A.WD, True, True); _hoop(bm, .03, .05, -.02, .02, A.IR, 12)
    for _ in range(9): A.K2._rock(bm, rng, V(rng.uniform(-.09, .09), -.02, rng.uniform(.98, 1.38)), V(.035, .03, .035), A.RS)
    return _scrap('nm_h_oar', bm)


def nm_hullribs(s):
    """등에 박힌 듯 진 배의 용골과 갈비 넷."""
    bm = bmesh.new(); _beam(bm, (0, .24, -.7), (0, .34, .9), .09, .1, A.WD)
    for z, w in ((-.42, .34), (-.06, .46), (.30, .44), (.62, .30)):
        y = .27 + .06 * z
        for q in (-1, 1):
            pts = [V(q * w * t, y + .02 + .34 * t * t, z + .06 * t) for t in (0, .4, .75, 1)]
            for p, r in zip(pts, pts[1:]): A.C._beam(bm, p, r, .06, .05, A.WD)
    for x, z in ((-.34, .02), (.33, .2)): _beam(bm, (x, .5, z - .34), (x * 1.05, .52, z + .3), .12, .02, A.WD)
    _straps(bm)
    return _scrap('nm_hullribs', bm)


# ------------------------------------------------------------------ 사슬을 먹은 자

def nm_c_chainmaw(s):
    """입에서 쏟아지는 사슬과 턱을 벌린 쇠 재갈."""
    bm = bmesh.new(); rng = random.Random(s)
    for z, t in ((.05, 12), (-.09, -16)): _put(bm, _T(0, -.05, z) @ _rot('X', t), lambda: _hoop(bm, .135, .165, -.022, .022, A.IR, 18))
    for q in (-1, 1): _tube(bm, [(-.03, .035), (.03, .035)], RU, 10, (q * .165, -.02)); _beam(bm, (q * .16, -.02, .05), (q * .10, .02, .22), .035, .02, A.IR)
    _beam(bm, (-.10, .02, .22), (.10, .02, .22), .04, .03, A.IR)
    for x in (-.07, 0, .07): N._links(bm, rng, V(x, -.21, -.04), 4 if x == 0 else 3, .036)
    return _scrap('nm_c_chainmaw', bm)


def nm_h_chainball(s):
    """사슬을 뭉쳐 만든 쇳덩이를 짧은 자루에 감은 것."""
    bm = bmesh.new(); _shaft(bm, -.2, .5, A.IR, .024)
    for k in range(9): _put(bm, _T(0, 0, .68) @ _rot('Z', 40 * k) @ _rot('X', 23 * k + 10), lambda: _hoop(bm, .13, .19, -.028, .028, RU if k % 2 else A.IR, 14))
    A.K2._rock(bm, random.Random(s), V(0, 0, .68), V(.17, .17, .17), A.IR)
    return _scrap('nm_h_chainball', bm)


def nm_coils(s):
    """목과 어깨에 감긴 굵은 사슬 타래와 끌리는 끝."""
    bm = bmesh.new(); rng = random.Random(s)
    for z, r, t in ((.16, .30, 8), (.05, .34, -6), (-.07, .33, 5)):
        for k in range(16): a = math.tau * k / 16; _put(bm, _T(math.sin(a) * r, .06 + math.cos(a) * r * .8, z + math.sin(a * 2 + t) * .03) @ _rot('Z', -math.degrees(a) + 90) @ _rot('X', 90 if k % 2 else 20), lambda: _hoop(bm, .036, .064, -.016, .016, RU if k % 3 else A.IR, 6))
    for x in (-.22, .05, .26): N._links(bm, rng, V(x, .34, .0), 5, .05)
    return _scrap('nm_coils', bm)


# ------------------------------------------------------------------ 던지고 굴리는 것

def nm_t_bill(s):
    """끈으로 묶은 외상 쪽지 뭉치와 삐져나온 낱장."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(7): _put(bm, _T(rng.uniform(-.04, .04), rng.uniform(-.03, .03), -.05 + .018 * k) @ _rot('Z', rng.uniform(-28, 28)) @ _rot('X', rng.uniform(-8, 8)), lambda: A._box(bm, (0, 0, 0), (.42, .30, .012), A.PA, 0))
    A._box(bm, (0, 0, 0), (.05, .33, .15), A.CL, 0)
    return _scrap('nm_t_bill', bm)


def nm_t_wheel(s):
    """광차 바퀴 하나(눕힌 채, 축 = z)."""
    bm = bmesh.new(); _hoop(bm, .36, .5, -.07, .07, RU, 24); _hoop(bm, .5, .56, -.07, -.02, A.IR, 24); _tube(bm, [(-.12, .12), (.12, .12)], A.IR, 14)
    for k in range(6): a = math.tau * k / 6; _beam(bm, (0, 0, 0), (math.cos(a) * .4, math.sin(a) * .4, 0), .09, .06, RU)
    return _scrap('nm_t_wheel', bm)


MAKERS = [f for n, f in list(globals().items()) if n.startswith("nm_") and callable(f)]
