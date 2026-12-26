"""등불을 삼키는 자 싸움의 물건(g1.3.672): 광장의 큰 등(le_lamp), 그가 게워 던지는 찌그러진 등(le_cage).

큰 등 = 갈고리처럼 굽은 기둥 끝에 사람 몸통만 한 쇠 등롱이 매달려 있다. 교단의 등(sp_lamp, 곧은 대)과 멀리서도 꼴이 다르고,
그가 목을 세워 위에서 덮어 물 수 있는 높이다. 빛은 Le_Light 하나에만 있어 화면 쪽(src/view/lamp_eater_view.gd)이 켜고 끈다.

  /tmp/bpy311/bin/python tools/assets/lamp_props.py --chars assets/characters
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (mathutils보다 먼저)
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fort_lord as L  # noqa: E402
import stone_giant as S  # noqa: E402

X, Y, Z = S.X, S.Y, S.Z
IRON = np.array((0.27, 0.245, 0.215))
COPPER = np.array((0.44, 0.27, 0.15))
STONE = np.array((0.35, 0.33, 0.29))
LIGHT = "foe_glow_wick"


def lantern(ir, co, li, c: Vector, r: float, bent: float = 0.0) -> None:
    """등롱: 아래위 테와 기둥 여섯, 뾰족한 지붕, 속의 불덩이. bent = 찌그러진 몫."""
    up = Vector((bent * 0.35, bent * 0.12, 1.0)).normalized()
    u = up.orthogonal().normalized()
    w = up.cross(u)
    for h, k, t in ((-1.05, 0.92, 0.10), (-0.92, 0.80, 0.08), (0.92, 0.86, 0.10)):
        co.block("", [(c + up * r * h, r * k, r * k), (c + up * r * (h + t), r * k * 1.04, r * k * 1.04)], u, w, 0.58, 0.008, COPPER)
    ir.block("", [(c + up * r * 1.02, r * 0.98, r * 0.98), (c + up * r * 1.34, r * 0.50, r * 0.50), (c + up * r * 1.52, r * 0.12, r * 0.12)], u, w, 0.58, 0.008, IRON)
    ir.block("", [(c - up * r * 1.05, r * 0.52, r * 0.52), (c - up * r * 1.32, r * 0.10, r * 0.10)], u, w, 0.58, 0.008, IRON)
    for i in range(6):
        a = math.tau * i / 6
        d = u * math.cos(a) + w * math.sin(a)
        dent = 1.0 - bent * 0.35 * max(math.cos(a - 0.7), 0.0)
        ir.block("", [(c + d * r * 0.86 - up * r * 0.95, r * 0.07, r * 0.05), (c + d * r * 1.02 * dent, r * 0.06, r * 0.045), (c + d * r * 0.88 + up * r * 0.95, r * 0.07, r * 0.05)], d.cross(up), d, 0.3, 0.005, IRON * 0.9)
    li.block("", [(c - up * r * 0.72, r * 0.34, r * 0.34), (c - up * r * 0.20, r * 0.62, r * 0.62), (c + up * r * 0.30, r * 0.50, r * 0.50), (c + up * r * 0.82, r * 0.16, r * 0.16)], u, w, 0.58, 0)


def big(chars: str) -> None:
    b = L.loose(chars)
    st, ir, co, li = (S.Masonry(b) for _ in range(4))
    st.block("", [((0, 0, -0.08), 0.70, 0.70), ((0, 0, 0.14), 0.64, 0.64)], X, Y, 0.42, 0.03, STONE * 0.85, 0.02)
    st.block("", [((0, 0, 0.14), 0.50, 0.50), ((0, 0, 0.44), 0.36, 0.36)], X, Y, 0.42, 0.03, STONE)
    # 굽은 기둥: 뒤로 섰다가 앞(-Y, 싸움 자리)으로 넘어온다
    pts = [Vector((0, 0.05, 0.36)), Vector((0, 0.16, 1.3)), Vector((0, 0.24, 2.3)), Vector((0, 0.18, 3.05)), Vector((0, -0.06, 3.48)), Vector((0, -0.42, 3.56)), Vector((0, -0.68, 3.36))]
    ir.block("", [(p, 0.115 - 0.010 * i, 0.115 - 0.010 * i) for i, p in enumerate(pts)], X, Y, 0.42, 0.010, IRON)
    for p in (pts[1], pts[2], pts[3]):
        co.block("", [(p - Z * 0.06, 0.15, 0.15), (p + Z * 0.06, 0.15, 0.15)], X, Y, 0.42, 0.010, COPPER)
    for s in (1, -1):                                                                  # 기둥을 받치는 버팀 둘
        ir.block("", [(Vector((s * 0.34, 0.02, 0.40)), 0.05, 0.04), (Vector((s * 0.22, 0.12, 0.95)), 0.04, 0.035), (Vector((s * 0.05, 0.16, 1.25)), 0.04, 0.03)], Y, X, 0.3, 0.006, IRON)
    ir.block("", [(Vector((0, -0.68, 3.38)), 0.022, 0.022), (Vector((0, -0.68, 3.10)), 0.022, 0.022)], X, Y, 0.5, 0.0, IRON * 1.2)
    lantern(ir, co, li, Vector((0, -0.68, 2.52)), 0.40)
    st.done("Le_Stone", "boss_marble")
    ir.done("Le_Iron", "boss_iron")
    co.done("Le_Copper", "boss_iron")
    li.done("Le_Light", LIGHT)
    b.write(os.path.join(chars, "..", "env", "le_lamp.glb"))


def cage(chars: str) -> None:
    b = L.loose(chars)
    ir, co, li = (S.Masonry(b) for _ in range(3))
    lantern(ir, co, li, Vector((0, 0, 0)), 0.42, 0.9)
    ir.done("Le_Iron", "boss_iron")
    co.done("Le_Copper", "boss_iron")
    li.done("Le_Light", LIGHT)
    b.write(os.path.join(chars, "..", "env", "le_cage.glb"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", default="assets/characters")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    big(a.chars)
    cage(a.chars)
