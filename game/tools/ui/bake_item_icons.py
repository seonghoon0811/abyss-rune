"""장비 그림 굽기 2판(12-23 밤) — 「같은 투구·장화·반지 그림이 칸마다 되풀이돼 복사해 붙인 것 같다」 지적 뒤.
옛 판(bake_ui_renders.bake_items)은 부위마다 한 장(9장)뿐이라 짐이 같은 그림으로 찼다.
이 판은 부위·무기 종류 × 바탕 계열(balance gear.families)마다 다른 모양·재질로 한 장씩 굽는다(장비 12칸 새 부위 견갑·하의·허리띠·보조 포함).

계열 = 누가 만들어 쓰던 것인지(세계관) → 재질과 실루엣이 따라감:
  길손·사냥(천·가죽: hood wind coat wrap strap bone …)  → 해진 천 + 무두질 가죽 + 쇠 고리, 둥글고 흘러내리는 모양
  성채·수비대(쇠: guard plate iron march silver fort …)   → 거무스름한 강철 판 + 밝은 모서리, 각지고 겹친 판
  고대 룬 공학(rune watch pipe circuit thrust cell glass lamp …) → 검은 합금 + 흰 합금 테 + 청록/잿불 빛 홈, 매끈한 곡면
중세 무구(리벳 박은 쇠·뿔 투구 …)는 피함 — 고대 = 초고도 룬 공학.

  /tmp/bpyenv/bin/python -I game/tools/ui/bake_item_icons.py [키 …]
나오는 것: assets/ui/items/atlas.png(칸 192, 8열) + atlas.json({키: 칸 번호}). 키 = "<종류>.<계열>" (예 helm.hood, greatsword.ash).
게임: Ash.item_of(it)가 종류·계열 키로 칸을 찾고, 없으면 옛 그림.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Euler, Vector  # noqa: E402
import bake_ui_renders as R  # noqa: E402

GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(GAME, "assets", "ui", "items")
TMP = "/tmp/item_icons"
CELL = 192
COLS = 8
os.makedirs(OUT, exist_ok=True)
os.makedirs(TMP, exist_ok=True)


# ------------------------------------------------------------------ 재질

def mats():
    M = R.mats()
    P = R.mat_principled
    M["leather"] = P("leather", (0.16, 0.085, 0.045), 0.0, 0.62, bump=0.35, scale=30)
    M["leather_dk"] = P("leather_dk", (0.075, 0.045, 0.03), 0.0, 0.7, bump=0.3, scale=30)
    M["cloth"] = P("cloth2", (0.13, 0.12, 0.105), 0.0, 0.92, bump=0.4, scale=70)
    M["cloth_dk"] = P("cloth3", (0.06, 0.07, 0.075), 0.0, 0.92, bump=0.4, scale=70)
    M["steel"] = P("steel", (0.11, 0.115, 0.12), 0.85, 0.44, bump=0.12, scale=26)
    M["steel_lt"] = P("steel_lt", (0.34, 0.35, 0.37), 0.9, 0.3, bump=0.05, scale=40)
    M["bronze"] = P("bronze", (0.28, 0.16, 0.065), 0.9, 0.4, bump=0.1, scale=30)
    M["silver"] = P("silver", (0.55, 0.56, 0.6), 0.95, 0.24)
    M["bone"] = P("bone", (0.42, 0.37, 0.28), 0.0, 0.6, bump=0.2, scale=24)
    M["wood"] = P("wood", (0.12, 0.07, 0.04), 0.0, 0.6, bump=0.3, scale=14)
    M["glass"] = P("glass", (0.3, 0.16, 0.06), 0.0, 0.15, (1.0, 0.6, 0.25), 2.2)
    M["violet"] = P("violet", (0.3, 0.15, 0.45), 0.0, 0.3, (0.7, 0.45, 1.0), 7.0)
    M["blue"] = P("bluegl", (0.1, 0.2, 0.4), 0.0, 0.3, (0.45, 0.7, 1.0), 6.0)
    M["soot"] = P("soot", (0.045, 0.04, 0.036), 0.6, 0.58, bump=0.35, scale=18)
    M["paper"] = P("paper", (0.34, 0.3, 0.22), 0.0, 0.85, bump=0.2, scale=50)
    return M


# ------------------------------------------------------------------ 도우미

prim = R.prim
ext = R.extrude_outline
groove = R.groove_line


def plate(pts, depth, mat, y=0.0, rx=90, bevel=0.02, sub=0):
    """윤곽(x, z)을 y 두께로 세운 판(정면이 -y 쪽)."""
    o = ext(pts, depth, mat, bevel)
    o.rotation_euler = Euler((math.radians(rx), 0, 0))
    o.location = (0, y + depth * 0.5, 0)
    if sub:
        s = o.modifiers.new("s", "SUBSURF")
        s.levels = s.render_levels = sub
    return o


def arc_pts(cx, cz, r, a0, a1, n=24):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def tube(pts3, r, mat, seg=10):
    """점들(3D)을 잇는 둥근 막대들."""
    for a, b in zip(pts3, pts3[1:]):
        va, vb = Vector(a), Vector(b)
        d = vb - va
        o = prim("cyl", mat, loc=tuple((va + vb) / 2), scale=(r * 2, r * 2, d.length + r), seg=seg)
        o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_euler()


def group_all(rot):
    piv = bpy.data.objects.new("piv", None)
    R.link(piv)
    for o in list(bpy.context.scene.objects):
        if o.parent is None and o.type in ("MESH", "EMPTY") and o is not piv:
            o.parent = piv
    piv.rotation_euler = Euler([math.radians(a) for a in rot])
    return piv


# ------------------------------------------------------------------ 투구

def helm_hood(M):
    # 순례자 두건: 흘러내린 천 + 어두운 얼굴 틈 + 가죽 끈
    prim("sphere", M["cloth"], (0, 0.08, 0.12), scale=(1.0, 1.1, 1.15), subsurf=1)
    prim("cyl", M["cloth"], (0, 0.12, 0.62), (-35, 0, 0), (0.5, 0.5, 0.5), r1=0.5, r2=0.0, subsurf=1)
    prim("cyl", M["cloth"], (0, 0.08, -0.45), scale=(1.25, 1.1, 0.55), r1=0.55, r2=0.42, subsurf=1)
    prim("sphere", M["black"], (0, -0.24, 0.0), scale=(0.56, 0.4, 0.66), subsurf=1)
    prim("torus", M["leather"], (0, 0.02, -0.18), (0, 0, 0), (1.05, 1.1, 1), R=0.5, r=0.035)
    prim("cube", M["bronze"], (0, -0.52, -0.18), (0, 0, 45), (0.09, 0.03, 0.09), bevel=0.01)


def helm_guard(M):
    # 성채 병사 투구: 강철 반구 + 챙 + 코 가리개 + 볼 판
    prim("sphere", M["steel"], (0, 0, 0.12), scale=(0.98, 1.02, 0.9), subsurf=1)
    prim("cyl", M["steel"], (0, 0, -0.06), scale=(1.22, 1.24, 0.06), r1=0.5, r2=0.5, bevel=0.01)
    prim("cube", M["steel"], (0, -0.5, -0.2), (6, 0, 0), (0.07, 0.04, 0.42), bevel=0.01)
    for sx in (-1, 1):
        prim("cube", M["steel"], (sx * 0.36, -0.3, -0.34), (0, sx * 12, sx * 30), (0.26, 0.05, 0.4), bevel=0.02)
    prim("torus", M["steel_lt"], (0, 0, 0.22), (90, 0, 90), (1.0, 1.0, 1.0), R=0.47, r=0.02)


def helm_watch(M):
    R.item_helm(M)


# ------------------------------------------------------------------ 견갑

def _pauldron(M, mat, n, trim):
    for i in range(n):
        z = 0.32 - i * 0.24
        prim("sphere", mat, (0, -0.02 * i, z), scale=(1.15 - i * 0.05, 0.9, 0.5), subsurf=1)
        if trim:
            prim("torus", trim, (0, -0.02 * i, z - 0.06), (90, 0, 0), (1.12 - i * 0.05, 0.42, 1), R=0.5, r=0.018)


def shoulder_wind(M):
    # 길손 어깨걸이: 접힌 천 + 가죽 받침 + 등불 끈 고리
    prim("sphere", M["cloth"], (0, 0, 0.2), scale=(1.2, 0.95, 0.7), subsurf=1)
    prim("cyl", M["cloth"], (0, 0.05, -0.25), scale=(1.15, 0.9, 0.7), r1=0.48, r2=0.56, subsurf=1)
    prim("sphere", M["leather"], (0, -0.1, 0.36), scale=(0.75, 0.55, 0.36), subsurf=1)
    prim("torus", M["bronze"], (0.32, -0.38, 0.28), (90, 0, 0), (1, 1, 1), R=0.09, r=0.025)
    groove((0.32, -0.38, 0.2), (0.18, -0.38, -0.55), M["leather_dk"], 0.04)


def _band(r0, r1, a0, a1, cz=0.0, n=20):
    return arc_pts(0, cz, r1, a0, a1, n) + list(reversed(arc_pts(0, cz, r0, a0, a1, n)))


def shell(mat, rad, lat0, lat1, lon0=-110, lon1=110, thick=0.05, c=(0, 0, 0), sx=1.0, nu=28, nv=8):
    """공 껍질 한 조각(위도 lat0~lat1°, 경도 lon0~lon1°) + 두께 — 판금 견갑의 갓·띠."""
    bm = bmesh.new()
    rows = []
    for v in range(nv + 1):
        la = math.radians(lat0 + (lat1 - lat0) * v / nv)
        row = []
        for u in range(nu + 1):
            lo = math.radians(lon0 + (lon1 - lon0) * u / nu)
            row.append(bm.verts.new((c[0] + sx * rad * math.cos(la) * math.sin(lo), c[1] - rad * math.cos(la) * math.cos(lo), c[2] + rad * math.sin(la))))
        rows.append(row)
    for v in range(nv):
        for u in range(nu):
            bm.faces.new([rows[v][u], rows[v][u + 1], rows[v + 1][u + 1], rows[v + 1][u]])
    o = R.mesh_obj("shell", bm, mat, True, 0.0)
    so = o.modifiers.new("t", "SOLIDIFY")
    so.thickness = thick
    b = o.modifiers.new("b", "BEVEL")
    b.width = thick * 0.4
    b.segments = 2
    b.limit_method = "ANGLE"
    return o


def shoulder_guard(M):
    # 성채 판금 견갑: 둥근 갓 + 아래로 겹쳐 내려가는 띠 셋(위 띠가 아래 띠를 덮음) + 가죽 끈
    shell(M["steel"], 0.62, 20, 90, -120, 120, 0.06)
    for k in range(3):
        rr = 0.66 + k * 0.05
        shell(M["steel"], rr, 6 - k * 16, 26 - k * 16, -118 + k * 4, 118 - k * 4, 0.05, (0, 0, -0.06 * k))
        shell(M["steel_lt"], rr + 0.012, 6 - k * 16, 8.5 - k * 16, -118 + k * 4, 118 - k * 4, 0.03, (0, 0, -0.06 * k))
    shell(M["steel_lt"], 0.632, 20, 23, -120, 120, 0.03)
    prim("cube", M["leather_dk"], (0.0, -0.2, 0.62), (-20, 0, 0), (0.18, 0.06, 0.3), bevel=0.01)
    prim("cyl", M["bronze"], (0, -0.36, 0.5), (60, 0, 0), (0.12, 0.12, 0.05))


def shoulder_pipe(M):
    # 룬 공학 견갑: 검은 합금 갓 둘 + 갓 위를 지나는 청록 빛 홈 + 둥근 심
    shell(M["black"], 0.62, 10, 90, -120, 120, 0.07)
    shell(M["alloy"], 0.7, -24, 8, -116, 116, 0.06, (0, 0, -0.04))
    shell(M["alloy"], 0.635, 10, 13, -120, 120, 0.03)
    for lo in (-60, -20, 20, 60):   # 갓 위 세로 빛 홈
        a = math.radians(lo)
        pts = []
        for la in (16, 40, 64):
            l = math.radians(la)
            pts.append((0.7 * math.cos(l) * math.sin(a), -0.7 * math.cos(l) * math.cos(a), 0.7 * math.sin(l)))
        tube(pts, 0.024, M["teal"])
    prim("cyl", M["teal"], (0, -0.5, 0.36), (54, 0, 0), (0.16, 0.16, 0.05))
    prim("torus", M["alloy"], (0, -0.5, 0.36), (54, 0, 0), (1, 1, 1), R=0.1, r=0.02)


# ------------------------------------------------------------------ 상의

def armor_coat(M):
    # 길손 외투: 둥근 몸통 + 갈라진 긴 자락(어두운 안감) + 가죽 어깨 갓 + 비스듬한 가슴 끈 + 접힌 깃
    prim("cyl", M["cloth"], (0, 0.02, 0.25), scale=(1.0, 0.6, 0.95), r1=0.5, r2=0.56, subsurf=1, seg=24)
    for sx in (-1, 1):
        pts = [(sx * 0.02, -0.15), (sx * 0.5, -0.15), (sx * 0.66, -1.0), (sx * 0.1, -1.0)]
        if sx < 0:
            pts = list(reversed(pts))
        plate(pts, 0.32, M["cloth"], y=0.02, bevel=0.04)
        prim("cube", M["leather_dk"], (sx * 0.38, -0.15, -0.98), (0, sx * -4, 0), (0.56, 0.06, 0.06), bevel=0.01)   # 자락 끝단
        shell(M["leather"], 0.3, 0, 90, -180, 180, 0.05, (sx * 0.52, 0.02, 0.56))
        prim("torus", M["leather_dk"], (sx * 0.52, 0.02, 0.56), scale=(1, 1, 1), R=0.3, r=0.025)
    plate([(-0.06, 0.6), (0.06, 0.6), (0.06, -1.0), (-0.06, -1.0)], 0.34, M["cloth_dk"], y=0.0, bevel=0.01)   # 앞섶 틈
    prim("torus", M["leather_dk"], (0, 0.02, 0.74), scale=(1.1, 0.75, 1.4), R=0.26, r=0.08)   # 접힌 깃
    prim("cube", M["leather"], (0, -0.04, -0.12), scale=(1.1, 0.62, 0.13), bevel=0.02)   # 허리띠
    prim("cube", M["bronze"], (0, -0.36, -0.12), scale=(0.14, 0.04, 0.15), bevel=0.01)
    groove((-0.42, -0.33, 0.6), (0.36, -0.33, -0.04), M["leather_dk"], 0.07)   # 가슴 끈
    prim("cyl", M["bronze"], (-0.1, -0.38, 0.34), (90, 0, 0), (0.08, 0.08, 0.03))


def armor_plate(M):
    pts = [(-0.55, 0.62), (0.55, 0.62), (0.62, 0.3), (0.46, -0.65), (0.0, -0.78), (-0.46, -0.65), (-0.62, 0.3)]
    plate(pts, 0.3, M["steel"], y=0.0, bevel=0.05, sub=1)
    for sx in (-1, 1):
        prim("sphere", M["steel"], (sx * 0.64, 0.02, 0.5), scale=(0.5, 0.48, 0.34), subsurf=1)
        prim("sphere", M["steel"], (sx * 0.7, 0.02, 0.34), scale=(0.44, 0.42, 0.26), subsurf=1)
    for z in (-0.2, -0.42):
        prim("cube", M["steel_lt"], (0, -0.16, z), scale=(0.88 + z * 0.5, 0.04, 0.025), bevel=0.005)
    prim("cube", M["steel_lt"], (0, -0.17, 0.12), scale=(0.05, 0.04, 0.7), bevel=0.01)


def armor_pipe(M):
    R.item_armor(M)


# ------------------------------------------------------------------ 장갑

def gloves_wrap(M):
    prim("cyl", M["leather"], (0, 0, -0.55), scale=(0.55, 0.45, 0.45), r1=0.5, r2=0.44, subsurf=1)
    prim("cube", M["leather"], (0, 0, 0.0), scale=(0.52, 0.28, 0.5), bevel=0.08, subsurf=1)
    for i, x in enumerate((-0.2, -0.07, 0.07, 0.2)):
        L = (0.2, 0.24, 0.22, 0.18)[i]
        prim("cyl", M["leather"], (x, -0.02, 0.25 + L / 2), scale=(0.11, 0.12, L), subsurf=1)
    for z in (-0.6, -0.45, -0.3, -0.15):
        prim("torus", M["cloth"], (0, 0, z), (0, 8, 0), (1.12, 0.92, 1), R=0.26, r=0.03)
    prim("cyl", M["leather"], (0.33, -0.05, 0.05), (0, 40, 0), (0.12, 0.13, 0.3), subsurf=1)


def gloves_iron(M):
    prim("cyl", M["leather_dk"], (0, 0, -0.55), scale=(0.6, 0.5, 0.5), r1=0.5, r2=0.42, subsurf=1)
    prim("cyl", M["steel"], (0, 0, -0.5), scale=(0.66, 0.56, 0.4), r1=0.52, r2=0.46, bevel=0.01)
    prim("cube", M["steel"], (0, -0.04, 0.0), scale=(0.56, 0.3, 0.5), bevel=0.06)
    for i, x in enumerate((-0.2, -0.07, 0.07, 0.2)):
        for k in range(3):
            prim("cube", M["steel"], (x, -0.05, 0.3 + k * 0.12), scale=(0.1, 0.12, 0.1), bevel=0.02)
    prim("cube", M["steel_lt"], (0, -0.2, 0.05), scale=(0.45, 0.02, 0.03), bevel=0.005)
    prim("cyl", M["steel"], (0.34, -0.05, 0.05), (0, 40, 0), (0.13, 0.14, 0.3), bevel=0.01)


def gloves_circuit(M):
    R.item_gloves(M)


# ------------------------------------------------------------------ 하의

def _legs(M, mat, knee=None):
    prim("cube", mat, (0, 0, 0.62), scale=(0.86, 0.42, 0.2), bevel=0.05)
    for sx in (-1, 1):
        prim("cyl", mat, (sx * 0.22, 0, 0.05), (0, sx * -4, 0), (0.42, 0.42, 1.0), r1=0.5, r2=0.42, subsurf=1)
        prim("cyl", mat, (sx * 0.25, 0, -0.62), (0, sx * -2, 0), (0.36, 0.36, 0.5), r1=0.45, r2=0.5, subsurf=1)
        if knee:
            prim("sphere", knee, (sx * 0.24, -0.16, -0.36), scale=(0.3, 0.16, 0.24), subsurf=1)


def pants_wrap(M):
    _legs(M, M["cloth"], M["leather"])
    prim("cube", M["leather"], (0, -0.02, 0.7), scale=(0.9, 0.46, 0.08), bevel=0.02)
    for sx in (-1, 1):
        for z in (-0.72, -0.6):
            prim("torus", M["leather_dk"], (sx * 0.25, 0, z), scale=(0.95, 0.95, 1), R=0.19, r=0.02)


def pants_guard(M):
    _legs(M, M["cloth_dk"], M["steel"])
    for sx in (-1, 1):
        for k in range(3):
            prim("cube", M["steel"], (sx * 0.23, -0.2, 0.42 - k * 0.2), (0, sx * -4, 0), (0.36, 0.06, 0.2), bevel=0.02)
        prim("cube", M["steel_lt"], (sx * 0.23, -0.24, -0.36), scale=(0.2, 0.02, 0.02))


def pants_pipe(M):
    _legs(M, M["black"], M["alloy"])
    for sx in (-1, 1):
        groove((sx * 0.16, -0.21, 0.5), (sx * 0.2, -0.2, -0.3), M["teal"], 0.022)
        groove((sx * 0.3, -0.18, 0.5), (sx * 0.33, -0.18, -0.3), M["teal"], 0.016)
    prim("cube", M["alloy"], (0, -0.04, 0.72), scale=(0.9, 0.46, 0.05), bevel=0.01)


# ------------------------------------------------------------------ 장화

BOOT = [(-0.34, 0.78), (0.1, 0.78), (0.12, 0.12), (0.22, -0.12), (0.48, -0.26), (0.62, -0.36), (0.66, -0.48),
        (0.6, -0.56), (-0.3, -0.56), (-0.38, -0.46), (-0.38, -0.2), (-0.36, 0.2)]
SOLE = [(-0.33, -0.5), (0.64, -0.5), (0.68, -0.6), (0.6, -0.66), (-0.3, -0.66), (-0.36, -0.6)]


def _boot(M, mat, sole, cuff):
    """옆에서 본 장화 윤곽(발끝 오른쪽) — 둥근 기둥 + 벽돌 발 대신 한 덩이 윤곽으로 읽히게."""
    plate(BOOT, 0.42, mat, bevel=0.07)
    plate(SOLE, 0.46, sole, bevel=0.02)
    plate([(-0.37, 0.7), (0.13, 0.7), (0.14, 0.86), (-0.38, 0.86)], 0.48, cuff, bevel=0.03)


def boots_wrap(M):
    _boot(M, M["leather"], M["leather_dk"], M["cloth"])
    for z in (-0.05, 0.15, 0.35, 0.55):   # 정강이 감은 끈(비스듬히)
        groove((-0.36, -0.26, z - 0.06), (0.12, -0.26, z + 0.06), M["leather_dk"], 0.035)
    groove((0.1, -0.24, -0.2), (0.5, -0.24, -0.34), M["leather_dk"], 0.03)


def boots_march(M):
    _boot(M, M["leather_dk"], M["black"], M["steel"])
    plate([(-0.12, 0.66), (0.16, 0.66), (0.2, 0.05), (0.02, -0.02), (-0.14, 0.1)], 0.5, M["steel"], bevel=0.03)   # 정강이 판
    plate([(0.3, -0.18), (0.5, -0.27), (0.66, -0.4), (0.66, -0.5), (0.32, -0.5)], 0.5, M["steel"], bevel=0.03)   # 발끝 쇠
    for z in (0.2, 0.45):
        groove((-0.36, -0.27, z), (-0.12, -0.27, z), M["steel_lt"], 0.025)


def boots_thrust(M):
    _boot(M, M["black"], M["alloy"], M["alloy"])
    groove((-0.02, -0.24, 0.62), (0.04, -0.24, -0.04), M["teal"], 0.024)
    groove((0.04, -0.24, -0.04), (0.5, -0.24, -0.34), M["teal"], 0.024)
    plate([(-0.38, -0.12), (-0.12, -0.12), (-0.12, -0.46), (-0.38, -0.46)], 0.5, M["alloy"], bevel=0.02)   # 뒤꿈치 쇠


def _boots_turn(fn):
    def f(M):
        fn(M)
        group_all((0, 0, -22))
    return f


# ------------------------------------------------------------------ 목걸이 · 반지 · 허리띠

def amulet_bone(M):
    pts = arc_pts(0, 0.35, 0.52, 200, 340, 20)
    tube([(x, 0, z) for x, z in pts], 0.014, M["leather_dk"])
    for i, x in enumerate((-0.22, 0.0, 0.22)):
        L = 0.42 if i == 1 else 0.3
        o = prim("cyl", M["bone"], (x, -0.02, -0.08 - L * 0.4), (0, -x * 40, 0), (0.12, 0.12, L), r1=0.5, r2=0.04, subsurf=1)
    prim("cube", M["bronze"], (0, -0.08, 0.05), (0, 0, 45), (0.08, 0.04, 0.08), bevel=0.01)
    groove((-0.04, -0.1, -0.2), (0.04, -0.1, -0.36), M["ember"], 0.012)


def amulet_glass(M):
    pts = arc_pts(0, 0.35, 0.5, 200, 340, 20)
    tube([(x, 0, z) for x, z in pts], 0.012, M["alloy"])
    prim("sphere", M["glass"], (0, -0.04, -0.28), scale=(0.36, 0.36, 0.42))
    for a in (0, 60, 120):
        prim("torus", M["bronze"], (0, -0.04, -0.28), (90, a, 0), (0.38, 0.38, 0.38), R=0.5, r=0.04)
    prim("cyl", M["bronze"], (0, -0.04, -0.02), scale=(0.16, 0.16, 0.1))


def amulet_cell(M):
    R.item_amulet(M)


def ring_iron(M):
    prim("torus", M["steel"], (0, 0, 0), (72, 0, 0), (1, 1, 1), R=0.42, r=0.13, seg=48)
    prim("torus", M["steel_lt"], (0, 0, 0), (72, 0, 0), (1.04, 1.04, 1.4), R=0.42, r=0.03, seg=48)
    prim("torus", M["steel"], (0.06, 0.04, 0.0), (72, 20, 0), (0.9, 0.9, 0.9), R=0.42, r=0.07, seg=48)


def ring_silver(M):
    prim("torus", M["silver"], (0, 0, -0.08), (72, 0, 0), (1, 1, 1), R=0.4, r=0.06, seg=48)
    prim("cyl", M["silver"], (0, -0.12, 0.36), (18, 0, 0), (0.3, 0.3, 0.12), seg=6)
    prim("sphere", M["blue"], (0, -0.16, 0.42), scale=(0.2, 0.2, 0.14))


def ring_circuit(M):
    R.item_ring(M)


def _belt(M, band, buckle):
    pts = arc_pts(0, 0.0, 0.62, 180, 360, 28)
    tube([(x, z * 0.45, 0.25 + z * 0.0) for x, z in pts], 0.04, band)
    prim("torus", band, (0, 0, 0.25), (0, 0, 0), (1.25, 0.55, 2.2), R=0.5, r=0.04)
    prim("cube", buckle, (0, -0.3, 0.25), (0, 0, 0), (0.22, 0.05, 0.2), bevel=0.02)


def belt_strap(M):
    _belt(M, M["leather"], M["bronze"])
    prim("cube", M["leather_dk"], (0.38, -0.3, -0.05), (0, 0, 10), (0.3, 0.14, 0.34), bevel=0.05)
    prim("cube", M["leather"], (0.38, -0.38, 0.06), (0, 0, 10), (0.3, 0.04, 0.12), bevel=0.02)
    prim("cyl", M["leather_dk"], (-0.4, -0.25, -0.1), (0, 0, 0), (0.12, 0.12, 0.5), subsurf=1)


def belt_lamp(M):
    _belt(M, M["leather_dk"], M["bronze"])
    tube([(0.35, -0.3, 0.2), (0.35, -0.32, -0.1)], 0.015, M["bronze"])
    prim("cyl", M["bronze"], (0.35, -0.32, -0.12), scale=(0.2, 0.2, 0.05))
    prim("cyl", M["glass"], (0.35, -0.32, -0.28), scale=(0.17, 0.17, 0.28))
    prim("cyl", M["bronze"], (0.35, -0.32, -0.44), scale=(0.22, 0.22, 0.05))
    for a in (0, 120, 240):
        x = 0.35 + 0.1 * math.cos(math.radians(a))
        y = -0.32 + 0.1 * math.sin(math.radians(a))
        prim("cube", M["bronze"], (x, y, -0.28), scale=(0.02, 0.02, 0.32))


def belt_cell(M):
    _belt(M, M["black"], M["alloy"])
    for x in (-0.36, -0.18, 0.18, 0.36):
        prim("cyl", M["alloy"], (x, -0.28 + abs(x) * 0.25, 0.25), (90, 0, 0), (0.12, 0.12, 0.12))
        prim("cyl", M["teal"], (x, -0.32 + abs(x) * 0.25, 0.25), (90, 0, 0), (0.08, 0.08, 0.05))


# ------------------------------------------------------------------ 무기(대각선으로 눕힘: 길이 축 = z)

def blade(M, pts, mat, thick=0.05, edge=None):
    o = plate(pts, thick, mat, bevel=0.012)
    if edge is not None:
        plate([(x * 0.18, z) for x, z in pts if z > -0.1] or pts, thick * 0.4, edge, y=-thick * 0.55, bevel=0.004)
    return o


def hilt(M, z0, grip, guard_w, gmat, pmat, wrap):
    prim("cube", gmat, (0, 0, z0), scale=(guard_w, 0.12, 0.08), bevel=0.02)
    prim("cyl", wrap, (0, 0, z0 - 0.04 - grip / 2), scale=(0.08, 0.08, grip))
    prim("sphere", pmat, (0, 0, z0 - 0.06 - grip), scale=(0.14, 0.14, 0.12))


def gs_fort(M):
    blade(M, [(-0.13, -0.3), (0.13, -0.3), (0.13, 0.95), (0, 1.15), (-0.13, 0.95)], M["steel"])
    groove((0, -0.04, -0.25), (0, -0.04, 0.85), M["steel_lt"], 0.025)
    hilt(M, -0.34, 0.38, 0.5, M["steel"], M["steel"], M["leather_dk"])


def gs_ash(M):
    pts = [(-0.12, -0.3), (0.14, -0.3), (0.16, 0.2), (0.1, 0.28), (0.15, 0.5), (0.09, 0.6), (0.12, 0.85), (0.0, 1.1), (-0.12, 0.9), (-0.14, 0.4), (-0.1, 0.3)]
    blade(M, pts, M["soot"])
    for z in (0.0, 0.3, 0.62):
        groove((0.05, -0.04, z), (0.1, -0.04, z + 0.12), M["ember"], 0.016)
    hilt(M, -0.34, 0.36, 0.44, M["soot"], M["soot"], M["leather"])


def gs_rune(M):
    blade(M, [(-0.1, -0.3), (0.1, -0.3), (0.1, 0.9), (0, 1.15), (-0.1, 0.9)], M["black"])
    groove((0, -0.04, -0.2), (0, -0.04, 0.95), M["teal"], 0.022)
    prim("cube", M["alloy"], (0, 0, -0.34), scale=(0.42, 0.12, 0.06), bevel=0.02)
    prim("cyl", M["teal"], (0, -0.06, -0.34), (90, 0, 0), (0.1, 0.1, 0.03))
    prim("cyl", M["black"], (0, 0, -0.6), scale=(0.08, 0.08, 0.44))
    prim("cube", M["alloy"], (0, 0, -0.86), (0, 45, 0), (0.12, 0.12, 0.12), bevel=0.01)


def gs_hearth(M):
    pts = [(-0.15, -0.3), (0.15, -0.3), (0.17, 0.6), (0.06, 1.05), (-0.04, 1.1), (-0.15, 0.7)]
    blade(M, pts, M["bronze"])
    groove((0.0, -0.04, -0.2), (0.02, -0.04, 0.8), M["ember"], 0.02)
    hilt(M, -0.34, 0.38, 0.56, M["bronze"], M["glass"], M["leather_dk"])


def sword_1h(M, mat, edge_mat, glow=None):
    blade(M, [(-0.09, -0.2), (0.09, -0.2), (0.09, 0.62), (0, 0.78), (-0.09, 0.62)], mat)
    if glow:
        groove((0, -0.04, -0.1), (0, -0.04, 0.6), glow, 0.018)
    hilt(M, -0.24, 0.24, 0.34, edge_mat, edge_mat, M["leather_dk"])


def shield(M, kind):
    if kind == "fort":
        pts = [(-0.5, 0.55), (0.5, 0.55), (0.5, -0.1), (0, -0.7), (-0.5, -0.1)]
        plate(pts, 0.1, M["steel"], bevel=0.03)
        plate([(x * 0.82, z * 0.82) for x, z in pts], 0.05, M["steel_lt"], y=-0.06, bevel=0.01)
        plate([(x * 0.76, z * 0.76) for x, z in pts], 0.05, M["steel"], y=-0.09, bevel=0.01)
    elif kind == "duty":
        prim("cyl", M["wood"], (0, 0, 0), (90, 0, 0), (1.05, 1.05, 0.1), seg=40)
        prim("torus", M["steel"], (0, -0.04, 0), (90, 0, 0), (1, 1, 1), R=0.52, r=0.035)
        prim("sphere", M["steel"], (0, -0.08, 0), scale=(0.24, 0.12, 0.24))
    else:
        pts = [(-0.42, 0.6), (0.42, 0.6), (0.5, 0.0), (0.2, -0.62), (-0.2, -0.62), (-0.5, 0.0)]
        plate(pts, 0.1, M["black"], bevel=0.03)
        groove((0, -0.06, 0.5), (0, -0.06, -0.5), M["teal"], 0.024)
        groove((-0.35, -0.06, 0.0), (0.35, -0.06, 0.0), M["teal"], 0.018)
        prim("torus", M["alloy"], (0, -0.06, 0.0), (90, 0, 0), (0.5, 0.5, 0.5), R=0.5, r=0.04)


def gather(fn, loc=(0, 0, 0), rot=(0, 0, 0), sc=1.0):
    """fn이 만든 것들을 한 받침에 묶어 옮기고 돌림."""
    before = set(bpy.context.scene.objects)
    fn()
    piv = bpy.data.objects.new("g", None)
    R.link(piv)
    for o in set(bpy.context.scene.objects) - before:
        if o.parent is None and o is not piv:
            o.parent = piv
    piv.location = loc
    piv.rotation_euler = Euler([math.radians(a) for a in rot])
    piv.scale = (sc, sc, sc)
    return piv


def sns(fam):
    def f(M):
        gather(lambda: shield(M, fam), (0.25, 0.3, 0.1), (0, 0, 0), 0.8)
        gather(lambda: sword_1h(M, {"fort": M["steel"], "duty": M["steel"], "rune": M["black"]}[fam],
                                {"fort": M["steel"], "duty": M["bronze"], "rune": M["alloy"]}[fam], M["teal"] if fam == "rune" else None),
               (-0.25, -0.2, 0.05), (0, -30, 0), 1.0)
    return f


def axe_head(M, mat, kind, edge=None, glow=None, s=1.0):
    if kind == "crescent":
        pts = [(0.0, 0.18), (0.25, 0.3), (0.55, 0.45), (0.62, 0.1), (0.62, -0.25), (0.5, -0.45), (0.25, -0.2), (0.0, -0.12)]
    elif kind == "beard":
        pts = [(0.0, 0.16), (0.45, 0.22), (0.52, -0.05), (0.42, -0.5), (0.28, -0.42), (0.18, -0.12), (0.0, -0.1)]
    else:
        pts = [(0.0, 0.14), (0.35, 0.24), (0.48, 0.3), (0.5, -0.3), (0.35, -0.24), (0.0, -0.14)]
    pts = [(x * s, z * s) for x, z in pts]
    o = plate(pts, 0.07, mat, bevel=0.015)
    if glow:
        groove((0.2 * s, -0.05, 0.12 * s), (0.42 * s, -0.05, -0.15 * s), glow, 0.018)
    return o


def axe_2h(fam):
    def f(M):
        haft = {"mine": M["wood"], "siege": M["wood"], "rune": M["black"]}[fam]
        prim("cyl", haft, (0, 0, -0.15), scale=(0.08, 0.08, 1.9))
        head = {"mine": M["steel"], "siege": M["steel"], "rune": M["black"]}[fam]
        for o0 in []:
            pass
        objs0 = set(bpy.context.scene.objects)
        axe_head(M, head, {"mine": "beard", "siege": "crescent", "rune": "fan"}[fam], glow=M["teal"] if fam == "rune" else (M["ember"] if fam == "mine" else None), s=1.1)
        for o in set(bpy.context.scene.objects) - objs0:
            o.location = Vector(o.location) + Vector((0.04, 0, 0.62))
        if fam == "siege":
            objs1 = set(bpy.context.scene.objects)
            axe_head(M, head, "crescent", s=0.8)
            for o in set(bpy.context.scene.objects) - objs1:
                o.rotation_euler = Euler((math.radians(90), 0, math.radians(180)))
                o.location = Vector(o.location) + Vector((-0.04, 0, 0.62))
        prim("cube", M["alloy"] if fam == "rune" else M["steel"], (0, 0, 0.62), scale=(0.16, 0.16, 0.36), bevel=0.02)
        for z in (-0.6, -0.8, -1.0):
            prim("torus", M["leather_dk"], (0, 0, z), scale=(1, 1, 1), R=0.05, r=0.018)
    return f


def axe_1h(M, fam, dx=0.0, rot=0.0):
    objs0 = set(bpy.context.scene.objects)
    haft = {"camp": M["wood"], "raider": M["wood"], "rune": M["black"], "off": M["wood"]}[fam]
    prim("cyl", haft, (0, 0, -0.1), scale=(0.07, 0.07, 1.1))
    o1 = set(bpy.context.scene.objects)
    axe_head(M, {"camp": M["steel"], "raider": M["soot"], "rune": M["black"], "off": M["steel"]}[fam],
             {"camp": "fan", "raider": "beard", "rune": "crescent", "off": "fan"}[fam], glow=M["teal"] if fam == "rune" else None, s=0.75)
    for o in set(bpy.context.scene.objects) - o1:
        o.location = Vector(o.location) + Vector((0.03, 0, 0.36))
    for o in set(bpy.context.scene.objects) - objs0:
        o.location = Vector(o.location) + Vector((dx, 0, 0))
    piv = bpy.data.objects.new("a", None)
    R.link(piv)
    for o in set(bpy.context.scene.objects) - objs0:
        if o.parent is None and o is not piv:
            o.parent = piv
    piv.rotation_euler = Euler((0, math.radians(rot), 0))


def dual_axe(fam):
    def f(M):
        axe_1h(M, fam, 0.0, 28)
        axe_1h(M, fam, 0.0, -28)
    return f


def xbow(M, fam, s=1.0, dx=0.0, rot=0.0):
    objs0 = set(bpy.context.scene.objects)
    stock = {"wind": M["wood"], "hunt": M["leather_dk"], "rune": M["black"], "siege": M["wood"], "powder": M["soot"], "off": M["wood"]}[fam]
    metal = {"wind": M["bronze"], "hunt": M["steel"], "rune": M["alloy"], "siege": M["steel"], "powder": M["bronze"], "off": M["steel"]}[fam]
    prim("cube", stock, (0, 0, -0.1 * s), scale=(0.14 * s, 0.12 * s, 1.2 * s), bevel=0.02)
    prim("cube", stock, (0, 0.02, -0.62 * s), (0, 0, 0), (0.2 * s, 0.14 * s, 0.34 * s), bevel=0.03)
    pts = arc_pts(0, 0.1 * s, 0.6 * s, 20, 160, 16)
    tube([(x, 0, z + 0.25 * s) for x, z in pts], 0.035 * s, metal)
    l, r_ = pts[0], pts[-1]
    groove((l[0], -0.01, l[1] + 0.25 * s), (0, -0.01, 0.05 * s), M["cloth"], 0.008 * s)
    groove((r_[0], -0.01, r_[1] + 0.25 * s), (0, -0.01, 0.05 * s), M["cloth"], 0.008 * s)
    if fam == "rune":
        groove((0, -0.07 * s, -0.5 * s), (0, -0.07 * s, 0.4 * s), M["teal"], 0.02 * s)
    if fam == "powder":
        prim("cyl", M["bronze"], (0, -0.12 * s, 0.1 * s), scale=(0.12 * s, 0.12 * s, 0.4 * s))
        prim("cyl", M["ember"], (0, -0.12 * s, 0.32 * s), scale=(0.08 * s, 0.08 * s, 0.04 * s))
    if fam == "siege":
        prim("cyl", metal, (0, 0, -0.32 * s), (0, 90, 0), (0.12 * s, 0.12 * s, 0.4 * s))
    prim("cube", metal, (0, -0.07 * s, 0.32 * s), scale=(0.08 * s, 0.04 * s, 0.6 * s), bevel=0.01)
    piv = bpy.data.objects.new("x", None)
    R.link(piv)
    for o in set(bpy.context.scene.objects) - objs0:
        if o.parent is None and o is not piv:
            o.parent = piv
    piv.location = (dx, 0, 0)
    piv.rotation_euler = Euler((0, math.radians(rot), 0))


def dual_xbow(fam):
    def f(M):
        xbow(M, fam, 0.75, -0.22, 20)
        xbow(M, fam, 0.75, 0.22, -20)
    return f


def heavy_xbow(fam):
    def f(M):
        xbow(M, fam, 1.25)
    return f


def javelin(fam):
    def f(M):
        shaft = {"wind": M["wood"], "tide": M["wood"], "rune": M["black"]}[fam]
        prim("cyl", shaft, (0, 0, -0.2), scale=(0.06, 0.06, 1.9))

        def head():
            if fam == "wind":
                blade(M, [(-0.09, 0.0), (0.09, 0.0), (0.05, 0.32), (0.0, 0.45), (-0.05, 0.32)], M["steel"])
            elif fam == "tide":
                blade(M, [(-0.05, 0.0), (0.05, 0.0), (0.04, 0.4), (0.14, 0.28), (0.04, 0.5), (0, 0.55), (-0.04, 0.4)], M["steel"])
            else:
                blade(M, [(-0.08, 0.0), (0.08, 0.0), (0.03, 0.5), (0, 0.6), (-0.03, 0.5)], M["black"])
                groove((0, -0.04, 0.05), (0, -0.04, 0.48), M["teal"], 0.016)
        gather(head, (0, 0, 0.72))
        if fam == "wind":
            for z in (-0.95, -1.05):
                groove((0, 0, z), (0.12, 0, z - 0.12), M["cloth"], 0.02)
        elif fam == "tide":
            prim("torus", M["leather_dk"], (0, 0, -0.1), scale=(1, 1, 1), R=0.07, r=0.02)
        else:
            for z in (-0.4, -0.7):
                prim("torus", M["alloy"], (0, 0, z), R=0.06, r=0.015)
    return f


def staff(fam):
    def f(M):
        if fam == "lamp":
            R.item_staff(M)
            return
        shaft = {"read": M["wood"], "cell": M["black"], "scribe": M["wood"]}[fam]
        prim("cyl", shaft, (0, 0, -0.25), scale=(0.07, 0.07, 1.6), seg=16)
        if fam == "read":   # 글 읽는 지팡이: 갈래진 청동 머리가 두루마리를 문다
            for sx in (-1, 1):
                tube([(0, 0, 0.5), (sx * 0.16, 0, 0.62), (sx * 0.22, 0, 0.86), (sx * 0.16, 0, 1.0)], 0.035, M["bronze"])
            prim("cyl", M["paper"], (0, 0, 0.8), (0, 90, 0), (0.18, 0.18, 0.5), seg=20)
            prim("cyl", M["leather"], (0, 0, 0.8), (0, 90, 0), (0.2, 0.2, 0.08), seg=20)
            groove((-0.2, -0.1, 0.8), (0.2, -0.1, 0.8), M["ember"], 0.018)
            prim("torus", M["bronze"], (0, 0, 0.46), R=0.08, r=0.025)
        elif fam == "cell":
            for z in (0.5, 0.95):
                prim("torus", M["alloy"], (0, 0, z), (90, 0, 0), (1, 1, 1), R=0.18, r=0.025)
            prim("cyl", M["teal"], (0, 0, 0.72), scale=(0.18, 0.18, 0.4))
            for a in (0, 120, 240):
                x, y = 0.2 * math.cos(math.radians(a)), 0.2 * math.sin(math.radians(a))
                prim("cube", M["alloy"], (x, y, 0.72), scale=(0.03, 0.03, 0.5))
        else:
            pts = [(0.0, 0.0), (0.12, 0.2), (0.08, 0.55), (0.0, 0.8), (-0.04, 0.5), (-0.06, 0.2)]
            o = plate(pts, 0.04, M["bone"], bevel=0.01)
            o.location = Vector(o.location) + Vector((0, 0, 0.5))
            prim("cyl", M["violet"], (0, -0.03, 0.5), scale=(0.08, 0.08, 0.06))
            prim("torus", M["bronze"], (0, 0, 0.48), R=0.08, r=0.02)
    return f


def orb(fam):
    def f(M):
        core = {"lamp": M["glass"], "tune": M["blue"], "cell": M["teal"]}[fam]
        prim("sphere", core, (0, 0, 0.1), scale=(0.72, 0.72, 0.72))
        ring = {"lamp": M["bronze"], "tune": M["silver"], "cell": M["alloy"]}[fam]
        if fam == "tune":
            for a in (0, 60, 120):
                prim("torus", ring, (0, 0, 0.1), (a, 30, 0), (1, 1, 1), R=0.5, r=0.02)
        elif fam == "cell":
            prim("torus", ring, (0, 0, 0.1), (90, 0, 0), (1, 1, 1), R=0.46, r=0.05)
            prim("torus", ring, (0, 0, 0.1), (0, 0, 0), (1, 1, 1), R=0.46, r=0.03)
        else:
            for a in (0, 90):
                prim("torus", ring, (0, 0, 0.1), (90, 0, a), (1, 1, 1), R=0.4, r=0.03)
        prim("cyl", ring, (0, 0, -0.42), scale=(0.34, 0.34, 0.16), r1=0.5, r2=0.3)
        prim("cyl", M["black"], (0, 0, -0.56), scale=(0.44, 0.44, 0.08))
    return f


def tome(fam):
    def f(M):
        cover = {"read": M["leather"], "copy": M["leather_dk"], "seal": M["black"]}[fam]
        prim("cube", cover, (0, 0, 0), scale=(0.9, 0.34, 1.12), bevel=0.04)
        prim("cube", M["paper"], (0.04, 0, 0), scale=(0.86, 0.3, 1.06))
        trim = {"read": M["bronze"], "copy": M["steel"], "seal": M["alloy"]}[fam]
        for sx in (-1, 1):
            for sz in (-1, 1):
                prim("cube", trim, (sx * 0.42, -0.17, sz * 0.52), (0, 0, 0), (0.12, 0.04, 0.12), bevel=0.01)
        if fam == "seal":
            prim("cyl", M["violet"], (0, -0.19, 0.0), (90, 0, 0), (0.3, 0.3, 0.03), seg=6)
            groove((-0.3, -0.18, 0.0), (0.3, -0.18, 0.0), M["violet"], 0.015)
            prim("cube", M["alloy"], (0.46, -0.05, 0), scale=(0.08, 0.4, 0.18), bevel=0.01)
        elif fam == "read":
            prim("cyl", M["ember"], (0, -0.19, 0.08), (90, 0, 0), (0.22, 0.22, 0.03))
            prim("torus", M["bronze"], (0, -0.19, 0.08), (90, 0, 0), (0.5, 0.5, 0.5), R=0.3, r=0.04)
        else:
            for z in (-0.25, 0.0, 0.25):
                groove((-0.3, -0.18, z), (0.3, -0.18, z), M["paper"], 0.02)
            prim("cube", M["leather"], (0.5, -0.02, 0.1), scale=(0.1, 0.44, 0.12), bevel=0.01)
    return f


def chain_lamp(fam):
    def f(M):
        metal = {"lamp": M["bronze"], "ash": M["soot"], "fort": M["steel"]}[fam]
        for i in range(7):
            prim("torus", metal, (0, 0, 0.95 - i * 0.12), (90 if i % 2 else 0, 0, 90 if i % 2 else 0), (1, 1, 1), R=0.05, r=0.014)
        prim("cyl", metal, (0, 0, 0.12), scale=(0.5, 0.5, 0.1), r1=0.3, r2=0.5)
        prim("cyl", M["glass"] if fam != "ash" else M["ember"], (0, 0, -0.18), scale=(0.42, 0.42, 0.52))
        for a in range(0, 360, 60):
            x, y = 0.22 * math.cos(math.radians(a)), 0.22 * math.sin(math.radians(a))
            prim("cube", metal, (x, y, -0.18), scale=(0.035, 0.035, 0.58))
        prim("cyl", metal, (0, 0, -0.48), scale=(0.5, 0.5, 0.1), r1=0.5, r2=0.3)
        if fam == "fort":
            prim("cyl", M["steel"], (0, 0, -0.62), scale=(0.2, 0.2, 0.2), r1=0.5, r2=0.0)
    return f


def bow_proc(fam):
    def f(M):
        limb = {"wind": M["wood"], "hunt": M["leather_dk"], "glass": M["glass"], "trail": M["wood"]}[fam]
        if fam == "glass":
            limb = M["black"]
        r_ = 1.05 if fam != "hunt" else 0.95
        pts = arc_pts(-0.62, 0, r_, -62, 62, 28)
        if fam == "hunt":   # 되굽은 활: 끝이 바깥으로 꺾임
            pts = [(-0.3, -1.05), (-0.4, -0.9)] + arc_pts(-0.62, 0, 0.95, -58, 58, 24) + [(-0.4, 0.9), (-0.3, 1.05)]
        tube([(x, 0, z) for x, z in pts], 0.045, limb)
        if fam == "glass":
            tube([(x - 0.02, -0.05, z) for x, z in pts[6:-6]], 0.02, M["teal"])
        prim("cyl", M["leather_dk"], (pts[len(pts) // 2][0], 0, 0), scale=(0.11, 0.11, 0.3))
        groove((pts[0][0], 0, pts[0][1]), (pts[-1][0], 0, pts[-1][1]), M["cloth"], 0.008)
        if fam == "trail":
            for z in (0.5, -0.5):
                prim("torus", M["bronze"], (pts[len(pts) // 2][0] + 0.12 * abs(z) * 2, 0, z), (90, 0, 0), (1, 1, 1), R=0.05, r=0.015)
        if fam == "wind":
            for z in (0.18, -0.18):
                groove((pts[len(pts) // 2][0], -0.02, z), (pts[len(pts) // 2][0] + 0.2, -0.02, z * 2.2), M["cloth"], 0.012)
    return f


def offhand_shield(M):
    shield(M, "fort")


def offhand_axe(M):
    axe_1h(M, "off", 0.0, 0)


def offhand_crossbow(M):
    xbow(M, "off", 0.85)


# ------------------------------------------------------------------ 목록: 키 → (모양, 돌림, 카메라 크기)

ARMOR_TURN = (-8, 0, -28)
WEAPON_TILT = (0, -42, 0)

LIST = {
    "helm.hood": (helm_hood, ARMOR_TURN, 2.3), "helm.guard": (helm_guard, ARMOR_TURN, 2.3), "helm.watch": (helm_watch, ARMOR_TURN, 2.3),
    "shoulder.wind": (shoulder_wind, ARMOR_TURN, 2.4), "shoulder.guard": (shoulder_guard, (-10, 22, -20), 2.4), "shoulder.pipe": (shoulder_pipe, (-10, 22, -20), 2.4),
    "armor.coat": (armor_coat, ARMOR_TURN, 2.5), "armor.plate": (armor_plate, ARMOR_TURN, 2.4), "armor.pipe": (armor_pipe, ARMOR_TURN, 2.3),
    "gloves.wrap": (gloves_wrap, ARMOR_TURN, 2.2), "gloves.iron": (gloves_iron, ARMOR_TURN, 2.2), "gloves.circuit": (gloves_circuit, ARMOR_TURN, 2.2),
    "pants.wrap": (pants_wrap, ARMOR_TURN, 2.4), "pants.guard": (pants_guard, ARMOR_TURN, 2.4), "pants.pipe": (pants_pipe, ARMOR_TURN, 2.4),
    "boots.wrap": (_boots_turn(boots_wrap), (0, 0, 0), 2.3), "boots.march": (_boots_turn(boots_march), (0, 0, 0), 2.4), "boots.thrust": (_boots_turn(boots_thrust), (0, 0, 0), 2.3),
    "amulet.bone": (amulet_bone, ARMOR_TURN, 2.0), "amulet.glass": (amulet_glass, ARMOR_TURN, 2.0), "amulet.cell": (amulet_cell, ARMOR_TURN, 2.0),
    "belt.strap": (belt_strap, (-20, 0, -15), 2.0), "belt.lamp": (belt_lamp, (-20, 0, -15), 2.0), "belt.cell": (belt_cell, (-20, 0, -15), 2.0),
    "ring.iron": (ring_iron, ARMOR_TURN, 1.6), "ring.silver": (ring_silver, ARMOR_TURN, 1.6), "ring.circuit": (ring_circuit, ARMOR_TURN, 1.6),
    "greatsword.fort": (gs_fort, WEAPON_TILT, 2.6), "greatsword.ash": (gs_ash, WEAPON_TILT, 2.6), "greatsword.rune": (gs_rune, WEAPON_TILT, 2.6), "greatsword.hearth": (gs_hearth, WEAPON_TILT, 2.6),
    "bow.wind": (bow_proc("wind"), (0, -40, 0), 2.5), "bow.hunt": (bow_proc("hunt"), (0, -40, 0), 2.5), "bow.glass": (bow_proc("glass"), (0, -40, 0), 2.5), "bow.trail": (bow_proc("trail"), (0, -40, 0), 2.5),
    "staff.lamp": (staff("lamp"), WEAPON_TILT, 2.5), "staff.read": (staff("read"), WEAPON_TILT, 2.5), "staff.cell": (staff("cell"), WEAPON_TILT, 2.5), "staff.scribe": (staff("scribe"), WEAPON_TILT, 2.5),
    "sns.fort": (sns("fort"), (0, 0, 0), 2.4), "sns.duty": (sns("duty"), (0, 0, 0), 2.4), "sns.rune": (sns("rune"), (0, 0, 0), 2.4),
    "greataxe.mine": (axe_2h("mine"), WEAPON_TILT, 2.7), "greataxe.siege": (axe_2h("siege"), WEAPON_TILT, 2.7), "greataxe.rune": (axe_2h("rune"), WEAPON_TILT, 2.7),
    "dual_axe.camp": (dual_axe("camp"), (0, 0, 0), 2.2), "dual_axe.raider": (dual_axe("raider"), (0, 0, 0), 2.2), "dual_axe.rune": (dual_axe("rune"), (0, 0, 0), 2.2),
    "dual_crossbow.wind": (dual_xbow("wind"), (0, 0, 0), 2.3), "dual_crossbow.hunt": (dual_xbow("hunt"), (0, 0, 0), 2.3), "dual_crossbow.rune": (dual_xbow("rune"), (0, 0, 0), 2.3),
    "heavy_crossbow.siege": (heavy_xbow("siege"), (0, -40, 0), 2.6), "heavy_crossbow.powder": (heavy_xbow("powder"), (0, -40, 0), 2.6), "heavy_crossbow.rune": (heavy_xbow("rune"), (0, -40, 0), 2.6),
    "javelin.wind": (javelin("wind"), WEAPON_TILT, 2.7), "javelin.tide": (javelin("tide"), WEAPON_TILT, 2.7), "javelin.rune": (javelin("rune"), WEAPON_TILT, 2.7),
    "orb.lamp": (orb("lamp"), ARMOR_TURN, 2.0), "orb.tune": (orb("tune"), ARMOR_TURN, 2.0), "orb.cell": (orb("cell"), ARMOR_TURN, 2.0),
    "tome.read": (tome("read"), (-6, 0, -24), 2.0), "tome.copy": (tome("copy"), (-6, 0, -24), 2.0), "tome.seal": (tome("seal"), (-6, 0, -24), 2.0),
    "chain_lamp.lamp": (chain_lamp("lamp"), (0, 0, -20), 2.4), "chain_lamp.ash": (chain_lamp("ash"), (0, 0, -20), 2.4), "chain_lamp.fort": (chain_lamp("fort"), (0, 0, -20), 2.4),
    "shield": (offhand_shield, ARMOR_TURN, 2.0), "axe": (offhand_axe, (0, -30, 0), 2.0), "crossbow": (offhand_crossbow, (0, -30, 0), 2.0),
}


def bake_one(key):
    fn, rot, ortho = LIST[key]
    R.reset((CELL * 2, CELL * 2), 40)
    M = mats()
    R.studio()
    fn(M)
    group_all(rot)
    # 크기 맞추기: 모든 모양의 화면 위 경계를 재서 칸의 82%에 맞춤(부위마다 들쭉날쭉하지 않게)
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    size = max(hi.x - lo.x, hi.z - lo.z)
    mid = (lo + hi) / 2
    R.camera((mid.x, -4.2, mid.z + 0.35), (mid.x, 0, mid.z), ortho=size / 0.82)
    p = os.path.join(TMP, key + ".png")
    R.render(p)
    from PIL import Image
    Image.open(p).resize((CELL, CELL), Image.LANCZOS).save(p)
    print("굽기", key, flush=True)


def pack():
    from PIL import Image
    keys = list(LIST.keys())
    rows = (len(keys) + COLS - 1) // COLS
    atlas = Image.new("RGBA", (COLS * CELL, rows * CELL), (0, 0, 0, 0))
    idx = {}
    for i, k in enumerate(keys):
        p = os.path.join(TMP, k + ".png")
        if not os.path.exists(p):
            continue
        atlas.paste(Image.open(p), ((i % COLS) * CELL, (i // COLS) * CELL))
        idx[k] = i
    atlas.save(os.path.join(OUT, "atlas.png"))
    json.dump({"cell": CELL, "cols": COLS, "keys": idx}, open(os.path.join(OUT, "atlas.json"), "w"), ensure_ascii=False, indent=1)
    print("묶음", len(idx))


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    if args == ["pack"]:
        pack()
    else:
        for k in (args or list(LIST.keys())):
            bake_one(k)
        pack()
