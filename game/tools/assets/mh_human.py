"""사람 적(사슬 약탈단) 몸을 실사 원본에서(g1.3.66) — Blender(bpy)로 실행.

  <bpy python> -I mh_human.py --mh <MakeHuman data 폴더> --ref <옛 ghoul_m.glb(뼈대·무게 기준)> --out <새 glb> [--hood] [--preview <폴더>]

왜: 그래픽 진단 원인 4 「사람·크리처는 CC0 마네킹을 바꿔 입힌 것」, 세계관 v0.7 「룬을 악용하는 인간 조직」이 지상·지하에 —
약탈자·노예상이 야영지 사람(Quaternius 저다각 몸)을 그대로 빌려 써서 적인데도 장난감처럼 보였다.

무엇을(감염자 g1.3.65와 같은 방법 — mh_ghoul.py 도구를 같이 씀):
- 몸 = MakeHuman 기본 몸 + 다부진 남성 모양(근육 중간~최대) + 찌푸린 얼굴(mh_base.RAIDER_TARGETS).
- 옷 = MakeHuman 타이츠 도우미 껍질 → 긴 소매 웃옷·바지(손은 드러냄), 치마 도우미 → 허리에서 무릎까지 늘어진 가죽 앞뒤 자락(찢긴 단),
  무릎 아래 몸 면 → 장화(재질만 바꿈). --hood면 머리·목 둘레(얼굴 앞은 비움)를 띄워 두건.
- 뼈대·무게 = 옛 감염자와 같은 뼈대(주인공 뼈대) → 사람 동작(regular_a·heavy_a·걷기)을 그대로 쓴다.
재질: raider_skin · raider_cloth · raider_leather · raider_eyes (질감은 mh_skin_tex.py가 3D 자리에서 굽는다).
"""
from __future__ import annotations

import argparse
import math
import os
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402
import mh_ghoul as MG  # noqa: E402
from mh_base import RAIDER_TARGETS, fitted_body  # noqa: E402

DECIMATE = 0.42


def _kd(o):
    o.data.update()
    kd = KDTree(len(o.data.vertices))
    for v in o.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    return kd


def _float_off(shell, body, kd, gap: float) -> None:
    """껍질을 가장 가까운 몸 꼭짓점 법선 쪽으로 gap만큼 띄운다(도우미 껍질 면 방향은 믿을 수 없음)."""
    for v in shell.data.vertices:
        co, i, _d = kd.find(v.co)
        nb = body.data.vertices[i].normal
        v.co = v.co + nb * max(0.0, gap - (v.co - co).dot(nb))


def _delete_faces(o, pred) -> None:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [f for f in bm.faces if pred(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(o.data)
    bm.free()


def _hood(body, joints: dict, name: str):
    """머리·목 둘레 껍질(얼굴 앞은 비움) → 두건. 몸 면을 복사해 바깥으로 띄운다."""
    neck_z = joints["neck"].z
    head = joints["head"]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    keep = set()
    for f in bm.faces:
        c = f.calc_center_median()
        if c.z < neck_z - 0.05:
            continue
        d = c - head
        face_front = f.normal.y < -0.15 and abs(d.x) < 0.095 and (head.z - 0.1) < c.z < (head.z + 0.09)   # 턱 ~ 눈썹 위, 볼까지
        if not face_front:
            keep.add(f)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
    bm.normal_update()
    for v in bm.verts:
        lift = 0.028 + 0.02 * max(0.0, (v.co.z - head.z) / 0.15)   # 정수리 쪽을 더 띄워 천이 뜬 듯
        v.co += v.normal * lift
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(H._material("raider_cloth"))
    return o


def _shell(body, name: str, mat: str, keep, lift) -> object:
    """몸 면 일부(keep(면 가운데, 법선))를 복사해 바깥으로 띄운 껍질(lift(꼭짓점) m)."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median(), f.normal)], context="FACES")
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * lift(v.co)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.clear()
    o.data.materials.append(H._material(mat))
    return o


def build(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = H._import(a.ref)
    arm = next(o for o in objs if o.type == "ARMATURE")
    arm.name = "Armature"
    ref_body = next(o for o in objs if o.type == "MESH" and o.vertex_groups)
    for o in [o for o in objs if o.type == "MESH" and o is not ref_body]:
        bpy.data.objects.remove(o)
    for m in list(bpy.data.materials):
        if m.name.startswith("ghoul_"):
            m.name = "_ref_" + m.name
    Vb, VT, faces = fitted_body(a.mh, 1.8, RAIDER_TARGETS)
    pel = MG.joint(Vb, faces, "joint-pelvis")
    ref_pel = arm.matrix_world @ arm.data.bones["pelvis"].head_local
    Vb[:, 1] += ref_pel.y - pel.y
    joints = {n: MG.joint(Vb, faces, n) for _, a1, b1 in MG.LIMBS for n in (a1, b1)}
    joints["neck"] = MG.joint(Vb, faces, "joint-neck")
    joints["head"] = MG.joint(Vb, faces, "joint-head")
    for s in ("l", "r"):
        joints[f"hand_{s}"] = MG.joint(Vb, faces, f"joint-{s}-hand")
    body = MG.build_mesh("Raider_Body", Vb, VT, MG.group_faces(faces, "body"), "raider_skin")
    eyes = MG.build_mesh("Raider_Eyes", Vb, VT, MG.group_faces(faces, "helper-l-eye") + MG.group_faces(faces, "helper-r-eye"), "raider_eyes")
    suit = MG.build_mesh("Raider_Suit", Vb, VT, MG.group_faces(faces, "helper-tights"), "raider_cloth")
    flap = MG.build_mesh("Raider_Flap", Vb, VT, MG.group_faces(faces, "helper-skirt"), "raider_leather")
    kd = _kd(body)
    _float_off(suit, body, kd, 0.011)
    _float_off(flap, body, kd, 0.03)
    hl, hr = joints["hand_l"], joints["hand_r"]
    knee_z = joints["joint-l-knee"].z
    ankle_z = joints["joint-l-ankle"].z
    # 웃옷·바지: 손(손목 7cm 앞)·장화 속(발목 + 13cm 아래)은 비움
    _delete_faces(suit, lambda c: (c - hl).length < 0.075 or (c - hr).length < 0.075 or c.z < ankle_z + 0.13)
    # 가죽 자락: 무릎 조금 위에서 찢긴 단
    MG.tear(flap, knee_z + 0.05, 5, 0.75)
    # 장화: 무릎 아래 몸 면을 가죽 재질로
    body.data.materials.append(H._material("raider_leather"))
    boots = 0
    for p in body.data.polygons:
        c = p.center
        if c.z < knee_z - 0.04 + 0.02 * math.sin(c.x * 60):
            p.material_index = 1
            boots += 1
    print("장화 면", boots, "/", len(body.data.polygons), "무릎", round(knee_z, 3))
    for o in (suit, flap):
        MG.rag_uv(o)
        o.data.materials[0].use_backface_culling = False
    waist_z = joints["joint-l-upper-leg"].z + 0.12
    neck_z = joints["neck"].z
    # 허리띠(가죽): 허리 둘레 6cm 띠
    belt = _shell(body, "Raider_Belt", "raider_leather", lambda c, n: abs(c.z - waist_z) < 0.035 and abs(c.x) < 0.3,
                  lambda co: 0.022)
    parts = [body, eyes, suit, flap, belt]
    if a.hood:
        parts.append(_hood(body, joints, "Raider_Hood"))
        # 어깨 망토(두건에 붙은 짧은 천): 목 아래 ~ 가슴 위, 팔은 빼고, 단은 들쭉날쭉
        mant = _shell(body, "Raider_Mantle", "raider_cloth",
                      lambda c, n: neck_z - 0.26 + 0.04 * math.sin(math.atan2(c.y, c.x) * 7) < c.z < neck_z + 0.01 and abs(c.x) < 0.27,
                      lambda co: 0.032 + 0.012 * max(0.0, (co.z - (neck_z - 0.2)) / 0.2))
        parts.append(mant)
    for o in parts[4:]:
        MG.rag_uv(o)
    H._decimate(body, DECIMATE)
    for o in parts[2:]:
        if len(o.data.polygons) > 600:
            H._decimate(o, 0.5)   # 옷 껍질도 몸과 비슷한 촘촘함으로
    MG.pose_to_mh(arm, joints)
    pts, ws = MG.posed_reference(ref_body, arm)
    bpy.data.objects.remove(ref_body)
    for o in parts:
        w = MG.transfer_weights(o, pts, ws)
        if o is eyes:
            w = [{"Head": 1.0} for _ in w]
        MG.unpose(o, arm, w)
        H._skin(o, arm, w)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    for m in list(bpy.data.materials):
        if m.name.startswith("_ref_"):
            bpy.data.materials.remove(m)
    H._join_skinned(arm, 1.0)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"약탈단(실사 원본{' · 두건' if a.hood else ''}) 조립: 삼각형 약 {tris}")
    if a.preview:
        MG.preview(a.preview, arm)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mh", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--hood", action="store_true")
    ap.add_argument("--preview", default="")
    build(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
