"""우두머리급의 다섯째 기술에 쓰는 것 셋(nm_t_*, g1.3.814·832) — named_kit.makers()가 더한다.

소금 기둥(소금에 전 이마가 발을 굴러 세우고 들이받아 깬다. 원점은 땅) · 등가시(잿빛 갈기가 털어 꽂는다. 원점은 한가운데) · 이어 붙인 톱날(베르카가 굴려 보낸다. 눕힌 채).
좌표는 named_gear.py · named_kit.py 첫머리."""
from __future__ import annotations

import math
import random

import bmesh

from named_gear import _put
from named_kit import A, RU, V, _beam, _hoop, _rot, _scrap, _T


def _salt(bm, rng, foot, tip, w):
    """소금 결정 하나: 반듯하게 쪼개지는 돌이라 토막마다 어긋나고, 위로 갈수록 가늘어지며, 모서리에 작은 토막이 붙는다."""
    foot, tip = V(*foot), V(*tip); axis = tip - foot; n = max(3, round(axis.length / .42))
    cuts = [0.0] + sorted((k + rng.uniform(-.28, .28)) / n for k in range(1, n)) + [1.0]
    for k in range(n):
        thin = w * (1.0 - .52 * cuts[k]) * rng.uniform(.93, 1.04); slip = V(rng.uniform(-.09, .09) * thin, rng.uniform(-.09, .09) * thin, 0)
        a, b = foot + axis * max(cuts[k] - .12, 0) + slip, foot + axis * cuts[k + 1] + slip + V(rng.uniform(-.05, .05), rng.uniform(-.05, .05), 0) * w
        _beam(bm, a, b, thin, thin * rng.uniform(.72, 1.0), A.RS)
        for _ in range(rng.randint(0, 1)):          # 옆에 붙어 자란 토막
            side = rng.choice((-1, 1)); at = a.lerp(b, rng.uniform(.1, .7)); size = thin * rng.uniform(.30, .55)
            off = V(side * thin * .5, rng.uniform(-.35, .35) * thin, 0) if rng.random() < .5 else V(rng.uniform(-.35, .35) * thin, side * thin * .45, 0)
            _beam(bm, at + off, at + off + axis.normalized() * size * rng.uniform(.8, 1.6), size, size * .9, A.RS)


def nm_t_saltpost(s):
    """땅에서 밀려 올라온 소금 결정: 어긋나게 쪼개진 기둥 여럿이 한 뿌리에서 벌어지고, 밑동에 흙덩이가 딸려 나왔다(g1.3.944에 다시 깎음)."""
    bm = bmesh.new(); rng = random.Random(s)
    _salt(bm, rng, (0, 0, -.3), (.12, .06, 2.15), .54)
    _salt(bm, rng, (.16, -.10, -.3), (.42, -.22, 1.55), .36)
    for k in range(8):
        a = math.tau * k / 8 + rng.uniform(-.25, .25); h = rng.uniform(.45, 1.25); r = rng.uniform(.18, .34); out = rng.uniform(.18, .55)
        _salt(bm, rng, (math.cos(a) * r, math.sin(a) * r, -.25), (math.cos(a) * (r + h * out), math.sin(a) * (r + h * out), h), rng.uniform(.16, .31))
    for k in range(13):
        a = math.tau * k / 13 + rng.uniform(-.2, .2); r = rng.uniform(.36, .72)
        A.K2._rock(bm, rng, V(math.cos(a) * r, math.sin(a) * r, .01), V(rng.uniform(.08, .24), rng.uniform(.08, .20), rng.uniform(.06, .17)), A.RS)
    return A.C._finish('nm_t_saltpost', bm, A.MATS, 0.7)      # 다듬기(_carve)를 거치면 면이 여섯 곱이 된다. 쪼개진 면은 반듯한 것이 맞다


def nm_t_spine(s):
    """짐승 등에 돋았던 뼈가시: 활처럼 휘어 끝이 뾰족하고, 뿌리에 털가죽이 뜯겨 붙어 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    path = [(-.52 + .16 * i, 0, .16 * math.sin(i / 7 * math.pi)) for i in range(8)]
    for i in range(7):
        w = .092 * (1 - i / 7.4); _beam(bm, path[i], path[i + 1], w, w * .8, A.WA)
    for k in range(6):
        a = math.tau * k / 6; _beam(bm, (-.50, math.cos(a) * .04, math.sin(a) * .04), (-.66 + rng.uniform(-.06, .04), math.cos(a) * .10, math.sin(a) * .10), .05, .012, A.CL)
    return _scrap('nm_t_spine', bm)


def nm_t_saw(s):
    """고철로 이어 붙인 둥근 톱날(눕힌 채, 축 = z): 덧댄 쇠판 세 조각, 이 스물이 저마다 길이가 다르고 둘은 부러졌다."""
    bm = bmesh.new(); rng = random.Random(s)
    _hoop(bm, .13, .44, -.018, .018, A.IR, 30); _hoop(bm, .07, .17, -.05, .05, RU, 16)
    for k in range(20):
        if k in (4, 13): continue
        a = math.tau * k / 20; b = a + .17; r = rng.uniform(.56, .63)
        _beam(bm, (math.cos(a) * .41, math.sin(a) * .41, 0), (math.cos(b) * r, math.sin(b) * r, 0), .085, .028, A.IR)
    for k in range(3):
        a = math.tau * k / 3 + .3
        _beam(bm, (math.cos(a) * .2, math.sin(a) * .2, .024), (math.cos(a + .5) * .4, math.sin(a + .5) * .4, .024), .15, .02, A.AL)
    return _scrap('nm_t_saw', bm)


MAKERS = [nm_t_saltpost, nm_t_spine, nm_t_saw]
