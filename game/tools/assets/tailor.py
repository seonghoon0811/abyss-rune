"""마을 사람 옷 다시 재단(12-24): 조끼·앞치마·어깨 천·목도리·허리띠·가죽끈의 가장자리를 곡선으로.

  python3 game/tools/assets/tailor.py [이름 …]      # fix_hands.py 다음에. 이미 한 몸은 건너뜀

왜: mh_human.py는 옷을 「몸의 면을 통째로 골라」 만들어서 가장자리가 면 크기(2~4cm)만 한 톱니로 남았다. 외투 몸은 손 아래에
외투 천 조각이 떠 있었고, 눈·입 안쪽에도 머릿수건 천이 붙어 있었다.
무엇을: 셔츠를 바탕으로 부드러운 식(field > 0인 쪽을 남김)의 0 자리에서 면을 잘라 새 옷을 뜨고, 이미 입은 옷 위로 띄운 뒤,
가장자리를 안으로 접어 두께를 준다. 무게(뼈)도 바탕에서 이어받으므로 팔을 움직여도 셔츠가 뚫고 나오지 않는다.
치맛자락·소맷부리처럼 그대로 쓰는 옷은 가장자리 선만 고르게 편다.
"""
from __future__ import annotations

import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fix_hands as F  # noqa: E402

MARK = "tailor_1224"
CLOTH, LEATHER, COAT, HAIR = "npc_cloth_mh", "camp_leather", "camp_coat", "hero_hair"
SKIN, PLAIN, WRAP = "hero_skin", "camp_plain", "camp_wrap"      # 새 재질: 물들이지 않은 속옷·바지(꼭짓점 색으로 가름) / 머릿수건·숄(사람마다 다른 색)
NECK_Z = -0.035      # 목 가운데(앞뒤 자리)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# ------------------------------------------------------------------ 살 다루기: {p 자리, n 법선, uv, w 무게(점 × 뼈), t 삼각형}

def read(g, prim, bones: int) -> dict:
    a = {k: np.array(g.accessor(i)) for k, i in prim["attributes"].items()}
    w = np.zeros((len(a["POSITION"]), bones))
    for k in range(4):
        np.add.at(w, (np.arange(len(w)), a["JOINTS_0"][:, k].astype(int)), a["WEIGHTS_0"][:, k])
    return dict(p=a["POSITION"].astype(float), n=a["NORMAL"].astype(float), uv=a["TEXCOORD_0"].astype(float), w=w,
                t=np.array(g.accessor(prim["indices"])).reshape(-1, 3).astype(np.int64))


def take(m: dict, tri: np.ndarray) -> dict:
    used, inv = np.unique(tri, return_inverse=True)
    return {k: m[k][used] for k in ("p", "n", "uv", "w")} | {"t": inv.reshape(-1, 3)}


def join(ms: list) -> dict:
    at = np.cumsum([0] + [len(m["p"]) for m in ms])
    return {k: np.concatenate([m[k] for m in ms]) for k in ("p", "n", "uv", "w")} | {"t": np.concatenate([m["t"] + o for m, o in zip(ms, at)])}


def ident(m: dict) -> np.ndarray:
    """같은 자리의 점(질감 이음매로 갈라진 점)을 하나로 본 번호."""
    return np.unique(np.round(m["p"] * 20000).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)


def weld(m: dict) -> dict:
    i = ident(m)
    n = i.max() + 1
    c = np.bincount(i, minlength=n)[:, None]
    mean = lambda a: np.stack([np.bincount(i, a[:, k], n) for k in range(a.shape[1])], 1) / c
    t = i[m["t"]]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    o = dict(p=mean(m["p"]), n=None, uv=mean(m["uv"]), w=mean(m["w"]), t=t)
    o["n"] = normals(o)
    return o


def normals(m: dict) -> np.ndarray:
    a, b, c = (m["p"][m["t"][:, k]] for k in range(3))
    f = np.cross(b - a, c - a)
    out = np.zeros_like(m["p"])
    for k in range(3):
        np.add.at(out, m["t"][:, k], f)
    return unit(out)


def parts(m: dict) -> list:
    i = ident(m)
    lab = np.arange(i.max() + 1)
    t = i[m["t"]]
    while True:
        lo = lab[t].min(1)
        new = lab.copy()
        for k in range(3):
            np.minimum.at(new, t[:, k], lo)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    of = lab[t[:, 0]]
    return [take(m, m["t"][of == v]) for v in np.unique(of)]


def rim(t: np.ndarray) -> np.ndarray:
    """열린 변(한 면에만 붙은 변), 면이 도는 차례 그대로."""
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    key = np.sort(e, 1)
    _, inv, cnt = np.unique(key, axis=0, return_inverse=True, return_counts=True)
    return e[cnt[inv.reshape(-1)] == 1]


def halve(m: dict) -> dict:
    """삼각형 하나를 넷으로(가는 끈처럼 바탕 면보다 좁은 것을 뜰 때)."""
    t = m["t"]
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    u, inv = np.unique(e, axis=0, return_inverse=True)
    a, b, c = np.split(inv.reshape(-1) + len(m["p"]), 3)
    o = {k: np.concatenate([m[k], (m[k][u[:, 0]] + m[k][u[:, 1]]) / 2]) for k in ("p", "n", "uv", "w")}
    o["n"] = unit(o["n"])
    o["t"] = np.concatenate([np.stack(x, 1) for x in ((t[:, 0], a, c), (a, t[:, 1], b), (c, b, t[:, 2]), (a, b, c))])
    return o


def cut(m: dict, field) -> dict:
    """field(자리, 법선) > 0인 쪽만 남기고 0 자리에서 면을 자른다."""
    val = field(m["p"], m["n"])
    p, n, uv, w, tri, made = [list(m[k]) for k in ("p", "n", "uv", "w")] + [[], {}]

    def mid(a: int, b: int) -> int:
        key = (min(a, b), max(a, b))
        if key not in made:
            lo, hi = (a, b) if val[a] > 0 else (b, a)      # lo는 남는 쪽
            s0, s1 = 0.0, 1.0
            for _ in range(9):
                s = (s0 + s1) / 2
                q = m["p"][lo] * (1 - s) + m["p"][hi] * s
                k = unit(m["n"][lo] * (1 - s) + m["n"][hi] * s)
                if field(q[None], k[None])[0] > 0:
                    s0 = s
                else:
                    s1 = s
            s = np.clip(s0, 0.02, 0.98)
            made[key] = len(p)
            p.append(m["p"][lo] * (1 - s) + m["p"][hi] * s)
            n.append(unit(m["n"][lo] * (1 - s) + m["n"][hi] * s))
            uv.append(m["uv"][lo] * (1 - s) + m["uv"][hi] * s)
            w.append(m["w"][lo] * (1 - s) + m["w"][hi] * s)
        return made[key]

    for f in m["t"]:
        on = [val[i] > 0 for i in f]
        if all(on):
            tri.append(tuple(f))
        elif any(on):
            poly = []
            for k in range(3):
                a, b = f[k], f[(k + 1) % 3]
                if on[k]:
                    poly.append(a)
                if on[k] != on[(k + 1) % 3]:
                    poly.append(mid(a, b))
            tri += [(poly[0], poly[k], poly[k + 1]) for k in range(1, len(poly) - 1)]
    o = dict(p=np.array(p), n=np.array(n), uv=np.array(uv), w=np.array(w), t=np.array(tri, dtype=np.int64).reshape(-1, 3))
    return take(o, o["t"])


def around(m: dict) -> list:
    nb = [set() for _ in m["p"]]
    for a, b, c in m["t"]:
        nb[a] |= {b, c}
        nb[b] |= {a, c}
        nb[c] |= {a, b}
    return [np.array(sorted(s)) for s in nb]


def relax(m: dict, times: int) -> dict:
    """접힌 주름·귀를 편 바탕. 접힌 데서 그대로 뜨면 옷 선이 거기서 꺾인다."""
    nb = around(m)
    o = dict(m)
    edge = np.zeros(len(m["p"]), bool)
    edge[np.unique(rim(m["t"]))] = True
    p = m["p"].copy()
    for _ in range(times):
        p = np.where(edge[:, None], p, np.array([(p[i] + p[k].mean(0)) / 2 if len(k) else p[i] for i, k in enumerate(nb)]))
    o["p"] = p
    o["n"] = normals(o)
    return o


def reach(p: np.ndarray, n: np.ndarray, over: dict, far: float = 0.09) -> np.ndarray:
    """바탕 점에서 바깥으로 쏘아 이미 입은 옷의 가장 바깥 겹까지 거리(없으면 0)."""
    a, b, c = (over["p"][over["t"][:, k]] for k in range(3))
    e1, e2 = b - a, c - a
    out = np.zeros(len(p))
    for i in range(len(p)):
        h = np.cross(n[i], e2)
        d = (e1 * h).sum(1)
        ok = np.abs(d) > 1e-12
        f = np.where(ok, 1 / np.where(ok, d, 1), 0)
        s = p[i] - a
        u = f * (s * h).sum(1)
        q = np.cross(s, e1)
        v = f * (q @ n[i])
        r = f * (e2 * q).sum(1)
        hit = ok & (u >= -0.02) & (v >= -0.02) & (u + v <= 1.02) & (r > 0) & (r < far)
        if hit.any():
            out[i] = r[hit].max()
    return out


def sew(base: dict, field, over, gap: float, puff=None, even: int = 6, thick: float = 0.007, fine: int = 0) -> dict:
    """바탕에서 field 모양으로 떠서 over(이미 입은 옷) 위로 gap만큼 띄우고 가장자리를 접어 넣는다."""
    m = cut(base, field)
    for _ in range(fine):
        m = halve(m)
    nb = around(m)
    lift = reach(m["p"], m["n"], over) + gap
    if puff is not None:
        lift = lift + puff(m["p"])
    top = lift.copy()
    for _ in range(even):      # 겹의 끝을 넘을 때 턱이 지지 않게 이웃과 고르되, 밑의 옷보다 낮아지지는 않게
        lift = np.maximum(top, np.array([(lift[i] + lift[k].mean()) / 2 if len(k) else lift[i] for i, k in enumerate(nb)]))
    out = {k: m[k].copy() for k in m}
    out["p"] = m["p"] + m["n"] * lift[:, None]
    for _ in range(2):
        edge = np.unique(rim(out["t"]))
        inner = np.setdiff1d(np.arange(len(out["p"])), edge)
        q = out["p"].copy()
        for i in inner:
            q[i] = out["p"][i] * 0.6 + out["p"][nb[i]].mean(0) * 0.4
        d = ((q - m["p"]) * m["n"]).sum(1)
        out["p"] = q + m["n"] * np.maximum(0, top - d)[:, None]
    out["n"] = normals(out)
    e = rim(out["t"])
    ids = np.unique(e)      # 접어 넣은 단: 바깥 끝 → 옷감 두께만큼 안쪽
    pos = np.full(len(out["p"]), -1)
    pos[ids] = np.arange(len(ids))
    k, h = len(ids), len(out["p"])
    side = np.zeros((k, 3))
    for a, b in e:
        s = np.cross(out["p"][b] - out["p"][a], out["n"][a])
        side[pos[a]] += s
        side[pos[b]] += s
    side = unit(side)
    strip = dict(p=np.concatenate([out["p"][ids], out["p"][ids] - out["n"][ids] * thick - side * 0.002]), n=np.concatenate([side, side]),
                 uv=np.concatenate([out["uv"][ids]] * 2), w=np.concatenate([out["w"][ids]] * 2),
                 t=np.concatenate([np.stack([pos[e[:, 1]], pos[e[:, 0]], pos[e[:, 0]] + k], 1), np.stack([pos[e[:, 1]], pos[e[:, 0]] + k, pos[e[:, 1]] + k], 1)]))
    assert h
    return wrap(join([out, strip]))


def wrap(m: dict) -> dict:
    """천 질감 자리: 몸통 둘레 펼침(1 = 약 0.5m). 뒤 가운데 이음매를 건너는 면은 점을 따로 둔다."""
    a = np.arctan2(m["p"][:, 0], m["p"][:, 2] - NECK_Z) / (2 * np.pi)
    m["uv"] = np.stack([a * 2, 1 - m["p"][:, 1] * 2], 1)
    u = m["uv"][:, 0][m["t"]]
    far = u.max(1) - u.min(1) > 1
    tri = m["t"].copy()
    move = {}
    for f in np.where(far)[0]:
        for k in range(3):
            i = tri[f, k]
            if m["uv"][i, 0] < 0:
                move.setdefault(i, len(m["p"]) + len(move))
                tri[f, k] = move[i]
    if move:
        old = np.array(list(move))
        m = {k: np.concatenate([m[k], m[k][old]]) for k in ("p", "n", "uv", "w")}
        m["uv"][-len(old):, 0] += 2
    m["t"] = tri
    return m


def even_edge(m: dict, times: int, hold=None) -> dict:
    """그대로 쓰는 옷의 가장자리 선만 고르게(이웃 가장자리 점의 가운데로 조금씩, 안쪽 살은 두 겹까지 따라온다)."""
    i = ident(m)
    n = i.max() + 1
    p = np.zeros((n, 3))
    p[i] = m["p"]
    w = np.zeros((n, m["w"].shape[1]))
    w[i] = m["w"]
    t = i[m["t"]]
    nb = [[] for _ in range(n)]
    for a, b in rim(t):
        nb[a].append(b)
        nb[b].append(a)
    edge = np.array([k for k in range(n) if len(nb[k]) == 2 and (hold is None or not hold(p[k]))], int)
    if not len(edge):
        return m
    pair = np.array([nb[k] for k in edge])
    q, v = p.copy(), w.copy()
    for s in range(times):
        f = 0.5 if s % 2 == 0 else -0.47 if s > 5 else 0.0      # 줄어들지 않게 되밀기
        q[edge] += (q[pair].mean(1) - q[edge]) * f
        if f > 0:
            v[edge] += (v[pair].mean(1) - v[edge]) * f
    m = dict(m)
    m["p"], m["w"] = q[i], v[i]
    return m


# ------------------------------------------------------------------ 옷 본

def arm_side(p, x0: float, x1: float):
    """진동 둘레: 어깨 높이에서는 |x| < x0, 겨드랑이 아래로는 x1까지 넓어진다."""
    return x0 + (x1 - x0) * smooth(1.42, 1.27, p[:, 1]) - np.abs(p[:, 0])


def vest(p, n):
    front = smooth(-0.02, 0.05, p[:, 2])
    x = np.abs(p[:, 0])
    v = x - 0.105 * smooth(1.24, 1.5, p[:, 1])
    neck = np.hypot(p[:, 0], (p[:, 2] - NECK_Z) * 0.95) - 0.088 + 0.8 * np.maximum(0, 1.5 - p[:, 1])
    hem = p[:, 1] - 1.035 + 0.02 * smooth(0.09, 0.0, x) * front
    return np.min([hem, arm_side(p, 0.158, 0.26), np.where(front > 0, v + (1 - front) * 0.2, 1), np.where(front > 0.99, 1, neck)], 0)


def bib(p, n):
    x = np.abs(p[:, 0])
    y = p[:, 1]
    front = p[:, 2] - 0.0
    panel = np.min([0.105 + 0.045 * smooth(1.34, 1.08, y) - x, 1.375 - y, y - 0.985, front], 0)
    at = np.where(p[:, 2] > -0.03, 0.082, 0.082 - 0.55 * np.maximum(0, 1.47 - y))      # 어깨끈: 뒤에서는 가운데로 모여 엇갈린다
    strap = np.minimum(0.017 - np.abs(x - np.abs(at)), y - np.where(p[:, 2] > 0, 1.33, 1.05))
    return np.maximum(panel, strap)


def shawl(drop: float):
    def f(p, n):
        a = np.arctan2(p[:, 0], p[:, 2] - NECK_Z)
        r = np.hypot(p[:, 0], p[:, 2] - NECK_Z) + 1.05 * np.maximum(0, 1.5 - p[:, 1])
        return np.minimum(drop + 0.006 * np.sin(3 * a + 0.7) - r, 1.565 - p[:, 1])
    return f


def cape(long: float, arm: float):
    """어깨 천: 앞뒤는 둥글게 내려오고 팔 위쪽만 덮는다. 겨드랑이·팔 밑은 비운다(거기까지 두르면 팔을 내릴 때 접혀 찢어져 보였다)."""
    def f(p, n):
        x = np.abs(p[:, 0])
        a = np.arctan2(p[:, 0], p[:, 2] - NECK_Z)
        edge = p[:, 1] - (1.5 - long * (1 - 0.35 * smooth(0.06, 0.18, x))) + 0.007 * np.sin(5 * a)
        reach_ = arm + 0.012 * np.cos(4 * np.arctan2(p[:, 1] - 1.42, p[:, 2] + 0.06)) - x
        under = (p[:, 1] - (1.415 - 0.10 * smooth(0.21, 0.12, x)))      # 바깥으로 갈수록 팔 굵기의 가운데 위만
        return np.min([edge, reach_, np.where(x > 0.12, under + 0.4 * smooth(0.17, 0.12, x), 1), 1.565 - p[:, 1]], 0)
    return f


def strap(sign: float):
    a, b = np.array([0.125 * sign, 1.47]), np.array([-0.15 * sign, 1.07])
    d = unit((b - a)[None])[0]

    def f(p, n):
        q = p[:, :2] - a
        return np.min([0.019 - np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]), p[:, 1] - 1.07, 0.21 - np.abs(p[:, 0])], 0)
    return f


def hairline(p, n):
    """머리카락 앞선: 이마 → 관자놀이 → 구레나룻 → 귀 뒤 → 목덜미(앞뒤 자리 z마다의 높이)."""
    x, z = np.abs(p[:, 0]), p[:, 2]
    line = np.interp(z, [-0.14, -0.055, -0.035, -0.012, 0.012, 0.026, 0.05, 0.075, 0.1], [1.60, 1.605, 1.64, 1.70, 1.682, 1.682, 1.722, 1.752, 1.76])
    return p[:, 1] - line - 0.0025 * np.cos(x * 150) * smooth(0.05, 0.08, z)


def hood_face(p, n):
    """머릿수건·두건: 얼굴은 세운 달걀꼴로 비우고 목 아래까지."""
    r = np.sqrt((p[:, 0] / 0.071) ** 2 + ((p[:, 1] - 1.655) / 0.087) ** 2)
    return np.minimum(np.where(p[:, 2] > -0.02, (r - 1) * 0.08, 0.05), p[:, 1] - 1.515)


# ------------------------------------------------------------------ 허리띠(고리를 새로 뜬다)

def heal(m: dict, where, times: int, weights: int = 0) -> dict:
    """옷의 한 부분만 고르게(겨드랑이: 가까운 뼈를 번갈아 따라 팔을 들면 갈기갈기 찢어졌다)."""
    i = ident(m)
    o = weld(m)
    nb = around(o)
    f = where(o["p"])[:, None]
    p, w = o["p"], o["w"]
    mean = lambda a: np.array([a[k].mean(0) if len(k) else a[j] for j, k in enumerate(nb)])
    for _ in range(times):
        p = p + (mean(p) - p) * 0.5 * f
    for _ in range(weights):
        w = w + (mean(w) - w) * 0.5 * f
    m = dict(m)
    m["p"], m["w"] = p[i], w[i]
    m["n"] = normals(dict(p=p, t=o["t"]))[i]
    return m


def armpit(p):
    x = np.abs(p[:, 0])
    return smooth(0.10, 0.15, x) * smooth(0.36, 0.28, x) * smooth(1.18, 1.26, p[:, 1]) * smooth(1.47, 1.42, p[:, 1])


def boot(m: dict, names: list) -> dict:
    """발가락이 하나하나 드러나던 신발: 발가락을 떼고 둥근 가죽 코와 밑창을 씌운다."""
    p = m["p"]
    sole, tip = p[:, 1].min(), p[p[:, 1] < 0.08][:, 2].max() + 0.006
    ball = p[(np.abs(p[:, 2] - 0.03) < 0.02) & (p[:, 1] < 0.09)]
    cx, wide = (ball[:, 0].min() + ball[:, 0].max()) / 2, (ball[:, 0].max() - ball[:, 0].min()) / 2 + 0.003
    tall = ball[:, 1].max() - sole + 0.004
    side = "l" if cx > 0 else "r"
    c = p[m["t"]].mean(1)
    rest = take(m, m["t"][~((c[:, 2] > 0.035) & (c[:, 1] < 0.1))])
    z = np.concatenate([np.linspace(-0.005, 0.07, 5), tip - (tip - 0.07) * (1 - np.sin(np.linspace(0, np.pi / 2, 7)[1:]))])
    a = np.arange(16) / 16 * 2 * np.pi
    q = np.clip((z - 0.03) / (tip - 0.03), 0, 1)[:, None]
    k = np.sqrt(np.maximum(1 - q ** 2.6, 0))
    pw = lambda v, e: np.sign(v) * np.abs(v) ** e
    mid = sole + tall * 0.4
    y = mid + np.where(np.sin(a) > 0, tall * 0.6 * (1 - 0.38 * q) * np.maximum(k, 0.02), tall * 0.4 * np.maximum(k, 0.02) ** 0.3) * pw(np.sin(a), 0.75)
    v = np.stack([cx + (wide * k) * pw(np.cos(a), 0.8), y, np.repeat(z[:, None], 16, 1)], -1).reshape(-1, 3)
    t = np.array([f for j in range(len(z) - 1) for i in range(16) for f in ((j * 16 + i, j * 16 + (i + 1) % 16, j * 16 + 16 + (i + 1) % 16), (j * 16 + i, j * 16 + 16 + (i + 1) % 16, j * 16 + 16 + i))])
    w = np.zeros((len(v), m["w"].shape[1]))
    f = smooth(0.035, 0.075, v[:, 2])
    w[:, names.index("ball_" + side)] = f
    w[:, names.index("foot_" + side)] = 1 - f
    cap = dict(p=v, n=None, uv=v[:, [0, 2]] * 2, w=w, t=t)
    cap["n"] = normals(cap)
    return join([rest, cap])


def belt(all_: dict, base: dict, y0: float, tall: float, gap: float = 0.006) -> dict:
    n = 56
    mid = np.array([0.0, 0.0, -0.02])
    ang = np.arange(n) / n * 2 * np.pi
    rows = [-0.5, -0.5, -0.5, -0.44, 0.44, 0.5, 0.5, 0.5]      # 모서리 줄은 두 번(각이 서야 가죽 띠로 보인다)
    inward = [0.02, 0.0, 0.0, -0.002, -0.002, 0.0, 0.0, 0.028]
    t = all_["t"]
    y = all_["p"][:, 1][t]
    near = {k: all_[k] for k in ("p", "n", "uv", "w")} | {"t": t[(y.max(1) > y0 - tall) & (y.min(1) < y0 + tall)]}
    rad = np.zeros(n)
    for h in np.linspace(-0.5, 0.5, 5):
        at = np.repeat(mid[None], n, 0) + [0, y0 + h * tall, 0]
        rad = np.maximum(rad, reach(at, np.stack([np.sin(ang), 0 * ang, np.cos(ang)], 1), near, 0.35))
    top = rad + gap
    r = top.copy()
    for _ in range(8):
        r = np.maximum(top, (np.roll(r, 1) + np.roll(r, -1) + 2 * r) / 4)
    v = np.concatenate([np.stack([np.sin(ang) * (r - i), y0 + h * tall + 0 * ang, np.cos(ang) * (r - i)], 1) + mid for h, i in zip(rows, inward)])
    tri = []
    for j in range(len(rows) - 1):
        if j in (1, 5):
            continue
        for k in range(n):
            a, b = j * n + k, j * n + (k + 1) % n
            tri += [(a, b, b + n), (a, b + n, a + n)]
    m = dict(p=v, n=np.zeros_like(v), uv=np.zeros((len(v), 2)), w=np.zeros((len(v), base["w"].shape[1])), t=np.array(tri))
    ring = near_weights(base, v[3 * n:4 * n])      # 높이마다 다르게 받으면 띠가 비틀린다 → 가운데 줄 하나로
    for _ in range(60):
        ring = (np.roll(ring, 1, 0) + np.roll(ring, -1, 0) + ring) / 3
    m["w"] = np.tile(ring, (len(rows), 1))
    m["n"] = normals(m)
    return wrap(m)


def cinch(m: dict, under: dict, gap: float) -> None:
    """치마·덧옷의 허리를 윗옷에 붙인다(허리가 떠서 띠가 훌라후프처럼 돌았다)."""
    i = np.where(m["p"][:, 1] > 0.94)[0]
    mid = np.array([0.0, 0.0, -0.02])
    d = (m["p"][i] - mid) * [1, 0, 1]
    r = np.linalg.norm(d, axis=1)
    u = d / r[:, None]
    y = m["p"][i, 1]
    want = reach(mid + np.stack([0 * y, y, 0 * y], 1), u, under, 0.35) + gap
    s = smooth(0.94, 1.01, y)
    m["p"][i] += u * ((np.minimum(r, np.where(want > 0.05, want, r)) - r) * s)[:, None]


def tunic(body: dict, base: dict) -> dict:
    """웃옷 자락(허리띠 밑 ~ 허벅지): 바지 위로 조금씩 벌어지는 고리들. 다리를 벌려도 허벅지가 뚫지 않게 무게를 둘레로 고른다."""
    n = 48
    mid = np.array([0.0, 0.0, -0.025])
    ang = np.arange(n) / n * 2 * np.pi
    u = np.stack([np.sin(ang), 0 * ang, np.cos(ang)], 1)
    rows, ws, r0 = [], [], np.zeros(n)
    for y in (1.10, 1.05, 1.0, 0.95, 0.9, 0.85, 0.80, 0.765):
        r = reach(np.repeat((mid + [0, y, 0])[None], n, 0), u, body, 0.35)
        r = np.maximum(r + 0.008 + 0.03 * smooth(1.02, 0.76, y), r0 * (0.985 if y < 0.95 else 0.9))
        for _ in range(6):
            r = np.maximum(r, (np.roll(r, 1) + np.roll(r, -1)) / 2)
        r0 = r
        fold = 0.005 * np.sin(9 * ang + 0.6 * np.sin(2 * ang)) * smooth(1.0, 0.8, y)
        rows.append(u * (r + fold)[:, None] + mid + [0, y, 0])
        w = near_weights(base, rows[-1], 10)
        for _ in range(int(3 + 9 * smooth(1.0, 0.85, y))):
            w = (np.roll(w, 1, 0) + np.roll(w, -1, 0) + 2 * w) / 4
        ws.append(w)
    rows.append(rows[-1] - u * 0.008 + [0, 0.004, 0])
    ws.append(ws[-1])
    v = np.concatenate(rows)
    t = np.array([f for j in range(len(rows) - 1) for k in range(n) for f in ((j * n + k, (j + 1) * n + k, (j + 1) * n + (k + 1) % n), (j * n + k, (j + 1) * n + (k + 1) % n, j * n + (k + 1) % n))])
    m = dict(p=v, n=None, uv=v[:, :2], w=np.concatenate(ws), t=t)
    m["n"] = normals(m)
    return wrap(m)


def stocking(inv: dict, names: list, side: str) -> dict:
    """긴 치마 속 다리(장화 목 ~ 허벅지 가운데): 앉아서 치마가 걷히면 발만 떠 보였다. 걸을 때 치마를 뚫지 않게 가늘게."""
    at = lambda b: np.linalg.inv(inv[b + side])[:3, 3]
    hip, knee, ankle = at("thigh_"), at("calf_"), at("foot_")
    n = 14
    ang = np.arange(n) / n * 2 * np.pi
    u = np.stack([np.sin(ang), 0 * ang, np.cos(ang)], 1)
    rows, ws = [], []
    ik, it, jf = names.index("calf_" + side), names.index("thigh_" + side), names.index("foot_" + side)
    for k in np.linspace(0.12, 1.5, 15):      # 0 발목 · 1 무릎 · 2 엉덩이
        c = ankle + (knee - ankle) * k if k < 1 else knee + (hip - knee) * (k - 1)
        r = float(np.interp(k, [0.1, 0.4, 0.68, 0.95, 1.1, 1.5], [0.038, 0.044, 0.055, 0.05, 0.054, 0.066]))
        rows.append(c + u * r + [0, 0, -0.012 * np.exp(-((k - 0.68) / 0.2) ** 2)])
        w = np.zeros((n, len(names)))
        t = float(smooth(0.85, 1.15, k))
        w[:, ik], w[:, it] = 1 - t, t
        if k < 0.2:
            w[:, ik], w[:, jf] = 0.6, 0.4
        ws.append(w)
    v = np.concatenate(rows)
    t = np.array([f for j in range(len(rows) - 1) for i in range(n) for f in ((j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n), (j * n + i, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))])
    m = dict(p=v, n=None, uv=v[:, :2] * 2, w=np.concatenate(ws), t=t)
    m["n"] = normals(m)
    return m


def near_weights(base: dict, v: np.ndarray, k: int = 6) -> np.ndarray:
    d = np.linalg.norm(base["p"][None] - v[:, None], axis=2)
    o = np.argsort(d, 1)[:, :k]
    s = 1 / (np.take_along_axis(d, o, 1) + 0.01)
    return (base["w"][o] * (s / s.sum(1, keepdims=True))[..., None]).sum(1)


def buckle(b: dict, y0: float, tall: float, w: np.ndarray) -> dict:
    """앞 가운데 죔쇠: 가죽을 덧댄 네모 고리와 늘어진 띠 끝."""
    z = b["p"][np.abs(b["p"][:, 0]) < 0.03][:, 2].max() + 0.002
    boxes = [((0, tall * 0.44, 0.004), (0.031, 0.006, 0.005)), ((0, -tall * 0.44, 0.004), (0.031, 0.006, 0.005)), ((-0.027, 0, 0.004), (0.006, tall * 0.44, 0.005)),
             ((0.027, 0, 0.004), (0.006, tall * 0.44, 0.005)), ((0.004, 0, 0.006), (0.026, 0.003, 0.003)), ((-0.05, -0.034, 0.001), (0.013, 0.052, 0.003))]
    out = []
    for c, s in boxes:
        f = []
        for ax in range(3):
            for sg in (-1, 1):
                u, v = np.eye(3)[(ax + 1) % 3], np.eye(3)[(ax + 2) % 3]
                q = [np.eye(3)[ax] * sg + u * i + v * j * sg for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                f.append(np.array(q) * s + np.array(c) + [0, y0, z])
        p = np.concatenate(f)
        t = np.concatenate([[[4 * k, 4 * k + 1, 4 * k + 2], [4 * k, 4 * k + 2, 4 * k + 3]] for k in range(6)])
        a, bb, cc = (p[t[::2][:, k]] for k in range(3))
        out.append(dict(p=p, n=np.repeat(unit(np.cross(bb - a, cc - a)), 4, 0), uv=p[:, :2] * 2, w=np.repeat(w[None], len(p), 0), t=t))
    return join(out)


def pouch(b: dict, y0: float, w: np.ndarray, x: float) -> dict:
    """허리춤 주머니: 배가 부른 네모 주머니와 덮개."""
    near = b["p"][np.argsort(np.abs(b["p"][:, 0] - x) + 0.6 * np.maximum(0, 0.03 - b["p"][:, 2]))[:12]]
    at = np.array([x, y0 - 0.062, near[:, 2].max() - 0.004])
    out = []
    for size, off in (((0.043, 0.05, 0.028), (0, 0, 0)), ((0.045, 0.022, 0.03), (0, 0.032, 0.001))):
        a, c = np.meshgrid(np.linspace(-np.pi, np.pi, 17), np.linspace(-np.pi / 2, np.pi / 2, 9))
        pw = lambda v, e: np.sign(v) * np.abs(v) ** e
        q = np.stack([pw(np.cos(c), 0.5) * pw(np.sin(a), 0.6), pw(np.sin(c), 0.6), pw(np.cos(c), 0.5) * pw(np.cos(a), 0.6)], -1).reshape(-1, 3)
        t = np.array([f for j in range(8) for k in range(16) for f in ((j * 17 + k, j * 17 + k + 1, j * 17 + k + 18), (j * 17 + k, j * 17 + k + 18, j * 17 + k + 17))])
        m = dict(p=q * size + at + np.array(off), n=None, uv=np.stack([a.ravel() / np.pi * 0.2, c.ravel() / np.pi * 0.2], 1), w=np.repeat(w[None], len(q), 0), t=t)
        m["n"] = normals(m)
        out.append(m)
    return join(out)


# ------------------------------------------------------------------ 몸마다

def box(m):
    return m["p"].min(0), m["p"].max(0)


def dress(name: str) -> str:
    path = os.path.join(F.DIR, name + ".glb")
    g, names, inv = F._load(name)
    if g.j["asset"].get("extras", {}).get(MARK):
        return f"{name}: 이미 함"
    prims = {g.j["materials"][p["material"]]["name"]: i for i, p in enumerate(g.j["meshes"][0]["primitives"])}
    whole = {k: read(g, g.j["meshes"][0]["primitives"][i], len(names)) for k, i in prims.items()}
    n0 = {k: len(m["t"]) for k, m in whole.items()}
    ps = {k: parts(whole[k]) for k in (CLOTH, LEATHER, COAT, HAIR) if k in whole}
    keep = {k: [] for k in ps}
    hood = "hood" in name
    deep = name == "camp_merchant"
    shirt = next(m for m in ps[CLOTH] if box(m)[1][0] > 0.55)
    ease = lambda m: heal(heal(m, armpit, 8, 14), lambda p: smooth(1.0, 1.1, p[:, 1]), 0, 5)
    base = relax(weld(ease(shirt)), 5)
    skin = read(g, next(p for p in g.j["meshes"][0]["primitives"] if g.j["materials"][p["material"]]["name"] == "hero_skin"), len(names))
    head = weld(skin)
    head = relax(take(head, head["t"][(head["p"][head["t"]][:, :, 1].min(1) > 1.47) & (np.abs(head["p"][head["t"]][:, :, 0]).max(1) < 0.16)]), 9)
    # 헌 것 가려내기
    for k, ms in ps.items():
        for m in ms:
            lo, hi = box(m)
            if len(m["p"]) < 12:
                continue
            if lo[1] > 1.45 and hi[0] - lo[0] < 0.12 and hi[1] - lo[1] < 0.09:
                continue                                  # 눈·입·귀 안쪽에 붙은 천
            if k == COAT and (lo[0] > 0.66 or hi[0] < -0.66):
                continue                                  # 손 아래 떠 있던 외투 조각
            if k == LEATHER and lo[1] > 0.95:
                continue                                  # 조끼·가슴받이·허리띠·가죽끈·주머니 → 새로 뜬다
            if k == CLOTH and m is not shirt and lo[1] > 1.0 and hi[0] < 0.55 and hi[1] < 1.62:
                continue                                  # 목도리·어깨 천 → 새로 뜬다
            if k == HAIR or (k == CLOTH and lo[1] > 1.4 and not deep):
                continue                                  # 머리카락·머릿수건 → 새로 뜬다
            old = m
            m = even_edge(m, 24 if m is shirt or k == LEATHER else 40)
            if old is shirt or (k == COAT and hi[0] > 0.4):
                m = ease(m)
            if k == LEATHER and hi[1] < 0.4:
                m = boot(m, names)
            if k == CLOTH and hi[1] < 1.2 and lo[1] > 0.5:      # 넝마로 뜯은 웃옷 자락 → 고른 단으로 새로 뜬다
                m = tunic(join([shirt]), base)
                if name == "camp_smith":      # 앞치마가 덮는 앞자락은 없앤다(다리를 내밀면 자락이 앞치마를 뚫는다)
                    c = m["p"][m["t"]].mean(1)
                    m = take(m, m["t"][~((c[:, 1] < 1.0) & (np.abs(np.arctan2(c[:, 0], c[:, 2] + 0.025)) < 1.4))])
                keep[k].append(m)
                continue
            elif k == CLOTH and hi[1] < 1.2:
                m = heal(m, lambda p: smooth(1.0, 0.8, p[:, 1]), 2, 4)
            if k == LEATHER and hi[1] < 0.55 and name in ("camp_f", "camp_elder", "camp_merchant"):
                m = take(m, m["t"][m["p"][m["t"]][:, :, 1].mean(1) < 0.2])      # 긴 치마 속 장화 목은 걸을 때 치마를 뚫는다
                if not len(m["t"]):
                    continue
                m = even_edge(m, 24)
            if old is shirt:
                top0 = m
            keep[k].append(m)
    top = next((m for m in keep.get(COAT, []) if box(m)[1][0] > 0.4), top0)
    for ms in keep.values():
        for m in ms:
            if m is not top and 0.95 < box(m)[1][1] < 1.2:
                cinch(m, top, 0.006 if ms is keep[CLOTH] else 0.016)
    if name == "camp_smith":
        for m in keep[LEATHER]:
            if 0.9 < box(m)[1][1] < 1.2 and box(m)[0][1] < 0.7:      # 앞치마: 내민 허벅지가 뚫지 않게 품을 준다
                out_ = unit(m["p"] * [1, 0, 1] + [0, 0, 0.04])
                m["p"] = m["p"] + out_ * (0.034 * smooth(1.02, 0.84, m["p"][:, 1]) * (0.45 + 0.55 * smooth(0.0, 0.7, out_[:, 2])))[:, None]
                m["n"] = normals(m)
        front = smooth(0.0, 0.5, top0["n"][:, 2]) * smooth(1.0, 0.9, top0["p"][:, 1]) * smooth(0.45, 0.6, top0["p"][:, 1])
        top0["p"] = top0["p"] - top0["n"] * (0.014 * front)[:, None]
    if name.endswith("_coat"):      # 긴 외투 속 종아리 뒤를 조금 여위게: 걸을 때 바지가 외투 뒤를 뚫지 않게
        back = smooth(0.2, -0.6, top0["n"][:, 2]) * smooth(0.7, 0.55, top0["p"][:, 1])
        top0["p"] = top0["p"] - top0["n"] * (0.02 * back)[:, None]
    worn = lambda: join([m for ms in keep.values() for m in ms])
    new = lambda k, m: keep[k].append(m)
    if name == "camp_m":
        new(LEATHER, sew(base, vest, worn(), 0.013))
        # 조끼에 덮인 웃옷은 없앤다(팔을 높이 들면 어깨 천이 조끼를 뚫는다). 가장자리 안쪽 2cm는 남긴다
        hid = vest(top0["p"], top0["n"]) > 0.02
        top0.update(take(top0, top0["t"][~hid[top0["t"]].all(1)]))
    if name == "camp_smith":
        new(LEATHER, sew(halve(base), bib, worn(), 0.008, thick=0.005))
    if name in ("camp_m_coat", "camp_f_coat", "camp_m_hood_coat"):
        new(LEATHER, sew(halve(halve(base)), strap(-1.0 if "_f_" in name else 1.0), worn(), 0.006, thick=0.005, even=30))
        new(CLOTH, sew(base, shawl(0.2), worn(), 0.012, lambda p: 0.012 * smooth(1.46, 1.52, p[:, 1])))
    if name == "camp_elder":
        new(CLOTH, sew(base, shawl(0.27), worn(), 0.012, lambda p: 0.016 * smooth(1.42, 1.5, p[:, 1])))
    if hood:
        new(CLOTH, sew(base, cape(0.24, 0.31), worn(), 0.016, lambda p: 0.018 * smooth(1.42, 1.28, p[:, 1]) + 0.012 * smooth(0.2, 0.3, np.abs(p[:, 0]))))
    if deep:
        new(CLOTH, sew(base, cape(0.33, 0.36), worn(), 0.02))
    full = lambda p: 0.012 * smooth(1.70, 1.80, p[:, 1]) + 0.005 * smooth(0.03, -0.06, p[:, 2])
    if HAIR in keep:
        new(HAIR, sew(halve(head), hairline, skin, 0.005, full, thick=0.006))
    elif not deep:
        new(CLOTH, sew(head, hood_face, skin, 0.013, full, thick=0.01))
    y0, tall = (1.045, 0.05) if "_f" in name or name == "camp_elder" else (1.07, 0.05)
    b = belt(worn(), base, y0, tall)
    at = near_weights(base, np.array([[0.0, y0, 0.1]]))[0]
    new(LEATHER, b)
    new(LEATHER, buckle(b, y0, tall, at))
    if name in ("camp_elder", "camp_smith", "camp_merchant"):
        new(LEATHER, pouch(b, y0, at, 0.115))
    # 옷감 가르기: 머리부터 발까지 한 천이면 찰흙 인형처럼 보인다
    plain, wrapped = [], []
    tone = lambda m, c: plain.append(m | {"c": np.repeat(np.array([c], float), len(m["p"]), 0)})
    robe = name in ("camp_elder", "camp_merchant")
    dyed = []
    for m in keep[CLOTH]:
        lo, hi = box(m)
        if m is top0 and not robe:
            low = m["p"][m["t"]][:, :, 1].mean(1) < 0.99
            if low.any():
                tone(take(m, m["t"][low]), PANTS)
            up = take(m, m["t"][~low])
            if name == "camp_m":
                dyed.append(up)
            else:
                tone(up, LINEN)
        elif hi[1] < 1.2 and name in ("camp_m_hood", "camp_smith"):
            tone(m, LINEN)
        elif lo[1] > 1.1 and name in ("camp_f", "camp_f_coat", "camp_elder") and (name != "camp_f_coat" or hi[1] > 1.7):
            wrapped.append(m)
        else:
            dyed.append(m)
    keep[CLOTH] = dyed
    if name in ("camp_f", "camp_elder", "camp_merchant"):
        for side in "lr":
            tone(stocking(inv, names, side), PANTS)
    keep[PLAIN], keep[WRAP] = plain, wrapped
    out = {k: join(ms) | ({"c": np.concatenate([m["c"] for m in ms])} if k == PLAIN else {}) for k, ms in keep.items() if ms}
    # 옷 속의 살: 팔을 들면 겨드랑이로 삐져나왔다 → 목 위와 소매 끝만 남긴다
    c = skin["p"][skin["t"]].mean(1)
    cuff = box(top0)[1][0] - 0.10
    out[SKIN] = take(skin, skin["t"][(c[:, 1] > 1.485) | (np.abs(c[:, 0]) > cuff) | ((c[:, 1] < 0.9) & (name not in ("camp_f", "camp_elder", "camp_merchant")))])
    write(path, prims, out)
    return f"{name}: 삼각형 " + " · ".join(f"{k} {n0.get(k, 0)}→{len(m['t'])}" for k, m in out.items())


LINEN, PANTS = (1.0, 1.0, 1.0), (0.26, 0.215, 0.18)      # 곱하는 색(선형) — 밑색은 character_model.gd tint_outfit


def write(path: str, prims: dict, out: dict) -> None:
    """옷 조각을 모두 새 자료로 바꿔 쓰고(새 재질 둘 더함) 나머지는 그대로 옮긴다."""
    g = F.glb.GltfIn(path)
    j = g.j
    plist = j["meshes"][0]["primitives"]
    drop = {a for k, i in prims.items() if k in out or k == CLOTH for a in [*plist[i]["attributes"].values(), plist[i]["indices"]]}
    blob, views, accs, remap = bytearray(), [], [], {}

    def put(data: bytes, target=None) -> int:
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)} | ({"target": target} if target else {}))
        blob.extend(data)
        return len(views) - 1

    seen = {}
    for i, a in enumerate(j["accessors"]):
        if i in drop:
            continue
        v = a["bufferView"]
        if v not in seen:
            old = j["bufferViews"][v]
            seen[v] = put(bytes(g.view_bytes(v)), old.get("target"))
            if "byteStride" in old:
                views[-1]["byteStride"] = old["byteStride"]
        remap[i] = len(accs)
        accs.append(a | {"bufferView": seen[v]})

    def acc(v: np.ndarray, kind: str, code: int, target: int, box_=False) -> int:
        a = {"bufferView": put(v.tobytes(), target), "componentType": code, "count": len(v), "type": kind}
        if box_:
            a |= {"min": v.min(0).tolist(), "max": v.max(0).tolist()}
        accs.append(a)
        return len(accs) - 1

    mats = j["materials"]
    cloth = next(m for m in mats if m["name"] == CLOTH)
    new = []
    for i, p in enumerate(plist):
        if mats[p["material"]]["name"] not in out and mats[p["material"]]["name"] != CLOTH:
            new.append(p | {"attributes": {k: remap[a] for k, a in p["attributes"].items()}, "indices": remap[p["indices"]]})
    for k, m in out.items():
        if k in prims:
            mi = plist[prims[k]]["material"]
        else:
            mats.append(json.loads(json.dumps(cloth)) | {"name": k})
            mi = len(mats) - 1
        o = np.argsort(-m["w"], 1)[:, :4]
        w = np.take_along_axis(m["w"], o, 1)
        w /= w.sum(1, keepdims=True)
        at = {"POSITION": acc(m["p"].astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": acc(m["n"].astype("<f4"), "VEC3", 5126, 34962),
              "TEXCOORD_0": acc(m["uv"].astype("<f4"), "VEC2", 5126, 34962), "JOINTS_0": acc(o.astype(np.uint8), "VEC4", 5121, 34962),
              "WEIGHTS_0": acc(w.astype("<f4"), "VEC4", 5126, 34962)}
        if "c" in m:
            at["COLOR_0"] = acc(m["c"].astype("<f4"), "VEC3", 5126, 34962)
        new.append({"attributes": at, "indices": acc(m["t"].reshape(-1).astype("<u4"), "SCALAR", 5125, 34963), "material": mi})
    j["meshes"][0]["primitives"] = new
    for sk in j["skins"]:
        sk["inverseBindMatrices"] = remap[sk["inverseBindMatrices"]]
    for an in j.get("animations", []):
        for sm in an["samplers"]:
            sm["input"], sm["output"] = remap[sm["input"]], remap[sm["output"]]
    assert not any("bufferView" in im for im in j.get("images", []))
    while len(blob) % 4:
        blob.append(0)
    j["accessors"], j["bufferViews"], j["buffers"] = accs, views, [{"byteLength": len(blob)}]
    j["asset"].setdefault("extras", {})[MARK] = True
    js = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))


if __name__ == "__main__":
    for body in sys.argv[1:] or F.BODIES:
        print(dress(body), flush=True)
