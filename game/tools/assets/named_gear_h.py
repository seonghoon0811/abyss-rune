"""불 끄는 마딘(2막 메인 「관문의 불」)의 머리(nm_c_*)·든 것(nm_h_*)·등에 진 것(nm_*) — named_kit.makers()가 맨 뒤에 더한다.

좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_gear import _put, _shaft
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _straps, _T, _tube


def nm_c_wethood(s):
    """물 먹인 생가죽 두건: 정수리에서 어깨까지 덮고 끝이 갈라져 늘어진다. 눈만 내놓은 덧댄 가죽 가리개, 이마에 그을린 자국 난 쇠테."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.10, .168), (.0, .166), (.09, .158), (.155, .128), (.198, .078), (.215, .02)], A.GC, 20)
    _hoop(bm, .162, .182, .055, .088, RU, 22)
    # 얼굴 가리개: 겹쳐 댄 세 장
    for z0, z1, r, m in ((-.17, -.075, .150, A.CL), (-.10, -.015, .166, A.GC), (.018, .052, .172, A.CL)):
        A.K2._loft(bm, [[V(math.sin(a) * r * k, -math.cos(a) * r * k - .012, z) for a in (math.radians(-72 + 18 * q) for q in range(9))] + [V(math.sin(a) * (r * k - .016), -math.cos(a) * (r * k - .016) - .012, z) for a in (math.radians(72 - 18 * q) for q in range(9))]
                        for z, k in ((z0, .94), (z1, 1.0))], m, True, True)
    # 어깨로 늘어진 젖은 자락: 길이가 저마다 다르다
    for k in range(13):
        a = math.radians(58 + 244 * k / 12); r = .172; L = .22 + rng.uniform(-.05, .10)
        p = V(math.sin(a) * r, -math.cos(a) * r, -.06); q = V(math.sin(a) * (r + .075), -math.cos(a) * (r + .06), -.06 - L * .55); e = V(math.sin(a) * (r + .10), -math.cos(a) * (r + .08), -.06 - L)
        A.C._beam(bm, p, q, .092, .020, A.GC); A.C._beam(bm, q, e, .066, .014, A.CL if k % 3 == 0 else A.GC)
    return _scrap('nm_c_wethood', bm)


def nm_h_rakehook(s):
    """불타는 나무를 끌어내는 긴 쇠갈퀴: 끝에 굽은 이 셋과 등 쪽 외갈고리, 목에 물 먹인 가죽을 동여맸다."""
    bm = bmesh.new(); rng = random.Random(s)
    _shaft(bm, -.86, 1.16, A.WD, .026)
    for z in (-.86, -.32, .30, 1.06): _tube(bm, [(z, .035), (z + .05, .035)], A.IR, 10)
    _beam(bm, (-.20, 0, 1.18), (.20, 0, 1.18), .05, .04, A.IR)
    for x in (-.18, 0, .18):
        P = [(x, 0, 1.18), (x * 1.06, -.12, 1.25), (x * 1.08, -.23, 1.20), (x * 1.08, -.28, 1.08)]
        for a, b, w in zip(P, P[1:], (.044, .038, .026)): _beam(bm, a, b, w, w * .8, A.IR)
    P = [(0, .02, 1.20), (0, .13, 1.30), (0, .19, 1.24), (0, .17, 1.14)]
    for a, b in zip(P, P[1:]): _beam(bm, a, b, .034, .028, RU)
    # 목에 동여맨 젖은 가죽과 늘어진 끝
    for k in range(5): _hoop(bm, .034, .066 + rng.uniform(-.006, .008), .70 + .058 * k, .752 + .058 * k, A.GC if k % 2 else A.CL, 12)
    for x, L in ((-.05, .34), (.03, .46), (.07, .26)): _beam(bm, (x, .06, .76), (x * 1.6, .10, .76 - L), .075, .014, A.GC)
    return _scrap('nm_h_rakehook', bm)


def nm_waterskins(s):
    """등에 진 물자루 넷: 가로대에 위아래로 매달린 불룩한 가죽 자루, 주둥이를 묶은 끈, 옆에 재를 담은 쇠삽."""
    bm = bmesh.new(); rng = random.Random(s)
    _beam(bm, (-.40, .22, .30), (.40, .22, .30), .055, .05, A.WD)
    _beam(bm, (-.32, .22, -.12), (.32, .22, -.12), .045, .04, A.WD)
    def skin(k):
        A.K2._loft(bm, [[V(math.cos(t) * r * sx, math.sin(t) * r * sy, z) for t in (math.tau * i / 14 for i in range(14))]
                        for z, r, sx, sy in ((-.205, .03, 1, 1), (-.185, .10, 1.05, .85), (-.12, .148, 1.08, .92), (-.03, .150, 1.0, .95), (.06, .112, .96, .9), (.12, .055, 1, 1), (.15, .034, 1, 1), (.19, .046, 1, 1))], A.GC if k % 2 else A.CL, True, True)
        _hoop(bm, .034, .050, .135, .160, A.WD, 10)
        _hoop(bm, .146, .160, -.075, -.05, RU, 14)
    for k, (x, z, t) in enumerate(((-.25, .12, 6), (.23, .10, -8), (-.20, -.27, -4), (.21, -.29, 7))):
        _put(bm, _T(x, .33 + rng.uniform(-.01, .02), z) @ _rot('Y', t), lambda k=k: skin(k))
    # 가로대에서 자루 목까지의 끈
    for x, z, q in ((-.25, .30, .27), (.23, .28, .25), (-.20, -.10, -.12), (.21, -.12, -.14)): _beam(bm, (x, .24, z), (x, .33, q), .02, .012, A.WD)
    _beam(bm, (.44, .26, .42), (.40, .28, -.34), .03, .03, A.WD); A._box(bm, (.395, .285, -.42), (.17, .03, .20), A.IR, 0, .006)
    _straps(bm, A.GC)
    return _scrap('nm_waterskins', bm)


def nm_t_skin(s):
    """던지는 물자루: 불룩한 가죽 자루와 묶은 주둥이, 옆으로 새는 물방울 자국."""
    bm = bmesh.new()
    A.K2._loft(bm, [[V(math.cos(t) * r * sx, math.sin(t) * r * sy, z) for t in (math.tau * i / 14 for i in range(14))]
                    for z, r, sx, sy in ((-.22, .04, 1, 1), (-.20, .13, 1.1, .8), (-.10, .20, 1.12, .86), (.02, .19, 1, .9), (.12, .12, .95, .9), (.19, .05, 1, 1), (.25, .06, 1, 1))], A.GC, True, True)
    _hoop(bm, .045, .066, .17, .205, A.WD, 10); _beam(bm, (.05, 0, .19), (.17, .04, .06), .02, .012, A.WD)
    return _scrap('nm_t_skin', bm)


def nm_t_log(s):
    """굴러오는 타는 장작(눕힌 통나무, 축 = z): 겉은 숯이 되어 갈라졌고 금마다 속불이 비친다."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.72, .17), (-.70, .20), (-.2, .215), (.3, .205), (.70, .19), (.72, .16)], A.DK, 12)
    for k in range(16):
        a = math.tau * rng.random(); z = rng.uniform(-.6, .45); L = rng.uniform(.14, .34); r = .205
        _beam(bm, (math.cos(a) * r, math.sin(a) * r, z), (math.cos(a + .12) * r, math.sin(a + .12) * r, z + L), .034, .022, A.EM)
    for z in (-.725, .725): _tube(bm, [(z - .004, .12), (z + .004, .12)], A.EM, 10)
    _beam(bm, (.17, .06, .2), (.36, .12, .34), .07, .06, A.DK)
    return _scrap('nm_t_log', bm)


MAKERS = [nm_c_wethood, nm_h_rakehook, nm_waterskins, nm_t_skin, nm_t_log]
