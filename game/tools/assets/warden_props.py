"""마지막 수문장 싸움의 물건(g1.3.738). 단위 = 그의 뼈대 m(게임에서 몸과 같은 배율).

  gw_rack   먼저 간 동료들의 창걸이: 문지방 하나, 문설주 둘, 홈을 판 가로대. 창 열아홉이 서 있고 한가운데 한 자리가 비었다(빛나는 창의 자리)
  gw_spear  빌려 쓰는 창: 긴 축 +X, 원점 = 촉. 이름패(재질 warden_tag)만 빛난다
  gw_slat   그가 버린 방패의 살 하나: 긴 축 +X, 원점 = 앞 끝

  /tmp/bpy311/bin/python -I tools/assets/warden_props.py --out assets/env
"""
import argparse
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import eater_body  # noqa: E402
import stone_giant as S  # noqa: E402
import warden_body as B  # noqa: E402

X, Y, Z = B.X, B.Y, B.Z
STONE = B.np.array((0.115, 0.108, 0.098))


class _Loose:
    arm = None

    def __init__(self, seed: int):
        self.rng = random.Random(seed)


def write(out: str, name: str, parts: list) -> None:
    """parts = [(Masonry, 재질)…]를 물건 하나의 glb로."""
    for kit, mat in parts:
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in kit.v]
        for f in kit.f:
            try:
                bm.faces.new([vs[i] for i in f])
            except ValueError:   # 같은 면이 이미 있다
                pass
        bm.verts.index_update()
        o = eater_body.H._new_object(mat, bm, [mat], None)
        eater_body.K._paint(o, [tuple(float(x) for x in c) for c in kit.c])
        eater_body.R.F._box_uv(o, 1.2)
        for p in o.data.polygons:
            p.use_smooth = False
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_image_format="NONE", export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print("씀", path, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"))


def fresh(seed: int, n: int) -> list:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    b = _Loose(seed)
    return [S.Masonry(b) for _ in range(n)]


def tag(kit, at, k: float = 1.0) -> None:
    """이름패: 여섯모 돌 한 장."""
    kit.block("x", [(at + Z * 0.075 * k, 0.045 * k, 0.012), (at, 0.066 * k, 0.018), (at - Z * 0.075 * k, 0.045 * k, 0.012)], X, Y, 0.35, 0.0, B.PALE)


def rack(out: str) -> None:
    fe, cl = fresh(99, 2)
    rng = fe.b.rng
    half = 1.36
    fe.block("x", [(Vector((-half - 0.22, 0, 0.09)), 0.09, 0.28), (Vector((-0.4, 0.01, 0.10)), 0.10, 0.30), (Vector((0.5, -0.01, 0.095)), 0.095, 0.29), (Vector((half + 0.22, 0, 0.09)), 0.09, 0.28)], Z, Y, 0.3, 0.012, STONE, 0.012)
    for x in (-1, 1):
        fe.block("x", [(Vector((x * (half + 0.08), 0, 0.16)), 0.090, 0.150), (Vector((x * (half + 0.05), 0, 0.95)), 0.066, 0.115), (Vector((x * (half + 0.10), 0, 1.72)), 0.085, 0.150)], X, Y, 0.3, 0.010, B.IRON * 1.2, 0.012)
        for z in (0.45, 0.95, 1.42):
            fe.block("x", [(Vector((x * (half + 0.16), 0, z - 0.04)), 0.03, 0.09), (Vector((x * (half + 0.18), 0, z + 0.04)), 0.03, 0.10)], X, Y, 0.35, 0.005, B.BRONZE)
    for y in (-0.115, 0.115):                                                          # 창을 앞뒤로 무는 가로대 둘
        fe.block("x", [(Vector((-half - 0.18, y, 1.40)), 0.045, 0.030), (Vector((half + 0.18, y, 1.42)), 0.045, 0.030)], Z, Y, 0.3, 0.007, B.BRONZE * 0.8)
        fe.block("x", [(Vector((-half - 0.12, y, 0.62)), 0.032, 0.024), (Vector((half + 0.12, y, 0.60)), 0.032, 0.024)], Z, Y, 0.3, 0.005, B.IRON)
    lo, hi = B.SPEAR
    for i in range(20):
        if i == 10:                                                                    # 빛나는 창의 자리: 놋쇠 받침만 있다
            B.drum(fe, "x", (0, 0, 0.21), Z, 0.085, 0.035, B.BRONZE * 1.3)
            continue
        x = (i - 10) * 0.128 + (0.05 if i > 10 else -0.05)
        k = rng.uniform(0.80, 1.0)                                                     # 갈아 끼운 자루마다 길이가 다르다
        d = Vector((rng.uniform(-0.035, 0.035), rng.uniform(-0.03, 0.03), 1)).normalized()
        n0 = len(fe.v)
        B.spear(fe, cl, "x", Vector((x, 0.03 * (1 if i % 2 else -1), 0.20 - lo * k)), d, i)
        for j in range(n0, len(fe.v)):                                                 # 오래 서 있던 것들: 녹이 앉아 어둡다
            fe.c[j] = fe.c[j] * (0.55 + 0.25 * ((i * 7) % 5) / 4)
        tag(fe, Vector((x, -0.155, 1.18 - 0.05 * (i % 3))), 0.8)
    for i in range(9):                                                                 # 가로대에 묶은 이름띠
        x = -half + 0.12 + i * 0.31 + rng.uniform(-0.05, 0.05)
        B.ribbon(cl, "x", Vector((x, -0.150, 1.40)), Vector((rng.uniform(-0.08, 0.08), -0.06, -1)), X, rng.uniform(0.32, 0.62), 0.036, i)
    write(out, "gw_rack", [(fe, "warden_shell"), (cl, "boss_cloth")])


def one_spear(out: str) -> None:
    fe, cl, tg = fresh(7, 3)
    hi = B.SPEAR[1]
    B.spear(fe, cl, "x", X * -hi, X, 1)
    for k in (-1.0, 1.0):
        at = Vector((-0.66, 0.030 * k, 0))
        tg.block("x", [(at - X * 0.09, 0.040, 0.012), (at, 0.062, 0.018), (at + X * 0.09, 0.040, 0.012)], Z, Y, 0.35, 0.0, (1, 1, 1))
    for i in range(3):                                                                 # 자루에 새긴 이름 석 줄
        B.drum(tg, "x", X * (-1.05 - 0.10 * i), X, 0.0225, 0.016, (1, 1, 1), 0.0)
    write(out, "gw_spear", [(fe, "warden_shell"), (cl, "boss_cloth"), (tg, "warden_tag")])


def slat(out: str) -> None:
    fe, = fresh(3, 1)
    w = B.SLAT_W
    row = lambda x, h: (Vector((x, 0.10 * (1 - ((x + w) / w) ** 2), 0)), h, 0.022)
    fe.block("x", [row(-2 * w * i / 6, B.SLAT_H * (0.30 if i in (0, 6) else 0.46)) for i in range(7)], Z, Y, 0.25, 0.006, B.VERD, 0.008)
    for z in (-1, 1):
        fe.block("x", [(Vector((-0.02, -0.01, z * B.SLAT_H * 0.34)), 0.020, 0.032), (Vector((-w, 0.08, z * B.SLAT_H * 0.47)), 0.020, 0.032), (Vector((-2 * w + 0.02, -0.01, z * B.SLAT_H * 0.34)), 0.020, 0.032)], Z, Y, 0.3, 0.005, B.BRONZE)
    B.drum(fe, "x", (-w, 0.12, 0), Y, 0.075, 0.020, B.PALE * 0.6)
    write(out, "gw_slat", [(fe, "warden_shell")])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/env")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    rack(a.out)
    one_spear(a.out)
    slat(a.out)
