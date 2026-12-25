"""잿빛 왕 오슬란(3막 메인 「잿빛 왕」)의 머리(nm_c_*)·든 것(nm_h_*)·몸에 단 것(nm_*) — named_kit.makers()가 맨 뒤에 더한다.

서른 해 문지기였던 사람이 스스로 왕이 되었다: 관은 성문 문고리를 펴서 만들었고, 무기는 성문에 지르던 빗장, 어깨에는 문의 경첩쇠를 얹었다.
좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_gear import _put
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _T, _tube


def nm_c_knockercrown(s):
    """문고리를 펴서 만든 관: 두드려 편 쇠띠 위에 반쯤 펴진 문고리 일곱이 제각각 벌어져 섰다. 앞의 하나는 아직 고리 꼴이고 받침쇠까지 붙어 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    _hoop(bm, .168, .186, .015, .085, A.GG, 28); _hoop(bm, .166, .192, .008, .022, RU, 28); _hoop(bm, .166, .191, .078, .092, RU, 28)
    for k in range(7):
        a = math.tau * k / 7; d = V(math.sin(a), -math.cos(a), 0); t = V(math.cos(a), math.sin(a), 0)
        w = .062 if k == 0 else rng.uniform(.048, .062); h = .20 if k == 0 else rng.uniform(.13, .19); open_ = 0.0 if k == 0 else rng.uniform(.25, .6)
        base = d * .180 + V(0, 0, .095); top = d * (.200 + .02 * open_)
        # 고리의 두 다리: 아래에서 벌어져 위에서 다시 만난다. 편 고리는 한쪽 끝이 바깥으로 삐져나온다
        P = [base - t * .020, base + d * .012 - t * w + V(0, 0, h * .45), top - t * w * .62 + V(0, 0, .095 + h * .86), top + V(0, 0, .095 + h)]
        Q = [base + t * .020, base + d * .012 + t * w + V(0, 0, h * .45), top + t * w * (.62 + open_ * .9) + V(0, 0, .095 + h * (.86 + open_ * .22))]
        if k == 0: Q.append(P[-1])
        for r in (P, Q):
            for i, (u, v) in enumerate(zip(r, r[1:])): A.C._beam(bm, u, v, .026 - .003 * i, .016, A.GG)
        A.C._beam(bm, d * .176 + V(0, 0, .058), d * .198 + V(0, 0, .058), .034, .034, RU)   # 박은 못머리
    # 앞의 받침쇠
    A._box(bm, (0, -.196, .070), (.088, .014, .082), RU, 0, .006); A._box(bm, (0, -.206, .070), (.046, .014, .046), A.GG, 0, .008)
    return _scrap('nm_c_knockercrown', bm)


def nm_h_gatebeam(s):
    """성문에 지르던 빗장: 두 손으로도 버거운 각목. 쇠띠 넷, 부러져 결이 일어난 끝, 뜯겨 매달린 걸쇠와 자물쇠. 쥐는 데만 깎아 가죽을 감았다."""
    bm = bmesh.new(); rng = random.Random(s)
    A._box(bm, (0, 0, .82), (.135, .150, 1.36), A.WD, 0, .012)
    A._box(bm, (0, 0, -.62), (.120, .135, .62), A.WD, 0, .012)
    _tube(bm, [(-.34, .060), (-.26, .036), (.10, .036), (.18, .062)], A.WD, 10)
    for k in range(9): _hoop(bm, .034, .046, -.24 + .036 * k, -.212 + .036 * k, A.CL, 10)
    for z, m in ((.26, RU), (.70, RU), (1.10, RU), (1.40, RU), (-.42, RU), (-.84, RU)):
        for x, y, sx, sy in ((0, -.080, .160, .014), (0, .080, .160, .014), (-.074, 0, .014, .168), (.074, 0, .014, .168)):
            A._box(bm, (x, y, z), (sx, sy, .066), m, 0, .003)
        for q in (-1, 1): A._box(bm, (q * .045, -.090, z), (.022, .012, .022), RU, 0)
    # 끝: 부러진 결
    for k in range(9):
        x = rng.uniform(-.05, .05); y = rng.uniform(-.055, .055); L = rng.uniform(.05, .19)
        _beam(bm, (x, y, 1.46), (x * 1.15, y * 1.15, 1.50 + L), .034, .026, A.WD)
    # 뜯겨 나온 걸쇠와 자물쇠
    _beam(bm, (.078, 0, 1.22), (.17, -.02, 1.27), .05, .022, RU); _beam(bm, (.17, -.02, 1.27), (.20, -.02, 1.16), .044, .022, RU)
    e = N._links(bm, rng, V(.19, -.02, 1.16), 3, .030)
    A._box(bm, (e.x, e.y, e.z - .075), (.105, .052, .115), RU, 0, .012); A._box(bm, (e.x, e.y - .030, e.z - .085), (.016, .008, .036), A.DK, 0)
    return _scrap('nm_h_gatebeam', bm)


def nm_gatekeys(s):
    """어깨에 얹은 경첩쇠 한 벌(문짝에서 떼어 낸 긴 띠쇠 셋씩)과, 허리 오른쪽에 아직 달고 있는 문지기의 열쇠 꾸러미."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1):
        for k in range(3):   # 앞에서 뒤로 어깨를 넘는 띠쇠
            x = q * (.13 + .085 * k); z = .215 - .040 * k * k * .6 - .012 * k; drop = .05 * k
            P = [(x * 1.02, -.185, z - .23 - drop), (x, -.165, z - .07 - drop * .6), (x, -.06, z + .012), (x, .10, z + .008), (x, .185, z - .09 - drop * .6), (x * 1.02, .205, z - .27 - drop)]
            for a, b in zip(P, P[1:]): _beam(bm, a, b, .072, .016, A.GG if k == 1 else RU)
            for p in (P[1], P[2], P[3], P[4]): A._box(bm, (p[0], p[1], p[2] + .010), (.026, .026, .022), RU, 0)
            _put(bm, _T(P[0][0], P[0][1], P[0][2] - .028) @ _rot('X', 90), lambda: _hoop(bm, .020, .044, -.010, .010, RU, 7))
        _put(bm, _T(q * .325, .01, .105) @ _rot('Y', 90 - q * 4), lambda: _tube(bm, [(-.09, .036), (.09, .036)], RU, 8))   # 돌쩌귀
    # 열쇠 꾸러미: 허리 오른쪽 앞(오른쪽 = -x)
    c = V(-.215, -.135, -.40)
    _put(bm, _T(*c) @ _rot('Z', 38) @ _rot('X', 90), lambda: _hoop(bm, .074, .092, -.008, .008, RU, 12))
    for k in range(9):
        a = math.radians(-64 + 16 * k); t = V(math.cos(math.radians(38)), math.sin(math.radians(38)), 0)
        p = c + t * (math.sin(a) * .083) + V(0, 0, -math.cos(a) * .083); L = rng.uniform(.13, .22); q = p + t * (math.sin(a) * .06) + V(0, rng.uniform(-.02, .02), -L)
        m = A.GG if k in (2, 6) else (RU if k % 2 else RU)
        _put(bm, _T(p.x, p.y, p.z - .012) @ _rot('Z', 30 * (k % 3)) @ _rot('X', 90), lambda: _hoop(bm, .012, .026, -.005, .005, m, 6))
        A.C._beam(bm, p + V(0, 0, -.03), q, .013, .013, m)
        for j in range(2): A.C._beam(bm, q + V(0, 0, .012 + .026 * j), q + V(0, 0, .012 + .026 * j) + t * (.036 - .010 * j), .014, .009, m)
    return _scrap('nm_gatekeys', bm)


MAKERS = [nm_c_knockercrown, nm_h_gatebeam, nm_gatekeys]
