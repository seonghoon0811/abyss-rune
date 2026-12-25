"""사슬 왕 가르드의 머리(nm_c_*)·든 것(nm_h_*)·등에 진 것(nm_*) — named_kit.makers()가 맨 뒤에 더한다(앞의 씨앗 번호가 밀리지 않게).

좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_gear import _put, _shaft
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _straps, _T, _tube


def nm_c_goldjaw(s):
    """사슬 왕: 이마와 뒤통수를 감싼 쇠띠, 턱을 덮은 받이에 금니가 한 줄로 박혔다. 목덜미엔 두꺼운 털깃."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(.045, .150), (.115, .148), (.165, .118), (.195, .070), (.205, .02)], A.IR, 18)
    _hoop(bm, .148, .166, .035, .075, RU, 20)
    for k in range(5):
        a = math.radians(-50 + 25 * k); _beam(bm, (math.sin(a) * .155, -math.cos(a) * .155, .06), (math.sin(a) * .185, -math.cos(a) * .185, .165), .036, .014, A.GG)
    # 턱받이와 금니
    A.K2._loft(bm, [[V(math.sin(a) * r, -math.cos(a) * r - .01, z) for a in (math.radians(-88 + 22 * k) for k in range(9))] + [V(math.sin(a) * (r - .022), -math.cos(a) * (r - .022) - .01, z) for a in (math.radians(88 - 22 * k) for k in range(9))]
                    for z, r in ((-.165, .095), (-.12, .142), (-.055, .152))], A.IR, True, True)
    for k in range(8):
        a = math.radians(-46 + 13.2 * k); A._box(bm, (math.sin(a) * .158, -math.cos(a) * .158 - .01, -.046), (.026, .018, .042), A.GG, 0, .004)
    for q in (-1, 1): _beam(bm, (q * .152, -.01, -.06), (q * .152, .0, .05), .03, .014, RU)
    # 털깃: 귀 밑에서 뒤로 두르는 뭉치
    for k in range(26):
        a = math.radians(62 + 236 * k / 25); r = .225 + rng.uniform(-.012, .012)
        p = V(math.sin(a) * r, -math.cos(a) * r + .02, -.17 + rng.uniform(-.02, .02)); d = V(math.sin(a) * .10, -math.cos(a) * .10, -.075 + rng.uniform(-.03, .03))
        A.C._beam(bm, p - d * .5, p + d, .085, .06, A.CL)
    return _scrap('nm_c_goldjaw', bm)


def nm_h_brandpole(s):
    """낙인 장대: 끝에 네모난 도장쇠, 그 밑 고리에서 굵은 사슬이 자루를 감고 내려온다."""
    bm = bmesh.new(); rng = random.Random(s)
    _shaft(bm, -.78, 1.02, A.WD, .027)
    for z in (-.78, -.2, .62, .96): _tube(bm, [(z, .036), (z + .05, .036)], A.IR, 10)
    A.K2._loft(bm, [[V(x * .03, y * .03, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z in (1.0, 1.14)], A.IR, True, True)
    A._box(bm, (0, 0, 1.2), (.30, .22, .11), A.IR, 0, .012)
    for x in (-.09, 0, .09): A._box(bm, (x, 0, 1.268), (.03, .17, .035), RU, 0, .003)      # 도장 면의 돋을새김
    A._box(bm, (0, .075, 1.268), (.25, .025, .035), RU, 0, .003)
    _put(bm, _T(0, -.05, .93) @ _rot('X', 80), lambda: _hoop(bm, .05, .078, -.014, .014, A.IR, 14))
    # 자루를 감은 사슬
    n = 26; P = [V(math.cos(.62 * k) * .062, math.sin(.62 * k) * .062, .88 - .046 * k) for k in range(n)]
    for k, (p, q) in enumerate(zip(P, P[1:])): A.C._beam(bm, p, q, .056 if k % 2 else .024, .024 if k % 2 else .056, A.IR)
    N._links(bm, rng, V(.0, -.10, .88), 7, .06)
    return _scrap('nm_h_brandpole', bm)


def nm_chaindrum(s):
    """등에 가로로 진 사슬 타래: 굵은 사슬을 감은 북과 손잡이, 옆구리로 흘러내린 두 가닥, 북 밑에 끈으로 묶은 장부 셋."""
    bm = bmesh.new(); rng = random.Random(s)
    def drum():
        _tube(bm, [(-.33, .06), (.33, .06)], RU, 12)
        for q in (-1, 1): _tube(bm, [(q * .28 - .02, .205), (q * .28 + .02, .205)], A.DK, 16); _hoop(bm, .19, .22, q * .28 - .028, q * .28 + .028, RU, 18)
        for k in range(8):   # 녹슨 사슬이 겹겹이 감겨 북 가운데가 불룩하다
            z = -.225 + .064 * k; g = .17 + .035 * math.sin(math.pi * (k + .5) / 8)
            _hoop(bm, .12, g + rng.uniform(-.008, .014), z - .029, z + .029, A.IR if k % 3 == 1 else RU, 14)
        _beam(bm, (0, 0, .33), (.0, .14, .35), .032, .028, A.IR); _beam(bm, (0, .14, .32), (0, .14, .44), .028, .028, A.CL)
    _put(bm, _T(0, .31, .14) @ _rot('Y', 90), drum)
    for x, n in ((-.21, 9), (.16, 12)): N._links(bm, rng, V(x, .49, .08), n, .07)
    for k, (z, w) in enumerate(((-.26, .34), (-.335, .38), (-.41, .33))): A._box(bm, (.02 * (k - 1), .285, z), (w, .23, .062), A.CL if k % 2 else RU, 0, .008); A._box(bm, (.02 * (k - 1), .285 + .012, z), (w - .03, .225, .042), A.WA, 0)
    _beam(bm, (-.08, .41, -.45), (-.08, .41, -.21), .03, .012, A.WD); _beam(bm, (.08, .41, -.45), (.08, .41, -.21), .03, .012, A.WD)
    _straps(bm, A.IR)
    return _scrap('nm_chaindrum', bm)


MAKERS = [nm_c_goldjaw, nm_h_brandpole, nm_chaindrum]
