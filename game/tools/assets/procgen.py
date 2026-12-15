"""직접 만드는 모델: 마른 나무(가지가 갈라지는 관 모양 + 나무껍질 질감), 대검.

태양이 없는 세계라 잎 없는 마른 나무가 기본. 씨앗(seed)이 같으면 늘 같은 나무가 나온다.
"""
from __future__ import annotations

import math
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
        for mi, (name, part) in enumerate(self.parts.items()):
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


def _branch(b: Builder, rng: random.Random, start, d, length, r0, depth, sides):
    segs = max(3, int(length / 0.45))
    pts = [np.asarray(start, dtype=np.float64)]
    radii = [r0]
    cur = np.asarray(d, dtype=np.float64)
    r_end = r0 * (0.18 if depth == 0 else 0.35)
    for k in range(1, segs + 1):
        cur = _bend(rng, cur, 0.32 if depth else 0.12, 0.05 if depth < 2 else -0.04)
        pts.append(pts[-1] + cur * (length / segs))
        t = k / segs
        radii.append(r0 + (r_end - r0) * t ** 0.8)
    _tube(b, "bark", pts, radii, sides, rng.random(), cap=True)
    if depth >= 3 or r0 < 0.03:
        return
    kids = rng.randint(2, 3) if depth else rng.randint(3, 5)
    for c in range(kids):
        t = rng.uniform(0.35, 0.92) if depth else rng.uniform(0.45, 0.9)
        k = min(len(pts) - 2, int(t * segs))
        base = pts[k]
        rad = radii[k] * rng.uniform(0.55, 0.72)
        axis = pts[k + 1] - pts[k]
        axis /= np.linalg.norm(axis)
        side, up = _frame(axis, None)
        ang = rng.uniform(0, 2 * math.pi) + c * 2.1
        out = side * math.cos(ang) + up * math.sin(ang)
        tilt = math.radians(rng.uniform(30, 62))
        nd = axis * math.cos(tilt) + out * math.sin(tilt)
        nd = nd / np.linalg.norm(nd)
        _branch(b, rng, base, nd, length * rng.uniform(0.45, 0.65), rad, depth + 1, max(4, sides - 1))


def dead_tree(path: str, seed: int, bark: dict[str, str], height: float = 6.0) -> int:
    rng = random.Random(seed)
    b = Builder()
    b.material("bark", {"color": (0.62, 0.6, 0.58), "rough": 1.0, "metal": 0.0, "diff": "bark_diff", "nor": "bark_nor",
                        "arm": "bark_arm"})
    lean = np.array([rng.uniform(-0.15, 0.15), 1.0, rng.uniform(-0.15, 0.15)])
    trunk_r = 0.24 + height * 0.018
    _branch(b, rng, (0, -0.15, 0), lean / np.linalg.norm(lean), height * 0.62, trunk_r, 0, 8)
    # 뿌리 그루: 밑동에서 바깥·아래로 짧게
    for k in range(4):
        ang = k * math.pi / 2 + rng.uniform(-0.4, 0.4)
        d = np.array([math.cos(ang), -0.35, math.sin(ang)])
        pts = [np.array([0.0, 0.35, 0.0]), np.array([0, 0.35, 0]) + d * 0.5, np.array([0, 0.35, 0]) + d * 1.0]
        pts[2][1] = -0.12
        _tube(b, "bark", pts, [trunk_r * 0.7, trunk_r * 0.45, trunk_r * 0.2], 5, 0.0, cap=True)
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


def greatsword(path: str) -> int:
    """손잡이 가운데가 원점, 날은 +Y. 전체 약 1.62m(날 1.18m).
    아트 규칙 3-1 광전사: 룬 그릇 = 대검 코등이(날밑 가운데)의 쇠 함. 안에 담긴 룬이 계열 색으로 빛난다(처음은 잿불 금)."""
    b = Builder()
    b.material("blade", {"color": (0.56, 0.57, 0.6), "metal": 0.95, "rough": 0.32})
    b.material("rune", {"color": (0.95, 0.75, 0.42), "metal": 0.0, "rough": 0.4, "emit": (1.0, 0.72, 0.36),
                        "emit_power": 3.0})
    b.material("iron", {"color": (0.22, 0.2, 0.19), "metal": 0.9, "rough": 0.55})
    b.material("grip", {"color": (0.16, 0.1, 0.07), "metal": 0.0, "rough": 0.85})
    # 날: 밑동(리카소) → 날 몸통 → 끝
    y0, y_body, y_taper, y_tip = 0.24, 0.34, 1.26, 1.52
    blade = [_ring(y0, 0.045, 0.012), _ring(y_body, 0.05, 0.011), _ring(0.8, 0.047, 0.01),
             _ring(y_taper, 0.042, 0.009)]
    tip = [np.array((0.0, y_tip, 0.0))] * 6
    _prism(b, "blade", blade + [tip], closed_tip=True)
    # 날밑(가드): 양쪽으로 뻗은 쇠막대 + 가운데 덩어리
    _box(b, "iron", (0, 0.2, 0), (0.42, 0.05, 0.06))
    # 룬 함: 쇠 틀(위판 + 네 모서리 기둥) 안에 빛나는 룬 덩어리 — 앞뒤로 빛이 보인다
    _box(b, "rune", (0, 0.245, 0), (0.07, 0.07, 0.084))
    _box(b, "iron", (0, 0.287, 0), (0.11, 0.016, 0.09))
    for cx in (-0.047, 0.047):
        for cz in (-0.037, 0.037):
            _box(b, "iron", (cx, 0.245, cz), (0.016, 0.084, 0.016))
    for sx in (-1, 1):
        _box(b, "iron", (sx * 0.22, 0.215, 0), (0.05, 0.08, 0.07))
    # 손잡이(두 손) + 감은 띠
    _prism(b, "grip", _cyl_sections(-0.2, 0.175, 0.018, 0.02, n=7, steps=3), closed_tip=False)
    for k in range(5):
        yy = -0.16 + k * 0.075
        _prism(b, "grip", _cyl_sections(yy, yy + 0.018, 0.022, 0.022, n=7), closed_tip=False)
    # 자루 끝(폼멜)
    _prism(b, "iron", _cyl_sections(-0.28, -0.2, 0.026, 0.034, n=8, steps=2), closed_tip=False)
    _prism(b, "iron", _cyl_sections(-0.3, -0.28, 0.018, 0.026, n=8), closed_tip=False)
    b.write(path)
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
