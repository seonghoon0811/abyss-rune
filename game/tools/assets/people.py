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


# 요즘 장신구(진주 목걸이·귀걸이): 그림 자리로 찾아 뺀다
JEWEL = {"Female_Adult_15": [("head", 0, 0, .105, .06)], "Female_Adult_02": [("head", .12, .66, .20, .78)]}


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
        for part, u0, v0, u1, v1 in JEWEL.get(name, []):
            q = self.U[self.F].mean(1) * [1, -1] + [0, 1]
            self.cls[(self.cls == part) & rng(q[:, 0], u0, u1) & rng(q[:, 1], v0, v1)] = "jewel"
        if "Female" in name:
            self.studs()

    def studs(self):
        """귀 언저리에 따로 뜬 작은 도형 = 귀걸이."""
        k = weld(self.P)
        for part in ("head", "opacity"):
            t = np.where(self.cls == part)[0]
            if not len(t):
                continue
            p = np.arange(k.max() + 1)

            def find(a):
                while p[a] != a:
                    p[a] = p[p[a]]
                    a = p[a]
                return a
            for a, b, c in k[self.F[t]]:
                ra = find(a)
                p[find(b)] = ra
                p[find(c)] = ra
            g = np.array([find(a) for a in k[self.F[t][:, 0]]])
            for i in np.unique(g):
                q = self.P[self.F[t[g == i]].ravel()] - self.J["Head"]
                m, e = (q.min(0) + q.max(0)) / 2, q.max(0) - q.min(0)
                if .045 < abs(m[0]) < .10 and -.03 < m[2] < .075 and -.05 < m[1] < .05 and e.max() < .07:
                    self.cls[t[g == i]] = "jewel"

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
    "tunic": [(.470, .505, .540, .745, -.072, 0), (.532, .590, .612, .712, -.137, 0), (.092, .680, .126, .790, .034, 0), (.884, .680, .908, .790, -.028, 0)],
    "robe": [(.482, .520, .535, .735, -.055, .02), (.530, .580, .615, .700, -.13, .02)],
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
    if k > 1.3:                                                                # 때와 닳은 자리: 큰 얼룩·튄 흙 점·보풀 인 데
        g_ = np.random.default_rng(len(name) * 7 + ord(name[0]))
        cloud = lambda c: np.asarray(Image.fromarray(g_.normal(size=(c, c)).astype(np.float32)).resize((size, size), Image.BICUBIC))
        big, mid_, small = cloud(9), cloud(26), cloud(110)
        dirt = np.clip((big * .7 + mid_ * .5 - .45) / 1.3, 0, 1) * .22 + np.clip((small + mid_ * .5 - 1.9) / 1.2, 0, 1) * .08
        rub = np.clip((cloud(14) * .7 + cloud(150) * .5 - 1.0) / .9, 0, 1) * .12
        w_ = m[..., None] * 1.0
        r = np.clip(r * (1 - dirt[..., None] * [.80, .95, 1.10] * w_) + rub[..., None] * w_ * .6, 0, 1)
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
SAME = (0, 4, 5, 7)     # 물들이지 않은 천빛 단


def joined(lines, P, gap=.045):
    """옷감이 살짝 벌어져 끊긴 가장자리 줄끼리 잇는다."""
    lines = [[list(a), b, c] for a, b, c in lines]
    i = 0
    while i < len(lines):
        for j in range(len(lines)):
            a, b = lines[i], lines[j]
            if i != j and not a[2] and not b[2] and np.linalg.norm(P[a[0][-1]] - P[b[0][0]]) < gap:
                a[0] += b[0]
                a[1] = np.r_[a[1], b[1]]
                del lines[j]
                i = -1
                break
        i += 1
    return lines


def trim(p, row, wide, dye=(1, 1, 1), lift=.0027, where=None, mat="ppl_trim", least=.12):
    """옷 끝을 따라 도는 단(두께 있음). row = 단 그림의 줄."""
    bv = tree(p)
    parts = []
    for line, inn, closed in joined(rims(p, where), p["P"]):
        P = p["P"][line]
        if not closed and len(line) > 12 and np.linalg.norm(P[0] - P[-1]) < .035:      # 옷감이 벌어진 틈 하나로 끊긴 고리는 잇는다
            closed = True
        if closed:
            P, inn, line = np.r_[P, P[:1]], np.r_[inn, inn[:1]], line + line[:1]
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        if s[-1] < least:
            continue
        n = max(4, int(s[-1] / (.012 if wide < .032 else .016)))
        t = np.linspace(0, s[-1], n + 1)
        v = np.stack([np.interp(np.clip(s[:, None] + [-.012, 0, .012], 0, s[-1]), s, P[:, i]) for i in range(3)], -1)
        v = (v[:, 1] - v[:, 0], v[:, 2] - v[:, 1])
        bend = (v[0] * v[1]).sum(1) / (np.linalg.norm(v[0], axis=1) * np.linalg.norm(v[1], axis=1) + 1e-9)
        for x in s[1:-1][bend[1:-1] < .75]:                                    # 뾰족한 모서리는 마디 하나를 그 자리에 맞춘다
            t[1:-1][np.abs(t[1:-1] - x).argmin()] = x
        at = lambda a: np.stack([np.interp(t, s, a[:, i]) for i in range(a.shape[1])], 1)
        e, d = at(P), at(inn)
        for _ in range(4):                                                    # 가위 자국의 톱니를 고르고(뾰족한 모서리는 남긴다)
            q = (np.r_[e[-2:-1] if closed else e[:1], e[:-1]] + 2 * e + np.r_[e[1:], e[1:2] if closed else e[-1:]]) / 4
            keep_ = np.r_[1.0, [((e[i] - e[i - 1]) @ (e[i + 1] - e[i])) / (np.linalg.norm(e[i] - e[i - 1]) * np.linalg.norm(e[i + 1] - e[i]) + 1e-9) for i in range(1, n)], 1.0]
            e = np.where((keep_ < .35)[:, None], e, q)
        e = e - d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9) * .0018 * min(1, wide / .02)
        raw = d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9)
        for _ in range(3):                                                    # 안쪽 방향을 고르게
            q = np.r_[d[-2:-1] if closed else d[:1], d, d[1:2] if closed else d[-1:]]
            d = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        d = d / np.clip((d * raw).sum(1, keepdims=True), .62, 1)               # 모서리에서도 너비가 줄지 않게(액자 모서리처럼)
        rows = [settle(p, bv, e + d * wide * f) for f in (0, .33, .66, 1)]
        e0, n0, w0 = rows[0]
        S = [(e - n0 * .004, -d * .6 - n0 * .4, w0, 0), (e - d * .002 + n0 * lift, n0 - d * .5, w0, .06)]
        for (c, nn, w), f in zip(rows[1:], (.33, .66, 1)):
            S.append((c + nn * lift, nn, w, .06 + .9 * f))
        c, nn, w = rows[3]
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
        if p.get("tool"):                                                     # 옛 몸에서 옮겨 온 연장·무기는 제 색 그대로
            continue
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
        if not skin and not p["mat"].startswith("hair"):
            q, nz = p["P"], np.zeros(len(p["P"]))                             # 물이 고르지 않게 든 천 + 볕에 바랜 어깨 + 길에서 튄 흙
            wob = lambda f, k0: np.sin(q[:, 0] * f + 2.1 * np.sin(q[:, 2] * f * .55 + k0)) * np.sin(q[:, 2] * f * .75 + 1.7 * np.sin(q[:, 1] * f * .95 + k0))
            p["C"] = p["C"] * (1 + .13 * wob(31, 0) - .10 * np.clip(wob(13, 2), 0, 1))[:, None]
            nz = p["N"][:, 2] / (np.linalg.norm(p["N"], axis=1) + 1e-9)
            sun = np.clip((nz - .35) / .5, 0, 1)[:, None] * np.clip((q[:, 2] - 1.2) / .15, 0, 1)[:, None] * (.22 if p["mat"] not in ("ppl_leather", "ppl_trim") else .10)
            y = (p["C"] @ [.2126, .7152, .0722])[:, None]
            p["C"] = p["C"] * (1 - sun) + (y * [1.35, 1.27, 1.12]) * sun
            line = .50 + .10 * wob(19, 1) + .05 * wob(47, 3)                   # 흙이 튄 높이는 들쭉날쭉하다
            mud = np.clip((line - q[:, 2]) / .42, 0, 1)[:, None] ** 1.25 * .62
            p["C"] = p["C"] * (1 - mud) + np.array([.185, .145, .105]) * mud
        p["C"] = p["C"] * ((.78 + .22 * a) if p.get("bare") else (.55 + .45 * a) if skin else (.22 + .78 * a ** 1.1))[k][:, None]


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
        bones = bones + [b for b in self.at if b not in bones] if getattr(self, "whole", False) else bones      # 온 뼈대(치마 뼈까지)를 남겨야 옛 동작이 제 뼈를 찾는다
        ibm = np.stack([(binds[b] if b in binds else np.linalg.inv(self.sk["world"][b])).T for b in bones]).astype("<f4").reshape(-1, 16)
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
    """옷 끝에 두르는 단 여덟 줄. 0 겹 호 고랑 / 1 가죽 두 줄 바늘땀 / 2 꼰 끈 / 3 못 박은 쇠 / 4 비스듬한 고랑 / 5 접은 단 / 6 허리띠 / 7 긴 누빔 주름.
    0·4·5·7은 물들이지 않은 천빛이라 옷과 같은 물을 들인다. 글자처럼 읽히는 무늬와 보석은 넣지 않는다."""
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

    # 0 파인 고랑: 휩쓸기 룬처럼 한 점을 안고 도는 겹 호. 글자가 아니라 같은 천을 눌러 누빈 골
    def arcs(d):
        for i in range(-1, 9):
            up = i % 2
            cx, cy = (i + .5) * R, (-.10 if up else 1.10) * R
            for j, q in enumerate((.42, .60, .78, .95)):
                a0, a1 = [(24, 150), (38, 158), (28, 140), (44, 132)][(j + i) % 4]
                d.arc([cx - q * R, cy - q * R, cx + q * R, cy + q * R], a0 + (0 if up else 180), a1 + (0 if up else 180), fill=255, width=int(R * (.055 - .006 * j)))
    furrow = lambda g, st, dark: np.repeat((.5 * (.84 + .30 * weave * (1 - g)) * (1 - dark * g) * (1 + .75 * st) * (1 - .30 * seam))[..., None], 3, 2)
    seam = np.maximum(band(-.02, .05, .03), band(.95, 1.02, .03))              # 옷에 박힌 자리의 눌린 그늘
    fell = np.maximum(stitch(.10, 8, .010), stitch(.90, 8, .010))              # 같은 빛 실로 뜬 바늘땀
    g = draw(arcs, 3) * band(.16, .84, .04)
    add(furrow(g, fell, .42), .5 * band(.02, .98, .05) - g * .55 + weave * .10 + fell * .16, .92, 0.0)
    # 1 가죽 두 줄 바늘땀
    st = np.maximum(stitch(.2), stitch(.8))
    n = noise(.25) * .6 + noise(.06) * .4
    b = band(.0, 1.0, .06)
    add(mix((.085, .052, .034), (.26, .20, .13), st) * (.7 + .6 * n)[..., None], b * .6 + n * .25 + st * .35 - .2 * band(.14, .26, .05) - .2 * band(.74, .86, .05), .55 + .2 * n, 0.0)
    # 2 꼰 끈
    p = np.abs(np.sin((xx * 3 + yy * .9) * np.pi)) * band(.02, .5, .2) + np.abs(np.sin((xx * 3 - yy * .9) * np.pi)) * band(.5, .98, .2)
    add(mix((.060, .048, .036), (.21, .17, .12), p) * (.8 + .4 * thread)[..., None], p + .1 * thread, .85, 0.0)
    # 3 못 박은 쇠
    cx, cy = ((xx % .5) - .25), yy - .5
    stud = np.clip(1 - (cx ** 2 + cy ** 2) / .022, 0, 1) ** .5
    n = noise(.12) * .6 + noise(.03) * .4
    ed = np.maximum(band(.0, .1, .03), band(.9, 1.0, .03))
    add(mix((.16, .15, .14), (.34, .31, .27), np.clip(stud + ed, 0, 1) * .8) * (.6 + .7 * n)[..., None], stud * 1.3 + ed * .5 + n * .1, .38 + .3 * n, .85)
    # 4 비스듬히 팬 고랑 네댓 줄씩(버팀 룬의 결)
    def slant(d):
        for i in range(-1, 9):
            for j, (h0, h1) in enumerate(((.18, .80), (.26, .84), (.16, .70), (.30, .82))):
                x = (i + .12 + .16 * j + .03 * ((i * 7 + j * 5) % 3)) * R
                d.line([(x, h1 * R), (x + (h1 - h0) * R * .52, h0 * R)], fill=255, width=int(R * .050))
    g = draw(slant, 3)
    add(furrow(g, fell, .42), .5 * band(.02, .98, .05) - g * .55 + weave * .10 + fell * .16, .92, 0.0)
    # 5 접은 단: 같은 천을 접어 넣고 성기게 뜬 바늘땀 한 줄
    st, st_ = stitch(.76, 6, .020), band(.70, .82, .02)
    add(furrow(.6 * np.clip(st_ - st, 0, 1), st, .45), band(.02, .98, .06) * .5 + weave * .12 + st * .22 - .22 * band(.74, .86, .03) * (1 - st), .92, 0.0)
    # 6 허리띠
    n = noise(.25) * .5 + noise(.05) * .5
    st = np.maximum(stitch(.13, 6, .016), stitch(.87, 6, .016))
    gr = np.maximum(band(.2, .25, .015), band(.75, .8, .015))
    wear = np.clip(np.abs(yy - .5) * 2 - .8, 0, 1) * 3
    add(mix((.075, .040, .024), (.30, .22, .13), np.clip(st + wear * n * .8, 0, 1)) * (.65 + .7 * n)[..., None] * (1 - .55 * gr)[..., None], band(0, 1, .06) * .6 + n * .18 + st * .25 - gr * .35, .5 + .22 * n, 0.0)
    # 7 길게 눌러 박은 주름 세 줄(줄마다 끝이 다르다)
    long_ = lambda y, x0, x1: band(y - .035, y + .035, .025) * np.clip(np.minimum((xx % 4) - x0, x1 - (xx % 4)) / .06, 0, 1)
    g = np.maximum.reduce([long_(.28, .15, 3.7), long_(.50, .5, 2.4), long_(.50, 2.7, 3.9), long_(.72, .1, 3.2)])
    add(furrow(g, fell, .38), .5 * band(.02, .98, .05) - g * .5 + weave * .10 + fell * .16, .92, 0.0)
    half = lambda a: np.asarray(Image.fromarray(a).resize((S, S), Image.LANCZOS))
    c = (srgb(np.clip(np.concatenate(col), 0, 1)) * 255).astype(np.uint8)
    Image.fromarray(half(c)).save(f"{out}/ppl_trim_diff.jpg", quality=92)
    h = np.concatenate(hei)
    Image.fromarray(half(relief(h, 2.2))).save(f"{out}/ppl_trim_nor.jpg", quality=92)
    o = np.stack([np.ones_like(h), np.concatenate(rou), np.concatenate(met)], -1)
    Image.fromarray(half((o * 255).clip(0, 255).astype(np.uint8))).save(f"{out}/ppl_trim_orm.jpg", quality=92)


def unseen(parts, deep=.05):
    """갑옷과 겉옷에 완전히 덮여 어느 쪽에서도 보이지 않는 천 조각을 덜어 낸다."""
    from mathutils import Vector
    al = merge([q | {"mat": ""} for q in parts if not q["mat"].startswith("hair")])
    bv = tree(al)
    out = []
    for q in parts:
        if q.get("tool") or q["mat"].startswith("hair"):
            out.append(q)
            continue
        T3, n = q["P"][q["F"]], q["N"][q["F"]].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        spots = np.concatenate([T3.mean(1)[:, None], T3 * .9 + T3.mean(1)[:, None] * .1], 1)
        keep = np.ones(len(T3), bool)
        for i in range(len(T3)):
            a = np.cross(n[i], [.3, .5, .8]); a /= np.linalg.norm(a) + 1e-9
            b = np.cross(n[i], a)
            rays = [n[i]] + [n[i] * .45 + (a * np.cos(t) + b * np.sin(t)) * .89 for t in np.arange(6) * np.pi / 3]
            keep[i] = any(bv.ray_cast(Vector(s + n[i] * .0012), Vector(r), deep if j == 0 else deep * 1.8)[0] is None for s in spots[i] for j, r in enumerate(rays))
        if keep.any():
            out.append(q | {"F": q["F"][keep]})
    return out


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
    h = g * .55 - crease * .38 + blot * .12 + fine * .08
    v = MID * (1 + .13 * blot + .06 * fine) * (.80 + .22 * g) * (1 - .20 * crease)
    v = v + np.clip(blot - 1.0, 0, 2) * .10
    t = np.stack([v * 1.03, v, v * .95], -1)
    Image.fromarray((srgb(t.clip(0, 1)) * 255).astype(np.uint8)).save(f"{out}/ppl_leather_diff.jpg", quality=92)
    Image.fromarray(relief(h, 1.5)).save(f"{out}/ppl_leather_nor.jpg", quality=92)


def iron_sheet(out, S=512):
    """두드려 편 묵은 쇠: 넓은 망치 자국 + 긁힌 줄 + 패인 데 앉은 녹(이어 붙는 그림)."""
    from scipy.spatial import cKDTree
    from scipy.ndimage import gaussian_filter
    r = np.random.default_rng(23)
    y, x = np.mgrid[0:S, 0:S]
    q = np.c_[x.ravel(), y.ravel()] / S
    soft = lambda a, k=1.0: (lambda v: (v - v.mean()) / v.std())(gaussian_filter(r.random((S, S)), a, mode="wrap")) * k
    d, _ = cKDTree(r.random((420, 2)), boxsize=1).query((q + np.c_[soft(8, .006).ravel(), soft(8, .006).ravel()]) % 1, k=2)
    dent = np.clip((d[:, 1] - d[:, 0]).reshape(S, S) * 26, 0, 1) ** .6                       # 망치가 닿은 자리마다 얕게 오목하다
    big, mid, fine = soft(46), soft(11), soft(1.2)
    scr = np.zeros((S, S))
    for _ in range(150):                                                                     # 긁힌 줄
        a, l, x0, y0 = r.normal(.5, .5), r.uniform(12, 90), *r.uniform(0, S, 2)
        t = np.arange(0, l, .5)
        scr[(y0 + np.sin(a) * t).astype(int) % S, (x0 + np.cos(a) * t).astype(int) % S] = r.uniform(.3, 1)
    scr = gaussian_filter(scr, .7, mode="wrap") * 1.6
    rust = np.clip(big * .16 + mid * .22 + fine * .10 + (1 - dent) * .75 - .52, 0, .55)                  # 망치 자국 사이 패인 데에만 앉는다
    h = dent * .30 + mid * .10 + fine * .035 - scr * .16 - rust * .10
    v = MID * (.95 + .055 * mid + .05 * fine) * (.84 + .20 * dent) + scr * .16
    c = np.stack([v, v * .985, v * .955], -1)
    k = np.clip(rust * 1.25, 0, 1)[..., None]
    ru = MID * np.array([.62, .44, .33]) * (.75 + .16 * fine + .12 * mid)[..., None]
    c = c * (1 - k) + ru * k
    Image.fromarray((srgb(c.clip(0, 1)) * 255).astype(np.uint8)).save(f"{out}/ppl_iron_diff.jpg", quality=92)
    Image.fromarray(relief(h, 1.6)).save(f"{out}/ppl_iron_nor.jpg", quality=92)
    ro = (.40 + .07 * mid + .04 * fine - scr * .06) * (1 - k[..., 0]) + .66 * k[..., 0]
    me = .78 * (1 - .4 * k[..., 0])
    Image.fromarray((np.stack([np.ones((S, S)), ro, me], -1).clip(0, 1) * 255).astype(np.uint8)).save(f"{out}/ppl_iron_orm.jpg", quality=92)


def fur_sheet(out, S=512):
    """털 다발: 한 줄에 네 다발, 끝이 갈라지고 뿌리가 어둡다(투명 그림)."""
    from PIL import ImageDraw
    r = np.random.default_rng(31)
    A, V = Image.new("L", (S, S), 0), Image.new("L", (S, S), 90)
    da, dv = ImageDraw.Draw(A), ImageDraw.Draw(V)
    for i in range(1500):
        k = i % 4
        x0 = (k + .5 + r.normal(0, .17)) * S / 4
        ln, bend = r.uniform(.55, .98) * S * (1 - .5 * abs(x0 / (S / 4) - k - .5)), r.normal(0, 16) + ((x0 / (S / 4)) - k - .5) * 34
        t = np.linspace(0, 1, 12)
        q = np.c_[x0 + bend * t ** 1.8 + 3 * np.sin(t * 5 + i), t * ln]
        q[:, 0] = np.clip(q[:, 0], k * S / 4 + 2, (k + 1) * S / 4 - 3)
        g = int(np.clip(r.normal(135, 42), 40, 245))
        for a, b, tt in zip(q, q[1:], t):
            w = 4 if tt < .5 else 3 if tt < .8 else 2
            da.line([tuple(a), tuple(b)], fill=255, width=w); dv.line([tuple(a), tuple(b)], fill=int(g * (.42 + .75 * tt)), width=w)
    v = np.asarray(V, float) / 255
    im = Image.fromarray((np.stack([v, v * .95, v * .88], -1) * 255).astype(np.uint8)).convert("RGBA")
    im.putalpha(A)
    im.save(f"{out}/hair_fur_diff.webp", quality=90, method=4)


## ───────── 옷 짓는 손 ─────────
# 물(염색): 이 세계에서 얻는 것 — 재·호두 껍질·꼭두서니·쪽·양파 껍질·이끼
DYE = {"ash": "625f5a", "soot": "3b3936", "bone": "9f9684", "flax": "857862", "walnut": "54422f", "umber": "3f3027", "madder": "683a30", "rust": "774b35",
       "woad": "3b4a58", "slate": "464e55", "ochre": "85693f", "moss": "4d503b", "pine": "34423a", "plum": "463a41", "hide": "6b4a33", "hide_d": "3d2b20", "hide_r": "7d4a30", "ink": "272b35"}


def faded(n):
    """잿물과 볕에 빛이 빠진 물: 원래 물에서 색 기운을 덜어 흙빛 쪽으로 보낸다."""
    c = hexc(DYE[n])
    if n.startswith("hide"):
        return c
    y = c @ [.2126, .7152, .0722]
    return (c * .58 + y * np.array([1.10, 1.0, .84]) * .42) * .92


def dye(n):
    return np.minimum(faded(n) / MID, 1) if isinstance(n, str) else np.ones(3) if n is None else np.asarray(n, float)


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

    def hem(self, p, row, wide=.028, d=None, where=None, lift=.0027):
        """덧단. 물을 따로 주지 않으면 그 옷과 같은 천을 한 물 짙게 들인 것(천에는 WORN이 한 번 더 곱해지니 여기서 맞춘다)."""
        c = dye(d)
        if row in SAME and d is None:
            c = np.median(p["C"], 0) * (.62 if p["mat"].startswith("ppl_") else 1) * [.72, .69, .65]
        return self.add(trim(p, row, wide, c, lift, where))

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
            self.hem(p, row, .022, lift=.002)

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
    h = .062 * np.clip((.664 - v) / .11, 0, 1) ** .55
    f = np.maximum(np.abs(u - .5) - h, .478 - v)
    return clip(p, np.where(np.abs(p["P"][:, 0]) < .2, f, 1))


def slit(T, top, deep=.085, wide=.030, row=5):
    """남자 저고리 앞목: 목둘레를 조금 낮추고 앞을 짧게 터서 같은 천으로 덧단을 댄다."""
    n = T.J["neck_01"]
    p = finer(top, .03)
    P = p["P"]
    k = np.clip((P[:, 2] - (n[2] - .035 - deep)) / deep, 0, 1.6)
    v = np.where((P[:, 1] < n[1]) & (P[:, 2] > n[2] - .04 - deep), np.abs(P[:, 0]) - wide * k ** .45, 1)
    ring = (np.linalg.norm((P - n + [0, 0, .005]) / [.074, .084, 1e3], axis=1) - 1) * .07        # 목에서 손가락 하나만큼 뗀다
    ring = np.where(P[:, 2] > n[2] - .05, ring, 1)
    p = clip(p, np.where(np.abs(P[:, 0]) < .2, np.minimum(v, ring), 1))
    collar_shirt(T, p, None)
    T.hem(p, row, .020, where=lambda q: q[2] > n[2] - .05 - deep and abs(q[0]) < .125 and np.hypot(q[0], q[1] - n[1]) < .16)
    return p


def chest(T, f, sheet, zs, cy, g, fv):
    """남자 목 아래: 목살에서 가슴까지 이어 만든 살."""
    from mathutils import Vector
    n = T.J["neck_01"]
    e_ = max(n[2] - .022, T.skin_end + .004)                                   # 제 살이 남아 있는 데까지는 그대로 쓴다
    zt = e_ + .010
    skin = sheet(lambda j: zt, zs[0] - .022, 26, 0, f["mat"], np.ones(3), False)
    for i, x in enumerate(skin["P"]):                                          # 윗끝은 목살에 붙이고 아래로 가며 가슴으로 옮긴다
        t = g(np.clip((x[2] - e_ + .024) / .028, 0, 1))
        if t > 0:
            co, _, k, _ = fv.find_nearest(Vector(x))
            tr = f["F"][k]
            v = np.array(co) - x
            skin["P"][i] = x + v * t * min(1, .014 / (np.linalg.norm(v) + 1e-9))
            nn = f["N"][tr].mean(0)
            skin["N"][i] = skin["N"][i] * (1 - t) + nn / np.linalg.norm(nn) * t
    skin["bare"] = True
    uv = []
    for x in skin["P"]:                                                        # 살 그림은 목 아래쪽을 되비춰 이어 쓴다
        q = x.copy()
        lo = e_
        if q[2] < lo:
            q[2] = lo + min((lo - q[2]) * .22, .022)
        co, _, i, _ = fv.find_nearest(Vector(q))
        tr = f["F"][i]
        b_ = np.linalg.lstsq(np.stack(list(f["P"][tr]), 1), np.array(co), rcond=None)[0].clip(0, 1)
        uv.append((b_ / (b_.sum() + 1e-9)) @ f["U"][tr])
    skin["U"] = np.array(uv)
    T.face = clip(f, lambda P: P[:, 2] - e_ - .002 - .22 * (P[:, 1] - cy))


def bosom(T, c):
    """여자 목 아래: 같은 바탕에서 어깨까지 살이 있는 몸(Female_Adult_15)의 목·가슴을 얼굴에 잇고, 속저고리에 가릴 데는 덜어 낸다."""
    from mathutils import Vector
    n, f = T.J["neck_01"], T.face
    a = T.av("Female_Adult_15")
    p = corners(a, a.cls == "head", T.bones, T.J, mat=f["mat"])
    p = clip(p, lambda P: np.minimum.reduce([n[2] + .012 - P[:, 2], P[:, 2] - n[2] + .22, .17 - np.abs(P[:, 0]),
                                       np.where(P[:, 1] > n[1] - .01, .070 - np.hypot(P[:, 0], P[:, 1] - n[1] - .012), 1)]))
    lum = np.asarray(T.skin_im.convert("RGB").resize((256, 256), Image.BOX)).astype(float)
    at = lambda U: lum[np.clip(U[:, 1] * 256, 0, 255).astype(int), np.clip(U[:, 0] * 256, 0, 255).astype(int)]
    ref = np.median(at(np.c_[np.linspace(.42, .58, 9), np.full(9, .70)]), 0)
    p = {k: p[k][p["F"].ravel()] for k in KEYS} | {"F": np.arange(p["F"].size).reshape(-1, 3), "mat": p["mat"]}
    tri = p["U"][p["F"]]
    look = np.stack([np.abs(at((tri * np.array(w_)[None, :, None]).sum(1)) - ref).max(1) for w_ in ((1 / 3, 1 / 3, 1 / 3), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8))]).max(0)
    for t in np.where(look > 46)[0]:                                           # 그림에 살이 없는 자리는 가슴 살 그림을 빌린다
        q = p["P"][p["F"][t]]
        p["U"][p["F"][t]] = np.c_[.5 + np.clip(q[:, 0], -.12, .12) * .5, .70 + np.clip(n[2] - q[:, 2], 0, .08) * .3]
    T.face = clip(f, lambda P: P[:, 2] - n[2] - .004)
    bv = tree(f)
    for i, x in enumerate(p["P"]):                                             # 윗끝은 제 목에 붙인다
        t = np.clip((x[2] - n[2] + .030) / .034, 0, 1)
        t = t * t * (3 - 2 * t)
        if t > 0:
            co, _, k, _ = bv.find_nearest(Vector(x))
            v = np.array(co) - x
            p["P"][i] = x + v * t * min(1, .022 / (np.linalg.norm(v) + 1e-9))
            nn = f["N"][f["F"][k]].mean(0)
            p["N"][i] = p["N"][i] * (1 - t) + nn / (np.linalg.norm(nn) + 1e-9) * t
    if c is not None:
        p = clip(p, lambda P: P[:, 2] - n[2] + np.where(P[:, 1] < n[1], .058 + .02 * np.exp(-(P[:, 0] / .05) ** 2), .03))
    T.add(p | {"still": True, "bare": True})


def collar_shirt(T, top, c="flax", row=5):
    """깊게 파인 목을 메운다: 목에서 가슴까지는 살, 그 아래는 둥글게 파인 속저고리(c가 없으면 모두 살)."""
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
    def at(z, j, k=0.0):
        """높이 z, 둘레 자리 j(0이 앞)의 겉 점."""
        t = g(np.clip((n[2] + .004 - z) / .040, 0, 1))
        r_ = np.clip((z - zs[0]) / max(zs[-1] - zs[0], 1e-6) * 13, 0, 13)
        i0 = int(r_); i1 = min(13, i0 + 1)
        x0, y0 = np.array(rows[i0]) * (1 - r_ + i0) + np.array(rows[i1]) * (r_ - i0)
        wide, front = w * (1 - t) + max(x0 + .022, .055) * t, (cy - y1) * (1 - t) + (cy - y0 - .003) * t
        front -= max(0, zs[0] + .006 - z) * .7                                 # 파인 끝 아래로는 겉옷 뒤로 물러난다
        h = 2 * np.pi * j / m
        sx, c_ = np.sin(h), np.cos(h)
        y = cy - (front * abs(c_) ** (1 - .45 * t) if c_ > 0 else (y2 - cy) * c_)
        return np.array([(wide + k) * sx, y - k * c_, z + .22 * (y - cy) * (1 - t)])
    m = 40
    zz = np.arange(14) / 13.0                                                   # 파인 가장자리의 잔 굴곡은 고른 곡선으로
    rows = np.stack([np.polyval(np.polyfit(zz, [r_[i] for r_ in rows], 2), zz) for i in (0, 1)], 1)
    base, bv = merge([top, f], ""), tree(merge([top, f], ""))
    fv = tree(f)

    def sheet(zt, zb, steps, k, mat, col, lip):
        """zt(j)에서 zb까지 드리운 한 장. lip이면 윗끝을 접어 두께를 낸다."""
        V, N, U, F = [], [], [], []
        ts = ([0.0] if lip else []) + list(np.linspace(0, 1, steps))
        for i, t in enumerate(ts):
            for j in range(m):
                z = zt(j) * (1 - t) + min(zb, zt(j) - .004) * t
                h = 2 * np.pi * j / m
                V.append(at(z, j, -.0035 if lip and i == 0 else k))
                N.append([np.sin(h), -np.cos(h), .15 + (1.2 if lip and i == 0 else 0)])
                U.append([(j / m + .5) % 1 * 2, (row + .1 + .8 * i / (len(ts) - 1)) / ROWS])
        for i in range(len(ts) - 1):
            for j in range(m):
                p, q = i * m + j, i * m + (j + 1) % m
                if np.cos(2 * np.pi * (j + .5) / m) < .1 and max(V[p + m][2], V[q + m][2]) < n[2] - .02:
                    continue
                F += [[p, p + m, q + m], [p, q + m, q]]
        V, N, F = np.array(V), np.array(N), np.array(F)
        e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])         # 부드러운 겉 방향은 실제 모양에서 잰다
        e *= np.sign((e * (N[F[:, 0]] + N[F[:, 1]])).sum(1, keepdims=True))
        s_ = np.zeros_like(V)
        for i in range(3):
            np.add.at(s_, F[:, i], e)
        r_ = m if lip else 0
        N[r_:] = (s_ / (np.linalg.norm(s_, axis=1, keepdims=True) + 1e-12))[r_:]
        bad = np.linalg.norm(N, axis=1) < .5
        N[bad] = [0, -1, 0]
        T.add({"P": V, "N": N / np.linalg.norm(N, axis=1, keepdims=True).clip(1e-9), "U": np.array(U), "W": settle(base, bv, V)[2], "F": F,
               "C": np.tile(col, (len(V), 1)), "K": np.zeros(len(V)), "mat": mat, "still": True})
        return T.parts[-1]
    from mathutils import Vector
    if T.sex == "f":
        if not T.low_neck:
            bosom(T, c)
    else:
        chest(T, f, sheet, zs, cy, g, fv)
    if c is not None:
        scoop = lambda j: n[2] - .014 - (.075 if T.low_neck else .034) * max(0, np.cos(2 * np.pi * j / m)) ** 1.5
        if zs[0] < n[2] - .075:
            sheet(scoop, zs[0] - .020, 12, .0035, "ppl_trim", dye(c) * [.80, .77, .73], True)


def headwear(T, h, kind, d, d2=None):
    """머릿수건(wrap)·귀와 목덜미까지 드리운 머리쓰개(veil): 머리통을 밖에서 재어 그 위에 천을 얹는다."""
    f = T.face
    bv = tree(f)
    from mathutils import Vector
    o = T.J["Head"] + [0, .005, .085]
    na, ne = 72, 18 if kind == "wrap" else 30
    az = np.linspace(-np.pi, np.pi, na, endpoint=False)                        # 0 = 앞
    # 아래 끝 높이: 이마 위 — 귀 위 — 뒤통수
    front, side, back = np.cos(az).clip(0) ** 1.5, 1 - np.abs(np.cos(az)) ** 1.5, (-np.cos(az)).clip(0) ** 1.5
    if kind == "wrap":
        zb = .040 * front + .008 * side - .040 * back
    else:                                                                     # 얼굴 옆(50~75도)에서 귀 앞으로 떨어진다
        t = np.clip((np.degrees(np.abs(az)) - 52) / 26, 0, 1)
        zb = .040 * (1 - t * t * (3 - 2 * t)) + (-.118 - .018 * np.cos(az * 2)) * t * t * (3 - 2 * t)
    if kind == "wrap":
        zb = zb + .006 * np.sin(az + .6)                                      # 사람이 두른 것이라 한쪽이 기운다
    R = np.zeros((ne, na))
    D = np.zeros((ne, na, 3))
    for i in range(ne):
        for j, a in enumerate(az):
            e0 = np.arcsin(np.clip(zb[j] / .105, -.9, .9)) if kind == "wrap" else np.arctan2(zb[j], .098)
            e = e0 + (np.pi / 2 - e0) * (i / (ne - 1))
            d_ = np.array([np.sin(a) * np.cos(e), -np.cos(a) * np.cos(e), np.sin(e)])
            q = bv.ray_cast(Vector(o + d_ * .3), Vector(-d_), .3)
            R[i, j] = .3 - q[3] if q[0] is not None else .10
            D[i, j] = d_
    from scipy.ndimage import median_filter
    R = median_filter(np.pad(R, ((0, 0), (9, 9)), "wrap"), (3, 9), mode="nearest")[:, 9:-9]
    for _ in range(5):                                                        # 머리카락 결이 비치지 않게 고른다
        m_ = (np.roll(R, 1, 1) + np.roll(R, -1, 1)) / 4 + R / 2
        m_[1:-1] = m_[1:-1] * .5 + (m_[:-2] + m_[2:]) * .25
        R = np.maximum(m_, R * .5 + m_ * .5)
    R[-1] = R[-1].mean()
    u = np.linspace(0, 1, ne)[:, None]
    if kind != "wrap":                                                        # 목으로 오목해지지 않고 관자에서 곧게 늘어진다
        hz = np.hypot(D[..., 0], D[..., 1])
        for j in range(na):
            for i in range(ne - 2, -1, -1):
                if D[i, j, 2] < .15:
                    R[i, j] = max(R[i, j], (R[i + 1, j] + .005) * hz[i + 1, j] * 1.002 / hz[i, j])
    if kind == "wrap":
        ph = az[None] * 1.0 + u * 5.2
        fold = np.abs(np.sin(ph * 3.5 + .8 * np.sin(az[None] * 3 + 1) + 9 * u)) ** .6 * np.clip(1.2 - u, 0, 1)
        T_ = .0065 + .0065 * fold
    else:
        dn = np.clip(-D[..., 2] * 1.6, 0, 1)                                    # 아래로 갈수록 세로 주름이 깊다
        fold = .5 + .5 * np.sin(az[None] * 11 + 1.3 * np.sin(az[None] * 3))
        T_ = .0085 + .010 * dn * fold + .002 * np.sin(az[None] * 5 + u * 6)
    P = o + D * (R + T_)[..., None]
    inn = o + D[0] * (R[0] - .004)[:, None]
    V = np.concatenate([inn, P.reshape(-1, 3)])
    rows_ = ne + 1
    F = []
    for i in range(rows_ - 1):
        for j in range(na):
            a, b = i * na + j, i * na + (j + 1) % na
            F += [[a, b, b + na], [a, b + na, a + na]]
    F = np.array(F)
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (e * (V[F[:, 0]] - o)).sum() < 0:
        F, e = F[:, ::-1], -e
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, F[:, i], e)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    N[-na:] = [0, 0, 1]
    th = np.r_[np.abs(az), np.tile(np.abs(az), ne)]
    U = np.c_[.40 + .20 * th / np.pi, .05 + .22 * np.r_[np.zeros(na), np.repeat(u[:, 0], na)]]
    C = np.tile(dye(d), (len(V), 1))
    C *= np.r_[np.full(na, .5), ((.45 + .55 * fold) if kind == "wrap" else (1 - .35 * dn * (1 - fold))).ravel()][:, None]
    W = np.zeros((len(V), len(T.bones))); W[:, T.bones.index("Head")] = 1
    T.add({"P": V, "N": N, "U": U, "W": W, "F": F, "C": C, "K": np.zeros(len(V)), "mat": "ppl_tunic", "still": True})
    if d2:                                                                    # 이마를 두른 가죽 끈
        bv2 = tree({"P": P.reshape(-1, 3), "F": F[F.min(1) >= na] - na})
        Q, Nq = [], []
        for a in az:
            for k_, (dz, ou) in enumerate(((-.008, .0), (-.006, .004), (.006, .004), (.008, .0))):
                c = np.array([0, o[1], o[2] + .052 + .004 * np.cos(a) - .010 * (-np.cos(a)) + dz])
                v = np.array([np.sin(a), -np.cos(a), 0])
                q = bv2.ray_cast(Vector(c + v * .3), Vector(-v), .3)
                Q.append((np.array(q[0]) if q[0] is not None else c + v * .1) + v * ou); Nq.append(v + [0, 0, dz * 40])
        Fq = [[i * 4 + k_, ((i + 1) % na) * 4 + k_, ((i + 1) % na) * 4 + k_ + 1] for i in range(na) for k_ in range(3)] + [[i * 4 + k_, ((i + 1) % na) * 4 + k_ + 1, i * 4 + k_ + 1] for i in range(na) for k_ in range(3)]
        Nq = np.array(Nq)
        T.add({"P": np.array(Q), "N": Nq / np.linalg.norm(Nq, axis=1, keepdims=True), "U": np.array([[i / 9, .1 + k_ * .04] for i in range(na) for k_ in range(4)]), "W": np.tile(W[0], (na * 4, 1)), "F": np.array(Fq),
               "C": np.tile(dye(d2), (na * 4, 1)), "K": np.zeros(na * 4), "mat": "ppl_leather", "still": True})
    if kind == "wrap":                                                        # 뒤통수에 묶은 매듭과 늘어진 두 끝
        w1 = W[0]
        k = o + np.array([.012, 0, 0]) + D[1][0] * (R[1][0] + .012)
        q = lump(k, (.040, .026, .030), w1, dye(d) * .85, "ppl_tunic", .9)
        q["U"] = .45 + q["U"] * .1
        T.add(q | {"still": True})
        for sx, ln in ((-.014, .085), (.016, .060)):
            g_ = np.linspace(0, 1, 7)
            c = k + np.stack([sx * (g_ * 1.6), .010 + .006 * np.sin(g_ * 5), -.008 - ln * g_], 1)
            hw = .007 + .009 * g_
            P2 = np.concatenate([c - np.c_[hw, 0 * hw, 0 * hw], c + [0, .004, 0], c + np.c_[hw, 0 * hw, 0 * hw]])
            F2 = np.array([[x + y * 7, x + 1 + y * 7, x + 8 + y * 7] for x in range(6) for y in (0, 1)] + [[x + y * 7, x + 8 + y * 7, x + 7 + y * 7] for x in range(6) for y in (0, 1)])
            n_ = np.repeat([[-.5, .8, 0], [0, 1, 0], [.5, .8, 0]], 7, 0)
            T.add({"P": P2, "N": n_ / np.linalg.norm(n_, axis=1, keepdims=True), "U": np.c_[.45 + P2[:, 0], .1 + P2[:, 2] - k[2] + .1], "W": np.tile(w1, (21, 1)), "F": F2,
                   "C": np.tile(dye(d) * .8, (21, 1)), "K": np.zeros(21), "mat": "ppl_tunic", "still": True})


def mend(T, name):
    """기운 자리: 겉에 드러난 천에 다른 천 조각을 덧대고 성기게 꿰맨다. 자리는 사람마다 다르다."""
    from mathutils import Vector
    r = np.random.default_rng(sum(ord(c) * 7 ** i for i, c in enumerate(name)))
    cloth = [p for p in T.parts if p["mat"].startswith("ppl_") and p["mat"][4:] in CLOTH and p["mat"] not in ("ppl_boots", "ppl_gloves", "ppl_shoes_f", "ppl_tall_f", "ppl_wellies")]
    al = merge([p | {"mat": ""} for p in T.parts])
    own = np.concatenate([np.full(len(p["F"]), i) for i, p in enumerate(T.parts)])
    bv = tree(al)
    done = 0
    for _ in range(40):
        if done >= 1 + int(r.random() < .45):
            break
        a, z, h = np.radians(r.uniform(-75, 75) if r.random() < .7 else r.uniform(110, 250)), r.choice([r.uniform(.50, .88), r.uniform(1.12, 1.30)]), r.uniform(.028, .045)
        d_ = np.array([np.sin(a), -np.cos(a), 0]); t_ = np.array([np.cos(a), np.sin(a), 0])
        c = np.array([0, T.cy, z])
        hits = [bv.ray_cast(Vector(c + t_ * h * 1.5 * x + [0, 0, h * 1.5 * y] + d_ * .6), Vector(-d_), .55) for x, y in ((0, 0), (1, 1), (1, -1), (-1, 1), (-1, -1))]
        if any(q[0] is None for q in hits) or len({own[q[2]] for q in hits}) > 1:
            continue
        p = T.parts[own[hits[0][2]]]
        if not any(p is q for q in cloth) or max(q[3] for q in hits) - min(q[3] for q in hits) > .035:
            continue
        o, tw = np.array(hits[0][0]), r.uniform(-.25, .25)
        ax, up = t_ * np.cos(tw) + np.array([0, 0, 1]) * np.sin(tw), np.array([0, 0, 1]) * np.cos(tw) - t_ * np.sin(tw)
        hx = h * r.uniform(.8, 1.35)
        near = lambda P: np.linalg.norm(P - o, axis=1) < .16
        t3 = near(p["P"])[p["F"]].any(1)
        ids, inv = np.unique(p["F"][t3], return_inverse=True)
        q = {k: p[k][ids] for k in KEYS} | {"F": inv.reshape(-1, 3), "mat": p["mat"], "K": np.zeros(len(ids))}
        q = finer(q, .022)
        q = clip(q, lambda P: np.where(np.linalg.norm(P - o, axis=1) < .15, np.minimum(hx - np.abs((P - o) @ ax), h - np.abs((P - o) @ up)), -1))
        if len(q["F"]) < 6:
            continue
        q = grown(q, .0022)
        q["C"] = q["C"] * r.choice([.62, .74, 1.22]) * (1 + r.uniform(-.08, .08, 3))
        T.add(q)
        th = np.clip(np.median(q["C"], 0) * .35, .02, 1)
        P, F, N = [], [], []
        qt = tree(q)
        for sx, sy, lx, ly in ((1, 0, hx, h), (-1, 0, hx, h), (0, 1, h, hx), (0, -1, h, hx)):          # 가장자리를 넘겨 감친 실
            u_, v_ = (ax * sx, up) if sx else (up * sy, ax)
            for k in np.arange(-ly + .006, ly - .004, .012):
                e0 = o + u_ * lx + v_ * (k + r.uniform(-.002, .002))
                ends = []
                for off in (-.006, .003):
                    x = e0 + u_ * off + v_ * off * r.uniform(.2, .7)
                    co = bv.ray_cast(Vector(x + d_ * .05), Vector(-d_), .1)
                    ends.append(np.array(co[0]) + d_ * (.0042 if off < 0 else .0020) if co[0] is not None else None)
                if any(x is None for x in ends):
                    continue
                i = len(P)
                w_ = v_ * .0009
                P += [ends[0] - w_, ends[0] + w_, ends[1] + w_, ends[1] - w_]
                N += [d_] * 4
                F += [[i, i + 1, i + 2], [i, i + 2, i + 3], [i + 2, i + 1, i], [i + 3, i + 2, i]]
        if P:
            P = np.array(P)
            T.add({"P": P, "N": np.array(N, float), "U": np.full((len(P), 2), [.5, 5.3 / ROWS]), "W": settle(p, tree(p), P)[2], "F": np.array(F), "C": np.tile(th, (len(P), 1)), "K": np.zeros(len(P)), "mat": "ppl_trim", "flat": True})
        done += 1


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
    top = cinch(T, T.piece("tunic", c1), zb, T.piece("vest"))
    top = top if mantle else slit(T, top)
    T.add(top)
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
    shirt = slit(T, cinch(T, T.piece("tunic", c1, low(.84)), zb, body)); T.add(shirt)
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
    shirt = cinch(T, shirt, zb, body)
    shirt = shirt if mantle else slit(T, shirt)
    T.add(shirt)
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
    shirt = slit(T, cinch(T, T.piece("tunic", c2, low(.84)), zb, body)); T.add(shirt)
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
    top = cinch(T, T.piece("tunic", c1, low(zb - .01)), zb, body)
    top = top if mantle else slit(T, top)
    T.add(top)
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
    T.add(p); T.add(q); T.hem(q, row, .034, d, where=lambda v: v[2] < z + .004, lift=.0012)
    front = lambda v: abs(v[0]) > .035 or v[2] > n[2] - .05 or abs(v[2] - z) < .004 or v[1] > T.cy      # 앞이 맞물리는 선에는 단이 없다
    if any(v["mat"] == "ppl_hood" for v in T.parts):                          # 두건이 덮는 목 둘레에는 단을 대지 않는다
        T.hem(p, row, .034, d, where=lambda v: v[2] < n[2] - .035 and front(v))
    else:
        T.hem(p, row, .034, d, where=front)
    return p


def gown_f(T, c1, c2, c3, row=0, over_=True, bodice="hide", mantle=None, d=None, top="dress"):
    """몸에 맞는 윗옷 + 긴 치마 + 가죽 허리 조임 + 겉치마."""
    zb = 1.06
    body = T.piece("dress")
    top = neckline(T, T.piece(top, c1, low(zb - .02))); T.add(top); collar_shirt(T, top)
    T.hem(top, row, .024, d, where=lambda q: q[2] > 1.12 and abs(q[0]) < .13)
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
    T.hem(under, 1, .018, where=lambda q: q[2] > 1.12 and abs(q[0]) < .13 and q[1] < T.cy)
    n = T.J["neck_01"]

    def f(P):
        v = np.where(P[:, 1] < T.cy + .02, np.abs(P[:, 0]) - .020 - .13 * np.clip((P[:, 2] - 1.14) / .3, 0, 1), 1)
        return np.where(np.abs(P[:, 0]) > .27, .1, np.minimum.reduce([P[:, 2] - zb + .01, n[2] - .025 - P[:, 2], v]))
    top = over(grown(clip(finer(T.piece("blouse", c1), .035), f), .012), [under], .013); T.add(top); T.hem(top, row, .028, d)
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
        T.hem(top, row, .022, where=lambda q: q[2] > 1.12 and abs(q[0]) < .13)
        sk = cinch(T, T.piece("robe", c3, both(high(zb + .01), low(.30), inside)), zb, T.piece("dress"), .004); T.add(sk); T.hem(sk, row, .040)
        boots(T, "hide")
    else:
        T.add(T.piece("breeches", c3)); boots(T, "hide")
        top = slit(T, cinch(T, T.piece("tunic", c1, low(.66)), zb, T.piece("vest"))); T.add(top); T.hem(top, row, .040)
    T.belt(zb, .045, row=2)


# 이름 첫 글자 = 뼈대(m 남자, f 여자). 얼굴은 사람마다 하나뿐이고 옷도 저마다 다르다.
PEOPLE = {
    "m_ray": ("Male_Adult_06", lambda T: coat_long(T, "slate", "flax", "umber", 5)),
    "m_dan": ("Male_Adult_02", lambda T: vest_worker(T, "madder", "bone", "soot")),
    "m_elm": ("Gardener_Male_01", lambda T: robe_panel(T, "ash", "ink", 0, "ink")),
    "m_fin": ("Male_Adult_01", lambda T: coat_long(T, "umber", "flax", "soot", 5)),
    "m_noa": ("Male_Adult_08", lambda T: tunic_belt(T, "moss", "umber", 1, sash="walnut")),
    "m_ryu": ("Male_Adult_09", lambda T: coat_long(T, "ink", "ash", "soot", 4, hem=.26, pouch=1)),
    "m_sol": ("Male_Adult_04", lambda T: tunic_belt(T, "flax", "walnut", 5, mantle="madder")),
    "m_ban": ("Male_Adult_10", lambda T: vest_worker(T, "rust", "flax", "umber", 2, None)),
    "m_gil": ("Male_Adult_11", lambda T: tunic_belt(T, "slate", "soot", 1, pouch=2)),
    "m_dex": ("Male_Adult_12", lambda T: coat_long(T, "madder", "flax", "umber", 1, hem=.46)),
    "m_old": ("Male_Adult_13", lambda T: robe_panel(T, "moss", "walnut", 2, "walnut")),
    "m_han": ("Male_Adult_14", lambda T: vest_worker(T, "walnut", "ash", "soot", 1, "hide_r")),
    "m_leo": ("Male_Adult_16", lambda T: coat_long(T, "pine", "bone", "umber", 2, hem=.40)),
    "m_kai": ("Male_Adult_20", lambda T: tunic_belt(T, "ash", "soot", 5, mantle="slate")),
    "m_jun": ("Business_Male_02", lambda T: coat_long(T, "plum", "bone", "soot", 7)),
    "m_ace": ("Business_Male_01", lambda T: robe_panel(T, "bone", "woad", 0)),
    "m_roy": ("Business_Male_03", lambda T: coat_long(T, "hide_d", "slate", "soot", 3, hem=.52, pouch=1)),
    "m_ted": ("Business_Male_05", lambda T: vest_worker(T, "ochre", "flax", "umber", 5, None)),
    "m_ulf": ("Business_Male_07", lambda T: vest_worker(T, "soot", "rust", "umber")),
    "m_bor": ("Medical_Male_01", lambda T: smith(T, "ash", "soot")),
    "m_sid": ("Sports_Male_01", lambda T: hooded(T, "walnut", "flax", 2)),
    "m_tom": ("Sports_Male_02", lambda T: hooded(T, "slate", "ash", 5, long=False)),
    "m_rex": ("Sports_Male_03", lambda T: tunic_belt(T, "rust", "umber", 1, sash="ink")),
    "m_gus": ("Male_Adult_03", lambda T: coat_long(T, "ash", "walnut", "umber", 1, hem=.30, mantle="umber")),
    "m_mas": ("Male_Adult_18", lambda T: hooded(T, "ink", "plum", 7)),
    "m_ivo": ("Sports_Male_04", lambda T: hooded(T, "umber", "ash", 1, long=False, c3="soot")),
    "m_abe": ("Business_Male_04", lambda T: hooded(T, "moss", "umber", 1)),
    "m_ned": ("Business_Male_06", lambda T: hooded(T, "madder", "ash", 5, long=False)),
    "m_ott": ("Medical_Male_03", lambda T: tunic_belt(T, "umber", "soot", 2, sash="ash", pouch=2)),
    "m_kid1": ("Male_Child_01", lambda T: kid(T, "ochre", "umber", 1)),
    "m_kid2": ("Male_Child_02", lambda T: kid(T, "slate", "soot", 5)),
    "f_ann": ("Female_Adult_15", lambda T: gown_f(T, "bone", "slate", "woad", 5)),
    "f_mira": ("Female_Adult_01", lambda T: wrap_f(T, "flax", "umber", "madder", 5)),
    "f_lin": ("Female_Adult_05", lambda T: gown_f(T, "madder", "umber", "plum", 5)),
    "f_sia": ("Female_Adult_07", lambda T: gown_f(T, "ash", "soot", "pine", 5, mantle="pine")),
    "f_eve": ("Female_Adult_03", lambda T: wrap_f(T, "ash", "soot", "ink", 1)),
    "f_una": ("Female_Adult_04", lambda T: coat_f(T, "rust", "bone", "umber", 1)),
    "f_rin": ("Female_Adult_08", lambda T: gown_f(T, "moss", "walnut", "flax", 2)),
    "f_hana": ("Female_Adult_09", lambda T: gown_f(T, "flax", "umber", "walnut", 1, mantle="rust")),
    "f_joy": ("Female_Adult_11", lambda T: gown_f(T, "ochre", "madder", "umber", 1)),
    "f_bel": ("Female_Adult_13", lambda T: coat_f(T, "woad", "bone", "soot", 5)),
    "f_dia": ("Female_Adult_14", lambda T: coat_f(T, "pine", "flax", "umber", 2)),
    "f_ivy": ("Female_Adult_17", lambda T: gown_f(T, "slate", "ash", "madder", 5, bodice="hide_d")),
    "f_lou": ("Female_Party_01", lambda T: wrap_f(T, "bone", "walnut", "moss", 2)),
    "f_zoe": ("Female_Party_02", lambda T: gown_f(T, "rust", "ink", "ochre", 5)),
    "f_sera": ("Female_Adult_02", lambda T: gown_f(T, "ink", "soot", "ash", 0, mantle="ash"), "grey"),
    "f_nia": ("Business_Female_01", lambda T: coat_f(T, "madder", "ochre", "umber", 5)),
    "f_mei": ("Sports_Female_02", lambda T: wrap_f(T, "walnut", "soot", "slate", 5)),
    "f_yun": ("Business_Female_04", lambda T: coat_f(T, "ink", "ash", "soot", 4, hem=.28)),
    "f_oma": ("Medical_Female_03", lambda T: gown_f(T, "umber", "ash", "moss", 1, mantle="moss"), "grey"),
    "f_kid1": ("Female_Child_01", lambda T: kid(T, "madder", "umber", 1, True)),
    "f_kid2": ("Female_Child_02", lambda T: kid(T, "moss", "walnut", 2, True), "scarf"),
}


RINGS = {"f_una": (.535, .765), "f_zoe": (.941, .630)}
# 요즘 이발소 머리로 읽히는 사람은 천을 두르거나 모자를 눌러쓴다
WORN_ON_HEAD = {"m_bor": ("wrap", "walnut"), "m_ace": ("veil", "ash"), "m_dex": ("wrap", "flax"), "m_ted": ("wrap", "umber"), "m_kid2": ("wrap", "rust"),
                "m_elm": ("veil", "soot"), "m_gil": ("wrap", "ash"), "m_leo": ("wrap", "moss"), "m_noa": ("wrap", "madder"), "m_roy": ("wrap", "soot"),
                "m_jun": ("wrap", "plum"), "m_kid1": ("wrap", "flax")}


def warm(a, im):
    """누렇게 뜬 살빛 몇 벌만 가라앉힌다."""
    if a.name not in ("Male_Adult_10", "Female_Adult_11", "Business_Female_01", "Female_Party_02", "Female_Child_02"):
        return im
    v = np.asarray(im) / 255.0
    return Image.fromarray((np.clip(v * ([.99, .98, 1.05] if a.name in ("Female_Adult_11", "Female_Child_02") else [.97, .95, 1.18]), 0, 1) * 255).astype(np.uint8))


def bare(im):
    """그림에 찍힌 귀걸이와 목걸이를 살로 덮는다."""
    n = im.size[0]
    soft = np.asarray(im.filter(ImageFilter.MedianFilter(33))).astype(float)
    a = np.asarray(im).astype(float)
    yy, xx = np.mgrid[0:n, 0:n] / n
    m = np.zeros((n, n))
    for u, v in ((.259, .386), (.742, .386)):
        m = np.maximum(m, np.clip((.021 - np.hypot(xx - u, yy - v)) / .006, 0, 1))
    skin = (soft[..., 0] - soft[..., 2] > 22)
    line = (np.abs(a - soft).max(2) > 16) & skin & (yy > .55) & (yy < .80 - .7 * np.abs(xx - .5)) & (soft.mean(2) > 95)
    line = np.asarray(Image.fromarray((line * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(2))) / 255.0
    m = np.maximum(m * skin, line)[..., None]
    return Image.fromarray((a * (1 - m) + soft * m).clip(0, 255).astype(np.uint8))


def mended(name, im, hair=False):
    """얼굴 그림 손질: 속에 받쳐 입은 흰 티셔츠, 머리 가닥 사이로 드러나는 그늘진 이마."""
    if name.startswith(("Female", "Business_Female", "Medical_Female", "Sports_Female")) and im.size[0] == im.size[1] and not hair:
        im = bare(im)
    if name not in ("Male_Adult_18", "Female_Adult_13", "Female_Adult_11", "Female_Child_02", "Female_Party_01", "Female_Child_01"):
        return im
    a = np.asarray(im).astype(float) / 255
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w] / h
    if name == "Female_Adult_11":                                               # 샛노란 머리끈 → 가죽 끈
        m = np.clip((a[..., 1] - a[..., 2] - .22) / .06, 0, 1)[..., None]
        a = a * (1 - m) + a.mean(2, keepdims=True) * [.42, .30, .21] * m
    elif name in ("Female_Party_01", "Female_Child_01"):                       # 청록 머리끈·분홍 머리끈 → 삼끈
        m = (np.clip((a[..., 1] - a[..., 0] - .06) / .06, 0, 1) if name == "Female_Party_01" else np.clip((a[..., 2] - a[..., 1] + .10) / .04, 0, 1) * (((xx < .10) | (xx > .90)) & (yy < .27) | (xx > .5) & (yy > .82)))[..., None]
        a = a * (1 - m) + (a @ [.3, .4, .3])[..., None] * [.70, .55, .40] * m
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
    g = .24 + .46 * (1 - np.exp(-y * 2.6))
    g = g[..., None] * np.array([1.0, .985, .96])
    a[..., :3] = a[..., :3] * (1 - m[..., None]) + g * m[..., None]
    r = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))
    return r


def sheets(src, out):
    """나눠 쓰는 그림: 옷감 스무 장 남짓·단·가죽."""
    os.makedirs(out, exist_ok=True)
    trim_sheet(out)
    leather_sheet(out)
    iron_sheet(out)
    fur_sheet(out)
    sk = {x: skeleton(f"{CHARS}/camp_{x}.glb") for x in "mf"}
    for what, (who, pick, kind) in CLOTH.items():
        bones = [n for n in sk["m"]["names"] if n != "root" and not n.startswith("skirt") and "leaf" not in n]
        a = Avatar(src, who, bones)
        c, uv = a.P[a.F], a.U[a.F].mean(1)
        tri = pick(a.cls, c[:, :, 2].mean(1), c[:, :, 2].max(1), uv[:, 0], uv[:, 1]) & (a.cls != "head")
        cloth_texture(a, what, tri, 1024 if kind == "wool" and not what.startswith("trews") else 512, out)


def bind(sk, bones, Jc):
    """기준 A자세에서 지은 옷을 우리 뼈대에 묶는 행렬: (뼈별 옮김, 뼈별 묶음)."""
    Jo = {n: np.linalg.inv(Z2Y) @ sk["world"][n][:3, 3] for n in bones}
    C = carry(Jc, Jo, Jo["Head"][2] / Jc["Head"][2])
    binds = {}
    for b in bones:
        m = np.eye(4)
        m[:3, :3] = Z2Y @ C[b][:, :3] @ Z2Y.T
        m[:3, 3] = Z2Y @ C[b][:, 3]
        binds[b] = np.linalg.inv(sk["world"][b]) @ m
    return C, binds


def one(T, sk, binds, out, name, spec, sex, finish=None, path=None, borrow=None):
    """한 사람: 얼굴을 놓고 옷을 입혀 glb와 얼굴 그림을 쓴다. finish(T) = 옷을 다 입은 뒤 덧입힐 것."""
    bones, Jc = T.bones, T.J
    who, wear = spec[:2]
    grey = "grey" in spec
    h = T.av(who)
    T.parts, T.gloves, T.sex, T.bald = [], None, sex, False
    T.skin_im = mended(h.name, warm(h, h.picture("head", "color").convert("RGB").resize((1024, 1024), Image.LANCZOS)))
    T.low_neck = h.P[h.F[h.cls == "head"].ravel()][:, 2].min() - h.J["Head"][2] < -.20
    face = corners(h, h.cls == "head", bones, Jc, mat="head_" + name)
    z_ = [face["P"][l_][:, 2].max() for l_, _, _ in rims(face, lambda q: q[2] < Jc["neck_01"][2] + .06)]
    T.skin_end = min(max(z_, default=-1), Jc["neck_01"][2] + .02)       # 살 그림이 끝나는 높이(그 아래로 늘인 데는 결이 줄줄이 늘어진다)
    face = T.face = neck_tuck(face, Jc)
    if sex == "m" or not T.low_neck:
        if "scarf" not in spec:
            face = T.face = clip(face, lambda P: P[:, 2] - Jc["neck_01"][2] + .065)
    T.scarf = "scarf" in spec
    wear(T)
    face = T.face
    if name in WORN_ON_HEAD:
        headwear(T, h, *WORN_ON_HEAD[name])
    if finish:                                                                # 얼굴까지 놓인 뒤에 덧입는 것(갑옷·입 가리개)
        finish(T)
    hands = T.av({"Gardener_Male_01": "Male_Adult_03"}.get(who, who))
    covered = any(p["mat"] == "ppl_hood" for p in T.parts)
    mend(T, name)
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
    if "scarf" in spec:
        q = over(face, [p for p in T.parts if p["mat"] == "ppl_dress"], .012)
        face["P"] = np.where(face["P"][:, 2:] < c1[2] - .03, q["P"], face["P"])
    for i, p in enumerate([] if "scarf" in spec else T.parts):  # 깃이 목살에 파묻히지 않게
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
    if (h.cls == "opacity").any() and not covered and name not in WORN_ON_HEAD and not T.bald:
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
        al = np.asarray(im.getchannel("A")).copy()
        if name in RINGS:                                              # 고리 귀걸이
            yy, xx = np.mgrid[0:1024, 0:1024] / 1024
            al[np.hypot(xx - RINGS[name][0], yy - RINGS[name][1]) < .046] = 0
        im = mended(h.name, im.convert("RGB"), True).convert("RGBA")
        im.putalpha(Image.fromarray(al))
        (greyed(im, False) if grey else im).save(f"{out}/hair_{name}_diff.webp", quality=90, method=4)
    im = T.skin_im
    (greyed(im, True).convert("RGB") if grey else im).save(f"{out}/head_{name}_diff.jpg", quality=91)
    h.picture("head", "normal").convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f"{out}/head_{name}_nor.jpg", quality=91)
    if not T.gloves:
        for w in ("color", "normal"):
            im = hands.picture("body", w).convert("RGB").resize((512, 512), Image.LANCZOS)
            (warm(hands, im) if w == "color" else im).save(f"{out}/skin_{hands.name}_{'diff' if w == 'color' else 'nor'}.jpg", quality=91)
    shade(T.parts)
    if borrow is not None or path:
        T.parts = unseen(T.parts)
    glb = Glb(sk)
    glb.whole = path is not None
    glb.person(name, T.parts, bones, binds)
    if borrow:
        borrow(glb.g)
    glb.save(path or f"{out}/{name}.glb")
    print(name, sum(len(p["F"]) for p in T.parts), "면", len({p["mat"] for p in T.parts}), "재질", flush=True)


def build(src, out, only):
    os.makedirs(out, exist_ok=True)
    for sex, base, canon in (("m", "camp_m", "Male_Adult_11"), ("f", "camp_f", "Female_Adult_08")):
        if not any(n[0] == sex for n in only):
            continue
        sk = skeleton(f"{CHARS}/{base}.glb")
        bones = [n for n in sk["names"] if n != "root" and not n.startswith("skirt") and "leaf" not in n]
        Avatar.cache.clear()
        T = Tailor(src, out, bones, canon, set(CLOTH))
        _, binds = bind(sk, bones, T.J)
        for name in [n for n in PEOPLE if n[0] == sex and n in only]:
            one(T, sk, binds, out, name, PEOPLE[name], sex)


def import_notes(out):
    """그림마다 Godot 들이기 설정(크기 줄인 저장·밉맵, 법선 그림 표시)을 미리 적는다."""
    for f in glob.glob(out + "/*.jpg") + glob.glob(out + "/*.webp"):
        if not os.path.exists(f + ".import"):
            nor = f.endswith("_nor.jpg")
            open(f + ".import", "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n[params]\n\n'
                                           'compress/mode=2\ncompress/high_quality=false\ncompress/normal_map=%d\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/fix_alpha_border=true\nprocess/size_limit=%d\ndetect_3d/compress_to=0\n' % (1 if nor else 2, (256 if nor and "skin_" in f else 512) if os.path.basename(f)[:5] in ("head_", "hair_", "skin_") else 0))      # 머리는 화면에서 100픽셀이 안 된다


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
