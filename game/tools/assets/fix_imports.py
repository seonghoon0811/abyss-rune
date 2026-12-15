#!/usr/bin/env python3
"""Godot가 처음 만든 .import 설정을 3D 게임용으로 고친다(질감: GPU 압축 + 밉맵, 법선 지도 표시).

  godot --headless --import            # 1) 처음 가져오기(.import 생김)
  python3 game/tools/assets/fix_imports.py
  godot --headless --import            # 2) 고친 설정으로 다시 가져오기
"""
import glob
import os
import re

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SET_ALL = {"compress/mode": "2", "mipmaps/generate": "true", "detect_3d/compress_to": "0"}


def patch(path: str, values: dict) -> bool:
    s = open(path, encoding="utf-8").read()
    t = s
    for k, v in values.items():
        t = re.sub(rf"^{re.escape(k)}=.*$", f"{k}={v}", t, flags=re.M)
    if t != s:
        open(path, "w", encoding="utf-8").write(t)
        return True
    return False


def main() -> None:
    n = 0
    for imp in glob.glob(os.path.join(GAME, "assets", "**", "*.jpg.import"), recursive=True):
        vals = dict(SET_ALL)
        base = os.path.basename(imp)
        if "_nor" in base:
            vals["compress/normal_map"] = "1"
        n += patch(imp, vals)
    for imp in glob.glob(os.path.join(GAME, "assets", "**", "*.glb.import"), recursive=True):
        n += patch(imp, {"gltf/embedded_image_handling": "1", "meshes/light_baking": "0"})
    print("고친 .import", n)


if __name__ == "__main__":
    main()
