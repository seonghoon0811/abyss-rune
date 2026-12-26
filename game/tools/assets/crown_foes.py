"""잿빛 왕관(3막 대성당을 지키는 산 사람들)의 몸 셋과 어린 병사 하리 — foes.py의 재단을 그대로 쓴다.

  <python> crown_foes.py <npz 폴더> <game/assets/characters> all | crown_shield crown_spear crown_bow e_hari …

- 왜 이 차림인가: 우두머리 오슬란은 서른 해 문을 지키던 문지기다. 뜯어낸 문짝이 방패, 성문 창살이 창, 문 경첩의 긴 쇠띠가 활이고, 이마에 세운 문고리가 왕관이다.
- 징발군(푸른 잿빛 외투·황토 목도리·등갓 투구)과 한눈에 갈리게: 숯빛 옷에 **밝은 잿빛 천**을 어깨와 머리에 둘렀다. 갑옷은 모자라 반쪽뿐이다.
- 뼈대는 징발군 방패병 것(동작이 여기에 묶인다). 연장이 붙는 자리도 거기서 잰다.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import foes as f  # noqa: E402
import people as p  # noqa: E402
from people import dye  # noqa: E402

p.DYE |= {"crown_ash": "8d8880", "crown_coat": "45403b", "crown_under": "6b5a48", "crown_iron": "4a4642", "crown_wood": "5a5047", "crown_grip": "4d3524", "crown_brass": "a8803e", "crown_rune": "a59a80"}
IRON, WOOD = "ppl_iron", "ppl_leather"
unit = lambda v: np.asarray(v, float) / np.linalg.norm(v)


class Tool:
    """손에 쥔 물건 하나: 축 셋(a 앞·b 옆·c 위)과 가운데를 정해 두고 그 안에서 조각을 쌓는다."""

    def __init__(self, T, bone, o, a, b, c):
        self.T, self.bone, self.o, self.R = T, bone, np.asarray(o, float), np.array([unit(a), unit(b), unit(c)])
        self.got = {}

    def put(self, V, F, mat, col, shade=1.0, uv=None):
        V, F = np.asarray(V, float), np.asarray(F)
        e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        if (e * (V[F].mean(1) - V.mean(0))).sum() < 0:
            F, e = F[:, ::-1], -e
        P = V[F].reshape(-1, 3)                                       # 모서리가 선 물건이라 면마다 제 점을 갖는다
        N = np.repeat(e / (np.linalg.norm(e, axis=1, keepdims=True) + 1e-12), 3, 0)
        ax = np.abs(N).argmax(1)
        U = np.where((ax == 0)[:, None], P[:, [1, 2]], np.where((ax == 1)[:, None], P[:, [0, 2]], P[:, [1, 0]])) / .42 if uv is None else uv
        c = np.broadcast_to(np.asarray(shade, float), (len(V),))[F].reshape(-1, 1) * (dye(col) if isinstance(col, str) else np.asarray(col))
        if np.linalg.det(self.R) < 0:
            q = np.arange(len(P)).reshape(-1, 3)[:, ::-1]
        else:
            q = np.arange(len(P)).reshape(-1, 3)
        self.got.setdefault(mat, []).append((P @ self.R + self.o, N @ self.R, U, c, q))

    def box(self, at, half, mat, col, shade=1.0, ends=None, bevel=.004):
        """모를 깎은 상자. ends = (위 왼쪽 높이, 위 오른쪽 높이)를 더해 부러진 끝을 만든다."""
        h = np.asarray(half, float)
        b = min(bevel, h.min() * .6)
        V, C = [], []
        for s in np.array(np.meshgrid([-1, 1], [-1, 1], [-1, 1], indexing="ij")).reshape(3, -1).T:
            for k in range(3):
                v = s * h
                v[[i for i in range(3) if i != k]] -= s[[i for i in range(3) if i != k]] * b
                if ends and s[2] > 0:
                    v[2] += ends[0] if s[1] < 0 else ends[1]
                V.append(v + at)
                C.append(shade * (1.12 if k == 0 else .9))
        self.hull(V, mat, col, C)

    def hull(self, V, mat, col, C=1.0):
        from scipy.spatial import ConvexHull
        V = np.asarray(V, float)
        F = ConvexHull(V, qhull_options="QJ").simplices
        c = V.mean(0)
        e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        flip = (e * (V[F].mean(1) - c)).sum(1) < 0
        F[flip] = F[flip][:, ::-1]
        self.put(V, F, mat, col, C)

    def tube(self, pts, r, mat, col, n=8, shade=1.0, flat=None, close=False):
        """점들을 잇는 대롱. r = 굵기(점마다 줄 수 있다), flat = (옆, 두께) 배수로 납작한 쇠띠를 만든다."""
        pts = np.asarray(pts, float)
        r = np.broadcast_to(np.asarray(r, float), (len(pts),))
        d = np.roll(pts, -1, 0) - np.roll(pts, 1, 0) if close else np.gradient(pts, axis=0)
        d = d / np.linalg.norm(d, axis=1, keepdims=True)
        ref = np.eye(3)[np.abs(d).max(0).argmin()]                    # 길과 나란해지는 일이 없는 축
        V = []
        for x, t, q in zip(pts, d, r):
            t = unit(t)
            u = unit(ref - t * (ref @ t))
            w = np.cross(t, u)
            for k in range(n):
                a = 2 * np.pi * (k + .5) / n
                V.append(x + q * (np.cos(a) * u * (flat[0] if flat else 1) + np.sin(a) * w * (flat[1] if flat else 1)))
        m = len(pts)
        F = []
        for i in range(m if close else m - 1):
            for k in range(n):
                a, b, c, e = i * n + k, i * n + (k + 1) % n, ((i + 1) % m) * n + (k + 1) % n, ((i + 1) % m) * n + k
                F += [[a, b, c], [a, c, e]]
        if not close:
            F += [[0, k + 1, k] for k in range(1, n - 1)] + [[(m - 1) * n, (m - 1) * n + k, (m - 1) * n + k + 1] for k in range(1, n - 1)]
        V, F = np.array(V), np.array(F)
        mid = pts[np.minimum(F[:, 0] // n, m - 1)]
        e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        side = F[: (m if close else m - 1) * n * 2]
        if (e[: len(side)] * (V[side].mean(1) - mid[: len(side)])).sum() < 0:
            F, e = F[:, ::-1], -e
        self.raw(V, F, e, mat, col, shade)

    def raw(self, V, F, e, mat, col, shade):
        P = V[F].reshape(-1, 3)
        N = np.repeat(e / (np.linalg.norm(e, axis=1, keepdims=True) + 1e-12), 3, 0)
        q = np.arange(len(P)).reshape(-1, 3)
        q = q[:, ::-1] if np.linalg.det(self.R) < 0 else q
        c = np.full((len(P), 1), shade) * (dye(col) if isinstance(col, str) else np.asarray(col))
        self.got.setdefault(mat, []).append((P @ self.R + self.o, N @ self.R, P[:, [1, 2]] / .42, c, q))

    def done(self):
        for mat, g in self.got.items():
            k, F = 0, []
            for P, _, _, _, q in g:
                F.append(q + k)
                k += len(P)
            P = np.concatenate([x[0] for x in g])
            W = np.zeros((len(P), len(self.T.bones)))
            W[:, self.T.bones.index(self.bone)] = 1
            self.T.add({"P": P, "N": np.concatenate([x[1] for x in g]), "U": np.concatenate([x[2] for x in g]), "W": W, "F": np.concatenate(F),
                        "C": np.concatenate([x[3] for x in g]), "K": np.zeros(len(P)), "mat": mat, "still": True, "tool": True})


def held(T, body, chars, mat, bone):
    """본이 되는 몸에서 그 연장이 쥐어진 자리를 잰다(가운데, 긴 축부터 차례로 세 축)."""
    C = {b: np.eye(4)[:3] for b in T.bones} if "garrison" not in body else T.C
    q = [x["P"] for x in f.old_parts(f"{chars}/{body}.glb", T.bones, C, lambda m, s, R: m == mat and f.share(s, bone) > .9)]
    P = max(q, key=len)
    c = (P.max(0) + P.min(0)) / 2 if mat == "foe_wood" else P.mean(0)
    _, _, v = np.linalg.svd(P - P.mean(0), full_matrices=False)
    return c, v


def ring_pts(r, n=20, at=(0, 0, 0), a=1, b=2):
    t = np.arange(n) * 2 * np.pi / n
    v = np.zeros((n, 3))
    v[:, a], v[:, b] = r * np.cos(t), r * np.sin(t)
    return v + at


## ───────── 연장 셋 ─────────
def door(T, chars, seed=0):
    """뜯어낸 대성당 문짝 한 폭: 통짜 판에 룬 홈이 새겨져 있으나 꺼졌다. 위쪽은 비스듬히 부러졌고, 모서리 쇠와 문고리가 남았다."""
    c, v = held(T, "foe_levy_shield", chars, "levy_plate", "hand_l")
    J = T.J
    n = v[2] * np.sign((c - J["hand_l"]) @ v[2])
    up = v[0] * np.sign(v[0][2])
    palm = J["hand_l"] + (J["middle_01_l"] - J["hand_l"]) * .8
    c = c - n * ((c - palm) @ n) + n * .070                              # 손등에서 한 뼘 앞이 아니라 주먹 바로 앞
    t = Tool(T, "hand_l", c, n, np.cross(up, n), up)
    r = np.random.default_rng(seed + 5)
    w, lo = .36, -.64
    edge = [(-w, .40), (-.25, .47), (-.17, .43), (-.04, .60), (.05, .56), (.16, .70), (.27, .66), (w, .72)]      # 부러진 위 끝
    for (y0, z0), (y1, z1) in zip(edge, edge[1:]):
        k = r.uniform(.86, 1.08)
        t.hull([[s * .020, y, z] for s in (-1, 1) for y, z in ((y0, lo), (y1, lo), (y0, z0), (y1, z1))], WOOD, "crown_wood", k)
        t.hull([[.021, y, z - d] for y, z in ((y0, z0), (y1, z1)) for d in (.0, .03)] + [[.012, y, z - .015] for y, z in ((y0, z0), (y1, z1))], WOOD, "crown_wood", 1.7)     # 부러져 드러난 속살
    for y in (-w, w):                                                   # 옆 테와 모서리 쇠
        t.box([0, y, (lo + (.38 if y < 0 else .70)) / 2], [.027, .015, ((.38 if y < 0 else .70) - lo) / 2], IRON, "crown_iron", .85, bevel=.006)
        t.hull([[s * .029, y - np.sign(y) * q, z] for s in (-1, 1) for q, z in ((-.018, lo - .012), (.15, lo - .012), (.15, lo + .035), (.03, lo + .16), (-.018, lo + .16))], IRON, "crown_iron", 1.0)
    t.box([0, 0, lo], [.027, w, .016], IRON, "crown_iron", .85, bevel=.006)
    for z in (-.40, .30):                                               # 뜯겨 나온 돌쩌귀
        t.tube([[0, -w - .038, z - .050], [0, -w - .038, z + .050]], .023, IRON, "crown_iron", 10, 1.05)
    o = np.array([.021, .0, -.02])                                      # 룬 홈: 문고리를 두고 치우쳐 겹친 고리들, 꺼져서 잿빛이다
    for R, spans in ((.155, ((-60, 95), (120, 250))), (.215, ((-150, -20), (10, 70), (100, 175))), (.285, ((-80, 30), (205, 262)))):
        for g0, g1 in spans:
            q = np.radians(np.linspace(g0, g1, 14))
            pts = np.c_[np.zeros(14), R * np.cos(q) * 1.02, R * np.sin(q) * 1.18] + o
            t.tube(pts, .0125 * np.clip(np.sin(np.linspace(.25, np.pi - .12, 14)) * 1.5, .25, 1), WOOD, "crown_rune", 6, 1.0)
    for z0, z1 in ((-.60, -.40), (.36, .47)):
        t.box([.021, .0, (z0 + z1) / 2], [.006, .011, (z1 - z0) / 2], WOOD, "crown_rune", 1.0)
    t.hull(np.concatenate([ring_pts(.080, 18, (.018, 0, -.02)), ring_pts(.070, 18, (.036, 0, -.02))]), IRON, "crown_iron", 1.0)
    t.hull(np.concatenate([ring_pts(.026, 12, (.034, 0, .035)), ring_pts(.015, 12, (.066, 0, .035))]), IRON, "crown_iron", 1.4)
    t.tube(ring_pts(.092, 24, (.056, 0, -.055)), .0135, IRON, "crown_brass", 8, 1.0, close=True)
    for z in (.10, -.10):                                               # 안쪽 팔 끈
        t.tube([[-.020, -.09, z], [-.060, -.05, z], [-.066, .05, z], [-.020, .09, z]], .014, WOOD, "crown_grip", 6, .9)
    t.done()


def bar(T, chars):
    """성문 창살: 네모난 쇠막대, 가운데는 꼬아 만든 자리, 끊긴 가로쇠 토막이 남았다."""
    c, v = held(T, "foe_levy_shield", chars, "foe_wood", "hand_r")
    fwd = v[0] * np.sign(-v[0][1])
    side = unit(np.cross([0, 0, 1.0], fwd))
    t = Tool(T, "hand_r", c, side, np.cross(fwd, side), fwd)
    m = 13
    z = np.linspace(.26, .62, m)                                        # 꼰 자리
    V = []
    for i, q in enumerate(z):
        a = np.pi / 4 + 1.5 * np.pi * i / (m - 1)
        V.append([[.024 * np.cos(a + j * np.pi / 2), .024 * np.sin(a + j * np.pi / 2), q] for j in range(4)])
    for A, B in zip(V, V[1:]):
        t.hull(A + B, IRON, "crown_iron", 1.05)
    t.box([0, 0, -.32], [.0155, .0155, .60], IRON, "crown_iron", .95)
    t.box([0, 0, .80], [.0155, .0155, .20], IRON, "crown_iron", .95)
    t.hull([[.022, 0, .98], [-.022, 0, .98], [0, .040, 1.00], [0, -.040, 1.00], [.012, 0, 1.12], [-.012, 0, 1.12], [0, .024, 1.14], [0, -.024, 1.14], [0, 0, 1.36]], IRON, "crown_iron", 1.7)
    t.hull([[.021, .021, .955], [-.021, .021, .955], [.021, -.021, .955], [-.021, -.021, .955], [.021, .021, .995], [-.021, .021, .995], [.021, -.021, .995], [-.021, -.021, .995]], IRON, "crown_iron", .8)
    for y, e in ((.075, .02), (-.050, -.012)):                          # 끊긴 가로쇠
        t.hull([[s * .010, y * k, .74 + o * .020 + (e if k else 0)] for s in (-1, 1) for k in (0, 1) for o in (-1, 1)], IRON, "crown_iron", 1.0)
    t.box([0, 0, .74], [.026, .026, .030], IRON, "crown_iron", 1.15)
    for i in range(9):                                                  # 손 닿는 데 감은 가죽
        t.box([0, 0, -.13 + i * .030], [.0195, .0195, .0135], WOOD, "crown_grip", 1.0 if i % 2 else .8)
    t.hull([[.016, .016, -.92], [-.016, .016, -.92], [.016, -.016, -.92], [-.016, -.016, -.92], [0, 0, -1.02]], IRON, "crown_iron", 1.2)
    t.done()


def hinge_bow(T, chars):
    """경첩의 긴 쇠띠 둘을 등나무 줌통에 맞붙여 휜 활. 시위(종 줄을 풀어 꼰 것)는 당길 때 꺾여야 해서 게임이 그린다(src/view/foe_bow.gd)."""
    C = T.C
    q = [x["P"] for x in f.old_parts(f"{chars}/foe_garrison_archer.glb", T.bones, C, lambda m, s, R: m in ("boss_iron", "boss_cloth") and f.share(s, "hand_l") > .9)]
    P = np.concatenate(q)
    limb = P[:, 1]
    top, low = P[limb < np.quantile(limb, .02)].mean(0), P[limb > np.quantile(limb, .98)].mean(0)
    grip = T.J["hand_l"] + (T.J["middle_01_l"] - T.J["hand_l"]) * .8
    c = unit(top - low)
    a = grip - (top + low) / 2
    a = unit(a - c * (a @ c))
    t = Tool(T, "hand_l", grip, a, np.cross(c, a), c)
    for s in (1, -1):
        k = np.linspace(0, 1, 14)
        z = s * (.055 + .60 * k)
        x = .012 + .035 * np.sin(k * np.pi * .55) - .20 * k ** 2.2 + .055 * np.clip(k - .82, 0, 1) / .18
        t.tube(np.c_[x, np.zeros(14), z], .021 * (1 - .52 * k), IRON, "crown_iron", 8, 1.15, flat=(.34, 1.0))
        for j in (3, 6):                                               # 못 구멍에 남은 못
            t.hull(np.concatenate([ring_pts(.009, 8, (x[j] + .006, 0, z[j])), ring_pts(.004, 8, (x[j] + .015, 0, z[j]))]), IRON, "crown_iron", 1.7)
        t.tube(ring_pts(.017, 12, (x[-1] - .002, 0, z[-1] + s * .010), 0, 2), .0055, IRON, "crown_iron", 6, 1.4, close=True)      # 경첩 고리가 활고자
    for i in range(8):
        t.box([.010, 0, -.084 + i * .024], [.017, .0165, .0112], WOOD, "crown_grip", 1.0 if i % 2 else .78)
    gd = lambda q: "Vector3(%.4f, %.4f, %.4f)" % (q[0], q[2], -q[1])      # 쉬는 자세의 게임 좌표: foe_bow.gd와 giant_moves.gd가 쓴다
    ends = [grip + a * (x[-1] - .016) + c * s * (abs(z[-1]) + .010) for s in (1, -1)]
    print("활: 활고자", gd(ends[0]), gd(ends[1]), "줌통", gd(grip), "쏘는 쪽", gd(a), "위", gd(c))
    t.done()


## ───────── 머리: 천 두른 투구와 돌쩌귀 왕관 ─────────
def crown(T, size=1.0, tail=True):
    """잿빛 천을 동여맨 위에 쇠테를 두르고, 문에서 뜯은 돌쩌귀 끝을 못으로 박아 세웠다. 멀리서도 머리 위의 들쭉날쭉한 쇠로 편이 갈린다."""
    H = T.J["Head"]
    o = np.array([0, H[1] + .008, 0])
    base = [T.face] + [q for q in T.parts if q["W"][:, T.bones.index("Head")].mean() > .8]
    f.plate(T, o, f.UP, np.array([0, -1.0, 0]), H[2] + .134, H[2] + .108, (0, 360), .004, 0, .003, .005, "dark", W={"Head": 1}, parts=base, pick=lambda q: q["P"][:, 2] > 0, rows=4)
    P = T.parts[-1]["P"] - o
    ang = np.arctan2(P[:, 0], -P[:, 1])
    tall = (.215, .125, .165, .090, .120, .095, .175, .110)             # 앞이 가장 높고 나머지는 들쭉날쭉: 문에서 뜯은 돌쩌귀 끝
    for i, h in enumerate(tall):
        q = 2 * np.pi * i / len(tall)
        near = np.abs(np.angle(np.exp(1j * (ang - q)))) < .16
        r = np.linalg.norm(P[near, :2], axis=1).max()
        d = np.array([np.sin(q), -np.cos(q), 0])
        t = Tool(T, "Head", o + d * (r + .001) + [0, 0, H[2] + .104], unit(d + [0, 0, .10]), [-d[1], d[0], 0], unit([*(d[:2] * .22), 1]))
        h, w = h * size, .0200 * (1.25 if i == 0 else 1)
        t.hull([[x, y, z] for x in (-.004, .005) for y, z in ((-w, 0), (w, 0), (-w * .72, h * .62), (w * .72, h * .62), (w * (.5 if i % 3 else 0), h), (0, h * (.9 if i % 3 else 1)))], IRON, "crown_iron", 1.25 if i % 2 else 1.05)
        t.hull(np.concatenate([ring_pts(.0062, 8, (.004, 0, .016)), ring_pts(.003, 8, (.010, 0, .016))]), IRON, "crown_brass", 1.3)      # 대못 머리
        if i == 0:                                                      # 이마의 돌쩌귀에만 꺼진 룬 홈
            t.box([.005, 0, h * .46], [.0025, .0045, h * .20], WOOD, "crown_rune", 1.3)
        t.done()
    if tail:                                                            # 뒤로 늘어진 매듭 끝
        t = Tool(T, "Head", [0, H[1] + .125, H[2] + .110], [0, 1, .1], [1, 0, 0], [0, -.1, 1])
        for x, l, k_ in ((-.022, .20, .9), (.026, .27, 1.05)):
            k = np.linspace(0, 1, 7)
            t.tube(np.c_[.012 + .030 * np.sin(k * 2.6), x + x * .7 * k, -l * k], .030 * (1 + .25 * k), "ppl_tunic", "crown_ash", 8, k_, flat=(.16, .8))
        t.done()


## ───────── 옷 ─────────
def keep_coat(T):
    T.gloves = "hide_d"
    return p.tunic_belt(T, "crown_coat", "soot", 1, mantle="crown_ash", pouch=1)


def spear_coat(T):
    T.gloves = "hide_d"
    return p.coat_long(T, "crown_coat", "crown_under", "soot", 1, hem=.46, d="crown_ash", mantle="crown_ash")


def bow_coat(T):
    T.gloves = "hide_d"
    return p.tunic_belt(T, "crown_under", "soot", 1, sash="crown_ash", pouch=2)


def shield_kit(T, chars, seed):
    f.shoulder(T, "r", 1, "rusty")
    f.bracer(T, "r", "rusty")
    for s in "lr":
        f.greave(T, s, "rusty")
    f.wrapped(T, "wrap", "crown_ash")
    f.mask(T, "crown_ash")
    crown(T, 1.1)
    door(T, chars, seed)
    bar(T, chars)


def spear_kit(T, chars, seed):
    f.shoulder(T, "l", 1, "rusty")
    f.bracer(T, "l", "rusty")
    f.greave(T, "l", "rusty")
    f.neck_scarf(T, "crown_ash", [q for q in T.parts if q["mat"] == "ppl_tunic"])
    f.wrapped(T, "wrap", "crown_ash")
    crown(T)
    bar(T, chars)


def bow_kit(T, chars, seed):
    f.wrapped(T, "veil" if seed % 2 else "wrap", "crown_ash")
    f.bracer(T, "l", "rusty", mat="ppl_leather")
    f.neck_scarf(T, "crown_ash", [q for q in T.parts if q["mat"] == "ppl_tunic"])
    crown(T, .85, seed % 2 == 0)
    hinge_bow(T, chars)


def hari(T):
    """열일곱 살 하리: 창을 버린 뒤라 빈손이고 투구도 벗었다. 큰 옷을 얻어 입어 품이 남는다."""
    T.gloves = None
    return p.tunic_belt(T, "crown_coat", "soot", 1, sash="crown_ash", pouch=1)


BODIES = {
    "crown_shield": [("e_crownsh_a", "Male_Adult_13", keep_coat, shield_kit), ("e_crownsh_b", "Male_Adult_05", keep_coat, shield_kit)],
    "crown_spear": [("e_crownsp_a", "Male_Adult_15", spear_coat, spear_kit), ("e_crownsp_b", "Medical_Male_03", spear_coat, spear_kit)],
    "crown_bow": [("e_crownbw_a", "Male_Adult_17", bow_coat, bow_kit), ("e_crownbw_b", "Male_Adult_02", bow_coat, bow_kit)],
}


def build(src, chars, only):
    out = chars + "/people"
    sk = p.skeleton(f"{chars}/foe_levy_shield.glb")
    bones = [n for n in sk["names"] if n not in ("root", "neutral_bone") and not n.startswith("skirt") and "leaf" not in n]
    T = p.Tailor(src, out, bones, f.CANON["m"], set(p.CLOTH))
    T.C, binds = p.bind(sk, bones, T.J)
    for body, faces in BODIES.items():
        for i, (name, head, wear, kit) in enumerate(faces):
            if body in only or name in only:
                p.one(T, sk, binds, out, name, (head, wear), "m", lambda T, k=kit, s=i: (k(T, chars, s), f.dim_boots(T)), f"{chars}/foe_{body}.glb" if i == 0 else None)
    if "e_hari" in only:
        p.one(T, sk, binds, out, "e_hari", ("Male_Adult_08", hari), "m", lambda T: f.dim_boots(T))


if __name__ == "__main__":
    src, chars, what = sys.argv[1], sys.argv[2], sys.argv[3:]
    if what in ([], ["all"]):
        import subprocess
        names = [*BODIES, "e_hari"]
        if any([j.wait() for j in [subprocess.Popen([sys.executable, __file__, src, chars, *names[i::2]]) for i in range(2)]]):
            sys.exit(1)
    else:
        build(src, chars, what)
    p.import_notes(chars + "/people")
