"""외성 보루 옥탑의 물건(g1.3.231) — abbey_kit.makers()가 더한다. 기획서 18 · 6.3 「교대 없는 문지기 드랄」.

bw_cover_a·b·c = 문짝을 앞세워 달려올 때 등지는 낮은 담(온전 · 금 감 · 무너짐). 길이 3.2 × 두께 0.9 × 높이 1.6m, 긴 축 = x.
bw_relay = 교대 자리: 다음 보초가 서던 둥근 디딤돌(여섯 갈래 자리 표시). 빛은 화면(ArenaView)이 켠다.
검은 돌을 합금 늑골로 묶은 고대 양식 — 성가퀴·총안 모양은 쓰지 않는다."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

import abbey_kit as A

UP = Vector((0, 0, 1))
def V(*a): return Vector(a)
def _T(*p): return Matrix.Translation(p)
def _rot(ax, d): return Matrix.Rotation(math.radians(d), 4, ax)


def _course(bm, rng, x0, x1, z, h, y, hole=None):
    """돌 한 켜. hole(x, z) → 0이면 빠진 돌, 1이면 그대로, 사이면 깨져 낮아진 돌."""
    x = x0
    while x < x1 - .05:
        w = min(rng.uniform(.42, .78), x1 - x)
        if x1 - x - w < .25: w = x1 - x
        k = 1.0 if hole is None else hole(x + w / 2, z)
        if k > .15:
            b = set(bm.verts); A._box(bm, (0, 0, h * k / 2), (w - .025, y + rng.uniform(-.05, .03), h * k - .015), A.ST if rng.random() < .8 else A.RS, 0, .035)
            tilt = 0 if hole is None else (1 - k) * rng.uniform(-16, 16)
            A._xf(bm, b, _T(x + w / 2, rng.uniform(-.02, .02), z) @ _rot('Z', rng.uniform(-1, 1) + tilt * .5) @ _rot('Y', tilt))
        x += w


def _rib(bm, x, h, lean=0.0):
    b = set(bm.verts)
    for s in (-1, 1): A._box(bm, (0, s * .5, h / 2), (.17, .1, h), A.AL, 0, .02)
    A._box(bm, (0, 0, h + .05), (.2, 1.1, .1), A.AL, 0, .025); A._box(bm, (0, 0, .06), (.3, 1.2, .12), A.BK, 0, .02)
    A._xf(bm, b, _T(x, 0, 0) @ _rot('Y', lean))


def bw_cover_a(s):
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(4): _course(bm, rng, -1.6 + .05 * (k == 3), 1.6 - .05 * (k == 3), .36 * k, .36, .84 - .05 * k)
    A._box(bm, (0, 0, 1.51), (3.16, .8, .14), A.BK, 0, .03)
    for x in (-1.42, 0, 1.42): _rib(bm, x, 1.6)
    for sg in (-1, 1): A.T._strip(bm, V(-1.25, sg * .36, 1.584), V(1.25, sg * .36, 1.584), UP, .025, A.CI)
    return A._done('bw_cover_a', bm)


def _debris(bm, rng, n, rx, ry, big=.34):
    for k in range(n):
        a = rng.uniform(0, math.tau); r = math.sqrt(rng.random()); sz = rng.uniform(.12, big)
        A.K2._rock(bm, rng, V(math.cos(a) * rx * r, math.sin(a) * ry * r, sz * .3), V(sz, sz * rng.uniform(.6, .9), sz * rng.uniform(.5, .8)), A.RS if k % 3 else A.ST)


def bw_cover_b(s):
    """한 번 받은 담: 가운데가 움푹 패고 윗돌이 밀려났다."""
    bm = bmesh.new(); rng = random.Random(s); hole = lambda x, z: 1.0 - max(0.0, 1.0 - abs(x + .1) / (.35 + z * .75)) * min(1.0, z * 1.25)
    for k in range(4): _course(bm, rng, -1.6, 1.6, .36 * k, .36, .84 - .05 * k, hole)
    for x, w, r in ((-1.18, .8, 4), (1.2, .74, -5)): b = set(bm.verts); A._box(bm, (0, 0, 0), (w, .8, .14), A.BK, 0, .03); A._xf(bm, b, _T(x, .03, 1.51) @ _rot('Y', r))
    _rib(bm, -1.42, 1.6, -3); _rib(bm, 1.42, 1.6, 4)
    b = set(bm.verts); A._box(bm, (0, 0, 0), (.2, 1.1, .1), A.AL, 0, .02); A._xf(bm, b, _T(.1, .75, .2) @ _rot('Z', 35) @ _rot('Y', 24))
    _debris(bm, rng, 12, 1.2, 1.15)
    return A._done('bw_cover_b', bm)


def bw_cover_c(s):
    """무너진 담: 밑켜만 남고 돌이 흩어졌다(밟고 지나간다)."""
    bm = bmesh.new(); rng = random.Random(s)
    _course(bm, rng, -1.6, 1.6, 0, .24, .84, lambda x, z: min(1.0, abs(x) / 1.0) * rng.uniform(.5, 1.0))
    for x, y, a, t in ((-1.3, .55, 70, 82), (1.35, -.5, -40, 80), (.2, .8, 15, 86)):
        b = set(bm.verts); A._box(bm, (0, 0, .7), (.17, .1, 1.4), A.AL, 0, .02); A._xf(bm, b, _T(x, y, .1) @ _rot('Z', a) @ _rot('Y', t))
    _debris(bm, rng, 26, 1.9, 1.4, .42)
    return A._done('bw_cover_c', bm)


def bw_relay(s):
    bm = bmesh.new()
    A._tube(bm, [(-.1, 1.45), (.05, 1.45), (.07, 1.4)], A.BK, 30); A._hoop(bm, 1.18, 1.3, .05, .1, A.AL, 24); A._hoop(bm, .5, .56, .05, .095, A.AL, 16)
    for k in range(6):
        a = math.tau * k / 6; d = V(math.cos(a), math.sin(a), 0); A.T._strip(bm, d * .62 + UP * .075, d * 1.12 + UP * .075, UP, .07, A.CI)
    for x in (-.17, .17):                                                                      # 닳은 발자리 둘
        b = set(bm.verts); A._tube(bm, [(.06, .13), (.078, .11)], A.DK, 12); A._xf(bm, b, _T(x, 0, 0) @ Matrix.Diagonal((.75, 1.5, 1, 1)))
    return A._done('bw_relay', bm)


MAKERS = [bw_cover_a, bw_cover_b, bw_cover_c, bw_relay]
def makers() -> dict: return {f.__name__: (lambda f=f, i=i: f(1200 + i)) for i, f in enumerate(MAKERS)}
