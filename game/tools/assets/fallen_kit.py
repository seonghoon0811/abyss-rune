"""무너진 나라·고대 문명의 큰 것(g1.3.262, 들판 풍경) — ruins_kit.py가 불러 makers()에 더한다.

왜: 성훈 님 12-21 16:03 「중세시대 느낌이 아니라고 몇 번을 말하냐」. 들판에서 가장 큰 것이던 「무너진 성」(castle_kit.giant_keep,
g1.3.95 시안 a05)은 네모 탑·성가퀴·뾰족 아치 = 유럽 중세 성이었다(시대 양식 기준서 2장 「쓰지 않는 것」).
시대 양식 기준서 v1(concept-5k/시대-양식-기준서-v1.md)의 세 시대를 들판의 큰 것으로 옮긴다.
  - 무너진 나라들(100~700년): 지금보다 정돈된 석재 · 큰 등탑 · 계단식 고리 테라스 · 빈 일식 고리를 올린 탑 · 「성채·성벽 → 고리 담·보루
    (합금 늑골로 버틴 검은 돌)」.
  - 고대 룬 공학 문명: 이음매 없는 검은 석재 · 정체 모를 흰빛 합금 · 정밀한 기하 · 사람 것의 5~20배. 무너진 나라는 그 기단 위에 지었다.

- fallen_bastion: 무너진 나라의 등탑 보루(giant_keep 자리 = 발자국 26 × 8.6m 그대로). 앞(남)으로 볼록한 고리 담 두 단(계단식) —
  아랫단 7.2m(밑 1.3m는 고대의 이음매 없는 검은 기단, 가운데 둥근 문과 그 위 잃은 해 원반, 일식 고리 메달 띠, 흰빛 합금 늑골 다섯이 담을
  받침, 서쪽 3분의 1은 무너져 돌 비탈), 윗단은 3m 물러나 12.5m. 뒤에 꺼진 등탑(22m, 합금 띠 · 꺼진 등 우리) + 꼭대기 빈 일식 고리(한쪽
  부서져 테라스에 떨어짐).
  게임 카메라(55° 내려다봄, 거리 18~22m)는 담 앞 7m 안팎까지만 비친다 → 아랫단 앞면에 공을 들이고, 위는 실루엣만(돌 상자·회전체).
좌표: 블렌더 Z 위, 앞 = -y(남쪽 — 마당·카메라 쪽), 원점 = 발자국 가운데 바닥.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector  # noqa: E402

R = C = K2 = CK = TK = None
TAU = math.tau

# 재질: town_kit.MATS 순서를 그대로 쓰되 0번만 keep_block(성 돌 = 통돌 + 흐린 하늘빛 채움) → town_kit·castle_kit 도구가 같은 번호로 맞음
BL, FL, DK, SL, WD, RB, DB, PL, IR, GL, SO, GD, DT, AS, GY, RP, WT, HS = range(18)
AB, LP, AP, BS, CD, AC, HD = range(18, 25)
AA, AV = 25, 26   # 고대 흰빛 합금(ancient_alloy) · 아주 희미하게 남은 회로 빛(anc_vein)
MATS = None


def _finish(name: str, bm, uv: float = 0.7):
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if not f.tag])
    o = R._link(name, bm)
    for m in MATS:
        o.data.materials.append(R.M[m])
    R._cube_uv(o, uv)
    return o


def _arc_pt(cc: Vector, r: float, th: float, z: float = 0.0) -> Vector:
    """고리 담 위 점: 가운데 cc(뒤쪽), 반지름 r, 각 th(0 = 정남, + = 동쪽)."""
    return Vector((cc.x + r * math.sin(th), cc.y - r * math.cos(th), z))


def _ann(bm, cc: Vector, r0: float, r1: float, t0: float, t1: float, z0: float, z1: float, mat: int, ch: float = 0.03,
         steps: int = 3) -> None:
    """고리 마디 판(가운데 cc, 각 t0~t1 = _arc_pt 기준)."""
    before = set(bm.verts)
    K2._ann_slab(bm, r0, r1, t0 - math.pi / 2, t1 - math.pi / 2, z0, z1, mat, ch, steps)
    TK._xf_new(bm, before, Matrix.Translation((cc.x, cc.y, 0)))


def _rib(bm, foot: Vector, top: Vector, out: Vector, w: float, d: float, mat: int, n: int = 9, sag: float = 0.0) -> None:
    """굽은 늑골(사분 타원): foot(땅) → top(담 위), out = 담 바깥 방향(수평 단위). 단면 w(옆) × d(앞뒤)."""
    side = Vector((0, 0, 1)).cross(out).normalized()
    rings = []
    for k in range(n + 1):
        t = k / n
        a = t * math.pi / 2
        p = Vector((top.x + (foot.x - top.x) * math.cos(a), top.y + (foot.y - top.y) * math.cos(a),
                    foot.z + (top.z - foot.z) * math.sin(a) - sag * math.sin(2 * a)))
        tang = Vector((-(foot.x - top.x) * math.sin(a), -(foot.y - top.y) * math.sin(a), (top.z - foot.z) * math.cos(a))).normalized()
        nn = side.cross(tang).normalized()
        ww = w * (1.15 - 0.3 * t)
        dd = d * (1.2 - 0.35 * t)
        rings.append([p + side * sx * ww / 2 + nn * sy * dd / 2 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    K2._loft(bm, rings, mat)


def _medallion(bm, c: Vector, nrm: Vector, r: float) -> None:
    """일식 고리 메달(담에 박은 검은 원반 + 흰빛 합금 테 + 비켜 앉은 더 검은 해)."""
    nrm = nrm.normalized()
    x = Vector((0, 0, 1)).cross(nrm).normalized()
    y = nrm.cross(x).normalized()
    TK._disc(bm, c + nrm * 0.04, nrm, r * 0.76, 0.08, BS)
    TK._ring(bm, c + nrm * 0.07, x, y, r * 0.88, r * 0.2, 0.08, 18, AA)
    TK._disc(bm, c + nrm * 0.085 + (x * 0.12 - y * 0.1) * r, nrm, r * 0.58, 0.012, CD)


def make_fallen_bastion(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    cc = Vector((0.0, 19.2, 0.0))     # 고리 가운데(뒤쪽 19m) — 앞 볼록 4m(현 26m)
    R1, th1, H1, P = 23.1, 1.7, 7.2, 1.3   # 아랫단 바깥 반지름 · 두께 · 높이 · 고대 기단 높이
    R2, th2, H2 = 20.0, 1.4, 12.5
    t_lo, t_hi = -0.6, 0.6
    gate_t = -0.06
    rm1 = R1 - th1 / 2

    def lower_top(t: float) -> float:   # 서쪽 3분의 1이 무너짐(돌 비탈), 동쪽 끝은 조금 깨짐
        if t < -0.3:
            k = min(1.0, (-0.3 - t) / 0.12)
            return H1 - k * (H1 - 2.4 - 1.4 * abs(math.sin(t * 37.0)))
        if t > 0.5:
            return H1 - (t - 0.5) * 18.0
        return H1

    # --- 1. 고대 기단(이음매 없는 검은 석재, 칼로 자른 면): 담보다 0.45m 앞으로 나온 띠 · 마디 5m · 가는 꺼진 회로 홈 둘
    n_seg = 9
    for k in range(n_seg):
        t0 = t_lo - 0.02 + (t_hi - t_lo + 0.04) * k / n_seg
        t1 = t_lo - 0.02 + (t_hi - t_lo + 0.04) * (k + 1) / n_seg
        tm = (t0 + t1) / 2
        if abs(tm - gate_t) < 0.045:
            continue
        top = P if lower_top(tm) > 3.0 else P - rng.uniform(0.1, 0.5)
        _ann(bm, cc, R1 - th1 - 0.3, R1 + 0.45, t0 + 0.002, t1 - 0.002, -0.3, top, BS, 0.02, 4)
        for zg in (0.42, 0.92):   # 앞면 가는 홈(꺼진 회로) — 두 마디의 아래 홈만 아주 희미하게 아직 빛남(고대 것이 아직 살아 있나)
            if zg < top - 0.15:
                live = zg < 0.5 and k in (3, 6)
                _ann(bm, cc, R1 + 0.44, R1 + 0.47, t0 + 0.01, t1 - 0.01, zg - 0.025, zg + 0.025, AV if live else CD, 0.0, 3)
        if k % 2 == 0 and top > 1.0:   # 마디마다 세로로 꺾여 내려오는 홈 + 둥근 마디
            p = _arc_pt(cc, R1 + 0.46, tm + 0.02, 0.0)
            nrm = Vector((math.sin(tm), -math.cos(tm), 0))
            C._box(bm, p + Vector((0, 0, 0.67)), (0.05, 0.03, 0.5), TK._basis(Vector((math.cos(tm), math.sin(tm), 0)), nrm), CD)
            TK._disc(bm, p + Vector((0, 0, 0.42)) + nrm * 0.01, nrm, 0.07, 0.03, CD, 10)
    # 문 아래 문턱(기단 높이까지 고대 판으로 된 비탈 계단)
    for i in range(3):
        _ann(bm, cc, R1 - th1 + 0.1, R1 + 0.62 - i * 0.28, gate_t - 0.045, gate_t + 0.045, -0.2, 0.35 + i * 0.36, BS, 0.03, 2)

    # --- 2. 아랫단 고리 담(정돈된 큰 돌, 줄 0.62m): 곧은 마디 14개로 이어 쌓음(마디 끝을 0.15m 겹쳐 틈 없음)
    O = CK.Opening
    n_w = 14
    for k in range(n_w):
        t0 = t_lo + (t_hi - t_lo) * k / n_w
        t1 = t_lo + (t_hi - t_lo) * (k + 1) / n_w
        p0 = _arc_pt(cc, rm1, t0)
        p1 = _arc_pt(cc, rm1, t1)
        d = (p1 - p0).normalized()
        p0e, p1e = p0 - d * 0.15, p1 + d * 0.15
        L = (p1e - p0e).length
        holes = []
        if t0 - 0.02 < gate_t < t1 + 0.02:
            tc = (gate_t - t0) / (t1 - t0) * (p1 - p0).length + 0.15
            holes.append(O("round", tc, 3.4, P, P + 1.9, ring=0.5))
        for wt in (0.22, 0.4):   # 둥근 작은 창(속 어둠)
            if t0 < wt < t1:
                tc = (wt - t0) / (t1 - t0) * (p1 - p0).length + 0.15
                holes.append(O("round", tc, 0.9, 4.7, 5.15, ring=0.3))

        def top(s, t0=t0, t1=t1, L=L):
            return lower_top(t0 + (t1 - t0) * max(0.0, min(1.0, (s - 0.15) / max(0.1, L - 0.3))))
        # castle_kit._wall: nrm = 오른쪽 = 앞(-y 쪽) — 서 → 동으로 그리면 바깥이 앞
        CK._wall(bm, rng, (p0e.x, p0e.y), (p1e.x, p1e.y), th1, P - 0.05, H1, holes=holes, top=top, course=0.62, ln=(0.9, 1.9))
        if top(L / 2) > H1 - 0.2:   # 꼭대기 갓돌(밖으로 0.18) — 성가퀴 없음
            CK._band(bm, rng, (p0e.x, p0e.y), (p1e.x, p1e.y), H1, th1 + 0.36, out=0.1, h=0.3)
        if top(L / 2) > 4.6:   # 띠(검은 고대 석재를 다시 쓴 줄 — 일식 메달을 박음)
            CK._wall(bm, rng, (p0e.x, p0e.y), (p1e.x, p1e.y), th1 + 0.16, 3.95, 4.35, course=0.4, ln=(1.6, 2.6), out=0.08, mat=BS)
    for k in range(7):   # 메달(4m 간격, 문 위는 잃은 해 원반이 따로)
        t = t_lo + 0.08 + (t_hi - t_lo - 0.16) * k / 6
        if abs(t - gate_t) < 0.06 or lower_top(t) < 4.6:
            continue
        nrm = Vector((math.sin(t), -math.cos(t), 0))
        _medallion(bm, _arc_pt(cc, R1 + 0.1, t, 4.15), nrm, 0.42)
    # 문 위 잃은 해 원반(큰 것) + 문 속 어둠과 무너져 막힌 돌
    gn = Vector((math.sin(gate_t), -math.cos(gate_t), 0))
    gx = Vector((math.cos(gate_t), math.sin(gate_t), 0))
    _medallion(bm, _arc_pt(cc, R1 + 0.06, gate_t, 5.75), gn, 0.85)
    gin = _arc_pt(cc, rm1, gate_t)
    for i in range(7):
        CK._stone(bm, rng, gin + gx * rng.uniform(-1.2, 1.2) + gn * rng.uniform(-0.6, 0.2) + Vector((0, 0, P + 0.3 + i * 0.22)),
                  (rng.uniform(0.6, 1.1), rng.uniform(0.5, 0.8), rng.uniform(0.35, 0.55)), Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "Z"), RB)
    # 담에 붙은 꺼진 등(쇠 받침 + 어두운 유리): 문 양옆·동쪽
    for t in (gate_t - 0.11, gate_t + 0.11, 0.33):
        nrm = Vector((math.sin(t), -math.cos(t), 0))
        p = _arc_pt(cc, R1 + 0.02, t, 3.3)
        TK._beam(bm, p, p + nrm * 0.5, 0.07, 0.07, IR)
        C._lantern(bm, p + nrm * 0.5 - Vector((0, 0, 0.34)), IR, GL, 1.0)

    # --- 3. 흰빛 합금 늑골 넷(무너진 나라가 고대 합금 들보를 주워 담을 받침) + 검은 받침돌. 서쪽 것은 부러져 쓰러짐.
    # 담이 가장 앞으로 나온 가운데는 걷는 곳과 맞닿아(발자국 앞 끝 -4.3m) 늑골은 물러난 양 날개에만 — 발이 걷는 곳에 들어오지 않게
    for t, broken, reach in ((-0.47, True, 2.3), (-0.37, False, 1.9), (0.36, False, 1.9), (0.5, False, 2.6)):
        if broken:
            p = _arc_pt(cc, R1 + reach, t)
            before = set(bm.verts)
            _rib(bm, Vector((0, 0, 0.0)), Vector((0, -3.9, 1.0)), Vector((0, -1, 0)), 0.42, 0.6, AA, 6)
            TK._xf_new(bm, before, Matrix.Translation(p + Vector((0, 0, 0.05))) @ Matrix.Rotation(t + 0.9, 4, "Z") @ Matrix.Rotation(0.12, 4, "X"))
            C._blk(bm, rng, p - Vector((0, 0, 0.1)), (1.1, 1.0, 0.7), Matrix.Rotation(t, 4, "Z"), BS)
            continue
        out = Vector((math.sin(t), -math.cos(t), 0))
        foot = _arc_pt(cc, R1 + reach, t, 0.55)
        top = _arc_pt(cc, R1 + 0.05, t, lower_top(t) - 0.35)
        _rib(bm, foot, top, out, 0.4, 0.62, AA, 10, sag=0.25)
        C._blk(bm, rng, _arc_pt(cc, R1 + reach + 0.05, t, 0.25), (1.15, 1.15, 0.8), Matrix.Rotation(t, 4, "Z"), BS)
        # 늑골 위 고정 테(검은 고리) · 담에 박힌 끝
        tc = _arc_pt(cc, R1 + 0.25, t, lower_top(t) - 0.6)
        C._box(bm, tc, (0.62, 0.55, 0.25), Matrix.Rotation(t, 4, "Z"), BS, 0.02)
        mid = _arc_pt(cc, R1 + reach * 0.57, t, 3.0)
        C._box(bm, mid, (0.55, 0.5, 0.16), Matrix.Rotation(t, 4, "Z") @ Matrix.Rotation(-0.75, 4, "X"), BS, 0.02)

    # --- 4. 무너진 서쪽: 앞으로 쏟아진 돌 비탈 + 고대 기단 조각 + 발자국 앞 모서리 채움(빈 땅이 막혀 보이지 않게)
    def r_max(t: float, pad: float) -> float:   # 발자국 앞 끝(블렌더 y -4.3)을 넘지 않는 반지름
        return (cc.y + 4.3) / math.cos(t) - pad

    for i in range(46):
        t = rng.uniform(-0.62, -0.3)
        rr = min(R1 + rng.uniform(-0.5, 4.2), r_max(t, 0.8))
        z = max(0.0, 2.2 - (rr - R1) * 0.55) * rng.uniform(0.3, 1.0)
        CK._stone(bm, rng, _arc_pt(cc, rr, t, z + 0.25), (rng.uniform(0.7, 1.5), rng.uniform(0.5, 0.9), rng.uniform(0.4, 0.62)),
                  Matrix.Rotation(rng.uniform(0, TAU), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 4, "X"), BL)
    for i in range(14):
        t = rng.uniform(-0.6, -0.32)
        R._rock(bm, rng, _arc_pt(cc, min(R1 + rng.uniform(0.5, 4.0), r_max(t, 0.7)), t, 0.1), Vector((rng.uniform(0.6, 1.2),) * 3), Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    for side, t in ((-1, -0.56), (1, 0.58)):   # 앞 모서리: 기단에서 떨어진 고대 판 덩이(정밀한 모서리 — 사람 돌과 다름)
        for j in range(3):
            p = _arc_pt(cc, min(R1 + 1.4 + j * 1.3, r_max(t, 1.4)), t - side * j * 0.05, 0.0)
            C._box(bm, p + Vector((0, 0, 0.35 - j * 0.08)), (rng.uniform(1.6, 2.6), rng.uniform(1.0, 1.4), 0.75 - j * 0.12),
                   Matrix.Rotation(t + rng.uniform(-0.5, 0.5), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.12, 0.12), 4, "X"), BS, 0.02)
    for i in range(18):   # 동쪽 앞 모서리 · 문 앞 잔돌
        t = rng.choice([rng.uniform(0.48, 0.6), gate_t + rng.uniform(-0.07, 0.07)])
        R._rock(bm, rng, _arc_pt(cc, min(R1 + rng.uniform(0.6, 2.8), r_max(t, 0.45)), t, 0.05), Vector((rng.uniform(0.3, 0.6),) * 3), Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))

    # --- 5. 테라스(아랫단 위 판석 — 위에서만 보임) + 윗단 고리 담(3m 물러남, 서쪽은 없음)
    for k in range(10):
        t0 = -0.3 + 0.9 * k / 10
        t1 = -0.3 + 0.9 * (k + 1) / 10
        if lower_top((t0 + t1) / 2) < H1 - 0.3:
            continue
        _ann(bm, cc, R2 - 0.1, R1 - th1 + 0.05, t0, t1, H1 - 0.35, H1 - 0.12, FL, 0.03, 2)
    for k in range(8):
        t0 = -0.22 + 0.78 * k / 8
        t1 = -0.22 + 0.78 * (k + 1) / 8
        p0 = _arc_pt(cc, R2 - th2 / 2, t0)
        p1 = _arc_pt(cc, R2 - th2 / 2, t1)
        d = (p1 - p0).normalized()
        p0e, p1e = p0 - d * 0.12, p1 + d * 0.12

        def top2(s, k=k):
            base = H2 if k > 0 else H2 - 3.5 * (1 - s / 4.0)
            return base - (2.6 if k == 7 else 0.0) * min(1.0, s / 3.0)
        holes = [O("round", (p1e - p0e).length / 2, 1.1, H1 + 2.0, H1 + 2.6, ring=0.32)] if k % 2 == 1 else []
        CK._wall(bm, rng, (p0e.x, p0e.y), (p1e.x, p1e.y), th2, H1 - 0.3, H2, holes=holes, top=top2, course=0.7, ln=(1.2, 2.2))

    # --- 6. 꺼진 등탑(뒤, 22m): 돌 원통 · 합금 띠 · 꺼진 등 우리(합금 늑골 여섯 + 어두운 결정) · 꼭대기 빈 일식 고리(한쪽 부서짐)
    tp = _arc_pt(cc, 17.4, 0.2)
    before = set(bm.verts)
    R._lathe(bm, [(H1 - 0.5, 2.75), (12.0, 2.6), (17.0, 2.45), (20.0, 2.3), (20.4, 2.6), (20.8, 2.6)], 16, 1, 1, BL)
    for zb in (12.5, 16.5):
        R._lathe(bm, [(zb, 2.62), (zb + 0.45, 2.62)], 16, 1, 1, AA)
    R._lathe(bm, [(20.8, 1.1), (21.0, 1.0), (23.2, 0.85)], 8, 1, 1, GL)        # 꺼진 등 결정(어두운 유리)
    R._lathe(bm, [(23.6, 1.7), (23.9, 1.6), (24.3, 0.6), (24.6, 0.3)], 12, 1, 1, BS)   # 덮개
    TK._xf_new(bm, before, Matrix.Translation((tp.x, tp.y, 0)))
    for k in range(6):
        a = TAU * k / 6 + 0.2
        o = Vector((math.cos(a), math.sin(a), 0))
        f = Vector((tp.x, tp.y, 0)) + o * 2.35 + Vector((0, 0, 20.8))
        t2 = Vector((tp.x, tp.y, 0)) + o * 1.5 + Vector((0, 0, 23.7))
        _rib(bm, f, t2, o, 0.2, 0.26, AA, 5)
    rc = Vector((tp.x, tp.y, 27.4))
    ring_skip = {k for k in range(24) if 13 <= k <= 19}   # 서쪽 위가 부서짐
    TK._ring(bm, rc, Vector((1, 0, 0)), Vector((0, 0, 1)), 2.9, 0.55, 0.7, 24, BS, skip=ring_skip)
    TK._ring(bm, rc + Vector((0, -0.38, 0)), Vector((1, 0, 0)), Vector((0, 0, 1)), 3.2, 0.12, 0.08, 24, AA, skip=ring_skip)
    C._box(bm, Vector((tp.x, tp.y, 24.9)), (0.8, 0.8, 0.9), Matrix.Identity(4), BS, 0.03)   # 고리 받침
    # 떨어진 고리 조각(테라스 서쪽 위에 걸림) — 부서진 쪽이 어디로 갔는지 보이게
    fp = _arc_pt(cc, R1 - 3.0, -0.12, H1 - 0.1)
    before = set(bm.verts)
    TK._ring(bm, Vector((0, 0, 0)), Vector((1, 0, 0)), Vector((0, 1, 0)), 2.9, 0.55, 0.7, 24, BS, skip={k for k in range(24) if not 13 <= k <= 18})
    TK._xf_new(bm, before, Matrix.Translation(fp + Vector((2.2, -1.0, 0.35))) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(0.18, 4, "X"))

    return _finish("fallen_bastion", bm)


# ------------------------------------------------------------------ 고대 문명 잔해(들판 가장자리, 사람 것의 5~20배)

def _groove_line(bm, a: Vector, b: Vector, nrm: Vector, mat: int, w: float = 0.06) -> None:
    """면 위 곧은 홈 한 줄(a → b, nrm = 면 바깥)."""
    d = b - a
    if d.length < 0.05:
        return
    C._box(bm, (a + b) / 2 + nrm * 0.01, (d.length + w, w, 0.03), TK._basis(d, nrm), mat)


def make_anc_ring(seed: int):
    """땅에 묻힌 고대 고리(지름 18m 고리의 위쪽 호만 땅 위 7m): 검은 석재 몸 + 안팎 흰빛 합금 테 + 앞면 정밀한 회로 홈(꺼짐, 한 줄만 희미하게).
    한 마디가 부러져 앞에 누움. 고리 면이 앞(-y)을 본다 — 게임에선 걷는 곳을 보게 놓는다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    Ro, Ri, D, zc = 9.0, 7.3, 2.2, -2.0
    n = 30
    gap = {18, 19, 20, 21}
    for k in range(n):
        a0 = math.radians(4 + 172 * k / n)
        a1 = math.radians(4 + 172 * (k + 1) / n)
        if k in gap:
            continue
        am = (a0 + a1) / 2
        q = [Vector((math.cos(a) * r, 0, zc + math.sin(a) * r)) for a, r in ((a0, Ri), (a1, Ri), (a1, Ro), (a0, Ro))]
        rings = [[p + Vector((0, y, 0)) for p in q] for y in (-D / 2, D / 2)]
        K2._loft(bm, rings, BS)
        # 안팎 테(흰빛 합금 띠 — 앞뒤로 조금 튀어나옴)
        for r_in, r_out in ((Ri - 0.08, Ri + 0.22), (Ro - 0.22, Ro + 0.08)):
            q2 = [Vector((math.cos(a) * r, 0, zc + math.sin(a) * r)) for a, r in ((a0, r_in), (a1, r_in), (a1, r_out), (a0, r_out))]
            K2._loft(bm, [[p + Vector((0, y, 0)) for p in q2] for y in (-D / 2 - 0.06, D / 2 + 0.06)], AA)
        # 앞면 회로 홈: 고리를 따라 가는 줄 + 마디마다 안쪽으로 꺾이는 짧은 줄
        rm = (Ri + Ro) / 2 + (0.25 if k % 2 else -0.25)
        pa = Vector((math.cos(a0) * rm, -D / 2 - 0.02, zc + math.sin(a0) * rm))
        pb = Vector((math.cos(a1) * rm, -D / 2 - 0.02, zc + math.sin(a1) * rm))
        _groove_line(bm, pa, pb, Vector((0, -1, 0)), AV if k in (8, 9, 10) else CD)
        if k % 3 == 0:
            pc = Vector((math.cos(am) * (Ri + 0.3), -D / 2 - 0.02, zc + math.sin(am) * (Ri + 0.3)))
            pd = Vector((math.cos(am) * rm, -D / 2 - 0.02, zc + math.sin(am) * rm))
            _groove_line(bm, pc, pd, Vector((0, -1, 0)), CD)
            TK._disc(bm, pc + Vector((0, -0.01, 0)), Vector((0, -1, 0)), 0.16, 0.04, CD, 10)
    # 부러진 마디(앞 땅에 비스듬히 누움 — 호 모양 그대로) + 깨진 조각
    before = set(bm.verts)
    a0, a1 = math.radians(4 + 172 * 18 / n), math.radians(4 + 172 * 21 / n)
    am = (a0 + a1) / 2
    cen = Vector((math.cos(am) * (Ri + Ro) / 2, 0, math.sin(am) * (Ri + Ro) / 2))
    rings = []
    for j in range(8):
        a = a0 + (a1 - a0) * j / 7
        q = [Vector((math.cos(a) * rr, y, math.sin(a) * rr)) - cen for rr, y in ((Ri, -D / 2), (Ro, -D / 2), (Ro, D / 2), (Ri, D / 2))]
        rings.append(q)
    K2._loft(bm, rings, BS)
    for j in range(5):   # 떨어진 마디의 흰빛 테
        a = a0 + (a1 - a0) * (j + 0.5) / 5
        C._box(bm, Vector((math.cos(a) * (Ro - 0.05), 0, math.sin(a) * (Ro - 0.05))) - cen, (0.3, D + 0.12, (a1 - a0) / 5 * Ro + 0.02),
               Matrix.Rotation(-a, 4, "Y"), AA)
    TK._xf_new(bm, before, Matrix.Translation((-3.6, -4.2, 0.85)) @ Matrix.Rotation(1.5, 4, "X") @ Matrix.Rotation(0.45, 4, "Z"))
    for i in range(9):
        R._rock(bm, rng, Vector((rng.uniform(-6, 2), rng.uniform(-3.5, -1.2), 0.05)), Vector((rng.uniform(0.3, 0.7),) * 3),
                Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    # 고리 밑동이 땅에 묻힌 자리: 들린 흙·돌 테
    for sx in (-1, 1):
        for i in range(5):
            R._rock(bm, rng, Vector((sx * (Ro - 0.4 + rng.uniform(-1.2, 1.2)), rng.uniform(-1.6, 1.6), 0.0)),
                    Vector((rng.uniform(0.5, 1.0), rng.uniform(0.5, 1.0), rng.uniform(0.35, 0.6))), Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    return _finish("anc_ring", bm)


def make_anc_pylon(seed: int):
    """쓰러진 고대 기둥(네모 단면 1.5m, 본디 13m): 밑동 3m가 서 있고, 나머지는 두 동강 나 누움. 면마다 정밀한 홈, 끝마다 흰빛 합금 덮개."""
    rng = random.Random(seed)
    bm = bmesh.new()
    W = 1.5

    def column(z0: float, z1: float, xf: Matrix, cap0: bool, cap1: bool, live: bool) -> None:
        before = set(bm.verts)
        C._box(bm, (0, 0, (z0 + z1) / 2), (W, W, z1 - z0), Matrix.Identity(4), BS, 0.03)
        for zc, on in ((z0 + 0.25, cap0), (z1 - 0.25, cap1)):
            if on:
                C._box(bm, (0, 0, zc), (W + 0.12, W + 0.12, 0.5), Matrix.Identity(4), AA, 0.02)
        for face in range(4):   # 네 면: 세로 홈 둘 + 가로 홈 마디
            nrm = Vector(((1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0))[face])
            u = Vector((0, 0, 1)).cross(nrm)
            o = nrm * (W / 2)
            for x in (-0.38, 0.32):
                _groove_line(bm, o + u * x + Vector((0, 0, z0 + 0.6)), o + u * x + Vector((0, 0, z1 - 0.6)), nrm,
                             AV if (live and face == 3 and x < 0) else CD, 0.05)
            zz = z0 + 0.6
            while zz < z1 - 1.0:
                zz += rng.uniform(1.2, 2.0)
                _groove_line(bm, o + u * -0.38 + Vector((0, 0, zz)), o + u * 0.32 + Vector((0, 0, zz)), nrm, CD, 0.05)
        TK._xf_new(bm, before, xf)
    column(-0.6, 3.1, Matrix.Translation((0, 0, 0)), True, False, True)                                     # 선 밑동(위는 깨짐)
    column(0.0, 4.6, Matrix.Translation((0.4, -3.6, 0.72)) @ Matrix.Rotation(-math.pi / 2 + 0.08, 4, "X") @ Matrix.Rotation(0.12, 4, "Y"), False, False, False)
    column(0.0, 5.0, Matrix.Translation((1.5, -8.9, 0.55)) @ Matrix.Rotation(-math.pi / 2 - 0.05, 4, "X") @ Matrix.Rotation(-0.2, 4, "Y") @ Matrix.Rotation(0.15, 4, "Z"), False, True, False)
    for i in range(12):   # 깨진 조각
        R._rock(bm, rng, Vector((rng.uniform(-1.6, 2.6), rng.uniform(-9.5, 1.2), 0.0)), Vector((rng.uniform(0.25, 0.6),) * 3),
                Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    return _finish("anc_pylon", bm)


def make_anc_conduit(seed: int):
    """땅 위로 솟았다 다시 들어가는 고대 도관(지름 2m, 길이 15m): 검은 석재 껍질 마디 + 2.5m마다 흰빛 합금 고리.
    가운데 한 마디는 깨져 속(어둠)이 보이고, 등줄기 홈 한 줄은 아주 희미하게 빛난다."""
    rng = random.Random(seed)
    bm = bmesh.new()
    r, L, n = 1.0, 15.0, 12
    sides = 12

    def ctr(t: float) -> Vector:
        x = -L / 2 + L * t
        return Vector((x, 0, -1.25 + 2.25 * math.sin(math.pi * t)))

    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        if k == 6:
            continue
        rings = []
        for t in (t0 + 0.004, t1 - 0.004):
            c = ctr(t)
            tg = (ctr(min(1, t + 0.01)) - ctr(max(0, t - 0.01))).normalized()
            side = Vector((0, 1, 0))
            up = tg.cross(side).normalized() * -1
            rings.append([c + (side * math.cos(TAU * j / sides) + up * math.sin(TAU * j / sides)) * r for j in range(sides)])
        K2._loft(bm, rings, BS)
        if k % 2 == 0:   # 합금 고리
            t = t0
            c = ctr(t)
            tg = (ctr(min(1, t + 0.01)) - ctr(max(0, t - 0.01))).normalized()
            side = Vector((0, 1, 0))
            up = tg.cross(side).normalized() * -1
            ring_pts = [[c + tg * dz + (side * math.cos(TAU * j / sides) + up * math.sin(TAU * j / sides)) * (r + 0.1) for j in range(sides)]
                        for dz in (-0.18, 0.18)]
            K2._loft(bm, ring_pts, AA)
        # 등줄기 홈(위쪽)
        a, b = ctr(t0) + Vector((0, 0, r + 0.005)), ctr(t1) + Vector((0, 0, r + 0.005))
        _groove_line(bm, a, b, Vector((0, 0, 1)), AV if 3 <= k <= 5 else CD, 0.08)
    # 깨진 마디: 껍질 아래 반쪽만 + 속 어둠 + 떨어진 껍질 조각
    c = ctr(6.5 / 12)
    before = set(bm.verts)
    R._lathe(bm, [(-L / n / 2, r * 0.92), (L / n / 2, r * 0.92)], sides, 1, 1, DK)
    TK._xf_new(bm, before, Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    for i in range(4):
        a = rng.uniform(0.2, 2.9)
        C._box(bm, c + Vector((rng.uniform(-0.6, 0.6), math.cos(a) * 1.6, -0.9 + rng.uniform(0, 0.3))), (1.1, 0.7, 0.12),
               Matrix.Rotation(rng.uniform(0, TAU), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"), BS, 0.02)
    for i in range(10):
        R._rock(bm, rng, Vector((rng.uniform(-L / 2 - 1, L / 2 + 1), rng.uniform(-1.8, 1.8), -0.1)), Vector((rng.uniform(0.3, 0.7),) * 3),
                Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    return _finish("anc_conduit", bm)


def _tusk(bm, p0: Vector, p1: Vector, p2: Vector, w0: float, w1: float, mat: int, n: int = 12) -> list:
    """2차 베지어(p0 → p1 → p2)를 따라 가늘어지는 네모 단면 뿔(늑골·엄니). 단면 가로 w, 세로 1.3w. 마디 가운데 점들을 돌려줌."""
    rings, mids = [], []
    for k in range(n + 1):
        t = k / n
        p = p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t
        tg = ((p1 - p0) * 2 * (1 - t) + (p2 - p1) * 2 * t).normalized()
        side = tg.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        nn = side.cross(tg).normalized()
        w = w0 + (w1 - w0) * t ** 1.3
        d = w * 1.3
        rings.append([p + side * sx * w / 2 + nn * sy * d / 2 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        mids.append((p, side, nn, w, d))
    K2._loft(bm, rings, mat)
    return mids


def make_anc_rib(seed: int):
    """땅에서 비스듬히 솟은 고대 합금 늑골 셋(거대한 무엇의 갈비 — 높이 9 · 7 · 4.5m): 밑은 굵고 끝은 가늘게, 끝이 안쪽으로 휨.
    흰빛 합금, 바깥 면을 따라 정밀한 홈 한 줄, 밑동은 검은 석재 받침이 깨져 묻힘."""
    rng = random.Random(seed)
    bm = bmesh.new()
    for i, (x, h, reach, w) in enumerate(((0.0, 9.0, 4.6, 1.05), (3.3, 7.0, 3.8, 0.9), (6.2, 4.5, 2.6, 0.7))):
        p0 = Vector((x, 1.6, -0.8))
        p1 = Vector((x + 0.2, -reach * 0.9, h * 0.45))
        p2 = Vector((x + 0.35, -reach * 0.55, h))
        mids = _tusk(bm, p0, p1, p2, w, w * 0.28, AA, 12)
        for k in range(2, 11):   # 바깥(위) 면 홈: 늑골을 따라
            pa, sa, na, wa, da = mids[k]
            pb, _sb, _nb, _wb, db = mids[k + 1]
            _groove_line(bm, pa + na * da / 2, pb + na * db / 2, na, AV if (i == 0 and 4 <= k <= 6) else CD, 0.06)
        C._blk(bm, rng, Vector((x, 1.4, 0.05)), (w * 2.3, w * 2.3, 1.1), Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Z"), BS)
    for i in range(12):
        R._rock(bm, rng, Vector((rng.uniform(-2.0, 7.5), rng.uniform(-1.0, 3.2), 0.0)), Vector((rng.uniform(0.35, 0.8),) * 3),
                Matrix.Rotation(rng.uniform(0, TAU), 4, "Z"))
    return _finish("anc_rib", bm)


def makers(ruins_kit, camp_kit, camp_kit2, castle_kit, town_kit) -> dict:
    global R, C, K2, CK, TK, MATS
    R, C, K2, CK, TK = ruins_kit, camp_kit, camp_kit2, castle_kit, town_kit
    MATS = ["keep_block"] + town_kit.MATS[1:] + ["ancient_alloy", "anc_vein"]
    assert len(MATS) == 27
    for m, col in (("ancient_alloy", (0.68, 0.68, 0.66, 1.0)), ("anc_vein", (0.5, 0.45, 0.35, 1.0))):
        if m not in R.M:
            R.M[m] = R._flat_mat(m, col, 0.0, 0.6)
    return {"fallen_bastion": lambda: make_fallen_bastion(2207),
            "anc_ring": lambda: make_anc_ring(2211), "anc_pylon": lambda: make_anc_pylon(2212),
            "anc_conduit": lambda: make_anc_conduit(2213), "anc_rib": lambda: make_anc_rib(2214)}
