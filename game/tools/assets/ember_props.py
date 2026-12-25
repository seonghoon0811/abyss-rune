"""잿불을 삼킨 것 싸움의 물건(g1.3.705): 불 꺼진 빈 집(ee_home), 그의 몸에서 떨어진 불 켜진 창 한 장(ee_pane), 던지는 불씨와 처마 조각.

집은 그가 진 집들과 같은 손으로 짓는다(ember_body.houses): 저 창에 불을 돌려놓으면 된다는 것이 한눈에 읽히도록. 유리는 재질 ember_pane 하나라 화면 쪽(src/view/ember_view.gd)이 켜고 끈다.
단위는 뼈대 m, 게임에서는 ember_view.HOME_K배로 키워 세운다.

  /tmp/bpy311/bin/python tools/assets/ember_props.py --chars assets/characters
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (mathutils보다 먼저)
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ember_body as B  # noqa: E402
import fort_lord as L  # noqa: E402

AT = Matrix.Identity(4)


def _done(b, h, chars: str, name: str) -> None:
    if name == "ee_home":
        h.wa.done("Home_Wall", "ember_wall")
    h.ro.done("Home_Roof", "ember_roof")
    h.wo.done("Home_Wood", "ember_wood")
    h.pn.done(None)
    b.write(os.path.join(chars, "..", "env", name + ".glb"))


def home(chars: str) -> None:
    b = L.loose(chars)
    h = B.houses(b, list(range(12)))
    wins = [(0, x, z) for z in (0.60, 0.90) for x in (-0.14, 0.14)] + [(90, -0.10, 0.60), (90, 0.12, 0.90), (-90, 0.10, 0.60), (-90, -0.12, 0.90), (180, -0.13, 0.62), (180, 0.13, 0.62)]
    h.tower("", (0, 0, 0), 0, 1.5, -1.0, 0.30, 0.27, 1.10, B.WALLS[2], wins, ((0.02, 0.0),), False, ((-0.18, 0.12, 0.16),))
    f = Matrix.Translation((0, -0.27 * 1.06, 0))
    h.box(h.wo, "", f, (0, -0.012, 0.175), (0.098, 0.016, 0.185), B.TRIM, 0.004)                  # 문틀과 빗장 지른 문
    h.box(h.wo, "", f, (0, -0.030, 0.165), (0.076, 0.012, 0.165), B.DOOR_LOW, 0.003)
    h.box(h.wo, "", f @ Matrix.Rotation(math.radians(24), 4, "Y"), (-0.07, -0.048, 0.16), (0.115, 0.010, 0.016), B.TRIM, 0.003)
    for k, (w, d) in enumerate(((0.15, 0.10), (0.115, 0.06))):                                     # 디딤돌 둘
        h.box(h.wa, "", f, (0, -0.05 - d * 0.5, 0.012 + 0.024 * k), (w, d, 0.014), (0.20, 0.18, 0.155), 0.006)
    for x, y, r in ((0.34, -0.20, 0.10), (-0.36, 0.05, 0.12), (0.30, 0.26, 0.11), (-0.22, -0.34, 0.08), (0.05, 0.36, 0.10)):   # 벽 밑에 쌓인 재
        h.wa.block("", [(Vector((x, y, -0.04)), r * 1.5, r * 1.3), (Vector((x, y, 0.03)), r * 0.9, r * 0.8), (Vector((x * 0.96, y * 0.96, 0.055)), r * 0.3, r * 0.3)], B.X, B.Y, 0.55, 0.0, (0.105, 0.092, 0.082))
    _done(b, h, chars, "ee_home")


def pane(chars: str) -> None:
    b = L.loose(chars)
    h = B.houses(b, [0])
    h.window("", AT, (0, 0, 0), 0, 0.105, 0.155)
    h.box(h.ro, "", AT, (0, -0.01, 0.200), (0.155, 0.030, 0.012), B.EAVE, 0.004)
    _done(b, h, chars, "ee_pane")


def shard(chars: str, name: str) -> None:
    """던지는 것 둘: 굴뚝이 쏘는 불씨 덩이(ee_coal), 지붕에서 떨어지는 처마 조각(ee_slate)."""
    b = L.loose(chars)
    h = B.houses(b, [0])
    if name == "ee_coal":
        for d, r in ((Vector((0.0, 0.0, 1.0)), 0.30), (Vector((0.9, 0.2, -0.4)), 0.22), (Vector((-0.7, 0.6, 0.3)), 0.20), (Vector((-0.1, -0.9, -0.3)), 0.24)):
            c, u = d * 0.12, d.normalized().orthogonal().normalized()
            h.wa.block("", [(c - d.normalized() * r * 0.8, r * 0.45, r * 0.5), (c, r * 0.8, r * 0.7), (c + d.normalized() * r * 0.8, r * 0.35, r * 0.3)], u, d.normalized().cross(u), 0.4, 0.0, (0.05, 0.04, 0.036))
        h.li.block("", [(Vector((0, 0, -0.26)), 0.10, 0.10), (Vector((0, 0, 0)), 0.29, 0.27), (Vector((0, 0, 0.24)), 0.10, 0.10)], B.X, B.Y, 0.55, 0.0, (1, 1, 1))
        h.li.done("Coal_Light", "ember_hearth")
    else:
        h.box(h.ro, "", AT, (0, 0, 0.05), (0.62, 0.44, 0.055), B.EAVE, 0.02)
        h.box(h.ro, "", AT @ Matrix.Rotation(math.radians(7), 4, "Y"), (0.10, 0.05, 0.13), (0.40, 0.30, 0.04), tuple(v * 0.7 for v in B.EAVE), 0.02)
        for k in range(3):
            h.box(h.wa, "", AT @ Matrix.Rotation(math.radians(9 * (k - 1)), 4, "Z"), (-0.36 + 0.33 * k, -0.36, 0.17), (0.13, 0.06, 0.09), B.WALLS[k], 0.015)
        h.spar("", Vector((-0.30, 0.2, 0.05)), (-0.8, 0.4, 0.3), 0.55, 0.05)
        h.wo.done("Slate_Wood", "ember_wood")
        h.ro.done("Slate_Roof", "ember_roof")
    h.wa.done("Shard_Wall", "ember_wall")
    b.write(os.path.join(chars, "..", "env", name + ".glb"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", default="assets/characters")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    home(a.chars)
    pane(a.chars)
    shard(a.chars, "ee_coal")
    shard(a.chars, "ee_slate")
