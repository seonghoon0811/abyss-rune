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
    """깨진 암염 한 대: 모난 덩이가 서로 물려 솟고, 위로 갈수록 가늘어지다 비스듬히 부러진다. 네모 토막을 쌓으면 들판에서 골판지 상자로 보인다(g1.3.948)."""
    foot, tip = V(*foot), V(*tip); axis = tip - foot; n = max(2, round(axis.length / (w * 1.05))); up = axis.normalized()
    side = up.cross(V(0, 1, 0)).normalized(); front = up.cross(side); turn = rng.uniform(0, math.tau)
    for k in range(n):
        mid = foot + axis * ((k + .5) / n); r = w * .56 * (1.0 - .66 * (k / n) ** 1.3); high = axis.length / n * .92
        mid = mid + (side * rng.uniform(-.12, .12) + front * rng.uniform(-.12, .12)) * w
        dots = []
        for level, wide in ((-1.0, .82), (-.35, 1.08), (.4, .95), (1.0, .5 if k < n - 1 else .22)):
            for c in range(6):      # 모가 덩이마다 조금씩 돌아가 면이 나란하지 않다
                a = turn + k * .5 + math.tau * (c + rng.uniform(-.3, .3)) / 6; d = r * wide * rng.uniform(.74, 1.16)
                dots.append(bm.verts.new(mid + side * math.cos(a) * d + front * math.sin(a) * d + up * (level * high * rng.uniform(.72, 1.0))))
        done = bmesh.ops.convex_hull(bm, input=dots)
        for f in done['geom']:
            if isinstance(f, bmesh.types.BMFace): f.material_index = A.RS; f.smooth = False
        bmesh.ops.delete(bm, geom=[v for v in dots if v.is_valid and not v.link_faces], context='VERTS')


def nm_t_saltpost(s):
    """땅에서 밀려 올라온 소금 바위: 한쪽으로 기운 큰 대 하나와 그 어깨에 기댄 대 둘, 둘레로 벌어진 이빨과 부스러기."""
    bm = bmesh.new(); rng = random.Random(s)
    _salt(bm, rng, (0, 0, -.35), (.30, .10, 2.15), .66)
    _salt(bm, rng, (.20, -.16, -.3), (.74, -.34, 1.35), .46)
    _salt(bm, rng, (-.22, .06, -.3), (-.50, .20, 1.02), .44)
    for k in range(9):
        a = math.tau * k / 9 + rng.uniform(-.3, .3); h = rng.uniform(.28, .78); r = rng.uniform(.26, .44); out = rng.uniform(.35, .85)
        _salt(bm, rng, (math.cos(a) * r, math.sin(a) * r, -.2), (math.cos(a) * (r + h * out), math.sin(a) * (r + h * out), h), rng.uniform(.18, .32))
    for k in range(18):
        a = math.tau * k / 18 + rng.uniform(-.2, .2); r = rng.uniform(.5, .98); w = rng.uniform(.07, .19)
        _salt(bm, rng, (math.cos(a) * r, math.sin(a) * r, -.04), (math.cos(a) * r + rng.uniform(-.06, .06), math.sin(a) * r, w * .9), w * 1.3)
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
