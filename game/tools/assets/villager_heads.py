"""마을 사람 머리 묶음(12-24, 「얼굴이 모두 비슷하고 머리카락이 모자처럼 붙어 있다」).

  python3 game/tools/assets/villager_heads.py <MakeHuman data 폴더> [--no-strip]

왜: 마을 사람 몸 아홉 벌이 남녀 얼굴 한 장씩을 돌려 썼고, 눈썹·입술·속눈썹 그림이 없었고, 머리카락은 머리통을 그대로 떠낸 껍데기였다.
무엇을: ① 얼굴 M0~M5·F0~F5(MakeHuman CC0 바탕 + 이목구비 목표) ② 가닥 띠로 심은 머리 모양과 수염
③ 얼굴 살갗 그림(눈썹·입술·눈시울·볼·골진 그늘·흰머리 눈썹) → villager_heads.glb 한 벌. 고르는 일 = src/view/villager_look.gd.
몸 glb(camp_*)에서는 옛 머리·눈·머리카락을 떼고, 머릿수건과 두건은 벗길 수 있게 딴 메시로 가른다.
뼈대: camp_m.glb의 뼈를 그대로 쓰므로 어느 마을 사람 몸에도 그대로 붙는다.
"""
from __future__ import annotations

import json
import os
import struct
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fix_hands as F  # noqa: E402
import folds  # noqa: E402
import mh_base as B  # noqa: E402
import mh_skin_tex as S  # noqa: E402
import tailor as T  # noqa: E402

TEX = os.path.join(F.DIR, "textures")
OUT = os.path.join(F.DIR, "villager_heads.glb")
SHIFT = {"m": -0.046, "f": -0.070}           # 몸을 지을 때 골반을 맞추느라 옮긴 앞뒤 자리(잰 값)
BASE = {"m": B.CAMP_M_TARGETS, "f": B.CAMP_F_TARGETS}
BODY = {"m": "camp_m", "f": "camp_f"}
LOW = 1.468                                   # 목은 깃 속 여기까지
smooth, unit = T.smooth, T.unit


def both(t: str, w: float) -> list:
    """좌우 짝이 있는 목표."""
    return [(t.replace("*", s), w) for s in ("l", "r")]


def race(sex: str, age: str, a: float, e: float, c: float) -> list:
    """바탕(셋 고루)에서 얼굴 생김을 옮긴다."""
    s = "male" if sex == "m" else "female"
    o = [(f"macrodetails/{n}-{s}-{age}.target", w) for n, w in (("african", a), ("asian", e), ("caucasian", c)) if w]
    return o + [(f"macrodetails/{n}-{s}-young.target", -1 / 3) for n in ("african", "asian", "caucasian")]


def old(sex: str, k: float, a=0.2, e=0.4, c=0.4) -> list:
    r = [(t, w * k) for t, w in race(sex, "old", a, e, c)]
    s = "male" if sex == "m" else "female"
    return r + [(f"macrodetails/universal-{s}-old-averagemuscle-averageweight.target", k), (f"macrodetails/universal-{s}-young-averagemuscle-averageweight.target", -k)]


OPEN = both("eyes/*-eye-scale-incr.target", 0.14)
SOFT = [("nose/nose-width2-decr.target", 0.35), ("nose/nose-point-width-decr.target", 0.3)]
FEM = [("chin/chin-width-decr.target", 0.35), ("chin/chin-height-decr.target", 0.3), ("nose/nose-scale-horiz-decr.target", 0.25),
       ("mouth/mouth-upperlip-volume-incr.target", 0.35), ("mouth/mouth-lowerlip-volume-incr.target", 0.3), ("head/head-fat-incr.target", 0.12)] + both("eyes/*-eye-scale-incr.target", 0.16)
# 이름: (목표, 살갗 그림)
FACES = {
    "m0": (race("m", "young", 0, 0.45, 0.55) + OPEN + SOFT + [("chin/chin-width-incr.target", 0.25), ("chin/chin-prominent-incr.target", 0.25),
           ("eyebrows/eyebrows-trans-down.target", 0.25)], "my"),
    "m1": (race("m", "young", 0.1, 0.1, 0.8) + OPEN + [("head/head-square.target", 0.75), ("chin/chin-width-incr.target", 0.7), ("chin/chin-cleft-incr.target", 0.6),
           ("eyebrows/eyebrows-trans-down.target", 0.5), ("nose/nose-hump-incr.target", 0.5), ("nose/nose-scale-vert-incr.target", 0.35),
           ("forehead/forehead-temple-decr.target", 0.3)] + both("cheek/*-cheek-bones-incr.target", 0.5), "mb"),
    "m2": (race("m", "young", 0.05, 0.75, 0.2) + OPEN + [("head/head-fat-incr.target", 0.75), ("head/head-round.target", 0.6), ("nose/nose-point-width-incr.target", 0.35),
           ("chin/chin-width-incr.target", 0.4)] + both("cheek/*-cheek-volume-incr.target", 0.6), "my"),
    "m3": (race("m", "young", 0.15, 0.25, 0.6) + OPEN + [("head/head-rectangular.target", 0.6), ("head/head-fat-decr.target", 0.6), ("chin/chin-height-incr.target", 0.45),
           ("nose/nose-curve-convex.target", 0.6), ("nose/nose-scale-depth-incr.target", 0.4), ("head/head-age-incr.target", 0.35)]
           + both("cheek/*-cheek-inner-decr.target", 0.5) + both("cheek/*-cheek-bones-incr.target", 0.4), "mb"),
    "m4": (old("m", 0.85) + OPEN + [("nose/nose-scale-vert-incr.target", 0.3), ("eyebrows/eyebrows-trans-down.target", 0.3)]
           + both("cheek/*-cheek-bones-incr.target", 0.35), "mo"),
    "m5": (race("m", "young", 0.8, 0.1, 0.1) + OPEN + SOFT + [("head/head-oval.target", 0.4), ("chin/chin-prominent-incr.target", 0.3), ("chin/chin-width-incr.target", 0.35)], "mb"),
    "f0": (race("f", "young", 0, 0.5, 0.5) + FEM + OPEN + SOFT + [("head/head-oval.target", 0.4), ("chin/chin-triangle.target", 0.35), ("mouth/mouth-angles-up.target", 0.25)], "fy"),
    "f1": (race("f", "young", 0.1, 0.1, 0.8) + FEM + OPEN + SOFT + [("head/head-diamond.target", 0.5), ("nose/nose-scale-vert-incr.target", 0.3), ("chin/chin-height-incr.target", 0.2)]
           + both("cheek/*-cheek-bones-incr.target", 0.5), "fy"),
    "f2": (race("f", "young", 0.05, 0.8, 0.15) + FEM + OPEN + [("head/head-round.target", 0.7), ("head/head-fat-incr.target", 0.45), ("nose/nose-point-up.target", 0.35),
           ("chin/chin-height-decr.target", 0.25)] + both("cheek/*-cheek-volume-incr.target", 0.45), "fy"),
    "f3": (race("f", "young", 0.2, 0.2, 0.6) + OPEN + [("head/head-square.target", 0.45), ("head/head-age-incr.target", 0.55), ("chin/chin-width-incr.target", 0.35),
           ("nose/nose-hump-incr.target", 0.35), ("nose/nose-scale-vert-incr.target", 0.25)], "fm"),
    "f4": (old("f", 0.8) + OPEN + [("eyebrows/eyebrows-trans-up.target", 0.2)] + both("cheek/*-cheek-bones-incr.target", 0.35), "fo"),
    "f5": (race("f", "young", 0.8, 0.1, 0.1) + FEM + OPEN + SOFT + [("head/head-oval.target", 0.35), ("chin/chin-triangle.target", 0.25)] + both("cheek/*-cheek-bones-incr.target", 0.3), "fy"),
}

UNIT = "expression/units/caucasian/"


def mien(lid=0.25, down=0.0, inner=0.0, up=0.0, smile=0.0, press=0.0, sad=0.0, squint=0.0) -> list:
    """얼굴마다 다른 낯빛: 눈꺼풀이 홍채 위를 덮고, 눈썹과 입꼬리가 움직인다(모두 같은 눈으로 멍하니 보던 것을 고침)."""
    o = []
    for s in ("left", "right"):
        o += [(f"{UNIT}eye-{s}-closure.target", lid * 0.5), (f"{UNIT}eye-{s}-slit.target", squint * 0.7), (f"{UNIT}eyebrows-{s}-down.target", down),
              (f"{UNIT}eyebrows-{s}-inner-up.target", inner), (f"{UNIT}eyebrows-{s}-up.target", up)]
    o += [(UNIT + "mouth-corner-puller.target", smile), (UNIT + "mouth-compression.target", press), (UNIT + "mouth-depression.target", sad)]
    return [x for x in o if x[1]]


# 얼굴: (낯빛, 눈길 — 옆·위로 m)
MIEN = {
    "m0": (mien(0.20, up=0.15, smile=0.15), (0.0010, 0.0002)), "m1": (mien(0.30, down=0.55, press=0.35, squint=0.15), (-0.0006, -0.0004)),
    "m2": (mien(0.26, smile=0.40, up=0.1), (0.0004, 0.0)), "m3": (mien(0.36, down=0.3, sad=0.35, inner=0.2), (-0.0012, -0.0010)),
    "m4": (mien(0.38, inner=0.45, smile=0.12), (0.0008, -0.0012)), "m5": (mien(0.24, down=0.35, press=0.15), (-0.0010, 0.0002)),
    "f0": (mien(0.20, smile=0.28), (-0.0008, 0.0)), "f1": (mien(0.30, down=0.2, press=0.12), (0.0012, -0.0004)),
    "f2": (mien(0.22, smile=0.45, up=0.15), (0.0006, 0.0002)), "f3": (mien(0.33, down=0.35, sad=0.2, squint=0.12), (-0.0006, -0.0008)),
    "f4": (mien(0.36, inner=0.4, smile=0.22), (0.0008, -0.0010)), "f5": (mien(0.27, inner=0.2, sad=0.08), (-0.0012, -0.0006)),
}
FACES = {k: (t + MIEN[k][0], sk) for k, (t, sk) in FACES.items()}


class Head:
    """한 성별의 바탕 머리: 자리·그림 자리·면·무게."""

    def __init__(self, root: str, sex: str):
        self.root, self.sex = root, sex
        V, self.VT, faces = B.load_obj(os.path.join(root, "3dobjs", "base.obj"))
        B.apply_targets(V, root, BASE[sex])
        self.V = V
        ids = B.group_ids(faces, "body")
        bl = B.to_blender(V)
        self.lo, hi = bl[ids, 2].min(), bl[ids, 2].max()
        self.k = 1.8 / (hi - self.lo)
        self.P = self.place(V)
        self.faces = faces
        self.at = lambda n: self.P[B.group_ids(faces, n)].mean(0)
        self.eye = self.at("joint-l-eye")
        self.lip = np.zeros(len(self.P))                 # 입술 자리: 입술을 부풀리는 목표가 움직이는 점
        for tn in ("upperlip", "lowerlip"):
            d = np.zeros_like(V)
            B.apply_targets(d, root, [(f"mouth/mouth-{tn}-volume-incr.target", 1.0)])
            m = np.linalg.norm(d, axis=1)
            self.lip = np.maximum(self.lip, m / m.max())
        k = (self.lip > 0.5) & (self.P[:, 2] > self.P[self.lip > 0.5, 2].max() - 0.012)
        self.mouth = np.array([0.0, (self.P[k, 1].min() + self.P[k, 1].max()) / 2, self.P[k, 2].max()])
        print(sex, "입", self.mouth.round(3), "눈", self.eye.round(3))
        body = [f for g, f in faces if g == "body"]
        P = self.P
        pick = []
        for f in body:
            q = P[[i for i, _ in f]]
            c = q.mean(0)
            if q[:, 1].min() < LOW or abs(q[:, 0]).max() > 0.13:
                continue
            if abs(c[0]) < 0.033 and self.mouth[1] - 0.018 < c[1] < self.mouth[1] + 0.05 and -0.03 < c[2] < self.front(c) - 0.02:
                continue                                    # 입 안
            pick.append(f)
        self.pick = pick
        self.names = F._load("camp_m")[1]                     # 묶음의 뼈 차례

    def place(self, V):
        b = B.to_blender(V)
        return np.stack([b[:, 0], b[:, 2] - self.lo, -b[:, 1]], 1) * self.k + [0, 0, SHIFT[self.sex]]

    def front(self, c) -> float:
        if not hasattr(self, "_f"):
            i = np.unique([v for g, f in self.faces if g == "body" for v, _ in f])
            i = i[(self.P[i, 1] > 1.55) & (self.P[i, 2] > 0)]
            self._f = self.P[i]
        d = np.abs(self._f[:, 0] - c[0]) + np.abs(self._f[:, 1] - c[1])
        return self._f[d < 0.008, 2].max(initial=-1.0)

    def shape(self, targets: list) -> np.ndarray:
        """이목구비만 바꾼다: 머리통은 그대로 두어 머리 모양을 어느 얼굴에나 씌울 수 있게, 목 아래는 깃에 맞게."""
        D = np.zeros_like(self.V)
        crown = np.where((self.P[:, 1] > 1.74) & (self.P[:, 1] < 1.82) & (np.arange(len(self.P)) < 13380))[0]
        for t in targets:
            d = np.zeros_like(self.V)
            B.apply_targets(d, self.root, [t])
            if t[0].startswith("macro"):
                d -= d[crown].mean(0)                       # 키가 함께 바뀌는 몫은 뺀다
            D += d
        P = self.P
        move = self.place(self.V + D) - self.P
        n = self.normal(P)
        up = smooth(0.0, 0.03, T.hairline(P, n) + 0.004)
        ear = smooth(0.062, 0.07, np.abs(P[:, 0])) * smooth(0.03, 0.01, P[:, 2])
        k = (1 - up) * (1 - 0.8 * ear) * smooth(1.52, 1.60, P[:, 1])
        return P + move * k[:, None]

    def normal(self, P):
        if not hasattr(self, "_t"):
            self._t = np.array([[a, b, c] for f in self.pick for a, b, c in tri([i for i, _ in f])])
        n = np.zeros_like(P)
        a, b, c = (P[self._t[:, k]] for k in range(3))
        fn = np.cross(b - a, c - a)
        for k in range(3):
            np.add.at(n, self._t[:, k], fn)
        return unit(n)


def tri(f: list) -> list:
    return [(f[0], f[k], f[k + 1]) for k in range(1, len(f) - 1)]


# ------------------------------------------------------------------ 그림 자리: 얼굴 판을 크게, 귀와 목은 오른쪽 띠에

def atlas(uv: np.ndarray, mid: np.ndarray) -> np.ndarray:
    u, v = uv[..., 0], uv[..., 1]
    if mid[0] > 0.6:
        return np.stack([(u - 0.638) / 0.36 * 0.8 + 0.004, (v - 0.008) / 0.815 * 0.99 + 0.005], -1)
    if mid[0] < 0.2 and mid[1] < 0.72 and mid[1] > 0.45:      # 귀
        return np.stack([(u - 0.0) / 0.2 * 0.17 + 0.822, (v - 0.5) / 0.2 * 0.17 + 0.8], -1)
    return np.stack([u * 0.17 + 0.822, v * 0.7 + 0.05], -1)


def mesh_of(h: Head, P: np.ndarray, faces: list, uvf) -> dict:
    n = h.normal(P)
    key, p, nn, uv, t = {}, [], [], [], []
    for f in faces:
        q = np.array([h.VT[c] for _, c in f])
        q = uvf(q, q.mean(0))
        ids = []
        for (v, _), w in zip(f, q):
            k = (v, round(float(w[0]), 5), round(float(w[1]), 5))
            if k not in key:
                key[k] = len(p)
                p.append(P[v])
                nn.append(n[v])
                uv.append(w)
            ids.append(key[k])
        t += tri(ids)
    uv = np.array(uv)
    return dict(p=np.array(p), n=np.array(nn), uv=np.stack([uv[:, 0], 1 - uv[:, 1]], 1), t=np.array(t))


def weigh(h: Head, m: dict) -> dict:
    """머리·목·가슴 위의 뼈 무게: 턱은 머리를, 턱 밑 목은 목뼈를 따른다."""
    m["p"] = m["p"] - m["n"] * (0.012 * smooth(1.525, 1.485, m["p"][:, 1]))[:, None]      # 깃 속은 여위게(어깨 천을 뚫지 않게)
    y = m["p"][:, 1] + 0.6 * np.maximum(m["p"][:, 2] - 0.03, 0)
    hd, nk = smooth(1.535, 1.60, y), smooth(1.455, 1.52, y)
    w = np.zeros((len(y), len(h.names)))
    w[:, h.names.index("Head")] = hd
    w[:, h.names.index("neck_01")] = (1 - hd) * nk
    w[:, h.names.index("spine_03")] = (1 - hd) * (1 - nk)
    m["w"] = w
    return m


# ------------------------------------------------------------------ 살갗 그림

def paint(h: Head, P: np.ndarray, name: str, age: float, tone, lip, brow, beard: float, blush: float, grey: float, size=(1024, 2048)) -> None:
    W, H = size
    n = h.normal(P)
    # 골진 데(오목한 데)와 도드라진 데
    t = h._t
    cnt = np.zeros(len(P))
    acc = np.zeros_like(P)
    for a, b in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)):
        np.add.at(acc, t[:, a], P[t[:, b]])
        np.add.at(cnt, t[:, a], 1)
    lap = acc / np.maximum(cnt, 1)[:, None] - P
    nb = np.linalg.norm(lap, axis=1)
    cav = np.where(cnt > 0, (lap * n).sum(1) / 0.0012, 0)
    lips = h.lip
    # 속눈썹 줄: 눈꺼풀 가장자리 = 눈알에 가장 가까운 살
    eb = np.concatenate([P[B.group_ids(h.faces, f"helper-{s}-eye")] for s in "lr"])
    de, _ = cKDTree(eb).query(P)
    rows = []
    for attr in (P, n, np.stack([cav, lips, de], 1)):
        img, mask = np.zeros((H, W, 3)), np.zeros((H, W), bool)
        for f in h.pick:
            uv = np.array([h.VT[c] for _, c in f])
            uv = atlas(uv, uv.mean(0)) * [W, H]
            uv[:, 1] = H - uv[:, 1]
            for a, b, c in tri(list(range(len(f)))):
                fill(img, mask, uv[[a, b, c]], attr[[f[a][0], f[b][0], f[c][0]]])
        rows.append(img)
    pos, nor, ex = rows
    p, nn = pos[mask], unit(nor[mask])
    cav, lips, de = ex[mask].T
    mott, fine = S.fbm(p * 14.0, 211, 4) - 0.5, S.fbm(p * 420.0, 213, 2) - 0.5
    spot = S.fbm(p * 160.0, 217, 2)
    tone = np.array(tone)
    col = tone[None] * (1 + 0.10 * mott[:, None] + 0.05 * fine[:, None])
    red = np.array([0.93, 0.55, 0.46])
    face = smooth(0.0, 0.05, p[:, 2])
    # 볼·코끝·귀는 붉게, 이마는 조금 밝게, 눈가는 그늘지게
    ch = np.exp(-(((np.abs(p[:, 0]) - 0.042) / 0.02) ** 2 + ((p[:, 1] - h.eye[1] + 0.036) / 0.017) ** 2)) * face
    no = np.exp(-((p[:, 0] / 0.016) ** 2 + ((p[:, 1] - h.eye[1] + 0.034) / 0.012) ** 2)) * smooth(0.10, 0.115, p[:, 2])
    ear = smooth(0.072, 0.08, np.abs(p[:, 0])) * smooth(0.03, 0.0, p[:, 2])
    r = np.clip(blush * (0.75 * ch + 0.6 * no + 0.5 * ear), 0, 1)
    col = col * (1 - r[:, None] * 0.55) + col * red[None] * 1.12 * r[:, None] * 0.55
    ex_ = np.sqrt(((np.abs(p[:, 0]) - abs(h.eye[0])) / 0.024) ** 2 + ((p[:, 1] - h.eye[1]) / 0.015) ** 2)
    lid = smooth(1.35, 0.7, ex_) * face
    col = col * (1 - 0.20 * lid[:, None] * np.array([0.8, 1.0, 1.0])[None])
    if beard > 0:
        jaw = smooth(h.mouth[1] + 0.026, h.mouth[1] + 0.010, p[:, 1] - 0.55 * np.maximum(np.abs(p[:, 0]) - 0.03, 0)) * smooth(1.555, 1.575, p[:, 1]) * smooth(-0.005, 0.02, p[:, 2])
        jaw = jaw * (1 - smooth(0.25, 0.5, lips)) * (0.8 + 0.9 * (S.fbm(p * 900.0, 219, 2) - 0.5) + 0.25 * (spot - 0.5))
        jaw = np.clip(jaw * beard, 0, 0.8)
        col = col * (1 - jaw[:, None]) + (np.array([0.2, 0.165, 0.15]) * (1 - grey) + np.array([0.5, 0.49, 0.48]) * grey)[None] * jaw[:, None]
    # 골: 콧방울·입가·눈꺼풀 접힘·주름
    k = np.clip(cav, 0, 1.6) * (0.30 + 0.35 * age)
    col = col * np.exp(-k[:, None] * np.array([0.8, 1.15, 1.25])[None])
    col = col * (1 + 0.10 * np.clip(-cav, 0, 1))[:, None]
    if age > 0.3:
        fore = smooth(h.eye[1] + 0.036, h.eye[1] + 0.045, p[:, 1]) * smooth(h.eye[1] + 0.078, h.eye[1] + 0.066, p[:, 1]) * smooth(0.055, 0.03, np.abs(p[:, 0])) * face
        wav = np.sin((p[:, 1] + 0.0035 * np.cos(p[:, 0] * 75) + 0.0015 * mott) * 2 * np.pi / 0.0095)
        line = smooth(0.86, 1.0, wav) * fore
        crow = smooth(0.026, 0.031, np.abs(p[:, 0]) - 0.022) * smooth(0.065, 0.055, np.abs(p[:, 0])) * smooth(0.014, 0.004, np.abs(p[:, 1] - h.eye[1])) * face
        fan = smooth(0.7, 1.0, np.sin((p[:, 1] - h.eye[1]) * (1 + 9 * (np.abs(p[:, 0]) - 0.045)) * 2 * np.pi / 0.0055)) * crow
        col = col * (1 - age * (0.22 * line + 0.18 * fan))[:, None]
        blot = smooth(0.62, 0.72, S.fbm(p * 90.0, 223, 2)) * 0.07 * age
        col = col * (1 - blot[:, None] * np.array([0.6, 1.0, 1.1])[None])
    # 입술
    lk = smooth(0.30, 0.55, lips) * smooth(0.075, 0.085, p[:, 2])
    col = col * (1 - lk[:, None]) + np.array(lip)[None] * (1 + 0.25 * fine[:, None] + 0.12 * nn[:, 1:2]) * lk[:, None]
    seam = np.exp(-((np.abs(p[:, 1] - h.mouth[1] - 0.0) / 0.0016) ** 2)) * 0
    col = col * (1 - seam[:, None])
    # 눈썹: 눈에서 재서 짧은 결을 심는다
    e = h.eye
    for s in (1, -1):
        u = (p[:, 0] * s - e[0])
        a0, a1 = -0.0170, 0.0275
        q = np.clip((u - a0) / (a1 - a0), 0, 1)
        mid = e[1] + 0.0190 + brow[1] * np.sin(q * np.pi * 0.78) - 0.0035 * smooth(0.7, 1.0, q) + brow[2] * (q - 0.5)
        half = brow[0] * 0.86 * (0.75 + 0.35 * np.sin(q * np.pi * 0.8)) * (1 - 0.72 * smooth(0.55, 1.0, q))
        d = np.abs(p[:, 1] - mid) / half
        lean = (p[:, 1] - mid) * (0.9 - 1.6 * q)
        hair = 0.5 + 0.5 * np.sin((u + lean) * 2 * np.pi / 0.0013 + 5 * S.fbm(p * 300.0, 227, 2))
        b = smooth(1.15, 0.55, d + 0.35 * (hair - 0.5)) * smooth(a0 - 0.002, a0 + 0.012, u) * smooth(a1 + 0.001, a1 - 0.004, u) * smooth(0.05, 0.07, p[:, 2])
        b = b * (0.74 + 0.26 * hair) * 0.95
        c = np.array([0.095, 0.07, 0.06]) * (1 - grey) + np.array([0.56, 0.54, 0.52]) * grey
        col = col * (1 - b[:, None]) + c[None] * b[:, None]
    # 눈시울(속눈썹 줄): 위는 짙게, 아래는 옅게
    rimk = smooth(0.0034, 0.0012, de) * face * np.where(p[:, 1] > e[1] - 0.001, 0.92, 0.42)
    col = col * (1 - rimk[:, None]) + np.array([0.07, 0.05, 0.045])[None] * rimk[:, None]
    hgt = 0.35 * mott + 0.5 * fine - 0.25 * np.clip(cav, 0, 1)
    ci, hi = np.zeros((H, W, 3)), np.zeros((H, W, 3))
    ci[mask], hi[mask] = col, hgt[:, None]
    S.save(S.dilate(ci, mask, 8), os.path.join(TEX, f"villager_{name}_diff.jpg"))
    S.save(S.normal_from_height(S.dilate(hi, mask, 8)[..., 0], 1.0), os.path.join(TEX, f"villager_{name}_nor.jpg"))


def fill(img, mask, uv, val) -> None:
    H, W = mask.shape
    x0, y0 = np.maximum(np.floor(uv.min(0)).astype(int) - 1, 0)
    x1, y1 = np.minimum(np.ceil(uv.max(0)).astype(int) + 1, [W - 1, H - 1])
    if x1 < x0 or y1 < y0:
        return
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    a, b, c = uv
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(den) < 1e-9:
        return
    l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / den
    l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / den
    l3 = 1 - l1 - l2
    ok = (l1 >= -0.03) & (l2 >= -0.03) & (l3 >= -0.03)
    yy, xx = (ys[ok] - 0.5).astype(int), (xs[ok] - 0.5).astype(int)
    img[yy, xx] = l1[ok, None] * val[0] + l2[ok, None] * val[1] + l3[ok, None] * val[2]
    mask[yy, xx] = True


SKINS = {   # 이름: 바탕 얼굴, 나이, 살빛, 입술, 눈썹(굵기·활·기울기), 수염 그늘, 볼, 흰 털
    "my": ("m0", 0.0, (0.80, 0.615, 0.505), (0.66, 0.415, 0.36), (0.0040, 0.0025, 0.0020), 0.22, 0.55, 0.0),
    "mb": ("m1", 0.35, (0.77, 0.575, 0.46), (0.62, 0.39, 0.335), (0.0046, 0.0015, 0.0010), 0.45, 0.6, 0.0),
    "mo": ("m4", 1.0, (0.76, 0.58, 0.48), (0.60, 0.41, 0.36), (0.0042, 0.0015, -0.0015), 0.4, 0.7, 0.8),
    "fy": ("f0", 0.0, (0.845, 0.665, 0.565), (0.74, 0.405, 0.37), (0.0027, 0.0040, 0.0015), 0.0, 0.8, 0.0),
    "fm": ("f3", 0.45, (0.80, 0.61, 0.505), (0.67, 0.39, 0.35), (0.0028, 0.0034, 0.0005), 0.0, 0.65, 0.15),
    "fo": ("f4", 1.0, (0.79, 0.62, 0.53), (0.63, 0.42, 0.38), (0.0026, 0.0028, -0.0015), 0.0, 0.6, 0.85),
}


def eyes_tex() -> None:
    """눈알: 흰자는 조금 탁하게, 홍채는 테를 짙게, 위쪽은 눈꺼풀 그늘. 가로 넷 = 갈색·짙은 갈색·회청·녹갈."""
    n = 256
    yy, xx = np.mgrid[0:n, 0:n] / n * 2 - 1
    r, a = np.hypot(xx, yy), np.arctan2(yy, xx)
    out = []
    for iris in ((0.36, 0.215, 0.12), (0.2, 0.125, 0.085), (0.36, 0.44, 0.5), (0.34, 0.33, 0.18)):
        ray = 0.5 + 0.25 * np.sin(a * 37 + 2 * np.sin(a * 5)) + 0.25 * np.sin(a * 61 + 1.3)
        white = np.array([0.66, 0.625, 0.595]) * (1 - 0.45 * smooth(0.5, 0.95, r))[..., None]
        ic = np.array(iris) * (0.7 + 0.7 * ray * smooth(0.18, 0.45, r))[..., None] * (1 - 0.72 * smooth(0.37, 0.475, r))[..., None]
        k = smooth(0.50, 0.465, r)[..., None]
        c = white * (1 - k) + ic * k
        c = c * (1 - 0.96 * smooth(0.205, 0.17, r))[..., None]
        c = c * (1 - 0.6 * smooth(0.0, -0.45, yy))[..., None]
        glint = smooth(0.075, 0.045, np.hypot(xx + 0.13, yy + 0.16))[..., None]
        out.append(c * (1 - glint) + 0.95 * glint)
    S.save(np.concatenate(out, 1), os.path.join(TEX, "villager_eyes_diff.jpg"))


def cloth_tex(n: int = 1024) -> None:
    """옷감: 가는 능직. 전에는 굵은 격자와 가로세로 얼룩 띠가 그대로 보여 종이처럼 평평했다."""
    f = np.fft.fftfreq(n) * n
    fx, fy = np.meshgrid(f, f)

    def cloud(seed, lo, hi, sx=1.0, sy=1.0):      # 이어 붙여도 금이 없는 구름
        r = np.hypot(fx * sx, fy * sy)
        q = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(n, n))) * ((r >= lo) & (r <= hi)) / np.maximum(r, 1) ** 1.3).real
        return np.clip(q / q.std() / 2.5, -1, 1)
    y, x = np.mgrid[0:n, 0:n] / n
    for name, base, lines in (("villager_cloth", (0.5, 0.46, 0.4), 170), ("villager_coat", (0.34, 0.27, 0.2), 128)):
        k = len(name)
        slub = cloud(k, 6, 300, 1.0, 14.0) + cloud(k + 1, 6, 300, 14.0, 1.0)
        twill = np.sin(2 * np.pi * lines * (x + y) + 0.5 * slub)
        wear, fuzz = cloud(k + 2, 1, 14), cloud(k + 3, 60, 400)
        v = 0.75 * (1 + 0.03 * twill + 0.022 * slub + 0.035 * wear + 0.06 * fuzz)
        warm = 1 + 0.03 * cloud(k + 4, 1, 6)[..., None] * np.array([1.0, 0.0, -1.0])
        S.save(np.array(base) * v[..., None] * warm, os.path.join(TEX, name + "_diff.jpg"))
        S.save(S.normal_from_height(0.05 * twill + 0.09 * slub + 0.16 * fuzz + 0.5 * wear, 1.4), os.path.join(TEX, name + "_nor.jpg"))
    # 가죽: 잔 알갱이와 닳아 밝아진 자리(전에는 가죽에도 천의 격자가 찍혀 있었다)
    grain, crease, wear = cloud(41, 40, 260), np.abs(cloud(43, 8, 60)), cloud(47, 1, 10)
    v = 0.78 * (1 + 0.06 * grain - 0.09 * smooth(0.10, 0.0, crease) + 0.16 * wear)
    S.save((np.array((0.15, 0.12, 0.095)) * v[..., None])[::2, ::2], os.path.join(TEX, "villager_leather_diff.jpg"))
    S.save(S.normal_from_height(0.10 * grain + 0.16 * smooth(0.0, 0.12, crease) + 0.4 * wear, 1.3), os.path.join(TEX, "villager_leather_nor.jpg"))


def eye_mesh(h: Head, P: np.ndarray, which: int, gaze=(0.0, 0.0)) -> dict:
    """눈알의 그림 자리를 앞에서 곧게 비춰 새로 편다(동공이 눈 가운데에 오게)."""
    ms = []
    for s in "lr":
        fs = [f for g, f in h.faces if g == f"helper-{s}-eye"]
        ids = sorted({v for f in fs for v, _ in f})
        q = P[ids]
        c = (q.min(0) + q.max(0)) / 2
        rad = (q[:, 1].max() - q[:, 1].min()) / 2
        at = {v: i for i, v in enumerate(ids)}
        t = np.array([x for f in fs for x in tri([at[v] for v, _ in f])])
        n = unit(q - c + [0, 0, 0.004])
        look = np.array([0.0007 * (-1 if s == "l" else 1) + gaze[0], -0.0008 + gaze[1]])      # 코끝 쪽·살짝 아래를 본다
        g = (q[:, :2] - c[:2] - look) / (rad * 1.24)
        g = np.clip(g, -0.98, 0.98)
        uv = np.stack([(g[:, 0] * 0.5 + 0.5 + which) / 4, 0.5 - g[:, 1] * 0.5], 1)
        ms.append(dict(p=q, n=n, uv=uv, t=t, w=np.zeros((len(q), len(h.names)))))
    m = T.join(ms)
    m["w"][:, h.names.index("Head")] = 1
    return m


# ------------------------------------------------------------------ 머리카락: 두피에서 자라는 가닥 띠

def hair_tex(n: int = 1024) -> None:
    """여덟 줄 띠(위 = 뿌리): 가는 올이 모여 갈래지고 끝에서 흩어진다. 맨 위 8분의 1은 두피 바탕용으로 꽉 차 있다."""
    rng = np.random.default_rng(5)
    a, l = np.zeros((n, n)), np.full((n, n), 0.55)
    w = n // 8
    v = np.arange(n) / n
    for c in range(8):
        lock = np.sort(rng.uniform(0.12, 0.88, 5 + c % 3))          # 끝이 모이는 갈래
        for k in range(120):
            x0 = rng.uniform(0.04, 0.96)
            to = lock[np.abs(lock - x0).argmin()] + rng.normal(0, 0.035)
            end = rng.uniform(0.70, 1.0) if rng.random() < 0.75 else rng.uniform(0.4, 0.8)
            pull = x0 + (to - x0) * (0.75 * smooth(0.25, 1.0, v))
            x = np.clip(pull + 0.012 * np.sin(v * rng.uniform(4, 9) + rng.uniform(0, 6)), 0.015, 0.985) * w + c * w
            th = rng.uniform(1.0, 2.3) * (1 - 0.6 * smooth(end - 0.4, end, v)) * (v < end) * smooth(-0.02, 0.17 + 0.12 * rng.random(), v)
            lum = rng.uniform(0.40, 1.0) ** 1.1
            for y in np.where(th > 0.25)[0]:
                i0, i1 = int(max(c * w, x[y] - th[y] - 1)), int(min(c * w + w, x[y] + th[y] + 2))
                d = np.abs(np.arange(i0, i1) + 0.5 - x[y]) / th[y]
                k_ = np.clip(1.4 - d, 0, 1)
                a[y, i0:i1] = np.maximum(a[y, i0:i1], k_)
                l[y, i0:i1] = l[y, i0:i1] * (1 - k_) + lum * (1 - 0.3 * np.minimum(d, 1)) * k_
    a[v < 0.115] = 1.0
    rgb = np.repeat(l[..., None], 3, 2) * np.array([1.0, 0.985, 0.97])
    img = np.concatenate([rgb, a[..., None]], 2)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(TEX, "villager_hair_diff.png"))
    S.save(S.normal_from_height(l * 0.8 + a * 0.3, 1.2), os.path.join(TEX, "villager_hair_nor.jpg"))


def big_c(ms: list) -> np.ndarray:
    """가장 큰 조각의 면 가운데들."""
    m = max(ms, key=lambda q: len(q["t"]))
    return np.ascontiguousarray(m["p"][m["t"]].mean(1))


class Hair:
    def __init__(self, h: Head, P=None):
        self.h = h
        self.P = h.P if P is None else P
        self.n = h.normal(self.P)
        t = h._t
        self.t = t
        c = self.P[t].mean(1)
        a = self.P[t]
        self.area = np.linalg.norm(np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]), axis=1) / 2
        ear = (np.abs(c[:, 0]) > 0.074) & (c[:, 1] < h.eye[1] + 0.016) & (c[:, 1] > h.eye[1] - 0.06) & (c[:, 2] > -0.055)
        self.ear = ear
        self.c = c
        self.line = T.hairline(c, unit(self.n[t].sum(1)))
        ids = np.unique(t)
        # 머리·목 + 어깨 옷 위로 흐르게
        g, names, _ = F._load(BODY[h.sex])
        cl = [T.read(g, p, len(names)) for p in g.j["meshes"][0]["primitives"] if g.j["materials"][p["material"]]["name"] in (T.CLOTH, T.PLAIN, T.LEATHER)]
        sh = T.join([{k: m[k] for k in ("p", "n", "uv", "w", "t")} for m in cl])
        s = (sh["p"][:, 1] > 1.25) & (np.abs(sh["p"][:, 0]) < 0.3)
        self.tree = cKDTree(np.concatenate([self.P[ids], sh["p"][s]]))
        self.tn = np.concatenate([self.n[ids], sh["n"][s]])
        self.tp = self.tree.data
        self.mid = np.array([0.0, 1.705, -0.012])
        self.strips = []

    def roots(self, where, count: int, rng) -> tuple:
        """where(자리) > 0인 두피에 고르게."""
        k = (where(self.c) > 0) & ~self.ear
        pr = self.area * k
        f = rng.choice(len(pr), count * 6, p=pr / pr.sum())
        r = rng.random((count * 6, 2))
        r[r.sum(1) > 1] = 1 - r[r.sum(1) > 1]
        a, b, c = (self.P[self.t[f, i]] for i in range(3))
        p = a + (b - a) * r[:, :1] + (c - a) * r[:, 1:]
        n = unit(self.n[self.t[f]].sum(1))
        keep, d = [0], np.linalg.norm(p - p[0], axis=1)      # 가장 먼 점부터: 뭉치지 않게
        for _ in range(count - 1):
            i = int(d.argmax())
            keep.append(i)
            d = np.minimum(d, np.linalg.norm(p - p[i], axis=1))
        return p[keep], n[keep]

    def grow(self, p, n, flow, length, lift, weight=0.0, steps=7, wave=0.0, rng=None, stiff=0.55, face=False, hug=0.0) -> tuple:
        """flow(자리, 진행 0~1) = 빗어 넘긴 쪽. 매 걸음 머리통 밖으로 밀려나며 weight만큼 처진다."""
        L = np.broadcast_to(np.asarray(length, float), (len(p),))
        lf = np.broadcast_to(np.asarray(lift, float), (len(p),))
        q, d = p + n * 0.001, unit(flow(p, 0.0) + n * 0.25)
        out, nn = [q], [n]
        ph = rng.uniform(0, 6.28, len(p)) if rng is not None else 0
        for s in range(1, steps + 1):
            t = s / steps
            d = unit(d * stiff + flow(q, t) * (1 - stiff) + np.array([0, -weight * t, 0]))
            q = q + d * (L / steps)[:, None]
            dist, i = self.tree.query(q, k=4)
            w = 1 / (dist + 1e-4)
            w /= w.sum(1, keepdims=True)
            cn = unit((self.tn[i] * w[..., None]).sum(1))
            sd = ((q - (self.tp[i] * w[..., None]).sum(1)) * cn).sum(1)
            need = lf * np.sin(min(t * 1.6, 1.57)) + 0.002
            push = np.clip(need - sd, 0, 0.04) * (dist[:, 0] < 0.05)
            q = q + cn * push[:, None]
            loose = np.clip(sd - need * 1.15, 0, 0.05) * hug * (cn[:, 1] > -0.35)      # 머리통 밖으로 뻗지 않고 등을 타고 눕는다
            q = q - cn * loose[:, None]
            if not face:      # 얼굴 앞은 비운다: 앞머리는 관자놀이 밖으로 흘러내린다
                clear = 0.071 * smooth(1.738, 1.700, q[:, 1]) * smooth(0.015, 0.04, q[:, 2])
                q[:, 0] = np.where(np.abs(q[:, 0]) < clear, np.sign(q[:, 0] + 1e-6) * clear, q[:, 0])
            side = np.cross(d, cn)
            out.append(q + side * (wave * np.sin(t * 5 + ph) * t)[:, None])
            nn.append(cn)
        return np.stack(out, 1), np.stack(nn, 1)

    def ribbons(self, path, nn, width, rng, root=0.45, tip=0.35, shade=(0.5, 1.0), bow=0.25, cols=8) -> dict:
        """가닥 길 → 가운데가 도톰한 띠(점 셋 × 마디)."""
        N, K = path.shape[:2]
        width = np.broadcast_to(np.asarray(width, float), (N,))
        tan = unit(np.gradient(path, axis=1))
        side = unit(np.cross(tan, nn))
        up = np.cross(side, tan)
        s = np.linspace(0, 1, K)
        w = width[:, None] * (root + (1 - root) * np.minimum(s * 3, 1)) * (1 - (1 - tip) * s ** 2.5)
        roll = rng.uniform(-0.3, 0.3, N)[:, None, None]
        side = unit(side + up * roll)
        P = np.stack([path - side * w[..., None] / 2, path + up * (w * bow)[..., None], path + side * w[..., None] / 2], 2)
        out = unit(path - self.mid * [1, 0, 1] - np.array([0, 1, 0]) * np.maximum(path[..., 1:2] * 0 + self.mid[1], 0))
        base = unit(up * 0.6 + out * 0.6)
        n = np.stack([unit(base - side * 0.35), base, unit(base + side * 0.35)], 2)
        col = rng.integers(0, cols, N)
        flip = rng.random(N) < 0.5
        u = np.array([0.03, 0.5, 0.97])
        U = np.where(flip[:, None], 1 - u, u)
        U = (col[:, None] + U) / 8
        uv = np.stack([np.broadcast_to(U[:, None], (N, K, 3)), np.broadcast_to(s[None, :, None] * 0.855 + 0.135, (N, K, 3))], -1)
        tint = rng.uniform(0.84, 1.1, N)
        c = (shade[0] + (shade[1] - shade[0]) * smooth(0, 0.45, s))[None] * tint[:, None]
        c = np.broadcast_to(c[..., None], (N, K, 3))
        i = np.arange(N * K * 3).reshape(N, K, 3)
        q = [np.stack([i[:, :-1, a], i[:, :-1, a + 1], i[:, 1:, a + 1], i[:, 1:, a]], -1).reshape(-1, 4) for a in (0, 1)]
        q = np.concatenate(q)
        self.strips.append((N, K))
        return dict(p=P.reshape(-1, 3), n=n.reshape(-1, 3), uv=uv.reshape(-1, 2), c=np.repeat(np.clip(c, 0, 1).reshape(-1, 1), 3, 1), t=np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))

    def cap(self, where, gap=0.0035, shade=0.5, fringe=(0.006, 0.010), down=False) -> dict:
        """두피가 비치지 않게 까는 얇은 바탕. 가장자리는 면을 자른 선이 아니라 가는 올로 흩어진다(전에는 이마 선이 톱니였다)."""
        out, in_ = fringe
        k = (where(self.c) > -out - 0.004) & ~self.ear
        lab = T.parts(dict(p=self.P, n=self.n, uv=self.P[:, :2], w=self.P, t=self.t[k]))      # 귀 앞에 떨어져 남은 조각은 버린다
        k &= np.isin(np.round(self.c * 1e6).astype(np.int64).view("i8,i8,i8").reshape(-1), np.round(big_c(lab) * 1e6).astype(np.int64).view("i8,i8,i8").reshape(-1))
        used, inv = np.unique(self.t[k], return_inverse=True)
        m = dict(p=self.P[used], n=self.n[used], uv=np.zeros((len(used), 2)), w=np.zeros((len(used), 1)), t=inv.reshape(-1, 3))
        m = T.cut(T.halve(m) if len(m["t"]) < 1500 else m, lambda p, n: where(p) + out)
        p, n, f = m["p"], m["n"], where(m["p"])
        a = np.arctan2(p[:, 0], p[:, 2] + 0.01)
        u = (p[:, 0] / 0.13 + 0.03) if down else 0.03 + a / np.pi * 1.55 + 0.4 * np.maximum(1.70 - p[:, 1], 0)
        uv = np.stack([u, np.interp(f, [-out, in_ * 0.4, in_], [0.93, 0.45, 0.06])], 1)
        g = np.clip(gap * smooth(-out, 0.012, f) + 0.0007, 0, gap)
        return dict(p=p + n * g[:, None], n=n, uv=uv, c=np.full((len(p), 3), shade), t=m["t"])

    def done(self, ms: list) -> dict:
        """머리 한 벌과 게임 거리용 가벼운 벌("far")."""
        st, left = [], list(self.strips)
        for m in ms:
            hit = bool(left) and len(m["p"]) == left[0][0] * left[0][1] * 3
            st.append(left.pop(0) if hit else None)
            m.pop("w", None)
        self.strips = []
        full = self.bind(ms)
        full["far"] = self.bind(light_hair(self, ms, st))
        return full

    def bind(self, ms: list) -> dict:
        at = np.cumsum([0] + [len(m["p"]) for m in ms])
        m = {k: np.concatenate([x[k] for x in ms]) for k in ("p", "n", "uv", "c")} | {"t": np.concatenate([x["t"] + o for x, o in zip(ms, at)])}
        y = m["p"][:, 1]
        hd, nk = smooth(1.52, 1.60, y), smooth(1.40, 1.50, y)
        w = np.zeros((len(y), len(self.h.names)))
        w[:, self.h.names.index("Head")] = hd
        w[:, self.h.names.index("neck_01")] = (1 - hd) * nk
        w[:, self.h.names.index("spine_03")] = (1 - hd) * (1 - nk)
        m["w"] = w
        return m


def away(part, back=0.0, down=0.0, fore=0.0):
    """가르마(part = x 자리)에서 양옆으로, 정수리에서 둘레로."""
    crown = np.array([part * 0.5, 1.80, -0.055])

    def f(p, t):
        s = np.where(p[:, 0] > part, 1.0, -1.0) * (0.55 + 0.45 * np.tanh(np.abs(p[:, 0] - part) / 0.012))
        o = np.zeros_like(p)
        o[:, 0] = s
        r = p - crown
        o += 0.7 * unit(r * [1, 0, 1]) * [0.6, 1, 1] * (1 - 0.8 * smooth(0.03, 0.06, p[:, 2]) * (fore <= 0))[:, None]
        o[:, 2] += fore * smooth(0.0, 0.05, p[:, 2]) - back
        o[:, 1] += -down
        o = unit(o)
        lowk = smooth(1.735, 1.67, p[:, 1])[:, None]          # 귀 아래부터는 곧게 떨어지며 목 쪽으로 모인다
        fall_ = np.stack([-1.6 * p[:, 0], np.full(len(p), -1.0), -1.2 * (p[:, 2] + 0.03)], 1)
        return unit(o * (1 - lowk) + fall_ * lowk)
    return f


def toward(pt, up=0.0):
    pt = np.array(pt)

    def f(p, t):
        return unit(unit(pt - p) + [0, up, 0])
    return f


def style(H: Hair, name: str) -> dict:
    rng = np.random.default_rng(sum(map(ord, name)) + (7 if H.h.sex == "f" else 0))
    line = lambda c: T.hairline(c, c)
    front = lambda c: line(c)
    ey = H.h.eye[1]
    ms = []

    def add(where, count, flow, length, lift, width, weight=0.0, steps=6, wave=0.0, jitter=0.25, **kw):
        p, n = H.roots(where, int(count * 0.68), rng)
        width = width * 1.32
        L = length(p) if callable(length) else np.full(len(p), length)
        L = L * rng.uniform(1 - jitter, 1 + jitter * 0.4, len(p))
        lf = (lift(p) if callable(lift) else lift) * rng.uniform(0.6, 1.25, len(p))
        path, nn = H.grow(p, n, flow, L, lf, weight, steps, wave, rng, kw.pop("stiff", 0.55), kw.pop("face", False), kw.pop("hug", 0.0))
        ms.append(H.ribbons(path, nn, width * rng.uniform(0.75, 1.25, len(p)), rng, **kw))
        return path

    top = lambda c: np.minimum(line(c), c[:, 1] - (ey + 0.052))
    sides = lambda c: np.minimum(line(c), (ey + 0.062) - c[:, 1])
    hem = lambda c: np.minimum(line(c), 0.016 - line(c))
    if name == "crop":            # 짧게 깎은 머리: 옆은 바짝, 위는 앞으로 흩어 세움
        ms.append(H.cap(line))
        add(sides, 170, away(0.0, down=1.2, back=0.35), 0.026, 0.004, 0.013, steps=3, tip=0.5)
        add(top, 150, away(0.02, fore=1.6, back=-0.2), 0.050, 0.014, 0.014, steps=4, tip=0.25, wave=0.004)
        add(top, 70, away(-0.02, fore=1.2, back=0.0), 0.045, 0.024, 0.012, steps=4, tip=0.2, wave=0.006, shade=(0.6, 1.1))
    elif name == "swept":         # 옆 가르마로 넘긴 머리
        ms.append(H.cap(line))
        add(sides, 150, away(0.0, down=1.0, back=0.9), 0.040, 0.005, 0.014, steps=4, tip=0.45)
        lift_ = lambda p: 0.006 + 0.017 * smooth(0.005, 0.06, p[:, 2]) * smooth(0.06, 0.02, np.abs(p[:, 0]))
        def fl(p, t):      # 가르마에서 비스듬히 뒤로, 옆머리에 닿으면 귀 뒤로 내려간다
            low = smooth(1.785, 1.735, p[:, 1])
            return unit(np.stack([-0.75 * (1 - low) - 0.1 * low, 0.25 * (1 - t) * smooth(0.05, 0.08, p[:, 2]) - 0.75 * low, np.full(len(p), -0.85)], 1))
        def fr(p, t):
            return unit(np.stack([np.full(len(p), 0.35), np.full(len(p), -0.7), np.full(len(p), -0.8)], 1))
        add(lambda c: np.minimum(top(c), 0.036 - c[:, 0]), 250, fl, 0.082, lift_, 0.013, 0.35, 8, 0.002, tip=0.3, hug=0.9, stiff=0.45)
        add(lambda c: np.minimum(top(c), c[:, 0] - 0.030), 70, fr, 0.06, 0.007, 0.012, 0.3, 6, 0.002, tip=0.3, hug=0.9)
    elif name == "shag":          # 턱까지 내려오는 흐트러진 머리
        ms.append(H.cap(line))
        add(line, 230, away(0.012, down=0.9, back=0.35), lambda p: 0.115 + 0.35 * np.maximum(p[:, 1] - 1.72, 0), 0.010, 0.019, 0.9, 8, 0.007, tip=0.2)
        add(top, 90, away(0.012, down=0.5, back=0.15), 0.135, 0.020, 0.016, 0.9, 8, 0.010, tip=0.15, shade=(0.65, 1.1))
        add(lambda c: np.minimum(hem(c), c[:, 2] - 0.055), 30, away(0.012, down=0.5, back=-0.15), 0.06, 0.010, 0.012, 0.6, 6, 0.004, tip=0.15, face=True)
    elif name in ("tied", "bun", "braid", "updo"):
        tie = np.array([0.0, 1.715, -0.122]) if name != "braid" else np.array([0.0, 1.645, -0.098])
        if name in ("bun", "updo"):
            tie = np.array([0.0, 1.735 if name == "bun" else 1.68, -0.118])
        ms.append(H.cap(line))
        far = lambda p: np.linalg.norm(p - tie, axis=1) * 1.12
        add(line, 230, toward(tie), far, 0.006, 0.017, 0.0, 8, 0.0015, jitter=0.04, tip=0.55, stiff=0.35)
        add(hem, 60, toward(tie, 0.15), far, 0.009, 0.013, 0.0, 8, 0.002, jitter=0.06, tip=0.5, stiff=0.35)
        if name != "tied" or H.h.sex == "f":                        # 관자놀이에 흘러내린 잔머리
            add(lambda c: np.minimum(hem(c), np.minimum(c[:, 2] - 0.03, 0.09 - c[:, 2])), 12, away(0.0, down=1.6, back=-0.1), 0.085, 0.006, 0.006, 0.9, 7, 0.004, tip=0.1, face=True)
        if name == "tied":
            m = 34
            p = tie + rng.normal(0, 0.006, (m, 3))
            fall = lambda q, t: unit(np.array([0, -1.0 - t, -0.75 * (1 - t) ** 2])[None] + rng.normal(0, 0.05, q.shape))
            path, nn = H.grow(p, np.repeat([[0, 0, -1.0]], m, 0), fall, rng.uniform(0.17, 0.25, m), rng.uniform(0.012, 0.03, m), 0.5, 8, 0.007, rng)
            ms.append(H.ribbons(path, nn, 0.021, rng, tip=0.2, shade=(0.7, 1.0)))
            ms.append(ring(H, tie, 0.0125, 0.016, np.array([0, -0.55, -0.83])))
        if name in ("bun", "updo"):
            ms.append(knot(H, tie + [0, 0.004 if name == "bun" else -0.006, -0.018], 0.034 if name == "bun" else 0.038, rng))
        if name == "braid":
            k = np.array([[0, 1.645, -0.098], [0.02, 1.60, -0.095], [0.062, 1.555, -0.062], [0.088, 1.515, 0.008], [0.088, 1.465, 0.078], [0.080, 1.40, 0.108], [0.074, 1.33, 0.112]])
            ms.append(plait(H, k, 0.0155, rng))
    elif name == "long":          # 어깨를 덮는 긴 머리
        ms.append(H.cap(line))
        add(line, 250, away(0.018, down=0.8, back=0.75), lambda p: 0.27 + 0.5 * np.maximum(p[:, 1] - 1.70, 0), 0.009, 0.023, 1.3, 11, 0.009, jitter=0.15, tip=0.3)
        add(top, 110, away(0.018, down=0.5, back=0.7), 0.33, 0.022, 0.019, 1.3, 11, 0.012, jitter=0.15, tip=0.2, shade=(0.65, 1.08))
    elif name == "bob":           # 턱선에서 자른 단발
        ms.append(H.cap(line))
        add(line, 250, away(-0.014, down=1.0, back=0.25), lambda p: 0.125 + 0.9 * np.maximum(p[:, 1] - 1.70, 0), 0.013, 0.021, 1.2, 8, 0.003, jitter=0.08, tip=0.6)
        add(top, 90, away(-0.014, down=0.6, back=0.2), 0.205, 0.021, 0.018, 1.2, 9, 0.005, jitter=0.08, tip=0.5, shade=(0.65, 1.08))
    elif name == "thin":          # 정수리가 벗어진 늙은 머리
        rest = lambda c: np.minimum(line(c), np.maximum(ey + 0.052 - c[:, 1] - 0.2 * np.maximum(c[:, 2], 0), -1))
        ms.append(H.cap(rest, 0.002, 0.7))
        add(rest, 200, away(0.0, down=1.2, back=0.6), 0.05, 0.007, 0.014, 0.4, 4, 0.004, tip=0.25, shade=(0.75, 1.0))
    elif name == "under":         # 두건·머릿수건 속: 이마에 보이는 앞머리만
        show = lambda c: np.minimum(line(c), 0.016 - folds.kerchief_line(c))
        ms.append(H.cap(line, 0.002))
        add(show, 260, toward(np.array([0.0, 1.70, -0.13]), 0.12), 0.085, 0.0025, 0.009, 0.0, 6, 0.001, tip=0.6, hug=1.0, stiff=0.3, root=0.3, bow=0.12)
    return H.done(ms)


def ring(H, at, rad, wide, ax) -> dict:
    ax = unit(ax)
    a = unit(np.cross(ax, [1, 0, 0]))
    b = np.cross(ax, a)
    th = np.linspace(0, 2 * np.pi, 13)
    r = np.cos(th)[:, None] * a + np.sin(th)[:, None] * b
    p = np.concatenate([at + r * rad - ax * wide / 2, at + r * rad + ax * wide / 2])
    i = np.arange(12)
    return dict(p=p, n=np.concatenate([r, r]), uv=np.full((26, 2), [0.0625, 0.1]), c=np.full((26, 3), 0.28), t=np.concatenate([np.stack([i, i + 1, i + 14], 1), np.stack([i, i + 14, i + 13], 1)]))


def knot(H, c, rad, rng) -> dict:
    """틀어 올린 쪽: 공 둘레를 감는 띠들."""
    N, K = 46, 9
    ax = unit(rng.normal(0, 1, (N, 3)) * [0.35, 0.35, 1] + [0, 0, 0.0])
    a = unit(np.cross(ax, rng.normal(0, 1, (N, 3))))
    b = np.cross(ax, a)
    th = np.linspace(0, 1, K)[None] * rng.uniform(2.4, 3.6, N)[:, None]
    off = rng.uniform(-0.75, 0.75, N)
    rr = np.sqrt(1 - off ** 2)
    d = np.cos(th)[..., None] * a[:, None] * rr[:, None, None] + np.sin(th)[..., None] * b[:, None] * rr[:, None, None] + ax[:, None] * off[:, None, None]
    r = rad * rng.uniform(0.86, 1.04, N)
    path = c + d * [1.0, 0.94, 0.82] * r[:, None, None]
    m = H.ribbons(path, d, 0.017, rng, root=0.9, tip=0.8, shade=(0.8, 1.0))
    m["n"] = unit(m["p"] - c)
    return m


def plait(H, key, rad, rng) -> dict:
    """세 가닥 땋은 머리: 가닥마다 둥근 관."""
    from scipy.interpolate import CubicSpline
    s = np.linspace(0, 1, len(key))
    n = 64
    u = np.linspace(0, 1, n)
    mid = CubicSpline(s, key)(u)
    tan = unit(np.gradient(mid, axis=0))
    ref = unit(np.stack([mid[:, 0] * 0.4, 0 * u, mid[:, 2] + 0.0], 1) + 1e-6)
    a = unit(np.cross(tan, ref))
    b = np.cross(a, tan)
    ms = []
    fat = rad * (1 - 0.45 * u) * smooth(-0.02, 0.05, u)
    for k in range(3):
        ph = u * 2 * np.pi * 6.0 + k * 2 * np.pi / 3
        c = mid + a * (np.sin(ph) * fat * 0.62)[:, None] + b * (np.sin(2 * ph) * fat * 0.36)[:, None]
        tt = unit(np.gradient(c, axis=0))
        x = unit(np.cross(tt, b))
        y = np.cross(x, tt)
        R = 6
        th = np.arange(R + 1) / R * 2 * np.pi
        d = np.cos(th)[None, :, None] * x[:, None] + np.sin(th)[None, :, None] * y[:, None]
        p = c[:, None] + d * (fat * 0.66)[:, None, None]
        i = np.arange(n * (R + 1)).reshape(n, R + 1)
        q = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
        uv = np.stack(np.broadcast_arrays((k + 0.25 + 0.5 * np.abs(th / np.pi - 1)[None]) / 8, (0.05 + (u * 9 % 1) * 0.25)[:, None]), -1)
        cav = 0.72 + 0.28 * np.abs(np.sin(ph))[:, None]
        ms.append(dict(p=p.reshape(-1, 3), n=d.reshape(-1, 3), uv=uv.reshape(-1, 2), c=np.repeat(np.broadcast_to(cav, (n, R + 1)).reshape(-1, 1), 3, 1), t=np.concatenate([q[:, [0, 2, 1]], q[:, [0, 3, 2]]])))
    m = 14
    path = mid[-1] + rng.normal(0, 0.003, (m, 1, 3)) + np.linspace(0, 1, 5)[None, :, None] * (np.array([0, -0.06, 0.004]) + rng.normal(0, 0.007, (m, 1, 3)))
    ms.append(H.ribbons(path, np.repeat(b[-1][None, None], m, 0).repeat(5, 1), 0.011, rng, tip=0.15, shade=(0.8, 1.0)))
    at = np.cumsum([0] + [len(x["p"]) for x in ms])
    return {k: np.concatenate([x[k] for x in ms]) for k in ("p", "n", "uv", "c")} | {"t": np.concatenate([x["t"] + o for x, o in zip(ms, at)])}


def beard(H: Hair, name: str) -> dict:
    rng = np.random.default_rng(len(name) * 31)
    my = H.h.mouth[1]
    x_ = lambda c: np.abs(c[:, 0])
    jaw = lambda c: np.minimum.reduce([my - 0.012 - c[:, 1] + 1.0 * np.maximum(x_(c) - 0.026, 0) + 0.25 * np.maximum(0.014 - x_(c), 0), c[:, 1] - 1.572, c[:, 2] - 0.012 - 0.2 * np.maximum(1.60 - c[:, 1], 0), 0.078 - x_(c)])
    lip = lambda c: np.minimum.reduce([c[:, 1] - my - 0.0085, my + 0.020 - c[:, 1] - 0.18 * x_(c), 0.034 - x_(c), c[:, 2] - 0.080])
    dn = lambda p, t: unit(np.stack([p[:, 0] * 1.5, -1.0 + 0 * p[:, 0], 0.35 - 0.5 * t + 0 * p[:, 0]], 1))
    out = lambda p, t: unit(np.stack([np.sign(p[:, 0]) * 1.0, -0.65 - 0.7 * t + 0 * p[:, 0], 0.15 + 0 * p[:, 0]], 1))
    ms = []

    def add(where, count, flow, L, lift, w, steps=4, **k):
        p, n = H.roots(where, count, rng)
        LL = L(p) if callable(L) else np.full(len(p), L)
        path, nn = H.grow(p, n, flow, LL * rng.uniform(0.7, 1.15, len(p)), lift, 0.3, steps, 0.003, rng, face=True)
        ms.append(H.ribbons(path, nn, w * rng.uniform(0.7, 1.2, len(p)), rng, tip=0.45, shade=(0.62, 1.0), **k))
    if name != "tache":
        ms.append(H.cap(jaw, 0.0018, 0.6, (0.005, 0.009), True))
    if name == "short":
        add(jaw, 230, dn, 0.013, 0.003, 0.012, 3)
        add(lip, 64, out, 0.021, 0.0025, 0.010, 3)
    elif name == "full":
        add(jaw, 230, dn, lambda p: 0.026 + 0.030 * smooth(0.055, 0.0, np.abs(p[:, 0])), 0.007, 0.014)
        add(lip, 50, out, 0.026, 0.004, 0.010)
    elif name == "long":
        add(jaw, 240, dn, lambda p: 0.032 + 0.095 * smooth(0.055, 0.0, np.abs(p[:, 0])), 0.009, 0.016, 5)
        add(lip, 54, out, 0.036, 0.005, 0.011)
    elif name == "tache":
        add(lip, 70, out, 0.024, 0.0035, 0.010)
    return H.done(ms)


# ------------------------------------------------------------------ 게임 거리(23m)에서 쓰는 가벼운 단계

def light(m: dict, goal: int, err=0.02) -> dict:
    """살은 이음매를 지키며 줄인다(점은 원래 것을 골라 쓰므로 무게·그림 자리·법선이 그대로)."""
    import ctypes as C
    import meshoptimizer as mo
    from meshoptimizer import simplifier
    fp, z = C.POINTER(C.c_float), C.c_size_t      # 묶음이 이 함수의 인자 꼴을 적어 두지 않았다
    simplifier.lib.meshopt_simplifyWithAttributes.argtypes = [C.POINTER(C.c_uint), C.POINTER(C.c_uint), z, fp, z, z, fp, z, fp, z, C.POINTER(C.c_ubyte), z, C.c_float, C.c_uint, fp]
    simplifier.lib.meshopt_simplifyWithAttributes.restype = z
    idx = np.ascontiguousarray(m["t"].reshape(-1).astype(np.uint32))
    if len(idx) <= goal * 3:
        return m
    at = np.concatenate([m["n"], m.get("c", np.ones((len(m["p"]), 3)))[:, :1]], 1).astype(np.float32)
    out = np.zeros(len(idx), np.uint32)
    n = mo.simplify_with_attributes(out, idx, np.ascontiguousarray(m["p"].astype(np.float32)), np.ascontiguousarray(at), np.array([0.25, 0.25, 0.25, 0.3], np.float32),
                                    target_index_count=goal * 3, target_error=err)
    t = out[:n].reshape(-1, 3).astype(np.int64)
    used, inv = np.unique(t, return_inverse=True)
    return {k: v[used] for k, v in m.items() if k != "t"} | {"t": inv.reshape(-1, 3)}


def light_hair(H: Hair, ms: list, strips: list) -> list:
    """머리카락 띠: 가운데 점을 빼고 마디를 반으로, 띠 셋에 하나를 덜고 남은 띠를 넓힌다."""
    out = []
    for m, st in zip(ms, strips):
        if st is None:
            out.append(light(m, 420, 0.05))
            continue
        N, K = st
        keep = np.arange(N) % 3 != 2
        ks = np.unique(np.round(np.linspace(0, K - 1, max(3, K // 2 + 1))).astype(int))
        g = {k: m[k].reshape(N, K, 3, -1)[keep][:, ks] for k in ("p", "n", "uv", "c")}
        p = g["p"]
        mid = p[:, :, 1:2]
        g["p"] = np.concatenate([mid + (p[:, :, :1] - mid) * 1.35, mid + (p[:, :, 2:] - mid) * 1.35], 2)
        for k in ("n", "uv", "c"):
            g[k] = g[k][:, :, [0, 2]]
        n, k_ = len(p), len(ks)
        i = np.arange(n * k_ * 2).reshape(n, k_, 2)
        q = np.stack([i[:, :-1, 0], i[:, :-1, 1], i[:, 1:, 1], i[:, 1:, 0]], -1).reshape(-1, 4)
        out.append({k: v.reshape(n * k_ * 2, -1) for k, v in g.items()} | {"t": np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])})
    return out


# ------------------------------------------------------------------ 쓰기

def prim(acc, m: dict, mat: int) -> dict:
    o = np.argsort(-m["w"], 1)[:, :4]
    w = np.take_along_axis(m["w"], o, 1)
    w = w / w.sum(1, keepdims=True)
    at = {"POSITION": acc(m["p"].astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": acc(m["n"].astype("<f4"), "VEC3", 5126, 34962),
          "TEXCOORD_0": acc(m["uv"].astype("<f4"), "VEC2", 5126, 34962), "JOINTS_0": acc(o.astype(np.uint8), "VEC4", 5121, 34962),
          "WEIGHTS_0": acc(w.astype("<f4"), "VEC4", 5126, 34962)}
    if "c" in m:
        c = np.concatenate([np.clip(m["c"], 0, 1), np.ones((len(m["c"]), 1))], 1)
        at["COLOR_0"] = acc(np.round(c * 65535).astype("<u2"), "VEC4", 5123, 34962)
    return {"attributes": at, "indices": acc(m["t"].reshape(-1).astype("<u2"), "SCALAR", 5123, 34963) if len(m["p"]) < 65535 else acc(m["t"].reshape(-1).astype("<u4"), "SCALAR", 5125, 34963), "material": mat}


def pack(path: str, items: list, mats: list) -> None:
    """items = [(이름, [(재질, 살)…])]: camp_m의 뼈대 위에 딴 메시로."""
    g, names, inv = F._load("camp_m")
    j = g.j
    ib = np.array(g.accessor(j["skins"][0]["inverseBindMatrices"])).astype("<f4").reshape(len(names), 16)
    old_node = next(i for i, n in enumerate(j["nodes"]) if "mesh" in n)
    blob, views, accs = bytearray(), [], []

    def acc(v, kind, code, target=None, box=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": v.nbytes} | ({"target": target} if target else {}))
        blob.extend(v.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": code, "count": len(v), "type": kind} | ({"normalized": True} if code == 5123 and kind == "VEC4" else {})
        if box:
            a |= {"min": v.min(0).tolist(), "max": v.max(0).tolist()}
        accs.append(a)
        return len(accs) - 1
    images = []
    texs = []

    def tex(f):
        if f not in images:
            images.append(f)
            texs.append({"sampler": 0, "source": len(images) - 1})
        return {"index": images.index(f)}
    ml = []
    for m in mats:
        pbr = {"baseColorFactor": [1, 1, 1, 1], "roughnessFactor": m["rough"], "metallicFactor": 0.0, "baseColorTexture": tex(m["diff"])}
        ml.append({"name": m["name"], "pbrMetallicRoughness": pbr, "doubleSided": m.get("two", False)} | ({"normalTexture": tex(m["nor"])} if "nor" in m else {})
                  | ({"alphaMode": "MASK", "alphaCutoff": 0.42} if m.get("cut") else {}))
    order = [m["name"] for m in mats]
    skin = {"inverseBindMatrices": acc(ib, "MAT4", 5126), "joints": j["skins"][0]["joints"], "name": "Armature"}
    meshes, nodes = [], [dict(n) for n in j["nodes"]]
    first = True
    kids = []
    for name, prs in items:
        pl = []
        for mt, m in prs:
            pl.append(prim(acc, m, order.index(mt)))
        meshes.append({"name": name, "primitives": pl})
        node = {"mesh": len(meshes) - 1, "name": name, "skin": 0}
        if first:
            nodes[old_node] = node
            first = False
        else:
            nodes.append(node)
            kids.append(len(nodes) - 1)
    for n in nodes:
        if old_node in n.get("children", []):
            n["children"] = n["children"] + kids
    while len(blob) % 4:
        blob.append(0)
    js = {"asset": {"version": "2.0", "generator": "abyss-rune tools/assets/villager_heads.py"}, "scene": 0, "scenes": j["scenes"], "nodes": nodes, "meshes": meshes,
          "skins": [skin], "materials": ml, "textures": texs, "images": [{"uri": "textures/" + f, "name": f.rsplit(".", 1)[0]} for f in images],
          "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    save_glb(path, js, blob)


def save_glb(path, j, blob) -> None:
    js = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))


def strip(name: str, heads: dict) -> str:
    """몸 glb에서 옛 머리·눈·머리카락을 떼고, 머릿수건·두건은 「Wrap」 메시로 갈라 벗길 수 있게."""
    path = os.path.join(F.DIR, name + ".glb")
    g, names, inv = F._load(name)
    bones = {n: np.linalg.inv(inv[n])[:3, 3] for n in names}
    j = g.j
    if j["asset"].get("extras", {}).get(MARK):
        return f"{name}: 이미 함"
    body, thin, head = [], [], []
    for p in j["meshes"][0]["primitives"]:
        mt = j["materials"][p["material"]]["name"]
        m = T.read(g, p, len(names))
        if "COLOR_0" in p["attributes"]:
            m["c"] = np.array(g.accessor(p["attributes"]["COLOR_0"])).astype(float)[:, :3]
        if mt in ("camp_eyes", T.HAIR):
            continue
        if mt in (T.CLOTH, T.WRAP, T.PLAIN, T.COAT):
            under = mt != T.COAT and (name.endswith("_coat") or name in ("camp_m", "camp_smith"))
            plain = folds.drape(m, bones, names, mt, under, False)
            m = folds.drape(m, bones, names, mt, under)
        else:
            plain = m
        if mt == T.SKIN:
            c = m["p"][m["t"]].mean(1)
            m = plain = T.take(m, m["t"][~((c[:, 1] > 1.40) & (np.abs(c[:, 0]) < 0.2))])
        elif mt in (T.CLOTH, T.WRAP) and name != "camp_merchant":
            on, off = [], []
            for q in folds.split(m):
                lo, hi = T.box(q)
                (on if hi[1] > 1.72 and lo[1] > 1.45 else off).append(q)
            if on:
                h = heads["f" if "_f" in name else "m"]
                scalp = dict(p=h.P, n=h.normal(h.P), uv=h.P[:, :2], w=np.zeros((len(h.P), len(names))), t=h._t)
                head.append((p["material"], folds.kerchief(scalp, folds.join(on), names)))
                if not off:
                    continue
                m = folds.join(off)
                plain = folds.join([q for q in folds.split(plain) if not (T.box(q)[1][1] > 1.72 and T.box(q)[0][1] > 1.45)])
        body.append((p["material"], m))
        thin.append((p["material"], plain))      # 먼 단계에는 솔기를 뺀다(한 점보다 가늘어 깜박인다)
    folds.occlude([m for _, m in body + head])
    folds.occlude([m for _, m in thin])
    far = [(k, light(m, max(120, int(3600 * len(m["t"]) / sum(len(x["t"]) for _, x in thin))), 0.03)) for k, m in thin]
    far_head = [(k, light(m, 700, 0.03)) for k, m in head]
    for im in j["images"]:
        for a, b in (("camp_cloth", "villager_cloth"), ("camp_coat", "villager_coat"), ("camp_leather", "villager_leather")):
            im["uri"] = im.get("uri", "").replace(a, b)
            im["name"] = im.get("name", "").replace(a, b)
    blob, views, accs = bytearray(), [], []

    def acc(v, kind, code, target=None, box=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": v.nbytes} | ({"target": target} if target else {}))
        blob.extend(v.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": code, "count": len(v), "type": kind} | ({"normalized": True} if code == 5123 and kind == "VEC4" else {})
        if box:
            a |= {"min": v.min(0).tolist(), "max": v.max(0).tolist()}
        accs.append(a)
        return len(accs) - 1
    ib = acc(np.array(g.accessor(j["skins"][0]["inverseBindMatrices"])).astype("<f4").reshape(len(names), 16), "MAT4", 5126)
    old = next(i for i, n in enumerate(j["nodes"]) if "mesh" in n)
    j["meshes"] = [{"name": "Body", "primitives": [prim(acc, m, k) for k, m in body]}]
    j["nodes"][old] = {"mesh": 0, "name": "Body", "skin": 0}
    for nm, prs in (("BodyFar", far), ("Wrap", head), ("WrapFar", far_head)):
        if not prs:
            continue
        j["meshes"].append({"name": nm, "primitives": [prim(acc, m, k) for k, m in prs]})
        j["nodes"].append({"mesh": len(j["meshes"]) - 1, "name": nm, "skin": 0})
        for n in j["nodes"]:
            if old in n.get("children", []):
                n["children"].append(len(j["nodes"]) - 1)
    while len(blob) % 4:
        blob.append(0)
    assert not j.get("animations")
    j["skins"][0]["inverseBindMatrices"] = ib
    j["accessors"], j["bufferViews"], j["buffers"] = accs, views, [{"byteLength": len(blob)}]
    j["asset"].setdefault("extras", {})[MARK] = True
    save_glb(path, j, blob)
    return f"{name}: 몸 {sum(len(m['t']) for _, m in body)} → {sum(len(m['t']) for _, m in far)} · 두건 {sum(len(m['t']) for _, m in head)} → {sum(len(m['t']) for _, m in far_head)}"


MARK = "heads_1224"
HAIR = {"m": ["crop", "swept", "shag", "tied", "thin", "under"], "f": ["long", "bob", "tied", "bun", "braid", "updo", "shag", "under"]}
BEARD = ["short", "full", "long", "tache"]


def main() -> None:
    root = sys.argv[1]
    heads = {s: Head(root, s) for s in "mf"}
    if "--no-tex" not in sys.argv:
        for k, (face, *a) in SKINS.items():
            h = heads[k[0]]
            paint(h, h.shape(FACES[face][0]), k, *a)
        eyes_tex()
        hair_tex()
        cloth_tex()
    items = []
    for i, (name, (tg, sk)) in enumerate(FACES.items()):
        h = heads[name[0]]
        P = h.shape(tg)
        face, eye = weigh(h, mesh_of(h, P, h.pick, atlas)), eye_mesh(h, P, [0, 1, 1, 2, 3, 1][int(name[1])], MIEN[name][1])
        items.append((f"face_{name}_far", [("vill_skin_" + sk, light(face, 1300)), ("vill_eyes", light(eye, 60, 0.2))]))
        items.append((f"face_{name}", [("vill_skin_" + sk, face), ("vill_eyes", eye)]))
    for s in "mf":
        H = Hair(heads[s])
        for n in HAIR[s]:
            m = style(H, n)
            items += [(f"hair_{s}_{n}", [("vill_hair", m)]), (f"hair_{s}_{n}_far", [("vill_hair", m["far"])])]
    for f in "012345":      # 수염은 얼굴마다 턱이 달라 얼굴마다 따로 심는다
        H = Hair(heads["m"], heads["m"].shape(FACES["m" + f][0]))
        for n in BEARD:
            m = beard(H, n)
            items += [(f"beard_{n}_m{f}", [("vill_hair", m)]), (f"beard_{n}_m{f}_far", [("vill_hair", m["far"])])]
    mats = [{"name": "vill_skin_" + k, "rough": 0.58, "diff": f"villager_{k}_diff.jpg", "nor": f"villager_{k}_nor.jpg"} for k in SKINS]
    mats += [{"name": "vill_eyes", "rough": 0.12, "diff": "villager_eyes_diff.jpg"},
             {"name": "vill_hair", "rough": 0.5, "diff": "villager_hair_diff.png", "nor": "villager_hair_nor.jpg", "cut": True, "two": True}]
    pack(OUT, items, mats)
    for n, prs in items:
        print(n, " · ".join(f"{m} {len(x['t'])}" for m, x in prs))
    if "--no-strip" not in sys.argv:
        for b in F.BODIES:
            print(strip(b, heads))


if __name__ == "__main__":
    main()
