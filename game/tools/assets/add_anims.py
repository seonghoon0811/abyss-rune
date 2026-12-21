#!/usr/bin/env python3
"""이미 구운 주인공 동작 묶음(assets/characters/hero_m.glb)에 Mesh2Motion 동작을 더 옮겨 붙인다(g1.3.111).

  <bpy 파이썬> -I game/tools/assets/m2m_export.py <mesh2motion rigs/human/> /tmp/m2m-glb 이름=상대경로 ...   # .blend → glb
  python3 game/tools/assets/add_anims.py /tmp/m2m-glb                                             # sources.M2M_EXTRA 전부

주인공 몸 전체를 다시 조립(build_assets.py build --only hero)하지 않고 동작만 더한다: 뼈대 쉬는 자세는 hero_m.glb 자신을
기준으로 옮긴다(retarget.py — build 때와 같은 방식). 같은 이름 동작이 있으면 바꿔 넣는다.
전체를 다시 구울 때도 같은 동작이 들어가도록 이름·경로는 sources.M2M_EXTRA·ANIMS_EXTRA에 둔다.
"""
from __future__ import annotations

import copy
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402
import retarget  # noqa: E402
import sources as S  # noqa: E402
from build_assets import _add_tracks  # noqa: E402

HERO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters", "hero_m.glb")


def main() -> None:
    m2m_dir = sys.argv[1]
    base = glb.GltfIn(HERO)
    out = glb.GlbOut()
    out.j = copy.deepcopy(base.j)
    out.blob = bytearray(base.bin)
    names = {game for _, game in S.ANIMS_EXTRA}
    out.j["animations"] = [a for a in out.j.get("animations", []) if a["name"] not in names]
    name_to_node = {n["name"]: i for i, n in enumerate(out.j["nodes"])}
    for src_name, game_name in S.ANIMS_EXTRA:
        src = glb.GltfIn(os.path.join(m2m_dir, src_name + ".glb"))
        n = _add_tracks(out, name_to_node, game_name, *retarget.retarget(src, base, 0))
        print(f"{game_name} ← {src_name}: 트랙 {n}")
    out.write(HERO)
    print("동작", len(out.j["animations"]), "개 →", os.path.normpath(HERO), f"{os.path.getsize(HERO) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
