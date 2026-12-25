"""이름만 빌려 서 있던 자리의 적 셋이 쓴 것(nm_c_*)·든 것(nm_h_*)·진 것(nm_*)·던지는 것(nm_t_*, g1.3.750) — named_kit.makers()가 더한다.

하층 승강로 파수병(도르래 갓·줄에 단 균형추·통행세 함) · 등잔에 기름을 붓는 파수병(심지 접시·주둥이 긴 기름통·기름 항아리 셋) ·
명령을 기다리는 기관(바늘 멈춘 눈금판·찍는 기둥·명령 띠를 감은 북 둘). 좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

from named_gear import _put
from named_gear_e import _strip
from named_kit import A, RU, V, _beam, _hoop, _links, _rot, _scrap, _straps, _T, _tube


def _counter(bm, n=6, h=.42, r=.17):
    """균형추: 위아래가 벌어진 여섯 모 쇳덩이. 옆면마다 무게 금이 다른 수로 파였다. 밑이 z=0."""
    _tube(bm, [(0, r * .86), (.03, r), (.10, r), (.13, r * .84), (h - .13, r * .84), (h - .10, r), (h - .03, r), (h, r * .7)], A.IR, n)
    _hoop(bm, r * .98, r * 1.10, .045, .085, RU, n); _hoop(bm, r * .98, r * 1.10, h - .085, h - .045, RU, n)
    for k in range(n):
        a = math.tau * (k + .5) / n; d = r * .84 * math.cos(math.pi / n)
        for i in range(k % 4 + 1): _put(bm, _rot('Z', math.degrees(a)) @ _T(d + .004, 0, .17 + .045 * i), lambda: A._box(bm, (0, 0, 0), (.012, .085, .018), A.GG, 0))
    _put(bm, _T(0, 0, h + .045) @ _rot('X', 90), lambda: _hoop(bm, .035, .062, -.018, .018, A.IR, 10))


# ------------------------------------------------------------------ 하층 승강로 파수병

def nm_c_sheave(s):
    """도르래 갓: 홈 파인 큰 바퀴가 머리 위에 비스듬히 얹히고, 줄 두 가닥이 홈을 타고 어깨로 늘어진다. 얼굴엔 살창."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.02, .150), (.05, .165), (.13, .145), (.18, .07)], A.IR, 12)
    def wheel():
        _hoop(bm, .235, .300, -.055, -.022, A.AL, 24); _hoop(bm, .235, .300, .022, .055, A.AL, 24); _hoop(bm, .215, .262, -.024, .024, A.CL, 24)
        _hoop(bm, .045, .085, -.07, .07, A.IR, 12)
        for k in range(5): a = math.tau * k / 5; _beam(bm, (math.cos(a) * .07, math.sin(a) * .07, 0), (math.cos(a) * .24, math.sin(a) * .24, 0), .055, .034, A.IR)
    _put(bm, _T(.0, .03, .255) @ _rot('Y', 12) @ _rot('X', 8), wheel)
    for q in (-1, 1): _beam(bm, (q * .10, 0, .12), (q * .06, .02, .26), .05, .06, RU)
    for q in (-1, 1):   # 홈에서 늘어진 줄
        p = V(q * .285, .05, .24 - q * .05)
        for k in range(7): r = p + V(q * .012 + rng.uniform(-.008, .008), .012 * k * .5, -.075); _beam(bm, p, r, .034, .034, A.CL if k % 2 else A.GC); p = r
        _tube(bm, [(p.z - .06, .03), (p.z, .038)], RU, 8, (p.x, p.y))
    for k in range(5): _beam(bm, (-.09 + .045 * k, -.178 + .02 * abs(k - 2) * .5, .05), (-.08 + .04 * k, -.165, -.12), .020, .016, A.IR)
    _beam(bm, (-.13, -.165, .045), (.13, -.165, .045), .036, .026, RU)
    return _scrap('nm_c_sheave', bm)


def nm_h_counter(s):
    """줄에 단 균형추: 손에 감은 굵은 줄, 쇠고리, 짧은 사슬 끝의 여섯 모 추."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(5): _put(bm, _T(0, 0, -.09 + .042 * k) @ _rot('X', 8 * (-1) ** k), lambda: _hoop(bm, .020, .052, -.019, .019, A.CL if k % 2 else A.GC, 12))
    p = V(0, 0, -.10)
    for k in range(6): q = p + V(rng.uniform(-.02, .03), .012 * k, -.07); _beam(bm, p, q, .034, .034, A.CL); p = q   # 남은 줄
    for k in range(6): _put(bm, _T(0, 0, .155 + .062 * k) @ _rot('Z', 90 * (k % 2)) @ _rot('X', 90), lambda: _hoop(bm, .020, .044, -.013, .013, A.IR, 10))
    _put(bm, _T(0, 0, 1.02) @ _rot('X', 180), lambda: _counter(bm, h=.44, r=.185))
    return _scrap('nm_h_counter', bm)


def nm_tollchest(s):
    """통행세 함: 등에 비스듬히 멘 쇠테 함. 투입구 셋, 넘친 표들이 사슬에 꿰여 옆으로 늘어진다."""
    bm = bmesh.new(); rng = random.Random(s)
    def chest():
        A._box(bm, (0, 0, 0), (.62, .34, .50), A.WD, 0, .02)
        for x in (-.24, 0, .24): A._box(bm, (x, 0, 0), (.055, .37, .53), A.IR, 0, .008)
        for z in (-.24, .24): A._box(bm, (0, 0, z), (.66, .38, .045), RU, 0, .008)
        for x in (-.12, .12): A._box(bm, (x, .04, .268), (.13, .035, .012), A.DK, 0)
        A._box(bm, (0, .19, .02), (.17, .05, .20), A.AL, 0, .012); A._box(bm, (0, .22, -.01), (.022, .012, .08), A.DK, 0)
    _put(bm, _T(.03, .38, .06) @ _rot('Y', -13), chest)
    for q, n in ((-1, 6), (1, 8)):
        p = V(q * .34, .36, .20 - q * .06)
        for k in range(n):
            r = p + V(q * .028, rng.uniform(-.01, .02), -.088); _beam(bm, p, r, .045 if k % 2 else .02, .02 if k % 2 else .045, A.IR); p = r
            if k % 2: _put(bm, _T(p.x + q * .03, p.y + .02, p.z - .03) @ _rot('Y', q * rng.uniform(4, 26)), lambda: (A._box(bm, (0, 0, -.03), (.075, .014, .10), A.AL if k % 4 == 1 else RU, 0, .006), A._box(bm, (0, .010, -.04), (.035, .006, .03), A.GG, 0)))
    _straps(bm, A.CL)
    return _scrap('nm_tollchest', bm)


def nm_t_counter(s):
    """떨어지는 균형추: 끊긴 줄이 위로 휘날린다. 밑이 z=0."""
    bm = bmesh.new(); rng = random.Random(s)
    _put(bm, _rot('X', 0), lambda: _counter(bm, h=.95, r=.40))
    p = V(0, 0, 1.03)
    for k in range(9): q = p + V(rng.uniform(-.05, .05) + .02 * math.sin(k), rng.uniform(-.05, .05), .11); _beam(bm, p, q, .055, .055, A.CL if k % 2 else A.GC); p = q
    for k in range(3): _beam(bm, p, p + V(rng.uniform(-.07, .07), rng.uniform(-.07, .07), .10), .018, .018, A.CL)
    return _scrap('nm_t_counter', bm)


# ------------------------------------------------------------------ 등잔에 기름을 붓는 파수병

def _oilpot(bm, h, r, lid=True):
    """배부른 기름 항아리, 밑이 z=0. 목을 끈으로 동이고 어깨에 룬 금 한 줄."""
    _tube(bm, [(0, r * .55), (.04, r * .72), (h * .35, r), (h * .62, r * .92), (h * .80, r * .46), (h * .92, r * .42), (h, r * .56)], A.UR, 16)
    _hoop(bm, r * .97, r * 1.03, h * .42, h * .46, A.GG, 16); _hoop(bm, r * .44, r * .56, h * .82, h * .90, A.CL, 12)
    if lid: _tube(bm, [(h, r * .5), (h + .03, r * .40), (h + .05, r * .12), (h + .09, r * .14)], A.WD, 10)


def nm_c_wickdish(s):
    """심지 접시: 머리에 얹은 넓은 등잔. 테두리의 주둥이 다섯에 심지가 물렸고 셋만 타며, 기름이 흘러 굳었다. 얼굴엔 그을린 가리개."""
    bm = bmesh.new(); rng = random.Random(s)
    _hoop(bm, .135, .165, -.02, .08, A.IR, 14)
    _tube(bm, [(.07, .10), (.09, .20), (.13, .285), (.175, .315), (.185, .300), (.14, .25), (.125, .06)], A.UR, 20)
    for k in range(5):
        a = math.radians(-90 + 72 * k); d = V(math.cos(a), math.sin(a), 0)
        _beam(bm, d * .27 + V(0, 0, .155), d * .39 + V(0, 0, .185), .085, .045, A.UR); _beam(bm, d * .34 + V(0, 0, .195), d * .41 + V(0, 0, .225), .022, .022, A.WX)
        if k in (0, 2, 3): _put(bm, _T(*(d * .415 + V(0, 0, .228))), lambda: _tube(bm, [(0, .018), (.03, .026), (.075, .012), (.10, .002)], A.FL, 7))
        for i in range(2): x = d * (.30 + .03 * i) + V(-d.y, d.x, 0) * rng.uniform(-.06, .06); _beam(bm, x + V(0, 0, .15), x + V(0, 0, .15 - rng.uniform(.06, .14)), .022, .018, A.WX)
    A._box(bm, (0, -.168, -.03), (.20, .020, .15), RU, 0, .012)
    for q in (-1, 1): A._box(bm, (q * .048, -.181, -.005), (.052, .008, .014), A.DK, q * .12)
    A._box(bm, (0, -.181, -.065), (.012, .008, .06), A.DK, 0)
    return _scrap('nm_c_wickdish', bm)


def nm_h_oilcan(s):
    """주둥이 긴 기름통: 배부른 쇠통에서 길게 휘어 나온 주둥이(+Z), 위에 반달 손잡이, 끝에 맺힌 기름."""
    bm = bmesh.new()
    _tube(bm, [(-.20, .10), (-.17, .155), (-.02, .175), (.10, .15), (.20, .07), (.24, .05)], A.IR, 16)
    _hoop(bm, .165, .185, -.03, .01, A.AL, 16); _hoop(bm, .15, .165, -.17, -.13, RU, 16); _hoop(bm, .045, .068, .19, .24, A.AL, 12)
    P = [(0, 0, .22), (0, .02, .40), (0, .015, .60), (0, -.02, .80), (0, -.08, .98), (0, -.13, 1.06)]
    for i, (p, q) in enumerate(zip(P, P[1:])): _beam(bm, p, q, .062 - .008 * i, .062 - .008 * i, A.IR if i % 2 else RU)
    _put(bm, _T(0, -.14, 1.07) @ _rot('X', 34), lambda: _tube(bm, [(-.02, .018), (.05, .034), (.06, .026)], A.AL, 10))
    H = [(0, .14, .14), (0, .25, .10), (0, .28, -.02), (0, .23, -.13), (0, .14, -.15)]
    for p, q in zip(H, H[1:]): _beam(bm, p, q, .038, .028, A.WD)
    for k in range(3): _tube(bm, [(1.10 + .05 * k, .004), (1.115 + .05 * k, .012 - .002 * k), (1.13 + .05 * k, .003)], A.WX, 6, (0, -.165))
    for k in range(4): _put(bm, _rot('Z', 90 * k + 30), lambda: A._box(bm, (.170, 0, .04), (.012, .05, .05), A.GG, 0))
    return _scrap('nm_h_oilcan', bm)


def nm_oiljars(s):
    """기름 항아리 셋: 멍에 틀에 크고 작은 항아리를 층층이 매달고, 옆 선반엔 켜진 등잔이 줄지어 섰다."""
    bm = bmesh.new()
    for x in (-.30, .30): _beam(bm, (x, .20, -.46), (x * 1.08, .24, .62), .06, .055, A.WD)
    for z in (-.34, .10, .54): _beam(bm, (-.40, .24, z), (.40, .24, z), .05, .05, A.WD)
    _put(bm, _T(-.03, .40, -.36) @ _rot('Y', 4), lambda: _oilpot(bm, .52, .235))
    _put(bm, _T(-.24, .38, .16) @ _rot('Y', -9), lambda: _oilpot(bm, .36, .150)); _put(bm, _T(.10, .39, .15) @ _rot('Y', 7), lambda: _oilpot(bm, .40, .165, False))
    for x, z in ((-.24, .54), (.10, .57)): _beam(bm, (x, .26, .54), (x, .38, z - .02), .03, .03, A.CL)
    A._box(bm, (.42, .32, .10), (.20, .22, .03), A.WD, 0, .008)
    for k, (x, y) in enumerate(((.37, .26), (.47, .30), (.40, .38))):
        _tube(bm, [(.118, .030), (.135, .052), (.150, .056), (.146, .020)], A.UR, 10, (x, y)); _put(bm, _T(x, y - .03, .148), lambda: _tube(bm, [(0, .012), (.025, .020), (.07, .003)], A.FL, 6))
    p = V(.34, .34, .52)   # 국자
    _beam(bm, p, p + V(.10, .04, -.34), .022, .022, A.IR); _put(bm, _T(*(p + V(.105, .045, -.38))), lambda: _tube(bm, [(-.02, .02), (.0, .055), (.05, .062), (.045, .03)], A.IR, 10))
    _straps(bm, A.CL)
    return _scrap('nm_oiljars', bm)


def nm_t_lampdish(s):
    """던지는 켜진 등잔: 주둥이 하나에 불이 붙은 접시와 출렁이는 기름."""
    bm = bmesh.new()
    _tube(bm, [(0, .10), (.05, .19), (.13, .245), (.19, .235), (.17, .20), (.12, .05)], A.UR, 16)
    _tube(bm, [(.13, .19), (.145, .02)], A.WX, 14); _beam(bm, (0, -.20, .13), (0, -.36, .19), .10, .05, A.UR); _beam(bm, (0, -.30, .20), (0, -.39, .24), .028, .028, A.WX)
    _put(bm, _T(0, -.39, .24), lambda: _tube(bm, [(0, .03), (.07, .055), (.18, .028), (.26, .004)], A.FL, 8))
    P = [(0, .20, .08), (0, .33, .10), (0, .35, .19), (0, .24, .19)]
    for p, q in zip(P, P[1:]): _beam(bm, p, q, .035, .025, A.IR)
    return _scrap('nm_t_lampdish', bm)


# ------------------------------------------------------------------ 명령을 기다리는 기관

def nm_c_dialface(s):
    """바늘 멈춘 눈금판: 얼굴을 덮은 둥근 판에 열두 눈금, 한 칸 비켜 멈춘 바늘. 뒤통수로는 띠가 드나드는 쇠 아가리."""
    bm = bmesh.new()
    _tube(bm, [(-.06, .145), (.02, .160), (.12, .150), (.19, .09), (.205, .03)], A.AL, 10)
    def dial():
        _tube(bm, [(-.03, .205), (.0, .215), (.02, .205)], A.IR, 24); _hoop(bm, .190, .222, .012, .045, A.AL, 24); _tube(bm, [(.018, .185), (.024, .18)], A.BK, 24)
        for k in range(12): a = math.tau * k / 12; _put(bm, _rot('Z', math.degrees(a)), lambda: A._box(bm, (.158 - .008 * (k % 3 == 0), 0, .028), (.040 if k % 3 == 0 else .024, .013, .008), A.GG, 0))
        _beam(bm, (-.03, -.02, .036), (.112, .068, .036), .020, .010, A.GG); _tube(bm, [(.024, .028), (.048, .020)], RU, 10)
    _put(bm, _T(0, -.170, .03) @ _rot('X', 90) @ _rot('Z', 0), dial)
    A._box(bm, (0, .175, .02), (.26, .09, .11), A.IR, 0, .012); A._box(bm, (0, .224, .02), (.20, .012, .028), A.DK, 0)
    for q in (-1, 1): _put(bm, _T(q * .165, .02, .05) @ _rot('Y', q * 90), lambda: _tube(bm, [(0, .060), (.05, .055), (.055, .03), (.11, .024)], RU, 10))
    _beam(bm, (.06, .05, .19), (.06, .05, .36), .022, .022, A.IR); _tube(bm, [(.36, .02), (.38, .036), (.42, .036), (.44, .012)], A.GG, 10, (.06, .05))
    return _scrap('nm_c_dialface', bm)


def nm_h_press(s):
    """찍는 기둥: 굵은 안쪽 기둥이 바깥 통을 드나들고, 끝(+Z)의 네모 머리 밑면에 규격 무늬가 도드라졌다."""
    bm = bmesh.new()
    _tube(bm, [(-.56, .030), (-.54, .050), (-.48, .050), (-.46, .030), (.16, .030)], A.IR, 12)
    for z in (-.30, -.10, .06): _hoop(bm, .028, .043, z - .03, z + .03, A.CL, 12)
    _tube(bm, [(.16, .060), (.19, .078), (.56, .078), (.60, .064)], A.AL, 14); _hoop(bm, .075, .094, .22, .26, RU, 14); _hoop(bm, .075, .094, .48, .52, RU, 14)
    for k in range(4): a = math.tau * k / 4 + .6; _beam(bm, (math.cos(a) * .10, math.sin(a) * .10, .20), (math.cos(a) * .10, math.sin(a) * .10, .82), .024, .024, A.IR)
    _tube(bm, [(.58, .046), (.82, .046)], A.IR, 12)
    A._box(bm, (0, 0, .90), (.36, .36, .17), A.AL, 0, .022); A._box(bm, (0, 0, .815), (.28, .28, .04), RU, 0, .012); A._box(bm, (0, 0, .995), (.31, .31, .03), A.IR, 0, .008)
    for x in (-.09, 0, .09):
        for y in (-.09, 0, .09):
            if (x or y) and not (x and y and x * y > 0): A._box(bm, (x, y, 1.015), (.058, .058, .022), A.GG if not (x and y) else A.IR, 0, .005)
    for q in (-1, 1): A._box(bm, (q * .186, 0, .90), (.014, .16, .07), A.DK, 0); A._box(bm, (0, q * .186, .90), (.16, .014, .07), A.DK, 0)
    return _scrap('nm_h_press', bm)


def nm_ordertape(s):
    """명령 띠: 등의 틀에 물린 큰 북 둘. 위 북에서 풀린 구멍 뚫린 띠가 아래 북으로 가다 끊겨 바닥으로 흘러내린다."""
    bm = bmesh.new(); rng = random.Random(s)
    for x in (-.24, .24): _beam(bm, (x, .20, -.42), (x, .22, .70), .055, .06, A.IR)
    for z in (-.40, .14, .68): _beam(bm, (-.28, .22, z), (.28, .22, z), .05, .05, A.IR)
    def drum(full):
        _tube(bm, [(-.17, full), (.17, full)], A.PA, 22)
        for z in (-.20, .175): _tube(bm, [(z, .21), (z + .025, .21)], A.AL, 22)
        _tube(bm, [(-.26, .030), (.26, .030)], RU, 10)
        for z in (-.205, .203):
            for k in range(6): a = math.tau * k / 6; A._box(bm, (math.cos(a) * .12, math.sin(a) * .12, z), (.05, .05, .012), A.DK, a)
    _put(bm, _T(0, .42, .44) @ _rot('Y', 90), lambda: drum(.17)); _put(bm, _T(0, .42, -.16) @ _rot('Y', 90), lambda: drum(.085))
    p = V(0, .59, .42)
    for k in range(6): q = p + V(.012 * math.sin(k), .012 * math.sin(k * 1.3), -.085); _put(bm, _T(*((p + q) / 2)), lambda: (A._box(bm, (0, 0, 0), (.26, .010, .092), A.PA, 0), [A._box(bm, (-.09 + .045 * i, .007, .015 * (-1) ** (i + k)), (.020, .006, .020), A.DK, 0) for i in range(5) if (i * 3 + k) % 4]))  ; p = q
    _strip(bm, rng, (.02, .60, -.10), .62, .26, A.PA, 0, -4, A.DK); _strip(bm, rng, (-.16, .47, -.20), .40, .20, A.PA, 24, -3, A.DK)
    _straps(bm, A.IR)
    return _scrap('nm_ordertape', bm)


MAKERS = [nm_c_sheave, nm_h_counter, nm_tollchest, nm_t_counter, nm_c_wickdish, nm_h_oilcan, nm_oiljars, nm_t_lampdish, nm_c_dialface, nm_h_press, nm_ordertape]
