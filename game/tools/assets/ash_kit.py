"""재로 굳은 시체(g1.3.39) — ruins_kit.py가 불러 같은 방식(Blender, 재질 이름만)으로 짓는다.

세계관(바이블 2·아트 규칙 '몬스터는 피 대신 돌·가루·결정으로 굳거나 부서진다'): 룬을 빼앗긴 사람은 그 자리에서 잿빛 돌가루로
굳는다. 먼저 내려간 순례자·병사가 쓰러진 자세 그대로 재가 되어 길가·폐허에 남아 있다(성훈 님 12-16 10:22 요청).
피·살점은 그리지 않는다(고어 금지) — 얼굴 없는 매끈한 사람 모양(폼페이 석고상처럼) + 금 간 재 껍질 + 밑에 흘러내린 재 더미.

몸 모양: Quaternius Universal Animation Library 1(CC0)의 마네킹을 그 라이브러리 동작의 한 순간 자세로 굳혀(뼈대 변형을 메시에
적용) 쓴다. 마네킹은 얼굴·옷이 없는 매끈한 몸이라 '재가 된 사람'에 그대로 맞는다.
- ash_lying_a: 등을 대고 쓰러짐(Death01 끝) · ash_lying_b: 엎어져 쓰러짐(Death02 끝)
- ash_kneel: 웅크려 무릎 꿇은 채 굳음(Crouch_Idle_Loop) · ash_crawl: 엎드려 손을 뻗은 채(Crawl_Idle_Loop)
- ash_huddle: 땅에 앉아 웅크린 채(GroundSit_Idle_Loop)
재질: ash_body(굳은 재 껍질) · ash_pile(흘러내린 재) · rune_faint(가슴 금 사이 꺼져 가는 불씨 — 희미하게 빛남). 앞 = -y.
"""
from __future__ import annotations

import math
import os
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
import bpy  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

R = None          # ruins_kit 모듈
UAL1 = ""         # UAL1.glb 경로
_src: dict = {}   # 한 번만 불러 둔 마네킹 {arm, mesh}

POSES = {   # 이름 → (동작 이름, 동작 길이 중 위치 0~1, 몸 아래 재 더미 반지름 x, y)
    "ash_lying_a": ("Death01", 1.0, 0.95, 0.5),
    "ash_lying_b": ("Death02", 1.0, 0.95, 0.5),
    "ash_kneel": ("Crouch_Idle_Loop", 0.0, 0.55, 0.5),
    "ash_crawl": ("Crawl_Idle_Loop", 0.0, 0.9, 0.45),
    "ash_huddle": ("GroundSit_Idle_Loop", 0.0, 0.58, 0.58),
}


def _load_mannequin() -> None:
    if _src:
        return
    objs = R._import(UAL1)
    arm = next(o for o in objs if o.type == "ARMATURE")
    mesh = next(o for o in objs if o.type == "MESH" and o.name.startswith("Mannequin"))
    _src["arm"], _src["mesh"], _src["objs"] = arm, mesh, objs
    for ob in objs:   # 미리보기·내보내기에 끼지 않게
        ob.hide_render = True


def _posed_mesh(action_name: str, at: float):
    """마네킹을 동작 한 순간 자세로 굳힌 메시(세계 좌표) — bmesh로 돌려준다."""
    _load_mannequin()
    arm, mesh = _src["arm"], _src["mesh"]
    act = next(a for a in bpy.data.actions if a.name == action_name or a.name.startswith(action_name + "_")
               or a.name.startswith(action_name + "."))
    if arm.animation_data is None:
        arm.animation_data_create()
    # 가져올 때 만든 NLA 줄이 함께 섞이지 않게 끈다
    for tr in arm.animation_data.nla_tracks:
        tr.mute = True
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    sc = bpy.context.scene
    sc.frame_set(int(round(f0 + (f1 - f0) * at)))
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    me.transform(mesh.matrix_world)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    return bm


def _apply_mod(o, kind: str, **kw) -> None:
    mod = o.modifiers.new("m", kind)
    for k, v in kw.items():
        setattr(mod, k, v)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    o.modifiers.remove(mod)
    old = o.data
    o.data = me
    bpy.data.meshes.remove(old)


def _decimate(o, target_tris: int) -> None:
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if tris <= target_tris:
        return
    mod = o.modifiers.new("dec", "DECIMATE")
    mod.ratio = target_tris / tris
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    o.modifiers.remove(mod)
    old = o.data
    o.data = me
    bpy.data.meshes.remove(old)


def make_ash(name: str, seed: int):
    rng = random.Random(seed)
    action, at, rx, ry = POSES[name]
    bm = _posed_mesh(action, at)
    # 마디 인형 이음매를 녹여 한 덩이 몸으로: 복셀 다시 짓기(손가락은 뭉개져 벙어리장갑처럼 — 재가 된 손)
    o = R._link(name, bm)
    _apply_mod(o, "REMESH", mode="VOXEL", voxel_size=0.028)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    # 바닥에 붙이기: 가장 낮은 점이 땅(z = 0)보다 2cm 아래로(땅에 박혀 굳은 느낌)
    zmin = min(v.co.z for v in bm.verts)
    bmesh.ops.translate(bm, vec=Vector((0, 0, -zmin - 0.02)), verts=bm.verts[:])
    # 재 껍질: 잡음으로 표면을 우툴두툴·패이게 + 아래쪽(땅에 닿은 곳)은 녹아 흘러내리듯 퍼짐
    off = Vector((rng.uniform(0, 40), rng.uniform(0, 40), rng.uniform(0, 40)))
    bm.normal_update()
    for v in bm.verts:
        n = noise.noise(v.co * 6.0 + off) * 0.022 + noise.noise(v.co * 17.0 + off) * 0.009
        n -= max(0.0, noise.noise(v.co * 3.0 - off) - 0.25) * 0.05   # 군데군데 부서져 패인 곳
        v.co += v.normal * n
        if v.co.z < 0.1:
            k = (0.1 - v.co.z) / 0.1
            v.co.x += v.normal.x * 0.03 * k
            v.co.y += v.normal.y * 0.03 * k
    for f in bm.faces:
        f.material_index = 0
        f.smooth = True
    bm.to_mesh(o.data)
    bm.free()
    o.data.materials.append(R.M["ash_body"])
    o.data.materials.append(R.M["ash_pile"])
    o.data.materials.append(R.M["rune_faint"])
    _decimate(o, 1400)
    # 재 더미(몸 밑으로 흘러내린 가루) + 떨어져 나간 재 조각 + 가슴 금 사이 불씨
    bm = bmesh.new()
    bm.from_mesh(o.data)
    cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
    cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
    before = set(bm.faces)
    rings, segs = 4, 18
    center = bm.verts.new((cx, cy, 0.06))
    prev = None
    for r in range(1, rings + 1):
        t = r / rings
        ring = []
        for s in range(segs):
            a = math.tau * s / segs
            wob = 1 + 0.25 * noise.noise(Vector((math.cos(a) * 1.7, math.sin(a) * 1.7, seed * 0.13)))
            x, y = cx + math.cos(a) * rx * t * wob, cy + math.sin(a) * ry * t * wob
            ring.append(bm.verts.new((x, y, 0.06 * (1 - t ** 1.3) - 0.02 * t)))
        if prev is None:
            for s in range(segs):
                bm.faces.new((center, ring[s], ring[(s + 1) % segs]))
        else:
            for s in range(segs):
                bm.faces.new((prev[s], ring[s], ring[(s + 1) % segs], prev[(s + 1) % segs]))
        prev = ring
    for f in bm.faces:
        if f not in before:
            f.material_index = 1
            f.smooth = True
    # 떨어진 재 조각(손가락·어깨에서 부서져 나간 덩이)
    before = set(bm.faces)
    for _ in range(5):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(0.35, 0.8)
        R._rock(bm, rng, Vector((cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d, 0.02)),
                Vector((rng.uniform(0.05, 0.12), rng.uniform(0.05, 0.1), rng.uniform(0.03, 0.06))),
                Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z"))
    for f in bm.faces:
        if f not in before:
            f.material_index = 0
    # 불씨: 몸에서 가장 높은 곳 근처(가슴·등) 겉면 삼각형 몇 개를 빛나는 재질로
    body = [f for f in bm.faces if f.material_index == 0 and f.calc_area() > 0]
    if body:
        top = max(f.calc_center_median().z for f in body)
        cand = [f for f in body if f.calc_center_median().z > top - 0.25]
        rng.shuffle(cand)
        for f in cand[:max(2, len(cand) // 30)]:
            f.material_index = 2
    bm.to_mesh(o.data)
    bm.free()
    R._cube_uv(o, 0.5)
    return o


def makers(ruins_kit, out_dir: str) -> dict:
    global R, UAL1
    R = ruins_kit
    cache = os.path.dirname(os.path.abspath(out_dir))
    UAL1 = os.path.join(cache, "tilakverse-assets", "quaternius", "universal-animation-library", "Unreal-Godot",
                        "UAL1.glb")
    out = {}
    for i, name in enumerate(POSES):
        out[name] = (lambda n=name, s=90 + i: make_ash(n, s))
    return out
