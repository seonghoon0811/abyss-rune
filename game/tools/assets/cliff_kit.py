"""광맥 절벽(시안 a08 「깎아지른 절벽과 광맥」, g1.3.97): 안개 낀 낭떠러지에서 솟은 세로 결 바위 기둥 무더기.

기둥마다 단면 다각형(변 7~10)의 꼭짓점 반지름을 높이 내내 거의 그대로 두어 세로로 갈라진 결(주상 절리처럼)이 서고,
몇 m마다 반지름이 튀는 층 턱 + 뾰족하거나 부러진 끝. 앞(남쪽, 광산 마당·카메라 쪽) 기둥 면의 틈을 따라
주황 광맥 줄(지그재그 띠)이 흐르고, 바위 면 몇 곳엔 주황 결정 덩이. 기둥 밑은 z -8까지(솟은 땅 속).

좌표: 블렌더 x 동 · y 북 · z 위, 원점 = 게임 표식 자리(걷는 곳 높이 0). 카메라(남동)에서 높이 h는 화면 위로 약 0.7h
뻗으므로(땅으로는 북서쪽 0.5h·0.5h), 그쪽 걷는 곳까지 거리로 기둥 높이를 묶는다(cap) — 걷는 곳을 덮지 않게.
재질 이름만 두고 게임에서 바꾼다(EnvKit.MATS): cliff_stone = 삼면 투영 바위 + 흐린 하늘빛 채움, ore_glow = 주황 자체 발광.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Vector, noise  # noqa: E402

R = None   # ruins_kit
MATS = ["cliff_stone", "ore_glow"]
STONE, ORE = 0, 1
Z0 = -8.0   # 자리(솟은 땅 0~6m) 밑으로 묻히는 만큼만


class Column:
    """세로 결 바위 기둥 하나. 단면 = 각 꼭짓점 반지름 rad[i](높이 내내 같음) × 높이마다 테이퍼·층 턱."""

    def __init__(self, rng: random.Random, x: float, y: float, r: float, top: float, seed: float):
        self.x, self.y, self.r, self.top = x, y, r, top
        self.seed = seed
        n = rng.randint(10, 13)
        step = 2 * math.pi / n
        a0 = rng.uniform(0, step)
        self.angs = [a0 + i * step + rng.uniform(-0.22, 0.22) * step for i in range(n)]
        # 세로 결: 꼭짓점 반지름을 높이 내내 그대로 두고 등성이·골을 엇갈리게(시안 a08 — 세로로 갈라진 바위 벽)
        self.rad = [r * rng.uniform(0.85, 1.12) * (1.0 if i % 2 == 0 else rng.uniform(0.72, 0.88)) for i in range(n)]
        la = rng.uniform(0, 2 * math.pi)
        lean = rng.uniform(0.0, 0.07) * max(top, 4.0)
        self.lean = Vector((math.cos(la) * lean, math.sin(la) * lean))
        self.tip_h = r * rng.uniform(0.6, 2.4) if rng.random() < 0.75 else r * rng.uniform(0.1, 0.35)   # 뾰족 끝 · 부러진 끝
        self.tip_off = Vector((rng.uniform(-0.35, 0.35) * r, rng.uniform(-0.35, 0.35) * r))
        self.tip_start = 0.9 if self.tip_h > r * 0.5 else 0.97
        # 층 턱: 몇 m마다 반지름이 튀는 높이들
        self.ledges = []
        z = Z0 + rng.uniform(2.0, 5.0)
        while z < top:
            self.ledges.append((z, rng.uniform(-0.1, 0.12)))
            z += rng.uniform(3.0, 7.0)

    def t(self, z: float) -> float:
        return min(max((z - Z0) / (self.top - Z0), 0.0), 1.0)

    def center(self, z: float) -> Vector:
        t = self.t(z)
        k = max(0.0, (z - 0.0) / max(self.top, 1.0))   # 땅 위에서만 기울기
        w = Vector((noise.noise(Vector((self.seed, z * 0.07, 0.0))), noise.noise(Vector((z * 0.07, self.seed, 3.1)))))
        return Vector((self.x, self.y)) + self.lean * (k ** 1.5) + w * self.r * 0.12 + (self.tip_off * ((t - self.tip_start) / (1 - self.tip_start)) if t > self.tip_start else Vector((0, 0)))

    def scale(self, z: float) -> float:
        t = self.t(z)
        s = 1.12 - 0.3 * t   # 밑으로 굵게
        for zl, d in self.ledges:
            if z >= zl:
                s *= 1.0 + d * 0.35
        if t > self.tip_start:
            q = (t - self.tip_start) / (1 - self.tip_start)
            s *= max(0.0, 1.0 - q) ** 0.7
        return max(s, 0.0)

    def radius(self, z: float, i: int) -> float:
        a = self.angs[i]
        n1 = noise.noise(Vector((math.cos(a) * 2.0 + self.seed, math.sin(a) * 2.0, z * 0.22)))
        return self.rad[i] * self.scale(z) * (1.0 + 0.07 * n1)

    def surface(self, z: float, th: float) -> float:
        """각도 th 방향 겉면까지 거리(다각형 변과 반직선의 교점)."""
        n = len(self.angs)
        for i in range(n):
            a0, a1 = self.angs[i], self.angs[(i + 1) % n] + (2 * math.pi if i == n - 1 else 0.0)
            d = (th - a0) % (2 * math.pi)
            if d <= (a1 - a0):
                r0, r1 = self.radius(z, i), self.radius(z, (i + 1) % n)
                p0 = Vector((math.cos(a0) * r0, math.sin(a0) * r0))
                p1 = Vector((math.cos(a1) * r1, math.sin(a1) * r1))
                dv = Vector((math.cos(th), math.sin(th)))
                e = p1 - p0
                den = dv.x * e.y - dv.y * e.x
                if abs(den) < 1e-6:
                    return r0
                return (p0.x * e.y - p0.y * e.x) / den
        return self.rad[0] * self.scale(z)

    def heights(self) -> list:
        zs = []
        z = Z0
        while z < self.top * 0.985:
            zs.append(z)
            z += 4.0 if z < -6.0 else (1.6 if self.t(z) < self.tip_start else 0.7)
        zs.append(self.top)
        return zs

    def build(self, bm) -> None:
        zs = self.heights()
        n = len(self.angs)
        rings = []
        for z in zs[:-1]:
            c = self.center(z)
            ring = []
            for i in range(n):
                r = self.radius(z, i)
                a = self.angs[i]
                ring.append(bm.verts.new((c.x + math.cos(a) * r, c.y + math.sin(a) * r, z)))
            rings.append(ring)
        tc = self.center(self.top)
        tip = bm.verts.new((tc.x, tc.y, self.top + self.tip_h * (1.0 if self.tip_start < 0.95 else 0.2)))
        for k in range(len(rings) - 1):
            a, b = rings[k], rings[k + 1]
            for i in range(n):
                j = (i + 1) % n
                f = bm.faces.new((a[i], a[j], b[j], b[i]))
                f.material_index = STONE
        last = rings[-1]
        if self.tip_start >= 0.95:   # 부러진 끝: 비스듬한 단면 + 낮은 가운데 돌기
            for i in range(n):
                f = bm.faces.new((last[i], last[(i + 1) % n], tip))
                f.material_index = STONE
        else:
            for i in range(n):
                f = bm.faces.new((last[i], last[(i + 1) % n], tip))
                f.material_index = STONE


def _vein(bm, col: Column, th: float, z0: float, z1: float, w0: float, rng: random.Random, seed: float) -> None:
    """기둥 겉면을 타고 오르는 주황 광맥 띠(지그재그, 끝이 가늘어짐). 겉면에서 4cm 띄움."""
    zs = []
    z = z0
    while z < z1:
        zs.append(z)
        z += 0.32
    zs.append(z1)
    left, right = [], []
    for k, z in enumerate(zs):
        u = (z - z0) / max(z1 - z0, 0.01)
        a = th + 0.09 * noise.noise(Vector((seed, z * 0.6, 0.0))) + 0.025 * noise.noise(Vector((seed, z * 2.7, 5.0)))
        c = col.center(z)
        r = col.surface(z, a) + 0.04
        p = Vector((c.x + math.cos(a) * r, c.y + math.sin(a) * r, z))
        tang = Vector((-math.sin(a), math.cos(a), 0.0))
        w = w0 * (math.sin(math.pi * u) ** 0.6) * (0.6 + 0.4 * (0.5 + 0.5 * noise.noise(Vector((z * 1.7, seed, 1.0)))))
        w = max(w, 0.012)
        left.append(bm.verts.new(p - tang * w))
        right.append(bm.verts.new(p + tang * w))
    for k in range(len(zs) - 1):
        f = bm.faces.new((left[k], right[k], right[k + 1], left[k + 1]))
        f.material_index = ORE


def _crystal(bm, base: Vector, d: Vector, ln: float, r: float) -> None:
    """육각 결정 하나(주황 발광): base에서 d 방향으로 ln."""
    d = d.normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    v = d.cross(u).normalized()
    ring0, ring1 = [], []
    for i in range(6):
        a = i * math.pi / 3
        o = u * math.cos(a) * r + v * math.sin(a) * r
        ring0.append(bm.verts.new(base + o))
        ring1.append(bm.verts.new(base + d * ln * 0.78 + o * 0.85))
    tip = bm.verts.new(base + d * ln)
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((ring0[i], ring0[j], ring1[j], ring1[i])).material_index = ORE
        bm.faces.new((ring1[i], ring1[j], tip)).material_index = ORE


def make_ore_cliff(name: str, seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()

    # 게임 자리 = 지도 (50, 20): 두 광산 길(서쪽 → 광산 s_path3, 북쪽 → 광산 s_path4) 사이 솟은 땅. 모델 x = 지도 x - 50,
    # 모델 y = 20 - 지도 y(북 +). 동·남 면이 두 길을 내려다본다. 카메라(남동)에서 높이 h는 땅 위로 북서쪽 0.5h·0.5h만큼 덮으므로
    # 북서쪽 걷는 곳(북쪽 들판 지도 y -2 위, 약탈단 목책·동쪽 틈 지도 x 44 서쪽·y 29 남쪽)을 덮지 않게 높이를 묶는다.
    def allowed(x: float, y: float, r: float) -> bool:
        mx, my = 50.0 + x, 20.0 - y
        if mx - r * 0.6 < 42.5 or my - r * 0.6 < 6.0 or my + r * 0.6 > 34.5:
            return False
        if my > 28.0 and mx - r * 0.6 < 46.0:   # 목책 동쪽 틈 → 광산 길 들머리
            return False
        return mx + r * 0.6 <= (55.0 if my < 14.0 else 57.5)   # 북쪽 길(s_path4) 서쪽 가장자리

    def cap(x: float, y: float) -> float:
        mx, my = 50.0 + x, 20.0 - y
        h = 2.0 * (my + 2.0) - 1.0                 # 북쪽 들판(지도 y -2 위)
        if my - 29.0 >= mx - 44.0:                 # 목책·동쪽 틈(지도 x 44 서쪽, y 29 남쪽)
            h = min(h, 2.0 * (mx - 44.0))
        return max(h, 6.0)

    cols: list = []
    tries = 0
    while len(cols) < 44 and tries < 12000:
        tries += 1
        r = rng.uniform(1.0, 2.5)
        x = rng.uniform(-8.0, 8.0)
        y = rng.uniform(-15.0, 14.0)
        if not allowed(x, y, r):
            continue
        if any((Vector((x, y)) - Vector((c.x, c.y))).length < (r + c.r) * 0.62 for c in cols):
            continue
        west = min(max((7.5 - x) / 15.0, 0.0), 1.0)
        top = 15.0 + 13.0 * west ** 0.7 + rng.uniform(-3.0, 5.0)
        top = min(top, cap(x - r * 0.4, y + r * 0.4))
        cols.append(Column(rng, x, y, r, top, seed * 0.37 + len(cols) * 1.91))
    for c in cols:
        c.build(bm)
    # 앞(남쪽) 기둥 면의 광맥: 카메라·마당 쪽(남 ±70°)을 바라보는 면에만
    front = sorted(cols, key=lambda c: -(c.x - c.y))[: max(14, len(cols) // 2)]   # 동·남 가장자리(길 쪽·카메라 쪽)
    nv = 0
    for c in front:
        for _ in range(rng.randint(1, 3)):
            th = rng.uniform(-math.pi / 2 - 0.4, 0.5)   # 남~동 면(카메라·길이 보는 면)
            z0 = rng.uniform(0.0, max(1.0, c.top * 0.4))
            z1 = min(c.top * 0.9, z0 + rng.uniform(3.0, 11.0))
            if z1 - z0 < 2.0:
                continue
            _vein(bm, c, th, z0, z1, rng.uniform(0.035, 0.09), rng, seed + nv * 2.3)
            nv += 1
            if rng.random() < 0.5:   # 갈래
                zb = rng.uniform(z0, (z0 + z1) * 0.5)
                _vein(bm, c, th + rng.choice((-1, 1)) * rng.uniform(0.25, 0.5), zb, zb + rng.uniform(1.5, 3.5),
                      rng.uniform(0.025, 0.05), rng, seed + nv * 4.1)
                nv += 1
    # 결정 덩이: 길 쪽 기둥 겉면(땅 높이가 0~2m로 들쭉날쭉해 밑동 대신 2.5~6m 바위 면에 박음)
    near = front[:]
    rng.shuffle(near)
    for c in near[:4]:
        th = rng.uniform(-math.pi / 2 - 0.3, 0.4)
        z = rng.uniform(2.5, min(6.0, c.top * 0.6))
        cc = c.center(z)
        rr = c.surface(z, th)
        base = Vector((cc.x + math.cos(th) * rr * 0.92, cc.y + math.sin(th) * rr * 0.92, z))
        out = Vector((math.cos(th), math.sin(th), 0.0))
        for _ in range(rng.randint(3, 4)):
            d = (out + Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(-0.2, 0.8)))).normalized()
            _crystal(bm, base + Vector((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2))),
                     d, rng.uniform(0.3, 0.75), rng.uniform(0.05, 0.12))
    for f in bm.faces:
        f.smooth = False
    o = R._link(name, bm)
    for m in MATS:
        o.data.materials.append(R.M[m])
    return o


def makers(ruins_kit) -> dict:
    global R
    R = ruins_kit
    if "cliff_stone" not in R.M:   # 게임에서 = 삼면 투영 바위(cliff_rock) + 흐린 하늘빛 채움 — EnvKit.MATS
        R.M["cliff_stone"] = R._flat_mat("cliff_stone", (0.3, 0.31, 0.31, 1.0), 0.0, 0.92)
    if "ore_glow" not in R.M:      # 게임에서 = 주황 자체 발광(빛은 MapView가 밑동에 둘)
        R.M["ore_glow"] = R._flat_mat("ore_glow", (0.9, 0.45, 0.12, 1.0), 0.0, 0.5)
    return {"ore_cliff": lambda: make_ore_cliff("ore_cliff", 971)}
