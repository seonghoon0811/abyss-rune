"""천 늘어뜨리기(Blender 천 시뮬레이션) — 주인공 다시 짓기(g1.3.142~)에서 두건 목도리·웃옷 자락·망토를 몸 위에 실제로 떨어뜨려
주름을 만든다. hero_mh.py가 부른다(bpy 필요).

왜: g1.3.88 두건 목도리는 몸 겉면에서 일정하게 띄운 격자라 주름 없는 두꺼운 껍데기(어깨 갑옷·거북 등)로, 자락은 판때기로
읽혔다(g1-shots/hero-rebuild-01-지금-원인-가까이.jpg ①②⑧). 실제 천처럼 무게로 처지고 몸에 걸려 접힌 모양이 필요하다.
"""
from __future__ import annotations

import bpy  # noqa: F401  (bmesh보다 먼저)
import bmesh
from mathutils import Vector


def collider(objs: list, name: str = "Drape_Collider", thick: float = 0.006, keep=None):
    """몸(+옷) 사본을 합친 충돌체 — 시뮬레이션 뒤 지운다. keep(면 가운데) → False면 그 면은 뺀다(팔·손 등)."""
    bm = bmesh.new()
    for o in objs:
        tmp = bmesh.new()
        tmp.from_mesh(o.data)
        tmp.transform(o.matrix_world)
        me = bpy.data.meshes.new("_tmp")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    if keep is not None:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    c = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(c)
    mod = c.modifiers.new("Collision", "COLLISION")
    c.collision.thickness_outer = thick
    c.collision.thickness_inner = 0.004
    c.collision.cloth_friction = 8.0
    c.collision.damping = 0.6
    _ = mod
    return c


def simulate(o, pin: dict[int, float], frames: int = 50, *, mass: float = 0.25, tension: float = 15.0,
             bending: float = 1.5, shrink: float = 0.0, self_collide: bool = False, quality: int = 7,
             gravity: float = -9.81, air: float = 1.5, pressure: float = 0.0) -> None:
    """o를 천으로 frames만큼 떨어뜨리고 결과 모양을 o에 굳힌다. pin = 꼭짓점 번호 → 고정 세기(1 = 그 자리에 못 박음)."""
    scn = bpy.context.scene
    scn.gravity = (0.0, 0.0, gravity)
    vg = o.vertex_groups.new(name="_pin")
    for i, w in pin.items():
        if w > 0:
            vg.add([i], min(1.0, w), "REPLACE")
    mod = o.modifiers.new("Cloth", "CLOTH")
    s = mod.settings
    s.quality = quality
    s.mass = mass
    s.air_damping = air
    s.tension_stiffness = s.compression_stiffness = tension
    s.shear_stiffness = tension * 0.6
    s.bending_stiffness = bending
    s.tension_damping = s.compression_damping = s.shear_damping = 5.0
    s.bending_damping = 0.5
    s.vertex_group_mass = "_pin"
    s.pin_stiffness = 1.0
    s.shrink_min = shrink
    if pressure:
        s.use_pressure = True
        s.uniform_pressure_force = pressure
    cs = mod.collision_settings
    cs.collision_quality = 4
    cs.distance_min = 0.004
    cs.use_self_collision = self_collide
    if self_collide:
        cs.self_distance_min = 0.004
    mod.point_cache.frame_start = 1
    mod.point_cache.frame_end = frames
    scn.frame_start = 1
    scn.frame_end = frames
    for f in range(1, frames + 1):
        scn.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    co = [v.co.copy() for v in ev.data.vertices]
    o.modifiers.remove(mod)
    o.vertex_groups.remove(vg)
    for v, c in zip(o.data.vertices, co):
        v.co = c
    o.data.update()
    scn.frame_set(1)


def remove(o) -> None:
    me = o.data
    bpy.data.objects.remove(o)
    bpy.data.meshes.remove(me)


def solidify(o, thick: float, rim_only: bool = False) -> None:
    """천 두께(가장자리에 실루엣 두께가 보이게) — 바깥쪽으로."""
    m = o.modifiers.new("Solid", "SOLIDIFY")
    m.thickness = thick
    m.offset = 1.0
    m.use_rim = True
    m.use_rim_only = rim_only
    m.use_even_offset = True
    bpy.context.view_layer.objects.active = o
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier=m.name)


def push_out(o, tree, gap: float) -> None:
    """시뮬레이션 뒤 몸 안으로 파고든 꼭짓점을 겉면 밖 gap으로(BVHTree.find_nearest 기준)."""
    for v in o.data.vertices:
        hit, n, _i, _d = tree.find_nearest(v.co)
        if hit is None:
            continue
        d = (v.co - hit).dot(n)
        if d < gap:
            v.co += n * (gap - d)
    o.data.update()


def up_z(v: Vector) -> float:
    return v.z
