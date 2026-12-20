"""무너진 성(g1.3.95, 시안 a05 「무너진 성의 거대한 탑과 아치 성벽」) — ruins_kit.py가 불러 makers()에 더한다.

성훈 님 12-20 19:23 「우리 게임 배경 컨셉이랑은 아직도 너무 부족」 진단 ③ 「큰 것 없음(가장 큰 것이 4m)」 → 94 「큰 것」의 첫 판.
시안 a05: 둔덕 위 무너진 성 — 오른쪽 큰 네모 탑(가장 높음, 성가퀴·작은 창), 왼쪽 작은 네모 탑, 그 사이 키 큰 뾰족 아치 창이 난
성벽(지붕 없음, 위가 들쭉날쭉 무너짐, 버팀벽), 뾰족한 원뿔 지붕 작은 탑 둘. 높이 비 큰 탑 : 작은 탑 : 성벽 ≈ 1.9 : 1.45 : 1.

- giant_keep: 폭 약 26m. 큰 탑 8×8m·벽 18m(+성가퀴 1.1), 작은 탑 5.5×5.5m·13m, 사이 성벽 10m·9m 안팎(앞벽 + 뒷벽, 지붕 없는 홀),
  큰 탑 동쪽에 붙은 팔각 계단탑(원뿔 지붕 꼭대기 약 17m), 성벽 가운데 버팀벽 위 뾰족 첨탑.
좌표: 앞 = -y(남쪽 — 마당·카메라 쪽), 동 = +x, 바닥 가운데 = 원점. 게임 카메라(남동에서 북서를 봄)에는 남(-y)·동(+x) 면과 윗면만
보인다 → 그 면은 돌 하나하나 쌓고(아랫단 4m는 모서리 깎은 돌, 그 위는 꼭짓점을 흔든 상자 — 삼각형 예산), 북·서 바깥 면은 판 몇 장
(위만 들쭉날쭉). 큰 탑 꼭대기는 판석 바닥 + 북서 모서리가 무너져 뚫린 구멍(속은 어둠).
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector  # noqa: E402

R = None   # ruins_kit
C = None   # camp_kit
K2 = None  # camp_kit2
I = Matrix.Identity(4)

# 재질 번호(아래 _finish 목록 순서)
BL, FL, DK, SL, WD, RB = range(6)
MATS = ["keep_block", "flag_stone", "rune_crack", "roof_slate", "ruin_wood", "rubble_stone"]
BEVEL_Z = 4.0   # 이 높이 밑 돌만 모서리를 깎는다(주인공 곁 — 가까이 보이는 곳)
SE = Vector((0.7071, -0.7071, 0.0))   # 카메라 쪽(블렌더 좌표: 동 +x, 남 -y)


# ------------------------------------------------------------------ 돌 한 덩이

def _plain(bm, rng, c, size, rot: Matrix, mat: int) -> None:
    """꼭짓점을 조금 흔든 상자 돌(삼각형 12) — 높은 곳 돌. 틈(2cm)과 덩어리 색 차이(weather)로 한 덩이씩 읽힌다."""
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    j = min(size) * 0.05
    r3 = rot.to_3x3()
    c = Vector(c)
    vs = []
    for sx, sy, sz in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
        p = Vector((sx * hx + rng.uniform(-j, j), sy * hy + rng.uniform(-j, j), sz * hz + rng.uniform(-j, j)))
        vs.append(bm.verts.new(c + r3 @ p))
    for idx in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        f = bm.faces.new([vs[i] for i in idx])
        f.material_index = mat


def _stone(bm, rng, c, size, rot: Matrix, mat: int = BL) -> None:
    if c[2] - size[2] / 2 < BEVEL_Z:
        C._blk(bm, rng, c, size, rot, mat)
    else:
        _plain(bm, rng, c, size, rot, mat)


def _slab(bm, c, size, rot: Matrix = I, mat: int = BL) -> None:
    """안 보이는 면(북·서 바깥)·속 채움 판 — 상자 하나."""
    C._box(bm, c, size, rot, mat)


# ------------------------------------------------------------------ 문·창 모양

class Opening:
    """벽(p0 → p1의 길이 t)에 난 구멍. kind = rect(네모) · round(반원 아치) · point(뾰족 아치).
    tc = 가운데 t, w = 폭, z0 = 밑(문턱), zs = 아치 시작(네모면 윗변), ha = 아치 높이(뾰족)."""

    def __init__(self, kind: str, tc: float, w: float, z0: float, zs: float, ha: float = 0.0, dark: bool = True,
                 ring: float = 0.42):
        self.kind, self.tc, self.w, self.z0, self.zs, self.ha, self.dark, self.ring = kind, tc, w, z0, zs, ha, dark, ring
        if kind == "round":
            self.ha = w / 2
        self.top = zs + (self.ha if kind != "rect" else 0.0)
        # 뾰족 아치: 두 호(반지름 rad, 가운데 = 맞은편 쪽 cx)
        self.rad = (w * w / 4 + self.ha * self.ha) / w if kind == "point" else w / 2
        self.cx = w / 2 - self.rad   # 오른쪽 호 가운데(가운데 선 기준, 뾰족이면 음수)

    def hw(self, z: float, grow: float = 0.0) -> float:
        """높이 z에서 구멍 반폭(grow = 아치 고리 두께만큼 넓힌 바깥선). 구멍 밖이면 -1."""
        if z < self.z0 or z > self.top + grow:
            return -1.0
        if self.kind == "rect" or z <= self.zs:
            return self.w / 2
        dz = z - self.zs
        r = self.rad + grow
        if dz >= r:
            return -1.0
        return max(0.0, self.cx + math.sqrt(r * r - dz * dz))


def _arch_ring(bm, rng, o: Opening, p0: Vector, d: Vector, nrm: Vector, th: float) -> None:
    """아치 쐐기돌(고리 두께 o.ring, 벽보다 앞뒤 3cm 튀어나옴 — 줄눈 계단을 가린다)."""
    if o.kind == "rect":
        # 네모 창: 상인방 돌 하나 + 창턱 돌 하나
        for z, h in ((o.zs + 0.22, 0.44), (o.z0 - 0.12, 0.24)):
            c = p0 + d * o.tc
            _stone(bm, rng, (c.x, c.y, z), (o.w + 0.5, th + 0.08, h), Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z"), BL)
        return
    rot0 = math.atan2(d.y, d.x)
    if o.kind == "round":
        arcs = [(0.0, 0.0, math.pi)]   # (가운데 오프셋, 시작각, 끝각)
    else:
        a_top = math.acos(max(-1.0, min(1.0, -o.cx / o.rad)))   # 꼭대기(가운데 선)에서의 각
        arcs = [(o.cx, 0.0, a_top), (-o.cx, math.pi - a_top, math.pi)]
    for off, a0, a1 in arcs:
        span = (a1 - a0) * (o.rad + o.ring / 2)
        n = max(2, round(span / 0.42))
        for k in range(n):
            a = a0 + (k + 0.5) * (a1 - a0) / n
            rr = o.rad + o.ring / 2
            u = off + math.cos(a) * rr
            z = o.zs + math.sin(a) * rr
            c = p0 + d * (o.tc + u)
            ln = (a1 - a0) / n * rr - 0.025
            rot = Matrix.Rotation(rot0, 4, "Z") @ Matrix.Rotation(-(a - math.pi / 2), 4, "Y")
            _stone(bm, rng, (c.x, c.y, z), (ln, th + 0.06, o.ring), rot, BL)


# ------------------------------------------------------------------ 쌓은 벽

def _wall(bm, rng, p0, p1, th: float, z0: float, z1: float, *, course: float = 0.62, ln=(0.55, 1.6),
          holes: list | None = None, top=None, ends=None, out: float = 0.0, mat: int = BL) -> None:
    """돌을 줄줄이 쌓은 벽 p0 → p1(바닥 xy). 돌은 벽 두께 전체(앞뒤 면 모두 돌).
    holes = Opening 목록, top(t) = 그 자리 무너진 꼭대기 높이(없으면 z1), ends(row) = (앞 끝 줄임, 뒤 끝 줄임) — 모서리 엇물림,
    out = 벽 면 바깥(-nrm 아닌 nrm 쪽)으로 밀기(굽·띠돌)."""
    p0, p1 = Vector(p0), Vector(p1)
    dv = p1 - p0
    L = dv.length
    d = dv / L
    nrm = Vector((d.y, -d.x))   # 오른쪽(p0 → p1을 볼 때) — 남쪽 벽을 서 → 동으로 그리면 -y(앞)
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    holes = holes or []
    z = z0
    row = 0
    while z < z1 - 0.06:
        h = min(course * rng.uniform(0.74, 1.3), z1 - z)
        if z1 - (z + h) < 0.2:
            h = z1 - z
        e0, e1 = ends(row) if ends else (0.0, 0.0)
        # 이 줄을 막는 구간(구멍): 줄 밑 높이의 구멍 폭과 줄 위 높이의 아치 바깥선 중 넓은 쪽
        blocked = []
        for o in holes:
            a = o.hw(z + 0.02)
            b = o.hw(z + h - 0.02, o.ring if o.kind != "rect" else 0.0)
            if o.kind != "rect" and z + h > o.zs:
                b = max(b, o.hw(z + h - 0.02))
            hwv = max(a, b)
            if hwv > 0:
                blocked.append((o.tc - hwv, o.tc + hwv))
        t = e0 - (rng.uniform(0.0, 0.45) if row % 2 else 0.0)
        while t < L - e1 - 0.05:
            s = rng.uniform(*ln)
            a, b = max(t, e0), min(t + s, L - e1)
            t += s
            for g0, g1 in blocked:   # 구멍에 걸리면 구멍 앞에서 끊고, 구멍 뒤에서 다시
                if a < g1 and b > g0:
                    if a < g0:
                        b = g0
                    else:
                        a = g1
                        t = max(t, g1)
            if b - a < 0.18:
                continue
            zt = z1
            if top:
                zt = min(top(a), top((a + b) / 2), top(b))
            if z > zt - 0.15:
                continue
            hh = min(h, zt - z)
            if top and z + h > zt - 0.05:
                hh -= rng.uniform(0.0, min(0.25, hh * 0.4))
            if hh < 0.12:
                continue
            c = p0 + d * ((a + b) / 2) + nrm * (out + rng.uniform(-0.035, 0.035))   # 돌마다 앞뒤로 조금씩(그늘 면에서도 줄이 읽히게)
            _stone(bm, rng, (c.x, c.y, z + hh / 2), (b - a - 0.025, th * rng.uniform(0.94, 1.0), hh - 0.02),
                   rot @ Matrix.Rotation(rng.uniform(-0.012, 0.012), 4, "Z"), mat)
        z += h
        row += 1
    for o in holes:
        _arch_ring(bm, rng, o, p0, d, nrm, th)
        if o.dark:   # 속이 막힌 탑: 구멍 안쪽 끝에 어둠 판(내려다보면 깊은 구멍)
            c = p0 + d * o.tc - nrm * (th / 2 - 0.08)
            _slab(bm, (c.x, c.y, (o.z0 + o.top) / 2), (o.w + 0.1, 0.08, o.top - o.z0 + 0.1), rot, DK)
            c2 = p0 + d * o.tc   # 문턱 돌(아랫면)
            _slab(bm, (c2.x, c2.y, o.z0 - 0.03), (o.w, th - 0.05, 0.06), rot, DK if o.z0 < 0.3 else BL)


def _band(bm, rng, p0, p1, z: float, th: float, out: float = 0.14, h: float = 0.26) -> None:
    """띠돌(가로로 튀어나온 긴 돌 줄) — 높은 탑의 층을 나눠 크기가 읽히게."""
    _wall(bm, rng, p0, p1, th, z, z + h, course=h, ln=(1.4, 2.4), out=out)


def _merlons_line(bm, rng, p0, p1, z: float, th: float, h: float = 1.1, w: float = 0.85, gap: float = 0.55,
                  skip=None, out: float = 0.0) -> None:
    """성가퀴: 벽 바깥 테(두께 th) 위 돌 턱. skip(t) → 그 자리 무너짐(없음)."""
    p0, p1 = Vector(p0), Vector(p1)
    dv = p1 - p0
    L = dv.length
    d = dv / L
    nrm = Vector((d.y, -d.x))
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    t = gap * 0.5
    while t + w * 0.7 < L:
        ww = min(w, L - t - 0.02)
        if not (skip and skip(t + ww / 2)):
            hh = h * (rng.uniform(0.45, 0.7) if rng.random() < 0.16 else rng.uniform(0.92, 1.04))
            c = p0 + d * (t + ww / 2) + nrm * out
            _stone(bm, rng, (c.x, c.y, z + hh / 2), (ww, th, hh), rot @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Z"))
        t += ww + gap


# ------------------------------------------------------------------ 네모 탑

def _square_tower(bm, rng, x0: float, x1: float, y0: float, y1: float, H: float, th: float, *,
                  south: list, east: list, bands=(), broken=None, east_from: float = 0.0, plinth: float = 1.2) -> None:
    """네모 탑(바깥 테두리 x0~x1 · y0~y1): 남(-y)·동(+x) 면은 돌을 엇물려 쌓고(모서리 돌이 줄마다 번갈아 남·동 면을 덮음),
    북·서 면은 판(바깥은 카메라에 안 보인다). south·east = 그 면 Opening 목록(t는 서→동 / 남→북, 바깥 모서리부터),
    broken(t, side) → 판 벽(side 'n' 서→동 · 'w' 남→북)의 무너진 꼭대기 높이. east_from = 동쪽 면을 이 높이부터 돌로(밑은 붙은 건물)."""
    cx0, cx1, cy0, cy1 = x0 + th / 2, x1 - th / 2, y0 + th / 2, y1 - th / 2
    # 굽(바깥으로 0.24 튀어나온 아랫단)
    _wall(bm, rng, (x0, cy0), (x1 + 0.24, cy0), th + 0.24, -0.1, plinth, course=0.6, out=0.12)
    if east_from < plinth:
        _wall(bm, rng, (cx1, y0 + th), (cx1, y1), th + 0.24, -0.1, plinth, course=0.6, out=0.12)
    # 남쪽 면: 짝수 줄은 동쪽 모서리까지, 홀수 줄은 동쪽 벽 두께만큼 짧게(그 줄은 동쪽 벽 돌이 모서리)
    _wall(bm, rng, (x0, cy0), (x1, cy0), th, plinth, H, holes=south, ends=lambda r: (0.0, 0.0 if r % 2 == 0 else th))
    _wall(bm, rng, (cx1, y0), (cx1, y1), th, max(plinth, east_from), H, holes=east,
          ends=lambda r: (th if r % 2 == 0 else 0.0, 0.0))
    hn = broken or (lambda t, side: H)
    n = 4
    for k in range(n):   # 북쪽 판 벽(조각마다 꼭대기 높이 따로)
        xa, xb = x0 + (x1 - th - x0) * k / n, x0 + (x1 - th - x0) * (k + 1) / n
        top = hn((xa + xb) / 2 - x0, "n")
        _slab(bm, ((xa + xb) / 2, cy1, top / 2 - 0.05), (xb - xa + 0.01, th, top + 0.1))
    for k in range(n):   # 서쪽 판 벽
        ya, yb = y0 + th + (y1 - y0 - 2 * th) * k / n, y0 + th + (y1 - y0 - 2 * th) * (k + 1) / n
        top = hn((ya + yb) / 2 - y0, "w")
        _slab(bm, (cx0, (ya + yb) / 2, top / 2 - 0.05), (th, yb - ya + 0.01, top + 0.1))
    for zb in bands:     # 띠돌(0.16 튀어나옴)
        _band(bm, rng, (x0 - 0.16, cy0), (x1 + 0.16, cy0), zb, th + 0.16, out=0.08)
        if zb >= east_from:
            _band(bm, rng, (cx1, y0 + 0.4), (cx1, y1), zb, th + 0.16, out=0.08)


def _tower_top(bm, rng, x0: float, x1: float, y0: float, y1: float, H: float, th: float, *, hole=None,
               skip=None, mh: float = 1.1) -> None:
    """꼭대기(바깥 테두리 기준): 판석 바닥(벽 위보다 1m 낮게) + 바깥 테 성가퀴(skip(t, side) 자리 빼고) + 무너진 구멍(속 어둠)."""
    zf = H - 1.0
    ix0, ix1, iy0, iy1 = x0 + th, x1 - th, y0 + th, y1 - th
    step = 1.15
    y = iy0
    while y < iy1 - 0.05:
        yb = min(y + step, iy1)
        x = ix0
        while x < ix1 - 0.05:
            xb = min(x + step * rng.uniform(0.8, 1.2), ix1)
            cx, cy = (x + xb) / 2, (y + yb) / 2
            if not (hole and math.hypot(cx - hole[0], cy - hole[1]) < hole[2] * rng.uniform(0.85, 1.15)):
                _plain(bm, rng, (cx, cy, zf - 0.1), (xb - x - 0.03, yb - y - 0.03, 0.2),
                       Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z"), FL)
            x = xb
        y = yb
    if hole:   # 뚫린 구멍 밑 어둠(층이 무너져 속이 빈 탑) + 걸린 들보 토막
        _slab(bm, ((ix0 + ix1) / 2, (iy0 + iy1) / 2, zf - 1.6), (ix1 - ix0, iy1 - iy0, 0.2), I, DK)
        hx, hy = hole[0], hole[1]
        C._beam(bm, (hx - hole[2] * 1.1, hy - 0.3, zf - 0.35), (hx + hole[2] * 0.6, hy + 0.2, zf - 0.9), 0.24, 0.24, WD)
    sk = skip or (lambda t, side: False)
    mt = 0.5
    _merlons_line(bm, rng, (x0 + 0.05, y0 + mt / 2), (x1 - 0.05, y0 + mt / 2), H, mt, mh, skip=lambda t: sk(t, "s"))
    _merlons_line(bm, rng, (x1 - mt / 2, y0 + 0.6), (x1 - mt / 2, y1 - 0.05), H, mt, mh, skip=lambda t: sk(t, "e"))
    _merlons_line(bm, rng, (x1 - 0.6, y1 - mt / 2), (x0 + 0.05, y1 - mt / 2), H, mt, mh, skip=lambda t: sk(t, "n"))
    _merlons_line(bm, rng, (x0 + mt / 2, y1 - 0.6), (x0 + mt / 2, y0 + 0.6), H, mt, mh, skip=lambda t: sk(t, "w"))


# ------------------------------------------------------------------ 팔각 계단탑 · 첨탑

def _prism(bm, cx: float, cy: float, r: float, z0: float, z1: float, mat: int = BL) -> None:
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=8, radius1=r, radius2=r, depth=z1 - z0)
    bmesh.ops.transform(b, matrix=Matrix.Translation((cx, cy, (z0 + z1) / 2)) @ Matrix.Rotation(math.pi / 8, 4, "Z"),
                        verts=b.verts[:])
    for f in b.faces:
        f.material_index = mat
    K2._merge(bm, b)


def _oct_tower(bm, rng, cx: float, cy: float, r: float, z0: float, z1: float, *, cone: float, slits=(), hidden=None) -> None:
    """팔각 탑(줄마다 면 8개에 돌 한두 개) + 처마 띠 + 원뿔 지붕(판돌 색) + 꼭대기 쇠 장식.
    면 k의 바깥 방향 = 45°×(k+1)(0 북동 · 5 남 · 6 남동 · 7 동). slits = [(면, 높이)] 좁은 창(어둠). hidden(nx, ny) → 안 쌓는 면."""
    k8 = 8
    corners = [Vector((cx + r * math.cos(math.tau * (k + 0.5) / k8), cy + r * math.sin(math.tau * (k + 0.5) / k8))) for k in range(k8)]
    z = z0
    row = 0
    while z < z1 - 0.05:
        h = min(0.58 * rng.uniform(0.88, 1.12), z1 - z)
        for k in range(k8):
            a, b = corners[k], corners[(k + 1) % k8]
            mid = (a + b) / 2
            nn = Vector((mid.x - cx, mid.y - cy)).normalized()
            if hidden and hidden(nn.x, nn.y):
                continue
            split = row % 2 == 1 and rng.random() < 0.5
            parts = [(0.0, 0.5), (0.5, 1.0)] if split else [(0.0, 1.0)]
            rot = Matrix.Rotation(math.atan2((b - a).y, (b - a).x), 4, "Z")
            for ta, tb in parts:
                pa, pb = a.lerp(b, ta), a.lerp(b, tb)
                c = (pa + pb) / 2 - nn * min(0.32, r * 0.5)
                _stone(bm, rng, (c.x, c.y, z + h / 2), ((pb - pa).length + 0.03, min(0.64, r), h - 0.02), rot)
            for kk, zz in slits:
                if kk == k and abs(zz - (z + h / 2)) < h * 0.55:
                    _slab(bm, (mid.x + nn.x * 0.012, mid.y + nn.y * 0.012, zz), (0.17, 0.03, 0.85), rot, DK)
        z += h
        row += 1
    _prism(bm, cx, cy, r * 1.1, z1, z1 + 0.2)
    re = r * 1.24
    base = [bm.verts.new((cx + re * math.cos(math.tau * (k + 0.5) / k8), cy + re * math.sin(math.tau * (k + 0.5) / k8), z1 + 0.16))
            for k in range(k8)]
    apex = bm.verts.new((cx, cy, z1 + cone))
    for k in range(k8):
        f = bm.faces.new((base[k], base[(k + 1) % k8], apex))
        f.material_index = SL
    f = bm.faces.new(list(reversed(base)))
    f.material_index = SL
    C._beam(bm, (cx, cy, z1 + cone - 0.25), (cx, cy, z1 + cone + 0.85), 0.07, 0.07, WD)


# ------------------------------------------------------------------ 무너진 성

def _lerp_pts(pts: list):
    def f(t: float) -> float:
        for (ta, za), (tb, zb) in zip(pts, pts[1:]):
            if ta <= t <= tb:
                return za + (zb - za) * (t - ta) / (tb - ta)
        return pts[-1][1] if t > pts[-1][0] else pts[0][1]
    return f


def make_giant_keep(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # --- 큰 탑(동쪽): 바깥 x 2.5 ~ 10.5, y -4 ~ 4, 벽 18m(+성가퀴 1.1), 벽 두께 1.4
    kx0, kx1, ky0, ky1, KH, kth = 2.5, 10.5, -4.0, 4.0, 18.0, 1.4
    ks = [Opening("round", 4.0, 2.1, 0.0, 2.9),                                  # 남쪽 아래 문(속 어둠)
          Opening("point", 4.0, 1.0, 6.9, 8.6, 0.6), Opening("rect", 2.2, 0.55, 10.9, 12.0),
          Opening("rect", 5.8, 0.55, 10.9, 12.0), Opening("point", 4.0, 0.9, 14.1, 15.4, 0.5)]
    ke = [Opening("rect", 2.6, 0.55, 8.0, 9.1), Opening("point", 5.2, 0.9, 13.4, 14.8, 0.5)]

    def k_broken(t: float, side: str) -> float:   # 북서 모서리가 무너짐(북 면 서쪽 끝 · 서 면 북쪽 끝)
        if side == "n":
            return KH - max(0.0, 4.5 - t) * 0.9
        return KH - max(0.0, t - 3.2) * 0.85

    _square_tower(bm, rng, kx0, kx1, ky0, ky1, KH, kth, south=ks, east=ke, bands=(6.4, 12.6), broken=k_broken)
    _tower_top(bm, rng, kx0, kx1, ky0, ky1, KH, kth, hole=(kx0 + 2.1, ky1 - 2.1, 1.7),
               skip=lambda t, side: (side == "n" and t > 3.6) or (side == "w" and t < 4.4))
    # --- 작은 탑(서쪽): 바깥 x -13 ~ -7.5, y -2.75 ~ 2.75, 벽 13m
    tx0, tx1, ty0, ty1, TH, tth = -13.0, -7.5, -2.75, 2.75, 13.0, 1.2
    ts = [Opening("point", 2.75, 0.8, 4.6, 6.0, 0.45), Opening("point", 2.75, 0.8, 8.9, 10.2, 0.45)]
    te = [Opening("rect", 2.2, 0.5, 10.3, 11.3)]
    _square_tower(bm, rng, tx0, tx1, ty0, ty1, TH, tth, south=ts, east=te, bands=(7.6,), east_from=8.6,
                  broken=lambda t, side: TH - max(0.0, 2.8 - t) * 1.1 if side == "w" else TH)
    _tower_top(bm, rng, tx0, tx1, ty0, ty1, TH, tth, hole=(tx0 + 1.6, ty0 + 1.7, 1.1), mh=1.0,
               skip=lambda t, side: (side == "s" and t < 1.4) or side == "w")
    # --- 사이 성벽(지붕 없는 홀): 앞벽 가운데 y -1.9(두께 1.4), 뒷벽 y 2.0(두께 1.2), x = 두 탑 사이
    hx0, hx1 = tx1, kx0
    L = hx1 - hx0
    fy = -1.9
    wins = [Opening("point", t, 1.5, 2.7, 5.5, 1.45, dark=False, ring=0.46) for t in (L * 0.17, L * 0.5, L * 0.83)]
    hall_top = _lerp_pts([(0.0, 8.4), (1.1, 9.2), (2.3, 7.6), (3.4, 6.7), (4.6, 7.4), (5.4, 8.6), (6.9, 9.3), (8.3, 8.8), (L, 9.6)])
    _wall(bm, rng, (hx0, fy), (hx1, fy), 1.4, -0.1, 9.6, holes=wins, top=hall_top)
    t = 0.3   # 앞벽 위 성가퀴(꼭대기가 남은 곳만, 무너진 높이에 앉힘)
    while t < L - 0.7:
        zt = min(hall_top(t), hall_top(t + 0.4), hall_top(t + 0.8))
        if zt >= 8.7:
            hh = rng.uniform(0.85, 1.05)
            _stone(bm, rng, (hx0 + t + 0.4, fy - 0.45, zt + hh / 2 - 0.05), (0.8, 0.5, hh), Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Z"))
        t += 1.35
    # 버팀벽(창 사이 둘): 폭 0.92, 앞으로 1.25 → 1.0(위로 갈수록 얇게), 높이 7.2, 비스듬한 갓돌
    for bt in (L / 3, 2 * L / 3):
        bx = hx0 + bt
        z = -0.1
        while z < 7.15:
            h = min(0.6 * rng.uniform(0.9, 1.1), 7.2 - z)
            dep = 1.25 - 0.25 * (z / 7.2)
            _stone(bm, rng, (bx, fy - 0.7 - dep / 2, z + h / 2), (0.92, dep, h - 0.02), I)
            z += h
        C._box(bm, (bx, fy - 1.2, 7.4), (1.02, 1.3, 0.3), Matrix.Rotation(0.55, 4, "X"), BL)
    # 첫 버팀벽 위 뾰족 첨탑(시안 a05 성벽 가운데 원뿔)
    _oct_tower(bm, rng, hx0 + L / 3, fy - 1.05, 0.6, 7.45, 10.0, cone=2.7)
    # 뒷벽(더 많이 무너짐 — 안쪽 면이 앞벽 너머로 보인다)
    back_top = _lerp_pts([(0.0, 7.8), (1.5, 6.4), (3.0, 7.1), (4.6, 5.2), (6.0, 6.0), (7.4, 7.6), (L, 8.2)])
    bwins = [Opening("point", t, 1.3, 2.9, 5.2, 1.2, dark=False, ring=0.4) for t in (L * 0.17, L * 0.83)]
    _wall(bm, rng, (hx0, 2.0), (hx1, 2.0), 1.2, -0.1, 8.2, holes=bwins, top=back_top, course=0.66)
    # 홀 바닥: 무너진 돌 더미(지붕·윗벽이 떨어진 것) + 걸친 들보
    for _ in range(24):
        x = rng.uniform(hx0 + 0.4, hx1 - 0.4)
        y = rng.uniform(-1.0, 1.2)
        s = rng.uniform(0.45, 1.0)
        C._blk(bm, rng, (x, y, s * 0.3), (s * rng.uniform(1.0, 1.6), s, s * 0.7),
               Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"), BL)
    C._beam(bm, (hx0 + 1.0, -0.9, 0.2), (hx0 + 3.4, 1.3, 2.6), 0.3, 0.3, WD)
    C._beam(bm, (hx1 - 1.2, 1.2, 0.25), (hx1 - 3.8, -0.7, 1.4), 0.28, 0.28, WD)
    # --- 큰 탑 동쪽 팔각 계단탑(원뿔 지붕, 시안 a05 오른쪽 작은 탑)
    _oct_tower(bm, rng, kx1 + 0.7, 1.6, 1.75, -0.1, 12.4, cone=4.4, slits=[(6, 3.8), (7, 6.6), (6, 9.6), (5, 7.9)],
               hidden=lambda nx, ny: nx < -0.5)

    # --- 밑동: 떨어진 큰 돌 + 작은 깨진 돌(앞 마당 쪽은 바깥 면에서 1.4m 안 — 걷는 곳에 안 닿게)
    def front(x: float) -> float:
        if x < tx1:
            return ty0 - 0.24
        if x < kx0:
            return fy - 0.7 - (1.25 if any(abs(x - (hx0 + bt)) < 0.6 for bt in (L / 3, 2 * L / 3)) else 0.0)
        if x < kx1 + 0.24:
            return ky0 - 0.24
        return -0.25
    heap = [(hx0 + 3.4, 1.0), (tx0 + 1.2, 0.7), (kx1 + 1.6, 0.8)]   # 무너진 자리 밑 더미(가운데 x, 높이)
    for hx, hh in heap:
        for k in range(9):
            x = hx + rng.uniform(-1.3, 1.3)
            y = front(x) - rng.uniform(0.15, 0.8)
            s = rng.uniform(0.45, 0.85)
            z = s * 0.3 + (hh * (1 - abs(x - hx) / 1.4) if k > 3 else 0.0) * 0.6
            C._blk(bm, rng, (x, y, z), (s * rng.uniform(1.1, 1.6), s, s * 0.7),
                   Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 4, "Y"), BL)
    for _ in range(10):
        x = rng.uniform(tx0, kx1 + 2.2)
        s = rng.uniform(0.5, 1.0)
        C._blk(bm, rng, (x, front(x) - rng.uniform(0.35, 0.8), s * 0.26), (s * rng.uniform(1.1, 1.7), s, s * 0.72),
               Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Y"), BL)
    for _ in range(46):
        x = rng.uniform(tx0 - 0.3, kx1 + 2.6)
        before = set(bm.faces)
        R._rock(bm, rng, Vector((x, front(x) - rng.uniform(0.15, 1.0), 0.04)),
                Vector((rng.uniform(0.3, 0.6), rng.uniform(0.25, 0.5), rng.uniform(0.2, 0.4))),
                Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
        for f in bm.faces:
            if f not in before:
                f.material_index = RB
    return C._finish("giant_keep", bm, MATS, 0.6)


def makers(ruins_kit, camp_kit, camp_kit2) -> dict:
    global R, C, K2
    R, C, K2 = ruins_kit, camp_kit, camp_kit2
    if "keep_block" not in R.M:   # 게임에서 = 통돌 + 흐린 하늘빛 채움(EnvKit.MATS)
        R.M["keep_block"] = R._flat_mat("keep_block", (0.42, 0.41, 0.4, 1.0), 0.0, 0.9)
    return {"giant_keep": lambda: make_giant_keep(301)}
