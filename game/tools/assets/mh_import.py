"""메타휴먼(언리얼에서 꺼낸 FBX)을 우리 뼈대에 입혀 Godot용 glb로 — Blender(bpy)로 실행.

  python -I mh_import.py --src <mh_export 꺼낸 캐릭터 폴더 또는 fbx/glb 파일들> --ref hero_m.glb --out hero_mh_body.glb
         [--head-lod 1] [--body-lod 1] [--manifest manifest.json]

왜 이렇게 하나(12-21):
- 우리 동작(hero_m.glb 61개)은 뼈 53개 '회전'과 pelvis '위치'만 움직인다. 회전은 쉬는 자세 기준이 아니라 그 뼈의
  국소 회전 그대로라, 새 몸의 뼈 '쉬는 국소 회전'이 우리 것과 같아야 동작이 맞는다. 뼈 길이(관절 위치)는 달라도 된다.
- 그래서 메타휴먼 몸을 우리 T자세로 굽혀(팔다리 방향만 맞춤) 쉬는 자세로 굳히고, 우리 뼈대를 그대로 복사해
  관절 위치만 메타휴먼 관절로 옮긴다(방향·비틂은 그대로 → 회전 같음).
- 크기는 골반 높이를 우리와 같게 맞춘다(pelvis 위치 트랙이 우리 높이로 적혀 있어 발이 뜨거나 빠지지 않게).
- 메타휴먼 뼈(얼굴 수백 개·비틂·보조·척추 5개)는 무게를 우리 뼈로 합친다: 같은 이름이 있으면 그 뼈, 없으면 가장 가까운 조상.
  척추는 골반~목 사이 높이 비율로 짝짓는다(메타휴먼 spine_01~05 → 우리 spine_01~03).
- 안 쓰는 얼굴 조각(침·눈물막·눈 가장자리·연골)은 지운다 — 언리얼 전용 셰이더용이라 Godot에선 뿌연 막으로 보인다.
- 머리카락 카드(스태틱 메시)는 Head 뼈에 통째로 붙인다.
옷은 여기서 안 입힌다(hero_mh.py 옷 짓기가 이 몸 위에서 돈다 — 다음 단계).
"""
from __future__ import annotations

import argparse
import glob
import json
import math
import os
import sys

import bpy  # noqa: I001 — bpy를 bmesh보다 먼저
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

DROP_MATS = ("saliva", "eyeshell", "eyeedge", "cartilage", "eye_occlusion", "tearline", "lacrimal")
# 팔다리: (우리 뼈, 그 뼈가 가리키는 다음 관절 뼈) — 이 방향을 우리 T자세에 맞춰 굽힌다
LIMB_CHAINS = [("clavicle", "upperarm"), ("upperarm", "lowerarm"), ("lowerarm", "hand"), ("hand", "middle_01"),
               ("thigh", "calf"), ("calf", "foot"), ("foot", "ball")]
FINGERS = ("thumb", "index", "middle", "ring", "pinky")


def log(*a) -> None:
    print("[mh_import]", *a, flush=True)


def import_any(path: str) -> list:
    before = set(bpy.data.objects)
    if path.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path, use_anim=False, ignore_leaf_bones=True,
                                 automatic_bone_orientation=False, use_image_search=False)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def lod_of(name: str) -> int:
    n = name.lower()
    i = n.rfind("lod")
    if i < 0:
        return -1
    d = ""
    for ch in n[i + 3:].lstrip("_"):
        if ch.isdigit():
            d += ch
        else:
            break
    return int(d) if d else -1


def keep_lods(objs: list, head_lod: int, body_lod: int) -> list:
    """FBX LOD 묶음에서 부위마다 한 LOD만 남긴다(이름에 face/head → head_lod, 그 밖 → body_lod)."""
    meshes = [o for o in objs if o.type == "MESH"]
    lods = {lod_of(o.name) for o in meshes}
    if lods <= {-1}:
        return objs
    out = []
    for o in objs:
        if o.type != "MESH":
            out.append(o)
            continue
        want = head_lod if any(k in o.name.lower() for k in ("face", "head")) else body_lod
        lv = lod_of(o.name)
        if lv in (-1, want):
            out.append(o)
        else:
            bpy.data.objects.remove(o)
    return out


def world_head(arm, bone: str) -> Vector:
    return arm.matrix_world @ arm.pose.bones[bone].head


def find_bone(arm, name: str) -> str | None:
    low = {b.name.lower(): b.name for b in arm.data.bones}
    return low.get(name.lower())


def ancestors(arm, name: str):
    b = arm.data.bones.get(name)
    while b is not None:
        yield b.name
        b = b.parent


def spine_map(mh, our) -> tuple[dict[str, Vector], dict[str, str]]:
    """메타휴먼 척추(골반→목 사슬)를 높이 비율로 우리 spine_01~03에 짝짓는다.
    돌려줌: 우리 척추 뼈 → 메타휴먼 사슬 위 점, 메타휴먼 척추 뼈 → 무게를 넘길 우리 뼈."""
    our_sp = [n for n in ("spine_01", "spine_02", "spine_03") if n in our.data.bones]
    o_p, o_n = world_head(our, "pelvis"), world_head(our, "neck_01")
    fr = {n: (world_head(our, n).z - o_p.z) / max(1e-6, o_n.z - o_p.z) for n in our_sp}
    chain = [find_bone(mh, "pelvis")]
    k = 1
    while find_bone(mh, f"spine_{k:02d}"):
        chain.append(find_bone(mh, f"spine_{k:02d}"))
        k += 1
    chain.append(find_bone(mh, "neck_01"))
    pts = [world_head(mh, c) for c in chain]
    z0, z1 = pts[0].z, pts[-1].z
    fz = [(p.z - z0) / max(1e-6, z1 - z0) for p in pts]

    def at(f: float) -> Vector:
        for i in range(len(pts) - 1):
            if fz[i] <= f <= fz[i + 1]:
                t = (f - fz[i]) / max(1e-6, fz[i + 1] - fz[i])
                return pts[i].lerp(pts[i + 1], t)
        return pts[-1].copy()

    targets = {n: at(fr[n]) for n in our_sp}
    weights = {}
    for c, f in zip(chain[1:-1], fz[1:-1]):
        # 그 뼈 마디 가운데 높이가 우리 어느 척추 구간에 드나
        best = max((n for n in our_sp if fr[n] <= f + 1e-6), key=lambda n: fr[n], default=our_sp[0])
        weights[c] = best
    return targets, weights


def bone_target_map(mh, our) -> dict[str, str]:
    """메타휴먼 뼈 이름 → 무게를 받을 우리 뼈 이름."""
    ours = {b.name.lower(): b.name for b in our.data.bones}
    _t, sp_w = spine_map(mh, our)
    out = {}
    for b in mh.data.bones:
        if b.name in sp_w:
            out[b.name] = sp_w[b.name]
            continue
        for a in ancestors(mh, b.name):
            if a in sp_w:
                out[b.name] = sp_w[a]
                break
            if a.lower() in ours:
                out[b.name] = ours[a.lower()]
                break
        else:
            out[b.name] = "pelvis"
    return out


def collapse_groups(o, mapping: dict[str, str]) -> None:
    """메시의 꼭짓점 무게를 우리 뼈 이름으로 합친다(같은 대상끼리 더함)."""
    names = [g.name for g in o.vertex_groups]
    acc: list[dict[str, float]] = []
    for v in o.data.vertices:
        w: dict[str, float] = {}
        for g in v.groups:
            if g.weight <= 1e-4:
                continue
            t = mapping.get(names[g.group])
            if t is None:
                continue
            w[t] = w.get(t, 0.0) + g.weight
        acc.append(w)
    for g in list(o.vertex_groups):
        o.vertex_groups.remove(g)
    groups = {}
    for vi, w in enumerate(acc):
        top = sorted(w.items(), key=lambda x: -x[1])[:4]
        s = sum(x for _, x in top) or 1.0
        for b, x in top:
            if b not in groups:
                groups[b] = o.vertex_groups.new(name=b)
            groups[b].add([vi], x / s, "REPLACE")


def drop_unused_faces(o) -> None:
    import bmesh
    kill_slots = {i for i, s in enumerate(o.material_slots)
                  if s.material and any(k in s.material.name.lower() for k in DROP_MATS)}
    if not kill_slots:
        return
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in kill_slots], context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def facing_fix(mh, objs: list) -> None:
    """발끝 방향으로 앞을 재서 우리처럼 -Y가 앞, 골반 x·y = 0이 되게 돌리고 옮긴다."""
    fl, bl = find_bone(mh, "foot_l"), find_bone(mh, "ball_l")
    fwd = world_head(mh, bl) - world_head(mh, fl)
    fwd.z = 0
    ang = math.atan2(fwd.x, -fwd.y)   # fwd를 -Y로
    rot = Matrix.Rotation(ang, 4, "Z")
    for o in objs:
        if o.parent is None:
            o.matrix_world = rot @ o.matrix_world
    bpy.context.view_layer.update()
    p = world_head(mh, find_bone(mh, "pelvis"))
    for o in objs:
        if o.parent is None:
            o.matrix_world = Matrix.Translation((-p.x, -p.y, 0.0)) @ o.matrix_world
    bpy.context.view_layer.update()


def scale_to(mh, our, objs: list) -> float:
    s = world_head(our, "pelvis").z / world_head(mh, find_bone(mh, "pelvis")).z
    for o in objs:
        if o.parent is None:
            o.matrix_world = Matrix.Scale(s, 4) @ o.matrix_world
    bpy.context.view_layer.update()
    return s


def pose_like(mh, our) -> None:
    """메타휴먼 팔다리·손가락 방향을 우리 T자세 방향으로 굽힌다(부모부터)."""
    pairs = []
    for s in ("l", "r"):
        for a, b in LIMB_CHAINS:
            pairs.append((f"{a}_{s}", f"{b}_{s}"))
        for f in FINGERS:
            for i in (1, 2):
                pairs.append((f"{f}_0{i}_{s}", f"{f}_0{i + 1}_{s}"))
    for a, b in pairs:
        ma, mb = find_bone(mh, a), find_bone(mh, b)
        if not (ma and mb and a in our.data.bones and b in our.data.bones):
            continue
        want = (world_head(our, b) - world_head(our, a)).normalized()
        pb = mh.pose.bones[ma]
        bpy.context.view_layer.update()
        cur_dir = (world_head(mh, mb) - world_head(mh, ma)).normalized()
        q = cur_dir.rotation_difference(want)
        h = world_head(mh, ma)
        mw = mh.matrix_world
        # 세계에서 h 둘레로 q만큼 → 뼈대 공간 행렬로
        m_world = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h)
        pb.matrix = mw.inverted() @ m_world @ mw @ pb.matrix
    bpy.context.view_layer.update()


def bake_pose(meshes: list, mh) -> None:
    """굽힌 자세를 메시에 굳히고 뼈대 쉬는 자세로 삼는다."""
    for o in meshes:
        mod = next((m for m in o.modifiers if m.type == "ARMATURE"), None)
        if mod is None:
            continue
        mod.object = mh
        bpy.context.view_layer.objects.active = o
        keep = {g.name: g.index for g in o.vertex_groups}
        bpy.ops.object.modifier_apply(modifier=mod.name)
        assert {g.name: g.index for g in o.vertex_groups} == keep
    bpy.context.view_layer.objects.active = mh
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def fit_skeleton(our, mh) -> None:
    """우리 뼈대의 관절 위치만 메타휴먼(굳힌 자세) 관절로 옮긴다. 방향·비틂(roll)·길이 비율은 그대로."""
    sp_targets, _w = spine_map(mh, our)
    want: dict[str, Vector] = {}
    for b in our.data.bones:
        if b.name in sp_targets:
            want[b.name] = sp_targets[b.name]
            continue
        m = find_bone(mh, b.name)
        if m and b.name not in ("root",):
            want[b.name] = world_head(mh, m)
    inv = our.matrix_world.inverted()
    bpy.context.view_layer.objects.active = our
    bpy.ops.object.mode_set(mode="EDIT")
    eb = our.data.edit_bones
    old = {e.name: (e.head.copy(), e.tail.copy(), e.roll, e.matrix.copy()) for e in eb}

    def place(e) -> None:
        h0, t0, roll, _mx = old[e.name]
        if e.name in want:
            h = inv @ want[e.name]
        elif e.parent is not None:   # 짝 없는 뼈(손끝·발끝 잎, 망토): 부모가 옮긴 만큼 + 부모 길이 비율
            ph0 = old[e.parent.name][0]
            pt0 = old[e.parent.name][1]
            ratio = e.parent.length / max(1e-6, (pt0 - ph0).length)
            h = e.parent.head + (h0 - ph0) * ratio
        else:
            h = h0
        d = (t0 - h0)
        ln = d.length
        kids = [c for c in e.children if c.name in want]
        if len(kids) == 1:   # 길이 = 다음 관절까지(방향은 옛것 그대로)
            ln = max(0.01, (inv @ want[kids[0].name] - h).dot(d.normalized()))
        elif e.parent is not None and e.name not in want:
            ph0, pt0 = old[e.parent.name][0], old[e.parent.name][1]
            ln *= e.parent.length / max(1e-6, (pt0 - ph0).length)
        e.use_connect = False
        e.head = h
        e.tail = h + d.normalized() * ln
        e.roll = roll
        for c in e.children:
            place(c)

    for e in [e for e in eb if e.parent is None]:
        place(e)
    bpy.ops.object.mode_set(mode="OBJECT")
    # 회전이 그대로인지 검사(가장 큰 어긋남)
    worst = 0.0
    for e in our.data.bones:
        r0 = old[e.name][3].to_3x3().normalized()
        r1 = e.matrix_local.to_3x3().normalized()
        worst = max(worst, math.degrees((r0.to_quaternion().rotation_difference(r1.to_quaternion())).angle))
    log(f"우리 뼈대 관절 옮김 — 쉬는 회전 최대 어긋남 {worst:.3f}°")


def rebind(meshes: list, our, mapping: dict[str, str]) -> None:
    for o in meshes:
        collapse_groups(o, mapping)
        for m in list(o.modifiers):
            if m.type == "ARMATURE":
                o.modifiers.remove(m)
        mw = o.matrix_world.copy()
        o.parent = our
        o.matrix_world = mw
        m = o.modifiers.new("Armature", "ARMATURE")
        m.object = our


def attach_cards(cards: list, our) -> None:
    for o in cards:
        for g in list(o.vertex_groups):
            o.vertex_groups.remove(g)
        g = o.vertex_groups.new(name="Head")
        g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        mw = o.matrix_world.copy()
        o.parent = our
        o.matrix_world = mw
        m = o.modifiers.new("Armature", "ARMATURE")
        m.object = our


def apply_manifest_textures(manifest: dict, texdir: str) -> None:
    """매개변수 이름으로 기본색·법선·거칠기 질감을 짐작해 Blender 재질에 꽂는다(glTF로 나감)."""
    mats = {}
    for ch in manifest.get("characters", {}).values():
        mats.update(ch.get("materials", {}))
    for c in manifest.get("cards", []):
        mats.update(c.get("materials", {}))
    for mname, info in mats.items():
        m = bpy.data.materials.get(mname)
        if m is None:
            continue
        tex = {k.lower(): v for k, v in info.get("textures", {}).items() if v}
        pick = {}
        for k, v in tex.items():
            if "normal" in k and "detail" not in k and "wrinkle" not in k:
                pick.setdefault("normal", v)
            elif any(s in k for s in ("basecolor", "albedo", "color_main", "diffuse")) or k in ("color", "base color"):
                pick.setdefault("base", v)
            elif "rough" in k:
                pick.setdefault("rough", v)
        if not pick:
            continue
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        for role, fn in pick.items():
            path = os.path.join(texdir, fn)
            if not os.path.exists(path):
                continue
            img = bpy.data.images.load(path, check_existing=True)
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = img
            if role == "base":
                nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
            elif role == "rough":
                img.colorspace_settings.name = "Non-Color"
                nt.links.new(tn.outputs["Color"], bsdf.inputs["Roughness"])
            elif role == "normal":
                img.colorspace_settings.name = "Non-Color"
                nm = nt.nodes.new("ShaderNodeNormalMap")
                nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
                nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        log("재질", mname, "←", ", ".join(f"{k}:{v}" for k, v in pick.items()))


def build(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ref_objs = import_any(a.ref)
    our = next(o for o in ref_objs if o.type == "ARMATURE")
    for o in [o for o in ref_objs if o is not our]:
        bpy.data.objects.remove(o)
    our.name = "Armature"
    our.animation_data_clear()
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    for pb in our.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()

    files = []
    for s in a.src:
        files += sorted(glob.glob(os.path.join(s, "*.fbx")) + glob.glob(os.path.join(s, "*.glb"))) if os.path.isdir(s) else [s]
    card_files = [f for f in files if "card" in os.path.basename(f).lower()]
    body_files = [f for f in files if f not in card_files]
    mh_objs = []
    for f in body_files:
        mh_objs += import_any(f)
    mh_objs = keep_lods(mh_objs, a.head_lod, a.body_lod)
    arms = [o for o in mh_objs if o.type == "ARMATURE"]
    meshes = [o for o in mh_objs if o.type == "MESH" and o.vertex_groups]
    # 몸 뼈대 = 뼈 수가 가장 적은 것(얼굴 뼈대는 몸 뼈 + 얼굴 뼈 수백 개)
    mh = min(arms, key=lambda o: len(o.data.bones)) if len(arms) > 1 else arms[0]
    log("메타휴먼 뼈대", mh.name, len(mh.data.bones), "뼈 · 메시", [o.name for o in meshes])
    cards = []
    for f in card_files:
        cards += [o for o in import_any(f) if o.type == "MESH"]
    roots = [o for o in mh_objs + cards if o.parent is None]
    s = scale_to(mh, our, roots)
    facing_fix(mh, roots)
    log(f"크기 ×{s:.4f}(골반 높이 맞춤)")
    # 얼굴 뼈대에만 있는 뼈 무게 → 몸 뼈대에 있는 조상으로 먼저 접고, 모든 메시를 몸 뼈대에 묶는다
    mh_names = {b.name for b in mh.data.bones}
    for o in meshes:
        drop_unused_faces(o)
        src_arm = next((m.object for m in o.modifiers if m.type == "ARMATURE" and m.object), None)
        if src_arm is not None and src_arm is not mh:
            fold = {}
            for b in src_arm.data.bones:
                fold[b.name] = next((x for x in ancestors(src_arm, b.name) if x in mh_names), find_bone(mh, "head"))
            collapse_groups(o, fold)
            next(m for m in o.modifiers if m.type == "ARMATURE").object = mh
    pose_like(mh, our)
    bake_pose(meshes, mh)
    for c in cards:   # 카드도 같은 머리 자리(머리·목은 굽히지 않았다)
        pass
    mapping = bone_target_map(mh, our)
    fit_skeleton(our, mh)
    rebind(meshes, our, mapping)
    attach_cards(cards, our)
    for o in [o for o in bpy.data.objects if o.type == "ARMATURE" and o is not our]:
        bpy.data.objects.remove(o)
    for o in [o for o in bpy.data.objects if o.type == "EMPTY"]:
        bpy.data.objects.remove(o)
    if a.manifest and os.path.exists(a.manifest):
        with open(a.manifest, encoding="utf-8") as f:
            man = json.load(f)
        apply_manifest_textures(man, a.texdir or os.path.join(os.path.dirname(a.manifest), "tex"))
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    log(f"삼각형 {tris} · 메시 {len([o for o in bpy.data.objects if o.type == 'MESH'])}")
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_materials="EXPORT",
                              export_image_format="AUTO" if a.manifest else "NONE",
                              export_cameras=False, export_lights=False)
    log("씀", a.out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", nargs="+", required=True)
    ap.add_argument("--ref", required=True, help="우리 뼈대가 든 glb(hero_m.glb)")
    ap.add_argument("--out", required=True)
    ap.add_argument("--head-lod", type=int, default=1)
    ap.add_argument("--body-lod", type=int, default=1)
    ap.add_argument("--manifest", default="")
    ap.add_argument("--texdir", default="")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    build(ap.parse_args(argv))


if __name__ == "__main__":
    main()
