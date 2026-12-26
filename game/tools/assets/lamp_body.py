"""등불을 삼키는 자(lamp_eater, g1.3.672)의 뼈대와 몸: 긴 목을 세우고 두 다리로 선, 등불을 통째로 삼키는 큰 새 같은 짐승.

수로의 포식자(엎드려 기는 긴 물짐승)와 한눈에 갈리게: 두 다리로 곧추서고, 몸보다 긴 목이 위로 굽어 오른다.
  머리 = 접힌 우산 같은 큰 부리턱(위는 뼈, 아래는 살 주머니) · 목 = 그을린 검은 살, 앞쪽은 얇게 늘어나 속이 비침(재질 lamp_gut)
  목주머니 속 = 삼킨 등 셋(쇠 틀이 살을 밀고 불거짐) · 어깨 = 잿빛 깃 망토 · 팔 = 등을 쥐어 뜯는 긴 갈고리 손가락 셋
본 것: 넓적부리황새(부리와 선 자세), 풍선장어(제 몸보다 큰 턱과 목주머니), 군함새의 목주머니, 왜가리의 목 접기.
단위 = 뼈대 m(게임 크기는 balance enemies.lamp_eater.scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only lamp_eater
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

NECK = 5
NECK_PTS = [(0, -0.24, 2.00), (0, -0.44, 2.22), (0, -0.50, 2.50), (0, -0.45, 2.78), (0, -0.46, 3.03), (0, -0.60, 3.22)]
SOOT, SOOT_LIT = np.array((0.052, 0.040, 0.036)), np.array((0.150, 0.105, 0.080))     # 그을린 목과 머리
POUCH = np.array((0.42, 0.18, 0.08))                                                  # 늘어난 목주머니
HIDE, HIDE_LOW = np.array((0.175, 0.112, 0.074)), np.array((0.082, 0.052, 0.036))       # 몸, 다리 아래
ASH, ASH_TIP = (0.050, 0.034, 0.027), (0.225, 0.150, 0.092)                                # 깃 망토
DARK, DARK_TIP = (0.045, 0.028, 0.022), (0.19, 0.095, 0.045)                             # 목덜미 갈기, 꼬리깃
BONE, BONE_OLD = np.array((0.56, 0.49, 0.36)), np.array((0.235, 0.165, 0.105))
IRON = np.array((0.205, 0.180, 0.150))
LEG = {"hip": (0.23, 0.10, 1.20), "knee": (0.34, -0.24, 0.84), "hock": (0.33, 0.28, 0.50), "ball": (0.34, -0.04, 0.09), "toe": (0.35, -0.38, 0.05)}
ARM = {"sh": (0.30, -0.12, 1.86), "el": (0.70, 0.16, 1.55), "wr": (0.74, -0.34, 1.20), "tip": (0.72, -0.62, 0.98)}


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0.12, 1.22), (0, 0.04, 1.55)), ("chest", "body", (0, 0.04, 1.55), (0, -0.20, 1.98))]
    for i in range(NECK):
        out.append((f"neck_{i}", f"neck_{i - 1}" if i else "chest", NECK_PTS[i], NECK_PTS[i + 1]))
    out += [("head", f"neck_{NECK - 1}", NECK_PTS[-1], (0, -1.42, 3.10)), ("jaw", "head", (0, -0.62, 3.13), (0, -1.36, 2.99)),
            ("pouch", "neck_1", (0, -0.62, 2.62), (0, -0.78, 2.30)), ("gut", "pouch", (0, -0.62, 2.40), (0, -0.62, 2.10)),
            ("tail", "body", (0, 0.38, 1.28), (0, 1.02, 1.00))]
    for s, x in (("l", 1), ("r", -1)):
        g = {k: (v[0] * x, v[1], v[2]) for k, v in {**LEG, **ARM}.items()}
        out += [(f"thigh_{s}", "body", g["hip"], g["knee"]), (f"shin_{s}", f"thigh_{s}", g["knee"], g["hock"]), (f"tars_{s}", f"shin_{s}", g["hock"], g["ball"]), (f"toe_{s}", f"tars_{s}", g["ball"], g["toe"]),
                (f"arm_{s}", "chest", g["sh"], g["el"]), (f"fore_{s}", f"arm_{s}", g["el"], g["wr"]), (f"hand_{s}", f"fore_{s}", g["wr"], g["tip"])]
    return out


def _axis(p):
    """목 줄기 가운데의 앞뒤 자리(높이로)."""
    zs, ys = [q[2] for q in NECK_PTS], [q[1] for q in NECK_PTS]
    return np.interp(p[..., 2], zs, ys)


def _pouch(p):
    """목 앞쪽의 얇게 늘어난 살(0 = 그을린 살, 1 = 속이 비침)."""
    front = _axis(p) - 0.03 + 0.035 * R._noise(p, 3, (6, 11)) - p[..., 1]
    return R._step(front, 0.0, 0.11) * R._step(p[..., 2], 1.92, 2.08) * R._step(-p[..., 2], -3.10, -2.98) * (np.abs(p[..., 0]) < 0.42) * R._step(-p[..., 1], 0.30, 0.42)


def _sooty(p):
    """목과 머리에서 어깨로 내려오며 옅어지는 그을음."""
    return R._step(p[..., 2] + 0.10 * R._noise(p, 4, (5, 9)), 1.78, 2.12) * R._step(-p[..., 1], -0.05, 0.16)


def _relief(p):
    up = _pouch(p)
    ring = np.sin(p[..., 2] * 46 + 1.4 * R._noise(p, 5, (4, 7)))
    wart = np.clip(R._noise(p, 9, (17, 23, 31)) - 0.2, 0, 1)
    scale = np.sin(p[..., 2] * 88) * R._step(-p[..., 2], -0.62, -0.42)                    # 정강이의 비늘 마디
    return (1 - up) * (0.008 * ring * R._step(p[..., 2], 2.0, 2.2) + 0.014 * wart + 0.005 * scale) + up * 0.012 * R._vein(p)


def _color(p, ao):
    up, soot = _pouch(p)[:, None], _sooty(p)[:, None]
    skin = HIDE_LOW + (HIDE - HIDE_LOW) * R._step(p[:, 2:3], 0.45, 1.15)
    mott = np.clip(R._noise(p, 21, (5, 9, 14)) * 2.0 - 0.4, 0, 1)[:, None]
    skin = skin * (1 - 0.38 * mott)
    black = SOOT + (SOOT_LIT - SOOT) * np.clip(R._noise(p, 12, (7, 15)) * 1.6, 0, 1)[:, None]
    skin = skin + (black - skin) * soot
    skin = skin * (1 + 0.25 * R._noise(p, 8, (13, 27))[:, None])
    thin = POUCH * (1 - 0.6 * R._vein(p)[:, None])
    return (skin * (1 - up) + thin * up) * ao[:, None]


def _torso(arm):
    f = K.Flesh()
    f.ball("body", (0, 0.12, 1.32), (0.27, 0.36, 0.30), 0.10, -20)
    f.ball("chest", (0, -0.06, 1.70), (0.34, 0.34, 0.34), 0.11, 10)
    f.ball("chest", (0, -0.24, 1.76), (0.19, 0.19, 0.27), 0.09)                          # 용골처럼 솟은 가슴뼈
    f.rod("tail", (0, 0.36, 1.32), (0, 0.62, 1.18), 0.13, 0.05, 0.08)
    rs = [0.215, 0.165, 0.135, 0.120, 0.115, 0.125]
    for i in range(NECK):
        f.rod(f"neck_{i}", NECK_PTS[i], NECK_PTS[i + 1], rs[i], rs[i + 1], 0.09)
    # 목주머니: 삼킨 등 셋의 무게로 늘어졌다
    f.ball("gut", (0, -0.66, 2.36), (0.27, 0.23, 0.30), 0.10)
    f.ball("pouch", (0, -0.60, 2.66), (0.20, 0.17, 0.22), 0.09)
    f.ball("gut", (0.10, -0.74, 2.24), (0.17, 0.16, 0.19), 0.07)
    f.ball("neck_4", (0, -0.68, 2.98), (0.13, 0.14, 0.16), 0.08)
    # 머리: 좁은 이마, 넓은 볼, 크게 벌어지는 부리턱의 뿌리
    f.ball("head", (0, -0.64, 3.26), (0.165, 0.21, 0.145), 0.06, 6)
    f.ball("head", (0, -0.92, 3.235), (0.200, 0.24, 0.085), 0.06, -8)
    f.ball("head", (0, -1.20, 3.175), (0.165, 0.22, 0.058), 0.05, -12)
    for x in (1, -1):
        f.ball("head", (x * 0.135, -0.68, 3.19), (0.075, 0.13, 0.10), 0.04)
        f.ball("head", (x * 0.120, -0.74, 3.335), (0.050, 0.075, 0.040), 0.03)          # 눈두덩
    for s, x in (("l", 1), ("r", -1)):
        g = {k: (v[0] * x, v[1], v[2]) for k, v in {**LEG, **ARM}.items()}
        f.ball("body", (x * 0.20, 0.10, 1.24), (0.16, 0.22, 0.22), 0.08)
        f.rod(f"thigh_{s}", g["hip"], g["knee"], 0.155, 0.090, 0.05)
        f.rod(f"shin_{s}", g["knee"], (x * 0.335, 0.04, 0.67), 0.088, 0.078, 0.03)
        f.rod(f"shin_{s}", (x * 0.335, 0.04, 0.67), g["hock"], 0.074, 0.052, 0.03)
        f.rod(f"tars_{s}", g["hock"], g["ball"], 0.050, 0.044, 0.03)
        f.ball(f"tars_{s}", g["hock"], (0.058, 0.070, 0.066), 0.03)
        f.ball(f"toe_{s}", (x * 0.34, -0.07, 0.075), (0.075, 0.085, 0.060), 0.04)
        for dx, dy in ((-0.17, -0.27), (0.01, -0.37), (0.19, -0.25)):
            f.rod(f"toe_{s}", (x * 0.34, -0.07, 0.07), (x * (0.34 + dx), -0.07 + dy, 0.040), 0.046, 0.032, 0.03)
        f.rod(f"toe_{s}", (x * 0.34, -0.02, 0.07), (x * 0.33, 0.17, 0.040), 0.040, 0.028, 0.03)
        f.ball("chest", (x * 0.27, -0.10, 1.84), (0.15, 0.17, 0.15), 0.07)
        f.rod(f"arm_{s}", g["sh"], g["el"], 0.100, 0.058, 0.05)
        f.rod(f"fore_{s}", g["el"], g["wr"], 0.062, 0.042, 0.03)
        f.ball(f"hand_{s}", (x * 0.74, -0.39, 1.16), (0.055, 0.080, 0.050), 0.03)
        for k, (dx, dz) in enumerate(((-0.10, -0.02), (0.0, 0.03), (0.10, -0.04))):
            f.rod(f"hand_{s}", (x * 0.74, -0.40, 1.16), (x * (0.74 + dx), -0.60, 1.06 + dz), 0.030, 0.022, 0.02)
    f.relief = _relief
    o = R._sculpt("Lamp_Body", f, arm, (-0.96, -1.52, -0.02), (0.96, 0.80, 3.50), 0.023, 15000, _color, 0.035, "beast_hide")
    o.data.materials.append(H._material("lamp_gut"))
    c = np.array([q.center for q in o.data.polygons])
    for q, k in zip(o.data.polygons, _pouch(c)):
        q.material_index = 1 if k > 0.04 else 0
    return f


def _beak(arm) -> None:
    """부리턱: 위는 갈고리 끝의 뼈 부리, 아래는 뼈 테에 살 주머니가 늘어진다. 가장자리는 톱니."""
    def shell(name: str, bone: str, rows: list, cols: list, mat: str) -> None:
        bm = bmesh.new()
        vs = [[bm.verts.new(p) for p in r] for r in rows]
        for a, b in zip(vs, vs[1:]):
            for j in range(len(a) - 1):
                bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        o = V._skinned(name, bm, [mat], arm, bone)
        o.data.materials[0].use_backface_culling = False
        K._paint(o, [c for r in cols for c in r])
        for q in o.data.polygons:
            q.use_smooth = True
    n, m = 18, 12
    up_r, up_c, lo_r, lo_c = [], [], [], []
    for i in range(n + 1):
        u = i / n
        y = -0.80 - 0.86 * u
        wide = 0.205 * (1 - 0.72 * u ** 1.7) * (1 + 0.22 * math.sin(math.pi * min(u * 1.5, 1)))
        z = 3.185 - 0.155 * u - 0.10 * max(u - 0.82, 0) / 0.18 * u
        ru, cu, rl, cl = [], [], [], []
        for j in range(m + 1):
            a = math.pi * j / m
            high = (0.125 - 0.060 * u) * math.sin(a) ** 0.75
            ru.append(Vector((wide * math.cos(a), y, z + high)))
            k = 0.5 + 0.5 * math.sin(a) + 0.12 * math.sin(i * 1.9 + j)
            cu.append(np.clip(BONE_OLD + (BONE - BONE_OLD) * (0.15 + 0.85 * u) * k, 0.01, 1))
            sag = (0.050 + 0.150 * math.sin(math.pi * (1 - u) ** 0.8) * (u < 1)) * math.sin(a) ** 0.8
            rl.append(Vector((wide * 0.93 * math.cos(a), y + 0.03, z - 0.030 - sag)))
            t = math.sin(a)
            cl.append(np.clip(BONE_OLD * 1.3 * (1 - t) + POUCH * 0.75 * t, 0.01, 1))
        up_r.append(ru)
        up_c.append(cu)
        lo_r.append(rl)
        lo_c.append(cl)
    shell("Lamp_BeakUp", "head", up_r, up_c, "beast_chitin")
    shell("Lamp_BeakLow", "jaw", lo_r, lo_c, "lamp_gut")
    # 아래턱의 뼈 테와 부리 끝 갈고리, 톱니
    for x in (1, -1):
        bm = bmesh.new()
        K._horn(bm, [lo_r[i][0 if x > 0 else m] + Vector((0, 0, 0.004)) for i in range(0, n + 1, 2)], 0.030)
        E._paint_rows(V._skinned(f"Lamp_JawRim_{x}", bm, ["beast_chitin"], arm, "jaw"), [n // 2 + 1], BONE_OLD, BONE)
    bm, rows = bmesh.new(), []
    K._horn(bm, [Vector((0, -1.60 - 0.12 * t + 0.05 * t * t, 3.045 - 0.19 * t * t)) for t in (j / 7 for j in range(8))], 0.055)
    rows.append(8)
    for x in (0, m):
        for i in range(3, n - 1):
            a = up_r[i][x]
            K._horn(bm, [a + Vector((0, 0.03 * t, -0.055 * t)) for t in (0, 0.33, 0.66, 1.0)], 0.014)
            rows.append(4)
    E._paint_rows(V._skinned("Lamp_Hook", bm, ["beast_chitin"], arm, "head"), rows, BONE * 0.7, BONE * 1.15, 0.0)
    # 눈: 삼킨 불빛이 비치는 작은 눈
    bm = bmesh.new()
    for x in (1, -1):
        for v in bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.024)["verts"]:
            v.co += Vector((x * 0.162, -0.775, 3.318))
    V._skinned("Lamp_Eyes", bm, ["foe_glow_lamp"], arm, "head")


def _plumes(arm, f, rng) -> None:
    """깃: 어깨의 잿빛 망토, 목덜미의 검은 갈기, 넓적다리 덮개, 꼬리깃."""
    def coat(name: str, spots: list) -> None:
        bm, col, ws = bmesh.new(), {}, []
        for c, flow, up, ln, w, lift, root, tip in spots:
            r = rng.uniform(0.82, 1.18)
            K._tuft(bm, col, None, Vector(c), Vector(flow).normalized(), Vector(up).normalized(), ln * r, w * r, lift, tuple(v * rng.uniform(0.8, 1.15) for v in root), tuple(v * rng.uniform(0.8, 1.1) for v in tip))
            ws += [f.weights(np.array([c]), 0.05)[0]] * 5
        bm.verts.index_update()
        cols = [col[v] for v in bm.verts]
        o = H._new_object(name, bm, ["beast_tuft"], arm)
        o.data.materials[0].use_backface_culling = False
        K._paint(o, cols)
        H._skin(o, arm, ws)
    def skin(cx: float, cy: float, z: float, ang: float) -> Vector:
        """그 높이에서 밖에서 안으로 들어오며 처음 살에 닿는 자리."""
        r = np.arange(0.62, 0.02, -0.01)
        d = f.field(np.stack([cx + r * math.cos(ang), cy + r * math.sin(ang), np.full_like(r, z)], -1))
        hit = np.nonzero(d < 0.012)[0]
        q = float(r[hit[0]]) if len(hit) else 0.05
        return Vector((cx + q * math.cos(ang), cy + q * math.sin(ang), z))
    mantle = []
    for ring in range(19):                                                             # 아래 줄부터 겹쳐 올라간다
        u = ring / 18
        z = 2.16 - 0.80 * u
        cy = -0.34 + 0.40 * min(u * 1.6, 1.0)
        for k in range(26):
            a = math.tau * (k + 0.5 * (ring % 2)) / 26
            if math.sin(a) < -0.72 and u > 0.12:                                       # 앞은 가슴뼈가 드러난다
                continue
            c = skin(0.0, cy, z, a)
            shade = 0.72 + 0.5 * ((ring + k // 2) % 3 == 0) + 0.25 * u
            mantle.append((c, (0.34 * math.cos(a), 0.34 * math.sin(a) + 0.12, -1.0), (math.cos(a), math.sin(a), 0.5), 0.20 + 0.22 * u, 0.046 + 0.012 * u, 0.16,
                           tuple(v * shade for v in ASH), tuple(v * shade for v in ASH_TIP)))
    coat("Lamp_Mantle", mantle)
    mane = []
    for i in range(34):
        u = i / 33
        z = 1.98 + 1.30 * u
        y = float(np.interp(z, [q[2] for q in NECK_PTS], [q[1] for q in NECK_PTS]))
        for x in (-0.07, -0.025, 0.025, 0.07):
            mane.append(((x, y + 0.10 + 0.03 * (1 - u), z), (x * 5, 0.75, -0.62), (x * 2, 1, 0.4), 0.20 + 0.10 * math.sin(math.pi * u), 0.020, 0.30, DARK, DARK_TIP))
    coat("Lamp_Mane", mane)
    low = []
    for s, x in (("l", 1), ("r", -1)):
        for i in range(8):
            for k in range(9):
                a, u = math.tau * k / 9, i / 7
                c = Vector(LEG["hip"]).lerp(Vector(LEG["knee"]), u * 0.85)
                r = 0.150 - 0.055 * u
                low.append(((x * (c.x + r * math.cos(a)), c.y + r * math.sin(a), c.z), (0.25 * x * math.cos(a), 0.25 * math.sin(a), -1), (x * math.cos(a), math.sin(a), 0.2), 0.20, 0.034, 0.08, ASH, ASH_TIP))
        for i in range(12):                                                           # 팔 뒤로 늘어진 긴 깃: 접은 날개의 자취
            u = i / 11
            c = Vector(ARM["sh"]).lerp(Vector(ARM["el"]), min(u * 2, 1)) if u < 0.5 else Vector(ARM["el"]).lerp(Vector(ARM["wr"]), (u - 0.5) * 2)
            for off in (-0.02, 0.02):
                low.append(((x * (c.x + off), c.y + 0.03, c.z - 0.02), (0.25 * x, 0.42, -1.0), (x, 0.4, 0.1), 0.62 - 0.30 * abs(u - 0.45), 0.046, 0.05, ASH, DARK_TIP))
    coat("Lamp_Down", low)
    tail = []
    for k in range(13):
        a = (k - 6) / 6
        tail.append(((0.10 * a, 0.52, 1.22 - 0.02 * abs(a)), (0.75 * a, 1.0, -0.35), (0, 0.2, 1), 0.74 - 0.14 * abs(a), 0.055, 0.05, DARK, ASH))
    coat("Lamp_Tail", tail)


def _claws(arm) -> None:
    for s, x in (("l", 1), ("r", -1)):
        bm, rows = bmesh.new(), []
        for dx, dz in ((-0.10, -0.02), (0.0, 0.03), (0.10, -0.04)):                       # 등을 쥐어 뜯는 갈고리
            a = Vector((x * (0.74 + dx), -0.59, 1.065 + dz))
            K._horn(bm, [a + Vector((x * dx * 0.5 * t, -0.24 * math.sin(t * 1.5), 0.05 * math.sin(t * 3.1) - 0.34 * t * t)) for t in (j / 8 for j in range(9))], 0.030)
            rows.append(9)
        E._paint_rows(V._skinned(f"Lamp_Hooks_{s}", bm, ["beast_chitin"], arm, f"hand_{s}"), rows, SOOT_LIT, BONE)
        bm, rows = bmesh.new(), []
        for dx, dy in ((-0.17, -0.27), (0.01, -0.37), (0.19, -0.25), (-0.01, 0.24)):
            a = Vector((x * (0.34 + dx), -0.07 + dy, 0.045))
            d = Vector((x * dx, dy, 0)).normalized()
            K._horn(bm, [a + d * 0.15 * t + Vector((0, 0, 0.05 * math.sin(t * 2.6) - 0.045 * t)) for t in (j / 6 for j in range(7))], 0.030)
            rows.append(7)
        E._paint_rows(V._skinned(f"Lamp_Talons_{s}", bm, ["beast_chitin"], arm, f"toe_{s}"), rows, SOOT_LIT, BONE)


def _cage(arm, name: str, bone: str, c, tilt, r: float) -> None:
    """삼킨 등: 쇠 틀(위아래 테, 기둥 여섯, 고리). 살 밖으로 반쯤 불거진다."""
    c = Vector(c)
    t = Vector(tilt).normalized()
    u = t.orthogonal().normalized()
    w = t.cross(u)
    bm = bmesh.new()
    for z, k in ((-1.05, 0.85), (0.95, 0.85), (1.25, 0.45)):
        V._ring(bm, c + t * r * z, t, r * k, r * 0.10, r * 0.10, 12)
    for j in range(6):
        a = math.tau * j / 6
        e = (u * math.cos(a) + w * math.sin(a)) * r * 0.86
        K._horn(bm, [c + t * r * z + e * (1 + 0.12 * math.cos(z * 1.4)) for z in (-1.0, -0.5, 0.0, 0.5, 0.9, 1.0)], r * 0.11)
    o = V._skinned(name, bm, ["boss_iron"], arm, bone)
    K._paint(o, [IRON] * len(o.data.vertices))


def build(arm) -> None:
    rng = random.Random(31)
    f = _torso(arm)
    _beak(arm)
    _plumes(arm, f, rng)
    _claws(arm)
    _cage(arm, "Lamp_CageA", "gut", (0.09, -0.82, 2.24), (0.35, -0.10, 1.0), 0.120)
    _cage(arm, "Lamp_CageB", "gut", (-0.15, -0.76, 2.46), (-0.60, -0.05, 0.8), 0.105)
    _cage(arm, "Lamp_CageC", "pouch", (0.05, -0.73, 2.74), (0.25, -0.20, 1.0), 0.080)
