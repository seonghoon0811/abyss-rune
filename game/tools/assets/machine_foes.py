"""고대 룬 기계 몸(사람 뼈대, g1.3.129): 잠긴 공방의 파수병 · 공방의 파수 거상(보스).

살 없는 몸 — 뼈마다 고대 검은 석재 덩어리·흰빛 합금 테·금빛 회로를 단단히(무게 1.0) 붙인다.
뼈대·뼈 이름은 주인공·감염자와 같아(ghoul_m.glb 뼈대를 그대로 씀) 사람 동작 묶음을 그대로 쓴다.
지하 컨셉 기준서: 고대 = 이음매 없는 검은 석재·흰빛 합금·룬 기관, 사람 것의 5~20배. 중세 갑옷·기사 모양 금지 →
얼굴 없는 쐐기 머리(빛 틈 한 줄)·가슴 한가운데 룬 핵·마디마다 빛나는 이음 구슬.

  /tmp/bpyenv/bin/python -I machine_foes.py --ref /tmp/ar-src/hero/ghoul_m.glb --out game/assets/characters [--only sentinel]
재질 이름(게임에서 바뀜, character_model._ghoul_glow): foe_stone(검은 석재) · foe_alloy(흰빛 합금) · foe_glow_gold(금빛 회로·핵)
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
import hero_assemble as H  # noqa: E402
import mh_foes as F  # noqa: E402

MATS = ["foe_stone", "foe_alloy", "foe_glow_gold"]
STONE, ALLOY, GLOW = 0, 1, 2


def _load(ref: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=ref)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    return arm


def _b(arm, n: str) -> tuple[Vector, Vector]:
    return F._bone(arm, n)


def _frame(a: Vector, b: Vector) -> Matrix:
    """뼈 방향을 지역 +z로 두는 회전(지역 +y는 되도록 몸 앞 −y 쪽)."""
    d = (b - a).normalized()
    return d.to_track_quat("Z", "Y").to_matrix()


class Part:
    """뼈 하나에 붙는 단단한 조각 묶음(매끈한 덩어리 — 고대 석재는 이음매 없이 다듬은 흑요석처럼)."""

    def __init__(self, arm, bone: str):
        self.arm, self.bone, self.bm = arm, bone, bmesh.new()

    def _mat(self, verts, mat: int) -> None:
        for v in verts:
            for f in v.link_faces:
                f.material_index = mat

    def box(self, c: Vector, size: Vector, rot: Matrix = Matrix.Identity(3), mat: int = STONE, bevel: float = 0.0):
        F._box(self.bm, c, size, rot, mat, bevel)

    def capsule(self, a: Vector, b: Vector, r0: float, r1: float, mat: int = STONE, seg: int = 12, flat: float = 1.0):
        """a→b 축을 따라 둥근 끝을 가진 굵기 변하는 덩어리. flat < 1이면 앞뒤(지역 y)로 납작."""
        d = b - a
        q = d.normalized().to_track_quat("Z", "Y").to_matrix()
        prof = ((0.0, 0.3), (0.07, 0.82), (0.22, 1.0), (0.5, 1.0), (0.78, 1.0), (0.93, 0.82), (1.0, 0.3))
        rings = []
        for t, k in prof:
            r = (r0 + (r1 - r0) * t) * k
            rings.append([self.bm.verts.new(a + d * t + q @ Vector((math.cos(u) * r, math.sin(u) * r * flat, 0.0)))
                          for u in (math.tau * i / seg for i in range(seg))])
        for ra, rb in zip(rings, rings[1:]):
            for i in range(seg):
                f = self.bm.faces.new((ra[i], ra[(i + 1) % seg], rb[(i + 1) % seg], rb[i]))
                f.material_index = mat
                f.smooth = True
        for ring, cap in ((rings[0], a - d.normalized() * min(r0, r1) * 0.15), (rings[-1], b + d.normalized() * min(r0, r1) * 0.15)):
            cv = self.bm.verts.new(cap)
            for i in range(seg):
                f = self.bm.faces.new((ring[(i + 1) % seg], ring[i], cv) if ring is rings[0] else (ring[i], ring[(i + 1) % seg], cv))
                f.material_index = mat
                f.smooth = True

    def ellipsoid(self, c: Vector, radii: Vector, rot: Matrix = Matrix.Identity(3), mat: int = STONE, seg: int = 14):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=max(6, seg // 2), radius=1.0)
        for v in res["verts"]:
            v.co = c + rot @ Vector((v.co.x * radii.x, v.co.y * radii.y, v.co.z * radii.z))
        for v in res["verts"]:
            for f in v.link_faces:
                f.material_index = mat
                f.smooth = True

    def band(self, a: Vector, b: Vector, t: float, r: float, w: float = 0.018, mat: int = ALLOY, flat: float = 1.0):
        """뼈 축 둘레 얇은 합금 띠(t = 축 위 자리)."""
        d = (b - a).normalized()
        c = a.lerp(b, t)
        self.capsule(c - d * w, c + d * w, r, r, mat, 14, flat)

    def ball(self, c: Vector, r: float, mat: int = GLOW):
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=r, matrix=Matrix.Translation(c))
        self._mat(res["verts"], mat)

    def done(self, name: str):
        o = H._new_object(name, self.bm, MATS, self.arm)
        for p in o.data.polygons:
            p.use_smooth = p.material_index == STONE
        F._box_uv(o, 1.6)
        H._skin(o, self.arm, [{self.bone: 1.0}] * len(o.data.vertices))
        return o


def _limb(arm, bone: str, r0: float, r1: float, name: str, glow_joint: float = 0.0, band_t: float = 0.5,
          extend: float = 0.06) -> None:
    """팔다리 한 마디: 뼈를 따라 매끈한 석재 덩어리(위 끝을 조금 넘겨 마디끼리 겹침 — 틈 없게) + 합금 띠 + 이음 빛."""
    a, b = _b(arm, bone)
    d = (b - a).normalized()
    p = Part(arm, bone)
    p.capsule(a - d * extend, b + d * extend * 0.3, r0, r1)
    p.band(a, b, band_t, max(r0, r1) * 0.93 + (r1 - r0) * (band_t - 0.5) * 0.0 + 0.004)
    if glow_joint > 0:
        p.ball(a + d * 0.01, glow_joint, GLOW)
    p.done(name)


def build_sentinel(arm, big: bool = False) -> None:
    """파수병(big=False: 가늘고 큰 키, 팔뚝 칼날) / 파수 거상(big=True: 몸통·팔뚝이 훨씬 크고 등에 고대 고리)."""
    tag = "Colossus" if big else "Sentinel"
    # 골반 · 허리 · 가슴 = 매끈한 타원 덩어리 셋(허리가 잘록 — 사람이 만든 갑옷이 아닌 다듬은 조형)
    pa, _ = _b(arm, "pelvis")
    p = Part(arm, "pelvis")
    p.ellipsoid(pa + Vector((0, 0.0, 0.02)), Vector((0.17, 0.11, 0.1)) * (1.25 if big else 1.0))
    p.band(pa + Vector((0, 0, 0.06)), pa + Vector((0, 0, 0.1)), 0.5, 0.16 * (1.25 if big else 1.0), 0.012, ALLOY, 0.68)
    # 허리 앞뒤로 내려온 꼬리 판(길고 가는 석재 날개) — 옷이 아닌 조형
    for sy in (-1, 1):
        p.capsule(pa + Vector((0, 0.1 * sy, 0.0)), pa + Vector((0, 0.16 * sy, -0.34)), 0.08, 0.03, STONE, 10, 0.25)
    p.done(f"{tag}_Pelvis")
    a1, b1 = _b(arm, "spine_01")
    p = Part(arm, "spine_01")
    p.capsule(a1 - Vector((0, 0, 0.04)), b1 + Vector((0, 0, 0.04)), 0.11 * (1.3 if big else 1.0), 0.13 * (1.3 if big else 1.0), STONE, 12, 0.8)
    p.band(a1, b1, 0.55, 0.125 * (1.3 if big else 1.0), 0.01, GLOW, 0.8)   # 허리 금빛 띠
    p.done(f"{tag}_Belly")
    a2, _ = _b(arm, "spine_02")
    a3, b3 = _b(arm, "spine_03")
    p = Part(arm, "spine_03")
    k = 1.45 if big else 1.0
    chest_c = a2.lerp(b3, 0.58)
    p.ellipsoid(chest_c, Vector((0.23, 0.15, 0.22)) * k)
    # 어깨로 이어진 위 가슴(넓게)
    p.ellipsoid(chest_c + Vector((0, 0.01, 0.12 * k)), Vector((0.27, 0.13, 0.1)) * k)
    front = chest_c.y - 0.15 * k
    core_c = Vector((0, front + 0.012 * k, chest_c.z + 0.02 * k))
    # 룬 핵: 합금 테 둥근 고리 + 안쪽 빛 원판(가슴에 반쯤 묻힘)
    p.capsule(core_c + Vector((0, 0.02, 0)), core_c + Vector((0, -0.02, 0)), 0.075 * k, 0.075 * k, ALLOY, 16)
    p.capsule(core_c + Vector((0, 0.0, 0)), core_c + Vector((0, -0.03, 0)), 0.052 * k, 0.052 * k, GLOW, 16)
    # 금빛 회로: 핵에서 어깨로 뻗는 가는 홈 둘
    for sx in (1, -1):
        p.capsule(core_c + Vector((0.07 * sx, 0.004, 0.0)) * 1.0, core_c + Vector((0.17 * sx, 0.03, 0.12)) * 1.0 + Vector((0.05 * sx * (k - 1), 0, 0.06 * (k - 1))),
                  0.007, 0.006, GLOW, 6)
    back = chest_c.y + 0.15 * k
    if big:
        # 등 뒤 고대 고리(흰빛 합금, 지름 1.4m — 잃은 해 고리) + 고리에 박힌 빛 마디
        rc = Vector((0, back + 0.12, chest_c.z + 0.2))
        n = 28
        for i in range(n):
            t0, t1 = math.tau * i / n, math.tau * (i + 1) / n
            q0 = Vector((math.cos(t0), 0, math.sin(t0))) * 0.68
            q1 = Vector((math.cos(t1), 0, math.sin(t1))) * 0.68
            p.capsule(rc + q0, rc + q1, 0.035, 0.035, GLOW if i % 7 == 0 else ALLOY, 8)
        for sx in (1, -1):
            p.capsule(rc + Vector((0.25 * sx, -0.12, -0.3)), rc + Vector((0.45 * sx, 0, -0.5)) * 0.0 + rc + Vector((0.45 * sx, 0, -0.5)) - rc,
                      0.03, 0.03, ALLOY, 8)
    else:
        # 등 뒤 가는 합금 깃 둘(뒤로 뻗음 — 위에서 볼 때 파수병 실루엣)
        for sx in (1, -1):
            p.capsule(Vector((0.08 * sx, back - 0.03, chest_c.z + 0.12)), Vector((0.2 * sx, back + 0.22, chest_c.z + 0.42)),
                      0.022, 0.008, ALLOY, 8, 0.4)
    p.done(f"{tag}_Chest")
    # 머리(neck_01): 얼굴 없는 긴 타원 투구 + 가로 빛 틈 + 뒤로 뻗은 볏
    na, nb = _b(arm, "neck_01")
    p = Part(arm, "neck_01")
    hs = 0.85 if big else 1.0
    hc = nb + Vector((0, -0.015, 0.08)) * hs
    p.capsule(na, nb + Vector((0, 0, 0.02)), 0.05 * hs, 0.045 * hs, ALLOY, 10)
    p.ellipsoid(hc, Vector((0.075, 0.1, 0.1)) * hs, Matrix.Rotation(0.25, 3, "X"))
    p.capsule(hc + Vector((-0.055, -0.085, 0.0)) * hs, hc + Vector((0.055, -0.085, 0.0)) * hs, 0.011 * hs, 0.011 * hs, GLOW, 8)
    p.capsule(hc + Vector((0, 0.0, 0.08)) * hs, hc + Vector((0, 0.17, 0.12)) * hs, 0.03 * hs, 0.008 * hs, STONE, 8, 0.35)
    p.done(f"{tag}_Head")
    for s, sx in (("l", 1), ("r", -1)):
        # 어깨: 둥근 석재 견갑(위로 솟음) + 합금 가장자리 띠
        a, b = _b(arm, f"clavicle_{s}")
        p = Part(arm, f"clavicle_{s}")
        sc = b + Vector((0.04 * sx, 0, 0.04)) * k
        p.ellipsoid(sc, Vector((0.14, 0.14, 0.09)) * k, Matrix.Rotation(-0.35 * sx, 3, "Y"))
        # 견갑 위로 솟은 석재 깃(뒤로 기움) — 위에서 볼 때 어깨선이 사람보다 넓고 각지게
        p.capsule(sc + Vector((0.02 * sx, 0.04, 0.05)) * k, sc + Vector((0.09 * sx, 0.12, 0.2)) * k, 0.05 * k, 0.01 * k, STONE, 8, 0.4)
        p.capsule(sc + Vector((0.02 * sx, -0.11, -0.02)) * 1.0 * k, sc + Vector((0.02 * sx, 0.11, -0.02)) * 1.0, 0.012, 0.012, ALLOY, 8)
        p.done(f"{tag}_Shoulder_{s}")
        ua = 1.5 if big else 1.0
        _limb(arm, f"upperarm_{s}", 0.06 * ua, 0.05 * ua, f"{tag}_UpperArm_{s}", 0.03 * ua, 0.35)
        a, b = _b(arm, f"lowerarm_{s}")
        d = (b - a).normalized()
        p = Part(arm, f"lowerarm_{s}")
        if big:
            # 거상 팔뚝 = 망치 같은 거대한 석재(손 너머까지) + 금빛 홈 셋
            p.capsule(a - d * 0.04, b + d * 0.22, 0.09, 0.17, STONE, 14)
            for t in (0.45, 0.65, 0.85):
                p.band(a, b + d * 0.22, t, 0.09 + 0.08 * t + 0.004, 0.008, GLOW)
            p.band(a, b + d * 0.22, 0.2, 0.11, 0.02, ALLOY)
        else:
            p.capsule(a - d * 0.05, b + d * 0.02, 0.045, 0.058, STONE, 12, 0.85)
            p.band(a, b, 0.15, 0.05, 0.014, ALLOY)
            if s == "r":
                # 팔뚝 아래에서 손 너머로 뻗은 흰빛 합금 칼날(0.8m) + 칼등 금빛 홈
                base = a.lerp(b, 0.4) + Vector((0, 0, -0.05))
                tip = b + d * 0.8 + Vector((0, 0, -0.07))
                p.capsule(base, tip, 0.03, 0.004, ALLOY, 8, 0.25)
                p.capsule(base + Vector((0, 0, 0.006)), base.lerp(tip, 0.8) + Vector((0, 0, 0.006)), 0.006, 0.003, GLOW, 6)
        p.ball(a, 0.028 * (1.6 if big else 1.0), GLOW)
        p.done(f"{tag}_LowerArm_{s}")
        a, b = _b(arm, f"hand_{s}")
        p = Part(arm, f"hand_{s}")
        hs2 = 1.7 if big else 1.0
        if not big:   # 거상 손은 팔뚝 망치 속에 묻힘
            p.ellipsoid(b + Vector((0.04 * sx, 0, -0.01)), Vector((0.06, 0.045, 0.04)) * hs2)
        else:
            p.ball(b, 0.01, STONE)
        p.done(f"{tag}_Hand_{s}")
        lw = 1.45 if big else 1.0
        _limb(arm, f"thigh_{s}", 0.085 * lw, 0.06 * lw, f"{tag}_Thigh_{s}", 0.0, 0.3)
        _limb(arm, f"calf_{s}", 0.065 * lw, 0.045 * lw, f"{tag}_Calf_{s}", 0.03 * lw, 0.75)
        a, b = _b(arm, f"foot_{s}")
        p = Part(arm, f"foot_{s}")
        p.capsule(Vector((a.x, a.y + 0.04, 0.05)), Vector((a.x, b.y - 0.12 * lw, 0.035)), 0.05 * lw, 0.04 * lw, STONE, 10, 0.7)
        p.done(f"{tag}_Foot_{s}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    for name, big in (("sentinel", False), ("colossus", True)):
        if a.only and name not in a.only.split(","):
            continue
        arm = _load(a.ref)
        build_sentinel(arm, big)
        path = os.path.join(a.out, f"foe_{name}.glb")
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=False, export_skins=True,
                                  export_morph=False, export_yup=True, export_image_format="NONE",
                                  export_materials="EXPORT", export_cameras=False, export_lights=False)
        tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
        print(f"씀 {path} · 삼각형 {tris}")


if __name__ == "__main__":
    main()
