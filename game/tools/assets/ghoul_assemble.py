"""룬 감염자(굶주린 망자) 몸 조립 — Blender(bpy)로 실행한다. build_assets.py build --only ghoul 이 부른다.

  <bpy python> -I ghoul_assemble.py --outfit <Male_Peasant.gltf> --body <Superhero_Male_FullBody.gltf> --out <ghoul_m.glb>
                                    [--preview <png 폴더>]

설정(몬스터-맵-생존자-설정 2-1): 태양을 되찾으러 내려간 순례자·광부. 룬의 빛을 삼켜 피부 아래로 룬 문양이 타오른다.
인간형 실루엣 · 가슴에서 룬 빛 · 빛(플레이어) 쪽으로 손을 뻗은 자세(동작은 UAL 좀비 동작, 주인공 동작 묶음을 같이 쓴다).
아트 규칙: 재가 된 피부 · 누더기. 피 대신 재·결정으로 부서진다(게임 쪽 연출).
- 옷: Quaternius Modular Character Outfits(Peasant) — 누더기 농부 옷을 그대로(색은 build_assets가 잿빛으로).
- 머리: Universal Base Characters 몸에서 목 위만(주인공과 같은 방법). 머리카락 없음(빠져 버린 머리).
- 가슴 룬 결정: 흉골에서 비스듬히 돋은 결정 조각 5개(ghoul_rune — 게임이 빛나는 재질로) + 어깨 뒤 작은 결정 2개.
뼈대·뼈 이름은 주인공과 같다 → 게임에서 주인공 동작 묶음을 그대로 붙인다(z_walk·z_run·z_scratch·z_bite …).
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402  (불러오기·머리 자르기·재질 도구를 같이 쓴다)

MATERIAL_OF = {"MI_Peasant": "ghoul_rags", "MI_Regular_Male": "ghoul_skin", "MI_Superhero_Male": "ghoul_face",
               "MI_Eyes": "ghoul_eyes"}
# 결정: (흉골 기준 위치(x 오른쪽 -, y 앞 -, z 위), 길이, 굵기, 기울기 방향(앞·위·옆))
SHARDS = [((0.0, -0.14, 1.30), 0.27, 0.05, (0.0, -0.9, 0.45)),
          ((0.05, -0.13, 1.34), 0.19, 0.04, (0.35, -0.85, 0.5)),
          ((-0.055, -0.13, 1.27), 0.17, 0.036, (-0.4, -0.85, 0.3)),
          ((0.02, -0.12, 1.21), 0.12, 0.03, (0.2, -0.9, -0.1)),
          ((-0.02, -0.135, 1.38), 0.14, 0.03, (-0.1, -0.8, 0.7)),
          ((0.11, 0.15, 1.42), 0.17, 0.038, (0.35, 0.6, 0.75)),
          ((-0.09, 0.15, 1.36), 0.14, 0.032, (-0.3, 0.7, 0.6))]


def _shard(bm, base: Vector, length: float, r: float, d: Vector, rng: random.Random) -> None:
    """육각 결정 하나: 밑동(몸 속에 조금 묻힘) → 몸통 → 뾰족한 끝."""
    d = d.normalized()
    q = d.to_track_quat("Z", "Y").to_matrix()
    base = base - d * 0.03
    rings = []
    for z, rr in ((0.0, r * 0.8), (length * 0.55, r), (length * 0.8, r * 0.75)):
        rings.append([bm.verts.new(base + q @ Vector((math.cos(a) * rr, math.sin(a) * rr, z)))
                      for a in (math.tau * k / 6 + rng.uniform(-0.15, 0.15) for k in range(6))])
    tip = bm.verts.new(base + q @ Vector((rng.uniform(-0.01, 0.01), rng.uniform(-0.01, 0.01), length)))
    for a, b in zip(rings, rings[1:]):
        for k in range(6):
            bm.faces.new((a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]))
    for k in range(6):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % 6], tip))


def build_shards(arm):
    rng = random.Random(7)
    bm = bmesh.new()
    for (x, y, z), ln, r, d in SHARDS:
        _shard(bm, Vector((x, y, z)), ln, r, Vector(d), rng)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = H._new_object("Ghoul_Shards", bm, ["ghoul_rune"], arm)
    for p in o.data.polygons:
        p.use_smooth = False
    H._skin(o, arm, [{"spine_03": 1.0}] * len(o.data.vertices))
    return o


def assemble(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    outfit = H._import(a.outfit)
    arm = next(o for o in outfit if o.type == "ARMATURE")
    arm.name = "Armature"
    head_objs = H._import(a.body)
    head_meshes = H._rebind(head_objs, arm)
    for o in head_meshes:
        if o.name.startswith("SuperHero"):
            H._keep_head(o, H.NECK_CUT, H.HEAD_HALF_X)
            o.name = "Ghoul_Head"
    for o in [o for o in bpy.data.objects if o.type == "MESH" and o.material_slots and all(
            sl.material is not None and sl.material.name.startswith("MI_Hair") for sl in o.material_slots)]:
        bpy.data.objects.remove(o)   # 눈썹·머리카락 카드 없음(빠져 버린 털)
    build_shards(arm)
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            if slot.material is None:
                continue
            base = slot.material.name.split(".")[0]
            if base in MATERIAL_OF:
                slot.material = H._material(MATERIAL_OF[base])
    H._join_skinned(arm, 0.7)   # 한 덩어리로(그리기 호출 = 재질 수) + 면 줄이기(쿼터뷰 거리, g1.3.7)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"감염자 조립: 메시 {sum(1 for o in bpy.data.objects if o.type == 'MESH')}개 · 삼각형 약 {tris}")
    if a.preview:
        H.preview(a.preview, a.tex)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--outfit", required=True)
    ap.add_argument("--body", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    ap.add_argument("--tex", default="")
    assemble(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
