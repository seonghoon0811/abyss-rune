"""무기에 박는 룬(12-24): 열두 룬 그림과 같은 조각을 구운 덩어리(tools/ui/rune/rune_kit.py BAKE=1)와, 날에 실제로 파인 홈.

- 덩어리 = data/<id>.npz(점·법선·UV·면) + assets/weapons/textures/rune_<id>_{diff,emit,nor}.jpg
- 홈 = 높이 그림 하나에서 형태(가운데 홈의 벽과 바닥)·법선 그림·그을음·바닥 빛을 모두 뽑는다. 빛은 바닥에만 있고 그릇에서 멀수록 식는다.
재질 이름은 "rune"으로 시작한다(CharacterModel._own_rune_mat가 기술 때 밝힘).
"""
from __future__ import annotations

import math
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.normpath(os.path.join(HERE, "../../assets/weapons/textures"))
## 불빛 차례: 식은 잿불 → 주황 → 금 → 흰빛(rune_kit.py FIRE와 같은 흐름, 선형 색)
FIRE = ((0.0, (0.0, 0.0, 0.0)), (0.25, (0.20, 0.018, 0.002)), (0.5, (0.75, 0.13, 0.012)), (0.75, (1.0, 0.36, 0.05)), (1.0, (1.0, 0.70, 0.30)))


def rune_material(rid: str, power: float = 2.4) -> dict:
    # 바탕을 낮추고 거칠게: 고급 그리기(윈도우판)에서 돌 껍질의 잔 모서리가 은빛으로 번들거려 속불이 묻혔다(12-24)
    return {"color": (0.45, 0.43, 0.41), "metal": 0.0, "rough": 0.95, "diff": f"rune_{rid}_diff", "nor": f"rune_{rid}_nor",
            "emit": (1.0, 1.0, 1.0), "emit_tex": f"rune_{rid}_emit", "emit_power": power}


def images(*names: str) -> dict[str, str]:
    return {f"rune_{n}_{k}": f"textures/rune_{n}_{k}.jpg" for n in names for k in ("diff", "emit", "nor")}


def lump(b, mat: str, rid: str, at, scale: float, rot=None, squash=(1.0, 1.0, 1.0)) -> None:
    """구운 룬을 at에. scale = 룬 한 칸(가운데~끝 약 1)의 m, rot = 3×3 돌림."""
    d = np.load(os.path.join(HERE, "data", f"rune_{rid}.npz"))
    r = np.eye(3) if rot is None else np.asarray(rot, float)
    v, n = d["v"].astype(float), d["n"].astype(float)
    v = v - (v.min(0) + v.max(0)) / 2
    sq = np.asarray(squash, float)
    v = (v * sq * scale) @ r.T + np.asarray(at, float)
    n = (n / sq) @ r.T
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    ids = [b.vert(mat, p, q, (float(t[0]), float(t[1]))) for p, q, t in zip(v, n, d["uv"])]
    for t in d["f"]:
        b.tri(mat, ids[t[0]], ids[t[1]], ids[t[2]])


def turn(axis: str, deg: float) -> np.ndarray:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array({"x": ((1, 0, 0), (0, c, -s), (0, s, c)), "y": ((c, 0, s), (0, 1, 0), (-s, 0, c)), "z": ((c, -s, 0), (s, c, 0), (0, 0, 1))}[axis])


def _noise(shape, cell: float, seed: int) -> np.ndarray:
    a = np.random.default_rng(seed).uniform(0, 1, (int(shape[0] / cell) + 3, int(shape[1] / cell) + 3))
    return np.clip(zoom(a, cell, order=3)[: shape[0], : shape[1]], 0, 1)


def _path(xx, yy, pts, w0: float, w1: float) -> tuple[np.ndarray, np.ndarray]:
    """꺾인 길까지의 거리 ÷ 그 자리 반폭, 그 자리 반폭."""
    ln = [math.dist(p, q) for p, q in zip(pts, pts[1:])]
    tot, acc = sum(ln), 0.0
    best, wid = np.full(xx.shape, 99.0), np.full(xx.shape, w0)
    for (x0, y0), (x1, y1), l in zip(pts, pts[1:], ln):
        t = np.clip(((xx - x0) * (x1 - x0) + (yy - y0) * (y1 - y0)) / (l * l), 0, 1)
        w = w0 + (w1 - w0) * (acc + t * l) / tot
        r = np.hypot(xx - x0 - t * (x1 - x0), yy - y0 - t * (y1 - y0)) / w
        best, wid = np.where(r < best, r, best), np.where(r < best, w, wid)
        acc += l
    return best, wid


class BladeGroove:
    """대검 날 가운데 판(폭 2·HALF, 높이 Y0~Y1)의 룬 홈."""
    HALF, Y0, Y1, DEEP = 0.042, 0.47, 1.24, 0.0095
    MAIN = [(0.0, 0.40), (0.003, 0.55), (-0.005, 0.66), (0.004, 0.80), (-0.003, 0.92), (0.002, 1.04), (-0.001, 1.15)]
    SIDE = [[(-0.004, 0.64), (-0.018, 0.70), (-0.021, 0.79), (-0.017, 0.86)], [(0.003, 0.73), (0.019, 0.80), (0.020, 0.90), (0.016, 0.96)],
            [(-0.002, 0.90), (-0.014, 0.95), (-0.015, 1.02)], [(0.002, 0.52), (0.018, 0.56), (0.022, 0.64)], [(-0.001, 0.50), (-0.020, 0.53), (-0.026, 0.60)]]

    def __init__(self, px=(256, 2048)):
        w, h = px
        self.px = px
        xs, ys = np.linspace(-self.HALF, self.HALF, w), np.linspace(self.Y0, self.Y1, h)
        xx, yy = np.meshgrid(xs, ys)
        wob = (_noise((h, w), 26, 3) - 0.5) * 0.004 + (_noise((h, w), 9, 4) - 0.5) * 0.0018     # 깨진 가장자리
        r, wd = _path(xx + wob, yy + wob, self.MAIN, 0.0165, 0.0022)
        dep = np.clip((1 - r) * 2.0, 0, 1) * np.minimum(wd / 0.011, 1) * self.DEEP
        floor = np.clip(((1 - r) * 2.0 - 0.85) / 0.55, 0, 1)
        for k, pts in enumerate(self.SIDE):
            r2, w2 = _path(xx + wob, yy + wob, pts, 0.0052 if k < 3 else 0.0045, 0.0011)
            d2 = np.clip((1 - r2) * 2.0, 0, 1) * w2 * 0.85
            floor = np.maximum(floor, np.clip(((1 - r2) * 2.0 - 0.7) / 0.6, 0, 1) * 0.85)
            dep = np.maximum(dep, d2)
        self.dep, self.floor, self.xs, self.ys = gaussian_filter(dep, 0.8), np.clip(floor, 0, 1), xs, ys

    def depth_at(self, x: float, y: float) -> float:
        i = int(round((y - self.Y0) / (self.Y1 - self.Y0) * (self.px[1] - 1)))
        j = int(round((x + self.HALF) / (2 * self.HALF) * (self.px[0] - 1)))
        return float(self.dep[np.clip(i, 0, self.px[1] - 1), np.clip(j, 0, self.px[0] - 1)])

    def main_x(self, y: float) -> tuple[float, float]:
        p = np.array(self.MAIN)
        u = (min(y, p[-1, 1]) - p[0, 1]) / (p[-1, 1] - p[0, 1])
        return float(np.interp(y, p[:, 1], p[:, 0])), 0.0165 + (0.0022 - 0.0165) * u

    def textures(self, blade_diff: str) -> None:
        w, h = self.px
        shape = (h, w)
        sx, sy = 2 * self.HALF / w, (self.Y1 - self.Y0) / h
        n1, n2 = _noise(shape, 40, 7), _noise(shape, 11, 8)
        chip = gaussian_filter(np.random.default_rng(9).normal(0, 1, shape), 1.6)
        rough = self.dep + chip * 0.00035 * np.clip(self.dep / 0.002, 0.10, 1)
        gx, gy = np.gradient(-rough, axis=1) / sx, np.gradient(-rough, axis=0) / sy
        nn = np.stack([-gx, -gy, np.ones(shape)], -1)
        nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
        bd = Image.open(blade_diff).convert("RGB")      # 판 둘레의 쇠와 이어지게 날 그림의 같은 자리를 가져옴
        bw, bh = bd.size
        u0, u1 = 0.5 - self.HALF / 0.22, 0.5 + self.HALF / 0.22
        v0, v1 = (self.Y0 - 0.29) / 1.4, (self.Y1 - 0.29) / 1.4
        base = np.asarray(bd.crop((int(u0 * bw), int(v0 * bh), int(u1 * bw), int(v1 * bh))).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255
        base = base ** 2.2 * 0.36
        near = gaussian_filter((self.dep > 0.0004).astype(np.float32), 9)
        soot = np.clip(near * 1.5 - 0.25 + (n2 - 0.5) * 0.5, 0, 1) * np.clip(1.35 - np.linspace(0, 1, h)[:, None] * 0.9, 0, 1)
        lip = np.clip(gaussian_filter((self.dep > 0.0006).astype(np.float32), 1.6) * (self.dep < 0.0012) * 1.9, 0, 1) * (0.35 + 0.65 * n2)
        inside = np.clip(self.dep / 0.0022, 0, 1)
        dark = np.array((0.030, 0.026, 0.023)) * (0.6 + 0.8 * n2[..., None])
        base = base * (1 - 0.72 * soot[..., None])
        base = base * (1 - inside[..., None]) + dark * inside[..., None]
        base = base * (1 - 0.6 * lip[..., None]) + np.array((0.30, 0.285, 0.27)) * 0.6 * lip[..., None]
        metal = (0.9 * (1 - inside)) * (1 - 0.5 * soot)
        rgh = 0.52 + 0.3 * np.maximum(soot, inside) - 0.12 * lip
        # 빛: 바닥에만. 녹은 자리와 굳은 껍질이 섞이고(blot), 그릇에서 멀수록 식어 0.62쯤에서 꺼진다
        far = np.linspace(0, 1, h)[:, None]
        cool = np.clip(0.98 - far * 1.55 + (n1 - 0.5) * 0.35, 0, 1)
        blot = np.clip((0.65 * n1 + 0.35 * n2 - 0.24) * 2.6, 0.18, 1)
        heat = np.clip(self.floor, 0, 1) ** 2.4 * blot * cool
        glow = np.stack([np.interp(heat, [k for k, _ in FIRE], [c[i] for _, c in FIRE]) for i in range(3)], -1)
        spill = gaussian_filter(heat, 8) * inside * 0.75       # 벽에 번진 빛
        glow = glow + spill[..., None] * np.array((0.55, 0.12, 0.018))
        enc = lambda a: (np.clip(np.clip(a, 0, 1) ** (1 / 2.2), 0, 1) * 255).astype(np.uint8)
        ones = np.ones(shape)
        for k, a in (("diff", enc(base)), ("emit", enc(glow)), ("nor", ((nn * 0.5 + 0.5) * 255).astype(np.uint8)),
                     ("arm", (np.clip(np.stack([ones, rgh, metal], -1), 0, 1) * 255).astype(np.uint8))):
            Image.fromarray(a).save(os.path.join(TEX, f"rune_blade_{k}.jpg"), quality=93)

    def build(self, b, mat: str, z_at, rows: int = 46) -> None:
        """z_at(y) = 홈이 없을 때 판의 높이(반두께). 앞뒤 두 면.
        판 가장자리는 날의 면 밑으로 조금 들어가고, 뒤에 받침을 댄다: 비스듬히 보면 판과 날 사이 틈으로 뒤 땅이 비쳤다(12-24)."""
        lap, end = 0.0025, 0.008
        for sz in (1, -1):
            grid = []
            for i in range(rows + 1):
                y = self.Y0 + (self.Y1 - self.Y0) * i / rows
                c, w = self.main_x(y)
                w = max(w, 0.003)
                cols = [-self.HALF, (-self.HALF + c - w) / 2, c - w, c - 0.5 * w, c + 0.5 * w, c + w, (self.HALF + c + w) / 2, self.HALF]
                cols[0], cols[-1] = -self.HALF - lap, self.HALF + lap
                yy = y + (end if i == rows else 0.0)
                row = []
                for j, x in enumerate(cols):
                    d = self.depth_at(x, y) if 2 <= j <= 5 and 0 < i < rows else 0.0
                    if i == 0 and j in (3, 4):
                        d = self.DEEP
                    row.append(b.vert(mat, np.array((x * sz, yy, sz * (z_at(y) - d))), np.array((0.0, 0.0, float(sz))),
                                      ((x + self.HALF) / (2 * self.HALF), (y - self.Y0) / (self.Y1 - self.Y0))))
                grid.append(row)
            for r0, r1 in zip(grid, grid[1:]):
                for j in range(len(r0) - 1):
                    b.tri(mat, r0[j], r0[j + 1], r1[j + 1])
                    b.tri(mat, r0[j], r1[j + 1], r1[j])
            hw = self.HALF + 0.005
            lo, hi = self.Y0 + 0.002, self.Y1 + 0.02
            back = [np.array((x * sz, y, sz * 0.0018)) for x, y in ((-hw, lo), (hw, lo), (hw, hi), (-hw, hi))]
            b.flat_tri("blade", back[0], back[1], back[2])
            b.flat_tri("blade", back[0], back[2], back[3])
