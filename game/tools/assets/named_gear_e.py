"""무너진 나라의 터(해마루)의 이름 있는 적이 쓴 것(nm_c_*)·든 것(nm_h_*)·왼손에 든 것(nm_o_*)·진 것(nm_*)·부리는 것(nm_t_*, g1.3.691).

깃발 없는 기수(깃발이 뜯긴 깃대·깃대 통·깃 꺾인 이마쇠), 방패 든 맹세꾼 할베르(문양을 긁어낸 큰 방패·맹세 글띠·무덤 파는 넓은 칼).
좌표는 named_gear.py · named_kit.py 첫머리. 왼손 방패는 손잡이가 원점, 앞면이 -Y, 위가 +Z."""
from __future__ import annotations

import math
import random

import bmesh

from named_gear import _put
from named_gear_d import _hoop
from named_kit import A, RU, V, _beam, _rot, _scrap, _straps, _T, _tube


def _strip(bm, rng, p, l, w, mat, yaw=0.0, lean=0.0, marks=None):
    """늘어진 천 한 줄: 마디마다 조금씩 꺾이고 끝이 갈라진다. marks = 적힌 글의 재질."""
    n = max(int(l / .11), 2); q = V(*p); at = _T(*q) @ _rot('Z', yaw)
    for k in range(n):
        a = lean + rng.uniform(-5, 5); at = at @ _rot('X', a if k else lean); h = l / n
        _put(bm, at, lambda: (A._box(bm, (0, 0, -h / 2), (w * (1 - .10 * k / n), .010, h * 1.04), mat, 0),
                              marks is not None and k % 2 == 0 and A._box(bm, (0, -.007, -h / 2), (w * .5, .006, h * .34), marks, 0)))
        at = at @ _T(0, 0, -h)
    for s in (-1, 1): _put(bm, at @ _T(s * w * .24, 0, 0) @ _rot('Y', s * 9), lambda: A._box(bm, (0, 0, -.03 - .02 * (s > 0)), (w * .36, .009, .08 + .04 * (s > 0)), mat, 0))


# ------------------------------------------------------------------ 깃발 없는 기수

def nm_c_plumeless(s):
    """등갓처럼 낮게 벌어진 여덟 모 가죽 모자와 이마·광대를 가린 쇠판. 한쪽에 꽂혔던 쇠 깃 다섯 가운데 둘만 성하다. 목덜미엔 가죽 비늘."""
    bm = bmesh.new(); _tube(bm, [(.030, .150), (.034, .236), (.050, .238), (.125, .150), (.180, .070), (.196, .01)], A.WD, 8); _hoop(bm, .226, .248, .026, .056, RU, 8); [_beam(bm, (math.sin(a) * .238, -math.cos(a) * .238, .054), (math.sin(a) * .03, -math.cos(a) * .03, .198), .022, .016, A.IR) for a in [math.tau * k / 8 for k in range(8)]]; _tube(bm, [(.18, .03), (.215, .036), (.245, .01)], RU, 8)
    A._box(bm, (0, -.175, .005), (.20, .022, .10), A.IR, 0, .01); A._box(bm, (0, -.192, .03), (.045, .018, .13), RU, 0, .008)
    for q in (-1, 1): _put(bm, _T(q * .122, -.10, -.035) @ _rot('Z', q * 52), lambda: (A._box(bm, (0, 0, 0), (.12, .018, .15), A.IR, 0, .012), A._box(bm, (0, -.012, -.02), (.06, .010, .05), RU, 0)))
    for k, h in enumerate((.36, .33, .13, .09, .20)):
        _put(bm, _T(.150, .02 + .038 * k, .10) @ _rot('Y', 20 + 3 * k) @ _rot('X', -10 - 9 * k), lambda: (A._box(bm, (0, 0, h / 2), (.016, .042, h), A.IR if h > .3 else RU, 0, .005), h > .3 and _put(bm, _T(0, .01, h) @ _rot('X', -28), lambda: A._box(bm, (0, 0, .045), (.014, .030, .11), A.IR, 0, .004))))
    A._box(bm, (.150, .09, .10), (.05, .23, .06), RU, 0, .012)
    for r in range(3):
        for k in range(5): a = math.radians(-60 + 30 * k); _put(bm, _T(math.sin(a) * (.155 + .02 * r), math.cos(a) * (.155 + .02 * r), .01 - .075 * r) @ _rot('Z', -math.degrees(a)) @ _rot('X', 14), lambda: A._box(bm, (0, 0, -.03), (.085, .014, .095), A.WD, 0, .006))
    return _scrap('nm_c_plumeless', bm)


def nm_h_flagpole(s):
    """깃발이 뜯겨 나간 깃대: 긴 쇠자루, 가로대에 빈 고리 다섯과 뜯긴 끈, 꼭대기엔 불 꺼진 룬 등 틀. 밑동은 땅에 박는 쇠못."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-1.12, .004), (-.92, .034), (-.88, .044), (-.80, .044), (-.78, .026), (1.92, .024), (1.95, .040), (2.02, .040), (2.04, .02)], A.IR, 10)
    for z in (-.42, .16, .62, 1.10): _hoop(bm, .024, .040, z - .045, z + .045, A.WD, 12)
    for k in range(9): _put(bm, _T(0, 0, -.24 + .042 * k) @ _rot('Z', 40 * k) @ _rot('X', 9), lambda: _hoop(bm, .025, .036, -.013, .013, A.CL, 12))
    _beam(bm, (-.62, 0, 1.70), (.62, 0, 1.70), .05, .05, A.IR); A._box(bm, (0, 0, 1.70), (.13, .10, .13), RU, 0, .014)
    for q in (-1, 1): _put(bm, _T(q * .64, 0, 1.70) @ _rot('Y', q * 90), lambda: _tube(bm, [(0, .034), (.05, .040), (.14, .006)], RU, 6)); _beam(bm, (q * .30, 0, 1.68), (0, 0, 1.40), .026, .026, A.IR)
    for k, x in enumerate((-.52, -.27, .10, .34, .54)):
        _put(bm, _T(x, 0, 1.63) @ _rot('Y', 90), lambda: _hoop(bm, .046, .064, -.010, .010, A.AL, 16))
        _strip(bm, rng, (x, 0, 1.57), (.34, .12, .20, .10, .46)[k], .085, A.CL, rng.uniform(-14, 14), rng.uniform(-6, 6))
    # 꺼진 등 틀: 위아래로 뾰족한 쇠테 두 겹과 금 간 결정
    for r in (0, 90):
        P = [(0, 2.02), (.13, 2.16), (.15, 2.28), (0, 2.52)]
        for s2 in (-1, 1):
            for (a, za), (b, zb) in zip(P, P[1:]): _put(bm, _rot('Z', r), lambda: _beam(bm, (s2 * a, 0, za), (s2 * b, 0, zb), .026, .022, A.IR))
    _tube(bm, [(2.10, .01), (2.18, .055), (2.27, .048), (2.35, .01)], A.CD, 5)
    return _scrap('nm_h_flagpole', bm)


def nm_flagcase(s):
    """등에 비껴 진 긴 깃발 통(비었다: 뚜껑이 열려 덜렁인다)과 여벌 가로대 둘, 감아 둔 끈."""
    bm = bmesh.new(); rng = random.Random(s)
    M = _T(0, .27, -.02) @ _rot('Y', 34)
    _put(bm, M, lambda: (_tube(bm, [(-.62, .02), (-.60, .10), (.50, .112), (.52, .124), (.60, .124), (.61, .10)], A.WD, 18, cap1=False), _tube(bm, [(.50, .09), (.604, .09)], A.DK, 14), [_hoop(bm, .100, .122, z, z + .05, A.IR, 20) for z in (-.5, -.12, .28)]))
    _put(bm, M @ _T(.14, .02, .60) @ _rot('Y', 118), lambda: (_tube(bm, [(0, .124), (.07, .124), (.10, .05)], A.WD, 18), _hoop(bm, .120, .132, .0, .03, A.IR, 20)))
    for q in (-1, 1): _put(bm, _T(q * .05, .40, -.04) @ _rot('Y', 34 + q * 3), lambda: (_beam(bm, (0, 0, -.52), (0, 0, .56), .036, .036, A.IR), _put(bm, _T(0, 0, .56), lambda: _tube(bm, [(0, .028), (.10, .004)], RU, 6))))
    for k in range(3): _put(bm, _T(-.24, .33, -.26) @ _rot('X', 80) @ _rot('Z', 20 * k), lambda: _hoop(bm, .085 + .012 * k, .105 + .012 * k, -.014 + .02 * k, .014 + .02 * k, A.CL, 20))
    for q, l in ((-.30, .5), (-.12, .72), (.10, .62), (.27, .44)): _strip(bm, rng, (q, .20, -.30), l, .11, A.CL, rng.uniform(-12, 12), 4)
    _straps(bm)
    return _scrap('nm_flagcase', bm)


def nm_t_banner(s):
    """하늘에서 떨어져 박히는 부러진 깃대: 밑동이 땅에 박히고 찢긴 천이 옆으로 늘어진다."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(-.35, .01), (0, .05), (1.9, .042), (1.96, .07), (2.04, .07), (2.22, .006)], A.IR, 8)
    _beam(bm, (-.52, 0, 1.72), (.52, 0, 1.72), .06, .06, A.IR); A._box(bm, (0, 0, 1.72), (.14, .12, .14), RU, 0, .014)
    for q in (-1, 1): _put(bm, _T(q * .54, 0, 1.72) @ _rot('Y', q * 90), lambda: _tube(bm, [(0, .04), (.13, .006)], RU, 6))
    for k in range(6): _strip(bm, rng, (-.44 + .176 * k, 0, 1.70), (.95, .55, 1.15, .70, 1.05, .42)[k], .165, A.CL, 0, rng.uniform(-3, 3), A.GG if k in (2, 4) else None)
    return _scrap('nm_t_banner', bm)


# ------------------------------------------------------------------ 방패 든 맹세꾼 할베르

def nm_c_oathband(s):
    """삼베 두건에 맹세를 적은 글띠를 여러 겹 감아 늘어뜨렸다. 입은 쇠 가리개로 봉했다."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(-.10, .150), (-.02, .160), (.10, .160), (.17, .130), (.215, .05), (.225, .01)], A.CL, 20)
    for z, t in ((.075, 4), (.035, -5), (.115, -3)): _put(bm, _T(0, 0, z) @ _rot('X', t) @ _rot('Y', t), lambda: _hoop(bm, .158, .174, -.018, .018, A.PA, 28))
    for k in range(7): a = math.radians(-66 + 22 * k); _put(bm, _T(math.sin(a) * .176, -math.cos(a) * .176, .075) @ _rot('Z', math.degrees(a)), lambda: A._box(bm, (0, 0, 0), (.030, .006, .020), A.DK, 0))
    A._box(bm, (0, -.150, -.095), (.150, .030, .095), A.IR, 0, .014)
    for q in (-1, 1): _put(bm, _T(q * .105, -.105, -.085) @ _rot('Z', q * 50), lambda: A._box(bm, (0, 0, 0), (.10, .022, .11), A.IR, 0, .010))
    for k in range(4): A._box(bm, (-.045 + .03 * k, -.168, -.095), (.010, .010, .062), RU, 0)
    for a, l in ((100, .52), (128, .74), (160, .60), (196, .82), (226, .50), (258, .66)):
        r = math.radians(a); _strip(bm, rng, (math.sin(r) * .165, -math.cos(r) * .165, .05), l, .070, A.PA, a, -5, A.DK)
    return _scrap('nm_c_oathband', bm)


def nm_o_oathdoor(s):
    """문양을 긁어낸 큰 방패: 세로 판 다섯을 굽혀 이은 몸, 두꺼운 쇠테, 가운데 긁힌 둥근 자리, 땅에 박는 발톱 둘."""
    bm = bmesh.new(); rng = random.Random(s); X = (-.36, -.18, 0, .18, .36)
    f = lambda x: .62 * x * x   # 가운데가 앞으로 나온 굽이
    for k, x in enumerate(X):
        top, low = (.74, .84, .90, .84, .74)[k], (-.70, -.80, -.84, -.80, -.70)[k]
        _put(bm, _T(x, -.10 + f(x), 0) @ _rot('Z', math.degrees(1.24 * x)), lambda: (A._box(bm, (0, 0, (top + low) / 2), (.186, .050, top - low), A.IR, 0, .012), A._box(bm, (0, -.004, top - .035), (.20, .075, .075), RU, 0, .012), A._box(bm, (0, -.004, low + .035), (.20, .075, .075), RU, 0, .012),
                      k in (1, 3) and [_put(bm, _T(0, -.034, z) @ _rot('X', 90), lambda: _tube(bm, [(0, .024), (.014, .018)], A.AL, 10)) for z in (.62, .30, -.30, -.62)]))
    for q in (-1, 1): _put(bm, _T(q * .455, -.10 + f(.455), .0) @ _rot('Z', q * 32), lambda: A._box(bm, (0, 0, 0), (.06, .085, 1.42), RU, 0, .014))
    for z in (.46, -.46):
        for x0, x1 in zip(X, X[1:]): _beam(bm, (x0, -.135 + f(x0), z), (x1, -.135 + f(x1), z), .030, .085, RU)
    # 지워진 문양: 둥근 자리를 여러 번 긁은 자국
    _put(bm, _T(0, -.135, .02) @ _rot('X', 90), lambda: (_tube(bm, [(0, .225), (.022, .215), (.026, .17)], A.AL, 26), _hoop(bm, .205, .245, -.006, .036, RU, 28)))
    for k in range(9): _put(bm, _T(rng.uniform(-.07, .07), -.166, .02 + rng.uniform(-.09, .09)) @ _rot('Y', rng.uniform(28, 62)), lambda: A._box(bm, (0, 0, 0), (.012, .010, rng.uniform(.18, .32)), A.DK, 0))
    for q in (-1, 1): _put(bm, _T(q * .20, -.08, -.80), lambda: _tube(bm, [(-.24, .004), (0, .05), (.05, .05)], A.IR, 6))
    # 모서리 하나는 깨졌고 거기 글띠를 매었다
    _strip(bm, rng, (.40, -.05, .66), .52, .075, A.PA, 20, 3, A.DK); _strip(bm, rng, (.36, -.07, .66), .34, .07, A.PA, -8, -4, A.DK)
    for z in (.10, -.10): _put(bm, _T(0, -.02, z), lambda: _beam(bm, (-.10, 0, 0), (.10, 0, 0), .05, .05, A.WD))
    return _scrap('nm_o_oathdoor', bm)


def nm_h_gravesword(s):
    """무덤을 파고 비석을 세우던 넓은 칼: 삽날처럼 끝이 넓은 외날, 룬 홈은 메워 놓았다."""
    bm = bmesh.new(); _tube(bm, [(-.34, .01), (-.32, .036), (-.27, .036), (-.25, .024), (.16, .024)], A.WD, 10)
    for k in range(6): _hoop(bm, .023, .031, -.20 + .055 * k, -.18 + .055 * k, A.CL, 12)
    A._box(bm, (0, 0, .19), (.24, .07, .07), RU, 0, .014)
    P = [(-.075, .22), (.075, .22), (.085, .75), (.135, 1.16), (.10, 1.36), (-.03, 1.48), (-.12, 1.30), (-.090, .75)]
    _blade(bm, P, .044, A.IR)
    A._box(bm, (0, -.024, .72), (.034, .010, .78), RU, 0); A._box(bm, (0, .024, .72), (.034, .010, .78), RU, 0)
    for z in (.42, .70, .98): _put(bm, _T(0, 0, z), lambda: A._box(bm, (0, 0, 0), (.075, .060, .020), A.AL, 0))
    return _scrap('nm_h_gravesword', bm)


def _blade(bm, pts, t, mat):
    """옆모습(x, z)을 따라 두께 t로 뽑고 가장자리를 날로 좁힌 판."""
    c = V(sum(p[0] for p in pts) / len(pts), 0, sum(p[1] for p in pts) / len(pts))
    rim = [bm.verts.new((x, 0, z)) for x, z in pts]
    rows = [[bm.verts.new((c.x + (x - c.x) * .72, y, c.z + (z - c.z) * .93)) for x, z in pts] for y in (-t / 2, t / 2)]
    n = len(pts)
    for j, row in enumerate(rows):
        bm.faces.new(row if j == 0 else row[::-1]).material_index = mat
        for k in range(n):
            f = (rim[k], rim[(k + 1) % n], row[(k + 1) % n], row[k]); bm.faces.new(f if j == 0 else f[::-1]).material_index = mat


def nm_oathspade(s):
    """어깨에 두른 해진 맹세 띠와 등에 멘 삽, 이름 없는 표식돌 셋."""
    bm = bmesh.new(); rng = random.Random(s)
    _put(bm, _T(.05, .27, .02) @ _rot('Y', -24), lambda: (_tube(bm, [(-.62, .022), (.46, .022)], A.WD, 8), _beam(bm, (-.10, 0, .48), (.10, 0, .48), .04, .04, A.WD), A._box(bm, (0, 0, -.72), (.24, .026, .30), A.IR, 0, .02), A._box(bm, (0, 0, -.56), (.09, .05, .10), RU, 0, .01)))
    P = [(math.sin(a) * .36, .02 + math.cos(a) * .22, .15 - abs(math.sin(a)) * .05) for a in [math.radians(-105 + 30 * k) for k in range(8)]]
    for p, q in zip(P, P[1:]): _beam(bm, p, q, .11, .045, A.CL)
    for k, p in enumerate(P):
        if k % 2 == 0 or k in (3, 5): _strip(bm, rng, (p[0] * 1.04, p[1] + .02, p[2] - .02), (.62, .5, .95, .8, .98, .7, .6, .5)[k], .115, A.CL if k % 3 else A.PA, math.degrees(math.atan2(-p[0], p[1])) + 180, 3, None if k % 3 else A.DK)
    for q, z in ((-.24, -.36), (-.33, -.40), (.30, -.38)): _put(bm, _T(q, .12, z) @ _rot('Z', q * 60), lambda: (A._box(bm, (0, 0, -.05), (.085, .045, .13), A.ST, 0, .014), _beam(bm, (0, 0, .02), (0, -.02, .12), .014, .014, A.CL)))
    _straps(bm)
    return _scrap('nm_oathspade', bm)


def nm_t_doorshard(s):
    """깨진 방패 조각: 긁힌 판 하나와 뜯긴 테."""
    bm = bmesh.new(); _blade(bm, [(-.24, -.30), (.10, -.36), (.26, -.05), (.17, .30), (-.05, .38), (-.27, .10)], .07, A.IR); _beam(bm, (-.27, 0, .10), (-.05, 0, .38), .07, .10, RU); _beam(bm, (-.05, 0, .38), (.17, 0, .30), .07, .10, RU)
    for k in range(3): _put(bm, _T(-.05 + .07 * k, -.03, -.02) @ _rot('Y', 40), lambda: A._box(bm, (0, 0, 0), (.012, .02, .30), A.DK, 0))
    return _scrap('nm_t_doorshard', bm)


def nm_t_grave(s):
    """글자 없는 무덤: 낮은 돌무지와 깎다 만 표석. 앞(-Y)에 꺼진 작은 등과 글띠."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(20): a = math.tau * k / 20; A.K2._rock(bm, rng, V(math.cos(a) * .52, math.sin(a) * .92, .06), V(.26, .26, .17), A.ST)
    for k in range(24): A.K2._rock(bm, rng, V((k % 4 - 1.5) * .22 + rng.uniform(-.05, .05), (k // 4 - 2.5) * .27 + rng.uniform(-.06, .06), .17), V(.36, .36, .22), A.ST)
    _put(bm, _T(0, .92, 0) @ _rot('X', -5), lambda: (A._box(bm, (0, 0, .52), (.62, .16, 1.16), A.ST, 0, .05), A._box(bm, (0, -.085, .66), (.40, .02, .52), A.DK, 0, .01), A._box(bm, (0, 0, .03), (.84, .30, .14), A.ST, 0, .03)))
    _tube(bm, [(.0, .09), (.05, .09), (.07, .03), (.20, .03), (.22, .08), (.34, .07), (.40, .01)], A.IR, 6, (.34, .58)); _strip(bm, rng, (-.20, .80, 1.04), .44, .09, A.PA, 0, 2, A.DK)
    return _scrap('nm_t_grave', bm)


MAKERS = [f for n, f in list(globals().items()) if n.startswith("nm_") and callable(f)]
