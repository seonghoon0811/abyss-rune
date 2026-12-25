"""얼음 갇힌 저수조의 이름 있는 적이 쓴 것(nm_c_*)·든 것(nm_h_*)·진 것(nm_*)·부리는 것(nm_t_*, g1.3.695).

얼음 낚는 자: 저수조에 가라앉은 등을 얼음 구멍으로 낚아 올리는 사람. 낚은 등은 물째 얼어 등에 주렁주렁 달려 있고, 머리 위로 입질 대 셋이 휘어 있다.
좌표는 named_gear.py · named_kit.py 첫머리. 얼음(gear_ice)은 게임에서 CharacterModel.rime_mat()이 된다."""
from __future__ import annotations

import math
import random

import bmesh

from named_gear import _put
from named_gear_d import _hoop
from named_gear_e import _strip
from named_kit import A, RU, _beam, _carve, _rot, _smooth, _straps, _T, _tube

IC = RU + 1                                    # 얼음


def _iced(name, bm):
    """named_kit._scrap과 같고 얼음 재질이 하나 더 있다."""
    A.R.M.setdefault("scrap_rust", A.R._flat_mat("scrap_rust", (0.36, 0.25, 0.18, 1), 0.0, 0.9))
    A.R.M.setdefault("gear_ice", A.R._flat_mat("gear_ice", (0.55, 0.70, 0.78, 1), 0.0, 0.2))
    _carve(bm)
    return _smooth(A.C._finish(name, bm, A.MATS + ["scrap_rust", "gear_ice"], 0.7))


def _ice(bm, p, yaw, pitch, l, r, tip=.12):
    """결정 하나: p에서 pitch만큼 누워 yaw 쪽으로 뻗는 여섯모 기둥."""
    _put(bm, _T(*p) @ _rot('Z', yaw) @ _rot('X', pitch) @ _rot('Z', 17 * l * 40), lambda: _tube(bm, [(0, r * .85), (l * .35, r), (l * .74, r * .72), (l, r * tip)], IC, 6))


def _drowned(bm, p, k, lean, seed):
    """물째 언 등 하나: 쇠갓과 살, 아직 꺼지지 않은 심, 그 둘레의 얼음 덩이."""
    rng = random.Random(seed)
    _put(bm, _T(*p) @ _rot('Y', lean), lambda: (
        _tube(bm, [(-.02 * k, .02 * k), (-.05 * k, .085 * k), (-.075 * k, .098 * k), (-.08 * k, .06 * k)], A.IR, 10), _tube(bm, [(-.27 * k, .06 * k), (-.255 * k, .088 * k), (-.235 * k, .088 * k)], RU, 10),
        _tube(bm, [(-.235 * k, .045 * k), (-.17 * k, .058 * k), (-.09 * k, .035 * k)], A.LC, 8), [_put(bm, _rot('Z', a), lambda: _beam(bm, (0, -.078 * k, -.25 * k), (0, -.078 * k, -.07 * k), .012 * k, .012 * k, A.IR)) for a in (0, 72, 144, 216, 288)],
        [_ice(bm, (.05 * k * math.cos(a), .05 * k * math.sin(a), -.27 * k), math.degrees(a), 180 - rng.uniform(4, 26), rng.uniform(.10, .24) * k, rng.uniform(.030, .050) * k) for a in [math.tau * i / 5 for i in range(5)]],
        _ice(bm, (.05 * k, .05 * k, -.20 * k), rng.uniform(0, 360), 62, .15 * k, .055 * k)))


# ------------------------------------------------------------------ 얼음 낚는 자

def nm_lampcatch(s):
    """등에 진 낚시 틀: 접은 걸상과 줄 감는 물레, 양옆에 낚아 올린 언 등 다섯, 머리 위로 휜 입질 대 셋(끝마다 방울)."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1): _beam(bm, (q * .22, .20, -.52), (q * .19, .23, .52), .046, .050, A.WD)
    for z in (-.44, -.02, .42): _beam(bm, (-.27, .22, z), (.27, .22, z), .042, .042, A.WD)
    # 접은 걸상: 앉는 판과 엇갈린 다리
    _put(bm, _T(0, .30, -.30) @ _rot('X', 6), lambda: (A._box(bm, (0, 0, 0), (.42, .040, .34), A.WD, 0, .012), [_beam(bm, (q * .17, .035, -.24), (-q * .17, .035, .20), .034, .030, A.WD) for q in (-1, 1)]))
    # 물레: 옆으로 누운 얼레에 감긴 줄과 손잡이
    _put(bm, _T(0, .36, .12) @ _rot('Y', 90), lambda: (_tube(bm, [(-.17, .070), (.17, .070)], A.CL, 16), [_hoop(bm, .03, .165, x, x + .022, A.WD, 16) for x in (-.19, .168)], _beam(bm, (0, 0, .19), (0, 0, .28), .024, .024, A.IR), _beam(bm, (0, 0, .27), (.13, 0, .27), .022, .022, A.IR), _beam(bm, (.13, 0, .27), (.13, 0, .36), .030, .030, A.WD)))
    # 입질 대 셋: 가운데 것이 가장 높다. 끝의 방울과 붉은 헝겊
    for k, (x, h, lean, out) in enumerate(((-.17, .86, -20, .30), (0, 1.10, 2, .40), (.17, .78, 22, .26))):
        P = [(x, .24, .38)]
        for i in range(1, 7):
            u = i / 6
            P.append((x + math.sin(math.radians(lean)) * h * u, .24 + .10 * math.sin(math.pi * u) - out * u ** 2.6 * 1.5, .38 + h * (u - .20 * u ** 3)))
        for i, (a, b) in enumerate(zip(P, P[1:])): _beam(bm, a, b, .032 - .003 * i, .032 - .003 * i, A.WD)
        e = P[-1]
        _beam(bm, e, (e[0], e[1] - .01, e[2] - .10), .008, .008, A.DK); _put(bm, _T(e[0], e[1] - .01, e[2] - .10), lambda: (_tube(bm, [(-.085, .050), (-.070, .046), (-.02, .030), (0, .012)], RU, 10), _tube(bm, [(-.105, .004), (-.095, .014), (-.075, .010)], A.IR, 6)))
        _strip(bm, rng, (P[4][0], P[4][1], P[4][2]), .22 + .05 * k, .05, A.CL, 40 * k, 6)
        for i in (3, 5): _ice(bm, P[i], rng.uniform(0, 360), 176, rng.uniform(.10, .17), .016)
    # 낚은 등: 왼쪽에 셋, 오른쪽에 둘
    _beam(bm, (-.52, .24, .34), (.50, .24, .30), .036, .036, A.WD)
    for i, (x, y, z, k, a) in enumerate(((-.50, .26, .26, 1.15, 7), (-.34, .34, .10, .85, -4), (-.46, .30, -.22, .95, 10), (.48, .26, .20, 1.0, -8), (.40, .34, -.16, 1.2, 5))):
        _beam(bm, (x, y - .02, .34 if i in (0, 3) else z + .10), (x, y, z), .010, .010, A.DK); _drowned(bm, (x, y, z), k, a, s + i)
    # 걸상과 틀에 앉은 고드름
    for i in range(9): _ice(bm, (-.24 + .06 * i, .27 + .03 * (i % 3), -.46 - .02 * (i % 2)), 40 * i, 178, (.10, .20, .14)[i % 3], .020)
    for i in range(6): _ice(bm, (-.20 + .08 * i, .34, .02 + .16 * (i % 2)), 160 + 12 * i, 58, .13 + .03 * (i % 3), .036)
    _straps(bm, A.WD)
    return _iced('nm_lampcatch', bm)


def nm_c_frosthood(s):
    """얼어붙은 털두건: 앞챙이 고드름으로 내려왔고, 눈은 가는 틈 하나 난 눈가리개로 가렸다. 턱까지 두른 목도리."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.10, .205), (-.02, .215), (.08, .205), (.16, .160), (.215, .090), (.235, .02)], A.GC, 20, (0, .02))
    # 털 테: 얼굴을 두른 두꺼운 다발
    for k in range(19):
        a = math.radians(-128 + 256 * k / 18); x, z = math.sin(a) * .185, .035 + math.cos(a) * .165
        _put(bm, _T(x, -.145 - .02 * math.cos(a), z) @ _rot('Y', math.degrees(a)) @ _rot('X', rng.uniform(-24, 14)), lambda: A._box(bm, (0, 0, .018), (.052, .060, .085 + .02 * (k % 3)), A.CL if k % 3 else A.GC, 0, .014))
    # 앞챙의 고드름
    for k in range(9):
        x = -.13 + .0325 * k; _ice(bm, (x, -.185 - .02 * math.cos(x * 9), .165 - 1.6 * x * x), 0, 174, (.05, .09, .065, .11, .06)[k % 5], .013)
    # 눈가리개: 뼈처럼 닳은 나무판에 가로 틈
    A._box(bm, (0, -.172, .012), (.235, .026, .062), A.WD, 0, .010); A._box(bm, (0, -.187, .012), (.17, .006, .012), A.DK, 0)
    for q in (-1, 1): _beam(bm, (q * .115, -.165, .012), (q * .20, .02, .02), .018, .030, A.CL)
    # 목도리: 세 겹, 왼쪽으로 늘어진 끝
    for k, (r, z) in enumerate(((.165, -.175), (.180, -.140), (.168, -.105))): _put(bm, _T(0, -.01, z) @ _rot('X', 7 - 6 * k), lambda: _hoop(bm, r - .035, r + .012, -.020, .026, A.GC if k % 2 else A.CL, 20))
    _strip(bm, rng, (.12, -.15, -.17), .46, .12, A.CL, 14, 4); _strip(bm, rng, (.15, -.10, -.17), .34, .10, A.PA, 40, 4)
    for k in range(5): _ice(bm, (-.10 + .06 * k, .14, .19 - .02 * k), 170 + 14 * k, 34, .09 + .02 * (k % 2), .028)
    return _iced('nm_c_frosthood', bm)


def nm_h_auger(s):
    """얼음 송곳: 키만 한 쇠자루, 위에 두 손으로 돌리는 굽은 손잡이, 아래(+Z)에 두 줄로 감긴 넓은 날과 갈라진 끝."""
    bm = bmesh.new()
    _beam(bm, (0, 0, -.42), (0, 0, .76), .040, .040, A.IR)
    P = [(0, 0, -.40), (.16, 0, -.44), (.17, 0, -.64), (0, 0, -.68)]
    for a, b in zip(P, P[1:]): _beam(bm, a, b, .034, .034, A.IR)
    _put(bm, _T(.17, 0, -.54), lambda: _tube(bm, [(-.075, .030), (0, .037), (.075, .030)], A.WD, 10))
    _put(bm, _T(0, 0, -.70), lambda: _tube(bm, [(-.03, .035), (0, .065), (.03, .060)], A.WD, 12))
    for z in (-.08, .06, .20): _hoop(bm, .020, .034, z, z + .05, A.CL, 10)
    # 나선 날: 반 바퀴마다 넓어지는 판을 잇는다
    n, turns, z0, z1 = 44, 2.8, .20, .80
    for d in (0, math.pi):
        ring = []
        for i in range(n + 1):
            u = i / n; a = d + math.tau * turns * u; r = .045 + .085 * min(u * 5, 1.0) * (1 - .25 * max(u - .8, 0) * 5); z = z0 + (z1 - z0) * u
            ring.append([bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, zz)) for rr, zz in ((.018, z - .012), (r, z - .004), (r, z + .010), (.018, z + .016))])
        for p, q in zip(ring, ring[1:]):
            for i in range(4): bm.faces.new((p[i], q[i], q[(i + 1) % 4], p[(i + 1) % 4])).material_index = RU if i == 1 else A.IR
        bm.faces.new(ring[0]).material_index = A.IR; bm.faces.new(ring[-1][::-1]).material_index = A.IR
    for q in (-1, 1): _beam(bm, (q * .02, 0, .76), (q * .055, 0, .90), .030, .018, A.IR)
    _put(bm, _T(0, 0, .78), lambda: _tube(bm, [(0, .028), (.10, .018), (.20, .003)], A.IR, 6))
    for k in range(8): _ice(bm, (.06 * math.cos(2.4 * k), .06 * math.sin(2.4 * k), .25 + .06 * k), 137 * k, 68, .07 + .03 * (k % 3), .024)
    return _iced('nm_h_auger', bm)


def nm_t_drownlamp(s):
    """던지는 언 등: 얼음 덩이 속에 등이 통째로 들었다."""
    bm = bmesh.new(); rng = random.Random(s)
    _drowned(bm, (0, 0, .22), 1.7, 0, s)
    for k in range(11): _ice(bm, (rng.uniform(-.06, .06), rng.uniform(-.06, .06), rng.uniform(-.10, .06)), 33 * k, rng.uniform(40, 130), rng.uniform(.18, .32), rng.uniform(.06, .10), .3)
    return _iced('nm_t_drownlamp', bm)


def nm_t_icehook(s):
    """세 갈래 갈고리 추: 언 등을 낚던 것. 뒤로 줄 한 도막이 끌린다."""
    bm = bmesh.new()
    _tube(bm, [(-.16, .02), (-.12, .055), (.10, .062), (.16, .03), (.20, .02)], RU, 10)
    for a in (0, 120, 240):
        P = [(0, -.03, -.14), (0, -.05, -.32), (0, -.15, -.42), (0, -.26, -.36), (0, -.28, -.22)]
        _put(bm, _rot('Z', a), lambda: [_beam(bm, p, q, .040 - .006 * i, .034 - .005 * i, A.IR) for i, (p, q) in enumerate(zip(P, P[1:]))])
    _hoop(bm, .030, .052, .19, .215, A.IR, 10); _ice(bm, (.03, 0, .02), 0, 74, .13, .04); _ice(bm, (-.03, .02, -.04), 120, 110, .11, .035)
    return _iced('nm_t_icehook', bm)


MAKERS = [nm_lampcatch, nm_c_frosthood, nm_h_auger, nm_t_drownlamp, nm_t_icehook]
