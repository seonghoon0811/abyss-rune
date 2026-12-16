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


def greatsword(path: str, images: dict[str, str] | None = None) -> int:
    """손잡이 가운데가 원점, 날은 +Y. 전체 약 1.82m(날 1.28m) — 두 손 대검.
    g1.3.36: 날 폭 10cm → 17.6cm·두께 2.2cm → 3.6cm, 날밑 폭 52cm → 66cm(쿼터뷰 화면에서 실제 폭의 대검은
    가는 막대로 보였다 — 성훈 님 12-16 09:48 「검을 잡고 있는 모습이 바보같다」. 참고작 대검처럼 과장한 폭).
    날: 가운데 홈(풀러)이 날 길이 2/3까지, 날밑 위는 날을 세우지 않은 리카소 + 양쪽 걸쇠(패링 돌기).
    날밑: 끝이 날 쪽으로 살짝 휜 두 갈래 + 끝 마디. 가운데 = 룬 함(아트 규칙 3-1): 팔각 쇠 함 앞뒤의 마름모 창으로
    안에 담긴 룬이 보인다(처음은 잿불 금, 계열 색은 게임이 바꾼다). 손잡이는 감은 가죽 + 배 모양 폼멜."""
    b = Builder()
    b.material("blade", {"color": (0.7, 0.69, 0.68), "metal": 1.0, "rough": 1.0, "diff": "blade_diff", "arm": "blade_arm"})   # g1.3.36: 넓어진 날이 하늘빛을 크게 받아 하얗게 떠서 낡은 쇳빛으로 낮춤
    b.material("rune", {"color": (0.95, 0.77, 0.43), "metal": 0.0, "rough": 0.4, "emit": (1.0, 0.76, 0.4),
                        "emit_power": 1.3})
    b.material("iron", {"color": (0.85, 0.83, 0.8), "metal": 0.85, "rough": 0.5, "diff": "iron_diff"})
    b.material("grip", {"color": (0.15, 0.1, 0.075), "metal": 0.0, "rough": 0.8})
    y_r0, y_r1, y_b0, y_tip = 0.29, 0.43, 0.47, 1.57

    def uv_blade(p):
        return (float(0.5 + p[0] / 0.2), float((p[1] - y_r0) / (y_tip - y_r0)))

    def uv_iron(p):
        return (float(p[0] * 4 + 0.5), float(p[1] * 4 + p[2] * 4))

    # 날: 리카소(좁고 두꺼운 네모에 가까움) → 걸쇠 → 날 몸통(홈) → 끝으로 모임
    secs = [_blade_section(y_r0, 0.05, 0.02, 0.0, 0.96), _blade_section(y_r1, 0.05, 0.02, 0.0, 0.96),
            _blade_section(y_b0, 0.088, 0.018, 0.006), _blade_section(0.85, 0.086, 0.0175, 0.006),
            _blade_section(1.12, 0.081, 0.016, 0.0045), _blade_section(1.3, 0.07, 0.014, 0.0),
            _blade_section(1.47, 0.042, 0.011, 0.0)]
    tip = [np.array((0.0, y_tip, 0.0))] * len(secs[0])
    _loft(b, "blade", secs + [tip], uv_blade)
    # 걸쇠(패링 돌기): 리카소 끝 양쪽으로 짧게 뻗은 쇠 가시
    for sx in (-1, 1):
        lug = [(sx * 0.045, y_r1 - 0.05), (sx * 0.115, y_r1 - 0.022), (sx * 0.125, y_r1 + 0.006), (sx * 0.045, y_r1 + 0.012)]
        if sx < 0:
            lug = list(reversed(lug))
        _slab(b, "iron", lug, -0.013, 0.013, uv_iron)
    # 날밑: 가운데에서 양쪽으로, 끝이 날 쪽(+Y)으로 휘고 끝 마디가 있는 관
    for sx in (-1, 1):
        pts = [np.array((sx * x, 0.245 + 0.11 * (x / 0.33) ** 2.2, 0.0)) for x in (0.05, 0.11, 0.17, 0.235, 0.285, 0.315, 0.33)]
        radii = [0.026, 0.023, 0.02, 0.019, 0.025, 0.026, 0.014]
        _tube(b, "iron", pts, radii, 8, 0.0, cap=True)
    # 룬 함: 팔각 쇠 함(두께 = z) + 앞뒤 마름모 창 테두리 + 그 안의 룬
    oct_pts = [(0.068 * math.cos(math.pi / 8 + i * math.pi / 4), 0.255 + 0.075 * math.sin(math.pi / 8 + i * math.pi / 4))
               for i in range(8)]
    _slab(b, "iron", oct_pts, -0.036, 0.036, uv_iron)
    for sz in (-1, 1):
        outer = [(0.0, 0.255 + 0.058), (0.04, 0.255), (0.0, 0.255 - 0.058), (-0.04, 0.255)]
        inner = [(0.0, 0.255 + 0.043), (0.028, 0.255), (0.0, 0.255 - 0.043), (-0.028, 0.255)]
        for i in range(4):  # 창 테두리(돋은 쇠)
            q = [outer[i], outer[(i + 1) % 4], inner[(i + 1) % 4], inner[i]]
            pts3 = [np.array((x, y, sz * 0.042)) for x, y in q]
            if sz < 0:
                pts3 = list(reversed(pts3))
            b.flat_tri("iron", pts3[0], pts3[1], pts3[2], tuple(uv_iron(p) for p in pts3[:3]))
            b.flat_tri("iron", pts3[0], pts3[2], pts3[3], tuple(uv_iron(p) for p in (pts3[0], pts3[2], pts3[3])))
            for (x0, y0), (x1, y1) in ((outer[i], outer[(i + 1) % 4]), (inner[(i + 1) % 4], inner[i])):
                w = [np.array((x0, y0, sz * 0.036)), np.array((x1, y1, sz * 0.036)), np.array((x1, y1, sz * 0.042)),
                     np.array((x0, y0, sz * 0.042))]
                if sz < 0:
                    w = list(reversed(w))
                b.flat_tri("iron", w[0], w[1], w[2], tuple(uv_iron(p) for p in w[:3]))
                b.flat_tri("iron", w[0], w[2], w[3], tuple(uv_iron(p) for p in (w[0], w[2], w[3])))
        rune = [np.array((x, y, sz * 0.038)) for x, y in inner]
        cen = np.array((0.0, 0.255, sz * 0.04))  # 살짝 볼록한 룬 돌
        for i in range(4):
            tri = (cen, rune[i], rune[(i + 1) % 4]) if sz > 0 else (cen, rune[(i + 1) % 4], rune[i])
            b.flat_tri("rune", *tri)
    # 손잡이(두 손) + 감은 가죽 띠 + 날밑 아래 쇠 고리
    _prism(b, "grip", _cyl_sections(-0.2, 0.19, 0.0185, 0.021, n=8, steps=3), closed_tip=False)
    for k in range(9):
        yy = -0.185 + k * 0.042
        _prism(b, "grip", _cyl_sections(yy, yy + 0.014, 0.0215, 0.0225, n=8), closed_tip=False)
    _prism(b, "iron", _cyl_sections(0.17, 0.2, 0.024, 0.03, n=8), closed_tip=False)
    # 폼멜(배 모양 팔각)
    pom = []
    for yy, r in ((-0.2, 0.02), (-0.215, 0.03), (-0.24, 0.037), (-0.265, 0.034), (-0.285, 0.024), (-0.297, 0.012)):
        pom.append([np.array((math.cos(2 * math.pi * i / 8 + math.pi / 8) * r, yy,
                              math.sin(2 * math.pi * i / 8 + math.pi / 8) * r)) for i in range(8)])
    _prism(b, "iron", pom, closed_tip=False)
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
