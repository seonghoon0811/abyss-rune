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
    M["glass"] = P("glass", (0.42, 0.16, 0.03), 0.0, 0.3, (1.0, 0.5, 0.15), 0.5)
    M["violet"] = P("violet", (0.3, 0.15, 0.45), 0.0, 0.3, (0.7, 0.45, 1.0), 7.0)
    M["blue"] = P("bluegl", (0.1, 0.2, 0.4), 0.0, 0.3, (0.45, 0.7, 1.0), 3.0)
    M["soot"] = P("soot", (0.045, 0.04, 0.036), 0.6, 0.58, bump=0.35, scale=18)
    M["paper"] = P("paper", (0.34, 0.3, 0.22), 0.0, 0.85, bump=0.2, scale=50)
    # 12-24 4차: 장난감처럼 매끈하던 겉 → 모서리 닳음(밝게)·틈 때(어둡게)·잔 긁힘
    for k, edge, grime, scr in (("steel", (0.62, 0.62, 0.6), 0.75, 0.5), ("steel_lt", (0.85, 0.85, 0.82), 0.6, 0.4),
                                ("bronze", (0.85, 0.6, 0.32), 0.75, 0.4), ("silver", (0.95, 0.95, 0.95), 0.5, 0.3),
                                ("soot", (0.4, 0.36, 0.32), 0.8, 0.5), ("black", (0.2, 0.2, 0.22), 0.6, 0.12),
                                ("alloy", (1.0, 0.97, 0.9), 0.5, 0.25), ("leather", (0.36, 0.22, 0.12), 0.8, 0.6),
                                ("leather_dk", (0.22, 0.14, 0.09), 0.8, 0.5), ("wood", (0.28, 0.18, 0.1), 0.75, 0.5),
                                ("cloth", (0.26, 0.24, 0.2), 0.8, 0.0), ("cloth_dk", (0.16, 0.17, 0.18), 0.8, 0.0),
                                ("bone", (0.7, 0.64, 0.52), 0.8, 0.3)):
        if k in M:
            wear(M[k], edge, grime, scr)
    return M


def wear(m, edge_col, grime=0.7, scratch=0.4, radius=0.018):
    """모서리 닳음(Bevel 노멀과 면 노멀 차) + 틈 때(AO) + 잔 긁힘(늘린 잡음 가는 줄). 바탕색 입력을 이 사슬로 바꿈."""
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    L = nt.links
    base = tuple(p.inputs["Base Color"].default_value)
    old = p.inputs["Base Color"].links[0].from_socket if p.inputs["Base Color"].links else None
    rgb = nt.nodes.new("ShaderNodeRGB")
    rgb.outputs[0].default_value = base
    src = old or rgb.outputs[0]
    bev = nt.nodes.new("ShaderNodeBevel")
    bev.inputs["Radius"].default_value = radius
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    L.new(bev.outputs[0], dot.inputs[0])
    L.new(geo.outputs["Normal"], dot.inputs[1])
    em = nt.nodes.new("ShaderNodeMapRange")
    em.inputs["From Min"].default_value = 0.995
    em.inputs["From Max"].default_value = 0.9
    L.new(dot.outputs["Value"], em.inputs["Value"])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 26.0
    nz.inputs["Detail"].default_value = 6.0
    L.new(tc.outputs["Object"], nz.inputs["Vector"])
    nm = nt.nodes.new("ShaderNodeMapRange")
    nm.inputs["From Min"].default_value = 0.38
    nm.inputs["From Max"].default_value = 0.62
    L.new(nz.outputs["Fac"], nm.inputs["Value"])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    L.new(em.outputs["Result"], mul.inputs[0])
    L.new(nm.outputs["Result"], mul.inputs[1])
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    L.new(mul.outputs[0], mx.inputs[0])
    L.new(src, mx.inputs[6])
    mx.inputs[7].default_value = (*edge_col, 1)
    out = mx.outputs[2]
    if scratch > 0:   # 잔 긁힘: 한쪽으로 늘린 잡음의 가는 띠
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (90.0, 3.0, 90.0)
        mp.inputs["Rotation"].default_value = (0.3, 0.7, 0.5)
        L.new(tc.outputs["Object"], mp.inputs["Vector"])
        sn = nt.nodes.new("ShaderNodeTexNoise")
        sn.inputs["Detail"].default_value = 2.0
        L.new(mp.outputs[0], sn.inputs["Vector"])
        sm = nt.nodes.new("ShaderNodeMapRange")
        sm.inputs["From Min"].default_value = 0.66
        sm.inputs["From Max"].default_value = 0.7
        sm.inputs["To Max"].default_value = scratch
        L.new(sn.outputs["Fac"], sm.inputs["Value"])
        m2 = nt.nodes.new("ShaderNodeMix")
        m2.data_type = "RGBA"
        L.new(sm.outputs["Result"], m2.inputs[0])
        L.new(out, m2.inputs[6])
        m2.inputs[7].default_value = (*edge_col, 1)
        out = m2.outputs[2]
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.12
    L.new(out, ao.inputs["Color"])
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    L.new(ao.outputs["AO"], inv.inputs[1])
    gk = nt.nodes.new("ShaderNodeMath")
    gk.operation = "MULTIPLY"
    gk.inputs[1].default_value = grime
    L.new(inv.outputs[0], gk.inputs[0])
    m3 = nt.nodes.new("ShaderNodeMix")
    m3.data_type = "RGBA"
    L.new(gk.outputs[0], m3.inputs[0])
    L.new(out, m3.inputs[6])
    m3.inputs[7].default_value = (base[0] * 0.25, base[1] * 0.22, base[2] * 0.2, 1)
    L.new(m3.outputs[2], p.inputs["Base Color"])
    return m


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


def rivets(mat, pts, y, r=0.028):
    """못 줄(12-24 4차): 판 가장자리 못 — 46px에서 「쇠판」으로 읽히는 잔 점."""
    for x, z in pts:
        prim("sphere", mat, (x, y, z), scale=(r, r * 0.7, r))


def stitch(mat, a, b, n=6, w=0.012):
    """바늘땀(끊긴 짧은 홈 n개)."""
    for i in range(n):
        t0 = (i + 0.15) / n
        t1 = (i + 0.6) / n
        groove(tuple(a[j] + (b[j] - a[j]) * t0 for j in range(3)), tuple(a[j] + (b[j] - a[j]) * t1 for j in range(3)), mat, w)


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
    # 순례자 두건(4차): 앞이 트인 천 두건(어두운 얼굴 틈이 보이게 앞으로 돌림) + 어깨로 퍼지는 자락 + 이마 가죽 띠 + 주름
    shell(M["cloth"], 0.62, -35, 90, 28, 332, 0.07, (0, 0.04, 0.12), sx=0.92)   # 앞(경도 0)만 트인 두건
    prim("sphere", M["cloth_dk"], (0, 0.1, 0.08), scale=(0.98, 0.98, 1.06))   # 안쪽 어둠
    prim("cyl", M["cloth"], (0, 0.16, 0.74), (-40, 0, 0), (0.36, 0.36, 0.44), r1=0.5, r2=0.0, subsurf=1)   # 뒤로 늘어진 끝
    prim("cyl", M["cloth"], (0, 0.08, -0.52), scale=(1.5, 1.25, 0.5), r1=0.62, r2=0.36, subsurf=1, seg=24)   # 어깨 자락
    for a2 in (-50, -20, 20, 50):   # 자락 주름
        r_ = math.radians(a2)
        groove((0.5 * math.sin(r_), -0.46 * math.cos(r_), -0.32), (0.86 * math.sin(r_), -0.7 * math.cos(r_), -0.72), M["cloth_dk"], 0.025)
    shell(M["leather"], 0.645, 26, 36, 30, 330, 0.03, (0, 0.04, 0.12), sx=0.92)   # 이마 띠
    prim("cube", M["bronze"], (0.0, -0.36, 0.5), (0, 0, 45), (0.09, 0.03, 0.09), bevel=0.01)
    prim("torus", M["leather_dk"], (0.36, -0.42, -0.2), (90, 0, 0), (1, 1, 1), R=0.06, r=0.02)   # 여밈 고리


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


def _spaul(M, cap, lame, trim, n=3, haute=None, extra=None, stud=None):
    """견갑(12-23 3차): 한 짝만 그리면 투구·그릇·벌집으로 읽혀서 → 좌우 한 쌍을 어깨선처럼 바깥으로 기울여 놓음.
    한 짝 = 납작한 갓 + 바깥 쪽으로 넓어지며 내려가는 띠 n(앞 반쪽만) + 테."""
    def one():
        shell(cap, 0.56, 22, 90, -120, 120, 0.06, sx=0.82)
        shell(trim, 0.572, 22, 26, -120, 120, 0.03, sx=0.82)
        for q in range(n):
            rr = 0.6 + q * 0.05
            c = (0.0, 0.0, -0.2 * (q + 1) + 0.12)
            shell(lame, rr, -4, 20, -105 + q * 6, 105 - q * 6, 0.05, c, sx=0.84 + q * 0.03)
            shell(trim, rr + 0.012, -4, -1, -105 + q * 6, 105 - q * 6, 0.03, c, sx=0.84 + q * 0.03)
            if stud is not None:   # 띠마다 못 셋(4차)
                for lo in (-55, 0, 55):
                    la, lr = math.radians(8), math.radians(lo)
                    prim("sphere", stud, ((0.84 + q * 0.03) * (rr + 0.03) * math.cos(la) * math.sin(lr), -(rr + 0.03) * math.cos(la) * math.cos(lr), c[2] + (rr + 0.03) * math.sin(la)), scale=(0.035, 0.03, 0.035))
        if extra is not None:
            extra()
    for sd in (-1, 1):
        gather(one, (sd * float(os.environ.get("SH_DX", "0.5")), 0, 0), (0, sd * float(os.environ.get("SH_R", "-22")), 0), 0.8)


def shoulder_wind(M):
    # 길손 견갑: 가죽 갓 + 누빈 천 띠 + 청동 징
    def fur():   # 갓 위 털 뭉치 + 묶은 끈(4차)
        for i in range(7):
            a2 = math.radians(-70 + i * 23)
            prim("sphere", M["cloth_dk"], (0.4 * math.sin(a2), -0.4 * math.cos(a2) * 0.6, 0.44 + 0.06 * math.cos(a2)), scale=(0.12, 0.1, 0.09), subsurf=1)
        groove((-0.1, -0.56, 0.4), (0.12, -0.6, -0.3), M["leather"], 0.03)
    _spaul(M, M["leather"], M["leather_dk"], M["leather"], 4, extra=fur, stud=M["bronze"])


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
    # 성채 판금 견갑: 강철 갓 + 띠 셋 + 밝은 테 + 갓 위 솟은 등줄 + 청동 못
    def ridge():
        shell(M["steel_lt"], 0.46, 50, 90, -50, 50, 0.14, (0, 0.04, 0.12))
        prim("cyl", M["bronze"], (0, -0.5, 0.32), (60, 0, 0), (0.09, 0.09, 0.05))
    _spaul(M, M["steel"], M["steel"], M["steel_lt"], 4, extra=ridge, stud=M["steel_lt"])


def shoulder_pipe(M):
    # 룬 공학 견갑: 검은 합금 갓 + 합금 띠 + 청록 빛 테·심
    def core():
        prim("cyl", M["teal"], (0, -0.46, 0.36), (54, 0, 0), (0.13, 0.13, 0.05))
        prim("torus", M["alloy"], (0, -0.46, 0.36), (54, 0, 0), (1, 1, 1), R=0.09, r=0.02)
        for lo in (-45, 45):
            a = math.radians(lo)
            pts = [(0.56 * 1.1 * math.cos(math.radians(la)) * math.sin(a), -0.56 * math.cos(math.radians(la)) * math.cos(a), 0.56 * math.sin(math.radians(la))) for la in (30, 55, 80)]
            tube(pts, 0.026, M["teal"])
    _spaul(M, M["black"], M["alloy"], M["teal"], 4, extra=core)


# ------------------------------------------------------------------ 상의

def armor_coat(M):
    # 길손 외투(4차): 등 뒤로 넘긴 두건 + 거친 깃 + 갈라진 긴 자락(톱니로 해진 끝) + 덧댄 천 + 엇갈린 가슴 끈 + 허리 주머니
    shell(M["cloth_dk"], 0.42, 10, 80, -200, 20, 0.06, (0, 0.18, 0.62))   # 넘긴 두건(뒤)
    prim("cyl", M["cloth"], (0, 0.02, 0.25), scale=(1.0, 0.6, 0.95), r1=0.5, r2=0.56, subsurf=1, seg=24)
    for sx in (-1, 1):
        pts = [(sx * 0.02, -0.15), (sx * 0.5, -0.15), (sx * 0.66, -0.92), (sx * 0.56, -1.02), (sx * 0.46, -0.92),
               (sx * 0.36, -1.04), (sx * 0.24, -0.94), (sx * 0.1, -1.02)]
        if sx < 0:
            pts = list(reversed(pts))
        plate(pts, 0.32, M["cloth"], y=0.02, bevel=0.03)
        shell(M["leather"], 0.3, 0, 90, -180, 180, 0.05, (sx * 0.52, 0.02, 0.56))
        prim("torus", M["leather_dk"], (sx * 0.52, 0.02, 0.56), scale=(1, 1, 1), R=0.3, r=0.025)
        stitch(M["leather_dk"], (sx * 0.12, -0.16, -0.3), (sx * 0.5, -0.16, -0.9), 6, 0.012)
    plate([(-0.06, 0.6), (0.06, 0.6), (0.06, -1.0), (-0.06, -1.0)], 0.34, M["cloth_dk"], y=0.0, bevel=0.01)   # 앞섶 틈
    for i in range(9):   # 거친 털 깃
        a2 = math.radians(200 + i * 17.5)
        prim("sphere", M["leather_dk"], (0.34 * math.cos(a2), -0.12 + 0.05 * math.sin(a2), 0.74 + 0.12 * math.sin(a2) * 0.4),
             scale=(0.12, 0.1, 0.1), subsurf=1)
    plate([(0.18, 0.18), (0.4, 0.2), (0.38, -0.02), (0.17, -0.0)], 0.36, M["cloth_dk"], bevel=0.01)   # 덧댄 천
    stitch(M["leather"], (0.18, -0.19, 0.19), (0.4, -0.19, 0.21), 4, 0.01)
    prim("cube", M["leather"], (0, -0.04, -0.12), scale=(1.1, 0.62, 0.13), bevel=0.02)   # 허리띠
    prim("cube", M["bronze"], (0, -0.36, -0.12), scale=(0.14, 0.04, 0.15), bevel=0.01)
    prim("cube", M["leather_dk"], (-0.34, -0.36, -0.28), scale=(0.22, 0.1, 0.24), bevel=0.04)   # 주머니
    prim("cube", M["leather"], (-0.34, -0.42, -0.2), scale=(0.23, 0.03, 0.1), bevel=0.02)
    groove((-0.42, -0.33, 0.6), (0.36, -0.33, -0.04), M["leather_dk"], 0.07)   # 가슴 끈(엇갈림)
    groove((0.42, -0.33, 0.6), (-0.2, -0.33, 0.06), M["leather_dk"], 0.05)
    prim("cyl", M["bronze"], (-0.1, -0.38, 0.34), (90, 0, 0), (0.08, 0.08, 0.03))


CUIRASS = [(-0.34, 0.74), (-0.12, 0.74), (0.0, 0.56), (0.12, 0.74), (0.34, 0.74), (0.6, 0.62), (0.62, 0.42), (0.46, 0.22),
           (0.44, -0.1), (0.36, -0.42), (-0.36, -0.42), (-0.44, -0.1), (-0.46, 0.22), (-0.62, 0.42), (-0.6, 0.62)]


def _cuirass(M, mat, trim, lame):
    plate(CUIRASS, 0.42, mat, bevel=0.06)
    for k in range(3):   # 허리 아래 늘어진 판 셋(겹침)
        w = 0.4 + k * 0.05
        z = -0.5 - k * 0.15
        plate([(-w, z + 0.1), (w, z + 0.1), (w + 0.04, z - 0.06), (-w - 0.04, z - 0.06)], 0.36, lame, y=-0.02 * k, bevel=0.025)
    for sx in (-1, 1):   # 어깨 갓
        shell(mat, 0.3, 0, 90, -180, 180, 0.05, (sx * 0.6, 0.0, 0.5))
        prim("torus", trim, (sx * 0.6, 0.0, 0.5), R=0.3, r=0.022)
    prim("torus", trim, (0, -0.22, 0.6), (90, 0, 0), (1.3, 0.8, 1), R=0.16, r=0.025)   # 목둘레 테


def armor_plate(M):
    # 성채 흉갑(4차): 가슴판 위 솟은 배판(V) + 목가리개 두 겹 + 가장자리 못 + 어깨 갓 아래 띠 + 허리띠 버클
    _cuirass(M, M["steel"], M["steel_lt"], M["steel"])
    plate([(-0.4, 0.12), (0.4, 0.12), (0.36, -0.3), (0.0, -0.4), (-0.36, -0.3)], 0.48, M["steel"], bevel=0.035)   # 배판
    plate([(-0.4, 0.12), (0.4, 0.12), (0.39, 0.07), (-0.39, 0.07)], 0.5, M["steel_lt"], bevel=0.008)
    prim("cube", M["steel_lt"], (0, -0.23, 0.38), scale=(0.05, 0.04, 0.4), bevel=0.01)   # 가운데 등줄(위)
    for k in range(2):   # 목가리개 두 겹
        prim("torus", M["steel"], (0, -0.08 - k * 0.03, 0.68 - k * 0.07), (80, 0, 0), (1.5 - k * 0.15, 1.0, 1), R=0.2, r=0.04)
    rivets(M["steel_lt"], [(x, 0.6 - abs(x) * 0.25) for x in (-0.5, -0.3, 0.3, 0.5)] + [(-0.4, -0.05), (0.4, -0.05), (-0.36, 0.3), (0.36, 0.3)], -0.24)
    rivets(M["bronze"], [(-0.3, 0.05), (0.3, 0.05), (0, -0.33)], -0.27, 0.03)
    for sx in (-1, 1):   # 어깨 갓 아래 띠 둘
        for q in range(2):
            shell(M["steel"], 0.34 + q * 0.04, -24 - q * 16, 0 - q * 16, -180, 180, 0.04, (sx * 0.6, 0.0, 0.5 - q * 0.02))
    prim("cube", M["leather"], (0, -0.24, -0.4), scale=(0.84, 0.05, 0.08), bevel=0.01)
    prim("cube", M["bronze"], (0, -0.27, -0.4), scale=(0.1, 0.03, 0.1), bevel=0.01)


def armor_pipe(M):
    # 룬 공학 흉갑(4차): 선 합금 깃 + 가슴 가운데 큰 청록 심과 퍼지는 빛 홈 + 갈비처럼 겹친 합금 띠 + 배 마디
    _cuirass(M, M["black"], M["alloy"], M["alloy"])
    plate([(-0.24, 0.78), (0.24, 0.78), (0.3, 0.6), (-0.3, 0.6)], 0.46, M["alloy"], bevel=0.02)   # 선 깃
    for sx in (-1, 1):
        for k in range(3):   # 갈비 띠
            z = 0.32 - k * 0.16
            plate([(sx * 0.16, z), (sx * 0.46, z + 0.05), (sx * 0.44, z - 0.04), (sx * 0.16, z - 0.07)][:: sx], 0.47, M["alloy"], bevel=0.01)
        groove((sx * 0.16, -0.25, 0.22), (sx * 0.5, -0.25, 0.58), M["teal"], 0.022)
    for k in range(3):   # 배 마디
        plate([(-0.3, -0.02 - k * 0.12), (0.3, -0.02 - k * 0.12), (0.28, -0.11 - k * 0.12), (-0.28, -0.11 - k * 0.12)], 0.46, M["black"], bevel=0.015)
    groove((0, -0.25, -0.02), (0, -0.25, -0.36), M["teal"], 0.022)
    prim("cyl", M["teal"], (0, -0.25, 0.4), (90, 0, 0), (0.24, 0.24, 0.05), seg=6)
    prim("torus", M["alloy"], (0, -0.26, 0.4), (90, 0, 0), (1, 1, 1), R=0.14, r=0.03)


# ------------------------------------------------------------------ 장갑

# 12-23 3차: 공·원통 쌓기는 46px에서 공·통으로 읽힘 → 손등 윤곽(손가락 넷·벌린 엄지·벌어진 토시)을 판으로 깎음
GLOVE = [(-0.46, -0.98), (0.46, -0.98), (0.3, -0.42), (0.36, -0.2), (0.58, 0.02), (0.66, 0.16), (0.57, 0.22), (0.36, 0.08),
         (0.35, 0.22), (0.34, 0.47), (0.28, 0.52), (0.22, 0.48), (0.21, 0.26), (0.18, 0.26), (0.17, 0.64), (0.11, 0.69),
         (0.05, 0.64), (0.04, 0.27), (0.01, 0.27), (0.0, 0.72), (-0.06, 0.77), (-0.12, 0.72), (-0.13, 0.27), (-0.16, 0.26),
         (-0.17, 0.64), (-0.23, 0.69), (-0.29, 0.64), (-0.32, 0.2), (-0.3, -0.42)]
CUFF = [(-0.47, -0.99), (0.47, -0.99), (0.33, -0.4), (-0.33, -0.4)]


def _glove(M, mat, cuff, band, trim=None):
    plate(GLOVE, 0.3, mat, bevel=0.05)
    plate(CUFF, 0.36, cuff, bevel=0.03)
    plate([(-0.34, -0.44), (0.34, -0.44), (0.34, -0.34), (-0.34, -0.34)], 0.38, band, bevel=0.015)   # 손목 띠
    if trim is not None:
        plate([(-0.47, -0.99), (0.47, -0.99), (0.45, -0.91), (-0.45, -0.91)], 0.4, trim, bevel=0.01)   # 토시 끝 테


def gloves_wrap(M):
    _glove(M, M["leather"], M["cloth"], M["leather_dk"], M["leather_dk"])
    for z in (-0.82, -0.68, -0.54):   # 토시를 감은 천 끈
        groove((-0.42 + (z + 0.98) * 0.16, -0.2, z + 0.04), (0.42 - (z + 0.98) * 0.16, -0.2, z - 0.04), M["leather_dk"], 0.025)
    plate([(-0.3, 0.12), (0.3, 0.12), (0.3, 0.22), (-0.3, 0.22)], 0.34, M["leather_dk"], bevel=0.01)   # 손가락 마디 덧댐


def gloves_iron(M):
    _glove(M, M["steel"], M["steel"], M["leather_dk"], M["steel_lt"])
    for k in range(3):   # 손등 겹판 셋
        z = 0.06 - k * 0.14
        plate([(-0.31, z), (0.33, z), (0.31, z - 0.12), (-0.29, z - 0.12)], 0.36 + k * 0.01, M["steel"], bevel=0.02)
        plate([(-0.31, z), (0.33, z), (0.33, z - 0.02), (-0.31, z - 0.02)], 0.38 + k * 0.01, M["steel_lt"], bevel=0.005)
    for x in (-0.23, -0.06, 0.11, 0.28):   # 손가락 마디 홈
        for z in (0.36, 0.5):
            groove((x - 0.05, -0.17, z), (x + 0.04, -0.17, z), M["soot"], 0.012)
    prim("cyl", M["bronze"], (0, -0.22, -0.68), (90, 0, 0), (0.1, 0.1, 0.05))


def gloves_circuit(M):
    _glove(M, M["black"], M["alloy"], M["alloy"], M["teal"])
    for x in (-0.23, -0.06, 0.11, 0.28):   # 손가락마다 청록 빛 줄
        groove((x, -0.17, 0.3), (x, -0.17, 0.58), M["teal"], 0.016)
    prim("cyl", M["teal"], (0, -0.2, -0.05), (90, 0, 0), (0.13, 0.13, 0.05))
    prim("torus", M["alloy"], (0, -0.21, -0.05), (90, 0, 0), (1, 1, 1), R=0.13, r=0.022)
    groove((-0.36, -0.2, -0.72), (0.36, -0.2, -0.72), M["teal"], 0.018)


# ------------------------------------------------------------------ 하의

TROUSER = [(-0.5, 0.72), (0.5, 0.72), (0.56, 0.3), (0.5, -0.95), (0.12, -0.95), (0.03, 0.05), (-0.03, 0.05), (-0.12, -0.95),
           (-0.5, -0.95), (-0.56, 0.3)]


def _legs(M, mat, knee=None, band=None):
    plate(TROUSER, 0.4, mat, bevel=0.06)
    plate([(-0.52, 0.62), (0.52, 0.62), (0.53, 0.78), (-0.53, 0.78)], 0.46, band or M["leather"], bevel=0.02)   # 허리띠 자리
    for sx in (-1, 1):
        plate([(sx * 0.12, -0.84), (sx * 0.5, -0.84), (sx * 0.5, -0.96), (sx * 0.12, -0.96)][:: sx], 0.44, band or M["leather_dk"], bevel=0.015)   # 바짓단
        if knee:
            prim("sphere", knee, (sx * 0.3, -0.22, -0.32), scale=(0.34, 0.14, 0.3), subsurf=1)


def pants_wrap(M):
    # 길손 바지(4차): 정강이 감은 천 끈 + 허벅지 덧댄 천 + 주름 + 새끼줄 허리띠와 늘어진 매듭
    _legs(M, M["cloth"], None, M["leather_dk"])
    for sx in (-1, 1):
        plate([(sx * 0.16, -0.12), (sx * 0.46, -0.12), (sx * 0.44, -0.36), (sx * 0.18, -0.36)][:: sx], 0.44, M["leather"], bevel=0.02)   # 무릎 덧댐
        for z in (-0.5, -0.62, -0.74):
            groove((sx * 0.14, -0.22, z + 0.05), (sx * 0.5, -0.22, z - 0.03), M["cloth_dk"], 0.03)
        groove((sx * 0.22, -0.21, 0.5), (sx * 0.4, -0.21, 0.12), M["cloth_dk"], 0.018)   # 주름
        groove((sx * 0.3, -0.21, 0.5), (sx * 0.46, -0.21, 0.24), M["cloth_dk"], 0.014)
    plate([(-0.48, 0.38), (-0.26, 0.4), (-0.27, 0.12), (-0.5, 0.1)], 0.44, M["leather"], bevel=0.015)   # 덧댄 가죽
    stitch(M["leather_dk"], (-0.47, -0.23, 0.36), (-0.28, -0.23, 0.38), 4, 0.01)
    prim("torus", M["leather_dk"], (0.18, -0.26, 0.68), (90, 0, 0), (1, 1, 1), R=0.05, r=0.02)   # 매듭
    groove((0.18, -0.26, 0.64), (0.24, -0.26, 0.3), M["leather_dk"], 0.022)
    groove((0.18, -0.26, 0.64), (0.1, -0.26, 0.36), M["leather_dk"], 0.022)


def pants_guard(M):
    # 성채 하의(4차): 허벅지 판 두 겹 + 날개 달린 무릎 갓 + 정강이 띠 + 허리띠 버클 + 못
    _legs(M, M["cloth_dk"], None, M["leather"])
    for sx in (-1, 1):
        for k in range(2):
            z = 0.52 - k * 0.24
            plate([(sx * 0.08, z), (sx * 0.54, z), (sx * 0.52, z - 0.24), (sx * 0.1, z - 0.24)][:: sx], 0.48 + k * 0.02, M["steel"], y=-0.01 * k, bevel=0.025)
            rivets(M["steel_lt"], [(sx * 0.14, z - 0.05), (sx * 0.48, z - 0.05)], -0.26 - k * 0.01)
        shell(M["steel"], 0.2, 20, 90, -100, 100, 0.04, (sx * 0.3, -0.1, -0.2), sx=1.1)   # 무릎 갓(납작)
        plate([(sx * 0.3, -0.12), (sx * 0.56, -0.06), (sx * 0.52, -0.3)][:: sx], 0.5, M["steel_lt"], bevel=0.01)   # 날개
        for z in (-0.5, -0.66, -0.82):   # 정강이 띠
            plate([(sx * 0.14, z), (sx * 0.5, z), (sx * 0.49, z - 0.08), (sx * 0.15, z - 0.08)][:: sx], 0.46, M["steel"], bevel=0.01)
    prim("cube", M["bronze"], (0, -0.25, 0.7), scale=(0.12, 0.03, 0.1), bevel=0.01)


def pants_pipe(M):
    # 룬 공학 하의(4차): 엉덩이 합금 판 + 무릎 원통 마디 + 정강이 마디 셋 + 청록 빛 줄
    _legs(M, M["cloth_dk"], None, M["alloy"])   # 밑옷은 어두운 천(검은 합금 판은 빛을 받아 회색으로 날아감)
    for sx in (-1, 1):
        plate([(sx * 0.1, 0.6), (sx * 0.56, 0.56), (sx * 0.5, 0.3), (sx * 0.12, 0.36)][:: sx], 0.46, M["alloy"], bevel=0.015)
        prim("cyl", M["alloy"], (sx * 0.3, -0.2, -0.2), (0, 90, 0), (0.14, 0.14, 0.44), seg=16)
        prim("cyl", M["teal"], (sx * 0.3, -0.33, -0.2), (90, 0, 0), (0.06, 0.06, 0.03))
        for k in range(3):
            z = -0.42 - k * 0.15
            plate([(sx * 0.14, z), (sx * 0.5, z), (sx * 0.48, z - 0.1), (sx * 0.16, z - 0.1)][:: sx], 0.46, M["black"], bevel=0.012)
        groove((sx * 0.4, -0.25, 0.28), (sx * 0.44, -0.25, -0.08), M["teal"], 0.026)
        groove((sx * 0.3, -0.25, -0.36), (sx * 0.3, -0.25, -0.84), M["teal"], 0.022)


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
    for i in range(6):   # 털 덧단(4차)
        prim("sphere", M["cloth_dk"], (-0.34 + i * 0.095, -0.24, 0.86), scale=(0.08, 0.08, 0.09), subsurf=1)
    plate([(0.36, -0.22), (0.56, -0.32), (0.62, -0.44), (0.38, -0.44)], 0.46, M["leather_dk"], bevel=0.02)   # 발끝 덧댐
    stitch(M["leather"], (0.36, -0.25, -0.24), (0.58, -0.25, -0.36), 4, 0.01)


def boots_march(M):
    _boot(M, M["leather_dk"], M["black"], M["steel"])
    plate([(-0.12, 0.66), (0.16, 0.66), (0.2, 0.05), (0.02, -0.02), (-0.14, 0.1)], 0.5, M["steel"], bevel=0.03)   # 정강이 판
    plate([(0.3, -0.18), (0.5, -0.27), (0.66, -0.4), (0.66, -0.5), (0.32, -0.5)], 0.5, M["steel"], bevel=0.03)   # 발끝 쇠
    for z in (0.2, 0.45):   # 버클 끈 둘(4차)
        prim("cube", M["leather"], (-0.24, -0.25, z), scale=(0.26, 0.04, 0.07), bevel=0.01)
        prim("cube", M["bronze"], (-0.3, -0.28, z), scale=(0.06, 0.03, 0.09), bevel=0.01)
    rivets(M["steel_lt"], [(-0.08, 0.58), (0.14, 0.58), (0.0, 0.08), (0.4, -0.3), (0.58, -0.42)], -0.26)


def boots_thrust(M):
    _boot(M, M["black"], M["alloy"], M["alloy"])
    groove((-0.02, -0.24, 0.62), (0.04, -0.24, -0.04), M["teal"], 0.024)
    groove((0.04, -0.24, -0.04), (0.5, -0.24, -0.34), M["teal"], 0.024)
    plate([(-0.38, -0.12), (-0.12, -0.12), (-0.12, -0.46), (-0.38, -0.46)], 0.5, M["alloy"], bevel=0.02)   # 뒤꿈치 쇠
    for z in (0.3, 0.48):   # 발목 마디(4차)
        plate([(-0.37, z), (0.12, z), (0.12, z - 0.07), (-0.37, z - 0.07)], 0.48, M["alloy"], bevel=0.01)
    prim("cyl", M["alloy"], (-0.42, 0.0, -0.3), (0, 90, 0), (0.16, 0.16, 0.14), seg=12)   # 뒤꿈치 분사구
    prim("cyl", M["teal"], (-0.5, 0.0, -0.3), (0, 90, 0), (0.1, 0.1, 0.03), seg=12)


def _boots_turn(fn):
    def f(M):
        fn(M)
        group_all((0, 0, -22))
    return f


# ------------------------------------------------------------------ 목걸이 · 반지 · 허리띠

def amulet_bone(M):
    pts = arc_pts(0, 0.2, 0.36, 200, 340, 20)
    tube([(x, 0, z) for x, z in pts], 0.03, M["leather_dk"])
    for i, x in enumerate((-0.2, 0.0, 0.2)):
        L = 0.56 if i == 1 else 0.42
        o = prim("cyl", M["bone"], (x, -0.02, -0.08 - L * 0.4), (0, -x * 40, 0), (0.2, 0.2, L), r1=0.5, r2=0.04, subsurf=1)
    prim("cube", M["bronze"], (0, -0.08, 0.05), (0, 0, 45), (0.08, 0.04, 0.08), bevel=0.01)
    groove((-0.04, -0.1, -0.2), (0.04, -0.1, -0.36), M["ember"], 0.012)


def amulet_glass(M):
    # 유리 목걸이(4차): 큰 공 대신 물방울 꼴 호박빛 결정 + 청동 발톱 틀 + 사슬
    pts = arc_pts(0, 0.3, 0.32, 200, 340, 20)
    tube([(x, 0, z) for x, z in pts], 0.022, M["alloy"])
    prim("cyl", M["glass"], (0, -0.04, -0.05), scale=(0.34, 0.34, 0.26), r1=0.3, r2=0.5, seg=8)
    prim("cyl", M["glass"], (0, -0.04, -0.4), (180, 0, 0), (0.34, 0.34, 0.44), r1=0.5, r2=0.0, seg=8)
    for a2 in (0, 120, 240):   # 발톱 틀
        x, y = 0.17 * math.cos(math.radians(a2 + 90)), 0.17 * math.sin(math.radians(a2 + 90))
        tube([(0, -0.04, 0.12), (x * 1.1, y - 0.04, 0.0), (x * 0.9, y - 0.04, -0.2), (x * 0.3, y - 0.04, -0.4)], 0.025, M["bronze"])
    prim("torus", M["bronze"], (0, -0.04, 0.12), (90, 0, 0), (1, 1, 1), R=0.06, r=0.02)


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
    # 12-23 3차: 가는 고리(팔찌처럼 읽힘) → 높이 있는 띠 + 큰 버클(앞) + 띠 테
    shell(band, 0.62, -9, 9, -180, 180, 0.05, (0, 0, 0.25), sx=1.0, nu=48, nv=3)
    shell(M["leather_dk"] if band is not M["leather_dk"] else M["soot"], 0.628, 7, 9, -180, 180, 0.02, (0, 0, 0.25), nu=48, nv=1)
    shell(M["leather_dk"] if band is not M["leather_dk"] else M["soot"], 0.628, -9, -7, -180, 180, 0.02, (0, 0, 0.25), nu=48, nv=1)
    prim("cube", buckle, (0, -0.64, 0.25), (0, 0, 0), (0.2, 0.05, 0.16), bevel=0.03)
    prim("cube", band, (0, -0.69, 0.25), (0, 0, 0), (0.1, 0.03, 0.08), bevel=0.01)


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
    # 성채 대검(4차): 넓은 날 + 좁은 손잡이 쪽 날(리카소)과 걸쇠 + 아래로 꺾인 긴 막이 + 둥근 판 자루끝
    blade(M, [(-0.09, -0.3), (0.09, -0.3), (0.09, -0.08), (0.16, -0.04), (0.16, 0.95), (0, 1.15), (-0.16, 0.95), (-0.16, -0.04), (-0.09, -0.08)], M["steel"])
    for sx in (-1, 1):
        plate([(sx * 0.09, -0.12), (sx * 0.2, -0.16), (sx * 0.16, -0.06)][:: sx], 0.06, M["steel_lt"], bevel=0.01)   # 걸쇠
    groove((0, -0.04, -0.02), (0, -0.04, 0.85), M["steel_lt"], 0.03)
    tube([(-0.52, 0, -0.46), (-0.4, 0, -0.35), (0.4, 0, -0.35), (0.52, 0, -0.46)], 0.045, M["steel"])
    prim("cyl", M["leather_dk"], (0, 0, -0.6), scale=(0.08, 0.08, 0.42))
    for z in (-0.46, -0.58, -0.7):
        prim("torus", M["steel"], (0, 0, z), R=0.045, r=0.012)
    prim("cyl", M["steel"], (0, 0, -0.86), (90, 0, 0), (0.24, 0.24, 0.08))
    prim("cyl", M["steel_lt"], (0, -0.04, -0.86), (90, 0, 0), (0.12, 0.12, 0.04))


def gs_ash(M):
    # 잿더미 대검(4차): 한쪽에 깊은 톱니 + 부러져 비스듬한 끝 + 날 밑을 감은 천 + 틈마다 잿불
    pts = [(-0.12, -0.3), (0.14, -0.3), (0.16, 0.05), (0.06, 0.12), (0.17, 0.3), (0.07, 0.38), (0.17, 0.56), (0.07, 0.64), (0.15, 0.82),
           (0.1, 0.96), (-0.1, 1.04), (-0.14, 0.5), (-0.12, 0.0)]
    blade(M, pts, M["soot"])
    for z in (0.09, 0.35, 0.61):
        groove((0.02, -0.04, z), (0.08, -0.04, z + 0.02), M["ember"], 0.018)
    groove((-0.04, -0.04, 0.6), (0.02, -0.04, 0.9), M["ember"], 0.012)   # 금
    for i, z in enumerate((-0.24, -0.16, -0.08)):
        prim("torus", M["cloth"], (0.01, 0, z), (0, 8 - i * 6, 0), (1.5, 0.7, 1), R=0.11, r=0.03)
    hilt(M, -0.34, 0.36, 0.44, M["soot"], M["soot"], M["leather"])


def gs_rune(M):
    # 룬 대검(4차): 두 갈래로 갈라진 날 사이에 청록 심 + 각진 날개 막이 + 마름모 자루끝
    for sx in (-1, 1):
        blade(M, [(sx * 0.05, -0.28), (sx * 0.15, -0.28), (sx * 0.15, 0.9), (sx * 0.06, 1.0), (sx * 0.05, 0.92)][:: sx], M["black"])
    plate([(-0.03, -0.25), (0.03, -0.25), (0.03, 0.9), (0.0, 1.16), (-0.03, 0.9)], 0.03, M["teal"], bevel=0.005)
    plate([(-0.46, -0.28), (-0.16, -0.24), (0.0, -0.18), (0.16, -0.24), (0.46, -0.28), (0.3, -0.4), (0.0, -0.36), (-0.3, -0.4)], 0.1, M["alloy"], bevel=0.015)
    prim("cyl", M["teal"], (0, -0.06, -0.31), (90, 0, 0), (0.1, 0.1, 0.03), seg=6)
    prim("cyl", M["black"], (0, 0, -0.6), scale=(0.08, 0.08, 0.44))
    for z in (-0.5, -0.7):
        prim("torus", M["alloy"], (0, 0, z), R=0.045, r=0.012)
    prim("cube", M["alloy"], (0, 0, -0.88), (0, 45, 0), (0.14, 0.12, 0.14), bevel=0.01)


def gs_hearth(M):
    # 화덕 대검(4차): 불꽃처럼 물결진 날(양날 물결) + 위로 휜 막이 + 잿불 심 + 유리 자루끝
    pts_r, pts_l = [], []
    for i in range(13):
        z = -0.3 + i * 0.105
        w = 0.15 + 0.035 * math.sin(i * 1.6)
        pts_r.append((w, z))
        pts_l.append((-0.15 - 0.035 * math.sin(i * 1.6 + 1.6), z))
    pts = pts_r + [(0.0, 1.2)] + list(reversed(pts_l))
    blade(M, pts, M["bronze"])
    groove((0.0, -0.04, -0.2), (0.0, -0.04, 0.95), M["ember"], 0.024)
    tube([(-0.46, 0, -0.22), (-0.36, 0, -0.33), (0.36, 0, -0.33), (0.46, 0, -0.22)], 0.04, M["bronze"])
    prim("cyl", M["leather_dk"], (0, 0, -0.58), scale=(0.08, 0.08, 0.4))
    prim("sphere", M["glass"], (0, 0, -0.84), scale=(0.16, 0.16, 0.16))
    prim("torus", M["bronze"], (0, 0, -0.84), (90, 0, 0), (1, 1, 1), R=0.16, r=0.025)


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
        if fam == "mine":   # 뒤쪽 곡괭이 날(4차)
            plate([(-0.08, 0.68), (-0.08, 0.56), (-0.62, 0.48), (-0.7, 0.52)], 0.07, M["steel"], bevel=0.012)
        if fam in ("siege", "rune"):   # 위 창끝
            plate([(-0.06, 0.78), (0.06, 0.78), (0.03, 1.02), (0.0, 1.1), (-0.03, 1.02)], 0.06, head, bevel=0.01)
        if fam == "rune":   # 도끼날 가운데 청록 둥근 심
            prim("torus", M["alloy"], (0.36, -0.06, 0.62), (90, 0, 0), (1, 1, 1), R=0.12, r=0.03)
            prim("cyl", M["teal"], (0.36, -0.06, 0.62), (90, 0, 0), (0.18, 0.18, 0.03), seg=16)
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
    if fam == "raider":   # 약탈꾼: 뒤 갈고리(4차)
        plate([(-0.05, 0.42), (-0.05, 0.32), (-0.34, 0.2), (-0.4, 0.3), (-0.3, 0.3)], 0.06, M["soot"], bevel=0.01)
    if fam == "rune":   # 룬: 위 뾰족 끝 + 손잡이 빛 고리
        plate([(-0.05, 0.46), (0.05, 0.46), (0.0, 0.66)], 0.05, M["alloy"], bevel=0.008)
        prim("torus", M["teal"], (0, 0, -0.3), R=0.06, r=0.016)
    if fam == "camp":   # 야영 손도끼: 자루 끝 가죽 끈 고리
        prim("torus", M["leather"], (0, 0, -0.68), (90, 0, 0), (1, 1, 1), R=0.08, r=0.02)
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
    if fam == "hunt":   # 끝이 바깥으로 꺾인 활(4차)
        pts = [(0.66 * s, 0.22 * s)] + pts + [(-0.66 * s, 0.22 * s)]
    elif fam == "rune":   # 각진 마디 활
        pts = [(0.6 * s, 0.1 * s), (0.42 * s, 0.42 * s), (0.0, 0.58 * s), (-0.42 * s, 0.42 * s), (-0.6 * s, 0.1 * s)]
        for x, z in pts[1:-1]:
            prim("sphere", M["teal"], (x, -0.02, z + 0.25 * s), scale=(0.06 * s, 0.06 * s, 0.06 * s))
    tube([(x, 0, z + 0.25 * s) for x, z in pts], (0.05 if fam in ("siege", "rune") else 0.035) * s, metal)
    if fam in ("wind", "hunt", "off"):   # 앞 발걸이 고리
        prim("torus", metal, (0, 0, 0.8 * s), (90, 0, 0), (1, 1.4, 1), R=0.1 * s, r=0.02 * s)
    if fam == "wind":
        for x in (0.3, -0.3):
            prim("torus", M["cloth"], (x * s, 0, 0.62 * s), (0, 0, 0), (1, 1, 1), R=0.05 * s, r=0.02 * s)
    l, r_ = pts[0], pts[-1]
    groove((l[0], -0.01, l[1] + 0.25 * s), (0, -0.01, 0.05 * s), M["cloth"], 0.008 * s)
    groove((r_[0], -0.01, r_[1] + 0.25 * s), (0, -0.01, 0.05 * s), M["cloth"], 0.008 * s)
    if fam == "rune":
        groove((0, -0.07 * s, -0.5 * s), (0, -0.07 * s, 0.4 * s), M["teal"], 0.02 * s)
    if fam == "powder":
        prim("cyl", M["bronze"], (0, -0.12 * s, 0.1 * s), scale=(0.12 * s, 0.12 * s, 0.4 * s))
        prim("cyl", M["ember"], (0, -0.12 * s, 0.32 * s), scale=(0.08 * s, 0.08 * s, 0.04 * s))
    if fam == "siege":   # 감는 손잡이(4차)
        prim("cyl", metal, (0, 0, -0.32 * s), (0, 90, 0), (0.12 * s, 0.12 * s, 0.4 * s))
        for sx in (-1, 1):
            tube([(sx * 0.2 * s, 0, -0.32 * s), (sx * 0.26 * s, 0, -0.5 * s), (sx * 0.36 * s, 0, -0.5 * s)], 0.025 * s, metal)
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
            if fam == "wind":   # 버들잎 날(넓게, 4차)
                blade(M, [(-0.04, 0.0), (0.04, 0.0), (0.12, 0.18), (0.08, 0.38), (0.0, 0.52), (-0.08, 0.38), (-0.12, 0.18)], M["steel"])
            elif fam == "tide":   # 미늘 작살: 양쪽 갈고리
                blade(M, [(-0.04, 0.0), (0.04, 0.0), (0.04, 0.26), (0.16, 0.16), (0.06, 0.38), (0.0, 0.56), (-0.06, 0.38), (-0.16, 0.16), (-0.04, 0.26)], M["steel"])
            else:   # 룬 세 갈래 날
                blade(M, [(-0.05, 0.0), (0.05, 0.0), (0.03, 0.5), (0, 0.62), (-0.03, 0.5)], M["black"])
                for sx in (-1, 1):
                    blade(M, [(sx * 0.04, 0.02), (sx * 0.16, 0.12), (sx * 0.14, 0.38), (sx * 0.08, 0.16)][:: sx], M["alloy"])
                groove((0, -0.04, 0.05), (0, -0.04, 0.48), M["teal"], 0.016)
        gather(head, (0, 0, 0.72))
        if fam == "wind":   # 깃 셋(4차)
            for a2 in (0, 120, 240):
                o = plate([(0.0, 0.0), (0.12, 0.06), (0.1, 0.3), (0.0, 0.26)], 0.01, M["bone"], bevel=0.003)
                o.location = Vector(o.location) + Vector((0, 0, -1.1))
                o.rotation_euler = Euler((math.radians(90), 0, math.radians(a2)))
        elif fam == "tide":   # 감긴 밧줄
            for k in range(4):
                prim("torus", M["cloth"], (0, 0, -0.85 - k * 0.05), scale=(1, 1, 1), R=0.11, r=0.025)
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
        P = R.mat_principled   # 큰 구슬은 빛을 낮춰야 하얗게 날아가지 않음(12-23 3차)
        core = {"lamp": P("orb_l", (0.45, 0.2, 0.06), 0.0, 0.12, (1.0, 0.5, 0.16), 0.55),
                "tune": P("orb_t", (0.08, 0.16, 0.34), 0.0, 0.12, (0.4, 0.62, 1.0), 0.7),
                "cell": P("orb_c", (0.05, 0.22, 0.2), 0.0, 0.12, (0.3, 0.95, 0.85), 0.6)}[fam]
        if fam != "cell":
            prim("sphere", core, (0, 0, 0.1), scale=(0.72, 0.72, 0.72))
        ring = {"lamp": M["bronze"], "tune": M["silver"], "cell": M["alloy"]}[fam]
        if fam == "tune":
            for a in (0, 60, 120):
                prim("torus", ring, (0, 0, 0.1), (a, 30, 0), (1, 1, 1), R=0.5, r=0.02)
        elif fam == "cell":   # 4차: 둥근 구슬 대신 각진 결정 + 합금 발톱 셋
            prim("cyl", core, (0, 0, 0.4), scale=(0.6, 0.6, 0.5), r1=0.5, r2=0.0, seg=6)
            prim("cyl", core, (0, 0, -0.1), (180, 0, 0), (0.6, 0.6, 0.5), r1=0.5, r2=0.0, seg=6)
            for a in (30, 150, 270):
                x, y = 0.34 * math.cos(math.radians(a)), 0.34 * math.sin(math.radians(a))
                tube([(x * 0.6, y * 0.6, -0.36), (x, y, -0.1), (x * 0.9, y * 0.9, 0.3)], 0.04, ring)
        else:   # 화로 구슬: 세로 청동 살 여섯 + 위 고리
            for a in (0, 30, 60, 90, 120, 150):
                prim("torus", ring, (0, 0, 0.1), (90, 0, a), (1, 1, 1), R=0.38, r=0.022)
            prim("torus", ring, (0, 0, 0.5), (0, 0, 0), (1, 1, 1), R=0.1, r=0.03)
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
        if fam == "seal":   # 4차: 가로지른 사슬 + 자물쇠
            for i in range(9):
                prim("torus", M["steel"], (-0.48 + i * 0.12, -0.2, -0.32), (0 if i % 2 else 90, 90, 0), (1, 1, 1), R=0.05, r=0.014)
            prim("cube", M["steel"], (0.08, -0.24, -0.36), scale=(0.16, 0.06, 0.14), bevel=0.02)
            prim("torus", M["steel"], (0.08, -0.24, -0.28), (90, 0, 0), (1, 1, 1), R=0.05, r=0.015)
            prim("cyl", M["violet"], (0, -0.19, 0.12), (90, 0, 0), (0.3, 0.3, 0.03), seg=6)
            groove((-0.3, -0.18, 0.12), (0.3, -0.18, 0.12), M["violet"], 0.015)
            prim("cube", M["alloy"], (0.46, -0.05, 0), scale=(0.08, 0.4, 0.18), bevel=0.01)
        elif fam == "read":
            prim("cyl", M["ember"], (0, -0.19, 0.08), (90, 0, 0), (0.22, 0.22, 0.03))
            prim("torus", M["bronze"], (0, -0.19, 0.08), (90, 0, 0), (0.5, 0.5, 0.5), R=0.3, r=0.04)
        else:
            for z in (-0.25, 0.0, 0.25):
                groove((-0.3, -0.18, z), (0.3, -0.18, z), M["paper"], 0.02)
            for z in (-0.36, 0.36):   # 4차: 두 띠 + 버클 + 끼운 깃펜
                prim("cube", M["leather"], (0.06, -0.19, z), scale=(1.0, 0.03, 0.1), bevel=0.01)
                prim("cube", M["steel"], (0.34, -0.21, z), scale=(0.08, 0.03, 0.13), bevel=0.01)
            tube([(-0.2, -0.2, 0.5), (-0.36, -0.2, 0.9), (-0.42, -0.2, 1.0)], 0.03, M["bone"])
    return f


def chain_lamp(fam):
    def f(M):
        metal = {"lamp": M["bronze"], "ash": M["soot"], "fort": M["steel"]}[fam]
        for i in range(3):   # 사슬이 길면 등이 작아짐(46px)
            prim("torus", metal, (0, 0, 0.47 - i * 0.12), (90 if i % 2 else 0, 0, 90 if i % 2 else 0), (1, 1, 1), R=0.05, r=0.014)
        if fam == "lamp":   # 4차: 둥근 유리 등 + 청동 살 + 갓
            prim("cyl", metal, (0, 0, 0.14), scale=(0.44, 0.44, 0.12), r1=0.2, r2=0.5)
            prim("sphere", M["glass"], (0, 0, -0.16), scale=(0.5, 0.5, 0.56))
            for a in (0, 45, 90, 135):
                prim("torus", metal, (0, 0, -0.16), (90, 0, a), (1, 1.12, 1), R=0.26, r=0.018)
            prim("cyl", metal, (0, 0, -0.46), scale=(0.3, 0.3, 0.08), r1=0.5, r2=0.3)
        elif fam == "ash":   # 열린 화로 바구니 + 잿불 덩이
            prim("cyl", metal, (0, 0, -0.42), scale=(0.62, 0.62, 0.14), r1=0.3, r2=0.5)
            for a in range(0, 360, 45):
                x, y = 0.28 * math.cos(math.radians(a)), 0.28 * math.sin(math.radians(a))
                tube([(x * 0.9, y * 0.9, -0.36), (x * 1.15, y * 1.15, -0.06), (x, y, 0.12)], 0.022, metal)
            prim("torus", metal, (0, 0, 0.12), R=0.28, r=0.025)
            for i, (x, z) in enumerate(((-0.1, -0.26), (0.08, -0.22), (0.0, -0.12), (0.14, -0.3), (-0.14, -0.16))):
                prim("cube", M["ember"], (x, 0.0, z), (20 * i, 30 * i, 10), (0.14, 0.12, 0.1), bevel=0.02)
        else:   # 성채 네모 등 + 뾰족 지붕 + 네 기둥
            prim("cyl", metal, (0, 0, 0.18), (0, 0, 45), (0.62, 0.62, 0.22), r1=0.5, r2=0.06, seg=4)
            prim("cube", M["glass"], (0, 0, -0.16), scale=(0.34, 0.34, 0.5))
            for sx in (-1, 1):
                for sy in (-1, 1):
                    prim("cube", metal, (sx * 0.18, sy * 0.18, -0.16), scale=(0.05, 0.05, 0.56), bevel=0.01)
            prim("cube", metal, (0, 0, -0.08), scale=(0.38, 0.38, 0.03))
            prim("cube", metal, (0, 0, -0.44), scale=(0.44, 0.44, 0.08), bevel=0.01)
            prim("cyl", M["steel"], (0, 0, -0.56), scale=(0.2, 0.2, 0.16), r1=0.5, r2=0.0)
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
        elif fam == "glass":   # 4차: 각진 마디 활(곧은 토막 다섯 + 마디 고리)
            pts = [(-0.2, -1.0), (0.1, -0.62), (0.3, -0.2), (0.3, 0.2), (0.1, 0.62), (-0.2, 1.0)]
            for x, z in pts[1:-1]:
                prim("sphere", M["alloy"], (x, 0, z), scale=(0.1, 0.1, 0.1))
            for x, z, sz in ((-0.2, -1.0, -1), (-0.2, 1.0, 1)):
                plate([(x - 0.02, z), (x + 0.12, z + sz * 0.04), (x + 0.02, z + sz * 0.2)] if sz > 0 else [(x - 0.02, z), (x + 0.02, z + sz * 0.2), (x + 0.12, z + sz * 0.04)], 0.04, M["alloy"], bevel=0.008)
        elif fam == "trail":   # 4차: 긴 비대칭 활(손잡이가 아래쪽) + 뿔 끝
            pts = [(-0.34 + 0.9 * (1 - ((t - 0.35) / 0.65) ** 2 if t > 0.35 else 1 - ((0.35 - t) / 0.35) ** 2) * 0.62, -1.12 + t * 2.3) for t in [i / 26 for i in range(27)]]
            for i, (x, z) in enumerate((pts[0], pts[-1])):
                sz = -1 if i == 0 else 1
                tube([(x, 0, z), (x - 0.12, 0, z + sz * 0.06), (x - 0.18, 0, z - sz * 0.04)], 0.035, M["bone"])
        tube([(x, 0, z) for x, z in pts], 0.085, limb)   # 46px 칸에서도 보이게 굵게
        if fam == "glass":
            tube([(x - 0.02, -0.05, z) for x, z in pts[6:-6]], 0.02, M["teal"])
        gi = len(pts) // 2 if fam != "trail" else int(len(pts) * 0.35)
        prim("cyl", M["leather_dk"], (pts[gi][0], 0, pts[gi][1]), scale=(0.2, 0.2, 0.34))
        groove((pts[0][0], 0, pts[0][1]), (pts[-1][0], 0, pts[-1][1]), M["cloth"], 0.02)
        if fam == "trail":   # 4차: 시위 뒤로 엇갈린 화살 셋(긴 활과 갈리는 윤곽)
            for k, (dz, ang) in enumerate(((0.0, 0), (0.06, 10), (-0.06, -10))):
                a3 = math.radians(ang)
                x0, z0 = -0.9, dz - 0.9 * math.sin(a3)
                x1, z1 = 0.5, dz + 0.5 * math.sin(a3)
                tube([(x0, 0.06, z0), (x1, 0.06, z1)], 0.016, M["wood"])
                blade(M, [(x1, z1 - 0.04), (x1 + 0.14, z1), (x1, z1 + 0.04)], M["steel"], 0.02)
                plate([(x0, z0), (x0 + 0.2, z0 + 0.02), (x0 + 0.18, z0 + 0.09), (x0 + 0.02, z0 + 0.07)], 0.01, M["bone"], y=0.06, bevel=0.003)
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
SHOULDER_TURN = tuple(float(v) for v in os.environ.get("SH_TURN", "-12,0,0").split(","))
BELT_TURN = (-24, 0, -12)
WEAPON_TILT = (0, -42, 0)

LIST = {
    "helm.hood": (helm_hood, (-6, 0, -14), 2.3), "helm.guard": (helm_guard, ARMOR_TURN, 2.3), "helm.watch": (helm_watch, ARMOR_TURN, 2.3),
    "shoulder.wind": (shoulder_wind, SHOULDER_TURN, 2.4), "shoulder.guard": (shoulder_guard, SHOULDER_TURN, 2.4), "shoulder.pipe": (shoulder_pipe, SHOULDER_TURN, 2.4),
    "armor.coat": (armor_coat, ARMOR_TURN, 2.5), "armor.plate": (armor_plate, ARMOR_TURN, 2.4), "armor.pipe": (armor_pipe, ARMOR_TURN, 2.3),
    "gloves.wrap": (gloves_wrap, ARMOR_TURN, 2.2), "gloves.iron": (gloves_iron, ARMOR_TURN, 2.2), "gloves.circuit": (gloves_circuit, ARMOR_TURN, 2.2),
    "pants.wrap": (pants_wrap, ARMOR_TURN, 2.4), "pants.guard": (pants_guard, ARMOR_TURN, 2.4), "pants.pipe": (pants_pipe, ARMOR_TURN, 2.4),
    "boots.wrap": (_boots_turn(boots_wrap), (0, 0, 0), 2.3), "boots.march": (_boots_turn(boots_march), (0, 0, 0), 2.4), "boots.thrust": (_boots_turn(boots_thrust), (0, 0, 0), 2.3),
    "amulet.bone": (amulet_bone, ARMOR_TURN, 2.0), "amulet.glass": (amulet_glass, ARMOR_TURN, 2.0), "amulet.cell": (amulet_cell, ARMOR_TURN, 2.0),
    "belt.strap": (belt_strap, BELT_TURN, 2.0), "belt.lamp": (belt_lamp, BELT_TURN, 2.0), "belt.cell": (belt_cell, BELT_TURN, 2.0),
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


FAT = {"staff": 2.1, "javelin": 2.4, "greatsword": 1.45, "greataxe": 1.6, "axe": 1.6, "heavy_crossbow": 1.3}


def bake_one(key):
    fn, rot, ortho = LIST[key]
    R.reset((CELL * 2, CELL * 2), 40)
    M = mats()
    R.studio()
    fn(M)
    piv = group_all(rot)
    fat = FAT.get(key.split(".")[0], 1.0)
    if fat != 1.0:   # 46px 칸에서 가는 막대가 사라지지 않게 두께만 과장
        piv.scale = (fat, fat, 1.0)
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


def _punch(im):
    """작은 칸(46px)에서 읽히게: 밝기·대비를 올리고, 알파를 넓혀 어두운 외곽선 한 겹(192px에서 5px ≈ 46px에서 1.2px)."""
    from PIL import Image, ImageEnhance, ImageFilter
    rgb = im.convert("RGB")
    rgb = ImageEnhance.Brightness(rgb).enhance(1.18)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.22)
    rgb = ImageEnhance.Color(rgb).enhance(1.15)
    a = im.split()[3]
    grow = a.filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.GaussianBlur(1.2))
    out = Image.new("RGBA", im.size, (14, 11, 9, 0))
    out.putalpha(grow.point(lambda v: int(v * 0.85)))
    body = rgb.convert("RGBA")
    body.putalpha(a)
    out.alpha_composite(body)
    return out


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
        atlas.paste(_punch(Image.open(p).convert("RGBA")), ((i % COLS) * CELL, (i // COLS) * CELL))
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
