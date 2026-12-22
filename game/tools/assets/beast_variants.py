"""짐승 뼈대(Mesh2Motion 여우, CC0) 변형 몸 넷(g1.3.129) — 뼈대·뼈 이름·쉬는 자세는 그대로 두고 살만 고친다.

  hound            잿빛 들개(들판 들개 무리): 마른 몸통·말려 들어간 배·찢긴 귀·등뼈 따라 뼈 돌기
  chain_hound      사슬 사냥개(사슬 약탈단): 굵은 목·가시 쇠 목줄 + 늘어진 사슬·가슴 가죽 띠·쇠 입마개
  beast_alpha      밤짐승 우두머리(정예·네임드): 두꺼운 몸·목 + 목덜미에서 어깨까지 겹친 뼈판 갈기
  crystal_predator 결정 포식자(보스, 균열 rift_02): 두꺼운 몸 + 등줄기·어깨·머리·꼬리에 흰 청빛 결정 갑주

움직임은 원래 짐승 동작 묶음(beast/anim_*.glb)을 그대로 쓴다 → 뼈 길이는 바꾸지 않는다(동작 트랙에 위치가 들어 있다).
살 모양은 정점이 가장 많이 따르는 뼈로 갈라 그 뼈 축에서 옆·아래로 늘이거나 줄인다. 한 번 나눠(Subdivision) 매끈하게.
털 재질 이름 fur_<변형>(게임에서 짐승 털 질감 + 변형별 색 — character_model.BEAST_FUR_TINT), 덧붙인 것은
beast_iron·beast_leather·beast_bone·crystal_pale(게임 재질로 바뀜).

  /tmp/bpyenv/bin/python -I beast_variants.py --src game/assets/characters/beast/beast.glb --out game/assets/characters/beast
"""
import argparse
import math
import os
import random
import sys

import bpy  # noqa: F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ghoul_assemble as G  # noqa: E402
import hero_assemble as H  # noqa: E402
import mh_foes as F  # noqa: E402

TORSO = {"hips", "spine_1", "spine_2", "chest", "chest_tip", "spine_3", "stomach", "stomach_tip",
         "back_leg_pelvis_l", "back_leg_pelvis_r", "front_leg_shoulder_l", "front_leg_shoulder_r"}
NECK = {"spine_4", "spine_5"}
HEAD = {"head", "nose", "head_tip", "mouth", "mouth_tip"}

# 변형별 살 모양: (몸통 옆 배율, 몸통 위아래 배율, 배 올림 m, 목 굵기, 머리 배율)
SHAPE = {
    "hound": (0.8, 0.9, 0.06, 0.92, 1.0),
    "chain_hound": (1.08, 1.04, 0.0, 1.25, 1.08),
    "beast_alpha": (1.28, 1.16, -0.03, 1.32, 1.12),
    "crystal_predator": (1.22, 1.14, -0.02, 1.3, 1.1),
}


def _load(src: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Fox"))
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o is not body:
            bpy.data.objects.remove(o)
    return arm, body


def _bone(arm, name: str) -> tuple[Vector, Vector]:
    b = arm.data.bones[name]
    return arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local


def _top_bone(body, v) -> str:
    best, bw = "", -1.0
    for g in v.groups:
        if g.weight > bw:
            best, bw = body.vertex_groups[g.group].name, g.weight
    return best


def _reshape(arm, body, variant: str) -> None:
    """몸통·목·머리 살을 뼈 축 둘레로 늘이고 줄인다(정점 좌표 = 메시 공간, 여우는 원점·단위 행렬)."""
    sx, sz, belly, neck, head = SHAPE[variant]
    mw = body.matrix_world
    inv = mw.inverted()
    spine_z = {}
    for n in ("hips", "spine_1", "spine_2", "spine_3", "spine_4", "spine_5"):
        a, b = _bone(arm, n)
        spine_z[n] = (a, b)
    hh, _ = _bone(arm, "head")

    def axis_z(y: float) -> float:
        # 몸 앞뒤(y)에서 등줄기 높이 — 뼈 머리점을 이은 꺾은선
        pts = sorted([(p.y, p.z) for a, b in spine_z.values() for p in (a, b)])
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            if y0 <= y <= y1 and y1 > y0:
                return z0 + (z1 - z0) * (y - y0) / (y1 - y0)
        return pts[0][1] if y < pts[0][0] else pts[-1][1]

    for v in body.data.vertices:
        bn = _top_bone(body, v)
        w = mw @ v.co
        if bn in TORSO:
            cz = axis_z(w.y) - 0.12   # 몸통 가운데 = 등줄기보다 조금 아래
            nz = cz + (w.z - cz) * sz
            if w.z < cz:   # 배 쪽만 올림(말라 들어간 배)
                nz += belly * min(1.0, (cz - w.z) / 0.25)
            w = Vector((w.x * sx, w.y, nz))
        elif bn in NECK:
            cz = axis_z(w.y) - 0.06
            w = Vector((w.x * neck, w.y, cz + (w.z - cz) * neck))
        elif bn in HEAD:
            w = hh + (w - hh) * head
        v.co = inv @ w


def _tear_ear(body, side: str) -> None:
    for v in body.data.vertices:
        if _top_bone(body, v) in (f"ear_tip_{side}", f"ear_2_{side}"):
            v.co.z -= 0.08 if _top_bone(body, v) == f"ear_tip_{side}" else 0.02


def _smooth(body) -> None:
    m = body.modifiers.new("Sub", "SUBSURF")
    m.levels = 1
    m.render_levels = 1
    m.uv_smooth = "NONE"   # UV를 매끈하게 하면 털 질감의 다른 조각(배·다리 얼룩)이 번져 들어왔다
    # 뼈대 수정자보다 먼저 오게
    while body.modifiers[0].name != "Sub":
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.modifier_move_up(modifier="Sub")
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier="Sub")
    for p in body.data.polygons:
        p.use_smooth = True


def _skinned(name: str, bm, mats: list[str], arm, bone: str):
    o = H._new_object(name, bm, mats, arm)
    for p in o.data.polygons:
        p.use_smooth = False
    F._box_uv(o, 3.0)
    H._skin(o, arm, [{bone: 1.0}] * len(o.data.vertices))
    return o


def _ring(bm, c: Vector, axis: Vector, r, w: float, thick: float, seg: int = 14, mat: int = 0) -> list:
    """몸 둘레 띠(목줄·가죽 띠): 축(몸 앞뒤 방향) 둘레 타원 r = (옆, 위아래), 폭 w, 두께 thick. 바깥 방향 목록을 돌려준다."""
    rx, rz = r if isinstance(r, tuple) else (r, r)
    a = axis.normalized()
    pitch = math.atan2(a.z, -a.y)   # 앞(-y)에서 위로 든 각
    rot = Matrix.Rotation(pitch, 3, "X")
    rings = []
    for k_out, zz in ((0.0, -w / 2), (0.0, w / 2), (thick, w / 2), (thick, -w / 2)):
        rings.append([bm.verts.new(c + rot @ Vector((math.cos(t) * (rx + k_out), zz, math.sin(t) * (rz + k_out))))
                      for t in (math.tau * k / seg for k in range(seg))])
    for ra, rb in zip(rings, rings[1:] + rings[:1]):
        for k in range(seg):
            f = bm.faces.new((ra[k], ra[(k + 1) % seg], rb[(k + 1) % seg], rb[k]))
            f.material_index = mat
    return [rot @ Vector((math.cos(t), 0, math.sin(t))) for t in (math.tau * k / seg for k in range(seg))]


def _girth(body, bones: set[str], y: float, band: float = 0.08) -> tuple[Vector, float]:
    """몸 앞뒤 y 둘레 단면의 가운데·반지름(덧붙일 띠 크기)."""
    pts = [body.matrix_world @ v.co for v in body.data.vertices if abs((body.matrix_world @ v.co).y - y) < band
           and _top_bone(body, v) in bones]
    if not pts:
        return Vector((0, y, 1.0)), (0.2, 0.2)
    c = sum(pts, Vector()) / len(pts)
    xs = sorted(abs(p.x) for p in pts)
    zs = sorted(abs(p.z - c.z) for p in pts)
    # 몸 단면은 위아래로 긴 타원 → (옆 반지름, 위아래 반지름). 가장 먼 정점(털 끝)이 아니라 대부분이 닿는 값
    return Vector((0.0, y, c.z)), (xs[int(len(xs) * 0.85)], zs[int(len(zs) * 0.85)])


def _spine_point(arm, name: str, t: float) -> Vector:
    a, b = _bone(arm, name)
    return a.lerp(b, t)


def _top_at(body, y: float, band: float = 0.06) -> float:
    zs = [(body.matrix_world @ v.co).z for v in body.data.vertices if abs((body.matrix_world @ v.co).y - y) < band
          and abs((body.matrix_world @ v.co).x) < 0.08]
    return max(zs) if zs else 1.1


# ------------------------------------------------------------------ 변형별 덧붙임

def extras_hound(arm, body) -> None:
    """등뼈 따라 짧은 뼈 돌기 7개(털이 빠진 자리) + 갈비 자국 띠(옆구리 뼈색 가는 줄)."""
    rng = random.Random(7)
    for i, (bn, t) in enumerate((("spine_1", 0.2), ("spine_1", 0.6), ("spine_2", 0.5), ("spine_3", 0.3), ("spine_3", 0.8),
                                 ("spine_4", 0.4), ("hips", 0.5))):
        p = _spine_point(arm, bn, t)
        z = _top_at(body, p.y)
        bm = bmesh.new()
        G._shard(bm, Vector((0, p.y, z - 0.015)), 0.07 + rng.uniform(0, 0.04), 0.018, Vector((0, 0.5, 1.0)), rng)
        _skinned(f"Hound_Spur_{i}", bm, ["beast_bone"], arm, bn)
    for side in (1, -1):
        bm = bmesh.new()
        for k in range(4):
            y = -0.05 - k * 0.09
            c, r = _girth(body, TORSO, y)
            for t in (0.35, 0.55):
                a = math.radians(-20 - t * 60)
                p = c + Vector((math.cos(a) * r[0] * side * 0.98, 0, math.sin(a) * r[1] * 0.98))
                F._box(bm, p, Vector((0.006, 0.012, 0.05)), Matrix.Rotation(-a * side, 3, "Y"), 0)
        _skinned(f"Hound_Ribs_{side}", bm, ["beast_bone"], arm, "spine_2")


def extras_chain_hound(arm, body) -> None:
    # 가시 쇠 목줄(spine_5 둘레) + 앞으로 솟은 가시 8개 + 늘어진 사슬
    p = _spine_point(arm, "spine_4", 0.6)
    c, r = _girth(body, NECK, p.y, 0.04)
    bm = bmesh.new()
    a0, a1 = _bone(arm, "spine_4")
    dirs = _ring(bm, c, a1 - a0, (r[0] * 1.02, r[1] * 1.02), 0.08, 0.03, 16, 0)
    rng = random.Random(3)
    for k, d in enumerate(dirs):
        if k % 2 == 0 and d.z > -0.6:
            G._shard(bm, c + Vector((d.x * r[0], d.y, d.z * r[1])) + d * 0.02, 0.11, 0.02, d, rng)
    F._chain(bm, [c + Vector((0, 0, -r[1] - 0.02)), c + Vector((0.02, 0.12, -r[1] - 0.22)), c + Vector((0.05, 0.3, -r[1] - 0.3))],
             0.07, 0.012, 0)
    _skinned("Chain_Collar", bm, ["beast_iron"], arm, "spine_4")
    # 가슴 가죽 띠(chest 둘레) + 등 쇠판
    p = _spine_point(arm, "spine_2", 0.8)
    c, r = _girth(body, TORSO, p.y, 0.06)
    bm = bmesh.new()
    _ring(bm, c, Vector((0, -1, 0)), (r[0] * 1.02, r[1] * 1.02), 0.1, 0.018, 16, 0)
    F._box(bm, Vector((0, p.y, c.z + r[1] + 0.02)), Vector((0.1, 0.12, 0.018)), Matrix.Identity(3), 1, 0.006)
    _skinned("Chain_Harness", bm, ["beast_leather", "beast_iron"], arm, "spine_2")
    # 쇠 입마개: 주둥이 둘레 띠 둘 + 위아래 살
    n0, n1 = _bone(arm, "nose")
    h0, _ = _bone(arm, "head")
    bm = bmesh.new()
    for t in (0.35, 0.8):
        q = h0.lerp(n1, t)
        cc, rr = _girth(body, HEAD, q.y, 0.04)
        _ring(bm, cc, n1 - h0, (rr[0] * 1.05, rr[1] * 1.05), 0.025, 0.012, 12, 0)
    for x in (-0.05, 0.05):
        F._box(bm, (h0.lerp(n1, 0.57)) + Vector((x, 0, 0.06)), Vector((0.008, 0.16, 0.008)), Matrix.Identity(3), 0)
    _skinned("Chain_Muzzle", bm, ["beast_iron"], arm, "head")


def _bone_plate(bm, c: Vector, w: float, ln: float, up: Vector, back: Vector, mat: int, rng) -> None:
    """뼈판 하나: 뒤로 휜 납작한 쐐기(앞 두껍고 끝 얇음)."""
    side = back.cross(up).normalized()
    pts = []
    for k in range(4):
        t = k / 3
        cen = c + back * ln * t + up * (0.05 * math.sin(t * math.pi) + 0.03 * t)
        hw = w * (1 - 0.75 * t)
        th = 0.025 * (1 - 0.6 * t)
        pts.append([bm.verts.new(cen + side * hw), bm.verts.new(cen + up * th), bm.verts.new(cen - side * hw),
                    bm.verts.new(cen - up * th * 0.3)])
    for a, b in zip(pts, pts[1:]):
        for k in range(4):
            f = bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
            f.material_index = mat
    f = bm.faces.new(list(reversed(pts[0])))
    f.material_index = mat
    f = bm.faces.new(pts[-1])
    f.material_index = mat


def extras_beast_alpha(arm, body) -> None:
    """목덜미 → 등 가운데까지 뒤로 누운 뼈 가시 갈기(세 줄, 앞이 길고 뒤로 짧아짐) + 어깨 뼈판."""
    rng = random.Random(9)
    rows = (("spine_5", 0.7, 0.5), ("spine_5", 0.2, 0.55), ("spine_4", 0.7, 0.5), ("spine_4", 0.2, 0.44),
            ("spine_3", 0.6, 0.38), ("spine_3", 0.1, 0.3), ("spine_2", 0.5, 0.22), ("spine_1", 0.4, 0.16))
    for i, (bn, t, ln) in enumerate(rows):
        p = _spine_point(arm, bn, t)
        z = _top_at(body, p.y)
        bm = bmesh.new()
        G._shard(bm, Vector((0, p.y, z - 0.02)), ln, ln * 0.13, Vector((0, 1.0, 0.75)), rng)
        for sx in (1, -1):
            G._shard(bm, Vector((0.07 * sx, p.y + 0.02, z - 0.05)), ln * 0.7, ln * 0.1,
                     Vector((0.55 * sx, 1.0, 0.5)), rng)
        _skinned(f"Alpha_Mane_{i}", bm, ["beast_bone"], arm, bn)
    for side, sx in (("l", 1), ("r", -1)):
        a, b = _bone(arm, f"front_leg_shoulder_{side}")
        p = a.lerp(b, 0.45)
        bm = bmesh.new()
        _bone_plate(bm, p + Vector((0.11 * sx, 0, 0.02)), 0.12, 0.3, Vector((sx, 0, 0.6)).normalized(),
                    Vector((0, 1, -0.4)).normalized(), 0, rng)
        _skinned(f"Alpha_Shoulder_{side}", bm, ["beast_bone"], arm, f"front_leg_shoulder_{side}")


def extras_crystal_predator(arm, body) -> None:
    """등줄기 결정 갑주(큰 결정 11개, 앞 → 뒤로 작아짐) + 어깨 결정 무리 + 머리 관 + 꼬리 끝 결정."""
    rng = random.Random(21)
    spine = (("spine_5", 0.4, 0.46), ("spine_4", 0.5, 0.56), ("spine_3", 0.5, 0.62), ("spine_2", 0.3, 0.5),
             ("spine_1", 0.2, 0.44), ("spine_1", 0.7, 0.38), ("hips", 0.4, 0.3))
    for i, (bn, t, ln) in enumerate(spine):
        p = _spine_point(arm, bn, t)
        z = _top_at(body, p.y)
        bm = bmesh.new()
        G._shard(bm, Vector((0, p.y, z - 0.02)), ln, ln * 0.16, Vector((0, 0.55, 1.0)), rng)
        for sx in (1, -1):
            G._shard(bm, Vector((0.07 * sx, p.y + 0.03, z - 0.04)), ln * 0.6, ln * 0.11,
                     Vector((0.8 * sx, 0.5, 0.8)), rng)
        _skinned(f"Pred_Spine_{i}", bm, ["crystal_pale"], arm, bn)
    for side, sx in (("l", 1), ("r", -1)):
        a, b = _bone(arm, f"front_leg_shoulder_{side}")
        p = a.lerp(b, 0.3)
        bm = bmesh.new()
        for k in range(4):
            G._shard(bm, p + Vector((0.12 * sx, rng.uniform(-0.06, 0.06), 0.04)), 0.22 + rng.uniform(0, 0.12),
                     0.04, Vector((sx * rng.uniform(0.6, 1.2), rng.uniform(-0.2, 0.5), rng.uniform(0.3, 0.9))), rng)
        _skinned(f"Pred_Shoulder_{side}", bm, ["crystal_pale"], arm, f"front_leg_shoulder_{side}")
    h0, h1 = _bone(arm, "head")
    zt = _top_at(body, h0.y - 0.08, 0.06)
    bm = bmesh.new()
    for sx in (1, -1):
        G._shard(bm, Vector((0.08 * sx, h0.y - 0.05, zt - 0.02)), 0.34, 0.035, Vector((0.35 * sx, 0.9, 0.55)), rng)
    G._shard(bm, Vector((0, h0.y - 0.12, zt - 0.02)), 0.2, 0.03, Vector((0, 0.6, 1.0)), rng)
    _skinned("Pred_Crown", bm, ["crystal_pale"], arm, "head")
    for bn in ("tail_3", "tail_4"):
        p = _spine_point(arm, bn, 0.5)
        bm = bmesh.new()
        G._shard(bm, p + Vector((0, 0, 0.04)), 0.22, 0.035, Vector((0, 0.7, 1.0)), rng)
        _skinned(f"Pred_Tail_{bn}", bm, ["crystal_pale"], arm, bn)


EXTRAS = {"hound": extras_hound, "chain_hound": extras_chain_hound, "beast_alpha": extras_beast_alpha,
          "crystal_predator": extras_crystal_predator}


def build(src: str, out_dir: str, variant: str) -> None:
    arm, body = _load(src)
    _reshape(arm, body, variant)
    if variant == "hound":
        _tear_ear(body, "l")
    _smooth(body)
    for slot in body.material_slots:
        slot.material = H._material(f"fur_{variant}")
    EXTRAS[variant](arm, body)
    path = os.path.join(out_dir, variant + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print(f"씀 {path} · 삼각형 {tris}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    for v in (a.only.split(",") if a.only else EXTRAS):
        build(a.src, a.out, v)


if __name__ == "__main__":
    main()
