"""창 틀 조각 굽기(12-23, 성훈 님 「테 두른 게임 창」 결정 뒤 — 「CSS 선이 아니라 두께와 재질이 있는 그림」).
모양 = 「주워 든 고대 룬 기구」: 검은 돌빛 합금 판 + 흰빛 합금 테(두께 있음) + 45° 깎은 모서리 + 모서리 룬 마디에서 뻗는 짧은 잿불 홈.
쇠·리벳·가죽·금테 번개무늬(중세) 금지.

  /tmp/bpyenv/bin/python -I game/tools/ui/bake_frame_kit.py OUT_DIR [panel:W:H:title ...] [button:W:H] [slot:S] [tab:W:H] [close:S] [rule:W]
크기는 화면 픽셀. 2배로 구워 줄여서 쓴다(가장자리 계단 없앰). 100px = 블렌더 1.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402
import bake_ui_renders as R  # noqa: E402

K = 2  # 굽는 배율
U = 100.0  # px per unit


def chamfer(w, h, c):
    """가운데 원점, 너비 w 높이 h, 모서리 c만큼 45° 깎은 윤곽(반시계)."""
    x, y = w / 2, h / 2
    return [(-x + c, -y), (x - c, -y), (x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c)]


def ring(outer, inner, z0, z1, mat, name="ring", bevel=0.012):
    """두 윤곽 사이 띠(테)."""
    bm = bmesh.new()
    n = len(outer)
    ob = [bm.verts.new((px, py, z0)) for px, py in outer]
    ot = [bm.verts.new((px, py, z1)) for px, py in outer]
    ib = [bm.verts.new((px, py, z0)) for px, py in inner]
    it = [bm.verts.new((px, py, z1)) for px, py in inner]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([ot[i], ot[j], it[j], it[i]])
        bm.faces.new([ob[j], ob[i], ib[i], ib[j]])
        bm.faces.new([ob[i], ob[j], ot[j], ot[i]])
        bm.faces.new([ib[j], ib[i], it[i], it[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return R.mesh_obj(name, bm, mat, False, bevel)


def inset(pts, d):
    """윤곽을 안쪽으로 d만큼(깎은 모서리 유지 — 8각 윤곽용 근사)."""
    out = []
    n = len(pts)
    for i in range(n):
        p0, p1, p2 = Vector(pts[i - 1] + (0,)), Vector(pts[i] + (0,)), Vector(pts[(i + 1) % n] + (0,))
        e1 = (p1 - p0).normalized()
        e2 = (p2 - p1).normalized()
        n1 = Vector((-e1.y, e1.x, 0))
        n2 = Vector((-e2.y, e2.x, 0))
        bis = (n1 + n2).normalized()
        k = d / max(0.2, bis.dot(n1))
        q = p1 + bis * k
        out.append((q.x, q.y))
    return out


def _mottle(m, scale):
    """돌 얼룩: 큰 결로 바탕 색을 조금씩 밝고 어둡게(평평한 플라스틱처럼 안 보이게)."""
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    src = p.inputs["Base Color"].links[0].from_socket if p.inputs["Base Color"].is_linked else None
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    if src is not None:
        nt.links.new(src, mul.inputs[6])
    else:
        mul.inputs[6].default_value = p.inputs["Base Color"].default_value
    r = nt.nodes.new("ShaderNodeMapRange")
    r.inputs["To Min"].default_value = 0.7
    r.inputs["To Max"].default_value = 1.3
    nt.links.new(n.outputs["Fac"], r.inputs["Value"])
    nt.links.new(r.outputs["Result"], mul.inputs[7])
    nt.links.new(mul.outputs[2], p.inputs["Base Color"])


def mats():
    M = R.mats()
    # 판 돌: 아주 어두운 돌빛 합금, 고운 결 + 얼룩
    M["slab"] = R.mat_principled("slab", (0.012, 0.012, 0.013), 0.15, 0.72, bump=0.35, scale=4)
    _mottle(M["slab"], 0.8)
    M["slab2"] = R.mat_principled("slab2", (0.03, 0.029, 0.028), 0.25, 0.62, bump=0.25, scale=7)
    M["alloy"] = R.mat_principled("alloy", (0.86, 0.83, 0.77), 1.0, 0.38, bump=0.06, scale=30)
    M["alloy_dk"] = R.mat_principled("alloy_dk", (0.32, 0.3, 0.28), 1.0, 0.36, bump=0.05, scale=30)
    M["groove"] = R.mat_principled("groove", (0.008, 0.008, 0.009), 0.0, 0.9)
    M["ember"] = R.mat_principled("ember", (0.4, 0.18, 0.05), 0.0, 0.35, (1.0, 0.5, 0.16), 10.0)
    M["ember_core"] = R.mat_principled("ember_core", (0.4, 0.18, 0.05), 0.0, 0.35, (1.0, 0.5, 0.16), 7.0)
    M["ember_lo"] = R.mat_principled("ember_lo", (0.3, 0.14, 0.04), 0.0, 0.4, (1.0, 0.36, 0.08), 2.5)
    return M


def scene(w_px, h_px, samples=40, sun_k=1.0):
    sc = R.reset((int(w_px * K), int(h_px * K)), samples)
    sc.render.film_transparent = True
    R.camera((0, 0, 20), (0, 0, 0), ortho=max(w_px, h_px) / U)
    # 왼쪽 위에서 낮게 드는 등불 빛(두께가 보이게) + 오른쪽 아래 차가운 테두리 빛 + 위에서 약한 채움
    R.light("SUN", (0, 0, 5), (58, 0, -135), 3.2 * sun_k, (1.0, 0.84, 0.66))
    R.light("SUN", (0, 0, 5), (66, 0, 45), 1.4 * sun_k, (0.66, 0.78, 1.0))
    R.light("SUN", (0, 0, 5), (0, 0, 0), 0.25, (1, 1, 1))
    return sc


def node(M, x, y, r=0.07, z=0.2):
    """룬 마디: 흰빛 합금 마름모 받침 + 잿불 심."""
    d = R.prim("cube", M["alloy"], loc=(x, y, z), rot=(0, 0, 45), scale=(r * 2.1, r * 2.1, 0.06), bevel=0.012)
    c = R.prim("cyl", M["ember_core"], loc=(x, y, z + 0.035), scale=(r * 0.9, r * 0.9, 0.03), seg=24)
    return d, c


def conduit(M, a, b, z, w=0.018):
    """짧은 잿불 홈 — 검은 홈 + 그 안의 빛줄."""
    R.groove_line((a[0], a[1], z), (b[0], b[1], z), M["groove"], w * 2.2, 0)
    R.groove_line((a[0], a[1], z + w * 0.9), (b[0], b[1], z + w * 0.9), M["ember_lo"], w * 0.75, 0)


def panel(M, w_px, h_px, title_h_px=48):
    w, h = w_px / U, h_px / U
    c = 0.36
    base = R.extrude_outline(chamfer(w, h, c), 0.16, M["slab"], 0.02, "slab")
    o_out = chamfer(w, h, c)
    o_in = inset(o_out, 0.09)
    ring(o_out, o_in, 0.16, 0.24, M["alloy"], "rim", 0.02)
    # 테 안쪽 검은 홈 띠 + 가는 두 번째 합금 선
    i2 = inset(o_out, 0.15)
    i3 = inset(o_out, 0.165)
    ring(i2, i3, 0.15, 0.185, M["alloy_dk"], "rim2", 0.004)
    # 제목띠: 판 위로 솟은 돌 띠, 아래쪽에 흰빛 합금 턱
    th = title_h_px / U
    ty = h / 2 - 0.13 - th / 2
    bar = R.extrude_outline(chamfer(w - 0.3, th, 0.1), 0.06, M["slab2"], 0.012, "bar")
    bar.location = (0, ty, 0.16)
    lip = R.prim("cube", M["alloy"], loc=(0, ty - th / 2 - 0.01, 0.2), scale=(w - 0.5, 0.022, 0.03), bevel=0.006)
    # 제목띠 가운데 아래 룬 마디 + 양옆으로 짧게 뻗는 빛 홈
    node(M, 0, ty - th / 2 - 0.01, 0.055, 0.215)
    conduit(M, (-0.12, ty - th / 2 - 0.01), (-1.1, ty - th / 2 - 0.01), 0.222, 0.012)
    conduit(M, (0.12, ty - th / 2 - 0.01), (1.1, ty - th / 2 - 0.01), 0.222, 0.012)
    # 네 모서리: 깎은 면을 덮는 두꺼운 흰빛 합금 쐐기 + 룬 마디 + 두 갈래 빛 홈
    for sx in (-1, 1):
        for sy in (-1, 1):
            p1 = (sx * (w / 2 - c - 0.18), sy * h / 2)
            p2 = (sx * w / 2, sy * (h / 2 - c - 0.18))
            q2 = (sx * (w / 2 - 0.2), sy * (h / 2 - c - 0.18))
            q1 = (sx * (w / 2 - c - 0.18), sy * (h / 2 - 0.2))
            pts = [p1, (sx * (w / 2 - c), sy * h / 2), (sx * w / 2, sy * (h / 2 - c)), p2, q2, (sx * (w / 2 - 0.2), sy * (h / 2 - 0.2 - c * 0.42)), (sx * (w / 2 - 0.2 - c * 0.42), sy * (h / 2 - 0.2)), q1]
            if sx * sy < 0:
                pts = list(reversed(pts))
            wedge = R.extrude_outline(pts, 0.1, M["alloy"], 0.018, "wedge")
            wedge.location.z = 0.16
            cx, cy = sx * (w / 2 - 0.2 - c * 0.12), sy * (h / 2 - 0.2 - c * 0.12)
            node(M, cx, cy, 0.06, 0.27)
            conduit(M, (cx, cy - sy * 0.3), (cx, cy - sy * 1.1), 0.19)
            conduit(M, (cx - sx * 0.3, cy), (cx - sx * 1.1, cy), 0.19)
    return base


def button(M, w_px, h_px, lit=True):
    w, h = w_px / U, h_px / U
    o = chamfer(w, h, 0.12)
    R.extrude_outline(o, 0.12, M["slab2"], 0.015)
    ring(o, inset(o, 0.04), 0.12, 0.17, M["alloy"], "brim", 0.008)
    # 안쪽 잿불 띠(켜진 단추) — 아래 가장자리에서 올라오는 빛
    if lit:
        R.prim("cube", M["ember_lo"], loc=(0, -h / 2 + 0.075, 0.125), scale=(w - 0.4, 0.012, 0.01))
        node(M, -w / 2 + 0.16, 0, 0.05, 0.16)
        node(M, w / 2 - 0.16, 0, 0.05, 0.16)


def slot(M, s_px):
    s = s_px / U
    o = chamfer(s, s, 0.06)
    R.extrude_outline(o, 0.05, M["groove"], 0.006)
    M["slot_lip"] = R.mat_principled("slot_lip", (0.13, 0.125, 0.12), 1.0, 0.45, bump=0.05, scale=30)
    ring(o, inset(o, 0.03), 0.05, 0.09, M["slot_lip"], "slip", 0.006)
    R.prim("cube", M["slab"], loc=(0, 0, 0.02), scale=(s - 0.1, s - 0.1, 0.02))


def tab(M, w_px, h_px, on):
    w, h = w_px / U, h_px / U
    pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2 - 0.08), (w / 2 - 0.08, h / 2), (-w / 2 + 0.08, h / 2), (-w / 2, h / 2 - 0.08)]
    R.extrude_outline(pts, 0.08 if on else 0.05, M["slab2"] if on else M["slab"], 0.01)
    top = R.prim("cube", M["alloy"] if on else M["alloy_dk"], loc=(0, h / 2 - 0.015, 0.09 if on else 0.06), scale=(w - 0.18, 0.02, 0.02))
    if on:
        R.prim("cube", M["ember"], loc=(0, h / 2 - 0.04, 0.095), scale=(w * 0.5, 0.008, 0.008))


def close(M, s_px):
    s = s_px / U
    R.prim("cyl", M["slab2"], loc=(0, 0, 0.04), scale=(s * 0.92, s * 0.92, 0.08), seg=40, bevel=0.01)
    R.prim("torus", M["alloy"], loc=(0, 0, 0.085), R=s * 0.43, r=0.022, seg=48)
    for a in (45, -45):
        R.prim("cube", M["alloy"], loc=(0, 0, 0.1), rot=(0, 0, a), scale=(s * 0.46, 0.035, 0.025), bevel=0.006)


def rule(M, w_px):
    w = w_px / U
    R.groove_line((-w / 2 + 0.05, 0, 0.02), (w / 2 - 0.05, 0, 0.02), M["groove"], 0.03, 0)
    R.groove_line((-w / 2 + 0.05, -0.02, 0.03), (w / 2 - 0.05, -0.02, 0.03), M["alloy_dk"], 0.008, 0)
    node(M, -w / 2 + 0.05, 0, 0.035, 0.04)


TEX = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "textures"))


def mat_tex(name, stem, tint=(1, 1, 1), scale=0.5, metal=0.0, rough=0.8, nor_k=1.0, emit=None):
    """스캔 질감(assets/textures/<stem>_diff/_nor) 재질 — 물체 좌표로 깔고 tint를 곱한다."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale, scale)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    di = nt.nodes.new("ShaderNodeTexImage")
    di.image = bpy.data.images.load(os.path.join(TEX, stem + "_diff.jpg"))
    nt.links.new(mp.outputs["Vector"], di.inputs["Vector"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(di.outputs["Color"], mul.inputs[6])
    mul.inputs[7].default_value = (*tint, 1)
    nt.links.new(mul.outputs[2], p.inputs["Base Color"])
    npath = os.path.join(TEX, stem + "_nor.jpg")
    if os.path.exists(npath):
        ni = nt.nodes.new("ShaderNodeTexImage")
        ni.image = bpy.data.images.load(npath)
        ni.image.colorspace_settings.name = "Non-Color"
        nt.links.new(mp.outputs["Vector"], ni.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nor_k
        nt.links.new(ni.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    if emit is not None:
        p.inputs["Emission Color"].default_value = (*emit[0], 1)
        p.inputs["Emission Strength"].default_value = emit[1]
    return m


def mat_scorched(name, scale=2.2):
    """그을린 돌: 보로노이 금(갈라진 판) + 얼룩 + 금 안쪽은 더 검게."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Metallic"].default_value = 0.0
    p.inputs["Roughness"].default_value = 0.82
    tc = nt.nodes.new("ShaderNodeTexCoord")
    v = nt.nodes.new("ShaderNodeTexVoronoi")
    v.feature = "DISTANCE_TO_EDGE"
    v.inputs["Scale"].default_value = scale
    v.inputs["Randomness"].default_value = 0.9
    nt.links.new(tc.outputs["Object"], v.inputs["Vector"])
    crack = nt.nodes.new("ShaderNodeMapRange")
    crack.inputs["From Min"].default_value = 0.0
    crack.inputs["From Max"].default_value = 0.035
    nt.links.new(v.outputs["Distance"], crack.inputs["Value"])
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 1.4
    n.inputs["Detail"].default_value = 9.0
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.012, 0.011, 0.011, 1)
    ramp.color_ramp.elements[1].color = (0.075, 0.066, 0.058, 1)
    nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], mul.inputs[6])
    nt.links.new(crack.outputs["Result"], mul.inputs[7])
    nt.links.new(mul.outputs[2], p.inputs["Base Color"])
    b = nt.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = 0.6
    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.inputs["Scale"].default_value = 14.0
    n2.inputs["Detail"].default_value = 10.0
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])
    add = nt.nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    nt.links.new(crack.outputs["Result"], add.inputs[0])
    sc = nt.nodes.new("ShaderNodeMath")
    sc.operation = "MULTIPLY"
    sc.inputs[1].default_value = 0.25
    nt.links.new(n2.outputs["Fac"], sc.inputs[0])
    nt.links.new(sc.outputs[0], add.inputs[1])
    nt.links.new(add.outputs[0], b.inputs["Height"])
    nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
    return m


def forge_panel(w_px, h_px, ring_c=(320, 300), ring_r=150, steps=15):
    """대장간 창 판: 어둡고 낡은 테 + 그을린 돌 바닥 + 아래에서 비치는 화로 빛 + 가운데 룬 고리(강화 칸 열다섯 홈)."""
    M = mats()
    M["alloy"] = mat_tex("old_alloy", "ancient_stone", (0.75, 0.68, 0.6), 0.9, 0.85, 0.5, 1.2)
    M["alloy_dk"] = mat_tex("old_alloy_dk", "ancient_stone", (0.3, 0.27, 0.24), 0.9, 0.8, 0.55, 1.0)
    M["slab"] = mat_tex("scorch", "cliff_rock", (0.055, 0.055, 0.06), 0.5, 0.0, 0.85, 1.6)
    M["slab2"] = mat_tex("bar", "ancient_stone", (0.12, 0.11, 0.1), 0.7, 0.3, 0.7, 1.0)
    panel(M, w_px, h_px)
    w, h = w_px / U, h_px / U
    cx, cy = ring_c[0] / U - w / 2, h / 2 - ring_c[1] / U
    r = ring_r / U
    if ring_r <= 0:
        # 고리 없는 판(소지품 창 등): 화로 빛은 아래 한쪽에서 약하게만
        R.light("POINT", (-w / 2 + 0.4, -h / 2 + 0.4, 1.2), (0, 0, 0), 20, (1.0, 0.45, 0.16), 1.0)
        return
    # 룬 고리: 바닥에 판 홈 + 흰빛 합금 얇은 테 두 줄
    R.prim("torus", M["groove"], loc=(cx, cy, 0.17), R=r, r=0.05, seg=96)
    R.prim("torus", M["alloy"], loc=(cx, cy, 0.185), R=r + 0.075, r=0.012, seg=96)
    R.prim("torus", M["alloy"], loc=(cx, cy, 0.185), R=r - 0.075, r=0.01, seg=96)
    # 열다섯 홈(위에서 시계 방향) — 켜짐은 게임이 덮어 그림
    for i in range(steps):
        a = math.pi / 2 - 2 * math.pi * i / steps
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        big = (i + 1) % 5 == 0
        R.prim("cyl", M["alloy"], loc=(x, y, 0.19), scale=(0.24 if big else 0.18,) * 2 + (0.04,), seg=24, bevel=0.006)
        R.prim("cyl", M["groove"], loc=(x, y, 0.212), scale=(0.15 if big else 0.1,) * 2 + (0.01,), seg=24)
    # 가운데 받침 원(무기가 서는 자리) — 살짝 솟은 판
    R.prim("cyl", M["slab2"], loc=(cx, cy, 0.165), scale=(r * 1.55, r * 1.55, 0.012), seg=96, bevel=0.006)
    # 화로 빛: 아래쪽 가운데에서 위로 번지는 따뜻한 빛 + 고리 안 약한 빛
    R.light("POINT", (cx, -h / 2 + 0.6, 1.0), (0, 0, 0), 45, (1.0, 0.45, 0.16), 1.0)
    R.light("POINT", (cx, cy, 1.4), (0, 0, 0), 22, (1.0, 0.55, 0.22), 1.0)


def machine_panel(w_px, h_px):
    """룬 기구 강화 판(4차 뒤): 위 장비 카드 받침 → 가운데 도관 → 룬 마디 셋 → 아래 도가니와 강화 단계 열다섯 홈."""
    forge_panel(w_px, h_px, (0, 0), 0)
    M = mats()
    M["alloy"] = mat_tex("m_alloy", "ancient_stone", (0.7, 0.66, 0.6), 0.9, 0.85, 0.45, 1.2)
    M["alloy_dk"] = mat_tex("m_alloy_dk", "ancient_stone", (0.16, 0.15, 0.14), 0.9, 0.7, 0.55, 1.0)
    w, h = w_px / U, h_px / U

    def P(x, y):
        return x / U - w / 2, h / 2 - y / U

    # 뒤에 새긴 큰 원 두 줄(디아식 문장 원판 자리)
    cx, cy = P(320, 400)
    R.prim("torus", M["groove"], loc=(cx, cy, 0.16), R=2.35, r=0.03, seg=128)
    R.prim("torus", M["alloy"], loc=(cx, cy, 0.165), R=2.22, r=0.008, seg=128)
    R.prim("torus", M["alloy"], loc=(cx, cy, 0.165), R=2.48, r=0.008, seg=128)
    # 큰 원 띠 안에 새긴 룬 글자(각진 획 두셋) — 위 카드 자리는 비움
    import random
    rnd = random.Random(7)
    for k in range(28):
        an = math.pi / 2 + 2 * math.pi * (k + 0.5) / 28
        if abs(math.cos(an)) < 0.28 and math.sin(an) > 0:
            continue
        rx, ry = cx + math.cos(an) * 2.35, cy + math.sin(an) * 2.35
        tx, ty = -math.sin(an), math.cos(an)
        nx_, ny_ = math.cos(an), math.sin(an)
        R.prim("cube", M["alloy"], loc=(rx, ry, 0.168), rot=(0, 0, math.degrees(an)), scale=(0.1, 0.012, 0.01))
        for _ in range(2):
            a0 = rnd.uniform(-0.06, 0.06)
            a1 = rnd.choice((-0.07, 0.07))
            p0 = (rx + tx * a0 - nx_ * 0.045, ry + ty * a0 - ny_ * 0.045, 0.168)
            p1 = (rx + tx * (a0 + a1) + nx_ * 0.045, ry + ty * (a0 + a1) + ny_ * 0.045, 0.168)
            R.groove_line(p0, p1, M["alloy"], 0.01, 0)
    # 안쪽 네 귀퉁이 꺾쇠 무늬
    for sx_, sy_ in ((-1, 1), (1, 1), (-1, -1), (1, -1)):
        x0, y0 = sx_ * (w / 2 - 0.55), sy_ * (h / 2 - 0.95)
        R.groove_line((x0, y0, 0.165), (x0 - sx_ * 0.9, y0, 0.165), M["alloy"], 0.012, 0)
        R.groove_line((x0, y0, 0.165), (x0, y0 - sy_ * 0.9, 0.165), M["alloy"], 0.012, 0)
        R.groove_line((x0 - sx_ * 0.18, y0 - sy_ * 0.18, 0.165), (x0 - sx_ * 0.6, y0 - sy_ * 0.6, 0.165), M["groove"], 0.03, 0)
    # 장비 카드 받침: 바깥 판 + 안 홈 + 양 날개
    kx, ky = P(320, 190)
    o = [(kx + x, ky + y) for x, y in chamfer(1.5, 1.9, 0.18)]
    R.extrude_outline(o, 0.2, M["alloy_dk"], 0.012)
    ring(o, inset(o, 0.06), 0.2, 0.24, M["alloy"], "card_rim", 0.008)
    i2 = [(kx + x, ky + y) for x, y in chamfer(1.12, 1.52, 0.1)]
    ring(inset(i2, -0.04), i2, 0.2, 0.215, M["groove"], "card_in", 0.0)
    for sgn in (-1, 1):
        wing = [(kx + sgn * 0.75, ky + 0.55), (kx + sgn * 1.35, ky + 0.2), (kx + sgn * 1.35, ky - 0.3), (kx + sgn * 0.75, ky - 0.75)]
        if sgn < 0:
            wing = wing[::-1]
        R.extrude_outline(wing, 0.17, M["alloy_dk"], 0.01)
        R.groove_line((kx + sgn * 0.85, ky - 0.1, 0.175), (kx + sgn * 1.28, ky - 0.1, 0.175), M["alloy"], 0.025, 0)
    # 가운데 도관(카드 → 도가니): 넓은 검은 홈 + 양쪽 흰빛 합금 얇은 테
    a, b = P(320, 290), P(320, 530)
    R.groove_line((a[0], a[1], 0.17), (b[0], b[1], 0.17), M["groove"], 0.13, 0)
    for dx in (-0.085, 0.085):
        R.groove_line((a[0] + dx, a[1], 0.175), (b[0] + dx, b[1], 0.175), M["alloy"], 0.018, 0)
    # 룬 마디 셋: 곁가지 도관 + 둥근 받침
    for sx, sy in ((150, 335), (490, 410), (150, 485)):
        jx, jy = P(320, sy)
        R.prim("cube", M["alloy"], loc=(jx, jy, 0.18), rot=(0, 0, 45), scale=(0.2, 0.2, 0.03), bevel=0.006)
        nx, ny = P(sx, sy)
        bend = (nx + (0.36 if sx < 320 else -0.36), ny)
        R.groove_line((jx, jy, 0.17), (bend[0], bend[1], 0.17), M["groove"], 0.09, 0)
        R.groove_line((jx, jy + 0.06, 0.175), (bend[0], bend[1] + 0.06, 0.175), M["alloy"], 0.012, 0)
        R.groove_line((jx, jy - 0.06, 0.175), (bend[0], bend[1] - 0.06, 0.175), M["alloy"], 0.012, 0)
        R.prim("cyl", M["alloy"], loc=(nx, ny, 0.19), scale=(0.8, 0.8, 0.05), seg=48, bevel=0.01)
        R.prim("cyl", M["alloy_dk"], loc=(nx, ny, 0.215), scale=(0.62, 0.62, 0.04), seg=48, bevel=0.006)
        R.prim("cube", M["groove"], loc=(nx, ny, 0.25), rot=(0, 0, 45), scale=(0.34, 0.34, 0.01))
    # 도가니(빛 조각을 붓는 곳) + 강화 단계 열다섯 홈
    gx, gy = P(320, 595)
    R.prim("cyl", M["alloy"], loc=(gx, gy, 0.19), scale=(1.56, 1.56, 0.05), seg=96, bevel=0.012)
    R.prim("cyl", M["alloy_dk"], loc=(gx, gy, 0.215), scale=(1.32, 1.32, 0.04), seg=96, bevel=0.008)
    R.prim("cyl", M["groove"], loc=(gx, gy, 0.24), scale=(1, 1, 0.01), seg=96)
    R.prim("torus", M["groove"], loc=(gx, gy, 0.17), R=0.88, r=0.06, seg=96)
    for i in range(15):
        a = math.pi / 2 - 2 * math.pi * i / 15
        x, y = gx + math.cos(a) * 0.88, gy + math.sin(a) * 0.88
        big = (i + 1) % 5 == 0
        R.prim("cyl", M["alloy"], loc=(x, y, 0.19), scale=(0.22 if big else 0.17,) * 2 + (0.03,), seg=24, bevel=0.005)
        R.prim("cyl", M["groove"], loc=(x, y, 0.205), scale=(0.14 if big else 0.1,) * 2 + (0.01,), seg=24)
    # 도가니 속 낮은 잿불
    R.light("POINT", (gx, gy, 0.6), (0, 0, 0), 4, (1.0, 0.5, 0.18), 0.3)


def heated_button(w_px, h_px):
    """달군 쇠 단추: 검붉은 낡은 금속 판 + 가운데가 달아오른 빛 + 안쪽 잿불 테 + 낡은 테."""
    M = mats()
    w, h = w_px / U, h_px / U
    o = chamfer(w, h, 0.08)
    hot = mat_tex("hot", "ancient_stone", (0.1, 0.09, 0.085), 0.9, 0.3, 0.6, 1.0)
    nt = hot.node_tree
    p = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    g = nt.nodes.new("ShaderNodeTexGradient")
    g.gradient_type = "SPHERICAL"
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0 / (w * 0.5), 1.0 / (h * 0.9), 1)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], g.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    ramp.color_ramp.elements[1].position = 0.9
    ramp.color_ramp.elements[1].color = (1.0, 0.36, 0.08, 1)
    nt.links.new(g.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Emission Color"])
    p.inputs["Emission Strength"].default_value = 0.12
    R.extrude_outline(o, 0.12, hot, 0.015)
    oldm = mat_tex("old_alloy", "ancient_stone", (0.75, 0.68, 0.6), 0.9, 0.85, 0.5, 1.2)
    ring(o, inset(o, 0.05), 0.12, 0.18, oldm, "brim", 0.01)
    i1, i2 = inset(o, 0.085), inset(o, 0.1)
    ring(i1, i2, 0.12, 0.13, M["groove"], "hotline", 0.0)


def bake(out, spec):
    kind, *a = spec.split(":")
    from PIL import Image
    if kind == "panel":
        W, H = int(a[0]), int(a[1])
        scene(W, H)
        M = mats()
        panel(M, W, H)
        name = "panel_%dx%d" % (W, H)
    elif kind == "stone":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 32, 0.45)
        forge_panel(W, H, (0, 0), 0)
        name = "stone_%dx%d" % (W, H)
    elif kind == "machine":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 32, 1.0)
        machine_panel(W, H)
        name = "machine_%dx%d" % (W, H)
    elif kind == "forge":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 32, 0.45)
        forge_panel(W, H, (int(a[2]), int(a[3])), int(a[4]))
        name = "forge_%dx%d" % (W, H)
    elif kind == "hot":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 48, 0.5)
        heated_button(W, H)
        name = "hot_%dx%d" % (W, H)
    elif kind == "button":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 48)
        M = mats()
        button(M, W, H, True)
        name = "button_%dx%d" % (W, H)
    elif kind == "slot":
        W = H = int(a[0])
        scene(W, H, 32)
        M = mats()
        slot(M, W)
        name = "slot_%d" % W
    elif kind == "tab":
        W, H = int(a[0]), int(a[1])
        for on in (True, False):
            scene(W, H, 32)
            M = mats()
            tab(M, W, H, on)
            p = os.path.join(out, "tab_%s_%dx%d.png" % ("on" if on else "off", W, H))
            R.render(p)
            Image.open(p).resize((W, H), Image.LANCZOS).save(p)
        return
    elif kind == "close":
        W = H = int(a[0])
        scene(W, H, 32)
        M = mats()
        close(M, W)
        name = "close_%d" % W
    elif kind == "rule":
        W, H = int(a[0]), 12
        scene(W, H, 24)
        M = mats()
        rule(M, W)
        name = "rule_%d" % W
    else:
        raise SystemExit("모르는 조각 " + kind)
    p = os.path.join(out, name + ".png")
    R.render(p)
    Image.open(p).resize((W, H), Image.LANCZOS).save(p)
    print("굽기", p)


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for s in sys.argv[2:]:
        bake(out, s)
