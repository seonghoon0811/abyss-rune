"""잿불 야영지 2판(g1.3.77~) — 고대 룬 기관의 고리 위에 세운 요새. ruins_kit.py가 camp_kit·runetech_kit 뒤에 불러
같은 이름(camp_hearth·rune_menhir·fort_wall·…)을 덮어쓴다. 재질은 이름만(EnvKit.MATS가 게임 재질로 바꿈).

성훈 님 12-17 13:02 「야영지부터 그래픽 극한으로 깎아줘. 야영지 오브젝트·맵 구성 자체도 컨셉에 맞게 바꿔줘」.
개편안: knowledge/claude/야영지-개편안-v1.md — "땅에 반쯤 묻힌 고대 룬 기관의 고리 위에 세운 요새. 고리 한가운데 금 간
룬 핵이 아직 식지 않아 사람들은 그 위에 불을 피워 '꺼지지 않는 불(룬 횃불)'로 삼았다. 담과 집은 중세 폐허(돌·목재)와
고대 잔해(이음매 없는 검은 석재·흰빛 합금 판)를 뜯어 지었다." 아트 규칙 0-5(천막촌 아님·해 없음), 0-6(빛원), 0-7(고대 =
검은 석재 + 흰빛 합금 + 회로 홈, SF·고전 기둥 금지). 바닥에 빛나는 선을 이어 그리면 착륙장(SF)처럼 읽힌다 →
고리 홈은 대부분 꺼진 채 끊기고, 빛나는 곳은 새긴 룬 글자와 불 가까운 짧은 마디만(잿불빛 rune_faint).

- camp_ring: 고대 룬 고리 바닥(지름 17m, 높이 7cm 이하 — 걷는 곳) — 바깥 띠 석판 두 줄(빠진·가라앉은·금 간 판, 흙 덮임),
  가운데 홈, 판마다 새긴 룬 글자, 안쪽 좁은 띠(합금 테), 바퀴살 여덟(문 쪽 넷은 홈에 잿불빛).
- camp_hearth: 룬 핵 화톳불 — 판석 단 + 고대 석재 여덟 마디 받침(합금 테·금빛 회로) + 바친 잿불 돌 + 재 + 금 간 룬 핵 +
  기대 세운 장작 + 둘레 갈퀴 같은 검은 석재 조각 다섯(뒤는 높게, 카메라 쪽은 부러진 밑동). 불꽃은 게임이 붙인다.
- rune_menhir: 고대 석재 조각을 세운 비석(깎은 육각 단면, 비스듬히 깨진 머리, 합금 깃, 앞면 빛 룬).
- fort_wall / fort_wall_b: 요새 담 4m — 고대 석재 덩어리 + 옛 성채 돌 기초, 말뚝, 안쪽 걷는 판·버팀, 매단 등·가죽·합금 판.
- fort_wall_low: 카메라 쪽 낮은 담 — 기초 + 부러진 말뚝 + 쓰러진 합금 판.
- fort_tower: 모서리 망루 — 고대 석재 받침 위 통나무 틀, 망대, 가죽 지붕, 매단 등, 사다리.
- camp_lodge / archive_hut / smithy: 같은 발자국(build_maps hollow·rot_rect)에 겹친 널 지붕·용마루·굴뚝·처마 등·고대 잔해 덧댐.
- merchant_tent: 가면 쓴 행상인의 천막 — 가죽 차양, 판매대 위 청록·자줏빛 병(심연에서 온 물건), 방울 줄, 새장, 가면 판.
- pilgrim_shrine: 순례자의 문(북문) 제단 — 고대 석재 받침 + 초 무리 + 매단 천 조각 + 바친 돌.
- ore_pile: 대장간 곁 룬 광석 더미(청록 반짝임) + 곡괭이. laundry_line: 빨래 줄. garden_rows: 잿빛 뿌리채소 이랑.
좌표: 앞 = -y(걷는 쪽·카메라 쪽), 바닥 가운데 = 원점.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector  # noqa: E402

R = None   # ruins_kit
C = None   # camp_kit
T = None   # runetech_kit
I = Matrix.Identity(4)
UP = Vector((0, 0, 1))

MATS = {
    "rt_floor": ((0.16, 0.16, 0.17), 0.0, 0.7),         # 고리 바닥 판(고대 석재 — 바닥이라 질감 있는 짙은 회색)
    "rune_floor_glow": ((0.5, 0.25, 0.08), 0.0, 0.8),  # 바닥에 새긴 룬의 잿불빛(선돌 홈의 절반 — 바닥 빛 선이 네온처럼 읽히지 않게)
    "leaf_ash": ((0.2, 0.21, 0.18), 0.0, 0.9),         # 빛 없이 자란 잿빛 잎
    "roof_slate": ((0.2, 0.2, 0.21), 0.0, 0.85),       # 폐허에서 걷어 온 판돌 기와(지붕 — 집 안에 들면 옅게)
    "roof_alloy": ((0.6, 0.58, 0.54), 0.5, 0.42),      # 지붕을 기운 고대 합금 판(〃)
    "parchment": ((0.55, 0.5, 0.4), 0.0, 0.9),         # 기록 쪽지·빨래 천(밝은 빛바랜 천)
    "alloy_worn": ((0.3, 0.29, 0.27), 0.45, 0.58),     # 담을 기운 닳은 합금 판(고급 그래픽에서 종이처럼 하얗게 뜨던 rt_alloy 판 대신)
    "herb_dry": ((0.22, 0.2, 0.12), 0.0, 0.95),        # 처마에 매단 말린 풀 다발
    "soil_tilled": ((0.2, 0.16, 0.12), 0.0, 0.95),     # 텃밭 이랑의 북돋운 검은 흙
}


# ------------------------------------------------------------------ 공통 도구

def _ring_pts(r: float, a0: float, a1: float, steps: int) -> list:
    return [(math.cos(a0 + (a1 - a0) * k / steps) * r, math.sin(a0 + (a1 - a0) * k / steps) * r) for k in range(steps + 1)]


def _loft(bm, rings: list, mat: int, cap0: bool = True, cap1: bool = True) -> None:
    """같은 개수의 점 고리(아래 → 위)를 이어 닫힌 덩어리로."""
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(vs[0])
    for a, b in zip(vs, vs[1:]):
        for i in range(n):
            f = bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
            f.material_index = mat
            f.smooth = False
    if cap0:
        f = bm.faces.new(vs[0][::-1])
        f.material_index = mat
        f.smooth = False
    if cap1:
        f = bm.faces.new(vs[-1])
        f.material_index = mat
        f.smooth = False
    return vs


def _ann_slab(bm, r0: float, r1: float, a0: float, a1: float, z0: float, z1: float, mat: int, ch: float = 0.03,
              steps: int = 3, tilt: Vector | None = None) -> None:
    """수평 고리 마디 판(모서리 깎음). tilt = (dz/dx, dz/dy) — 가라앉은·들린 판."""
    tilt = tilt or Vector((0, 0))
    am = (a0 + a1) / 2
    cm = Vector((math.cos(am), math.sin(am))) * (r0 + r1) / 2

    def ring(ra: float, rb: float, da: float, z: float) -> list:
        pts = _ring_pts(rb, a0 + da, a1 - da, steps) + _ring_pts(ra, a1 - da, a0 + da, steps)
        return [Vector((x, y, z + tilt.dot(Vector((x, y)) - cm))) for x, y in pts]
    ca = ch / max(r0, 0.3)
    _loft(bm, [ring(r0, r1, 0.0, z0), ring(r0, r1, 0.0, z1 - ch), ring(r0 + ch, r1 - ch, ca, z1)], mat)


def _poly_slab(bm, poly: list, z0: float, z1: float, mat: int, ch: float = 0.03, xf: Matrix = I) -> None:
    """볼록 다각형(반시계, 2D) 판/덩어리(윗모서리 깎음) — xf로 옮김."""
    c = sum((Vector(p) for p in poly), Vector((0, 0))) / len(poly)
    inner = []
    for p in poly:
        d = Vector(p) - c
        ln = d.length
        inner.append(c + d * max(0.0, (ln - ch * 1.4) / ln) if ln > 1e-4 else c)
    rings = [[xf @ Vector((p[0], p[1], z0)) for p in poly], [xf @ Vector((p[0], p[1], z1 - ch)) for p in poly],
             [xf @ Vector((p.x, p.y, z1)) for p in inner]]
    _loft(bm, rings, mat)


def _frame(at: Vector, x: Vector, n: Vector) -> Matrix:
    """면 위 자리: +x = x(면 위 가로), +y = 면 위 세로(n × x), +z = 면 바깥 n."""
    z = n.normalized()
    xx = (x - z * x.dot(z)).normalized()
    y = z.cross(xx)
    return Matrix.Translation(at) @ Matrix((xx, y, z)).transposed().to_4x4()


def _glyph(bm, at: Matrix, s: float, rng: random.Random, mat: int, w: float = 0.07, proud: float = 0.006) -> None:
    """룬 문법 글자 하나(아트 규칙 0-4: 태양핵 + 세로 줄기 + 가지 + 잿불 꺾임) — 면 위에 얕게 새김."""
    nn = (at.to_3x3() @ UP).normalized()

    def p(x: float, y: float) -> Vector:
        return at @ Vector((x * s, y * s, 0))
    T._strip(bm, p(0, -0.6), p(0, 0.42), nn, w * s, mat, proud)
    # 태양핵 = 줄기 꼭대기 위 작은 마름모 고리(둥근 머리 = '막대 사람'으로 읽혀서 g1.3.3에 뺀 모양은 안 씀)
    for (ax, ay), (bx, by) in (((0, 0.5), (0.12, 0.64)), ((0.12, 0.64), (0, 0.78)), ((0, 0.78), (-0.12, 0.64)), ((-0.12, 0.64), (0, 0.5))):
        T._strip(bm, p(ax, ay), p(bx, by), nn, w * 0.8 * s, mat, proud)
    ys = sorted(rng.uniform(-0.45, 0.25) for _ in range(rng.randint(2, 3)))
    for y in ys:
        side = rng.choice((-1, 1))
        T._strip(bm, p(0, y), p(side * 0.3, y + rng.choice((0.16, -0.12))), nn, w * 0.85 * s, mat, proud)
    T._strip(bm, p(0.06, -0.62), p(0.2, -0.48), nn, w * 0.7 * s, mat, proud)   # 잿불 꺾임(아래로 튀는 획)
    T._strip(bm, p(0.2, -0.48), p(0.28, -0.6), nn, w * 0.7 * s, mat, proud)


def _rock(bm, rng, at: Vector, size: Vector, mat: int) -> None:
    """깨진 돌 하나(ruins_kit._rock) — 새로 생긴 면에만 재질."""
    before = set(bm.faces)
    R._rock(bm, rng, at, size, Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
    for f in bm.faces:
        if f not in before:
            f.material_index = mat


def _new_verts(bm, before: set) -> list:
    return [v for v in bm.verts if v not in before]


def _merge(bm, b2) -> None:
    me = R.bpy.data.meshes.new("tmp_merge")
    b2.to_mesh(me)
    b2.free()
    bm.from_mesh(me)
    R.bpy.data.meshes.remove(me)


def _shard(bm, rng: random.Random, base: Vector, h: float, w: float, d: float, lean: Vector, yaw: float,
           mat_st: int, mat_al: int, mat_ci: int | None, band_z: float = 0.3, circuit_face: int = 0) -> None:
    """땅을 뚫고 나온 검은 석재 조각(깎은 육각 단면, 위로 갈수록 가늘고 머리는 비스듬히 깨짐) + 합금 깃 +
    안쪽 면(-y)에 회로 한 줄(mat_ci None이면 없음). lean = (x 기울기, y 기울기) 라디안."""
    sec = [(-w * 0.5, -d * 0.5), (w * 0.5, -d * 0.5), (w * 0.62, 0.0), (w * 0.38, d * 0.5), (-w * 0.38, d * 0.5), (-w * 0.62, 0.0)]
    rot = Matrix.Translation(base) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(lean.y, 4, "X") @ Matrix.Rotation(lean.x, 4, "Y")
    cut_n = Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.2, 0.6), 1.0)).normalized()

    def lvl(z: float, k: float) -> list:
        return [Vector((x * k, y * k, z)) for x, y in sec]
    rings = [lvl(-0.25, 1.04), lvl(band_z - 0.05, 1.0), lvl(h * 0.55, 0.86), lvl(h, 0.7)]
    for v in rings[-1]:   # 깨진 머리: 기운 평면으로 잘림
        v.z = h - (cut_n.x * v.x + cut_n.y * v.y) / cut_n.z
    _loft(bm, [[rot @ p for p in r] for r in rings], mat_st)
    # 합금 깃(낮은 띠)
    _loft(bm, [[rot @ p for p in lvl(band_z - 0.06, 1.1)], [rot @ p for p in lvl(band_z + 0.06, 1.08)]], mat_al)
    if mat_ci is not None:
        f0 = Vector((0, -d * 0.5, 0))
        a = rot @ (f0 + Vector((0, 0, band_z + 0.18)))
        b = rot @ (Vector((0, -d * 0.5 * 0.82, h * 0.62)))
        n = (rot.to_3x3() @ Vector((0, -1, 0.08))).normalized()
        T._strip(bm, a, b, n, 0.05, mat_ci, 0.01)
        T._node(bm, b, n, 0.06, mat_ci)
        mid = a.lerp(b, 0.45)
        side = rot.to_3x3() @ Vector((1, 0, 0))
        T._strip(bm, mid, mid + side * w * 0.22 + (b - a).normalized() * 0.12, n, 0.04, mat_ci, 0.01)


# ------------------------------------------------------------------ 고대 룬 고리 바닥

def _rect_slab(bm, rng, c: Vector, ang: float, ln: float, wd: float, top: float, mat: int, ch: float = 0.03,
               tilt: Vector | None = None) -> None:
    """지도 위 긴 판(가운데 c, 방향 ang, 길이 ln, 폭 wd) — 모서리 깎음, tilt = (dz/dx, dz/dy)."""
    tilt = tilt or Vector((0, 0))
    xf = Matrix.Translation((c.x, c.y, 0)) @ Matrix.Rotation(ang, 4, "Z")
    hl, hw = ln / 2, wd / 2
    poly = [(-hl, -hw), (hl, -hw), (hl, hw), (-hl, hw)]
    inner = [(-hl + ch, -hw + ch), (hl - ch, -hw + ch), (hl - ch, hw - ch), (-hl + ch, hw - ch)]

    def z(x: float, y: float, base: float) -> float:
        return base + tilt.x * x + tilt.y * y
    rings = [[xf @ Vector((x, y, -0.06)) for x, y in poly], [xf @ Vector((x, y, z(x, y, top - ch))) for x, y in poly],
             [xf @ Vector((x, y, z(x, y, top))) for x, y in inner]]
    _loft(bm, rings, mat)


def make_ring(seed: int):
    """고대 룬 고리 바닥(g1.3.77 2차): 첫 판은 새까만 판 + 이어진 빛 홈이 '판 위 그림(착륙장)'처럼 읽혔다 →
    판은 돌 질감 짙은 회색(rt_floor), 빠진 판 20%·흙에 묻힌 판 30%·금 간 판, 흙더미가 가장자리를 덮고,
    빛은 새긴 글자 몇 개와 불 가까운 홈 몇 마디만(rune_floor_glow — 선돌 홈의 절반 밝기)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    ST, CD, GL, FA, AL, DI = range(6)   # rt_floor · rt_circuit_dead · rune_glyph · rune_floor_glow · rt_alloy · ruin_dirt
    N = 28
    for k in range(N):
        a0 = math.tau * k / N + 0.012 + rng.uniform(-0.01, 0.01)
        a1 = math.tau * (k + 1) / N - 0.012 + rng.uniform(-0.01, 0.01)
        kept = 0
        for row, (r0, r1) in enumerate(((6.7, 7.52), (7.68, 8.5))):
            if rng.random() < 0.2:
                continue   # 빠진 판(흙이 드러남)
            kept += 1
            dr = rng.uniform(-0.05, 0.05)
            sunk = rng.random() < 0.3
            top = rng.uniform(0.008, 0.02) if sunk else rng.uniform(0.03, 0.06)   # 묻힌 판도 땅 위로 조금(0 밑이면 판은 안 보이고 홈만 뜸)
            tilt = Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03))) if sunk else \
                Vector((rng.uniform(-0.01, 0.01), rng.uniform(-0.01, 0.01)))
            if rng.random() < 0.22:   # 금 간 판: 두세 조각, 하나는 내려앉음
                cuts = sorted(rng.uniform(0.25, 0.75) for _ in range(rng.randint(1, 2)))
                edges = [a0] + [a0 + (a1 - a0) * c for c in cuts] + [a1]
                for i in range(len(edges) - 1):
                    _ann_slab(bm, r0 + dr, r1 + dr, edges[i] + (0.006 if i else 0), edges[i + 1] - (0.006 if i < len(edges) - 2 else 0),
                              -0.06, top - (rng.uniform(0.01, 0.03) if i % 2 else 0), ST, 0.025, 2,
                              tilt + Vector((rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02))))
            else:
                _ann_slab(bm, r0 + dr, r1 + dr, a0, a1, -0.06, top, ST, 0.03, 3, tilt)
            if row == 1 and not sunk and rng.random() < 0.75:   # 바깥 줄 판에 새긴 룬 글자(바깥을 향해 읽힘)
                am = (a0 + a1) / 2
                c = Vector((math.cos(am), math.sin(am), 0)) * (8.09 + dr)
                up = Vector((math.cos(am), math.sin(am), 0))
                at = Matrix.Translation(c + Vector((0, 0, top))) @ Matrix((up.cross(UP), up, UP)).transposed().to_4x4()
                _glyph(bm, at, 0.48, rng, FA if rng.random() < 0.22 else GL, 0.075, 0.004)
        # 가운데 홈(대부분 꺼짐, 마디마다 끊김) — 잿불빛은 드문 한 마디
        live = rng.random() < 0.12
        pts = [Vector((math.cos(a0 + (a1 - a0) * t) * 7.6, math.sin(a0 + (a1 - a0) * t) * 7.6, 0.0)) for t in (0.08, 0.5, 0.92)]
        if kept == 2 and rng.random() < 0.85:   # 판이 빠진 곳엔 홈도 없음(흙 위에 뜬 선이 되지 않게)
            for p, q in ((pts[0], pts[1]), (pts[1], pts[2])):
                T._strip(bm, p + Vector((0, 0, -0.012)), q + Vector((0, 0, -0.012)), UP, 0.08, FA if live else CD, 0.03)
    # 안쪽 좁은 띠(3.15~3.55): 합금 테 + 홈(불 가까워 반쯤 잿불빛)
    M = 16
    for k in range(M):
        a0 = math.tau * k / M + 0.012
        a1 = math.tau * (k + 1) / M - 0.012
        if rng.random() < 0.1:
            continue
        _ann_slab(bm, 3.15, 3.55, a0, a1, -0.06, rng.uniform(0.035, 0.055), ST, 0.02, 2)
        if rng.random() < 0.75:
            _ann_slab(bm, 3.1, 3.19, a0, a1, -0.04, 0.06, AL, 0.01, 2)
        p0 = Vector((math.cos(a0 + 0.04) * 3.36, math.sin(a0 + 0.04) * 3.36, 0.05))
        p1 = Vector((math.cos(a1 - 0.04) * 3.36, math.sin(a1 - 0.04) * 3.36, 0.05))
        T._strip(bm, p0, p1, UP, 0.045, FA if rng.random() < 0.55 else CD, 0.006)
    # 바퀴살 여덟(3.6~6.65, 폭 0.6, 두세 토막): 문 쪽 넷은 불에 가까운 첫 토막 홈만 잿불빛
    for k in range(8):
        a = math.tau * k / 8 + rng.uniform(-0.01, 0.01)
        d = Vector((math.cos(a), math.sin(a), 0))
        cardinal = k % 2 == 0
        cuts = [3.62, 4.6 + rng.uniform(-0.2, 0.2), 5.6 + rng.uniform(-0.2, 0.2), 6.65]
        last = False
        last_top = 0.0
        for i in range(3):
            if rng.random() < (0.1 if i == 0 else 0.28):
                continue
            t0, t1 = cuts[i] + 0.03, cuts[i + 1] - 0.03
            sunk = rng.random() < 0.3
            top = rng.uniform(0.008, 0.018) if sunk else rng.uniform(0.03, 0.05)
            if i == 2:
                last = not sunk
                last_top = top
            _rect_slab(bm, rng, d * ((t0 + t1) / 2), a, t1 - t0, 0.6, top, ST,
                       0.025, Vector((rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02))) if sunk else None)
            if not sunk:   # 묻혀 기운 판엔 홈을 새기지 않음(기운 판 위로 홈이 떠 보임)
                T._strip(bm, d * (t0 + 0.08) + Vector((0, 0, top - 0.004)), d * (t1 - 0.08) + Vector((0, 0, top - 0.004)), UP, 0.055,
                         FA if (cardinal and i == 0) else CD, 0.006)
        if last:   # 바퀴살 끝 단추(판이 빠지면 흙 위 검은 점이 되므로 그때는 없음)
            T._node(bm, d * 6.35 + Vector((0, 0, last_top + 0.001)), UP, 0.09, CD)
    # 흙·재 더미: 판 가장자리를 덮어 땅에 묻힌 듯(바깥 띠에 많이)
    for _ in range(46):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(6.5, 8.9) if rng.random() < 0.7 else rng.uniform(3.4, 6.6)
        c = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        rr = rng.uniform(0.35, 1.1)
        rings = R._lathe(bm, [(-0.03, rr), (0.035, rr * 0.78), (rng.uniform(0.07, 0.1), rr * 0.36), (rng.uniform(0.08, 0.11), 0.02)],
                         9, rng.uniform(0.9, 1.9), 1.0, DI)
        rot = Matrix.Rotation(a + math.pi / 2 + rng.uniform(-0.4, 0.4), 4, "Z")
        for ring in rings:
            for v in ring:
                v.co = rot @ v.co + c
    return C._finish("camp_ring", bm, ["rt_floor", "rt_circuit_dead", "rune_glyph", "rune_floor_glow", "rt_alloy", "ruin_dirt"], 0.4)


# ------------------------------------------------------------------ 룬 핵 화톳불

def make_hearth(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    FS, ST, AL, CI, WD, EB, EM, DI, CO, CD = range(10)
    # flag_stone · rt_stone · rt_alloy · rt_circuit · ruin_wood · ember_bed · rune_ember · ruin_dirt · rt_core · rt_circuit_dead
    C._paving(bm, rng, 1.5, 2.88, 0.56, FS)
    # 받침: 고대 석재 여덟 마디(1.0~1.42, 높이 0.5) — 마디 사이 4cm 틈, 한 마디는 금 가 기울어짐
    for k in range(8):
        a0 = math.tau * k / 8 + 0.03
        a1 = math.tau * (k + 1) / 8 - 0.03
        h = 0.5 + rng.uniform(-0.02, 0.02)
        tilt = Vector((rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04))) if k == 5 else Vector((0, 0))
        _ann_slab(bm, 1.0, 1.42, a0, a1, -0.05, h, ST, 0.04, 3, tilt)
        _ann_slab(bm, 1.3, 1.46, a0 + 0.01, a1 - 0.01, h - 0.09, h + 0.02, AL, 0.01, 3, tilt)   # 합금 테
        # 바깥 면 금빛 회로: 가로 줄 + 세로 마디 + 단추(한 마디는 꺼짐)
        mat = CD if k == 5 else CI
        am = (a0 + a1) / 2
        out = Vector((math.cos(am), math.sin(am), 0))
        pb = Vector((math.cos(am) * 1.43, math.sin(am) * 1.43, 0.22))
        arc = [Vector((math.cos(a0 + 0.08 + (a1 - a0 - 0.16) * t / 6) * 1.432, math.sin(a0 + 0.08 + (a1 - a0 - 0.16) * t / 6) * 1.432, 0.22))
               for t in range(7)]
        for p, q in zip(arc, arc[1:]):
            T._strip(bm, p, q, (p + q).normalized(), 0.045, mat, 0.012)
        T._strip(bm, pb, pb + Vector((0, 0, 0.16)), out, 0.04, mat, 0.012)
        T._node(bm, pb + Vector((0, 0, 0.16)), out, 0.05, mat)
        # 바친 잿불 돌(바이블 1-5: 잿불을 횃불에 바친다) — 테 위에 몇 개씩
        for _ in range(rng.randint(1, 3)):
            aa = rng.uniform(a0 + 0.08, a1 - 0.08)
            rr = rng.uniform(1.08, 1.26)
            sz = Vector((rng.uniform(0.07, 0.12), rng.uniform(0.06, 0.1), rng.uniform(0.05, 0.08)))
            _rock(bm, rng, Vector((math.cos(aa) * rr, math.sin(aa) * rr, h + sz.z * 0.3)), sz, EM if rng.random() < 0.45 else EB)
    # 재 더미(받침 안)
    R._lathe(bm, [(0.0, 1.02), (0.16, 0.98), (0.26, 0.78), (0.3, 0.5), (0.31, 0.0)], 16, 1, 1, DI)
    # 금 간 룬 핵: 반쯤 묻힌 검은 팔면 결정(가로 0.62, 세로 0.8) + 금 사이 흰 금빛
    r, hz, cz = 0.62, 0.8, 0.18
    tw = Matrix.Rotation(0.3, 4, "Z") @ Matrix.Rotation(0.12, 4, "X")
    P = [tw @ Vector(v) + Vector((0, 0, cz)) for v in ((r, 0, 0), (0, r, 0), (-r, 0, 0), (0, -r, 0), (0, 0, hz), (0, 0, -hz))]
    vs = [bm.verts.new(p) for p in P]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        bm.faces.new((vs[a], vs[b], vs[4])).material_index = ST
        bm.faces.new((vs[b], vs[a], vs[5])).material_index = ST
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):   # 윗면 넷마다 금(꺾인 두 획) — 면 바깥으로 살짝
        n = (P[a] - P[4]).cross(P[b] - P[4]).normalized()
        if n.z < 0:
            n = -n
        c0 = (P[a] + P[b] + P[4]) / 3
        e0 = P[4].lerp(P[a], 0.25)
        e1 = c0 + (P[b] - P[a]) * rng.uniform(-0.12, 0.12)
        e2 = P[a].lerp(P[b], rng.uniform(0.35, 0.65))
        T._strip(bm, e0, e1, n, 0.035, CO, 0.012)
        T._strip(bm, e1, e2, n, 0.03, CO, 0.012)
    # 기대 세운 장작(핵에 기대어 원뿔) + 눕힌 장작
    for k in range(8):
        a = math.tau * k / 8 + rng.uniform(-0.15, 0.15)
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * rng.uniform(0.78, 0.9) + Vector((0, 0, 0.22))
        top = d * rng.uniform(0.12, 0.2) + Vector((0, 0, rng.uniform(0.95, 1.15)))
        rr = rng.uniform(0.07, 0.095)
        R._tube_line(bm, [base, base.lerp(top, 0.5) + d * 0.04, top], [rr, rr * 0.95, rr * 0.7], 6, WD)
    for k in range(2):
        a = rng.uniform(0, math.pi)
        d = Vector((math.cos(a), math.sin(a), 0))
        c = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.36))
        R._tube_line(bm, [c - d * 0.55, c + d * 0.55], [0.08, 0.07], 6, WD)
    # 숯(재 위 군데군데 어둡게 빛나는 덩이)
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.55, 0.95)
        _rock(bm, rng, Vector((math.cos(a) * rr, math.sin(a) * rr, 0.27)), Vector((0.12, 0.1, 0.06)), EB)
    # 둘레 갈퀴: 검은 석재 조각 다섯(뒤 = +y가 높고 카메라 쪽 = -y는 부러진 밑동), 바깥으로 기움, 안쪽 면에 금빛 회로
    for deg, h, w in ((90, 2.7, 0.62), (38, 1.9, 0.52), (142, 2.05, 0.55), (218, 0.95, 0.5), (322, 0.75, 0.48)):
        a = math.radians(deg + rng.uniform(-4, 4))
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * 1.95
        yaw = a - math.pi / 2   # 조각의 -y(회로 면)가 불을 보게
        lean = Vector((0, -math.radians(rng.uniform(12, 18))))   # 회로 면 반대(바깥)로 기움
        _shard(bm, rng, base, h, w, w * 0.62, lean, yaw, ST, AL, CI if h > 1.0 else CD, 0.32)
    return C._finish("camp_hearth", bm, ["flag_stone", "rt_stone", "rt_alloy", "rt_circuit", "ruin_wood", "ember_bed",
                                         "rune_ember", "ruin_dirt", "rt_core", "rt_circuit_dead"], 0.5)


# ------------------------------------------------------------------ 룬 선돌(고대 석재 비석)

def make_menhir(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    ST, FA, AL, CD = range(4)
    w, d, h = 0.5, 0.3, 1.5
    sec = [(-w * 0.5, -d * 0.5), (w * 0.5, -d * 0.5), (w * 0.6, 0.0), (w * 0.4, d * 0.5), (-w * 0.4, d * 0.5), (-w * 0.6, 0.0)]

    def lvl(z: float, k: float) -> list:
        return [Vector((x * k, y * k, z)) for x, y in sec]
    rings = [lvl(-0.15, 1.04), lvl(0.2, 1.0), lvl(h * 0.6, 0.9), lvl(h, 0.74)]
    for v in rings[-1]:
        v.z = h - 0.32 * (v.x / w + 0.5) - 0.06 * (v.y / d)   # 비스듬히 깨진 머리(왼쪽이 높음)
    _loft(bm, rings, ST)
    _loft(bm, [lvl(0.17, 1.1), lvl(0.27, 1.08)], AL)
    # 앞면(-y) 룬: 줄기 + 위 갈래 둘 + 가지 둘 + 줄기를 꿰는 마름모 핵(아트 규칙 0-4) — 홈 안이 잿불빛
    fy = -d * 0.5

    def fp(x: float, z: float) -> Vector:
        if z <= 0.2:
            k = 1.0
        elif z <= h * 0.6:
            k = 1.0 - 0.1 * (z - 0.2) / (h * 0.6 - 0.2)
        else:
            k = 0.9 - 0.16 * (z - h * 0.6) / (h * 0.4)
        return Vector((x * k, fy * k, z))
    n = Vector((0, -1, 0.04))
    strokes = [((0, 0.38), (0, 1.08)), ((0, 0.9), (0.12, 1.06)), ((0, 0.9), (-0.12, 1.06)),
               ((0, 0.56), (0.12, 0.68)), ((0, 0.44), (-0.11, 0.55))]
    for (x0, z0), (x1, z1) in strokes:
        T._strip(bm, fp(x0, z0), fp(x1, z1), n, 0.028, FA, 0.006)
    for (x0, z0), (x1, z1) in (((0, 0.66), (0.07, 0.74)), ((0.07, 0.74), (0, 0.82)), ((0, 0.82), (-0.07, 0.74)), ((-0.07, 0.74), (0, 0.66))):
        T._strip(bm, fp(x0, z0), fp(x1, z1), n, 0.022, FA, 0.006)
    # 옆면 꺼진 회로 한 줄
    side = Vector((w * 0.55, -0.02, 0))
    T._strip(bm, side + Vector((0, 0, 0.32)), side + Vector((-0.04, 0, 0.95)), Vector((1, -0.3, 0)), 0.03, CD, 0.008)
    tilt = Matrix.Rotation(math.radians(rng.uniform(-4, 4)), 4, "X") @ Matrix.Rotation(math.radians(rng.uniform(-3, 3)), 4, "Y")
    for v in bm.verts:
        v.co = tilt @ v.co
    return C._finish("rune_menhir", bm, ["rt_stone", "rune_faint", "rt_alloy", "rt_circuit_dead"], 0.45)


# ------------------------------------------------------------------ 요새 담

def _ancient_block(bm, rng, x0: float, x1: float, z1: float, thick: float, ST: int, AL: int, GL: int, FA: int,
                   plate: bool) -> None:
    """뜯어 온 고대 석재 덩어리(정밀한 직육면체, 모서리 깎음) + 안쪽 면(-y) 꺼진 회로·새긴 글자 + 합금 띠."""
    w = x1 - x0
    xf = Matrix.Translation((x0 + w / 2, rng.uniform(-0.03, 0.03), 0)) @ Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z")
    hw, hd = w / 2, thick / 2
    _poly_slab(bm, [(-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd)], -0.1, z1, ST, 0.06, xf)
    n = Vector((0, -1, 0))
    face = hd + 0.002
    # 꺼진 회로(가로 줄 + 꺾인 가지 + 단추)
    zc = z1 * rng.uniform(0.35, 0.55)
    a = xf @ Vector((-hw + 0.12, -face, zc))
    b = xf @ Vector((hw - 0.12, -face, zc))
    T._strip(bm, a, b, n, 0.05, GL, 0.006)
    for t in sorted(rng.uniform(0.2, 0.8) for _ in range(2)):
        p = a.lerp(b, t)
        q = p + Vector((0, 0, rng.choice((-1, 1)) * rng.uniform(0.18, 0.3)))
        T._strip(bm, p, q, n, 0.04, GL, 0.006)
        T._node(bm, q, n, 0.055, GL)
    # 가운데 글자 하나 — 반은 아직 희미하게 빛남(불 가까이 둔 돌이 빛을 머금음, 바이블 3-2)
    at = _frame(xf @ Vector((rng.uniform(-hw * 0.4, hw * 0.4), -face, z1 * 0.72)), Vector((1, 0, 0)), n)
    _glyph(bm, at, 0.32, rng, FA if rng.random() < 0.5 else GL, 0.08, 0.006)
    if plate:   # 위 테에 덧댄 합금 띠
        _poly_slab(bm, [(-hw + 0.05, -hd - 0.02), (hw - 0.05, -hd - 0.02), (hw - 0.05, -hd + 0.1), (-hw + 0.05, -hd + 0.1)],
                   z1 - 0.16, z1 - 0.04, AL, 0.01, xf)


def make_fort_wall(seed: int, variant: int = 0):
    rng = random.Random(seed)
    bm = bmesh.new()
    BL, WD, ST, AL, GL, FA, PL, IR, GW, HD, AW = range(11)
    # ruin_block · ruin_wood · rt_stone · rt_alloy · rune_glyph · rune_faint · plank · lamp_iron · window_glow · hide · alloy_worn
    hb = 1.35
    # 기초: 고대 덩어리 하나 + 옛 성채 돌 줄(변형마다 좌우 바꿈)
    if variant == 0:
        _ancient_block(bm, rng, -2.0, -0.35, hb, 1.0, ST, AL, GL, FA, plate=False)
        C._course_wall(bm, rng, Vector((-0.33, 0)), Vector((2.0, 0)), 1.0, 0.0, hb - 0.1, BL, course=0.4, jag=0.25)
    else:
        C._course_wall(bm, rng, Vector((-2.0, 0)), Vector((0.55, 0)), 1.0, 0.0, hb - 0.08, BL, course=0.4, jag=0.25)
        _ancient_block(bm, rng, 0.57, 2.0, hb + 0.05, 1.0, ST, AL, GL, FA, plate=True)
    # 말뚝(기초 위, 조금 뒤로)
    n = 14
    for k in range(n):
        x = -2.0 + (k + 0.5) * 4.0 / n + rng.uniform(-0.03, 0.03)
        h = rng.uniform(2.2, 2.6)
        b2 = bmesh.new()
        R._stake(b2, rng, 0.0, 0.0, h, rng.uniform(0.11, 0.14), WD)
        bmesh.ops.translate(b2, vec=Vector((x, rng.uniform(0.08, 0.2), hb - 0.3)), verts=b2.verts[:])
        _merge(bm, b2)
    # 안쪽 가로대 둘
    for z in (hb + 0.7, hb + 1.75):
        C._box(bm, (0, -0.06, z + rng.uniform(-0.04, 0.04)), (4.05, 0.1, 0.14), Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Y"), WD)
    # 걷는 판(안쪽, 높이 2.35): 판자를 담에 직각으로 깔고 버팀목 둘 + 바깥 테 각목
    zd = 2.35
    for k in range(16):
        x = -2.0 + (k + 0.5) * 0.25
        if rng.random() < 0.06:
            continue
        C._box(bm, (x, -0.55, zd + rng.uniform(-0.01, 0.01)), (0.235, 0.78, 0.05), Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Z"), PL)
    C._beam(bm, (-2.02, -0.95, zd - 0.06), (2.02, -0.95, zd - 0.06), 0.1, 0.12, WD)
    for x in (-1.3, 1.3):
        C._beam(bm, (x, -0.95, zd - 0.12), (x, -0.5, hb - 0.05), 0.09, 0.09, WD)   # 버팀(기초 위에서 비스듬히)
        C._beam(bm, (x, -0.92, zd - 0.1), (x, -0.16, zd - 0.1), 0.1, 0.1, WD)     # 받침 각목
    # 변형별 살림: 0 = 말뚝에 걸어 말리는 가죽 · 매단 등, 1 = 말뚝을 기운 고대 합금 판 · 걸린 방패
    if variant == 0:
        C._box(bm, (0.9, -0.08, hb + 1.15), (0.95, 0.04, 1.1), Matrix.Rotation(0.05, 4, "Y"), HD)
        C._beam(bm, (-0.6, -0.95, zd + 0.4), (-0.6, -1.25, zd + 0.4), 0.04, 0.04, IR)
        C._box(bm, (-0.6, -1.25, zd + 0.3), (0.02, 0.02, 0.18), I, IR)
        C._lantern(bm, Vector((-0.6, -1.25, zd + 0.06)), IR, GW, 0.9)
        C._beam(bm, (-0.6, -0.95, zd + 0.4), (-0.6, -0.95, zd - 0.02), 0.05, 0.05, WD)
    else:
        plate = Matrix.Translation((-0.9, -0.04, hb + 1.05)) @ Matrix.Rotation(0.06, 4, "Y")
        _poly_slab(bm, [(-0.6, -0.55), (0.6, -0.55), (0.66, 0.62), (-0.62, 0.62)], -0.02, 0.02, AW, 0.008,
                   plate @ Matrix.Rotation(math.pi / 2, 4, "X"))
        for px in (-0.45, 0.45):
            C._box(bm, (-0.9 + px, -0.1, hb + 1.05), (0.05, 0.05, 0.05), I, IR)
        sh = R._lathe(bm, [(-0.03, 0.34), (0.02, 0.34), (0.05, 0.12), (0.07, 0.04)], 12, 1, 1, PL)
        for ring in sh:
            for v in ring:
                v.co = Matrix.Translation((1.2, -0.12, hb + 1.2)) @ Matrix.Rotation(math.pi / 2 + 0.1, 4, "X") @ v.co
    name = "fort_wall" if variant == 0 else "fort_wall_b"
    return C._finish(name, bm, ["ruin_block", "ruin_wood", "rt_stone", "rt_alloy", "rune_glyph", "rune_faint", "plank",
                                "lamp_iron", "window_glow", "hide", "alloy_worn"], 0.6)


def make_fort_wall_low(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    BL, WD, ST, AL, GL, FA, AW = range(7)
    hb = 0.78
    _ancient_block(bm, rng, -2.0, -0.6, hb + 0.06, 1.0, ST, AL, GL, FA, plate=False)
    C._course_wall(bm, rng, Vector((-0.58, 0)), Vector((2.0, 0)), 1.0, 0.0, hb, BL, course=0.38, jag=0.3)
    for k in range(14):
        if rng.random() < 0.45:
            continue
        x = -2.0 + (k + 0.5) * 4.0 / 14 + rng.uniform(-0.03, 0.03)
        b2 = bmesh.new()
        R._stake(b2, rng, 0.0, 0.0, rng.uniform(0.35, 0.95), rng.uniform(0.11, 0.14), WD)
        bmesh.ops.translate(b2, vec=Vector((x, rng.uniform(0.05, 0.18), hb - 0.22)), verts=b2.verts[:])
        _merge(bm, b2)
    # 쓰러진 합금 판(담 안쪽에 기대 누움)
    xf = Matrix.Translation((1.1, -0.62, 0.32)) @ Matrix.Rotation(-1.15, 4, "X") @ Matrix.Rotation(0.2, 4, "Z")
    _poly_slab(bm, [(-0.5, -0.35), (0.5, -0.35), (0.56, 0.35), (-0.46, 0.35)], -0.025, 0.025, AW, 0.01, xf)
    return C._finish("fort_wall_low", bm, ["ruin_block", "ruin_wood", "rt_stone", "rt_alloy", "rune_glyph", "rune_faint", "alloy_worn"], 0.6)


# ------------------------------------------------------------------ 모서리 망루

def make_tower(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    ST, AL, WD, PL, HD, IR, GW, GL, FA, CL = range(10)
    # 받침: 고대 석재 덩어리(2.6 × 2.6, 높이 2.1, 머리가 비스듬히 깨짐) + 합금 띠
    s = 1.3
    sq = [(-s, -s), (s, -s), (s, s), (-s, s)]
    ch = 0.16
    oct_ = [(-s + ch, -s), (s - ch, -s), (s, -s + ch), (s, s - ch), (s - ch, s), (-s + ch, s), (-s, s - ch), (-s, -s + ch)]
    rings = [[Vector((x, y, -0.15)) for x, y in oct_], [Vector((x, y, 1.6)) for x, y in oct_],
             [Vector((x * 0.97, y * 0.97, 2.1 - 0.12 * (x + s) / (2 * s))) for x, y in oct_]]
    _loft(bm, rings, ST)
    _loft(bm, [[Vector((x * 1.03, y * 1.03, 0.55)) for x, y in oct_], [Vector((x * 1.03, y * 1.03, 0.7)) for x, y in oct_]], AL)
    for fx, fy, nx, ny in ((0, -s, 0, -1), (-s, 0, -1, 0)):   # 앞·왼쪽 면에 새긴 글자(하나는 희미하게 빛남)
        at = _frame(Vector((fx, fy, 1.15)) + Vector((nx, ny, 0)) * 0.003, Vector((-ny, nx, 0)) if nx else Vector((1, 0, 0)),
                    Vector((nx, ny, 0)))
        _glyph(bm, at, 0.5, rng, FA if fy else GL, 0.08, 0.006)
    # 통나무 기둥 넷(받침 위 → 6.2m) + X자 버팀
    pz0, pz1 = 1.95, 6.2
    cs = 1.05
    corners = [(-cs, -cs), (cs, -cs), (cs, cs), (-cs, cs)]
    for x, y in corners:
        C._post(bm, rng, x, y, pz0, pz1, 0.13, WD)
    for i in range(4):
        (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
        if i == 0:
            continue   # 앞면(카메라 쪽)은 비워 망대가 보이게
        C._beam(bm, (x0, y0, pz0 + 0.2), (x1, y1, 4.3), 0.08, 0.08, WD)
        C._beam(bm, (x1, y1, pz0 + 0.2), (x0, y0, 4.3), 0.08, 0.08, WD)
    # 망대(높이 4.4): 판자 바닥 + 가장자리 판자 난간(앞은 낮게) + 가죽 두른 쪽
    zp = 4.4
    for k in range(10):
        x = -1.3 + (k + 0.5) * 0.26
        C._box(bm, (x, 0, zp), (0.245, 2.6, 0.06), Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z"), PL)
    for y in (-1.3, 1.3):
        C._beam(bm, (-1.4, y, zp - 0.1), (1.4, y, zp - 0.1), 0.14, 0.16, WD)
    for x in (-1.3, 1.3):
        C._beam(bm, (x, -1.4, zp - 0.1), (x, 1.4, zp - 0.1), 0.14, 0.16, WD)
    C._planks(bm, rng, Vector((-1.3, 1.32)), Vector((1.3, 1.32)), zp, zp + 1.0, PL, missing=0.1)
    C._planks(bm, rng, Vector((-1.32, -1.3)), Vector((-1.32, 1.3)), zp, zp + 1.0, PL, missing=0.15)
    C._planks(bm, rng, Vector((1.32, 1.3)), Vector((1.32, -1.3)), zp, zp + 1.0, PL, missing=0.15)
    C._beam(bm, (-1.35, -1.32, zp + 0.95), (1.35, -1.32, zp + 0.95), 0.08, 0.08, WD)   # 앞 난간(가로대 하나)
    C._box(bm, (0.55, -1.36, zp + 0.55), (1.1, 0.03, 0.75), Matrix.Rotation(0.04, 4, "Y"), HD)   # 난간에 건 가죽
    # 지붕: 네모뿔(가죽 덮개) — 기둥 위 들보 + 사면
    zr0, zr1 = pz1, pz1 + 1.25
    for i in range(4):
        (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
        C._beam(bm, (x0 * 1.1, y0 * 1.1, zr0), (x1 * 1.1, y1 * 1.1, zr0), 0.14, 0.14, WD)
        e0 = Vector((x0 * 1.45, y0 * 1.45, zr0 - 0.2))
        e1 = Vector((x1 * 1.45, y1 * 1.45, zr0 - 0.2))
        apex = Vector((0, 0, zr1))
        f = bm.faces.new((bm.verts.new(e0), bm.verts.new(e1), bm.verts.new(apex)))
        f.material_index = HD
        out = (e0 + e1) / 2
        out.z = 0.5
        f.normal_update()
        if f.normal.dot(out) < 0:
            f.normal_flip()
        f.tag = True
        f2 = bm.faces.new((bm.verts.new(e0 + Vector((0, 0, -0.03))), bm.verts.new(apex + Vector((0, 0, -0.03))),
                           bm.verts.new(e1 + Vector((0, 0, -0.03)))))
        f2.material_index = CL
        f2.normal_update()
        if f2.normal.dot(out) > 0:
            f2.normal_flip()
        f2.tag = True
        C._beam(bm, e0, apex, 0.08, 0.08, WD)   # 지붕 모서리 서까래
    # 매단 등(앞 오른쪽 처마) + 사다리(오른쪽 면)
    C._beam(bm, (1.2, -1.2, zr0 - 0.1), (1.65, -1.65, zr0 - 0.1), 0.06, 0.06, IR)
    C._box(bm, (1.65, -1.65, zr0 - 0.3), (0.02, 0.02, 0.35), I, IR)
    C._lantern(bm, Vector((1.65, -1.65, zr0 - 0.62)), IR, GW, 1.1)
    for side in (-0.28, 0.28):
        C._beam(bm, (1.55, side, 0.0), (1.38, side, zp + 0.9), 0.07, 0.07, WD)
    for k in range(13):
        z = 0.3 + k * 0.36
        t = z / (zp + 0.9)
        C._box(bm, (1.55 - 0.17 * t, 0, z), (0.05, 0.6, 0.05), I, WD)
    return C._finish("fort_tower", bm, ["rt_stone", "rt_alloy", "ruin_wood", "plank", "hide", "lamp_iron", "window_glow",
                                        "rune_glyph", "rune_faint", "tent_inner"], 0.6)


# ------------------------------------------------------------------ 겹친 널 지붕(숙소·기록실·대장간)

def _shingle_roof(bm, rng, x0: float, x1: float, y_eave: float, z_eave: float, y_ridge: float, z_ridge: float,
                  mat: int, alt: int | None = None, alt_frac: float = 0.0, row_len: float = 0.62, lap: float = 0.2) -> None:
    """처마 → 용마루로 줄줄이 겹친 널(줄마다 반 칸 엇갈림, 아랫단이 살짝 들려 줄마다 그림자 선).
    alt = 군데군데 다른 재질(판돌·합금 판으로 기운 곳)."""
    run = Vector((0, y_ridge - y_eave, z_ridge - z_eave))
    L = run.length
    u = run / L
    pitch = math.atan2(run.z, abs(run.y))
    sgn = 1 if y_ridge > y_eave else -1
    rows = max(2, math.ceil((L - lap) / (row_len - lap)))
    step = (L - row_len) / (rows - 1)
    for r in range(rows):
        t0 = r * step
        mid_t = t0 + row_len / 2
        base = Vector((0, y_eave, z_eave)) + u * mid_t
        x = x0 - (rng.uniform(0.0, 0.18) if r % 2 else 0.0)
        while x < x1:
            w = rng.uniform(0.22, 0.38)
            xa, xb = max(x, x0), min(x + w, x1)
            if xb - xa > 0.08:
                lift = 0.03 + rng.uniform(-0.01, 0.015)
                rot = Matrix.Rotation(sgn * (pitch - 0.05 + rng.uniform(-0.015, 0.015)), 4, "X") @ \
                    Matrix.Rotation(rng.uniform(-0.025, 0.025), 4, "Z")
                m = alt if (alt is not None and rng.random() < alt_frac) else mat
                c = base + Vector(((xa + xb) / 2, 0, lift + r * 0.004))
                _shingle(bm, c, xb - xa - 0.012, row_len + rng.uniform(-0.05, 0.02), 0.045, rot, m)
            x += w


def _shingle(bm, c: Vector, w: float, ln: float, t: float, rot: Matrix, mat: int) -> None:
    """널 한 장: 윗면 + 앞뒤 끝 두께 면만(밑면·옆면은 아랫줄에 가려 안 보임 — 상자의 반 삼각형)."""
    xf = Matrix.Translation(c) @ rot
    hw, hl, ht = w / 2, ln / 2, t / 2
    top = [bm.verts.new(xf @ Vector(p)) for p in ((-hw, -hl, ht), (hw, -hl, ht), (hw, hl, ht), (-hw, hl, ht))]
    lo0 = [bm.verts.new(xf @ Vector(p)) for p in ((-hw, -hl, -ht), (hw, -hl, -ht))]
    lo1 = [bm.verts.new(xf @ Vector(p)) for p in ((hw, hl, -ht), (-hw, hl, -ht))]
    r3 = rot.to_3x3()
    for vs, n in ((top, r3 @ UP), ((lo0[0], lo0[1], top[1], top[0]), r3 @ Vector((0, -1, 0))),
                  ((lo1[0], lo1[1], top[3], top[2]), r3 @ Vector((0, 1, 0)))):
        f = bm.faces.new(vs)
        f.normal_update()
        if f.normal.dot(n) < 0:
            f.normal_flip()
        f.material_index = mat
        f.smooth = False
        f.tag = True


def _chimney(bm, rng, x: float, y: float, z0: float, z1: float, w: float, mat: int, cap: int) -> None:
    """옛 돌로 쌓은 굴뚝(사각, 위가 조금 좁음) + 갓돌."""
    C._course_wall(bm, rng, Vector((x - w / 2, y)), Vector((x + w / 2, y)), w * 0.92, z0, z1, mat, course=0.28, jag=0.0)
    C._box(bm, (x, y, z1 + 0.05), (w + 0.12, w * 0.92 + 0.12, 0.1), I, cap, 0.02)


def make_lodge(seed: int):
    """숙소 2판: 발자국·문·창·집 안은 1판(camp_kit.make_lodge)과 같다(build_maps hollow·ENTERABLE).
    바뀐 것: 아랫벽 한 모퉁이에 고대 석재 덩어리, 겹친 널 지붕(판돌·합금 판으로 기운 곳), 용마루 덮개, 동쪽 박공 밖 돌 굴뚝,
    처마 등 둘, 처마 밑 말린 풀 다발, 옆벽에 기댄 장작."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood · 2 plank · 3 hide · 4 lamp_iron · 5 window_glow · 6 tent_inner · 7 roof_plank · 8 roof_hide
    # 9 roof_wood · 10 fur · 11 rt_stone · 12 rt_alloy · 13 roof_slate · 14 roof_alloy · 15 rune_glyph · 16 grass_dry · 17 wood_cut
    L, W, H0, H1, HR = 9.0, 4.6, 1.3, 2.7, 4.2
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    door = (L / 2 - 0.95, L / 2 + 0.95)
    C._course_wall(bm, rng, Vector((x0 + 1.6, y0)), Vector((x1, y0)), 0.55, 0.0, H0, 0, gaps=[(door[0] - 1.6, door[1] - 1.6)], jag=0.25)
    C._course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.55, 0.0, H0 + 0.2, 0, jag=0.3)
    C._course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y0 + 1.4)), 0.55, 0.0, H0, 0, jag=0.2)
    C._course_wall(bm, rng, Vector((x1, y0)), Vector((x1, y1)), 0.55, 0.0, H0, 0, jag=0.2)
    # 서남 모퉁이: 통째로 옮겨 온 고대 석재 덩어리(앞 1.6m · 옆 1.4m를 대신함) + 새긴 꺼진 글자
    _poly_slab(bm, [(x0 - 0.3, y0 - 0.3), (x0 + 1.62, y0 - 0.3), (x0 + 1.62, y0 + 0.27), (x0 - 0.3, y0 + 0.27)], -0.1, H0 + 0.15, 11, 0.05)
    _poly_slab(bm, [(x0 - 0.3, y0 + 0.25), (x0 + 0.27, y0 + 0.25), (x0 + 0.27, y0 + 1.42), (x0 - 0.3, y0 + 1.42)], -0.1, H0 + 0.08, 11, 0.05)
    at = _frame(Vector((x0 + 0.75, y0 - 0.302, 0.75)), Vector((1, 0, 0)), Vector((0, -1, 0)))
    _glyph(bm, at, 0.36, rng, 15, 0.08, 0.006)
    C._box(bm, (x0 + 0.66, y0 - 0.31, H0 + 0.02), (1.9, 0.06, 0.1), I, 12)
    for x in (x0 + 0.1, 0.0, x1 - 0.1):
        for y in (y0 + 0.05, y1 - 0.05):
            C._post(bm, rng, x, y, 0.0, H1 + 0.1, 0.15, 1)
    for x in (-1.02, 1.02):
        C._post(bm, rng, x, y0, 0.0, H1, 0.11, 1)
    for y in (y0, y1):
        C._beam(bm, (x0 - 0.3, y, H1), (x1 + 0.3, y, H1), 0.22, 0.24, 1)
    for x in (x0, x1):
        C._beam(bm, (x, y0 - 0.3, H1 - 0.05), (x, y1 + 0.3, H1 - 0.05), 0.2, 0.22, 1)
    C._beam(bm, (-1.1, y0 - 0.02, 2.05), (1.1, y0 - 0.02, 2.05), 0.16, 0.16, 1)
    C._planks(bm, rng, Vector((x0, y0 - 0.02)), Vector((-1.12, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2, missing=0.05)
    C._planks(bm, rng, Vector((1.12, y0 - 0.02)), Vector((2.0, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    C._planks(bm, rng, Vector((3.0, y0 - 0.02)), Vector((x1, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    C._planks(bm, rng, Vector((2.0, y0 - 0.02)), Vector((3.0, y0 - 0.02)), H0 - 0.05, H0 + 0.2, 2)
    C._planks(bm, rng, Vector((2.0, y0 - 0.02)), Vector((3.0, y0 - 0.02)), H1 - 0.45, H1 - 0.12, 2)
    C._planks(bm, rng, Vector((-1.0, y0 - 0.02)), Vector((1.0, y0 - 0.02)), 2.13, H1 - 0.12, 2)
    C._box(bm, (2.5, y0 + 0.25, (H0 + 0.2 + H1 - 0.45) / 2), (0.98, 0.04, H1 - 0.45 - H0 - 0.2), I, 5)
    C._beam(bm, (2.0, y0 - 0.07, (H0 + H1) / 2), (3.0, y0 - 0.07, (H0 + H1) / 2), 0.05, 0.05, 1)
    C._beam(bm, (2.5, y0 - 0.07, H0 + 0.2), (2.5, y0 - 0.07, H1 - 0.45), 0.05, 0.05, 1)
    C._planks(bm, rng, Vector((x1, y1 + 0.02)), Vector((x0, y1 + 0.02)), H0 + 0.1, H1 - 0.12, 2, missing=0.08)
    for xs, ys, xe, ye in ((x0 - 0.02, y1, x0 - 0.02, y0), (x1 + 0.02, y0, x1 + 0.02, y1)):
        C._planks(bm, rng, Vector((xs, ys)), Vector((xe, ye)), H0 - 0.05, H1 - 0.12, 2, missing=0.06)
        C._planks(bm, rng, Vector((xs, ys)), Vector((xe, ye)), H1 + 0.08,
                  lambda t: H1 + 0.08 + (HR - 0.15 - H1 - 0.08) * (1 - abs(2 * t - 1)), 2)
    # 겹친 널 지붕(판돌로 기운 곳 8%) + 합금 판 덧댐 둘 + 가죽 덧댐 하나 + 용마루 덮개
    for ye in (y0 - 0.55, y1 + 0.55):
        _shingle_roof(bm, rng, x0 - 0.45, x1 + 0.45, ye, H1 - 0.12, 0.0, HR, 7, 13, 0.08)
    for px, side in ((-2.6, -1), (1.4, 1)):
        t = 0.45
        ye = y0 - 0.55 if side < 0 else y1 + 0.55
        c = Vector((px, ye + (0.0 - ye) * t, H1 - 0.12 + (HR - H1 + 0.12) * t + 0.08))
        pitch = math.atan2(HR - H1 + 0.12, abs(ye))
        C._box(bm, c, (1.1, 1.0, 0.03), Matrix.Rotation(-side * pitch, 4, "X") @ Matrix.Rotation(0.06 * side, 4, "Z"), 14)
    c = Vector((3.3, (y0 - 0.55) * 0.62, H1 - 0.12 + (HR - H1 + 0.12) * 0.38 + 0.09))
    C._box(bm, c, (1.2, 0.9, 0.03), Matrix.Rotation(math.atan2(HR - H1 + 0.12, W / 2 + 0.55), 4, "X"), 8)
    C._beam(bm, (x0 - 0.5, 0, HR + 0.08), (x1 + 0.5, 0, HR + 0.08), 0.24, 0.2, 9)
    for k in range(14):   # 용마루 덮개 널(ㅅ자)
        x = x0 - 0.45 + (k + 0.5) * (L + 0.9) / 14
        for s in (-1, 1):
            C._box(bm, (x, s * 0.16, HR + 0.12), ((L + 0.9) / 14 - 0.02, 0.36, 0.04), Matrix.Rotation(s * 0.5, 4, "X"), 7)
    # 동쪽 박공 밖 돌 굴뚝(땅에서 지붕 위로)
    _chimney(bm, rng, x1 + 0.42, 1.0, 0.0, HR + 0.9, 0.78, 0, 11)
    # 처마 등 둘(문 옆 · 서쪽 끝) + 말린 풀 다발 셋
    for lx in (1.3, -3.4):
        C._beam(bm, (lx, y0 - 0.05, 2.25), (lx, y0 - 0.5, 2.25), 0.05, 0.05, 4)
        C._box(bm, (lx, y0 - 0.5, 2.15), (0.02, 0.02, 0.2), I, 4)
        C._lantern(bm, Vector((lx, y0 - 0.5, 1.9)), 4, 5)
    for bx in (-2.2, -1.75, 3.6):
        C._beam(bm, (bx, y0 - 0.45, H1 - 0.15), (bx, y0 - 0.45, H1 - 0.3), 0.015, 0.015, 1)
        bundle = R._lathe(bm, [(H1 - 0.75, 0.03), (H1 - 0.55, 0.11), (H1 - 0.35, 0.07), (H1 - 0.3, 0.03)], 6, 1, 1, 18)
        for ring in bundle:
            for v in ring:
                v.co += Vector((bx, y0 - 0.45, 0))
    # 서쪽 옆벽에 기댄 장작 줄
    for row in range(3):
        for k in range(6 - row):
            y = y0 + 0.9 + k * 0.32 + row * 0.16
            z = 0.12 + row * 0.2
            C._log(bm, rng, Vector((x0 - 0.75, y, z)), Vector((x0 - 0.3, y, z)), 0.1, 1, 17)
    # 집 안(1판과 같음)
    for bx in (-3.0, -0.9, 1.2):
        C._box(bm, (bx, y1 - 0.95, 0.06), (1.85, 0.8, 0.1), Matrix.Rotation(rng.uniform(-0.06, 0.06), 4, "Z"), 10)
        C._box(bm, (bx - 0.75, y1 - 0.95, 0.2), (0.32, 0.72, 0.22), I, 3)
    C._box(bm, (3.1, -0.1, 0.62), (1.1, 0.7, 0.07), I, 2)
    for lx, ly in ((2.65, -0.38), (3.55, -0.38), (2.65, 0.18), (3.55, 0.18)):
        C._box(bm, (lx, ly, 0.3), (0.07, 0.07, 0.6), I, 1)
    C._box(bm, (x0 + 0.55, -0.4, 0.9), (0.35, 1.6, 0.05), I, 2)
    C._box(bm, (x0 + 0.55, -0.4, 1.5), (0.35, 1.6, 0.05), I, 2)
    for sy in (-1.15, 0.35):
        C._box(bm, (x0 + 0.55, sy, 0.9), (0.38, 0.05, 1.8), I, 1)
    hinge = Vector((-0.92, y0 + 0.36, 0))
    rot = Matrix.Rotation(math.radians(168), 4, "Z")
    for k in range(6):
        c = hinge + rot @ Vector((0.15 + k * 0.3, 0, 0))
        C._box(bm, (c.x, c.y, 1.02), (0.29, 0.06, 1.98), rot, 2)
    return C._finish("camp_lodge", bm, ["ruin_block", "ruin_wood", "plank", "hide", "lamp_iron", "window_glow", "tent_inner",
                                        "roof_plank", "roof_hide", "roof_wood", "fur", "rt_stone", "rt_alloy", "roof_slate",
                                        "roof_alloy", "rune_glyph", "grass_dry", "wood_cut", "herb_dry"])


def make_archive(seed: int):
    """기록실 2판(발자국·문·창·집 안은 1판과 같음): 겹친 널 외쪽 지붕(앞 높음), 굴뚝 대신 지붕 위 작은 환기 갓,
    문 옆 해독 중인 고대 비석(검은 석재 + 합금 테 + 새긴 글자 — 몇 줄은 희미하게 빛남) + 삼발이에 올린 청록 결정 렌즈 +
    쪽지를 꽂은 기록 판 + 창턱 촛불 무리 + 처마 등."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_stone · 1 ruin_wood · 2 plank · 3 window_glow · 4 tent_inner · 5 rt_stone · 6 rune_glyph · 7 roof_plank
    # 8 roof_wood · 9 wax · 10 rt_alloy · 11 rune_faint · 12 crystal_teal · 13 lamp_iron · 14 parchment · 15 candle_flame · 16 roof_slate
    L, W = 5.0, 4.2
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    hf, hb = 3.0, 2.5
    C._course_wall(bm, rng, Vector((x0, y0)), Vector((x1, y0)), 0.6, 0.0, hf - 0.15, 0, gaps=[(0.38, 2.45), (3.3, 4.1)], jag=0.2)
    C._course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.6, 0.0, hb - 0.15, 0, jag=0.2)
    C._course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y0)), 0.6, 0.0, hb, 0, jag=0.15)
    C._course_wall(bm, rng, Vector((x1, y0)), Vector((x1, y1)), 0.6, 0.0, hb, 0, jag=0.15)
    C._course_wall(bm, rng, Vector((x0 + 0.38, y0)), Vector((x0 + 2.45, y0)), 0.6, 2.15, hf - 0.15, 0)
    C._course_wall(bm, rng, Vector((x0 + 3.3, y0)), Vector((x0 + 4.1, y0)), 0.6, 0.0, 1.0, 0)
    C._course_wall(bm, rng, Vector((x0 + 3.3, y0)), Vector((x0 + 4.1, y0)), 0.6, 2.0, hf - 0.15, 0)
    C._beam(bm, (x0 + 0.28, y0 - 0.05, 2.12), (x0 + 2.55, y0 - 0.05, 2.12), 0.2, 0.14, 1)
    C._beam(bm, (x0 + 3.2, y0 - 0.05, 2.02), (x0 + 4.2, y0 - 0.05, 2.02), 0.2, 0.12, 1)
    # 창 안 어둠 + 창턱 촛불 무리(창 아래 돌 위)
    for k in range(5):
        cx = x0 + 3.45 + k * 0.12 + rng.uniform(-0.02, 0.02)
        hh = rng.uniform(0.08, 0.2)
        C._box(bm, (cx, y0 - 0.12, 1.0 + hh / 2), (0.05, 0.05, hh), I, 9)
        C._box(bm, (cx, y0 - 0.12, 1.0 + hh + 0.03), (0.025, 0.025, 0.05), I, 15)
    for cx, cy, cz in ((1.42, -0.05, 0.9), (1.45, y1 - 0.52, 1.66), (-0.3, y1 - 0.52, 0.56)):
        C._box(bm, (cx, cy, cz + 0.07), (0.06, 0.06, 0.14), I, 9)
        C._box(bm, (cx, cy, cz + 0.17), (0.035, 0.035, 0.06), I, 15)
    # 외쪽 지붕: 서까래 셋 + 겹친 널(판돌 섞임) + 위 작은 환기 갓
    for x in (x0 - 0.2, 0, x1 + 0.2):
        C._beam(bm, (x, y0 - 0.6, hf - 0.02), (x, y1 + 0.5, hb - 0.2), 0.14, 0.16, 8)
    _shingle_roof(bm, rng, x0 - 0.35, x1 + 0.35, y1 + 0.45, hb - 0.12, y0 - 0.55, hf + 0.08, 7, 16, 0.1, 0.58, 0.18)
    C._box(bm, (1.2, 0.4, (hf + hb) / 2 + 0.25), (0.5, 0.5, 0.42), I, 0)
    C._box(bm, (1.2, 0.4, (hf + hb) / 2 + 0.5), (0.7, 0.7, 0.06), I, 8)
    # 집 안(1판과 같음)
    for z in (0.5, 1.05, 1.6):
        C._box(bm, (0.6, y1 - 0.52, z), (2.0, 0.42, 0.05), I, 2)
    for sx in (-0.42, 1.62):
        C._box(bm, (sx, y1 - 0.52, 0.95), (0.06, 0.42, 1.9), I, 1)
    for k in range(9):
        C._box(bm, (-0.2 + k * 0.2, y1 - 0.52, 1.13 + (k % 3) * 0.55 - 0.55), (0.1, 0.3, 0.1), I, 14)
    C._box(bm, (0.95, 0.15, 0.82), (1.2, 0.75, 0.06), Matrix.Rotation(0.12, 4, "X"), 2)
    for lx, ly in ((0.45, -0.15), (1.45, -0.15), (0.45, 0.45), (1.45, 0.45)):
        C._box(bm, (lx, ly, 0.4), (0.07, 0.07, 0.8), I, 1)
    C._box(bm, (1.0, 0.12, 0.87), (0.5, 0.36, 0.01), Matrix.Rotation(0.12, 4, "X"), 14)
    # 해독 중인 고대 비석(문 오른쪽 앞, 뒤로 기댐) + 합금 테 + 글자 넷(둘은 희미하게 빛남 — 해독가가 깨운 줄)
    sx, sy = x0 + 4.55, y0 - 0.7
    xf = Matrix.Translation((sx, sy, 0)) @ Matrix.Rotation(-0.1, 4, "X")
    _poly_slab(bm, [(-0.42, -0.13), (0.42, -0.13), (0.48, 0.0), (0.42, 0.13), (-0.42, 0.13), (-0.48, 0.0)], -0.1, 1.75, 5, 0.04, xf)
    for z in (0.12, 1.6):
        _poly_slab(bm, [(-0.46, -0.15), (0.46, -0.15), (0.52, 0.0), (0.46, 0.15), (-0.46, 0.15), (-0.52, 0.0)], z, z + 0.1, 10, 0.01, xf)
    for k, (gx, gz) in enumerate(((-0.18, 0.55), (0.18, 0.55), (-0.18, 1.15), (0.18, 1.15))):
        at = _frame(xf @ Vector((gx, -0.132, gz)), xf.to_3x3() @ Vector((1, 0, 0)), xf.to_3x3() @ Vector((0, -1, 0)))
        _glyph(bm, at, 0.3, rng, 11 if k in (0, 3) else 6, 0.08, 0.006)
    # 삼발이 + 청록 결정 렌즈(비석 앞 — 해독가가 룬을 비춰 읽는 도구)
    lx, ly = sx - 0.85, sy - 0.75
    for k in range(3):
        a = math.tau * k / 3 + 0.3
        C._beam(bm, (lx + math.cos(a) * 0.32, ly + math.sin(a) * 0.32, 0.0), (lx, ly, 1.05), 0.035, 0.035, 1)
    C._box(bm, (lx, ly, 1.08), (0.12, 0.12, 0.06), I, 13)
    lens = R._lathe(bm, [(-0.04, 0.0), (-0.03, 0.12), (0.0, 0.15), (0.03, 0.12), (0.04, 0.0)], 10, 1, 1, 12)
    for ring in lens:
        for v in ring:
            v.co = Matrix.Translation((lx, ly, 1.28)) @ Matrix.Rotation(1.35, 4, "X") @ Matrix.Rotation(0.6, 4, "Z") @ v.co
    rim = R._lathe(bm, [(-0.02, 0.165), (0.02, 0.165)], 10, 1, 1, 13)
    for ring in rim:
        for v in ring:
            v.co = Matrix.Translation((lx, ly, 1.28)) @ Matrix.Rotation(1.35, 4, "X") @ Matrix.Rotation(0.6, 4, "Z") @ v.co
    C._beam(bm, (lx, ly, 1.1), (lx, ly - 0.02, 1.16), 0.03, 0.03, 13)
    # 기록 판(문 왼쪽 벽): 판자 + 쪽지 여섯
    bx = x0 + 0.12
    C._box(bm, (bx, y0 - 0.34, 1.45), (0.62, 0.05, 0.8), I, 2)
    for k in range(6):
        C._box(bm, (bx - 0.2 + (k % 3) * 0.2 + rng.uniform(-0.03, 0.03), y0 - 0.37, 1.65 - (k // 3) * 0.35),
               (0.15, 0.01, 0.2), Matrix.Rotation(rng.uniform(-0.12, 0.12), 4, "Y"), 14)
    # 처마 등(문 위)
    C._beam(bm, (x0 + 1.45, y0 - 0.05, 2.5), (x0 + 1.45, y0 - 0.55, 2.5), 0.05, 0.05, 13)
    C._box(bm, (x0 + 1.45, y0 - 0.55, 2.4), (0.02, 0.02, 0.2), I, 13)
    C._lantern(bm, Vector((x0 + 1.45, y0 - 0.55, 2.15)), 13, 3)
    return C._finish("archive_hut", bm, ["ruin_stone", "ruin_wood", "plank", "window_glow", "tent_inner", "rt_stone", "rune_glyph",
                                         "roof_plank", "roof_wood", "wax", "rt_alloy", "rune_faint", "crystal_teal", "lamp_iron",
                                         "parchment", "candle_flame", "roof_slate"])


def make_smithy(seed: int):
    """대장간 2판(발자국 같음): 1판 구조에 겹친 널 지붕 + 합금 판 덧댐, 지붕 위로 높인 굴뚝(연기 자리), 기둥에 박은 고대 합금 띠,
    풀무 옆 고대 석재 받침에 박힌 '식은 룬 핵 조각'(두르간이 쇠를 달굴 때 쓰는 잿불), 연장 걸이·담금 통·숫돌."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 ruin_wood · 2 plank · 3 lamp_iron · 4 forge_coal · 5 hide · 6 water · 7 ruin_stone · 8 roof_plank
    # 9 roof_alloy · 10 rt_stone · 11 rt_alloy · 12 rt_circuit · 13 roof_wood
    L, W = 5.2, 4.0
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    hf, hb = 3.1, 2.4
    for x in (x0 + 0.15, x1 - 0.15):
        C._post(bm, rng, x, y0 + 0.15, 0.0, hf, 0.14, 1)
        C._post(bm, rng, x, y1 - 0.15, 0.0, hb, 0.14, 1)
        C._box(bm, (x, y0 + 0.15, 1.2), (0.32, 0.32, 0.1), I, 11)   # 기둥에 박은 합금 띠
    C._post(bm, rng, 0.0, y1 - 0.15, 0.0, hb, 0.13, 1)
    C._beam(bm, (x0 - 0.2, y0 + 0.15, hf), (x1 + 0.2, y0 + 0.15, hf), 0.2, 0.22, 1)
    C._beam(bm, (x0 - 0.2, y1 - 0.15, hb), (x1 + 0.2, y1 - 0.15, hb), 0.2, 0.2, 1)
    for x in (x0 - 0.1, -0.2, x1 + 0.1):
        C._beam(bm, (x, y0 - 0.45, hf + 0.08), (x, y1 + 0.4, hb - 0.02), 0.12, 0.14, 13)
    # 겹친 널 지붕(굴뚝 자리 비움): 굴뚝 x 구간을 빼고 두 번
    for xa, xb in ((x0 - 0.3, -1.6), (-0.7, x1 + 0.3)):
        _shingle_roof(bm, rng, xa, xb, y1 + 0.4, hb + 0.05, y0 - 0.45, hf + 0.15, 8, 9, 0.07, 0.56, 0.18)
    C._course_wall(bm, rng, Vector((x1, y1)), Vector((x0, y1)), 0.5, 0.0, 1.1, 0, jag=0.2)
    C._planks(bm, rng, Vector((x1, y1 + 0.05)), Vector((x0, y1 + 0.05)), 1.05, hb - 0.1, 2, missing=0.12)
    C._course_wall(bm, rng, Vector((x0, y1)), Vector((x0, y1 - 1.6)), 0.5, 0.0, 0.9, 0, jag=0.3)
    fx, fy = -1.15, 0.95
    for p0, p1 in (((fx - 0.85, fy - 0.6), (fx + 0.85, fy - 0.6)), ((fx - 0.85, fy + 0.55), (fx + 0.85, fy + 0.55)),
                   ((fx - 0.85, fy - 0.6), (fx - 0.85, fy + 0.55)), ((fx + 0.85, fy - 0.6), (fx + 0.85, fy + 0.55))):
        C._course_wall(bm, rng, Vector(p0), Vector(p1), 0.3, 0.0, 0.85, 7)
    C._box(bm, (fx, fy, 0.4), (1.5, 1.0, 0.8), I, 7)
    C._box(bm, (fx, fy - 0.05, 0.83), (1.05, 0.65, 0.06), I, 4)
    for k in range(6):
        C._blk(bm, rng, (fx + rng.uniform(-0.4, 0.4), fy + rng.uniform(-0.25, 0.2), 0.88), (0.16, 0.13, 0.08),
               Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 4)
    for z0, z1, w in ((1.15, 2.0, 1.25), (2.0, 4.9, 0.7)):
        C._course_wall(bm, rng, Vector((fx - w / 2, fy + 0.05)), Vector((fx + w / 2, fy + 0.05)), w * 0.9, z0, z1, 7, course=0.3)
    C._box(bm, (fx, fy + 0.05, 4.95), (0.86, 0.78, 0.1), I, 10, 0.02)
    for px in (-0.55, 0.55):
        C._beam(bm, (fx + px, fy - 0.45, 0.9), (fx + px * 0.9, fy - 0.3, 1.2), 0.05, 0.05, 3)
    bx, by = fx + 1.2, fy + 0.1
    C._box(bm, (bx, by, 0.55), (0.5, 0.9, 0.05), Matrix.Rotation(0.12, 4, "X"), 2)
    C._box(bm, (bx, by, 0.35), (0.5, 0.9, 0.05), I, 2)
    C._box(bm, (bx, by + 0.05, 0.45), (0.46, 0.75, 0.16), I, 5)
    C._beam(bm, (bx, by - 0.45, 0.45), (fx + 0.7, fy - 0.1, 0.65), 0.06, 0.06, 3)
    # 모루(1판과 같은 자리 — 두르간이 이 앞에 선다)
    ax, ay = 0.55, -0.6
    C._post(bm, rng, ax, ay, 0.0, 0.62, 0.3, 1, sides=9)
    C._box(bm, (ax, ay, 0.68), (0.5, 0.22, 0.1), I, 3, 0.02)
    C._box(bm, (ax, ay, 0.8), (0.34, 0.16, 0.14), I, 3, 0.01)
    C._box(bm, (ax, ay, 0.93), (0.58, 0.22, 0.12), I, 3, 0.015)
    R._tube_line(bm, [Vector((ax + 0.29, ay, 0.93)), Vector((ax + 0.45, ay, 0.92)), Vector((ax + 0.58, ay, 0.9))],
                 [0.075, 0.045, 0.012], 7, 3)
    C._box(bm, (ax - 0.05, ay - 0.05, 1.02), (0.05, 0.05, 0.3), Matrix.Rotation(1.2, 4, "Y"), 1)
    C._box(bm, (ax + 0.07, ay - 0.05, 1.04), (0.12, 0.06, 0.06), I, 3)
    C._box(bm, (ax + 0.12, ay + 0.02, 1.0), (0.3, 0.04, 0.02), Matrix.Rotation(0.2, 4, "Z"), 4)   # 모루 위 달군 쇠막대
    tx, ty = 1.75, 0.6
    C._box(bm, (tx, ty, 0.3), (1.2, 0.6, 0.6), I, 2)
    C._box(bm, (tx, ty, 0.56), (1.08, 0.48, 0.04), I, 6)
    gx, gy = 1.85, -0.9
    for px in (-0.22, 0.22):
        C._beam(bm, (gx + px, gy - 0.25, 0.0), (gx + px, gy + 0.05, 0.75), 0.07, 0.07, 1)
        C._beam(bm, (gx + px, gy + 0.25, 0.0), (gx + px, gy + 0.05, 0.75), 0.07, 0.07, 1)
    wheel = R._lathe(bm, [(-0.07, 0.42), (0.07, 0.42)], 14, 1, 1, 0)
    for ring in wheel:
        for v in ring:
            v.co = Matrix.Rotation(math.pi / 2, 4, "Y") @ v.co + Vector((gx, gy + 0.05, 0.78))
    C._beam(bm, (0.3, y1 - 0.35, 1.75), (2.2, y1 - 0.35, 1.75), 0.08, 0.08, 1)
    for k, x in enumerate((0.5, 0.85, 1.2, 1.55, 1.9)):
        ln = rng.uniform(0.45, 0.7)
        C._box(bm, (x, y1 - 0.4, 1.75 - ln / 2), (0.035, 0.035, ln), Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Y"), 3 if k % 2 else 1)
        if k % 2 == 0:
            C._box(bm, (x, y1 - 0.4, 1.75 - ln), (0.14, 0.07, 0.07), I, 3)
    # 앞 왼쪽: 고대 석재 받침 위에 놓인 룬 핵 조각(금빛 금) — 두르간이 쇠에 룬을 먹일 때 쓰는 불씨
    kx, ky = x0 + 0.65, y0 - 0.25
    _poly_slab(bm, [(-0.32, -0.32), (0.32, -0.32), (0.32, 0.32), (-0.32, 0.32)], -0.05, 0.62, 10, 0.04,
               Matrix.Translation((kx, ky, 0)) @ Matrix.Rotation(0.3, 4, "Z"))
    C._box(bm, (kx, ky, 0.6), (0.7, 0.7, 0.05), Matrix.Rotation(0.3, 4, "Z"), 11)
    frag = [Vector(v) for v in ((0.17, 0, 0.62), (0, 0.15, 0.62), (-0.16, 0, 0.62), (0, -0.14, 0.62), (0.02, 0.01, 0.98))]
    vs = [bm.verts.new(v + Vector((kx, ky, 0))) for v in frag]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        bm.faces.new((vs[a], vs[b], vs[4])).material_index = 10
    bm.faces.new((vs[3], vs[2], vs[1], vs[0])).material_index = 10
    for a in (0, 2):
        n = ((frag[a] - frag[4]).cross(frag[(a + 1) % 4] - frag[4])).normalized()
        if n.z < 0:
            n = -n
        T._strip(bm, frag[4].lerp(frag[a], 0.2) + Vector((kx, ky, 0)), frag[a].lerp(frag[(a + 1) % 4], 0.5) + Vector((kx, ky, 0)),
                 n, 0.025, 12, 0.008)
    return C._finish("smithy", bm, ["ruin_block", "ruin_wood", "plank", "lamp_iron", "forge_coal", "hide", "water", "ruin_stone",
                                    "roof_plank", "roof_alloy", "rt_stone", "rt_alloy", "rt_circuit", "roof_wood"])


# ------------------------------------------------------------------ 가면 쓴 행상인의 천막

def make_merchant_tent(seed: int):
    """행상인의 천막(3.4 × 2.4m, 앞 = -y 열림): 앞 기둥 2.5m · 뒤 1.9m에 건 가죽 차양(처진 천), 뒤·옆 드리운 천,
    판매대 위 청록·자줏빛 병과 작은 상자(심연에서 온 물건 — 바이블 3-4), 차양 앞단에 줄줄이 매단 방울, 새장 둘,
    가면을 건 판, 등 둘, 둘둘 만 깔개."""
    rng = random.Random(seed)
    bm = bmesh.new()
    WD, HD, IN, PL, IR, GW, CT, CV, BO, RP, BC = range(11)
    # ruin_wood · hide · tent_inner · plank · lamp_iron · window_glow · crystal_teal · crystal_violet · bone · tent_rope · banner_cloth
    hx, hy = 1.7, 1.2
    zf, zb = 2.5, 1.9
    for x, y, z in ((-hx, -hy, zf), (hx, -hy, zf), (-hx, hy, zb), (hx, hy, zb)):
        C._post(bm, rng, x, y, 0.0, z + 0.12, 0.08, WD)
    C._beam(bm, (-hx - 0.15, -hy, zf), (hx + 0.15, -hy, zf), 0.1, 0.1, WD)
    C._beam(bm, (-hx - 0.15, hy, zb), (hx + 0.15, hy, zb), 0.1, 0.1, WD)
    # 차양: 처진 천(격자 9 × 5, 가운데가 처짐) — 겉 hide, 속 tent_inner
    nx, ny = 9, 5
    grid = []
    for j in range(ny + 1):
        t = j / ny
        row = []
        for i in range(nx + 1):
            s = i / nx
            x = -hx - 0.25 + (2 * hx + 0.5) * s
            y = -hy - 0.15 + (2 * hy + 0.3) * t
            z = zf + 0.05 + (zb - zf) * t - 0.16 * math.sin(math.pi * s) * math.sin(math.pi * t) - (0.08 if j == 0 and i % 2 else 0)
            row.append(Vector((x, y, z)))
        grid.append(row)
    vo = [[bm.verts.new(p) for p in row] for row in grid]
    vi = [[bm.verts.new(p - Vector((0, 0, 0.015))) for p in row] for row in grid]
    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new((vo[j][i], vo[j][i + 1], vo[j + 1][i + 1], vo[j + 1][i]))
            f.material_index = HD
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
            f.tag = True
            g = bm.faces.new((vi[j][i], vi[j + 1][i], vi[j + 1][i + 1], vi[j][i + 1]))
            g.material_index = IN
            g.normal_update()
            if g.normal.z > 0:
                g.normal_flip()
            g.tag = True
    # 뒤 드리운 천 + 옆 반쯤 드리운 천(바깥 = +y·±x)
    for (a, b, out) in (((-hx, hy + 0.03), (hx, hy + 0.03), Vector((0, 1, 0))),):
        q = [bm.verts.new((a[0], a[1], 0.05)), bm.verts.new((b[0], b[1], 0.05)), bm.verts.new((b[0], b[1], zb)), bm.verts.new((a[0], a[1], zb))]
        R._face_out(bm, q, out, BC).tag = True
        q2 = [bm.verts.new((a[0], a[1] - 0.012, 0.05)), bm.verts.new((b[0], b[1] - 0.012, 0.05)),
              bm.verts.new((b[0], b[1] - 0.012, zb)), bm.verts.new((a[0], a[1] - 0.012, zb))]
        R._face_out(bm, q2, -out, IN).tag = True
    for sx in (-1, 1):
        x = sx * (hx + 0.03)
        q = [bm.verts.new((x, hy, 0.6)), bm.verts.new((x, 0.1, 1.2)), bm.verts.new((x, 0.1, zf - 0.25)), bm.verts.new((x, hy, zb))]
        R._face_out(bm, q, Vector((sx, 0, 0)), HD).tag = True
        q2 = [bm.verts.new((x - sx * 0.012, hy, 0.6)), bm.verts.new((x - sx * 0.012, 0.1, 1.2)),
              bm.verts.new((x - sx * 0.012, 0.1, zf - 0.25)), bm.verts.new((x - sx * 0.012, hy, zb))]
        R._face_out(bm, q2, Vector((-sx, 0, 0)), IN).tag = True
    # 판매대(앞) + 그 위 병·상자
    C._box(bm, (0, -0.55, 0.85), (2.6, 0.65, 0.06), I, PL)
    for x in (-1.2, 1.2):
        for y in (-0.8, -0.3):
            C._box(bm, (x, y, 0.42), (0.07, 0.07, 0.84), I, WD)
    C._box(bm, (0, -0.86, 0.6), (2.5, 0.03, 0.45), I, BC)   # 판매대 앞 천
    for k in range(11):
        x = -1.15 + k * 0.23 + rng.uniform(-0.03, 0.03)
        y = -0.55 + rng.uniform(-0.18, 0.18)
        h = rng.uniform(0.12, 0.28)
        r = rng.uniform(0.045, 0.075)
        mat = CT if k % 3 != 1 else CV
        jar = R._lathe(bm, [(0.88, r * 0.8), (0.88 + h * 0.3, r), (0.88 + h * 0.75, r * 0.95), (0.88 + h * 0.85, r * 0.45),
                            (0.88 + h, r * 0.4)], 8, 1, 1, mat)
        for ring in jar:
            for v in ring:
                v.co += Vector((x, y, 0))
        C._box(bm, (x, y, 0.88 + h + 0.015), (r * 0.9, r * 0.9, 0.03), I, WD)   # 마개
    for x in (-0.55, 0.75):
        C._box(bm, (x, -0.42, 0.98), (0.3, 0.22, 0.2), Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Z"), WD, 0.01)
    # 방울 줄(차양 앞단 아래로 매단 방울 일곱) + 뼈 부적
    for k in range(7):
        x = -1.5 + k * 0.5 + rng.uniform(-0.05, 0.05)
        ln = rng.uniform(0.3, 0.6)
        C._box(bm, (x, -hy - 0.1, zf - ln / 2), (0.012, 0.012, ln), I, RP)
        bell = R._lathe(bm, [(-0.05, 0.05), (0.0, 0.045), (0.04, 0.03), (0.06, 0.012)], 8, 1, 1, IR)
        for ring in bell:
            for v in ring:
                v.co += Vector((x, -hy - 0.1, zf - ln - 0.03))
        if k % 2:
            C._box(bm, (x + 0.05, -hy - 0.1, zf - ln * 0.6), (0.03, 0.015, 0.12), Matrix.Rotation(0.3, 4, "Y"), BO)
    # 새장 둘(왼쪽 앞 기둥에 매단 것 · 뒤 땅에 놓은 것)
    for cx, cy, cz, s in ((-hx + 0.35, -hy + 0.15, 1.55, 0.9), (1.15, 0.65, 0.0, 1.0)):
        for k in range(8):
            a = math.tau * k / 8
            C._box(bm, (cx + math.cos(a) * 0.16 * s, cy + math.sin(a) * 0.16 * s, cz + 0.22 * s), (0.012, 0.012, 0.42 * s), I, IR)
        for z in (0.0, 0.43):
            for ring in R._lathe(bm, [(cz + z * s, 0.17 * s), (cz + z * s + 0.025, 0.17 * s)], 10, 1, 1, IR):
                for v in ring:
                    v.co += Vector((cx, cy, 0))
        C._box(bm, (cx, cy, cz + 0.47 * s), (0.1, 0.1, 0.04), I, IR)
        if cz > 0:
            C._box(bm, (cx, cy, cz + 0.7), (0.012, 0.012, 0.42), I, RP)
        else:
            C._box(bm, (cx, cy, cz + 0.12), (0.07, 0.07, 0.07), Matrix.Rotation(0.6, 4, "Z"), CV)   # 갇힌 자줏빛 결정
    # 가면을 건 판(뒤 오른쪽) — 뼈빛 가면 넷(눈구멍 두 개)
    C._box(bm, (0.9, hy - 0.08, 1.35), (1.1, 0.05, 0.75), I, PL)
    for k in range(4):
        mx = 0.55 + (k % 2) * 0.42
        mz = 1.55 - (k // 2) * 0.38
        mask = R._lathe(bm, [(-0.13, 0.03), (-0.08, 0.1), (0.05, 0.11), (0.12, 0.06), (0.14, 0.01)], 8, 1.0, 0.45, BO)
        for ring in mask:
            for v in ring:
                v.co = Matrix.Translation((mx, hy - 0.14, mz)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ \
                    Matrix.Rotation(rng.uniform(-0.15, 0.15), 4, "Y") @ Vector((v.co.x, v.co.y, v.co.z))
        for ex in (-0.04, 0.04):
            C._box(bm, (mx + ex, hy - 0.2, mz + 0.03), (0.035, 0.02, 0.02), I, IN)
    # 등 둘(앞 기둥 위 · 뒤 오른쪽 기둥)
    for lx, ly, lz in ((hx + 0.1, -hy - 0.25, zf - 0.45), (-hx - 0.1, hy - 0.1, zb - 0.4)):
        C._beam(bm, (lx * 0.94, ly, lz + 0.35), (lx, ly, lz + 0.35), 0.04, 0.04, IR)
        C._box(bm, (lx, ly, lz + 0.26), (0.015, 0.015, 0.18), I, RP)
        C._lantern(bm, Vector((lx, ly, lz)), IR, GW, 0.85)
    # 둘둘 만 깔개 둘 + 짐 자루(왼쪽 뒤)
    for k, (rx, ry) in enumerate(((-1.1, 0.75), (-0.75, 0.95))):
        R._tube_line(bm, [Vector((rx - 0.45, ry, 0.13 + k * 0.2)), Vector((rx + 0.45, ry, 0.13 + k * 0.2))], [0.12, 0.12], 8,
                     BC if k else HD)
    return C._finish("merchant_tent", bm, ["ruin_wood", "hide", "tent_inner", "plank", "lamp_iron", "window_glow", "crystal_teal",
                                           "crystal_violet", "bone", "tent_rope", "banner_cloth"], 0.7)


# ------------------------------------------------------------------ 순례자의 제단(북문)

def make_pilgrim_shrine(seed: int):
    """순례자의 문 앞 작은 제단(폭 1.5m): 고대 석재 받침(합금 윗판, 새긴 글자) + 초 무리 + 잿불 그릇 + 바친 돌·뼈 부적 +
    뒤에 두 기둥과 가로대, 거기 묶은 천 조각(떠나는 순례자가 하나씩 묶는다)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    ST, AL, WX, FL, WD, BC, HD, EB, GL, BO, PA = range(11)
    _poly_slab(bm, [(-0.7, -0.35), (0.7, -0.35), (0.78, 0.0), (0.7, 0.35), (-0.7, 0.35), (-0.78, 0.0)], -0.1, 0.82, ST, 0.04)
    _poly_slab(bm, [(-0.74, -0.38), (0.74, -0.38), (0.82, 0.0), (0.74, 0.38), (-0.74, 0.38), (-0.82, 0.0)], 0.8, 0.88, AL, 0.015)
    at = _frame(Vector((0, -0.352, 0.42)), Vector((1, 0, 0)), Vector((0, -1, 0)))
    _glyph(bm, at, 0.3, rng, GL, 0.08, 0.006)
    for k in range(13):   # 초 무리(앞·양옆, 높이 제각각)
        x = rng.uniform(-0.62, 0.62)
        y = rng.uniform(-0.3, 0.1)
        h = rng.uniform(0.06, 0.3)
        r = rng.uniform(0.025, 0.045)
        for ring in R._lathe(bm, [(0.88, r * 1.25), (0.89, r), (0.88 + h, r)], 6, 1, 1, WX):
            for v in ring:
                v.co += Vector((x, y, 0))
        C._box(bm, (x, y, 0.88 + h + 0.03), (0.022, 0.022, 0.05), I, FL)
    bowl = R._lathe(bm, [(0.88, 0.08), (0.92, 0.17), (0.98, 0.2), (0.99, 0.18)], 10, 1, 1, AL)
    for ring in bowl:
        for v in ring:
            v.co += Vector((0.0, 0.18, 0))
    for ring in R._lathe(bm, [(0.95, 0.17), (0.99, 0.1), (1.0, 0.02)], 10, 1, 1, EB):
        for v in ring:
            v.co += Vector((0.0, 0.18, 0))
    for _ in range(6):   # 바친 돌
        a = rng.uniform(0, math.tau)
        _rock(bm, rng, Vector((math.cos(a) * rng.uniform(0.85, 1.1), math.sin(a) * 0.55 - 0.1, 0.05)),
              Vector((0.14, 0.11, 0.09)), ST)
    for x in (-0.85, 0.85):
        C._post(bm, rng, x, 0.45, 0.0, 2.3, 0.07, WD)
    C._beam(bm, (-1.0, 0.45, 2.15), (1.0, 0.45, 2.15), 0.08, 0.08, WD)
    for k in range(9):   # 묶은 천 조각
        x = -0.75 + k * 0.19 + rng.uniform(-0.03, 0.03)
        ln = rng.uniform(0.35, 0.8)
        mat = (BC, HD, PA)[k % 3]
        C._box(bm, (x, 0.45, 2.15 - ln / 2), (0.07, 0.012, ln), Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Y"), mat)
    C._box(bm, (0.3, 0.45, 1.65), (0.03, 0.02, 0.14), Matrix.Rotation(0.2, 4, "Y"), BO)
    return C._finish("pilgrim_shrine", bm, ["rt_stone", "rt_alloy", "wax", "candle_flame", "ruin_wood", "banner_cloth", "hide",
                                            "ember_bed", "rune_glyph", "bone", "parchment"], 0.6)


# ------------------------------------------------------------------ 살림: 광석 더미 · 빨래 줄 · 텃밭

def make_ore_pile(seed: int):
    """룬 광석 더미(지름 약 1.8m): 캐 온 돌 무더기 사이 청록 룬 광석 조각 + 박아 둔 곡괭이 + 바구니."""
    rng = random.Random(seed)
    bm = bmesh.new()
    RS, CT, WD, IR, HD = range(5)
    for k in range(22):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random()) * 0.8
        z = max(0.05, 0.45 * (1 - r / 0.85)) * rng.uniform(0.6, 1.0)
        s = rng.uniform(0.16, 0.3)
        _rock(bm, rng, Vector((math.cos(a) * r, math.sin(a) * r * 0.8, z)), Vector((s, s * 0.85, s * 0.7)), RS)
    for k in range(9):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.1, 0.65)
        base = Vector((math.cos(a) * r, math.sin(a) * r * 0.8, max(0.08, 0.4 * (1 - r / 0.85))))
        axis = (Vector((math.cos(a), math.sin(a), 0)) * 0.6 + UP).normalized()
        ln = rng.uniform(0.12, 0.26)
        hexa = [(math.cos(i * math.tau / 6) * 0.045, math.sin(i * math.tau / 6) * 0.045) for i in range(6)]
        xf = _frame(base, Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 1, 0)), axis)
        rings = [[xf @ Vector((x, y, 0)) for x, y in hexa], [xf @ Vector((x * 0.9, y * 0.9, ln)) for x, y in hexa]]
        top = _loft(bm, rings, CT, True, False)[-1]
        tip = bm.verts.new(xf @ Vector((0, 0, ln + 0.06)))
        for i in range(6):
            bm.faces.new((top[i], top[(i + 1) % 6], tip)).material_index = CT
    C._beam(bm, (0.95, -0.25, 0.0), (1.2, -0.1, 0.85), 0.04, 0.04, WD)   # 곡괭이 자루
    C._box(bm, (1.2, -0.1, 0.86), (0.5, 0.05, 0.06), Matrix.Rotation(0.35, 4, "Y") @ Matrix.Rotation(0.5, 4, "Z"), IR)
    bask = R._lathe(bm, [(0.0, 0.2), (0.28, 0.26), (0.3, 0.27)], 10, 1, 1, HD)
    for ring in bask:
        for v in ring:
            v.co += Vector((-1.0, 0.25, 0))
    return C._finish("ore_pile", bm, ["rubble_stone", "crystal_teal", "ruin_wood", "lamp_iron", "hide"], 0.6)


def make_laundry(seed: int):
    """빨래 줄(4m): 기둥 둘 + 처진 줄 + 걸린 천 다섯(흔들림은 없음)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    WD, RP, CL, HD, PA = range(5)
    for x in (-2.0, 2.0):
        C._post(bm, rng, x, 0, 0.0, 2.0, 0.06, WD)
        C._beam(bm, (x - 0.15, 0, 1.92), (x + 0.15, 0, 1.92), 0.05, 0.05, WD)
    pts = [Vector((-2.0 + 4.0 * t, 0, 1.88 - 0.22 * math.sin(math.pi * t))) for t in [k / 8 for k in range(9)]]
    for a, b in zip(pts, pts[1:]):
        R._rod(bm, a, b, 0.015, RP)
    for k, x in enumerate((-1.45, -0.8, -0.1, 0.65, 1.35)):
        t = (x + 2.0) / 4.0
        z = 1.88 - 0.22 * math.sin(math.pi * t)
        w = rng.uniform(0.4, 0.62)
        h = rng.uniform(0.55, 0.9)
        C._box(bm, (x, 0, z - h / 2), (w, 0.015, h), Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Y"), (CL, HD, PA)[k % 3])
    return C._finish("laundry_line", bm, ["ruin_wood", "tent_rope", "tent_cloth", "hide", "parchment"], 0.7)


def make_garden(seed: int):
    """텃밭 이랑 셋(3.4 × 2.4m): 북돋운 흙 둔덕 + 잿빛 잎 뿌리채소(빛 없이 자라는 것) + 둘레 낮은 돌 + 물통."""
    rng = random.Random(seed)
    bm = bmesh.new()
    DI, GD, GY, BL, PL, WA = range(6)
    for row in range(3):
        y = -0.8 + row * 0.8
        pts = [Vector((-1.5 + 3.0 * t, y + rng.uniform(-0.03, 0.03), 0.0)) for t in (0, 0.25, 0.5, 0.75, 1.0)]
        before = set(bm.verts)
        R._tube_line(bm, pts, [0.2, 0.26, 0.27, 0.26, 0.2], 7, DI)
        for v in _new_verts(bm, before):
            v.co.z = max(v.co.z, -0.05) * 0.8
        for k in range(7):
            x = -1.3 + k * 0.43 + rng.uniform(-0.05, 0.05)
            for j in range(6):   # 넓은 잎 여섯(로제트, 끝이 처짐)
                a = math.tau * j / 6 + rng.uniform(-0.2, 0.2)
                ln = rng.uniform(0.16, 0.24)
                tip = Vector((x + math.cos(a) * ln, y + math.sin(a) * ln, 0.2 + rng.uniform(0.0, 0.05)))
                base = Vector((x, y, 0.24))
                side = Vector((-math.sin(a), math.cos(a), 0)) * 0.085
                f = bm.faces.new((bm.verts.new(base - side), bm.verts.new(base + side), bm.verts.new(tip)))
                f.material_index = GD if (k + j) % 3 else GY
                f.normal_update()
                if f.normal.z < 0:
                    f.normal_flip()
                f.tag = True
                g = bm.faces.new((bm.verts.new(base + side - Vector((0, 0, 0.004))), bm.verts.new(base - side - Vector((0, 0, 0.004))),
                                  bm.verts.new(tip - Vector((0, 0, 0.004)))))
                g.material_index = f.material_index
                g.normal_update()
                if g.normal.z > 0:
                    g.normal_flip()
                g.tag = True
    for k in range(16):   # 둘레 낮은 돌
        t = k / 16
        if t < 0.25:
            p = Vector((-1.75 + 3.5 * t / 0.25, -1.3, 0))
        elif t < 0.5:
            p = Vector((1.75, -1.3 + 2.6 * (t - 0.25) / 0.25, 0))
        elif t < 0.75:
            p = Vector((1.75 - 3.5 * (t - 0.5) / 0.25, 1.3, 0))
        else:
            p = Vector((-1.75, 1.3 - 2.6 * (t - 0.75) / 0.25, 0))
        C._blk(bm, rng, (p.x, p.y, 0.07), (0.3, 0.22, 0.14), Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), BL)
    tub = R._lathe(bm, [(0.0, 0.26), (0.45, 0.3), (0.47, 0.3)], 12, 1, 1, PL)
    for ring in tub:
        for v in ring:
            v.co += Vector((2.15, 0.9, 0))
    for ring in R._lathe(bm, [(0.4, 0.28), (0.41, 0.28)], 12, 1, 1, WA):
        for v in ring:
            v.co += Vector((2.15, 0.9, 0))
    return C._finish("garden_rows", bm, ["soil_tilled", "leaf_ash", "grass_dead", "ruin_block", "plank", "water"], 0.6)


# ------------------------------------------------------------------

def makers(ruins_kit, camp_kit, runetech_kit) -> dict:
    global R, C, T
    R, C, T = ruins_kit, camp_kit, runetech_kit
    for name, (col, metal, rough) in MATS.items():
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (*col, 1.0), metal, rough)
    return {
        "camp_ring": lambda: make_ring(201),
        "camp_hearth": lambda: make_hearth(202),
        "rune_menhir": lambda: make_menhir(203),
        "fort_wall": lambda: make_fort_wall(204, 0),
        "fort_wall_b": lambda: make_fort_wall(205, 1),
        "fort_wall_low": lambda: make_fort_wall_low(206),
        "fort_tower": lambda: make_tower(207),
        "camp_lodge": lambda: make_lodge(208),
        "archive_hut": lambda: make_archive(209),
        "smithy": lambda: make_smithy(210),
        "merchant_tent": lambda: make_merchant_tent(211),
        "pilgrim_shrine": lambda: make_pilgrim_shrine(212),
        "ore_pile": lambda: make_ore_pile(213),
        "laundry_line": lambda: make_laundry(214),
        "garden_rows": lambda: make_garden(215),
    }
