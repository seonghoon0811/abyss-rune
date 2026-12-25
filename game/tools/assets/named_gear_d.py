"""새 땅의 이름 있는 적이 쓴 것(nm_c_*)·든 것(nm_h_*)·진 것(nm_*)·부리는 것(nm_t_*, g1.3.690) — named_kit.makers()가 더한다.

사슬 황무지: 사냥개 다루는 가스(개 잡는 장대·개 입마개), 사슬 왕 가르드(값표 왕관·자물쇠 철퇴·사슬 망토와 배에 멘 장부).
좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_gear import _put
from named_kit import A, RU, V, _beam, _rot, _scrap, _straps, _T, _tube


def _hoop(bm, r0, r1, z0, z1, mat, n=16, at=(0, 0)):
    """마디 틈이 없는 쇠고리(named_kit._hoop은 틈이 있어 큰 고리가 톱니처럼 보인다)."""
    rows = [[bm.verts.new((at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, z)) for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1))] for a in [math.tau * k / n for k in range(n)]]
    for k in range(n):
        for i in range(4): bm.faces.new((rows[k][i], rows[(k + 1) % n][i], rows[(k + 1) % n][(i + 1) % 4], rows[k][(i + 1) % 4])).material_index = mat


def _chain(bm, p, q, n, w=.05, sag=0.0, mat=None):
    """p에서 q까지 이어진 사슬 n마디(sag = 가운데가 처진 깊이). 마디는 번갈아 눕고 선다."""
    m = A.IR if mat is None else mat
    pts = [V(*p).lerp(V(*q), k / n) - V(0, 0, sag * 4 * (k / n) * (1 - k / n)) for k in range(n + 1)]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        d = b - a; turn = d.to_track_quat('X', 'Z').to_matrix().to_4x4(); at = _T(*((a + b) / 2)) @ turn @ _rot('X', 90 if k % 2 else 0)
        for s in (-1, 1): _put(bm, at @ _T(0, s * w * .42, 0), lambda: A._box(bm, (0, 0, 0), (d.length * 1.16, w * .36, w * .36), m, 0))
        for s in (-1, 1): _put(bm, at @ _T(s * d.length * .5, 0, 0), lambda: A._box(bm, (0, 0, 0), (w * .38, w * 1.05, w * .36), m, 0))


def _tag(bm, at, w=.13, h=.2, mat=None, line=True):
    """값표: 모서리를 접은 쇠판과 못 구멍, 값을 새긴 줄."""
    _put(bm, at, lambda: (A._box(bm, (0, 0, -h / 2), (w, .018, h), A.IR if mat is None else mat, 0, .006), _put(bm, _T(0, -.012, -.03) @ _rot('X', 90), lambda: _hoop(bm, .012, .026, -.006, .006, A.GG, 12)),
                          line and [A._box(bm, (0, -.011, -h * k), (w * .62, .008, .014), A.GG, 0) for k in (.42, .62, .82)]))


# ------------------------------------------------------------------ 사냥개 다루는 가스

def nm_c_muzzle(s):
    """개 입마개를 제 얼굴에 채우고, 귀가 늘어진 가죽 모자를 눌러썼다."""
    bm = bmesh.new(); _tube(bm, [(.03, .152), (.12, .15), (.19, .115), (.225, .04)], A.WD, 18)
    for q in (-1, 1):
        _put(bm, _T(q * .15, .01, .10) @ _rot('Y', q * 16), lambda: (A._box(bm, (0, 0, -.13), (.028, .14, .30), A.WD, 0, .01), A._box(bm, (0, 0, -.31), (.022, .10, .10), A.WD, 0, .01)))
        _beam(bm, (q * .15, -.02, .02), (q * .11, -.17, -.05), .035, .014, A.CL)
    for z, r in ((-.02, .118), (-.085, .112), (-.15, .088)): _put(bm, _T(0, -.10, z), lambda: _hoop(bm, r, r + .016, -.010, .010, A.IR, 20))
    for k in range(7): a = math.radians(-78 + 26 * k); _beam(bm, (math.sin(a) * .126, -.10 - math.cos(a) * .126, -.01), (math.sin(a) * .09, -.10 - math.cos(a) * .094, -.17), .016, .016, A.IR)
    _beam(bm, (0, -.17, .20), (0, -.225, -.01), .03, .012, A.CL)
    return _scrap('nm_c_muzzle', bm)


def nm_h_catchpole(s):
    """개 잡는 장대: 끝에 이가 돋은 쇠 목줄 고리, 고리에서 늘어진 사슬."""
    bm = bmesh.new(); _tube(bm, [(-.72, .02), (-.70, .03), (.98, .026), (1.0, .04), (1.08, .04), (1.10, .02)], A.WD, 10)
    for z in (-.2, .1, .5, .82): _hoop(bm, .026, .040, z - .035, z + .035, A.IR, 14)
    _put(bm, _T(0, 0, 1.36) @ _rot('X', 90), lambda: (_hoop(bm, .225, .272, -.034, .034, A.IR, 28), [_beam(bm, (math.cos(a) * .23, math.sin(a) * .23, 0), (math.cos(a) * .165, math.sin(a) * .165, 0), .026, .026, A.AL) for a in [math.tau * k / 9 for k in range(9)]]))
    A._box(bm, (0, 0, 1.115), (.10, .07, .08), RU, 0, .012)
    _chain(bm, (.05, 0, 1.12), (.03, .02, .84), 5, .046, .02); _chain(bm, (-.27, 0, 1.36), (-.33, .02, .98), 6, .050); _put(bm, _T(-.33, .02, .92) @ _rot('X', 90), lambda: _hoop(bm, .05, .07, -.014, .014, A.GG, 16))
    return _scrap('nm_h_catchpole', bm)


def nm_leashes(s):
    """등에 진 목줄 걸이: 개 이름을 단 목줄 셋과 주인 없는 목줄 하나, 어깨에 감은 사슬."""
    bm = bmesh.new()
    _beam(bm, (0, .22, -.5), (0, .25, .56), .07, .06, A.WD); _beam(bm, (-.52, .26, .46), (.52, .26, .46), .06, .06, A.WD)
    for q, z, m in ((-.44, .14, A.GG), (-.15, .06, A.PA), (.15, .10, A.AL), (.44, -.02, RU)):
        _put(bm, _T(q, .32, z) @ _rot('Z', q * 40) @ _rot('X', 82), lambda: (_hoop(bm, .115, .15, -.034, .034, A.WD if m != RU else RU, 20), _hoop(bm, .148, .156, -.018, .018, m, 20)))
        _chain(bm, (q, .28, .43), (q, .32, z + .15), 4, .042); _tag(bm, _T(q, .345, z - .15), .10, .15, m)
    for k in range(2): _put(bm, _T(.0, .02 + .015 * k, .13 - .05 * k) @ _rot('Y', 10 - 7 * k), lambda: [_put(bm, _T(math.sin(a) * .27, math.cos(a) * .22, 0) @ _rot('Z', -math.degrees(a) + 90) @ _rot('X', 90 * (j % 2)), lambda: _hoop(bm, .026, .046, -.012, .012, A.IR, 6)) for j, a in enumerate([math.tau * i / 18 for i in range(18)])])
    _straps(bm)
    return _scrap('nm_leashes', bm)


# ------------------------------------------------------------------ 사슬 왕 가르드

CROWN = [(-76, .23), (-38, .27), (0, .31), (38, .27), (76, .23)]   # 왕관에 세운 값표 다섯: 도는 각(앞이 0), 높이. 빚이 한 줄 늘 때마다 하나씩 켜진다(debt_view.gd)


def nm_c_tagcrown(s):
    """굵은 사슬을 둘러 만든 왕관. 앞쪽에 사람 값을 적은 쇠표 다섯이 뿔처럼 섰다."""
    bm = bmesh.new()
    for k in range(14): a = math.tau * k / 14; _put(bm, _T(math.sin(a) * .165, -.01 - math.cos(a) * .175, .10) @ _rot('Z', math.degrees(a)) @ _rot('X', 90 if k % 2 else 25), lambda: _hoop(bm, .026, .052, -.015, .015, A.IR, 10))
    _hoop(bm, .15, .172, .045, .082, RU, 24, (0, -.01))
    for a, h in CROWN:
        _put(bm, _T(math.sin(math.radians(a)) * .175, -.01 - math.cos(math.radians(a)) * .185, .10) @ _rot('Z', a) @ _rot('X', 20), lambda: (
            _tube(bm, [(-.04, .018), (h - .12, .012)], A.IR, 8), A._box(bm, (0, 0, h - .06), (.105, .024, .20), A.IR, 0, .008), A._box(bm, (0, 0, h + .055), (.055, .022, .06), A.IR, 0, .006), A._box(bm, (0, -.014, h - .06), (.070, .008, .15), RU, 0)))
    for q in (-1, 1): _chain(bm, (q * .165, -.03, .06), (q * .19, -.05, -.20), 5, .034); _tag(bm, _T(q * .19, -.06, -.20), .07, .11)
    return _scrap('nm_c_tagcrown', bm)


def nm_h_padlock(s):
    """사람을 채우던 큰 자물쇠를 자루 끝에 물린 철퇴. 열쇠 구멍 셋."""
    bm = bmesh.new(); _tube(bm, [(-.42, .02), (-.40, .042), (-.34, .042), (-.32, .027), (.74, .027)], A.IR, 10)
    for k in range(9): _put(bm, _T(0, 0, .02 + .075 * k) @ _rot('Z', 40 * k) @ _rot('X', 12), lambda: _hoop(bm, .026, .046, -.016, .016, RU if k % 3 else A.AL, 12))
    A._box(bm, (0, 0, .93), (.40, .19, .36), A.IR, 0, .03); A._box(bm, (0, 0, .93), (.44, .15, .07), RU, 0, .012); A._box(bm, (0, 0, .755), (.16, .13, .07), RU, 0, .012)
    P = [(math.cos(a) * .135, 0, 1.13 + math.sin(a) * .20) for a in [math.pi * k / 10 for k in range(11)]]
    for p, q in zip(P, P[1:]): _beam(bm, p, q, .055, .055, A.AL)
    for q in (-1, 1):
        for x in (-.11, 0, .11): _put(bm, _T(x, q * .10, .96) @ _rot('X', 90), lambda: (_hoop(bm, .018, .036, -.012, .012, A.GG, 12),)); A._box(bm, (x, q * .098, .905), (.016, .014, .055), A.GG, 0)
    return _scrap('nm_h_padlock', bm)


def nm_chaincape(s):
    """쇠 멍에에 사슬을 줄줄이 늘어뜨린 망토. 끝마다 빈 수갑. 배에는 펼친 장부가 사슬로 매여 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    P = [(math.sin(a) * .40, .02 + math.cos(a) * .24, .17 - abs(math.sin(a)) * .06) for a in [math.radians(-112 + 28 * k) for k in range(9)]]
    for p, q in zip(P, P[1:]): _beam(bm, p, q, .10, .06, A.IR)
    for p in P[::2]: _put(bm, _T(*p), lambda: A.K2._rock(bm, rng, V(0, 0, .02), V(.055, .055, .055), A.AL))
    for k in range(9):
        x, y, z = P[k]; l = (.55, .82, 1.02, 1.14, 1.22, 1.10, 1.06, .78, .52)[k]
        _chain(bm, (x, y + .03, z - .02), (x * 1.22, y + .12, z - l), int(l / .10), .078, 0, RU if k % 3 == 1 else None)
        if k % 2 == 0: _put(bm, _T(x * 1.22, y + .12, z - l - .07) @ _rot('Z', 30 * k), lambda: (_hoop(bm, .058, .080, -.022, .022, A.AL, 16), A._box(bm, (0, .08, 0), (.05, .05, .05), RU, 0)))
        elif k in (3, 5): _tag(bm, _T(x * 1.22, y + .13, z - l), .12, .18)
    for a, b in ((2, 4), (4, 6), (1, 3), (5, 7)): _chain(bm, (P[a][0] * 1.1, P[a][1] + .07, P[a][2] - .34), (P[b][0] * 1.1, P[b][1] + .07, P[b][2] - .34), 6, .046, .10)
    for q in (-1, 1): _chain(bm, (q * .30, -.14, .10), (q * .20, -.30, -.30), 6, .044)
    for q in (-1, 1): _put(bm, _T(0, -.315, -.31) @ _rot('X', 24) @ _rot('Y', q * -9), lambda: (A._box(bm, (q * .125, 0, 0), (.25, .32, .030), A.WD, 0, .006), A._box(bm, (q * .118, 0, .030), (.22, .29, .032), A.PA, 0, .005), [A._box(bm, (q * .118, -.10 + .05 * k, .048), (.16, .010, .004), A.DK, 0) for k in range(5)]))
    return _scrap('nm_chaincape', bm)


def nm_t_chainfence(s):
    """땅에서 솟는 사슬 담 한 줄: 밑동이 원점, +X로 뻗는다(길이 7 m). 말뚝 넷과 겹으로 건 사슬."""
    bm = bmesh.new(); X = (.25, 2.4, 4.6, 6.75)
    for k, x in enumerate(X): _tube(bm, [(-.3, .085), (1.0 + .12 * (k % 2), .07), (1.12 + .12 * (k % 2), .11), (1.22 + .12 * (k % 2), .02)], A.IR, 6, (x, 0)); _hoop(bm, .075, .115, .84, .92, RU, 12, (x, 0)); _hoop(bm, .08, .12, .30, .38, RU, 12, (x, 0))
    for a, b in zip(X, X[1:]):
        for z, g in ((.90, .20), (.62, .16), (.34, .12)): _chain(bm, (a, 0, z), (b, 0, z), 9, .125, g)
        _tag(bm, _T((a + b) / 2, -.03, .72), .20, .28)
    return _scrap('nm_t_chainfence', bm)


def nm_t_tag(s):
    """땅에 박히는 값표: 쇠꼬챙이 위에 큰 쇠판."""
    bm = bmesh.new(); _tube(bm, [(-.25, .012), (0, .032), (.55, .032)], A.IR, 8); A._box(bm, (0, 0, .82), (.40, .045, .56), A.IR, 0, .016); A._box(bm, (0, 0, 1.14), (.18, .04, .12), A.IR, 0, .012)
    _put(bm, _T(0, 0, 1.13) @ _rot('X', 90), lambda: _hoop(bm, .028, .052, -.032, .032, A.GG, 14))
    for q in (-1, 1):
        for k in range(4): A._box(bm, (-.03 * (k % 2), q * .026, .98 - .105 * k), (.28 - .06 * (k % 2), .012, .034), A.GG, 0)
    return _scrap('nm_t_tag', bm)


MAKERS = [f for n, f in list(globals().items()) if n.startswith("nm_") and callable(f)]
