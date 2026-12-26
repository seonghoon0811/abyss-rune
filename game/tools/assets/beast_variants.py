"""짐승 몸을 짓는 데 함께 쓰는 연장(g1.3.129, g1.3.472에 정리): 뼈대 불러오기 · 뼈 하나에 매다는 조각 · 고리.

몸 자체는 beast_kit.py가 빚는다. 여기 있던 옛 변형 몸 넷(여우 살을 늘이고 줄인 것)은 g1.3.454와 472에 모두 새 몸으로 바뀌어 지웠다.
"""
import math

import bpy
import bmesh
from mathutils import Matrix, Vector

import hero_assemble as H
import mh_foes as F


def _load(src: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Fox"))
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o is not body:
            bpy.data.objects.remove(o)
    return arm, body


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
