"""던전과 균열 깊은 곳의 이름 있는 적 넷의 머리(nm_c_*)·든 것(nm_h_*)·등에 진 것(nm_*, g1.3.563) — named_kit.makers()가 더한다.

「갱도의 마지막 광부」와 「뒤틀린 순례자 엘다」가 두 층씩 되풀이해 서 있던 자리를 저마다 다른 이로 채운다. 좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_gear import _brim, _put, _shaft
from named_gear_b import _spin
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _straps, _T, _tube


def _bone(bm, p, q, r):
    """마른 뼈 하나: 가운데가 가늘고 두 끝마디가 굵다."""
    p, q = V(*p), V(*q); d = q - p; m = d.to_track_quat('Z', 'Y').to_matrix().to_4x4(); m.translation = p; h = d.length
    _put(bm, m, lambda: _tube(bm, [(-r * .7, r * .5), (0, r * 1.15), (h * .14, r * .8), (h * .5, r * .58), (h * .86, r * .8), (h, r * 1.15), (h + r * .7, r * .5)], A.WA, 10))


# ------------------------------------------------------------------ 곡괭이를 놓지 못한 톨: 파던 벽이 몸에 붙었다

def nm_c_crust(s):
    """얼굴 왼쪽을 삼킨 암벽과 그 속에 눌린 갱모."""
    bm = bmesh.new(); rng = random.Random(s); _brim(bm, .13, .20, .07, RU, .02); _tube(bm, [(.06, .145), (.16, .13), (.22, .06), (.23, .02)], RU, 16)
    for p, d in (((.12, -.06, -.02), (.20, .24, .30)), ((.17, .02, .16), (.20, .24, .24)), ((.10, -.13, .10), (.15, .10, .17)), ((.20, .05, -.16), (.16, .20, .18)), ((.13, .10, .27), (.13, .14, .15))): A.K2._rock(bm, rng, V(*p), V(*d), A.RS)
    for p, q in (((.17, -.06, .24), (.30, -.16, .46)), ((.22, .04, .2), (.44, .06, .36)), ((.10, .06, .3), (.12, .14, .52))): _beam(bm, p, q, .055, .055, A.BK)
    _put(bm, _T(-.09, -.13, .15) @ _rot('X', 72), lambda: (_tube(bm, [(-.04, .045), (.03, .062), (.06, .07)], A.IR, 14), _tube(bm, [(.05, .05), (.06, .05)], A.LC, 14)))
    return _scrap('nm_c_crust', bm)


def nm_h_greatpick(s):
    """팔 길이의 두 배쯤 되는 곡괭이. 한쪽 날에 벽 덩이가 박힌 채 빠지지 않는다."""
    bm = bmesh.new(); rng = random.Random(s); _shaft(bm, -.5, 1.02, A.WD, .03); A._box(bm, (0, 0, .98), (.10, .15, .17), A.IR, 0, .012)
    for q in (-1, 1):
        pts = [(.05, 1.0, .055), (.26, .985, .05), (.46, .93, .038), (.64, .82, .014)]
        for (y0, z0, w0), (y1, z1, w1) in zip(pts, pts[1:]): A.K2._loft(bm, [[V(x * w, q * y, z + t * w * 1.3) for x, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, z, w in ((y0, z0, w0), (y1, z1, w1))], A.IR, True, True)
    for p, d in (((0, .50, .90), (.26, .22, .26)), ((.07, .44, 1.02), (.16, .18, .16)), ((-.08, .58, .80), (.15, .16, .15))): A.K2._rock(bm, rng, V(*p), V(*d), A.RS)
    for z in (-.32, .0, .32): _hoop(bm, .028, .045, z - .03, z + .03, A.CL if z else A.IR, 12)
    return _scrap('nm_h_greatpick', bm)


def nm_wallslab(s):
    """등에서 떨어지지 않는 갱도 벽 한 조각과 그것을 받치던 버팀목 둘."""
    bm = bmesh.new(); rng = random.Random(s); rings = []
    # 버팀목 사이를 꽉 채운 암벽 한 덩이: 층마다 둘레가 들쭉날쭉하고 아래는 부러져 나갔다
    for z, x0, x1, y0, y1 in ((-.52, -.10, .16, .24, .32), (-.44, -.27, .30, .20, .37), (-.22, -.34, .33, .17, .42), (.02, -.36, .35, .17, .38), (.24, -.35, .37, .18, .43), (.46, -.38, .36, .20, .39), (.64, -.36, .38, .22, .40), (.74, -.30, .33, .25, .36)):
        j = lambda w=.022: rng.uniform(-w, w); m = (x0 + x1) / 2; w = x1 - x0
        rings.append([V(x0 + j(), (y0 + y1) / 2 + j(), z + j()), V(m - w * .28 + j(.04), y0 + j(), z + j(.03)), V(m + w * .24 + j(.04), y0 + j(), z + j(.03)), V(x1 + j(), (y0 + y1) / 2 + j(), z + j()), V(m + w * .30 + j(.05), y1 + j(.03), z + j(.03)), V(m + j(.06), y1 + .04 + j(.03), z + j(.03)), V(m - w * .30 + j(.05), y1 + j(.03), z + j(.03))])
    A.K2._loft(bm, rings, A.RS)
    for x, z, w in ((-.17, -.26, .44), (.17, -.12, .40), (-.08, .12, .46), (.18, .32, .42), (-.20, .44, .38), (.04, .60, .40)): A.K2._rock(bm, rng, V(x, .38, z), V(w, .26, w * .9), A.RS)   # 앞으로 불거진 덩이(암벽에 박혔다)
    for q in (-1, 1): _beam(bm, (q * .34, .22, -.62), (q * .42, .30, .74), .10, .10, A.WD); A._box(bm, (q * .42, .30, .74), (.14, .14, .05), A.IR, 0)
    _beam(bm, (-.56, .30, .80), (.54, .30, .68), .12, .11, A.WD); _straps(bm, A.IR)
    return _scrap('nm_wallslab', bm)


# ------------------------------------------------------------------ 심지 묻는 오드: 터질 때를 귀로 듣는다

def nm_c_earhorn(s):
    """두 귀에 꽂은 쇠 나팔관과 그을린 두건."""
    bm = bmesh.new(); _tube(bm, [(-.12, .155), (.02, .16), (.13, .135), (.20, .07), (.22, .02)], A.CL, 16)
    for q, l in ((-1, 1.0), (1, .84)): _put(bm, _T(q * .12, .0, .03) @ _rot('Z', q * -14) @ _rot('Y', q * 58), lambda: _tube(bm, [(0, .04), (.10 * l, .045), (.24 * l, .07), (.36 * l, .13), (.42 * l, .19), (.43 * l, .18), (.34 * l, .10), (.2 * l, .03)], A.AL, 18, cap0=True, cap1=False))
    _beam(bm, (-.15, .0, .06), (.15, .0, .06), .05, .36, A.IR); A._box(bm, (0, -.16, .02), (.22, .03, .07), A.IR, 0, .008)
    for k in range(4): x = -.09 + .06 * k; _beam(bm, (x, .13, .02), (x * 1.5, .2, -.32 - .05 * (k % 2)), .055, .014, A.CL)
    return _scrap('nm_c_earhorn', bm)


def nm_h_tamper(s):
    """화약을 다지던 긴 쇠막대. 끝에 감은 심지가 아직 탄다."""
    bm = bmesh.new(); _shaft(bm, -.72, 1.1, A.IR, .024); _tube(bm, [(1.02, .03), (1.06, .075), (1.24, .085), (1.30, .06), (1.34, .012)], A.IR, 14)
    for k in range(5): _hoop(bm, .026, .05, .62 + .055 * k, .655 + .055 * k, A.CL, 12)
    _tube(bm, [(.92, .034), (.95, .05), (.99, .034)], A.EM, 12); _beam(bm, (0, 0, .9), (.10, .08, .72), .018, .018, A.CL); _hoop(bm, .03, .055, -.72, -.64, RU, 12)
    return _scrap('nm_h_tamper', bm)


def nm_kegs(s):
    """화약통 셋과 심지 얼레. 풀린 심지가 땅까지 늘어진다."""
    bm = bmesh.new()
    def keg(): _tube(bm, [(-.22, .12), (-.12, .155), (.12, .155), (.22, .12)], A.WD, 16); _hoop(bm, .125, .152, -.18, -.14, RU, 16); _hoop(bm, .125, .152, .14, .18, RU, 16); _tube(bm, [(.21, .03), (.25, .03)], A.IR, 8)
    for x, z, r in ((-.20, -.24, 8), (.20, -.22, -10), (0, .16, 94)): _put(bm, _T(x, .30, z) @ _rot('Y', r), keg)
    _put(bm, _T(0, .30, .46) @ _rot('Y', 90), lambda: (_tube(bm, [(-.17, .17), (-.15, .17)], A.WD, 16), _tube(bm, [(.15, .17), (.17, .17)], A.WD, 16), _tube(bm, [(-.15, .11), (.15, .11)], A.CL, 14), *[_hoop(bm, .105, .125, -.13 + .045 * k, -.10 + .045 * k, A.CL, 16) for k in range(6)]))
    pts = [(.08, .42, .42), (.22, .48, .10), (.30, .46, -.30), (.26, .50, -.72), (.34, .56, -1.02)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .024, .024, A.CL)
    _beam(bm, (-.40, .22, -.02), (.40, .22, -.02), .06, .05, A.IR); _straps(bm)
    return _scrap('nm_kegs', bm)


def nm_t_pouch(s):
    """던지는 화약 주머니와 타는 심지 끝."""
    bm = bmesh.new(); _tube(bm, [(-.24, .10), (-.18, .20), (-.02, .25), (.12, .18), (.18, .08), (.24, .12)], A.CL, 16); _hoop(bm, .075, .105, .15, .20, A.IR, 14)
    _beam(bm, (0, 0, .2), (.06, .02, .36), .03, .03, A.CL); _tube(bm, [(.34, .01), (.37, .035), (.41, .01)], A.EM, 10, (.06, .02))
    return _scrap('nm_t_pouch', bm)


# ------------------------------------------------------------------ 두 번 죽은 거구: 먼저 죽은 몸이 등에 매달려 있다

def _skull(bm, w=1.0):
    """눈 두 구멍과 벌어진 턱이 읽히는 마른 머리."""
    _tube(bm, [(-.10 * w, .07 * w), (-.03 * w, .115 * w), (.07 * w, .125 * w), (.15 * w, .09 * w), (.18 * w, .02)], A.WA, 16)
    for q in (-1, 1): A._box(bm, (q * .048 * w, -.105 * w, .03 * w), (.058 * w, .03, .055 * w), A.DK, 0); _beam(bm, (q * .075 * w, -.02, -.08 * w), (q * .055 * w, -.11 * w, -.17 * w), .03, .03, A.WA)
    A._box(bm, (0, -.115 * w, -.17 * w), (.12 * w, .035, .03), A.WA, 0); A._box(bm, (0, -.115 * w, -.045 * w), (.025, .03, .05 * w), A.DK, 0)


def nm_c_firstface(s):
    """꿰매 붙인 쇠 반쪽 얼굴과 왼쪽 목에서 솟은 먼저 죽은 머리."""
    bm = bmesh.new(); _put(bm, _T(.25, .02, .02) @ _rot('Y', 34) @ _rot('X', -8), lambda: _skull(bm, 1.15))
    _tube(bm, [(-.08, .15), (.06, .16), (.15, .125), (.21, .05), (.22, .02)], A.IR, 16, (-.02, 0)); A._box(bm, (-.07, -.16, -.02), (.13, .03, .24), A.IR, 0, .012); A._box(bm, (-.07, -.18, .02), (.07, .012, .035), A.DK, 0)
    for k in range(4): _beam(bm, (.02, -.165, -.12 + .08 * k), (.10, -.13, -.10 + .08 * k), .014, .014, A.CL)
    for k in range(3): _hoop(bm, .11 + .02 * k, .15 + .02 * k, -.22 - .045 * k, -.18 - .045 * k, A.IR, 14, (.05, .0))
    return _scrap('nm_c_firstface', bm)


def nm_h_gravestake(s):
    """되살아나지 못하게 몸에 박았던 말뚝을 뽑아 쥐었다."""
    bm = bmesh.new(); rng = random.Random(s)
    A.K2._loft(bm, [[V(math.cos(math.tau * k / 7) * r + ox, math.sin(math.tau * k / 7) * r, z) for k in range(7)] for z, r, ox in ((-.42, .05, 0), (-.1, .06, .01), (.4, .085, -.01), (.86, .11, .02), (1.22, .12, .0), (1.30, .09, .0))], A.WD, True, True)
    A.K2._loft(bm, [[V(math.cos(math.tau * k / 5) * r, math.sin(math.tau * k / 5) * r, z) for k in range(5)] for z, r in ((-.40, .06), (-.62, .04), (-.86, .004))], A.IR, True, True)
    for z, r in ((.52, .10), (.98, .125), (1.2, .13)): _hoop(bm, r - .012, r + .018, z - .035, z + .035, A.IR, 14)
    for k in range(6): a = math.tau * k / 6; _beam(bm, (math.cos(a) * .11, math.sin(a) * .11, 1.08), (math.cos(a) * .23, math.sin(a) * .23, 1.12), .03, .03, RU)
    N._links(bm, rng, V(.12, 0, .98), 6, .05); N._links(bm, rng, V(-.10, .03, .52), 4, .05)
    return _scrap('nm_h_gravestake', bm)


def nm_firstbody(s):
    """등에 매달린 먼저 죽은 몸: 드러난 갈비와 앞으로 넘어온 마른 팔 둘."""
    bm = bmesh.new(); 
    for k in range(9): _put(bm, _T(.01, .355 + .006 * k, -.62 + .125 * k), lambda: _tube(bm, [(-.045, .034), (0, .052), (.045, .034)], A.WA, 10))
    for k in range(6):
        z = -.24 + .125 * k; w = (.20, .25, .28, .29, .26, .20)[k]
        for q in (-1, 1):
            pts = [V(q * w * math.sin(t), .38 + .16 * math.cos(t) - .02 * k * 0, z - .05 * t) for t in (0, .7, 1.4, 2.1, 2.6)]
            for p, r in zip(pts, pts[1:]): A.C._beam(bm, p, r, .030, .022, A.WA)
    for q, b in ((-1, .0), (1, .10)):
        pts = [(q * .24, .36, .42), (q * .40, .16, .30 + b), (q * .30, -.16, .06 + b), (q * .20, -.24, -.14 + b)]
        for (p, r), w in zip(zip(pts, pts[1:]), (.040, .034, .028)): _bone(bm, p, r, w)
        for k in range(4): _beam(bm, pts[-1], (q * .20 - .045 + .03 * k, -.27, -.27 + b + .02 * (k % 2)), .014, .014, A.WA)
    for q in (-1, 1): _bone(bm, (q * .06, .40, -.60), (q * .20, .46, -.96), .042); _beam(bm, (q * .10, .43, -.5), (q * .26, .40, -.62), .09, .03, A.CL)
    for z in (-.40, .06): _hoop(bm, .31, .345, z - .03, z + .03, A.IR, 20, (0, .22))
    for x, w in ((-.22, .12), (.06, .16), (.25, .10)): _beam(bm, (x, .50, .30), (x * 1.2, .52, -.34 - .1 * (w > .11)), w, .012, A.CL)
    return _scrap('nm_firstbody', bm)


# ------------------------------------------------------------------ 조사대장: 돌아오지 않는 대원의 방울을 흔든다

def nm_c_surveyhat(s):
    """넓은 챙과 눈앞에 내린 유리판 셋, 뒤로 늘어뜨린 목 가리개."""
    bm = bmesh.new(); _brim(bm, .135, .36, .11, A.CL, .035); _tube(bm, [(.10, .14), (.22, .13), (.30, .09), (.32, .02)], A.CL, 18); _hoop(bm, .138, .155, .115, .165, A.GG, 18)
    for k, (x, r) in enumerate(((-.075, .062), (.07, .05), (.17, .036))): _put(bm, _T(x, -.19 - .02 * k, .02 + .03 * k) @ _rot('X', 90), lambda: (_hoop(bm, r - .004, r + .012, -.012, .012, A.GG, 16), _tube(bm, [(-.004, r - .004), (.004, r - .004)], A.LC, 16)))
    _beam(bm, (-.15, -.19, .10), (.20, -.21, .12), .018, .018, A.GG)
    for k in range(5): x = -.14 + .07 * k; _beam(bm, (x, .16, .08), (x * 1.3, .25, -.30 - .03 * (k % 2)), .075, .012, A.CL)
    return _scrap('nm_c_surveyhat', bm)


def nm_h_transit(s):
    """눈금을 새긴 측량대: 위에는 가늠 고리, 가로대 양 끝에는 추."""
    bm = bmesh.new(); A._box(bm, (0, 0, .28), (.05, .05, 1.8), A.WD, 0, .006)
    for k in range(8): A._box(bm, (0, 0, -.48 + .2 * k), (.058, .058, .10), A.AL if k % 2 else A.IR, 0)
    _put(bm, _T(0, 0, 1.36) @ _rot('X', 90), lambda: (_hoop(bm, .14, .175, -.022, .022, A.AL, 24), _hoop(bm, .05, .065, -.015, .015, A.IR, 16)))
    _beam(bm, (-.15, 0, 1.36), (.15, 0, 1.36), .012, .012, A.IR); _beam(bm, (0, 0, 1.2), (0, 0, 1.52), .012, .012, A.IR); _beam(bm, (-.30, 0, 1.10), (.30, 0, 1.10), .035, .035, A.IR)
    for q in (-1, 1): _beam(bm, (q * .29, 0, 1.1), (q * .29, 0, .86), .010, .010, A.CL); _tube(bm, [(.68, .004), (.80, .045), (.86, .03), (.88, .012)], A.IR, 12, (q * .29, 0))
    _tube(bm, [(-.98, .002), (-.80, .035), (-.62, .04)], A.IR, 10)
    return _scrap('nm_h_transit', bm)


def nm_bells(s):
    """등 위로 휘어 오른 활대에 대원 여섯의 방울, 옆구리에는 밧줄 똬리."""
    bm = bmesh.new(); P = [(math.sin(a) * .62, .30, .10 + math.cos(a) * .66) for a in [math.radians(-105 + 21 * k) for k in range(11)]]
    for p, q in zip(P, P[1:]): _beam(bm, p, q, .045, .045, A.WD)
    _beam(bm, (0, .26, -.55), (0, .30, .74), .06, .06, A.WD)
    for k in range(6):
        x, y, z = P[k * 2]; h = .10 + .05 * (k % 3); _beam(bm, (x, y, z), (x, y, z - h), .012, .012, A.CL)
        _tube(bm, [(z - h - .20, .10), (z - h - .17, .088), (z - h - .08, .07), (z - h - .02, .04), (z - h, .015)], A.AL, 16, (x, y)); _tube(bm, [(z - h - .24, .022), (z - h - .20, .022)], A.IR, 8, (x, y))
    for q, z in ((-1, -.34), (1, -.42)):
        for k in range(3): _put(bm, _T(q * .30, .24 + .04 * k, z) @ _rot('Z', q * 20) @ _rot('X', 82 + 5 * k), lambda: _hoop(bm, .13, .165, -.018, .018, A.CL, 18))
    for x, w, z in ((-.27, .17, -1.08), (-.09, .18, -1.20), (.10, .18, -1.14), (.28, .16, -1.02)): _beam(bm, (x * .7, .19, -.30), (x, .27, -.72), w, .014, A.CL); _beam(bm, (x, .27, -.70), (x * 1.25, .40, z), w * 1.1, .014, A.CL)   # 외투 뒷자락
    _straps(bm)
    return _scrap('nm_bells', bm)


MAKERS = [f for n, f in list(globals().items()) if n.startswith("nm_") and callable(f)]
