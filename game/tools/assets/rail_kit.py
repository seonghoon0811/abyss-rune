"""광차 선로 한 토막(길이 2.4m) — 무너진 룬 광산의 광차 길. 침목은 벌어지고 삐뚤고, 쇠 줄은 납작한 옛 단철.
실행: python3 tools/assets/rail_kit.py  → assets/env/mine_rail.glb"""
import math
import os
import random

import bpy

OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'env', 'mine_rail.glb')


def box(name, at, size, rz, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=(0, 0, rz))
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    b = o.modifiers.new('b', 'BEVEL')
    b.width, b.segments = 0.012, 1
    bpy.ops.object.modifier_apply(modifier='b')
    return o


bpy.ops.wm.read_factory_settings(use_empty=True)
wood, iron = bpy.data.materials.new('wood_cut'), bpy.data.materials.new('iron_dark')
R = random.Random(4)
parts = []
for i in range(4):   # 침목
    parts.append(box('tie', (R.uniform(-0.06, 0.06), -0.9 + i * 0.6 + R.uniform(-0.05, 0.05), 0.035), (1.35 + R.uniform(-0.1, 0.12), 0.17, 0.09), R.uniform(-0.09, 0.09), wood))
for s in (-1, 1):    # 쇠 줄: 머리 + 발
    parts.append(box('rail', (s * 0.42, 0, 0.115), (0.055, 2.42, 0.08), 0, iron))
    parts.append(box('foot', (s * 0.42, 0, 0.085), (0.11, 2.42, 0.018), 0, iron))
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, use_selection=True)
