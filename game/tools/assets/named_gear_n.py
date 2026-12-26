"""짐승과 등의 넷째 기술이 던지는 것 셋(nm_t_*, g1.3.803) — named_kit.makers()가 더한다.

묻어 둔 뼈(들판 끝의 굶주림이 파내 문다) · 언 유리 추(서리 등이 떨군다) · 포자 씨(부푼 포자등이 날린다).
좌표는 named_gear.py · named_kit.py 첫머리. 셋 다 던지는 것이라 원점이 한가운데다."""
from __future__ import annotations

import math
import random

import bmesh

from named_gear import _put
from named_gear_c import _bone
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _T, _tube


def nm_t_oldbone(s):
    """땅에 묻어 두었던 큰 짐승의 넓적다리뼈: 한쪽 끝은 부러졌고, 마른 힘줄과 흙이 붙어 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    _bone(bm, (-.42, 0, 0), (.30, .03, .02), .066)
    for y in (-.045, .05): _put(bm, _T(-.46, y, .01) @ _rot('Y', 90), lambda: _tube(bm, [(-.05, .02), (-.02, .058), (.05, .060), (.09, .03)], A.WA, 12))      # 두 갈래 관절
    for k in range(5): a = math.tau * k / 5; _beam(bm, (.28, .03 + math.cos(a) * .03, .02 + math.sin(a) * .03), (.40 + rng.uniform(-.05, .06), .03 + math.cos(a) * .035, .02 + math.sin(a) * .035), .028, .018, A.WA)   # 부러진 끝
    for x, d in ((-.34, -.16), (-.05, -.13), (.16, -.20)): _beam(bm, (x, .02, -.03), (x + .05, .06, d), .034, .009, A.CL)                                     # 마른 힘줄
    for k in range(4): x = rng.uniform(-.36, .2); A.K2._rock(bm, rng, V(x, rng.uniform(-.03, .03), .055), V(.07, .06, .04), A.RS)
    return _scrap('nm_t_oldbone', bm)


def nm_t_icedrop(s):
    """서리 등 둘레에 늘어진 유리 추: 녹슨 고리에 매달린 채 얼음이 아래로 길게 자랐다. 뾰족한 쪽이 아래(-z)."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.52, .008), (-.30, .062), (-.02, .115), (.16, .135), (.24, .07)], A.LC, 6)
    for a in (40, 165, 280): _put(bm, _rot('Z', a) @ _T(.085, 0, .02) @ _rot('Y', 8), lambda: _tube(bm, [(-.30 - rng.uniform(0, .1), .006), (-.10, .034), (.12, .045)], A.LC, 6))
    _hoop(bm, .10, .155, .15, .20, RU, 12); _tube(bm, [(.20, .09), (.27, .05), (.29, .02)], RU, 12)
    _put(bm, _T(0, 0, .335) @ _rot('X', 90), lambda: _hoop(bm, .030, .052, -.012, .012, RU, 12))
    return _scrap('nm_t_icedrop', bm)


def nm_t_spore(s):
    """포자 씨: 주름진 껍질이 네 갈래로 벌어져 속이 비치고, 위로 뻗은 털이 바람을 탄다."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.12, .02), (-.05, .085), (.03, .095), (.09, .05), (.11, .01)], A.LC, 12)
    for k in range(4):
        _put(bm, _rot('Z', 90 * k + rng.uniform(-8, 8)), lambda: (_beam(bm, (.03, 0, -.17), (.13, 0, -.04), .13, .022, A.WX), _beam(bm, (.13, 0, -.04), (.15, 0, .10), .10, .018, A.WX)))
    for k in range(9):
        a = math.tau * k / 9; r = rng.uniform(.16, .26); _beam(bm, (math.cos(a) * .03, math.sin(a) * .03, .09), (math.cos(a) * r, math.sin(a) * r, .34 + rng.uniform(-.05, .05)), .010, .006, A.PA)
    return _scrap('nm_t_spore', bm)


MAKERS = [nm_t_oldbone, nm_t_icedrop, nm_t_spore]
