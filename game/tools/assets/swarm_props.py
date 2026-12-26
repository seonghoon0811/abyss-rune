"""탐식 군체의 어미 싸움의 물건(g1.3.706): 망토에서 떼어 던지는 벌집 조각(hv_cell). 망토 안쪽과 같은 여섯모 방에 찢긴 종이 껍질이 붙었다.

  /tmp/bpy311/bin/python -I tools/assets/swarm_props.py --out assets/env
"""
import argparse
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swarm_body as B  # noqa: E402


def cell(out: str) -> None:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    rng = random.Random(706)
    bm, col = bmesh.new(), []
    q = 0.135

    def add(p, c, k=1.0):
        col.append(tuple(v * k for v in c))
        return bm.verts.new(p)

    for iy in range(-2, 3):
        for ix in range(-2, 3):
            c = Vector(((ix + 0.5 * (iy % 2)) * q * 1.76, iy * q * 1.52, 0))
            if c.length > 0.40 + rng.uniform(-0.06, 0.05):
                continue
            lift = -0.9 * c.length_squared                                             # 조각은 볼록하게 휘었다
            for side in (1, -1):                                                       # 앞뒤 두 켜의 방
                deep, cap = rng.uniform(0.10, 0.16), rng.random() < 0.35
                ring = [Vector((math.cos(math.radians(60 * k + 30)), math.sin(math.radians(60 * k + 30)), 0)) for k in range(6)]
                top = [add(c + r * q + Vector((0, 0, side * (deep + lift))), B.PAPER[2], 1.1) for r in ring]
                bot = [add(c + r * q, B.PAPER[1], 0.7) for r in ring]
                rim = [add(c + r * q * 0.78 + Vector((0, 0, side * (deep + lift))), B.PAPER[2]) for r in ring]
                pit = [add(c + r * q * 0.70 + Vector((0, 0, side * (deep + lift + 0.015 if cap else 0.03))), (0.34, 0.31, 0.25) if cap else (0.012, 0.010, 0.010)) for r in ring]
                for k in range(6):
                    e = (k + 1) % 6
                    for a, b in ((bot, top), (top, rim), (rim, pit)):
                        bm.faces.new((a[k], a[e], b[e], b[k])[::side])
                bm.faces.new(pit[::side])
    for n in range(7):                                                                 # 가장자리에 달린 찢긴 종이
        g = n * 0.9 + rng.uniform(-0.2, 0.2)
        u, v = Vector((math.cos(g), math.sin(g), 0)), Vector((-math.sin(g), math.cos(g), 0))
        tone, w, ln = B.PAPER[n % 4], rng.uniform(0.12, 0.20), rng.uniform(0.18, 0.34)
        rows = []
        for i in range(4):
            t = i / 3
            m = u * (0.30 + ln * t) + Vector((0, 0, 0.10 * math.sin(n) + 0.12 * t * t * (1 if n % 2 else -1)))
            rows.append([add(m + v * (w * (1 - 0.6 * t) * s + rng.uniform(-0.02, 0.02)), tone, 0.7 + 0.5 * (i % 2)) for s in (-1, 0, 1)])
        for a, b in zip(rows, rows[1:]):
            for j in range(2):
                bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    bm.verts.index_update()
    o = B.eater_body.H._new_object("Cell", bm, ["swarm_paper"], None)
    o.data.materials[0].use_backface_culling = False
    B.K._paint(o, col)
    B.R.F._box_uv(o, 2.0)
    path = os.path.join(out, "hv_cell.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_image_format="NONE", export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print("씀", path, len(o.data.polygons))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/env")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    cell(a.out)
