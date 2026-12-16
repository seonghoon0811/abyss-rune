"""잿불 야영지 사람들(방랑자·대장장이·상인·파수꾼) 몸 조립 — Blender(bpy)로 실행한다. build_assets.py build --only npc 가 부른다.

  <bpy python> -I npc_assemble.py --outfit <옷 gltf 또는 모듈 조각 여럿> --body <Superhero_*_FullBody.gltf> --hair-dir <머리카락 폴더>
                                  [--hair Hair_Beard ...] [--keep-hood] [--neck-cut 1.46] --out <npc_*.glb> [--preview <png 폴더>]

설정(바이블 3-2): 꺼지지 않는 불 둘레에 모인 방랑자들 — 20~30대, 지상에서 내려온 떠돌이 차림, 고유색 없음.
- 옷: Quaternius Modular Character Outfits(농부·사냥꾼) 그대로, 색은 build_assets가 잿빛·흙빛으로.
- 머리: Universal Base Characters 몸에서 목 위만(주인공과 같은 방법) + 머리카락·수염.
- 사냥꾼 옷은 두건을 남겨 얼굴을 가린다(파수꾼·떠돌이 — 주인공과 실루엣이 달라 보이게).
뼈대·뼈 이름은 주인공과 같다 → 게임에서 주인공 동작 묶음(앉기·말하기·망치질 …)을 그대로 붙인다.
"""
from __future__ import annotations

import argparse
import os
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402  (불러오기·머리 자르기·재질 도구를 같이 쓴다)

# 원본 재질 → 게임 재질. 피부·얼굴·머리카락·눈은 주인공 질감을 같이 쓴다(여자 얼굴만 따로).
MATERIAL_OF = {"MI_Peasant": "npc_cloth", "MI_Ranger": "npc_cloth_r", "MI_Regular_Male": "hero_skin",
               "MI_Regular_Female": "hero_skin", "MI_Superhero_Male": "hero_face", "MI_Superhero_Female": "npc_face_f",
               "MI_Hair_1": "hero_hair", "MI_Hair_2": "hero_hair", "MI_Eyes": "hero_eyes"}


def assemble(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    outfit = H._import(a.outfit[0])
    arm = next(o for o in outfit if o.type == "ARMATURE")
    arm.name = "Armature"
    for part in a.outfit[1:]:   # g1.3.40: 모듈 옷 조각(몸통·팔·다리·발·어깨받이)을 같은 뼈대에 붙여 섞는다
        H._rebind(H._import(part), arm)
    if not a.keep_hood:
        for o in [o for o in outfit if "Hood" in o.name]:
            bpy.data.objects.remove(o)
    head_meshes = H._rebind(H._import(a.body), arm)
    for o in head_meshes:
        if o.name.startswith("Superhero") or o.name.startswith("SuperHero"):
            H._keep_head(o, a.neck_cut, H.HEAD_HALF_X)
            o.name = "Npc_Head"
    for hair in a.hair:
        H._rebind(H._import(os.path.join(a.hair_dir, hair + ".gltf")), arm)
    for name, ratio in list(H.DECIMATE.items()) + [("Male_Ranger_Head_Hood", 0.55), ("Male_Ranger_Acc_Pauldron", 0.6),
                                                 ("Female_Ranger_Head_Hood", 0.55), ("Female_Ranger_Acc_Pauldrons", 0.6)]:
        if name in bpy.data.objects:
            H._decimate(bpy.data.objects[name], ratio)   # 사냥꾼 옷은 장화·팔찌·두건 면이 많다(멀리서 보이는 사람이라 줄임)
    if a.keep_hood:
        # 두건 안으로 머리카락이 뚫고 나오지 않게: 두건을 쓰면 머리카락 카드는 뺀다(수염·눈썹만)
        for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Hair_")
                  and not o.name.startswith("Hair_Beard")]:
            bpy.data.objects.remove(o)
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            if slot.material is None:
                continue
            base = slot.material.name.split(".")[0]
            if base in MATERIAL_OF:
                slot.material = H._material(MATERIAL_OF[base])
    H._join_skinned(arm, 0.6)   # 한 덩어리로(그리기 호출 = 재질 수) + 면 줄이기(쿼터뷰 거리, g1.3.7)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"야영지 사람 조립: 메시 {sum(1 for o in bpy.data.objects if o.type == 'MESH')}개 · 삼각형 약 {tris}")
    if a.preview:
        H.preview(a.preview, None)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--outfit", nargs="+", required=True)
    ap.add_argument("--body", required=True)
    ap.add_argument("--hair-dir", required=True)
    ap.add_argument("--hair", nargs="*", default=[])
    ap.add_argument("--keep-hood", action="store_true")
    ap.add_argument("--neck-cut", type=float, default=H.NECK_CUT)
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    assemble(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
