"""녹물 어미가 짜 던지는 물알 덩이(nm_t_roe, g1.3.693). 등의 물알(rust_body._roe)과 같은 생김새다.

  /tmp/bpy311/bin/python -I tools/assets/rust_props.py --out assets/env
"""
import argparse
import os
import sys

import bpy  # noqa: F401  (mathutils보다 먼저)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import creature_kit as C  # noqa: E402
import rust_body  # noqa: E402

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    a = ap.parse_args(sys.argv[1:])
    C._reset()
    rust_body.roe("Roe", (0, 0, 0), (0.42, 0.42, 0.38), 4)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(a.out, "nm_t_roe.glb"), export_format="GLB", export_yup=True, export_animations=False, export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
