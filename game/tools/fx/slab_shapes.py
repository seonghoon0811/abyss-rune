#!/usr/bin/env python3
"""새 무기 이펙트가 쓰는 큰 물건(방패·성벽·성문·도끼날)을 룬과 같은 솜씨로 짓는다: 검은 고대 돌 + 깊이 판 굵은 홈과 가는 새김 + 뜯긴 모서리.

거리장으로 덩어리를 세우고 홈을 실제로 파낸 뒤 삼각형으로 바꾼다.
  pip install numpy scipy scikit-image fast-simplification
  python3 tools/fx/slab_shapes.py /tmp/sl && godot --headless --path . -s res://tools/fx/rune_mesh_pack.gd -- /tmp/sl </dev/null
꼭짓점 칸은 rune_mesh_pack.py와 같다. 앞 = +z, 위 = +y. 성벽·성문은 발이 y 0, 방패·도끼날은 가운데가 0. 크기는 아래 표의 m 그대로.
"""
import os, sys
import numpy as np
from scipy.ndimage import zoom
from skimage.measure import marching_cubes
import fast_simplification

STEP = 0.022


class Grid:
    def __init__(s, lo, hi, seed, STEP=STEP):
        s.step = STEP
        s.lo = np.array(lo, float); n = np.ceil((np.array(hi) - s.lo) / STEP).astype(int) + 1
        s.x, s.y, s.z = np.meshgrid(*[s.lo[i] + np.arange(n[i]) * STEP for i in range(3)], indexing="ij", sparse=False)
        s.x, s.y, s.z = (a.astype("f4") for a in (s.x, s.y, s.z))
        r = np.random.default_rng(seed)
        def ns(m):   # m = 결의 크기(미터)
            c = np.maximum((n * STEP / m).astype(int) + 3, 4)
            return zoom(r.random(c).astype("f4"), n / c, order=1, grid_mode=True, mode="nearest")[:n[0], :n[1], :n[2]] * 2 - 1
        s.big, s.mid, s.fine = ns(.42), ns(.16), ns(.07)


def ln(*v): return np.sqrt(sum(a * a for a in v))


def line(x, y, pts, w0, w1=None):
    w1 = w0 if w1 is None else w1
    p = np.asarray(pts, "f4"); out = np.full(x.shape, 9.0, "f4")
    seg = ln(*(p[1:] - p[:-1]).T); acc = np.concatenate([[0], np.cumsum(seg)]) / seg.sum()
    for i in range(len(p) - 1):
        a, d = p[i], p[i + 1] - p[i]
        t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d), 0, 1)
        out = np.minimum(out, ln(x - a[0] - t * d[0], y - a[1] - t * d[1]) - (w0 + (w1 - w0) * (acc[i] + t * (acc[i + 1] - acc[i]))))
    return out


def poly(x, y, pts):
    """볼록 다각형(시계 반대 방향)까지의 거리."""
    p = np.asarray(pts, "f4"); out = np.full(x.shape, -9.0, "f4")
    for a, b in zip(p, np.roll(p, -1, 0)):
        d = (b - a) / np.linalg.norm(b - a)
        out = np.maximum(out, (x - a[0]) * d[1] - (y - a[1]) * d[0])
    return out


def arc(cx, cy, r0, r1, a0, a1, n=20):
    t = np.linspace(0, 1, n); a = np.deg2rad(a0 + (a1 - a0) * t); r = r0 + (r1 - r0) * t
    return np.stack([cx + r * np.cos(a), cy + r * np.sin(a)], 1)


def bend(pts, n=26):
    """몇 점을 지나는 휜 길(글자처럼 꺾이지 않게)."""
    p = np.asarray(pts, float); t = np.linspace(0, len(p) - 1, n); out = []
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    for u in t:
        i = min(int(u), len(p) - 2); f = u - i; a, b, c, d = q[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def carve(g, d, big=(), fine=(), depth=.075, rough=1.0):
    d = d + (g.big * .035 + g.mid * .022 + g.fine * .008) * rough
    light = np.zeros_like(d); step = np.full_like(d, .67)
    for f, dp, k in [(b, depth, 1.0) for b in big] + [(b, depth * .5, .7) for b in fine]:
        f = f + g.mid * .008
        keep = np.clip(1 + d / dp, 0, 1) ** .6
        hole = np.maximum(f + (1 - keep) * min(.035, depth * .4), -(d + dp))
        m = k * np.clip(-f / min(.02, depth * .3) + .3, 0, 1)
        step = np.where(m > light, 1.0 if k < 1 else .67, step); light = np.maximum(light, m)
        d = np.maximum(d, -hole)
    return d, light, step


def chip(g, d, edge, k=.09):
    """모서리를 뜯어낸다: 겉 테두리 가까이(edge가 0에 가까운 곳)만 큰 결로 깎음."""
    return np.maximum(d, edge + k * np.clip(g.big * 1.2 + g.mid * .7, -.3, 1))


def shield():      # 1.5 × 2.1 × 0.3: 세 쐐기돌이 맞물린 방패(버팀의 룬과 한집안), 가운데가 앞으로 나온다
    g = Grid((-.95, -1.25, -.35), (.95, 1.1, .4), 3); x, y = g.x, g.y
    out = []
    bulge = .2 - .22 * (x ** 2) - .06 * y ** 2
    mid = poly(x, y, [(0, -1.12), (.3, -.5), (.3, .8), (0, .98), (-.3, .8), (-.3, -.5)])
    d = chip(g, np.maximum(mid * .9, np.abs(g.z - bulge * .5 - .05) - .11), mid)
    out.append((d, [line(x, y, bend([(.13, .84), (.2, .5), (.17, .1), (-.02, -.3), (.03, -.9)]), .05, .014), line(x, y, bend([(-.2, .62), (-.19, .3), (-.13, -.02)]), .036, .02)],
                [line(x, y, bend([(-.16, -.3), (-.1, -.55), (-.02, -.75)]), .014), line(x, y, bend([(.02, .72), (.06, .45), (.03, .33)]), .014)], (0, 0, .25)))
    for s in (-1, 1):
        q = poly(x * s, y, [(.33, -.62), (.6, -.12), (.76, .5), (.62, .84), (.33, .74)])
        d = chip(g, np.maximum(q * .9, np.abs(g.z - bulge * .5) - .1), q)
        out.append((d, [line(x * s, y, bend([(.44, -.42), (.58, -.02), (.62, .4), (.5 + .06 * s, .7)]), .02, .045)], [line(x * s, y, bend([(.42, -.12), (.48, .15), (.47, .45)]), .013)], (s * .6, 0, 0)))
    return g, out, [ln(x, y - .1, (g.z - .1) * 1.2) - .14]


def wall():        # 1.6 × 1.0(높이로 늘려 씀 — 세로 3배) 성벽 한 장
    g = Grid((-.95, -.12, -.42), (.95, 3.35, .42), 9); x, y = g.x, g.y
    q = poly(x, y, [(-.8, -.1), (.8, -.1), (.76, 2.75), (.2, 3.2), (-.45, 2.95), (-.76, 2.5)])
    th = .3 - .035 * y
    d = np.maximum(q * .95, np.abs(g.z) - th)
    crack = np.abs(y - 1.75 - .35 * x + g.big * .1) - .014          # 가운데를 가른 큰 금 하나
    d = chip(g, np.maximum(d, -np.maximum(crack, -g.z - .1)), q, .16)
    big = [line(x, y, bend([(-.42, .2), (-.5, .85), (-.1, 1.5), (.36, 2.05), (.22, 2.8)]), .085, .035), line(x, y, bend([(.5, .35), (.34, .8), (.42, 1.35)]), .05, .025)]
    fine = [line(x, y, bend([(-.2, .35), (-.26, .8), (.06, 1.28)]), .018), line(x, y, bend([(-.25, 1.7), (.06, 2.05), (.0, 2.6)]), .018)]
    return g, [(d, big, fine, (0, .3, 0))], []


def gate():        # 5 × 3.1: 두 기둥 사이 돌문 두 짝, 가운데에 핵 하나를 문 빗장
    g = Grid((-2.75, -.1, -.5), (2.75, 3.6, .5), 5); x, y = g.x, g.y; out = []
    for s in (-1, 1):
        q = poly(x * s, y, [(.05, -.05), (1.92, -.05), (1.92, 2.5), (1.1, 2.85), (.05, 2.98)])
        d = chip(g, np.maximum(q, np.abs(g.z) - .17), q, .08)
        big = [line(x * s, y, arc(.05, 1.5, .5, .78, -70 - 20 * s, 74 + 14 * s), .075, .03), line(x * s, y, bend([(.35, .3), (1.05, .45), (1.5, 1.1), (1.45, 1.9), (1.15, 2.4)]), .03, .07)]
        fine = [line(x * s, y, bend([(.75, .22), (1.35, .45), (1.72, 1.05), (1.72, 1.8)]), .018), line(x * s, y, arc(.05, 1.5, .95, .98, -30, 50), .018)]
        out.append((d, big, fine, (s * .5, 0, .1)))
        w = .3 - .03 * y
        q = np.maximum(np.maximum(np.abs(x * s - 2.25) - w, np.abs(g.z) - w * 1.25), np.maximum(-y - .08, y - 3.35 - .25 * (x * s - 2.25)))
        out.append((chip(g, q, np.maximum(np.abs(x * s - 2.25) - w, np.abs(g.z) - w * 1.25), .1), [line(x * s, y, bend([(2.3, .3), (2.18, 1.0), (2.34, 1.8), (2.22, 2.8)]), .055, .025)], [], (s * .8, 0, 0)))
    return g, out, [ln(x, y - 1.5, g.z * .9) - .27]


def axe():         # 도끼날 하나(자루 없이): 날은 +x, 높이 2, 너비 1.4. 거신의 도끼에 두 장을 등 맞대 쓴다
    g = Grid((-.3, -1.25, -.25), (1.35, 1.25, .25), 7); x, y = g.x, g.y
    outer = np.maximum(ln(x + .12, y) - 1.2, .0 - x - .15)
    up = ln(x - .62, y - 1.22) - .74; dn = ln(x - .55, y + 1.3) - .72
    q = np.maximum(np.maximum(outer, -up), -dn)
    th = .15 * np.clip((1.12 - ln(x + .12, y)) / .9, 0, 1) ** .7 + .012
    d = chip(g, np.maximum(q, np.abs(g.z) - th), outer, .07)
    big = [line(x, y, bend([(.0, -.05), (.3, .02), (.56, .3), (.6, .66)]), .055, .022), line(x, y, bend([(.02, .02), (.32, -.12), (.52, -.42), (.52, -.78)]), .05, .02)]
    fine = [line(x, y, arc(-.12, 0, .8, .82, -20, 18), .016), line(x, y, bend([(.25, .28), (.4, .5), (.4, .74)]), .014)]
    return g, [(d, big, fine, (.4, 0, 0), .05)], [ln(x + .05, y, g.z) - .16]


def lance():       # 길이 1(+x로 찌름) 돌창: 비틀린 굵은 홈 셋, 끝이 뾰족하고 뒤는 부러졌다. 옆으로는 늘려 쓴다
    g = Grid((-.06, -.17, -.17), (1.06, .17, .17), 11, .007); r = ln(g.y, g.z); a = np.arctan2(g.z, g.y) + g.x * 3.2
    rad = np.where(g.x < .62, .07 + .075 * np.clip(g.x / .62, 0, 1) ** 1.6, .145 * np.clip((1.03 - g.x) / .41, 0, 1) ** .8)
    face = 1 + .07 * np.abs(np.sin(a * 2.5))
    d = np.maximum((r * face - rad) * .8, .015 + .05 * g.big - g.x)
    gr = (np.abs((a / (2 * np.pi / 3)) % 1 - .5) * (2 * np.pi / 3) * np.maximum(r, .02) - .02)
    return g, [(d, [np.maximum(gr, .06 - g.x)], [], (0, 0, 0), .035, .22)], []


TRIS = {"lance": 2600, "shield": 5200, "wall": 3000, "gate": 6500, "axe": 3600}


def build(name, out):
    g, parts, cores = globals()[name]()
    at = lambda f, v: f[tuple(np.clip(((v - g.lo) / g.step).round().astype(int), 0, np.array(f.shape) - 1).T)]
    items = [(*carve(g, p[0], p[1], p[2], *p[4:]), p[3], 0.0) for p in parts] + [(c + g.mid * .03, None, None, (0, 0, 0), 1.0) for c in cores]
    area = [(np.abs(i[0]) < g.step).sum() for i in items]
    V, N, C, U, F, off = [], [], [], [], [], 0
    for (d, lit, st, push, core), a in zip(items, area):
        v, f, _, _ = marching_cubes(np.pad(d, 1, constant_values=1.0), 0.0)
        v, f = fast_simplification.simplify(v.astype("f4"), f.astype("i4"), target_count=min(max(160, int(TRIS[name] * a / sum(area))), len(f)), agg=6)
        v = (v - 1) * g.step + g.lo
        cr = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); n = np.zeros_like(v)
        for k in range(3): np.add.at(n, f[:, k], cr)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        if (at(d, v + n * g.step * 2) < at(d, v - n * g.step * 2)).mean() > .5: n, f = -n, f[:, ::-1]
        c = np.stack([at(lit, v) if lit is not None else np.ones(len(v)), at(st, v) if st is not None else np.full(len(v), .33), np.full(len(v), core), np.zeros(len(v))], 1)
        V.append(v); N.append(n); C.append(c); F.append(f + off); off += len(v); U.append(np.tile(np.asarray(push, float), (len(v), 1)))
    V, N, C, U, F = map(np.concatenate, (V, N, C, U, F))
    with open(f"{out}/{name}.bin", "wb") as h:
        np.array([len(V), F.size], "<i4").tofile(h)
        for a in (V, N, C, U): a.astype("<f4").tofile(h)
        F[:, ::-1].astype("<i4").tofile(h)
    print(name, len(V), len(F), V.min(0).round(2), V.max(0).round(2), "lit %.2f" % (C[:, 0] > .5).mean(), flush=True)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for n in sys.argv[2:] or TRIS: build(n, sys.argv[1])
