"""잠긴 수로의 이름 있는 적 둘의 뼈대와 몸(g1.3.693).

녹물 어미(rust_mother): 도관이 녹아내린 물에서 자란 두꺼비 같은 어미. 넓적하고 낮은 몸, 입이 몸통만큼 넓다.
  등 = 알을 박아 키우는 구멍(테가 부푼 살, 속에 녹빛 알) · 옆구리 = 물알 넷(터졌다 다시 부푼다) · 등줄기 = 살에 먹힌 밸브 바퀴와 도관 토막
  아래로 갈수록 녹물에 전 주황, 배는 창백하다. 혀는 마디 넷이 늘어난다.
부푼 포자등(puff_lamp): 수로 등에 들러붙은 포자가 등째 떠오른 것. 빛이 비치는 갓, 주름진 밑, 늘어진 뿌리 여섯, 갓 속에 삼킨 쇠 등.
본 것: 피파두꺼비(등에 박힌 알), 도롱뇽알 주머니, 황소개구리의 앉은 자세, 해파리의 숨쉬기, 말불버섯.
단위 = 뼈대 m(게임 크기는 balance의 scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only rust_mother,puff_lamp
"""
import math
import random

import bmesh
import numpy as np
from mathutils import Vector

import beast_kit as K
import beast_variants as V
import eater_body as E
import hero_assemble as H
import rift_body as R

HIDE, MOTT = np.array((0.115, 0.105, 0.066)), np.array((0.050, 0.054, 0.040))        # 이끼 낀 진흙빛 등
RUST, RUST_LIT = np.array((0.200, 0.062, 0.016)), np.array((0.360, 0.135, 0.034))     # 녹물에 전 살
BELLY = np.array((0.250, 0.180, 0.105))
EGG = np.array((0.36, 0.115, 0.028))
IRON = np.array((0.215, 0.120, 0.070))
HIND = {"hip": (0.36, 0.42, 0.52), "knee": (0.86, 0.02, 0.58), "foot": (0.74, 0.46, 0.07)}
FORE = {"sh": (0.38, -0.40, 0.60), "el": (0.70, -0.20, 0.40), "wr": (0.60, -0.64, 0.07)}
SACS = [(0.52, 0.02, 0.92), (-0.52, 0.02, 0.92), (0.44, 0.48, 0.90), (-0.44, 0.48, 0.90)]
TONGUE = 4
PITS = [(x, y) for j, y in enumerate((-0.20, 0.02, 0.24, 0.46, 0.66)) for x in ((-0.17, 0.17) if j % 2 else (-0.30, 0.0, 0.30)) if not (j == 4 and x)]


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0.30, 0.62), (0, -0.05, 0.70)), ("chest", "body", (0, -0.05, 0.70), (0, -0.48, 0.76)),
           ("head", "chest", (0, -0.48, 0.76), (0, -1.10, 0.80)), ("jaw", "head", (0, -0.56, 0.62), (0, -1.14, 0.60)), ("pouch", "jaw", (0, -0.62, 0.52), (0, -0.95, 0.46)),
           ("gill_l", "chest", (0.33, -0.44, 0.84), (0.62, -0.20, 1.06)), ("gill_r", "chest", (-0.33, -0.44, 0.84), (-0.62, -0.20, 1.06)),
           ("tail", "body", (0, 0.72, 0.52), (0, 1.12, 0.34)), ("tail_1", "tail", (0, 1.12, 0.34), (0, 1.55, 0.18))]
    for i in range(TONGUE):
        out.append((f"tongue_{i}", f"tongue_{i - 1}" if i else "head", (0, -0.66 - 0.10 * i, 0.68), (0, -0.76 - 0.10 * i, 0.68)))
    for i, c in enumerate(SACS):
        out.append((f"sac_{i}", "body", (c[0] * 0.72, c[1], c[2] - 0.10), c))
    for s, x in (("l", 1), ("r", -1)):
        g = {k: (v[0] * x, v[1], v[2]) for k, v in {**HIND, **FORE}.items()}
        out += [(f"thigh_{s}", "body", g["hip"], g["knee"]), (f"shin_{s}", f"thigh_{s}", g["knee"], g["foot"]), (f"toe_{s}", f"shin_{s}", g["foot"], (x * 0.84, 0.10, 0.04)),
                (f"arm_{s}", "chest", g["sh"], g["el"]), (f"fore_{s}", f"arm_{s}", g["el"], g["wr"]), (f"hand_{s}", f"fore_{s}", g["wr"], (x * 0.60, -0.92, 0.04))]
    return out


def _pit(p):
    """등의 알구멍: (테의 부풂, 속의 파임)."""
    rim, hole = 0.0, 0.0
    for x, y in PITS:
        d = np.hypot(p[..., 0] - x, (p[..., 1] - y) * 0.92)
        rim = np.maximum(rim, np.exp(-((d - 0.088) / 0.024) ** 2))
        hole = np.maximum(hole, 1 - R._step(d, 0.050, 0.085))
    top = R._step(p[..., 2], 0.82, 0.92)
    return rim * top, hole * top


def _wet(p):
    """녹물에 잠겨 있던 아래쪽(0 = 등, 1 = 녹빛)."""
    return R._step(-p[..., 2] + 0.12 * R._noise(p, 3, (5, 9, 15)), -0.74, -0.40)


def _under(p):
    return R._step(-p[..., 2] + 0.05 * R._noise(p, 6, (7, 12)), -0.46, -0.30) * (np.abs(p[..., 0]) < 0.42) * (p[..., 1] > -1.2)


def _relief(p):
    rim, hole = _pit(p)
    wart = np.clip(R._noise(p, 9, (13, 21, 33)) - 0.15, 0, 1)
    fold = np.sin(np.abs(p[..., 0]) * 52 + p[..., 1] * 12 + 2 * R._noise(p, 5, (4, 7)))
    side = R._step(np.abs(p[..., 0]), 0.30, 0.46)
    return 0.036 * rim - 0.050 * hole + (0.026 * wart + 0.006 * fold * side) * (1 - rim) * (1 - hole)


def _color(p, ao):
    rim, hole = (v[:, None] for v in _pit(p))
    mott = np.clip(R._noise(p, 21, (4, 8, 13)) * 2.2 - 0.2, 0, 1)[:, None]
    skin = HIDE + (MOTT - HIDE) * mott
    wart = np.clip(R._noise(p, 9, (13, 21, 33)) - 0.15, 0, 1)[:, None]
    skin = skin * (1 + 1.1 * wart)
    wet = _wet(p)[:, None]
    rust = RUST + (RUST_LIT - RUST) * np.clip(R._noise(p, 12, (6, 14)) * 1.8, 0, 1)[:, None]
    skin = skin + (rust - skin) * wet * 0.86
    skin = skin + (BELLY - skin) * _under(p)[:, None] * 0.7
    # 등에서 흘러내린 녹 줄
    run = np.clip(np.sin(p[:, 0] * 31 + 2 * R._noise(p, 14, (3, 6))) - 0.45, 0, 1)[:, None] * R._step(np.abs(p[:, 0:1]), 0.25, 0.40)
    skin = skin + (RUST - skin) * run * 0.8
    skin = skin + (RUST_LIT * 0.8 - skin) * rim * 0.55
    return skin * (1 - 0.75 * hole) * ao[:, None]


def _mother_flesh(arm):
    f = K.Flesh()
    f.ball("body", (0, 0.24, 0.66), (0.52, 0.60, 0.36), 0.12, 6)
    f.ball("body", (0, 0.10, 0.44), (0.46, 0.60, 0.22), 0.10)
    f.ball("chest", (0, -0.26, 0.70), (0.45, 0.40, 0.31), 0.11, -4)
    f.ball("head", (0, -0.74, 0.80), (0.41, 0.40, 0.155), 0.09, -4)
    f.ball("head", (0, -1.00, 0.755), (0.33, 0.24, 0.095), 0.07, -8)
    for x in (1, -1):
        f.ball("head", (x * 0.265, -0.72, 0.905), (0.105, 0.130, 0.085), 0.05)             # 눈두덩
        f.rod("head", (x * 0.13, -0.90, 0.915), (x * 0.37, -0.66, 0.985), 0.034, 0.046, 0.03)   # 눈을 덮은 눈썹 뼈
        f.ball("head", (x * 0.335, -0.60, 0.74), (0.12, 0.20, 0.12), 0.06)                 # 넓은 볼
        f.ball("head", (x * 0.085, -1.17, 0.795), (0.035, 0.045, 0.030), 0.03)            # 콧구멍 둔덕
    f.rod("tail", (0, 0.66, 0.54), (0, 1.12, 0.34), 0.19, 0.11, 0.10)
    f.rod("tail_1", (0, 1.12, 0.34), (0, 1.52, 0.19), 0.105, 0.045, 0.05)
    for s, x in (("l", 1), ("r", -1)):
        g = {k: (v[0] * x, v[1], v[2]) for k, v in {**HIND, **FORE}.items()}
        f.ball("body", (x * 0.36, 0.42, 0.56), (0.20, 0.24, 0.20), 0.09)
        f.rod(f"thigh_{s}", g["hip"], g["knee"], 0.170, 0.115, 0.06)
        f.rod(f"shin_{s}", g["knee"], g["foot"], 0.108, 0.060, 0.04)
        f.ball(f"thigh_{s}", g["knee"], (0.115, 0.115, 0.105), 0.04)
        f.ball(f"toe_{s}", (x * 0.76, 0.38, 0.065), (0.085, 0.12, 0.050), 0.04)
        for dx, dy in ((-0.16, -0.34), (0.02, -0.42), (0.18, -0.36), (0.28, -0.20)):
            f.rod(f"toe_{s}", (x * 0.76, 0.36, 0.055), (x * (0.76 + dx), 0.36 + dy, 0.034), 0.042, 0.026, 0.03)
        f.ball("chest", (x * 0.36, -0.38, 0.62), (0.17, 0.18, 0.17), 0.08)
        f.rod(f"arm_{s}", g["sh"], g["el"], 0.135, 0.098, 0.05)
        f.rod(f"fore_{s}", g["el"], g["wr"], 0.102, 0.064, 0.04)
        f.ball(f"hand_{s}", (x * 0.60, -0.70, 0.060), (0.085, 0.10, 0.048), 0.03)
        for dx, dy in ((-0.17, -0.20), (-0.05, -0.28), (0.08, -0.27), (0.19, -0.16)):
            f.rod(f"hand_{s}", (x * 0.60, -0.70, 0.052), (x * (0.60 + dx), -0.70 + dy, 0.032), 0.038, 0.026, 0.03)
    # 벌어진 입 속: 아래턱이 들어갈 자리를 파낸다
    f.ball("head", (0, -0.90, 0.632), (0.36, 0.43, 0.066), 0.03, 7)
    f.cut()
    f.relief = _relief
    R._sculpt("Rust_Body", f, arm, (-1.16, -1.36, -0.02), (1.16, 1.64, 1.14), 0.021, 15000, _color, 0.035, "beast_hide")
    return f


def _mouth(arm) -> None:
    """아래턱과 목주머니(따로 움직인다), 혀, 입천장."""
    f = K.Flesh()
    f.ball("jaw", (0, -0.86, 0.590), (0.36, 0.40, 0.062), 0.05, -2)
    f.ball("jaw", (0, -1.06, 0.600), (0.28, 0.17, 0.045), 0.04)
    f.ball("pouch", (0, -0.76, 0.515), (0.32, 0.31, 0.105), 0.08)
    f.ball("jaw", (0, -0.90, 0.665), (0.30, 0.34, 0.050), 0.02)
    f.cut()

    def col(p, ao):
        lip = R._step(p[:, 2:3], 0.60, 0.635)
        c = BELLY + (RUST - BELLY) * np.clip(0.35 + R._noise(p, 5, (5, 11)), 0, 1)[:, None]
        return (c * (1 - lip) + RUST * 0.45 * lip) * ao[:, None]
    f.relief = lambda p: 0.008 * np.sin(p[..., 1] * 70 + 2 * R._noise(p, 5, (4, 7))) * R._step(-p[..., 2], -0.54, -0.48)
    R._sculpt("Rust_Jaw", f, arm, (-0.46, -1.34, 0.32), (0.46, -0.36, 0.74), 0.018, 2600, col, 0.03, "beast_hide")
    # 혀: 뻗으면 열 배로 늘어난다 — 뿌리는 굵은 힘살, 가운데는 고리 주름, 끝은 끈끈한 혹. 등은 검붉고 배에는 힘줄이 희끗하다
    rows, cols, ws = [], [], []
    n, m = 46, 14
    for i in range(n + 1):
        u = i / n
        y = -0.64 - 0.44 * u
        club = math.exp(-((u - 0.94) / 0.055) ** 2)
        ring = 0.5 + 0.5 * math.sin(u * math.tau * 11)
        r = 0.098 - 0.046 * min(u / 0.45, 1.0) + 0.009 * ring * (1 - club) + 0.068 * club
        k = min(u * TONGUE, TONGUE - 1e-3)
        a = int(k)
        w = {f"tongue_{a}": 1 - 0.5 * abs(k - a - 0.5), **({f"tongue_{a + 1}": 0.5 * max(k - a - 0.5, 0)} if a + 1 < TONGUE else {}), **({f"tongue_{a - 1}": 0.5 * max(0.5 - k + a, 0)} if a else {})}
        end = 0.02 if i in (0, n) else 1.0
        row, col = [], []
        for j in range(m + 1):
            q = math.tau * j / m
            wart = 1 + 0.16 * club * math.sin(5 * q + 9 * u) + 0.05 * math.sin(3 * q + 40 * u)
            row.append(Vector((r * 1.18 * end * wart * math.cos(q), y, 0.672 + r * 0.86 * end * wart * math.sin(q))))
            under = max(-math.sin(q), 0.0) ** 2
            base = np.array((0.165, 0.052, 0.040)) * (0.55 + 0.55 * ring) + np.array((0.17, 0.075, 0.050)) * under * (0.4 + 0.6 * ring)
            col.append(np.clip(base * (1 - club) + np.array((0.26, 0.065, 0.040)) * club * (0.8 + 0.3 * math.sin(5 * q + 9 * u)), 0.01, 1))
        rows.append(row)
        cols.append(col)
        ws.append([w] * (m + 1))
    E._sheet("Rust_Tongue", arm, rows, cols, ws, "eater_hide")
    # 잔이빨: 위아래로 휜 두 줄
    for name, bone, z, dz, wide, num in (("Rust_TeethUp", "head", 0.700, -0.052, 0.320, 19), ("Rust_TeethLow", "jaw", 0.628, 0.050, 0.308, 16)):
        bm, rs = bmesh.new(), []
        for i in range(num):
            a = math.pi * (0.06 + 0.88 * i / (num - 1))
            p = Vector((wide * math.cos(a), -0.86 - 0.335 * math.sin(a) ** 0.8, z))
            ln = (1.0, 1.9, 0.7, 1.4, 1.1)[(i * 3) % 5]
            K._horn(bm, [p + Vector((0, 0.018 * t, dz * ln * t)) for t in (0, 0.35, 0.7, 1.0)], 0.0095)
            rs.append(4)
        E._paint_rows(V._skinned(name, bm, ["beast_chitin"], arm, bone), rs, RUST * 0.8, np.array((0.30, 0.21, 0.11)), 0.0)


def _blob(name: str, arm, spots: list, mat: str, color, seg: int = 14) -> None:
    """매끈한 알들: (뼈, 가운데, 반지름 셋)."""
    bm, cols, ws = bmesh.new(), [], []
    for bone, c, r in spots:
        vs = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(seg * 2 // 3, 5), radius=1.0)["verts"]
        for v in vs:
            h = v.co.z
            cols.append(color(v.co.copy(), h))
            v.co = Vector((v.co.x * r[0], v.co.y * r[1], v.co.z * r[2])) + Vector(c)
            ws.append({bone: 1.0})
    bm.verts.index_update()
    o = H._new_object(name, bm, [mat], arm)
    K._paint(o, cols)
    H._skin(o, arm, ws)
    for q in o.data.polygons:
        q.use_smooth = True


def roe(name: str, c, r, fine: int = 4):
    """물알 하나: 알 덩이 열댓이 얇은 막에 싸여 울퉁불퉁 비친다. 골은 어둡고 알 가운데는 훤하다."""
    n = 17
    pts = np.array([(math.sqrt(1 - z * z) * math.cos(k * 2.399), math.sqrt(1 - z * z) * math.sin(k * 2.399), z) for k, z in ((k, 1 - (2 * k + 1) / n) for k in range(n))])
    pts += np.random.default_rng(int(abs(c[0] * 100 + c[1] * 1000))).normal(0, 0.10, pts.shape)
    pts /= np.linalg.norm(pts, axis=1, keepdims=True)
    bm, cols = bmesh.new(), []
    for v in bmesh.ops.create_icosphere(bm, subdivisions=fine, radius=1.0)["verts"]:
        d = np.sort(np.linalg.norm(pts - np.array(v.co), axis=1))
        lump = math.sqrt(max(1 - (d[0] / 0.56) ** 2, 0.0))
        gap = min((d[1] - d[0]) / 0.20, 1.0)
        sag = 1.0 - 0.10 * v.co.z
        q = v.co * (0.80 + 0.20 * lump) * sag
        v.co = Vector((q.x * r[0], q.y * r[1], q.z * r[2])) + Vector(c)
        seed = min(max((d[0] - 0.10) / 0.09, 0.0), 1.0)                                # 알마다 검은 씨눈
        cols.append(np.clip(EGG * (0.10 + 0.80 * gap * lump * (0.12 + 0.88 * seed)), 0.006, 1))
    o = H._new_object(name, bm, ["rust_gut"], None)
    K._paint(o, cols)
    return o


def _brood(arm, f) -> None:
    """등구멍의 알과 옆구리의 물알."""
    def top(x: float, y: float) -> float:
        z = np.arange(1.12, 0.60, -0.006)
        d = f.field(np.stack([np.full_like(z, x), np.full_like(z, y), z], -1))
        hit = np.nonzero(d < 0.0)[0]
        return float(z[hit[0]]) if len(hit) else 0.9
    eggs = [("chest" if y < -0.08 else "body", (x, y, top(x, y) + 0.012), (0.056, 0.060, 0.050)) for x, y in PITS]
    _blob("Rust_Eggs", arm, eggs, "rust_gut", lambda p, h: np.clip(EGG * (0.75 + 0.55 * h), 0.01, 1), 12)
    _blob("Rust_EggDots", arm, [(b, (c[0] + 0.006, c[1] - 0.012, c[2] + 0.030), (0.021, 0.026, 0.021)) for b, c, _ in eggs], "beast_hide", lambda p, h: np.array((0.035, 0.018, 0.010)), 8)
    sacs = []
    for i, c in enumerate(SACS):
        r = 0.185 if i < 2 else 0.160
        sacs.append((f"sac_{i}", (c[0] * 1.02, c[1], c[2] + 0.02), (r, r * 1.12, r * 0.92)))
    for i, (b, c, r) in enumerate(sacs):
        o = roe(f"Rust_Sac_{i}", c, r)
        H._skin(o, arm, [{b: 1.0}] * len(o.data.vertices))
        # 물알을 붙든 힘줄
        bm, rs = bmesh.new(), []
        for k in range(5):
            a = math.tau * k / 5 + i
            root = Vector((c[0] * 0.70 + 0.10 * math.cos(a), c[1] + 0.16 * math.sin(a), c[2] - 0.13))
            tip = Vector(c) + Vector((r[0] * 0.92 * math.cos(a), r[1] * 0.92 * math.sin(a), r[2] * 0.42))
            K._horn(bm, [root.lerp(tip, t) + Vector((math.cos(a), math.sin(a), 0)) * 0.05 * math.sin(math.pi * t) for t in (j / 6 for j in range(7))], 0.020)
            rs.append(7)
        E._paint_rows(V._skinned(f"Rust_Cords_{i}", bm, ["beast_hide"], arm, b), rs, RUST, BELLY * 0.8, 0.0)


def _junk(arm) -> None:
    """살에 먹힌 수로의 쇠붙이: 밸브 바퀴, 도관 토막 셋, 발목에 걸린 창살."""
    c, t = Vector((0.0, 0.80, 0.88)), Vector((0.10, 0.62, 0.78)).normalized()
    u = t.orthogonal().normalized()
    w = t.cross(u)
    bm = bmesh.new()
    V._ring(bm, c + t * 0.05, t, 0.185, 0.045, 0.040, 18)
    V._ring(bm, c + t * 0.05, t, 0.040, 0.075, 0.030, 10)
    for j in range(5):
        e = u * math.cos(math.tau * j / 5) + w * math.sin(math.tau * j / 5)
        K._horn(bm, [c + t * 0.05 + e * (0.04 + 0.17 * q) for q in (0, 0.5, 0.9, 1.0)], 0.030)
    K._horn(bm, [c - t * 0.14, c - t * 0.02, c + t * 0.10], 0.050)
    o = V._skinned("Rust_Valve", bm, ["boss_iron"], arm, "body")
    K._paint(o, [IRON] * len(o.data.vertices))
    for name, bone, a, b, r in (("PipeA", "body", (-0.30, 0.52, 0.80), (-0.44, 0.86, 1.10), 0.060), ("PipeB", "chest", (0.24, -0.36, 0.92), (0.36, -0.22, 1.20), 0.045), ("PipeC", "body", (0.14, 0.62, 0.84), (0.34, 0.92, 1.00), 0.040)):
        E._pipe(arm, f"Rust{name}", bone, a, b, r)
    bm = bmesh.new()
    V._ring(bm, Vector((-0.80, 0.24, 0.33)), Vector((0.05, 0.85, -0.52)), 0.115, 0.050, 0.030, 14)
    for k in range(4):
        a = Vector((-0.80 + 0.05 * (k - 1.5), 0.24, 0.20))
        K._horn(bm, [a, a + Vector((0, 0.02, -0.07)), a + Vector((0, 0.05, -0.15))], 0.018)
    o = V._skinned("Rust_Shackle", bm, ["boss_iron"], arm, "shin_r")
    K._paint(o, [IRON] * len(o.data.vertices))


def _webs(arm) -> None:
    """물갈퀴와 등지느러미, 턱 밑과 옆구리에 늘어진 녹물 이끼."""
    for s, x in (("l", 1), ("r", -1)):
        for bone, c, tips in ((f"toe_{s}", (0.76, 0.36), ((-0.16, -0.34), (0.02, -0.42), (0.18, -0.36), (0.28, -0.20))), (f"hand_{s}", (0.60, -0.70), ((-0.17, -0.20), (-0.05, -0.28), (0.08, -0.27), (0.19, -0.16)))):
            for (ax, ay), (bx, by) in zip(tips, tips[1:]):
                rows, cols = [], []
                for i in range(5):
                    q = 0.25 + 0.68 * i / 4
                    rows.append([Vector((x * (c[0] + q * (ax + (bx - ax) * v)), c[1] + q * (ay + (by - ay) * v) * (1 - 0.18 * math.sin(math.pi * v) * q), 0.040)) for v in (0, 0.5, 1)])
                    cols.append([RUST_LIT * (0.9 - 0.4 * q)] * 3)
                E._sheet(f"Rust_Web_{bone}_{ax}", arm, rows, cols, [[{bone: 1.0}] * 3] * 5)
    rows, cols, ws = [], [], []
    for i in range(12):                                                              # 꼬리 지느러미
        u = i / 11
        y, z = 0.92 + 0.72 * u, 0.50 - 0.34 * u
        h = 0.05 + 0.15 * math.sin(math.pi * min(u * 1.05, 1.0)) * (0.8 + 0.2 * math.cos(i * 2.2))
        rows.append([Vector((0, y, z)), Vector((0.012 * math.sin(i), y + 0.03, z + h * 0.6)), Vector((0.02 * math.sin(i * 1.7), y + 0.06, z + h))])
        cols.append([RUST * 0.7, RUST, RUST_LIT])
        ws.append([{"tail" if y < 1.16 else "tail_1": 1.0}] * 3)
    E._sheet("Rust_TailFin", arm, rows, cols, ws)
    rng = random.Random(7)
    bm, col, wt = bmesh.new(), {}, []
    for i in range(34):
        a = math.pi * (0.08 + 0.84 * i / 33)
        p = Vector((0.34 * math.cos(a), -0.86 - 0.32 * math.sin(a), 0.565))
        K._tuft(bm, col, None, p, Vector((0.25 * math.cos(a), -0.12, -1)).normalized(), Vector((math.cos(a), -math.sin(a), 0.1)).normalized(), rng.uniform(0.10, 0.26), 0.014, 0.08, tuple(RUST * 0.8), tuple(HIDE * 0.7))
        wt += [{"jaw": 1.0}] * 5
    for i in range(46):
        x = 1 if i % 2 else -1
        y = -0.30 + 0.98 * (i / 45)
        K._tuft(bm, col, None, Vector((x * (0.47 + 0.03 * math.sin(i)), y, 0.55 + 0.05 * math.sin(i * 2.3))), Vector((0.2 * x, 0.1, -1)).normalized(), Vector((x, 0, 0.2)).normalized(), rng.uniform(0.14, 0.32), 0.017, 0.06, tuple(HIDE), tuple(RUST_LIT * 0.7))
        wt += [{"body" if y > -0.05 else "chest": 1.0}] * 5
    bm.verts.index_update()
    cols = [col[v] for v in bm.verts]
    o = H._new_object("Rust_Weed", bm, ["beast_tuft"], arm)
    o.data.materials[0].use_backface_culling = False
    K._paint(o, cols)
    H._skin(o, arm, wt)


def _eyes(arm) -> None:
    """눈썹 뼈 밑에 반쯤 묻힌 검은 눈, 가로로 찢어진 빛."""
    at = [(x * 0.325, -0.800, 0.915) for x in (1, -1)]
    _blob("Rust_Eyes", arm, [("head", c, (0.050, 0.056, 0.048)) for c in at], "beast_chitin", lambda p, h: np.array((0.030, 0.014, 0.008)), 14)
    _blob("Rust_Slits", arm, [("head", (c[0] + math.copysign(0.022, c[0]), c[1] - 0.026, c[2] + 0.004), (0.031, 0.036, 0.009)) for c in at], "rust_gut", lambda p, h: np.array((0.95, 0.50, 0.14)), 10)


def _gills(arm) -> None:
    """목 뒤의 겉아가미 여섯: 굵은 대에 붉은 실이 두 줄로 난다. 성나면 펼친다."""
    rng = random.Random(3)
    for s, x in (("l", 1), ("r", -1)):
        bm, rs = bmesh.new(), []
        fr, col, wt = bmesh.new(), {}, []
        for i, (d, ln) in enumerate((((0.80, 0.35, 0.75), 0.44), ((0.95, 0.42, 0.30), 0.48), ((0.90, 0.50, -0.12), 0.36))):
            root = Vector((x * 0.32, -0.42, 0.86 - 0.085 * i))
            d = Vector((d[0] * x, d[1], d[2])).normalized()
            pts = [root + d * ln * t + Vector((0, 0.10 * t * t, -0.10 * t * t)) for t in (j / 8 for j in range(9))]
            K._horn(bm, pts, 0.034)
            rs.append(9)
            up = d.cross(Vector((0, 1, 0))).normalized()
            for j in range(26):
                t = 0.14 + 0.84 * (j // 2) / 12
                k = min(int(t * 8), 7)
                p = pts[k].lerp(pts[k + 1], t * 8 - k)
                e = (up * (1 if j % 2 else -1) + d * 0.55 + Vector((0, 0.35, 0))).normalized()
                K._tuft(fr, col, None, p, e, Vector((0, -1, 0.2)).normalized(), rng.uniform(0.10, 0.17) * (1.15 - 0.6 * t), 0.017, 0.10, tuple(RUST_LIT * 0.9), tuple(np.array((0.42, 0.075, 0.030))))
                wt += [{f"gill_{s}": 1.0}] * 5
        E._paint_rows(V._skinned(f"Rust_Gill_{s}", bm, ["beast_hide"], arm, f"gill_{s}"), rs, HIDE, RUST_LIT, 0.0)
        fr.verts.index_update()
        cols = [col[v] for v in fr.verts]
        o = H._new_object(f"Rust_Frill_{s}", fr, ["beast_tuft"], arm)
        o.data.materials[0].use_backface_culling = False
        K._paint(o, cols)
        H._skin(o, arm, wt)


def build(arm) -> None:
    f = _mother_flesh(arm)
    _mouth(arm)
    _brood(arm, f)
    _junk(arm)
    _webs(arm)
    _eyes(arm)
    _gills(arm)


# ------------------------------------------------------------------ 부푼 포자등

ROOTS, JOINTS = 6, 3
CAP, CAP_DARK = np.array((0.30, 0.185, 0.075)), np.array((0.052, 0.040, 0.026))
VEIL = np.array((0.21, 0.150, 0.075))


def _root(i: int, j: float) -> Vector:
    a = math.tau * i / ROOTS + 0.26
    r = 0.23 - 0.05 * j + 0.03 * math.sin(i * 2.1 + j)
    return Vector((r * math.cos(a), r * math.sin(a), 1.22 - 0.30 * j))


def puff_bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0, 1.16), (0, 0, 1.40)), ("cap", "body", (0, 0, 1.30), (0, 0, 1.78)), ("core", "body", (0, 0, 1.30), (0, 0, 1.44))]
    for i in range(ROOTS):
        for j in range(JOINTS):
            out.append((f"vine_{i}_{j}", f"vine_{i}_{j - 1}" if j else "body", _root(i, j), _root(i, j + 1)))
    return out


def _cap_r(u: float) -> tuple:
    """갓의 옆모습: u 0 꼭대기 ~ 1 가장자리 → (반지름, 높이)."""
    a = u * math.pi * 0.60
    return 0.46 * math.sin(a) ** 0.92 * (1 + 0.05 * math.sin(a * 6)), 1.36 + 0.40 * math.cos(a)


def build_puff(arm) -> None:
    rng = random.Random(19)
    n, m = 34, 90
    us = np.linspace(0.0, 1.0, n + 1) ** 0.85
    an = -math.tau * (np.arange(m + 1) % m) / m                                       # 겉면이 밖을 보게 거꾸로 돈다
    prof = np.array([_cap_r(max(u, 1e-3)) for u in us])
    p = np.stack([prof[:, :1] * np.cos(an), prof[:, :1] * np.sin(an), np.repeat(prof[:, 1:], m + 1, 1)], -1)
    u = us[:, None]
    cell = np.array([(r * math.cos(a), r * math.sin(a), z) for k in range(64) for a, (r, z) in ((k * 2.399, _cap_r(0.16 + 0.82 * ((k + 0.5) / 64) ** 0.62)),)])
    size = 0.040 + 0.030 * ((np.arange(64) * 7) % 5) / 4
    d = (np.linalg.norm(p[:, :, None] - cell[None, None], axis=-1) / size).min(-1)       # 물집: 훤히 비치는 얇은 자리
    blister = np.sqrt(np.clip(1 - d ** 2, 0, 1))
    rough = R._noise(p, 5, (6, 12, 22))
    rib = np.cos(an * 10)[None] * R._step(u, 0.35, 1.0)
    sag = (0.045 * np.sin(an * 5) + 0.020 * np.sin(an * 13 + 1))[None] * u ** 3
    k = 1 + 0.045 * rib + 0.055 * blister + 0.050 * rough
    p = np.stack([p[..., 0] * k, p[..., 1] * k, p[..., 2] - sag + 0.020 * blister * (1 - u)], -1)
    skin = CAP_DARK * (1 + 1.4 * np.clip(rough, -0.5, 1))[..., None] + (np.array((0.090, 0.085, 0.040)) - CAP_DARK) * R._step(-u, -0.55, -0.05)[..., None]
    lit = R._step(blister, 0.25, 0.75) * (0.35 + 0.65 * u) + 0.55 * R._step(u, 0.80, 1.0) * (0.6 - 0.4 * rib)
    tint = np.clip(skin + (CAP * 1.25 - skin) * np.clip(lit, 0, 1)[..., None], 0.008, 1)
    rows, cols = [[Vector(v) for v in row] for row in p], [list(row) for row in tint]
    E._sheet("Puff_Cap", arm, rows, cols, [[{"cap": 1.0}] * (m + 1)] * (n + 1), "puff_gut")
    # 가장자리에서 찢겨 늘어진 막
    for j in range(20):
        a0 = int(j * m / 20 + rng.uniform(0, 2))
        w, ln = rng.choice((2, 3, 3, 4)), rng.uniform(0.10, 0.34)
        g, gc = [], []
        for i in range(6):
            t = i / 5
            q = []
            for c in range(w + 1):
                v = rows[-1][(a0 + c) % m]
                mid = rows[-1][(a0 + w // 2) % m]
                x = v.lerp(mid, 0.75 * t ** 1.4)
                q.append(Vector((x.x * (0.97 - 0.10 * t), x.y * (0.97 - 0.10 * t), x.z - 0.01 - ln * t * (1 - 0.25 * abs(c - w / 2) / w) + 0.012 * math.sin(4 * t + c))))
            g.append(q)
            gc.append([VEIL * (1.1 - 0.75 * t)] * (w + 1))
        E._sheet(f"Puff_Rag_{j}", arm, g, gc, [[{"cap": 1 - 0.45 * i / 5, "body": 0.45 * i / 5}] * (w + 1) for i in range(6)], "eater_fin")
    # 갓 밑 주름과 말린 가장자리
    rim = rows[-1]
    lip = [[v.copy() for v in rim], [Vector((v.x * 0.94, v.y * 0.94, v.z - 0.030)) for v in rim], [Vector((v.x * 0.84, v.y * 0.84, v.z + 0.012)) for v in rim]]
    E._sheet("Puff_Lip", arm, lip, [[CAP_DARK * 1.2] * (m + 1), [CAP * 0.9] * (m + 1), [CAP_DARK] * (m + 1)], [[{"cap": 1.0}] * (m + 1)] * 3, "eater_fin")
    for j in range(30):
        a = math.tau * j / 30
        g = []
        for i in range(5):
            r = 0.13 + 0.255 * i / 4
            g.append([Vector((r * math.cos(a), r * math.sin(a), 1.245 + 0.05 * math.sin(math.pi * i / 4) + dz)) for dz in (0.0, 0.085 - 0.008 * i)])
        E._sheet(f"Puff_Gill_{j}", arm, g, [[VEIL * 0.7, CAP_DARK]] * 5, [[{"cap": 0.6, "body": 0.4}] * 2] * 5, "eater_fin")
    # 갓 위의 작은 포자 주머니들
    pods = []
    for k in range(13):
        a, u = 0.7 + 0.42 * (k % 4) + 2.1 * (k // 4), 0.10 + 0.13 * (k % 4) + 0.10 * (k // 4)
        r, z = _cap_r(u)
        s = rng.uniform(0.022, 0.062)
        pods.append(("cap", (r * math.cos(a), r * math.sin(a), z + s * 0.10), (s * 1.1, s * 1.1, s)))
    _blob("Puff_Pods", arm, pods, "beast_hide", lambda p, h: np.clip(CAP_DARK * 0.8 + (CAP * 0.45 - CAP_DARK) * (0.5 + 0.5 * h), 0.01, 1), 10)
    bm = bmesh.new()
    for _, c, r in pods:                                                             # 주머니 끝의 터진 구멍
        V._ring(bm, Vector(c) + Vector((0, 0, r[2] * 0.95)), Vector((0.05, 0.02, 1)), r[0] * 0.28, 0.012, r[0] * 0.22, 8)
    o = V._skinned("Puff_Mouths", bm, ["beast_chitin"], arm, "cap")
    K._paint(o, [CAP_DARK * 0.4] * len(o.data.vertices))
    # 삼킨 수로 등: 쇠 틀과 켜진 알맹이
    bm = bmesh.new()
    for z, r in ((1.10, 0.115), (1.36, 0.125), (1.41, 0.070)):
        V._ring(bm, Vector((0, 0, z)), Vector((0.03, 0, 1)), r, 0.026, 0.022, 14)
    for j in range(6):
        a = math.tau * j / 6
        K._horn(bm, [Vector((0.125 * math.cos(a), 0.125 * math.sin(a), 1.09 + 0.28 * t)) for t in (0, 0.33, 0.66, 0.95, 1.0)], 0.017)
    K._horn(bm, [Vector((0, 0, 1.09)), Vector((0, 0, 1.02)), Vector((0.02, 0, 0.93)), Vector((0.05, 0, 0.88))], 0.032)
    o = V._skinned("Puff_Cage", bm, ["boss_iron"], arm, "body")
    K._paint(o, [IRON] * len(o.data.vertices))
    _blob("Puff_Core", arm, [("core", (0, 0, 1.235), (0.080, 0.080, 0.105))], "puff_gut", lambda p, h: np.array((1.0, 0.72, 0.30)), 14)
    # 뿌리 여섯: 굵은 줄기에 잔뿌리
    for i in range(ROOTS):
        bm, rs = bmesh.new(), []
        pts = [_root(i, 3.0 * t / 14) + Vector((0.022 * math.sin(t * 1.3 + i), 0.022 * math.cos(t * 1.1 + i), 0)) for t in range(15)]
        K._horn(bm, pts, 0.036)
        rs.append(15)
        for t in range(2, 14):
            d = Vector((math.cos(t * 2.4 + i), math.sin(t * 2.4 + i), -0.9)).normalized()
            ln = 0.055 + 0.05 * ((t * 7 + i) % 3) / 2
            K._horn(bm, [pts[t] + d * ln * q + Vector((0, 0, -0.07 * q * q)) for q in (0, 0.4, 0.75, 1.0)], 0.0065)
            rs.append(4)
        bm.verts.index_update()
        zs = [v.co.z for v in bm.verts]
        o = H._new_object(f"Puff_Vine_{i}", bm, ["beast_hide"], arm)
        E._paint_rows(o, rs, CAP_DARK * 0.9, VEIL * 0.8, 0.0)
        ws = []
        for z in zs:
            k = min(max((1.22 - z) / 0.30, 0.0), JOINTS - 1e-3)
            a, u = int(k), k - int(k)
            w = {f"vine_{i}_{a}": 1.0}
            if u > 0.7 and a + 1 < JOINTS:
                w = {f"vine_{i}_{a}": 1 - (u - 0.7) / 0.6, f"vine_{i}_{a + 1}": (u - 0.7) / 0.6}
            elif u < 0.3 and a:
                w = {f"vine_{i}_{a}": 0.5 + u / 0.6, f"vine_{i}_{a - 1}": 0.5 - u / 0.6}
            ws.append(w)
        H._skin(o, arm, ws)
