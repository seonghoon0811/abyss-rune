"""이끼 낀 거목(g1.3.96, 시안 a02 「이끼 낀 거목·빛 꽃이 핀 숲길」) — ruins_kit.py가 불러 makers()에 더한다.

성훈 님 12-20 19:23 「우리 게임 배경 컨셉이랑은 아직도 너무 부족」 진단 ③ 「큰 것 없음」 → 94 「큰 것」의 둘째 판.
시안 a02: 숲길 양옆의 굵은 줄기(지름 2.5~3.5m) — 밑동이 판뿌리(버팀 지느러미)로 벌어지고, 뿌리가 땅 위로 기어 나와
숲길을 가로지른다. 뿌리 윗면·줄기 한쪽을 두꺼운 쿠션 이끼가 덮고(볕 든 윗면 L* 약 32·채도 약 26), 껍질은 어둡다(L* 약 9).
잎은 안 보이고 위는 어둠·안개 속 맨가지.

- giant_tree_a·b·c: 줄기 높이 약 20~24m(게임 카메라에는 아래 10~13m만 보인다 — 밑동·뿌리·이끼에 삼각형을 쓴다),
  판뿌리 5~7개, 뿌리 끝까지 반지름 5~8m, 큰 가지 3~4개 + 잔가지.
좌표: 동 = +x, 북 = +y, 땅 = z 0, 원점 = 줄기 가운데. 게임 카메라(남동에서 북서를 봄)에는 남·동 쪽 면과 윗면이 보인다 →
껍질 UV 이음매는 줄기 북서 뒤·뿌리 밑면에 둔다. 이끼가 많이 낀 쪽도 카메라 쪽(남동 ± 40°)으로 돌린다.
재질: tree_bark 하나(모델 UV — 결이 줄기·뿌리·가지를 따라간다). 이끼는 꼭짓점 몫(꼭짓점 색 알파, weather.py가 옮김)으로 적고
게임 셰이더(env_uv_core moss)가 잡음으로 가장자리를 흩뜨려 직접 만든 쿠션 이끼 질감(tools/assets/moss_tex.py)을 덮는다 —
면마다 재질을 나누면 이끼 가장자리가 계단(픽셀 위장무늬)처럼 보였다.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Vector, noise  # noqa: E402

R = None   # ruins_kit
MATS = ["tree_bark"]
TH_CAM = math.atan2(-0.7071, 0.7071)   # 카메라 쪽(남동) 방위각
TILE = 2.4     # 껍질 질감 한 장의 둘레 쪽 길이(m) — 죽은 나무(procgen: 한 장 = 둘레 한 바퀴 ≈ 1.9m)와 비슷한 껍질 판 크기
TILE_V = 5.0   # 결 쪽(줄기 위아래·뿌리·가지 길이) 길이 — 껍질 판을 결 따라 길게 늘여 갈라진 세로 골로 읽히게
#               (1:1.4로 두면 둥근 껍질 판이 자갈·벽돌 쌓은 굴뚝처럼 보였다 — g1.3.96 첫 캡처)
TRUNK, ROOT, LIMB = range(3)


def _wrap(a: float) -> float:
    return (a + math.pi) % math.tau - math.pi


class Tube:
    """둥근(또는 납작한) 관 하나를 고리(ring)로 쌓는다. 고리마다 n+1 꼭짓점(마지막 = 이음매 사본)."""

    def __init__(self, bm, uv, part_l, part: int, flip: bool = False):
        self.bm, self.uv, self.part_l, self.part, self.flip = bm, uv, part_l, part, flip
        self.rings: list[list] = []
        self.us: list[list[float]] = []
        self.vs: list[float] = []

    def ring(self, pts: list[Vector], us: list[float], v: float) -> None:
        vs = [self.bm.verts.new(p) for p in pts]
        if self.rings:
            a, b = self.rings[-1], vs
            ua, ub = self.us[-1], us
            va = self.vs[-1]
            for i in range(len(vs) - 1):
                q = [(a[i], ua[i], va), (a[i + 1], ua[i + 1], va), (b[i + 1], ub[i + 1], v), (b[i], ub[i], v)]
                if self.flip:
                    q.reverse()
                f = self.bm.faces.new([e[0] for e in q])
                f.smooth = True
                f[self.part_l] = self.part
                for lp, e in zip(f.loops, q):
                    lp[self.uv].uv = (e[1], e[2])
        self.rings.append(vs)
        self.us.append(us)
        self.vs.append(v)

    def tip(self, p: Vector, v: float) -> None:
        """끝을 한 점으로 모은다(가지 끝)."""
        c = self.bm.verts.new(p)
        a = self.rings[-1]
        ua = self.us[-1]
        for i in range(len(a) - 1):
            q = [(a[i], ua[i], self.vs[-1]), (a[i + 1], ua[i + 1], self.vs[-1]), (c, (ua[i] + ua[i + 1]) / 2, v)]
            if self.flip:
                q.reverse()
            f = self.bm.faces.new([e[0] for e in q])
            f.smooth = True
            f[self.part_l] = self.part
            for lp, e in zip(f.loops, q):
                lp[self.uv].uv = (e[1], e[2])


def _frames(pts: list[Vector], up0: Vector) -> list[tuple[Vector, Vector, Vector]]:
    """평행 이동 틀(접선, 옆, 위) — 관이 비틀리지 않게."""
    out = []
    n = len(pts)
    prev_side = None
    for i in range(n):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        if prev_side is None:
            side = t.cross(up0)
            if side.length < 1e-4:
                side = t.cross(Vector((1, 0, 0)))
            side.normalize()
        else:
            side = (prev_side - t * prev_side.dot(t)).normalized()
        upn = side.cross(t).normalized()
        out.append((t, side, upn))
        prev_side = side
    return out


def _curve(p0: Vector, d0: Vector, length: float, step: float, rng: random.Random, bend: Vector, wander: float,
           seed: float) -> list[Vector]:
    """p0에서 d0 쪽으로 length만큼, 휨(bend: 길이당 방향 변화) + 잡음 흔들림."""
    pts = [p0.copy()]
    d = d0.normalized()
    k = max(2, int(length / step))
    for i in range(1, k + 1):
        w = Vector((noise.noise(Vector((seed, i * 0.23, 0.0))), noise.noise(Vector((seed + 7.1, i * 0.23, 3.0))),
                    noise.noise(Vector((seed + 3.3, i * 0.23, 9.0))) * 0.6))
        d = (d + bend * step + w * wander * step).normalized()
        pts.append(pts[-1] + d * (length / k))
    return pts


class Tree:
    def __init__(self, seed: int, h: float, r_bot: float, r_top: float, flare: float, n_roots: int, root_len: tuple,
                 limbs: int, lean: float, moss_side: float, fin: float):
        self.rng = random.Random(seed)
        self.seed = seed
        self.h, self.r_bot, self.r_top, self.flare, self.fin_k = h, r_bot, r_top, flare, fin
        self.lean = lean
        rng = self.rng
        # 판뿌리 방위: 고르게 나눈 뒤 흔들기(카메라 쪽에 하나는 오게). 판 하나 = (방위, 세기, 줄기에 붙는 높이 H, 땅에 닿는 거리 L, 기는 뿌리 길이)
        base = TH_CAM + rng.uniform(-0.3, 0.3)
        self.fins = []
        for k in range(n_roots):
            a = base + math.tau * k / n_roots + rng.uniform(-0.22, 0.22)
            amp = rng.uniform(0.6, 1.0)
            self.fins.append((a, amp, (1.8 + 2.0 * amp) * fin, (1.2 + 2.2 * amp) * fin, rng.uniform(*root_len)))
        self.n_limbs = limbs
        self.moss_dir = TH_CAM + moss_side
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.part_l = self.bm.faces.layers.int.new("part")
        lx, ly = math.cos(lean), math.sin(lean)
        self.lean_v = Vector((lx, ly, 0.0))

    # ---------------------------------------------------------------- 줄기
    def center(self, z: float) -> Vector:
        """줄기 가운데 선(조금 기울고 휜다)."""
        s = self.seed * 0.37
        u = z / self.h
        off = self.lean_v * (0.9 * u * u * self.h * 0.06)
        off += Vector((noise.noise(Vector((s, z * 0.09, 1.0))), noise.noise(Vector((s, z * 0.09, 5.0))), 0.0)) * (0.5 * u)
        return Vector((off.x, off.y, z))

    def core_r(self, z: float) -> float:
        u = max(0.0, z) / self.h
        r = self.r_top + (self.r_bot - self.r_top) * (1.0 - u) ** 1.25
        r = r * (1.0 - 0.85 * max(0.0, (u - 0.62) / 0.38) ** 1.4)   # 위 끝은 가늘게(꼭대기 맨가지)
        return max(r, 0.06) * (1.0 + self.flare * math.exp(-max(z, 0.0) / 1.15))

    def bark_r(self, z: float, th: float) -> float:
        """둥근 줄기 겉(판뿌리 없이): 굵은 혹 + 껍질 골."""
        rc = self.core_r(z)
        c, s = math.cos(th), math.sin(th)
        sd = self.seed * 0.71
        r = rc
        r += rc * 0.1 * noise.noise(Vector((c * 1.1 + sd, s * 1.1, z * 0.22))) + rc * 0.04 * noise.noise(Vector((c * 2.6, s * 2.6 + sd, z * 0.6)))
        # 껍질 골(세로로 긴 홈): 둘레로 촘촘, 위아래로 길게
        r += min(rc, 1.6) * 0.045 * noise.noise(Vector((c * 7.0 + sd, s * 7.0, z * 0.25)))
        return r

    def plate_r(self, z: float, th: float) -> tuple[float, float]:
        """판뿌리까지 더한 반지름과, 가장 가까운 판 쪽 방위차(UV용). 판 = 두께 2τ의 얇은 판(옆면이 판판),
        바깥 끝은 줄기 겉에서 H 높이 → 땅에서 L 거리로 오목하게 내려온다."""
        rb = self.bark_r(z, th)
        rc = self.core_r(z)
        r = rb
        dn = 9.0
        for a, amp, H, L, _ in self.fins:
            d = _wrap(th - a)
            if abs(d) < abs(dn):
                dn = d
            if z >= H or abs(d) > 1.4:
                continue
            q = 1.0 - max(z, 0.0) / H
            E = rc + L * q ** 1.7 + 0.08 * noise.noise(Vector((a * 3.0, z * 0.9, self.seed * 0.1)))
            tau = 0.17 + 0.2 * q + 0.05 * amp
            rp = min(E, tau / max(math.sin(abs(d)), 1e-4))
            k = 0.35 * q + 0.005   # 판이 줄기에 잦아드는 높이에서 둥근 살도 같이 줄인다(안 그러면 H에서 턱이 진다)
            if rp > r - 2.0 * k:
                r = (r + rp + math.sqrt((r - rp) ** 2 + k * k)) * 0.5   # 부드러운 최대(판과 줄기 사이 둥근 살)
        return r, dn

    def _thetas(self) -> list[float]:
        """밑동 고리의 방위들: 고르게 64 + 판마다 판 둘레에 촘촘히(얇은 판 옆면이 둥글게 뭉개지지 않게)."""
        ths = [TH_CAM - math.pi + math.tau * i / 64 for i in range(64)]
        for a, *_ in self.fins:
            for dd in (-14, -10, -7, -5, -3.5, -2.2, -1.2, -0.5, 0.0, 0.5, 1.2, 2.2, 3.5, 5, 7, 10, 14):
                ths.append(a + math.radians(dd))
        rel = sorted(_wrap(t - TH_CAM) for t in ths)
        out = []
        for r_ in rel:
            if not out or r_ - out[-1] > math.radians(0.35):
                out.append(r_)
        if out[0] > -math.pi + 1e-3:
            out.insert(0, -math.pi)
        return out + [math.pi]

    def build_trunk(self) -> None:
        # 1) 밑동(판뿌리 포함, 땅속 -0.5 ~ 판이 끝나는 높이 + 조금) — 방위가 촘촘한 고리
        top_base = max(H for _, _, H, _, _ in self.fins) + 0.4
        rels = self._thetas()
        tube = Tube(self.bm, self.uv, self.part_l, TRUNK)
        z = -0.5
        zs = []
        while z < top_base:
            zs.append(z)
            z += 0.17 if z < 1.6 else 0.28
        zs.append(top_base)
        R_ref = self.core_r(1.0)
        for zi in zs:
            c = self.center(zi)
            pts, us = [], []
            for rel in rels:
                th = TH_CAM + rel
                r, dn = self.plate_r(zi, th)
                pts.append(c + Vector((math.cos(th), math.sin(th), 0.0)) * r)
                # 판 옆면: 줄기에서 멀어지는 만큼 u를 늘인다(판 끝에서 매끈하게 이어지게 tanh)
                us.append((rel * R_ref + math.tanh(dn / 0.03) * max(r - self.core_r(zi), 0.0)) / TILE)
            tube.ring(pts, us, zi / TILE_V)
        base = tube
        # 2) 윗줄기(둥근 관, 48 방위) — 밑동 윗고리와 지퍼처럼 삼각형으로 잇는다(방위 수가 달라도 턱 없이)
        tube = Tube(self.bm, self.uv, self.part_l, TRUNK)
        z = top_base + 0.3
        zs = []
        while z < self.h:
            zs.append(z)
            z += 0.45 if z < 9.0 else 0.85
        zs.append(self.h)
        n = 48
        v = zs[0] / TILE_V
        prev = None
        for zi in zs:
            c = self.center(zi)
            if prev is not None:
                v += (c - prev).length / TILE_V
            prev = c
            pts, us = [], []
            for i in range(n + 1):
                rel = -math.pi + math.tau * i / n
                th = TH_CAM + rel
                r = self.bark_r(zi, th) if zi < self.h - 0.01 else 0.05
                pts.append(c + Vector((math.cos(th), math.sin(th), 0.0)) * r)
                us.append(rel * R_ref / TILE)
            tube.ring(pts, us, v)
            if len(tube.rings) == 1:
                self._zip(base, rels, tube, [-math.pi + math.tau * i / n for i in range(n + 1)])
        tube.tip(self.center(self.h) + Vector((0, 0, 0.3)), v + 0.2)

    def _zip(self, lo: Tube, angs_lo: list, hi: Tube, angs_hi: list) -> None:
        """아래 고리(lo 마지막)와 위 고리(hi 첫째)를 방위 순서대로 삼각형으로 잇는다."""
        A, uA, vA = lo.rings[-1], lo.us[-1], lo.vs[-1]
        B, uB, vB = hi.rings[0], hi.us[0], hi.vs[0]
        i = j = 0
        while i < len(A) - 1 or j < len(B) - 1:
            if j >= len(B) - 1 or (i < len(A) - 1 and angs_lo[i + 1] <= angs_hi[j + 1]):
                q = [(A[i], uA[i], vA), (A[i + 1], uA[i + 1], vA), (B[j], uB[j], vB)]
                i += 1
            else:
                q = [(A[i], uA[i], vA), (B[j + 1], uB[j + 1], vB), (B[j], uB[j], vB)]
                j += 1
            f = self.bm.faces.new([e[0] for e in q])
            f.smooth = True
            f[self.part_l] = TRUNK
            for lp, e in zip(f.loops, q):
                lp[self.uv].uv = (e[1], e[2])

    # ---------------------------------------------------------------- 뿌리
    def build_roots(self) -> None:
        """판뿌리 발(땅에 닿는 끝)에서 이어 땅 위를 기는 뿌리(높이 0.3m 안팎) — 끝은 땅속으로. 곁뿌리도 갈라진다."""
        rng = self.rng
        for k, (a, amp, H, L, ln) in enumerate(self.fins):
            p0 = self.center(0.0)
            foot = self.core_r(0.0) + L - 1.3   # 판 발끝 안쪽에서 시작(겹쳐서 이음매가 안 보이게)
            start = Vector((p0.x + math.cos(a) * foot, p0.y + math.sin(a) * foot, 0.0))
            d0 = Vector((math.cos(a), math.sin(a), 0.0))
            pts = _curve(start, d0, ln, 0.26, rng, Vector((0, 0, 0)), 0.75, self.seed + k * 3.7)
            hw0 = (0.17 + 0.2 + 0.05 * amp) * 1.45
            self._root(pts, 0.0, 0.0, hw0, k, 0.0)
            if rng.random() < 0.55:
                j = int(len(pts) * rng.uniform(0.3, 0.5))
                side = 1 if rng.random() < 0.5 else -1
                b = a + side * rng.uniform(0.5, 1.0)
                ln2 = ln * rng.uniform(0.4, 0.6)
                pts2 = _curve(pts[j], Vector((math.cos(b), math.sin(b), 0.0)), ln2, 0.24, rng, Vector((0, 0, 0)), 0.45,
                              self.seed + k * 5.3 + 1.0)
                self._root(pts2, 0.0, 0.0, hw0 * rng.uniform(0.5, 0.7), k + 20, 0.0)

    def _root(self, pts: list[Vector], lb: float, ztop: float, hw0: float, k: int, r_in: float) -> None:
        n = 16
        out = []
        s = 0.0
        L = sum((pts[i + 1] - pts[i]).length for i in range(len(pts) - 1))
        for i, p in enumerate(pts):
            if i:
                s += (pts[i] - pts[i - 1]).length
            u = s / max(L, 1e-3)
            wob = 0.07 * noise.noise(Vector((k * 1.7, s * 0.7, 2.0)))
            knot = 1.0 + 0.22 * noise.noise(Vector((k * 2.3, s * 1.1, 7.0)))   # 굵기 혹(고른 관처럼 안 보이게)
            # 기는 뿌리: 반높이·반폭, 끝으로 가늘어지고 끝 35%는 땅속으로
            crawl_hh = (0.12 + 0.5 * hw0) * (1.0 - 0.6 * u) + 0.03
            crawl_hw = hw0 * (1.0 - 0.7 * u ** 0.8) * (0.7 + 0.3 * min(s / 1.1, 1.0)) * knot
            zc = -0.16 + wob   # 반 넘게 땅에 묻힌 둥근 등(굴뚝 관처럼 땅 위에 놓인 게 아니라)
            if u > 0.55:
                q = (u - 0.55) / 0.45
                zc -= q * q * (crawl_hh + 0.12)
            if lb > 0.0 and s < lb:
                # 판: 위 끝이 줄기 겉(r_in)에서 땅으로 비스듬히(오목하게) 내려온다, 아랫단은 땅속
                t = max(0.0, (s - r_in) / max(lb - r_in, 0.1))
                top = 0.4 + (ztop - 0.4) * (1.0 - t) ** 1.7
                hh = (top + 0.35) * 0.5
                hw = 0.26 + (crawl_hw - 0.26) * t ** 1.5
                blend = t ** 4
                out.append((Vector((p.x, p.y, top - hh)), hw, hh * (1 - blend) + crawl_hh * blend, 3.0 - 1.0 * t, 1.0 - t))
            else:
                out.append((Vector((p.x, p.y, zc)), crawl_hw, crawl_hh, 2.2, 0.0))
        frames = _frames([q[0] for q in out], Vector((0, 0, 1)))
        tube = Tube(self.bm, self.uv, self.part_l, ROOT)
        v = 0.0
        prev = None
        for (c, w, hgt, ex, plate), (t, side, upn) in zip(out, frames):
            if prev is not None:
                v += (c - prev).length / TILE_V
            prev = c
            # 위는 언제나 세계 위(판이 기울지 않게) — 접선에서 위 성분만 뺀 옆
            side = Vector((-t.y, t.x, 0.0)).normalized()
            upw = Vector((0, 0, 1))
            pts_r, us = [], []
            for i in range(n + 1):
                ang = -math.pi / 2 + math.tau * i / n   # 이음매 = 밑면(땅속)
                ca, sa = math.cos(ang), math.sin(ang)
                # 초타원(ex > 2면 옆이 판판한 판)
                cx = math.copysign(abs(ca) ** (2.0 / ex), ca)
                sy = math.copysign(abs(sa) ** (2.0 / ex), sa)
                bump = 1.0 + 0.09 * noise.noise(Vector((c.x * 1.4, c.y * 1.4, ang * 0.8 + k)))
                # 판은 아래가 두껍다(땅에 박힌 쐐기) — 위 등성이는 얇게
                wide = 1.0 + (0.9 * plate + 0.25) * (0.5 - 0.5 * sy)
                pts_r.append(c + side * cx * w * wide * bump + upw * sy * hgt * bump)
                us.append((ang + math.pi / 2) * (w + hgt) * 0.5 / TILE)
            tube.ring(pts_r, us, v)

    # ---------------------------------------------------------------- 가지
    def build_limbs(self) -> None:
        rng = self.rng
        for k in range(self.n_limbs):
            z = self.h * rng.uniform(0.5, 0.78) + k * 0.6
            a = TH_CAM + math.pi + math.tau * k / self.n_limbs + rng.uniform(-0.5, 0.5)
            c = self.center(z)
            r = self.core_r(z) * rng.uniform(0.42, 0.55)
            d0 = Vector((math.cos(a), math.sin(a), rng.uniform(0.5, 1.1)))
            ln = rng.uniform(6.0, 9.0)
            pts = _curve(c, d0, ln, 0.45, rng, Vector((0, 0, 0.02)), 0.55, self.seed + 40 + k)
            self._limb(pts, r, 12)
            for j in range(rng.randint(1, 2)):
                i0 = int(len(pts) * rng.uniform(0.4, 0.75))
                b = a + rng.choice((-1, 1)) * rng.uniform(0.5, 1.1)
                d1 = Vector((math.cos(b), math.sin(b), rng.uniform(0.2, 0.9)))
                pts2 = _curve(pts[i0], d1, ln * rng.uniform(0.35, 0.55), 0.4, rng, Vector((0, 0, -0.01)), 0.8,
                              self.seed + 60 + k * 3 + j)
                self._limb(pts2, r * 0.42, 8)

    def _limb(self, pts: list[Vector], r0: float, n: int) -> None:
        frames = _frames(pts, Vector((0, 0, 1)))
        tube = Tube(self.bm, self.uv, self.part_l, LIMB, flip=True)
        L = len(pts) - 1
        v = 0.0
        for i, (c, (t, side, upn)) in enumerate(zip(pts, frames)):
            if i:
                v += (pts[i] - pts[i - 1]).length / TILE_V
            u = i / max(L, 1)
            r = max(r0 * (1.0 - 0.88 * u ** 0.9), 0.03)
            ring, us = [], []
            for j in range(n + 1):
                ang = -math.pi / 2 + math.tau * j / n
                ring.append(c + (side * math.cos(ang) + upn * math.sin(ang)) * r)
                us.append((ang + math.pi / 2) * max(r, 0.12) / TILE)
            tube.ring(ring, us, v)
        tube.tip(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.25, v + 0.2)

    # ---------------------------------------------------------------- 이끼
    def moss(self) -> None:
        """꼭짓점마다 이끼 몫(0~1): 윗면·뿌리 등·카메라 쪽 줄기의 세로 띠. 이끼 자리는 바깥으로 부풀린다(쿠션 두께).
        몫은 꼭짓점 층 "moss" → weather.py가 꼭짓점 색 알파로 옮긴다."""
        bm = self.bm
        bm.normal_update()
        sd = self.seed * 0.53
        bm.verts.index_update()
        part = {}
        for f in bm.faces:
            for v in f.verts:
                part[v.index] = f[self.part_l]
        ml = bm.verts.layers.float.new("moss")
        w = {}
        for v in bm.verts:
            n = v.normal
            c = v.co
            pt = part.get(v.index, TRUNK)
            blot = noise.noise(c * 0.7 + Vector((sd, 0, 0))) + 0.5 * noise.noise(c * 2.1 + Vector((0, sd, 0)))
            if pt == TRUNK:
                cc = self.center(c.z)
                th = math.atan2(c.y - cc.y, c.x - cc.x)
                face = math.cos(_wrap(th - self.moss_dir))
                # 세로 띠(둘레로 좁게, 위로 길게) — 카메라 쪽이라도 줄기 절반 넘게 덮으면 이끼 기둥으로 읽혔다(시안 a02: 검은 껍질 + 이끼 줄)
                streak = noise.noise(Vector((math.cos(th) * 2.6 + sd, math.sin(th) * 2.6, c.z * 0.07)))
                score = 0.9 * n.z + 0.35 * face + 0.9 * streak + 0.2 * blot - 0.04 * max(c.z - 1.0, 0.0) + 0.12
                lo, hi = 0.35, 0.75
            elif pt == ROOT:
                score = 1.2 * n.z + 1.0 * blot - 0.35
                lo, hi = 0.25, 0.8
            else:
                score = 1.1 * n.z + 0.3 * blot - 0.45 - 0.015 * c.z
                lo, hi = 0.3, 0.7
            t = min(max((score - lo) / (hi - lo), 0.0), 1.0)
            w[v] = t * t * (3 - 2 * t)
        # 이웃과 한 번 고르기(가장자리가 덜 들쭉날쭉) + 부풀리기
        for v in bm.verts:
            nb = [e.other_vert(v) for e in v.link_edges]
            m = (w[v] * 2 + sum(w[x] for x in nb)) / (2 + len(nb)) if nb else w[v]
            v[ml] = m
        for v in bm.verts:
            m = v[ml]
            if m > 0.05:
                lump = 0.5 + 0.5 * noise.noise(v.co * 3.0 + Vector((sd, sd, 0)))
                v.co += v.normal * m * (0.03 + 0.08 * lump)

    def finish(self, name: str):
        self.moss()
        o = R._link(name, self.bm)
        for m in MATS:
            o.data.materials.append(R.M[m])
        return o


def make_giant_tree(name: str, seed: int, **kw):
    t = Tree(seed, **kw)
    t.build_trunk()
    t.build_roots()
    t.build_limbs()
    return t.finish(name)


def makers(ruins_kit) -> dict:
    global R
    R = ruins_kit
    if "tree_bark" not in R.M:   # 게임에서 = 껍질 사진(모델 UV) + 꼭짓점 알파 자리에 쿠션 이끼 — EnvKit.MATS
        R.M["tree_bark"] = R._flat_mat("tree_bark", (0.2, 0.2, 0.19, 1.0), 0.0, 0.95)
    return {
        "giant_tree_a": lambda: make_giant_tree("giant_tree_a", 961, h=22.0, r_bot=1.6, r_top=0.8, flare=0.3,
                                                n_roots=6, root_len=(2.2, 3.8), limbs=4, lean=0.6, moss_side=0.2, fin=1.0),
        "giant_tree_b": lambda: make_giant_tree("giant_tree_b", 962, h=20.0, r_bot=1.35, r_top=0.7, flare=0.32,
                                                n_roots=7, root_len=(2.0, 3.4), limbs=3, lean=2.4, moss_side=-0.5, fin=0.95),
        "giant_tree_c": lambda: make_giant_tree("giant_tree_c", 963, h=24.0, r_bot=1.8, r_top=0.9, flare=0.28,
                                                n_roots=5, root_len=(2.6, 4.2), limbs=4, lean=4.0, moss_side=0.6, fin=1.1),
    }
