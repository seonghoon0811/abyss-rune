"""잿불 야영지 2판(g1.3.77~) — 고대 룬 기관의 고리 위에 세운 요새. ruins_kit.py가 camp_kit·runetech_kit 뒤에 불러
같은 이름(camp_hearth·rune_menhir·fort_wall·…)을 덮어쓴다. 재질은 이름만(EnvKit.MATS가 게임 재질로 바꿈).

성훈 님 12-17 13:02 「야영지부터 그래픽 극한으로 깎아줘. 야영지 오브젝트·맵 구성 자체도 컨셉에 맞게 바꿔줘」.
개편안: knowledge/claude/야영지-개편안-v1.md — "땅에 반쯤 묻힌 고대 룬 기관의 고리 위에 세운 요새. 고리 한가운데 금 간
룬 핵이 아직 식지 않아 사람들은 그 위에 불을 피워 '꺼지지 않는 불(룬 횃불)'로 삼았다. 담과 집은 중세 폐허(돌·목재)와
고대 잔해(이음매 없는 검은 석재·흰빛 합금 판)를 뜯어 지었다." 아트 규칙 0-5(천막촌 아님·해 없음), 0-6(빛원), 0-7(고대 =
검은 석재 + 흰빛 합금 + 회로 홈, SF·고전 기둥 금지). 바닥에 빛나는 선을 이어 그리면 착륙장(SF)처럼 읽힌다 →
고리 홈은 대부분 꺼진 채 끊기고, 빛나는 곳은 새긴 룬 글자와 불 가까운 짧은 마디만(잿불빛 rune_faint).

- camp_ring · camp_hearth · rune_menhir는 g1.3.84부터 ring_kit.py(돌덩이·판 홈·스캔 바위 선돌)가 짓는다.
- fort_wall / fort_wall_b: 요새 담 4m(g1.3.89 돌 성벽) — 굽 + 쌓은 돌 + 위 걷는 판 + 성가퀴 + 안쪽 버팀 돌기둥,
  고대 석재 덩어리 박음·매단 등 / 무너진 틈을 말뚝·합금 판으로 기움·사다리.
- fort_wall_low: 카메라 쪽 낮은 돌담 — 깨진 성가퀴 + 고대 덩어리 + 무너진 곳 말뚝 + 쓰러진 합금 판.
- fort_tower: 모서리 망루(g1.3.89 돌 탑) — 고대 석재 받침 위 쌓은 돌 탑, 화살 구멍(불 켜진 창 하나), 성가퀴, 가죽 지붕, 매단 등.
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


def _merlons(bm, rng, x0: float, x1: float, y: float, z0: float, h: float, thick: float, mat: int,
             w: float = 0.62, gap: float = 0.4, broken: float = 0.0) -> None:
    """성가퀴(흉벽 위 들쭉날쭉한 돌 턱) — x0 → x1을 따라 w 너비 돌덩이, gap 간격. broken = 깨져 낮아진 비율."""
    x = x0 + gap * 0.5
    while x + w * 0.6 < x1:
        ww = min(w, x1 - x - 0.02)
        hh = h * (rng.uniform(0.35, 0.6) if rng.random() < broken else rng.uniform(0.92, 1.04))
        C._blk(bm, rng, (x + ww / 2, y + rng.uniform(-0.02, 0.02), z0 + hh / 2), (ww, thick, hh),
               Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Z"), mat)
        x += ww + gap


def _ladder(bm, rng, x: float, y0: float, y1: float, z1: float, mat: int) -> None:
    """기댄 사다리(바닥 y0 → 위 y1·z1)."""
    for side in (-0.26, 0.26):
        C._beam(bm, (x + side, y0, 0.0), (x + side, y1, z1), 0.07, 0.07, mat)
    n = int(z1 / 0.34)
    for k in range(1, n):
        t = k / n
        C._box(bm, (x, y0 + (y1 - y0) * t, z1 * t), (0.58, 0.05, 0.05), I, mat)


def make_fort_wall(seed: int, variant: int = 0):
    """요새 담 4m(g1.3.89): 시안 b01(폐허 쉼터의 높은 돌담 · 절벽 끝 요새) — 말뚝 울타리로 읽히던 2판(돌 기초 1.35m + 말뚝 2.4m,
    걷는 판이 기초를 가림)을 **돌 성벽이 주가 되게** 다시: 아래 굽(넓은 줄) + 쌓은 돌 2.5m + 위 넓적 돌 걷는 길 + 바깥 테 성가퀴.
    안쪽(-y, 걷는 쪽)에 버팀 돌기둥. 0 = 고대 석재 덩어리를 박아 쌓음(꺼진 회로·새긴 글자) + 매단 등,
    1 = 무너진 틈을 말뚝·고대 합금 판으로 기움 + 기댄 사다리. 게임이 높이를 3.9m로 늘인다(약 1.2배)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    BL, WD, ST, AL, GL, FA, PL, IR, GW, HD, AW = range(11)
    # ruin_block · ruin_wood · rt_stone · rt_alloy · rune_glyph · rune_faint · plank · lamp_iron · window_glow · hide · alloy_worn
    hs = 2.5
    th = 1.1
    if variant == 0:
        body_gaps = [(0.0, 1.55)]          # 왼쪽 1.55m = 고대 덩어리
        breach = None
    else:
        body_gaps = [(2.55, 3.55)]         # x 0.55 ~ 1.55 무너진 틈
        breach = (0.55, 1.55)
    C._course_wall(bm, rng, Vector((-2.0, 0)), Vector((2.0, 0)), th + 0.22, -0.05, 0.42, BL, course=0.47)   # 굽
    C._course_wall(bm, rng, Vector((-2.0, 0)), Vector((2.0, 0)), th, 0.42, hs, BL, course=0.36, gaps=body_gaps)
    if variant == 0:
        _ancient_block(bm, rng, -2.0, -0.45, hs + 0.12, th + 0.06, ST, AL, GL, FA, plate=True)
    else:
        x0, x1 = breach
        C._course_wall(bm, rng, Vector((x0, 0)), Vector((x1, 0)), th, 0.42, 1.05, BL, course=0.32, jag=0.3)
        for k in range(5):   # 틈을 메운 말뚝(끝을 깎음)
            b2 = bmesh.new()
            R._stake(b2, rng, 0.0, 0.0, rng.uniform(1.75, 2.15), rng.uniform(0.11, 0.13), WD)
            bmesh.ops.translate(b2, vec=Vector((x0 + (k + 0.5) * (x1 - x0) / 5, rng.uniform(0.1, 0.25), 0.85)), verts=b2.verts[:])
            _merge(bm, b2)
        plate = Matrix.Translation(((x0 + x1) / 2, -0.62, 1.75)) @ Matrix.Rotation(0.05, 4, "Y")
        _poly_slab(bm, [(-0.62, -0.55), (0.6, -0.5), (0.66, 0.6), (-0.6, 0.62)], -0.02, 0.02, AW, 0.008,
                   plate @ Matrix.Rotation(math.pi / 2, 4, "X"))
        for px in (-0.45, 0.45):
            C._box(bm, ((x0 + x1) / 2 + px, -0.66, 1.75), (0.05, 0.05, 0.05), I, IR)
    # 걷는 길(g1.3.89 다듬기): 위에서 내려다보는 카메라에 판자 길이 담 윗면을 다 덮어 '나무 울타리 윗판'으로 읽혔다
    # → 쌓은 돌 위에 깐 넓적 돌(길이 제각각, 몇 장은 깨져 빠짐). 무너진 틈 위만 판자로 건너 놓음(나무로 기운 자리).
    x = -2.0
    while x < 1.98:
        ln = min(rng.uniform(0.42, 0.7), 2.0 - x)
        cx = x + ln / 2
        x += ln
        if breach and breach[0] - 0.08 < cx < breach[1] + 0.08:
            continue
        if variant == 0 and cx < -0.45:
            continue   # 고대 덩어리 윗면이 곧 길
        if rng.random() < 0.07:
            continue
        C._blk(bm, rng, (cx, -0.16 + rng.uniform(-0.02, 0.02), hs + 0.04 + rng.uniform(-0.012, 0.012)),
               (ln - 0.03, 0.7, 0.09), Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Z"), BL)
    if breach:
        for k in range(5):
            xb = breach[0] - 0.12 + (k + 0.5) * (breach[1] - breach[0] + 0.24) / 5
            C._box(bm, (xb, -0.18, hs + 0.05 + rng.uniform(-0.01, 0.01)), ((breach[1] - breach[0] + 0.24) / 5 - 0.02, 0.74, 0.05),
                   Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Z"), PL)
        C._beam(bm, (breach[0] - 0.2, -0.58, hs - 0.02), (breach[1] + 0.2, -0.58, hs - 0.02), 0.08, 0.1, WD)
    # 바깥 테 성가퀴(돌 턱): 틈 위는 말뚝이 대신함
    segs = [(-2.0, 2.0)] if not breach else [(-2.0, breach[0] - 0.05), (breach[1] + 0.05, 2.0)]
    for sx0, sx1 in segs:
        _merlons(bm, rng, sx0, sx1, th / 2 - 0.16, hs, 0.72, 0.32, BL, broken=0.18)
    # 안쪽 버팀 돌기둥(위가 비스듬히 깎임)
    bx = 1.3 if variant == 0 else -1.25
    C._course_wall(bm, rng, Vector((bx, -th / 2 + 0.05)), Vector((bx, -th / 2 - 0.42)), 0.62, -0.05, hs - 0.55, BL, course=0.42)
    C._box(bm, (bx, -th / 2 - 0.2, hs - 0.4), (0.66, 0.6, 0.16), Matrix.Rotation(0.5, 4, "X"), BL)
    if variant == 0:   # 안쪽 면에 매단 등(쇠 받침)
        lx = 0.35
        C._beam(bm, (lx, -th / 2, 2.05), (lx, -th / 2 - 0.38, 2.05), 0.05, 0.05, IR)
        C._box(bm, (lx, -th / 2 - 0.38, 1.98), (0.02, 0.02, 0.14), I, IR)
        C._lantern(bm, Vector((lx, -th / 2 - 0.38, 1.76)), IR, GW, 0.9)
        # (성가퀴에 넌 가죽 판은 뺌: 카메라가 담 바깥에서 보면 그늘진 뒷면이 검은 판으로 섰다)
    else:
        _ladder(bm, rng, -0.35, -th / 2 - 0.95, -th / 2 - 0.05, hs + 0.1, WD)
    name = "fort_wall" if variant == 0 else "fort_wall_b"
    return C._finish(name, bm, ["ruin_block", "ruin_wood", "rt_stone", "rt_alloy", "rune_glyph", "rune_faint", "plank",
                                "lamp_iron", "window_glow", "hide", "alloy_worn"], 0.6)


def make_fort_wall_low(seed: int):
    """카메라 쪽(남쪽) 낮은 담(g1.3.89): 높으면 야영지 안을 가린다 → 허리 높이 돌담 + 깨진 성가퀴 + 고대 덩어리 하나 +
    무너진 곳을 메운 짧은 말뚝 몇 + 안쪽에 쓰러진 합금 판. 2판(낮은 돌 줄 + 말뚝 토막)은 부서진 울타리처럼 읽혔다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    BL, WD, ST, AL, GL, FA, AW = range(7)
    hb = 1.0
    th = 1.0
    C._course_wall(bm, rng, Vector((-2.0, 0)), Vector((2.0, 0)), th + 0.18, -0.05, 0.38, BL, course=0.43)
    C._course_wall(bm, rng, Vector((-2.0, 0)), Vector((2.0, 0)), th, 0.38, hb, BL, course=0.31, gaps=[(0.0, 1.3), (2.75, 3.4)], jag=0.12)
    _ancient_block(bm, rng, -2.0, -0.72, hb + 0.18, th + 0.05, ST, AL, GL, FA, plate=False)
    C._course_wall(bm, rng, Vector((0.75, 0)), Vector((1.4, 0)), th, 0.38, 0.62, BL, course=0.24, jag=0.15)   # 무너진 곳
    for k in range(3):
        b2 = bmesh.new()
        R._stake(b2, rng, 0.0, 0.0, rng.uniform(0.6, 0.95), rng.uniform(0.1, 0.12), WD)
        bmesh.ops.translate(b2, vec=Vector((0.85 + k * 0.22, rng.uniform(0.05, 0.2), 0.5)), verts=b2.verts[:])
        _merge(bm, b2)
    _merlons(bm, rng, -0.68, 0.7, th / 2 - 0.15, hb, 0.42, 0.3, BL, w=0.55, gap=0.38, broken=0.35)
    _merlons(bm, rng, 1.45, 2.0, th / 2 - 0.15, hb, 0.42, 0.3, BL, w=0.5, gap=0.3, broken=0.3)
    # 쓰러진 합금 판(담 안쪽에 기대 누움)
    xf = Matrix.Translation((0.2, -0.78, 0.3)) @ Matrix.Rotation(-1.15, 4, "X") @ Matrix.Rotation(0.2, 4, "Z")
    _poly_slab(bm, [(-0.5, -0.35), (0.5, -0.35), (0.56, 0.35), (-0.46, 0.35)], -0.025, 0.025, AW, 0.01, xf)
    for _ in range(3):   # 무너진 돌 몇 개(담 밑)
        C._blk(bm, rng, (rng.uniform(0.5, 1.6), rng.uniform(-0.85, -0.6), 0.12), (rng.uniform(0.3, 0.5), 0.3, 0.24),
               Matrix.Rotation(rng.uniform(-0.6, 0.6), 4, "Z"), BL)
    return C._finish("fort_wall_low", bm, ["ruin_block", "ruin_wood", "rt_stone", "rt_alloy", "rune_glyph", "rune_faint", "alloy_worn"], 0.6)


# ------------------------------------------------------------------ 모서리 망루

def make_tower(seed: int):
    """모서리 망루(g1.3.89): 시안 b01 s202(절벽 끝 요새의 돌 탑) — 2판(고대 받침 위 통나무 틀)은 짓다 만 비계처럼 읽혔다 →
    고대 석재 받침 위에 쌓은 돌 탑(4.4m) + 화살 구멍(하나는 불 켜진 창) + 성가퀴 + 네 기둥 가죽 지붕 + 처마에 매단 등."""
    rng = random.Random(seed)
    bm = bmesh.new()
    ST, AL, WD, PL, HD, IR, GW, GL, FA, CL, BL = range(11)
    s = 1.45
    ch = 0.16
    oct_ = [(-s + ch, -s), (s - ch, -s), (s, -s + ch), (s, s - ch), (s - ch, s), (-s + ch, s), (-s, s - ch), (-s, -s + ch)]
    rings = [[Vector((x, y, -0.15)) for x, y in oct_], [Vector((x, y, 0.75)) for x, y in oct_],
             [Vector((x * 0.97, y * 0.97, 0.95 - 0.1 * (x + s) / (2 * s))) for x, y in oct_]]
    _loft(bm, rings, ST)
    _loft(bm, [[Vector((x * 1.03, y * 1.03, 0.4)) for x, y in oct_], [Vector((x * 1.03, y * 1.03, 0.52)) for x, y in oct_]], AL)
    for fx, fy, nx, ny in ((0, -s, 0, -1), (-s, 0, -1, 0)):
        at = _frame(Vector((fx, fy, 0.5)) + Vector((nx, ny, 0)) * 0.003, Vector((-ny, nx, 0)) if nx else Vector((1, 0, 0)),
                    Vector((nx, ny, 0)))
        _glyph(bm, at, 0.36, rng, FA if fy else GL, 0.07, 0.006)
    # 쌓은 돌 몸(벽 두께 0.55, 네 면)
    h = 4.4
    w = 1.3
    t = 0.55
    for p0, p1 in (((-w, -w + t / 2), (w, -w + t / 2)), ((-w, w - t / 2), (w, w - t / 2)),
                   ((-w + t / 2, -w + t), (-w + t / 2, w - t)), ((w - t / 2, -w + t), (w - t / 2, w - t))):
        C._course_wall(bm, rng, Vector(p0), Vector(p1), t, 0.85, h, BL, course=0.36)
    # 모서리 돌(큰 돌을 번갈아 쌓아 모서리를 세움)
    z = 0.85
    k = 0
    while z < h - 0.1:
        hh = min(0.42, h - z)
        for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            long_x = (k % 2 == 0)
            sz = (0.62, 0.42, hh) if long_x else (0.42, 0.62, hh)
            C._blk(bm, rng, (cx * (w - sz[0] / 2 + 0.03), cy * (w - sz[1] / 2 + 0.03), z + hh / 2), (sz[0], sz[1], hh), I, BL)
        z += hh
        k += 1
    # 화살 구멍: 앞(-y)·왼쪽(-x) 면 — 앞 위쪽 하나는 불 켜진 창
    for (px, py, nx, ny, zz, lit) in ((0.0, -w - 0.02, 0, -1, 3.3, True), (0.0, -w - 0.02, 0, -1, 1.9, False),
                                      (-w - 0.02, 0.0, -1, 0, 2.8, False)):
        rot = Matrix.Rotation(math.atan2(nx, -ny), 4, "Z")
        C._box(bm, (px, py, zz), (0.14, 0.04, 0.62), rot, GW if lit else IR)
        C._box(bm, (px, py + ny * 0.01, zz + 0.36), (0.36, 0.06, 0.1), rot, BL)   # 위 상인방 돌
    # 망대 바닥(판자) + 성가퀴(네 면)
    for kk in range(10):
        x = -w + (kk + 0.5) * (2 * w / 10)
        C._box(bm, (x, 0, h + 0.03), (2 * w / 10 - 0.015, 2 * w - 0.1, 0.06), Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Z"), PL)
    mt = 0.3
    _merlons(bm, rng, -w, w, -w + mt / 2, h, 0.7, mt, BL, w=0.5, gap=0.36)
    _merlons(bm, rng, -w, w, w - mt / 2, h, 0.7, mt, BL, w=0.5, gap=0.36)
    for side in (-1, 1):   # 옆 두 면: 돌을 90° 돌려 쌓음
        b2 = bmesh.new()
        _merlons_side = random.Random(seed + side)
        x = -w + 0.4
        while x < w - 0.4:
            hh = 0.7 * _merlons_side.uniform(0.92, 1.04)
            C._blk(b2, _merlons_side, (side * (w - mt / 2), x + 0.25, h + hh / 2), (mt, 0.5, hh), I, BL)
            x += 0.86
        _merge(bm, b2)
    # 지붕: 네 기둥 + 네모뿔 가죽 덮개
    pz0 = h
    zr0, zr1 = h + 1.55, h + 2.7
    cs = 1.0
    corners = [(-cs, -cs), (cs, -cs), (cs, cs), (-cs, cs)]
    for x, y in corners:
        C._post(bm, rng, x, y, pz0, zr0, 0.11, WD)
    for i in range(4):
        (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
        C._beam(bm, (x0 * 1.1, y0 * 1.1, zr0), (x1 * 1.1, y1 * 1.1, zr0), 0.14, 0.14, WD)
        e0 = Vector((x0 * 1.6, y0 * 1.6, zr0 - 0.25))
        e1 = Vector((x1 * 1.6, y1 * 1.6, zr0 - 0.25))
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
        C._beam(bm, e0, apex, 0.08, 0.08, WD)
    # 매단 등(앞 오른쪽 모서리 밖, 게임이 밑에 빛 웅덩이를 둔다: (1.65, -1.65))
    C._beam(bm, (1.2, -1.2, h - 0.5), (1.65, -1.65, h - 0.5), 0.06, 0.06, IR)
    C._box(bm, (1.65, -1.65, h - 0.7), (0.02, 0.02, 0.35), I, IR)
    C._lantern(bm, Vector((1.65, -1.65, h - 1.02)), IR, GW, 1.1)
    return C._finish("fort_tower", bm, ["rt_stone", "rt_alloy", "ruin_wood", "plank", "hide", "lamp_iron", "window_glow",
                                        "rune_glyph", "rune_faint", "tent_inner", "ruin_block"], 0.6)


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
    """숙소 2판: 발자국·문·집 안은 1판(camp_kit.make_lodge)과 같다(build_maps hollow·ENTERABLE). 창은 g1.3.90에 둘 더(앞 서쪽·동쪽 박공).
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
    # g1.3.90 창 하나 더(문 서쪽, x -2.6 ~ -1.65 — 시안 b02 「불 켜진 창이 늘어선 광장」): 처마 밑 말린 풀 다발이 창빛 앞에 그림자로 선다
    C._planks(bm, rng, Vector((x0, y0 - 0.02)), Vector((-2.6, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2, missing=0.05)
    C._planks(bm, rng, Vector((-1.65, y0 - 0.02)), Vector((-1.12, y0 - 0.02)), H0 - 0.05, H1 - 0.12, 2)
    C._planks(bm, rng, Vector((-2.6, y0 - 0.02)), Vector((-1.65, y0 - 0.02)), H0 - 0.05, H0 + 0.25, 2)
    C._planks(bm, rng, Vector((-2.6, y0 - 0.02)), Vector((-1.65, y0 - 0.02)), H1 - 0.42, H1 - 0.12, 2)
    C._box(bm, (-2.125, y0 + 0.25, (H0 + 0.25 + H1 - 0.42) / 2), (0.93, 0.04, H1 - 0.42 - H0 - 0.25), I, 5)
    C._beam(bm, (-2.6, y0 - 0.07, (H0 + H1) / 2 + 0.05), (-1.65, y0 - 0.07, (H0 + H1) / 2 + 0.05), 0.05, 0.05, 1)
    C._beam(bm, (-2.125, y0 - 0.07, H0 + 0.25), (-2.125, y0 - 0.07, H1 - 0.42), 0.05, 0.05, 1)
    C._box(bm, (-2.125, y0 - 0.12, H0 + 0.22), (1.1, 0.16, 0.06), I, 1)   # 창턱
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
        if xs > 0:
            # g1.3.90 동쪽 박공 벽 창(y -1.35 ~ -0.5): 카메라(남동쪽 위)에서 보이는 면 — 굴뚝 앞
            wy0, wy1 = -1.35, -0.5
            C._planks(bm, rng, Vector((xs, ys)), Vector((xs, wy0)), H0 - 0.05, H1 - 0.12, 2, missing=0.06)
            C._planks(bm, rng, Vector((xs, wy1)), Vector((xs, ye)), H0 - 0.05, H1 - 0.12, 2, missing=0.06)
            C._planks(bm, rng, Vector((xs, wy0)), Vector((xs, wy1)), H0 - 0.05, H0 + 0.25, 2)
            C._planks(bm, rng, Vector((xs, wy0)), Vector((xs, wy1)), H1 - 0.42, H1 - 0.12, 2)
            C._box(bm, (x1 - 0.25, (wy0 + wy1) / 2, (H0 + 0.25 + H1 - 0.42) / 2), (0.04, wy1 - wy0 - 0.02, H1 - 0.42 - H0 - 0.25), I, 5)
            C._beam(bm, (x1 + 0.07, wy0, (H0 + H1) / 2 + 0.05), (x1 + 0.07, wy1, (H0 + H1) / 2 + 0.05), 0.05, 0.05, 1)
            C._beam(bm, (x1 + 0.07, (wy0 + wy1) / 2, H0 + 0.25), (x1 + 0.07, (wy0 + wy1) / 2, H1 - 0.42), 0.05, 0.05, 1)
            C._box(bm, (x1 + 0.12, (wy0 + wy1) / 2, H0 + 0.22), (0.16, wy1 - wy0 + 0.15, 0.06), I, 1)
        else:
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
