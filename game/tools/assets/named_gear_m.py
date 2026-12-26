"""이름만 빌려 서 있던 자리의 적 다섯이 쓴 것(nm_c_*)·든 것(nm_h_*·nm_o_*)·진 것(nm_*)·던지는 것(nm_t_*, g1.3.758) — named_kit.makers()가 더한다.

균열을 지키는 그림자(세로로 트인 두건·긴 갈고리·꺼진 등을 단 멍에) · 결정에 먹힌 사냥꾼(이마를 뚫은 결정·결정이 된 활·매가 앉은 횃대) ·
탐식 여왕벌(큰 턱·침·날개 넷과 배) · 번호를 부르는 파수장(번호 얼굴판·호명봉·명부·번호패 판) · 수직갱을 떠받치는 자(갱 모자·갱목·주춧돌).
좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix

from named_gear import _put
from named_gear_e import _strip
from named_kit import A, RU, V, _beam, _hoop, _links, _rot, _scrap, _straps, _T, _tube


def _chain(bm, pts, w0, w1, mat, flat=1.0):
    """점들을 잇는 굽은 살: 굵기가 w0에서 w1로 준다."""
    n = len(pts) - 1
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        w = w0 + (w1 - w0) * i / max(n - 1, 1); _beam(bm, p, q, w, w * flat, mat)


def _gem(bm, p, d, length, r, core=True):
    """여섯 모 결정 하나: 어두운 겉, 속에서 새는 빛 한 줄."""
    q = V(*d).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
    _put(bm, _T(*p) @ q, lambda: _tube(bm, [(-length * .15, r * .5), (0, r), (length * .62, r * .82), (length, r * .06)], A.BK, 6))
    if core: _put(bm, _T(*p) @ q @ _rot('Z', 30), lambda: [A._box(bm, (r * .84, 0, length * z), (.012, r * .22, length * h), A.LC, 0) for z, h in ((.20, .24), (.48, .16))])


def _tally(bm, n, at, w=.016, h=.07, mat=None):
    """번호: 세로금 n개, 다섯째는 가로지른다. at = 판 앞면의 자리, 면은 -Y."""
    m = A.GG if mat is None else mat
    for i in range(min(n, 4)): A._box(bm, (at[0] + (i - 1.5) * w * 1.9, at[1], at[2]), (w * .8, .008, h), m, 0)
    if n >= 5: _beam(bm, (at[0] - w * 3.8, at[1] - .003, at[2] - h * .42), (at[0] + w * 3.8, at[1] - .003, at[2] + h * .42), w * .8, .008, m)


# ------------------------------------------------------------------ 균열을 지키는 그림자

def nm_c_slithood(s):
    """세로로 트인 두건: 어깨까지 덮는 재투성이 두건이 이마 앞으로 깊이 드리우고, 그 그늘 속에 위아래로 길게 갈라진 검은 판 하나."""
    bm = bmesh.new(); rng = random.Random(s); G = A.GC
    _tube(bm, [(-.10, .200), (.04, .205), (.14, .175), (.21, .105), (.235, .02)], G, 16, (0, .035))
    for k in range(11):   # 앞이 트인 두건 자락
        a = math.radians(-90 + 40 + 28 * k); x, y = math.cos(a), math.sin(a)
        _strip(bm, rng, (x * .205, y * .200 + .035, .02), .34 + .16 * rng.random(), .135, G, math.degrees(a) + 90, -9)
    for q in (-1, 1):   # 얼굴 옆으로 접힌 가장자리
        _chain(bm, [(q * .02, -.235, .205), (q * .115, -.215, .13), (q * .165, -.165, .0), (q * .175, -.13, -.16), (q * .14, -.13, -.30)], .060, .050, G, .55)
        A._box(bm, (q * .056, -.150, .0), (.080, .022, .30), A.BK, q * .30, .010)
    _chain(bm, [(0, -.10, .245), (0, -.20, .235), (0, -.285, .175)], .120, .040, G, .5)
    A._box(bm, (0, -.150, .0), (.028, .012, .30), A.DK, 0); A._box(bm, (0, -.156, .01), (.008, .010, .20), A.GG, 0)
    return _scrap('nm_c_slithood', bm)


def nm_h_shadehook(s):
    """긴 갈고리: 물에 삭은 자루 끝에 안으로 휜 넓은 날, 그 밑에 되잡는 작은 갈고리. 자루에는 그을린 천을 감았다."""
    bm = bmesh.new(); rng = random.Random(s)
    P = [(rng.uniform(-.008, .008), rng.uniform(-.008, .008), -.70 + .17 * k) for k in range(12)]
    _chain(bm, P, .046, .040, A.WD)
    for z in (-.08, .06, .44, .86): _hoop(bm, .020, .036, z - .025, z + .025, A.GC if z < .3 else RU, 10)
    top = V(0, 0, 1.14)
    _tube(bm, [(1.02, .030), (1.08, .046), (1.16, .046), (1.22, .018)], A.IR, 10)
    H = [top + V(0, -.26 * math.sin(t) * 1.25, .27 - .30 * math.cos(t) + .06 * t) for t in [math.radians(a) for a in (-8, 24, 56, 88, 120, 150)]]
    for i, (p, q) in enumerate(zip(H, H[1:])): _beam(bm, p, q, .026, .115 - .019 * i, A.IR); _beam(bm, p + V(.015, 0, 0), q + V(.015, 0, 0), .006, .030, A.CD)
    _chain(bm, [(0, .0, 1.02), (0, .10, 1.00), (0, .16, .92), (0, .13, .85)], .032, .014, RU)
    for k in range(3): _strip(bm, rng, (.02 * (k - 1), .02, .98 - .05 * k), .26 + .06 * k, .05, A.GC, 60 * k, 3)
    return _scrap('nm_h_shadehook', bm)


def _dead_lamp(bm, h=.24, r=.07):
    """꺼진 등: 네 살 틀, 깨진 유리 자리는 비었고 심지만 남았다. 고리에서 매달려 밑으로."""
    _hoop(bm, .010, .024, -.012, .012, A.IR, 8); _tube(bm, [(-.05, r * 1.15), (-.02, r * .3)], RU, 6); _tube(bm, [(-h - .03, r * .9), (-h, r * 1.1)], RU, 6)
    for k in range(4): a = math.tau * k / 4 + .5; _beam(bm, (math.cos(a) * r, math.sin(a) * r, -.05), (math.cos(a) * r, math.sin(a) * r, -h), .014, .014, A.IR)
    _tube(bm, [(-h, r * .34), (-h + .07, r * .26), (-h + .09, .006)], A.WX, 8)


def nm_cracklamps(s):
    """꺼진 등을 단 멍에: 등에 세운 휜 장대 둘에 꺼진 등 일곱이 매달렸다. 하나만 바닥에 실금 같은 빛이 남았다."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1):
        P = [(q * .12, .20, -.40), (q * .16, .24, .10), (q * .26, .28, .48), (q * .46, .28, .76), (q * .70, .22, .84), (q * .86, .14, .74)]
        _chain(bm, P, .055, .026, A.WD)
        for z in (-.20, .14): _hoop(bm, .030, .048, z - .02, z + .02, A.GC, 10, (q * .15, .23))
        for i, (x, y, z) in enumerate(((.42, .28, .70), (.62, .24, .81), (.86, .14, .73))):
            n = (5, 3, 2)[i]; p = _links(bm, rng, V(q * x, y, z), n, .034); _put(bm, _T(*p) @ _rot('Z', rng.uniform(0, 90)) @ _rot('X', rng.uniform(-7, 7)), lambda: _dead_lamp(bm, .22 + .04 * (i == 0), .075 - .008 * i))
    _beam(bm, (-.26, .26, .30), (.26, .26, .30), .05, .05, A.WD); _beam(bm, (-.20, .24, -.26), (.20, .24, -.26), .045, .045, A.WD)
    p = _links(bm, rng, V(0, .30, .30), 3, .034); _put(bm, _T(*p), lambda: (_dead_lamp(bm, .30, .10), _tube(bm, [(-.295, .06), (-.280, .05)], A.LC, 8)))
    for k in range(5): _strip(bm, rng, (-.20 + .10 * k, .27, .28), .34 + .10 * (k % 2), .11, A.GC, 0, 4)
    _straps(bm, A.GC)
    return _scrap('nm_cracklamps', bm)


def nm_t_shade(s):
    """일어선 그림자: 갈고리를 치켜든 사람 모양의 새까만 덩어리. 발밑이 찢어져 바닥으로 스민다. 밑이 z=0, 앞이 -Y."""
    bm = bmesh.new(); rng = random.Random(s); D = A.DK
    _tube(bm, [(0, .44), (.05, .34), (.30, .24), (.80, .22), (1.15, .27), (1.42, .25), (1.55, .10)], D, 12)
    _put(bm, _T(0, -.06, 1.68), lambda: _tube(bm, [(-.16, .10), (-.04, .15), (.08, .14), (.20, .05), (.32, .01)], D, 12))
    _chain(bm, [(-.22, 0, 1.40), (-.40, -.06, 1.70), (-.34, -.18, 2.02)], .13, .08, D); _chain(bm, [(.22, 0, 1.40), (.42, -.14, 1.24), (.40, -.40, 1.16)], .12, .06, D)
    _chain(bm, [(-.30, .34, 1.55), (-.36, -.44, 2.40)], .055, .055, D)
    _chain(bm, [(-.36, -.44, 2.40), (-.36, -.74, 2.46), (-.36, -.92, 2.28), (-.36, -.90, 2.04), (-.36, -.76, 1.92)], .13, .03, D, .4)
    for k in range(11): a = math.tau * k / 11; r = .36 + rng.uniform(0, .10); _beam(bm, (math.cos(a) * .30, math.sin(a) * .30, .06), (math.cos(a) * (r + .34), math.sin(a) * (r + .34), .012), .13, .03, D)
    A._box(bm, (0, -.200, 1.70), (.016, .012, .20), A.GG, 0)
    return _scrap('nm_t_shade', bm)


# ------------------------------------------------------------------ 결정에 먹힌 사냥꾼

def nm_c_crysbrow(s):
    """이마를 뚫은 결정: 챙 넓은 사냥 두건 위로 결정 다섯이 비스듬히 솟았고, 한쪽 눈은 결정이 덮었다. 깃 두 가닥."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.02, .175), (.06, .185), (.14, .150), (.20, .06)], A.WD, 14, (0, .01))
    for k in range(18):
        a = math.tau * k / 18; d = V(math.cos(a), math.sin(a), 0); w = .15 if math.sin(a) < -.3 else .09
        _beam(bm, d * .17 + V(0, .01, .02), d * (.18 + w) + V(0, .01, -.03 - .02 * abs(d.x)), .078, .014, A.WD)
    _hoop(bm, .182, .198, .02, .055, A.CL, 16)
    for (x, y, z), d, l, r in (((.09, -.12, .08), (.50, -.45, .9), .34, .046), ((.02, -.05, .17), (.15, .10, 1), .30, .040), ((.14, .0, .10), (1, .10, .7), .28, .038), ((.05, .10, .15), (.4, .8, .8), .24, .034), ((-.06, .02, .18), (-.5, .25, 1), .18, .028)): _gem(bm, (x, y, z), d, l, r)
    _gem(bm, (.075, -.165, -.01), (.35, -.9, .25), .11, .040); _gem(bm, (.12, -.14, -.07), (.8, -.6, -.3), .10, .030, False)
    for q in (0, 1): _put(bm, _T(-.15, .07 + .05 * q, .06) @ _rot('Y', -34 - 12 * q) @ _rot('X', -22), lambda: [A._box(bm, (0, 0, .05 + .055 * k), (.012, .050 - .006 * k, .060), A.PA if k % 2 else A.CL, 0) for k in range(6)])
    for k in range(3): _strip(bm, rng, (-.12 + .10 * k, .17, .0), .24, .11, A.CL, 0, 5)
    return _scrap('nm_c_crysbrow', bm)


def nm_h_crysbow(s):
    """결정이 된 활: 줌은 아직 나무, 위아래 고자는 여섯 모 결정으로 자라 굽었고 바깥으로 가시가 돋았다. 시위는 빛의 실."""
    bm = bmesh.new()
    _tube(bm, [(-.15, .026), (-.09, .034), (.09, .034), (.15, .026)], A.WD, 10); _hoop(bm, .030, .042, -.07, .07, A.CL, 12)
    for q in (-1, 1):
        P = [V(0, 0, q * .14), V(0, -.09, q * .34), V(0, -.12, q * .56), V(0, -.04, q * .78), V(0, .12, q * .94)]
        for i, (p, n) in enumerate(zip(P, P[1:])): _gem(bm, p, n - p, (n - p).length * 1.12, .058 - .009 * i, i < 3)
        _hoop(bm, .034, .052, q * .15 - .02, q * .15 + .02, A.IR, 12)
        for p, d, l in ((P[1], (0, -1, q * .5), .17), (P[2], (.3, -1, q * .8), .20), (P[2], (-.5, -.7, q * .2), .12), (P[3], (0, -.8, q), .13)): _gem(bm, p, d, l, .026, False)
        _beam(bm, P[4], (0, .15, 0), .009, .009, A.LC)
    return _scrap('nm_h_crysbow', bm)


def _hawk(bm, spread):
    """매: 몸이 원점, 머리가 -Y. spread 0 = 앉음, 1 = 활짝."""
    _put(bm, _rot('X', 58 if spread < .5 else 90), lambda: _tube(bm, [(-.20, .012), (-.12, .055), (.0, .085), (.11, .070), (.17, .045)], A.CL, 12))
    hd = V(0, -.10, .135) if spread < .5 else V(0, -.20, .015)
    _put(bm, _T(*hd), lambda: _tube(bm, [(-.05, .030), (0, .052), (.04, .036), (.055, .01)], A.CL, 10)); _beam(bm, hd + V(0, -.04, .0), hd + V(0, -.095, -.030), .024, .024, A.GG)
    for q in (-1, 1):
        A._box(bm, tuple(hd + V(q * .040, -.030, .010)), (.010, .014, .012), A.LC, 0)
        if spread < .5:
            for k in range(5): _beam(bm, (q * .080, -.02 + .02 * k, .07 - .02 * k), (q * .060, .14 + .035 * k, -.13 - .025 * k), .040, .012, A.CL if k % 2 else A.WD)
        else:
            _beam(bm, (q * .05, -.08, .02), (q * .36, -.14, .07), .060, .026, A.CL); _beam(bm, (q * .36, -.14, .07), (q * .62, .0, .05), .048, .020, A.CL)
            for k in range(9): r = .10 + .062 * k; _beam(bm, (q * r, -.09 + .015 * max(k - 5, 0), .03 + .004 * k), (q * (r + .03 + .020 * k), .17 + .010 * k - .022 * max(k - 6, 0), .01), .062, .010, A.WD if k % 2 else A.PA)
    for k in range(5): a = (k - 2) * .16; _beam(bm, (0, .12, -.08 if spread < .5 else 0), (math.sin(a) * .2, .32, -.24 if spread < .5 else 0), .034, .010, A.PA if k % 2 else A.WD)
    _gem(bm, (.03, .04, .06), (.5, .4, 1), .14, .026)


def nm_hawkstand(s):
    """매가 앉은 횃대: 왼 어깨 위로 솟은 가죽 감은 횃대에 매 한 마리, 오른쪽엔 결정 화살이 든 화살통, 등에는 결정이 뼈처럼 돋았다."""
    bm = bmesh.new(); rng = random.Random(s)
    _chain(bm, [(.10, .20, -.34), (.18, .24, .08), (.34, .18, .40), (.40, .08, .52)], .055, .040, A.WD); _beam(bm, (.24, .08, .52), (.56, .08, .54), .050, .050, A.WD); _hoop(bm, 0, .036, -.02, .02, A.CL, 8, (.40, .08))
    _put(bm, _T(.40, .10, .66) @ _rot('Z', 14), lambda: _hawk(bm, 0))
    for q in (-1, 1): _beam(bm, (.40 + q * .035, .08, .60), (.40 + q * .035, .06, .54), .018, .018, A.GG)
    p = _links(bm, rng, V(.52, .08, .52), 4, .026)
    def quiver():
        _tube(bm, [(-.34, .070), (-.32, .085), (.22, .100), (.25, .106)], A.WD, 12, (0, 0), True, False); _hoop(bm, .096, .112, .16, .21, RU, 12); _hoop(bm, .084, .100, -.26, -.22, RU, 12)
        for k in range(6): a = math.tau * k / 6; x, y = math.cos(a) * .052, math.sin(a) * .052; _beam(bm, (x, y, .1), (x * 1.3, y * 1.3, .40 + .03 * (k % 3)), .014, .014, A.WD); _gem(bm, (x * 1.3, y * 1.3, .40 + .03 * (k % 3)), (x, y, .5), .12, .020, k % 2 == 0)
    _put(bm, _T(-.24, .32, .06) @ _rot('Y', -24), quiver)
    for k in range(5): z = -.24 + .15 * k; _gem(bm, (.0 + .04 * (-1) ** k, .24, z), (.4 * (-1) ** k, 1, .35), .20 + .05 * (k % 3), .046, k % 2 == 1)
    _straps(bm, A.WD)
    return _scrap('nm_hawkstand', bm)


def nm_t_hawk(s):
    """내리꽂는 매: 날개를 활짝 편 채, 등에 결정 하나."""
    bm = bmesh.new(); _hawk(bm, 1)
    for v in bm.verts: v.co *= 1.55
    return _scrap('nm_t_hawk', bm)


def nm_t_crystrap(s):
    """결정 덫: 톱니 달린 쇠테 가운데서 결정 다섯이 벌어져 있다. 밑이 z=0."""
    bm = bmesh.new()
    _hoop(bm, .30, .38, .0, .05, RU, 16); _hoop(bm, .0, .10, .0, .06, A.IR, 8)
    for k in range(12): a = math.tau * k / 12; d = V(math.cos(a), math.sin(a), 0); _beam(bm, d * .34 + V(0, 0, .04), d * .30 + V(0, 0, .19), .045, .018, A.IR)
    for k in range(4): a = math.tau * k / 4; _beam(bm, (0, 0, .025), (math.cos(a) * .34, math.sin(a) * .34, .025), .035, .025, A.IR)
    for k in range(5): a = math.tau * k / 5 + .3; _gem(bm, (math.cos(a) * .07, math.sin(a) * .07, .06), (math.cos(a) * .7, math.sin(a) * .7, 1), .34 + .06 * (k % 2), .055)
    return _scrap('nm_t_crystrap', bm)


def nm_t_crysarrow(s):
    """떨어져 박힌 결정 화살: 거꾸로 선 살대, 밑에서 결정이 터져 나왔다. 밑이 z=0."""
    bm = bmesh.new(); _beam(bm, (0, 0, .1), (.05, .03, 1.45), .035, .035, A.WD)
    for k in range(3): _put(bm, _T(.045, .028, 1.24) @ _rot('Z', 120 * k), lambda: A._box(bm, (.06, 0, 0), (.10, .010, .28), A.PA, 0))
    _gem(bm, (0, 0, .02), (.05, .03, 1), .62, .09)
    for k in range(6): a = math.tau * k / 6; _gem(bm, (math.cos(a) * .08, math.sin(a) * .08, 0), (math.cos(a), math.sin(a), .9 + .3 * (k % 2)), .34 + .10 * (k % 2), .06, k % 2 == 0)
    return _scrap('nm_t_crysarrow', bm)


# ------------------------------------------------------------------ 탐식 여왕벌

def nm_c_queenjaw(s):
    """큰 턱: 얼굴을 덮은 반질한 껍질에 겹눈 둘, 아래로 벌어진 집게턱, 뒤로 휜 더듬이, 정수리엔 밀랍 방이 왕관처럼 자랐다."""
    bm = bmesh.new()
    _tube(bm, [(-.10, .120), (-.04, .165), (.07, .178), (.15, .130), (.19, .05)], A.BK, 16, (0, .0))
    for q in (-1, 1):
        _put(bm, _T(q * .125, -.105, .045) @ _rot('Z', q * 40) @ _rot('X', 82), lambda: (_tube(bm, [(-.02, .066), (.02, .062), (.045, .040), (.055, .01)], A.LC, 12), _hoop(bm, .058, .076, -.02, .012, A.GG, 12)))
        _chain(bm, [(q * .10, -.13, -.07), (q * .155, -.215, -.12), (q * .125, -.285, -.18), (q * .035, -.310, -.21)], .058, .018, A.GG)
        for k in range(3): _beam(bm, (q * (.140 - .025 * k), -.235 - .025 * k, -.135 - .022 * k), (q * (.085 - .02 * k), -.235 - .02 * k, -.135 - .022 * k), .020, .014, A.BK)
        _chain(bm, [(q * .05, -.12, .15), (q * .11, -.16, .30), (q * .20, -.06, .42), (q * .28, .10, .44)], .022, .010, A.BK)
    for k in range(7):
        a = math.radians(-90 + 51 * k); x, y = math.cos(a) * .105, math.sin(a) * .105 + .02; h = .10 + .05 * (k % 3)
        _hoop(bm, .028, .044, .12, .16 + h, A.WX, 6, (x, y)); _tube(bm, [(.12, .028), (.13 + h * .5, .028)], A.LC if k % 3 == 1 else A.DK, 6, (x, y))
    for k in range(4): _hoop(bm, .13 - .012 * k, .152 - .012 * k, -.14 - .035 * k, -.115 - .035 * k, A.GG if k % 2 else A.BK, 14, (0, .03))
    return _scrap('nm_c_queenjaw', bm)


def nm_h_queensting(s):
    """침: 마디 셋이 겹친 노란 껍질 자루에서 길게 뽑힌 검은 침. 옆으로 되꺾인 미늘, 끝에 맺힌 한 방울."""
    bm = bmesh.new()
    _tube(bm, [(-.36, .018), (-.30, .038), (-.10, .030), (.10, .032)], A.WD, 10); _hoop(bm, .028, .042, -.07, .07, A.CL, 12)
    for k in range(4): z = .10 + .10 * k; _tube(bm, [(z, .046 + .012 * k), (z + .06, .074 - .004 * k), (z + .12, .050)], A.GG if k % 2 == 0 else A.BK, 12)
    _tube(bm, [(.48, .050), (.62, .040), (1.05, .022), (1.38, .003)], A.BK, 8)
    for k in range(5):
        for q in (-1, 1): z = .68 + .12 * k; r = .036 - .005 * k; _beam(bm, (q * r, 0, z), (q * (r + .055 - .006 * k), 0, z - .075), .020, .012, A.GG)
    _tube(bm, [(1.34, .006), (1.385, .018), (1.43, .003)], A.LC, 8)
    return _scrap('nm_h_queensting', bm)


def nm_queenwings(s):
    """날개와 배: 등에서 네 장의 삭은 날개가 비스듬히 뻗고, 허리 뒤로는 마디 여섯의 부푼 배가 늘어졌다. 배의 옆구리마다 알이 비친다."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1):
        for z0, up, L, W in ((.26, 38, 1.05, .26), (.10, 4, .80, .21)):
            m = _T(q * .08, .20, z0) @ _rot('Z', q * 26) @ _rot('Y', -q * up)
            def wing():
                n = 7; rows = [(L * k / n, W * math.sin(math.pi * min(.16 + .80 * k / n, 1.0)) ** .7) for k in range(n + 1)]
                for (x0, w0), (x1, w1) in zip(rows, rows[1:]):
                    _beam(bm, (q * x0, 0, w0 * .35), (q * x1, 0, w1 * .35), .020, .024, A.BK)          # 앞 가장자리
                    _beam(bm, (q * x0, 0, -w0 * .65), (q * x1, 0, -w1 * .65), .010, .010, A.BK)
                    A._box(bm, (q * (x0 + x1) / 2, 0, -(w0 + w1) * .075), (x1 - x0, .005, (w0 + w1) * .5), A.PA, 0)   # 막
                    _beam(bm, (q * x0, -.004, w0 * .35), (q * x1, -.004, -w1 * .5), .008, .008, A.BK)
            _put(bm, m, wing)
    P = [V(0, .20, -.20), V(0, .34, -.30), V(0, .50, -.44), V(0, .64, -.62), V(0, .72, -.84), V(0, .72, -1.04), V(0, .64, -1.20)]
    R = (.12, .19, .24, .25, .20, .13)
    for k, (p, q) in enumerate(zip(P, P[1:])):
        d = (q - p); m = _T(*p) @ d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4(); L = d.length; r = R[k]
        _put(bm, m, lambda: (_tube(bm, [(-.03, r * .72), (L * .25, r), (L * .85, r * .96), (L * 1.12, r * .78)], A.GG if k % 2 == 0 else A.BK, 18), _hoop(bm, r * .95, r * 1.03, L * .80, L * .92, A.BK if k % 2 == 0 else A.GG, 18)))
        if 0 < k < 5:
            for a in (20, 160, 200, 340): _put(bm, m @ _rot('Z', a + rng.uniform(-9, 9)) @ _T(r * .96, 0, L * .5) @ _rot('Y', 90), lambda: _tube(bm, [(-.01, .040), (.012, .030), (.02, .008)], A.LC, 6))
    _put(bm, _T(*P[-1]), lambda: _chain(bm, [(0, 0, 0), (0, -.06, -.10), (0, -.15, -.16)], .040, .008, A.BK))
    _straps(bm, A.CL)
    return _scrap('nm_queenwings', bm)


def nm_t_hivecell(s):
    """뱉은 알집: 밀랍 방 일곱이 엉긴 덩어리, 가운데서 알이 빛난다. 밑이 z=0."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(7):
        a = math.tau * k / 6; x, y = (0, 0) if k == 6 else (math.cos(a) * .20, math.sin(a) * .20); h = .26 + rng.uniform(0, .14) + .10 * (k == 6)
        _hoop(bm, .070, .108, .0, h, A.WX, 6, (x, y)); _tube(bm, [(.02, .070), (h * .72, .070)], A.DK, 6, (x, y))
        if k % 2 == 0: _put(bm, _T(x, y, h * .80), lambda: _tube(bm, [(-.06, .02), (0, .052), (.05, .040), (.075, .008)], A.LC, 10))
    for k in range(8): a = rng.uniform(0, math.tau); _beam(bm, (math.cos(a) * .24, math.sin(a) * .24, .05), (math.cos(a) * .46, math.sin(a) * .46, .012), .07, .024, A.WX)
    return _scrap('nm_t_hivecell', bm)


# ------------------------------------------------------------------ 번호를 부르는 파수장

def nm_c_numface(s):
    """번호 얼굴판: 얼굴 없는 네모판에 세로금 다섯(그의 번호), 입 자리엔 뚫린 구멍 줄. 정수리에 번호를 부르는 작은 종 셋."""
    bm = bmesh.new()
    _tube(bm, [(-.14, .165), (-.06, .180), (.07, .176), (.15, .13), (.19, .04)], A.IR, 10)
    _put(bm, _T(0, -.185, .01), lambda: (A._box(bm, (0, 0, 0), (.27, .030, .34), A.AL, 0, .016), A._box(bm, (0, -.016, .165), (.30, .036, .030), RU, 0, .008), A._box(bm, (0, -.016, -.165), (.24, .036, .030), RU, 0, .008)))
    _tally(bm, 5, (0, -.205, .055), .024, .13, A.DK)
    for k in range(5): A._box(bm, (-.072 + .036 * k, -.203, -.085), (.016, .010, .038), A.DK, 0)
    for q in (-1, 1): _beam(bm, (q * .15, -.15, .10), (q * .16, .10, .05), .040, .024, RU); _put(bm, _T(q * .150, -.18, .15) @ _rot('X', 90), lambda: _tube(bm, [(0, .018), (.012, .012)], A.GG, 8))
    _beam(bm, (-.15, 0, .30), (.15, 0, .30), .024, .024, A.IR)
    for q in (-1, 1): _beam(bm, (q * .13, 0, .14), (q * .13, 0, .30), .022, .022, A.IR)
    for x, r in ((-.085, .034), (0, .046), (.085, .034)): _tube(bm, [(.215 - r * .6, r), (.225 - r * .4, r * .92), (.262, r * .5), (.284, r * .15)], A.GG, 12, (x, 0))
    return _scrap('nm_c_numface', bm)


def nm_h_rollrod(s):
    """호명봉: 긴 쇠봉의 머리에 네모 틀, 틀 안에 번호패 여덟이 꿰여 흔들린다. 끝은 바닥을 찍는 무거운 굽."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.74, .055), (-.70, .066), (-.62, .060), (-.58, .026), (1.04, .024)], A.IR, 10); _hoop(bm, .022, .038, -.10, .10, A.CL, 12)
    for z in (-.40, .34, .62): _hoop(bm, .022, .040, z - .02, z + .02, A.GG, 10)
    z0, z1, w = 1.00, 1.46, .17
    for q in (-1, 1): _beam(bm, (q * w, 0, z0), (q * w, 0, z1), .040, .045, A.AL)
    for z in (z0, z1): _beam(bm, (-w - .03, 0, z), (w + .03, 0, z), .050, .055, A.AL)
    _tube(bm, [(z1 + .02, .040), (z1 + .06, .058), (z1 + .12, .010)], A.GG, 6)
    for r, z in enumerate((z1 - .07, z1 - .25)):
        _beam(bm, (-w, 0, z), (w, 0, z), .014, .014, RU)
        for k in range(4): _put(bm, _T(-.114 + .076 * k, 0, z) @ _rot('X', rng.uniform(-16, 16)), lambda: (A._box(bm, (0, 0, -.075), (.062, .012, .12), A.AL if (k + r) % 2 else RU, 0, .005), _tally(bm, k + 1 + 2 * r, (0, -.009, -.080), .010, .055, A.DK)))
    return _scrap('nm_h_rollrod', bm)


def nm_o_rollbook(s):
    """명부: 팔뚝만 한 두꺼운 책, 쇠 모서리. 펼친 낱장에 이름 줄마다 번호, 줄이 그어진 것이 더 많다. 면은 -Y."""
    bm = bmesh.new(); rng = random.Random(s)
    A._box(bm, (0, .015, .06), (.44, .030, .54), A.WD, 0, .010); A._box(bm, (0, -.020, .06), (.40, .050, .50), A.PA, 0, .006)
    for x in (-.21, .21):
        for z in (-.20, .32): A._box(bm, (x, -.005, z), (.055, .075, .055), RU, 0, .008)
    _beam(bm, (0, .034, -.20), (0, .034, .32), .06, .024, RU)
    for k in range(9):
        z = .27 - .052 * k; w = rng.uniform(.12, .20); A._box(bm, (-.02 + w / 2 - .08, -.047, z), (w, .005, .014), A.DK, 0); A._box(bm, (-.155, -.047, z), (.030, .005, .022), A.DK, 0)
        if k % 3: _beam(bm, (-.18, -.050, z), (.16, -.050, z + .006), .008, .004, RU)
    for k in range(3): _strip(bm, rng, (-.10 + .10 * k, -.02, -.19), .16 + .05 * k, .05, A.PA, 0, 3, A.DK)
    _beam(bm, (-.10, .05, .02), (.10, .05, .02), .05, .024, A.CL)
    return _scrap('nm_o_rollbook', bm)


def nm_numrack(s):
    """번호패 판: 등에 진 큰 걸이판에 번호패가 다섯 줄. 뒤집혀 걸린 것(없는 사람)이 더 많고, 빈 못도 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    for x in (-.40, .40): _beam(bm, (x, .24, -.46), (x, .26, .78), .060, .055, A.IR)
    for z in (-.44, .80): _beam(bm, (-.44, .25, z), (.44, .25, z), .055, .065, A.IR)
    for k in range(6): A._box(bm, (-.32 + .128 * k, .255, .17), (.122, .030, 1.18), A.WD, 0, .006)
    for r in range(5):
        z = .68 - .245 * r; _beam(bm, (-.38, .30, z), (.38, .30, z), .018, .018, RU)
        for k in range(6):
            x = -.32 + .128 * k; u = rng.random()
            if u < .14: _beam(bm, (x, .28, z), (x, .33, z + .012), .012, .012, A.IR); continue
            _put(bm, _T(x, .315, z) @ _rot('Z', 180) @ _rot('Y', rng.uniform(-9, 9)) @ _rot('X', rng.uniform(-6, 2)), lambda: (A._box(bm, (0, 0, -.095), (.098, .014, .160), A.AL if u < .5 else RU, 0, .006), u < .5 and _tally(bm, (r * 6 + k) % 5 + 1, (0, -.011, -.10), .014, .075, A.DK)))
    _put(bm, _T(0, .26, .86), lambda: (_tube(bm, [(-.03, .085), (.0, .080), (.09, .050), (.13, .012)], A.GG, 14), _beam(bm, (0, 0, .12), (0, 0, .20), .03, .03, A.IR)))
    for q in (-1, 1): _links(bm, rng, V(q * .44, .26, -.44), 4, .036)
    _straps(bm, A.IR)
    return _scrap('nm_numrack', bm)


def nm_t_numplate(s):
    """던져 박는 번호패: 모서리로 땅에 꽂힌 쇠판, 세로금 넷과 가로지른 하나, 끊긴 고리. 밑이 z=0."""
    bm = bmesh.new(); rng = random.Random(s)
    def plate():
        A._box(bm, (0, 0, .46), (.52, .060, .80), A.AL, 0, .022); A._box(bm, (0, 0, .88), (.56, .080, .060), RU, 0, .012)
        _tally(bm, 5, (0, -.036, .48), .055, .36, A.DK); _put(bm, _rot('Z', 180), lambda: _tally(bm, 5, (0, -.036, .48), .055, .36, A.DK)); _put(bm, _T(0, 0, .98) @ _rot('X', 90), lambda: _hoop(bm, .050, .090, -.022, .022, A.IR, 12))
    _put(bm, _rot('Y', 9), plate)
    for k in range(7): a = math.tau * k / 7; _beam(bm, (math.cos(a) * .10, math.sin(a) * .10, .05), (math.cos(a) * (.34 + rng.random() * .12), math.sin(a) * .34, .01), .10, .05, A.RS)
    return _scrap('nm_t_numplate', bm)


# ------------------------------------------------------------------ 수직갱을 떠받치는 자

def nm_c_pitcap(s):
    """갱 모자: 찌그러진 쇠모자, 이마에 다 탄 초 꽂이. 정수리는 돌에 눌려 납작하고, 목덜미엔 어깨받이로 접은 천."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.02, .200), (.0, .215), (.03, .178), (.10, .168), (.145, .120), (.150, .02)], RU, 14); _hoop(bm, .172, .184, .035, .060, A.IR, 14)
    for a in (30, 100, 200, 300): d = V(math.cos(math.radians(a)), math.sin(math.radians(a)), 0); _beam(bm, d * .10 + V(0, 0, .146), d * .19 + V(0, 0, .03), .030, .014, A.IR)
    A._box(bm, (0, -.185, .065), (.080, .040, .060), A.IR, 0, .008); _tube(bm, [(.085, .030), (.13, .026), (.145, .012)], A.WX, 10, (0, -.200)); _beam(bm, (0, -.20, .14), (.006, -.20, .17), .006, .006, A.DK)
    for k in range(4): x = -.026 + .018 * k; _beam(bm, (x, -.222, .10), (x, -.224, .10 - .03 - .02 * (k % 3)), .012, .008, A.WX)
    for k in range(3): _put(bm, _T(0, .16, -.11 - .045 * k) @ _rot('Y', 90 + rng.uniform(-4, 4)), lambda: _tube(bm, [(-.20, .03), (-.14, .050), (.14, .050), (.20, .03)], A.CL if k % 2 else A.GC, 10))
    return _scrap('nm_c_pitcap', bm)


def nm_h_pitprop(s):
    """갱목: 사람 키만 한 통나무 기둥, 양 끝에 쇠테, 머리에는 천장을 받치던 가로 쐐기. 깊이마다 새긴 금과 끼인 돌."""
    bm = bmesh.new(); rng = random.Random(s)
    P = [(-.86, .086), (-.82, .096), (-.40, .090), (-.10, .066), (.10, .064), (.50, .092), (1.02, .100), (1.06, .090)]
    _tube(bm, P, A.WD, 12)
    for z in (-.78, -.44, .46, .98): _hoop(bm, .088, .110, z - .035, z + .035, RU, 14)
    _hoop(bm, .060, .076, -.09, .09, A.CL, 12)
    A._box(bm, (0, 0, 1.12), (.46, .20, .12), A.WD, 0, .016); A._box(bm, (0, 0, 1.19), (.40, .17, .035), RU, 0, .008)
    for q in (-1, 1): _beam(bm, (q * .07, 0, .80), (q * .19, 0, 1.08), .050, .060, A.WD); _put(bm, _T(q * .16, 0, 1.13), lambda: A._box(bm, (0, -.105, 0), (.034, .018, .034), A.IR, 0))
    for k in range(6): _put(bm, _rot('Z', 20), lambda: A._box(bm, (0, -.094, .56 + .060 * k), (.10 if k % 3 == 0 else .06, .010, .012), A.DK, 0))
    for k in range(3): a = rng.uniform(0, math.tau); _put(bm, _T(math.cos(a) * .08, math.sin(a) * .08, -.64 + .10 * k), lambda: A._box(bm, (0, 0, 0), (.08, .07, .09), A.RS, a, .012))
    return _scrap('nm_h_pitprop', bm)


def nm_basestone(s):
    """주춧돌: 등을 다 덮는 네모난 큰 돌. 윗면엔 부러진 기둥 밑동과 천장에서 묻어온 흙, 옆면엔 무게를 받치는 룬 금. 밧줄로 몸에 묶였다."""
    bm = bmesh.new(); rng = random.Random(s)
    def slab():
        A._box(bm, (0, 0, 0), (1.10, .44, .86), A.ST, 0, .035); A._box(bm, (0, .03, .47), (.94, .40, .12), A.ST, 0, .03); A._box(bm, (0, .03, -.46), (.96, .38, .09), A.ST, 0, .03)
        for x in (-.36, 0, .36): A._box(bm, (x, .226, .0), (.040, .012, .62), A.DK, 0); A._box(bm, (x, .231, .0), (.014, .010, .50), A.GG, 0)
        for z in (-.24, .24): A._box(bm, (0, .226, z), (.80, .012, .034), A.DK, 0)
        for x, h in ((-.26, .34), (.30, .20)): _tube(bm, [(.52, .115), (.52 + h, .105), (.56 + h, .05)], A.WD, 10, (x, .03)); _hoop(bm, .110, .130, .56, .61, RU, 12, (x, .03))
        for k in range(12): _put(bm, _T(rng.uniform(-.46, .46), rng.uniform(-.12, .18), .55) @ _rot('Z', rng.uniform(0, 90)) @ _rot('X', rng.uniform(-20, 20)), lambda: A._box(bm, (0, 0, 0), (rng.uniform(.08, .20), rng.uniform(.08, .16), rng.uniform(.06, .13)), A.RS, 0, .014))
        for x in (-.40, .40):
            for p, q in zip(((x, -.24, .50), (x, .24, .55), (x, .25, -.50)), ((x, .24, .55), (x, .25, -.50), (x, -.24, -.50))): _beam(bm, p, q, .050, .050, A.CL)
    _put(bm, _T(0, .40, .16) @ _rot('X', -24) @ Matrix.Diagonal((.84, .80, .80, 1)), slab)
    for q in (-1, 1): _chain(bm, [(q * .40, .24, .60), (q * .26, .02, .30), (q * .17, -.14, .12), (q * .20, -.06, -.14), (q * .38, .20, -.26)], .062, .052, A.CL)
    return _scrap('nm_basestone', bm)



# ------------------------------------------------------------------ 잿빛 왕 오슬란의 문 넷(FoeRules doors, 놓기 = src/view/doors_view.gd)
def nm_t_kingframe(s):
    """돌 문틀: 닳은 문설주 둘과 무거운 인방, 밟혀 가운데가 꺼진 문턱. 설주에는 지나간 사람을 센 금, 인방에는 문지기의 룬 홈."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1):
        for k, z in enumerate((.28, .84, 1.40, 1.96)):
            A._box(bm, (q * 1.20, rng.uniform(-.015, .015), z), (.36 + rng.uniform(-.02, .02), .44, .55), A.ST, q * rng.uniform(-.02, .02), .035)
        A._box(bm, (q * 1.20, 0, .07), (.50, .58, .16), A.ST, 0, .03)
        for k in range(9): A._box(bm, (q * 1.20 + rng.uniform(-.10, .10), -.224, .55 + .13 * k), (.10 if k % 4 else .17, .012, .016), A.DK, 0)
        A._box(bm, (q * 1.00, 0, 1.55), (.06, .12, .10), RU, 0, .010); A._box(bm, (q * 1.00, 0, .62), (.06, .12, .10), RU, 0, .010)
        _put(bm, _T(q * 1.02, -.20, 1.16), lambda: (A._box(bm, (0, 0, 0), (.10, .16, .05), A.IR, 0, .010), A._box(bm, (0, -.075, .05), (.10, .025, .10), A.IR, 0, .006)))
    A._box(bm, (0, 0, 2.38), (2.90, .50, .34), A.ST, 0, .045); A._box(bm, (-.52, .02, 2.62), (1.30, .44, .16), A.ST, .03, .04); A._box(bm, (.72, -.01, 2.60), (.80, .40, .12), A.ST, -.05, .04)
    for x in (-.80, -.42, .0, .42, .80):
        A._box(bm, (x, -.254, 2.38), (.055, .012, .20), A.DK, 0); A._box(bm, (x + (.07 if x > 0 else -.07), -.254, 2.42), (.12, .012, .035), A.DK, 0); A._box(bm, (x, -.259, 2.36), (.018, .010, .13), A.GG, 0)
    for k in range(5): x = -.84 + .42 * k; A._box(bm, (x, 0, .035 - .012 * (2 - abs(k - 2))), (.41, .56, .08), A.ST, 0, .018)
    for k in range(6): A._box(bm, (rng.choice((-1, 1)) * rng.uniform(1.35, 1.65), rng.uniform(-.35, .35), .05), (rng.uniform(.10, .22), rng.uniform(.08, .18), .10), A.RS, rng.uniform(0, 3), .014)
    return _scrap('nm_t_kingframe', bm)


def nm_t_kingleaf(s):
    """문짝 하나: 세로 널 다섯에 쇠띠 셋, 손때 묻은 고리. 돌쩌귀가 원점이고 널은 +X로 뻗는다."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(5): A._box(bm, (.115 + .197 * k, rng.uniform(-.006, .006), 1.12 + rng.uniform(-.02, .01)), (.186, .062, 2.10), A.WD, 0, .010)
    for z in (.42, 1.16, 1.88):
        for q in (-1, 1): A._box(bm, (.50, q * .040, z), (.98, .018, .085), RU, 0, .006)
        for k in range(5): _put(bm, _T(.115 + .197 * k, -.052, z), lambda: A._box(bm, (0, 0, 0), (.034, .018, .034), A.IR, .8, .006))
    _put(bm, _T(.84, -.075, 1.02) @ _rot('X', 90), lambda: _hoop(bm, .060, .082, -.012, .012, A.IR, 12)); A._box(bm, (.84, -.050, 1.10), (.07, .02, .07), A.IR, 0, .008)
    for k in range(4): A._box(bm, (rng.uniform(.2, .9), -.036, rng.uniform(.25, .7)), (.012, .010, rng.uniform(.10, .30)), A.DK, 0)
    return _scrap('nm_t_kingleaf', bm)


def nm_t_kingbar(s):
    """문에 지르는 빗장: 가운데가 닳은 참나무 들보, 양 끝 쇠 마구리."""
    bm = bmesh.new()
    A._box(bm, (0, 0, 0), (2.36, .10, .15), A.WD, 0, .018)
    for q in (-1, 1): A._box(bm, (q * 1.12, 0, 0), (.13, .118, .168), RU, 0, .010); A._box(bm, (q * .55, 0, 0), (.06, .112, .160), A.IR, 0, .006)
    return _scrap('nm_t_kingbar', bm)


# ------------------------------------------------------------------ 문서 지키는 파수장이 감싸는 문서함(FoeRules case, 놓기 = src/view/case_view.gd)
def nm_t_deedcase(s):
    """보루 문서함: 쇠모서리를 두른 서랍장. 서랍마다 이름표가 붙었고, 뒤지다 만 서랍 넷이 빠져나와 낱장이 넘친다. 위에는 묶지 못한 두루마리."""
    bm = bmesh.new(); rng = random.Random(s)
    A._box(bm, (0, .03, .06), (1.26, .62, .12), A.WD, 0, .014); A._box(bm, (0, .05, .92), (1.16, .50, 1.62), A.DK, 0, .010)
    for q in (-1, 1):
        A._box(bm, (q * .60, .02, .93), (.07, .60, 1.70), A.WD, 0, .012); A._box(bm, (q * .612, -.262, .93), (.075, .045, 1.72), RU, 0, .008)
        for z in (.22, .93, 1.64): A._box(bm, (q * .642, .02, z), (.018, .58, .07), RU, 0, .005)
    A._box(bm, (0, .02, 1.80), (1.34, .66, .10), A.WD, 0, .016); A._box(bm, (0, -.30, 1.80), (1.30, .022, .05), RU, 0, .005)
    out = {(0, 1): .26, (2, 0): .34, (3, 2): .20, (1, 3): .30}
    for c in range(3):
        for r in range(5):
            x, z, o = (c - 1) * .372, .30 + .312 * r, out.get((c, r), 0) or out.get((r, c), 0)
            A._box(bm, (x, -.215 - o, z), (.352, .035, .290), A.WD, 0, .008); A._box(bm, (x, -.236 - o, z + .06), (.15, .010, .07), A.PA, rng.uniform(-.03, .03)); A._box(bm, (x, -.245 - o, z - .05), (.10, .024, .024), A.IR, 0, .006)
            if o:
                for q in (-1, 1): A._box(bm, (x + q * .165, -.20 - o / 2, z - .02), (.016, o, .22), A.WD, 0)
                A._box(bm, (x, -.20 - o / 2, z - .12), (.33, o, .016), A.WD, 0)
                for k in range(7): _put(bm, _T(x + rng.uniform(-.09, .09), -.20 - o * rng.uniform(.2, .95), z + .03 + .01 * k) @ _rot('X', rng.uniform(-28, 28)) @ _rot('Z', rng.uniform(-14, 14)), lambda: A._box(bm, (0, 0, 0), (.20, .006, .25), A.PA if k % 3 else A.CL, 0))
    for k in range(5): _beam(bm, (-.42 + .19 * k, -.12 + .05 * (k % 2), 1.90), (-.34 + .19 * k, .24, 1.90 + .02 * (k % 3)), .075, .075, A.PA if k % 2 else A.CL)
    A._box(bm, (.44, -.02, 1.93), (.26, .34, .14), A.CL, .2, .02)
    for k in range(9): a = rng.uniform(0, 6.28); r = rng.uniform(.45, .95); _put(bm, _T(math.cos(a) * r, -.25 + math.sin(a) * r * .7, .012 + .002 * k), lambda: A._box(bm, (0, 0, 0), (.20, .27, .004), A.PA if k % 3 else A.CL, rng.uniform(0, 3)))
    return _scrap('nm_t_deedcase', bm)


# ------------------------------------------------------------------ 공방의 파수병 제7호가 까는 번호판 셋(FoeRules ticket, 놓기 = src/view/ticket_view.gd)
def _ticket(name, n, s):
    """바닥에서 올라오는 여덟모 번호판: 쇠테를 두른 돌판에 굵은 금 n개, 둘레에는 줄 선 이들이 밟아 닳은 발자리와 눈금."""
    bm = bmesh.new(); rng = random.Random(s)
    _put(bm, _rot('Z', 22.5), lambda: (A._tube(bm, [(0, 1.02), (.08, 1.02), (.10, .98)], RU, 8), A._tube(bm, [(.02, .93), (.115, .93), (.125, .915)], A.ST, 8)))
    for k in range(16):
        a = math.tau * k / 16; _put(bm, _rot('Z', math.degrees(a)), lambda: A._box(bm, (.80, 0, .127), (.09 if k % 2 else .15, .022, .008), A.DK, 0))
    for k in range(8):
        a = math.tau * k / 8; _put(bm, _rot('Z', math.degrees(a)), lambda: A._box(bm, (.965, 0, .105), (.05, .05, .03), A.IR, .78, .008))
    for k in range(n):
        x = (k - (n - 1) / 2) * .34
        A._box(bm, (x, 0, .126), (.150, .98, .012), A.DK, rng.uniform(-.03, .03)); A._box(bm, (x, 0, .131), (.070, .88, .010), A.GG, 0, .003)
        for q in (-1, 1): A._box(bm, (x, q * .47, .131), (.21, .05, .010), A.DK, 0)
    return _scrap(name, bm)


def nm_t_ticket1(s): return _ticket('nm_t_ticket1', 1, s)
def nm_t_ticket2(s): return _ticket('nm_t_ticket2', 2, s)
def nm_t_ticket3(s): return _ticket('nm_t_ticket3', 3, s)


MAKERS = [nm_c_slithood, nm_h_shadehook, nm_cracklamps, nm_t_shade, nm_c_crysbrow, nm_h_crysbow, nm_hawkstand, nm_t_hawk, nm_t_crystrap, nm_t_crysarrow, nm_c_queenjaw, nm_h_queensting, nm_queenwings, nm_t_hivecell,
          nm_c_numface, nm_h_rollrod, nm_o_rollbook, nm_numrack, nm_t_numplate, nm_c_pitcap, nm_h_pitprop, nm_basestone,
          nm_t_kingframe, nm_t_kingleaf, nm_t_kingbar, nm_t_deedcase,
          nm_t_ticket1, nm_t_ticket2, nm_t_ticket3]
