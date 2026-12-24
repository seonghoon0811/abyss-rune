"""이름 있는 적의 머리에 쓴 것(nm_c_*)과 손에 든 것(nm_h_*, g1.3.490) — named_kit.makers()가 더한다.

같은 세력이 같은 투구와 같은 칼을 들고 등짐만 달랐다. 사람마다 하던 일의 물건을 쓰고 들게 해, 위에서 내려다봐도 머리 윤곽과 손끝에서 갈리게 한다.
머리 좌표: 원점 = 머리 한가운데(뼈대 높이 1.71m), 앞 = -y, 위 = +z. 정수리 약 z .13, 얼굴 약 y -.13, 옆머리 약 x .11.
든 것 좌표: 원점 = 쥔 주먹, 자루 = z축(위가 끝), 앞 = -y.
게임 거리에서 머리는 손톱만 하다 → 폭 .4m 넘게, 덩어리는 하나나 둘로."""
from __future__ import annotations

import math
import random

import bmesh

import named_kit as N
from named_kit import A, RU, V, _at, _beam, _hoop, _rot, _scrap, _T, _tube


def _put(bm, m, make) -> None:
    b = set(bm.verts); make(); _at(bm, b, m)


def _brim(bm, r0, r1, z, mat, droop=.03, n=20): _tube(bm, [(z - droop, r1), (z - droop + .014, r1 + .004), (z + .012, r0), (z - .004, r0)], mat, n)
def _shaft(bm, z0, z1, mat=None, r=.021):
    _tube(bm, [(z0, r), (z1, r * .9)], A.WD if mat is None else mat, 8)


# ------------------------------------------------------------------ 머리: 약탈단

def nm_c_teller(s):
    """값을 매기는 로크: 넓은 챙에 동전을 매단 모자와 한쪽 눈 돋보기."""
    bm = bmesh.new(); _brim(bm, .12, .33, .10, A.CL, .05); _tube(bm, [(.09, .125), (.20, .12), (.25, .075), (.26, .02)], A.CL, 16); _hoop(bm, .122, .134, .105, .14, A.GG, 18)
    for k in range(11):
        a = math.tau * k / 11; x, y = math.sin(a) * .325, -math.cos(a) * .325
        if abs(x) < .1 and y < 0: continue
        _beam(bm, (x, y, .06), (x, y, .0), .006, .006, A.IR); _put(bm, _T(x, y, -.03) @ _rot('Z', math.degrees(a)) @ _rot('X', 90), lambda: _tube(bm, [(-.006, .034), (.006, .034)], A.GG, 12))
    _put(bm, _T(.045, -.13, .0) @ _rot('X', 90), lambda: (_tube(bm, [(0, .046), (.07, .036)], A.GG, 14), _tube(bm, [(.066, .03), (.074, .03)], A.LC, 14)))
    return _scrap('nm_c_teller', bm)


def nm_c_plate(s):
    """담을 뜯는 하나: 뜯은 쇠판을 오려 붙인 네모 가리개."""
    bm = bmesh.new()
    A._box(bm, (0, -.155, .01), (.27, .022, .34), A.IR, 0, .01); A._box(bm, (0, -.17, .045), (.19, .012, .028), A.DK, 0)
    for q in (-1, 1): A._box(bm, (q * .145, -.05, .03), (.022, .24, .28), RU, 0, .01); _beam(bm, (q * .15, -.17, .19), (q * .2, -.1, .3), .05, .02, A.IR)
    A._box(bm, (0, -.02, .175), (.33, .30, .024), RU, 0, .01)
    for q in (-1, 1):
        for z in (-.12, .14): A._box(bm, (q * .11, -.17, z), (.028, .016, .028), A.GG, 0)
    return _scrap('nm_c_plate', bm)


def nm_c_cage(s):
    """사슬 감독 브렌: 머리에 쓴 새장 같은 쇠 우리와 매달린 족쇄."""
    bm = bmesh.new(); rng = random.Random(s)
    for z, r in ((-.13, .19), (.05, .205), (.19, .15)): _hoop(bm, r - .012, r + .012, z - .014, z + .014, A.IR, 18)
    for k in range(10):
        a = math.tau * (k + .5) / 10; c, d = math.sin(a), -math.cos(a)
        _beam(bm, (c * .19, d * .19, -.13), (c * .205, d * .205, .05), .016, .016, A.IR); _beam(bm, (c * .205, d * .205, .05), (c * .15, d * .15, .19), .016, .016, A.IR); _beam(bm, (c * .15, d * .15, .19), (0, 0, .29), .016, .016, A.IR)
    _put(bm, _T(0, 0, .33) @ _rot('X', 90), lambda: _hoop(bm, .035, .055, -.012, .012, RU, 12))
    for q in (-1, 1): e = N._links(bm, rng, V(q * .2, .02, -.13), 2, .03); _put(bm, _T(e.x, e.y, e.z - .05) @ _rot('X', 80), lambda: _hoop(bm, .036, .054, -.014, .014, RU, 10))
    return _scrap('nm_c_cage', bm)


def nm_c_sawcrown(s):
    """고철 우두머리 베르카: 둥근 톱날을 눕혀 쓴 관."""
    bm = bmesh.new(); _hoop(bm, .13, .27, .125, .145, RU, 24)
    for k in range(14): a = math.tau * k / 14; d = V(math.cos(a), math.sin(a), 0); t = V(-math.sin(a), math.cos(a), 0); p = V(0, 0, .135) + d * .26; A.C._beam(bm, p, p + d * .10 + t * .05, .075, .018, A.IR)
    _tube(bm, [(.10, .14), (.17, .135), (.23, .08), (.25, .02)], A.IR, 16)
    for q in (-1, 1): _beam(bm, (q * .1, -.03, .20), (q * .16, -.05, .43), .05, .035, RU)
    return _scrap('nm_c_sawcrown', bm)


def nm_c_shieldhat(s):
    """방패를 입은 도막: 머리에도 둥근 방패를 얹었다."""
    bm = bmesh.new(); _put(bm, _rot('Y', 5), lambda: (_tube(bm, [(.10, .36), (.13, .355), (.20, .24), (.25, .11), (.26, .10)], RU, 20), _hoop(bm, .335, .378, .09, .135, A.IR, 20), _tube(bm, [(.25, .10), (.31, .08), (.34, .02)], A.IR, 12)))
    for k in range(6): a = math.tau * k / 6; d = V(math.cos(a), math.sin(a), 0); A.C._beam(bm, d * .1 + V(0, 0, .262), d * .345 + V(0, 0, .14), .04, .014, A.IR)
    return _scrap('nm_c_shieldhat', bm)


def nm_c_miner(s):
    """벽을 파먹는 구스: 챙 짧은 갱모와 이마 등, 뒤로 늘어진 가죽."""
    bm = bmesh.new(); _brim(bm, .13, .21, .06, RU, .02); _tube(bm, [(.05, .145), (.14, .135), (.20, .08), (.22, .01)], RU, 16); _beam(bm, (0, -.14, .10), (0, .13, .17), .035, .03, A.IR)
    _put(bm, _T(0, -.15, .13) @ _rot('X', 90), lambda: (_tube(bm, [(0, .06), (.05, .066), (.09, .08)], A.GG, 14), _tube(bm, [(.085, .062), (.095, .062)], A.EM, 14)))
    for k in range(5): a = math.radians(-60 + 30 * k); _beam(bm, (math.sin(a) * .16, math.cos(a) * .16, .05), (math.sin(a) * .20, math.cos(a) * .21, -.17), .09, .012, A.CL)
    return _scrap('nm_c_miner', bm)


def nm_c_stack(s):
    """빚 받는 네드: 차용증을 켜켜이 꿰어 높이 쌓은 모자."""
    bm = bmesh.new(); rng = random.Random(s); _brim(bm, .13, .24, .08, A.CL, .02)
    for k in range(9): _put(bm, _T(rng.uniform(-.02, .02), rng.uniform(-.02, .02), .10 + .034 * k) @ _rot('Z', rng.uniform(-28, 28)), lambda: A._box(bm, (0, 0, 0), (.25 - .008 * k, .23 - .008 * k, .022), A.PA if k % 4 else A.CL, 0))
    _beam(bm, (0, 0, .1), (0, 0, .5), .016, .016, A.IR); _put(bm, _T(0, -.13, .22) @ _rot('X', 90), lambda: _tube(bm, [(0, .045), (.02, .04)], RU, 12))
    for x in (-.09, .08): _beam(bm, (x, -.12, .2), (x * 1.4, -.17, .0), .05, .008, A.PA)
    return _scrap('nm_c_stack', bm)


def nm_c_houndskull(s):
    """개 이름을 부르는 오스: 큰 개의 머리뼈를 덮어썼다."""
    bm = bmesh.new(); M = A.WA
    A.K2._loft(bm, [[V(math.cos(a) * w, y + 0, z + math.sin(a) * h) for a in (math.tau * k / 12 for k in range(12))] for y, z, w, h in ((.13, .10, .06, .05), (.08, .12, .145, .10), (-.03, .12, .15, .10), (-.12, .10, .10, .075), (-.22, .07, .07, .052), (-.33, .045, .058, .042), (-.36, .04, .03, .025))], M, True, True)
    for q in (-1, 1):
        _put(bm, _T(q * .085, -.115, .125) @ _rot('Y', q * 50), lambda: _tube(bm, [(-.01, .036), (.022, .04)], A.DK, 10))
        _beam(bm, (q * .10, .03, .19), (q * .17, .08, .38), .07, .02, A.CL); _beam(bm, (q * .12, -.06, .06), (q * .15, .1, .06), .03, .03, M)
        for k in range(4): y = -.32 + .05 * k; _beam(bm, (q * .045, y, .02), (q * .045, y - .01, -.045 + .012 * k), .014, .016, M)
    return _scrap('nm_c_houndskull', bm)


# ------------------------------------------------------------------ 머리: 수비대

def nm_c_bucket(s):
    """우물가 초병: 두레박을 엎어 쓰고 손잡이를 턱에 걸었다."""
    bm = bmesh.new(); _tube(bm, [(-.03, .205), (.0, .20), (.25, .155), (.27, .15)], A.WD, 16)
    for z, r in ((.03, .20), (.20, .168)): _hoop(bm, r - .004, r + .012, z - .018, z + .018, RU, 16)
    pts = [V(math.sin(a) * .215, -.02, .03 - math.cos(a) * .20) for a in (math.radians(-90 + 18 * k) for k in range(11))]
    for p, q in zip(pts, pts[1:]): A.C._beam(bm, p, q, .016, .016, A.IR)
    A._box(bm, (0, -.185, .06), (.13, .06, .022), A.DK, 0)
    return _scrap('nm_c_bucket', bm)


def nm_c_plume(s):
    """빈자리에 경례하는 세온: 의장용 높은 깃 장식. 반은 뜯겨 나갔다."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(.05, .13), (.15, .125), (.20, .06)], A.AL, 16); _hoop(bm, .13, .148, .05, .085, A.GG, 18)
    for k in range(9):
        a = math.radians(-70 + 18 * k); l = .42 if k < 5 else rng.uniform(.1, .2); o = V(0, -.13 + .032 * k, .19); e = o + V(0, math.sin(a) * l * .55 + .04, math.cos(a) * l * .8 + .05)
        A.C._beam(bm, o, o.lerp(e, .5), .02, .055, A.GC); A.C._beam(bm, o.lerp(e, .45), e, .016, .085, A.GC)
    A._box(bm, (0, -.145, .1), (.07, .02, .1), A.GG, 0, .01)
    return _scrap('nm_c_plume', bm)


def nm_c_furcap(s):
    """젖은 장작을 지키는 토르: 털을 두른 두툼한 귀마개 모자."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(.03, .14), (.15, .15), (.23, .09), (.25, .02)], A.CL, 16)
    for ring, (r, z) in enumerate(((.165, .06), (.155, .10))):
        for k in range(18): a = math.tau * (k + .5 * ring) / 18; d = V(math.sin(a), -math.cos(a), 0); A.C._beam(bm, d * r + V(0, 0, z), d * (r + rng.uniform(.05, .08)) + V(0, 0, z - rng.uniform(-.01, .06)), .055, .022, A.WD)
    for q in (-1, 1): _beam(bm, (q * .16, -.01, .06), (q * .18, -.02, -.17), .13, .035, A.CL)
    return _scrap('nm_c_furcap', bm)


def nm_c_brazier(s):
    """봉화지기 오르반: 정수리에 인 작은 봉화 바구니."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(.06, .13), (.13, .125), (.17, .07)], A.IR, 14)
    for k in range(8): a = math.tau * k / 8; c, d = math.cos(a), math.sin(a); _beam(bm, (c * .06, d * .06, .16), (c * .19, d * .19, .36), .02, .02, A.IR); _beam(bm, (c * .19, d * .19, .35), (c * .215, d * .215, .42), .018, .018, A.IR)
    for z, r in ((.24, .115), (.345, .188)): _hoop(bm, r - .008, r + .012, z - .012, z + .012, RU, 16)
    for k in range(7): A.K2._rock(bm, rng, V(rng.uniform(-.09, .09), rng.uniform(-.09, .09), .29 + rng.uniform(0, .05)), V(.06, .055, .045), A.EM if k % 2 else A.BK)
    return _scrap('nm_c_brazier', bm)


def nm_c_deedbox(s):
    """문서 지키는 파수장: 자물쇠 채운 문서함을 머리에 썼다."""
    bm = bmesh.new(); A._box(bm, (0, .0, .06), (.36, .30, .32), A.WD, 0, .01); A._box(bm, (0, .0, .245), (.39, .33, .05), A.WD, 0, .01)
    for x in (-.13, .13): A._box(bm, (x, .0, .06), (.035, .318, .345), A.IR, 0); A._box(bm, (x, 0, .25), (.037, .35, .06), A.IR, 0)
    A._box(bm, (0, -.155, .06), (.20, .012, .03), A.DK, 0); A._box(bm, (0, -.17, .19), (.09, .03, .10), A.GG, 0, .008)
    for k in range(4): _beam(bm, (-.10 + .06 * k, -.16, -.08), (-.12 + .07 * k, -.18, -.20 - .02 * (k % 2)), .05, .008, A.PA)
    return _scrap('nm_c_deedbox', bm)


def nm_c_folded(s):
    """명령을 접는 부관: 접은 명령서를 부챗살로 세운 관모."""
    bm = bmesh.new(); _tube(bm, [(.05, .13), (.14, .125), (.17, .10)], A.IR, 14); _hoop(bm, .128, .142, .06, .10, A.GG, 18)
    for k in range(7):
        a = math.radians(-66 + 22 * k); o = V(math.sin(a) * .07, .02, .13); e = V(math.sin(a) * .36, .05, .13 + math.cos(a) * .36)
        A.C._beam(bm, o, e, .12, .012, A.PA); A.C._beam(bm, o.lerp(e, .9), e.lerp(o, -.04), .125, .02, A.GG if k % 2 else RU)
    return _scrap('nm_c_folded', bm)


def nm_c_crest(s):
    """당직 대장 하록: 앞뒤로 긴 높은 쇠 볏과 옆으로 벌어진 뺨판."""
    bm = bmesh.new(); _tube(bm, [(.04, .145), (.14, .14), (.21, .08), (.23, .01)], A.IR, 16); _hoop(bm, .14, .16, .03, .07, A.GG, 18)
    pts = [(-.20, .13, .09), (-.12, .25, .14), (.0, .32, .18), (.13, .30, .18), (.25, .20, .15), (.33, .06, .09)]
    for (y0, z0, h0), (y1, z1, h1) in zip(pts, pts[1:]): _beam(bm, (0, y0, z0), (0, y1, z1), .03, (h0 + h1) / 2, RU); _beam(bm, (0, y0, z0 + h0 * .5), (0, y1, z1 + h1 * .5), .045, .025, A.GG)
    for q in (-1, 1): _beam(bm, (q * .15, -.06, .05), (q * .24, -.04, .21), .13, .02, A.IR)
    return _scrap('nm_c_crest', bm)


def nm_c_arrows(s):
    """화살을 세는 리안: 머리띠에 부러진 화살을 빙 둘러 꽂았다."""
    bm = bmesh.new(); rng = random.Random(s); _hoop(bm, .12, .145, .07, .12, A.CL, 18)
    for k in range(13):
        a = math.radians(-110 + 220 * k / 12) + math.pi; d = V(math.sin(a), -math.cos(a), 0); o = d * .135 + V(0, 0, .08); e = o + d * rng.uniform(.10, .16) + V(0, 0, rng.uniform(.24, .36)); A.C._beam(bm, o, e, .012, .012, A.WD)
        t = V(-d.y, d.x, 0)
        for q in (-1, 1): A.C._beam(bm, e.lerp(o, .3) + t * q * .012, e + t * q * .02, .03, .006, A.PA)
    return _scrap('nm_c_arrows', bm)


def nm_c_key(s):
    """태엽을 감는 이: 정수리에 꽂힌 태엽 열쇠와 어긋난 톱니 테."""
    bm = bmesh.new(); _tube(bm, [(.08, .05), (.27, .04)], A.GG, 12)
    for q in (-1, 1): _put(bm, _T(q * .11, 0, .34) @ _rot('X', 90), lambda: _hoop(bm, .055, .115, -.02, .02, A.GG, 16))
    _put(bm, _T(0, 0, .13) @ _rot('Y', 9), lambda: (_hoop(bm, .13, .19, -.018, .018, RU, 20), [A._box(bm, (math.cos(a) * .205, math.sin(a) * .205, 0), (.05, .035, .036), RU, a) for a in (math.tau * k / 14 for k in range(14))]))
    return _scrap('nm_c_key', bm)


# ------------------------------------------------------------------ 머리: 수도원 망자와 순례자

def nm_c_millsack(s):
    """맷돌을 멘 도르: 뒤집어쓴 밀가루 자루. 끝이 뒤로 처졌다."""
    bm = bmesh.new()
    A.K2._loft(bm, [[V(math.cos(a) * r, y + math.sin(a) * r * .95, z + math.sin(a) * tl) for a in (math.tau * k / 14 for k in range(14))] for y, z, r, tl in ((0, -.16, .19, 0), (0, -.08, .165, 0), (0, .06, .155, 0), (.02, .16, .13, .02), (.09, .25, .09, .05), (.19, .27, .065, .07), (.29, .20, .05, .05), (.33, .10, .07, .02))], A.CL, False, True)
    _hoop(bm, .166, .186, -.10, -.07, A.WD, 16); A._box(bm, (.05, -.155, .03), (.045, .02, .03), A.DK, 0); A._box(bm, (-.055, -.155, .015), (.05, .02, .038), A.DK, 0)
    return _scrap('nm_c_millsack', bm)


def nm_c_potlid(s):
    """솥을 진 부스: 솥뚜껑을 모자로 쓰고 턱끈을 맸다."""
    bm = bmesh.new(); _put(bm, _rot('X', -6), lambda: (_tube(bm, [(.09, .31), (.11, .315), (.17, .20), (.21, .06)], A.IR, 20), _hoop(bm, .295, .325, .08, .115, RU, 20), _tube(bm, [(.20, .025), (.25, .02)], A.IR, 8), _tube(bm, [(.25, .05), (.28, .055), (.30, .03)], A.WD, 10)))
    for q in (-1, 1): _beam(bm, (q * .14, -.03, .1), (q * .1, -.09, -.15), .025, .012, A.CL)
    return _scrap('nm_c_potlid', bm)


def nm_c_nest(s):
    """까마귀를 먹이는 오단: 머리에 튼 까마귀 둥지와 앉은 새."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(34): a = math.tau * k / 34 * 3.1; r = .15 + .04 * (k % 3); z = .10 + .035 * (k % 4); d = V(math.cos(a), math.sin(a), 0); t = V(-math.sin(a), math.cos(a), 0); A.C._beam(bm, d * r - t * .13 + V(0, 0, z + rng.uniform(-.02, .02)), d * r + t * rng.uniform(.11, .2) + V(0, 0, z + rng.uniform(-.02, .05)), .016, .016, A.WD)
    for x, y, t in ((-.05, -.03, -40), (.09, .05, 60)):
        _put(bm, _T(x, y, .26) @ _rot('Z', t), lambda: (_put(bm, _rot('X', 76), lambda: _tube(bm, [(-.13, .012), (-.05, .05), (.03, .055), (.09, .035), (.12, .012)], A.BK, 10)), A.K2._rock(bm, rng, V(0, -.10, .06), V(.045, .05, .045), A.BK), _beam(bm, (0, -.13, .06), (0, -.20, .045), .016, .018, A.IR), _beam(bm, (0, .1, -.01), (0, .22, -.03), .06, .012, A.BK)))
    return _scrap('nm_c_nest', bm)


def nm_c_abacus(s):
    """숫자를 세는 미온: 셈알 틀을 관처럼 이었다."""
    bm = bmesh.new(); rng = random.Random(s)
    for z in (.13, .42): _beam(bm, (-.30, .03, z), (.30, .03, z), .035, .03, A.WD)
    for x in (-.29, .29): _beam(bm, (x, .03, .11), (x, .03, .44), .035, .03, A.WD)
    for k in range(4):
        z = .18 + .06 * k; _beam(bm, (-.28, .03, z), (.28, .03, z), .008, .008, A.IR); x = -.25
        for m in range(7): x += .062 if m != 2 + k % 3 else .13; _put(bm, _T(x, .03, z) @ _rot('Y', 90), lambda: _tube(bm, [(-.02, .012), (0, .03), (.02, .012)], A.GG if (m + k) % 4 else A.UR, 8))
    _hoop(bm, .125, .145, .06, .11, A.CL, 16)
    return _scrap('nm_c_abacus', bm)


def nm_c_claymask(s):
    """재를 빚는 모르테: 얼굴에 빚어 붙인 큰 질그릇 탈."""
    bm = bmesh.new()
    A.K2._loft(bm, [[V(math.cos(a) * r * w, y, .02 + math.sin(a) * r * 1.35) for a in (math.tau * k / 16 for k in range(16))] for y, r, w in ((-.08, .185, 1), (-.13, .19, 1), (-.17, .155, 1), (-.195, .08, 1), (-.20, .01, 1))], A.UR, True, True)
    for q in (-1, 1): _put(bm, _T(q * .065, -.175, .075) @ _rot('X', 90) @ _rot('Z', q * 18), lambda: A._box(bm, (0, 0, .01), (.075, .03, .04), A.DK, 0))
    A._box(bm, (0, -.19, -.10), (.05, .035, .085), A.DK, 0); _beam(bm, (.0, -.205, .25), (.045, -.20, .05), .012, .014, A.GG)
    for k in range(5): a = math.radians(-50 + 25 * k); _beam(bm, (math.sin(a) * .15, -.10, .08 + math.cos(a) * .19), (math.sin(a) * .26, -.05, .10 + math.cos(a) * .33), .06, .03, A.UR)
    return _scrap('nm_c_claymask', bm)


def nm_c_taper(s):
    """촛농 사제: 녹아 붙은 굵은 초 다발. 가운데 하나만 높이 탄다."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9): a = math.tau * k / 9; h = rng.uniform(.12, .26); A._candle(bm, math.cos(a) * .12, math.sin(a) * .12, .07, h, k % 3 == 0)
    A._candle(bm, 0, 0, .1, .46, True); _tube(bm, [(.03, .155), (.10, .15), (.16, .07), (.24, .045)], A.WX, 14)
    for k in range(9): a = math.tau * (k + .5) / 9; _beam(bm, (math.cos(a) * .15, math.sin(a) * .15, .07), (math.cos(a) * .16, math.sin(a) * .16, -rng.uniform(.0, .12)), .035, .022, A.WX)
    return _scrap('nm_c_taper', bm)


def nm_c_widehat(s):
    """묘지기 벤: 흙 묻은 넓은 챙 모자."""
    bm = bmesh.new(); _put(bm, _rot('X', 7), lambda: (_brim(bm, .13, .36, .11, A.GC, .055, 22), _tube(bm, [(.10, .135), (.24, .12), (.28, .085), (.265, .02)], A.GC, 16), _hoop(bm, .13, .143, .12, .155, A.WD, 18)))
    return _scrap('nm_c_widehat', bm)


def nm_c_chimney(s):
    """불씨를 삼킨 자: 정수리가 터져 굴뚝처럼 열렸다. 속에 불씨."""
    bm = bmesh.new(); rng = random.Random(s); _tube(bm, [(.06, .13), (.18, .14), (.36, .115), (.38, .10), (.30, .09)], A.BK, 9); _tube(bm, [(.31, .088), (.325, .088)], A.EM, 9)
    for k in range(6): a = math.tau * k / 6 + .3; d = V(math.cos(a), math.sin(a), 0); A.C._beam(bm, d * .11 + V(0, 0, .34), d * .19 + V(0, 0, .34 + rng.uniform(.08, .2)), .08, .035, A.BK)
    return _scrap('nm_c_chimney', bm)


def nm_c_halfcut(s):
    """돌을 못다 깎은 무그: 반만 깎다 만 네모난 돌머리."""
    bm = bmesh.new(); rng = random.Random(s); _put(bm, _rot('Z', 9), lambda: A._box(bm, (.02, .03, .10), (.40, .36, .32), A.ST, 0, .02)); A._box(bm, (-.09, -.165, .02), (.16, .06, .24), A.RS, 0, .01)
    A._box(bm, (-.09, -.2, .05), (.07, .02, .028), A.DK, 0); _beam(bm, (.13, -.10, .24), (.19, -.16, .47), .03, .03, A.IR); _tube(bm, [(.0, .01)] * 1 + [(.001, .01)], A.IR, 6)
    for k in range(4): A.K2._rock(bm, rng, V(rng.uniform(-.2, .2), rng.uniform(-.1, .15), .27), V(.06, .05, .04), A.RS)
    return _scrap('nm_c_halfcut', bm)


def nm_c_shardveil(s):
    """굶주린 순례자 엘다: 깨진 거울 조각을 두른 테."""
    bm = bmesh.new(); rng = random.Random(s); _hoop(bm, .125, .14, .06, .09, A.AL, 18)
    for k in range(11):
        a = math.radians(-125 + 25 * k); d = V(math.sin(a), -math.cos(a), 0); o = d * .14 + V(0, 0, .07); A.C._beam(bm, o, o + d * .02 + V(0, 0, -rng.uniform(.10, .24)), .05, .01, A.LC if k % 3 == 0 else A.AL)
    for k in range(5): a = math.radians(-50 + 25 * k); d = V(math.sin(a), .15, math.cos(a)); A.C._beam(bm, d * .13 + V(0, 0, .02), d * rng.uniform(.27, .38) + V(0, 0, .02), .05, .012, A.AL)
    return _scrap('nm_c_shardveil', bm)


def nm_c_braids(s):
    """심지를 꼬는 유리에: 굵게 꼬아 양옆으로 늘인 심지 타래."""
    bm = bmesh.new()
    for q in (-1, 1):
        pts = [V(q * .03, .05, .17), V(q * .16, .04, .20), V(q * .27, .02, .12), V(q * .32, .0, -.03), V(q * .31, -.02, -.20), V(q * .27, -.04, -.36)]
        for i in range(24):
            t = i / 23 * (len(pts) - 1); m = min(int(t), len(pts) - 2); p = pts[m].lerp(pts[m + 1], t - m); w = i * 1.25
            for h in (0, math.pi): A.C._beam(bm, p + V(math.cos(w + h) * .03, math.sin(w + h) * .03, 0), p + V(math.cos(w + h + 1.2) * .03, math.sin(w + h + 1.2) * .03, -.03), .045, .04, A.PA)
        A._candle(bm, q * .27, -.04, -.44, .07, True)
    return _scrap('nm_c_braids', bm)


def nm_c_spyglass(s):
    """난간의 파수 이레: 한쪽 눈에 박힌 긴 망원통과 챙."""
    bm = bmesh.new(); _brim(bm, .13, .22, .10, A.AL, .015); _tube(bm, [(.09, .135), (.16, .12), (.19, .05)], A.AL, 16)
    _put(bm, _T(.05, -.12, .02) @ _rot('X', 84), lambda: (_tube(bm, [(0, .052), (.16, .052), (.161, .066), (.20, .066)], A.GG, 14), _tube(bm, [(.19, .058), (.38, .06), (.381, .078), (.42, .078)], A.AL, 14), _tube(bm, [(.415, .062), (.425, .062)], A.LC, 14)))
    return _scrap('nm_c_spyglass', bm)


# ------------------------------------------------------------------ 손에 든 것

def nm_h_weight(s):
    """로크: 저울추를 쇠막대에 꿴 망치."""
    bm = bmesh.new(); _shaft(bm, -.28, .78, A.IR, .018); _tube(bm, [(.62, .10), (.66, .115), (.84, .085), (.86, .05), (.90, .05), (.93, .03)], A.GG, 10); _put(bm, _T(0, 0, .97) @ _rot('X', 90), lambda: _hoop(bm, .03, .05, -.012, .012, A.IR, 12)); _hoop(bm, .098, .115, .70, .725, RU, 16)
    return _scrap('nm_h_weight', bm)


def nm_h_crowbar(s):
    """하나: 어깨까지 오는 노루발 지렛대."""
    bm = bmesh.new(); pts = [V(0, 0, -.55), V(0, 0, .95), V(0, -.06, 1.10), V(0, -.20, 1.16), V(0, -.31, 1.10)]
    for i, (p, q) in enumerate(zip(pts, pts[1:])): A.C._beam(bm, p, q, .045 + .012 * i, .04 - .005 * i, A.IR)
    for q in (-1, 1): _beam(bm, (q * .02, -.30, 1.10), (q * .045, -.40, 1.0), .035, .02, A.IR)
    _beam(bm, (0, 0, -.55), (0, .07, -.68), .06, .022, A.IR); _tube(bm, [(-.1, .03), (.12, .03)], A.CL, 10)
    return _scrap('nm_h_crowbar', bm)


def nm_h_hook(s):
    """브렌: 사람을 거는 긴 갈고리 장대와 달린 족쇄."""
    bm = bmesh.new(); rng = random.Random(s); _shaft(bm, -.6, 1.1, A.WD, .024); pts = [V(0, .02 - .22 * math.sin(a), 1.22 - .17 * math.cos(a) + .1) for a in (math.radians(0 + 24 * k) for k in range(10))]
    _beam(bm, (0, 0, 1.0), (0, .02, 1.16), .045, .045, A.IR)
    for i, (p, q) in enumerate(zip(pts, pts[1:])): A.C._beam(bm, p, q, .045 - .003 * i, .04 - .0025 * i, A.IR)
    e = N._links(bm, rng, V(0, .03, 1.0), 3, .035); _put(bm, _T(e.x, e.y + .02, e.z - .06) @ _rot('X', 80), lambda: _hoop(bm, .05, .075, -.018, .018, RU, 12))
    return _scrap('nm_h_hook', bm)


def nm_h_sawblade(s):
    """베르카: 큰 톱날을 자루에 물린 도끼."""
    bm = bmesh.new(); _shaft(bm, -.35, .95, A.WD, .026)
    def saw():
        _hoop(bm, .06, .27, -.012, .012, RU, 22)
        for k in range(14): a = math.tau * k / 14; d = V(math.cos(a), math.sin(a), 0); t = V(-math.sin(a), math.cos(a), 0); A.C._beam(bm, d * .26, d * .33 + t * .04, .055, .018, A.IR)
        _tube(bm, [(-.035, .075), (.035, .075)], A.IR, 12)
    _put(bm, _T(0, -.12, .82) @ _rot('Y', 90), saw)
    for z in (.62, .98): _hoop(bm, .02, .042, z - .02, z + .02, A.IR, 10)
    return _scrap('nm_h_sawblade', bm)


def nm_h_boss(s):
    """도막: 방패 배꼽쇠를 떼어 박은 가시 철퇴."""
    bm = bmesh.new(); _shaft(bm, -.25, .6, A.WD, .024); _tube(bm, [(.52, .06), (.58, .15), (.68, .17), (.78, .13), (.84, .04)], A.IR, 14); _hoop(bm, .16, .19, .655, .70, RU, 16)
    for k in range(8): a = math.tau * k / 8; d = V(math.cos(a), math.sin(a), 0); A.C._beam(bm, d * .16 + V(0, 0, .68), d * .25 + V(0, 0, .70), .035, .035, RU)
    return _scrap('nm_h_boss', bm)


def nm_h_pick(s):
    """구스: 닳은 굴착 곡괭이."""
    bm = bmesh.new(); _shaft(bm, -.35, .82, A.WD, .024); pts = [(-.44, .58), (-.30, .70), (-.12, .77), (.10, .78), (.27, .72), (.36, .64)]
    for i, ((y0, z0), (y1, z1)) in enumerate(zip(pts, pts[1:])): _beam(bm, (0, y0, z0), (0, y1, z1), .05 - .012 * abs(i - 2), .075 - .017 * abs(i - 2), A.IR)
    _hoop(bm, .02, .046, .70, .84, RU, 10)
    return _scrap('nm_h_pick', bm)


def nm_h_drawhook(s):
    """우물가 초병: 두레박 건지는 세 갈고리 장대."""
    bm = bmesh.new(); _shaft(bm, -.7, 1.35, A.WD, .02); _hoop(bm, .015, .036, 1.28, 1.36, A.IR, 10)
    for k in range(3):
        a = math.tau * k / 3 - math.pi / 2; d = V(math.cos(a), math.sin(a), 0); pts = [V(0, 0, 1.36), d * .10 + V(0, 0, 1.52), d * .20 + V(0, 0, 1.50), d * .23 + V(0, 0, 1.38)]
        for i, (p, q) in enumerate(zip(pts, pts[1:])): A.C._beam(bm, p, q, .034 - .006 * i, .034 - .006 * i, A.IR)
    for k in range(8): _hoop(bm, .017, .03, .2 + .026 * k, .222 + .026 * k, A.CL, 10)
    return _scrap('nm_h_drawhook', bm)


def nm_h_axe(s):
    """토르: 장작 패는 넓은 도끼."""
    bm = bmesh.new(); _shaft(bm, -.4, .98, A.WD, .026); A.K2._loft(bm, [[V(x * w, y, z) for x, z in ((-1, .86 - h), (1, .86 - h), (1, .86 + h), (-1, .86 + h))] for y, w, h in ((.10, .035, .06), (.0, .04, .06), (-.10, .028, .075), (-.22, .014, .14), (-.30, .003, .19))], A.IR, True, True)
    _hoop(bm, .02, .046, .78, .82, RU, 10); _tube(bm, [(-.08, .03), (.1, .03)], A.CL, 10)
    return _scrap('nm_h_axe', bm)


def nm_h_firebasket(s):
    """오르반: 봉화를 옮기는 불바구니 장대."""
    bm = bmesh.new(); rng = random.Random(s); _shaft(bm, -.7, 1.15, A.IR, .02)
    for k in range(7): a = math.tau * k / 7; c, d = math.cos(a), math.sin(a); _beam(bm, (c * .03, d * .03, 1.13), (c * .13, d * .13, 1.24), .018, .018, A.IR); _beam(bm, (c * .13, d * .13, 1.24), (c * .16, d * .16, 1.46), .018, .018, A.IR)
    for z, r in ((1.25, .13), (1.43, .155)): _hoop(bm, r - .008, r + .012, z - .012, z + .012, RU, 14)
    for k in range(9): A.K2._rock(bm, rng, V(rng.uniform(-.08, .08), rng.uniform(-.08, .08), 1.27 + .02 * k), V(.06, .055, .05), A.EM if k % 2 else A.BK)
    return _scrap('nm_h_firebasket', bm)


def nm_h_stamp(s):
    """파수장: 문서에 찍던 큰 쇠도장."""
    bm = bmesh.new(); _shaft(bm, -.2, .6, A.WD, .026); A._box(bm, (0, 0, .70), (.22, .22, .22), A.IR, 0, .014); A._box(bm, (0, 0, .83), (.25, .25, .05), A.GG, 0, .01)
    for q in (-1, 1): A._box(bm, (q * .06, 0, .862), (.03, .18, .02), A.IR, 0)
    A._box(bm, (0, .05, .862), (.14, .03, .02), A.IR, 0); _hoop(bm, .02, .046, .55, .60, RU, 10)
    return _scrap('nm_h_stamp', bm)


def nm_h_maul(s):
    """하록: 점호 때 문을 두드리던 쇠메."""
    bm = bmesh.new(); _shaft(bm, -.35, .85, A.IR, .025); _put(bm, _T(0, 0, .82) @ _rot('X', 90), lambda: (_tube(bm, [(-.24, .10), (-.22, .115), (-.10, .10), (.10, .10), (.22, .115), (.24, .10)], A.IR, 10), _hoop(bm, .10, .125, -.17, -.13, A.GG, 14), _hoop(bm, .10, .125, .13, .17, A.GG, 14))); _tube(bm, [(.9, .03), (1.0, .005)], A.IR, 8)
    return _scrap('nm_h_maul', bm)


def nm_h_flourpeel(s):
    """도르: 빵 굽던 넓적한 나무 삽."""
    bm = bmesh.new(); _shaft(bm, -.5, .8, A.WD, .022); A._box(bm, (0, 0, 1.0), (.30, .028, .44), A.WD, 0, .01); _beam(bm, (0, -.015, .74), (0, -.015, .95), .06, .03, A.WD)
    return _scrap('nm_h_flourpeel', bm)


def nm_h_chisel(s):
    """무그: 팔뚝만 한 돌정."""
    bm = bmesh.new(); _tube(bm, [(-.32, .075), (-.27, .08), (-.24, .045), (.45, .042)], A.IR, 8); _beam(bm, (0, 0, .43), (0, 0, .66), .10, .022, A.IR)
    return _scrap('nm_h_chisel', bm)


def nm_h_censer(s):
    """촛농 사제: 촛대를 거꾸로 쥔 장대."""
    bm = bmesh.new(); _shaft(bm, -.75, 1.0, A.IR, .018); _beam(bm, (-.22, 0, 1.0), (.22, 0, 1.0), .035, .035, A.GG)
    for x in (-.21, 0, .21): _tube(bm, [(1.0, .03), (1.03, .055), (1.05, .055)], A.GG, 10, (x, 0)); A._candle(bm, x, 0, 1.05, .24 if x == 0 else .15, True)
    return _scrap('nm_h_censer', bm)


# 새로 더하는 것은 맨 뒤에(앞에 끼우면 뒤의 씨앗 번호가 밀려 다른 모양으로 구워진다)
def nm_c_listen(s):
    """곡괭이를 놓지 못한 톨: 벽 너머 두드리는 소리를 듣던 큰 나팔통을 귀에 동여맸다. 해진 머릿수건 위로 끈이 엇갈린다."""
    bm = bmesh.new(); _tube(bm, [(.02, .142), (.12, .138), (.18, .09), (.20, .01)], A.CL, 14); _hoop(bm, .136, .156, .02, .065, A.CL, 16)
    _put(bm, _T(.12, -.01, .0) @ _rot('Z', -18) @ _rot('Y', 68), lambda: (_tube(bm, [(.0, .055), (.03, .05), (.14, .062), (.24, .10), (.31, .165), (.325, .172)], RU, 16), _tube(bm, [(.30, .15), (.24, .09), (.16, .05)], A.DK, 16), _hoop(bm, .16, .182, .31, .335, A.GG, 18), _hoop(bm, .058, .076, .13, .155, A.IR, 12)))
    for y in (-.05, .06): _beam(bm, (.13, y, .06), (-.02, y * .6, .205), .035, .014, A.WD); _beam(bm, (-.02, y * .6, .205), (-.145, y, .03), .035, .014, A.WD)
    _beam(bm, (-.13, .06, .04), (-.19, .13, -.18), .07, .014, A.CL); _beam(bm, (-.10, .10, .04), (-.11, .19, -.12), .06, .014, A.CL)
    return _scrap('nm_c_listen', bm)


def nm_c_permit(s):
    """공방의 제7호: 뒤통수에 선 문틀. 위 문미에 일곱 눈금이 서고 일곱째만 길다."""
    bm = bmesh.new(); _hoop(bm, .125, .15, .02, .07, A.IR, 18)
    for q in (-1, 1): A._box(bm, (q * .25, .13, .06), (.07, .08, .44), A.AL, 0, .01); A._box(bm, (q * .25, .084, .06), (.022, .016, .36), A.GG, 0); _beam(bm, (q * .13, .05, .045), (q * .24, .12, .045), .04, .035, A.IR)
    A._box(bm, (0, .13, .305), (.64, .10, .075), A.AL, 0, .012); A._box(bm, (0, .13, .255), (.46, .07, .03), A.IR, 0, .008)
    for k in range(7): A._box(bm, (-.24 + .08 * k, .13, .36 if k < 6 else .385), (.028, .06, .05 if k < 6 else .10), A.GG, 0)
    return _scrap('nm_c_permit', bm)


def nm_h_doorbar(s):
    """공방의 제7호: 문에서 뽑아 든 빗장. 네모난 긴 쇠에 걸쇠가 달려, 막아 세우고 벽 쪽으로 밀어낸다."""
    bm = bmesh.new(); A._box(bm, (0, 0, .42), (.075, .06, 2.15), A.AL, 0, .008)
    for z in (-.60, -.12, .16, .95, 1.44): A._box(bm, (0, 0, z), (.095, .08, .055), A.IR, 0, .006)
    A._box(bm, (0, -.10, 1.30), (.07, .16, .07), A.IR, 0, .008); A._box(bm, (0, -.165, 1.22), (.07, .05, .22), A.IR, 0, .008)   # 걸쇠
    A._box(bm, (0, 0, 1.50), (.13, .11, .10), A.GG, 0, .012); A._box(bm, (0, 0, -.67), (.11, .09, .08), A.GG, 0, .01)
    for k in range(7): A._box(bm, (0, -.034, .42 + .06 * k), (.05, .014, .018), A.GG, 0)
    return _scrap('nm_h_doorbar', bm)


def nm_w_tools(s):
    """공방장의 연장 걸이(벽가에 세운 판, 앞 = -y): 크기대로 걸린 연장 아홉 자리. 넷째 자리만 비어 걸쇠 둘과 연장 모양 자국만 남았다."""
    bm = bmesh.new()
    A._box(bm, (0, .02, 1.30), (2.9, .07, 1.36), A.IR, 0, .014)
    for q in (-1, 1): A._box(bm, (q * 1.36, .02, 1.0), (.12, .16, 2.0), A.AL, 0, .016); A._box(bm, (q * 1.36, .02, .04), (.22, .46, .08), A.AL, 0, .014)
    A._box(bm, (0, .02, 2.02), (3.0, .16, .11), A.AL, 0, .016); A._box(bm, (0, -.10, .60), (2.72, .28, .06), A.AL, 0, .012); A._box(bm, (0, -.03, 1.80), (2.6, .02, .025), A.GG, 0)
    for k in range(9):
        x = -1.16 + .29 * k; L = 1.02 - .075 * k; top = 1.72; y = -.075
        for q in (-1, 1): _beam(bm, (x + q * .035, -.02, top - .03), (x + q * .035, -.12, top - .02), .018, .018, A.GG)
        if k == 3: A._box(bm, (x, -.018, top - L / 2), (.075, .006, L), A.AL, 0); A._box(bm, (x, -.018, top - L + .06), (.17, .006, .13), A.AL, 0); continue   # 빈 자리: 그을음이 안 앉은 자국
        _beam(bm, (x, y, top + .05), (x, y, top - L * .55), .036, .036, A.WD if k % 2 else A.IR); _beam(bm, (x, y, top - L * .5), (x, y, top - L * .6), .055, .05, A.GG)
        e = top - L * .6; f = top - L
        if k in (0, 5):                                              # 집게
            for q in (-1, 1): _beam(bm, (x, y, e), (x + q * .07, y, (e + f) / 2), .03, .03, A.IR); _beam(bm, (x + q * .07, y, (e + f) / 2), (x + q * .015, y, f), .028, .028, A.IR)
        elif k in (1, 6): _beam(bm, (x, y, e), (x, y, f + .04), .05, .03, A.AL); A._box(bm, (x, y, f + .03), (.11, .03, .06), A.AL, 0, .004)   # 끌
        elif k in (2, 7): A._box(bm, (x, y, f + .08), (.20, .09, .11), A.IR, 0, .01)                                                       # 메
        else: _tube(bm, [(f, .003), (f + .1, .014), (e, .02)], A.GG, 8, (x, y))                                                             # 각인 바늘
    A._box(bm, (-.9, -.12, .67), (.34, .20, .08), A.WD, 0, .008); A._box(bm, (.55, -.12, .66), (.22, .18, .06), A.IR, 0, .008)
    return _scrap('nm_w_tools', bm)


def _duct(name, s, heat):
    """고대 도관의 데우는 자리(높이 2.7m, 앞 = -y): 벽에서 내려온 합금관이 돌 홈통에 박히고, 앞에 불판이 달려 있다.
    heat 0 = 서리와 고드름이 앉음, 1 = 맨 관, 2 = 창으로 속불이 비침. 멀리서도 셋이 갈리게 흰 덩어리·검은 관·붉은 창으로 나눈다."""
    rng = random.Random(s); bm = bmesh.new()
    A._box(bm, (0, .10, .22), (2.0, 1.1, .44), A.BK, 0, .03); A._box(bm, (0, .16, .52), (1.6, .86, .18), A.AL, 0, .02)
    _tube(bm, [(.60, .50), (1.0, .46), (2.2, .46), (2.34, .52), (2.46, .52), (2.7, .40)], A.AL, 20, (0, .16))
    for z in (.78, 1.22, 1.78, 2.12): _tube(bm, [(z - .05, .53), (z + .05, .53)], A.IR if z in (.78, 2.12) else A.AL, 20, (0, .16))
    for q in (-1, 1):
        _beam(bm, (q * .82, .30, .5), (q * .62, .34, 2.5), .16, .16, A.BK); _tube(bm, [(.60, .12), (1.7, .12), (1.78, .16)], A.AL, 12, (q * .62, -.06))
        A.T._strip(bm, V(q * .84, .20, .7), V(q * .66, .24, 2.3), V(0, -1, 0), .04, A.GG)
    A._box(bm, (0, -.33, 1.50), (.44, .10, .50), A.IR, 0, .012)                                   # 속을 보는 창
    for k in range(4): A._box(bm, (0, -.392, 1.34 + k * .107), (.34, .012, .062), A.EM if heat == 2 else A.DK)
    A._box(bm, (0, -.60, .30), (1.0, .56, .60), A.BK, 0, .025); _hoop(bm, .34, .43, .58, .72, A.AL, 18, (0, -.62)); _tube(bm, [(.58, .34), (.62, .34)], A.DK, 18, (0, -.62))   # 불판
    if heat == 0:
        for k in range(46):                                                                      # 관과 고리에 엉긴 서리
            t = rng.uniform(-2.9, .1); z = rng.choice((.80, 1.24, 1.80, 2.14, 2.36, 1.0, 2.5)) + rng.uniform(-.06, .08); r = .50
            A.K2._rock(bm, rng, V(math.cos(t) * r, .16 + math.sin(t) * r, z), V(rng.uniform(.07, .17), rng.uniform(.06, .12), rng.uniform(.05, .13)), A.WA)
        for k in range(16):                                                                      # 고드름
            t = rng.uniform(-2.8, -.3); z = rng.choice((1.18, 1.74, 2.08, 2.30)); L = rng.uniform(.14, .36)
            _tube(bm, [(z - L, .002), (z, rng.uniform(.022, .045))], A.WA, 6, (math.cos(t) * .56, .16 + math.sin(t) * .56))
        for k in range(14): A.K2._rock(bm, rng, V(rng.uniform(-1, 1), rng.uniform(-.5, -.3), .46), V(rng.uniform(.08, .2), .1, .05), A.WA)
    return _scrap(name, bm)


def nm_w_duct_cold(s): return _duct('nm_w_duct_cold', 41, 0)
def nm_w_duct_mild(s): return _duct('nm_w_duct_mild', 41, 1)
def nm_w_duct_hot(s): return _duct('nm_w_duct_hot', 41, 2)


def nm_w_roomlamp(s):
    """룬을 안 태우는 작은 등(높이 .62m): 네모난 밑판, 도관에 물린 받침, 글자 셋을 새긴 갓."""
    bm = bmesh.new()
    A._box(bm, (0, 0, .03), (.40, .40, .06), A.AL, 0, .008); A._box(bm, (0, 0, .08), (.30, .30, .05), A.IR, 0, .006)
    for x in (-1, 1):
        for y in (-1, 1): _beam(bm, (x * .13, y * .13, .09), (x * .11, y * .11, .46), .022, .022, A.IR)
    A._box(bm, (0, 0, .27), (.17, .17, .30), A.EM, 0, .01)
    A._box(bm, (0, 0, .48), (.32, .32, .035), A.AL, 0, .006); _tube(bm, [(.49, .12), (.56, .05), (.58, .05)], A.AL, 16)
    for k in range(3): A._box(bm, (-.07 + .07 * k, -.152, .27), (.025, .012, .09 + .03 * (k % 2)), A.GG)
    return _scrap('nm_w_roomlamp', bm)


def nm_w_bedding(s):
    """바닥에 깐 아이 잠자리(1.5 x .7m): 짚 자리, 구겨진 담요, 말아 놓은 베개. 머리 = +y."""
    rng = random.Random(s); bm = bmesh.new()
    A._box(bm, (0, 0, .025), (.74, 1.56, .05), A.PA, 0, .01)
    nx, ny = 7, 11; g = [[bm.verts.new(V(-.36 + .72 * i / nx + rng.uniform(-.015, .015), -.80 + 1.12 * j / ny, .06 + .075 * math.sin(math.pi * i / nx) ** .7 + .022 * math.sin(i * 2.1 + j * 1.3) + rng.uniform(0, .018))) for i in range(nx + 1)] for j in range(ny + 1)]
    for j in range(ny):
        for i in range(nx): f = bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i])); f.material_index = A.CL; f.smooth = True
    b = set(bm.verts); _tube(bm, [(-.27, .05), (-.24, .085), (.24, .085), (.27, .05)], A.CL, 14); _at(bm, b, _T(0, .60, .12) @ _rot('Y', 90))
    return _scrap('nm_w_bedding', bm)


MAKERS = [f for n, f in list(globals().items()) if n.startswith(("nm_c_", "nm_h_", "nm_w_"))]
