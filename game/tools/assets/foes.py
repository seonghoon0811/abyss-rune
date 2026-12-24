"""사람 적(약탈단 셋·징발군 여섯)의 몸 — 마을 사람과 같은 바탕(people.py)으로 얼굴·옷·갑옷을 새로 짓는다.

  <python> foes.py <npz 폴더> <옛 몸 폴더> <game/assets/characters> sheets | all | 이름…

- 옛 몸 폴더 = band_kit.py·levy_kit.py가 지은 glb. 뼈대(동작이 여기에 묶여 있다)와 손에 든 무기·등에 진 짐만 가져오고 살과 옷은 버린다.
- 첫 얼굴은 characters/<몸>.glb에 그대로 쓰고, 나머지 얼굴은 characters/people/e_*.glb에 살만 쓴다(PeopleLook.other_face가 갈아 끼운다).
- 갑옷은 옷 겉둘레를 재어 그 위에 판을 앉힌다(plate). 그래서 어느 옷에 입혀도 뜨거나 파묻히지 않는다.
"""
import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people as p  # noqa: E402
from people import Z2Y, both, buckle, cape, cinch, clip, coat_long, dye, finer, grown, high, inside, limb_uv, lin, low, lump, merge, outline, over, skirt, slim, tree  # noqa: E402

TYPE = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
UP = np.array([0, 0, 1.0])


## ───────── 옛 몸에서 연장 가져오기 ─────────
def old_parts(path, bones, C, keep):
    """옛 glb에서 keep(재질, 뼈 몫, 쉬는 자세 자리)이 참인 덩어리만 기준 자세로 되돌려 가져온다."""
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    g, B = p.read_glb(path), raw[28 + n:]

    def acc(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        k = WIDE[a["type"]]
        r = np.frombuffer(B, TYPE[a["componentType"]], k * a["count"], v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k).astype(float)
        return r / {5121: 255, 5123: 65535}[a["componentType"]] if a.get("normalized") else r
    names = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]
    at = {b: i for i, b in enumerate(bones)}
    out = []
    for pr in [q for m in g["meshes"] for q in m["primitives"]]:
        A = pr["attributes"]
        mat = g["materials"][pr["material"]]["name"]
        R, N, U = acc(A["POSITION"]), acc(A["NORMAL"]), acc(A["TEXCOORD_0"]) if "TEXCOORD_0" in A else None
        F, J, Wt = acc(pr["indices"]).astype(int).reshape(-1, 3), acc(A["JOINTS_0"]).astype(int), acc(A["WEIGHTS_0"])
        col = lin(acc(A["COLOR_0"])[:, :3]) if "COLOR_0" in A else np.ones((len(R), 3))
        W = np.zeros((len(R), len(bones)))
        for k in range(4):
            i = np.array([at.get(names[j], -1) for j in J[:, k]])
            np.add.at(W, (np.arange(len(R)), i.clip(0)), np.where(i >= 0, Wt[:, k], 0))
        k = p.weld(R)
        up = np.arange(k.max() + 1)

        def root(x):
            while up[x] != x:
                up[x] = up[up[x]]
                x = up[x]
            return x
        for a, b, c in k[F]:
            r = root(a)
            up[root(b)] = r
            up[root(c)] = r
        who = np.array([root(x) for x in k])
        for c in np.unique(who[F[:, 0]]):
            f = F[who[F[:, 0]] == c]
            ids, inv = np.unique(f, return_inverse=True)
            w = W[ids]
            share = dict(zip(bones, w.sum(0) / (w.sum() + 1e-9)))
            if not keep(mat, share, R[ids]):
                continue
            w = w / (w.sum(1, keepdims=True) + 1e-9)
            M = np.einsum("vb,bij->vij", w, np.stack([C[b] for b in bones]))
            I = np.linalg.inv(M[:, :, :3])
            P = np.einsum("vij,vj->vi", I, R[ids] @ Z2Y - M[:, :, 3])          # Z2Y의 역은 전치라 행 벡터에는 그대로 곱한다
            nn = np.einsum("vji,vj->vi", M[:, :, :3], N[ids] @ Z2Y)
            out.append({"P": P, "N": nn / (np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9), "U": U[ids] if U is not None else np.zeros((len(ids), 2)),
                        "W": w, "C": col[ids], "K": np.zeros(len(ids)), "F": inv.reshape(-1, 3), "mat": mat, "still": True, "tool": True})
    return out


def borrow(path):
    """연장 재질(쇠·나무·유리…)은 옛 glb에 적힌 그대로 옮긴다."""
    old = p.read_glb(path)

    def fill(g):
        img, tex = [], []

        def take(t):
            u = old["images"][old["textures"][t["index"]]["source"]]
            if u not in img:
                img.append(u)
                tex.append({"sampler": 0, "source": len(img) - 1})
            return t | {"index": img.index(u)}
        by = {m["name"]: m for m in old["materials"]}
        for i, m in enumerate(g["materials"]):
            if m["name"] in by:
                n = json.loads(json.dumps(by[m["name"]]))
                for k in ("normalTexture", "emissiveTexture"):
                    if k in n:
                        n[k] = take(n[k])
                for k in ("baseColorTexture", "metallicRoughnessTexture"):
                    if k in n["pbrMetallicRoughness"]:
                        n["pbrMetallicRoughness"][k] = take(n["pbrMetallicRoughness"][k])
                g["materials"][i] = n
        if img:
            g["images"], g["textures"], g["samplers"] = img, tex, old["samplers"]
    return fill


def share(s, *head):
    return sum(v for k, v in s.items() if k.startswith(head))


def in_hand(mat, s, R):
    """손에 든 것(손 살은 뺀다)."""
    return share(s, "hand_") > .9 and not mat.startswith(("levy_skin", "levy_coat", "levy_cloth"))


def on_back(mat, s, R):
    """등에 진 것."""
    return share(s, "spine", "clavicle") > .9 and R[:, 2].max() < -.13 and mat not in ("levy_coat", "levy_cloth", "levy_skin", "levy_hair") and not (np.ptp(R[:, 0]) > .4 and R[:, 1].max() < 1.45 and mat in ("levy_plate", "levy_dark") and np.ptp(R[:, 1]) > .04)


## ───────── 판 갑옷 ─────────
def around(parts, o, ax, ref, t0, t1, pick, n=48, half=None):
    """축 둘레를 t0~t1 높이에서 잰 겉 반지름(각도마다 가장 먼 점, 볼록하게)."""
    s = np.cross(ax, ref)
    th = np.linspace(-np.pi, np.pi, n, endpoint=False)
    sup = np.zeros(n)
    for q in parts:
        d = q["P"] - o
        t = d @ ax
        m = (t > t0) & (t < t1) & pick(q)
        if m.any():
            sup = np.maximum(sup, (d[m] @ np.stack([np.cos(th)[:, None] * ref + np.sin(th)[:, None] * s])[0].T).max(0))
    c = np.cos(th[:, None] - th[None])
    return th, np.where(c > .05, sup[None] / np.maximum(c, .05), 1e3).min(1)


def plate(T, o, ax, ref, t0, t1, arc=(0, 360), gap=.010, flare=.0, bulge=.004, thick=.005, d="iron", mat="ppl_iron", pick=None, parts=None, W=None, rise=0.0, dip=0.0, rows=5, uv=.42, col=None, end=0.0):
    """옷 겉둘레를 감는 판 하나. t0 = 위 끝, t1 = 아래 끝(축을 따라), arc = (가운데 각, 벌어진 각), flare = 아래로 벌어짐, dip = 아래 끝 가운데가 내려오는 깊이."""
    ax, ref = ax / np.linalg.norm(ax), ref - ax * (ref @ ax) / (ax @ ax)
    ref = ref / np.linalg.norm(ref)
    s = np.cross(ax, ref)
    lo, hi = min(t0, t1), max(t0, t1)
    parts = [q for q in (parts or T.parts) if not q.get("tool")]
    pick = pick or (lambda q: np.abs(q["P"][:, 0]) < .235)
    th, r0 = around(parts, o, ax, ref, lo - .02, hi + .02, pick)
    full = arc[1] >= 359
    m = max(6, int(arc[1] / 360 * (26 if r0.mean() > .1 else 16)))
    an = np.radians(arc[0] - arc[1] / 2 + arc[1] * np.linspace(0, 1, m + 1))
    r = np.interp((an + np.pi) % (2 * np.pi) - np.pi, np.r_[th, np.pi], np.r_[r0, r0[0]])
    k = np.linspace(0, 1, rows)
    prof = [(0, -.004, .5)] + [(x, thick + bulge * np.sin(np.pi * x) + flare * x, 1) for x in k] + [(1, flare - .004, .5)]      # (높이, 겉으로, 밝기)
    P, U, Cc = [], [], []
    for i, a in enumerate(an):
        e = np.cos(a) * ref + np.sin(a) * s
        x = 0 if full else (2 * i / m - 1)
        for j, (h, out, b) in enumerate(prof):
            t = t0 + (t1 - t0) * h
            t += np.sign(t1 - t0) * (dip * (1 - x * x) * h - rise * x * x * (1 - h) - end * x * x * h)
            P.append(o + ax * t + e * (r[i] + gap + out - (.006 * x ** 8 if not full else 0)))
            U.append([a * max(r.mean(), .03) / uv, t / uv])
            edge = 1.32 if j in (1, len(prof) - 2) else 1.0                      # 닳은 모서리는 밝고, 위 판에 덮이는 윗자락은 어둡다
            Cc.append(b * edge * (.62 + .38 * min(1, h * 3.2 + (0 if j else 0))))
    P, n_ = np.array(P), len(prof)
    F = []
    for i in range(m):
        for j in range(n_ - 1):
            a, b = i * n_ + j, (i + 1) * n_ + j
            F += [[a, b, b + 1], [a, b + 1, a + 1]]
    F = np.array(F)
    if not full:                                                                # 옆 끝을 막는다
        F = np.concatenate([F, [[0, j, j + 1] for j in range(1, n_ - 1)], [[m * n_, m * n_ + j + 1, m * n_ + j] for j in range(1, n_ - 1)]])
    e = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    c = P[F].mean(1) - o
    if (e * (c - np.outer(c @ ax, ax))).sum() < 0:
        F, e = F[:, ::-1], -e
    N = np.zeros_like(P)
    for i in range(3):
        np.add.at(N, F[:, i], e)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    if W is None:
        q = merge([x | {"mat": ""} for x in parts if x["mat"] != "ppl_trim"])
        near = np.argsort(((P[::n_, None] - q["P"][None, ::4]) ** 2).sum(2), 1)[:, :10]
        W = q["W"][::4][near].mean((0, 1))
    w = np.zeros(len(T.bones))
    if isinstance(W, dict):
        for b, v in W.items():
            w[T.bones.index(b)] = v
    else:
        w = np.where(W > .04, W, 0)
    w = w / w.sum()
    return T.add({"P": P, "N": N, "U": np.array(U), "W": np.tile(w, (len(P), 1)), "F": F, "C": np.array(Cc)[:, None] * tone(d), "K": np.zeros(len(P)), "mat": mat, "still": True})


IRON = {"iron": (.27, .255, .24), "levy": (.20, .205, .215), "dark": (.14, .135, .13), "rusty": (.27, .215, .175)}


def tone(d):
    return np.array(IRON[d]) / .5 if d in IRON else dye(d)


def torso_pick(q):
    return np.abs(q["P"][:, 0]) < .235


def limb_pick(T, bone, far=.115):
    """그 뼈에 매인 살붙이 옷만(넓은 자락·앞치마는 축에서 멀어 빠진다)."""
    i = [T.bones.index(b) for b in T.bones if b.startswith(bone)]
    base, side = bone[:-2], bone[-2:]
    a, b = T.J[bone], T.J[{"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}[base] + side]
    ax = (b - a) / np.linalg.norm(b - a)

    def pick(q):
        v = q["P"] - a
        return (q["W"][:, i].sum(1) > .45) & (np.linalg.norm(v - np.outer(v @ ax, ax), axis=1) < far) & (q["mat"] != "ppl_robe")
    return pick


def tuck(T, side, a=.12, r0=.062, r1=.046):
    """팔뚝 가리개 밑의 소매를 조인다."""
    e, h = T.J["lowerarm_" + side], T.J["hand_" + side]
    L = np.linalg.norm(h - e)
    ax = (h - e) / L
    for q in T.parts:
        if q.get("tool") or q["mat"] in ("ppl_gloves", "ppl_iron"):
            continue
        v = q["P"] - e
        t = v @ ax / L
        rad = v - np.outer(v @ ax, ax)
        d = np.linalg.norm(rad, axis=1)
        m = (t > a - .1) & (t < 1.05) & (d < .16) & (q["P"][:, 0] * (1 if side == "l" else -1) > .3)
        lim = r0 + (r1 - r0) * np.clip((t - a) / .8, 0, 1)
        k = np.where(d > lim * .7, (lim * (.7 + .3 * np.tanh((d / lim - .7) / .3))) / np.maximum(d, 1e-6), 1)
        k = 1 + (k - 1) * np.clip((t - a + .1) / .15, 0, 1)
        q["P"] = q["P"] + np.where(m[:, None], rad * (k - 1)[:, None], 0)


def cuirass(T, d="levy", z=(1.045, 1.145, 1.235, 1.325, 1.420), back=True, gap=.010, front=118):
    """겹쳐 엮은 가슴 판: 배 둘은 앞뒤로 두르고 가슴 판은 팔을 피해 앞뒤로 나눈다. 아래 판이 위 판 밑으로 들어간다."""
    o = np.array([0, T.cy, 0])
    base = list(T.parts)
    for i in range(len(z) - 1):
        hi = z[i + 1] + .018
        w = {"spine_01": .7, "spine_02": .3} if i == 0 else {"spine_02": .8, "spine_01": .2} if i == 1 else {"spine_02": .45, "spine_03": .55} if i == 2 else {"spine_03": 1}
        g = gap + .0035 * (len(z) - 2 - i)
        for c in ((0, 180) if back else (0,)):
            a = [172, 168, 150, front][i] if c == 0 else [172, 168, 150, 128][i]
            plate(T, o, UP, np.array([0, -1.0, 0]), hi, z[i], (c, a), g, .008, .006, d=d, W=w, parts=base, rise=-.028 if i == 3 else 0, dip=.012)


def shoulder(T, side, n=3, d="levy", size=1.0, gap=.012):
    """어깨 판: 어깨끝에서 팔꿈치 쪽으로 겹쳐 내려오는 덮개."""
    a, b = T.J["upperarm_" + side], T.J["lowerarm_" + side]
    ax = (b - a) / np.linalg.norm(b - a)
    out = np.array([1.0 if side == "l" else -1.0, 0, .55])
    base = list(T.parts)
    L = np.linalg.norm(b - a)
    pk = limb_pick(T, "upperarm_" + side)
    pick = lambda q: pk(q) & (np.abs(q["P"][:, 0]) > .13)
    for i in range(n - 1, -1, -1):
        t0 = -.050 + i * .058 * size
        k = 1 - .16 * i
        plate(T, a, ax, out, t0, t0 + .082 * size, (0, 236 * k), gap + .006 * (n - i), .014 * size, .010, d=d, W={"upperarm_" + side: .45 + .2 * i / n, "clavicle_" + side: .55 - .2 * i / n}, pick=pick, parts=base, rise=.020, end=.022)
    return L


def bracer(T, side, d="levy", a=.30, b=.88, mat="ppl_iron", gap=.006, bands=2, fat=1.0):
    tuck(T, side, .12, .062 * fat, .046 * fat)
    e, h = T.J["lowerarm_" + side], T.J["hand_" + side]
    L = np.linalg.norm(h - e)
    ax = (h - e) / L
    base, pk = list(T.parts), limb_pick(T, "lowerarm_" + side)
    ref = np.array([0, -.3, 1.0])
    plate(T, e, ax, ref, a * L, b * L, (0, 360), gap, -.004, .004, d=d, mat=mat, W={"lowerarm_" + side: 1}, pick=pk, parts=base, rows=6)
    for k in np.linspace(a + .08, b - .08, bands):                                # 죄는 가죽 끈
        plate(T, e, ax, ref, k * L - .010, k * L + .010, (0, 360), gap + .004, 0, .001, .004, "hide_d", "ppl_leather", W={"lowerarm_" + side: 1}, pick=pk, parts=base, rows=3)


def greave(T, side, d="levy", mat="ppl_iron"):
    k, f = T.J["calf_" + side], T.J["foot_" + side]
    L = np.linalg.norm(f - k)
    ax = (f - k) / L
    base, pk = list(T.parts), limb_pick(T, "calf_" + side)
    plate(T, k, ax, np.array([0, -1.0, 0]), .10 * L, .74 * L, (0, 190), .006, -.004, .006, d=d, mat=mat, W={"calf_" + side: 1}, pick=pk, parts=base, rows=6, rise=-.03)
    pk2 = lambda q: pk(q) | limb_pick(T, "thigh_" + side)(q)
    plate(T, k, ax, np.array([0, -1.0, 0]), -.055, .060, (0, 150), .010, .0, .020, d=d, mat=mat, W={"calf_" + side: .5, "thigh_" + side: .5}, pick=pk2, parts=base, rise=.02, dip=.02)


def tassets(T, d="levy", arcs=(26, 62, -26, -62, 118, -118), n=3, z=1.00, h=.085, wide=32, mat="ppl_iron"):
    """허리띠에 매단 넓적다리 판: 옷자락 위에 얹혀 다리를 따라 흔들린다."""
    o = np.array([0, T.cy, 0])
    base = list(T.parts)
    for a in arcs:
        s = "l" if a > 0 else "r"
        for i in range(n - 1, -1, -1):
            plate(T, o, UP, np.array([0, -1.0, 0]), z - i * h * .82, z - i * h * .82 - h, (a, wide + i * 2), .012 + .003 * (n - i), .006, .004, d=d, mat=mat, W={"pelvis": .62 - .1 * i, "thigh_" + s: .38 + .1 * i}, parts=base, rise=-.006, dip=.008, rows=3, pick=lambda q: np.abs(q["P"][:, 0]) < .30)


def strap(T, base, side=1, d="hide", wide=.030, zb=1.03, gap=.009, z0=1.26):
    """한쪽 어깨에서 반대 허리로 두른 가죽 띠."""
    k = np.array([.62 * side, 0, .78])
    q = clip(finer(base, .03), lambda P: np.minimum.reduce([wide - np.abs((P - [0, 0, z0]) @ k), P[:, 2] - zb + .02, .24 - np.abs(P[:, 0]), 1.55 - P[:, 2]]))
    q = over(p.dyed(grown(q, gap), dye(d)), [base], gap * .9)
    q["U"] = np.c_[q["P"][:, 0], q["P"][:, 2]] / .42
    q["mat"] = "ppl_leather"
    T.add(q)
    T.hem(q, 1, .012, dye(d) * .8, lift=.0016)
    return q


def panel(T, base, f, d, grow=.012, row=1, wide=.024, mat="ppl_leather"):
    """가슴에 덧댄 가죽 판."""
    q = over(grown(clip(finer(base, .03), f), grow), [base], grow * .8)
    q["U"] = np.c_[q["P"][:, 0], q["P"][:, 2]] / .42
    q["mat"] = mat
    q = p.dyed(q, dye(d))
    T.add(q)
    T.hem(q, row, wide)
    return q


def mask(T, d, top=.066, low_=-.092, wrap=112, tail=True):
    """코와 입을 가린 천: 얼굴 둘레를 볼록하게 재어 두르고 턱 밑으로 늘어뜨린다."""
    H, f = T.J["Head"], T.face
    o = np.array([0, H[1] - .012, H[2]])
    pick = lambda q: q["P"][:, 2] > H[2] - .06
    nz = 9
    zs = np.linspace(top, low_, nz)
    R = []
    for z in zs:
        th, r = around([f], o, UP, np.array([0, -1.0, 0]), max(z, -.012) - .010, max(z, -.012) + .010, pick, 72)
        R.append(r)
    R = np.array(R)
    m = 40
    an = np.radians(np.linspace(-wrap, wrap, m + 1))
    Q = np.array([np.interp(an, th, r) for r in R]) + .0055
    for i in range(1, nz):
        Q[i] = np.maximum(Q[i], Q[i - 1] * (.985 if zs[i] > -.01 else 1.0))
    P, C = [], []
    for i, z in enumerate(zs):
        k = i / (nz - 1)
        x = np.abs(an) / np.radians(wrap)
        fold = np.sin(an * 9 + 2.2 * np.sin(an * 2.3) + k * 2.5) * (.0010 + .0042 * k)                              # 아래로 갈수록 깊은 주름
        sag = .0035 * np.sin((k * 3.2 + x * 1.7) * np.pi) * (1 - x)
        r = Q[i] + fold + sag
        zz = o[2] + z + .020 * x ** 2 * (1 - k) - .010 * (np.cos(an) - .4) * (k > .9) + .004 * np.sin(an * 5 + 1) * k
        P.append(np.c_[np.sin(an) * r, o[1] - np.cos(an) * r, zz])
        C.append(1 + (fold / .005) * .22 * k + sag * 30)
    inn = P[0].copy()
    inn[:, :2] = o[:2] + (inn[:, :2] - o[:2]) * .95
    P = np.concatenate([[inn], P])
    C = np.concatenate([[np.full(m + 1, .5)], C])
    n = m + 1
    F = [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1] for i in range(nz) for j in range(m)] + [[i * n + j, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(nz) for j in range(m)]
    V, F = P.reshape(-1, 3), np.array(F)
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (e * (V[F].mean(1) - o)).sum() < 0:
        F, e = F[:, ::-1], -e
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, F[:, i], e)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    W = np.zeros((len(V), len(T.bones)))
    t = np.clip((V[:, 2] - H[2] + .05) / .05, 0, 1)
    W[:, T.bones.index("Head")], W[:, T.bones.index("neck_01")] = t, 1 - t
    U = np.c_[.42 + .16 * (np.tile(an, nz + 1) / np.pi + .5), .06 + (V[:, 2] - o[2]) * .9 + .1]
    return T.add({"P": V, "N": N, "U": U, "W": W, "F": F, "C": C.reshape(-1, 1) * dye(d), "K": np.zeros(len(V)), "mat": "ppl_tunic", "still": True})


def fur(T, bases, d=(.62, .56, .48), rows=5, z0=1.52, z1=1.30, n=34, ln=.13, seed=3):
    """어깨에 두른 짐승 털: 털 다발 그림을 단 조각을 기와처럼 여러 줄 겹친다."""
    r = np.random.default_rng(seed)
    b = merge([q | {"mat": ""} for q in bases])
    bv = tree(b)
    from mathutils import Vector
    nk = T.J["neck_01"]
    P, N, U, F, C, S = [], [], [], [], [], []
    for i in range(rows):
        k = i / (rows - 1)
        rad = .085 + .165 * k
        for j in range(int(n * (.7 + .5 * k))):
            a = 2 * np.pi * (j + .5 * (i % 2) + r.uniform(-.25, .25)) / int(n * (.7 + .5 * k))
            if k > .3 and np.cos(a) > .55:                                    # 앞섶은 틔워 사슬이 보이게
                continue
            v = np.array([np.sin(a) * 1.22, -np.cos(a) * .92, 0])
            x = nk + v * rad + [0, .012, .30]
            h = bv.ray_cast(Vector(x), Vector([0, 0, -1.0]), .6)
            if h[0] is None:
                continue
            c = np.array(h[0]); m = np.array(h[1]); m = m if m[2] > 0 else -m
            dn = v / np.linalg.norm(v) - m * (v @ m) / np.linalg.norm(v)
            dn = dn / (np.linalg.norm(dn) + 1e-9) + [0, 0, -.25] + r.normal(0, .12, 3)
            dn /= np.linalg.norm(dn)
            sd = np.cross(m, dn); sd /= np.linalg.norm(sd) + 1e-9
            L, w = ln * r.uniform(.8, 1.2), .052 * r.uniform(.8, 1.15)
            u0 = r.integers(4) / 4
            o = len(P)
            sh = r.uniform(.72, 1.18)
            for t in (0, .5, 1):
                q = c + m * (.016 + .020 * np.sin(np.pi * min(t, .75)) - .010 * t) + dn * L * t + [0, 0, -.035 * t * t]
                for s in (-1, 1):
                    P.append(q + sd * w * s * (1 - .1 * t)); N.append(m * .8 + sd * s * .35 + dn * .25)
                    U.append([u0 + (.25 if s > 0 else 0), t * .98]); C.append(np.array(d) * sh); S.append(c)
            for t in (0, 1):
                e = o + t * 2
                F += [[e, e + 1, e + 3], [e, e + 3, e + 2]]
    P, N, F = np.array(P), np.array(N), np.array(F)
    W = p.settle(b, bv, np.array(S))[2]
    T.add({"P": P, "N": N / np.linalg.norm(N, axis=1, keepdims=True), "U": np.array(U), "W": W, "F": F, "C": np.array(C), "K": np.zeros(len(P)), "mat": "hair_fur", "still": True})


def helm(T, brim=.205, high_=.150, d="levy", ribs=8, drop=.050, knob=True):
    """등갓 투구: 등불 갓처럼 비탈진 전에 골이 선 둥근 정수리. 이마 둘레를 재어 맞춘다."""
    H = T.J["Head"]
    th, r = around([T.face], np.array([0, H[1] + .008, H[2]]), UP, np.array([0, -1.0, 0]), .085, .125, lambda q: q["P"][:, 2] > 0)
    rx, ry = r[np.abs(np.abs(th) - np.pi / 2) < .1].mean() + .010, (r[np.abs(th) < .1].mean() + r[np.abs(th) > 3.0].mean()) / 2 + .010
    cy = H[1] + .008 - (r[np.abs(th) < .1].mean() - r[np.abs(th) > 3.0].mean()) / 2
    m, z0 = 48, H[2] + .118
    top = max(T.face["P"][:, 2].max() + .022, z0 + high_ * .7)
    h = top - z0
    k = brim - (rx + ry) / 2
    prof = [(1.0, -.012, 0, .4), (1.0 + k * .97 / .09, -drop - .006, 1, .45), (1.0 + k / .09, -drop, 1, 1.35), (1.0 + k * .55 / .09, -drop * .52, 1, .95), (1.0 + .010 / .09, .0, 1, .7), (1.012, .020, .5, 1.15),
            (.99, .050, .3, 1), (.90, h * .62, .45, 1), (.70, h * .86, .55, 1), (.40, h * .985, .5, 1.05), (.12, h + .004, 0, 1.1)]
    if knob:
        prof += [(.13, h + .012, 0, .6), (.20, h + .024, 0, 1.25), (.16, h + .040, 0, 1.1), (.05, h + .058, 0, 1.3), (.004, h + .062, 0, 1.3)]
    else:
        prof += [(.004, h + .008, 0, 1.2)]
    P, U, C = [], [], []
    for a, (q, z, rb, c) in enumerate(prof):
        for j in range(m):
            t = 2 * np.pi * j / m
            w = abs(np.cos(t * ribs / 2)) ** 6                                    # 골마다 솟은 살
            e = np.array([np.sin(t) * rx, -np.cos(t) * ry])
            e = e * (q if q < 1.02 else 1) + (np.array([np.sin(t), -np.cos(t)]) * .09 * (q - 1) if q >= 1.02 else 0)
            e = e * (1 + .022 * w * rb)
            P.append([e[0], cy + e[1], z0 + z - .010 * np.cos(t)])
            U.append([j / m * 1.6, (z - q * .1) / .42]); C.append(c * (.80 + .45 * w * (rb > 0)))
    V = np.array(P)
    F = [[i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m] for i in range(len(prof) - 1) for j in range(m)] + [[i * m + j, (i + 1) * m + (j + 1) % m, (i + 1) * m + j] for i in range(len(prof) - 1) for j in range(m)]
    F = np.array(F)
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    dome = np.abs(V[F].mean(1)[:, 2] - z0 - h * .5) < h * .3
    if (e[dome] * (V[F].mean(1)[dome] - [0, cy, z0])).sum() < 0:
        F, e = F[:, ::-1], -e
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, F[:, i], e)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    W = np.zeros((len(V), len(T.bones)))
    W[:, T.bones.index("Head")] = 1
    T.add({"P": V, "N": N, "U": np.array(U), "W": W, "F": F, "C": np.array(C)[:, None] * tone(d), "K": np.zeros(len(V)), "mat": "ppl_iron", "still": True})
    lid = V[:, 2].max()
    f = T.face                                                                  # 투구가 덮는 정수리는 눌러 넣는다
    q = f["P"]
    c = np.array([0, cy, H[2] + .07])
    t = np.clip((q[:, 2] - z0 + .004) / .02, 0, 1)[:, None]
    q[:] = c + (q - c) * (1 - .10 * t)
    T.bald = True
    return lid


def bulk(T, k):
    """몸집: 뼈 축에서 굵기만 k배(뼈 이름 앞머리 → 배수). 관절 자리와 키는 그대로라 동작이 어긋나지 않는다."""
    J = T.J
    ends = {"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}
    for q in [T.face] + T.parts:
        P, D, S = q["P"], np.zeros_like(q["P"]), 0
        for i, b in enumerate(T.bones):
            base, side = (b[:-2], b[-2:]) if b[-2:] in ("_l", "_r") else (b, "")
            f = k.get(base, 1.0)
            if f == 1.0:
                continue
            a = J[b]
            ax = J[ends[base] + side] - a if base in ends else UP
            ax = ax / np.linalg.norm(ax)
            v = P - (a if base in ends else np.array([0, T.cy if base != "neck_01" else a[1], 0]))
            D += q["W"][:, [i]] * (v - np.outer(v @ ax, ax)) * (f - 1)
        P += D


## ───────── 약탈단 ─────────
def dim_boots(T):
    for q in T.parts:
        if q["mat"] == "ppl_boots":
            q["C"] = q["C"] * .48


def wrapped(T, kind, d):
    """머리에 두른 천. 뒤통수가 없는 머리는 짧은 머리통을 채우고, 이마가 천을 뚫지 않게 들인다."""
    p.headwear(T, None, kind, d)
    T.bald = True
    c = T.J["Head"] + [0, .012, .070]
    P = T.face["P"]
    P[:] = c + (P - c) * (1 - .10 * np.clip((P[:, 2:] - c[2] - .035) / .02, 0, 1))
    hw = np.zeros(len(T.bones)); hw[T.bones.index("Head")] = 1
    y1 = np.percentile(P[P[:, 2] > c[2]][:, 1], 98)
    back = max(c[1] + .080, min(y1, c[1] + .1))
    q = p.lump(np.array([0, (c[1] - .02 + back) / 2, c[2] - .012]), (.146, back - c[1] + .034, .205), hw, dye("soot") * .55, "ppl_tunic", .9)
    nape = p.lump(np.array([0, c[1] + .030, c[2] - .095]), (.125, .112, .150), hw, dye("soot") * .55, "ppl_tunic", .9)
    for q in (q, nape):
        q["U"] = .45 + q["U"] * .1
        T.add(q | {"still": True})


def blade(T, prof, thick=.0075, grip=.20, d="iron", shift=.05, wrap="hide_r"):
    """오른손에 쥔 외날 칼. prof = [(손에서 끝까지, 등, 날)…]: 날은 갈려 밝고 등은 두껍다. 손가락 뼈로 쥐는 방향을 잡는다."""
    J = T.J
    h = J["hand_r"]
    up = J["index_01_r"] - J["pinky_01_r"]; up /= np.linalg.norm(up)
    fg = J["middle_01_r"] - h; fg /= np.linalg.norm(fg)
    wd = fg - up * (fg @ up); wd /= np.linalg.norm(wd)
    fl = np.cross(wd, up)
    o = h + (J["middle_01_r"] - h) * .80 + fl * -.002
    P, F, C, M = [], [], [], []

    def quad(v, c, m):
        i = len(P)
        P.extend(v); C.extend([c] * 4 if np.isscalar(c) else c); M.append(m)
        F.extend([[i, i + 1, i + 2], [i, i + 2, i + 3]])
    at = lambda l, w, t: o + up * l + wd * w + fl * t
    ring = lambda l, b, e: [at(l, b, thick), at(l, b + (e - b) * .62, thick * .85), at(l, e, 0), at(l, b + (e - b) * .62, -thick * .85), at(l, b, -thick)]
    tone_ = [.55, .72, 2.1, .72, .55]
    for (l0, b0, e0), (l1, b1, e1) in zip(prof, prof[1:]):
        A, B = ring(l0, b0, e0), ring(l1, b1, e1)
        for k in range(5):
            j = (k + 1) % 5
            ca, cb = ((tone_[k], tone_[j]) if k in (1, 2) else (.60, .60))
            quad([A[k], A[j], B[j], B[k]], [ca, cb, cb, ca], 0)
    for l, r in ((prof[0], 1), (prof[-1], -1)):                                       # 밑동 막음
        A = ring(*l)
        quad([A[0], A[1], A[3], A[4]], .5, 0); quad([A[1], A[2], A[2], A[3]], .5, 0)
    g0, g1 = -.105, prof[0][0]                                                        # 자루와 막이, 자루 끝 쇠
    n = 8
    circ = lambda l, a, b: [at(l, a * np.cos(t), b * np.sin(t)) for t in np.arange(n) * 2 * np.pi / n]
    lath = [(g0 - .030, .006, .006, 0), (g0 - .024, .021, .017, 0), (g0, .021, .017, 0), (g0 + .002, .0155, .0125, 1)]
    lath += [(g0 + (g1 - g0) * k / 9, .0165 if k % 2 else .0145, .0135 if k % 2 else .0115, 1) for k in range(1, 9)]
    lath += [(g1 - .012, .0155, .0125, 1), (g1 - .010, .044, .014, 0), (g1 + .006, .044, .014, 0), (g1 + .008, .010, .006, 0)]
    for a, b in zip(lath, lath[1:]):
        A, B = circ(*a[:3]), circ(*b[:3])
        for k in range(n):
            quad([A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]], .8, b[3])
    P, F, C = np.array(P), np.array(F), np.array(C)
    e = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    vol = (e * P[F].mean(1)).sum() - (e.sum(0) @ o)
    if vol < 0:
        F, e = F[:, ::-1], -e
    N = np.zeros_like(P)
    for k in range(3):
        np.add.at(N, F[:, k], e)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    L = P - o
    U = np.c_[L @ wd, L @ up] / .30
    W = np.zeros((len(P), len(T.bones))); W[:, T.bones.index("hand_r")] = 1
    M = np.repeat(M, 2)
    for m, mat, col in ((0, "ppl_iron", tone(d)), (1, "ppl_leather", dye(wrap))):
        ids, inv = np.unique(F[M == m], return_inverse=True)
        T.add({"P": P[ids], "N": N[ids], "U": U[ids], "W": W[ids], "F": inv.reshape(-1, 3), "C": C[ids][:, None] * col, "K": np.zeros(len(ids)), "mat": mat, "still": True, "tool": True})


# 약탈단의 벌목칼(끝이 넓고 등이 곧다)과 노예 사냥꾼의 갈고리칼
CHOPPER = [(.075, -.016, .020), (.12, -.017, .022), (.13, -.018, .034), (.30, -.020, .036), (.48, -.020, .046), (.60, -.016, .056), (.66, -.008, .050), (.715, .014, .034), (.735, .026, .028)]
HOOKED = [(.080, -.020, .026), (.13, -.020, .030), (.14, -.024, .050), (.32, -.028, .054), (.50, -.030, .062), (.62, -.034, .072), (.70, -.046, .062), (.76, -.066, .034), (.79, -.090, -.004), (.785, -.100, -.074)]


def hug(T, parts, gap=.011):
    """옛 몸에 맞춰 지은 물건(그물·약병)을 새 몸의 옷 위에 붙인다: 두께는 두고 뜬 만큼만 옮긴다."""
    from mathutils import Vector
    from scipy.spatial import cKDTree
    b = merge([q | {"mat": ""} for q in T.parts if not q.get("tool") and q["mat"].startswith("ppl_") and q["mat"] not in ("ppl_gloves", "ppl_boots")])
    bv = tree(b)
    ix = {b: k for k, b in enumerate(T.bones)}
    held = [q for q in parts if q["W"][:, [ix["hand_l"], ix["hand_r"]]].sum() > .3 * len(q["P"])]
    parts = [q for q in parts if not any(q is h for h in held)]

    def off(P):
        G, D = np.zeros((len(P), 3)), np.zeros(len(P))
        for i, x in enumerate(P):
            c, m, _, _ = bv.find_nearest(Vector(x))
            G[i] = np.array(m)
            D[i] = (x - np.array(c)) @ G[i]
        return G, D
    mesh = [q for q in parts if q["W"][:, ix["spine_03"]].mean() < .75 and q["W"][:, ix["clavicle_l"]].mean() > .2]
    out = list(held)
    for q in parts:                                                                   # 굳은 물건은 통째로
        if not any(q is m for m in mesh):
            G, D = off(q["P"])
            v = G[np.argsort(D)[:max(4, len(D) // 8)]].mean(0)
            out.append(q | {"P": q["P"] - v / np.linalg.norm(v) * (D.min() - gap)})
    if mesh:                                                                          # 그물은 몸을 따라 늘어진다
        A = np.concatenate([q["P"] for q in mesh])
        G, D = off(A)
        kd = cKDTree(A)
        for q in mesh:
            P = q["P"].copy()
            for i, idx in enumerate(kd.query_ball_point(P, .045)):
                P[i] -= G[idx].mean(0) * (np.min(D[idx]) - gap)
            out.append(q | {"P": P})
    return out


def off_palm(T, parts, bone="hand_l", by=.030):
    """왼손에 받쳐 든 기록판을 손바닥에서 떼어 손가락이 판을 뚫지 않게."""
    k = T.bones.index(bone)
    own = [q for q in parts if q["W"][:, k].mean() > .9]
    A = np.concatenate([q["P"] for q in own])
    _, _, v = np.linalg.svd(A - A.mean(0), full_matrices=False)
    n = v[2] * np.sign((A.mean(0) - T.J[bone]) @ v[2])
    return [q | {"P": q["P"] + n * by} if any(q is o for o in own) else q for q in parts]


def clerk_kit(T):
    neck_scarf(T, "levy_scarf", [q for q in T.parts if q["mat"] in ("ppl_blouse", "ppl_dress")])
    T.parts += off_palm(T, T.kept)


def clerk(T):
    T.gloves = "hide_d"
    return p.coat_f(T, COAT, UNDER, "soot", 5, hem=.30)


def raider(T, c, scarf, bottom="soot"):
    """룬을 캐 팔려고 폐허를 터는 무리: 저고리 위에 가죽 가슴판, 주워 붙인 쇠 어깨 하나."""
    top = p.tunic_belt(T, c, bottom, 1, pouch=2)
    f = lambda P: np.minimum.reduce([1.43 - P[:, 2] - .5 * np.clip(np.abs(P[:, 0]) - .10, 0, 1), P[:, 2] - 1.06, .185 - np.abs(P[:, 0])])
    q = panel(T, top, f, "hide_d", .012)
    strap(T, q, 1, "hide_r", gap=.012)
    T.gloves = "hide_d"
    return top


def raider_f(T, c, legs, tail):
    top = p.wrap_f(T, c, legs, tail, 1)
    f = lambda P: np.minimum.reduce([1.36 - P[:, 2] - .5 * np.clip(np.abs(P[:, 0]) - .08, 0, 1), P[:, 2] - 1.08, .165 - np.abs(P[:, 0])])
    strap(T, panel(T, top, f, "hide_d", .010), 1, "hide_r", gap=.010)
    T.gloves = "hide_d"
    return top


def cloth(T):
    return [q for q in T.parts if q["mat"] in ("ppl_tunic", "ppl_wrap", "ppl_hood", "ppl_cape")]


def raider_kit(T, scarf, sides="l", over_nose=True, cap=None):
    if cap:
        wrapped(T, *cap)
    neck_scarf(T, scarf, cloth(T))
    if over_nose:
        mask(T, scarf)
    for s in sides:
        shoulder(T, s, 3, "rusty", 1.05)
    bracer(T, "l", "rusty")
    bracer(T, "r", "hide", mat="ppl_leather")
    greave(T, "r", "rusty")
    blade(T, CHOPPER, d="iron")
    T.parts += T.kept


def neck_scarf(T, d, base):
    """목에 두툼하게 두른 천."""
    n = T.J["neck_01"]
    c = n * .75 + T.J["Head"] * .25
    m, k = 40, 9
    P, C = [], []
    bv = tree(merge([q | {"mat": ""} for q in [T.face] + base]))
    for i in range(k):
        t = i / (k - 1)
        for j in range(m):
            a = 2 * np.pi * j / m
            z = .048 - .118 * t + .012 * np.cos(a) * (t - .5)
            r = .078 + .046 * t + .018 * np.sin(np.pi * t)
            f = .0075 * np.sin(t * 13 + 1.6 * np.sin(a + .5) + a) + .003 * np.sin(a * 5 + t * 9)
            P.append(c + [np.sin(a) * (r + f) * 1.06, -np.cos(a) * (r + f), z]); C.append(.92 + f * 34)
    V = np.array(P)
    F = np.array([[i * m + j, (i + 1) * m + (j + 1) % m, i * m + (j + 1) % m] for i in range(k - 1) for j in range(m)] + [[i * m + j, (i + 1) * m + j, (i + 1) * m + (j + 1) % m] for i in range(k - 1) for j in range(m)])
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (e * (V[F].mean(1) - c)).sum() < 0:
        F, e = F[:, ::-1], -e
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, F[:, i], e)
    b = merge([q | {"mat": ""} for q in base])
    W = p.settle(b, tree(b), V)[2]
    W[:m * 3] = W[:m * 3] * .4
    W[:m * 3, T.bones.index("neck_01")] += .6
    q = {"P": V, "N": N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9), "U": np.c_[.42 + .16 * np.tile(np.arange(m) / m, k), .08 + np.repeat(np.arange(k), m) * .016], "W": W, "F": F, "C": np.array(C)[:, None] * dye(d), "K": np.zeros(len(V)), "mat": "ppl_tunic"}
    q = over(q, base + [T.face], .008)
    return T.add(q | {"still": True})


def slaver(T, c="walnut"):
    """사람을 팔고 부리는 덩치: 두꺼운 가죽 앞치마에 쇠사슬을 걸고 짐승 털을 둘렀다."""
    top = p.smith(T, c, "soot")
    back_skirt(T, c, top)
    T.gloves = "hide_d"
    return top


def back_skirt(T, c, top, zb=1.03, hem=.44):
    q = over(cinch(T, skirt(T, T.piece("robe"), c, (66, 181), zb + .008, hem, .010, flare=.02), zb, T.piece("vest"), .012), [top], .010)
    T.add(q)
    T.hem(q, 1, .034)


def slaver_kit(T, cap=None):
    base = [q for q in T.parts if q["mat"] in ("ppl_tunic", "ppl_leather")]
    bulk(T, {"spine_01": 1.16, "spine_02": 1.18, "spine_03": 1.14, "pelvis": 1.10, "clavicle": 1.10, "upperarm": 1.24, "lowerarm": 1.20, "thigh": 1.12, "calf": 1.12, "neck_01": 1.12})
    shoulder(T, "r", 3, "iron", 1.25)
    for s in "lr":
        bracer(T, s, "iron", .28, .90, bands=2, fat=1.22)
        greave(T, s, "dark")
    fur(T, base)
    if cap:
        neck_scarf(T, "soot", cloth(T))
        wrapped(T, *cap)
    blade(T, HOOKED, .0085, d="dark")
    T.parts += T.kept


def xbow(T, c, hood=False):
    """석궁잡이: 두건을 눌러쓰거나 긴 겉옷을 걸치고 화살통을 멨다."""
    top = p.hooded(T, c, c, 1, long=False, c3="umber") if hood else coat_long(T, c, "ash", "soot", 1, hem=.30, pouch=1)
    T.gloves = "hide_d"
    return top


def xbow_kit(T, scarf, cap=None):
    if cap:
        wrapped(T, *cap)
    mask(T, scarf)
    if cap:
        neck_scarf(T, scarf, cloth(T))
    T.parts += T.kept


## ───────── 여섯째 징발군 ─────────
COAT, UNDER = "levy_wool", "levy_under"
p.DYE.update({COAT: "2f3d4c", UNDER: "5a4a3a", "levy_scarf": "8c6a34", "levy_mask": "33343a"})


def levy_coat(T, **k):
    T.gloves = "hide_d"
    return coat_long(T, COAT, UNDER, "soot", 5, hem=.32, d="levy_scarf", **k)


def drawer(T):
    top = p.smith(T, COAT, "soot")
    back_skirt(T, COAT, top, hem=.36)
    T.gloves = "hide_d"
    return top


def levy_kit(T, plates=True, sides="lr", brim=.205, thigh=True, face=None, helmet=True, cap=None, loose=False):
    if cap:
        wrapped(T, *cap)
    if plates:
        cuirass(T)
    for s in sides:
        shoulder(T, s, 3 if plates else 2)
    for s in "lr":
        bracer(T, s)
        greave(T, s)
    if thigh:
        tassets(T)
    neck_scarf(T, face or "levy_scarf", [q for q in T.parts if q["mat"] in ("ppl_tunic",)])
    if face:
        mask(T, face)
    if helmet:
        helm(T, brim)
    T.parts += hug(T, T.kept) if loose else T.kept


ANY = lambda *f: lambda m, s, R: any(g(m, s, R) for g in f)
hip_lamp = lambda m, s, R: m == "levy_dark" and share(s, "pelvis") > .9 and R[:, 0].max() < -.08
net = lambda m, s, R: abs(s.get("spine_03", 0) - .7) < .02 and s.get("clavicle_l", 0) > .2
satchel = lambda m, s, R: share(s, "pelvis") > .95 and m in ("foe_leather", "levy_dark", "levy_paper") and R[:, 0].max() < -.2
loot = lambda m, s, R: m == "crystal_light"
chain = lambda m, s, R: m == "boss_iron" and share(s, "spine_02", "pelvis") > .9 and np.ptp(R[:, 1]) < .09 and np.ptp(R[:, 0]) < .08
quiver = lambda m, s, R: m.startswith("boss") and s.get("spine_03", 0) > .95 and R[:, 2].max() < -.155 and R[:, 0].max() < .13 and np.ptp(R[:, 1]) < .6 and not (np.ptp(R[:, 1]) > .13 and len(R) < 40 and np.ptp(R[:, 1]) < .4)

# 몸 → [성별, 남길 옛 것, [(이름, 머리, 옷 짓기, 마무리), …]]
FOES = {
    "raider_mh": ["m", loot, [
        ("e_raider_a", "Medical_Male_02", lambda T: raider(T, "umber", "rust"), lambda T: raider_kit(T, "rust")),
        ("e_raider_b", "Male_Adult_21", lambda T: raider(T, "ash", "soot", "umber"), lambda T: raider_kit(T, "ochre", "r", True, ("wrap", "soot"))),
        ("e_raider_c", "Medical_Male_04", lambda T: raider(T, "walnut", "madder"), lambda T: raider_kit(T, "madder", "lr", False)),
        ("e_raider_f", "Military_Female_01", lambda T: raider_f(T, "ash", "soot", "rust"), lambda T: raider_kit(T, "madder", "l"), "f")]],
    "slaver_mh": ["m", ANY(loot, chain), [
        ("e_slaver_a", "Male_Adult_19", lambda T: slaver(T), lambda T: slaver_kit(T, ("wrap", "soot"))),
        ("e_slaver_b", "Male_Adult_05", lambda T: slaver(T, "soot"), slaver_kit)]],
    "foe_xbow": ["m", ANY(in_hand, quiver), [
        ("e_xbow_a", "Male_Adult_07", lambda T: xbow(T, "moss", True), lambda T: xbow_kit(T, "umber")),
        ("e_xbow_b", "Male_Adult_19", lambda T: xbow(T, "umber"), lambda T: xbow_kit(T, "moss", ("veil", "moss")))]],
    "foe_levy_shield": ["m", ANY(in_hand, hip_lamp), [
        ("e_shield_a", "Medical_Male_05", levy_coat, lambda T: levy_kit(T, face="levy_mask")),
        ("e_shield_b", "Construction_Male_04", levy_coat, levy_kit),
        ("e_shield_c", "Male_Adult_05", levy_coat, levy_kit)]],
    "foe_levy_bow": ["m", ANY(in_hand, on_back, hip_lamp), [
        ("e_bow_a", "Medical_Male_04", levy_coat, lambda T: levy_kit(T, sides="l", brim=.175)),
        ("e_bow_b", "Construction_Male_03", levy_coat, lambda T: levy_kit(T, sides="l", brim=.175))]],
    "foe_levy_catch": ["m", ANY(in_hand, net, hip_lamp), [
        ("e_catch_a", "Medical_Male_02", levy_coat, lambda T: levy_kit(T, False, "r", .175, loose=True)),
        ("e_catch_b", "Male_Adult_07", levy_coat, lambda T: levy_kit(T, False, "r", .175, loose=True, face="levy_mask"))]],
    "foe_levy_draw": ["m", ANY(in_hand, on_back), [
        ("e_draw_a", "Medical_Male_05", drawer, lambda T: levy_kit(T, False, "", thigh=False, face="levy_mask", helmet=False, cap=("veil", "levy_mask")))]],
    "foe_levy_chief": ["m", ANY(in_hand, on_back, lambda m, s, R: s.get("spine_03", 0) > .99 and R[:, 1].max() > 1.6, hip_lamp), [
        ("e_chief_a", "Male_Adult_05", levy_coat, lambda T: levy_kit(T, brim=.235)),
        ("e_chief_b", "Medical_Male_03", levy_coat, lambda T: levy_kit(T, brim=.235))]],
    "foe_levy_clerk": ["f", ANY(in_hand, satchel), [
        ("e_clerk_a", "Medical_Female_02", clerk, clerk_kit, "f")]],
}
CANON = {"m": "Male_Adult_11", "f": "Female_Adult_08"}


def build(src, old, chars, only):
    out = chars + "/people"
    for body, (sex, keep, faces) in FOES.items():
        if not any(n == body or n in [f[0] for f in faces] for n in only):
            continue
        sk = p.skeleton(f"{old}/{body}.glb")
        bones = [n for n in sk["names"] if n not in ("root", "neutral_bone") and not n.startswith("skirt") and "leaf" not in n]
        done = None
        for i, (name, head, wear, kit, *who) in enumerate(faces):
            if not (body in only or name in only):
                continue
            g = who[0] if who else sex
            if g != done:                                                       # 남녀는 기준 몸이 다르다
                p.Avatar.cache.clear()
                T = p.Tailor(src, out, bones, CANON[g], set(p.CLOTH))
                C, binds = p.bind(sk, bones, T.J)
                T.kept = old_parts(f"{old}/{body}.glb", bones, C, keep)
                done = g
            p.one(T, sk, binds, out, name, (head, wear), g, lambda T, k=kit: (k(T), dim_boots(T)), f"{chars}/{body}.glb" if i == 0 else None, borrow(f"{old}/{body}.glb") if i == 0 else lambda g: None)


if __name__ == "__main__":
    src, old, chars, what = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:] or ["all"]
    if what == ["all"]:
        import subprocess
        names = list(FOES)
        jobs = [subprocess.Popen([sys.executable, __file__, src, old, chars, *a]) for a in [["sheets"]] + [names[i::3] for i in range(3)]]
        if any([j.wait() for j in jobs]):
            sys.exit(1)
        p.import_notes(chars + "/people")
    elif what == ["sheets"]:
        p.iron_sheet(chars + "/people")
        p.fur_sheet(chars + "/people")
        p.import_notes(chars + "/people")
    else:
        build(src, old, chars, what)
        p.import_notes(chars + "/people")
