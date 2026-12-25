"""우두머리급의 다섯째 기술에 쓰는 것 둘(nm_t_*, g1.3.814) — named_kit.makers()가 더한다.

소금 기둥(소금에 전 이마가 발을 굴러 세우고 들이받아 깬다. 원점은 땅) · 등가시(잿빛 갈기가 털어 꽂는다. 원점은 한가운데).
좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

from named_gear import _put
from named_kit import A, V, _beam, _rot, _scrap, _T


def nm_t_saltpost(s):
    """땅에서 밀려 올라온 소금 결정: 모난 기둥 여럿이 한 뿌리에서 벌어지고, 밑동에 흙덩이가 딸려 나왔다."""
    bm = bmesh.new(); rng = random.Random(s)
    _put(bm, _rot('Z', 12), lambda: _beam(bm, (0, 0, -.3), (.05, .03, 2.05), .46, .42, A.AL))
    _put(bm, _T(.05, .03, 2.0) @ _rot('Z', 40) @ _rot('X', 14), lambda: _beam(bm, (0, 0, -.1), (0, 0, .22), .30, .28, A.AL))
    for k in range(7):
        a = math.tau * k / 7 + rng.uniform(-.25, .25); h = rng.uniform(.7, 1.45); r = rng.uniform(.20, .32); w = rng.uniform(.18, .30)
        _beam(bm, (math.cos(a) * r, math.sin(a) * r, -.25), (math.cos(a) * (r + h * .30), math.sin(a) * (r + h * .30), h), w, w * rng.uniform(.75, 1.0), A.AL if k % 3 else A.RS)
    for k in range(9):
        a = math.tau * k / 9 + rng.uniform(-.2, .2); r = rng.uniform(.34, .5)
        A.K2._rock(bm, rng, V(math.cos(a) * r, math.sin(a) * r, .02), V(rng.uniform(.14, .26), rng.uniform(.12, .22), rng.uniform(.10, .2)), A.RS)
    return _scrap('nm_t_saltpost', bm)


def nm_t_spine(s):
    """짐승 등에 돋았던 뼈가시: 활처럼 휘어 끝이 뾰족하고, 뿌리에 털가죽이 뜯겨 붙어 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    path = [(-.52 + .16 * i, 0, .16 * math.sin(i / 7 * math.pi)) for i in range(8)]
    for i in range(7):
        w = .092 * (1 - i / 7.4); _beam(bm, path[i], path[i + 1], w, w * .8, A.WA)
    for k in range(6):
        a = math.tau * k / 6; _beam(bm, (-.50, math.cos(a) * .04, math.sin(a) * .04), (-.66 + rng.uniform(-.06, .04), math.cos(a) * .10, math.sin(a) * .10), .05, .012, A.CL)
    return _scrap('nm_t_spine', bm)


MAKERS = [nm_t_saltpost, nm_t_spine]
