"""잿불 야영지 고대 룬 고리·룬 핵 화톳불·룬 선돌 3판(g1.3.84). ruins_kit.py가 camp_kit2 뒤에 불러 같은 이름을 덮어쓴다.

성훈 님 12-20 01:43 「질감도 그렇고 무슨 찰흙 가져다붙인 거 같아」, 01:51 「원인 진단을 임의로 판단하지 말고 세밀하게」.
화면 재질별 측정(knowledge/claude/야영지-그래픽-원인-기준서-v1.md 8장)과 참고작 바닥 원(디아블로4 06·07, POE2 07·18)을 대조해 찾은 것:
  ① 고리 판(rt_floor)·화톳불 받침·선돌(rt_stone)의 질감이 '줄눈 있는 판석 바닥'(monastery_stone_floor)을 세계 좌표로 덮은 것 —
     판 하나 안에 돌 여러 개와 줄눈이 비치고, 옆 판으로 무늬가 그대로 이어져 '판에 그림을 붙인' 것처럼 읽혔다.
  ② 판 두께 3~6cm에 모서리가 곧고 고르다 — 빛을 받아도 덩어리로 안 읽히고 흙 위에 붙인 검은 종이 같았다(바탕 75 vs 흙 114).
  ③ 홈·글자를 판 위에 덧붙인 띠(proud strip)로 그려 '칠한 선', 빛나는 홈이 이어져 보드게임 판.
  ④ 선돌 = 깎은 육각 기둥 + 빛 글자(플라스틱).
참고작에서: 바닥 원은 돌을 '판' 것(POE2 07 — 돌과 같은 색의 얕은 새김), 금속은 박아 넣은 띠(디아블로4 07 — 빛 없음),
포장 돌은 두껍고 귀가 깨지고 모래가 덮었다(POE2 18 — 돌과 흙의 밝기가 비슷함).

여기서 하는 일:
  - 돌 하나 = 따로 된 덩이(두께 30cm 이상, 대부분 땅속): 모서리 깎임·귀 깨짐(불 연산으로 물어뜯음)·윗면 살짝 볼록·덩이마다 기울기,
    일부는 들려 옆면이 드러남. 질감 = 이끼 낀 검은 바위(ancient_stone, lichen_rock), 덩이마다 UV를 돌리고 어긋나게.
  - 홈·룬 글자 = 불 연산으로 '판'(사다리꼴 단면 끌 자국) — 벽은 같은 돌의 어두운 면(ring_groove), 살아 있는 홈만 바닥에 잿불빛.
  - 룬 글자 = 승인 R02 문법(art_ref R02): 고리 + 마름모 눈 + 네 갈래 별(세로가 길게) + 끝에 떨어진 마름모 + 갈고리 가지.
    고리 돌은 고대 청록(rune_groove_teal), 안쪽 띠·화톳불 받침·선돌 A는 잿불 호박(rune_groove_glow), 선돌 B는 청록.
    빛나는 홈은 바닥 너비 3cm 넘게(기본 줌 약 45px/m에서 2cm 홈은 점으로만 보였다), 꺼진 홈은 빛 없이 더 깊게.
  - 합금은 홈 속에 박힌 닳은 띠(alloy_worn)만, 군데군데 빠짐.
  - 땅 높이 윗면은 게임 셰이더가 마당 흙으로 얼룩지게 덮는다(EnvKit ring_stone dust) · 깨진 돌 부스러기 수백 개.
  - 선돌 = 스캔 바위(Poly Haven rock_09 · rock_07, 원본 면 그대로)를 세우고 앞면에 룬을 판다.
좌표: 앞 = -y(카메라·걷는 쪽), 바닥 가운데 = 원점, 땅 = z 0(땅 아래는 바닥이 덮어 안 보인다 — 홈 바닥은 0보다 위에).
"""
from __future__ import annotations

import math
import os
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
import bpy
from mathutils import Matrix, Vector, noise  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

R = None    # ruins_kit
C = None    # camp_kit
K2 = None   # camp_kit2
T = None    # runetech_kit
CACHE = ""  # 자료 캐시(ruins 출력 폴더의 부모) — 스캔 바위 glTF

# Blender 쪽 자리 재질(이름만 — 게임은 EnvKit.MATS로 바꾼다)
MATS = {
    "ring_stone": ((0.3, 0.3, 0.31), 0.0, 0.85),
    "ring_groove": ((0.2, 0.2, 0.2), 0.0, 0.9),
    "rune_groove_glow": ((0.5, 0.25, 0.08), 0.0, 0.8),
    "rune_groove_teal": ((0.08, 0.4, 0.36), 0.0, 0.8),
    "menhir_rock": ((0.3, 0.3, 0.3), 0.0, 0.9),
    "menhir_rock_b": ((0.3, 0.3, 0.3), 0.0, 0.9),
    "menhir_groove": ((0.2, 0.2, 0.2), 0.0, 0.95),
}
UV_M = 1.25   # 돌 질감 한 장이 덮는 길이(m) — 덩이 하나에 한 장 남짓(돌 안에 돌이 비치지 않게)
UP = Vector((0, 0, 1))


# ------------------------------------------------------------------ 공통 도구

def _obj(name: str, bm, mats: list):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = R._link(name, bm)
    for m in mats:
        o.data.materials.append(R.M[m])
    return o


def _uv_block(o, rng: random.Random, scale: float = 1.0 / UV_M) -> None:
    """면마다 가까운 축 평면 투영 + 덩이마다 무작위로 돌리고 어긋나게(옆 덩이로 무늬가 이어지면 '판에 그린 그림')."""
    me = o.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    th = rng.uniform(0, math.tau)
    cs, sn = math.cos(th), math.sin(th)
    off = (rng.uniform(0, 1), rng.uniform(0, 1))
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            a, b = [(co.y, co.z), (co.x, co.z), (co.x, co.y)][ax]
            a, b = a * scale, b * scale
            uv[li].uv = (a * cs - b * sn + off[0], a * sn + b * cs + off[1])


def _join(objs: list, name: str):
    objs = [o for o in objs if o is not None]
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in objs:
        ob.select_set(True)
    main = objs[0]
    bpy.context.view_layer.objects.active = main
    with bpy.context.temp_override(active_object=main, object=main, selected_objects=objs, selected_editable_objects=objs):
        bpy.ops.object.join()
    main.name = name
    main.data.name = name
    return main


def _chip(pts: list, rng: random.Random, p: float = 0.4, jit: float = 0.012, lo: float = 0.04, hi: float = 0.13) -> list:
    """볼록 외곽선(반시계) → 귀 깨짐(모서리 하나를 두 점으로) + 가장자리 흔들림."""
    n = len(pts)
    out = []
    for i in range(n):
        a, q, b = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % n])
        e0, e1 = q - a, b - q
        sharp = e0.length > 1e-4 and e1.length > 1e-4 and e0.normalized().dot(e1.normalized()) < 0.8
        if sharp and rng.random() < p:
            out.append(q - e0.normalized() * min(e0.length * 0.4, rng.uniform(lo, hi)))
            out.append(q + e1.normalized() * min(e1.length * 0.4, rng.uniform(lo, hi)))
        else:
            out.append(q)
    c = sum(out, Vector((0, 0))) / len(out)
    return [q + (q - c).normalized() * rng.uniform(-jit, jit) for q in out]


def _block(rng: random.Random, outline: list, top: float, bot: float = -0.32, tilt: Vector | None = None,
           ch: float | None = None, dome: float | None = None, mats: list | None = None):
    """돌 한 덩이(외곽선 2D 반시계, 윗면 가운데 높이 top, tilt = (dz/dx, dz/dy)) → bpy 물체(UV 덩이마다 따로).
    윗모서리 깎임 폭·높이를 꼭짓점마다 흔들어(닳은 모서리) 곧은 선이 안 보이게, 윗면은 가운데가 살짝 볼록."""
    tilt = tilt or Vector((0, 0))
    pts = [Vector(p) for p in outline]
    c = sum(pts, Vector((0, 0))) / len(pts)

    def z(p: Vector, h: float) -> float:
        return h + tilt.x * (p.x - c.x) + tilt.y * (p.y - c.y)
    ch = rng.uniform(0.022, 0.045) if ch is None else ch
    bm = bmesh.new()
    inner = []
    for p in pts:
        d = p - c
        k = max(0.0, (d.length - ch * rng.uniform(1.0, 1.6)) / d.length) if d.length > 1e-4 else 0.0
        q = c + d * k
        inner.append(Vector((q.x, q.y, z(q, top))))
    rings = [[Vector((p.x, p.y, bot)) for p in pts],
             [Vector((p.x, p.y, z(p, top - ch * rng.uniform(0.6, 1.4)))) for p in pts], inner]
    vs = K2._loft(bm, rings, 0, cap0=True, cap1=False)
    cv = bm.verts.new((c.x, c.y, z(c, top + (rng.uniform(0.004, 0.014) if dome is None else dome))))
    tr = vs[-1]
    for i in range(len(tr)):
        f = bm.faces.new((tr[i], tr[(i + 1) % len(tr)], cv))
        f.smooth = False
    o = _obj("blk", bm, mats or ["ring_stone"])
    _uv_block(o, rng)
    return o


def _top_z(top: float, tilt: Vector, c: Vector, p: Vector) -> float:
    return top + tilt.x * (p.x - c.x) + tilt.y * (p.y - c.y)


def _groove(a: Vector, b: Vector, n: Vector, w: float, depth: float, wall: str = "ring_groove", floor: str | None = None,
            rng: random.Random | None = None):
    """a→b 획을 n 쪽 면에 새기는 자르개(사다리꼴 단면 = 끌로 판 홈, 끝은 반 폭만큼 더). 바닥 면 = floor 재질."""
    t = b - a
    ln = t.length
    if ln < 1e-4:
        return None
    t = t / ln
    s = n.cross(t).normalized()
    nn = t.cross(s).normalized()
    e = w * 0.5
    a2, b2 = a - t * e * 0.5, b + t * e * 0.5
    # 빛나는 홈은 바닥을 넓고 얕게(g1.3.84): 끌 자국 단면(바닥 = 폭의 45%)이면 빛나는 바닥이 2cm — 기본 줌에서 1화소도 안 돼
    # R02 「가는 발광선」이 점으로만 보였다(r84b~d 캡처). 꺼진 홈은 예전 그대로
    fk = 0.8 if floor else 0.45
    sec = [(-e, 0.08), (e, 0.08), (e * fk, -depth), (-e * fk, -depth)]
    bm = bmesh.new()
    A = [bm.verts.new(a2 + s * x + nn * y) for x, y in sec]
    B = [bm.verts.new(b2 + s * x + nn * y) for x, y in sec]
    bm.faces.new(A[::-1])
    bm.faces.new(B)
    for i in range(4):
        f = bm.faces.new((A[i], A[(i + 1) % 4], B[(i + 1) % 4], B[i]))
        if i == 2:
            f.material_index = 1   # 홈 바닥
    o = _obj("groove", bm, [wall, floor or wall])
    _uv_block(o, rng or random.Random(int(ln * 1e4)))
    return o


def _cut(o, cutter) -> None:
    if cutter is not None:
        R._bool(o, cutter, "DIFFERENCE")


def _bite(o, rng: random.Random, at: Vector, size: float) -> None:
    """덩이 귀를 물어뜯은 듯 깨진 자리(울퉁불퉁한 돌 모양 자르개)."""
    bm = bmesh.new()
    R._rock(bm, rng, at, Vector((size, size * rng.uniform(0.7, 1.1), size * rng.uniform(0.6, 0.9))),
            Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
    c = _obj("bite", bm, ["ring_stone"])
    _uv_block(c, rng)
    _cut(o, c)


def _r02_strokes(rng: random.Random) -> list:
    """승인 R02 룬 문법(g1.3.84, 그래픽-컨셉-대조표 2줄 · 시안 R02·n04r·n06r): 고리로 감싼 핵(마름모 눈) +
    네 꼭짓점 별(위아래 줄기가 길고 옆은 짧게) + 줄기 끝에서 떨어진 마름모 + 줄기에서 비스듬히 나와 꺾이는 갈고리 가지.
    단위 높이 약 1.4(-0.7~0.7), (a, b, 폭 배율). 예전 글자(태양핵 + 세로 줄기 + 가지)는 R02가 아니었다."""
    S = []

    def poly(c: tuple, r: float, n: int, rot: float, wk: float) -> None:
        pts = [(c[0] + math.cos(rot + math.tau * i / n) * r, c[1] + math.sin(rot + math.tau * i / n) * r) for i in range(n)]
        for i in range(n):
            S.append((pts[i], pts[(i + 1) % n], wk))
    poly((0.0, 0.0), 0.16, 8, math.pi / 8, 0.8)   # 핵을 감싼 고리
    poly((0.0, 0.0), 0.06, 4, 0.0, 0.75)           # 마름모 눈
    rays = (((0, 1), rng.uniform(0.5, 0.6)), ((0, -1), rng.uniform(0.44, 0.54)),
            ((1, 0), rng.uniform(0.32, 0.4)), ((-1, 0), rng.uniform(0.32, 0.4)))
    for (dx, dy), ln in rays:
        S.append(((dx * 0.16, dy * 0.16), (dx * ln, dy * ln), 1.0))
        poly((dx * (ln + 0.085), dy * (ln + 0.085)), 0.042, 4, 0.0, 0.7)   # 떨어진 마름모 끝
        if rng.random() < 0.75:   # 갈고리 가지: 줄기에서 비스듬히 나와 줄기 쪽으로 꺾임
            side = rng.choice((-1, 1))
            t = rng.uniform(0.55, 0.75) * ln
            px, py = -dy * side, dx * side
            p0 = (dx * t, dy * t)
            p1 = (p0[0] + px * 0.1 + dx * 0.07, p0[1] + py * 0.1 + dy * 0.07)
            p2 = (p1[0] + dx * 0.07, p1[1] + dy * 0.07)
            S.append((p0, p1, 0.7))
            S.append((p1, p2, 0.7))
    return S


def _carve_glyph_flat(o, rng: random.Random, center: Vector, xdir: Vector, ydir: Vector, s: float, top: float,
                      tilt: Vector, c: Vector, live: bool, glow: str = "rune_groove_glow") -> None:
    """기운 평면 윗면(top·tilt·c)에 R02 글자를 판다(가운데 center 2D, 글자 위 = ydir). 살아 있는 글자만 홈 바닥이 빛난다(glow)."""
    n = Vector((-tilt.x, -tilt.y, 1.0)).normalized()
    for (x0, y0), (x1, y1), wk in _r02_strokes(rng):
        p0 = center + xdir * x0 * s + ydir * y0 * s
        p1 = center + xdir * x1 * s + ydir * y1 * s
        a = Vector((p0.x, p0.y, _top_z(top, tilt, c, p0)))
        b = Vector((p1.x, p1.y, _top_z(top, tilt, c, p1)))
        _cut(o, _groove(a, b, n, (0.07 if live else 0.05) * wk, 0.018 if live else 0.026, "ring_groove", glow if live else None, rng))


def _ring_pts(r: float, a0: float, a1: float, steps: int) -> list:
    return [Vector((math.cos(a0 + (a1 - a0) * k / steps) * r, math.sin(a0 + (a1 - a0) * k / steps) * r))
            for k in range(steps + 1)]


def _sector(r0: float, r1: float, a0: float, a1: float, steps: int) -> list:
    return _ring_pts(r1, a0, a1, steps) + _ring_pts(r0, a1, a0, steps)


def _chips(rng: random.Random, spots: list) -> object:
    """깨진 돌 부스러기(20면체 하나씩, 3~12cm) — 디아블로·POE 바닥의 잔해 밀도(원인 ④)."""
    bm = bmesh.new()
    for at, size in spots:
        b = bmesh.new()
        bmesh.ops.create_icosphere(b, subdivisions=0 if size < 0.09 else 1, radius=0.5)
        off = Vector((rng.uniform(0, 50), rng.uniform(0, 50), rng.uniform(0, 50)))
        sc = Vector((size, size * rng.uniform(0.6, 1.0), size * rng.uniform(0.35, 0.7)))
        rot = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X")
        for v in b.verts:
            v.co *= 1.0 + 0.3 * noise.noise(v.co * 3.0 + off)
            v.co = rot @ Vector((v.co.x * sc.x, v.co.y * sc.y, v.co.z * sc.z)) + at
        me = bpy.data.meshes.new("tmp_chip")
        b.to_mesh(me)
        b.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    for f in bm.faces:
        f.smooth = False
    o = _obj("chips", bm, ["ring_stone"])
    _uv_block(o, rng, 1.0 / 0.6)
    return o


# ------------------------------------------------------------------ 고대 룬 고리 바닥

def make_ring(seed: int):
    """지름 17m 고리: 바깥 띠 돌 두 줄(28마디) + 두 줄 사이 판 홈(합금 띠 박힘) + 안쪽 띠(16마디) + 바퀴살 여덟 + 흙·부스러기."""
    rng = random.Random(seed)
    parts = []
    chip_spots = []
    N = 28
    rows = ((6.72, 7.5), (7.7, 8.5))
    for k in range(N):
        a0 = math.tau * k / N + 0.011 + rng.uniform(-0.008, 0.008)
        a1 = math.tau * (k + 1) / N - 0.011 + rng.uniform(-0.008, 0.008)
        am = (a0 + a1) / 2
        d = Vector((math.cos(am), math.sin(am)))
        t = Vector((-d.y, d.x))
        kept = 0
        for row, (r0, r1) in enumerate(rows):
            if rng.random() < 0.17:   # 빠진 돌: 흙이 드러나고 부스러기·큰 조각이 남음
                rr = (r0 + r1) / 2
                for _ in range(rng.randint(3, 6)):
                    q = d * rr + d * rng.uniform(-0.35, 0.35) + t * rng.uniform(-0.45, 0.45)
                    sz = rng.uniform(0.1, 0.28)
                    chip_spots.append((Vector((q.x, q.y, -sz * 0.25)), sz))
                continue
            kept += 1
            dr = rng.uniform(-0.035, 0.035)
            u = rng.random()
            if u < 0.28:     # 가라앉은 돌(흙에 거의 덮임)
                top = rng.uniform(0.0, 0.022)
                tilt = Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)))
                kind = "sunk"
            elif u < 0.86:
                top = rng.uniform(0.035, 0.07)
                tilt = Vector((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012)))
                kind = "set"
            else:            # 들린 돌: 한쪽이 솟아 옆면이 드러남(빛을 받아 덩어리로 읽힘)
                top = rng.uniform(0.07, 0.1)
                tilt = (d if rng.random() < 0.5 else t) * rng.choice((-1, 1)) * rng.uniform(0.1, 0.18)
                kind = "heave"
            cracked = kind != "heave" and rng.random() < 0.2
            if cracked:   # 금 간 돌: 두세 조각, 조각마다 다르게 내려앉음
                cuts = sorted(rng.uniform(0.25, 0.75) for _ in range(rng.randint(1, 2)))
                edges = [a0] + [a0 + (a1 - a0) * cc for cc in cuts] + [a1]
                for i in range(len(edges) - 1):
                    e0 = edges[i] + (0.004 if i else 0.0)
                    e1 = edges[i + 1] - (0.004 if i < len(edges) - 2 else 0.0)
                    pts = _chip(_sector(r0 + dr, r1 + dr, e0, e1, 2), rng, 0.3, 0.008)
                    tl = tilt + Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)))
                    parts.append(_block(rng, pts, top - (rng.uniform(0.012, 0.03) if i % 2 else 0.0), tilt=tl))
                continue
            pts = _chip(_sector(r0 + dr, r1 + dr, a0, a1, 4), rng, 0.45)
            o = _block(rng, pts, top, tilt=tilt)
            c = sum(pts, Vector((0, 0))) / len(pts)
            if rng.random() < 0.45:   # 귀 물어뜯김(한두 곳)
                for _ in range(rng.randint(1, 2)):
                    q = rng.choice(pts)
                    _bite(o, rng, Vector((q.x, q.y, _top_z(top, tilt, c, q) + 0.02)), rng.uniform(0.12, 0.24))
                    chip_spots.append((Vector((q.x, q.y, 0.0)) + Vector((*(q - c).normalized() * rng.uniform(0.1, 0.3), 0.0)),
                                       rng.uniform(0.04, 0.09)))
            if (row == 1 and kind != "sunk") or (row == 0 and kind == "set" and rng.random() < 0.45):   # 판 R02 룬(바깥을 향해 읽힘)
                # g1.3.84: 고대 룬 기관의 남은 숨 = 청록(고대 왕국 룬 홈, 시안 R02·n06r) — 셋에 하나 남짓만 희미하게 산다.
                # 불 가까운 안쪽 띠·바퀴살은 세라의 불이 깨운 잿불빛(n04r) → 고리 하나에 두 계열이 갈린다
                # 글자 긴 축(위아래 줄기)을 돌 긴 쪽(둘레 방향 1.8m)으로 눕혀 크게(0.44 → 0.58, 기본 줌에서 글자가 점으로만 보였다)
                live = rng.random() < 0.6
                _carve_glyph_flat(o, rng, d * (r0 + r1 + 2 * dr) / 2, d, t, 0.58, top, tilt, c, live, "rune_groove_teal")
            elif row == 0 and kind == "set" and rng.random() < 0.25:   # 안쪽 줄: 가로 홈 한 줄(옛 회로)
                p0 = d * (r0 + dr + 0.18) + t * rng.uniform(-0.2, 0.0)
                p1 = d * (r1 + dr - 0.12) + t * rng.uniform(0.0, 0.2)
                n = Vector((-tilt.x, -tilt.y, 1.0)).normalized()
                _cut(o, _groove(Vector((p0.x, p0.y, _top_z(top, tilt, c, p0))), Vector((p1.x, p1.y, _top_z(top, tilt, c, p1))),
                                n, 0.045, 0.022, rng=rng))
            parts.append(o)
            for _ in range(rng.randint(1, 3)):   # 가장자리 부스러기
                q = rng.choice(pts)
                q = q + (q - c).normalized() * rng.uniform(0.03, 0.22)
                chip_spots.append((Vector((q.x, q.y, 0.0)), rng.uniform(0.03, 0.08)))
        # 두 줄 사이 판 홈(7.5~7.7): 홈 바닥 돌 + 박힌 닳은 합금 띠(군데군데 빠짐). 양쪽 돌이 다 빠지면 홈도 없음
        if kept:
            ga0, ga1 = a0 - 0.012, a1 + 0.012
            parts.append(_block(rng, _sector(7.46, 7.74, ga0, ga1, 4), 0.012, -0.2, ch=0.004, dome=0.0, mats=["ring_groove"]))
            if rng.random() < 0.65:
                bm = bmesh.new()
                s0 = rng.uniform(a0, a0 + (a1 - a0) * 0.3)
                s1 = rng.uniform(a0 + (a1 - a0) * 0.6, a1)
                K2._ann_slab(bm, 7.582, 7.618, s0, s1, -0.05, 0.02, 0, 0.004, 3)
                parts.append(_obj("inlay", bm, ["alloy_worn"]))
    # 안쪽 띠(3.15~3.55, 16마디): 가운데 판 홈(불 가까워 몇 마디만 잿불빛) + 안쪽 가장자리 닳은 합금 테
    M = 16
    for k in range(M):
        a0 = math.tau * k / M + 0.012
        a1 = math.tau * (k + 1) / M - 0.012
        if rng.random() < 0.08:
            continue
        top = rng.uniform(0.035, 0.06)
        tilt = Vector((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012)))
        pts = _chip(_sector(3.15, 3.55, a0, a1, 4), rng, 0.4)
        o = _block(rng, pts, top, tilt=tilt)
        c = sum(pts, Vector((0, 0))) / len(pts)
        live = rng.random() < 0.3
        n = Vector((-tilt.x, -tilt.y, 1.0)).normalized()
        arc = _ring_pts(3.35, a0 + 0.035, a1 - 0.035, 3)
        for p, q in zip(arc, arc[1:]):
            _cut(o, _groove(Vector((p.x, p.y, _top_z(top, tilt, c, p))), Vector((q.x, q.y, _top_z(top, tilt, c, q))), n,
                            0.065 if live else 0.05, 0.02 if live else 0.024, "ring_groove", "rune_groove_glow" if live else None, rng))
        if rng.random() < 0.35:
            q = rng.choice(pts)
            _bite(o, rng, Vector((q.x, q.y, top + 0.02)), rng.uniform(0.1, 0.18))
        parts.append(o)
        if rng.random() < 0.7:
            bm = bmesh.new()
            K2._ann_slab(bm, 3.07, 3.135, a0 + rng.uniform(0, 0.05), a1 - rng.uniform(0, 0.05), -0.05, 0.026, 0, 0.006, 3)
            parts.append(_obj("rim", bm, ["alloy_worn"]))
    # 바퀴살 여덟(3.62~6.65, 폭 0.6, 세 토막): 가운데 판 홈 — 문 쪽 넷은 불에 가까운 첫 토막만 잿불빛
    for k in range(8):
        a = math.tau * k / 8 + rng.uniform(-0.01, 0.01)
        d = Vector((math.cos(a), math.sin(a)))
        t = Vector((-d.y, d.x))
        cardinal = k % 2 == 0
        cuts = [3.62, 4.6 + rng.uniform(-0.2, 0.2), 5.6 + rng.uniform(-0.2, 0.2), 6.65]
        for i in range(3):
            if rng.random() < (0.08 if i == 0 else 0.22):
                q = d * (cuts[i] + cuts[i + 1]) / 2
                for _ in range(rng.randint(2, 4)):
                    qq = q + d * rng.uniform(-0.4, 0.4) + t * rng.uniform(-0.3, 0.3)
                    sz = rng.uniform(0.08, 0.22)
                    chip_spots.append((Vector((qq.x, qq.y, -sz * 0.25)), sz))
                continue
            t0, t1 = cuts[i] + 0.025, cuts[i + 1] - 0.025
            sunk = rng.random() < 0.25
            top = rng.uniform(0.0, 0.02) if sunk else rng.uniform(0.035, 0.06)
            tilt = Vector((rng.uniform(-0.025, 0.025), rng.uniform(-0.025, 0.025))) if sunk else \
                Vector((rng.uniform(-0.01, 0.01), rng.uniform(-0.01, 0.01)))
            hw = 0.3 + rng.uniform(-0.02, 0.02)
            outline = [d * t0 - t * hw, d * (t0 + (t1 - t0) * 0.33) - t * hw, d * (t0 + (t1 - t0) * 0.66) - t * hw, d * t1 - t * hw,
                       d * t1 + t * hw, d * (t0 + (t1 - t0) * 0.66) + t * hw, d * (t0 + (t1 - t0) * 0.33) + t * hw, d * t0 + t * hw]
            pts = _chip(outline, rng, 0.45)
            o = _block(rng, pts, top, tilt=tilt)
            c = sum(pts, Vector((0, 0))) / len(pts)
            if not sunk:
                p0, p1 = d * (t0 + 0.1), d * (t1 - 0.1)
                n = Vector((-tilt.x, -tilt.y, 1.0)).normalized()
                _cut(o, _groove(Vector((p0.x, p0.y, _top_z(top, tilt, c, p0))), Vector((p1.x, p1.y, _top_z(top, tilt, c, p1))), n,
                                0.055, 0.024, "ring_groove", "rune_groove_glow" if (cardinal and i == 0) else None, rng))
            if rng.random() < 0.4:
                q = rng.choice(pts)
                _bite(o, rng, Vector((q.x, q.y, top + 0.02)), rng.uniform(0.1, 0.2))
            parts.append(o)
            for _ in range(rng.randint(1, 2)):
                q = rng.choice(pts)
                q = q + (q - c).normalized() * rng.uniform(0.03, 0.2)
                chip_spots.append((Vector((q.x, q.y, 0.0)), rng.uniform(0.03, 0.07)))
    # 흩어진 부스러기(띠 안팎)
    for _ in range(70):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(3.0, 9.0)
        chip_spots.append((Vector((math.cos(a) * r, math.sin(a) * r, 0.0)), rng.uniform(0.025, 0.07)))
    parts.append(_chips(rng, chip_spots))
    # 흙 더미: 띠 가장자리만 조금(윗면 흙 덮임은 셰이더가 — 큰 흙 원판은 바닥 위 빵처럼 떠 보였다)
    bm = bmesh.new()
    for _ in range(18):
        a = rng.uniform(0, math.tau)
        r = rng.choice((rng.uniform(6.45, 6.75), rng.uniform(8.45, 8.8), rng.uniform(3.0, 3.15)))
        cc = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        rr = rng.uniform(0.22, 0.5)
        rings = R._lathe(bm, [(-0.03, rr), (0.03, rr * 0.78), (rng.uniform(0.06, 0.09), rr * 0.36), (rng.uniform(0.07, 0.1), 0.02)],
                         9, rng.uniform(0.9, 1.9), 1.0, 0)
        rot = Matrix.Rotation(a + math.pi / 2 + rng.uniform(-0.4, 0.4), 4, "Z")
        for ring in rings:
            for v in ring:
                v.co = rot @ v.co + cc
    parts.append(_obj("dirt", bm, ["ruin_dirt"]))
    return _join(parts, "camp_ring")


# ------------------------------------------------------------------ 룬 핵 화톳불

def _shard(rng: random.Random, base: Vector, h: float, w: float, d: float, lean: Vector, yaw: float, carve: bool):
    """땅을 뚫고 나온 고대 석재 조각(깎은 육각 단면, 위로 갈수록 가늘고 머리는 비스듬히 깨짐) + 닳은 합금 깃 +
    불을 보는 면(-y)에 판 홈(꺼진 회로)."""
    sec = [(-w * 0.5, -d * 0.5), (w * 0.5, -d * 0.5), (w * 0.62, 0.0), (w * 0.38, d * 0.5), (-w * 0.38, d * 0.5), (-w * 0.62, 0.0)]
    rot = Matrix.Translation(base) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(lean.y, 4, "X") @ Matrix.Rotation(lean.x, 4, "Y")
    cut_n = Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.2, 0.6), 1.0)).normalized()

    def lvl(z: float, k: float) -> list:
        return [Vector((x * k * rng.uniform(0.97, 1.03), y * k * rng.uniform(0.97, 1.03), z)) for x, y in sec]
    rings = [lvl(-0.25, 1.04), lvl(0.27, 1.0), lvl(h * 0.55, 0.86), lvl(h, 0.7)]
    for v in rings[-1]:
        v.z = h - (cut_n.x * v.x + cut_n.y * v.y) / cut_n.z
    bm = bmesh.new()
    K2._loft(bm, [[rot @ p for p in r] for r in rings], 0)
    o = _obj("shard", bm, ["ring_stone"])
    _uv_block(o, rng)
    for _ in range(rng.randint(1, 2)):   # 깨진 귀
        vz = rng.uniform(0.5, 0.95) * h
        q = rot @ Vector((rng.choice((-1, 1)) * w * 0.5, rng.choice((-1, 1)) * d * 0.45, vz))
        _bite(o, rng, q, rng.uniform(0.1, 0.18))
    if carve:   # 불을 보는 면에 세로 홈 + 가지 하나
        f0 = Vector((0, -d * 0.5, 0))
        a = rot @ (f0 + Vector((0, 0, 0.45)))
        b = rot @ Vector((0, -d * 0.5 * 0.82, h * 0.62))
        n = (rot.to_3x3() @ Vector((0, -1, 0.08))).normalized()
        _cut(o, _groove(a, b, n, 0.05, 0.025, rng=rng))
        mid = a.lerp(b, 0.45)
        side = rot.to_3x3() @ Vector((1, 0, 0))
        _cut(o, _groove(mid, mid + side * w * 0.22 + (b - a).normalized() * 0.12, n, 0.04, 0.02, rng=rng))
    bm = bmesh.new()   # 닳은 합금 깃(낮은 띠, 한쪽이 떨어져 나감)
    band = [[rot @ p for p in lvl(0.22, 1.1)], [rot @ p for p in lvl(0.32, 1.08)]]
    K2._loft(bm, band, 0)
    collar = _obj("collar", bm, ["alloy_worn"])
    q = rot @ Vector((w * 0.55, 0, 0.27))
    _bite(collar, rng, q, 0.22)
    return [o, collar]


def make_hearth(seed: int):
    """룬 핵 화톳불: 판석 단 + 돌 여덟 덩이 받침(바깥 면에 판 띠 홈, 위 가장자리 닳은 합금 테) + 바친 잿불 돌 + 재 +
    금 간 룬 핵(금만 빛남) + 기대 세운 장작 + 둘레 고대 석재 조각 다섯(뒤는 높게, 카메라 쪽은 부러진 밑동). 불꽃은 게임이."""
    rng = random.Random(seed)
    parts = []
    bm = bmesh.new()
    FS, ST, CO, WD, EB, EM, DI = range(7)
    C._paving(bm, rng, 1.5, 2.88, 0.56, FS)
    R._lathe(bm, [(0.0, 1.02), (0.16, 0.98), (0.26, 0.78), (0.3, 0.5), (0.31, 0.0)], 16, 1, 1, DI)   # 재 더미
    # 금 간 룬 핵: 반쯤 묻힌 검은 팔면 결정 + 금 사이 흰 금빛
    r, hz, cz = 0.62, 0.8, 0.18
    tw = Matrix.Rotation(0.3, 4, "Z") @ Matrix.Rotation(0.12, 4, "X")
    P = [tw @ Vector(v) + Vector((0, 0, cz)) for v in ((r, 0, 0), (0, r, 0), (-r, 0, 0), (0, -r, 0), (0, 0, hz), (0, 0, -hz))]
    vs = [bm.verts.new(p) for p in P]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        bm.faces.new((vs[a], vs[b], vs[4])).material_index = ST
        bm.faces.new((vs[b], vs[a], vs[5])).material_index = ST
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        n = (P[a] - P[4]).cross(P[b] - P[4]).normalized()
        if n.z < 0:
            n = -n
        c0 = (P[a] + P[b] + P[4]) / 3
        e0 = P[4].lerp(P[a], 0.25)
        e1 = c0 + (P[b] - P[a]) * rng.uniform(-0.12, 0.12)
        e2 = P[a].lerp(P[b], rng.uniform(0.35, 0.65))
        T._strip(bm, e0, e1, n, 0.035, CO, 0.012)
        T._strip(bm, e1, e2, n, 0.03, CO, 0.012)
    for k in range(8):   # 기대 세운 장작
        a = math.tau * k / 8 + rng.uniform(-0.15, 0.15)
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * rng.uniform(0.78, 0.9) + Vector((0, 0, 0.22))
        top = d * rng.uniform(0.12, 0.2) + Vector((0, 0, rng.uniform(0.95, 1.15)))
        rr = rng.uniform(0.07, 0.095)
        R._tube_line(bm, [base, base.lerp(top, 0.5) + d * 0.04, top], [rr, rr * 0.95, rr * 0.7], 6, WD)
    for _ in range(2):
        a = rng.uniform(0, math.pi)
        d = Vector((math.cos(a), math.sin(a), 0))
        c = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.36))
        R._tube_line(bm, [c - d * 0.55, c + d * 0.55], [0.08, 0.07], 6, WD)
    for _ in range(14):   # 숯
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.55, 0.95)
        K2._rock(bm, rng, Vector((math.cos(a) * rr, math.sin(a) * rr, 0.27)), Vector((0.12, 0.1, 0.06)), EB)
    # 받침 돌 여덟 덩이(1.0~1.42, 높이 0.5): 바친 잿불 돌을 위에
    for k in range(8):
        a0 = math.tau * k / 8 + 0.028
        a1 = math.tau * (k + 1) / 8 - 0.028
        h = 0.5 + rng.uniform(-0.025, 0.025)
        tilt = Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05))) if k == 5 else \
            Vector((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012)))
        for _ in range(rng.randint(1, 3)):
            aa = rng.uniform(a0 + 0.1, a1 - 0.1)
            rr = rng.uniform(1.08, 1.24)
            sz = Vector((rng.uniform(0.07, 0.12), rng.uniform(0.06, 0.1), rng.uniform(0.05, 0.08)))
            K2._rock(bm, rng, Vector((math.cos(aa) * rr, math.sin(aa) * rr, h + sz.z * 0.3)), sz, EM if rng.random() < 0.45 else EB)
        pts = _chip(_sector(1.0, 1.42, a0, a1, 4), rng, 0.5, 0.01, 0.04, 0.1)
        o = _block(rng, pts, h, -0.05, tilt=tilt, ch=rng.uniform(0.03, 0.05))
        am = (a0 + a1) / 2
        out = Vector((math.cos(am), math.sin(am), 0))
        arc = [Vector((math.cos(a0 + 0.07 + (a1 - a0 - 0.14) * i / 3) * 1.425, math.sin(a0 + 0.07 + (a1 - a0 - 0.14) * i / 3) * 1.425, 0.24))
               for i in range(4)]
        # 바깥 면 띠 홈 + 세로 마디: g1.3.84 — 불이 깨운 잿불 룬(시안 n04r 「잿불 룬 제단」의 빛나는 고리) → 여섯 덩이는 홈 바닥이 빛난다.
        # 가운데 불이 '장작불'이 아니라 '룬 횃불'로 읽히게(바이블 3-1). 땅에 놓인 큰 화톳불 모양은 그대로(G-1 「큰 기둥 위 횃불 어색」)
        glow = "rune_groove_glow" if k not in (2, 6) else None
        for p, q in zip(arc, arc[1:]):
            _cut(o, _groove(p, q, Vector(((p + q).x, (p + q).y, 0.0)).normalized(), 0.045, 0.028, "ring_groove", glow, rng))
        pb = out * 1.425 + Vector((0, 0, 0.24))
        _cut(o, _groove(pb, pb + Vector((0, 0, 0.15)), out, 0.04, 0.028, "ring_groove", glow, rng))
        if rng.random() < 0.5:
            q = rng.choice(pts)
            _bite(o, rng, Vector((q.x, q.y, h + 0.02)), rng.uniform(0.1, 0.18))
        parts.append(o)
        if k not in (2, 6):   # 닳은 합금 테(두 마디는 떨어져 나감)
            bt = bmesh.new()
            K2._ann_slab(bt, 1.31, 1.44, a0 + rng.uniform(0.0, 0.06), a1 - rng.uniform(0.0, 0.06), h - 0.08, h + 0.012, 0, 0.008, 3, tilt)
            parts.append(_obj("rim", bt, ["alloy_worn"]))
    parts.insert(0, _obj("hearth", bm, ["flag_stone", "ring_stone", "rt_core", "ruin_wood", "ember_bed", "rune_ember", "ruin_dirt"]))
    _uv_block(parts[0], rng)
    # 둘레 고대 석재 조각 다섯(뒤 = +y가 높고 카메라 쪽 = -y는 부러진 밑동), 바깥으로 기움, 불을 보는 면에 판 홈
    for deg, h, w in ((90, 2.7, 0.62), (38, 1.9, 0.52), (142, 2.05, 0.55), (218, 0.95, 0.5), (322, 0.75, 0.48)):
        a = math.radians(deg + rng.uniform(-4, 4))
        d = Vector((math.cos(a), math.sin(a), 0))
        lean = Vector((0, -math.radians(rng.uniform(12, 18))))
        parts.extend(_shard(rng, d * 1.95, h, w, w * 0.62, lean, a - math.pi / 2, h > 1.0))
    return _join(parts, "camp_hearth")


# ------------------------------------------------------------------ 룬 선돌(스캔 바위를 세우고 판 룬)

def _scan_rock(repo: str, model: str):
    """Poly Haven glTF(1k)를 불러 bmesh 하나로(세계 좌표, UV 그대로). 불러온 물체는 지운다."""
    path = os.path.join(CACHE, repo, model, "1k", f"{model}_1k.gltf")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    bm = bmesh.new()
    for o in new:
        if o.type != "MESH":
            continue
        me = o.data.copy()
        me.transform(o.matrix_world)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    for o in new:
        bpy.data.objects.remove(o)
    return bm


def _stand(bm, height: float, sink: float) -> None:
    """가장 긴 축을 위로, 가장 얇은 축을 앞뒤(y)로 세우고 아래가 넓게, 높이 height, 땅에 sink만큼 묻음."""
    def ext() -> list:
        return [max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts) for i in range(3)]
    e = ext()
    order = sorted(range(3), key=lambda i: e[i])   # 얇은 → 긴
    thin, mid, long_ = order
    # 축 바꾸기: long → z, thin → y, mid → x
    m = Matrix(((0, 0, 0), (0, 0, 0), (0, 0, 0)))
    m[0][mid] = 1.0
    m[1][thin] = 1.0
    m[2][long_] = 1.0
    if m.determinant() < 0:
        m[0][mid] = -1.0
    bmesh.ops.transform(bm, matrix=m.to_4x4(), verts=bm.verts[:])
    zs = [v.co.z for v in bm.verts]
    z0, z1 = min(zs), max(zs)
    lo = [v.co.x for v in bm.verts if v.co.z < z0 + (z1 - z0) * 0.2]
    hi = [v.co.x for v in bm.verts if v.co.z > z1 - (z1 - z0) * 0.2]
    if (max(hi) - min(hi)) > (max(lo) - min(lo)):   # 위가 넓으면 뒤집음(y축으로 180°)
        bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi, 4, "Y"), verts=bm.verts[:])
    k = height / (z1 - z0)
    bmesh.ops.scale(bm, vec=Vector((k, k, k)), verts=bm.verts[:])
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    bmesh.ops.translate(bm, vec=Vector((-(min(xs) + max(xs)) / 2, -(min(ys) + max(ys)) / 2, -min(zs) - sink)), verts=bm.verts[:])


def _menhir(name: str, model: str, mat: str, height: float, sink: float, glow: str | None, seed: int):
    rng = random.Random(seed)
    bm = _scan_rock("polyhaven-models-nature-5", model)
    _stand(bm, height, sink)
    for f in bm.faces:
        f.material_index = 0
    tilt = Matrix.Rotation(math.radians(rng.uniform(-3, 3)), 4, "X") @ Matrix.Rotation(math.radians(rng.uniform(-2.5, 2.5)), 4, "Y")
    bmesh.ops.transform(bm, matrix=tilt, verts=bm.verts[:])
    tree = BVHTree.FromBMesh(bm)
    ymin = min(v.co.y for v in bm.verts)
    zs = [v.co.z for v in bm.verts]
    zt = max(zs)
    o = R._link(name, bm)
    for m in (mat, "menhir_groove", glow or "menhir_groove"):
        o.data.materials.append(R.M[m])
    # 앞면(-y)에 R02 룬(g1.3.84): 고리로 감싼 핵 + 네 꼭짓점 별 + 마름모 끝 + 갈고리 — 홈 바닥만 빛남(glow)
    gz = zt * 0.56
    s = min(0.52, zt * 0.36)
    strokes = [(a, b, (0.065 if glow else 0.045) * wk) for a, b, wk in _r02_strokes(rng)]

    def hit(x: float, z: float):
        r = tree.ray_cast(Vector((x, ymin - 0.5, z)), Vector((0, 1, 0)), 3.0)
        return (r[0], r[1]) if r[0] is not None else (None, None)
    for (x0, z0), (x1, z1), w in strokes:
        n_seg = max(1, int(math.ceil(math.hypot(x1 - x0, z1 - z0) * s / 0.15)))
        for i in range(n_seg):
            ta, tb = i / n_seg, (i + 1) / n_seg
            pa = (x0 + (x1 - x0) * ta, z0 + (z1 - z0) * ta)
            pb = (x0 + (x1 - x0) * tb, z0 + (z1 - z0) * tb)
            ha, na = hit(pa[0] * s, gz + pa[1] * s)
            hb, nb = hit(pb[0] * s, gz + pb[1] * s)
            if ha is None or hb is None:
                continue
            n = (na + nb).normalized()
            if n.y > -0.3:   # 앞면이 아니면 건너뜀
                continue
            _cut(o, _groove(ha, hb, n, w, 0.032, "menhir_groove", glow or "menhir_groove", rng))
    return o


def make_menhir(seed: int):
    """룬 선돌 A(rock_09: 검은 판 모양 바위, 높이 1.65m) — R02 룬 홈에 잿불빛(심연 제단에선 MapView가 자줏빛으로 바꿈)."""
    return _menhir("rune_menhir", "rock_09", "menhir_rock", 1.65, 0.14, "rune_groove_glow", seed)


def make_menhir_b(seed: int):
    """룬 선돌 B(rock_07: 굵은 기둥 바위, 높이 1.85m) — R02 룬 홈에 고대 청록(g1.3.84: 예전엔 꺼진 홈만이라 안 읽혔다)."""
    return _menhir("rune_menhir_b", "rock_07", "menhir_rock_b", 1.85, 0.16, "rune_groove_teal", seed)


# ------------------------------------------------------------------

def makers(ruins_kit, camp_kit, camp_kit2, runetech_kit, out_dir: str) -> dict:
    global R, C, K2, T, CACHE
    R, C, K2, T = ruins_kit, camp_kit, camp_kit2, runetech_kit
    CACHE = os.path.dirname(os.path.abspath(out_dir))
    for name, (col, metal, rough) in MATS.items():
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (*col, 1.0), metal, rough)
    return {
        "camp_ring": lambda: make_ring(301),
        "camp_hearth": lambda: make_hearth(302),
        "rune_menhir": lambda: make_menhir(303),
        "rune_menhir_b": lambda: make_menhir_b(304),
    }
