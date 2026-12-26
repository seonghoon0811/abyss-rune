"""빛 결정 숲의 피리 부는 이벤: 머리(nm_c_*)·든 것(nm_h_*)·등에 진 것(nm_*) — named_kit.makers()가 맨 뒤에 더한다(앞의 씨앗 번호가 밀리지 않게).

좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix

from named_gear import _put
from named_kit import A, V, _beam, _rot, _scrap, _straps, _T, _tube


def _hoop(bm, r0, r1, z0, z1, mat, n): A._hoop(bm, r0, r1, z0, z1, mat, n, (0, 0))   # 끈은 가늘어 모를 줄인다


def nm_c_wolfhood(s):
    """피리 부는 이벤: 딸을 문 늑대의 가죽을 머리째 벗겨 썼다. 주둥이가 이마를 덮고, 목덜미 털이 어깨와 등으로 흘러내린다."""
    bm = bmesh.new(); rng = random.Random(s)
    A.K2._loft(bm, [[V(math.cos(a) * w, y, z + math.sin(a) * h) for a in (math.tau * k / 14 for k in range(14))] for y, z, w, h in ((.20, .02, .10, .12), (.14, .07, .165, .16), (.02, .10, .175, .165), (-.09, .13, .150, .125), (-.17, .145, .098, .078), (-.27, .135, .070, .056), (-.35, .122, .050, .040), (-.37, .118, .030, .022))], A.WD, True, True)
    for q in (-1, 1):
        A.K2._loft(bm, [[V(q * (.10 + .05 * t) + math.cos(a) * .052 * (1 - t), .03 + .05 * t + math.sin(a) * .022 * (1 - t), .22 + .17 * t) for a in (math.tau * k / 8 for k in range(8))] for t in (0, .35, .7, .97)], A.CL, True, True)
        _put(bm, _T(q * .075, -.155, .19) @ _rot('Y', q * 40), lambda: _tube(bm, [(-.012, .018), (.012, .022)], A.DK, 10))
        for k in range(6): y = -.34 + .035 * k; _tube(bm, [(.045 + .004 * k, .001), (.085 + .004 * k, .009)], A.WA, 6, (q * (.036 + .008 * k), y))   # 이마에 늘어진 윗니
        for k in range(3): _beam(bm, (q * .15, -.02 + .05 * k, .02), (q * (.17 + .02 * k), -.05 + .06 * k, -.26 - .03 * k), .06, .016, A.CL)   # 볼에 늘어진 앞다리 가죽
    for ring, (r, z, n, L) in enumerate(((.17, .14, 13, .22), (.19, .02, 15, .28), (.21, -.09, 17, .34))):   # 목덜미에서 등으로 흐르는 털 세 겹
        for k in range(n):
            a = math.radians(-8 + 196 * (k + .5 * (ring % 2)) / (n - 1)) if n > 1 else 0
            x, y = math.cos(a) * r, .02 + math.sin(a) * r * .95; l = L * rng.uniform(.75, 1.25)
            _beam(bm, (x, y, z), (x * (1.5 + .3 * ring) + rng.uniform(-.03, .03), y * (1.35 + .22 * ring) + .04, z - l), .062, .02, A.WD if rng.random() < .62 else A.CL)
    return _scrap('nm_c_wolfhood', bm)


def nm_h_bonepipe(s):
    """피리 부는 이벤: 짐승 다리뼈 셋을 이어 만든 긴 피리. 손구멍 여섯, 이은 자리에 가죽을 감았고 끝은 뿔 나팔로 벌어진다. 자루 뒤쪽 끝이 부는 자리."""
    bm = bmesh.new(); W = A.WA
    _tube(bm, [(-.40, .012), (-.39, .020), (-.33, .017), (-.30, .030), (-.27, .036), (-.10, .025), (.10, .026), (.24, .040), (.27, .042)], W, 14)
    _tube(bm, [(.27, .042), (.32, .032), (.50, .028), (.62, .034), (.70, .046), (.73, .046)], W, 14)
    pts = [V(0, .10 * t * t, .72 + .50 * t) for t in (k / 8 for k in range(9))]
    A.K2._loft(bm, [[p + V(math.cos(a) * r, math.sin(a) * r, 0) for a in (math.tau * k / 16 for k in range(16))] for p, r in zip(pts, (.044, .046, .050, .057, .067, .081, .100, .126, .150))], W, True, False)
    A.K2._loft(bm, [[p + V(math.cos(a) * r, math.sin(a) * r, 0) for a in (math.tau * k / 16 for k in range(15, -1, -1))] for p, r in zip(pts[4:], (.050, .064, .084, .110, .140))], A.DK, True, False)
    for z in (-.285, .255, .285, .71, .745): _hoop(bm, .036, .054, z - .016, z + .016, A.WD, 14)
    for k in range(6): _put(bm, _T(0, -.026, -.02 + .085 * k + (.05 if k > 2 else 0)) @ _rot('X', 90), lambda: _tube(bm, [(-.008, .010), (.008, .012)], A.DK, 10))
    for k, z in enumerate((.42, .47, .52)): A._box(bm, (0, -.031, z), (.030 - .006 * k, .010, .014), A.GG, 0)      # 뼈에 박은 룬 조각 셋
    for q, l in ((-.02, .30), (.02, .22)): _beam(bm, (q, .04, .70), (q * 3, .07, .70 - l), .022, .008, A.WD)       # 매듭 끈
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, -.33))      # 손구멍을 쥐면 부는 자리가 입에 닿는다
    return _scrap('nm_h_bonepipe', bm)


def nm_halters(s):
    """이벤이 등에 진 굴레 걸이: 휜 나뭇가지 틀에 가죽 굴레가 겹겹이 걸렸다. 고리마다 룬을 박은 이마판이 달려 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1):
        pts = [V(q * .07, .20, -.52), V(q * .15, .24, .06), V(q * .24, .27, .46), V(q * .40, .27, .62), V(q * .54, .25, .52)]
        for i, (p, e) in enumerate(zip(pts, pts[1:])): A.C._beam(bm, p, e, .062 - .008 * i, .056 - .007 * i, A.WD)
        for k, (x, z, r) in enumerate(((.20, .34, .12), (.34, .55, .135), (.50, .54, .115))):
            c = V(q * x, .31 + .03 * (k % 2), z - r - .05 - .05 * (k % 3)); tilt = rng.uniform(-14, 14)
            _beam(bm, (q * x, .27, z), (c.x, c.y, c.z + r * 1.25), .026, .012, A.WD)
            _put(bm, _T(c.x, c.y, c.z) @ _rot('Y', tilt) @ _rot('X', 90) @ Matrix.Diagonal((.86, 1.3, 1, 1)), lambda: _hoop(bm, r - .008, r + .010, -.022, .022, A.WD, 9))           # 콧등에서 목으로 도는 끈
            _put(bm, _T(c.x, c.y - .012, c.z - .02) @ _rot('Y', tilt + 90) @ _rot('X', 90), lambda: _hoop(bm, r * .52, r * .62, -.018, .018, A.WD, 7))
            _put(bm, _T(c.x, c.y + .028, c.z + r * .72) @ _rot('Y', tilt), lambda: (A._box(bm, (0, 0, 0), (.062, .016, .088), A.IR), A._box(bm, (0, .011, 0), (.022, .010, .052), A.GG, 0)))
            for g in range(2): _beam(bm, (c.x + q * .02 * g, c.y, c.z - r * 1.25), (c.x + q * (.03 + .05 * g), c.y + .01, c.z - r * 1.25 - rng.uniform(.14, .34)), .020, .009, A.WD)  # 고삐 끝
    _beam(bm, (-.30, .25, .30), (.30, .25, .30), .045, .045, A.WD); _beam(bm, (-.13, .23, -.28), (.13, .23, -.28), .045, .045, A.WD)
    _put(bm, _T(0, .30, -.12) @ _rot('Y', 90), lambda: _tube(bm, [(-.25, .02), (-.23, .085), (0, .10), (.23, .085), (.25, .02)], A.CL, 14))   # 둘둘 만 담요
    for x in (-.12, .12): _put(bm, _T(x, .30, -.12) @ _rot('Y', 90), lambda: _hoop(bm, .095, .108, -.014, .014, A.WD, 16))
    _straps(bm)
    return _scrap('nm_halters', bm)


MAKERS = [f for n, f in list(globals().items()) if n.startswith("nm_") and callable(f)]
