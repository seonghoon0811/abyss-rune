"""마을 사람 새 몸(12-24, 「찰흙 덩어리」「다 똑같은 주둥이」) — 바탕을 사람이 만든 인물로 바꾼다.

바탕: Microsoft Rocketbox Avatar Library(MIT, github.com/microsoft/Microsoft-Rocketbox).
  1) people_grab.py 가 FBX → npz (Blender 좌표, m)
  2) 이 파일이 머리(누구) + 옷 조각(누구의 윗옷·소매·바지·신)을 골라 한 사람으로 묶고, 천마다 물들일 자리를 나눈다.
  3) 정점은 원래의 A자세 그대로 두고, 뼈마다 「원래 관절 → 우리 관절」 변환을 스킨의 역묶음 행렬에 넣는다.
     (자세를 구워 옮기면 어깨가 두 번 굽어 찌그러진다)
쓰기: python people.py <npz 폴더> <나갈 폴더> [사람 이름 …]
"""
import json, os, struct, sys, glob
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
CHARS = os.path.join(HERE, "../../assets/characters")
FINGER = {"0": "thumb", "1": "index", "2": "middle", "3": "ring", "4": "pinky"}


def ours(rb):
    """Rocketbox 뼈 이름 → 우리 뼈 이름(얼굴 뼈는 모두 머리로)."""
    n = rb.replace("Bip01 ", "").replace("Bip02 ", "")
    fixed = {"Pelvis": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03", "Neck": "neck_01", "Head": "Head"}
    if n in fixed:
        return fixed[n]
    if n[:2] in ("L ", "R "):
        s, m = "_" + n[0].lower(), n[2:]
        limb = {"Clavicle": "clavicle", "UpperArm": "upperarm", "Forearm": "lowerarm", "Hand": "hand", "Thigh": "thigh", "Calf": "calf", "Foot": "foot", "Toe0": "ball"}
        if m in limb:
            return limb[m] + s
        if m.startswith("Finger"):
            d = m[6:]
            return "%s_0%d%s" % (FINGER[d[0]], int(d[1]) + 1 if len(d) > 1 else 1, s)
    return "Head"


def read_glb(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n])


def skeleton(path):
    """우리 뼈대: 이름, 부모, 국소 변환(노드 그대로), 온 자리 행렬(glTF 좌표)."""
    g = read_glb(path)
    joints = g["skins"][0]["joints"]
    parent = {c: i for i, n in enumerate(g["nodes"]) for c in n.get("children", [])}

    def local(n):
        m = np.eye(4)
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                              [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                              [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(n.get("scale", [1, 1, 1]))
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return m

    def world(i):
        m = local(g["nodes"][i])
        return world(parent[i]) @ m if i in parent else m
    names = [g["nodes"][i]["name"] for i in joints]
    return {"g": g, "names": names, "world": {n: world(i) for n, i in zip(names, joints)}, "joints": joints, "parent": parent}


Z2Y = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)      # Blender(z 위) → glTF(y 위)


def turn(a, b):
    """a 방향을 b 방향으로 보내는 가장 짧은 회전."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def stretch(axis, along, across):
    a = axis / np.linalg.norm(axis)
    return across * np.eye(3) + (along - across) * np.outer(a, a)


def frame(d, r):
    d = d / np.linalg.norm(d)
    r = r - d * (r @ d)
    r = r / np.linalg.norm(r)
    return np.c_[d, r, np.cross(d, r)]


CHAIN = {"clavicle": "upperarm", "upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}


def carry(Ja, Jb, g=None, head=1.0):
    """관절 자리 묶음 a → b 로 옮기는 뼈별 3×4(Blender 좌표). 길이는 뼈 방향으로만 늘리고 굵기는 g배."""
    if g is None:
        g = Jb["Head"][2] / Ja["Head"][2]
    out = {}
    for n in Ja:
        A = None
        base, side = (n[:-2], n[-2:]) if n[-2:] in ("_l", "_r") else (n, "")
        if base in CHAIN:
            c = CHAIN[base] + side
            da, db = Ja[c] - Ja[n], Jb[c] - Jb[n]
            R = turn(da, db)
            if base == "lowerarm":        # 손이 도는 몫의 반을 팔뚝이 나눈다
                h = hand_turn(Ja, Jb, side)
                f = lambda M: M @ (da / np.linalg.norm(da))
                ref = np.array([0, 0, 1.0])
                x = R @ ref
                y = h @ ref
                d = db / np.linalg.norm(db)
                x, y = x - d * (x @ d), y - d * (y @ d)
                ang = np.arctan2(np.cross(x, y) @ d, x @ y) * 0.5
                K = np.array([[0, -d[2], d[1]], [d[2], 0, -d[0]], [-d[1], d[0], 0]])
                R = (np.eye(3) + np.sin(ang) * K + (1 - np.cos(ang)) * K @ K) @ R
            A = R @ stretch(da, np.linalg.norm(db) / np.linalg.norm(da), g)
        elif base == "hand" or base[:-3] in ("thumb", "index", "middle", "ring", "pinky"):
            A = hand_turn(Ja, Jb, side) * g
        elif base in ("foot", "ball"):
            s = Jb["foot" + side][2] / Ja["foot" + side][2]
            A = np.diag([g, g, s])
        elif base == "Head":
            A = np.eye(3) * g * head
        else:
            nxt = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01", "neck_01": "Head"}[n]
            A = np.diag([g, g, (Jb[nxt][2] - Jb[n][2]) / (Ja[nxt][2] - Ja[n][2])])
        t = Jb[n] - A @ Ja[n]
        if base == "ball":                # 발바닥은 바닥에
            t[2] = 0.0
        if base == "foot":
            t[2] = 0.0
        out[n] = np.c_[A, t]
    return out


def hand_turn(Ja, Jb, side):
    f = lambda J: frame(J["middle_01" + side] - J["hand" + side], J["index_01" + side] - J["pinky_01" + side])
    return f(Jb) @ f(Ja).T


def smooth(A, W, names, P):
    M = np.stack([A[n] for n in names])
    return np.einsum("vb,bij,vj->vi", W, M, np.c_[P, np.ones(len(P))])


class Avatar:
    """npz 하나. 뼈는 우리 이름으로 모으고, 삼각형마다 갈래(hand·feet·legs·sleeve·torso·head·hair·…)를 매긴다."""
    cache = {}

    def __init__(self, src, name, bones):
        d = np.load(f"{src}/{name}.npz", allow_pickle=True)
        self.name, self.tex = name, str(d["tex"])
        self.P, self.N, self.U, self.F, self.M = d["P"], d["N"], d["U"], d["F"], d["M"]
        self.mats = [str(m) for m in d["mats"]]
        to = [ours(str(b)) for b in d["bones"]]
        self.W = np.zeros((len(self.P), len(bones)))
        for i, b in enumerate(to):
            self.W[:, bones.index(b)] += d["W"][:, i]
        self.W /= self.W.sum(1, keepdims=True) + 1e-9
        self.J = {}
        for b, j in zip(to, d["J"]):
            self.J.setdefault(b, j)
        self.J["Head"] = [j for b, j in zip(d["bones"], d["J"]) if str(b).endswith(" Head")][0]
        kind = lambda *k: self.W[:, [i for i, b in enumerate(bones) if any(b.startswith(x) for x in k)]].sum(1)
        score = np.stack([kind("pelvis", "spine", "clavicle", "neck", "Head"), kind("upperarm", "lowerarm"),
                          kind("hand", "thumb", "index", "middle", "ring", "pinky"), kind("thigh", "calf"), kind("foot", "ball")], 1)
        isl = self.islands()
        self.isl = isl
        self.cls = np.empty(len(self.F), object)
        tri = score[self.F].mean(1)
        for k in np.unique(isl):
            s = isl == k
            self.cls[s] = ["torso", "sleeve", "hand", "legs", "feet"][int(np.argmax(tri[s].sum(0)))]
        for i, m in enumerate(self.mats):
            if not m.endswith("_body") and m != "f204":
                self.cls[self.M == i] = m.split("_")[-1]

    def islands(self):
        """펼친 그림에서 이어진 조각 번호."""
        key = np.unique(np.round(np.c_[self.P * 5e3, self.U * 4096]).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
        p = np.arange(key.max() + 1)

        def find(a):
            while p[a] != a:
                p[a] = p[p[a]]
                a = p[a]
            return a
        for a, b, c in key[self.F]:
            ra, rb, rc = find(a), find(b), find(c)
            p[rb] = ra
            p[find(rc)] = ra
        return np.array([find(a) for a in key[self.F][:, 0]])

    def picture(self, part, what):
        # part = body | head | opacity …
        c = [f for f in glob.glob(self.tex + "/*") if f"_{part}_{what}." in f.lower().replace("_a_", "_")]
        if not c and part == "body":
            c = sorted(f for f in glob.glob(self.tex + "/*") if f.lower().endswith(f"_{what}.tga") or f"_body_{what}" in f.lower())
        return Image.open(c[0]) if c else None


## ───────── 옷 조각 ─────────
def rng(v, a, b):
    return (v >= a) & (v <= b)


def edge(u, a):
    """펼친 그림 양쪽 끝 a 안(좌우 짝)."""
    return (u < a) | (u > 1 - a)


# 이름: (누구, 고르기(cls, z가운데, z위끝, u, v), 천 갈래)
CLOTH = {
    "tunic": ("Male_Adult_15", lambda c, z, t, u, v: ((c == "torso") & ~((np.abs(u - .5) > .145) & rng(v, .235, .375))) | (c == "sleeve") | ((c == "legs") & rng(u, .305, .695)), "wool"),
    "robe": ("Male_Adult_19", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve", "legs"]), "wool"),
    "knit": ("Male_Adult_02", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve"]), "wool"),
    "hood": ("Male_Adult_18", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve"]), "wool"),
    "vest": ("Business_Male_04", lambda c, z, t, u, v: c == "torso", "wool"),
    "vest_arms": ("Business_Male_04", lambda c, z, t, u, v: c == "sleeve", "wool"),
    "jacket": ("Gardener_Male_01", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve"]), "wool"),
    "breeches": ("Gardener_Male_01", lambda c, z, t, u, v: (c == "legs") & (v > .67), "wool"),
    "wellies": ("Gardener_Male_01", lambda c, z, t, u, v: (c == "feet") | ((c == "legs") & (v < .67)), "hide"),
    "trews": ("Male_Adult_02", lambda c, z, t, u, v: c == "legs", "wool"),
    "boots": ("Military_Male_01", lambda c, z, t, u, v: (c == "feet") | ((c == "legs") & rng(v, .5, .56)), "hide"),
    "gloves": ("Military_Male_01", lambda c, z, t, u, v: c == "hand", "hide"),
    "gown": ("Female_Adult_06", lambda c, z, t, u, v: (c == "sleeve") | ((c == "legs") & rng(u, .275, .725)), "wool"),
    "trews_f": ("Female_Adult_06", lambda c, z, t, u, v: (c == "legs") & edge(u, .3), "wool"),
    "blouse": ("Female_Adult_15", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve"]), "wool"),
    "wrap": ("Female_Adult_14", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve"]) & ~(rng(u, .47, .53) & rng(v, .48, .57)), "wool"),
    "dress": ("Female_Adult_11", lambda c, z, t, u, v: np.isin(c, ["torso", "sleeve"]) & ~(rng(v, .615, .715) & edge(u, .31)) & ~(rng(u, .47, .53) & rng(v, .42, .50)), "wool"),
    "shoes_f": ("Female_Adult_14", lambda c, z, t, u, v: (c == "feet") | ((c == "legs") & (v > .8)), "hide"),
    "tall_f": ("Female_Adult_11", lambda c, z, t, u, v: (c == "feet") | ((c == "legs") & (v < .145)), "hide"),
    "cape": ("Female_Adult_10", lambda c, z, t, u, v: c == "torso", "wool"),
    "long": ("Female_Adult_10", lambda c, z, t, u, v: c == "legs", "wool"),
}
MID = 0.5       # 천 그림의 평균 밝기(선형) — 물들일 색은 이 값으로 나눠 꼭짓점 색에 넣는다


def srgb(c):
    c = np.asarray(c, float)
    return np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, None) ** (1 / 2.4) - .055)


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def hexc(h):
    return lin([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def paint_mask(U, F, size, grow=5):
    from PIL import ImageDraw
    im = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(im)
    q = np.c_[U[:, 0], 1 - U[:, 1]] * size
    for t in F:
        d.polygon([tuple(q[i]) for i in t], fill=255, outline=255)
    return im.filter(ImageFilter.MaxFilter(grow))


# 지금 시대 옷으로 읽히는 자리(골지 깃·단추 단·소매 줄무늬)를 곁의 민무늬 천으로 덮는다: (u0, v0, u1, v1, 가져올 du, dv)
PATCH = {
    "dress": [(.03, .500, .40, .548, 0, .052), (.60, .500, .97, .548, 0, .052), (.115, .42, .165, .60, .06, 0), (.835, .42, .885, .60, -.06, 0)],
    "hood": [(.484, .385, .522, .510, -.075, .01), (.340, .015, .372, .235, .034, 0), (.622, .015, .655, .235, -.034, 0)],
}
BAND = {"hood": [(.318, .0, .343, .32), (.650, .0, .678, .32), (.343, .0, .650, .050)]}               # 두건 얼굴 둘레: 골지 대신 짙은 가죽 단


PLAIN = {"wrap": (7, 1.25), "hood": (4.5, 1.2), "dress": (3.5, 1.1)}                                   # 뜨개·골지 무늬를 지우는 세기(1024칸 기준)와 남은 큰 주름을 키우는 배수


def plain(q, m, name, weave=0.0):
    """뜨개질 코를 뭉개고 큰 주름만 남긴 뒤 잔 올을 얹는다. m = 천이 있는 칸."""
    if name not in PLAIN:
        return q
    n = q.shape[0]
    s, deep = PLAIN[name][0] * n / 1024, PLAIN[name][1]
    k = np.exp(-2 * (np.pi * s) ** 2 * (np.fft.fftfreq(n)[:, None] ** 2 + np.fft.rfftfreq(n)[None] ** 2))
    blur = lambda a: np.fft.irfft2(np.fft.rfft2(a) * k, s=(n, n))
    w = blur(m.astype(float)) + 1e-4
    r = np.stack([blur(q[..., i] * m) / w for i in range(3)], -1)
    r = r[m].mean(0) + (r - r[m].mean(0)) * deep
    if weave:
        yy, xx = np.mgrid[0:n, 0:n]
        g = np.random.default_rng(5).normal(size=(2, n, n))
        r = r * (1 + weave * (np.sin(xx * np.pi / 2) * .5 + np.sin(yy * np.pi / 2) * .5 + .5 * (g[0] + np.roll(g[0], 1, 0) + np.roll(g[0], 2, 0)) / 1.7 + .5 * (g[1] + np.roll(g[1], 1, 1) + np.roll(g[1], 2, 1)) / 1.7))[..., None]
    return np.where(m[..., None], r, q)


def patched(q, name):
    q = q.astype(float)
    n = q.shape[0]
    for u0, v0, u1, v1, du, dv in PATCH.get(name, []):
        x0, y0, x1, y1 = (int(round(v * n)) for v in (u0, v0, u1, v1))
        dx, dy = int(du * n), int(dv * n)
        from_ = q[y0 + dy:y1 + dy, x0 + dx:x1 + dx].copy()
        e = 6
        w = np.minimum.outer(np.clip(np.minimum(np.arange(y1 - y0) + 1, np.arange(y1 - y0)[::-1] + 1) / e, 0, 1),
                             np.clip(np.minimum(np.arange(x1 - x0) + 1, np.arange(x1 - x0)[::-1] + 1) / e, 0, 1))[..., None]
        q[y0:y1, x0:x1] = q[y0:y1, x0:x1] * (1 - w) + from_ * w
    return q


def cloth_texture(av, name, tri, size, out):
    """현대 옷감의 색을 걷어 내고 주름·올·솔기만 남긴다(물은 사람마다 들인다)."""
    src = av.picture("body", "color").convert("RGB").resize((size, size), Image.LANCZOS)
    m = np.asarray(paint_mask(av.U, av.F[tri], size)) > 0
    a = lin(np.asarray(src) / 255.0)
    y = a @ [.2126, .7152, .0722]
    mean = np.exp(np.log(y[m] + 1e-4).mean())
    k = min(1.0, .75 + .25 * mean / .05) if mean < .05 else 1.0
    k *= 1.55 if name not in ("boots", "gloves", "shoes_f", "tall_f", "wellies") else 1.0      # 23m 거리에서도 주름이 읽히게 골을 깊게
    g = MID * np.clip(y / mean, 0, None) ** k
    g = np.where(g > .62, .62 + (1 - np.exp(-(g - .62) * 2.6)) / 2.6, g)      # 밝은 곳이 하얗게 날지 않게
    tint = a / (y[..., None] + 1e-4)
    base = tint[m].mean(0)
    hue = np.clip(tint / base, .75, 1.3) * .35 + .65                          # 원래 천의 얼룩은 조금 남긴다
    r = srgb(np.clip(g[..., None] * hue, 0, 1))
    r[~m] = srgb(MID)
    r = np.clip(plain(patched(r, name), m, name, .05), 0, 1)
    for u0, v0, u1, v1 in BAND.get(name, []):
        x0, y0, x1, y1 = (int(v * size) for v in (u0, v0, u1, v1))
        r[y0:y1, x0:x1] = .30 + .06 * (r[y0:y1, x0:x1] - r[y0:y1, x0:x1].mean())
    Image.fromarray((r * 255).astype(np.uint8)).save(f"{out}/ppl_{name}_diff.jpg", quality=90)
    n = av.picture("body", "normal")
    if n is not None:
        n = n.convert("RGB").resize((size, size), Image.LANCZOS)
        q = np.asarray(n).copy()
        q[~m] = (128, 128, 255)
        q = np.clip(plain(patched(q, name), m, name), 0, 255).astype(np.uint8)
        for u0, v0, u1, v1 in BAND.get(name, []):
            q[int(v0 * size):int(v1 * size), int(u0 * size):int(u1 * size)] = (128, 128, 255)
        Image.fromarray(q).save(f"{out}/ppl_{name}_nor.jpg", quality=92)


## ───────── 한 사람 ─────────
def corners(av, tri, bones, Jc, dye=(1, 1, 1), mat="", grow=0.0):
    """고른 삼각형을 기준 A자세(Jc)로 옮겨 낸다."""
    ids, inv = np.unique(av.F[tri], return_inverse=True)
    A = carry(av.J, Jc)
    W = av.W[ids]
    P = smooth(A, W, bones, av.P[ids]) + av.N[ids] * grow
    return {"P": P, "N": av.N[ids], "U": np.c_[av.U[ids][:, 0], 1 - av.U[ids][:, 1]], "W": W, "F": inv.reshape(-1, 3),
            "C": np.tile(np.clip(np.asarray(dye, float), 0, 1), (len(ids), 1)), "K": np.zeros(len(ids)), "mat": mat}


def neck_tuck(p, Jc, deep=.05):
    """목 아래 끝을 옷깃 속으로 더 내려 깃 틈으로 속이 비어 보이지 않게."""
    key = np.unique(np.round(p["P"] * 5e3).astype(int), axis=0, return_inverse=True)[1].reshape(-1)
    e = {}
    for t in p["F"]:
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            k = tuple(sorted((key[a], key[b])))
            e.setdefault(k, []).append((a, b))
    lim = Jc["Head"][2] - .02
    P, N, U, W, C, K, F = [list(p[k]) for k in KEYS] + [list(p["F"])]
    made = {}

    def low(i):
        if i not in made:
            q = p["P"][i].copy()
            c = np.array([0, Jc["neck_01"][1]])
            q[:2] = c + (q[:2] - c) * .94
            q[2] -= deep
            made[i] = len(P)
            P.append(q); N.append(p["N"][i]); U.append(p["U"][i]); W.append(p["W"][i]); C.append(p["C"][i]); K.append(0.0)
        return made[i]
    for k, v in e.items():
        if len(v) == 1:
            a, b = v[0]
            if max(p["P"][a][2], p["P"][b][2]) < lim:
                la, lb = low(a), low(b)
                F += [[b, a, la], [b, la, lb]]
    for k, x in zip(KEYS + ("F",), (P, N, U, W, C, K, F)):
        p[k] = np.array(x)
    return p


def slice_at(parts, z):
    """높이 z의 평면이 옷과 만나는 점들(팔은 뺌)."""
    q = []
    for p in parts:
        t = p["P"][p["F"]]
        for a, b in ((0, 1), (1, 2), (2, 0)):
            u, v = t[:, a], t[:, b]
            s = (u[:, 2] - z) * (v[:, 2] - z) < 0
            k = ((z - u[s, 2]) / (v[s, 2] - u[s, 2]))[:, None]
            q.append(u[s] + (v[s] - u[s]) * k)
    q = np.concatenate(q)
    return q[np.abs(q[:, 0]) < .26][:, :2]


def outline(parts, z, half, n=64):
    """높이 z 언저리의 몸 둘레: (가운데, 각도, 볼록한 바깥 반지름)."""
    P = np.concatenate([slice_at(parts, z + d) for d in (-half, 0, half)])
    c = np.array([0, (P[:, 1].min() + P[:, 1].max()) / 2])
    th = np.linspace(-np.pi, np.pi, n, endpoint=False)
    s = ((P - c) @ np.c_[np.sin(th), -np.cos(th)].T).max(0)                    # 볼록 껍데기의 지지 함수
    d = np.cos(th[:, None] - th[None])
    return c, th, np.where(d > .05, s[None] / np.maximum(d, .05), 1e3).min(1)


## ───────── 옷 자르기·덧입기·단 두르기 ─────────
KEYS = ("P", "N", "U", "W", "C", "K")     # 자리·겉 방향·그림 자리·뼈 무게·색·가위로 자른 끝인가


def merge(ps, mat=None):
    o, F = 0, []
    for p in ps:
        F.append(p["F"] + o)
        o += len(p["P"])
    r = {k: np.concatenate([p[k] for p in ps]) for k in KEYS}
    return r | {"F": np.concatenate(F), "mat": mat or ps[0]["mat"]}


def clip(p, f):
    """f(P) > 0 인 쪽만 남긴다. 걸친 삼각형은 선에 맞춰 새 점을 낸다(가위로 자른 끝)."""
    v = f(p["P"]) if callable(f) else f
    v = np.where(np.abs(v) < 1e-7, 1e-7, v)
    ch = {k: list(p[k]) for k in KEYS}
    made, F = {}, []

    def cut(a, b):
        k = (a, b) if a < b else (b, a)
        if k not in made:
            t = v[k[0]] / (v[k[0]] - v[k[1]])
            made[k] = len(ch["P"])
            for n, c in ch.items():
                c.append(1.0 if n == "K" else c[k[0]] * (1 - t) + c[k[1]] * t)
        return made[k]
    s = v[p["F"]] > 0
    F += p["F"][s.all(1)].tolist()
    for t, q in zip(p["F"][s.any(1) & ~s.all(1)], s[s.any(1) & ~s.all(1)]):
        out = []
        for i in range(3):
            a, b = t[i], t[(i + 1) % 3]
            if q[i]:
                out.append(a)
            if q[i] != q[(i + 1) % 3]:
                out.append(cut(a, b))
        F += [[out[0], out[j], out[j + 1]] for j in range(1, len(out) - 1)]
    F = np.array(F, int).reshape(-1, 3)
    ids, inv = np.unique(F, return_inverse=True)
    r = {k: np.array(c)[ids] for k, c in ch.items()}
    return r | {"F": inv.reshape(-1, 3), "mat": p["mat"]}


def finer(p, longest=.05):
    """긴 삼각형을 반으로 갈라 자른 선이 매끈하게."""
    for _ in range(4):
        e = p["P"][p["F"]]
        L = np.stack([np.linalg.norm(e[:, i] - e[:, (i + 1) % 3], axis=1) for i in range(3)], 1)
        key = weld(p["P"])
        E = np.stack([np.sort(np.c_[key[p["F"][:, i]], key[p["F"][:, (i + 1) % 3]]], 1) for i in range(3)], 1)
        if (L > longest).sum() == 0:
            break
        ch = {k: list(p[k]) for k in KEYS}
        made, F = {}, []

        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in made:
                made[k] = len(ch["P"])
                for c in ch.values():
                    c.append((c[a] + c[b]) / 2)
            return made[k]
        for t, l in zip(p["F"], L > longest):
            m = [mid(t[i], t[(i + 1) % 3]) if l[i] else None for i in range(3)]
            n = sum(l)
            if n == 0:
                F.append(list(t))
            elif n == 3:
                F += [[t[0], m[0], m[2]], [m[0], t[1], m[1]], [m[2], m[1], t[2]], m]
            elif n == 1:
                i = int(np.argmax(l))
                a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
                F += [[a, m[i], c], [m[i], b, c]]
            else:
                i = int(np.argmin(l))
                a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
                x, y = m[(i + 1) % 3], m[(i + 2) % 3]
                F += [[a, b, x], [a, x, y], [y, x, c]]
        p = {k: np.array(c) for k, c in ch.items()} | {"F": np.array(F), "mat": p["mat"]}
        p["N"] /= np.linalg.norm(p["N"], axis=1, keepdims=True) + 1e-9
    return p


def weld(P, s=4e3):
    return np.unique(np.round(P * s).astype(int), axis=0, return_inverse=True)[1].reshape(-1)


def grown(p, d):
    """그림 이음매가 벌어지지 않게 한자리 점끼리 같은 쪽으로 d만큼 부풀린다."""
    k = weld(p["P"])
    n = np.zeros((k.max() + 1, 3))
    np.add.at(n, k, p["N"])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    d = d(p["P"])[:, None] if callable(d) else d
    return p | {"P": p["P"] + n[k] * d}


def dyed(p, dye, mat=None):
    return p | {"C": np.tile(np.asarray(dye, float), (len(p["P"]), 1)), "mat": mat or p["mat"]}


def tree(p):
    import bpy  # noqa: F401 (mathutils를 싣는다)
    from mathutils.bvhtree import BVHTree
    return BVHTree.FromPolygons(p["P"].tolist(), p["F"].tolist())


def settle(p, bv, q):
    """점 q에서 옷 위 가장 가까운 자리: (자리, 겉 방향, 뼈 무게)."""
    from mathutils import Vector
    o, n, w = [], [], []
    for x in q:
        c, _, i, _ = bv.find_nearest(Vector(x))
        t = p["F"][i]
        a, b, d = p["P"][t]
        c = np.array(c)
        m = np.linalg.lstsq(np.stack([a, b, d], 1), c, rcond=None)[0].clip(0, 1)
        m /= m.sum() + 1e-9
        o.append(c); n.append(m @ p["N"][t]); w.append(m @ p["W"][t])
    n = np.array(n)
    return np.array(o), n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9), np.array(w)


def rims(p, where=None):
    """열린 가장자리를 이은 선들: [(점 번호 줄, 안쪽 방향, 닫힘)]."""
    k = weld(p["P"])
    e = {}
    for t in p["F"]:
        for i in range(3):
            a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
            if k[a] != k[b]:
                e.setdefault((min(k[a], k[b]), max(k[a], k[b])), []).append((a, b, c))
    nxt = {}
    for v in e.values():
        if len(v) == 1:
            a, b, c = v[0]
            if min(p["K"][a], p["K"][b]) > .99 if where is None else where((p["P"][a] + p["P"][b]) / 2):
                nxt.setdefault(k[a], []).append((a, b, c))
    out = []
    ends = {k[x[1]] for v in nxt.values() for x in v}
    while nxt:
        s = next((q for q in nxt if q not in ends), next(iter(nxt)))
        line, inn, at = [], [], s
        while at in nxt:
            a, b, c = nxt[at].pop()
            if not nxt[at]:
                del nxt[at]
            u = p["P"][b] - p["P"][a]
            d = p["P"][c] - p["P"][a]
            d = d - u * (d @ u) / (u @ u)
            line.append(a); inn.append(d / (np.linalg.norm(d) + 1e-9))
            at, last = k[b], b
        closed = at == s
        if not closed:
            line.append(last); inn.append(inn[-1])
        if len(line) > 3:
            out.append((line, np.array(inn), closed))
    return out


ROWS = 8


def trim(p, row, wide, dye=(1, 1, 1), lift=.0035, where=None, mat="ppl_trim", least=.12):
    """옷 끝을 따라 도는 단(두께 있음). row = 단 그림의 줄."""
    bv = tree(p)
    parts = []
    for line, inn, closed in rims(p, where):
        P = p["P"][line]
        if closed:
            P, inn, line = np.r_[P, P[:1]], np.r_[inn, inn[:1]], line + line[:1]
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        if s[-1] < least:
            continue
        n = max(4, int(s[-1] / .022))
        t = np.linspace(0, s[-1], n + 1)
        at = lambda a: np.stack([np.interp(t, s, a[:, i]) for i in range(a.shape[1])], 1)
        e, d = at(P), at(inn)
        for _ in range(3):                                                    # 안쪽 방향을 고르게
            q = np.r_[d[-2:-1] if closed else d[:1], d, d[1:2] if closed else d[-1:]]
            d = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        rows = [settle(p, bv, e + d * wide * f) for f in (0, .5, 1)]
        e0, n0, w0 = rows[0]
        S = [(e - n0 * .004, -d * .6 - n0 * .4, w0, 0), (e - d * .002 + n0 * lift, n0 - d * .5, w0, .06)]
        for (c, nn, w), f in zip(rows[1:], (.5, 1)):
            S.append((c + nn * lift, nn, w, .06 + .9 * f))
        c, nn, w = rows[2]
        S.append((c + d * .001 - nn * .001, nn + d, w, 1))
        m = len(S)
        L = round(s[-1] / (wide * ROWS)) or s[-1] / (wide * ROWS)
        u = t / s[-1] * (L if closed else s[-1] / (wide * ROWS))
        Q = np.stack([x[0] for x in S], 1).reshape(-1, 3)
        N = np.stack([x[1] for x in S], 1).reshape(-1, 3)
        W = np.stack([x[2] for x in S], 1).reshape(-1, p["W"].shape[1])
        U = np.stack([np.c_[u, np.full(len(u), (row + .03 + .94 * x[3]) / ROWS)] for x in S], 1).reshape(-1, 2)
        F = []
        for i in range(n):
            for j in range(m - 1):
                a, b = i * m + j, (i + 1) * m + j
                F += [[a, b, b + 1], [a, b + 1, a + 1]]
        F = np.array(F)
        g = np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]])
        if (g * N[F[:, 0]]).sum() < 0:
            F = F[:, ::-1]
        parts.append({"P": Q, "N": N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9), "U": U, "W": W, "F": F, "C": np.tile(dye, (len(Q), 1)), "K": np.zeros(len(Q)), "mat": mat})
    return merge(parts) if parts else None


def over(p, bases, gap):
    """p가 아래옷(bases)보다 적어도 gap만큼 밖에 놓이게 밀어낸다."""
    from mathutils import Vector
    b = merge([q | {"mat": ""} for q in bases])
    bv = tree(b)
    k = weld(p["P"])
    _, first = np.unique(k, return_index=True)
    push = np.zeros((len(first), 3))
    for j, i in enumerate(first):
        x = p["P"][i]
        c, _, f, dist = bv.find_nearest(Vector(x))
        if c is None or dist > .2:
            continue
        n = b["N"][b["F"][f]].mean(0)
        n /= np.linalg.norm(n) + 1e-9
        h = (x - np.array(c)) @ n
        if h < gap:
            push[j] = n * (gap - h)
    e = np.unique(np.sort(np.concatenate([k[p["F"][:, [0, 1]]], k[p["F"][:, [1, 2]]], k[p["F"][:, [2, 0]]]]), 1), axis=0)
    for _ in range(3):                                                        # 밀린 자리가 혹처럼 솟지 않게 둘레로 퍼뜨린다
        s_, c_ = np.zeros_like(push), np.zeros(len(push))
        for a, b_ in ((0, 1), (1, 0)):
            np.add.at(s_, e[:, a], push[e[:, b_]]); np.add.at(c_, e[:, a], 1)
        m = s_ / np.maximum(c_, 1)[:, None]
        push = np.where((np.linalg.norm(m, axis=1) > np.linalg.norm(push, axis=1))[:, None], m, push)
    return p | {"P": p["P"] + push[k]}


def outer(T, p, bases, gap):
    """몸통 둘레(팔 뺌)에서 바깥쪽으로 재어 아래옷보다 gap만큼 밖에 둔다. 가슴·배처럼 넓은 데가 뚫리지 않게."""
    from mathutils import Vector
    b = merge([q | {"mat": ""} for q in bases])
    b = b | {"F": b["F"][(np.abs(b["P"][b["F"]][:, :, 0]) < .23).all(1)]}
    bv = tree(b)
    k = weld(p["P"])
    _, first = np.unique(k, return_index=True)
    to = np.zeros((len(first), 3))
    for j, i in enumerate(first):
        x = p["P"][i]
        c = np.array([np.clip(x[0], -.09, .09), T.cy, x[2]])                    # 납작한 몸통이라 축이 아니라 가운데 띠에서 잰다
        d = x - c
        l = np.linalg.norm(d)
        if l < 1e-4 or abs(x[0]) > .23 or x[2] > 1.475:
            continue
        d /= l
        h = bv.ray_cast(Vector(c + d * .6), Vector(-d), .6)
        if h[0] is not None and .6 - h[3] + gap > l:
            to[j] = d * (.6 - h[3] + gap - l)
    return p | {"P": p["P"] + to[k]}


def cinch(T, p, z, body, gap=.006, up=.10, down=.24):
    """허리띠 자리에서 옷을 몸 둘레까지 조인다."""
    c, th, r = outline([body], z, .02)
    P = p["P"].copy()
    d = P[:, :2] - c
    q = np.hypot(d[:, 0], d[:, 1])
    a = np.arctan2(d[:, 0], -d[:, 1])
    R = np.interp(a, np.r_[th, np.pi], np.r_[r, r[0]]) + gap
    t = np.where(P[:, 2] < z, (z - P[:, 2]) / down, (P[:, 2] - z) / up).clip(0, 1)
    t = t * t * (3 - 2 * t)
    on = (np.abs(P[:, 0]) < .27) & (q > 1e-6)
    f = np.where(on, np.minimum(1, (R / np.maximum(q, 1e-6))) * (1 - t) + t, 1)
    P[:, :2] = c + d * f[:, None]
    return p | {"P": P}


def limb_uv(p, a, b, size=.35):
    """팔·다리를 감는 좌표(가죽 결용)."""
    ax = (b - a) / np.linalg.norm(b - a)
    e = np.cross(ax, [0, 1, 0]); e /= np.linalg.norm(e)
    g = np.cross(ax, e)
    q = p["P"] - a
    th = np.arctan2(q @ g, q @ e)
    return p | {"U": np.c_[th / (2 * np.pi) * .28 / size * 1, q @ ax / size]}


def shade(parts, n=40, far=.35):
    """겹친 자리의 그늘을 꼭짓점 색에 굽는다."""
    from mathutils import Vector
    al = merge(parts)
    bv = tree(al)
    r = np.random.default_rng(3)
    d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
    d = [Vector(x) for x in d]
    for p in parts:
        k = weld(p["P"])
        _, first = np.unique(k, return_index=True)
        a = np.ones(k.max() + 1)
        nn = np.zeros((k.max() + 1, 3)); np.add.at(nn, k, p["N"])
        nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
        for j, i in enumerate(first):
            m = Vector(nn[k[i]])
            o = Vector(p["P"][i]) + m * .003
            hit = tot = 0
            for x in d:
                c = x.dot(m)
                if c > .05:
                    tot += c
                    h = bv.ray_cast(o, x, far)
                    if h[0] is not None:
                        hit += c * (1 - .5 * h[3] / far)
            a[k[i]] = 1 - hit / (tot + 1e-9)
        if p.get("flat"):
            a[:] = .97
        skin = p["mat"].startswith(("head", "skin", "hair"))
        if p["mat"].startswith("hair"):
            a = .5 + .5 * a
        dust = np.clip((.55 - p["P"][:, 2]) / .5, 0, 1)[:, None] ** 1.5 * .28        # 치맛자락·신에 앉은 길 먼지
        if not skin and not p["mat"].startswith("hair"):
            q = p["P"]                                                         # 물이 고르지 않게 든 천: 한 뼘 크기의 얼룩
            p["C"] = p["C"] * (1 + .10 * np.sin(q[:, 0] * 31 + 2.1 * np.sin(q[:, 2] * 17)) * np.sin(q[:, 2] * 23 + 1.7 * np.sin(q[:, 1] * 29)))[:, None]
            p["C"] = p["C"] * (1 - dust) + np.array([.30, .24, .17]) * dust
        p["C"] = p["C"] * ((.55 + .45 * a) if skin else (.22 + .78 * a ** 1.1))[k][:, None]


def belt(parts, z, bones, wide=.05, thick=.006, dye=(1, 1, 1), tilt=0.0, gap=.004, sag=0.0, row=6):
    """허리띠: 옷 겉둘레를 따라 두께 있는 띠."""
    body = [p for p in parts if p["mat"].startswith("ppl")]
    c, th, r = outline(body, z, wide / 2)
    prof = [(-.5, 0), (-.5, .8), (-.42, 1), (.42, 1), (.5, .8), (.5, 0)]
    P, U, N, F = [], [], [], []
    n, m = len(th), len(prof)
    for i in range(n + 1):
        t, rr = th[i % n], r[i % n] + gap
        d = np.array([np.sin(t), -np.cos(t)])
        for j, (h, o) in enumerate(prof):
            zz = z + h * wide + tilt * np.sin(t) - sag * max(0, np.cos(t)) ** 2
            P.append([*(c + d * (rr + o * thick)), zz])
            U.append([i / n * max(1, round(1.05 / (wide * ROWS))), (row + .03 + .94 * j / (m - 1)) / ROWS])
            N.append([*(d * (.25 if j in (0, m - 1) else 1)), (-1 if j == 0 else 1 if j == m - 1 else h * .9)])
    for i in range(n):
        for j in range(m - 1):
            a, b = i * m + j, (i + 1) * m + j
            F += [[a, b, b + 1], [a, b + 1, a + 1]]
    P, N = np.array(P), np.array(N)
    q = np.concatenate([p["P"] for p in body])
    w = np.concatenate([p["W"] for p in body])
    ok = [i for i, b in enumerate(bones) if b.startswith(("spine", "pelvis"))]
    near = np.argsort(((P[:, None] - q[None, ::3]) ** 2).sum(2), 1)[:, :6]
    W = np.zeros((len(P), len(bones)))
    W[:, ok] = w[::3][near].mean(1)[:, ok] + 1e-4
    W /= W.sum(1, keepdims=True)
    return {"P": P, "N": N / np.linalg.norm(N, axis=1, keepdims=True).clip(1e-9), "U": np.array(U), "W": W, "F": np.array(F), "C": np.tile(dye, (len(P), 1)), "K": np.zeros(len(P)), "mat": "ppl_trim"}


def lump(center, size, W, dye, mat="ppl_leather", round_=.25, seg=6):
    """모 둥근 상자(주머니·버클 바탕)."""
    g = np.linspace(-1, 1, seg)
    P, F, U = [], [], []
    for ax in range(3):
        for s in (-1, 1):
            o = len(P)
            for a in g:
                for b in g:
                    v = np.zeros(3)
                    v[ax], v[(ax + 1) % 3], v[(ax + 2) % 3] = s, a, b
                    q = np.clip(v, -1 + round_, 1 - round_)
                    d = v - q
                    P.append(q + d / (np.linalg.norm(d) + 1e-9) * round_)
                    U.append([a * .3 + .5, b * .3 + .5])
            for i in range(seg - 1):
                for j in range(seg - 1):
                    k = o + i * seg + j
                    f = [[k, k + seg, k + seg + 1], [k, k + seg + 1, k + 1]]
                    F += f if s > 0 else [x[::-1] for x in f]
    P = np.array(P)
    N = P - np.clip(P, -1 + round_, 1 - round_)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    return {"P": P * np.array(size) / 2 + center, "N": N, "U": np.array(U), "W": np.tile(W, (len(P), 1)), "F": np.array(F), "C": np.tile(dye, (len(P), 1)), "K": np.zeros(len(P)), "mat": mat}


## ───────── glb 쓰기 ─────────
class Glb:
    def __init__(self, sk):
        self.b = bytearray()
        g = sk["g"]
        self.sk = sk
        self.g = {"asset": {"version": "2.0", "generator": "people.py"}, "scene": 0, "nodes": [], "meshes": [], "skins": [], "materials": [], "accessors": [], "bufferViews": []}
        keep = [i for i in range(len(g["nodes"])) if i in sk["joints"]]
        new = {o: k for k, o in enumerate(keep)}
        for o in keep:
            n = {k: v for k, v in g["nodes"][o].items() if k in ("name", "translation", "rotation", "scale")}
            c = [new[x] for x in g["nodes"][o].get("children", []) if x in new]
            if c:
                n["children"] = c
            self.g["nodes"].append(n)
        self.at = {g["nodes"][o]["name"]: k for o, k in new.items()}
        roots = [new[o] for o in keep if sk["parent"].get(o) not in new]
        self.g["nodes"].append({"name": "Armature", "children": roots})
        self.g["scenes"] = [{"nodes": [len(self.g["nodes"]) - 1]}]
        self.mats = {}

    def acc(self, a, typ, comp, target=None, norm=False, mm=False):
        while len(self.b) % 4:
            self.b.append(0)
        raw = a.tobytes()
        v = {"buffer": 0, "byteOffset": len(self.b), "byteLength": len(raw)}
        if target:
            v["target"] = target
        self.b += raw
        self.g["bufferViews"].append(v)
        x = {"bufferView": len(self.g["bufferViews"]) - 1, "componentType": comp, "count": len(a), "type": typ}
        if norm:
            x["normalized"] = True
        if mm:
            x["min"], x["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.g["accessors"].append(x)
        return len(self.g["accessors"]) - 1

    def person(self, name, parts, bones, binds):
        prims = []
        by = {}
        for p in parts:
            by.setdefault(p["mat"], []).append(p)
        for mat, ps in by.items():
            o, F = 0, []
            for p in ps:
                F.append(p["F"] + o)
                o += len(p["P"])
            cat = lambda k: np.concatenate([p[k] for p in ps])
            P, N, U, W, C, F = cat("P") @ Z2Y.T, cat("N") @ Z2Y.T, cat("U"), cat("W"), cat("C"), np.concatenate(F)
            N = N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)
            key = np.c_[np.round(P * 2e4), np.round(N * 60), np.round(U * 8192), np.round(C * 200)].astype(np.int32)      # 같은 점은 한 번만 담는다
            _, one, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
            P, N, U, W, C, F = P[one], N[one], U[one], W[one], C[one], back.reshape(-1)[F]
            top = np.argsort(-W, 1)[:, :4]
            w = np.take_along_axis(W, top, 1)
            w = w / w.sum(1, keepdims=True)
            q = np.round(w * 255).astype(np.int64)
            q[:, 0] += 255 - q.sum(1)
            if mat not in self.mats:
                self.mats[mat] = len(self.g["materials"])
                self.g["materials"].append({"name": mat, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .85}, "doubleSided": True})
            prims.append({"attributes": {"POSITION": self.acc(P.astype("<f4"), "VEC3", 5126, 34962, mm=True),
                                         "NORMAL": self.acc((N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)).astype("<f4"), "VEC3", 5126, 34962),
                                         "TEXCOORD_0": self.acc(U.astype("<f4"), "VEC2", 5126, 34962),
                                         "COLOR_0": self.acc(np.round(np.c_[srgb(np.clip(C, 0, 1)), np.ones(len(C))] * 255).astype("u1"), "VEC4", 5121, 34962, norm=True),
                                         "JOINTS_0": self.acc(np.where(q > 0, top, 0).astype("u1"), "VEC4", 5121, 34962),
                                         "WEIGHTS_0": self.acc(q.astype("u1"), "VEC4", 5121, 34962, norm=True)},
                          "indices": self.acc(F.astype("<u2" if len(P) < 65535 else "<u4").reshape(-1), "SCALAR", 5123 if len(P) < 65535 else 5125, 34963), "material": self.mats[mat]})
        ibm = np.stack([binds[b].T for b in bones]).astype("<f4").reshape(-1, 16)
        self.g["skins"].append({"joints": [self.at[b] for b in bones], "inverseBindMatrices": self.acc(ibm, "MAT4", 5126)})
        self.g["meshes"].append({"name": name, "primitives": prims})
        self.g["nodes"].append({"name": name, "mesh": len(self.g["meshes"]) - 1, "skin": len(self.g["skins"]) - 1})
        self.g["scenes"][0]["nodes"].append(len(self.g["nodes"]) - 1)

    def save(self, path):
        while len(self.b) % 4:
            self.b.append(0)
        self.g["buffers"] = [{"byteLength": len(self.b)}]
        j = json.dumps(self.g, separators=(",", ":")).encode()
        j += b" " * (-len(j) % 4)
        open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(self.b)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(self.b), 0x004E4942) + bytes(self.b))


## ───────── 단·가죽 그림 ─────────
def relief(h, k):
    """높이 그림 → 법선 그림."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * .5 + .5) * 255).astype(np.uint8)


def trim_sheet(out, S=1024):
    """옷 끝에 두르는 단 여덟 줄. 0 룬 자수 / 1 가죽 두 줄 바늘땀 / 2 꼰 끈 / 3 못 박은 쇠 / 4 마름모 직조 / 5 접은 단 / 6 허리띠 / 7 쇠테와 돌."""
    from PIL import ImageDraw
    k = 2
    R = S // ROWS * k
    W = S * k
    rs = np.random.default_rng(5)
    yy, xx = np.mgrid[0:R, 0:W] / R
    X = W / R
    noise = lambda a: np.asarray(Image.fromarray(rs.random((max(2, int(R * a)), max(2, int(W * a)))).astype(np.float32)).resize((W, R), Image.BICUBIC))
    weave = (np.sin(xx * 2 * np.pi * 40) * np.sign(np.sin(yy * 2 * np.pi * 20)) * .5 + .5)
    col, hei, rou, met = [], [], [], []

    def draw(fn, blur=2):
        im = Image.new("L", (W, R), 0)
        fn(ImageDraw.Draw(im))
        return np.asarray(im.filter(ImageFilter.GaussianBlur(blur))) / 255.0

    def add(c, h, r, m):
        col.append(c); hei.append(h); rou.append(np.broadcast_to(r, h.shape)); met.append(np.broadcast_to(m, h.shape))
    mix = lambda a, b, t: np.array(a)[None, None] * (1 - t[..., None]) + np.array(b)[None, None] * t[..., None]
    band = lambda a, b, s=.02: np.clip((yy - a) / s, 0, 1) * np.clip((b - yy) / s, 0, 1)
    stitch = lambda y, n=5, w=.022: band(y - w, y + w, .012) * np.clip((np.abs(((xx * n) % 1) - .5) < .34) * 1.0, 0, 1)
    thread = np.sin((xx * 1.0 + yy * 1.6) * 2 * np.pi * 26) * .5 + .5

    # 0 룬 자수: 꺾인 획을 이어 만든 띠(글자가 아니라 무늬)
    G = [[(.1, .8), (.1, .2), (.5, .5), (.9, .2), (.9, .8)], [(.5, .15), (.5, .85), (.15, .5), (.85, .5)], [(.15, .2), (.85, .2), (.5, .5), (.85, .8), (.15, .8)],
         [(.2, .85), (.2, .15), (.8, .85), (.8, .15)], [(.5, .15), (.85, .5), (.5, .85), (.15, .5), (.5, .15)], [(.15, .8), (.5, .2), (.85, .8)], [(.2, .2), (.8, .5), (.2, .8), (.8, .8)], [(.15, .3), (.5, .3), (.5, .7), (.85, .7)]]

    def runes(d):
        for i in range(8):
            q = [((i + .12 + .76 * x) * R, (.22 + .56 * y) * R) for x, y in G[i]]
            d.line(q, fill=255, width=int(R * .085), joint="curve")
    g = draw(runes, 2.5)
    g = np.maximum(g, band(.05, .12)); g = np.maximum(g, band(.88, .95))
    add(mix((.035, .038, .05), (.50, .33, .13), g) * (.75 + .5 * (weave * (1 - g) + thread * g))[..., None], g * .8 + thread * .22 * g + weave * .08, .78 - .25 * g, 0.0)
    # 1 가죽 두 줄 바늘땀
    st = np.maximum(stitch(.2), stitch(.8))
    n = noise(.25) * .6 + noise(.06) * .4
    b = band(.0, 1.0, .06)
    add(mix((.105, .055, .030), (.42, .33, .2), st) * (.7 + .6 * n)[..., None], b * .6 + n * .25 + st * .35 - .2 * band(.14, .26, .05) - .2 * band(.74, .86, .05), .55 + .2 * n, 0.0)
    # 2 꼰 끈
    p = np.abs(np.sin((xx * 3 + yy * .9) * np.pi)) * band(.02, .5, .2) + np.abs(np.sin((xx * 3 - yy * .9) * np.pi)) * band(.5, .98, .2)
    add(mix((.10, .075, .05), (.42, .33, .21), p) * (.8 + .4 * thread)[..., None], p + .1 * thread, .85, 0.0)
    # 3 못 박은 쇠
    cx, cy = ((xx % .5) - .25), yy - .5
    stud = np.clip(1 - (cx ** 2 + cy ** 2) / .022, 0, 1) ** .5
    n = noise(.12) * .6 + noise(.03) * .4
    ed = np.maximum(band(.0, .1, .03), band(.9, 1.0, .03))
    add(mix((.16, .15, .14), (.34, .31, .27), np.clip(stud + ed, 0, 1) * .8) * (.6 + .7 * n)[..., None], stud * 1.3 + ed * .5 + n * .1, .38 + .3 * n, .85)
    # 4 마름모 직조
    q = np.abs(((xx * 2) % 1) - .5) * 2 + np.abs(yy - .5) * 2
    q = (np.abs(q - .55) < .13) * 1.0 + (q < .22) * 1.0
    q = np.asarray(Image.fromarray((q * 255).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))) / 255.0
    q = np.maximum(q, np.maximum(band(.04, .1), band(.9, .96)))
    add(mix((.17, .035, .028), (.44, .37, .26), q) * (.75 + .5 * weave)[..., None], q * .5 + weave * .25, .88, 0.0)
    # 5 접은 단
    st = stitch(.78, 7, .014)
    add(np.full((R, W, 3), .5) * (.8 + .35 * weave * (1 - st) + .2 * st)[..., None], band(0, 1, .12) * .5 + weave * .12 + st * .2, .9, 0.0)
    # 6 허리띠
    n = noise(.25) * .5 + noise(.05) * .5
    st = np.maximum(stitch(.13, 6, .016), stitch(.87, 6, .016))
    gr = np.maximum(band(.2, .25, .015), band(.75, .8, .015))
    wear = np.clip(np.abs(yy - .5) * 2 - .8, 0, 1) * 3
    add(mix((.075, .040, .024), (.30, .22, .13), np.clip(st + wear * n * .8, 0, 1)) * (.65 + .7 * n)[..., None] * (1 - .55 * gr)[..., None], band(0, 1, .06) * .6 + n * .18 + st * .25 - gr * .35, .5 + .22 * n, 0.0)
    # 7 쇠테와 돌
    cx = (xx % 1) - .5
    q = np.abs(cx) * 1.1 + np.abs(yy - .5)
    gem = np.clip((.26 - q) / .26, 0, 1)
    rim = ((q >= .26) & (q < .36)) * 1.0
    key = (np.abs(((xx * 4) % 1) - .5) < .2) * band(.12, .2, .02) + (np.abs(((xx * 4) % 1) - .5) < .2) * band(.8, .88, .02)
    c = mix((.17, .15, .12), (.42, .34, .2), np.clip(rim + key, 0, 1)) * (.7 + .5 * noise(.1))[..., None]
    c = np.where((gem > 0)[..., None], np.array([.035, .14, .20]) * (.5 + 1.6 * gem[..., None] ** 2), c)
    add(c, np.where(gem > 0, .4 + np.minimum(gem, .55) * 1.6, rim * .9 + key * .5), np.where(gem > 0, .12, .4), np.where(gem > 0, 0, .85))
    half = lambda a: np.asarray(Image.fromarray(a).resize((S, S), Image.LANCZOS))
    c = (srgb(np.clip(np.concatenate(col), 0, 1)) * 255).astype(np.uint8)
    Image.fromarray(half(c)).save(f"{out}/ppl_trim_diff.jpg", quality=92)
    h = np.concatenate(hei)
    Image.fromarray(half(relief(h, 2.2))).save(f"{out}/ppl_trim_nor.jpg", quality=92)
    o = np.stack([np.ones_like(h), np.concatenate(rou), np.concatenate(met)], -1)
    Image.fromarray(half((o * 255).clip(0, 255).astype(np.uint8))).save(f"{out}/ppl_trim_orm.jpg", quality=92)


def leather_sheet(out, S=512):
    """가죽: 자잘한 모공 알갱이 + 구김 + 닳은 자리(이어 붙는 그림)."""
    from scipy.spatial import cKDTree
    from scipy.ndimage import gaussian_filter
    r = np.random.default_rng(11)
    y, x = np.mgrid[0:S, 0:S]
    q = np.c_[x.ravel(), y.ravel()] / S
    d, _ = cKDTree(r.random((5200, 2)), boxsize=1).query(q, k=2)
    g = np.clip((d[:, 1] - d[:, 0]).reshape(S, S) * S / 3.2, 0, 1) ** .7
    soft = lambda a, k: (lambda v: (v - v.mean()) / v.std())(gaussian_filter(r.random((S, S)), a, mode="wrap")) * k
    c, _ = cKDTree(r.random((70, 2)), boxsize=1).query((q + np.c_[soft(9, .012).ravel(), soft(9, .012).ravel()]) % 1, k=2)
    crease = np.exp(-((c[:, 1] - c[:, 0]).reshape(S, S) * S / 2.4) ** 2)
    blot, fine = soft(38, 1), soft(3, 1)
    h = g * .55 - crease * .7 + blot * .12 + fine * .08
    v = MID * (1 + .13 * blot + .06 * fine) * (.80 + .22 * g) * (1 - .30 * crease)
    v = v + np.clip(blot - 1.0, 0, 2) * .10
    t = np.stack([v * 1.03, v, v * .95], -1)
    Image.fromarray((srgb(t.clip(0, 1)) * 255).astype(np.uint8)).save(f"{out}/ppl_leather_diff.jpg", quality=92)
    Image.fromarray(relief(h, 1.5)).save(f"{out}/ppl_leather_nor.jpg", quality=92)


## ───────── 옷 짓는 손 ─────────
# 물(염색): 이 세계에서 얻는 것 — 재·호두 껍질·꼭두서니·쪽·양파 껍질·이끼
DYE = {"ash": "625f5a", "soot": "3b3936", "bone": "9f9684", "flax": "857862", "walnut": "54422f", "umber": "3f3027", "madder": "683a30", "rust": "774b35",
       "woad": "3b4a58", "slate": "464e55", "ochre": "85693f", "moss": "4d503b", "pine": "34423a", "plum": "463a41", "hide": "6b4a33", "hide_d": "3d2b20", "hide_r": "7d4a30", "ink": "272b35"}


def dye(n):
    return np.minimum(hexc(DYE[n]) / MID, 1) if isinstance(n, str) else np.ones(3) if n is None else np.asarray(n, float)


class Tailor:
    """한 사람 분의 옷을 짓는다. 옷 조각은 모두 기준 A자세."""
    def __init__(self, src, out, bones, canon, done):
        self.src, self.out, self.bones, self.done = src, out, bones, done
        self.J = self.av(canon).J
        self.cy = self.J["spine_01"][1]
        self.parts = []

    def av(self, n):
        if n not in Avatar.cache:
            Avatar.cache[n] = Avatar(self.src, n, self.bones)
        return Avatar.cache[n]

    def piece(self, what, d=None, keep=None, grow=0):
        a = self.av(CLOTH[what][0])
        c, uv = a.P[a.F], a.U[a.F].mean(1)
        tri = CLOTH[what][1](a.cls, c[:, :, 2].mean(1), c[:, :, 2].max(1), uv[:, 0], uv[:, 1]) & (a.cls != "head")
        if what not in self.done:
            self.done.add(what)
            cloth_texture(a, what, tri, 1024 if what not in ("boots", "gloves", "shoes_f", "tall_f", "wellies") else 512, self.out)
        p = corners(a, tri, self.bones, self.J, dye(d), "ppl_" + what)
        if keep:
            p = clip(finer(p), keep)
        return grown(p, grow) if grow else p

    def ang(self, P):
        """몸 둘레 각도(도): 앞 0, 등 180, 왼쪽 +."""
        return np.degrees(np.arctan2(P[:, 0], -(P[:, 1] - self.cy)))

    def add(self, *ps):
        self.parts += [p for p in ps if p is not None and len(p["F"])]
        return ps[0]

    def hem(self, p, row, wide=.028, d=None, where=None, lift=.0035):
        return self.add(trim(p, row, wide, dye(d), lift, where))

    def torso(self, P):
        return np.abs(P[:, 0]) < .30

    def wrist(self, row=1, base=None, a=.30, b=.93, d="hide", out=.007):
        """팔뚝 덮개(가죽) — 소매 결을 따라 뜬다."""
        for s in ("l", "r"):
            e, h = self.J["lowerarm_" + s], self.J["hand_" + s]
            x = (h - e) / ((h - e) @ (h - e))
            f = lambda P: np.where(np.linalg.norm(P - e - ((P - e) @ x)[:, None] * (h - e), axis=1) < .12, np.minimum((P - e) @ x - a, b - (P - e) @ x), -1)
            p = clip(finer(base, .04), f)
            p = limb_uv(grown(p, out), e, h) | {"mat": "ppl_leather"}
            p = dyed(p, dye(d))
            self.add(p)
            self.hem(p, row, .022, lift=.003)

    def belt(self, z, wide=.05, row=6, d=None, **k):
        b = belt(self.parts, z, self.bones, wide=wide, dye=dye(d), row=row, **k)
        self.add(b)
        return b

    def lump_at(self, base, ang, z, size, d, mat="ppl_leather", out=0.0, round_=.35):
        """몸 겉 한 자리에 붙는 작은 물건."""
        t = np.radians(ang)
        n = np.array([np.sin(t), -np.cos(t), 0])
        q, _, w = settle(base, tree(base), [np.array([0, self.cy, z]) + n * .3])
        p = lump(np.zeros(3), size, w[0], dye(d), mat, round_)
        R = np.stack([[np.cos(t), np.sin(t), 0], -n, [0, 0, 1]], 1)
        p["P"] = p["P"] @ R.T + q[0] + n * (size[1] / 2 + out)
        p["N"] = p["N"] @ R.T
        return self.add(p)

    def collar(self, base, row=0, high=.05, d=None, tilt=.02):
        """목을 두르는 선 깃."""
        c = self.J["neck_01"] * .6 + self.J["Head"] * .4
        P = base["P"][np.linalg.norm(base["P"] - c, axis=1) < .11]
        return P


def skirt(T, base, d, arc, z0, z1, grow=.012, wave=0.0, flare=0.0):
    """겉자락: 긴 옷을 앞뒤 각도와 높이로 잘라 덧입힌다. arc = (이상, 이하) 각도 절댓값."""
    def f(P):
        a = np.abs(T.ang(P))
        lo = z1 + wave * np.cos(np.radians(a * 2))
        return np.minimum.reduce([(a - arc[0]) / 300, (arc[1] - a) / 300, z0 - P[:, 2], P[:, 2] - lo, .32 - np.abs(P[:, 0])])
    p = clip(finer(base, .045), f)
    p = dyed(p, dye(d))
    return grown(p, lambda P: grow + flare * np.clip((z0 - P[:, 2]) / (z0 - z1), 0, 1))


def low(z):
    return lambda P: P[:, 2] - z


def high(z):
    return lambda P: z - P[:, 2]


def inside(P):
    """소매를 뺀 몸통만."""
    return .33 - np.abs(P[:, 0])


def both(*f):
    return lambda P: np.minimum.reduce([g(P) for g in f])


def slim(p):
    """자락에 덮이는 허벅지를 조금 줄인다: 걷거나 뛸 때 바지가 자락을 뚫지 않게."""
    k = np.clip((p["P"][:, 2] - .55) / .12, 0, 1)[:, None]
    q = grown(p, -.012)
    return p | {"P": p["P"] * (1 - k) + q["P"] * k}


def boots(T, d="hide_d", row=1, strap=True, top=.40):
    """끈 맨 신에 가죽 목을 올린 긴 장화."""
    T.add(T.piece("boots", d))
    p = T.piece("wellies", d, both(low(.15), high(top)))
    for s in (-1, 1):
        ankle = T.J["foot_" + ("l" if s > 0 else "r")]
        q = clip(p, p["P"][:, 0] * s)
        q = limb_uv(q, ankle, T.J["calf_" + ("l" if s > 0 else "r")], .3) | {"mat": "ppl_leather"}
        q["K"] = q["K"] * 1.0
        T.add(q); T.hem(q, row, .03, lift=.004)
        if strap:
            for z in (.235, .31):
                T.hem(clip(q, low(z)), 6, .016, where=lambda m, z=z: abs(m[2] - z) < .004, lift=.005)


def waist(T, z, body, *ps):
    return [cinch(T, p, z, body) for p in ps]


def neckline(T, p):
    """골지 깃을 가위로 도려내고 깃 끝을 낸다(그림 자리로 잰 물방울 꼴)."""
    if T.scarf:
        return p
    p = finer(p, .03)
    u, v = p["U"][:, 0], p["U"][:, 1]
    h = .062 * np.clip((.652 - v) / .10, 0, 1) ** .8
    f = np.maximum(np.abs(u - .5) - h, .478 - v)
    return clip(p, np.where(np.abs(p["P"][:, 0]) < .2, f, 1))


def collar_shirt(T, top, c="flax", row=5):
    """깊게 파인 목을 속저고리로 메운다: 파인 가장자리 사이를 잇는 앞섶 + 목에 붙는 선 깃."""
    if T.low_neck:
        return
    n = T.J["neck_01"]
    P = top["P"]
    front = top | {"F": top["F"][(P[top["F"]][:, :, 1].mean(1) < n[1] - .005)]}
    zs, rows = np.linspace(1.24, n[2] + .015, 14), []
    for z in zs:
        q = slice_at([front], z)
        q = q[np.abs(q[:, 0]) < .16]
        if len(q) < 4 or np.abs(q[:, 0]).min() < .010:
            rows.append(None)
            continue
        i = np.abs(q[:, 0]).argmin()
        x = max(.012, np.abs(q[:, 0]).min())
        rows.append((min(x, .095), np.median(q[np.abs(np.abs(q[:, 0]) - x) < .02][:, 1])))
    if not any(rows):
        return
    s0 = next(i for i, r_ in enumerate(rows) if r_)
    zs, rows = np.linspace(zs[s0], n[2] - .004, 14), [rows[min(13, s0 + int(round(i * (13 - s0) / 13)))] for i in range(14)]
    good = [i for i, r_ in enumerate(rows) if r_]
    rows = [rows[min(good, key=lambda k: abs(k - i))] for i in range(14)]
    # 목에서 앞섶까지 한 장으로 이은 속저고리: 높이마다 타원 고리를 놓고 위는 목 둘레, 아래는 파인 자리에 맞춘다
    f = T.face
    girth = []
    for z in np.linspace(n[2] + .012, n[2] + .045, 5):
        q = slice_at([f], z)
        q = q[np.hypot(q[:, 0], q[:, 1] - n[1] - .005) < .085]
        girth.append((np.abs(q[:, 0]).max(), q[:, 1].min(), q[:, 1].max()))
    w, y1, y2 = np.median(girth, axis=0) + [.007, -.007, .007]
    cy = (y1 + y2) / 2
    g = lambda t: t * t * (3 - 2 * t)
    lv, m = [n[2] + v for v in (.018, .018, .013, .007, .001, -.005, -.011, -.018)], 40
    lv += list(np.linspace(n[2] - .030, zs[0], 12))
    V, N, U, F = [], [], [], []
    for i, z in enumerate(lv):
        t = g(np.clip((n[2] + .004 - z) / .040, 0, 1))
        x0, y0 = rows[int(np.clip(round((z - zs[0]) / max(zs[-1] - zs[0], 1e-6) * 13), 0, 13))]
        wide, front = w * (1 - t) + max(x0 + .022, .055) * t, (cy - y1) * (1 - t) + (cy - y0 - .003) * t
        for j in range(m):
            h = 2 * np.pi * j / m
            sx, c_ = np.sin(h), np.cos(h)                                      # 앞이 c_=1
            y = cy - (front * abs(c_) ** (1 - .45 * t) if c_ > 0 else (y2 - cy) * c_)
            k = -.0045 if i == 0 else 0                                       # 깃 끝을 안으로 접어 두께를 낸다
            V.append([(wide + k) * sx, y - k * c_, z + .22 * (y - cy) * (1 - t)])
            N.append([sx, -c_, .15 + (1.2 if i == 0 else 0)])
            U.append([(j / m + .5) % 1, (row + .1 + .8 * i / (len(lv) - 1)) / ROWS])
    for i in range(len(lv) - 1):
        for j in range(m):
            p, q = i * m + j, i * m + (j + 1) % m
            if lv[i + 1] < n[2] - .02 and np.cos(2 * np.pi * (j + .5) / m) < .1:
                continue
            F += [[p, p + m, q + m], [p, q + m, q]]
    V, N = np.array(V), np.array(N)
    F = np.array(F)
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])             # 부드러운 겉 방향은 실제 모양에서 잰다
    e *= np.sign((e * (N[F[:, 0]] + N[F[:, 1]])).sum(1, keepdims=True))
    s_ = np.zeros_like(V)
    for i in range(3):
        np.add.at(s_, F[:, i], e)
    N[m:] = (s_ / (np.linalg.norm(s_, axis=1, keepdims=True) + 1e-12))[m:]
    W = settle(merge([top, f], ""), tree(merge([top, f], "")), V)[2]
    T.add({"P": V, "N": N / np.linalg.norm(N, axis=1, keepdims=True).clip(1e-9), "U": np.array(U), "W": W, "F": np.array(F), "C": np.tile(dye(c), (len(V), 1)), "K": np.zeros(len(V)), "mat": "ppl_trim", "still": True})
    T.face = clip(f, lambda P: P[:, 2] - n[2] - .006 - .22 * (P[:, 1] - cy))


def buckle(T, base, z, pouch=0, side=1):
    """허리띠 쇠와 허리 주머니."""
    b = T.lump_at(base, 0, z, (.062, .012, .050), None, "ppl_trim", .010, .3)
    b["U"] = np.c_[b["U"][:, 0] * .06, (3 + .15 + .7 * np.clip(b["U"][:, 1], 0, 1)) / ROWS]
    for i in range(pouch):
        a = side * (52 + 34 * i)
        T.lump_at(base, a, z - .075, (.085 - .02 * i, .045, .105 - .02 * i), "hide_r" if i else "hide", out=.006, round_=.45)
        T.lump_at(base, a, z - .045, (.090 - .02 * i, .054, .050), "hide_d", out=.006, round_=.45)


def tunic_belt(T, c1, c3, row=5, sash=None, mantle=None, pouch=1, d=None):
    """무릎 위까지 내려오는 겉저고리와 허리띠."""
    T.add(slim(T.piece("breeches", c3))); boots(T, "hide_d")
    zb = 1.03
    top = cinch(T, T.piece("tunic", c1), zb, T.piece("vest")); T.add(top)
    T.hem(top, row, .036, d, where=lambda q: q[2] < .75)
    T.hem(top, row, .030, d, where=lambda q: abs(q[0]) > .52)
    if sash:
        n = T.J["neck_01"]
        k = np.array([.62, 0, .78])                                               # 왼 어깨에서 오른 허리로 두른 띠
        p = over(dyed(grown(clip(finer(top, .03), lambda P: np.minimum.reduce([.075 - np.abs((P - [0, 0, 1.26]) @ k), P[:, 2] - zb + .02, .24 - np.abs(P[:, 0]), 1.52 - P[:, 2]])), .010), dye(sash)), [top], .008)
        T.add(p); T.hem(p, row, .022, d)
    if mantle:
        cape(T, mantle, [top], row=row, d=d)
    T.belt(zb, .058); buckle(T, top, zb, pouch)
    return top


def hooded(T, c1, c2, row=1, long=True, apron=None, c3="umber", d=None):
    """두건을 쓴 사람: 두건 달린 웃옷 + 긴 자락."""
    zb = 1.03
    body = T.piece("vest")
    top = cinch(T, T.piece("hood", c1, low(zb - .02)), zb, body); T.add(top)
    if long:
        sk = cinch(T, T.piece("robe", c2, both(high(zb + .01), low(.16), inside)), zb, body); T.add(sk); T.hem(sk, row, .034, d); boots(T, strap=False, top=.26)
        p = over(cinch(T, skirt(T, T.piece("robe"), c1, (26, 181), zb + .01, .50, .012, flare=.02), zb, body, .014), [sk], .010); T.add(p); T.hem(p, row, .034, d)
    else:
        T.add(slim(T.piece("breeches", c3))); boots(T, "hide")
        sk = cinch(T, skirt(T, T.piece("robe"), c1, (14, 181), zb + .01, .56, .012, flare=.03), zb, body, .010); T.add(sk); T.hem(sk, row, .034, d)
        sk = top
    cape(T, c3 if c3 != "umber" else c2, [top], z=1.25, row=row, d=d)          # 두건 밑 어깨 덮개
    T.wrist(1, top, .35, .9)
    T.belt(zb, .058); buckle(T, top, zb, 2)
    return top


def smith(T, c1, c2):
    """대장장이: 가슴까지 덮는 두꺼운 가죽 앞치마와 가죽 장갑."""
    T.add(T.piece("breeches", c2)); boots(T, "hide_d")
    zb = 1.03
    body = T.piece("vest")
    shirt = cinch(T, T.piece("tunic", c1, low(.84)), zb, body); T.add(shirt)
    bib = clip(finer(shirt, .03), lambda P: np.minimum.reduce([.135 + .10 * np.clip(1.30 - P[:, 2], 0, .3) - np.abs(P[:, 0]), 1.40 - P[:, 2], P[:, 2] - zb + .01, T.cy + .02 - P[:, 1]]))
    lo = cinch(T, skirt(T, T.piece("robe"), None, (0, 78), zb + .012, .42, .02), zb, body, .018)
    for q in (over(grown(bib, .012), [shirt], .010), over(lo, [shirt], .012)):
        q["U"] = np.c_[q["P"][:, 0], q["P"][:, 2]] / .42; q["mat"] = "ppl_leather"
        q = dyed(q, dye("hide_d")); T.add(q); T.hem(q, 1, .03)
    for s in (-1, 1):                                                          # 어깨 끈
        p = clip(finer(shirt, .03), lambda P: np.minimum.reduce([.022 - np.abs(P[:, 0] * s - .115 - .10 * np.clip(P[:, 2] - 1.38, 0, 1)), P[:, 2] - np.where(P[:, 1] < T.cy, 1.36, zb), 1.56 - P[:, 2]]))
        q = dyed(over(grown(p, .010), [shirt], .008), dye("hide")); q["U"] = np.c_[q["P"][:, 0], q["P"][:, 2]] / .42; q["mat"] = "ppl_leather"; T.add(q)
    T.wrist(3, shirt, .30, .95); T.gloves = "hide_d"
    T.belt(zb, .066); buckle(T, shirt, zb, 1)
    return shirt


def coat_long(T, c1, c2, c3, row=0, belt=True, hem=.34, mantle=None, d=None, pouch=0):
    """긴 겉옷: 앞이 트인 자락 + 속저고리 + 팔뚝 가죽."""
    T.add(slim(T.piece("breeches", c3))); boots(T)
    zb = 1.03
    body = T.piece("vest")
    shirt = T.piece("tunic", c2, both(low(.80), lambda P: np.where(P[:, 2] < 1.0, .16 - np.abs(P[:, 0]), 1) * 1.0, lambda P: np.where((P[:, 2] < 1.0), T.cy + .0 - P[:, 1], 1)))
    shirt = cinch(T, shirt, zb, body); T.add(shirt)
    def f(P):
        front = np.where(P[:, 1] < T.cy, 1, 0)
        v = np.where(front, np.abs(P[:, 0]) - .024 - .11 * np.clip((P[:, 2] - 1.16) / .3, 0, 1), 1)
        arm = np.abs(P[:, 0]) > .30
        return np.where(arm, .1, np.minimum.reduce([P[:, 2] - zb + .01, 1.505 - P[:, 2], v]))
    top = grown(cinch(T, clip(finer(T.piece("tunic", c1), .04), f), zb, body), .011); T.add(top)
    T.hem(top, row, .03, d)
    sk = cinch(T, skirt(T, T.piece("robe"), c1, (22, 181), zb + .01, hem, .008, flare=.035), zb, body, .014); T.add(sk)
    T.hem(sk, row, .042, d)
    T.wrist(1, top, .42, .95)
    if mantle:
        cape(T, mantle, [top, shirt], row=row, d=d)
    if belt:
        T.belt(zb, .058); buckle(T, shirt, zb, pouch)
    return top


def vest_worker(T, c1, c2, c3, row=1, apron="hide"):
    """조끼와 가죽 앞치마."""
    T.add(T.piece("breeches", c3)); boots(T, "hide")
    zb = 1.02
    body = T.piece("vest")
    shirt = cinch(T, T.piece("tunic", c2, low(.84)), zb, body); T.add(shirt)
    def f(P):
        v = np.where(P[:, 1] < T.cy, np.abs(P[:, 0]) - .010 - .30 * np.clip(P[:, 2] - 1.24, 0, 1), 1)
        return np.minimum.reduce([P[:, 2] - .93, .170 + .06 * np.clip(1.36 - P[:, 2], 0, .3) - np.abs(P[:, 0]), 1.505 - P[:, 2], v])
    v = over(dyed(grown(clip(finer(shirt, .035), f), .010), dye(c1)), [shirt], .008); T.add(v); T.hem(v, row, .024)
    if apron:
        ap = cinch(T, skirt(T, T.piece("robe"), apron, (0, 60), zb + .01, .50, .02), zb, body, .018)
        ap = over(ap, [shirt, v], .008)
        ap["U"] = np.c_[ap["P"][:, 0], ap["P"][:, 2]] / .42; ap["mat"] = "ppl_leather"
        T.add(ap); T.hem(ap, 1, .03)
    T.wrist(1, shirt, .35, .9)
    T.belt(zb, .058); buckle(T, shirt, zb, 1, -1)
    return v


def robe_panel(T, c1, c2, row=0, mantle=None, d=None):
    """긴 옷에 앞뒤로 드리운 띠 자락과 어깨 덮개."""
    zb = 1.03
    body = T.piece("vest")
    top = cinch(T, T.piece("tunic", c1, low(zb - .01)), zb, body); T.add(top)
    sk = cinch(T, T.piece("robe", c1, both(high(zb + .01), inside)), zb, body); T.add(sk); boots(T, strap=False, top=.26)
    for arc in ((0, 20), (160, 181)):
        p = over(cinch(T, skirt(T, T.piece("robe"), c2, arc, zb + .01, .24, .012), zb, body, .014), [sk], .010); T.add(p); T.hem(p, row, .034, d)
    if mantle:
        cape(T, mantle, [top], row=row, d=d)
    T.belt(zb, .066); buckle(T, top, zb, 1)
    return top


def cape(T, c, bases, z=1.20, wide=.30, row=0, gap=.020, d=None):
    """어깨 덮개: 진짜 천 주름이 있는 두름옷을 둥글게 자른다."""
    n = T.J["neck_01"]
    f = lambda P: np.minimum.reduce([wide - np.abs(P[:, 0]), P[:, 2] - z, (np.linalg.norm((P - n) / [.072, .080, .05], axis=1) - 1) * .06, n[2] + .025 - P[:, 2]])
    p = over(outer(T, clip(finer(T.piece("cape", c), .035), f), bases, gap), bases, gap)
    q = clip(finer(bases[0], .035), lambda P: np.minimum.reduce([.215 - np.abs(P[:, 0]), P[:, 2] - z, n[2] - .035 - P[:, 2]]))      # 주름 사이로 속옷이 보이지 않게 같은 천을 한 겹 받친다
    q = dyed(grown(q, .012), dye(c)) | {"flat": True}
    p = over(p, [q], .010)
    T.add(p); T.hem(p, row, .034, d); T.add(q); T.hem(q, row, .034, d, where=lambda v: v[2] < z + .03)
    return p


def gown_f(T, c1, c2, c3, row=0, over_=True, bodice="hide", mantle=None, d=None, top="dress"):
    """몸에 맞는 윗옷 + 긴 치마 + 가죽 허리 조임 + 겉치마."""
    zb = 1.06
    body = T.piece("dress")
    top = neckline(T, T.piece(top, c1, low(zb - .02))); T.add(top); collar_shirt(T, top)
    T.hem(top, row, .024, d, where=lambda q: q[2] > 1.2 and abs(q[0]) < .13)
    sk = cinch(T, T.piece("robe", c2, both(high(zb + .01), inside)), zb, body, .004); T.add(sk); T.add(T.piece("shoes_f", "hide_d"))
    if over_:
        p = over(cinch(T, skirt(T, T.piece("robe"), c3, (34, 181), zb + .01, .40, .010, flare=.02), zb, body, .012), [sk], .010); T.add(p); T.hem(p, row, .036, d)
    if bodice:
        co = clip(finer(top, .035), lambda P: np.minimum.reduce([1.20 - .035 * np.cos(np.radians(T.ang(P) * 2)) - P[:, 2], .22 - np.abs(P[:, 0])]))
        co = limb_uv(dyed(grown(co, .008), dye(bodice)), np.array([0, T.cy, 1.0]), np.array([0, T.cy, 1.4]), .3) | {"mat": "ppl_leather"}
        T.add(co); T.hem(co, 1, .020, where=lambda q: q[2] > 1.12)
    if mantle:
        cape(T, mantle, [top], row=row, d=d)
    T.belt(zb, .05); buckle(T, top, zb, 1)
    return top


def wrap_f(T, c1, c2, c3, row=4, d=None):
    """여며 입은 웃옷 + 바지 + 긴 장화 + 뒷자락."""
    zb = 1.09
    top = T.piece("wrap", c1, lambda P: np.where((P[:, 2] < zb - .05) & (np.abs(P[:, 0]) < .3) & (np.abs(T.ang(P)) > 40), -.01, .01)); T.add(top)
    legs = T.add(cinch(T, T.piece("breeches", c2), zb - .03, T.piece("dress"), .001)); boots(T, "hide")
    p = over(cinch(T, skirt(T, T.piece("robe"), c3, (48, 181), zb - .02, .46, .010, flare=.03), zb, T.piece("dress"), .02), [top, legs], .012); T.add(p); T.hem(p, row, .036, d)
    collar_shirt(T, top)
    T.wrist(1, top, .35, .9)
    return top


def coat_f(T, c1, c2, c3, row=0, hem=.36, d=None, mantle=None):
    """여자 긴 겉옷: 앞이 트이고 허리를 조인다."""
    zb = 1.07
    body = T.piece("dress")
    legs = T.add(cinch(T, T.piece("breeches", c3), zb - .03, body, .001)); boots(T, "hide_d")
    under = T.piece("dress", c2, lambda P: np.where((np.abs(T.ang(P)) > 26) & (np.abs(P[:, 0]) < .3), P[:, 2] - zb + .03, P[:, 2] - .90)); under = neckline(T, under)
    under = clip(under, lambda P: np.where((np.abs(T.ang(P)) > 100) & (np.abs(P[:, 0]) < .3), P[:, 2] - T.J["neck_01"][2] + .055, 1))      # 등은 겉옷이 덮으니 목 둘레만 남긴다
    T.add(under); collar_shirt(T, under)
    T.hem(under, 1, .018, where=lambda q: q[2] > 1.2 and abs(q[0]) < .13 and q[1] < T.cy)
    n = T.J["neck_01"]

    def f(P):
        v = np.where(P[:, 1] < T.cy + .02, np.abs(P[:, 0]) - .020 - .13 * np.clip((P[:, 2] - 1.14) / .3, 0, 1), 1)
        return np.where(np.abs(P[:, 0]) > .27, .1, np.minimum.reduce([P[:, 2] - zb + .01, n[2] - .025 - P[:, 2], v]))
    top = over(grown(clip(finer(T.piece("blouse", c1), .035), f), .010), [under], .008); T.add(top); T.hem(top, row, .028, d)
    sk = over(cinch(T, skirt(T, T.piece("robe"), c1, (20, 181), zb + .01, hem, .008, flare=.03), zb, body, .014), [under, legs], .010); T.add(sk); T.hem(sk, row, .040, d)
    T.wrist(1, top, .42, .95)
    if mantle:
        cape(T, mantle, [top, under], row=row, d=d)
    T.belt(zb, .052); buckle(T, under, zb, 1, -1)
    return top


def kid(T, c1, c3, row, girl=False):
    """아이 옷: 헐렁한 저고리에 끈 허리띠."""
    zb = 1.04
    if girl:
        top = neckline(T, T.piece("dress", c1, low(zb - .02))); T.add(top); collar_shirt(T, top, "bone")
        T.hem(top, row, .022, where=lambda q: q[2] > 1.2 and abs(q[0]) < .13)
        sk = cinch(T, T.piece("robe", c3, both(high(zb + .01), low(.30), inside)), zb, T.piece("dress"), .004); T.add(sk); T.hem(sk, row, .040)
        boots(T, "hide")
    else:
        T.add(T.piece("breeches", c3)); boots(T, "hide")
        top = cinch(T, T.piece("tunic", c1, low(.66)), zb, T.piece("vest")); T.add(top); T.hem(top, row, .040)
    T.belt(zb, .045, row=2)


# 이름 첫 글자 = 뼈대(m 남자, f 여자). 얼굴은 사람마다 하나뿐이고 옷도 저마다 다르다.
PEOPLE = {
    "m_ray": ("Male_Adult_06", lambda T: coat_long(T, "slate", "bone", "umber")),
    "m_dan": ("Male_Adult_02", lambda T: vest_worker(T, "madder", "bone", "soot")),
    "m_elm": ("Gardener_Male_01", lambda T: robe_panel(T, "ash", "ink", 0, "ink")),
    "m_fin": ("Male_Adult_01", lambda T: coat_long(T, "umber", "flax", "soot", 4)),
    "m_noa": ("Male_Adult_08", lambda T: tunic_belt(T, "moss", "umber", 1, sash="walnut")),
    "m_ryu": ("Male_Adult_09", lambda T: coat_long(T, "ink", "ash", "soot", 7, hem=.26, pouch=1)),
    "m_sol": ("Male_Adult_04", lambda T: tunic_belt(T, "flax", "walnut", 4, mantle="madder")),
    "m_ban": ("Male_Adult_10", lambda T: vest_worker(T, "rust", "flax", "umber", 2, None)),
    "m_gil": ("Male_Adult_11", lambda T: tunic_belt(T, "slate", "soot", 1, pouch=2)),
    "m_dex": ("Male_Adult_12", lambda T: coat_long(T, "madder", "bone", "umber", 0, hem=.46)),
    "m_old": ("Male_Adult_13", lambda T: robe_panel(T, "moss", "walnut", 2, "walnut")),
    "m_han": ("Male_Adult_14", lambda T: vest_worker(T, "walnut", "ash", "soot", 1, "hide_r")),
    "m_leo": ("Male_Adult_16", lambda T: coat_long(T, "pine", "bone", "umber", 2, hem=.40)),
    "m_kai": ("Male_Adult_20", lambda T: tunic_belt(T, "ash", "soot", 0, mantle="slate")),
    "m_jun": ("Business_Male_02", lambda T: coat_long(T, "plum", "bone", "soot", 7)),
    "m_ace": ("Business_Male_01", lambda T: robe_panel(T, "bone", "woad", 0)),
    "m_roy": ("Business_Male_03", lambda T: coat_long(T, "hide_d", "slate", "soot", 3, hem=.52, pouch=1)),
    "m_ted": ("Business_Male_05", lambda T: vest_worker(T, "ochre", "bone", "umber", 4, None)),
    "m_ulf": ("Business_Male_07", lambda T: vest_worker(T, "soot", "rust", "umber")),
    "m_bor": ("Medical_Male_01", lambda T: smith(T, "ash", "soot")),
    "m_sid": ("Sports_Male_01", lambda T: hooded(T, "walnut", "flax", 2)),
    "m_tom": ("Sports_Male_02", lambda T: hooded(T, "slate", "ash", 0, long=False)),
    "m_rex": ("Sports_Male_03", lambda T: tunic_belt(T, "rust", "umber", 4, sash="ink")),
    "m_gus": ("Male_Adult_03", lambda T: coat_long(T, "ash", "walnut", "umber", 1, hem=.30, mantle="umber")),
    "m_mas": ("Male_Adult_18", lambda T: hooded(T, "ink", "plum", 7)),
    "m_ivo": ("Sports_Male_04", lambda T: hooded(T, "umber", "ash", 1, long=False, c3="soot")),
    "m_abe": ("Business_Male_04", lambda T: hooded(T, "moss", "umber", 1)),
    "m_ned": ("Business_Male_06", lambda T: hooded(T, "madder", "ash", 4, long=False)),
    "m_ott": ("Medical_Male_03", lambda T: tunic_belt(T, "umber", "soot", 2, sash="ash", pouch=2)),
    "m_kid1": ("Male_Child_01", lambda T: kid(T, "ochre", "umber", 1)),
    "m_kid2": ("Male_Child_02", lambda T: kid(T, "slate", "soot", 4)),
    "f_ann": ("Female_Adult_15", lambda T: gown_f(T, "bone", "slate", "woad")),
    "f_mira": ("Female_Adult_01", lambda T: wrap_f(T, "flax", "umber", "madder")),
    "f_lin": ("Female_Adult_05", lambda T: gown_f(T, "madder", "umber", "plum", 4)),
    "f_sia": ("Female_Adult_07", lambda T: gown_f(T, "ash", "soot", "pine", 0, mantle="pine")),
    "f_eve": ("Female_Adult_03", lambda T: wrap_f(T, "ash", "soot", "ink", 0)),
    "f_una": ("Female_Adult_04", lambda T: coat_f(T, "rust", "bone", "umber", 1)),
    "f_rin": ("Female_Adult_08", lambda T: gown_f(T, "moss", "walnut", "flax", 2)),
    "f_hana": ("Female_Adult_09", lambda T: gown_f(T, "flax", "umber", "walnut", 1, mantle="rust")),
    "f_joy": ("Female_Adult_11", lambda T: gown_f(T, "ochre", "madder", "umber", 4)),
    "f_bel": ("Female_Adult_13", lambda T: coat_f(T, "woad", "bone", "soot", 0)),
    "f_dia": ("Female_Adult_14", lambda T: coat_f(T, "pine", "flax", "umber", 2)),
    "f_ivy": ("Female_Adult_17", lambda T: gown_f(T, "slate", "ash", "madder", 4, bodice="hide_d")),
    "f_lou": ("Female_Party_01", lambda T: wrap_f(T, "bone", "walnut", "moss", 2)),
    "f_zoe": ("Female_Party_02", lambda T: gown_f(T, "rust", "ink", "ochre", 4)),
    "f_sera": ("Female_Adult_02", lambda T: gown_f(T, "ink", "soot", "ash", 0, mantle="ash"), "grey"),
    "f_nia": ("Business_Female_01", lambda T: coat_f(T, "madder", "ochre", "umber", 0)),
    "f_mei": ("Sports_Female_02", lambda T: wrap_f(T, "walnut", "soot", "slate", 0)),
    "f_yun": ("Business_Female_04", lambda T: coat_f(T, "ink", "ash", "soot", 7, hem=.28)),
    "f_oma": ("Medical_Female_03", lambda T: gown_f(T, "umber", "ash", "moss", 1, mantle="moss"), "grey"),
    "f_kid1": ("Female_Child_01", lambda T: kid(T, "madder", "umber", 1, True)),
    "f_kid2": ("Female_Child_02", lambda T: kid(T, "moss", "walnut", 2, True), "scarf"),
}


def warm(a, im):
    """누렇게 뜬 살빛 몇 벌만 가라앉힌다."""
    if a.name not in ("Male_Adult_10", "Female_Adult_11", "Business_Female_01", "Female_Party_02", "Female_Child_02"):
        return im
    v = np.asarray(im) / 255.0
    return Image.fromarray((np.clip(v * ([.99, .98, 1.05] if a.name in ("Female_Adult_11", "Female_Child_02") else [.97, .95, 1.18]), 0, 1) * 255).astype(np.uint8))


def mended(name, im):
    """얼굴 그림 손질: 속에 받쳐 입은 흰 티셔츠, 머리 가닥 사이로 드러나는 그늘진 이마."""
    if name not in ("Male_Adult_18", "Female_Adult_13", "Female_Adult_11", "Female_Child_02"):
        return im
    a = np.asarray(im).astype(float) / 255
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w] / h
    if name == "Female_Adult_11":                                               # 샛노란 머리끈 → 가죽 끈
        m = np.clip((a[..., 1] - a[..., 2] - .28) / .10, 0, 1)[..., None]
        a = a * (1 - m) + a.mean(2, keepdims=True) * [.62, .40, .26] * m
    elif name == "Female_Child_02":                                             # 진분홍 두건 → 흙빛 물
        m = np.clip((a[..., 2] - a[..., 1] - .012) / .03, 0, 1) * (yy < .80)[..., None]
        a = a * (1 - m) + (a @ [.4, .3, .3])[..., None] * [1.25, .92, .70] * m
    elif name == "Male_Adult_18":
        m = (yy > .55) & (yy < .80) & (xx > .14) & (a.min(2) > .32)
        m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))) / 255.0
        a = a * (1 - m[..., None]) + a * m[..., None] * [.24, .22, .20]
    else:
        lo = np.interp(xx, [.27, .33, .52, .60], [.30, .30, .165, .14])       # 이마 그늘과 살의 경계
        m = np.clip((lo - yy) / .02, 0, 1) * ((xx > .24) & (xx < .60))
        hair = np.roll(a, (int(.03 * h), int(.22 * w)), (0, 1))
        a = a * (1 - m[..., None]) + hair * m[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def greyed(im, face):
    """머리카락을 세게 한다. face면 얼굴 안쪽(눈·눈썹·입)은 그대로 둔다."""
    a = np.asarray(im.convert("RGBA")).astype(float) / 255
    y = a[..., :3] @ [.3, .59, .11]
    m = np.ones_like(y)
    if face:
        warm = a[..., 0] - a[..., 2]
        h, w = y.shape
        yy, xx = np.mgrid[0:h, 0:w] / h
        m = np.clip((np.where(yy < .22, .58, .36) - y) / .12, 0, 1) * np.clip((.42 - warm) / .1, 0, 1)
        m *= np.clip((np.hypot((xx - .5) / .27, (yy - .60) / .30) - 1) / .12, 0, 1)
    g = np.clip(.30 + y * 1.55, 0, .86)[..., None] * np.array([1.0, .985, .96])
    a[..., :3] = a[..., :3] * (1 - m[..., None]) + g * m[..., None]
    r = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))
    return r


def sheets(src, out):
    """나눠 쓰는 그림: 옷감 스무 장 남짓·단·가죽."""
    os.makedirs(out, exist_ok=True)
    trim_sheet(out)
    leather_sheet(out)
    used = set()
    sk = {x: skeleton(f"{CHARS}/camp_{x}.glb") for x in "mf"}
    for what, (who, pick, kind) in CLOTH.items():
        bones = [n for n in sk["m"]["names"] if n != "root" and not n.startswith("skirt") and "leaf" not in n]
        a = Avatar(src, who, bones)
        c, uv = a.P[a.F], a.U[a.F].mean(1)
        tri = pick(a.cls, c[:, :, 2].mean(1), c[:, :, 2].max(1), uv[:, 0], uv[:, 1]) & (a.cls != "head")
        cloth_texture(a, what, tri, 1024 if kind == "wool" and not what.startswith("trews") else 512, out)


def build(src, out, only):
    os.makedirs(out, exist_ok=True)
    for sex, base, canon in (("m", "camp_m", "Male_Adult_11"), ("f", "camp_f", "Female_Adult_08")):
        if not any(n[0] == sex for n in only):
            continue
        sk = skeleton(f"{CHARS}/{base}.glb")
        bones = [n for n in sk["names"] if n != "root" and not n.startswith("skirt") and "leaf" not in n]
        Avatar.cache.clear()
        T = Tailor(src, out, bones, canon, set(CLOTH))
        Jc = T.J
        Jo = {n: np.linalg.inv(Z2Y) @ sk["world"][n][:3, 3] for n in bones}
        C = carry(Jc, Jo, Jo["Head"][2] / Jc["Head"][2])
        binds = {}
        for b in bones:
            m = np.eye(4)
            m[:3, :3] = Z2Y @ C[b][:, :3] @ Z2Y.T
            m[:3, 3] = Z2Y @ C[b][:, 3]
            binds[b] = np.linalg.inv(sk["world"][b]) @ m
        for name in [n for n in PEOPLE if n[0] == sex and n in only]:
            who, wear = PEOPLE[name][:2]
            grey = "grey" in PEOPLE[name]
            h = T.av(who)
            T.parts, T.gloves = [], None
            T.low_neck = h.P[h.F[h.cls == "head"].ravel()][:, 2].min() - h.J["Head"][2] < -.20
            face = T.face = neck_tuck(corners(h, h.cls == "head", bones, Jc, mat="head_" + name), Jc)
            if sex == "m" or not T.low_neck:
                if "scarf" not in PEOPLE[name]:
                    face = T.face = clip(face, lambda P: P[:, 2] - Jc["neck_01"][2] + .065)
            T.scarf = "scarf" in PEOPLE[name]
            wear(T)
            face = T.face
            hands = T.av({"Gardener_Male_01": "Male_Adult_03"}.get(who, who))
            covered = any(p["mat"] == "ppl_hood" for p in T.parts)
            c0, c1 = Jc["neck_01"], Jc["Head"]
            if covered:                                                       # 두건 밑 머리통을 조금 줄여 천을 뚫지 않게
                P = face["P"]
                t = np.clip(np.maximum((P[:, 1] - c1[1] + .01) / .03, (P[:, 2] - c1[2] - .150) / .025), 0, 1)[:, None] * np.clip((P[:, 2:] - c1[2]) / .03, 0, 1)
                o = c1 + [0, .01, .07]
                P[:] = o + (P - o) * (1 - .13 * t)
            if h.name == "Female_Adult_13":                                    # 앞머리 가닥을 뚫고 나오던 이마 위쪽을 들인다
                P = face["P"]
                o = c1 + [0, .01, .07]
                P[:] = o + (P - o) * (1 - .06 * np.clip((P[:, 2:] - c1[2] - .125) / .025, 0, 1))
            if "scarf" in PEOPLE[name]:
                q = over(face, [p for p in T.parts if p["mat"] == "ppl_dress"], .012)
                face["P"] = np.where(face["P"][:, 2:] < c1[2] - .03, q["P"], face["P"])
            for i, p in enumerate([] if "scarf" in PEOPLE[name] else T.parts):  # 깃이 목살에 파묻히지 않게
                if p["mat"] in ("ppl_leather",) or p.get("still"):
                    continue
                d = np.linalg.norm((p["P"] - c0) * [1, 1, .8], axis=1)
                if covered:
                    d = np.where(p["P"][:, 2] > c0[2] - .03, 0, d)
                if (d < .17).any():
                    q = over(p, [face], .008 if p["mat"] != "ppl_trim" else .012)
                    w = np.clip((.18 - d) / .03, 0, 1)[:, None]
                    p["P"] = p["P"] * (1 - w) + q["P"] * w
            if T.gloves:
                T.add(T.piece("gloves", T.gloves))
            else:
                p = corners(hands, hands.cls == "hand", bones, Jc, mat="skin_" + hands.name)
                for s_, e_ in (("l", 1), ("r", -1)):
                    a_, b_ = Jc["lowerarm_" + s_], Jc["hand_" + s_]
                    x_ = (b_ - a_) / ((b_ - a_) @ (b_ - a_))
                    p = clip(p, np.where(p["P"][:, 0] * e_ > 0, (p["P"] - a_) @ x_ - .80, 1))
                T.add(p)
            T.add(face)
            if (h.cls == "opacity").any() and not covered:
                hair = corners(h, h.cls == "opacity", bones, Jc, mat="hair_" + name)
                o = hair["P"] - (Jc["Head"] + [0, .02, .07])                       # 겹친 머리카락 판의 뒷면이 까맣게 지지 않게 빛을 머리 둥근 겉으로 받는다
                o /= np.linalg.norm(o, axis=1, keepdims=True)
                n = hair["N"] * np.sign((hair["N"] * o).sum(1, keepdims=True) + 1e-6)
                hair["N"] = n * .45 + o * .55
                t = hair["P"][hair["F"]]
                back = (np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * o[hair["F"][:, 0]]).sum(1) < 0
                hair["F"][back] = hair["F"][back][:, ::-1]
                T.add(hair)
                im = h.picture("opacity", "color").convert("RGBA").resize((1024, 1024), Image.LANCZOS)
                if h.name == "Female_Adult_11":
                    al = im.getchannel("A")
                    im = mended(h.name, im.convert("RGB")).convert("RGBA")
                    im.putalpha(al)
                (greyed(im, False) if grey else im).save(f"{out}/hair_{name}_diff.webp", quality=90, method=4)
            im = mended(h.name, warm(h, h.picture("head", "color").convert("RGB").resize((1024, 1024), Image.LANCZOS)))
            (greyed(im, True).convert("RGB") if grey else im).save(f"{out}/head_{name}_diff.jpg", quality=91)
            h.picture("head", "normal").convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f"{out}/head_{name}_nor.jpg", quality=91)
            if not T.gloves:
                for w in ("color", "normal"):
                    im = hands.picture("body", w).convert("RGB").resize((512, 512), Image.LANCZOS)
                    (warm(hands, im) if w == "color" else im).save(f"{out}/skin_{hands.name}_{'diff' if w == 'color' else 'nor'}.jpg", quality=91)
            shade(T.parts)
            glb = Glb(sk)
            glb.person(name, T.parts, bones, binds)
            glb.save(f"{out}/{name}.glb")
            print(name, sum(len(p["F"]) for p in T.parts), "면", len({p["mat"] for p in T.parts}), "재질", flush=True)


def import_notes(out):
    """그림마다 Godot 들이기 설정(크기 줄인 저장·밉맵, 법선 그림 표시)을 미리 적는다."""
    for f in glob.glob(out + "/*.jpg") + glob.glob(out + "/*.webp"):
        if not os.path.exists(f + ".import"):
            nor = f.endswith("_nor.jpg")
            open(f + ".import", "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n[params]\n\n'
                                           'compress/mode=2\ncompress/high_quality=false\ncompress/normal_map=%d\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\n' % (1 if nor else 2))


if __name__ == "__main__":
    # people.py <npz 폴더> <내놓을 폴더> sheets | all | 이름…      (all은 네 갈래로 나눠 굽는다)
    src, out, what = sys.argv[1], sys.argv[2], sys.argv[3:] or ["all"]
    if what == ["all"]:
        import subprocess
        names = list(PEOPLE)
        jobs = [subprocess.Popen([sys.executable, __file__, src, out, *a]) for a in [["sheets"]] + [names[i::3] for i in range(3)]]
        if any([j.wait() for j in jobs]):
            sys.exit(1)
        import_notes(out)
    elif what == ["sheets"]:
        sheets(src, out)
    else:
        build(src, out, what)
