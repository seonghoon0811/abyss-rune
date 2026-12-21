"""R1 잿빛 폐허 — 무너진 성읍·농가 가장자리 모델(g1.3.129) — ruins_kit.py가 불러 makers()에 더한다.

성훈 님 12-21 11:16 직접 플레이 「너무 똑같은 오브젝트만 활용한 거 같은데. 특색에 맞게 레퍼런스를 활용해서 종류가 더 다양해야 해」.
세어 보니 들판 걷는 곳 곁(12m 안)에 같은 바위 3종 2,274개·죽은 나무 3종 523개·그루터기 324개 — 가장자리 48곳 중 17곳이 '숲'이라
길마다 죽은 나무와 바위만 늘어섰다. 월드 설계 v2 8장 「R1 잿빛 폐허에서만 쓰는 것」(지붕 무너진 돌집 · 무너진 골목 아치 · 우물 ·
꺼진 거리 등불 · 밭 둑과 말라 죽은 밭 · 잿더미 화로)과 시안 a01(잿빛 들판 등불 마을: 쇠 등 기둥 · 맨가지 나무 · 흙길 · 울타리 말뚝),
a01r·a07(등불 마을 골목 · 삼켜진 마을: 아래층 돌 + 위층 나무 뼈대 집, 튀어나온 위층, 돌 굴뚝)으로 짓는다.

- town_house_a: 2층 성읍 집 폐허 — 아래층 돌(문 아치·네모 창), 위층 나무 뼈대(앞으로 0.35m 튀어나옴)에 흙벽이 군데군데 남음,
  지붕은 동쪽 끝만 판돌이 남고 나머지는 서까래 뼈만(몇 개는 부러져 집 안으로), 서쪽 박공 돌 굴뚝, 집 안 무너진 돌·들보.
- town_house_b: 1층 돌집 껍데기 — 돌 박공 둘(서쪽은 무너짐, 동쪽은 둥근 창 + 굴뚝), 서까래 몇 개와 떨어진 용마루.
- town_corner: ㄱ자로 남은 집 모서리(모서리가 가장 높고 위층 나무 뼈대 한 칸이 붙어 있음).
- town_arch: 무너진 골목 아치(돌 기둥 둘 + 둥근 아치 + 양쪽 날개 담).
- town_lamp / town_lamp_b: 꺼진 거리 쇠 등(시안 a01 s202 등 기둥) / 부러져 쓰러진 것.
- town_well: 무너진 우물(돌 고리 + 부러진 도르래 기둥 + 쓰러진 두레박).
- town_fence: 부서진 나무 울타리(말뚝 다섯 + 가로대, 하나는 쓰러짐).
- field_dead: 말라 죽은 밭(이랑 여섯 + 죽은 줄기) + 흙 밭둑.
- hay_rot: 썩어 주저앉은 짚더미 + 기운 장대.
- ash_brazier: 식은 쇠 화로(재 무더기 + 탄 장작 끝, 둘레에 흘린 재).
좌표: Blender Z 위, 바닥 가운데 원점(밑면 z = 0). 앞 = -y. 게임은 가장자리에 아무 방향으로 돌려 놓으므로 네 면 모두 짓는다.
삼각형: 1.6m 밑 돌만 모서리를 깎고(주인공 곁에서 가까이 보이는 곳) 위는 꼭짓점을 흔든 상자(castle_kit._plain).
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector  # noqa: E402

R = None   # ruins_kit
C = None   # camp_kit
K2 = None  # camp_kit2
K = None   # castle_kit(쌓은 벽·아치 구멍)
I = Matrix.Identity(4)

# 재질 번호 — 0~5는 castle_kit 번호와 같게 둔다(K._wall · K._arch_ring이 BL·DK를 쓴다)
BL, FL, DK, SL, WD, RB, DB, PL, IR, GL, SO, GD, DT, AS, GY, RP, WT, HS = range(18)
MATS = ["ruin_block", "flag_stone", "rune_crack", "roof_slate", "ruin_wood", "rubble_stone", "daub", "plank",
        "lamp_iron", "lamp_crystal", "soil_tilled", "grass_dead", "ruin_dirt", "ash_pile", "herb_dry", "tent_rope", "water", "hay_straw"]


def _finish(name: str, bm, uv: float = 0.7):
    return C._finish(name, bm, MATS, uv)


def _new(bm, before: set, mat: int) -> None:
    for f in bm.faces:
        if f not in before:
            f.material_index = mat


def _rock(bm, rng, at, size, mat: int = RB) -> None:
    before = set(bm.faces)
    R._rock(bm, rng, Vector(at), Vector(size), Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
    _new(bm, before, mat)


def _wall(bm, rng, p0, p1, th, z0, z1, bevel_to: float = 1.6, **kw) -> None:
    """castle_kit._wall(돌 줄) — 모서리 깎은 돌은 bevel_to 밑만(삼각형 예산)."""
    old = K.BEVEL_Z
    K.BEVEL_Z = bevel_to
    try:
        K._wall(bm, rng, p0, p1, th, z0, z1, **kw)
    finally:
        K.BEVEL_Z = old


def _beam(bm, p0, p1, w: float, h: float | None = None, mat: int = WD) -> None:
    C._beam(bm, Vector(p0), Vector(p1), w, h if h is not None else w, mat)


def _panel(bm, rng, a: Vector, b: Vector, z0: float, z1: float, inset: Vector, mat: int = DB, th: float = 0.1) -> None:
    """나무 뼈대 사이 흙벽 판(a → b 바닥선, z0 → z1). 가장자리를 조금 흔들어 손으로 바른 듯."""
    a, b = Vector((a[0], a[1], 0.0)), Vector((b[0], b[1], 0.0))
    d = b - a
    c = (a + b) / 2 + Vector(inset)
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.01, 0.01), 4, "X")
    C._box(bm, (c.x, c.y, (z0 + z1) / 2), (d.length - 0.02, th, z1 - z0 - 0.02), rot, mat)


def _plain(bm, rng, c, size, rot: Matrix, mat: int) -> None:
    K._plain(bm, rng, Vector(c), size, rot, mat)


def _chimney(bm, rng, x: float, y: float, z0: float, z1: float, w: float, d: float) -> None:
    """돌 굴뚝(돌 상자 줄, 위가 조금 좁음) + 갓돌 + 그을린 구멍."""
    z = z0
    row = 0
    while z < z1 - 0.1:
        h = rng.uniform(0.28, 0.38)
        k = 1.0 - 0.12 * (z - z0) / max(1.0, z1 - z0)
        ww, dd = w * k, d * k
        if row % 2 == 0:
            parts = [((x, y - dd / 2 + 0.12), (ww, 0.24)), ((x, y + dd / 2 - 0.12), (ww, 0.24)),
                     ((x - ww / 2 + 0.12, y), (0.24, dd - 0.48)), ((x + ww / 2 - 0.12, y), (0.24, dd - 0.48))]
        else:
            parts = [((x - ww / 2 + 0.12, y), (0.24, dd)), ((x + ww / 2 - 0.12, y), (0.24, dd)),
                     ((x, y - dd / 2 + 0.12), (ww - 0.48, 0.24)), ((x, y + dd / 2 - 0.12), (ww - 0.48, 0.24))]
        for (cx, cy), (sx, sy) in parts:
            mk = C._blk if z < 1.6 else (lambda b, r, c, s, ro, m: _plain(b, r, c, s, ro, m))
            mk(bm, rng, (cx + rng.uniform(-0.01, 0.01), cy, z + h / 2), (sx - 0.02, sy - 0.02, h - 0.02),
               Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z"), BL)
        z += h
        row += 1
    C._box(bm, (x, y, z + 0.05), (w * 0.95 + 0.1, d * 0.95 + 0.1, 0.1), I, BL)
    C._box(bm, (x, y, z + 0.06), (w * 0.95 - 0.5, d * 0.95 - 0.5, 0.1), I, DK)


def _rafter(bm, rng, x: float, y_eave: float, z_eave: float, y_ridge: float, z_ridge: float, keep: float = 1.0) -> None:
    """서까래 하나(keep < 1이면 처마 쪽에서 그 비율만 남고 부러짐 — 끝을 깎아 쪼개진 듯)."""
    p0 = Vector((x, y_eave, z_eave))
    p1 = Vector((x, y_ridge, z_ridge))
    if keep < 1.0:
        p1 = p0.lerp(p1, keep)
        p1 += Vector((rng.uniform(-0.05, 0.05), 0, rng.uniform(-0.12, 0.0)))
    _beam(bm, p0, p1, 0.13, 0.16)


def _fallen_beam(bm, rng, c: Vector, ln: float, yaw: float, tilt: float, w: float = 0.2) -> None:
    rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt, 4, "Y")
    d = rot @ Vector((ln / 2, 0, 0))
    _beam(bm, c - d, c + d, w, w * rng.uniform(0.9, 1.15))


def _debris(bm, rng, cx: float, cy: float, rx: float, ry: float, n: int, size: float = 1.0) -> None:
    """무너져 쌓인 돌·탄 나무 조각(집 안·담 밑)."""
    for _ in range(n):
        a = rng.uniform(0, math.tau)
        rr = math.sqrt(rng.random())
        x, y = cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr
        s = rng.uniform(0.25, 0.6) * size * (1.2 - 0.5 * rr)
        if rng.random() < 0.55:
            sz = (s * rng.uniform(1.0, 1.6), s * rng.uniform(0.7, 1.1), s * rng.uniform(0.5, 0.8))
            rot = (Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"))
            C._blk(bm, rng, (x, y, sz[2] * 0.3 + (1 - rr) * 0.25), sz, rot, BL)
        else:
            _rock(bm, rng, (x, y, s * 0.25 + (1 - rr) * 0.2), (s * 1.2, s, s * 0.8))


# ------------------------------------------------------------------ 2층 성읍 집

def make_house_a(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    L, W, th = 7.2, 5.4, 0.6
    G, U, RZ, J = 2.9, 5.2, 7.5, 0.35   # 아래층 꼭대기 · 위층 꼭대기 · 용마루 · 위층 튀어나옴
    xa, xb = -L / 2, L / 2
    yf, yk = -W / 2 + th / 2, W / 2 - th / 2   # 앞·뒤 벽 가운데 선
    xw, xe = xa + th / 2, xb - th / 2

    def dip(t0, t1, lo, hi=G):
        return lambda t: lo + (hi - lo) * min(1.0, max(0.0, abs(t - (t0 + t1) / 2) / ((t1 - t0) / 2)) ** 1.6)

    front_top = dip(5.2, 7.6, 1.7)
    # 아래층 돌 벽 — 앞(문 아치 + 창 둘), 동(창), 뒤(창 + 무너진 곳), 서(굴뚝 자리)
    _wall(bm, rng, (xa, yf), (xb, yf), th, 0.0, G, course=0.48, ln=(0.5, 1.15),
          holes=[K.Opening("round", 1.7, 1.05, 0.0, 1.95, dark=False, ring=0.34),
                 K.Opening("rect", 3.9, 0.85, 0.95, 1.95, dark=False),
                 K.Opening("rect", 5.6, 0.85, 0.95, 1.95, dark=False)],
          top=front_top)
    _wall(bm, rng, (xe, yf + th / 2), (xe, yk - th / 2), th, 0.0, G, course=0.48, ln=(0.5, 1.15),
          holes=[K.Opening("rect", 2.1, 0.8, 1.0, 1.9, dark=False)], top=lambda t: G - 0.35 * max(0.0, 1.2 - t))
    _wall(bm, rng, (xb, yk), (xa, yk), th, 0.0, G, course=0.48, ln=(0.5, 1.15),
          holes=[K.Opening("rect", 4.8, 0.8, 1.0, 1.9, dark=False)], top=dip(1.0, 3.2, 1.9))
    _wall(bm, rng, (xw, yk - th / 2), (xw, yf + th / 2), th, 0.0, G, course=0.48, ln=(0.5, 1.15))
    # 위층 나무 뼈대(앞은 J만큼 튀어나옴) — 문턱 들보·기둥·가새·중간 띠·윗 도리, 흙벽 판은 군데군데만
    ys = [yf - J, yk]
    # 장선(앞으로 튀어나온 끝이 보임)
    for k in range(9):
        x = xa + 0.35 + k * (L - 0.7) / 8
        if rng.random() < 0.25:
            continue
        y_end = yk + 0.1 if rng.random() > 0.2 else rng.uniform(-0.5, 1.2)
        _beam(bm, (x, yf - J - 0.12, G + 0.1), (x, y_end, G + 0.1), 0.16, 0.2)
    sill_z = G + 0.3
    for y in ys:
        # 앞 동쪽(무너진 곳) 위 문턱 들보는 끊겨 있음
        if y < 0:
            _beam(bm, (xa - 0.05, y, sill_z), (4.6 + xa, y, sill_z), 0.22, 0.22)
            _beam(bm, (4.6 + xa, y, sill_z), (5.6 + xa, y - 0.1, sill_z - 0.45), 0.22, 0.22)   # 끝이 처져 매달림
        else:
            _beam(bm, (xa - 0.05, y, sill_z), (xb + 0.05, y, sill_z), 0.22, 0.22)
    for x in (xa, xb):
        _beam(bm, (x, ys[0], sill_z), (x, ys[1], sill_z), 0.22, 0.22)
    bays = 6
    bx = [xa + k * L / bays for k in range(bays + 1)]
    for side, y in enumerate(ys):
        tops = []
        for k, x in enumerate(bx):
            gone = side == 0 and x > xa + 4.7
            if gone:
                tops.append(None)
                continue
            top = U
            if rng.random() < 0.22 and 0 < k < bays:
                top = sill_z + rng.uniform(0.6, 1.5)   # 타서 부러진 기둥
            _beam(bm, (x, y, sill_z + 0.11), (x, y, top), 0.2, 0.2)
            tops.append(top)
        for k in range(bays):
            t0, t1 = tops[k], tops[k + 1]
            a, b = bx[k], bx[k + 1]
            if t0 is None or t1 is None:
                continue
            full = t0 >= U - 0.01 and t1 >= U - 0.01
            if full:
                _beam(bm, (a, y, U), (b, y, U), 0.2, 0.2)
            rail = sill_z + 1.0
            if min(t0, t1) > rail:
                _beam(bm, (a + 0.1, y, rail), (b - 0.1, y, rail), 0.16, 0.16)
            if full and k % 2 == side % 2:   # 가새(한 칸 건너)
                _beam(bm, (a + 0.1, y, sill_z + 0.2), ((a + b) / 2, y, U - 0.15), 0.14, 0.14)
            inset = Vector((0, 0.02 if y > 0 else -0.02, 0))
            r = rng.random()
            lo_top = min(rail, t0, t1)
            if r < 0.7 and lo_top > sill_z + 0.4:
                _panel(bm, rng, Vector((a + 0.1, y)), Vector((b - 0.1, y)), sill_z + 0.11, lo_top, inset)
            if full and k not in (1, 4) and rng.random() < 0.55:   # 1·4칸 = 위층 창(비어 있음)
                _panel(bm, rng, Vector((a + 0.1, y)), Vector((b - 0.1, y)), rail + 0.08, U - 0.1, inset)
    # 옆(동·서) 위층: 동쪽 박공은 뼈대 + 흙벽이 남고, 서쪽은 굴뚝 곁 기둥만
    for x, keep in ((xb, True), (xa, False)):
        n = 4
        yy = [ys[0] + k * (ys[1] - ys[0]) / n for k in range(n + 1)]
        for k, y in enumerate(yy):
            if not keep and 0 < k < n and rng.random() < 0.6:
                continue
            _beam(bm, (x, y, sill_z + 0.11), (x, y, U), 0.2, 0.2)
        if keep:
            _beam(bm, (x, ys[0], U), (x, ys[1], U), 0.2, 0.2)
            yr = (ys[0] + ys[1]) / 2
            for k in range(n):
                a, b = yy[k], yy[k + 1]
                if rng.random() < 0.75:
                    _panel(bm, rng, Vector((x, a + 0.1)), Vector((x, b - 0.1)), sill_z + 0.11, U - 0.1,
                           Vector((0.02, 0, 0)))
            # 박공(세모): 가운데 왕기둥 + 짧은 기둥 + 흙벽 두 장
            _beam(bm, (x, yr, U), (x, yr, RZ - 0.1), 0.2, 0.2)
            for s in (-1, 1):
                ym = yr + s * (yr - ys[0]) * 0.5
                zm = U + (RZ - U) * 0.5
                _beam(bm, (x, ym, U), (x, ym, zm), 0.16, 0.16)
                _panel(bm, rng, Vector((x, yr + s * 0.12)), Vector((x, ym - s * 0.1)), U + 0.1, zm + 0.25, Vector((0.02, 0, 0)))
    # 지붕: 서까래(동쪽 끝 판돌 지붕 밑은 다 남고, 서쪽으로 갈수록 부러지거나 없음) + 용마루 일부
    yr = (ys[0] + ys[1]) / 2
    for k in range(13):
        x = xa + 0.2 + k * (L - 0.4) / 12
        east = x > xb - 2.4
        for ye in (ys[0] - 0.35, ys[1] + 0.35):
            if east:
                _rafter(bm, rng, x, ye, U - 0.12, yr, RZ)
            elif rng.random() < 0.55:
                _rafter(bm, rng, x, ye, U - 0.12, yr, RZ, keep=rng.uniform(0.25, 0.85))
    _beam(bm, (xb - 3.4, yr, RZ + 0.05), (xb + 0.3, yr, RZ + 0.05), 0.22, 0.22)
    _beam(bm, (xb - 3.4, yr, RZ + 0.05), (xb - 4.6, yr + 0.4, RZ - 1.1), 0.2, 0.2)   # 부러져 처진 용마루
    for ye in (ys[0] - 0.4, ys[1] + 0.4):   # 남은 판돌 지붕(동쪽 끝 2.2m)
        K2._shingle_roof(bm, rng, xb - 2.2, xb + 0.35, ye, U - 0.05, yr, RZ + 0.02, SL, row_len=0.52, lap=0.18)
    # 집 안으로 떨어진 서까래·들보, 무너진 돌 무더기(앞 동쪽 무너진 곳 안팎)
    _fallen_beam(bm, rng, Vector((-1.2, 0.4, 1.3)), 3.6, 0.4, 0.55)
    _fallen_beam(bm, rng, Vector((0.6, -0.6, 0.55)), 3.0, -0.9, 0.18)
    _fallen_beam(bm, rng, Vector((-2.2, -1.0, 0.25)), 2.4, 1.3, 0.05, 0.16)
    _debris(bm, rng, 2.4, -1.2, 1.5, 1.0, 14)
    _debris(bm, rng, 2.6, -3.3, 1.3, 0.6, 8, 0.9)
    _debris(bm, rng, -0.8, 3.2, 1.6, 0.5, 6, 0.8)
    for _ in range(9):   # 떨어진 판돌
        c = Vector((rng.uniform(0.5, 3.4), rng.uniform(-3.4, 3.4), 0.04))
        if abs(c.y) < 2.0 and rng.random() < 0.5:
            continue
        C._box(bm, c, (0.32, 0.5, 0.04), Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @
               Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X"), SL)
    # 서쪽 박공 굴뚝(벽 속에서 지붕 위로)
    _chimney(bm, rng, xw, 0.9, 0.0, RZ + 1.0, 0.95, 1.1)
    # 문 옆 쇠 등 걸이(꺼진 등) + 위층 창 덧문 하나가 매달림
    _beam(bm, (0.2 + xa, yf - th / 2, 2.45), (0.2 + xa, yf - th / 2 - 0.45, 2.45), 0.04, 0.04, IR)
    C._lantern(bm, Vector((0.2 + xa, yf - th / 2 - 0.45, 2.15)), IR, GL, 0.9)
    hx = bx[1] + 0.12
    rot = Matrix.Rotation(-1.2, 4, "Z") @ Matrix.Rotation(0.35, 4, "Y")
    for k in range(3):
        c = Vector((hx, yf - J - 0.06, sill_z + 0.65)) + rot @ Vector((0.13 + k * 0.17, 0, 0))
        C._box(bm, c, (0.16, 0.04, 0.85), rot, PL)
    return _finish("town_house_a", bm)


# ------------------------------------------------------------------ 1층 돌집 껍데기

def make_house_b(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    L, W, th = 6.0, 4.6, 0.55
    G, RZ = 2.4, 4.7
    xa, xb = -L / 2, L / 2
    yf, yk = -W / 2 + th / 2, W / 2 - th / 2
    xw, xe = xa + th / 2, xb - th / 2
    _wall(bm, rng, (xa, yf), (xb, yf), th, 0.0, G, course=0.46, ln=(0.5, 1.1),
          holes=[K.Opening("rect", 2.0, 0.95, 0.0, 1.95, dark=False), K.Opening("rect", 4.2, 0.75, 0.9, 1.75, dark=False)],
          top=lambda t: G - (0.9 * max(0.0, t - 4.8) if t > 4.8 else 0.0))
    _wall(bm, rng, (xb, yk), (xa, yk), th, 0.0, G, course=0.46, ln=(0.5, 1.1),
          holes=[K.Opening("rect", 3.3, 0.75, 0.9, 1.75, dark=False)], top=lambda t: G - 0.7 * max(0.0, 1.0 - t))
    span = yk - yf - th

    def gable(t, keep):
        u = t / span
        tri = G + (RZ - G) * (1.0 - abs(2 * u - 1))
        return tri if keep else min(tri, G + 0.2 + 1.4 * max(0.0, 0.45 - abs(u - 0.7)))
    # 동쪽 박공(온전: 둥근 작은 창) · 서쪽 박공(거의 다 무너짐)
    _wall(bm, rng, (xe, yf + th / 2), (xe, yk - th / 2), th, 0.0, RZ, course=0.46, ln=(0.5, 1.1),
          holes=[K.Opening("round", span / 2, 0.55, 2.9, 3.15, dark=False, ring=0.26)], top=lambda t: gable(t, True))
    _wall(bm, rng, (xw, yk - th / 2), (xw, yf + th / 2), th, 0.0, RZ, course=0.46, ln=(0.5, 1.1),
          top=lambda t: gable(t, False))
    # 굴뚝(동쪽 박공 꼭대기 곁)
    _chimney(bm, rng, xe - 0.05, 0.75, 0.0, RZ + 0.9, 0.75, 0.85)
    # 남은 서까래(동쪽 끝 넷) · 부러진 것 · 집 안으로 떨어진 용마루
    yr = 0.0
    for k in range(4):
        x = xe - 0.35 - k * 0.55
        for ye in (yf - th / 2 - 0.3, yk + th / 2 + 0.3):
            _rafter(bm, rng, x, ye, G - 0.05, yr, RZ - 0.1, keep=1.0 if k < 2 else rng.uniform(0.4, 0.8))
    _beam(bm, (xe - 0.1, yr, RZ - 0.05), (xe - 1.9, yr, RZ - 0.05), 0.2, 0.2)
    _beam(bm, (xe - 1.9, yr + 0.1, RZ - 0.25), (xw + 0.6, yr - 0.6, 0.3), 0.2, 0.2)
    for k in range(3):
        x = xw + 0.6 + k * 0.6
        ye = yf - th / 2 - 0.3 if k % 2 else yk + th / 2 + 0.3
        _rafter(bm, rng, x, ye, G - 0.05, yr, RZ - 0.1, keep=rng.uniform(0.2, 0.45))
    _fallen_beam(bm, rng, Vector((-0.4, 0.8, 0.18)), 2.6, 0.7, 0.04, 0.15)
    _fallen_beam(bm, rng, Vector((0.6, -0.5, 0.35)), 2.2, -0.4, 0.22, 0.14)
    _debris(bm, rng, -1.6, 0.0, 1.2, 1.4, 12)
    _debris(bm, rng, xb + 0.6, -1.6, 0.6, 0.8, 5, 0.8)
    _debris(bm, rng, xa - 0.7, 0.0, 0.7, 1.6, 8, 0.9)
    return _finish("town_house_b", bm)


# ------------------------------------------------------------------ ㄱ자 모서리

def make_corner(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    th, G = 0.6, 2.8
    A, B = 5.6, 4.4
    # 모서리 = (0,0)에서 +x(앞벽)·+y(옆벽). 모서리가 가장 높고 끝으로 갈수록 무너짐
    top_a = lambda t: G + 0.0 if t < 1.2 else max(0.5, G - (t - 1.2) * 0.62 + 0.25 * math.sin(t * 3.1))
    top_b = lambda t: G if t < 1.0 else max(0.6, G - (t - 1.0) * 0.7 + 0.2 * math.sin(t * 2.3))
    _wall(bm, rng, (0.0, th / 2), (A, th / 2), th, 0.0, G, course=0.48, ln=(0.5, 1.1),
          holes=[K.Opening("rect", 2.6, 0.8, 0.95, 1.85, dark=False)], top=top_a)
    _wall(bm, rng, (th / 2, B), (th / 2, th), th, 0.0, G, course=0.48, ln=(0.5, 1.1), top=lambda t: top_b(B - th - t))
    # 위층 뼈대 한 칸(모서리 위): 문턱 들보 · 기둥 셋 · 가새 · 흙벽 한 장 · 부러진 도리
    s = G + 0.12
    _beam(bm, (-0.05, th / 2, s), (1.5, th / 2, s), 0.22, 0.22)
    _beam(bm, (th / 2, -0.05, s), (th / 2, 1.3, s), 0.22, 0.22)
    for x, y, h in ((th / 2, th / 2, 2.3), (1.45, th / 2, 1.6), (th / 2, 1.25, 1.9)):
        _beam(bm, (x, y, s + 0.1), (x, y, s + h), 0.2, 0.2)
    _beam(bm, (th / 2, th / 2, s + 2.3), (1.35, th / 2 + 0.05, s + 2.05), 0.18, 0.18)
    _beam(bm, (th / 2 + 0.1, th / 2, s + 0.25), (1.35, th / 2, s + 1.45), 0.14, 0.14)
    _panel(bm, rng, Vector((th / 2 + 0.1, th / 2)), Vector((1.35, th / 2)), s + 0.12, s + 1.0, Vector((0, -0.02, 0)))
    _panel(bm, rng, Vector((th / 2, th / 2 + 0.1)), Vector((th / 2, 1.15)), s + 0.12, s + 1.5, Vector((-0.02, 0, 0)))
    _fallen_beam(bm, rng, Vector((2.2, 1.6, 0.3)), 2.6, 0.5, 0.15)
    _debris(bm, rng, 3.2, 1.2, 1.6, 1.0, 10)
    _debris(bm, rng, A - 0.4, -0.6, 0.9, 0.5, 5, 0.9)
    _debris(bm, rng, 1.2, B - 0.3, 0.8, 0.8, 5, 0.9)
    o = _finish("town_corner", bm)
    R._ground_center(o)
    return o


# ------------------------------------------------------------------ 골목 아치

def make_arch(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    th = 0.8
    Lw = 6.2
    span = 3.0
    x0 = -Lw / 2

    def top(t):
        u = t / Lw
        z = 4.7 + 0.35 * math.sin(t * 2.7)
        if u < 0.2:
            z = 1.2 + (4.5 - 1.2) * (u / 0.2) ** 0.8
        if u > 0.78:
            z = min(z, 2.4 - 1.2 * (u - 0.78) / 0.22)
        return z
    _wall(bm, rng, (x0, 0.0), (x0 + Lw, 0.0), th, 0.0, 5.0, course=0.5, ln=(0.5, 1.2), bevel_to=2.0,
          holes=[K.Opening("round", Lw / 2, span, 0.0, 2.5, dark=False, ring=0.46)], top=top)
    # 아치 위에 남은 다리방 들보 끝(골목 위로 지나던 방) + 처진 판자
    for y in (-0.6, 0.6):
        _beam(bm, (-1.6, y, 4.3), (1.4, y + 0.1, 4.35), 0.2, 0.22)
    for k in range(4):
        C._box(bm, (-1.0 + k * 0.5, 0.0, 4.5), (0.46, 1.5, 0.05), Matrix.Rotation(0.04 * (k - 1.5), 4, "X"), PL)
    _beam(bm, (1.4, 0.7, 4.35), (2.6, 1.3, 3.1), 0.2, 0.2)
    _debris(bm, rng, 2.4, 0.9, 1.0, 0.6, 7, 0.9)
    _debris(bm, rng, -2.6, -0.8, 0.8, 0.5, 5, 0.8)
    _debris(bm, rng, 0.2, 0.0, 0.9, 0.5, 4, 0.6)
    return _finish("town_arch", bm)


# ------------------------------------------------------------------ 꺼진 거리 등

def _lamp_post(bm, rng, h: float) -> list:
    """쇠 등 기둥(받침돌 + 가늘어지는 기둥 + 고리 장식) — 돌린 뒤 쓰려고 새 꼭짓점을 돌려준다."""
    before = set(bm.verts)
    C._box(bm, (0, 0, 0.18), (0.5, 0.5, 0.36), I, BL, 0.04)
    rings = R._lathe(bm, [(0.36, 0.12), (0.5, 0.1), (0.55, 0.075), (h * 0.8, 0.055), (h * 0.82, 0.07), (h * 0.84, 0.05),
                          (h, 0.045)], 8, 1, 1, IR)
    for ring in rings:
        for v in ring:
            v.co.z = max(v.co.z, 0.36)
    return [v for v in bm.verts if v not in before]


def make_lamp(seed: int, broken: bool = False):
    rng = random.Random(seed)
    bm = bmesh.new()
    h = 3.3
    if not broken:
        _lamp_post(bm, rng, h)
        # 둥글게 휜 팔(세 마디) + 매단 등(유리는 꺼짐) + 팔 밑 소용돌이 받침
        pts = [Vector((0, 0, h - 0.05)), Vector((0.25, 0, h + 0.12)), Vector((0.55, 0, h + 0.14)), Vector((0.78, 0, h + 0.02))]
        for a, b in zip(pts, pts[1:]):
            _beam(bm, a, b, 0.045, 0.045, IR)
        _beam(bm, (0.04, 0, h - 0.4), (0.45, 0, h + 0.1), 0.03, 0.03, IR)
        _beam(bm, (0.78, 0, h + 0.02), (0.78, 0, h - 0.18), 0.02, 0.02, IR)
        C._lantern(bm, Vector((0.78, 0, h - 0.52)), IR, GL, 1.05)
        return _finish("town_lamp", bm)
    # 부러져 쓰러진 등: 밑동(1.4m)만 서 있고 윗부분은 땅에 누움, 등은 찌그러져 옆에
    _lamp_post(bm, rng, 1.45)
    before = set(bm.verts)
    rings = R._lathe(bm, [(0.0, 0.055), (h * 0.36, 0.055), (h * 0.38, 0.07), (h * 0.4, 0.05), (h * 0.58, 0.045)], 8, 1, 1, IR)
    rot = Matrix.Translation(Vector((0.35, 0.25, 0.1))) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(math.pi / 2 - 0.08, 4, "Y")
    for v in [v for v in bm.verts if v not in before]:
        v.co = rot @ v.co
    end = rot @ Vector((0, 0, h * 0.58))
    _beam(bm, end, end + Vector((0.2, 0.5, 0.08)), 0.045, 0.045, IR)
    before = set(bm.verts)
    C._lantern(bm, Vector((0, 0, 0)), IR, GL, 1.0)
    tilt = Matrix.Translation(end + Vector((0.45, 0.8, 0.12))) @ Matrix.Rotation(1.35, 4, "X") @ Matrix.Rotation(0.4, 4, "Z")
    for v in [v for v in bm.verts if v not in before]:
        v.co = tilt @ v.co
    for _ in range(6):   # 깨진 유리 조각
        c = end + Vector((rng.uniform(0.0, 0.9), rng.uniform(0.3, 1.2), 0.01))
        C._box(bm, c, (rng.uniform(0.05, 0.12), rng.uniform(0.04, 0.1), 0.01), Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), GL)
    o = _finish("town_lamp_b", bm)
    R._ground_only(o)
    return o


# ------------------------------------------------------------------ 무너진 우물

def make_well(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    r_in, r_out = 0.62, 1.02
    gap = (2.2, 3.0)   # 무너진 쪽(각)

    def top(a):
        a %= math.tau
        if gap[0] < a < gap[1]:
            return 0.35
        return 0.92 + 0.08 * math.sin(a * 3.0)
    before = set(bm.faces)
    R._ring_rows(bm, rng, r_in, r_out, 0.0, top, 0.3, ln=(0.38, 0.62))
    _new(bm, before, BL)
    C._box(bm, (0, 0, 0.32), (1.15, 1.15, 0.04), I, WT)   # 물(속이 깊어 어둠)
    R._lathe(bm, [(0.1, r_in - 0.02), (0.31, r_in - 0.02)], 16, 1, 1, DK, cap_top=False)   # 안쪽 그늘 테
    for a in (2.35, 2.6, 2.85):   # 무너진 쪽 바깥으로 쏟아진 돌
        c = Vector((math.cos(a) * 1.45, math.sin(a) * 1.45, 0.12))
        C._blk(bm, rng, c, (0.5, 0.32, 0.24), Matrix.Rotation(a + rng.uniform(-0.4, 0.4), 4, "Z") @
               Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X"), BL)
    # 도르래 기둥: 하나는 서 있고(가로대가 부러져 기움), 하나는 부러진 밑동
    C._post(bm, rng, 0.0, -1.18, 0.0, 2.2, 0.1, WD)
    C._post(bm, rng, 0.0, 1.18, 0.0, 0.75, 0.1, WD)
    _beam(bm, (0.0, -1.18, 2.1), (0.25, 0.4, 1.35), 0.12, 0.12)
    _beam(bm, (0.0, 1.18, 0.7), (0.9, 1.9, 0.08), 0.12, 0.12)   # 부러져 쓰러진 윗동
    # 떨어진 지붕 널 둘 + 쓰러진 두레박
    for c, yaw in (((1.4, -0.6, 0.05), 0.4), ((-1.5, 0.7, 0.05), 1.9)):
        C._box(bm, c, (1.3, 0.28, 0.05), Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(0.1, 4, "X"), PL)
    before = set(bm.verts)
    R._lathe(bm, [(0.0, 0.15), (0.3, 0.18), (0.32, 0.18)], 10, 1, 1, PL, cap_top=False)
    rot = Matrix.Translation(Vector((1.2, 0.9, 0.17))) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Rotation(0.6, 4, "Z")
    for v in [v for v in bm.verts if v not in before]:
        v.co = rot @ v.co
    _beam(bm, (1.2, 0.9, 0.17), (0.6, 0.2, 0.9), 0.015, 0.015, RP)   # 늘어진 밧줄
    return _finish("town_well", bm)


# ------------------------------------------------------------------ 부서진 울타리

def make_fence(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    xs = [-2.4, -1.2, 0.0, 1.2, 2.4]
    tops = []
    for k, x in enumerate(xs):
        if k == 3:
            C._post(bm, rng, x, 0.0, 0.0, 0.35, 0.075, WD)   # 부러진 밑동
            tops.append(None)
            continue
        h = rng.uniform(1.0, 1.2)
        before = set(bm.verts)
        C._post(bm, rng, 0.0, 0.0, 0.0, h, 0.07, WD)
        lean = Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "X") @ Matrix.Rotation(rng.uniform(-0.06, 0.06), 4, "Y")
        if k == 4:
            lean = Matrix.Rotation(0.45, 4, "Y")   # 끝 말뚝은 크게 기움
        for v in [v for v in bm.verts if v not in before]:
            v.co = lean @ v.co + Vector((x, 0, 0))
        tops.append(lean @ Vector((0, 0, h)) + Vector((x, 0, 0)))
    for k in range(4):
        a, b = tops[k], tops[k + 1]
        for zf in (0.45, 0.85):
            if a is None or b is None:
                continue
            if rng.random() < 0.18:
                continue
            pa = Vector((xs[k], 0, 0)).lerp(a, zf) + Vector((0, 0.06, 0))
            pb = Vector((xs[k + 1], 0, 0)).lerp(b, zf) + Vector((0, 0.06, 0))
            _beam(bm, pa, pb, 0.05, 0.09)
    # 3번 말뚝이 부러져 가로대가 땅으로 처짐
    _beam(bm, (tops[2].x, 0.06, 0.85), (1.9, 0.35, 0.05), 0.05, 0.09)
    _beam(bm, (tops[2].x, 0.06, 0.45), (1.6, -0.3, 0.04), 0.05, 0.09)
    before = set(bm.verts)
    C._post(bm, rng, 0.0, 0.0, 0.0, 1.1, 0.07, WD)
    rot = Matrix.Translation(Vector((1.4, 0.55, 0.07))) @ Matrix.Rotation(1.2, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y")
    for v in [v for v in bm.verts if v not in before]:
        v.co = rot @ v.co
    for _ in range(5):
        x = rng.uniform(-2.6, 2.6)
        before = set(bm.faces)
        C._blade_tuft(bm, rng, 6, 0.15, 0.4, 0.12, GY)
        nv = {v for f in bm.faces if f not in before for v in f.verts}
        for v in nv:
            v.co += Vector((x, rng.uniform(-0.15, 0.15), 0))
    return _finish("town_fence", bm)


# ------------------------------------------------------------------ 말라 죽은 밭 + 밭둑

def make_field(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    Lx, n_rows, gap = 8.0, 6, 0.85
    y0 = -(n_rows - 1) * gap / 2 - 0.4
    for r in range(n_rows):
        y = y0 + r * gap
        seg = 24
        verts = []
        x_lo = -Lx / 2 + rng.uniform(0.0, 0.5)
        x_hi = Lx / 2 - rng.uniform(0.0, 0.5)
        for k in range(seg + 1):
            t = k / seg
            x = x_lo + (x_hi - x_lo) * t
            end = min(t, 1 - t) * 6.0
            hh = 0.2 * min(1.0, end) * (0.85 + 0.15 * math.sin(x * 2.3 + r))
            w = 0.34 * min(1.0, end + 0.3)
            yy = y + 0.05 * math.sin(x * 0.7 + r * 1.3)
            verts.append((Vector((x, yy - w, 0.0)), Vector((x, yy, hh)), Vector((x, yy + w, 0.0))))
        vs = [[bm.verts.new(p) for p in tri] for tri in verts]
        for k in range(seg):
            for i in range(2):
                f = bm.faces.new((vs[k][i], vs[k + 1][i], vs[k + 1][i + 1], vs[k][i + 1]))
                f.material_index = SO
                f.smooth = True
                f.tag = True   # 열린 면(밑 없음) — 위를 보게 지었다
        # 이랑 위 죽은 줄기(꺾여 눕은 것 많음)
        x = x_lo + 0.3
        while x < x_hi - 0.3:
            before = set(bm.faces)
            C._blade_tuft(bm, rng, rng.randint(3, 6), 0.18, 0.55, 0.06, GD)
            nv = {v for f in bm.faces if f not in before for v in f.verts}
            fall = Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X") if rng.random() < 0.4 else I
            for v in nv:
                v.co = fall @ v.co + Vector((x, y + rng.uniform(-0.06, 0.06), 0.14))
            x += rng.uniform(0.2, 0.42)
    # 밭둑(뒤쪽 +y): 흙 둔덕 + 박힌 돌 몇 + 부러진 말뚝
    yb = y0 + (n_rows - 1) * gap + 0.95
    seg = 20
    prof = [(-0.75, 0.0), (-0.35, 0.3), (0.0, 0.42), (0.35, 0.3), (0.75, 0.0)]
    rows = []
    for k in range(seg + 1):
        t = k / seg
        x = -Lx / 2 - 0.2 + (Lx + 0.4) * t
        sq = min(1.0, min(t, 1 - t) * 8.0)
        rows.append([bm.verts.new((x, yb + dy + 0.08 * math.sin(x * 0.9), dz * sq * (0.9 + 0.2 * math.sin(x * 1.7))))
                     for dy, dz in prof])
    for k in range(seg):
        for i in range(len(prof) - 1):
            f = bm.faces.new((rows[k][i], rows[k + 1][i], rows[k + 1][i + 1], rows[k][i + 1]))
            f.material_index = DT
            f.smooth = True
            f.tag = True
    for _ in range(7):
        x = rng.uniform(-3.6, 3.6)
        _rock(bm, rng, (x, yb + rng.uniform(-0.4, 0.4), 0.22), (rng.uniform(0.25, 0.45), rng.uniform(0.2, 0.35), 0.25))
    for x in (-2.9, 1.4):
        C._post(bm, rng, x, yb + 0.1, 0.1, rng.uniform(0.6, 0.95), 0.06, WD)
    return _finish("field_dead", bm)


# ------------------------------------------------------------------ 썩은 짚더미 · 식은 화로

def make_hay(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()

    def fold(t, z):
        return 0.08 * math.sin(t * 5 + z * 3) + (0.25 if math.cos(t - 0.6) > 0.3 and z < 0.6 else 0.0)
    R._lathe(bm, [(0.0, 1.25), (0.25, 1.2), (0.6, 1.0), (0.95, 0.7), (1.2, 0.38), (1.35, 0.1)], 14, 1.0, 0.9, HS, fold=fold)
    C._post(bm, rng, 0.15, -0.1, 0.0, 2.3, 0.05, WD)
    for _ in range(10):
        a = rng.uniform(0, math.tau)
        before = set(bm.faces)
        C._blade_tuft(bm, rng, 5, 0.06, 0.18, 0.15, GY)
        nv = {v for f in bm.faces if f not in before for v in f.verts}
        flat = Matrix.Rotation(1.3, 4, "X")
        for v in nv:
            v.co = Matrix.Rotation(a, 4, "Z") @ flat @ v.co + Vector((math.cos(a) * 1.5, math.sin(a) * 1.4, 0.03))
    return _finish("hay_rot", bm)


def make_brazier(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 다리 셋 + 사발(위로 벌어짐) + 테두리
    for k in range(3):
        a = math.tau * k / 3
        _beam(bm, (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.0), (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.78), 0.06, 0.06, IR)
    R._lathe(bm, [(0.62, 0.18), (0.72, 0.4), (0.86, 0.56), (0.98, 0.64), (1.02, 0.66)], 12, 1, 1, IR, cap_top=False)
    R._lathe(bm, [(0.6, 0.17), (0.66, 0.36), (0.8, 0.52), (0.95, 0.6)], 12, 1, 1, IR, cap_top=False)
    R._lathe(bm, [(0.7, 0.55), (0.95, 0.5), (1.05, 0.3), (1.1, 0.05)], 12, 1, 1, AS)   # 재 무더기
    for _ in range(4):   # 탄 장작 끝
        a = rng.uniform(0, math.tau)
        p0 = Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, 1.02))
        p1 = p0 + Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, rng.uniform(-0.05, 0.12)))
        C._log(bm, rng, p0, p1, 0.06, WD, WD)
    for _ in range(3):   # 둘레에 흘린 재
        a = rng.uniform(0, math.tau)
        before = set(bm.verts)
        k = rng.uniform(0.35, 0.6)
        R._lathe(bm, [(0.0, 0.3 * k), (0.03, 0.2 * k), (0.05, 0.04)], 7, 1.0, 0.6, AS,
                 fold=lambda t, z: 0.05 * math.sin(t * 3 + a))
        for v in [v for v in bm.verts if v not in before]:
            v.co = Matrix.Rotation(a, 4, "Z") @ v.co + Vector((math.cos(a) * 0.85, math.sin(a) * 0.85, 0))
    return _finish("ash_brazier", bm)


def makers(ruins_kit, camp_kit, camp_kit2, castle_kit) -> dict:
    global R, C, K2, K
    R, C, K2, K = ruins_kit, camp_kit, camp_kit2, castle_kit
    for name, col in (("daub", (0.55, 0.52, 0.47)), ("ash_pile", (0.42, 0.41, 0.4)), ("soil_tilled", (0.3, 0.24, 0.19)),
                      ("herb_dry", (0.42, 0.38, 0.26)), ("hay_straw", (0.5, 0.43, 0.28))):
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (*col, 1.0), 0.0, 0.95)
    return {
        "town_house_a": lambda: make_house_a(401),
        "town_house_b": lambda: make_house_b(402),
        "town_corner": lambda: make_corner(403),
        "town_arch": lambda: make_arch(404),
        "town_lamp": lambda: make_lamp(405),
        "town_lamp_b": lambda: make_lamp(406, broken=True),
        "town_well": lambda: make_well(407),
        "town_fence": lambda: make_fence(408),
        "field_dead": lambda: make_field(409),
        "hay_rot": lambda: make_hay(410),
        "ash_brazier": lambda: make_brazier(411),
    }
