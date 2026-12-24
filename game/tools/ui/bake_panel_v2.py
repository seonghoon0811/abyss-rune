"""창 판 2판 굽기(12-23 밤, 성훈 님 「모바일 UI 같다」「색상·디자인 제대로」 뒤).
참고작(라스트 에포크·POE·로아)의 PC 창처럼 두께 있는 테 + 새긴 띠 + 모서리 받침 + 머리 띠를 재질로 굽는다.
우리 것: 고대 룬 공학 — 따뜻한 잿빛 돌 판(검정 아님) + 흰빛 합금 테 + 테 안쪽에 새긴 룬 홈 띠(홈 바닥만 잿불) + 모서리 받침의 결정.
쇠·청동·리벳·가죽 금지. 얇은 빛 선만 두르지 않는다(12-23 「검은 돌 판 + 가는 주황 선」 지적).

  /tmp/bpyenv/bin/python -I game/tools/ui/bake_panel_v2.py OUT  panel:W:H[:HEAD]  slot:S  slotw:W:H  bar:W
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import bmesh  # noqa: E402
import bake_ui_renders as R  # noqa: E402
import bake_frame_kit as FK  # noqa: E402

K = 2
U = 100.0


def mats():
    M = {}
    M["stone"] = FK.mat_tex("stone", "stone_block", tint=(0.06, 0.059, 0.058), scale=0.35, rough=0.92, nor_k=0.45)
    M["stone_dk"] = FK.mat_tex("stone_dk", "stone_block", tint=(0.1, 0.095, 0.09), scale=0.5, rough=0.92, nor_k=0.7)
    M["alloy"] = FK.mat_tex("alloy", "alloy_plate", tint=(0.6, 0.52, 0.41), scale=0.9, metal=1.0, rough=0.36, nor_k=0.4)
    M["alloy_dk"] = FK.mat_tex("alloy_dk", "alloy_plate", tint=(0.34, 0.3, 0.25), scale=0.9, metal=1.0, rough=0.45, nor_k=0.5)
    M["groove"] = R.mat_principled("groove", (0.03, 0.028, 0.026), 0.0, 0.9)
    M["ember"] = R.mat_principled("ember", (1.0, 0.5, 0.15), 0.0, 0.6, emit=(1.0, 0.45, 0.12), emit_k=2.5)
    M["crystal"] = R.mat_principled("crystal", (0.25, 0.08, 0.02), 0.0, 0.25, emit=(1.0, 0.42, 0.1), emit_k=3.0)
    return M


def scene(w_px, h_px, samples=48):
    sc = R.reset((int(w_px * K), int(h_px * K)), samples)
    sc.render.film_transparent = True
    sc.view_settings.look = "AgX - Base Contrast"
    R.camera((0, 0, 20), (0, 0, 0), ortho=max(w_px, h_px) / U)
    R.light("SUN", (0, 0, 5), (50, 0, -135), 3.6, (1.0, 0.88, 0.72))
    R.light("SUN", (0, 0, 5), (62, 0, 45), 1.2, (0.72, 0.8, 1.0))
    R.light("SUN", (0, 0, 5), (0, 0, 0), 0.6, (1, 1, 1))
    return sc


def box(M, mat, x, y, w, h, z0, z1, bevel=0.01, rot=0.0):
    o = R.prim("cube", M[mat], loc=(x, y, (z0 + z1) / 2), rot=(0, 0, rot), scale=(w, h, z1 - z0), bevel=bevel)
    return o


def band_motif(M, a, b, z, step):
    """두 점 사이에 새긴 룬 띠: 가는 홈 줄 + step마다 작은 합금 마름모 + 사이 짧은 엇갈린 홈(룬 글자 조각)."""
    ax, ay = a
    bx, by = b
    L = math.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / L, (by - ay) / L
    nx, ny = -uy, ux
    FK.conduit(M | {"ember_lo": M["ember"]}, a, b, z, 0.012)
    n = max(1, int(L / step))
    for i in range(n + 1):
        t = i / n
        px, py = ax + (bx - ax) * t, ay + (by - ay) * t
        R.prim("cube", M["alloy"], loc=(px, py, z + 0.02), rot=(0, 0, 45 + math.degrees(math.atan2(uy, ux))), scale=(0.07, 0.07, 0.04), bevel=0.01)
        if i < n:   # 사이 룬 조각: 짧은 홈 두 개가 엇갈림
            mx, my = px + ux * step * 0.5, py + uy * step * 0.5
            for s in (-1, 1):
                c0 = (mx - ux * 0.06 + nx * 0.035 * s, my - uy * 0.06 + ny * 0.035 * s)
                c1 = (mx + ux * 0.06 - nx * 0.035 * s, my + uy * 0.06 - ny * 0.035 * s)
                R.groove_line((c0[0], c0[1], z + 0.004), (c1[0], c1[1], z + 0.004), M["groove"], 0.016, 0)


def corner(M, x, y, sx, sy, z):
    """모서리 받침: 계단진 합금 판 둘 + 가운데 결정."""
    box(M, "alloy_dk", x, y, 0.36, 0.36, z, z + 0.05, 0.012, 45)
    box(M, "alloy", x, y, 0.25, 0.25, z + 0.05, z + 0.1, 0.012, 45)
    box(M, "stone_dk", x, y, 0.14, 0.14, z + 0.1, z + 0.12, 0.006, 45)
    R.prim("cube", M["crystal"], loc=(x, y, z + 0.125), rot=(0, 0, 45), scale=(0.07, 0.07, 0.02))
    for k in (-1, 1):
        R.groove_line((x - 0.18, y + k * 0.0, z + 0.1), (x + 0.18, y, z + 0.1), M["groove"], 0.0, 0) if False else None


def panel(M, w_px, h_px, head_px=0):
    w, h = w_px / U, h_px / U
    hw, hh = w / 2, h / 2
    c = 0.22
    # 바탕 판(돌) — 깎은 모서리
    R.extrude_outline(FK.chamfer(w, h, c), 0.06, M["stone"], 0.0, "back")
    # 바깥 합금 테(두께) + 그 안 낮은 돌 턱(새긴 띠 자리)
    o0 = FK.chamfer(w, h, c)
    o1 = FK.inset(o0, 0.1)
    o2 = FK.inset(o1, 0.17)
    FK.ring(o0, FK.inset(o0, 0.035), 0.06, 0.16, M["alloy_dk"], "rim_out", 0.015)
    FK.ring(FK.inset(o0, 0.035), FK.inset(o0, 0.075), 0.06, 0.21, M["alloy"], "rim", 0.02)
    FK.ring(FK.inset(o0, 0.075), o1, 0.06, 0.15, M["alloy_dk"], "rim_in", 0.01)
    FK.ring(o1, o2, 0.06, 0.12, M["stone_dk"], "step", 0.01)
    FK.ring(o2, FK.inset(o2, 0.035), 0.06, 0.15, M["alloy_dk"], "lip", 0.006)
    # 새긴 룬 띠(네 변, 모서리 받침 사이)
    m = 0.1 + 0.085
    z = 0.125
    band_motif(M, (-hw + m, -hh + m + 0.4), (-hw + m, hh - m - 0.4), z, 0.9)
    band_motif(M, (hw - m, -hh + m + 0.4), (hw - m, hh - m - 0.4), z, 0.9)
    band_motif(M, (-hw + m + 0.4, -hh + m), (hw - m - 0.4, -hh + m), z, 0.9)
    if head_px <= 0:
        band_motif(M, (-hw + m + 0.4, hh - m), (hw - m - 0.4, hh - m), z, 0.9)
    for sx in (-1, 1):
        for sy in (-1, 1):
            corner(M, sx * (hw - m), sy * (hh - m), sx, sy, 0.1)
    if head_px > 0:
        hy = hh - head_px / U
        # 머리 띠: 어두운 돌 + 아래 합금 막대 + 가운데 문장(육각 받침 + 결정)
        box(M, "stone_dk", 0, (hh - 0.27 + hy) / 2, w - 0.54, hh - 0.27 - hy, 0.06, 0.09, 0.004)
        box(M, "alloy", 0, hy, w - 0.36, 0.06, 0.06, 0.17, 0.012)
        box(M, "alloy_dk", 0, hy - 0.05, w - 0.54, 0.025, 0.06, 0.12, 0.006)
        h6 = R.prim("cyl", M["alloy"], loc=(0, hy, 0.18), scale=(0.34, 0.34, 0.07), seg=6)
        h6.rotation_euler[2] = math.radians(30)
        R.prim("cyl", M["stone_dk"], loc=(0, hy, 0.23), scale=(0.24, 0.24, 0.03), seg=6).rotation_euler[2] = math.radians(30)
        R.prim("cube", M["crystal"], loc=(0, hy, 0.25), rot=(0, 0, 45), scale=(0.1, 0.1, 0.02))
        for s in (-1, 1):
            FK.conduit(M | {"ember_lo": M["ember"]}, (s * 0.4, hy + 0.0), (s * (hw - 0.6), hy), 0.18, 0.012)


def tip(M, w_px, h_px):
    """풍선(설명 카드) 판: 돌 + 얇은 합금 테 두 겹 + 모서리 작은 마름모. 9칸 늘림용(가장자리 14px)."""
    w, h = w_px / U, h_px / U
    o0 = FK.chamfer(w, h, 0.08)
    R.extrude_outline(o0, 0.05, M["stone"], 0.0, "back")
    FK.ring(o0, FK.inset(o0, 0.025), 0.05, 0.12, M["alloy_dk"], "r0", 0.008)
    FK.ring(FK.inset(o0, 0.025), FK.inset(o0, 0.05), 0.05, 0.15, M["alloy"], "r1", 0.01)
    FK.ring(FK.inset(o0, 0.05), FK.inset(o0, 0.065), 0.05, 0.1, M["alloy_dk"], "r2", 0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(M, "alloy", sx * (w / 2 - 0.1), sy * (h / 2 - 0.1), 0.1, 0.1, 0.05, 0.17, 0.01, 45)


def btn(M, w_px, h_px):
    """단추 판(12-23 밤): 도드라진 돌 + 합금 테 두 겹, 모서리 받침 없음(작아서 겹쳐 보임). 9칸 늘림(가장자리 12px)."""
    w, h = w_px / U, h_px / U
    o0 = FK.chamfer(w, h, 0.07)
    R.extrude_outline(o0, 0.07, M["stone"], 0.0, "back")
    FK.ring(o0, FK.inset(o0, 0.022), 0.07, 0.13, M["alloy_dk"], "r0", 0.008)
    FK.ring(FK.inset(o0, 0.022), FK.inset(o0, 0.045), 0.07, 0.16, M["alloy"], "r1", 0.01)
    FK.ring(FK.inset(o0, 0.045), FK.inset(o0, 0.06), 0.07, 0.11, M["alloy_dk"], "r2", 0.004)


RING_ANG = [240.0, 210.0, 180.0, 150.0, 120.0, 270.0, 300.0, 330.0, 0.0, 30.0, 60.0, 90.0]
RING_GRP = [0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2]
GRP_COL = [(1.0, 0.55, 0.18), (0.25, 0.95, 0.75), (0.68, 0.42, 1.0)]


def ell(rx, ry, n=96):
    return [(rx * math.cos(2 * math.pi * i / n), ry * math.sin(2 * math.pi * i / n)) for i in range(n)]


def dial(M, w_px, h_px):
    """룬 고리 메뉴 받침(12-23 밤): 돌 띠 고리 + 안·바깥 합금 테 + 돌 열둘이 앉는 파인 자리 + 묶음마다 다른 빛이 흐르는 홈.
    자리 = GameMenu._ring_pos (가로 335 · 세로 305, 화면 y는 아래가 +)."""
    RX, RY = 3.35, 3.05
    bw = 0.42
    o = ell(RX + bw, RY + bw)
    i = ell(RX - bw, RY - bw)
    FK.ring(o, i, 0.0, 0.08, M["stone_dk"], "band", 0.0)
    FK.ring(ell(RX + bw + 0.05, RY + bw + 0.05), o, 0.0, 0.14, M["alloy"], "rim_o", 0.01)
    FK.ring(i, ell(RX - bw - 0.05, RY - bw - 0.05), 0.0, 0.14, M["alloy"], "rim_i", 0.01)
    FK.ring(ell(RX + 0.24, RY + 0.24), ell(RX + 0.22, RY + 0.22), 0.08, 0.1, M["alloy_dk"], "mid_o", 0.0)
    FK.ring(ell(RX - 0.22, RY - 0.22), ell(RX - 0.24, RY - 0.24), 0.08, 0.1, M["alloy_dk"], "mid_i", 0.0)
    # 묶음 홈: 같은 묶음 돌 사이를 잇는 빛줄(띠 가운데)
    for k in range(12):
        nk = (k + 1) % 12
        a0 = RING_ANG[k]
        # 같은 묶음 이웃(각도 차 30°)만
        for j in range(12):
            if j != k and RING_GRP[j] == RING_GRP[k] and (abs(((RING_ANG[j] - a0 + 180) % 360) - 180) - 30.0) < 0.1 and j > k:
                col = GRP_COL[RING_GRP[k]]
                mt = R.mat_principled("g%d_%d" % (k, j), col, 0.0, 0.5, emit=col, emit_k=5.0)
                aa, bb = math.radians(a0), math.radians(RING_ANG[j])
                d = ((bb - aa + math.pi) % (2 * math.pi)) - math.pi
                steps = 10
                for t in range(steps):
                    u0 = aa + d * (0.0 + 1.0 * t / steps)
                    u1 = aa + d * (0.0 + 1.0 * (t + 1) / steps)
                    p0 = (RX * math.cos(u0), -RY * math.sin(u0))
                    p1 = (RX * math.cos(u1), -RY * math.sin(u1))
                    R.groove_line((p0[0], p0[1], 0.08), (p1[0], p1[1], 0.08), M["groove"], 0.07, 0)
                    R.groove_line((p0[0], p0[1], 0.1), (p1[0], p1[1], 0.1), mt, 0.026, 0)
    # 돌이 앉는 자리: 띠를 가로지르는 짧은 합금 받침 두 줄(돌 뒤에 숨음 — 돌이 띠에 꽂힌 것처럼)
    for k in range(12):
        a = math.radians(RING_ANG[k])
        x, y = RX * math.cos(a), -RY * math.sin(a)
        nx, ny = math.cos(a), -math.sin(a)
        tx, ty = -ny, nx
        for sgn in (-1, 1):
            cx, cy = x + tx * 0.5 * sgn, y + ty * 0.5 * sgn
            R.groove_line((cx - nx * 0.6, cy - ny * 0.6, 0.12), (cx + nx * 0.6, cy + ny * 0.6, 0.12), M["alloy"], 0.06, 0)


def slot(M, w_px, h_px):
    """장비·소지품 칸: 얇은 합금 테 + 낮게 판 돌 우물(안쪽 그늘)."""
    w, h = w_px / U, h_px / U
    c = min(w, h) * 0.12
    o0 = FK.chamfer(w, h, c)
    o1 = FK.inset(o0, 0.035)
    R.extrude_outline(o1, 0.01, M["stone_dk"], 0.0, "floor")
    FK.ring(o0, o1, 0.0, 0.09, M["alloy_dk"], "rim", 0.008)
    FK.ring(o1, FK.inset(o1, 0.05), 0.01, 0.05, M["stone_dk"], "inner", 0.01)


def bar(M, w_px):
    """나눔 막대: 합금 막대 + 가운데 작은 마름모 + 양쪽 잿불 홈."""
    w = w_px / U
    box(M, "alloy_dk", 0, 0, w - 0.1, 0.05, 0, 0.06, 0.008)
    box(M, "alloy", 0, 0, 0.16, 0.16, 0, 0.1, 0.01, 45)
    R.prim("sphere", M["crystal"], loc=(0, 0, 0.11), scale=(0.07, 0.07, 0.04), seg=8)


def bake(out, spec):
    from PIL import Image
    kind, *a = spec.split(":")
    if kind == "panel":
        W, H = int(a[0]), int(a[1])
        head = int(a[2]) if len(a) > 2 else 0
        scene(W, H)
        panel(mats(), W, H, head)
        name = "pane_%dx%d" % (W, H)
    elif kind == "dial":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 40)
        dial(mats(), W, H)
        name = "dial_%dx%d" % (W, H)
    elif kind == "tip":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 40)
        tip(mats(), W, H)
        name = "tip_%dx%d" % (W, H)
    elif kind == "btn":
        W, H = int(a[0]), int(a[1])
        scene(W, H, 40)
        btn(mats(), W, H)
        name = "btn_%dx%d" % (W, H)
    elif kind in ("slot", "slotw"):
        W = int(a[0])
        H = int(a[1]) if kind == "slotw" else W
        scene(W, H, 32)
        slot(mats(), W, H)
        name = "well_%dx%d" % (W, H)
    elif kind == "bar":
        W = int(a[0])
        scene(W, 24, 32)
        bar(mats(), W)
        name = "bar_%d" % W
        H = 24
    p = os.path.join(out, name + ".png")
    R.render(p)
    Image.open(p).resize((W, H), Image.LANCZOS).save(p)
    print("굽기", p)


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for s in sys.argv[2:]:
        bake(out, s)
