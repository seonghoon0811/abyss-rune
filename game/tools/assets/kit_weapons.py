"""파수꾼 새 무기(12-24) — 검과 방패 · 양손도끼 · 쌍도끼 모델.

  /tmp/bpyenv/bin/python game/tools/assets/kit_weapons.py [--only=sns_shield,…]     (numpy · scipy · pillow)
  → assets/weapons/sns_sword.glb · sns_shield.glb · ga_axe.glb · da_axe.glb + textures/<이름>_{diff,arm,nor,glow}.jpg

짓는 법: 앞뒤가 있는 판(방패·날·도끼머리)을 「높이 그림」으로 깎는다. 겉 윤곽과 돌판 조각·새긴 홈을 다각형·곡선으로 그려
거리장(SDF)을 만들고, 거리장에서 두께·모따기·틈·홈 깊이를 정한다. 큰 높이는 정점에, 잔 높이는 법선 그림에, 닳은 모서리와 때는
색 그림에 넣는다. 그래서 틈이 진짜로 파이고 모서리가 닳아 보인다(찰흙처럼 매끈한 덩어리 X).
룬 = 갈라진 돌판의 깊은 틈 바닥에서만 타는 불씨. 겉에 빛나는 선을 긋지 않는다. 붉은빛은 적 공격 색이라 안 쓴다.
좌표: 쥐는 자리 = 원점, 자루·날 = +Y, 도끼날 = +X, 앞면 = +Z.
"""
from __future__ import annotations

import io
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ni
from scipy.spatial import Delaunay

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons")

# 재질: 색(sRGB 0~1) · 쇠다움 · 거칠기
ALLOY = ((0.27, 0.265, 0.27), 0.85, 0.46)     # 검게 삭은 고대 합금
STONE = ((0.235, 0.215, 0.20), 0.0, 0.82)     # 룬이 든 검은 돌
EDGE = ((0.78, 0.76, 0.72), 0.95, 0.26)       # 갈아 낸 날
HAFT = ((0.335, 0.30, 0.26), 0.72, 0.40)     # 손때로 밝아진 자루 쇠 띠
BRONZE = ((0.50, 0.37, 0.235), 0.9, 0.42)     # 오래된 청동 테


def smooth(pts, n=12, closed=True):
    """꺾인 점을 이은 부드러운 곡선(캣멀롬). 점의 셋째 값이 1이면 뾰족하게 둔다."""
    P = [np.asarray(p[:2], float) for p in pts]
    sharp = [len(p) > 2 and p[2] for p in pts]
    m = len(P)
    out = []
    for i in range(m if closed else m - 1):
        p1, p2 = P[i], P[(i + 1) % m]
        p0 = P[(i - 1) % m] if closed or i > 0 else p1
        p3 = P[(i + 2) % m] if closed or i + 2 < m else p2
        t1 = np.zeros(2) if sharp[i] else (p2 - p0) * 0.5
        t2 = np.zeros(2) if sharp[(i + 1) % m] else (p3 - p1) * 0.5
        for k in range(n):
            u = k / n
            out.append((2 * u**3 - 3 * u**2 + 1) * p1 + (u**3 - 2 * u**2 + u) * t1 + (-2 * u**3 + 3 * u**2) * p2 + (u**3 - u**2) * t2)
    if not closed:
        out.append(P[-1])
    return np.array(out)


def mirror(half):
    """오른 반쪽(위 → 아래, x ≥ 0) 점들을 좌우 대칭 윤곽으로."""
    back = [(-p[0],) + tuple(p[1:]) for p in reversed(half) if abs(p[0]) > 1e-6]
    return list(half) + back


def arc(cx, cy, r, a0, a1, n=24):
    a = np.radians(np.linspace(a0, a1, n))
    return np.c_[cx + r * np.cos(a), cy + r * np.sin(a)]


def contour(img, f, level, gap=0.014):
    """그림에서 값이 level인 자리를 gap 간격으로 고른 점들(정점을 세울 자리)."""
    m = img > level
    e = m ^ ni.binary_erosion(m)
    q = np.argwhere(e)
    order = np.argsort(np.arctan2(q[:, 0] - q[:, 0].mean(), q[:, 1] - q[:, 1].mean()))
    out, last = [], None
    for y, x in q[order]:
        p = np.array((f.x0 + (x + 0.5) / f.ppm, f.y1 - (y + 0.5) / f.ppm))
        if last is None or np.linalg.norm(p - last) > gap:
            out.append(p)
            last = p
    return np.array(out)


def noise(shape, cell, seed, octaves=3):
    rng = np.random.default_rng(seed)
    out = np.zeros(shape)
    amp = 1.0
    for _ in range(octaves):
        g = rng.random((int(shape[0] / cell) + 4, int(shape[1] / cell) + 4))
        z = ni.zoom(g, cell, order=3)[: shape[0], : shape[1]]
        out += amp * (z - 0.5) * 2
        amp *= 0.5
        cell = max(cell / 2, 2)
    return out / 1.75


class Field:
    """판 한 면의 그림판. ppm = 1m에 몇 화소."""

    def __init__(self, x0, x1, y0, y1, ppm):
        self.x0, self.y1, self.ppm = x0, y1, ppm
        self.w, self.h = int(round((x1 - x0) * ppm)), int(round((y1 - y0) * ppm))
        self.X, self.Y = np.meshgrid(x0 + (np.arange(self.w) + 0.5) / ppm, y1 - (np.arange(self.h) + 0.5) / ppm)

    def px(self, pts):
        p = np.asarray(pts, float)
        return np.c_[(p[:, 0] - self.x0) * self.ppm, (self.y1 - p[:, 1]) * self.ppm]

    def mask(self, pts):
        s = 3
        im = Image.new("L", (self.w * s, self.h * s))
        ImageDraw.Draw(im).polygon([tuple(q * s) for q in self.px(pts)], fill=255)
        return np.asarray(im.resize((self.w, self.h), Image.BOX), float) / 255

    def sdf(self, pts):
        """윤곽까지 거리(m), 안쪽이 +."""
        m = self.mask(pts) > 0.5
        return (ni.distance_transform_edt(m) - ni.distance_transform_edt(~m)) / self.ppm

    def line(self, pts, closed=False):
        """곡선까지 거리(m)."""
        im = Image.new("L", (self.w, self.h))
        q = [tuple(p) for p in self.px(pts)]
        ImageDraw.Draw(im).line(q + ([q[0]] if closed else []), fill=255)
        return ni.distance_transform_edt(np.asarray(im) == 0) / self.ppm

    def at(self, img, x, y):
        q = self.px(np.c_[x, y]) - 0.5
        return ni.map_coordinates(img, [q[:, 1], q[:, 0]], order=1, mode="nearest")


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Face:
    """한 면: 높이 z(m, 바깥 +) · 재질 무게 · 불씨."""

    def __init__(self, f: Field, base):
        self.f = f
        self.z = np.zeros_like(f.X) + base
        self.col = np.zeros(f.X.shape + (3,)) + ALLOY[0]
        self.met = np.zeros_like(f.X) + ALLOY[1]
        self.rgh = np.zeros_like(f.X) + ALLOY[2]
        self.ember = np.zeros_like(f.X)

    def paint(self, w, mat):
        w = np.clip(w, 0, 1)
        self.col = self.col * (1 - w[..., None]) + np.array(mat[0]) * w[..., None]
        self.met = self.met * (1 - w) + mat[1] * w
        self.rgh = self.rgh * (1 - w) + mat[2] * w

    def groove(self, d, width, depth, soft=0.35):
        """거리 d의 곡선을 따라 폭 width·깊이 depth로 팜(끝이 둥근 끌 자국). 판 깊이 비율을 돌려줌."""
        k = 1 - step(d, width * 0.5 * (1 - soft), width * 0.5)
        self.z -= depth * k
        return k


def bake(face: Face, seed, wear=1.0, mm=0.0006, fine=1.0):
    """면 → 색·거칠기·법선·불씨 그림(0~255). 잔 흠·닳은 모서리·홈의 때를 넣는다."""
    f = face.f
    px = 1.0 / f.ppm
    stone = 1 - np.clip(face.met * 1.4, 0, 1)
    n1 = noise(f.X.shape, max(4, 0.012 * f.ppm), seed)
    n2 = noise(f.X.shape, max(8, 0.05 * f.ppm), seed + 1)
    # 두드린 쇠 자국·돌의 거친 결
    z = face.z + fine * (n1 * mm * (0.6 + 2.2 * stone) + n2 * mm * 1.6)
    gy, gx = np.gradient(z, px)
    nx, ny = -gx, gy                       # 그림 아래쪽 = -Y
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nor = np.stack([nx / ln, ny / ln, 1 / ln], -1)
    # 볼록 = 닳아 밝게, 오목 = 때(가림)
    s1, s2 = 0.0035 * f.ppm, 0.014 * f.ppm
    d1 = (z - ni.gaussian_filter(z, s1)) / 0.0016
    d2 = (z - ni.gaussian_filter(z, s2)) / 0.006
    ao = np.clip(1 + 0.62 * np.clip(d2, -1.3, 0) + 0.25 * np.clip(d1, -1, 0), 0.22, 1)
    edge = np.clip(d1 * 1.1 - 0.18 + 0.55 * n1, 0, 1) * wear
    col = face.col * (0.92 + 0.16 * n2[..., None] + 0.10 * n1[..., None])
    metal_w = np.clip(face.met * 1.2, 0, 1)
    bright = np.where(metal_w[..., None] > 0.5, np.array([0.66, 0.62, 0.56]), np.array([0.44, 0.41, 0.385]))
    col = col * (1 - 0.75 * edge[..., None]) + bright * 0.75 * edge[..., None]
    col = col * (0.40 + 0.60 * ao[..., None])
    rgh = np.clip(face.rgh + 0.10 * n2 - 0.16 * edge * metal_w + 0.22 * (1 - ao), 0.12, 1)
    met = face.met * np.clip(ao * 1.2, 0.4, 1)
    e = np.clip(face.ember, 0, 1)
    hot = np.stack([np.clip(e * 1.5, 0, 1), np.clip(e ** 1.25 * 0.74, 0, 1), np.clip(e ** 2.6 * 0.36, 0, 1)], -1)
    return (np.clip(col, 0, 1) * 255, np.stack([ao, rgh, met], -1) * 255, (nor * 0.5 + 0.5) * 255, hot * 255)


class Model:
    def __init__(self, name):
        self.name = name
        self.p, self.n, self.uv, self.i = [], [], [], []
        self.count = 0
        self.plain: dict[str, dict] = {}

    def add(self, p, n, uv, tri):
        self.p.append(p), self.n.append(n), self.uv.append(uv), self.i.append(np.asarray(tri) + self.count)
        self.count += len(p)

    # ---- 판
    def plate(self, sil, front: Face, back: Face, rects, extra=(), grid=0.03, edge=0.012, side_uv=None, offset=(0, 0, 0), split=None):
        """sil = 윤곽 점, front/back = 앞뒤 면(높이는 가운데 면에서 바깥으로), rects = [(u0,v0,u1,v1)] 그림 속 자리,
        extra = 정점을 세울 특징 곡선들(틈의 가장자리 따위)."""
        f = front.f
        off = np.asarray(offset, float)
        seg = np.linalg.norm(np.roll(sil, -1, 0) - sil, axis=1)
        # 윤곽을 edge 간격으로(뾰족한 점은 남김)
        B = []
        for k in range(len(sil)):
            m = max(1, int(round(seg[k] / edge)))
            for q in range(m):
                B.append(sil[k] + (sil[(k + 1) % len(sil)] - sil[k]) * q / m)
        B = np.array(B)
        keep = [0]
        for k in range(1, len(B)):
            if np.linalg.norm(B[k] - B[keep[-1]]) > edge * 0.55:
                keep.append(k)
        B = B[keep]
        sd = f.sdf(sil)
        pts = [B]
        for e in extra:
            e = np.asarray(e, float)
            e = e[f.at(sd, e[:, 0], e[:, 1]) > edge * 0.5]
            pts.append(e)
        xs = np.arange(f.x0, f.x0 + f.w / f.ppm, grid)
        ys = np.arange(f.y1 - f.h / f.ppm, f.y1, grid * 0.87)
        gx, gy = np.meshgrid(xs, ys)
        gx[1::2] += grid / 2
        g = np.c_[gx.ravel(), gy.ravel()]
        pts.append(g[f.at(sd, g[:, 0], g[:, 1]) > grid * 0.45])
        Q = pts[0]
        for e in pts[1:]:                       # 너무 붙은 점은 버림
            if len(e) == 0:
                continue
            acc = list(Q)
            for q in e:
                a = np.array(acc)
                if np.min(np.sum((a - q) ** 2, 1)) > (edge * 0.6) ** 2:
                    acc.append(q)
            Q = np.array(acc)
        T = Delaunay(Q).simplices
        c = Q[T].mean(1)
        T = T[f.at(sd, c[:, 0], c[:, 1]) > 0]
        a, b, d = Q[T[:, 0]], Q[T[:, 1]], Q[T[:, 2]]
        cr = (b[:, 0] - a[:, 0]) * (d[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (d[:, 0] - a[:, 0])
        T = T[np.abs(cr) > 1e-9]
        T[cr[np.abs(cr) > 1e-9] < 0] = T[cr[np.abs(cr) > 1e-9] < 0][:, ::-1]
        for sgn, face, r in ((1, front, rects[0]), (-1, back, rects[1])):
            zs = ni.gaussian_filter(face.z, 0.0025 * f.ppm)
            z = f.at(zs, Q[:, 0], Q[:, 1]) * sgn
            P = np.c_[Q, z] + off
            u = (Q[:, 0] - f.x0) / (f.w / f.ppm)
            v = (f.y1 - Q[:, 1]) / (f.h / f.ppm)
            if sgn < 0:
                u = 1 - u
            uv = np.c_[r[0] + (r[2] - r[0]) * u, r[1] + (r[3] - r[1]) * v]
            tri = T if sgn > 0 else T[:, ::-1]
            # 정점 법선 = 면 전체 큰 곡면(잔 높이는 법선 그림이 맡으므로 부드럽게)
            self.add(P, _normals(P, tri), uv, tri)
        # 옆 벽
        m = len(B)
        zs1 = f.at(ni.gaussian_filter(front.z, 0.0025 * f.ppm), B[:, 0], B[:, 1])
        zs2 = -f.at(ni.gaussian_filter(back.z, 0.0025 * f.ppm), B[:, 0], B[:, 1])
        tan = np.roll(B, -1, 0) - np.roll(B, 1, 0)
        area = np.sum(B[:, 0] * np.roll(B[:, 1], -1) - np.roll(B[:, 0], -1) * B[:, 1])
        nn = np.c_[tan[:, 1], -tan[:, 0]] * (1 if area > 0 else -1)
        nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
        N3 = np.c_[nn, np.zeros(m)]
        inn = B - nn * 0.006
        r = rects[0]
        u = r[0] + (r[2] - r[0]) * (inn[:, 0] - f.x0) / (f.w / f.ppm)
        v = r[1] + (r[3] - r[1]) * (f.y1 - inn[:, 1]) / (f.h / f.ppm)
        uv = np.c_[u, v]
        P = np.r_[np.c_[B, zs1], np.c_[B, zs2]] + off
        tri = []
        for k in range(m):
            q = (k + 1) % m
            t = [(k, k + m, q), (q, k + m, q + m)]
            tri += t if area > 0 else [x[::-1] for x in t]
        self.add(P, np.r_[N3, N3], np.r_[uv, uv], tri)

    # ---- 돌려 깎은 자루: prof = [(축 위치, 반지름x, 반지름z)], 그림 자리 rect
    def lathe(self, prof, rect, n=12, axis="y", center=(0, 0, 0), path=None, squash=1.0, repeat=1.0):
        prof = np.asarray(prof, float)
        L0, L1 = prof[0, 0], prof[-1, 0]
        rings = []
        for k in range(len(prof)):
            a = np.linspace(0, 2 * np.pi, n + 1)
            rx, rz = prof[k, 1], prof[k, 2] if prof.shape[1] > 2 else prof[k, 1]
            c = path(prof[k, 0]) if path else np.zeros(2)
            rings.append(np.c_[c[0] + rx * np.cos(a), np.full(n + 1, prof[k, 0]), c[1] + rz * np.sin(a)])
        P = np.concatenate(rings)
        u = np.tile(np.linspace(0, 1, n + 1), len(prof))
        v = np.repeat((L1 - prof[:, 0]) / (L1 - L0), n + 1)
        uv = np.c_[rect[0] + (rect[2] - rect[0]) * u, rect[1] + (rect[3] - rect[1]) * v]
        tri = []
        w = n + 1
        for k in range(len(prof) - 1):
            for i in range(n):
                a, b, c, d = k * w + i, k * w + i + 1, (k + 1) * w + i, (k + 1) * w + i + 1
                tri += [(a, c, b), (b, c, d)]
        N = _normals(P, np.array(tri))
        for k in range(len(prof)):               # 이음매 법선 맞춤
            s = N[k * w] + N[k * w + n]
            N[k * w] = N[k * w + n] = s / (np.linalg.norm(s) + 1e-9)
        if axis == "z":
            P, N = P[:, [0, 2, 1]] * [1, -1, 1], N[:, [0, 2, 1]] * [1, -1, 1]
        self.add(P + np.asarray(center, float), N, uv, tri)

    def write(self, maps, emit_power=3.0, scale=1.0):
        os.makedirs(os.path.join(OUT, "textures"), exist_ok=True)
        out = glb.GlbOut()
        tex = {}
        for k, im in zip(("diff", "arm", "nor", "glow"), maps):
            rel = f"textures/{self.name}_{k}.jpg"
            Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(os.path.join(OUT, rel), quality=92)
            tex[k] = out.image(None, k, uri=rel)
        out.add("materials", {"name": "rune", "pbrMetallicRoughness": {
            "baseColorTexture": {"index": tex["diff"]}, "metallicRoughnessTexture": {"index": tex["arm"]}},
            "occlusionTexture": {"index": tex["arm"]}, "normalTexture": {"index": tex["nor"]},
            "emissiveTexture": {"index": tex["glow"]}, "emissiveFactor": [1, 1, 1],
            "extensions": {"KHR_materials_emissive_strength": {"emissiveStrength": emit_power}}})
        out.j["extensionsUsed"] = ["KHR_materials_emissive_strength"]
        P, N, UV, I = (np.concatenate(a) for a in (self.p, self.n, self.uv, self.i))
        P = P * scale
        prim = {"attributes": {"POSITION": out.accessor(P.astype(np.float32), glb.ARRAY_BUFFER, minmax=True),
                               "NORMAL": out.accessor(N.astype(np.float32), glb.ARRAY_BUFFER),
                               "TEXCOORD_0": out.accessor(UV.astype(np.float32), glb.ARRAY_BUFFER)},
                "indices": out.accessor(I.astype(np.uint16).ravel(), glb.ELEMENT_ARRAY_BUFFER), "material": 0, "mode": 4}
        out.add("meshes", {"name": "mesh", "primitives": [prim]})
        out.add("nodes", {"name": "model", "mesh": 0})
        out.j["scenes"], out.j["scene"] = [{"nodes": [0]}], 0
        out.write(os.path.join(OUT, self.name + ".glb"))
        lo, hi = P.min(0), P.max(0)
        print(f"{self.name}: 삼각형 {len(I)} · x {lo[0]:.2f}~{hi[0]:.2f} y {lo[1]:.2f}~{hi[1]:.2f} z {lo[2]:.2f}~{hi[2]:.2f}")


def _normals(P, T):
    T = np.asarray(T)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    N = np.zeros_like(P)
    for k in range(3):
        np.add.at(N, T[:, k], fn)
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


class Atlas:
    """그림 네 장에 면들을 놓는다(화소 그대로)."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.maps = [np.zeros((h, w, 3)), np.zeros((h, w, 3)) + [255, 128, 0], np.zeros((h, w, 3)) + [128, 128, 255], np.zeros((h, w, 3))]

    def put(self, imgs, x, y):
        h, w = imgs[0].shape[:2]
        assert x + w <= self.w and y + h <= self.h, (x, y, w, h, self.w, self.h)
        for m, im in zip(self.maps, imgs):
            m[y:y + h, x:x + w] = im
        return (x / self.w, y / self.h, (x + w) / self.w, (y + h) / self.h)


def flip(imgs):
    """뒷면: 좌우를 뒤집고 법선 X도."""
    out = [im[:, ::-1].copy() for im in imgs]
    out[2][..., 0] = 255 - out[2][..., 0]
    return out


def shaft_tex(length, girth, ppm, seed, kind="wrap", bands=()):
    """자루 그림(펼친 원통): wrap = 어긋나게 감은 가죽 끈, metal = 두드린 쇠. bands = [(위에서 m, 폭 m)] 청동 띠."""
    f = Field(0, girth, 0, length, ppm)
    fc = Face(f, 0.0)
    if kind == "wrap":
        k = 0.021                                     # 끈 폭
        s = (f.Y + f.X * (k / girth)) / k             # 한 바퀴에 한 칸 올라감 — 이음매가 맞음
        t = s - np.floor(s)
        fc.z += 0.0022 * np.sin(np.pi * np.clip(t, 0, 1)) ** 0.5
        fc.paint(np.ones_like(f.X), ((0.215, 0.155, 0.115), 0.0, 0.78))
    elif kind == "haft":
        # 도끼 자루: 닳아 밝아진 쇠 띠를 비스듬히 감고, 띠 사이 골에 머리에서 흘러내린 불씨가 군데군데 남는다.
        # (검은 쇠 한 가지로 두면 게임 거리에서 자루가 어두운 땅에 묻혀 도끼 머리만 떠 보였다)
        k = girth * 1.0                              # 한 바퀴에 이만큼 올라감
        s = f.Y / k + f.X / girth * 2                 # 두 줄 나사
        d = np.abs(s - np.floor(s) - 0.5) * k * 0.8
        fc.paint(np.ones_like(f.X), HAFT)
        gv = 1 - step(d, 0.006, 0.0115)
        fc.paint(gv, STONE)
        fc.z += 0.0035 - 0.0075 * gv
        up = np.clip((f.Y / length - 0.42) / 0.5, 0, 1)
        fc.ember = (1 - step(d, 0.0015, 0.0075)) * np.clip(0.65 + 1.5 * noise(f.X.shape, 0.05 * ppm, seed + 5), 0, 1) * up * 0.9
    for at, w in bands:
        d = np.abs((length - f.Y) - at)
        b = 1 - step(d, w * 0.5 - 0.002, w * 0.5)
        fc.paint(b, BRONZE)
        fc.ember *= 1 - b
        fc.z = fc.z * (1 - b) + 0.004 * b
        fc.groove(np.abs(d - w * 0.26), 0.003, 0.0014)
    return bake(fc, seed, fine=0.8)


def cracked(face, polys, ids_mask, gap, depth, seed, dome=0.006, tilt=0.004, ember=0.0):
    """돌판 조각들: polys마다 안쪽만 솟고 조각마다 높이·기울기가 조금 다르다. 조각 사이 틈 = 깊은 골(바닥에 불씨)."""
    f = face.f
    rng = np.random.default_rng(seed)
    wob = noise(f.X.shape, max(4, 0.02 * f.ppm), seed + 9) * 0.0022
    best = np.full(f.X.shape, -1.0)
    for pl in polys:
        d = f.sdf(np.asarray(pl)) + wob
        best = np.maximum(best, d)
        inside = step(d, gap * 0.5, gap * 0.5 + 0.007)
        c = np.asarray(pl).mean(0)
        tx, ty, h = rng.normal(0, tilt, 2).tolist() + [rng.uniform(-0.002, 0.004)]
        lift = h + tx * (f.X - c[0]) / 0.1 + ty * (f.Y - c[1]) / 0.1 + dome * (1 - np.exp(-np.clip(d, 0, 1) / 0.03))
        face.z += inside * lift * ids_mask
    cut = (1 - step(best, gap * 0.25, gap * 0.5 + 0.003)) * ids_mask
    face.z -= depth * cut
    if ember > 0:
        heat = 0.5 + 0.9 * noise(f.X.shape, max(8, 0.07 * f.ppm), seed + 4)
        bottom = (1 - step(best, -0.001, gap * 0.36)) * ids_mask
        face.ember = np.maximum(face.ember, bottom * np.clip(heat, 0, 1) * ember)
    return best, cut


# ================================================================== 방패
SH_X, SH_T, SH_B = 0.345, 0.52, -0.60
SHIELD = [(0.0, 0.455, 1), (0.075, 0.495), (0.17, 0.52, 1), (0.215, 0.462, 1), (0.315, 0.43, 1), (0.345, 0.30, 1), (0.318, 0.235, 1),
          (0.335, 0.08), (0.315, -0.10), (0.262, -0.29, 1), (0.226, -0.30, 1), (0.13, -0.47), (0.0, -0.60, 1)]
SLOT = [(0.0, 0.27, 1), (0.030, 0.215), (0.034, 0.05), (0.026, -0.12), (0.0, -0.20, 1)]     # 칼을 찔러 넣는 가운데 룬 틈


def shield():
    f = Field(-0.36, 0.36, -0.62, 0.54, 900)
    sil = smooth(mirror(SHIELD), 8)
    sd = f.sdf(sil)
    slot = smooth(mirror(SLOT), 10)
    ss = f.sdf(slot)                               # 틈 안쪽 +
    out = -ss                                      # 틈에서 밖으로 거리
    bulge = 0.085 * (1 - (f.X / 0.36) ** 2) + 0.030 * (1 - ((f.Y + 0.02) / 0.6) ** 2)   # 앞으로 휜 정도
    fr = Face(f, 0.0)
    rim = 0.044
    body = step(sd, rim, rim + 0.004)              # 테 안쪽
    eye = 0.052                                    # 틈을 두른 눈 모양 테 폭
    stone_zone = body * step(out, eye, eye + 0.004)
    # 돌판 여덟: 틈에서 바깥으로 뻗는 갈라진 금으로 나눔(좌우가 조금 다름)
    cuts_r = [[(0.0, 0.27), (0.06, 0.36), (0.09, 0.56)], [(0.03, 0.17), (0.15, 0.225), (0.24, 0.20), (0.40, 0.255)],
              [(0.03, 0.0), (0.13, -0.035), (0.21, 0.005), (0.40, -0.02)], [(0.02, -0.14), (0.10, -0.225), (0.17, -0.235), (0.34, -0.33)]]
    cuts_l = [[(0.0, 0.27), (-0.045, 0.37), (-0.10, 0.56)], [(-0.03, 0.12), (-0.12, 0.15), (-0.20, 0.215), (-0.40, 0.225)],
              [(-0.03, -0.03), (-0.14, -0.01), (-0.22, -0.055), (-0.40, -0.04)], [(-0.02, -0.15), (-0.09, -0.25), (-0.18, -0.25), (-0.34, -0.36)]]
    cuts = [smooth(c, 10, closed=False) for c in cuts_r + cuts_l] + [np.array([(0.0, -0.19), (0.006, -0.36), (-0.004, -0.62)])]
    wob = noise(f.X.shape, 0.022 * f.ppm, 5) * 0.004
    dc = np.min([f.line(c) for c in cuts], 0) + wob
    # 조각마다 다른 높이
    lab, nlab = ni.label((stone_zone > 0.5) & (dc > 0.006))
    rng = np.random.default_rng(12)
    lift = np.zeros(nlab + 1)
    lift[1:] = rng.uniform(-0.003, 0.006, nlab)
    L = ni.gaussian_filter(ni.grey_dilation(lift[lab], 13), 3)
    dome = 0.012 * (1 - np.exp(-np.clip(np.minimum(dc, np.minimum(sd - rim, out - eye)), 0, 1) / 0.028))
    # 높이: 테 26mm(가운데 면에서), 돌판 14mm + 볼록, 눈 테 30mm
    fr.z = 0.012 + 0.014 * step(sd, 0.0, 0.010) * (1 - body)
    fr.z += body * 0.002
    fr.z += stone_zone * (0.008 + dome + L)
    eyew = body * (1 - step(out, eye - 0.004, eye))
    fr.z = fr.z * (1 - eyew) + eyew * (0.040 + 0.010 * np.cos(np.clip((out - eye * 0.5) / (eye * 0.5), -1, 1) * np.pi / 2))
    fr.paint(stone_zone, STONE)
    fr.paint((1 - body) * 0.0 + eyew * 0.55, BRONZE)
    # 금: 바깥으로 갈수록 가늘고, 틈 가까이에서만 바닥에 불씨
    gw = 0.010 + 0.010 * np.exp(-np.clip(out, 0, 1) / 0.10)
    crack = (1 - step(dc, gw * 0.35, gw * 0.75)) * body * step(out, eye * 0.6, eye)
    fr.z -= 0.022 * crack
    heat = np.clip(0.55 + 1.1 * noise(f.X.shape, 0.06 * f.ppm, 8), 0, 1)
    fr.ember = (1 - step(dc, 0.0, gw * 0.42)) * body * step(out, eye, eye + 0.01) * heat * np.exp(-np.clip(out - eye, 0, 1) / 0.075) * 0.85
    # 새긴 호: 틈을 가운데 둔 겹 호(조각을 가로질러 끊김) — 빛나지 않는 깊은 홈
    for k, (r, w, dep) in enumerate([(0.098, 0.008, 0.005), (0.128, 0.004, 0.003), (0.196, 0.010, 0.006), (0.222, 0.004, 0.003)]):
        ang = np.degrees(np.arctan2(f.Y - 0.03, f.X))
        gate = step(np.sin(np.radians(ang * (2 + k % 2) + 35 * k)) + 0.35, 0.0, 0.12)
        g = (1 - step(np.abs(out - r), w * 0.3, w * 0.5)) * stone_zone * gate
        fr.z -= dep * g
    # 조각마다 겹 호를 가로지르는 짧은 끌 자국(호를 잠그는 마디) — 글자가 아니라 눈금
    for (r0, r1, y) in [(0.086, 0.112, 0.31), (0.182, 0.212, 0.29), (0.182, 0.212, 0.12), (0.086, 0.112, -0.10), (0.182, 0.212, -0.13), (0.182, 0.212, -0.17)]:
        for s in (1, -1):
            g = (1 - step(np.abs(f.Y - y * (1.0 if s > 0 else 0.93)), 0.003, 0.005)) * (1 - step(np.abs(out - (r0 + r1) / 2), (r1 - r0) / 2 - 0.002, (r1 - r0) / 2)) * (f.X * s > 0)
            fr.z -= 0.005 * g * stone_zone
    # 테: 두 겹 턱, 이어 붙인 합금 마디(마디 사이는 깊은 틈)
    rimw = 1 - body
    fr.z -= 0.005 * rimw * (1 - step(np.abs(sd - 0.030), 0.002, 0.004))
    for (x, y, a) in [(0.17, 0.50, 70), (0.335, 0.27, 0), (0.33, 0.0, 0), (0.26, -0.29, -30), (0.085, -0.52, -50)]:
        for s in (1, -1):
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            q = [(s * (x - 0.07 * ca), y - 0.07 * sa), (s * (x + 0.07 * ca), y + 0.07 * sa)]
            k = 1 - step(f.line(q), 0.0035, 0.0055)
            fr.z -= 0.012 * k * rimw
            k2 = (1 - step(np.abs(f.line(q) - 0.020), 0.010, 0.012)) * rimw * step(sd, 0.004, 0.007)
            fr.z += 0.005 * k2
            fr.paint(k2 * 0.8, BRONZE)
    # 이 빠진 자국
    for (x, y, r) in [(0.33, -0.02, 0.018), (-0.31, 0.40, 0.022), (-0.26, -0.25, 0.018), (0.07, -0.53, 0.02), (0.19, 0.49, 0.014)]:
        d = np.hypot(f.X - x, f.Y - y) + noise(f.X.shape, 0.01 * f.ppm, 77) * 0.006
        fr.z -= 0.010 * (1 - step(d, r * 0.4, r))
    # 가운데 틈: 깊이 파이고 안에서 돌심이 탐
    well = step(ss, -0.004, 0.006)
    fr.z = fr.z * (1 - well) + well * (-0.020 + 0.016 * np.clip(noise(f.X.shape, 0.03 * f.ppm, 31), 0, 1) ** 1.0)
    fr.paint(well, STONE)
    core = noise(f.X.shape, 0.026 * f.ppm, 33)
    vein = np.clip(1 - np.abs(core) / 0.30, 0, 1)
    fr.ember = np.maximum(fr.ember, step(ss, 0.0, 0.016) * np.clip(0.42 + 0.62 * vein, 0, 1))
    front_z = fr.z.copy()
    imgs = bake(fr, 21)
    fr.z = front_z + bulge
    # 뒷면: 오목한 쇠판, 가로 받침 둘과 가죽 덧댐, 틈은 그대로 뚫려 보임
    bk = Face(f, 0.010)
    for (y, w) in [(0.24, 0.05), (-0.22, 0.05)]:
        k = (1 - step(np.abs(f.Y - y), w * 0.5 - 0.004, w * 0.5)) * step(sd, 0.02, 0.026) * step(out, 0.006, 0.012)
        bk.z += 0.009 * k
        bk.paint(k, BRONZE)
    pad = f.sdf(smooth(mirror([(0.0, 0.17), (0.11, 0.15), (0.13, 0.0), (0.10, -0.15), (0.0, -0.17)]), 8))
    k = step(pad, 0.0, 0.01) * step(out, 0.012, 0.018)
    bk.z += 0.007 * k
    bk.paint(k, ((0.225, 0.16, 0.115), 0.0, 0.85))
    bk.z -= 0.004 * (1 - step(np.abs(sd - 0.03), 0.002, 0.005))
    bk.z = bk.z * (1 - well) + well * -0.004
    bk.ember = step(ss, 0.0, 0.016) * np.clip(0.30 + 0.5 * vein, 0, 1)
    b_z = bk.z.copy()
    bimgs = bake(bk, 22, wear=0.7)
    bk.z = b_z - bulge + 0.0
    m = Model("sns_shield")
    at = Atlas(2 * f.w, f.h)
    r0 = at.put(imgs, 0, 0)
    r1 = at.put(flip(bimgs), f.w, 0)
    ex = [smooth(mirror(SLOT), 6)]
    ring = [smooth([(p[0] * s, 0.035 + (p[1] - 0.035) * s2) for p in mirror(SLOT)], 6) for s, s2 in ((1.0, 1.0),)] + [contour(out, f, v) for v in (0.010, 0.024, 0.040, 0.050, 0.058)]
    side = [np.c_[c[:, 0] + dx, c[:, 1] + dy] for c in cuts for dx, dy in ((0.0, 0.0), (0.004, 0.014), (-0.004, -0.014))]
    inner = [sil * 0.90, sil * 0.865]
    m.plate(sil, fr, bk, (r0, r1), extra=ex + ring + side + inner, grid=0.036, edge=0.013)
    # 팔 끈 둘과 손잡이(뒤쪽) — 아래팔이 지나는 고리
    return m, at, f


def strap(m, rect, pts, r):
    """굵은 가죽 고리(손잡이·팔 끈): 점들을 잇는 관."""
    pts = smooth([tuple(p[:2]) for p in pts], 4, closed=False) if len(pts[0]) == 2 else np.asarray(pts, float)
    n = 8
    rings = []
    side = None
    for k in range(len(pts)):
        d = pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]
        d = d / np.linalg.norm(d)
        s = np.cross(d, (0, 1, 0.01)) if side is None else side - d * side.dot(d)
        side = s / np.linalg.norm(s)
        t = np.cross(d, side)
        a = np.linspace(0, 2 * np.pi, n + 1)
        rings.append(pts[k] + np.outer(np.cos(a), side) * r[0] + np.outer(np.sin(a), t) * r[1])
    P = np.concatenate(rings)
    tri = []
    w = n + 1
    for k in range(len(pts) - 1):
        for i in range(n):
            a, b, c, d = k * w + i, k * w + i + 1, (k + 1) * w + i, (k + 1) * w + i + 1
            tri += [(a, b, c), (b, d, c)]
    N = _normals(P, tri)
    c = np.repeat(np.array([q.mean(0) for q in rings]), w, 0)
    if np.mean(np.einsum("ij,ij->i", N, P - c)) < 0:
        tri = [t[::-1] for t in tri]
        N = -N
    u = np.tile(np.linspace(0, 1, w), len(pts))
    v = np.repeat(np.linspace(0, 1, len(pts)), w)
    m.add(P, N, np.c_[rect[0] + (rect[2] - rect[0]) * u, rect[1] + (rect[3] - rect[1]) * v], tri)


def build_shield():
    m, at, f = shield()
    g = shaft_tex(0.26, 0.10, 900, 51)
    # 끈 그림은 앞면 그림의 빈 귀퉁이(윤곽 밖 아래 오른쪽)에
    x = int(0.60 * f.ppm)
    r = at.put(g, 0, f.h - g[0].shape[0]) if False else at.put([im[: 230] for im in g], x + 14, f.h - 236)
    # 손잡이(주먹이 쥐는 봉, 세로)와 아래팔 끈 — 판 뒤로 나옴
    zb = 0.055                                  # 오목한 뒷면 자리(가운데)
    strap(m, r, np.array([(-0.075, 0.085, zb), (-0.075, 0.075, zb - 0.055), (-0.075, 0.0, zb - 0.068), (-0.075, -0.075, zb - 0.055),
                          (-0.075, -0.085, zb)]), (0.013, 0.013))
    a = np.linspace(0, np.pi, 9)
    strap(m, r, np.array([(0.13, 0.075 * math.cos(t), zb - 0.115 * math.sin(t)) for t in a]), (0.020, 0.006))
    m.write(at.maps, scale=0.88)


# ================================================================== 한 손 검
def build_sword():
    f = Field(-0.075, 0.075, 0.075, 1.045, 1050)
    half = [(0.0, 1.035, 1), (0.042, 0.905, 1), (0.0435, 0.70), (0.036, 0.655, 1), (0.0345, 0.42), (0.040, 0.30, 1), (0.052, 0.262, 1), (0.046, 0.19, 1), (0.033, 0.165, 1), (0.033, 0.09, 1)]
    sil = smooth(mirror(half), 8)
    sd = f.sdf(sil)
    fr = Face(f, 0.0)
    wid = np.interp(f.Y, [0.09, 0.26, 0.45, 0.72, 0.905, 1.035], [0.034, 0.046, 0.034, 0.043, 0.042, 0.004])
    bev = 0.013
    fr.z = 0.0012 + 0.0075 * step(sd, 0, bev) + 0.0022 * np.clip(1 - np.abs(f.X) / np.maximum(wid, 0.01), 0, 1)
    fr.paint(1 - step(sd, bev * 0.72, bev * 0.9), EDGE)
    # 가운데 골: 아래쪽 절반은 갈라진 틈이고 그 안 돌심이 탐, 위쪽은 얕은 홈
    wob = noise(f.X.shape, 0.03 * f.ppm, 3) * 0.0016
    cx = np.abs(f.X + wob)
    low = 1 - step(f.Y, 0.60, 0.66)
    w = 0.0105 * low * step(f.Y, 0.20, 0.23) * (0.75 + 0.25 * np.cos((f.Y - 0.2) * 30)) + 1e-5
    well = 1 - step(cx, w * 0.75, w + 0.0012)
    well *= low * step(f.Y, 0.20, 0.215)
    fr.z -= 0.0075 * well
    fr.paint(well, STONE)
    vein = np.clip(1 - np.abs(noise(f.X.shape, 0.022 * f.ppm, 13)) / 0.4, 0, 1)
    fr.ember = step(well, 0.7, 1.0) * np.clip(0.30 + 0.75 * vein, 0, 1) * (1 - 0.55 * step(f.Y, 0.35, 0.62))
    up = (1 - step(cx, 0.004, 0.0065)) * step(f.Y, 0.655, 0.67) * (1 - step(f.Y, 0.87, 0.93))
    fr.z -= 0.0022 * up
    # 비스듬한 끌 홈(마디) — 빛나지 않음
    for y in (0.30, 0.40, 0.50):
        for s in (1, -1):
            fr.groove(f.line([(s * 0.013, y), (s * 0.024, y + 0.028)]), 0.0042, 0.0022)
    for (x, y, r) in [(0.034, 0.60, 0.008), (-0.034, 0.80, 0.010), (0.031, 0.37, 0.006), (-0.031, 0.50, 0.007)]:
        fr.z -= 0.003 * (1 - step(np.hypot(f.X - x, f.Y - y), r * 0.4, r))
    z0 = fr.z.copy()
    im = bake(fr, 61, mm=0.00022)
    fr.z = z0
    # 날밑
    g = Field(-0.13, 0.13, 0.03, 0.15, 1050)
    gh = [(0.0, 0.142, 1), (0.034, 0.128, 1), (0.052, 0.108, 1), (0.088, 0.112, 1), (0.100, 0.082, 1), (0.078, 0.060, 1), (0.046, 0.066, 1), (0.030, 0.050, 1), (0.0, 0.040, 1)]
    gs = smooth(mirror(gh), 7)
    gd = g.sdf(gs)
    gf = Face(g, 0.0)
    gf.z = 0.005 + 0.015 * step(gd, 0, 0.014)
    dd = np.hypot(g.X, (g.Y - 0.092) * 0.9)
    ringw = (1 - step(np.abs(dd - 0.024), 0.004, 0.006))
    gf.z += 0.005 * ringw
    gf.paint(ringw, BRONZE)
    cw = 1 - step(dd, 0.017, 0.020)
    n3 = noise(g.X.shape, 0.012 * g.ppm, 71)
    gf.z += cw * (0.004 * np.sqrt(np.clip(1 - (dd / 0.02) ** 2, 0, 1)) - 0.005 * np.clip(1 - np.abs(n3) / 0.18, 0, 1))
    gf.paint(cw, STONE)
    gf.ember = cw * np.clip(1 - np.abs(n3) / 0.22, 0, 1) * 0.95
    for s in (1, -1):
        gf.groove(g.line([(s * 0.046, 0.090), (s * 0.090, 0.092)]), 0.007, 0.005)
        gf.groove(g.line([(s * 0.064, 0.064), (s * 0.064, 0.112)]), 0.004, 0.004)
    gim = bake(gf, 62, mm=0.0003)
    h = shaft_tex(0.17, 0.11, 1050, 63, "wrap", bands=((0.155, 0.02),))
    pm = shaft_tex(0.06, 0.13, 1050, 64, "metal")
    m = Model("sns_sword")
    at = Atlas(512, 1024)
    r0 = at.put(im, 0, 2)
    r1 = at.put(flip(im), 160, 2)
    gw, gz = gim[0].shape[1], gim[0].shape[0]
    small = [np.asarray(Image.fromarray(np.clip(q, 0, 255).astype(np.uint8)).resize((190, int(gz * 190 / gw)), Image.LANCZOS), float) for q in gim]
    r2 = at.put(small, 320, 2)
    r3 = at.put(h, 320, 120)
    r4 = at.put(pm, 320, 320)
    m.plate(sil, fr, fr, (r0, r1), extra=[np.c_[np.zeros(30), np.linspace(0.1, 1.0, 30)], sil * [0.55, 0.985], np.c_[np.full(20, 0.009), np.linspace(0.21, 0.63, 20)],
                                         np.c_[np.full(20, -0.009), np.linspace(0.21, 0.63, 20)]], grid=0.03, edge=0.016)
    m.plate(gs, gf, gf, (r2, r2), extra=[gs * [0.8, 0.8] + [0, 0.018], arc(0, 0.092, 0.021, 0, 345, 12)], grid=0.02, edge=0.009)
    m.lathe([(-0.10, 0.016, 0.013), (-0.06, 0.0185, 0.0145), (-0.01, 0.0195, 0.015), (0.03, 0.0175, 0.014), (0.062, 0.019, 0.015)], r3, 12)
    m.lathe([(-0.158, 0.001, 0.001), (-0.150, 0.016, 0.010), (-0.128, 0.026, 0.016), (-0.120, 0.0205, 0.0145), (-0.112, 0.024, 0.018), (-0.098, 0.018, 0.015)], r4, 6)
    m.write(at.maps)


# ================================================================== 도끼머리(양손도끼 · 쌍도끼)
def axe_head(name, box, ppm, blade, socket, crack, core, cuts, arcs, notch, thick, seed, poll=None):
    """도끼머리 한 면(앞뒤 같음). blade = 날 판 윤곽, socket = 자루를 문 돌 뭉치 윤곽, crack = 둘 사이 깊은 틈(선),
    core = 돌심 자리(x, y, r), cuts = 날 판을 가르는 금, arcs = 새긴 호 [(반지름, 폭, 깊이)], thick = 자루 쪽 반두께."""
    f = Field(*box, ppm)
    bl, so = smooth(blade, 8), smooth(socket, 8)
    db, ds = f.sdf(bl), f.sdf(so)
    sd = np.maximum(db, ds)
    pl = None
    if poll is not None:
        pl = smooth(poll, 6)
        dp = f.sdf(pl)
        sd = np.maximum(sd, dp)
    fc = Face(f, 0.0)
    cx, cy, cr = core
    # 날: 자루에서 멀수록 얇고, 가장자리는 갈아 낸 넓은 모따기(두 단)
    x0, x1 = 0.0, max(p[0] for p in blade)
    k = np.clip((f.X - x0) / (x1 - x0), 0, 1)
    body = thick * (1 - 0.62 * k)
    bev = 0.030 + 0.028 * k
    edge_w = np.clip((f.X - x1 * 0.42) / (x1 * 0.2), 0, 1)
    zb = 0.0015 + body * (step(db, 0, 0.010) * (1 - edge_w) + edge_w * (0.55 * np.clip(db / bev, 0, 1) + 0.45 * step(db, bev * 0.92, bev * 1.12)))
    fc.z = np.where(db > 0, zb, 0.0015)
    fc.paint((1 - step(db, bev * 0.80, bev * 0.98)) * edge_w, EDGE)
    wob = noise(f.X.shape, 0.02 * ppm, seed) * 0.003
    # 날 판의 돌 상감: 날 안쪽 반은 쇠 테 속 갈라진 돌판
    inlay = step(db, bev * 1.35, bev * 1.35 + 0.004) * step(f.X, cx + cr * 1.25, cx + cr * 1.25 + 0.006)
    dc = np.min([f.line(smooth(c, 8, closed=False)) for c in cuts], 0) + wob
    dome = 0.006 * (1 - np.exp(-np.clip(dc, 0, 1) / 0.016))
    fc.z += inlay * (-0.004 + dome)
    fc.paint(inlay, STONE)
    gw = 0.0085
    cr_ = (1 - step(dc, gw * 0.35, gw * 0.8)) * inlay
    fc.z -= 0.012 * cr_
    dist = np.hypot(f.X - cx, f.Y - cy)
    heat = np.clip(0.55 + 1.0 * noise(f.X.shape, 0.05 * ppm, seed + 3), 0, 1)
    fc.ember = (1 - step(dc, 0, gw * 0.45)) * inlay * heat * np.exp(-np.clip(dist - cr, 0, 1) / (0.45 * x1)) * 0.95
    for r, w, dep in arcs:
        g = (1 - step(np.abs(dist - r), w * 0.3, w * 0.5)) * step(db, bev * 1.35, bev * 1.35 + 0.004) * step(np.sin(np.arctan2(f.Y - cy, f.X - cx) * 5 + r * 90) + 0.55, 0, 0.15)
        fc.z -= dep * g
    # 망치 쪽
    if pl is not None:
        w = step(dp, 0.0, 0.002) * (1 - step(db, 0, 0.003))
        fc.z = np.where(w > 0.5, thick * 1.05 * step(dp, 0, 0.012) + 0.0015, fc.z)
        for x in (min(p[0] for p in poll) + 0.022, min(p[0] for p in poll) + 0.036):
            fc.z -= 0.006 * (1 - step(np.abs(f.X - x), 0.002, 0.0045)) * w
    # 자루를 문 돌 뭉치: 두꺼운 청동 테 + 돌심
    s_ = step(ds, 0.0, 0.002)
    zz = thick * 1.25 * step(ds, 0, 0.014) + 0.0015
    fc.z = fc.z * (1 - s_) + s_ * np.maximum(zz, fc.z * 0.0)
    ring = s_ * (1 - step(ds, 0.015, 0.018))
    for tgt in (fc.col,):
        pass
    fc.paint(s_, ALLOY)
    fc.ember *= 1 - s_
    fc.paint(ring, BRONZE)
    fc.z -= 0.005 * s_ * (1 - step(np.abs(ds - 0.019), 0.0015, 0.0035))
    well = (1 - step(dist + wob * 1.3, cr * 0.86, cr))
    rim = (1 - step(np.abs(dist - cr * 1.10), cr * 0.07, cr * 0.13)) * s_
    fc.z += 0.005 * rim
    fc.paint(rim, BRONZE)
    n3 = noise(f.X.shape, max(5, cr * 0.75 * ppm), seed + 7)
    vein = np.clip(1 - np.abs(n3) / 0.26, 0, 1)
    fc.z = fc.z * (1 - well) + well * (thick * 1.25 - 0.012 + 0.012 * np.sqrt(np.clip(1 - (dist / cr) ** 2, 0, 1)) - 0.007 * vein)
    fc.paint(well, STONE)
    fc.ember = np.maximum(fc.ember, well * np.clip(0.10 + 0.70 * vein, 0, 1))
    # 틈: 돌 뭉치와 날 사이 깊은 골, 바닥이 탐
    ck = f.line(smooth(crack, 8, closed=False)) + wob
    c2 = (1 - step(ck, 0.004, 0.009)) * step(sd, 0.004, 0.010)
    fc.z -= 0.016 * c2
    fc.ember = np.maximum(fc.ember, (1 - step(ck, 0.0, 0.0055)) * step(sd, 0.010, 0.018) * np.clip(heat + 0.15, 0, 1))
    for (x, y, r) in notch:
        fc.z -= 0.006 * (1 - step(np.hypot(f.X - x, f.Y - y) + wob, r * 0.4, r))
    fc.z = np.maximum(fc.z, 0.0012)
    sil = outline(f, sd)
    ex = [contour(db, f, v, 0.016) for v in (0.012, 0.030, 0.052)] + [contour(ds, f, v, 0.014) for v in (0.0015, 0.014, 0.022)] + [arc(cx, cy, cr * q, 0, 340, 14) for q in (0.8, 1.1, 1.28)] + [np.array([(cx, cy)])]
    ex.append(smooth(crack, 8, closed=False))
    return f, fc, sil, ex


def outline(f, sd, tol=0.0022):
    """거리장의 0 윤곽선(가장 큰 덩어리)을 다각형으로."""
    m = sd > 0
    lab, n = ni.label(m)
    if n > 1:
        m = lab == (1 + int(np.argmax(ni.sum(m, lab, range(1, n + 1)))))
    m = ni.binary_fill_holes(m)
    H, W = m.shape
    start = tuple(np.argwhere(m)[0])
    d8 = [(0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1), (-1, 0), (-1, 1)]
    pts, cur, k = [start], start, 0
    while True:
        for i in range(8):
            q = (k + 6 + i) % 8
            y, x = cur[0] + d8[q][0], cur[1] + d8[q][1]
            if 0 <= y < H and 0 <= x < W and m[y, x]:
                cur, k = (y, x), q
                break
        if cur == start or len(pts) > 40000:
            break
        pts.append(cur)
    p = np.array(pts, float)
    p = np.c_[f.x0 + (p[:, 1] + 0.5) / f.ppm, f.y1 - (p[:, 0] + 0.5) / f.ppm]
    # 더글러스–패커
    keep = np.zeros(len(p), bool)
    far = int(np.argmax(np.linalg.norm(p - p[0], axis=1)))
    keep[[0, far]] = True
    st = [(0, far), (far, len(p))]
    P2 = np.r_[p, p[:1]]
    while st:
        a, b = st.pop()
        if b - a < 2:
            continue
        v = P2[b] - P2[a]
        L = np.linalg.norm(v) + 1e-12
        d = np.abs(v[0] * (P2[a + 1:b, 1] - P2[a, 1]) - v[1] * (P2[a + 1:b, 0] - P2[a, 0])) / L
        i = int(np.argmax(d))
        if d[i] > tol:
            keep[a + 1 + i] = True
            st += [(a, a + 1 + i), (a + 1 + i, b)]
    return p[keep]


def build_axe(name, box, ppm, spec, haft, grips, tex_w, butt, scale=1.0):
    f, fc, sil, ex = axe_head(name, box, ppm, **spec)
    z0 = fc.z.copy()
    im = bake(fc, spec["seed"] + 20, mm=0.0004)
    fc.z = z0
    m = Model(name)
    y0, y1, r, fat, swell = haft                      # 손 쪽 반지름 r → 높이 swell부터 머리 쪽 반지름 fat
    L = y1 - y0
    hp = 520
    girth = 0.13
    metal = shaft_tex(min(L, 1.9), girth, hp, spec["seed"] + 30, "haft", bands=[(b, 0.03) for b in spec_bands(L)])
    wrap = shaft_tex(0.5, girth, hp, spec["seed"] + 31, "wrap", bands=((0.012, 0.022), (0.488, 0.022)))
    H = max(f.h, metal[0].shape[0], wrap[0].shape[0] + 80) + 4
    H = 256 * math.ceil(H / 256)
    at = Atlas(tex_w, H)
    r0 = at.put(im, 0, 2)
    r1 = at.put(metal, f.w + 6, 2)
    r2 = at.put(wrap, f.w + 6 + metal[0].shape[1] + 6, 2)
    m.plate(sil, fc, fc, (r0, (r0[2], r0[1], r0[0], r0[3])), extra=ex, grid=0.030 if name == "ga_axe" else 0.022, edge=0.013 if name == "ga_axe" else 0.010)
    # 자루: 마디마다 조금 굵고 살짝 휜 쇠 자루
    n = 26
    ys = np.linspace(y0, y1, n)
    bend = lambda y: np.array((-0.018 * math.sin((y - y0) / L * math.pi), 0.0))
    prof = []
    for y in ys:
        q = min(max((y - swell) / 0.09, 0.0), 1.0)
        a = (r + (fat - r) * q * q * (3 - 2 * q)) * (1.0 + 0.07 * math.cos((y - y0) / L * math.pi * 6))
        prof.append((y, a, a * 0.88))
    m.lathe(prof, r1, 10, path=bend)
    for a, b in grips:
        q = np.linspace(a, b, 7)
        m.lathe([(y, r * 1.20, r * 1.06) for y in q], r2, 10, path=bend)
    # 물미: 각진 쇠 추와 짧은 가시
    k = butt
    tip = [(y0 - 1.9 * k, 0.001, 0.001), (y0 - 0.9 * k, 0.42 * k, 0.34 * k), (y0 - 0.5 * k, 0.62 * k, 0.5 * k), (y0 - 0.05 * k, 0.56 * k, 0.46 * k), (y0 + 0.25 * k, r * 1.3, r * 1.15), (y0 + 0.5 * k, r * 1.05, r)]
    m.lathe(tip, (r1[0], r1[1], r1[2], r1[1] + 0.12), 6, path=lambda y: bend(max(y, y0)))
    m.write(at.maps, scale=scale)


def spec_bands(L):
    return [L * q for q in (0.03, 0.36, 0.66, 0.94)]


GA = dict(
    blade=[(0.02, 1.075, 1), (0.10, 1.10), (0.19, 1.205), (0.255, 1.315, 1), (0.355, 1.22), (0.415, 1.04), (0.405, 0.85), (0.335, 0.665), (0.225, 0.535, 1), (0.205, 0.68), (0.13, 0.80), (0.02, 0.845, 1)],
    socket=[(0.0, 1.155, 1), (0.055, 1.115, 1), (0.092, 1.03, 1), (0.092, 0.90, 1), (0.055, 0.80, 1), (0.0, 0.755, 1), (-0.05, 0.80, 1), (-0.082, 0.90, 1), (-0.082, 1.03, 1), (-0.05, 1.115, 1)],
    poll=[(-0.04, 1.035, 1), (-0.12, 1.035, 1), (-0.15, 1.07, 1), (-0.205, 1.055, 1), (-0.215, 0.965), (-0.205, 0.875, 1), (-0.15, 0.86, 1), (-0.12, 0.895, 1), (-0.04, 0.895, 1)],
    crack=[(0.085, 1.12), (0.112, 1.03), (0.104, 0.965), (0.114, 0.90), (0.085, 0.80)],
    core=(0.004, 0.965, 0.050),
    cuts=[[(0.10, 1.00), (0.17, 1.03), (0.23, 1.10), (0.30, 1.26)], [(0.10, 0.95), (0.19, 0.945), (0.27, 0.975), (0.42, 0.96)], [(0.10, 0.90), (0.18, 0.86), (0.23, 0.77), (0.29, 0.62)]],
    arcs=[(0.165, 0.008, 0.004), (0.182, 0.0035, 0.0025), (0.262, 0.009, 0.0045)],
    notch=[(0.40, 1.10, 0.012), (0.41, 0.90, 0.010), (0.30, 0.61, 0.010), (-0.21, 1.0, 0.014)], thick=0.034, seed=101)
DA = dict(
    blade=[(0.01, 0.475, 1), (0.07, 0.478), (0.125, 0.535), (0.155, 0.60, 1), (0.215, 0.525), (0.238, 0.42), (0.222, 0.315), (0.165, 0.225), (0.095, 0.185, 1), (0.128, 0.27), (0.112, 0.335), (0.062, 0.362), (0.01, 0.365, 1)],
    socket=[(0.0, 0.515, 1), (0.034, 0.495, 1), (0.052, 0.455, 1), (0.052, 0.385, 1), (0.034, 0.345, 1), (0.0, 0.325, 1), (-0.032, 0.345, 1), (-0.046, 0.385, 1), (-0.046, 0.455, 1), (-0.032, 0.495, 1)],
    poll=[(-0.02, 0.45, 1), (-0.07, 0.455, 1), (-0.145, 0.50, 1), (-0.115, 0.42), (-0.07, 0.39, 1), (-0.02, 0.39, 1)],
    crack=[(0.048, 0.50), (0.066, 0.45), (0.060, 0.42), (0.066, 0.385), (0.048, 0.345)],
    core=(0.002, 0.42, 0.028),
    cuts=[[(0.058, 0.43), (0.11, 0.45), (0.15, 0.51), (0.18, 0.58)], [(0.058, 0.40), (0.12, 0.385), (0.17, 0.33), (0.20, 0.26)]],
    arcs=[(0.098, 0.006, 0.003), (0.150, 0.0065, 0.0032)],
    notch=[(0.235, 0.47, 0.007), (0.225, 0.36, 0.008), (0.14, 0.215, 0.006)], thick=0.020, seed=151)


def build_ga():
    build_axe("ga_axe", (-0.23, 0.43, 0.52, 1.33), 1080, GA, (-0.62, 1.12, 0.0165, 0.0265, 0.17), [(-0.16, 0.14), (-0.50, -0.24)], 1024, 0.055)


def build_da():
    build_axe("da_axe", (-0.155, 0.25, 0.175, 0.61), 1100, DA, (-0.13, 0.50, 0.0145, 0.020, 0.12), [(-0.085, 0.10)], 768, 0.034)


MODELS = {"sns_shield": build_shield, "sns_sword": build_sword, "ga_axe": build_ga, "da_axe": build_da}

if __name__ == "__main__":
    only = next((a.split("=")[1].split(",") for a in sys.argv if a.startswith("--only=")), list(MODELS))
    for k in only:
        MODELS[k]()
