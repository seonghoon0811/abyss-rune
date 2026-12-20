"""룬 감염자 몸을 실사 원본에서 다시 짓기(g1.3.65) — Blender(bpy)로 실행.

  <bpy python> -I mh_ghoul.py --mh <MakeHuman data 폴더> --ref <옛 ghoul_m.glb(뼈대·무게 기준)> --out <새 glb> [--preview <png 폴더>]

왜: 성훈 님 12-16 18:00 「전체·크리처 퀄리티 처참」 → 12-17 00:45 그래픽 진단 1안 6번 「크리처는 실사 원본(MakeHuman CC0)에서」.
옛 감염자는 Quaternius 저다각 농부 몸(만화풍 비율·뭉툭한 손발)이라 반실사 쿼터뷰에서 장난감처럼 보였다.

무엇을:
- 몸 = MakeHuman 기본 몸(base.obj, CC0 2020) + 'universal-male-young-minmuscle-minweight' 거시 모양(굶주려 앙상한 몸)
  + 얼굴 표정 단위(입 벌림·입꼬리 당김·눈썹 내림 — 이를 드러낸 굶주린 얼굴).
- 눈 = MakeHuman 눈 도우미(빛나는 눈 재질 ghoul_eyes).
- 누더기 = MakeHuman '타이츠' 도우미 껍질을 무릎 위에서 잡음 따라 찢고 구멍을 낸 바지 + 허리 천(치마 도우미 앞뒤 조각).
- 가슴 룬 결정 = 옛 감염자와 같은 결정 7개(ghoul_assemble.SHARDS)를 새 몸 가슴 표면에 맞춰 다시 박음.
- 뼈대 = 옛 감염자(= 주인공) 뼈대를 그대로 — 게임의 동작 묶음(z_walk·z_scratch …)을 그대로 쓴다.
  무게는 옛 몸에서 옮긴다: 옛 뼈대를 MakeHuman 자세(팔 45° 내린 A자)로 굽혀 옛 몸을 같은 자세로 만들고 →
  가까운 꼭짓점 무게를 섞어 옮기고 → 굽힌 행렬의 역으로 새 몸을 뼈대의 쉬는 자세(T자)로 펴서 붙인다.
- 재질 이름은 옛 감염자와 같다(ghoul_skin·ghoul_eyes·ghoul_rags·ghoul_rune) → 게임 코드(빛 세기·색 바꾸기) 그대로.
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ghoul_assemble as G  # noqa: E402
import hero_assemble as H  # noqa: E402
from mh_base import fitted_body  # noqa: E402

LIMBS = [   # (뼈, 시작 관절, 끝 관절) — 옛 뼈대를 MakeHuman 자세로 굽힐 때 방향을 맞추는 마디
    ("upperarm_l", "joint-l-shoulder", "joint-l-elbow"), ("lowerarm_l", "joint-l-elbow", "joint-l-hand"),
    ("upperarm_r", "joint-r-shoulder", "joint-r-elbow"), ("lowerarm_r", "joint-r-elbow", "joint-r-hand"),
    ("thigh_l", "joint-l-upper-leg", "joint-l-knee"), ("calf_l", "joint-l-knee", "joint-l-ankle"),
    ("thigh_r", "joint-r-upper-leg", "joint-r-knee"), ("calf_r", "joint-r-knee", "joint-r-ankle"),
]
DECIMATE = 0.42   # 쿼터뷰 거리(카메라 약 14m)에서 13k 사각 → 약 11k 삼각(옛 감염자 약 12k와 비슷). 적 20~40마리가 한 화면


def group_faces(faces, name: str):
    return [f for g, f in faces if g == name]


def joint(Vb: np.ndarray, faces, name: str) -> Vector:
    ids = sorted({i for f in group_faces(faces, name) for i, _ in f})
    return Vector(Vb[ids].mean(0))


def build_mesh(name: str, Vb: np.ndarray, VT: np.ndarray, flist, mat: str):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    remap = {}
    for f in flist:
        for i, _ in f:
            if i not in remap:
                remap[i] = bm.verts.new(Vector(Vb[i]))
    for f in flist:
        try:
            face = bm.faces.new([remap[i] for i, _ in f])
        except ValueError:
            continue
        for loop, (_, ti) in zip(face.loops, f):
            if ti >= 0:
                loop[uv].uv = (VT[ti][0], VT[ti][1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = H._new_object(name, bm, [mat], None)
    return o


def pose_to_mh(arm, joints: dict) -> None:
    """옛 뼈대를 MakeHuman 자세로 굽힌다(팔·다리 마디 방향만 — 길이·위치는 그대로)."""
    bpy.context.view_layer.update()
    for bone, a, b in LIMBS:
        pb = arm.pose.bones[bone]
        bpy.context.view_layer.update()
        cur = pb.matrix.copy()
        cur_dir = (cur.to_3x3() @ Vector((0, 1, 0))).normalized()
        want = (joints[b] - joints[a]).normalized()
        rot = cur_dir.rotation_difference(want).to_matrix().to_4x4()
        t = Matrix.Translation(cur.translation)
        pb.matrix = t @ rot @ Matrix.Translation(-cur.translation) @ cur
    bpy.context.view_layer.update()


def posed_reference(ref_body, arm):
    """옛 몸(결정·눈 뺌)을 지금 자세로 굽힌 꼭짓점 + 꼭짓점마다 뼈 무게."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ref_body.evaluated_get(dg)
    me = ev.to_mesh()
    names = [g.name for g in ref_body.vertex_groups]
    skip_mats = {i for i, s in enumerate(ref_body.material_slots) if s.material and s.material.name.split(".")[0] in ("ghoul_eyes", "ghoul_rune")}
    skip = set()
    for p in ref_body.data.polygons:
        if p.material_index in skip_mats:
            skip.update(p.vertices)
    pts, ws = [], []
    for v, v0 in zip(me.vertices, ref_body.data.vertices):
        if v.index in skip:
            continue
        w = {names[g.group]: g.weight for g in v0.groups if g.weight > 0.001}
        if not w:
            continue
        pts.append(ref_body.matrix_world @ v.co)
        ws.append(w)
    ev.to_mesh_clear()
    return pts, ws


def transfer_weights(o, pts, ws, k: int = 6) -> list[dict[str, float]]:
    kd = KDTree(len(pts))
    for i, p in enumerate(pts):
        kd.insert(p, i)
    kd.balance()
    out = []
    for v in o.data.vertices:
        acc: dict[str, float] = {}
        near = kd.find_n(o.matrix_world @ v.co, k)
        d0 = near[0][2]
        for _co, i, d in near:
            f = 1.0 / (0.004 + d - d0) ** 2
            for b, w in ws[i].items():
                acc[b] = acc.get(b, 0.0) + w * f
        top = sorted(acc.items(), key=lambda x: -x[1])[:4]
        s = sum(w for _, w in top)
        out.append({b: w / s for b, w in top})
    return out


def unpose(o, arm, weights: list[dict[str, float]]) -> None:
    """굽힌 자세에서 만든 꼭짓점을 쉬는 자세로 편다: v_rest = (Σ w·M_b)^-1 · v (M_b = 굽힘 행렬 · 쉬는 행렬^-1)."""
    mats = {}
    for pb in arm.pose.bones:
        mats[pb.name] = np.array(pb.matrix @ arm.data.bones[pb.name].matrix_local.inverted())
    for v, w in zip(o.data.vertices, weights):
        m = sum(mats[b] * x for b, x in w.items())
        p = np.linalg.solve(m, np.array([v.co.x, v.co.y, v.co.z, 1.0]))
        v.co = Vector(p[:3] / p[3])


def rag_uv(o) -> None:
    """누더기 UV: 몸 둘레 원통 펼침(천 질감은 이어 붙는 무늬라 이음매가 안 보인다). 1 = 약 0.5m."""
    uv = o.data.uv_layers.active.data
    for poly in o.data.polygons:
        cx = sum(o.data.vertices[i].co.x for i in poly.vertices) / len(poly.vertices)
        for li in poly.loop_indices:
            co = o.data.vertices[o.data.loops[li].vertex_index].co
            leg = 0.09 if cx > 0 else -0.09
            a = math.atan2(co.y, co.x - leg)
            uv[li].uv = ((a / math.tau + 0.5) * 1.0 + (0.5 if cx > 0 else 0.0), co.z * 2.0)


def tear(o, z_cut: float, seed: int, holes: float, top: float = 9.0) -> None:
    """누더기: z_cut 아래(잡음으로 들쭉날쭉)와 구멍(잡음 높은 곳) 면을 지운다."""
    rng = random.Random(seed)
    ph = [rng.uniform(0, 6.28) for _ in range(6)]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        a = math.atan2(c.y, c.x)
        edge = z_cut + 0.05 * math.sin(a * 5 + ph[0]) + 0.03 * math.sin(a * 11 + ph[1]) + 0.02 * math.sin(c.z * 40 + ph[2])
        n = math.sin(c.x * 31 + ph[3]) * math.sin(c.y * 27 + ph[4]) * math.sin(c.z * 23 + ph[5])
        top_edge = top + 0.03 * math.sin(a * 3 + ph[2])
        if c.z < edge or c.z > top_edge or n > holes or abs(c.x) > 0.26:   # 0.26m 밖 = A자 팔(소매) — 바지만 남김
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(o.data)
    bm.free()


def build(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # 옛 감염자: 뼈대 + 무게 기준 몸
    objs = H._import(a.ref)
    arm = next(o for o in objs if o.type == "ARMATURE")
    arm.name = "Armature"
    ref_body = next(o for o in objs if o.type == "MESH" and o.vertex_groups)
    for o in [o for o in objs if o.type == "MESH" and o is not ref_body]:
        bpy.data.objects.remove(o)
    ref_top = max((ref_body.matrix_world @ v.co).z for v in ref_body.data.vertices)
    Vb, VT, faces = fitted_body(a.mh, round(ref_top, 2))
    # 앞뒤: 골반 관절을 옛 골반 머리 위치에 맞춘다
    pel = joint(Vb, faces, "joint-pelvis")
    ref_pel = arm.matrix_world @ arm.data.bones["pelvis"].head_local
    Vb[:, 1] += ref_pel.y - pel.y
    print(f"MakeHuman 몸: 키 {ref_top:.2f}m에 맞춤")
    joints = {n: joint(Vb, faces, n) for _, a1, b1 in LIMBS for n in (a1, b1)}
    body = build_mesh("Ghoul_Body", Vb, VT, group_faces(faces, "body"), "ghoul_skin")
    eyes = build_mesh("Ghoul_Eyes", Vb, VT, group_faces(faces, "helper-l-eye") + group_faces(faces, "helper-r-eye"), "ghoul_eyes")
    rags = build_mesh("Ghoul_Rags", Vb, VT, group_faces(faces, "helper-tights"), "ghoul_rags")
    rags.data.materials[0].use_backface_culling = False
    # 누더기를 몸에서 조금 띄우고(옷 두께) 무릎 위에서 찢는다
    # 타이츠 껍질은 면 방향이 제각각이라 자기 법선을 믿을 수 없다 → 가장 가까운 몸 꼭짓점의 법선 쪽으로 1.4cm 띄움
    body.data.update()
    bk = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        bk.insert(v.co, v.index)
    bk.balance()
    for v in rags.data.vertices:
        co, i, _d = bk.find(v.co)
        nb = body.data.vertices[i].normal
        v.co = v.co + nb * max(0.0, 0.014 - (v.co - co).dot(nb))
    knee_z = (joints["joint-l-knee"].z + joints["joint-l-upper-leg"].z) * 0.5 - 0.06
    waist_z = joints["joint-l-upper-leg"].z + 0.16
    tear(rags, knee_z, 3, 0.55, top=waist_z)
    rag_uv(rags)
    # 줄이기(몸만 — 눈·누더기는 작다)
    H._decimate(body, DECIMATE)
    # 굽혀서 무게 옮기고 펴기
    pose_to_mh(arm, joints)
    pts, ws = posed_reference(ref_body, arm)
    bpy.data.objects.remove(ref_body)
    for o in (body, eyes, rags):
        w = transfer_weights(o, pts, ws)
        if o is eyes:
            w = [{"Head": 1.0} for _ in w]
        unpose(o, arm, w)
        H._skin(o, arm, w)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    # 가슴 룬 결정: 옛 자리(앞 -y)를 새 몸 가슴 표면으로 옮긴다
    surf = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        surf.insert(v.co, v.index)
    surf.balance()
    shards = []
    for (x, y, z), ln, r, d in G.SHARDS:
        # 같은 높이·옆자리에서 앞(또는 등) 표면까지 — 가까운 몸 꼭짓점의 y로 맞춤
        co, _i, _d = surf.find(Vector((x, y, z)))
        shards.append(((x, co.y + (-0.01 if y < 0 else 0.01), z), ln * 0.75, r * 0.8, d))   # 앙상한 몸에 맞게 작게
    G.SHARDS[:] = shards
    G.build_shards(arm)
    H._join_skinned(arm, 1.0)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"감염자(실사 원본) 조립: 삼각형 약 {tris}")
    if a.preview:
        preview(a.preview, arm)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def preview(folder: str, arm) -> None:
    """확인 그림(워크벤치): 쉬는 자세 앞·옆 + 팔 올리고 무릎 굽힌 자세(무게가 제대로 옮겨졌는지)."""
    os.makedirs(folder, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL"
    sc.render.resolution_x, sc.render.resolution_y = 600, 800
    cam = bpy.data.objects.new("PCam", bpy.data.cameras.new("PCam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.1
    for m in bpy.data.materials:
        m.diffuse_color = {"ghoul_skin": (0.55, 0.5, 0.47, 1), "ghoul_rags": (0.3, 0.26, 0.2, 1),
                           "ghoul_eyes": (1, 0.5, 0.2, 1), "ghoul_rune": (1, 0.6, 0.2, 1),
                           "raider_skin": (0.62, 0.47, 0.4, 1), "raider_cloth": (0.22, 0.19, 0.16, 1),
                           "raider_leather": (0.3, 0.2, 0.13, 1), "raider_eyes": (0.1, 0.1, 0.1, 1),
                           "hero_skin": (0.66, 0.51, 0.43, 1), "npc_cloth_mh": (0.52, 0.47, 0.4, 1),
                           "camp_leather": (0.3, 0.2, 0.13, 1), "camp_coat": (0.34, 0.25, 0.17, 1), "hero_hair": (0.28, 0.2, 0.14, 1), "camp_eyes": (0.1, 0.1, 0.1, 1),
                           "hero_mh_skin": (0.66, 0.51, 0.43, 1), "hero_mh_eyes": (0.1, 0.1, 0.1, 1),
                           "hero_mh_hair": (0.12, 0.09, 0.07, 1), "hero_tunic": (0.3, 0.3, 0.28, 1),
                           "hero_trousers": (0.15, 0.14, 0.13, 1), "hero_leather": (0.32, 0.22, 0.14, 1),
                           "hero_strap": (0.13, 0.1, 0.08, 1), "hero_cowl": (0.36, 0.27, 0.19, 1),
                           "hero_cloak": (0.2, 0.19, 0.18, 1), "hero_iron": (0.45, 0.46, 0.48, 1)}.get(m.name.split(".")[0], (0.5, 0.5, 0.5, 1))

    def shot(name: str, yaw: float) -> None:
        d = Vector((math.sin(yaw), -math.cos(yaw), 0.0))
        cam.location = Vector((0, 0, 0.95)) + d * 4.0
        cam.rotation_euler = (math.radians(90), 0, yaw)
        sc.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)

    shot("rest_front", 0.0)
    shot("rest_side", math.radians(90))
    pb = arm.pose.bones
    pb["upperarm_l"].rotation_mode = "XYZ"
    pb["upperarm_l"].rotation_euler = (0, 0, math.radians(-60))
    pb["lowerarm_r"].rotation_mode = "XYZ"
    pb["lowerarm_r"].rotation_euler = (0, 0, math.radians(70))
    pb["thigh_l"].rotation_mode = "XYZ"
    pb["thigh_l"].rotation_euler = (math.radians(-50), 0, 0)
    pb["calf_l"].rotation_mode = "XYZ"
    pb["calf_l"].rotation_euler = (math.radians(70), 0, 0)
    pb["spine_02"].rotation_mode = "XYZ"
    pb["spine_02"].rotation_euler = (math.radians(20), 0, 0)
    bpy.context.view_layer.update()
    shot("posed_front", math.radians(25))
    for p in pb:
        p.matrix_basis = Matrix.Identity(4)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mh", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    build(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
