"""R1 잿빛 들판 — 무너진 바깥 성읍·버려진 농가 가장자리 모델(g1.3.129 → g1.3.131 시대 양식으로 다시 지음) — ruins_kit.py가 불러 makers()에 더한다.

g1.3.129는 성훈 님 12-21 11:16 「너무 똑같은 오브젝트만… 종류가 더 다양해야 해」로 들판 가장자리를 성읍·농가로 바꿨는데,
집을 옛 시안 a07을 따라 '아래층 돌 + 위층 나무 뼈대(목골조)'로 지었다 — 12-21 16:03 「중세시대 느낌이 아니라고 몇 번을 말하냐」와
시대 양식(knowledge 컨셉 시안 5천 장 build_catalog.py NOW·NEG: 목골조 집 금지)에 어긋났다. g1.3.131에서 집·거리 등·우물·아치를
'잿빛 황혼 시대'(대일몰 800년 뒤) 사람 건축으로 다시 짓는다:
  주워 온 고대 검은 석판(ring_stone)·휜 흰빛 합금판(alloy_plate)을 지붕·벽에 다시 쓰고, 재로 구운 벽돌(ash_brick)·뼈처럼 흰 석회
  회벽(lime_plaster)·검은 목재(ruin_wood)·잿빛 천(ash_cloth). 둥글고 고리 모양인 평면, 룬 등탑, 일식 고리·잃은 해 원반 문양.
  R1 목록(build_catalog 「R1 잿빛 들판」): 버려진 농가(재 벽돌 + 합금판 지붕) · 외성 폐허 골목(합금 돔이 꺼진 둥근 집) ·
  성문 터(무너진 성문 고리 + 양옆 부러진 등탑) · 길가 등불. 들판 성읍은 버려져 등은 모두 꺼져 있다.

- town_house_a: 둥근 돔 집 — 고대 석판 밑단 + 재 벽돌 둥근 벽(회벽이 군데군데 남음), 합금판 두 줄로 덮은 낮은 돔(뒤 오른쪽이 꺼져
  나무 서까래가 드러나고 판 둘은 벽에 걸치거나 땅에 떨어짐), 꼭대기 석판 받침 + 합금 꼭지, 문 위 일식 고리 원반, 둥근 창 둘,
  문 앞 잿빛 천 차양, 문 옆 꺼진 룬 등, 벽에 기대 둔 주운 판 더미.
- town_house_b: 판 지붕 긴 농가 — 석판 밑단 + 재 벽돌 긴 벽, 반원 박공(동쪽 = 일식 고리 둥근 창, 서쪽 = 무너짐), 검은 나무 아치
  갈비 위에 휜 합금판을 세 줄로 덮은 둥근 지붕(서쪽 3분의 1이 꺼짐 — 갈비가 부러지고 판 하나가 안으로 떨어짐, 가죽 덧댐),
  동쪽에 합금판 한 장 지붕을 얹은 장작 헛간.
- town_corner: 무너진 둥근 집 밑동 — 석판 고리(둘은 밀려남)와 키가 들쭉날쭉한 벽돌 벽, 문틀 한 칸만 높이 남음, 안에 꺼져 내린
  돔 판 셋·탄 서까래·돌 화덕 고리와 재.
- town_arch: 성문 터 고리 — 땅에 반쯤 잠긴 고리(주운 검은 석판 쐐기 18개, 하나는 빠져 앞에 떨어짐) + 앞뒤 합금 띠 + 이맛돌
  잃은 해 원반 + 달아 맨 천 두 가닥, 양옆 벽돌·석판 날개 담, 양옆 부러진 등탑 밑동.
- town_lamp: 룬 등탑(꺼짐) — 두 단 팔각 석판 받침 + 고대 기둥 조각(모서리 합금 띠·꺼진 회로 홈)을 나무 테·밧줄로 묶어 세움,
  꼭대기 합금 갈비 넷이 받친 고리 안에 여섯 모 룬 등(o01), 위에 합금 갓 + 꼭지. 순례자 천 두 가닥.
- town_lamp_b: 쓰러진 룬 등탑 — 받침 + 부러진 밑동, 누운 윗동·떨어진 갓·굴러간 등과 유리 조각.
- town_well: 석판 우물 — 팔각으로 세운 고대 석판(하나는 바깥으로 넘어짐), 반쯤 밀린 합금판 뚜껑, 검은 나무 세 다리 + 밧줄 +
  합금 도르래, 깊은 검은 물, 넘어진 두레박.
- town_fence: 부서진 나무 울타리 · town_fence_b: 말뚝 사이를 주운 합금판·가로대로 막은 울타리(같은 울타리 되풀이를 줄임).
- field_dead · hay_rot · ash_brazier: 129 그대로.
좌표: Blender Z 위, 바닥 가운데 원점(밑면 z = 0). 앞 = -y(게임에서 걷는 곳 쪽). 가장자리에 아무 방향으로 돌려 놓으므로 네 면 모두 짓는다.
합금판은 판마다 자기 UV(가로·세로 1 = 1m, 세로 = 위→아래)를 적어 질감의 산화 얼룩·흘러내린 줄이 판을 따른다(_PUV).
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
TAU = math.tau

# 재질 번호 — 0~5는 castle_kit 번호와 같게 둔다(K._wall · K._arch_ring이 BL·DK를 쓴다)
BL, FL, DK, SL, WD, RB, DB, PL, IR, GL, SO, GD, DT, AS, GY, RP, WT, HS = range(18)
AB, LP, AP, BS, CD, AC, HD = range(18, 25)   # g1.3.131 시대 양식: 재 벽돌·석회 회벽·합금판·고대 검은 석판·꺼진 회로 홈·잿빛 천·가죽
MATS = ["ruin_block", "flag_stone", "rune_crack", "roof_slate", "ruin_wood", "rubble_stone", "daub", "plank",
        "lamp_iron", "lamp_crystal", "soil_tilled", "grass_dead", "ruin_dirt", "ash_pile", "herb_dry", "tent_rope", "water", "hay_straw",
        "ash_brick", "lime_plaster", "alloy_plate", "ring_stone", "rt_circuit_dead", "ash_cloth", "hide"]

_PUV: list = []   # (면, {꼭짓점: (u, v)}) — 합금판 자기 UV. _finish가 정육면체 UV 뒤에 덮어쓴다


def _finish(name: str, bm, uv: float = 0.7):
    """camp_kit._finish와 같되, 합금판 면은 판 자기 UV로."""
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if not f.tag])
    bm.faces.index_update()
    saved = {}
    for f, vmap in _PUV:
        if f.is_valid:
            saved[f.index] = [vmap[l.vert] for l in f.loops]
    _PUV.clear()
    o = R._link(name, bm)
    for m in MATS:
        o.data.materials.append(R.M[m])
    R._cube_uv(o, uv)
    me = o.data
    uvd = me.uv_layers.active.data
    for pi, uvs in saved.items():
        for li, u in zip(me.polygons[pi].loop_indices, uvs):
            uvd[li].uv = u
    return o


def _new(bm, before: set, mat: int) -> None:
    for f in bm.faces:
        if f not in before:
            f.material_index = mat


def _xf_new(bm, before: set, m: Matrix) -> None:
    """before 뒤에 생긴 꼭짓점만 m으로 옮김(제자리에서 지은 부품을 돌려 놓기)."""
    for v in bm.verts:
        if v not in before:
            v.co = m @ v.co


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


def _plain(bm, rng, c, size, rot: Matrix, mat: int) -> None:
    K._plain(bm, rng, Vector(c), size, rot, mat)


def _basis(x: Vector, z: Vector) -> Matrix:
    """x축 · z축(대략)으로 돌림 행렬(4×4)."""
    x = x.normalized()
    y = z.cross(x).normalized()
    z = x.cross(y).normalized()
    return Matrix((x, y, z)).transposed().to_4x4()


def _fallen_beam(bm, rng, c: Vector, ln: float, yaw: float, tilt: float, w: float = 0.2) -> None:
    rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt, 4, "Y")
    d = rot @ Vector((ln / 2, 0, 0))
    _beam(bm, c - d, c + d, w, w * rng.uniform(0.9, 1.15))


def _ang_in(a: float, lo: float, hi: float) -> bool:
    return (a - lo) % TAU < (hi - lo) % TAU


# ------------------------------------------------------------------ 둥근 벽 · 곧은 벽 · 회벽 · 석판

def _wedge(bm, a0: float, a1: float, r_in: float, r_out: float, z0: float, z1: float, mat: int,
           cx: float = 0.0, cy: float = 0.0) -> None:
    """둥근 벽 한 칸(닫힌 8꼭짓점)."""
    if z1 - z0 < 0.03:
        return
    pts = []
    for z in (z0, z1):
        for r, a in ((r_out, a0), (r_out, a1), (r_in, a1), (r_in, a0)):
            pts.append(bm.verts.new((cx + math.cos(a) * r, cy + math.sin(a) * r, z)))
    for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        f = bm.faces.new([pts[i] for i in q])
        f.material_index = mat


def _cut(segs: list, hz0: float, hz1: float) -> list:
    out = []
    for s0, s1 in segs:
        if hz1 <= s0 or hz0 >= s1:
            out.append((s0, s1))
            continue
        if s0 < hz0:
            out.append((s0, hz0))
        if hz1 < s1:
            out.append((hz1, s1))
    return out


def _drum(bm, r_out: float, th: float, n: int, bottom, top, mat: int, holes=(), cx: float = 0.0, cy: float = 0.0) -> None:
    """둥근 벽(칸 n개). bottom(a)·top(a) = 그 칸 아래·위 높이(무너진 곳은 낮게), holes = [(a0, a1, z0, z1)] 비울 곳(문·창)."""
    for k in range(n):
        a0, a1 = TAU * k / n, TAU * (k + 1) / n
        ac = (a0 + a1) / 2
        segs = [(bottom(ac), top(ac))]
        for h0, h1, hz0, hz1 in holes:
            if _ang_in(ac, h0, h1):
                segs = _cut(segs, hz0, hz1)
        for s0, s1 in segs:
            _wedge(bm, a0, a1, r_out - th, r_out, s0, s1, mat, cx, cy)


def _coat_drum(bm, rng, r: float, n: int, lo, hi, keep, holes=(), cx: float = 0.0, cy: float = 0.0) -> None:
    """둥근 벽 바깥 회벽 껍질(두께 2.5cm): 칸마다 아래·위 끝을 흔들어 손으로 바르다 떨어져 나간 듯. keep(a) = 남은 칸."""
    for k in range(n):
        a0, a1 = TAU * k / n, TAU * (k + 1) / n
        ac = (a0 + a1) / 2
        if not keep(ac):
            continue
        z0 = lo(ac) + rng.uniform(-0.12, 0.12)
        z1 = hi(ac) + rng.uniform(-0.18, 0.05)
        segs = [(z0, z1)]
        for h0, h1, hz0, hz1 in holes:
            if _ang_in(ac, h0, h1):
                segs = _cut(segs, hz0 - 0.03, hz1 + 0.03)
        for s0, s1 in segs:
            _wedge(bm, a0, a1, r - 0.005, r + 0.025, s0, s1, LP, cx, cy)


def _strip(bm, p0, p1, th: float, n: int, bottom, top, mat: int, holes=()) -> None:
    """곧은 벽(칸 n개, p0 → p1 가운데 선). bottom(t)·top(t) = 칸 아래·위(t = 0~길이 m), holes = [(t0, t1, z0, z1)]."""
    p0, p1 = Vector((p0[0], p0[1], 0)), Vector((p1[0], p1[1], 0))
    d = p1 - p0
    ln = d.length
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    for k in range(n):
        t0, t1 = ln * k / n, ln * (k + 1) / n
        tc = (t0 + t1) / 2
        segs = [(bottom(tc), top(tc))]
        for h0, h1, hz0, hz1 in holes:
            if h0 < tc < h1:
                segs = _cut(segs, hz0, hz1)
        c = p0 + d * (tc / ln)
        for s0, s1 in segs:
            if s1 - s0 > 0.03:
                C._box(bm, (c.x, c.y, (s0 + s1) / 2), (t1 - t0 + 0.002, th, s1 - s0), rot, mat)


def _coat_strip(bm, rng, p0, p1, side: float, n: int, lo, hi, keep, holes=()) -> None:
    """곧은 벽 한쪽 면(side = 벽 가운데에서 바깥 면까지 거리, 부호 = 쪽)의 회벽 껍질."""
    p0, p1 = Vector((p0[0], p0[1], 0)), Vector((p1[0], p1[1], 0))
    d = p1 - p0
    ln = d.length
    nrm = Vector((-d.y, d.x, 0)).normalized()
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    for k in range(n):
        t0, t1 = ln * k / n, ln * (k + 1) / n
        tc = (t0 + t1) / 2
        if not keep(tc):
            continue
        z0 = lo(tc) + rng.uniform(-0.1, 0.1)
        z1 = hi(tc) + rng.uniform(-0.16, 0.04)
        segs = [(z0, z1)]
        for h0, h1, hz0, hz1 in holes:
            if h0 - 0.03 < tc < h1 + 0.03:
                segs = _cut(segs, hz0 - 0.03, hz1 + 0.03)
        c = p0 + d * (tc / ln) + nrm * (side + math.copysign(0.012, side))
        for s0, s1 in segs:
            if s1 - s0 > 0.05:
                C._box(bm, (c.x, c.y, (s0 + s1) / 2), (t1 - t0 + 0.004, 0.025, s1 - s0), rot, LP)


def _groove(bm, rng, o: Vector, u: Vector, v: Vector, n: Vector, w: float, h: float, mat: int = CD, segs: int = 3) -> None:
    """고대 석판·합금에 남은 꺼진 회로 홈(꺾인 선 + 끝 마디) — 주워 온 조각이라는 표시. o = 면 가운데, u·v = 면 축, n = 바깥."""
    x = rng.uniform(-0.35, 0.1) * w
    y = rng.uniform(-0.3, 0.3) * h
    pts = [(x, y)]
    for _ in range(rng.randint(min(2, segs), segs)):
        if len(pts) % 2:
            x = max(-0.45 * w, min(0.45 * w, x + rng.choice([-1, 1]) * rng.uniform(0.18, 0.4) * w))
        else:
            y = max(-0.4 * h, min(0.4 * h, y + rng.choice([-1, 1]) * rng.uniform(0.2, 0.45) * h))
        pts.append((x, y))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        a = o + u * x0 + v * y0 + n * 0.004
        b = o + u * x1 + v * y1 + n * 0.004
        if (b - a).length < 0.05:
            continue
        C._box(bm, (a + b) / 2, ((b - a).length + 0.035, 0.035, 0.012), _basis(b - a, n), mat)
    ex, ey = pts[-1]
    C._box(bm, o + u * ex + v * ey + n * 0.005, (0.07, 0.07, 0.014), _basis(u, n), mat)


def _slab_ring(bm, rng, r_mid: float, depth: float, h: float, skip=(), ln=(1.0, 1.5), groove: float = 0.35,
               cx: float = 0.0, cy: float = 0.0, top_j: float = 0.04) -> None:
    """둥근 벽 밑단: 주워 온 고대 검은 석판(정밀한 모서리)을 둘레로 세움. skip = [(a0, a1)] 비울 각(문)."""
    circ = TAU * r_mid
    t = rng.uniform(0, 0.5)
    end = t + circ
    while t < end - 0.3:
        l = min(rng.uniform(*ln), end - t)
        a0, a1 = t / r_mid, (t + l) / r_mid
        t += l
        ac = (a0 + a1) / 2
        if any(_ang_in(ac, s0, s1) for s0, s1 in skip):
            continue
        chord = 2 * r_mid * math.sin((a1 - a0) / 2) - 0.03
        hh = h + rng.uniform(-top_j, top_j)
        c = Vector((cx + math.cos(ac) * r_mid, cy + math.sin(ac) * r_mid, hh / 2))
        rot = Matrix.Rotation(ac + math.pi / 2, 4, "Z")
        C._box(bm, c, (chord, depth, hh), rot, BS, 0.015)
        if rng.random() < groove:   # 바깥 면에 남은 꺼진 회로 홈
            n = Vector((math.cos(ac), math.sin(ac), 0))
            u = Vector((-math.sin(ac), math.cos(ac), 0))
            _groove(bm, rng, c + n * depth / 2, u, Vector((0, 0, 1)), n, chord * 0.9, hh * 0.8)


def _slab_line(bm, rng, p0, p1, depth: float, h: float, ln=(1.0, 1.5), groove: float = 0.35, side: float = 1.0,
               gaps=()) -> None:
    """곧은 벽 밑단 석판 줄(p0 → p1). side = 홈을 새길 쪽(+1 = 왼쪽 법선)."""
    p0, p1 = Vector((p0[0], p0[1], 0)), Vector((p1[0], p1[1], 0))
    d = p1 - p0
    L = d.length
    u = d / L
    nrm = Vector((-u.y, u.x, 0)) * side
    rot = Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    t = 0.0
    while t < L - 0.2:
        l = min(rng.uniform(*ln), L - t)
        a, b = t, t + l
        t += l
        if any(g0 < (a + b) / 2 < g1 for g0, g1 in gaps):
            continue
        hh = h + rng.uniform(-0.04, 0.04)
        c = p0 + u * ((a + b) / 2) + Vector((0, 0, hh / 2))
        C._box(bm, c, (l - 0.03, depth, hh), rot, BS, 0.015)
        if rng.random() < groove:
            _groove(bm, rng, c + nrm * depth / 2, u, Vector((0, 0, 1)), nrm, l * 0.9, hh * 0.8)


# ------------------------------------------------------------------ 휜 합금판 · 고리 · 원반

def _patch(bm, P, nu: int, nv: int, th: float, outward, mat: int = AP, uvw=None, ou: float = 0.0, ov: float = 0.0) -> None:
    """휜 판 하나(닫힌 두께 th): P(u, v) = 아랫면 점(u = 가로 0~1, v = 위→아래 0~1), outward(점) = 바깥(두께) 쪽.
    uvw = (가로 m, 세로 m)면 윗면·아랫면에 판 자기 UV(1 = 1m)를 적는다(_PUV)."""
    gb = [[Vector(P(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]

    def nrm(i: int, j: int) -> Vector:
        du = gb[j][min(i + 1, nu)] - gb[j][max(i - 1, 0)]
        dv = gb[min(j + 1, nv)][i] - gb[max(j - 1, 0)][i]
        n = du.cross(dv)
        if n.length < 1e-9:
            n = Vector((0, 0, 1))
        n.normalize()
        if n.dot(outward(gb[j][i])) < 0:
            n = -n
        return n
    vb = [[bm.verts.new(gb[j][i]) for i in range(nu + 1)] for j in range(nv + 1)]
    vt = [[bm.verts.new(gb[j][i] + nrm(i, j) * th) for i in range(nu + 1)] for j in range(nv + 1)]
    vmap = {}
    if uvw:
        for j in range(nv + 1):
            for i in range(nu + 1):
                uv = (ou + uvw[0] * i / nu, ov + uvw[1] * j / nv)
                vmap[vb[j][i]] = uv
                vmap[vt[j][i]] = uv
    for j in range(nv):
        for i in range(nu):
            for g, rev in ((vt, False), (vb, True)):
                q = [g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]]
                f = bm.faces.new(q[::-1] if rev else q)
                f.material_index = mat
                if uvw:
                    _PUV.append((f, vmap))
    edges = ([(vb[0][i], vb[0][i + 1], vt[0][i + 1], vt[0][i]) for i in range(nu)] +
             [(vb[nv][i + 1], vb[nv][i], vt[nv][i], vt[nv][i + 1]) for i in range(nu)] +
             [(vb[j + 1][0], vb[j][0], vt[j][0], vt[j + 1][0]) for j in range(nv)] +
             [(vb[j][nu], vb[j + 1][nu], vt[j + 1][nu], vt[j][nu]) for j in range(nv)])
    for q in edges:
        f = bm.faces.new(q)
        f.material_index = mat


def _ring(bm, c: Vector, x: Vector, y: Vector, r: float, w: float, d: float, n: int, mat: int = AP, skip=()) -> None:
    """원 고리(평면 x·y, 굵기 w, 두께 d — 판 n개를 이어 붙임). skip = 빠진 칸 번호."""
    nrm = x.cross(y).normalized()
    for k in range(n):
        if k in skip:
            continue
        a0, a1 = TAU * k / n, TAU * (k + 1) / n
        p0 = c + (x * math.cos(a0) + y * math.sin(a0)) * r
        p1 = c + (x * math.cos(a1) + y * math.sin(a1)) * r
        C._box(bm, (p0 + p1) / 2, ((p1 - p0).length + 0.01, w, d), _basis(p1 - p0, nrm), mat)


def _disc(bm, c: Vector, nrm: Vector, r: float, d: float, mat: int, sides: int = 14) -> None:
    """얇은 원반(가운데 c, 앞 = nrm)."""
    before = set(bm.verts)
    R._lathe(bm, [(-d / 2, r), (d / 2, r)], sides, 1, 1, mat)
    z = Vector((0, 0, 1))
    rot = z.rotation_difference(nrm.normalized()).to_matrix().to_4x4()
    _xf_new(bm, before, Matrix.Translation(c) @ rot)


def _eclipse(bm, c: Vector, nrm: Vector, r: float) -> None:
    """일식 고리 · 잃은 해 원반(시대 문양): 검은 석판 원반을 합금 고리가 두름, 원반 한쪽에 가는 빛 테(꺼진 해)."""
    nrm = nrm.normalized()
    x = Vector((0, 0, 1)).cross(nrm)
    if x.length < 1e-6:
        x = Vector((1, 0, 0))
    x.normalize()
    y = nrm.cross(x).normalized()
    _disc(bm, c + nrm * 0.025, nrm, r * 0.74, 0.05, BS)
    _ring(bm, c + nrm * 0.04, x, y, r * 0.87, r * 0.2, 0.06, 16, AP)
    _disc(bm, c + nrm * 0.055 + (x * 0.12 - y * 0.1) * r, nrm, r * 0.58, 0.012, CD)   # 원반 위 더 검은 해(살짝 비켜 일식처럼)


def _lean_plate(bm, rng, base: Vector, yaw: float, lean: float, w: float, h: float, bow: float = 0.08) -> None:
    """벽·말뚝에 기대 둔 휜 판(base = 밑 가운데)."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-d.y, d.x, 0))
    up = (Vector((0, 0, 1)) * math.cos(lean) + d * math.sin(lean)).normalized()
    ou, ov = rng.uniform(0, 4), rng.uniform(0, 4)

    def P(u, v):
        s = (u - 0.5) * w
        return base + side * s + up * ((1 - v) * h) - d * (bow * (1 - (2 * u - 1) ** 2))   # 가운데가 벽에서 조금 뜸(휜 판)
    _patch(bm, P, 3, 2, 0.03, lambda p: -d, AP, (w, h), ou, ov)


def _dome_z(r: float, re: float, ze: float, za: float, p: float = 1.7) -> float:
    return ze + (za - ze) * (1.0 - min(1.0, r / re) ** p)


def _loose_plate(bm, rng, c: Vector, yaw: float, rx: float, ry: float, w: float, h: float, curv: float = 0.12) -> None:
    """떨어져 누운·기운 휜 판(c = 가운데). rx·ry = x·y축 기울기."""
    rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(ry, 4, "Y")
    ex, ey, ez = (rot @ Vector((1, 0, 0))), (rot @ Vector((0, 1, 0))), (rot @ Vector((0, 0, 1)))

    def P(u, v):
        return c + ex * ((u - 0.5) * w) + ey * ((0.5 - v) * h) + ez * (curv * (1 - (2 * u - 1) ** 2))
    _patch(bm, P, 3, 2, 0.03, lambda p: ez, AP, (w, h), rng.uniform(0, 4), rng.uniform(0, 4))


def _bricks(bm, rng, cx: float, cy: float, rx: float, ry: float, n: int) -> None:
    """흩어진 재 벽돌·회벽 조각."""
    for _ in range(n):
        a = rng.uniform(0, TAU)
        rr = math.sqrt(rng.random())
        x, y = cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr
        rot = Matrix.Rotation(rng.uniform(0, TAU), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X")
        if rng.random() < 0.8:
            C._box(bm, (x, y, 0.05 + (1 - rr) * rng.uniform(0, 0.25)), (0.29, 0.13, 0.1), rot, AB)
        else:
            C._box(bm, (x, y, 0.03), (rng.uniform(0.2, 0.42), rng.uniform(0.15, 0.3), 0.03), rot, LP)


def _debris(bm, rng, cx: float, cy: float, rx: float, ry: float, n: int, size: float = 1.0, mat: int = BS) -> None:
    """무너져 쌓인 석판 조각·깨진 돌(집 안·담 밑)."""
    for _ in range(n):
        a = rng.uniform(0, math.tau)
        rr = math.sqrt(rng.random())
        x, y = cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr
        s = rng.uniform(0.25, 0.6) * size * (1.2 - 0.5 * rr)
        if rng.random() < 0.45:
            sz = (s * rng.uniform(1.0, 1.6), s * rng.uniform(0.7, 1.1), s * rng.uniform(0.4, 0.7))
            rot = (Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"))
            C._box(bm, (x, y, sz[2] * 0.3 + (1 - rr) * 0.22), sz, rot, mat, 0.012)
        else:
            _rock(bm, rng, (x, y, s * 0.25 + (1 - rr) * 0.2), (s * 1.2, s, s * 0.8))


def _hanging_cloth(bm, rng, top: Vector, ln: float, w: float, sway: float, mat: int = AC) -> None:
    """매단 천 한 가닥(세 마디, 끝이 살짝 젖힘)."""
    segs = 3
    for j in range(segs):
        t0, t1 = j / segs, (j + 1) / segs
        a = top + Vector((sway * t0 * t0, 0, -ln * t0))
        b = top + Vector((sway * t1 * t1, 0, -ln * t1))
        C._box(bm, (a + b) / 2, (w - 0.015 * j, 0.012, (a - b).length + 0.01),
               Matrix.Rotation(math.atan2(b.x - a.x, a.z - b.z), 4, "Y"), mat)


# ------------------------------------------------------------------ 둥근 돔 집

def make_house_a(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    Ro, th, G = 3.0, 0.42, 2.66
    Re, ze, za = 3.3, 2.76, 4.45            # 처마 반지름·높이 · 돔 꼭대기
    n = 36
    door_a = 1.5 * math.pi                  # 앞(-y)
    door = (door_a - 0.19, door_a + 0.19)   # 문 폭 1.1m
    fall = (0.15, 1.75)                     # 돔이 꺼진 쪽(오른쪽 뒤)
    wins = [door_a - 0.95, door_a + 0.95]
    tops = []
    for k in range(n):
        ac = TAU * (k + 0.5) / n
        if _ang_in(ac, fall[0] - 0.12, fall[1] + 0.12):
            t = min(1.0, max(0.0, ((ac - fall[0] + 0.12) % TAU) / (fall[1] - fall[0] + 0.24)))
            tops.append(G - 1.05 * math.sin(math.pi * t) ** 0.6 + rng.uniform(-0.28, 0.08))
        else:
            tops.append(G + rng.uniform(-0.05, 0.02))

    def top(a):
        return tops[int(a / TAU * n) % n]
    holes = [(door[0], door[1], 0.0, 1.9)] + [(w - 0.08, w + 0.08, 1.28, 1.74) for w in wins]
    # 밑단 석판 · 재 벽돌 둥근 벽 · 회벽
    _slab_ring(bm, rng, Ro - th / 2 + 0.045, th + 0.1, 0.72, skip=[door])
    _drum(bm, Ro, th, n, lambda a: 0.68, top, AB, holes)
    c1, c2, c3 = rng.uniform(0, TAU), rng.uniform(0, TAU), rng.uniform(0, TAU)
    _coat_drum(bm, rng, Ro, n, lambda a: 0.74 + 0.45 * max(0.0, math.sin(5 * a + c3)),
               lambda a: top(a) - 0.06,
               lambda a: (math.sin(3 * a + c1) + 0.6 * math.sin(7 * a + c2) > -0.85) and not _ang_in(a, fall[0], fall[1]),   # 회벽을 넓게(첫 판은 벽돌만 보였다)
               holes)
    # 문: 검은 나무 문설주 + 고대 석판 상인방 + 문턱 석판, 문 위 일식 고리 원반
    for a in door:
        p = Vector((math.cos(a), math.sin(a), 0)) * (Ro - th / 2)
        _beam(bm, (p.x, p.y, 0.06), (p.x, p.y, 1.92), 0.17, 0.17)
    ca = Vector((math.cos(door_a), math.sin(door_a), 0))
    C._box(bm, ca * (Ro - th / 2 + 0.03) + Vector((0, 0, 1.97)), (1.62, th + 0.12, 0.15), Matrix.Rotation(door_a + math.pi / 2, 4, "Z"), BS, 0.015)
    C._box(bm, ca * (Ro - th / 2 + 0.12), (1.3, th + 0.4, 0.1), Matrix.Rotation(door_a + math.pi / 2, 4, "Z"), BS, 0.015)
    _eclipse(bm, ca * (Ro + 0.01) + Vector((0, 0, 2.26)), ca, 0.24)
    # 둥근 창 둘(합금 고리 테)
    for w in wins:
        cw = Vector((math.cos(w), math.sin(w), 0))
        x = Vector((-cw.y, cw.x, 0))
        _ring(bm, cw * (Ro + 0.03) + Vector((0, 0, 1.51)), x, Vector((0, 0, 1)), 0.27, 0.07, 0.05, 12, AP)
    # 처마 고리 들보(꺼진 쪽은 끊김)
    rb = Ro - th / 2
    for k in range(24):
        a0, a1 = TAU * k / 24, TAU * (k + 1) / 24
        if _ang_in((a0 + a1) / 2, fall[0], fall[1]):
            continue
        _beam(bm, (math.cos(a0) * rb, math.sin(a0) * rb, G + 0.07), (math.cos(a1) * rb, math.sin(a1) * rb, G + 0.07), 0.2, 0.14)
    a = fall[1] + 0.05   # 끊긴 끝 하나가 처져 매달림
    _beam(bm, (math.cos(a) * rb, math.sin(a) * rb, G + 0.07), (math.cos(a - 0.3) * rb, math.sin(a - 0.3) * rb, G - 0.55), 0.2, 0.14)
    # 서까래(돔 밑, 꺼진 쪽은 부러지거나 없음)
    for k in range(16):
        a = TAU * (k + 0.5) / 16
        rs = [Re - 0.02, 2.4, 1.45, 0.55]
        keep = 1.0
        if _ang_in(a, fall[0], fall[1]):
            if rng.random() < 0.35:
                continue
            keep = rng.uniform(0.25, 0.7)
        pts = [Vector((math.cos(a) * r, math.sin(a) * r, _dome_z(r, Re, ze, za) - 0.09)) for r in rs]
        tot = sum((b - c).length for b, c in zip(pts, pts[1:]))
        left = tot * keep
        for p0, p1 in zip(pts, pts[1:]):
            sl = (p1 - p0).length
            if left <= 0:
                break
            if left < sl:
                p1 = p0.lerp(p1, left / sl) + Vector((0, 0, rng.uniform(-0.12, 0.0)))
            _beam(bm, p0, p1, 0.12, 0.15)
            left -= sl
    # 합금판 돔: 아래 줄 13장(처마 → 반지름 1.55) · 위 줄 8장(1.9 → 0.42), 꺼진 쪽은 비움
    for row, (cnt, r_top, r_bot, lift) in enumerate(((13, 1.55, Re + 0.06, 0.0), (8, 0.42, 1.9, 0.075))):
        off = rng.uniform(0, TAU)
        for k in range(cnt):
            span = TAU / cnt
            a0 = off + k * span - 0.035 + rng.uniform(-0.02, 0.02)
            a1 = off + (k + 1) * span + 0.035 + rng.uniform(-0.02, 0.02)
            if _ang_in((a0 + a1) / 2, fall[0] - 0.1, fall[1] + 0.1):
                continue
            lk = lift + (0.014 if k % 2 else 0.0)
            cj = [rng.uniform(-0.025, 0.03) for _ in range(4)]

            def P(u, v, a0=a0, a1=a1, r_top=r_top, r_bot=r_bot, lk=lk, cj=cj):
                a = a0 + (a1 - a0) * u
                r = r_top + (r_bot - r_top) * v
                z = _dome_z(r, Re, ze, za) + lk + (cj[0] * (1 - u) * (1 - v) + cj[1] * u * (1 - v) + cj[2] * (1 - u) * v + cj[3] * u * v)
                return (math.cos(a) * r, math.sin(a) * r, z)
            rm = (r_top + r_bot) / 2
            slant = math.hypot(r_bot - r_top, _dome_z(r_top, Re, ze, za) - _dome_z(r_bot, Re, ze, za))
            _patch(bm, P, 3, 2, 0.035, lambda p: Vector((p.x, p.y, 1.2)), AP, ((a1 - a0) * rm, slant), rng.uniform(0, 4), rng.uniform(0, 4))
            if rng.random() < 0.18:   # 판에 남은 꺼진 회로 홈(고대 판을 주워 썼다는 표시) — 곧은 한 줄만(꺾인 줄은 낙서·글자처럼 읽혔다)
                pc = Vector(P(0.5, 0.45))
                pu = Vector(P(0.7, 0.45)) - Vector(P(0.3, 0.45))
                pv = Vector(P(0.5, 0.65)) - Vector(P(0.5, 0.25))
                nn = pu.cross(pv).normalized()
                if nn.z < 0:
                    nn = -nn
                _groove(bm, rng, pc + nn * 0.037, pu.normalized(), pv.normalized(), nn, (a1 - a0) * rm * 0.8, slant * 0.7, segs=1)
    # 꼭대기: 석판 받침 + 합금 꼭지 + 작은 일식 고리
    R._lathe(bm, [(za - 0.14, 0.66), (za + 0.06, 0.64), (za + 0.13, 0.52), (za + 0.2, 0.3)], 10, 1, 1, BS)
    R._lathe(bm, [(za + 0.2, 0.11), (za + 0.5, 0.075), (za + 0.86, 0.018)], 6, 1, 1, AP)
    _ring(bm, Vector((0, 0, za + 0.42)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.21, 0.045, 0.04, 10, AP)
    # 꺼진 쪽: 처마에 걸린 판 · 벽에 기대 미끄러진 판 · 집 안 무너진 무더기 · 떨어진 판 · 탄 서까래 · 밖에 흩어진 벽돌
    am = (fall[0] + fall[1]) / 2
    _lean_plate(bm, rng, Vector((math.cos(am + 0.35), math.sin(am + 0.35), 0)) * (Ro + 0.55), am + 0.35 + math.pi, 0.3, 1.15, 2.2)
    cin = Vector((math.cos(am), math.sin(am), 0)) * 1.25
    _debris(bm, rng, cin.x, cin.y, 1.3, 1.1, 12)
    _bricks(bm, rng, cin.x, cin.y, 1.4, 1.2, 10)
    _loose_plate(bm, rng, cin + Vector((0.2, -0.3, 0.62)), am + 0.6, 0.42, -0.2, 1.3, 1.6)
    _loose_plate(bm, rng, cin + Vector((-0.6, 0.5, 0.42)), am - 0.8, -0.25, 0.3, 1.0, 1.4)
    _fallen_beam(bm, rng, cin + Vector((-0.4, -0.2, 0.75)), 2.6, am + 1.2, 0.42, 0.13)
    _fallen_beam(bm, rng, cin + Vector((0.5, 0.4, 0.3)), 2.0, am - 0.5, 0.1, 0.12)
    cout = Vector((math.cos(am), math.sin(am), 0)) * (Ro + 0.5)   # 밖에 흩은 벽돌은 벽 곁에만(첫 판은 7×8m로 퍼져 들판 가장자리에 3채밖에 못 놓였다)
    _bricks(bm, rng, cout.x, cout.y, 0.8, 0.6, 12)
    _debris(bm, rng, cout.x, cout.y, 0.6, 0.45, 4, 0.8)
    # 문 앞 잿빛 천 차양(기둥 둘 · 가로대 · 처진 천, 오른쪽 끝은 찢겨 짧음)
    fy = -Ro - 0.86
    for x in (-0.85, 0.85):
        C._post(bm, rng, x, fy, 0.0, 2.02, 0.06, WD)
    _beam(bm, (-0.95, fy, 2.0), (0.95, fy, 2.0), 0.09, 0.09)
    for (x0, x1, vmax) in ((-0.98, 0.3, 1.0), (0.3, 0.98, 0.7)):
        def Pc(u, v, x0=x0, x1=x1, vmax=vmax):
            x = x0 + (x1 - x0) * u
            vv = v * vmax
            return (x, -Ro + 0.02 - 0.88 * vv, 2.18 - 0.16 * vv - 0.1 * math.sin(math.pi * vv) - 0.03 * math.sin(math.pi * (x + 1) / 2))
        _patch(bm, Pc, 3, 3, 0.012, lambda p: Vector((0, 0, 1)), AC)
    # 문 옆 꺼진 룬 등(o01) 걸이
    ar = door_a + 0.3
    cr = Vector((math.cos(ar), math.sin(ar), 0))
    _beam(bm, cr * (Ro + 0.01) + Vector((0, 0, 1.98)), cr * (Ro + 0.42) + Vector((0, 0, 1.98)), 0.05, 0.05, IR)
    C._lantern(bm, cr * (Ro + 0.42) + Vector((0, 0, 1.66)), IR, GL, 1.0)
    # 왼쪽 뒤 벽에 기대 둔 주운 판 더미
    for j in range(3):
        ab = 2.55 + j * 0.24
        _lean_plate(bm, rng, Vector((math.cos(ab), math.sin(ab), 0)) * (Ro + 0.42 - j * 0.05), ab + math.pi, 0.3 + j * 0.03,
                    rng.uniform(0.85, 1.1), rng.uniform(1.4, 1.9))
    return _finish("town_house_a", bm)


# ------------------------------------------------------------------ 판 지붕 긴 농가

def make_house_b(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    L2, W2, th = 3.4, 2.0, 0.4          # 반길이 · 긴 벽 가운데 선 · 벽 두께
    G = 1.85                            # 긴 벽 꼭대기
    Ay, Az = 2.32, 1.5                  # 둥근 지붕(밑면) 가로·세로 반지름
    zs = G + 0.03
    west = -1.1                         # 이 x보다 서쪽 지붕이 꺼짐

    def vz(y: float) -> float:
        return zs + Az * math.sqrt(max(0.0, 1.0 - (y / Ay) ** 2))
    Lw = 2 * L2
    # 긴 벽 둘(앞 = 문·창, 뒤 = 창) — 서쪽 끝은 윗단이 무너짐
    for y, side, hs in ((-W2, -1.0, [(2.5, 3.5, 0.0, 1.72), (5.05, 5.65, 0.95, 1.45)]),
                        (W2, 1.0, [(3.9, 4.5, 0.95, 1.45)])):
        p0, p1 = (-L2, y), (L2, y)
        tops = [G + rng.uniform(-0.04, 0.02) - (max(0.0, 1.6 - t) * rng.uniform(0.3, 0.75)) for t in [Lw * k / 16 + Lw / 32 for k in range(16)]]
        _slab_line(bm, rng, (-L2 - 0.05, y), (L2 + 0.05, y), th + 0.1, 0.55, side=side,
                   gaps=[(h0, h1) for h0, h1, z0, z1 in hs if z0 == 0.0])
        _strip(bm, p0, p1, th, 16, lambda t: 0.5, lambda t, tops=tops: tops[min(15, int(t / Lw * 16))], AB, hs)
        c1 = rng.uniform(0, TAU)
        _coat_strip(bm, rng, p0, p1, side * th / 2, 16, lambda t, c1=c1: 0.6 + 0.35 * max(0.0, math.sin(t * 2.1 + c1)),
                    lambda t, tops=tops: tops[min(15, int(t / Lw * 16))] - 0.05,
                    lambda t, c1=c1: math.sin(t * 1.3 + c1) + 0.5 * math.sin(t * 3.7) > -0.3 and t > 1.3, hs)
        for h0, h1, z0, z1 in hs:   # 문·창 나무 테
            xa, xb = -L2 + h0, -L2 + h1
            yo = y + side * (th / 2 - 0.06)
            _beam(bm, (xa, yo, z0 + 0.02), (xa, yo, z1), 0.14, 0.14)
            _beam(bm, (xb, yo, z0 + 0.02), (xb, yo, z1), 0.14, 0.14)
            if z0 > 0.0:
                _beam(bm, (xa - 0.05, yo, z0), (xb + 0.05, yo, z0), 0.14, 0.12)
                _beam(bm, (xa - 0.05, yo, z1), (xb + 0.05, yo, z1), 0.14, 0.12)
            else:   # 문: 고대 석판 상인방 + 가죽 휘장(반쯤 걷힘)
                C._box(bm, ((xa + xb) / 2, y, z1 + 0.08), (xb - xa + 0.5, th + 0.08, 0.16), I, BS, 0.015)
                C._box(bm, (xa + 0.28, y - side * 0.02, z1 - 0.62), (0.5, 0.03, 1.2), Matrix.Rotation(0.04, 4, "Y"), HD)
    # 동쪽 반원 박공(일식 고리 둥근 창) · 서쪽 박공(무너짐)
    Wt = 2 * W2 + th
    e_holes = [(Wt / 2 - 0.27, Wt / 2 + 0.27, 2.32, 2.86)]
    _slab_line(bm, rng, (L2, -W2 - th / 2), (L2, W2 + th / 2), th + 0.1, 0.55, side=-1.0)
    _strip(bm, (L2, -W2 - th / 2), (L2, W2 + th / 2), th, 14, lambda t: 0.5, lambda t: vz(t - Wt / 2) - 0.07, AB, e_holes)
    _coat_strip(bm, rng, (L2, -W2 - th / 2), (L2, W2 + th / 2), -th / 2, 14, lambda t: 0.62, lambda t: vz(t - Wt / 2) - 0.12,
                lambda t: abs(t - Wt / 2) > 0.5 or rng.random() < 0.5, e_holes)
    ce = Vector((L2 + th / 2 + 0.01, 0, 2.59))
    _ring(bm, ce + Vector((0.02, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)), 0.33, 0.08, 0.06, 14, AP)
    _disc(bm, ce + Vector((-0.06, 0.07, -0.04)), Vector((1, 0, 0)), 0.2, 0.05, BS)   # 창을 반쯤 가린 검은 원반 = 일식
    wtops = [0.5 + rng.uniform(0.2, 1.3) + (0.9 if 3 <= k <= 5 else 0.0) for k in range(14)]
    _slab_line(bm, rng, (-L2, W2 + th / 2), (-L2, -W2 - th / 2), th + 0.1, 0.55, side=-1.0)
    _strip(bm, (-L2, W2 + th / 2), (-L2, -W2 - th / 2), th, 14, lambda t: 0.5, lambda t: wtops[min(13, int(t / Wt * 14))], AB)
    # 검은 나무 아치 갈비(서쪽은 부러짐) — 지붕 밑면 0.08 아래
    ribs = [-3.25, -2.15, -1.05, 0.05, 1.15, 2.25, 3.25]
    for x in ribs:
        keep = 1.0 if x > west else rng.uniform(0.15, 0.55)
        if x < west and rng.random() < 0.3:
            continue
        m = 9
        pts = [Vector((x, -Ay * math.cos(math.pi * k / m), zs - 0.08 + Az * math.sin(math.pi * k / m))) for k in range(m + 1)]
        for k in range(m):
            if (k + 1) / m > keep + 0.05:
                break
            _beam(bm, pts[k], pts[k + 1], 0.13, 0.15)
    _beam(bm, (west - 0.3, 0.4, 1.4), (west - 1.6, -0.9, 0.25), 0.13, 0.15)   # 떨어진 갈비 조각
    # 휜 합금판 세 줄(앞 · 등마루 · 뒤), 서쪽은 꺼짐. 등마루 줄이 양옆 위를 덮는다
    for band, (t0, t1, lift) in enumerate(((0.0, 0.38, 0.0), (0.31, 0.69, 0.055), (0.62, 1.0, 0.0))):
        x = -L2 - 0.32 + rng.uniform(0, 0.4)
        k = 0
        while x < L2 + 0.32:
            ln = min(rng.uniform(1.0, 1.6), L2 + 0.36 - x)
            xa, xb = x - 0.06, x + ln + 0.06
            x += ln
            k += 1
            xc = (xa + xb) / 2
            if (band > 0 and xc < west) or (band == 0 and xc < west - 1.1) or ln < 0.4:
                continue
            droop = 0.0
            if band == 0 and xc < west + 0.2:
                droop = 0.55   # 꺼진 곳 가장자리 판은 위끝이 처져 걸림
            lk = lift + (0.013 if k % 2 else 0.0)
            cj = [rng.uniform(-0.025, 0.03) for _ in range(4)]

            def P(u, v, xa=xa, xb=xb, t0=t0, t1=t1, lk=lk, cj=cj, droop=droop, band=band):
                # v = 위(등마루 쪽) → 아래(처마 쪽): 앞 줄은 t가 줄고, 뒤 줄은 t가 늘어난다
                if band == 0:
                    t = t1 - (t1 - t0) * v
                elif band == 2:
                    t = t0 + (t1 - t0) * v
                else:
                    t = t0 + (t1 - t0) * v
                a = math.pi * t
                xx = xa + (xb - xa) * u
                y = -(Ay + 0.03) * math.cos(a)
                z = zs + Az * math.sin(a) + lk + (cj[0] * (1 - u) * (1 - v) + cj[1] * u * (1 - v) + cj[2] * (1 - u) * v + cj[3] * u * v)
                z -= droop * (1 - v) ** 2
                return (xx, y, z)
            arc = math.pi * (t1 - t0) * (Ay + Az) / 2
            _patch(bm, P, 2, 4, 0.035, lambda p: Vector((0, p.y, max(0.3, p.z - zs))), AP, (xb - xa, arc), rng.uniform(0, 4), rng.uniform(0, 4))
            if rng.random() < 0.18:
                pc = Vector(P(0.5, 0.5))
                pu = Vector(P(0.7, 0.5)) - Vector(P(0.3, 0.5))
                pv = Vector(P(0.5, 0.7)) - Vector(P(0.5, 0.3))
                nn = pu.cross(pv).normalized()
                if nn.dot(Vector((0, pc.y, pc.z - zs))) < 0:
                    nn = -nn
                _groove(bm, rng, pc + nn * 0.037, pu.normalized(), pv.normalized(), nn, (xb - xa) * 0.8, arc * 0.7, segs=1)
    # 등마루 이음매를 덮은 가죽(구멍 기움)
    def Ph(u, v):
        t = 0.42 + 0.16 * v
        return (1.3 + 1.1 * u, -(Ay + 0.03) * math.cos(math.pi * t), zs + Az * math.sin(math.pi * t) + 0.1)
    _patch(bm, Ph, 2, 2, 0.02, lambda p: Vector((0, 0, 1)), HD)
    # 동쪽 장작 헛간: 기둥 둘 + 들보 + 합금판 한 장 지붕 + 장작 더미
    xp = L2 + 1.4
    for y in (-1.25, 1.25):
        C._post(bm, rng, xp, y, 0.0, 1.55, 0.07, WD)
    _beam(bm, (xp, -1.45, 1.52), (xp, 1.45, 1.52), 0.12, 0.12)

    def Pl(u, v):
        return (L2 + 0.25 + (xp - L2 - 0.1) * v, -1.55 + 3.1 * u, 2.02 - 0.47 * v + 0.05 * math.sin(math.pi * u))
    _patch(bm, Pl, 3, 2, 0.035, lambda p: Vector((0, 0, 1)), AP, (3.1, 1.3), rng.uniform(0, 4), rng.uniform(0, 4))
    for layer in range(3):
        for j in range(6 - layer):
            y = -1.0 + (j + 0.5 * layer) * 0.36
            z = 0.1 + layer * 0.17
            C._log(bm, rng, Vector((L2 + 0.45, y, z)), Vector((L2 + 1.15, y + rng.uniform(-0.05, 0.05), z)), 0.085, WD, WD)
    # 꺼진 서쪽: 안으로 떨어진 판 · 무더기 · 밖으로 흩어진 벽돌
    _loose_plate(bm, rng, Vector((west - 1.0, 0.3, 0.55)), 0.3, 0.5, 0.15, 1.4, 1.2)
    _debris(bm, rng, west - 1.2, 0.0, 1.0, 1.2, 10)
    _bricks(bm, rng, west - 1.0, 0.2, 1.3, 1.3, 9)
    _bricks(bm, rng, -L2 - 0.9, 0.0, 0.8, 1.8, 14)
    _debris(bm, rng, -L2 - 0.7, -0.3, 0.6, 1.2, 5, 0.8)
    # 앞 문 옆 물독(재 흙) · 기댄 판 하나
    before = set(bm.verts)
    R._lathe(bm, [(0.0, 0.16), (0.1, 0.26), (0.42, 0.3), (0.62, 0.22), (0.7, 0.17), (0.74, 0.19)], 9, 1, 1, AB, cap_top=False)
    _xf_new(bm, before, Matrix.Translation((0.55, -W2 - th / 2 - 0.45, 0.0)))
    _lean_plate(bm, rng, Vector((1.2, -W2 - th / 2 - 0.5, 0)), math.pi / 2, 0.2, 0.95, 1.6)
    return _finish("town_house_b", bm)


# ------------------------------------------------------------------ 무너진 둥근 집 밑동

def make_corner(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    Ro, th, n = 2.6, 0.4, 28
    door_a = 1.5 * math.pi
    door = (door_a - 0.21, door_a + 0.21)
    tops = []
    h = 1.0
    for k in range(n):
        ac = TAU * (k + 0.5) / n
        h = max(0.2, min(1.75, h + rng.uniform(-0.42, 0.42)))
        if _ang_in(ac, door[0] - 0.25, door[1] + 0.25):
            tops.append(2.25 + rng.uniform(-0.06, 0.04))   # 문틀 한 칸만 높이 남음
        else:
            tops.append(h)

    def top(a):
        return tops[int(a / TAU * n) % n]
    gone = [(0.9, 1.35)]   # 밀려난 석판 자리
    _slab_ring(bm, rng, Ro - th / 2 + 0.04, th + 0.1, 0.62, skip=[door] + gone, groove=0.4)
    _drum(bm, Ro, th, n, lambda a: 0.0 if _ang_in(a, *gone[0]) else 0.58,
          lambda a: top(a) if top(a) > 0.7 or _ang_in(a, *gone[0]) else 0.0, AB, [(door[0], door[1], 0.0, 1.95)])
    _coat_drum(bm, rng, Ro, n, lambda a: 0.7, lambda a: top(a) - 0.08,
               lambda a: top(a) > 1.0 and rng.random() < 0.55, [(door[0], door[1], 0.0, 1.95)])
    ca = Vector((math.cos(door_a), math.sin(door_a), 0))
    C._box(bm, ca * (Ro - th / 2 + 0.03) + Vector((0, 0, 2.03)), (1.55, th + 0.12, 0.16), Matrix.Rotation(door_a + math.pi / 2, 4, "Z"), BS, 0.015)
    for a in door:
        p = Vector((math.cos(a), math.sin(a), 0)) * (Ro - th / 2)
        _beam(bm, (p.x, p.y, 0.04), (p.x, p.y, 1.96), 0.16, 0.16)
    # 밖으로 넘어진 석판 둘
    for k, ag in enumerate((1.0, 1.25)):
        c = Vector((math.cos(ag), math.sin(ag), 0)) * (Ro + 0.55 + 0.2 * k) + Vector((0, 0, 0.2))
        C._box(bm, c, (1.15, 0.62, th + 0.1), Matrix.Rotation(ag + math.pi / 2 + rng.uniform(-0.3, 0.3), 4, "Z") @
               Matrix.Rotation(rng.uniform(-0.15, 0.15), 4, "X"), BS, 0.015)
    # 안: 꺼져 내린 돔 판 셋 · 탄 서까래 · 무더기 · 돌 화덕 고리와 재
    _debris(bm, rng, 0.4, 0.6, 1.3, 1.1, 12)
    _bricks(bm, rng, 0.2, 0.3, 1.6, 1.5, 12)
    _loose_plate(bm, rng, Vector((0.5, 0.9, 0.62)), 0.8, 0.5, 0.2, 1.4, 1.7)
    _loose_plate(bm, rng, Vector((-0.8, 0.5, 0.45)), 2.4, -0.35, 0.25, 1.2, 1.5)
    _loose_plate(bm, rng, Vector((0.9, -0.5, 0.25)), -0.6, 0.15, -0.1, 1.1, 1.3)
    _fallen_beam(bm, rng, Vector((-0.2, 0.2, 0.5)), 2.8, 0.7, 0.3, 0.13)
    _fallen_beam(bm, rng, Vector((0.3, -0.9, 0.2)), 2.2, -0.4, 0.06, 0.12)
    hc = Vector((-0.7, -0.8, 0))
    for k in range(8):
        a = TAU * k / 8
        _rock(bm, rng, hc + Vector((math.cos(a) * 0.48, math.sin(a) * 0.48, 0.1)), (0.24, 0.2, 0.2))
    before = set(bm.verts)
    R._lathe(bm, [(0.0, 0.46), (0.06, 0.36), (0.1, 0.1)], 9, 1, 1, AS)
    _xf_new(bm, before, Matrix.Translation(hc))
    _bricks(bm, rng, ca.x * (Ro + 0.7), ca.y * (Ro + 0.7) - 0.2, 1.4, 0.6, 8)
    o = _finish("town_corner", bm)
    R._ground_only(o)
    return o


# ------------------------------------------------------------------ 성문 터 고리

def _ring_block(bm, a0: float, a1: float, ri: float, ro: float, zc: float, y0: float, y1: float, mat: int = BS,
                xf: Matrix | None = None) -> list:
    """세운 고리(x·z 평면, 가운데 높이 zc)의 쐐기 돌 하나 — 땅 밑(z < 0)은 땅에 눌러 평평하게."""
    pts = []
    for y in (y0, y1):
        for r, a in ((ro, a0), (ro, a1), (ri, a1), (ri, a0)):
            p = Vector((math.cos(a) * r, y, max(0.0, zc + math.sin(a) * r)))
            pts.append(bm.verts.new(xf @ p if xf else p))
    for q in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        f = bm.faces.new([pts[i] for i in q])
        f.material_index = mat
    return pts


def _spire_stump(bm, rng, x: float, y: float, h: float) -> None:
    """부러진 등탑 밑동: 팔각 받침 + 네모 기둥(윗머리 깨짐) + 합금 테."""
    before = set(bm.verts)
    R._lathe(bm, [(0.0, 0.58), (0.3, 0.58), (0.33, 0.52)], 8, 1, 1, BS)
    R._lathe(bm, [(0.33, 0.4), (0.58, 0.4), (0.6, 0.35)], 8, 1, 1, BS)
    rings = R._lathe(bm, [(0.6, 0.21), (h * 0.7, 0.19), (h, 0.18)], 4, 1, 1, BS)
    for v in rings[-1]:
        v.co.z += rng.uniform(-0.25, 0.12)
    R._lathe(bm, [(0.95, 0.2), (1.05, 0.2)], 8, 1, 1, AP)
    _xf_new(bm, before, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.pi / 4, 4, "Z"))


def make_arch(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    zc, Ri, Ro, D = 1.5, 2.25, 3.05, 0.95
    n, gap = 18, 0.01
    missing = 2
    for k in range(n):
        a0, a1 = TAU * k / n + gap, TAU * (k + 1) / n - gap
        if max(zc + math.sin(a0) * Ro, zc + math.sin(a1) * Ro) < 0.05 or k == missing:
            continue
        jr = rng.uniform(-0.03, 0.03)
        jy = rng.uniform(-0.04, 0.04)
        ro = Ro + jr + (0.14 if k == 4 else 0.0)
        y0, y1 = -D / 2 + jy - (0.08 if k == 4 else 0.0), D / 2 + jy + (0.08 if k == 4 else 0.0)
        _ring_block(bm, a0, a1, Ri + jr, ro, zc, y0, y1)
        ac = (a0 + a1) / 2
        if rng.random() < 0.3 and k != 4 and zc + math.sin(ac) * Ri > 0.6:
            rad = Vector((math.cos(ac), 0, math.sin(ac)))
            tan = Vector((-math.sin(ac), 0, math.cos(ac)))
            c = Vector((0, y0, zc)) + rad * ((Ri + ro) / 2)
            _groove(bm, rng, c, tan, rad, Vector((0, -1, 0)), (a1 - a0) * Ri * 0.9, (ro - Ri) * 0.7)
        # 앞뒤 합금 띠(군데군데 떨어져 나감)
        for yy, sgn in ((y0, -1), (y1, 1)):
            if rng.random() < 0.25 or zc + math.sin(ac) * 2.66 < 0.1:
                continue
            pa = Vector((math.cos(a0 + 0.02) * 2.66, yy + sgn * 0.012, zc + math.sin(a0 + 0.02) * 2.66))
            pb = Vector((math.cos(a1 - 0.02) * 2.66, yy + sgn * 0.012, zc + math.sin(a1 - 0.02) * 2.66))
            pa.z, pb.z = max(pa.z, 0.05), max(pb.z, 0.05)
            C._box(bm, (pa + pb) / 2, ((pb - pa).length, 0.13, 0.03), _basis(pb - pa, Vector((0, sgn, 0))), AP)
    # 이맛돌 잃은 해 원반 + 달아 맨 천 두 가닥
    _eclipse(bm, Vector((0, -D / 2 - 0.08, zc + (Ri + Ro) / 2 + 0.06)), Vector((0, -1, 0)), 0.34)
    for x, ln, sw in ((-0.18, 1.15, 0.08), (0.2, 0.8, -0.06)):
        _hanging_cloth(bm, rng, Vector((x, -0.1, zc + Ri + 0.02)), ln, 0.13, sw)
    # 빠진 쐐기 돌은 앞에 떨어져 누움
    a0, a1 = TAU * missing / n + gap, TAU * (missing + 1) / n - gap
    am = (a0 + a1) / 2
    xf = (Matrix.Translation((1.9, -1.75, 0.0)) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(math.pi / 2 - 0.15, 4, "X") @
          Matrix.Translation((-math.cos(am) * (Ri + Ro) / 2, 0, -(zc + math.sin(am) * (Ri + Ro) / 2))))
    before = set(bm.verts)
    _ring_block(bm, a0, a1, Ri, Ro, 50.0, -D / 2, D / 2)
    for v in [v for v in bm.verts if v not in before]:
        v.co = xf @ (v.co - Vector((0, 0, 50.0 - zc)))
    lo = min(v.co.z for v in bm.verts if v not in before)
    for v in [v for v in bm.verts if v not in before]:
        v.co.z -= lo
    _debris(bm, rng, 1.6, -1.6, 0.8, 0.6, 5, 0.7)
    # 양옆 날개 담(석판 밑단 + 재 벽돌, 바깥으로 갈수록 무너짐) + 회벽 조금
    for s in (-1, 1):
        p0, p1 = (s * 2.95, 0.0), (s * 5.2, 0.0)
        L = 2.25
        # 윗단은 바깥으로 갈수록 낮되 칸마다 크게 들쭉날쭉(고르게 낮아지면 계단처럼 읽혔다)
        tops = [max(0.7, 2.45 - 1.4 * ((k + 0.5) / 12) ** 1.3 + rng.uniform(-0.45, 0.3)) for k in range(12)]
        _slab_line(bm, rng, p0, p1, 0.8, 0.6, side=-s * 1.0)
        _strip(bm, p0, p1, 0.7, 12, lambda t: 0.56, lambda t, tops=tops: tops[min(11, int(t / L * 12))], AB)
        _coat_strip(bm, rng, p0, p1, -0.35 * s, 12, lambda t: 0.75,
                    lambda t, tops=tops: tops[min(11, int(t / L * 12))] - 0.08, lambda t: rng.random() < 0.5)
        _bricks(bm, rng, s * 5.6, -0.3, 0.7, 0.9, 8)
    # 양옆 부러진 등탑 밑동(길 양쪽에 서 있던 등)
    _spire_stump(bm, rng, -4.15, -1.2, 1.5)
    _spire_stump(bm, rng, 4.15, -1.2, 2.15)
    # 고리 안을 막은 무너진 돌(뒤 골목은 막힘)
    _debris(bm, rng, 0.0, 0.35, 1.1, 0.45, 9, 0.9)
    return _finish("town_arch", bm)


# ------------------------------------------------------------------ 룬 등탑

def _spire_head(bm, rng, base_z: float, xf: Matrix | None = None, bent: bool = False) -> None:
    """등탑 머리: 합금 목 고리 + 갈비 넷이 받친 가로 고리 + 안에 여섯 모 룬 등(o01, 꺼짐) + 합금 갓 + 꼭지."""
    before = set(bm.verts)
    z = base_z
    R._lathe(bm, [(z, 0.2), (z + 0.06, 0.27), (z + 0.14, 0.27), (z + 0.18, 0.2)], 8, 1, 1, AP)
    zr = z + 0.88
    for k in range(4):
        a = TAU * k / 4 + math.pi / 4
        d = Vector((math.cos(a), math.sin(a), 0))
        p0 = Vector((0, 0, z + 0.12)) + d * 0.16
        p1 = Vector((0, 0, z + 0.42)) + d * 0.44
        p2 = Vector((0, 0, zr)) + d * 0.47
        p3 = Vector((0, 0, zr + 0.24)) + d * 0.3
        for a_, b_ in ((p0, p1), (p1, p2), (p2, p3)):
            _beam(bm, a_, b_, 0.055, 0.07, AP)
    _ring(bm, Vector((0, 0, zr)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.47, 0.07, 0.06, 16, AP, skip={5} if bent else ())
    _beam(bm, (0, 0, z + 0.16), (0, 0, z + 0.33), 0.05, 0.05, IR)
    C._lantern(bm, Vector((0, 0, z + 0.6)), IR, GL, 1.55)
    R._lathe(bm, [(zr + 0.2, 0.52), (zr + 0.27, 0.5), (zr + 0.6, 0.12), (zr + 0.66, 0.05)], 8, 1, 1, AP)
    R._lathe(bm, [(zr + 0.66, 0.035), (zr + 0.95, 0.012)], 5, 1, 1, AP)
    if xf is not None:
        _xf_new(bm, before, xf)


def _spire_shaft(bm, rng, z0: float, z1: float, w0: float, w1: float, xf: Matrix | None = None, jag: float = 0.0) -> None:
    """고대 기둥 조각(네모, 위로 가늘어짐) + 모서리 합금 띠 + 앞뒤 꺼진 회로 홈 + 나무 테·밧줄."""
    before = set(bm.verts)
    rings = R._lathe(bm, [(z0, w0 * 0.707), (z1, w1 * 0.707)], 4, 1, 1, BS)
    for ring in rings:
        for v in ring:
            v.co = Matrix.Rotation(math.pi / 4, 4, "Z") @ v.co
    if jag:
        for v in rings[-1]:
            v.co.z += rng.uniform(-jag, jag * 0.4)
    for sx in (-1, 1):   # 모서리 합금 띠
        for sy in (-1, 1):
            a = Vector((sx * (w0 / 2 + 0.005), sy * (w0 / 2 + 0.005), z0 + 0.05))
            b = Vector((sx * (w1 / 2 + 0.005), sy * (w1 / 2 + 0.005), z1 - (jag + 0.05 if jag else 0.05)))
            _beam(bm, a, b, 0.045, 0.045, AP)
    for side in (-1, 1):   # 앞뒤 홈
        y = side * ((w0 + w1) / 4 + 0.004)
        zm = (z0 + z1) / 2
        n = Vector((0, side, 0))
        C._box(bm, (0, y, zm), (0.035, 0.012, (z1 - z0) * 0.7), I, CD)
        C._box(bm, (0, y, zm + (z1 - z0) * 0.35), (0.09, 0.014, 0.09), _basis(Vector((1, 0, 0)), n), CD)
    for zz in (z0 + 0.35, z0 + (z1 - z0) * 0.6):   # 나무 테 + 밧줄
        if zz > z1 - 0.2:
            continue
        w = w0 + (w1 - w0) * (zz - z0) / (z1 - z0) + 0.06
        for k in range(4):
            a = math.pi / 2 * k
            d = Vector((math.cos(a), math.sin(a), 0))
            C._box(bm, d * (w / 2 + 0.03) + Vector((0, 0, zz)), (w + 0.12, 0.06, 0.16), Matrix.Rotation(a + math.pi / 2, 4, "Z"), WD)
        C._box(bm, (0, 0, zz + 0.12), (w + 0.1, w + 0.1, 0.04), I, RP)
    if xf is not None:
        _xf_new(bm, before, xf)


def _spire_plinth(bm) -> None:
    R._lathe(bm, [(0.0, 0.6), (0.32, 0.6), (0.35, 0.54)], 8, 1, 1, BS)
    R._lathe(bm, [(0.35, 0.42), (0.62, 0.42), (0.65, 0.36)], 8, 1, 1, BS)


def make_lamp(seed: int, broken: bool = False):
    rng = random.Random(seed)
    bm = bmesh.new()
    _spire_plinth(bm)
    if not broken:
        _spire_shaft(bm, rng, 0.62, 3.4, 0.32, 0.22)
        _spire_head(bm, rng, 3.38)
        for x, ln, sw in ((0.16, 0.7, 0.05), (-0.04, 0.5, -0.04)):   # 순례자가 묶은 천
            _hanging_cloth(bm, rng, Vector((x, -0.21, 0.98)), ln, 0.1, sw)
        return _finish("town_lamp", bm)
    # 쓰러진 등탑: 부러진 밑동 + 누운 윗동 + 떨어진 머리(갓은 따로) + 굴러간 등 · 유리 조각
    _spire_shaft(bm, rng, 0.62, 1.55, 0.32, 0.29, jag=0.22)
    lay = Matrix.Translation((0.8, 0.3, 0.15)) @ Matrix.Rotation(0.35, 4, "Z") @ Matrix.Rotation(math.pi / 2 - 0.06, 4, "Y")
    _spire_shaft(bm, rng, 0.0, 1.9, 0.28, 0.22, xf=lay)
    end = lay @ Vector((0, 0, 1.9))
    head = (Matrix.Translation(end + Vector((0.5, 0.1, 0.33))) @ Matrix.Rotation(0.5, 4, "Z") @
            Matrix.Rotation(math.pi / 2 + 0.25, 4, "Y") @ Matrix.Translation((0, 0, -3.38 - 0.5)))
    before = set(bm.verts)
    _spire_head(bm, rng, 3.38, bent=True)
    for v in [v for v in bm.verts if v not in before]:
        v.co = head @ v.co
    lo = min(v.co.z for v in bm.verts if v not in before)
    for v in [v for v in bm.verts if v not in before]:
        v.co.z -= lo - 0.02
    for _ in range(7):
        c = end + Vector((rng.uniform(0.2, 1.2), rng.uniform(-0.6, 0.5), 0))
        c.z = 0.01
        C._box(bm, c, (rng.uniform(0.05, 0.12), rng.uniform(0.04, 0.1), 0.01), Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), GL)
    _debris(bm, rng, 0.9, 0.2, 0.7, 0.5, 4, 0.6)
    o = _finish("town_lamp_b", bm)
    R._ground_only(o)
    return o


# ------------------------------------------------------------------ 석판 우물

def make_well(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    rc, n = 0.98, 8
    fallen = 5
    for k in range(n):
        a = TAU * k / n
        d = Vector((math.cos(a), math.sin(a), 0))
        if k == fallen:   # 바깥으로 넘어진 석판
            c = d * (rc + 0.55) + Vector((0, 0, 0.16))
            C._box(bm, c, (0.78, 0.86, 0.3), Matrix.Rotation(a + math.pi / 2 + 0.2, 4, "Z") @ Matrix.Rotation(0.12, 4, "Y"), BS, 0.015)
            continue
        lean = 0.12 if (k - fallen) % n in (1, n - 1) else rng.uniform(-0.02, 0.03)
        hh = 0.86 + rng.uniform(-0.05, 0.05)
        rot = Matrix.Rotation(a + math.pi / 2, 4, "Z") @ Matrix.Rotation(-lean, 4, "X")
        c = d * (rc + math.sin(lean) * hh / 2) + Vector((0, 0, hh / 2))
        C._box(bm, c, (0.8, 0.26, hh), rot, BS, 0.015)
        if k == 2:   # 잃은 해 원반을 새긴 석판(합금 고리)
            _ring(bm, c + d * 0.14 + Vector((0, 0, 0.08)), Vector((-d.y, d.x, 0)), Vector((0, 0, 1)), 0.2, 0.05, 0.03, 12, AP)
            _disc(bm, c + d * 0.135 + Vector((0, 0, 0.08)), d, 0.13, 0.012, CD)
        elif rng.random() < 0.4:
            _groove(bm, rng, c + d * 0.135, Vector((-d.y, d.x, 0)), Vector((0, 0, 1)), d, 0.7, hh * 0.7)
    # 우물 속: 어두운 안벽 + 깊은 검은 물
    R._lathe(bm, [(0.0, rc - 0.17), (0.6, rc - 0.17)], 16, 1, 1, DK, cap_top=False)
    _disc(bm, Vector((0, 0, 0.12)), Vector((0, 0, 1)), rc - 0.16, 0.03, WT, 16)
    # 반쯤 밀린 합금판 뚜껑
    _loose_plate(bm, rng, Vector((0.35, 0.25, 0.92)), 0.6, 0.06, -0.04, 1.25, 1.0, 0.05)
    # 검은 나무 세 다리 + 밧줄 묶음 + 합금 도르래 + 우물로 드리운 밧줄
    apex = Vector((0.05, -0.05, 2.65))
    for a in (0.6, 2.7, 5.0):
        foot = Vector((math.cos(a) * 1.65, math.sin(a) * 1.65, 0.0))
        C._log(bm, rng, foot, apex + (apex - foot).normalized() * 0.25, 0.07, WD, WD)
    C._box(bm, apex + Vector((0, 0, -0.05)), (0.22, 0.22, 0.16), I, RP)
    _beam(bm, apex, apex + Vector((0, 0, -0.32)), 0.03, 0.03, IR)
    _ring(bm, apex + Vector((0, 0, -0.48)), Vector((1, 0, 0)), Vector((0, 0, 1)), 0.15, 0.05, 0.05, 10, AP)
    _beam(bm, apex + Vector((0.15, 0, -0.48)), Vector((0.2, 0.0, 0.3)), 0.018, 0.018, RP)
    _beam(bm, apex + Vector((-0.15, 0, -0.5)), Vector((-0.9, 1.5, 0.05)), 0.018, 0.018, RP)
    # 넘어진 두레박(합금)
    before = set(bm.verts)
    R._lathe(bm, [(0.0, 0.15), (0.3, 0.19), (0.33, 0.2)], 10, 1, 1, AP, cap_top=False)
    _xf_new(bm, before, Matrix.Translation(Vector((-1.1, 1.45, 0.19))) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Rotation(0.6, 4, "Z"))
    _debris(bm, rng, math.cos(TAU * fallen / n) * 1.8, math.sin(TAU * fallen / n) * 1.8, 0.6, 0.5, 4, 0.7)
    return _finish("town_well", bm)


# ------------------------------------------------------------------ 합금판 울타리

def make_fence_b(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    xs = [-2.4, -1.2, 0.0, 1.2, 2.4]
    for k, x in enumerate(xs):
        h = rng.uniform(1.05, 1.3) if k != 2 else 0.45
        C._post(bm, rng, x, 0.0, 0.0, h, 0.075, WD)
    # 칸마다 다른 막음: 휜 합금판 · 가로대 둘 · 판 두 장 · 기운 판
    for k, kind in enumerate(("plate", "rails", "plates", "lean")):
        a, b = xs[k] + 0.08, xs[k + 1] - 0.08
        if kind == "plate":
            def P(u, v, a=a, b=b):
                return (a + (b - a) * u, 0.1 + 0.06 * (1 - (2 * u - 1) ** 2), 1.0 - 0.75 * v)
            _patch(bm, P, 3, 2, 0.03, lambda p: Vector((0, -1, 0)), AP, (b - a, 0.75), rng.uniform(0, 4), rng.uniform(0, 4))
            for z in (0.4, 0.85):
                C._box(bm, (a + 0.02, 0.1, z), (0.12, 0.16, 0.05), I, RP)
                C._box(bm, (b - 0.02, 0.1, z), (0.12, 0.16, 0.05), I, RP)
        elif kind == "rails":
            for z in (0.45, 0.88):
                _beam(bm, (a - 0.05, 0.07, z), (b + 0.05, 0.07, z + rng.uniform(-0.04, 0.04)), 0.05, 0.09)
        elif kind == "plates":
            for j, (z0, z1) in enumerate(((0.15, 0.62), (0.55, 0.98))):
                def P(u, v, a=a, b=b, z0=z0, z1=z1, j=j):
                    return (a + (b - a) * u, 0.1 + 0.03 * j, z1 - (z1 - z0) * v + 0.05 * (u - 0.5) * (1 if j else -1))
                _patch(bm, P, 2, 1, 0.03, lambda p: Vector((0, -1, 0)), AP, (b - a, z1 - z0), rng.uniform(0, 4), rng.uniform(0, 4))
        else:
            _lean_plate(bm, rng, Vector(((a + b) / 2, -0.55, 0.0)), math.pi / 2, 0.42, 1.0, 1.15)
    _hanging_cloth(bm, rng, Vector((-1.2, -0.08, 1.08)), 0.5, 0.09, 0.04)
    for _ in range(5):
        x = rng.uniform(-2.6, 2.6)
        before = set(bm.faces)
        C._blade_tuft(bm, rng, 6, 0.15, 0.4, 0.12, GY)
        nv = {v for f in bm.faces if f not in before for v in f.verts}
        for v in nv:
            v.co += Vector((x, rng.uniform(-0.15, 0.15), 0))
    return _finish("town_fence_b", bm)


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
                      ("herb_dry", (0.42, 0.38, 0.26)), ("hay_straw", (0.5, 0.43, 0.28)), ("ash_brick", (0.4, 0.36, 0.32)),
                      ("lime_plaster", (0.72, 0.7, 0.65)), ("alloy_plate", (0.62, 0.61, 0.58)), ("ring_stone", (0.1, 0.1, 0.11)),
                      ("rt_circuit_dead", (0.2, 0.19, 0.18)), ("ash_cloth", (0.42, 0.4, 0.37)), ("hide", (0.45, 0.33, 0.24))):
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
        "town_fence_b": lambda: make_fence_b(412),
        "field_dead": lambda: make_field(409),
        "hay_rot": lambda: make_hay(410),
        "ash_brazier": lambda: make_brazier(411),
    }
