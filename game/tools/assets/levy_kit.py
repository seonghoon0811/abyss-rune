"""여섯째 징발군(g1.3.434) — Blender(bpy)로 실행한다. build_assets.py build --only levy 가 부른다.

  <bpy python> -I levy_kit.py --chars <game/assets/characters> --kind shield|bow|catch|draw|chief|clerk --out <glb>

왜: 성훈 님 12-23 「정말 군대 느낌으로 만들어줘」「등불도 꺼지고 빛바랜 룬을 지니고 있는 거지」. 산 사람으로 된 훈련된 군대라 온몸의 차림이 같다.
- 한 벌로 맞춘 것: 푸른 잿빛 외투, 가죽 멜빵, 장화, 겹쳐 엮은 쇳조각 갑옷, 그리고 **등갓 투구** — 등탑의 성채라 투구가 등갓 모양이다.
  쿼터뷰에서는 머리 위가 가장 잘 보이므로 이 둥근 갓이 줄지어 선 것이 군대로 읽힌다. 유럽 판금 투구·문장은 쓰지 않는다(시대 양식 기준서 v1).
- 빛은 없다: 방패와 가슴의 룬 자리는 꺼져 있고 허리의 작은 등도 비었다. 빛나는 것은 추출병의 유리통에 담긴 남의 룬뿐이다.
- 하는 일이 실루엣으로 갈린다: shield 큰 굽은 방패와 짧은 창 · bow 석궁과 화살통, 좁은 갓 · catch 갈고리 장대와 어깨 그물, 가슴의 유리 대롱 ·
  draw 등에 진 유리통 틀과 가죽 앞치마, 큰 바늘 · chief 꺼진 등을 단 등 깃대, 나팔과 칼 · clerk 갑옷 없이 장부판과 가방.
몸 바탕은 야영지 사람(MakeHuman CC0)이라 뼈대·무게가 주인공과 같다. 앞 −y, 왼쪽 +x, 위 +z, T자 자세.
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402
import mh_foes as F  # noqa: E402
from rune_husks import boots  # noqa: E402

BASE = {"shield": "camp_m_coat", "bow": "camp_m_coat", "catch": "camp_m_hood_coat", "draw": "camp_m_coat", "chief": "camp_m_coat", "clerk": "camp_f_coat"}
TRIS = 5200          # 몸(갑옷 빼고) 삼각형 — 줄지어 서니 한 화면에 마흔이 선다
RENAME = {"hero_skin": "ghoul_skin", "camp_eyes": "levy_eyes", "camp_coat": "levy_coat", "npc_cloth_mh": "levy_cloth",
          "camp_leather": "foe_leather", "hero_hair": "levy_hair"}
METAL = ["levy_plate", "levy_dark", "foe_leather"]      # 0 갑옷 조각 · 1 테와 못 · 2 끈
FWD, UP, LEFT = Vector((0, -1, 0)), Vector((0, 0, 1)), Vector((1, 0, 0))


def lathe(bm, c: Vector, prof: list, seg: int, mat: int, sx: float = 1.0, sy: float = 1.0, th: float = 0.0, wave=None) -> None:
    """돌려 깎은 그릇: prof = [(반지름, 높이)…] 위에서 아래로. wave(각, 고리 번호) → (반지름 더함, 높이 더함)."""
    rows = []
    for k, (r, z) in enumerate(prof):
        row = []
        for i in range(seg):
            a = math.tau * i / seg
            dr, dz = wave(a, k) if wave else (0.0, 0.0)
            row.append(bm.verts.new(c + Vector((math.sin(a) * (r + dr) * sx, -math.cos(a) * (r + dr) * sy, z + dz))))
        rows.append(row)
    fs = []
    for a, b in zip(rows, rows[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            fs.append(bm.faces.new((a[i], a[j], b[j], b[i])))
    fs.append(bm.faces.new(rows[0]))
    if th > 0.0:   # 안쪽 면: 밑에서 올려다볼 때 뚫려 보이지 않게
        inner = [bm.verts.new(v.co + UP * th) for v in rows[-1]]
        for i in range(seg):
            j = (i + 1) % seg
            fs.append(bm.faces.new((rows[-1][i], rows[-1][j], inner[j], inner[i])))
        fs.append(bm.faces.new(inner))
    for f in fs:
        f.material_index = mat


def ring(bm, c: Vector, rx: float, ry: float, h: float, t: float, seg: int, mat: int, tilt: float = 0.0) -> None:
    """몸을 두르는 띠(허리띠·투구 테)."""
    rows = []
    for r, z in ((0.0, -h), (t, -h), (t, h), (0.0, h)):
        rows.append([bm.verts.new(c + Vector((math.sin(a) * (rx + r), -math.cos(a) * (ry + r), z + tilt * math.sin(a)))) for a in (math.tau * i / seg for i in range(seg))])
    for k in range(4):
        a, b = rows[k], rows[(k + 1) % 4]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i])).material_index = mat


def lamp_helm(arm, body, brim: float, crest: float = 0.0) -> list:
    """등갓 투구: 좁은 꼭지에서 넓은 갓으로 내려오고, 여덟 살(등살)이 솟았다. 뒤로 갈수록 갓이 길어 목을 덮는다."""
    hb, hc, rx, ry, top = F._head_frame(arm, body)
    bm = bmesh.new()
    z = top - 0.035

    def rib(a: float, k: int):
        up = 0.010 * max(0.0, math.cos(a * 8.0)) if 1 <= k <= 4 else 0.0
        back = max(0.0, -math.cos(a)) ** 2
        return (up + (0.03 * back if k >= 4 else 0.0), -0.035 * back if k >= 4 else 0.0)
    lathe(bm, Vector((0, hc.y, z)), [(0.022, 0.085), (0.05, 0.07), (0.098, 0.03), (rx + 0.03, -0.045), (brim * 0.86, -0.085), (brim, -0.118)], 24, 0, 1.0, 1.06, 0.012, rib)
    lathe(bm, Vector((0, hc.y, z)), [(0.012, 0.15 + crest), (0.03, 0.12 + crest * 0.8), (0.018, 0.10), (0.034, 0.078)], 8, 1)   # 등고리 꼭지
    ring(bm, Vector((0, hc.y, z - 0.055)), rx + 0.026, (rx + 0.026) * 1.06, 0.014, 0.012, 20, 1)
    for s in (1, -1):   # 턱끈과 볼가리개
        F._box(bm, Vector((s * (rx + 0.016), hc.y - 0.012, hc.z - 0.045)), Vector((0.012, 0.085, 0.13)), Matrix.Rotation(s * 0.12, 3, "Y"), 0, 0.004)
        F._cyl(bm, Vector((s * (rx + 0.008), hc.y - 0.02, hc.z - 0.1)), Vector((0, hc.y - ry * 0.75, hc.z - 0.135)), 0.007, 0.007, 4, 2)
    return [F._obj("Levy_Helm", bm, METAL, arm, {hb: 1.0})]


def lames(bm, body, n: int, z0: float, z1: float, a0: float, a1: float, margin: float, xmax: float = 0.24) -> None:
    """가슴·등을 덮는 겹친 가로 조각 n장: 위 장이 아래 장을 덮고 밑단이 조금 벌어진다. 이음매마다 못."""
    for k in range(n):
        lo = z0 + (z1 - z0) * k / n - 0.018
        hi = z0 + (z1 - z0) * (k + 1) / n
        cy0, rx0, ry0 = F._ring(body, lo, xmax)
        cy1, rx1, ry1 = F._ring(body, hi, xmax)
        out = margin + 0.006 * (n - k)

        def r_fn(ang: float, v: float, q=(rx0, ry0, rx1, ry1), m=out) -> float:
            v = min(1.0, max(0.0, v))
            rx, ry = q[0] + (q[2] - q[0]) * v, q[1] + (q[3] - q[1]) * v
            return 1.0 / math.sqrt((math.cos(ang) / ry) ** 2 + (math.sin(ang) / rx) ** 2) + m + 0.014 * (1.0 - v)
        cy = (cy0 + cy1) * 0.5
        f = F._around(Vector((0, cy, lo)), Vector((0, cy, hi)), FWD, r_fn, a0, a1)
        F._patch(bm, f, 12, 1, 0.012, 0)
        F._patch(bm, F._sub(f, 0.0, 1.0, 0.0, 0.22, 0.012), 12, 1, 0.005, 1)   # 밑단 테
        for u in (0.08, 0.92):
            p, d = f(u, 0.6)
            F._cyl(bm, p + d * 0.01, p + d * 0.024, 0.011, 0.007, 6, 1)


def cuirass(arm, body, back: bool = True) -> list:
    s1, _ = F._bone(arm, "spine_01")
    s3, _ = F._bone(arm, "spine_03")
    out = []
    bm = bmesh.new()
    lames(bm, body, 2, s1.z + 0.02, s1.z + 0.16, -1.25, 1.25, 0.03)
    if back:
        lames(bm, body, 2, s1.z + 0.02, s1.z + 0.16, math.pi - 1.2, math.pi + 1.2, 0.026)
    out.append(F._obj("Levy_Belly", bm, METAL, arm, {"spine_01": 0.35, "spine_02": 0.65}))
    bm = bmesh.new()
    lames(bm, body, 2, s1.z + 0.16, s3.z + 0.12, -1.15, 1.15, 0.034, 0.2)
    if back:
        lames(bm, body, 2, s1.z + 0.16, s3.z + 0.12, math.pi - 1.1, math.pi + 1.1, 0.03, 0.2)
    # 가슴 한가운데 룬 자리: 둥근 테 안의 꺼진 돌
    cy, _, ry = F._ring(body, s3.z + 0.03, 0.2)
    c = Vector((0, cy - ry - 0.062, s3.z + 0.03))
    F._cyl(bm, c, c + FWD * 0.022, 0.056, 0.05, 12, 1)
    F._cyl(bm, c + FWD * 0.015, c + FWD * 0.034, 0.036, 0.012, 6, 3)
    out.append(F._obj("Levy_Chest", bm, METAL + ["levy_cold"], arm, {"spine_02": 0.3, "spine_03": 0.7}))
    return out


def pauldron(arm, body, side: str, n: int = 3) -> list:
    """어깨: 위팔을 따라 겹쳐 내려오는 조각 n장."""
    a, b = F._bone(arm, f"upperarm_{side}")
    r = F._limb_r(body, a, b, 0.5) * 1.25 + 0.03
    bm = bmesh.new()
    d = (b - a).normalized()
    for k in range(n):
        p0 = a + d * (-0.045 + 0.062 * k)
        p1 = p0 + d * 0.088
        big = 1.28 - 0.1 * k
        f = F._around(p1, p0, UP, lambda _an, v, g=big: r * g * (1.0 - 0.16 * v) + 0.012 * (1.0 - v), -1.5, 1.5)
        F._patch(bm, f, 9, 1, 0.011, 0)
        F._patch(bm, F._sub(f, 0.0, 1.0, 0.0, 0.2, 0.011), 9, 1, 0.005, 1)
    return [F._obj(f"Levy_Shoulder_{side}", bm, METAL, arm, {f"clavicle_{side}": 0.45, f"upperarm_{side}": 0.55})]


def bracer(arm, body, side: str) -> list:
    a, b = F._bone(arm, f"lowerarm_{side}")
    r = F._limb_r(body, a, b, 0.5) + 0.018
    bm = bmesh.new()
    f = F._around(a.lerp(b, 0.92), a.lerp(b, 0.25), UP, lambda _a, v: r * (0.86 + 0.24 * v), -2.2, 2.2)
    F._patch(bm, f, 8, 1, 0.01, 0)
    for v in (0.05, 0.85):
        F._patch(bm, F._sub(f, 0.0, 1.0, v, v + 0.1, 0.01), 8, 1, 0.006, 1)
    return [F._obj(f"Levy_Bracer_{side}", bm, METAL, arm, {f"lowerarm_{side}": 1.0})]


def harness(arm, body, lamp: bool = True) -> list:
    """허리띠, 어깨를 가로지른 멜빵, 허벅지로 늘어진 쇳조각 자락, 허리 뒤의 꺼진 등."""
    pel, _ = F._bone(arm, "pelvis")
    s3, _ = F._bone(arm, "spine_03")
    z = pel.z + 0.08
    cy, rx, ry = F._ring(body, z, 0.26)
    bm = bmesh.new()
    ring(bm, Vector((0, cy, z)), rx + 0.012, ry + 0.012, 0.032, 0.014, 20, 2)
    F._box(bm, Vector((0, cy - ry - 0.034, z)), Vector((0.085, 0.022, 0.08)), Matrix.Identity(3), 1, 0.006)
    if lamp:   # 허리 뒤 오른쪽: 유리 없는 작은 등
        c = Vector((-rx * 0.72, cy + ry * 0.75, z - 0.09))
        for dz, r in ((0.075, 0.03), (0.055, 0.052), (-0.06, 0.05)):
            F._cyl(bm, c + UP * dz, c + UP * (dz + 0.018), r, r * 0.8, 8, 1)
        for i in range(4):
            a = math.tau * i / 4 + 0.4
            p = c + Vector((math.cos(a) * 0.042, math.sin(a) * 0.042, 0))
            F._cyl(bm, p - UP * 0.05, p + UP * 0.06, 0.006, 0.006, 4, 1)
        F._cyl(bm, c + UP * 0.09, c + UP * 0.13, 0.008, 0.008, 4, 2)
    out = [F._obj("Levy_Belt", bm, METAL, arm, {"pelvis": 1.0})]
    bm = bmesh.new()
    n = 22   # 멜빵: 왼어깨에서 오른 허리로, 앞뒤 한 바퀴
    pts = []
    for i in range(n):
        t = math.tau * i / n
        h = s3.z + 0.13 - (s3.z + 0.13 - z - 0.02) * (0.5 - 0.5 * math.cos(t))
        w = 0.5 + 0.5 * math.cos(t)
        cy2, _, ry2 = F._ring(body, min(h, s3.z + 0.1), 0.2)
        pts.append(Vector((-rx * 0.8 + (rx * 0.8 + 0.1) * w, cy2 + math.sin(t) * (ry2 + 0.074), h)))
    for i in range(n):
        p, q = pts[i], pts[(i + 1) % n]
        d = (q - p).normalized()
        o = Vector((0, p.y - cy, 0)).normalized() if abs(p.y - cy) > 1e-4 else UP
        s = d.cross(o).normalized() * 0.026
        vs = [bm.verts.new(x) for x in (p - s, p + s, q + s, q - s, p - s + o * 0.012, p + s + o * 0.012, q + s + o * 0.012, q - s + o * 0.012)]
        for quad in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (3, 2, 6, 7)):
            bm.faces.new([vs[k] for k in quad]).material_index = 0
    out.append(F._obj("Levy_Strap", bm, ["foe_leather"], arm, {"spine_01": 0.3, "spine_02": 0.35, "spine_03": 0.35}))
    for side, sx in (("l", 1), ("r", -1)):   # 허벅지 자락: 가죽 두 폭에 쇳조각 셋씩
        bm = bmesh.new()
        for w, ang in enumerate((0.42, 1.15)):
            d = Vector((sx * math.sin(ang), -math.cos(ang), 0))
            t = Vector((d.y, -d.x, 0))
            rot = Matrix((t, d, UP)).transposed()
            c = Vector((d.x * (rx + 0.03), cy + d.y * (ry + 0.03), z - 0.02))
            F._box(bm, c - UP * 0.17 + d * 0.012, Vector((0.12, 0.01, 0.34)), rot, 2)
            for k in range(3):
                F._box(bm, c - UP * (0.075 + 0.1 * k) + d * (0.026 + 0.004 * k), Vector((0.112 - 0.006 * k, 0.013, 0.088)), rot, 0, 0.005)
        out.append(F._obj(f"Levy_Tasset_{side}", bm, METAL, arm, {"pelvis": 0.45, f"thigh_{side}": 0.55}))
    return out


def tower_shield(arm) -> list:
    """등갓을 세로로 자른 듯 굽은 큰 방패: 여섯 살, 두꺼운 테, 가운데 빈 등 자리(꺼진 룬)."""
    n, u, s = F.SHIELD_N, F.SHIELD_U, F.SHIELD_S
    c = F._hand_grip(arm, "l") + n * 0.1 - s * 0.06 - u * 0.08
    w, h, bend = 0.4, 0.66, 0.14

    def f(a: float, v: float):
        x = (a - 0.5) * 2.0
        y = (v - 0.5) * 2.0
        top = 1.0 + 0.07 * (1.0 - x * x) if y > 0 else 1.0 + 0.16 * (1.0 - abs(x))
        p = c + s * (x * w) + u * (y * h * top) + n * (bend * (1.0 - x * x) + 0.035 * (1.0 - y * y))
        return p, (n + s * (x * bend * 2.0 / w)).normalized()
    bm = bmesh.new()
    F._patch(bm, f, 10, 6, 0.024, 0)
    for a0, a1 in ((0.0, 0.05), (0.95, 1.0)):
        F._patch(bm, F._sub(f, a0, a1, 0.0, 1.0, 0.016), 1, 6, 0.022, 1)
    for v0, v1 in ((0.0, 0.035), (0.965, 1.0)):
        F._patch(bm, F._sub(f, 0.0, 1.0, v0, v1, 0.016), 10, 1, 0.022, 1)
    for a in (0.22, 0.36, 0.64, 0.78):
        F._patch(bm, F._sub(f, a - 0.012, a + 0.012, 0.04, 0.96, 0.02), 1, 6, 0.014, 1)
    for v in (0.24, 0.8):   # 가로 띠와 못
        F._patch(bm, F._sub(f, 0.04, 0.96, v - 0.022, v + 0.022, 0.022), 10, 1, 0.014, 2)
        for a in (0.1, 0.29, 0.5, 0.71, 0.9):
            p, d = f(a, v)
            F._cyl(bm, p + d * 0.03, p + d * 0.052, 0.014, 0.008, 6, 1)
    p, d = f(0.5, 0.54)
    F._cyl(bm, p + d * 0.02, p + d * 0.058, 0.125, 0.112, 16, 1)
    F._cyl(bm, p + d * 0.05, p + d * 0.066, 0.086, 0.08, 16, 4)
    F._cyl(bm, p + d * 0.06, p + d * 0.1, 0.055, 0.016, 6, 3)
    return [F._obj("Levy_Shield", bm, METAL + ["levy_cold", "foe_stone"], arm, {"hand_l": 1.0})]


def spear(arm) -> list:
    g = F._hand_grip(arm, "r")
    bm = bmesh.new()
    F._cyl(bm, g - FWD * 0.55, g + FWD * 0.95, 0.017, 0.015, 8, 0)
    F._cyl(bm, g - FWD * 0.64, g - FWD * 0.54, 0.006, 0.024, 8, 1)
    F._cyl(bm, g + FWD * 0.88, g + FWD * 1.0, 0.026, 0.02, 8, 2)
    F._cyl(bm, g - FWD * 0.08, g + FWD * 0.1, 0.021, 0.021, 8, 3)
    rows = []
    for t, w in ((0.98, 0.018), (1.05, 0.05), (1.2, 0.034), (1.36, 0.0)):
        c = g + FWD * t
        rows.append([bm.verts.new(c + UP * w), bm.verts.new(c + LEFT * 0.012 * (w > 0)), bm.verts.new(c - UP * w), bm.verts.new(c - LEFT * 0.012 * (w > 0))])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])).material_index = 1
    return [F._obj("Levy_Spear", bm, ["foe_wood", "levy_plate", "levy_dark", "foe_leather"], arm, {"hand_r": 1.0})]


def tube(bm, a: Vector, b: Vector, r: float, full: float, glass: int, cap: int, sap: int) -> None:
    """유리통: 쇠 마개 둘, 유리, 그 안에 full만큼 찬 뽑은 룬."""
    d = b - a
    F._cyl(bm, a - d * 0.09, a, r * 1.12, r * 1.15, 8, cap)
    F._cyl(bm, b, b + d * 0.11, r * 1.15, r * 0.8, 8, cap)
    F._cyl(bm, a, b, r, r, 8, glass)
    if full > 0.0:
        F._cyl(bm, a + d * 0.02, a + d * full, r * 1.02, r * 1.02, 8, sap)


def catcher(arm, body) -> list:
    """갈고리 장대, 왼어깨에서 허리로 걸친 그물, 가슴 멜빵의 빈 유리 대롱."""
    out = []
    g = F._hand_grip(arm, "r")
    bm = bmesh.new()
    F._cyl(bm, g - FWD * 0.7, g + FWD * 1.0, 0.018, 0.016, 8, 0)
    F._cyl(bm, g + FWD * 0.9, g + FWD * 1.04, 0.028, 0.022, 8, 1)
    tip = g + FWD * 1.02
    F._cyl(bm, tip, tip + FWD * 0.26, 0.02, 0.003, 6, 1)
    for s in (1, -1):   # 뒤로 굽은 두 갈고리: 목이나 발목을 거는 폭
        prev = tip
        for k in range(1, 7):
            a = k / 6 * 2.7
            p = tip + UP * s * (0.11 - 0.11 * math.cos(a)) + FWD * (0.12 * math.sin(a))
            F._cyl(bm, prev, p, 0.015 - 0.0016 * k, 0.0134 - 0.0016 * k, 6, 1)
            prev = p
    out.append(F._obj("Levy_Hook", bm, ["foe_wood", "levy_plate"], arm, {"hand_r": 1.0}))
    s3, _ = F._bone(arm, "spine_03")
    cy, rx, ry = F._ring(body, s3.z, 0.2)
    bm = bmesh.new()

    def net(u: float, v: float) -> Vector:   # 어깨에 걸쳐 앞뒤로 늘어진 그물(u 앞뒤, v 폭)
        t = (u - 0.5) * 2.0
        sag = abs(t) ** 1.5
        y = cy + t * (ry + 0.09) * (1.0 if abs(t) > 0.4 else 0.95)
        z = s3.z + 0.17 - 0.62 * sag + 0.03 * math.cos(v * 6.0)
        x = 0.2 - 0.1 * sag + (v - 0.5) * (0.17 + 0.16 * sag)
        return Vector((x, y, z))
    nu, nv = 16, 5
    for i in range(nu):
        for j in range(nv):
            for i2, j2 in ((i + 1, j + 1), (i + 1, j - 1)):
                if 0 <= j2 <= nv:
                    F._cyl(bm, net(i / nu, j / nv), net(i2 / nu, j2 / nv), 0.0075, 0.0075, 3, 0)
    for u in (0.0, 1.0):   # 끝에 달린 납추
        for j in range(nv + 1):
            p = net(u, j / nv)
            F._cyl(bm, p + UP * 0.012, p - UP * 0.045, 0.012, 0.02, 6, 1)
    out.append(F._obj("Levy_Net", bm, ["foe_leather", "levy_dark"], arm, {"spine_03": 0.7, "clavicle_l": 0.3}))
    bm = bmesh.new()
    for k in range(4):
        z = s3.z + 0.06 - 0.075 * k
        cy2, _, ry2 = F._ring(body, z, 0.2)
        c = Vector((-0.035 - 0.03 * k, cy2 - ry2 - 0.045, z))
        tube(bm, c - LEFT * 0.055, c + LEFT * 0.055, 0.017, 0.75 if k == 1 else 0.0, 0, 1, 2)
    out.append(F._obj("Levy_Tubes", bm, ["levy_glass", "levy_dark", "levy_sap"], arm, {"spine_02": 0.5, "spine_03": 0.5}))
    return out


def drawer(arm, body) -> list:
    """등에 진 유리통 틀(뽑은 룬이 차 있다), 눈을 덮은 둥근 안경과 입 가린 천, 오른손의 큰 바늘."""
    out = []
    s3, _ = F._bone(arm, "spine_03")
    pel, _ = F._bone(arm, "pelvis")
    knee, _ = F._bone(arm, "calf_l")
    for name, z0, z1, a, bones in (("Bib", pel.z + 0.06, s3.z + 0.1, 0.75, {"spine_01": 0.3, "spine_02": 0.4, "spine_03": 0.3}),
                                   ("Apron", knee.z - 0.06, pel.z + 0.1, 1.15, {"pelvis": 0.5, "thigh_l": 0.25, "thigh_r": 0.25})):
        cy0, rx0, ry0 = F._ring(body, max(z0, pel.z), 0.24)
        cy1, rx1, ry1 = F._ring(body, z1, 0.22)
        flare = 0.07 if name == "Apron" else 0.0
        f = F._around(Vector((0, cy0, z0)), Vector((0, cy1, z1)), FWD,
                      lambda an, v, q=(rx0, ry0, rx1, ry1), fl=flare: 1.0 / math.sqrt((math.cos(an) / (q[1] + (q[3] - q[1]) * v)) ** 2 + (math.sin(an) / (q[0] + (q[2] - q[0]) * v)) ** 2) + 0.03 + fl * (1.0 - v), -a, a)
        bm = bmesh.new()
        F._patch(bm, f, 12, 4, 0.01, 0)
        F._patch(bm, F._sub(f, 0.0, 1.0, 0.0, 0.05, 0.01), 12, 1, 0.006, 1)
        out.append(F._obj(f"Levy_{name}", bm, ["foe_leather", "levy_dark"], arm, bones))
    cy, rx, ry = F._ring(body, s3.z, 0.2)
    y = cy + ry + 0.1
    bm = bmesh.new()
    for x in (-0.23, 0.23):
        F._cyl(bm, Vector((x, y, s3.z - 0.42)), Vector((x, y, s3.z + 0.5)), 0.016, 0.016, 6, 0)
    for z in (-0.38, 0.0, 0.44):
        F._box(bm, Vector((0, y, s3.z + z)), Vector((0.52, 0.2, 0.026)), Matrix.Identity(3), 1, 0.004)
    F._cyl(bm, Vector((-0.23, y, s3.z + 0.5)), Vector((0.23, y, s3.z + 0.5)), 0.016, 0.016, 6, 0)
    fill = ((0.9, 0.55, 0.8), (0.75, 0.95, 0.3))
    for r in range(2):
        for k in range(3):
            c = Vector(((k - 1) * 0.155, y + 0.02, s3.z - 0.33 + 0.4 * r))
            tube(bm, c, c + UP * 0.25, 0.062, fill[r][k], 2, 0, 3)
    out.append(F._obj("Levy_Rack", bm, ["levy_dark", "foe_wood", "levy_glass", "levy_sap"], arm, {"spine_03": 0.8, "spine_02": 0.2}))
    hb, hc, hrx, hry, top = F._head_frame(arm, body)
    bm = bmesh.new()
    face = F._dome(hc, UP, FWD, lambda az, el: (hrx * abs(math.sin(az)) + hry * abs(math.cos(az))) + 0.014, -1.5, 1.5, -1.05, -0.12)
    F._patch(bm, face, 10, 3, 0.01, 0)
    for s in (1, -1):
        c = hc + Vector((s * 0.034, -hry - 0.004, 0.018))
        F._cyl(bm, c, c + FWD * 0.03, 0.031, 0.028, 10, 1)
        F._cyl(bm, c + FWD * 0.026, c + FWD * 0.034, 0.022, 0.02, 10, 2)
    ring(bm, hc + UP * 0.02, hrx + 0.008, hry + 0.008, 0.012, 0.008, 16, 0)
    lathe(bm, Vector((0, hc.y, top - 0.03)), [(0.03, 0.05), (0.075, 0.035), (hrx + 0.018, -0.03), (hrx + 0.03, -0.075)], 16, 0, 1.0, 1.12)
    out.append(F._obj("Levy_Mask", bm, ["foe_leather", "levy_dark", "levy_glass"], arm, {hb: 1.0}))
    g = F._hand_grip(arm, "r")
    bm = bmesh.new()
    F._cyl(bm, g - FWD * 0.16, g + FWD * 0.1, 0.02, 0.02, 8, 0)
    tube(bm, g + FWD * 0.13, g + FWD * 0.38, 0.036, 0.6, 1, 0, 2)
    F._cyl(bm, g + FWD * 0.4, g + FWD * 0.74, 0.013, 0.002, 6, 3)
    F._cyl(bm, g - FWD * 0.2, g - FWD * 0.16, 0.04, 0.04, 8, 0)
    out.append(F._obj("Levy_Needle", bm, ["levy_dark", "levy_glass", "levy_sap", "levy_plate"], arm, {"hand_r": 1.0}))
    return out


def crossbow(arm, body) -> list:
    out = [o for o in F.extras_xbow(arm, body)]
    for o in out:
        for m in range(len(o.data.materials)):
            swap = {"foe_iron": "levy_plate", "raider_leather": "foe_leather"}.get(o.data.materials[m].name.split(".")[0])
            if swap:
                o.data.materials[m] = H._material(swap)
    return out


def chief(arm, body) -> list:
    """꺼진 등을 단 등 깃대와 찢긴 천 두 폭(멀리서 조장이 보인다), 왼손 나팔, 오른손 곧은 칼."""
    out = []
    s3, _ = F._bone(arm, "spine_03")
    cy, rx, ry = F._ring(body, s3.z, 0.2)
    y = cy + ry + 0.075
    bm = bmesh.new()
    top = s3.z + 1.02
    F._cyl(bm, Vector((0, y, s3.z - 0.3)), Vector((0, y, top)), 0.017, 0.014, 6, 0)
    F._cyl(bm, Vector((-0.3, y, top - 0.06)), Vector((0.3, y, top - 0.06)), 0.013, 0.013, 6, 0)
    F._box(bm, Vector((0, y - 0.02, s3.z)), Vector((0.16, 0.05, 0.2)), Matrix.Identity(3), 1, 0.006)
    c = Vector((0, y, top + 0.02))   # 성채에서 떼어 온 등: 갓, 살 여섯, 밑판, 속은 비었다
    lathe(bm, c + UP * 0.2, [(0.014, 0.1), (0.05, 0.06), (0.13, -0.01)], 10, 2, 1, 1, 0.01)
    F._cyl(bm, c - UP * 0.02, c + UP * 0.01, 0.1, 0.09, 10, 2)
    for i in range(6):
        a = math.tau * i / 6
        p = c + Vector((math.cos(a) * 0.082, math.sin(a) * 0.082, 0))
        F._cyl(bm, p, p + UP * 0.2, 0.008, 0.008, 4, 2)
    F._cyl(bm, c + UP * 0.01, c + UP * 0.12, 0.034, 0.012, 6, 3)
    g = random.Random(6)
    for s, ln in ((-1, 0.62), (1, 0.46)):
        cols = []
        for i in range(4):
            x = s * (0.09 + 0.06 * i)
            end = ln * (1.0 - 0.3 * g.random())
            cols.append([Vector((x, y + 0.012 * math.sin(i * 2.0 + k), top - 0.07 - end * k / 4)) for k in range(5)])
        vs = [[bm.verts.new(p) for p in col] for col in cols]
        for i in range(3):
            for k in range(4):
                bm.faces.new((vs[i][k], vs[i + 1][k], vs[i + 1][k + 1], vs[i][k + 1])).material_index = 4
    out.append(F._obj("Levy_Standard", bm, ["foe_wood", "foe_leather", "levy_dark", "levy_cold", "levy_flag"], arm, {"spine_03": 1.0}))
    g2 = F._hand_grip(arm, "l")
    bm = bmesh.new()
    prev, pr = g2 - FWD * 0.12 + UP * 0.0, 0.012
    for k in range(1, 9):   # 굽은 나팔: 주먹 앞뒤로 지나 끝이 벌어진다
        t = k / 8
        p = g2 + FWD * (-0.12 + 0.46 * t) + UP * (0.16 * t * t)
        r = 0.012 + 0.052 * t ** 2.2
        F._cyl(bm, prev, p, pr, r, 8, 1 if k in (3, 8) else 0)
        prev, pr = p, r
    out.append(F._obj("Levy_Horn", bm, ["levy_plate", "levy_dark"], arm, {"hand_l": 1.0}))
    g3 = F._hand_grip(arm, "r")
    bm = bmesh.new()
    F._cyl(bm, g3 - FWD * 0.13, g3 + FWD * 0.08, 0.018, 0.018, 6, 1)
    F._cyl(bm, g3 - FWD * 0.17, g3 - FWD * 0.12, 0.028, 0.022, 6, 2)
    F._box(bm, g3 + FWD * 0.09, Vector((0.05, 0.028, 0.17)), Matrix.Identity(3), 2, 0.006)
    rows = []
    for t, w in ((0.1, 0.034), (0.7, 0.03), (0.8, 0.026), (0.92, 0.0)):
        p = g3 + FWD * t
        rows.append([bm.verts.new(p + UP * w), bm.verts.new(p + LEFT * 0.008 * (w > 0)), bm.verts.new(p - UP * w), bm.verts.new(p - LEFT * 0.008 * (w > 0))])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])).material_index = 0
    out.append(F._obj("Levy_Sword", bm, ["levy_plate", "foe_leather", "levy_dark"], arm, {"hand_r": 1.0}))
    return out


def clerk(arm, body) -> list:
    """왼팔에 받친 장부판, 어깨 가방, 허리의 두루마리 통. 갑옷도 투구도 없다."""
    g = F._hand_grip(arm, "l")
    bm = bmesh.new()
    F._box(bm, g + LEFT * 0.02 - FWD * 0.0 + UP * 0.045, Vector((0.3, 0.4, 0.018)), Matrix.Identity(3), 0, 0.004)
    for k in range(3):
        F._box(bm, g + LEFT * (0.02 + 0.006 * k) + UP * (0.06 + 0.008 * k), Vector((0.26, 0.35, 0.007)), Matrix.Rotation(0.03 * (k - 1), 3, "Z"), 1)
    F._box(bm, g + LEFT * 0.02 - FWD * -0.18 + UP * 0.075, Vector((0.1, 0.03, 0.02)), Matrix.Identity(3), 2)
    out = [F._obj("Levy_Ledger", bm, ["foe_wood", "levy_paper", "levy_dark"], arm, {"hand_l": 1.0})]
    pel, _ = F._bone(arm, "pelvis")
    cy, rx, ry = F._ring(body, pel.z + 0.02, 0.26)
    bm = bmesh.new()
    F._box(bm, Vector((-rx - 0.07, cy + 0.02, pel.z - 0.05)), Vector((0.1, 0.26, 0.22)), Matrix.Identity(3), 0, 0.012)
    F._box(bm, Vector((-rx - 0.125, cy + 0.02, pel.z + 0.0)), Vector((0.012, 0.25, 0.12)), Matrix.Identity(3), 1, 0.004)
    for k in range(3):
        F._cyl(bm, Vector((-rx - 0.07, cy - 0.06 + 0.06 * k, pel.z)), Vector((-rx - 0.09, cy - 0.06 + 0.06 * k, pel.z + 0.18)), 0.017, 0.017, 6, 2)
    out.append(F._obj("Levy_Satchel", bm, ["foe_leather", "levy_dark", "levy_paper"], arm, {"pelvis": 1.0}))
    hb, hc, hrx, _hry, top = F._head_frame(arm, body)
    bm = bmesh.new()   # 갓은 같되 쇠가 아니라 천
    lathe(bm, Vector((0, hc.y, top - 0.03)), [(0.02, 0.07), (0.07, 0.045), (hrx + 0.03, -0.04), (0.17, -0.085)], 16, 0, 1.0, 1.06, 0.01)
    out.append(F._obj("Levy_Cap", bm, ["levy_coat"], arm, {hb: 1.0}))
    return out


def shoes(arm, body) -> None:
    """군화: 발가락이 드러나는 맨발 위에 코가 뭉툭한 가죽신과 목을 씌운다."""
    for side in ("l", "r"):
        ank, _ = F._bone(arm, f"foot_{side}")
        ball, _ = F._bone(arm, f"ball_{side}")
        d = Vector((ball.x - ank.x, ball.y - ank.y, 0)).normalized()
        t = Vector((-d.y, d.x, 0))
        prev = None
        bm = bmesh.new()
        ln = (Vector((ball.x, ball.y, 0)) - Vector((ank.x, ank.y, 0))).length
        # 뒤꿈치에서 코까지: [앞으로, 반폭, 높이]
        for f, w, h in ((-0.075, 0.03, 0.085), (-0.05, 0.043, 0.125), (0.02, 0.045, 0.125), (ln * 0.6, 0.049, 0.095), (ln, 0.056, 0.07), (ln + 0.06, 0.05, 0.056), (ln + 0.095, 0.026, 0.036)):
            c = Vector((ank.x, ank.y, 0.0)) + d * f
            row = [bm.verts.new(c + t * (w * x) + UP * (h * z)) for x, z in ((1.0, 0.0), (1.02, 0.45), (0.62, 1.0), (-0.62, 1.0), (-1.02, 0.45), (-1.0, 0.0))]
            if prev:
                for i in range(6):
                    bm.faces.new((prev[i], prev[(i + 1) % 6], row[(i + 1) % 6], row[i]))
            else:
                bm.faces.new(row)
            prev = row
        bm.faces.new(prev[::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        F._obj(f"Levy_Shoe_{side}", bm, ["foe_leather"], arm, {f"foot_{side}": 0.75, f"ball_{side}": 0.25})
        a, b = F._bone(arm, f"calf_{side}")
        bm = bmesh.new()
        F._cyl(bm, a.lerp(b, 0.97), a.lerp(b, 0.5), 0.056, 0.075, 10, 0)
        F._cyl(bm, a.lerp(b, 0.56), a.lerp(b, 0.48), 0.079, 0.081, 10, 0)
        F._obj(f"Levy_Shaft_{side}", bm, ["foe_leather"], arm, {f"calf_{side}": 1.0})


def dress(kind: str, arm, body) -> None:
    if kind == "clerk":
        clerk(arm, body)
        return
    if kind == "draw":
        drawer(arm, body)
        bracer(arm, body, "l")
        bracer(arm, body, "r")
        return
    if kind == "catch":
        catcher(arm, body)
        bracer(arm, body, "l")
        bracer(arm, body, "r")
        pauldron(arm, body, "r", 2)
        harness(arm, body)
        lamp_helm(arm, body, 0.165)
        return
    cuirass(arm, body, kind != "bow")
    harness(arm, body, kind != "chief")
    bracer(arm, body, "r")   # 정강이받이는 외투 자락에 가려 보이지 않으므로 두지 않는다
    pauldron(arm, body, "l", 2 if kind == "bow" else 3)
    if kind != "bow":
        pauldron(arm, body, "r", 3)
    else:
        bracer(arm, body, "l")
    lamp_helm(arm, body, {"shield": 0.225, "bow": 0.17, "chief": 0.235}[kind], 0.06 if kind == "chief" else 0.0)
    if kind == "shield":
        tower_shield(arm)
        spear(arm)
    elif kind == "bow":
        crossbow(arm, body)
    else:
        chief(arm, body)


def build(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = H._import(os.path.join(a.chars, BASE[a.kind] + ".glb"))
    arm = next(o for o in objs if o.type == "ARMATURE")
    body = next(o for o in objs if o.type == "MESH" and o.vertex_groups)
    for o in [o for o in bpy.data.objects if o.type == "MESH" and o is not body]:
        bpy.data.objects.remove(o)
    for m in body.data.materials:
        m.name = RENAME[m.name.split(".")[0]]
    boots(body)   # 살갗 이름이 ghoul_skin일 때만 신긴다 → 신긴 뒤 산 사람 살갗으로 바꾼다
    for m in body.data.materials:
        if m.name == "ghoul_skin":
            m.name = "levy_skin"
    names = [m.name for m in body.data.materials]
    if a.kind != "catch" and "levy_hair" in names:   # 갓에 눌린 머리털은 덜어 낸다
        hair = names.index("levy_hair")
        zmax = max(v.co.z for v in body.data.vertices)
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == hair and f.calc_center_median().z > zmax - 0.07], context="FACES")
        bm.to_mesh(body.data)
        bm.free()
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    if tris > TRIS:
        H._decimate(body, TRIS / tris)
    shoes(arm, body)
    dress(a.kind, arm, body)
    name = body.data.uv_layers.active.name   # 이름이 같아야 합칠 때 한 벌로 이어진다
    for o in bpy.data.objects:
        if o.type == "MESH" and o is not body:
            o.data.uv_layers[0].name = name
    H._join_skinned(arm)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True, export_morph=False, export_yup=True,
                              export_image_format="NONE", export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--chars", required=True)
    p.add_argument("--kind", required=True, choices=sorted(BASE))
    p.add_argument("--out", required=True)
    build(p.parse_args())


if __name__ == "__main__":
    main()
