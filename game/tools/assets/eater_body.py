"""수로의 포식자(aque_eater, g1.3.670)의 뼈대와 몸: 빛 도관을 물어뜯어 삼키는, 앞다리 둘뿐인 긴 물짐승.

네발로 뛰는 결정 포식자와 한눈에 갈리게: 뒷다리가 없고, 몸통이 곧장 긴 꼬리로 이어지며, 뱀장어처럼 목을 세운다.
  머리 = 눈이 거의 퇴화한 넓적한 쐐기, 귀까지 찢어진 입, 안으로 휜 바늘니 · 목덜미 = 붉은 겉아가미 세 쌍
  등 = 젖은 검푸른 살, 가시 살로 버틴 찢긴 지느러미 · 배 = 얇게 늘어나 속이 비치는 살(삼킨 빛, 재질 eater_gut)
  박힌 것 = 뜯어 삼키다 걸린 고대 도관 토막 셋(어깨·옆구리·턱)
본 것: 도롱뇽 사이렌(뒷다리 없는 몸, 겉아가미)·곰치(목을 세운 자세, 턱)·장님 동굴 물고기(퇴화한 눈, 옅은 배).
단위 = 뼈대 m(게임 크기는 balance enemies.aque_eater.scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only aque_eater
"""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector

import beast_kit as K
import beast_variants as V
import hero_assemble as H
import rift_body as R

TAIL = 8
BACK, SIDE = np.array((0.020, 0.030, 0.029)), np.array((0.062, 0.084, 0.072))      # 등, 옆구리
BELLY, SPOT = np.array((0.55, 0.42, 0.27)), np.array((0.155, 0.155, 0.095))          # 늘어난 배, 이끼 낀 얼룩
GUM, TOOTH = np.array((0.24, 0.050, 0.045)), np.array((0.62, 0.55, 0.40))
GILL, GILL_TIP = np.array((0.23, 0.030, 0.030)), np.array((0.62, 0.17, 0.10))
FIN, FIN_TIP = np.array((0.050, 0.075, 0.078)), np.array((0.150, 0.115, 0.075))
PIPE = np.array((0.30, 0.25, 0.17))
S = 1.0


def _tail_pts() -> list:
    """꼬리 마디의 끝점(엉덩이에서 뒤로, 바닥에 눕는다)."""
    out = [(0.0, 0.52, 0.50)]
    for i in range(TAIL):
        u = (i + 1) / TAIL
        out.append((0.0, 0.52 + 3.5 * u, 0.50 * (1 - u) ** 1.6 + 0.055))
    return out


def bones() -> list:
    t = _tail_pts()
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0.10, 0.55), (0, 0.10, 0.85)),
           ("chest", "body", (0, 0.05, 0.60), (0, -0.50, 0.84)), ("neck", "chest", (0, -0.50, 0.84), (0, -0.98, 1.22)),
           ("head", "neck", (0, -0.98, 1.22), (0, -1.82, 1.20)), ("jaw", "head", (0, -1.04, 1.12), (0, -1.76, 1.00)),
           ("gut", "body", (0, -0.05, 0.50), (0, -0.05, 0.25))]
    for i in range(TAIL):
        out.append((f"tail_{i}", f"tail_{i - 1}" if i else "body", t[i], t[i + 1]))
    for s, x in (("l", 1), ("r", -1)):
        out += [(f"arm_{s}", "chest", (x * 0.30, -0.36, 0.72), (x * 0.86, -0.22, 0.88)), (f"fore_{s}", f"arm_{s}", (x * 0.86, -0.22, 0.88), (x * 0.92, -0.66, 0.10)),
                (f"hand_{s}", f"fore_{s}", (x * 0.92, -0.66, 0.10), (x * 0.96, -1.02, 0.03)), (f"gill_{s}", "neck", (x * 0.24, -0.86, 1.22), (x * 0.62, -0.52, 1.50))]
    return out


def _low(p):
    """배 쪽 몫(0 등 ~ 1 배): 몸통과 목 밑만. 꼬리 끝과 다리로는 가지 않는다."""
    mid = np.interp(p[..., 1], [-1.8, -1.0, -0.5, 0.1, 0.55, 1.5, 4.0], [1.08, 1.06, 0.66, 0.50, 0.42, 0.20, 0.0])
    low = R._step(mid + 0.03 * R._noise(p, 3, (6, 11)) - p[..., 2], -0.09, 0.12)
    return low * (np.abs(p[..., 0]) < 0.56) * R._step(-p[..., 1], -2.1, -0.9)


def _relief(p):
    """살갗: 옆구리로 비스듬히 내려가는 살 주름, 등의 혹, 배의 늘어난 핏줄."""
    low = _low(p)
    fold = np.sin((p[..., 1] + 0.55 * p[..., 2]) * 26 + 1.5 * R._noise(p, 5, (4, 7)))
    wart = np.clip(R._noise(p, 9, (17, 23, 31)) - 0.25, 0, 1)
    return (1 - low) * (0.010 * fold * R._step(p[..., 1], -0.9, -0.4) + 0.020 * wart) + low * 0.012 * R._vein(p)


def _color(p, ao):
    low = _low(p)[:, None]
    high = R._step(p[:, 2:3], 0.35, 1.05)
    skin = SIDE + (BACK - SIDE) * high
    spot = np.clip(R._noise(p, 21, (5, 9, 14)) * 2.2 - 0.5, 0, 1)[:, None]
    skin = skin + (SPOT - skin) * spot * 0.7
    skin = skin * (1 + 0.28 * R._noise(p, 8, (13, 27))[:, None])
    belly = BELLY * (1 - 0.55 * R._vein(p)[:, None])
    return (skin * (1 - low) + belly * low) * ao[:, None]


def _rod_chain(f, names: list, pts: list, rs: list, k: float = 0.08) -> None:
    for i, n in enumerate(names):
        f.rod(n, pts[i], pts[i + 1], rs[i], rs[i + 1], k)


def _torso(arm):
    f = K.Flesh()
    f.ball("body", (0, 0.05, 0.60), (0.40, 0.62, 0.33), 0.10)
    f.ball("chest", (0, -0.36, 0.74), (0.39, 0.42, 0.32), 0.10, 16)
    f.ball("gut", (0, -0.02, 0.42), (0.47, 0.60, 0.30), 0.12)                         # 삼킨 빛으로 불룩한 배
    f.ball("gut", (0, 0.42, 0.34), (0.33, 0.38, 0.22), 0.12)
    _rod_chain(f, ["chest", "neck"], [(0, -0.42, 0.80), (0, -0.62, 0.95), (0, -1.02, 1.23)], [0.29, 0.25, 0.20], 0.10)
    t = _tail_pts()
    _rod_chain(f, [f"tail_{i}" for i in range(TAIL)], t, [0.345, 0.275, 0.215, 0.165, 0.125, 0.092, 0.064, 0.040, 0.014], 0.07)
    for s, x in (("l", 1), ("r", -1)):                                               # 어깨: 몸을 끌고 다니는 굵은 근육
        f.ball("chest", (x * 0.32, -0.34, 0.80), (0.18, 0.24, 0.20), 0.09)
        f.rod(f"arm_{s}", (x * 0.32, -0.36, 0.74), (x * 0.60, -0.28, 0.86), 0.135, 0.155, 0.05)
        f.rod(f"arm_{s}", (x * 0.60, -0.28, 0.86), (x * 0.86, -0.22, 0.88), 0.155, 0.095, 0.05)
        f.rod(f"arm_{s}", (x * 0.82, -0.22, 0.90), (x * 0.90, -0.06, 1.02), 0.075, 0.012, 0.03)   # 팔꿈치 뒤로 솟은 뼈
        f.rod(f"fore_{s}", (x * 0.86, -0.24, 0.84), (x * 0.89, -0.40, 0.55), 0.105, 0.120, 0.04)
        f.rod(f"fore_{s}", (x * 0.89, -0.40, 0.55), (x * 0.92, -0.66, 0.12), 0.120, 0.070, 0.04)
        f.ball(f"hand_{s}", (x * 0.93, -0.76, 0.085), (0.125, 0.155, 0.070), 0.04)
        for k, (dx, dy) in enumerate(((-0.20, -0.30), (-0.06, -0.40), (0.10, -0.38), (0.24, -0.26))):
            f.rod(f"hand_{s}", (x * 0.93, -0.78, 0.08), (x * (0.93 + dx), -0.72 + dy, 0.045), 0.046, 0.030, 0.03)
    # 머리: 넓적한 쐐기. 콧등은 낮고, 볼은 벌어진 턱 근육으로 불거진다
    f.ball("head", (0, -1.14, 1.27), (0.34, 0.32, 0.17), 0.07, -6)
    f.ball("head", (0, -1.44, 1.250), (0.345, 0.34, 0.100), 0.07, -3)
    f.ball("head", (0, -1.70, 1.225), (0.265, 0.18, 0.068), 0.06)
    for x in (1, -1):
        f.ball("head", (x * 0.27, -1.14, 1.19), (0.13, 0.22, 0.14), 0.05)
        f.rod("head", (x * 0.17, -1.16, 1.41), (x * 0.13, -1.74, 1.280), 0.056, 0.020, 0.05)       # 콧등 옆 뼈 마루
        f.ball("head", (x * 0.262, -1.40, 1.300), (0.055, 0.060, 0.045), 0.03)                  # 살에 파묻힌 눈두덩
        f.ball("head", (x * 0.075, -1.84, 1.255), (0.035, 0.04, 0.028), 0.03)
    f.relief = _relief
    o = R._sculpt("Eater_Body", f, arm, (-1.30, -1.98, -0.02), (1.30, 4.15, 1.62), 0.024, 13000, _color, 0.05, "eater_hide")
    # 배: 같은 살이되 속이 비치는 재질로 가른다
    o.data.materials.append(H._material("eater_gut"))
    c = np.array([q.center for q in o.data.polygons])
    for q, k in zip(o.data.polygons, _low(c)):
        q.material_index = 1 if k > 0.04 else 0
    return f


def _jaw(arm) -> None:
    f = K.Flesh()
    f.ball("jaw", (0, -1.14, 1.10), (0.285, 0.19, 0.085), 0.05)
    f.ball("jaw", (0, -1.42, 1.050), (0.300, 0.33, 0.062), 0.05, -8)
    f.ball("jaw", (0, -1.68, 1.010), (0.225, 0.16, 0.050), 0.05)
    f.ball("jaw", (0, -1.32, 1.02), (0.15, 0.24, 0.10), 0.07)                         # 늘어진 목주머니
    f.ball("jaw", (0, -1.44, 1.130), (0.235, 0.33, 0.055), 0.02, -8)                  # 입 안을 판다
    f.cut()

    def col(p, ao):
        up = R._step(p[:, 2:3] + 0.12 * (p[:, 1:2] + 1.4), 1.045, 1.09) * (np.abs(p[:, 0:1]) < 0.255)
        base = SIDE * 0.8 + (BELLY * 0.7 - SIDE * 0.8) * R._step(-p[:, 2:3], -1.02, -0.95)
        return (base * (1 - up) + GUM * up) * ao[:, None] * (1 + 0.2 * R._noise(p, 8, (13, 27))[:, None])
    R._sculpt("Eater_Jaw", f, arm, (-0.42, -1.94, 0.84), (0.42, -0.86, 1.28), 0.014, 1700, col, 0.03, "eater_hide")


def _paint_rows(o, n_rows: list, root, tip, start: float = 0.2) -> None:
    k = R._step(np.concatenate([np.repeat(np.arange(n), 7) / (n - 1) for n in n_rows]), start, 1.0)[:, None]
    K._paint(o, np.array(root) + (np.array(tip) - np.array(root)) * k)
    for q in o.data.polygons:
        q.use_smooth = True


def _teeth(arm, rng) -> None:
    """바늘니: 위아래로 어긋나 물리고, 앞니 넷이 유난히 길다."""
    for bone, z0, up, wide, n in (("head", 1.180, -1, 0.290, 15), ("jaw", 1.085, 1, 0.268, 14)):
        bm, rows = bmesh.new(), []
        for x in (1, -1):
            for i in range(n):
                u = (i + 0.5 * (up > 0)) / n
                y = -1.12 - 0.70 * u
                sx = wide * math.sqrt(max(0.05, 1 - max(0.0, (u - 0.35) / 0.68) ** 2))
                z = z0 + (0.02 if up < 0 else -0.085 * u)
                h = (0.075 + 0.06 * math.sin(u * 2.6) + rng.uniform(-0.015, 0.02)) * (1.9 if i in (n - 2, n - 4) else 1.0)
                pts = [Vector((x * (sx - 0.045 * t * t), y + 0.05 * t * t, z + up * h * t)) for t in (j / 5 for j in range(6))]
                K._horn(bm, pts, 0.0165 if h < 0.15 else 0.023)
                rows.append(6)
        o = V._skinned(f"Eater_Teeth_{bone}", bm, ["beast_chitin"], arm, bone)
        _paint_rows(o, rows, GUM * 0.5 + TOOTH * 0.45, TOOTH * 1.1, 0.0)
    # 손톱
    for s, x in (("l", 1), ("r", -1)):
        bm, rows = bmesh.new(), []
        for dx, dy in ((-0.20, -0.30), (-0.06, -0.40), (0.10, -0.38), (0.24, -0.26)):
            a = Vector((x * (0.93 + dx), -0.72 + dy, 0.055))
            d = Vector((x * dx, dy, 0)).normalized()
            K._horn(bm, [a + d * 0.17 * t + Vector((0, 0, 0.05 * math.sin(t * 2.6) - 0.05 * t)) for t in (j / 6 for j in range(7))], 0.030)
            rows.append(7)
        o = V._skinned(f"Eater_Claws_{s}", bm, ["beast_chitin"], arm, f"hand_{s}")
        _paint_rows(o, rows, BACK, TOOTH * 0.8)


def _sheet(name: str, arm, rows: list, cols: list, weights: list, mat: str = "eater_fin") -> None:
    """점 줄(rows[i][j])을 이은 얇은 막."""
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rows]
    for a, b in zip(vs, vs[1:]):
        for j in range(len(a) - 1):
            bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    bm.verts.index_update()
    o = H._new_object(name, bm, [mat], arm)
    o.data.materials[0].use_backface_culling = False
    K._paint(o, [c for r in cols for c in r])
    H._skin(o, arm, [w for r in weights for w in r])
    for q in o.data.polygons:
        q.use_smooth = True


def _back(f, y: float) -> float:
    """등줄기의 높이(위에서 내려오며 처음 살에 닿는 자리)."""
    z = np.arange(1.62, 0.0, -0.008)
    d = f.field(np.stack([np.zeros_like(z), np.full_like(z, y), z], -1))
    hit = np.nonzero(d < 0)[0]
    return float(z[hit[0]]) if len(hit) else 0.05


def _fins(arm, f, rng) -> None:
    """등지느러미: 목덜미에서 꼬리 끝까지, 가시 살 사이의 막이 찢겨 있다. 꼬리 끝은 위아래로 넓은 노 모양."""
    rows, cols, ws, spines, n_rows = [], [], [], bmesh.new(), []
    n = 64
    for i in range(n + 1):
        u = i / n
        y = -0.62 + 4.62 * u
        base = _back(f, y) - 0.03
        ray = i % 3 == 0
        h = (0.10 + 0.24 * math.sin(min(u * 2.3, 1.0) * math.pi) ** 0.8 * (u < 0.44) + 0.26 * math.exp(-((u - 0.90) / 0.10) ** 2) + 0.07) * (1.0 if ray else rng.uniform(0.62, 0.86))
        h *= R._step(np.array(u), 0.0, 0.06) + 0.05
        lean = 0.55 * h
        row, c, w = [], [], []
        for j in range(4):
            t = j / 3
            q = Vector((0.012 * math.sin(i * 1.7) * t, y + lean * t, base + h * t))
            row.append(q)
            c.append(FIN + (FIN_TIP - FIN) * t ** 1.5)
        b = f.weights(np.array([(0.0, y, base)]), 0.05)[0]
        rows.append(row)
        cols.append(c)
        ws.append([b] * 4)
        if ray and u < 0.97:
            K._horn(spines, [row[0].lerp(row[3] + Vector((0, 0.03, 0.05)), k / 5) for k in range(6)], 0.020 * (1 - 0.6 * u) + 0.004)
            n_rows.append((6, b))
    _sheet("Eater_Fin", arm, rows, cols, ws)
    spines.verts.index_update()
    o = H._new_object("Eater_Spines", spines, ["beast_chitin"], arm)
    H._skin(o, arm, [b for k, b in n_rows for _ in range(k * 7)])
    _paint_rows(o, [k for k, _ in n_rows], BACK, FIN_TIP)
    # 꼬리 밑지느러미
    rows, cols, ws = [], [], []
    for i in range(13):
        u = i / 12
        y = 3.05 + 1.05 * u
        z = float(np.interp(y, [p[1] for p in _tail_pts()], [p[2] for p in _tail_pts()]))
        h = 0.20 * math.sin(math.pi * min(u * 1.15, 1.0)) * (1.0 if i % 2 else 0.75)
        rows.append([Vector((0.16 * h * t * 3, y + 0.4 * h * t, max(z - h * t * 0.35, 0.012))) for t in (0, 0.5, 1)])
        cols.append([FIN, FIN * 1.5, FIN_TIP])
        ws.append([f.weights(np.array([(0.0, y, z)]), 0.05)[0]] * 3)
    _sheet("Eater_FinLow", arm, rows, cols, ws)
    # 물갈퀴
    for s, x in (("l", 1), ("r", -1)):
        tips = [(-0.20, -0.30), (-0.06, -0.40), (0.10, -0.38), (0.24, -0.26)]
        rows, cols, ws = [], [], []
        for k in range(3):
            for m in range(5):
                u = m / 4
                dx = tips[k][0] + (tips[k + 1][0] - tips[k][0]) * u
                dy = tips[k][1] + (tips[k + 1][1] - tips[k][1]) * u
                q = 0.90 - 0.30 * math.sin(math.pi * u)
                rows.append([Vector((x * (0.93 + dx * t), -0.74 + dy * t, 0.055)) for t in (0.2, 0.55, q)])
                cols.append([SIDE, FIN * 1.6, FIN_TIP])
                ws.append([{f"hand_{s}": 1.0}] * 3)
        _sheet(f"Eater_Web_{s}", arm, rows, cols, ws)


def _gills(arm, rng) -> None:
    """겉아가미 세 쌍: 굵은 살 줄기에 붉은 깃이 두 줄로 늘어진다."""
    for s, x in (("l", 1), ("r", -1)):
        stem, n_rows, bm, col = bmesh.new(), [], bmesh.new(), {}
        for k in range(3):
            a = Vector((x * 0.21, -0.98 + 0.10 * k, 1.30 - 0.07 * k))
            d = Vector((x * (0.70 - 0.05 * k), 0.62 + 0.10 * k, 0.62 - 0.34 * k)).normalized()
            ln = 0.66 - 0.07 * k
            pts = [a + d * ln * t + Vector((0, 0, -0.22 * t * t)) for t in (j / 8 for j in range(9))]
            K._horn(stem, pts, 0.042)
            n_rows.append(9)
            for j in range(1, 27):
                t = j / 27
                c = a + d * ln * t + Vector((0, 0, -0.22 * t * t))
                for side in (1, -1):
                    out = (d.cross(Vector((0, 0, 1))) * side + Vector((0, 0, -0.75)) + d * 0.5).normalized()
                    h = 0.20 * math.sin(math.pi * (0.15 + 0.8 * t)) * rng.uniform(0.8, 1.15)
                    K._tuft(bm, col, None, c, out, d, h, h * 0.10, 0.1, tuple(GILL), tuple(GILL_TIP))
        o = V._skinned(f"Eater_GillStem_{s}", stem, ["beast_chitin"], arm, f"gill_{s}")
        _paint_rows(o, n_rows, SIDE, GILL * 1.4)
        bm.verts.index_update()
        cols = [col[v] for v in bm.verts]
        o = V._skinned(f"Eater_Gill_{s}", bm, ["beast_tuft"], arm, f"gill_{s}")
        o.data.materials[0].use_backface_culling = False
        K._paint(o, cols)
    # 턱 밑 수염 넷, 흰 눈
    bm, n_rows = bmesh.new(), []
    for x in (1, -1):
        for y, ln in ((-1.70, 0.34), (-1.52, 0.26)):
            K._horn(bm, [Vector((x * (0.12 + 0.16 * t), y - 0.10 * t, 1.00 - ln * t + 0.10 * t * t)) for t in (j / 6 for j in range(7))], 0.015)
            n_rows.append(7)
    _paint_rows(V._skinned("Eater_Barbels", bm, ["beast_chitin"], arm, "jaw"), n_rows, SIDE, GILL_TIP)
    bm = bmesh.new()
    for x in (1, -1):
        res = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.019)
        for v in res["verts"]:
            v.co += Vector((x * 0.262, -1.40, 1.312))
    o = V._skinned("Eater_Eyes", bm, ["beast_chitin"], arm, "head")
    K._paint(o, [(0.20, 0.21, 0.17)] * len(o.data.vertices))


def _pipe(arm, name: str, bone: str, a, b, r: float) -> None:
    """박힌 도관 토막: 마디 테를 두른 관, 부러진 끝, 관을 따라 새는 빛 홈."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    w = d.cross(u)
    ln = (b - a).length
    bm = bmesh.new()
    prof = [(0.0, 1.0), (0.10, 1.0), (0.11, 1.28), (0.20, 1.28), (0.21, 1.0), (0.62, 1.0), (0.63, 1.28), (0.72, 1.28), (0.73, 1.0), (1.0, 1.0)]
    seg = 12
    rows = []
    for t, k in prof:
        rows.append([bm.verts.new(a + d * ln * (t + (0.10 * math.sin(j * 2.4) if t == 1.0 else 0.0)) + (u * math.cos(m) + w * math.sin(m)) * r * k) for j, m in ((j, math.tau * j / seg) for j in range(seg))])
    rows.append([bm.verts.new(v.co - d * 0.02 - (v.co - (a + d * (v.co - a).dot(d))) * 0.25) for v in rows[-1]])
    rows.append([bm.verts.new(v.co - d * ln * 0.3) for v in rows[-1]])
    for p, q in zip(rows, rows[1:]):
        for j in range(seg):
            bm.faces.new((p[j], p[(j + 1) % seg], q[(j + 1) % seg], q[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    n = len(bm.verts)
    o = V._skinned(f"Eater_{name}", bm, ["boss_iron"], arm, bone)
    K._paint(o, [PIPE * (0.35 if i >= n - 2 * seg else 1.0) for i in range(n)])
    bm = bmesh.new()
    for m in (0.6, 2.7, 4.8):                                                        # 관을 따라 난 룬 홈
        e = (u * math.cos(m) + w * math.sin(m))
        s = d.cross(e) * r * 0.09
        q = [a + d * ln * 0.25 + e * r * 1.02, a + d * ln * 0.58 + e * r * 1.02]
        bm.faces.new([bm.verts.new(v) for v in (q[0] - s, q[0] + s, q[1] + s, q[1] - s)])
    V._skinned(f"Eater_{name}Glow", bm, ["foe_glow_eater"], arm, bone)


def build(arm) -> None:
    rng = random.Random(23)
    f = _torso(arm)
    _jaw(arm)
    _teeth(arm, rng)
    _fins(arm, f, rng)
    _gills(arm, rng)
    _pipe(arm, "PipeA", "chest", (0.16, -0.30, 0.90), (0.52, 0.02, 1.52), 0.085)
    _pipe(arm, "PipeB", "body", (-0.24, 0.30, 0.66), (-0.72, 0.62, 1.10), 0.066)
    _pipe(arm, "PipeC", "jaw", (-0.10, -1.36, 1.03), (-0.44, -1.46, 1.09), 0.045)
