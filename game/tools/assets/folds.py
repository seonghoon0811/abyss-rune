"""마을 사람 옷 주름(12-24, 「치마와 머릿수건이 뻣뻣한 통 같다」). villager_heads.py가 몸 glb를 옮겨 쓸 때 부른다.

주름은 그림이 아니라 살로 판다: 치마·외투 자락은 허리에서 잡혀 아래로 갈수록 깊어지는 세로 골, 소매와 바지는 팔꿈치·손목·무릎·발목에
몰리는 고리 주름, 어깨 천은 목에서 퍼지는 골, 머릿수건은 뒤통수 매듭 쪽으로 당겨지는 주름. 골은 꼭짓점 색으로 조금 어둡게 한다.
자락과 소매 끝은 안으로 접어 두께를 주고, 천 무늬 자리도 다시 편다(전에는 소매 무늬가 물결처럼 늘어났다).
"""
from __future__ import annotations

import numpy as np

import mh_skin_tex as S
import tailor as T

smooth, unit = T.smooth, T.unit
AXIS_Z = -0.04


def join(ms: list) -> dict:
    o = T.join(ms)
    if any("c" in m for m in ms):
        o["c"] = np.concatenate([m.get("c", np.ones((len(m["p"]), 3))) for m in ms])
    return o


def split(m: dict) -> list:
    if "c" not in m:
        return T.parts(m)
    k = m["w"].shape[1]
    out = []
    for q in T.parts(m | {"w": np.concatenate([m["w"], m["c"]], 1)}):
        out.append(q | {"w": q["w"][:, :k], "c": q["w"][:, k:]})
    return out


def noise(p, f, seed):
    return S.fbm(p * f, seed, 3) - 0.5


def crest(x):
    """둥근 등과 좁은 골(천은 사인 물결처럼 고르게 접히지 않는다)."""
    return 1 - np.abs(np.sin(x)) ** 0.8


def rings(s, ang, at, reach, step, seed):
    """팔다리 고리 주름: at 둘레 reach 안에서만, 비스듬히 어긋나게."""
    lean = 1.1 * np.sin(ang + seed) + 0.5 * np.sin(2 * ang + 2.1 * seed)
    return crest(np.pi * (s - at) / step + lean) * np.exp(-((s - at) / reach) ** 2)


def limb(p, a, b):
    """팔다리 축 위의 거리(m)와 둘레 각."""
    d = unit(b - a)
    s = (p - a) @ d
    x = unit(np.cross(d, [0, 0, 1.0]))
    y = np.cross(d, x)
    q = p - a - s[:, None] * d
    return s, np.arctan2(q @ y, q @ x)


def drape(m: dict, bones: dict, names: list, mt: str, under: bool) -> dict:
    out = []
    for q in split(m):
        out.append(one(q, bones, names, mt, under) if len(q["t"]) > 300 else dress_uv(q, bones, names))
    return join(out)


def one(q: dict, B: dict, names: list, mt: str, under: bool) -> dict:
    lo, hi = T.box(q)
    k = q["w"].shape[1]
    c0 = q.get("c", np.ones((len(q["p"]), 3)))
    m = T.weld(q | {"w": np.concatenate([q["w"], c0], 1)})
    leg = hi[1] < 0.8 and hi[0] - lo[0] < 0.2
    top = hi[0] > 0.5
    head = hi[1] > 1.72
    skirt = hi[1] < 1.2 and not leg
    if len(m["t"]) < 3200 and not leg and not (under and top and lo[1] < 0.5):
        m = T.halve(m)
        nb = T.around(m)                     # 새로 난 점까지 둥글게
        for _ in range(2):
            avg = np.array([m["p"][i].mean(0) for i in nb])
            edge = np.zeros(len(m["p"]), bool)
            edge[np.unique(T.rim(m["t"]))] = True
            m["p"] = np.where(edge[:, None], m["p"], m["p"] * 0.6 + avg * 0.4)
        m["n"] = T.normals(m)
    p, n = m["p"], m["n"]
    a = np.arctan2(p[:, 0], p[:, 2] - AXIS_Z)
    h = np.zeros(len(p))
    ring_p = np.stack([np.cos(a), np.sin(a), p[:, 1] * 0.8], 1)
    if skirt:
        y0 = hi[1]
        t = np.clip((y0 - p[:, 1]) / max(y0 - lo[1], 0.3), 0, 1)
        wob = 2.6 * noise(ring_p, 1.3, 301)
        big = crest(4.5 * a + wob + 0.7) * (0.55 + 0.9 * (noise(ring_p, 1.1, 303) + 0.5))
        mid = crest(8.5 * a + 1.7 * wob + 1.9 * t)
        small = crest(17 * a + 1.3 * wob) * smooth(0.32, 0.03, t)
        long = min(1.0, (y0 - lo[1]) / 0.75)
        h = (0.004 + 0.021 * t ** 0.8) * big * long + (0.003 + 0.007 * t) * mid + 0.0045 * small
        h *= smooth(-0.01, 0.05, y0 - p[:, 1])
    elif head:
        # 뒤통수 아래 매듭으로 당겨지는 주름 + 목에 겹친 천
        knot = np.array([0.0, 1.60, -0.10])
        d = p - knot
        th = np.arctan2(d[:, 0], d[:, 1] + 0.35 * d[:, 2])
        far = np.linalg.norm(d, axis=1)
        h = 0.0075 * crest(5.5 * th + 2.0 * noise(p, 9.0, 311)) * smooth(0.02, 0.07, far) * smooth(0.30, 0.17, far)
        nk = smooth(1.60, 1.565, p[:, 1])
        h = h * (1 - nk) + nk * 0.010 * crest(np.pi * (p[:, 1] - 1.5) / 0.024 + 1.3 * np.sin(a * 1.5 + 0.6))
        back = smooth(0.05, -0.08, p[:, 2])
        h += 0.012 * smooth(1.68, 1.79, p[:, 1]) + back * (0.026 * smooth(1.60, 1.68, p[:, 1]) + 0.008 * smooth(1.52, 1.6, p[:, 1]))      # 머리카락을 감싼 부피
        m["p"][:, 1] -= 0.010 * back * smooth(1.64, 1.72, p[:, 1])
        p = m["p"]
    elif top or leg:
        for s, sx in (("l", 1), ("r", -1)):
            if top:
                A, E, W = B[f"upperarm_{s}"], B[f"lowerarm_{s}"], B[f"hand_{s}"]
                on = m["w"][:, [names.index(b) for b in (f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}")]].sum(1)
                L1, L2 = np.linalg.norm(E - A), np.linalg.norm(W - E)
                s1, g1 = limb(p, A, E)
                s2, g2 = limb(p, E, W)
                f = 0.0085 * rings(s1, g1, L1, 0.085, 0.036, 1.0 + sx) * (s1 < L1) + 0.0085 * rings(s2, g2, 0.0, 0.085, 0.036, 1.0 + sx) * (s1 >= L1)
                f += 0.0085 * rings(s2, g2, L2 - 0.075, 0.055, 0.028, 2.4 + sx) * (s1 >= L1)
                f += 0.0055 * rings(s1, g1, 0.07, 0.07, 0.045, 3.1 + sx)
                h += f * smooth(0.55, 0.95, on)
            if hi[1] > 0.7:
                H, K, A2 = B[f"thigh_{s}"], B[f"calf_{s}"], B[f"foot_{s}"]
                on = smooth(0.03, 0.05, p[:, 0] * sx) * smooth(0.92, 0.8, p[:, 1]) * smooth(0.32, 0.25, np.abs(p[:, 0]))
                s1, g1 = limb(p, H, A2)
                L = np.linalg.norm(K - H)
                f = 0.0075 * rings(s1, g1, L, 0.09, 0.045, 0.7 + sx) + 0.007 * rings(s1, g1, L * 2 - 0.12, 0.09, 0.036, 2.2 + sx) + 0.004 * rings(s1, g1, 0.12, 0.08, 0.05, 4.0 + sx)
                h += f * on
        if top:
            body = smooth(0.24, 0.17, np.abs(p[:, 0])) * smooth(0.96, 1.0, p[:, 1])
            bl = crest(8 * a + 2.2 * noise(ring_p, 1.6, 321)) * smooth(1.24, 1.06, p[:, 1])                 # 허리띠 위로 몰린 품
            pit = np.array([0.155, 1.36])
            dx, dy = np.abs(p[:, 0]) - pit[0], p[:, 1] - pit[1]
            pull = crest(np.arctan2(dy, -dx) * 4.6 + 0.8) * np.exp(-((np.hypot(dx, dy) - 0.05) / 0.07) ** 2)    # 겨드랑이에서 가슴으로 당긴 주름
            h += (0.010 * bl + 0.007 * pull) * body * (0.08 if under else 1.0)
            h += 0.006 * noise(p * [1, 0.5, 1], 13.0, 331) * (0.08 if under else 1.0)
    else:      # 어깨 천·목도리·외투 깃
        t = np.clip((hi[1] - p[:, 1]) / max(hi[1] - lo[1], 0.1), 0, 1)
        wob = 2.4 * noise(ring_p, 1.4, 341)
        h = (0.003 + 0.013 * t) * crest(6.5 * a + wob) + (0.002 + 0.004 * t) * crest(13 * a + 1.6 * wob)
        h += smooth(0.30, 0.10, t) * 0.007 * crest(np.pi * p[:, 1] / 0.030 + 1.2 * np.sin(a + 0.8))      # 목에 겹친 단
    ids = np.unique(T.rim(m["t"]))
    if top:
        h[ids] *= 0.4
    m["p"] = p + n * h[:, None]
    m["n"] = T.normals(m)
    # 골을 어둡게: 둘레보다 낮은 데
    nb = T.around(m)
    loc = np.array([h[i].mean() for i in nb])
    loc = np.array([loc[i].mean() for i in nb])
    valley = np.clip((loc - h) / 0.0045, -0.6, 1)
    shade = 1 - 0.34 * np.clip(valley, 0, 1) + 0.10 * np.clip(-valley, 0, 1)
    if not (head or (not top and not skirt and not leg)):      # 어깨 천·두건은 이미 접힌 단이 있다
        m, shade = hem(m, shade)
    c = np.clip(m["w"][:, k:] * shade[:, None], 0, 1)
    m["w"] = m["w"][:, :k]
    m["c"] = c
    return dress_uv(m, B, names)


def tail(like: dict, names: list) -> dict:
    """머릿수건 뒷자락: 뒤통수에서 등으로 늘어지는 두 겹 끝."""
    u, v = np.meshgrid(np.linspace(-1, 1, 21), np.linspace(0, 1, 15))
    wide = 0.078 * (1 - 0.35 * v)
    x = u * wide
    y = 1.655 - 0.285 * v * (1 - 0.16 * np.abs(u) - 0.10 * u)
    fold = 0.010 * crest(u * 5.2 + 1.5 * np.sin(v * 2.2) + 0.4) * (0.35 + 0.65 * v)
    z = np.interp(v, [0, 0.18, 0.4, 0.62, 1.0], [-0.118, -0.128, -0.132, -0.158, -0.190]) + 0.045 * u ** 2 * (1 - 0.6 * v) - fold
    p = np.stack([x, y, z], -1).reshape(-1, 3)
    i = np.arange(p.shape[0]).reshape(u.shape)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    t = np.concatenate([q[:, [0, 2, 1]], q[:, [0, 3, 2]]])
    m = dict(p=p, uv=np.stack([x / 0.5, -y / 0.5], -1).reshape(-1, 2), t=t)
    m["n"] = T.normals(m)
    if m["n"][:, 2].mean() > 0:
        m["t"] = t[:, ::-1]
        m["n"] = -m["n"]
    w = np.zeros((len(p), len(names)))
    hd, nk = smooth(1.55, 1.62, p[:, 1]), smooth(1.44, 1.52, p[:, 1])
    w[:, names.index("Head")] = hd
    w[:, names.index("neck_01")] = (1 - hd) * nk
    w[:, names.index("spine_03")] = (1 - hd) * (1 - nk)
    m["w"] = w
    k = (0.72 + 0.28 * fold / 0.010).reshape(-1)
    m, k = hem(m, k)
    m["c"] = np.repeat(np.clip(k, 0, 1)[:, None], 3, 1)
    return m


def hem(m: dict, shade: np.ndarray, thick=0.007, deep=0.022):
    """열린 끝을 안으로 접는다: 바깥 끝 → 두께 → 안쪽 단."""
    e = T.rim(m["t"])
    ids = np.unique(e)
    pos = np.full(len(m["p"]), -1)
    pos[ids] = np.arange(len(ids))
    side = np.zeros((len(ids), 3))
    for a, b in e:
        s = np.cross(m["p"][b] - m["p"][a], m["n"][a])
        side[pos[a]] += s
        side[pos[b]] += s
    side = unit(side)
    P, N, W = m["p"][ids], m["n"][ids], m["w"][ids]
    a, b, k, base = pos[e[:, 0]], pos[e[:, 1]], len(ids), len(m["p"])
    rows = [(P, unit(N + side)), (P - N * thick, unit(side - N * 0.4)), (P - N * thick - side * deep, -N)]
    t = []
    for r in (0, 1):
        o0, o1 = base + r * k, base + (r + 1) * k
        t += [np.stack([b + o0, a + o0, a + o1], 1), np.stack([b + o0, a + o1, b + o1], 1)]
    o = dict(m)
    o["p"] = np.concatenate([m["p"]] + [r[0] for r in rows])
    o["n"] = np.concatenate([m["n"]] + [r[1] for r in rows])
    o["uv"] = np.concatenate([m["uv"]] + [m["uv"][ids]] * 3)
    o["w"] = np.concatenate([m["w"]] + [W] * 3)
    o["t"] = np.concatenate([m["t"]] + t)
    return o, np.concatenate([shade, shade[ids], shade[ids] * 0.75, np.full(k, 0.45)])


def dress_uv(m: dict, B: dict, names: list) -> dict:
    """천 무늬 자리(1 = 약 0.5m): 팔다리는 축을 감고, 몸통과 자락은 허리를 감고, 어깨 위는 위에서 눌러 편다."""
    p, t = m["p"], m["t"]
    uv = np.zeros((len(t), 3, 2))
    cen = p[t].mean(1)
    fn = unit(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]))

    def turn(ang, r):
        g = ang[t]
        ref = g[:, :1]
        g = ref + (g - ref + np.pi) % (2 * np.pi) - np.pi
        return g * r / 0.5
    a = np.arctan2(p[:, 0], p[:, 2] - AXIS_Z)
    r = 0.21 if T.box(m)[1][1] < 1.2 else 0.15 if T.box(m)[1][1] < 1.72 else 0.10
    uv[..., 0] = turn(a, r)
    uv[..., 1] = 1 - p[t][..., 1] / 0.5
    flat = np.abs(fn[:, 1]) > 0.78
    uv[flat] = p[t[flat]][..., [0, 2]] / 0.5
    done = np.zeros(len(t), bool)
    for s, sx in (("l", 1), ("r", -1)):
        ai = [names.index(b) for b in (f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}")]
        on = m["w"][:, ai].sum(1)[t].mean(1) > 0.5
        low = (m["w"][:, ai[1:]].sum(1)[t].mean(1) > 0.5) & on
        L = np.linalg.norm(B[f"lowerarm_{s}"] - B[f"upperarm_{s}"])
        for sel, x, y, off in ((on & ~low, "upperarm", "lowerarm", 0.0), (low, "lowerarm", "hand", L)):
            d, g = limb(p, B[f"{x}_{s}"], B[f"{y}_{s}"])
            q = np.stack([turn(g, 0.058), (d[t] + off) / 0.5], -1)
            uv[sel] = q[sel]
        done |= on
        leg = (cen[:, 1] < 0.8) & (cen[:, 0] * sx > 0) & (T.box(m)[1][0] < 0.24) & ~done
        if T.box(m)[1][1] < 0.8 or T.box(m)[1][0] > 0.5 or (T.box(m)[1][1] < 1.05 and T.box(m)[0][1] < 0.3 and T.box(m)[1][0] < 0.23):
            leg = (cen[:, 1] < 0.8) & (cen[:, 0] * sx > 0) & ~done
            d, g = limb(p, B[f"thigh_{s}"], B[f"foot_{s}"])
            q = np.stack([turn(g, 0.075), d[t] / 0.5], -1)
            uv[leg] = q[leg]
    key = np.concatenate([t.reshape(-1, 1), np.round(uv.reshape(-1, 2) * 2048).astype(np.int64)], 1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    v = t.reshape(-1)[first]
    o = {k: m[k][v] for k in ("p", "n", "w", "c") if k in m}
    o["uv"] = uv.reshape(-1, 2)[first]
    o["t"] = inv.reshape(-1, 3)
    return o
