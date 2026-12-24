"""직접 만드는 모델: 마른 나무(가지가 갈라지는 관 모양 + 나무껍질 질감), 대검.

태양이 없는 세계라 잎 없는 마른 나무가 기본. 씨앗(seed)이 같으면 늘 같은 나무가 나온다.
"""
from __future__ import annotations

import math
import os
import random

import numpy as np

import glb


class Builder:
    """재질별로 삼각형을 모아 .glb 하나로 쓴다."""

    def __init__(self):
        self.parts: dict[str, dict] = {}
        self.mats: dict[str, dict] = {}

    def material(self, name: str, spec: dict):
        self.mats[name] = spec
        self.parts.setdefault(name, {"p": [], "n": [], "uv": [], "i": []})

    def vert(self, mat: str, p, n, uv) -> int:
        part = self.parts[mat]
        part["p"].append(p)
        part["n"].append(n)
        part["uv"].append(uv)
        return len(part["p"]) - 1

    def tri(self, mat: str, a: int, b: int, c: int):
        self.parts[mat]["i"] += [a, b, c]

    def flat_tri(self, mat: str, p0, p1, p2, uvs=((0, 0), (1, 0), (0, 1))):
        p0, p1, p2 = (np.asarray(p, dtype=np.float64) for p in (p0, p1, p2))
        n = np.cross(p1 - p0, p2 - p0)
        ln = np.linalg.norm(n)
        n = n / ln if ln > 1e-12 else np.array([0.0, 1.0, 0.0])
        ids = [self.vert(mat, p, n, uv) for p, uv in zip((p0, p1, p2), uvs)]
        self.tri(mat, *ids)

    def tris(self) -> int:
        return sum(len(p["i"]) // 3 for p in self.parts.values())

    def write(self, path: str, images: dict[str, str] | None = None):
        """images: 이름 → .glb 기준 상대 경로(jpg). 그림은 파일 안에 넣지 않고 가리키기만 한다."""
        out = glb.GlbOut()
        tex = {k: out.image(None, k, uri=v) for k, v in (images or {}).items()}
        prims = []
        for mi, (name, part) in enumerate([(k, v) for k, v in self.parts.items() if v["i"]]):   # 안 쓴 재질은 뺀다
            spec = self.mats[name]
            mat = {"name": name, "pbrMetallicRoughness": {
                "baseColorFactor": list(spec.get("color", (0.5, 0.5, 0.5))) + [1.0],
                "metallicFactor": spec.get("metal", 0.0), "roughnessFactor": spec.get("rough", 0.8)}}
            if spec.get("emit"):
                # 빛나는 재질(룬): 색 × 세기. 세기는 KHR_materials_emissive_strength(Godot 4 지원)
                mat["emissiveFactor"] = list(spec["emit"])
                mat["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": spec.get("emit_power", 1.0)}}
                out.j["extensionsUsed"] = ["KHR_materials_emissive_strength"]
            if spec.get("diff") in tex:
                mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": tex[spec["diff"]]}
            if spec.get("arm") in tex:
                mat["pbrMetallicRoughness"]["metallicRoughnessTexture"] = {"index": tex[spec["arm"]]}
                mat["occlusionTexture"] = {"index": tex[spec["arm"]]}
            if spec.get("nor") in tex:
                mat["normalTexture"] = {"index": tex[spec["nor"]]}
            out.add("materials", mat)
            p = np.asarray(part["p"], dtype=np.float32)
            prims.append({"attributes": {
                "POSITION": out.accessor(p, glb.ARRAY_BUFFER, minmax=True),
                "NORMAL": out.accessor(np.asarray(part["n"], dtype=np.float32), glb.ARRAY_BUFFER),
                "TEXCOORD_0": out.accessor(np.asarray(part["uv"], dtype=np.float32), glb.ARRAY_BUFFER)},
                "indices": out.accessor(np.asarray(part["i"], dtype=np.uint32 if len(p) > 65000 else np.uint16),
                                        glb.ELEMENT_ARRAY_BUFFER),
                "material": mi, "mode": 4})
        out.add("meshes", {"name": "mesh", "primitives": prims})
        out.add("nodes", {"name": "model", "mesh": 0})
        out.j["scenes"] = [{"nodes": [0]}]
        out.j["scene"] = 0
        out.write(path)


# ------------------------------------------------------------------ 마른 나무

def _frame(d: np.ndarray, prev_side: np.ndarray | None):
    """관을 따라 비틀리지 않게 옆 방향을 이어 간다(평행 이동 틀)."""
    if prev_side is None:
        ref = np.array([1.0, 0.0, 0.0]) if abs(d[0]) < 0.9 else np.array([0.0, 0.0, 1.0])
        side = np.cross(d, ref)
    else:
        side = prev_side - d * np.dot(prev_side, d)
    side /= np.linalg.norm(side)
    up = np.cross(side, d)
    return side, up


def _tube(b: Builder, mat: str, pts: list, radii: list, sides: int, v0: float, cap: bool) -> float:
    """점 목록을 따라 굵기가 변하는 관. 끝은 뾰족하게 닫는다. 돌려주는 값 = 이어 쓸 v 좌표."""
    rings = []
    side = None
    v = v0
    for k, p in enumerate(pts):
        if k == 0:
            d = pts[1] - pts[0]
        elif k == len(pts) - 1:
            d = pts[k] - pts[k - 1]
        else:
            d = pts[k + 1] - pts[k - 1]
        d = d / np.linalg.norm(d)
        side, up = _frame(d, side)
        if k > 0:
            v += np.linalg.norm(pts[k] - pts[k - 1]) / max(0.25, 2 * math.pi * radii[0]) * 1.0
        ring = []
        for s in range(sides + 1):
            a = 2 * math.pi * s / sides
            n = side * math.cos(a) + up * math.sin(a)
            ring.append(b.vert(mat, p + n * radii[k], n, (s / sides, v)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        for s in range(sides):
            b.tri(mat, r0[s], r1[s], r1[s + 1])
            b.tri(mat, r0[s], r1[s + 1], r0[s + 1])
    if cap:
        tip_d = pts[-1] - pts[-2]
        tip_d /= np.linalg.norm(tip_d)
        tip = b.vert(mat, pts[-1] + tip_d * radii[-1] * 2.5, tip_d, (0.5, v + 0.2))
        last = rings[-1]
        for s in range(sides):
            b.tri(mat, last[s], tip, last[s + 1])
    return v


def _bend(rng: random.Random, d: np.ndarray, amount: float, lift: float) -> np.ndarray:
    jitter = np.array([rng.uniform(-1, 1), rng.uniform(-0.6, 1.0), rng.uniform(-1, 1)]) * amount
    n = d + jitter + np.array([0.0, lift, 0.0])
    return n / np.linalg.norm(n)


def _branch(b: Builder, rng: random.Random, start, d, length, r0, depth, sides, max_depth: int = 2):
    """마른 나무 가지(g1.2.2 다시 만듦 — 성훈 님 "주변 나무 어색": 가늘고 검은 가시가 수없이 뻗은 모양이었다).
    참고작(디아블로4 스코스글렌·POE2 숲)의 죽은 나무 = 굵은 줄기가 두세 번 갈라지고 끝이 뭉툭하게 부러진 모양 →
    갈래는 2단까지, 가장 가는 가지도 반지름 4cm 이상, 끝은 뾰족하지 않고 잘린 듯(r_end 45%)."""
    segs = max(3, int(length / 0.4))
    pts = [np.asarray(start, dtype=np.float64)]
    radii = [r0]
    cur = np.asarray(d, dtype=np.float64)
    r_end = max(r0 * (0.32 if depth == 0 else 0.45), 0.035)
    for k in range(1, segs + 1):
        cur = _bend(rng, cur, 0.22 if depth else 0.08, 0.06 if depth < 2 else -0.02)
        pts.append(pts[-1] + cur * (length / segs))
        t = k / segs
        radii.append(r0 + (r_end - r0) * t ** 0.9)
    _tube(b, "bark", pts, radii, sides, rng.random(), cap=True)
    if depth >= max_depth or r0 < 0.06:
        return
    kids = rng.randint(2, 3) if depth else rng.randint(3, 4)
    for c in range(kids):
        t = rng.uniform(0.4, 0.88) if depth else rng.uniform(0.5, 0.86)
        k = min(len(pts) - 2, int(t * segs))
        base = pts[k]
        rad = max(radii[k] * rng.uniform(0.55, 0.7), 0.045)
        axis = pts[k + 1] - pts[k]
        axis /= np.linalg.norm(axis)
        side, up = _frame(axis, None)
        ang = rng.uniform(0, 2 * math.pi) + c * 2.1
        out = side * math.cos(ang) + up * math.sin(ang)
        tilt = math.radians(rng.uniform(28, 55))
        nd = axis * math.cos(tilt) + out * math.sin(tilt)
        nd = nd / np.linalg.norm(nd)
        _branch(b, rng, base, nd, length * rng.uniform(0.5, 0.7), rad, depth + 1, max(5, sides - 1), max_depth)


def _roots(b: Builder, rng: random.Random, trunk_r: float, n: int = 5) -> None:
    """뿌리 그루: 밑동에서 바깥·아래로 굵게 뻗어 땅에 박힌다(나무가 땅에 서 있게)."""
    for k in range(n):
        ang = k * math.tau / n + rng.uniform(-0.35, 0.35)
        d = np.array([math.cos(ang), 0.0, math.sin(ang)])
        ln = rng.uniform(0.7, 1.2)
        pts = [np.array([0.0, 0.45, 0.0]), d * ln * 0.45 + np.array([0, 0.12, 0]), d * ln + np.array([0, -0.12, 0])]
        _tube(b, "bark", pts, [trunk_r * 0.75, trunk_r * 0.42, trunk_r * 0.18], 6, 0.0, cap=True)


def dead_tree(path: str, seed: int, bark: dict[str, str], height: float = 6.0) -> int:
    """죽은 활엽수(키 5.5~8m): 비스듬히 휜 굵은 줄기 → 굵은 가지 3~4 → 한 번 더 갈라짐, 끝은 부러진 듯 뭉툭.
    껍질은 비바람에 바랜 잿빛(게임이 색을 낮춰 입힘)."""
    rng = random.Random(seed)
    b = Builder()
    b.material("bark", {"color": (0.62, 0.6, 0.58), "rough": 1.0, "metal": 0.0, "diff": "bark_diff", "nor": "bark_nor",
                        "arm": "bark_arm"})
    lean = np.array([rng.uniform(-0.22, 0.22), 1.0, rng.uniform(-0.22, 0.22)])
    trunk_r = 0.26 + height * 0.022
    _branch(b, rng, (0, -0.15, 0), lean / np.linalg.norm(lean), height * 0.6, trunk_r, 0, 9)
    _roots(b, rng, trunk_r)
    b.write(path, {"bark_diff": bark["diff"], "bark_nor": bark["nor"], "bark_arm": bark["arm"]})
    return b.tris()


def dead_pine(path: str, seed: int, bark: dict[str, str], height: float = 9.0) -> int:
    """죽은 침엽수(키 8~11m, g1.2.2): 곧은 줄기가 위로 갈수록 가늘어지다 꼭대기가 부러졌고, 마디마다 가지 4~6개가
    바퀴살처럼 아래로 처져 뻗는다(아래 가지는 길고 위로 갈수록 짧다). 숲 가장자리를 빽빽하게 메우는 나무 —
    위에서 보면 바퀴살 무늬가 겹쳐 '못 들어가는 숲'으로 읽힌다(성훈 님 16:58 「나무들이 모여 있어서 못 가게」)."""
    rng = random.Random(seed)
    b = Builder()
    b.material("bark", {"color": (0.62, 0.6, 0.58), "rough": 1.0, "metal": 0.0, "diff": "bark_diff", "nor": "bark_nor",
                        "arm": "bark_arm"})
    top = height * rng.uniform(0.82, 0.95)          # 부러진 꼭대기
    lean = np.array([rng.uniform(-0.04, 0.04), 1.0, rng.uniform(-0.04, 0.04)])
    lean /= np.linalg.norm(lean)
    n = 12
    pts = [np.array([0.0, -0.15, 0.0]) + lean * (top + 0.15) * k / n for k in range(n + 1)]
    r0 = 0.2 + height * 0.012
    radii = [r0 * (1 - 0.82 * (k / n) ** 1.1) for k in range(n + 1)]
    _tube(b, "bark", pts, radii, 8, rng.random(), cap=True)
    _roots(b, rng, r0, 4)
    y = rng.uniform(1.6, 2.2)
    while y < top - 0.4:
        f = y / height
        count = rng.randint(4, 6)
        off = rng.uniform(0, math.tau)
        for c in range(count):
            if rng.random() < 0.22:       # 떨어져 나간 가지
                continue
            ang = off + c * math.tau / count + rng.uniform(-0.3, 0.3)
            out = np.array([math.cos(ang), 0.0, math.sin(ang)])
            ln = (1.0 - f) * height * 0.26 + 0.35
            ln *= rng.uniform(0.6, 1.0) if rng.random() < 0.7 else rng.uniform(0.25, 0.45)   # 부러진 가지
            droop = math.radians(rng.uniform(8, 28)) + f * 0.2
            d = out * math.cos(droop) - np.array([0, math.sin(droop), 0])
            base = lean * y + np.array([0, -0.15, 0])
            mid = base + d * ln * 0.5 + np.array([0, -ln * 0.05, 0])
            tip = base + d * ln + np.array([0, -ln * 0.18, 0])
            rb = max(0.035, r0 * (1 - f) * 0.32)
            _tube(b, "bark", [base, mid, tip], [rb, rb * 0.7, rb * 0.45], 4, rng.random(), cap=True)
            if ln > 1.0 and rng.random() < 0.6:    # 곁가지 하나
                s = base + d * ln * 0.55
                side = np.cross(d, np.array([0, 1.0, 0]))
                side /= max(np.linalg.norm(side), 1e-6)
                sd = d * 0.6 + side * rng.choice((-0.8, 0.8))
                sd /= np.linalg.norm(sd)
                _tube(b, "bark", [s, s + sd * ln * 0.3 + np.array([0, -0.1, 0])], [rb * 0.55, rb * 0.35], 4, 0.0, cap=True)
        y += rng.uniform(0.45, 0.65)
    b.write(path, {"bark_diff": bark["diff"], "bark_nor": bark["nor"], "bark_arm": bark["arm"]})
    return b.tris()


# ------------------------------------------------------------------ 대검

def _prism(b: Builder, mat: str, sections: list, closed_tip: bool):
    """단면(점 목록, 같은 개수)들을 차례로 이어 각진 막대를 만든다. 면마다 법선을 따로 둬서 날이 선다."""
    m = len(sections[0])
    for k in range(len(sections) - 1):
        s0, s1 = sections[k], sections[k + 1]
        for i in range(m):
            a, bb, c, d = s0[i], s0[(i + 1) % m], s1[(i + 1) % m], s1[i]
            b.flat_tri(mat, a, bb, c, ((0, 0), (1, 0), (1, 1)))
            b.flat_tri(mat, a, c, d, ((0, 0), (1, 1), (0, 1)))
    # 밑면 닫기
    s0 = sections[0]
    cen = np.mean(np.asarray(s0), axis=0)
    for i in range(m):
        b.flat_tri(mat, cen, s0[(i + 1) % m], s0[i])
    last = sections[-1]
    cen = np.mean(np.asarray(last), axis=0)
    if not closed_tip:
        for i in range(m):
            b.flat_tri(mat, cen, last[i], last[(i + 1) % m])


def _ring(y: float, hw: float, ht: float, edge: float = 0.0):
    """날 단면: 가운데가 두껍고 양 끝이 날인 육각형(x = 폭, z = 두께)."""
    return [np.array(p) for p in ((hw, y, 0.0), (hw * 0.55, y, ht), (-hw * 0.55, y, ht), (-hw, y, 0.0),
                                  (-hw * 0.55, y, -ht), (hw * 0.55, y, -ht))]


def _box(b: Builder, mat: str, c, size):
    cx, cy, cz = c
    sx, sy, sz = (s / 2 for s in size)
    lo = [np.array((cx + x * sx, cy - sy, cz + z * sz)) for x, z in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    hi = [np.array((cx + x * sx, cy + sy, cz + z * sz)) for x, z in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    _prism(b, mat, [lo, hi], closed_tip=False)


def _cyl_sections(y0, y1, r0, r1, n=8, steps=1):
    secs = []
    for k in range(steps + 1):
        t = k / steps
        y, r = y0 + (y1 - y0) * t, r0 + (r1 - r0) * t
        secs.append([np.array((math.cos(2 * math.pi * i / n) * r, y, math.sin(2 * math.pi * i / n) * r))
                     for i in range(n)])
    return secs


def _blade_section(y: float, hw: float, t: float, fuller: float, bevel: float = 0.62):
    """날 단면 14점(x = 폭, z = 두께): 양 끝 날 → 비스듬한 날 면 → 평평한 면 → 가운데 홈(풀러). 홈 깊이 0이면 평평."""
    fw = hw * 0.34
    top = [(hw, 0.0), (hw * bevel, t * 0.8), (fw, t), (fw * 0.55, t - fuller), (-fw * 0.55, t - fuller), (-fw, t),
           (-hw * bevel, t * 0.8), (-hw, 0.0)]
    bot = [(x, -z) for x, z in reversed(top[1:-1])]
    return [np.array((x, y, z)) for x, z in top + bot]


def _loft(b: Builder, mat: str, sections: list, uv_of, cap_start: bool = True):
    """같은 점 개수의 단면들을 이어 각진 몸통을 만든다(면마다 법선, uv는 위치로)."""
    m = len(sections[0])
    for k in range(len(sections) - 1):
        s0, s1 = sections[k], sections[k + 1]
        for i in range(m):
            a, bb, c, d = s0[i], s0[(i + 1) % m], s1[(i + 1) % m], s1[i]
            for tri in ((a, bb, c), (a, c, d)):
                if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) < 1e-12:
                    continue
                b.flat_tri(mat, *tri, uvs=tuple(uv_of(p) for p in tri))
    if cap_start:
        s0 = sections[0]
        cen = np.mean(np.asarray(s0), axis=0)
        for i in range(m):
            tri = (cen, s0[(i + 1) % m], s0[i])
            b.flat_tri(mat, *tri, uvs=tuple(uv_of(p) for p in tri))


def _slab(b: Builder, mat: str, outline: list, z0: float, z1: float, uv_of):
    """x-y 평면의 볼록 다각형을 z0 → z1로 두께를 준 판."""
    lo = [np.array((x, y, z0)) for x, y in outline]
    hi = [np.array((x, y, z1)) for x, y in outline]
    n = len(outline)
    for i in range(n):
        a, bb, c, d = lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]
        for tri in ((a, bb, c), (a, c, d)):
            b.flat_tri(mat, *tri, uvs=tuple(uv_of(p) for p in tri))
    for ring, flip in ((lo, True), (hi, False)):
        cen = np.mean(np.asarray(ring), axis=0)
        for i in range(n):
            tri = (cen, ring[i], ring[(i + 1) % n]) if not flip else (cen, ring[(i + 1) % n], ring[i])
            b.flat_tri(mat, *tri, uvs=tuple(uv_of(p) for p in tri))


## 룬 = 검은 고대 돌 껍질 + 속에서 타는 핵(글자·마름모로 그리지 않는다 — work/rune-identity/룬이-하는-일.md).
RUNE_STONE = {"color": (0.085, 0.08, 0.075), "metal": 0.0, "rough": 0.72}
RUNE_EMBER = {"color": (0.12, 0.03, 0.01), "metal": 0.0, "rough": 0.6, "emit": (0.85, 0.20, 0.03), "emit_power": 0.8}   ## 식어 가는 자리


def rune_lump(b: Builder, c, r: float, sq=(1.0, 1.0, 1.0), seed: int = 3, open_dirs=((0, 0, 1), (0, 0, -1)), shards: int = 7) -> None:
    """무기 그릇에 박는 룬 덩어리: 깨져 벌어진 돌 조각 여럿이 핵을 감싼다. open_dirs 쪽은 비워 핵이 보인다.
    재질: 돌 = "stone", 핵 = "rune"(CharacterModel._own_rune_mat가 기술 때 밝힘) + 식은 자리 "ember"."""
    rng = np.random.default_rng(seed)
    c, sq = np.asarray(c, float), np.asarray(sq, float)
    g = (1 + 5 ** 0.5) / 2
    vs = [np.array(v, float) / math.hypot(1, g) for v in ((-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g),
          (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1))]
    fs = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
          (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(2):
        mid: dict = {}
        out = []
        for f in fs:
            m = []
            for i, j in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
                k = (min(i, j), max(i, j))
                if k not in mid:
                    v = vs[i] + vs[j]
                    vs.append(v / np.linalg.norm(v))
                    mid[k] = len(vs) - 1
                m.append(mid[k])
            out += [(f[0], m[0], m[2]), (f[1], m[1], m[0]), (f[2], m[2], m[1]), tuple(m)]
        fs = out
    jit = rng.uniform(0.94, 1.05, len(vs))
    for f in fs:   # 핵: 금빛 사이사이에 식은 자리
        q = [c + vs[i] * sq * r * 0.66 * jit[i] for i in f]
        b.flat_tri("ember" if rng.random() < 0.26 else "rune", *q)
    seeds = [v / np.linalg.norm(v) for v in rng.normal(0, 1, (shards * 6, 3))]
    keep: list = []
    for v in seeds:   # 서로 떨어진 조각 자리
        if len(keep) < shards and all(v @ k < 0.55 for k in keep):
            keep.append(v)
    opens = [np.asarray(o, float) / np.linalg.norm(o) for o in open_dirs]
    owner = {}
    for fi, f in enumerate(fs):
        m = (vs[f[0]] + vs[f[1]] + vs[f[2]]) / 3
        m /= np.linalg.norm(m)
        if any(m @ o > 0.80 for o in opens):
            continue
        owner[fi] = int(np.argmax([m @ k for k in keep]))
    out_k = rng.uniform(0.97, 1.16, len(vs))
    for k, d in enumerate(keep):
        mine = [fs[fi] for fi, o in owner.items() if o == k]
        push = d * r * rng.uniform(0.05, 0.14)
        hi = lambda i: c + (vs[i] * r * out_k[i] + push) * sq
        lo = lambda i: c + (vs[i] * r * 0.74 + push) * sq
        edges = {(f[i], f[(i + 1) % 3]) for f in mine for i in range(3)}
        for f in mine:
            b.flat_tri("stone", hi(f[0]), hi(f[1]), hi(f[2]))
            b.flat_tri("ember", lo(f[2]), lo(f[1]), lo(f[0]))      # 안쪽 면은 핵빛에 달아 있음
        for i, j in edges:
            if (j, i) not in edges:   # 깨진 옆면
                b.flat_tri("stone", hi(j), hi(i), lo(i))
                b.flat_tri("stone", hi(j), lo(i), lo(j))


def blade_textures(diff_path: str, arm_path: str, w: int = 128, h: int = 1024, seed: int = 41) -> None:
    """대검 날 질감(u = 폭, v = 길이). 길이 방향으로 간 결, 가운데 홈의 묵은 때, 갈아 세운 밝은 날, 이 빠진 자국,
    날밑 가까이 얼룩. 녹(붉은색)은 쓰지 않는다(적색 = 적 공격 전용)."""
    from PIL import Image
    rng = np.random.default_rng(seed)
    v = np.linspace(0, 1, h, dtype=np.float32)[:, None] * np.ones((1, w), np.float32)
    u = np.linspace(0, 1, w, dtype=np.float32)[None, :] * np.ones((h, 1), np.float32)
    streak = np.asarray(Image.fromarray((rng.random((h // 64, w)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC),
                        np.float32) / 255
    fine = np.asarray(Image.fromarray((rng.random((h // 4, w // 2)) * 255).astype(np.uint8)).resize((w, h), Image.BILINEAR),
                      np.float32) / 255
    blot = np.asarray(Image.fromarray((rng.random((24, 4)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC),
                      np.float32) / 255
    ac = np.abs(u - 0.5) * 2                       # 0 = 가운데, 1 = 날 끝
    fuller = np.clip(1 - np.abs(ac - 0.0) / 0.2, 0, 1) * np.clip((0.72 - v) / 0.1, 0, 1)
    edge = np.clip((ac - 0.82) / 0.12, 0, 1)
    val = 0.62 + 0.1 * (streak - 0.5) + 0.05 * (fine - 0.5)
    val -= 0.22 * fuller
    val += 0.2 * edge
    near_guard = np.clip(1 - v / 0.35, 0, 1)
    grime = np.clip((blot - 0.55) / 0.2, 0, 1) * (0.4 + 0.6 * near_guard)
    val -= 0.2 * grime
    # 이 빠진 자국: 날 끝 몇 군데가 어둡게 파였다
    for _ in range(9):
        cy = rng.uniform(0.15, 0.9)
        side = rng.choice((0.0, 1.0))
        ln = rng.uniform(0.004, 0.012)
        nick = np.exp(-((v - cy) / ln) ** 2) * np.exp(-((u - side) / 0.05) ** 2)
        val -= 0.45 * nick
    val = np.clip(val, 0.08, 1.0)
    base = np.array([0.93, 0.93, 0.95], np.float32) * 255
    col = (val[..., None] * base[None, None, :])
    warm = grime[..., None] * np.array([0.0, -4.0, -9.0], np.float32)  # 때는 살짝 흙빛(채도 낮게)
    Image.fromarray(np.clip(col + warm, 0, 255).astype(np.uint8)).save(diff_path, quality=90)
    rough = np.clip(0.3 + 0.28 * fuller + 0.25 * grime - 0.1 * edge + 0.06 * (streak - 0.5), 0.15, 0.9)
    arm = np.stack([np.full_like(rough, 255), rough * 255, np.full_like(rough, 0.95 * 255)], -1)
    Image.fromarray(arm.astype(np.uint8)).save(arm_path, quality=92)


def _tile_noise(rng, n: int, size: int, resample) -> np.ndarray:
    """이음매 없는 잡음(0~1): n×n 무작위 칸을 3×3으로 이어 늘린 뒤 가운데만 자른다."""
    from PIL import Image
    g = (rng.random((n, n)) * 255).astype(np.uint8)
    big = Image.fromarray(np.tile(g, (3, 3))).resize((size * 3, size * 3), resample)
    return np.asarray(big, np.float32)[size:size * 2, size:size * 2] / 255


def canvas_textures(diff_path: str, nor_path: str, size: int = 512, seed: int = 57) -> None:
    """천막 천(이음매 없는 한 장 ≈ 1.1m): 거친 평직 결, 넓은 얼룩·그을음, 가로 이음 솔기(두 줄 바늘땀),
    덧댄 조각 하나. 잿빛에 아주 옅은 흙빛(채도는 게임 재질이 더 뺀다). 법선은 OpenGL(초록 = 위)."""
    from PIL import Image
    rng = np.random.default_rng(seed)
    n = 128                                            # 한 장에 실 128가닥(눈에는 결로만 보인다)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    wx = np.abs(np.sin(np.pi * n * xx))
    wy = np.abs(np.sin(np.pi * n * yy))
    over = ((np.floor(n * xx) + np.floor(n * yy)) % 2).astype(np.float32)
    weave = over * wx + (1 - over) * wy
    blot = _tile_noise(rng, 6, size, Image.BICUBIC)
    mid = _tile_noise(rng, 24, size, Image.BICUBIC)
    fine = _tile_noise(rng, 96, size, Image.BILINEAR)
    height = 0.35 * weave + 0.25 * (fine - 0.5)
    val = 0.6 + 0.06 * (weave - 0.5) + 0.07 * (mid - 0.5) + 0.05 * (fine - 0.5) + 0.05 * (blot - 0.5)
    stain = np.clip((blot - 0.62) / 0.2, 0, 1)
    val -= 0.05 * stain
    # 가로 솔기(한 장 위아래 끝 = 이어진 곳): 접힌 두께 + 바늘땀 두 줄
    sv = np.minimum(yy, 1 - yy)
    seam = np.clip(1 - sv / 0.018, 0, 1)
    height += 0.6 * seam
    val -= 0.08 * seam
    for off in (0.024, 0.032):
        stitch = (np.abs(sv - off) < 0.0028) & ((np.floor(xx * 70) % 2) == 0)
        val -= 0.12 * stitch
        height -= 0.3 * stitch
    # 덧댄 조각(조금 다른 천): 바늘땀 테두리
    px0, py0, pw, ph = 0.56, 0.3, 0.22, 0.17
    inside = (xx > px0) & (xx < px0 + pw) & (yy > py0) & (yy < py0 + ph)
    val += np.where(inside, 0.06 * (mid - 0.3), 0)
    height += np.where(inside, 0.25, 0)
    border = inside & ((np.minimum(xx - px0, px0 + pw - xx) < 0.008) | (np.minimum(yy - py0, py0 + ph - yy) < 0.008))
    val -= 0.1 * border
    val = np.clip(val, 0.1, 1.0)
    base = np.array([1.0, 0.96, 0.9], np.float32) * 235
    col = val[..., None] * base[None, None, :]
    col += stain[..., None] * np.array([0.0, -3.0, -7.0], np.float32)   # 얼룩은 살짝 흙빛
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(diff_path, quality=90)
    hx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2.5
    hy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2.5
    nz = np.ones_like(hx)
    ln = np.sqrt(hx * hx + hy * hy + nz * nz)
    nor = np.stack([-hx / ln, hy / ln, nz / ln], -1)
    Image.fromarray(((nor * 0.5 + 0.5) * 255).astype(np.uint8)).save(nor_path, quality=92)


def _loft_mats(b: Builder, mats: list, sections: list, uv_of, cap_start: bool = True):
    """_loft와 같되 단면의 면(i → i+1)마다 재질을 따로(날 세운 면 = 밝은 쇠, 평평한 면 = 검게 그을린 쇠)."""
    m = len(sections[0])
    for k in range(len(sections) - 1):
        s0, s1 = sections[k], sections[k + 1]
        for i in range(m):
            a, bb, c, d = s0[i], s0[(i + 1) % m], s1[(i + 1) % m], s1[i]
            for tri in ((a, bb, c), (a, c, d)):
                if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) < 1e-12:
                    continue
                b.flat_tri(mats[i], *tri, uvs=tuple(uv_of(p) for p in tri))
    if cap_start:
        s0 = sections[0]
        cen = np.mean(np.asarray(s0), axis=0)
        for i in range(m):
            tri = (cen, s0[(i + 1) % m], s0[i])
            b.flat_tri(mats[i], *tri, uvs=tuple(uv_of(p) for p in tri))


# 룬 글자 획(칸 안 0~1 좌표, 선분 목록) — 직접 지은 각진 획(실제 문자 아님). 세로 기둥 + 가지·꺾쇠 조합.
_GLYPHS = [
    [((0.5, 0.0), (0.5, 1.0)), ((0.5, 0.7), (0.9, 0.95)), ((0.5, 0.45), (0.1, 0.2))],
    [((0.3, 0.0), (0.3, 1.0)), ((0.3, 1.0), (0.85, 0.65)), ((0.85, 0.65), (0.3, 0.35))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.1, 0.8), (0.9, 0.55)), ((0.1, 0.55), (0.9, 0.8))],
    [((0.2, 0.0), (0.2, 1.0)), ((0.8, 0.0), (0.8, 1.0)), ((0.2, 0.75), (0.8, 0.4))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.1, 0.65), (0.5, 1.0)), ((0.9, 0.65), (0.5, 1.0)), ((0.5, 0.3), (0.85, 0.1))],
    [((0.5, 0.15), (0.15, 0.5)), ((0.15, 0.5), (0.5, 0.85)), ((0.5, 0.85), (0.85, 0.5)), ((0.85, 0.5), (0.5, 0.15)),
     ((0.5, 0.0), (0.5, 0.15)), ((0.5, 0.85), (0.5, 1.0))],
    [((0.35, 0.0), (0.35, 1.0)), ((0.35, 0.6), (0.85, 0.85)), ((0.35, 0.3), (0.85, 0.55))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.15, 1.0), (0.5, 0.6)), ((0.85, 1.0), (0.5, 0.6))],
]


def greatsword(path: str, images: dict[str, str] | None = None) -> int:
    """손잡이 가운데가 원점, 날은 +Y. 전체 약 1.97m(날 1.15m + 리카소 0.18m) — 두 손 대검(광전사의 룬 대검).
    g1.3.51 다시 지음(성훈 님 12-16 13:27 「대검 생김새 너무 별로」): 쿼터뷰에서 읽히는 실루엣·색 대비를 먼저.
    - 날: 검게 그을린 쇠 몸 + 갈아 세운 밝은 날(따로 재질) → 위에서 볼 때 밝은 테두리가 날 모양을 그림.
      가운데 홈(풀러)에 깊은 룬 홈 셋 — 그릇에서 나온 빛이 칼끝으로 갈수록 식는다(북유럽 룬 글자는 12-24에 뺌).
      끝은 각진 끌 모양(클립 포인트)으로 꺾어 일반 장검과 다른 무게감.
    - 리카소: 가죽 감은 반손 잡이 + 쇠 고리 두 개 + 큰 걸쇠(패링 돌기).
    - 날밑: 두껍고 각진 막대가 끝에서 날 쪽으로 꺾여 넓어짐 + 가운데 룬 그릇(쇠 고리와 집게가 문 룬 덩어리).
    - 손잡이: 감은 가죽(비스듬한 골) + 쇠 덧띠, 폼멜 = 둥근 바퀴(앞뒤에 꺼진 돌).
    붉은색 없음(적 공격 전용)."""
    b = Builder()
    b.material("blade", {"color": (0.36, 0.355, 0.35), "metal": 0.9, "rough": 1.0, "diff": "blade_diff", "arm": "blade_arm"})
    b.material("edge", {"color": (0.9, 0.9, 0.92), "metal": 1.0, "rough": 0.3})
    b.material("rune", {"color": (0.12, 0.04, 0.015), "metal": 0.0, "rough": 0.5, "emit": (1.0, 0.32, 0.07), "emit_power": 1.15})
    b.material("iron", {"color": (0.62, 0.6, 0.58), "metal": 0.85, "rough": 0.55, "diff": "iron_diff"})
    b.material("grip", {"color": (0.085, 0.058, 0.042), "metal": 0.0, "rough": 0.9})
    b.material("stone", RUNE_STONE)
    b.material("ember", RUNE_EMBER)

    def uv_blade(p):
        return (float(0.5 + p[0] / 0.22), float((p[1] - 0.29) / 1.4))

    def uv_iron(p):
        return (float(p[0] * 4 + 0.5), float(p[1] * 4 + p[2] * 4))

    # ---- 날 몸통: 단면표(y, 반폭, 반두께, 홈 깊이). 끝은 클립 포인트(앞날만 꺾여 들어감)
    table = [(0.47, 0.104, 0.021, 0.006), (0.73, 0.1, 0.02, 0.006), (1.0, 0.096, 0.018, 0.0055),
             (1.24, 0.09, 0.016, 0.004), (1.34, 0.084, 0.015, 0.0), (1.44, 0.07, 0.013, 0.0)]
    secs = [_blade_section(y, hw, t, f, bevel=0.74) for y, hw, t, f in table]
    # 끝: 마지막 단면 → 한 번 좁힌 어깨(날이 꺾이는 곳) → 끝점. 각진 끝이 무게감을 준다(둥근 장검 끝과 다르게).
    y_tip = 1.62
    last = secs[-1]
    secs.append([np.array((q[0] * 0.55, 1.53, q[2] * 0.75)) for q in last])
    secs.append([np.array((0.0, y_tip, 0.0))] * len(last))
    face_mat = ["edge", "blade", "blade", "blade", "blade", "blade", "edge",
                "edge", "blade", "blade", "blade", "blade", "blade", "edge"]
    _loft_mats(b, face_mat, secs, uv_blade, cap_start=True)

    # ---- 날의 룬 홈(앞뒤): 홈 바닥 위로 0.8mm 띄운 면.
    def t_at(y):
        for (y0, _h0, t0, f0), (y1, _h1, t1, f1) in zip(table, table[1:]):
            if y0 <= y <= y1:
                u = (y - y0) / (y1 - y0)
                return t0 + (t1 - t0) * u, f0 + (f1 - f0) * u
        return table[-1][2], table[-1][3]

    # 가운데 굵은 홈 하나 + 양옆 가는 홈 둘. 한 줄로 이어 판 홈이라 폭이 고르지 않고 끝이 뾰족하다. 홈 둘레는 검게 그을고,
    # 그릇 가까이만 타며 칼끝으로 갈수록 식어 마지막은 빛 없는 홈으로 남는다(밝기가 고르면 네온 선으로 읽힌다).
    def cut(x_of, y0: float, y1: float, w0: float, heat: tuple, seed: int, n: int = 16):
        """y0 → y1 홈(앞뒤). x_of = 그 높이의 가운데, heat = (타는 데까지의 몫, 식은 빛이 끝나는 몫)."""
        jig = np.random.default_rng(seed).uniform(0.72, 1.12, (n + 1, 2))
        ys = np.linspace(y0, y1, n + 1)
        ws = [w0 * min(1.0, 5.0 * i / n) * (1 - 0.72 * i / n) * (0.0 if i in (0, n) else 1.0) for i in range(n + 1)]
        for sz in (-1, 1):
            for lift, wide in ((0.0005, 1.0), (0.0010, 0.52)):      # 그을린 둘레, 그 안의 빛
                rows = []
                for i, (yy, w) in enumerate(zip(ys, ws)):
                    t, f = t_at(yy)
                    z = sz * (t - f + lift)
                    if wide < 1.0:      # 빛은 식는 자리에서 뾰족하게 끝난다
                        w *= max(0.0, 1.0 - (i / n / heat[1]) ** 3)
                    rows.append((np.array((x_of(yy) - w * wide * jig[i, 0], yy, z)), np.array((x_of(yy) + w * wide * jig[i, 1], yy, z))))
                for i, ((l0, r0), (l1, r1)) in enumerate(zip(rows, rows[1:])):
                    k = (i + 0.5) / n
                    if wide < 1.0 and k > heat[1]:
                        continue
                    mat = "stone" if wide == 1.0 else ("rune" if k < heat[0] else "ember")
                    for tri in ((l0, r0, r1), (l0, r1, l1)):
                        b.flat_tri(mat, *(tri if sz > 0 else tri[::-1]))
    cut(lambda yy: 0.004 * math.sin((yy - 0.5) * 9.0), 0.47, 1.17, 0.021, (0.19, 0.75), 21)
    for sx in (-1, 1):   # 굵은 홈에서 갈라져 바깥으로 휘는 가는 홈
        cut(lambda yy, sx=sx: sx * (0.015 + 0.016 * min(1.0, (yy - 0.52) / 0.16)), 0.53 + 0.05 * (sx > 0), 0.88 + 0.07 * (sx > 0), 0.0085, (0.12, 0.625), 23 + sx)

    # ---- 리카소(반손 잡이): 납작한 팔각 가죽 감기 + 쇠 고리 둘
    def flat_oct(yy, hw, ht):
        return [np.array((hw * c, yy, ht * s)) for c, s in
                ((1, 0.45), (0.6, 1), (-0.6, 1), (-1, 0.45), (-1, -0.45), (-0.6, -1), (0.6, -1), (1, -0.45))]
    _prism(b, "blade", [flat_oct(0.28, 0.05, 0.02), flat_oct(0.47, 0.05, 0.02)], closed_tip=False)
    for k in range(6):
        yy = 0.31 + k * 0.024
        _prism(b, "grip", [flat_oct(yy, 0.056, 0.026), flat_oct(yy + 0.018, 0.057, 0.027)], closed_tip=False)
    for yy in (0.295, 0.455):
        _prism(b, "iron", [flat_oct(yy - 0.009, 0.061, 0.03), flat_oct(yy + 0.009, 0.061, 0.03)], closed_tip=False)
    # 걸쇠(패링 돌기): 리카소 끝 양쪽, 날 쪽으로 휜 쇠 뿔
    for sx in (-1, 1):
        lug = [(sx * 0.055, 0.445), (sx * 0.15, 0.468), (sx * 0.172, 0.5), (sx * 0.16, 0.515), (sx * 0.055, 0.478)]
        if sx < 0:
            lug = list(reversed(lug))
        _slab(b, "iron", lug, -0.014, 0.014, uv_iron)

    # ---- 날밑: 가운데 막대(두껍고 각짐) → 끝에서 날 쪽으로 꺾여 넓어지는 머리
    yc = 0.245
    for sx in (-1, 1):
        # 팔: 가운데에서 바깥으로 가늘어지며 날 쪽(+Y)으로 조금 올라감
        arm = [(sx * 0.07, yc - 0.034), (sx * 0.25, yc - 0.004), (sx * 0.262, yc + 0.03), (sx * 0.07, yc + 0.036)]
        # 머리: 날 쪽으로 꺾여 뾰족해지는 갈고리(쿼터뷰에서 날밑 끝이 읽히게)
        head = [(sx * 0.24, yc - 0.008), (sx * 0.3, yc + 0.0), (sx * 0.34, yc + 0.05), (sx * 0.335, yc + 0.115),
                (sx * 0.295, yc + 0.06), (sx * 0.25, yc + 0.034)]
        if sx < 0:
            arm = list(reversed(arm))
            head = list(reversed(head))
        _slab(b, "iron", arm, -0.024, 0.024, uv_iron)
        _slab(b, "iron", head, -0.02, 0.02, uv_iron)
        # 팔 앞뒤 가운데 덧댄 등줄(두께감)
        band = [(sx * 0.09, yc - 0.012), (sx * 0.235, yc + 0.004), (sx * 0.235, yc + 0.016), (sx * 0.09, yc + 0.014)]
        if sx < 0:
            band = list(reversed(band))
        _slab(b, "iron", band, 0.024, 0.03, uv_iron)
        _slab(b, "iron", band, -0.03, -0.024, uv_iron)
    # 룬 그릇: 두꺼운 쇠 고리(아홉 모) + 앞뒤로 물고 있는 쇠 집게 넷 + 그 속에 박힌 룬 덩어리
    cy = yc + 0.022
    R, r_in = 0.106, 0.074
    k9 = [math.pi / 2 + 2 * math.pi * i / 9 for i in range(9)]
    for i in range(9):
        a0, a1 = k9[i], k9[(i + 1) % 9]
        q = [(r_in * math.cos(a0), cy + r_in * math.sin(a0)), (R * math.cos(a0), cy + R * math.sin(a0)),
             (R * math.cos(a1), cy + R * math.sin(a1)), (r_in * math.cos(a1), cy + r_in * math.sin(a1))]
        _slab(b, "iron", q, -0.040, 0.040, uv_iron)
    for a0 in (0.62, 2.45, 3.75, 5.6):
        u, v = np.array((math.cos(a0), math.sin(a0))), np.array((-math.sin(a0), math.cos(a0)))
        claw = [u * 0.108 - v * 0.018, u * 0.108 + v * 0.018, u * 0.052 + v * 0.007, u * 0.044 - v * 0.004]
        claw = [(p[0], cy + p[1]) for p in claw][::-1]
        e0, e1 = np.subtract(claw[1], claw[0]), np.subtract(claw[2], claw[1])
        if e0[0] * e1[1] - e0[1] * e1[0] < 0:
            claw = claw[::-1]
        _slab(b, "iron", claw, 0.040, 0.060, uv_iron)
        _slab(b, "iron", claw, -0.060, -0.040, uv_iron)
    rune_lump(b, (0.0, cy, 0.0), 0.070, (1.0, 1.0, 0.86), seed=11)

    # ---- 손잡이(두 손, 42cm): 가죽 + 비스듬한 감김 골 + 쇠 덧띠 + 날밑 아래 쇠 목
    _prism(b, "grip", _cyl_sections(-0.235, 0.19, 0.0195, 0.0215, n=8, steps=3), closed_tip=False)
    for k in range(11):
        yy = -0.225 + k * 0.038
        ring = _cyl_sections(yy, yy + 0.016, 0.0225, 0.0232, n=8)
        # 감김 골을 비스듬히: 위 단면을 x 쪽으로 조금 밀어 기울인다
        ring[1] = [p + np.array((0.0, 0.006 * math.cos(2 * math.pi * i / 8), 0.0)) for i, p in enumerate(ring[1])]
        _prism(b, "grip", ring, closed_tip=False)
    _prism(b, "iron", _cyl_sections(-0.02, 0.005, 0.0245, 0.0245, n=8), closed_tip=False)
    _prism(b, "iron", _cyl_sections(0.165, 0.2, 0.024, 0.032, n=8), closed_tip=False)
    # ---- 폼멜: 둥근 바퀴(앞뒤 = 날 면 방향) + 가운데 룬 돌
    yp = -0.29
    rim = [(0.055 * math.cos(2 * math.pi * i / 12), yp + 0.055 * math.sin(2 * math.pi * i / 12)) for i in range(12)]
    _slab(b, "iron", rim, -0.024, 0.024, uv_iron)
    _prism(b, "iron", _cyl_sections(-0.245, -0.232, 0.026, 0.02, n=8), closed_tip=False)
    for sz in (-1, 1):
        stone = [(0.025 * math.cos(2 * math.pi * i / 8 + math.pi / 8), yp + 0.025 * math.sin(2 * math.pi * i / 8 + math.pi / 8))
                 for i in range(8)]
        _slab(b, "stone", stone, 0.024, 0.03, uv_iron) if sz > 0 else _slab(b, "stone", stone, -0.03, -0.024, uv_iron)
    b.write(path, images)
    return b.tris()


def noise_rg(path: str, size: int = 256, seed: int = 7) -> None:
    """이어 붙여도 이음매가 없는 잡음 그림. R = 땅 두 질감 섞는 무늬, G = 넓은 밝기 얼룩.
    흰 잡음을 주파수 공간에서 1/f^b로 거르면 주기 경계가 저절로 맞아 타일이 된다."""
    import numpy as np
    from PIL import Image
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(size)[:, None] ** 2 + np.fft.fftfreq(size)[None, :] ** 2
    f[0, 0] = 1.0
    chans = []
    for beta in (1.6, 2.2):
        spec = np.fft.fft2(rng.standard_normal((size, size))) / f ** (beta / 2)
        spec[0, 0] = 0.0
        n = np.real(np.fft.ifft2(spec))
        n = (n - n.mean()) / n.std()   # 평균 0.5·표준편차 0.17 = 땅 셰이더 섞기 문턱(0.62~0.78)에 맞춘 대비
        chans.append((np.clip(0.5 + n * 0.17, 0, 1) * 255).astype(np.uint8))
    chans.append(np.zeros((size, size), np.uint8))
    Image.fromarray(np.stack(chans, -1)).save(path)


# ------------------------------------------------------------------ 주인공 덧장비(g1.3.52)

def _grid(b: Builder, mat: str, f, nu: int, nv: int, uv=(1.0, 1.0), flip: bool = False):
    """매개 곡면 f(u, v) → 점(u, v ∈ 0~1)을 (nu+1)×(nv+1) 격자로 — 법선은 이웃 점 차분(매끈한 음영)."""
    P = [[np.asarray(f(i / nu, j / nv), dtype=np.float64) for j in range(nv + 1)] for i in range(nu + 1)]
    ids = [[0] * (nv + 1) for _ in range(nu + 1)]
    for i in range(nu + 1):
        for j in range(nv + 1):
            du = P[min(i + 1, nu)][j] - P[max(i - 1, 0)][j]
            dv = P[i][min(j + 1, nv)] - P[i][max(j - 1, 0)]
            n = np.cross(du, dv)
            ln = np.linalg.norm(n)
            n = n / ln if ln > 1e-12 else np.array((0.0, 1.0, 0.0))
            if flip:
                n = -n
            ids[i][j] = b.vert(mat, P[i][j], n, (i / nu * uv[0], j / nv * uv[1]))
    for i in range(nu):
        for j in range(nv):
            a, c, d, e = ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]
            if flip:
                b.tri(mat, a, d, c)
                b.tri(mat, a, e, d)
            else:
                b.tri(mat, a, c, d)
                b.tri(mat, a, d, e)


def _shell(b: Builder, mat: str, f, nu: int, nv: int, thick: float, uv=(1.0, 1.0), rim_mat: str | None = None):
    """두께 있는 판: 바깥 곡면 f, 안쪽 = 법선 반대로 thick만큼, 네 가장자리를 띠로 막는다."""
    def normal(u, v):
        e = 1e-3
        p = np.asarray(f(u, v))
        du = np.asarray(f(min(u + e, 1), v)) - np.asarray(f(max(u - e, 0), v))
        dv = np.asarray(f(u, min(v + e, 1))) - np.asarray(f(u, max(v - e, 0)))
        n = np.cross(du, dv)
        return p, n / (np.linalg.norm(n) + 1e-12)

    def inner(u, v):
        p, n = normal(u, v)
        return p - n * thick
    _grid(b, mat, f, nu, nv, uv)
    _grid(b, mat, inner, nu, nv, uv, flip=True)
    rm = rim_mat or mat
    for side in range(4):
        pts = []
        for k in range((nu if side % 2 == 0 else nv) + 1):
            t = k / (nu if side % 2 == 0 else nv)
            u, v = [(t, 0.0), (1.0, t), (1 - t, 1.0), (0.0, 1 - t)][side]
            pts.append((np.asarray(f(u, v)), inner(u, v)))
        for (o0, i0), (o1, i1) in zip(pts, pts[1:]):
            b.flat_tri(rm, o0, i0, o1)
            b.flat_tri(rm, o1, i0, i1)


def _rivet(b: Builder, mat: str, p, n, r: float = 0.009):
    """둥근 못 머리(작은 팔각 뿔)."""
    n = np.asarray(n, dtype=np.float64)
    n /= np.linalg.norm(n)
    a = np.cross(n, (0.0, 1.0, 0.0) if abs(n[1]) < 0.9 else (1.0, 0.0, 0.0))
    a /= np.linalg.norm(a)
    c = np.cross(n, a)
    top = np.asarray(p) + n * r * 0.7
    ring = [np.asarray(p) + (a * math.cos(k * math.pi / 4) + c * math.sin(k * math.pi / 4)) * r for k in range(8)]
    for k in range(8):
        b.flat_tri(mat, ring[k], ring[(k + 1) % 8], top)


def hero_gear(out_dir: str) -> dict[str, int]:
    """광전사 덧장비(아트 규칙 3-1: 넓은 역삼각형 · 주워 입은 강철 조각 · 룬 함). 성훈 님 12-16 13:27 「주인공 생김새 너무 별로」.
    쉬는 자세(T자) 뼈대 공간에서 짓는다(위 +Y, 앞 +Z, 왼쪽 +X) — 게임이 뼈에 붙이며 쉬는 자세 역행렬을 곱한다.
    - pauldron_l: 왼 어깨 큰 강철 어깨받이(겹친 판 3장 + 덮개 + 못) — 위에서 볼 때 어깨가 넓어 보이게.
    - pauldron_r: 오른(칼 쥔) 어깨 가죽 어깨받이 2장 + 쇠 테.
    (어깨 털가죽은 몸에 이미 있다 → 질감을 잿빛 늑대 털로 바꿈, hero_tex.fur)
    - runebox: 왼 허리에 찬 룬 함(쇠 함 + 호박빛 룬 창 + 사슬)."""
    tex = {"iron_diff": "../textures/hero_iron_diff.jpg", "fur_diff": "../textures/hero_fur_diff.jpg",
           "fur_nor": "../textures/hero_fur_nor.jpg"}
    out = {}
    rng = random.Random(23)

    def mats(b):
        b.material("hero_iron", {"color": (0.92, 0.9, 0.88), "metal": 0.85, "rough": 0.45, "diff": "iron_diff"})
        b.material("gear_leather", {"color": (0.2, 0.13, 0.085), "metal": 0.0, "rough": 0.8})
        b.material("gear_fur", {"color": (0.74, 0.7, 0.66), "metal": 0.0, "rough": 1.0, "diff": "fur_diff", "nor": "fur_nor"})
        b.material("rune", {"color": (1.0, 0.62, 0.25), "metal": 0.0, "rough": 0.4, "emit": (1.0, 0.46, 0.12),
                            "emit_power": 1.25})

    # ---- 어깨받이: 팔 축(+X 쪽으로 뻗음)을 감싸는 부분 원통 판. 아래로 조금 처지게 축을 기울인다.
    def pauldron(side: int, plates: list, mat: str, path: str, rune_plate: int = -1):
        b = Builder()
        mats(b)
        jx, jy, jz = 0.19 * side, 1.456, -0.065
        droop = math.radians(22)
        for (x0, x1, r, lift, a0, a1) in plates:
            def f(u, v, x0=x0, x1=x1, r=r, lift=lift, a0=a0, a1=a1):
                x = x0 + (x1 - x0) * u
                ang = math.radians(a0 + (a1 - a0) * v)          # 0 = 위, + = 뒤
                rr = r * (1.0 + 0.12 * math.sin(math.pi * u)) * (1.0 - 0.1 * abs(math.sin(ang)))
                y = math.cos(ang) * rr + lift
                z = -math.sin(ang) * rr * 1.05
                # 처짐: 바깥(x)으로 갈수록 내려감
                yy = y - math.tan(droop) * x
                return (jx + side * x, jy + yy, jz + z)
            _shell(b, mat, f, 6, 12, 0.007, uv=(1.0, 2.0), rim_mat="hero_iron")
            if plates.index((x0, x1, r, lift, a0, a1)) == rune_plate:
                # 바깥 판 위쪽에 새긴 룬 두 자(호박빛) — 위에서 보이는 어깨 위 빛점
                def at(u, v, f=f):
                    p0 = np.asarray(f(u, v))
                    du = np.asarray(f(min(u + 1e-3, 1), v)) - np.asarray(f(max(u - 1e-3, 0), v))
                    dv = np.asarray(f(u, min(v + 1e-3, 1))) - np.asarray(f(u, max(v - 1e-3, 0)))
                    n = np.cross(du, dv)
                    return p0 + n / (np.linalg.norm(n) + 1e-12) * 0.0018
                for gi, (gu, gv) in enumerate(((0.5, 0.36), (0.5, 0.58))):
                    for (a_, b_) in _GLYPHS[(gi * 3 + 1) % len(_GLYPHS)]:
                        # 글자 칸: u 0.5폭 × v 0.16폭(판 위쪽 앞~뒤)
                        ua, va = gu + (a_[1] - 0.5) * 0.55, gv + (a_[0] - 0.5) * 0.14
                        ub, vb = gu + (b_[1] - 0.5) * 0.55, gv + (b_[0] - 0.5) * 0.14
                        pa, pb = at(ua, va), at(ub, vb)
                        d = pb - pa
                        nrm = at(ua, va) - np.asarray(f(ua, va))
                        side_v = np.cross(d, nrm)
                        side_v = side_v / (np.linalg.norm(side_v) + 1e-12) * 0.0035
                        q = [pa - side_v, pb - side_v, pb + side_v, pa + side_v]
                        b.flat_tri("rune", q[0], q[1], q[2])
                        b.flat_tri("rune", q[0], q[2], q[3])
                        b.flat_tri("rune", q[0], q[2], q[1])
                        b.flat_tri("rune", q[0], q[3], q[2])
            # 판 아래 끝 못(앞·위·뒤)
            for v in (0.12, 0.5, 0.88):
                p = np.asarray(f(0.85, v))
                n = p - np.array((p[0], jy + lift - math.tan(droop) * (abs(p[0] - jx)), jz))
                _rivet(b, "hero_iron", p, n, 0.008)
        b.write(path, tex)
        return b.tris()

    gdir = out_dir
    os.makedirs(gdir, exist_ok=True)
    # (x0, x1, 반지름, 들림, 앞 각, 뒤 각) — 안쪽(목 쪽) 덮개부터 바깥 판 순서. 바깥 판이 겹쳐 아래로 내려온다.
    out["pauldron_l"] = pauldron(1, [(-0.04, 0.09, 0.118, 0.035, -105, 115), (0.06, 0.15, 0.128, 0.0, -100, 110),
                                     (0.12, 0.21, 0.122, -0.022, -95, 105), (0.18, 0.26, 0.112, -0.04, -88, 98)],
                                 "hero_iron", os.path.join(gdir, "pauldron_l.glb"), rune_plate=1)
    out["pauldron_r"] = pauldron(-1, [(0.0, 0.1, 0.108, 0.02, -95, 105), (0.08, 0.18, 0.11, -0.012, -88, 98)],
                                 "gear_leather", os.path.join(gdir, "pauldron_r.glb"))

    # ---- 룬 함(왼 허리): 쇠 함 + 바깥 면 마름모 룬 창 + 위 고리 + 사슬 두 줄
    b = Builder()
    mats(b)
    bx, by, bz = 0.21, 0.9, 0.03
    hx, hy, hz = 0.038, 0.07, 0.075
    _box(b, "hero_iron", (bx, by, bz), (hx * 2, hy * 2, hz * 2))
    _box(b, "hero_iron", (bx, by + hy + 0.006, bz), (hx * 2 + 0.012, 0.012, hz * 2 + 0.012))   # 뚜껑
    _box(b, "hero_iron", (bx, by - hy - 0.004, bz), (hx * 2 + 0.008, 0.008, hz * 2 + 0.008))   # 밑판
    win = [(by + 0.038, bz), (by, bz + 0.03), (by - 0.038, bz), (by, bz - 0.03)]
    for i in range(4):
        (y0, z0), (y1, z1) = win[i], win[(i + 1) % 4]
        b.flat_tri("rune", (bx + hx + 0.004, by, bz), (bx + hx + 0.002, y0, z0), (bx + hx + 0.002, y1, z1))
    for sz in (-1, 1):   # 위 창(위에서 보이게)
        pass
    top = [(bz + 0.03, bx), (bz, bx + 0.018), (bz - 0.03, bx), (bz, bx - 0.018)]
    for i in range(4):
        (z0, x0), (z1, x1) = top[i], top[(i + 1) % 4]
        b.flat_tri("rune", (bx, by + hy + 0.014, bz), (x1, by + hy + 0.013, z1), (x0, by + hy + 0.013, z0))
    for sz in (-1, 1):   # 사슬: 작은 고리 네 개씩 허리띠 쪽으로
        for k in range(4):
            yy = by + hy + 0.02 + k * 0.018
            zz = bz + sz * 0.04
            ring = [np.array((bx - 0.004 * k + 0.009 * math.cos(t * math.pi / 3), yy + 0.009 * math.sin(t * math.pi / 3), zz))
                    for t in range(6)]
            ring = ring if k % 2 == 0 else [np.array((p[0], p[1], zz + (p[0] - bx + 0.004 * k))) for p in ring]
            _tube(b, "hero_iron", ring + [ring[0]], [0.0025] * 7, 4, 0.0, cap=False)
    b.write(os.path.join(gdir, "runebox.glb"), tex)
    out["runebox"] = b.tris()
    return out
