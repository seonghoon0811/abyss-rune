"""사람·짐승 뼈대가 아닌 새 몸 틀(g1.3.129): 제 뼈대와 동작을 Blender에서 직접 짓는다.

  drone        룬 핵 드론(잠긴 공방, 비행·원거리): 금빛 룬 핵 + 엇갈려 도는 흰빛 합금 고리 둘 + 검은 석재 꽃잎 셋
  resonator    공명 기계(잠긴 공방, 자폭): 납작한 석재 등딱지 + 금빛 공명 핵 + 합금 다리 넷 — 다가와 떨다 터짐
  resonant     공명체(균열, 자폭): 떠다니는 뒤틀린 자주 결정 덩어리 — 맥동하다 터짐
  rift_mother  균열의 어미(균열 rift_01 보스, 폭 5m): 부푼 배에 자주 결정·알주머니, 다리 여섯, 앞 결정 집게 둘

모든 몸은 앞 = Blender −Y(내보내면 glTF +Z → 게임에서 다른 몸처럼 PI/2 돌림), 발 = 원점 높이.
동작 이름은 게임이 쓰는 것: z_idle · z_walk · z_run · atk_* · hit_chest · death_a · death_b (+ 보스 기술용 몇).
재질 이름 → 게임 재질(character_model._tune_creature_mats·PART_MATS): crystal_twist(뒤틀린 결정 셰이더) ·
foe_stone(고대 검은 석재) · foe_alloy(흰빛 합금) · foe_glow_gold(금빛 핵) · glow_twist(자주 빛) · rift_flesh(검자주 살).

  /tmp/bpyenv/bin/python -I creature_kit.py --out game/assets/characters/creatures [--only drone,resonator]
"""
import argparse
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ghoul_assemble as G  # noqa: E402
import carry_body  # noqa: E402
import carry_clips  # noqa: E402
import cis_body  # noqa: E402
import cis_clips  # noqa: E402
import cog_body  # noqa: E402
import cog_clips  # noqa: E402
import eater_body  # noqa: E402
import eater_clips  # noqa: E402
import ember_body  # noqa: E402
import ember_clips  # noqa: E402
import swarm_body  # noqa: E402
import swarm_clips  # noqa: E402
import warden_body  # noqa: E402
import warden_clips  # noqa: E402
import lamp_body  # noqa: E402
import lamp_clips  # noqa: E402
import rust_body  # noqa: E402
import rust_clips  # noqa: E402
import rift_body  # noqa: E402
import rift_clips  # noqa: E402

FPS = 30


# ------------------------------------------------------------------ 뼈대·메시 도구

def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def _armature(name: str, bones: list[tuple]) -> object:
    """bones: (이름, 부모 또는 None, 머리, 꼬리)."""
    data = bpy.data.armatures.new(name)
    arm = bpy.data.objects.new("Armature", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for n, parent, head, tail in bones:
        b = data.edit_bones.new(n)
        b.head, b.tail = Vector(head), Vector(tail)
        b.roll = 0.0
        if parent:
            b.parent = eb[parent]
        eb[n] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def _mat(name: str):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    return m


class Mesh:
    """뼈 하나에 단단히 붙는 조각(재질 여러 개)."""

    def __init__(self, arm, bone: str, mats: list[str]):
        self.arm, self.bone, self.mats, self.bm = arm, bone, mats, bmesh.new()

    def _tag(self, verts, mi: int, smooth: bool = True) -> None:
        for v in verts:
            for f in v.link_faces:
                f.material_index = mi
                f.smooth = smooth

    def ellipsoid(self, c, r, mi: int = 0, rot: Matrix = Matrix.Identity(3), seg: int = 14, smooth: bool = True):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=max(6, seg // 2), radius=1.0)
        for v in res["verts"]:
            v.co = Vector(c) + rot @ Vector((v.co.x * r[0], v.co.y * r[1], v.co.z * r[2]))
        self._tag(res["verts"], mi, smooth)
        return res["verts"]

    def capsule(self, a, b, r0: float, r1: float, mi: int = 0, seg: int = 10, flat: float = 1.0):
        a, b = Vector(a), Vector(b)
        d = b - a
        q = d.normalized().to_track_quat("Z", "Y").to_matrix()
        prof = ((0.0, 0.3), (0.08, 0.85), (0.25, 1.0), (0.75, 1.0), (0.92, 0.85), (1.0, 0.3))
        rings, made = [], []
        for t, k in prof:
            r = (r0 + (r1 - r0) * t) * k
            ring = [self.bm.verts.new(a + d * t + q @ Vector((math.cos(u) * r, math.sin(u) * r * flat, 0)))
                    for u in (math.tau * i / seg for i in range(seg))]
            rings.append(ring)
            made += ring
        for ra, rb in zip(rings, rings[1:]):
            for i in range(seg):
                self.bm.faces.new((ra[i], ra[(i + 1) % seg], rb[(i + 1) % seg], rb[i]))
        for ring, cap, rev in ((rings[0], a - d.normalized() * min(r0, r1) * 0.2, True),
                               (rings[-1], b + d.normalized() * min(r0, r1) * 0.2, False)):
            cv = self.bm.verts.new(cap)
            made.append(cv)
            for i in range(seg):
                self.bm.faces.new((ring[(i + 1) % seg], ring[i], cv) if rev else (ring[i], ring[(i + 1) % seg], cv))
        self._tag(made, mi)

    def torus(self, c, R: float, r: float, mi: int, axis=(0, 0, 1), seg: int = 32, tube: int = 6, smooth: bool = False):
        q = Vector(axis).normalized().to_track_quat("Z", "Y").to_matrix()
        rings = []
        for i in range(seg):
            t = math.tau * i / seg
            cen = Vector((math.cos(t) * R, math.sin(t) * R, 0))
            out = Vector((math.cos(t), math.sin(t), 0))
            rings.append([self.bm.verts.new(Vector(c) + q @ (cen + out * math.cos(u) * r + Vector((0, 0, math.sin(u) * r))))
                          for u in (math.tau * j / tube for j in range(tube))])
        for i in range(seg):
            a, b = rings[i], rings[(i + 1) % seg]
            for j in range(tube):
                self.bm.faces.new((a[j], b[j], b[(j + 1) % tube], a[(j + 1) % tube]))
        self._tag([v for rr in rings for v in rr], mi, smooth)

    def shard(self, base, ln: float, r: float, d, mi: int, rng) -> None:
        before = set(self.bm.verts)
        G._shard(self.bm, Vector(base), ln, r, Vector(d), rng)
        self._tag([v for v in self.bm.verts if v not in before], mi, False)

    def petal(self, base, tip, w: float, th: float, mi: int, bulge=(0, 0, 0)) -> None:
        """끝이 뾰족한 휜 판(꽃잎·등딱지 조각)."""
        base, tip = Vector(base), Vector(tip)
        d = tip - base
        side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        made, rows = [], []
        for k in range(5):
            t = k / 4
            cen = base + d * t + up * math.sin(t * math.pi) * 0.25 * d.length * 0.4 + Vector(bulge) * math.sin(t * math.pi)
            hw = w * (math.sin(min(1.0, t * 1.4 + 0.15) * math.pi * 0.5) * (1 - t * 0.85))
            row = [self.bm.verts.new(cen + side * hw), self.bm.verts.new(cen + up * th), self.bm.verts.new(cen - side * hw),
                   self.bm.verts.new(cen - up * th * 0.4)]
            rows.append(row)
            made += row
        for ra, rb in zip(rows, rows[1:]):
            for i in range(4):
                self.bm.faces.new((ra[i], ra[(i + 1) % 4], rb[(i + 1) % 4], rb[i]))
        self.bm.faces.new(list(reversed(rows[0])))
        self.bm.faces.new(rows[-1])
        self._tag(made, mi, True)

    def done(self, name: str):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        for mn in self.mats:
            o.data.materials.append(_mat(mn))
        g = o.vertex_groups.new(name=self.bone)
        g.add(list(range(len(me.vertices))), 1.0, "REPLACE")
        m = o.modifiers.new("Armature", "ARMATURE")
        m.object = self.arm
        o.parent = self.arm
        return o


# ------------------------------------------------------------------ 동작 도구

def _action(arm, name: str, length: float, keys: dict, local: bool = False) -> None:
    """local = 옮김이 이미 뼈 지역 축이다. keys: {뼈: [(시간, 회전 오일러(도) 또는 None, 위치 또는 None, 크기 또는 None), ...]} — 모든 뼈 키는 쉬는 자세 기준."""
    act = bpy.data.actions.new(name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    frames = set()
    for bone, ks in keys.items():
        pb = arm.pose.bones[bone]
        rb = arm.data.bones[bone]
        # 위로 선 뼈(몸·핵)는 키를 세계 방향으로 적는다: 위치 (x, y, z)·회전 (x축 숙임, y축 옆 기울임, z축 돌기)
        # → 뼈 지역 축(X = 세계 X, Y = 세계 위, Z = 세계 −Y)으로 바꿈
        up = (rb.tail_local - rb.head_local).normalized().z > 0.99
        for t, rot, loc, scl in ks:
            if up and not isinstance(rot, Quaternion):
                if rot is not None:
                    rot = (rot[0], rot[2], -rot[1])
                if loc is not None and not local:
                    loc = (loc[0], loc[2], -loc[1])
            f = 1 + round(t * FPS)
            frames.add(f)
            if rot is not None:
                # Quaternion이면 그대로(다리 IK가 뼈 지역 회전을 직접 계산), 아니면 오일러(도)
                pb.rotation_quaternion = rot if isinstance(rot, Quaternion) else Euler([math.radians(x) for x in rot]).to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=f)
            if loc is not None:
                pb.location = Vector(loc)
                pb.keyframe_insert("location", frame=f)
            if scl is not None:
                pb.scale = Vector(scl) if not isinstance(scl, (int, float)) else Vector((scl, scl, scl))
                pb.keyframe_insert("scale", frame=f)
    # 모든 뼈 쉬는 자세로 돌려놓기(다음 동작이 섞이지 않게)
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
        pb.scale = Vector((1, 1, 1))
    act.use_fake_user = True
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, act)
    arm.animation_data.action = None


def _loop(n: int, length: float, f) -> list:
    """한 바퀴(0..length) n칸 키: f(위상 0..1) → (rot, loc, scl). 처음과 끝이 같아 이어 돈다."""
    return [(length * i / n, *f(i / n)) for i in range(n + 1)]


def _export(arm, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_skins=True, export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False,
                              export_force_sampling=True, export_frame_step=1, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print(f"씀 {path} · 삼각형 {tris} · 동작 {len(arm.animation_data.nla_tracks)}")


# ------------------------------------------------------------------ 몸 넷

def build_drone(out: str) -> None:
    """룬 핵 드론: 떠 있는 몸(뼈 body 높이 0 — 게임이 fly 높이로 띄움). 지름 약 0.9m."""
    _reset()
    arm = _armature("drone", [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0, 0.0), (0, 0, 0.3)),
                              ("ring_a", "body", (0, 0, 0.0), (0, 0, 0.2)), ("ring_b", "body", (0, 0, 0.0), (0, -0.2, 0.0)),
                              ("shell_1", "body", (0, 0, 0), (0, -0.2, 0.25)), ("shell_2", "body", (0, 0, 0), (0.18, 0.1, 0.25)),
                              ("shell_3", "body", (0, 0, 0), (-0.18, 0.1, 0.25))])
    mats = ["foe_stone", "foe_alloy", "foe_glow_gold"]
    m = Mesh(arm, "body", mats)
    m.ellipsoid((0, 0, 0), (0.15, 0.15, 0.15), 2, seg=16)              # 금빛 룬 핵
    m.ellipsoid((0, 0, -0.17), (0.09, 0.09, 0.07), 0, seg=10)          # 아래 석재 추
    m.capsule((0, 0, -0.2), (0, 0, -0.42), 0.035, 0.004, 1, 8)          # 아래로 늘어진 합금 침(위에서도 보임)
    m.done("Drone_Core")
    m = Mesh(arm, "ring_a", mats)
    m.torus((0, 0, 0), 0.32, 0.022, 1, (0, 0, 1), 40, 6)
    for i in range(4):
        t = math.tau * i / 4
        m.ellipsoid((math.cos(t) * 0.32, math.sin(t) * 0.32, 0), (0.035, 0.035, 0.035), 2, seg=8)
    m.done("Drone_RingA")
    m = Mesh(arm, "ring_b", mats)
    m.torus((0, 0, 0), 0.25, 0.018, 1, (0, 1, 0), 36, 6)
    m.done("Drone_RingB")
    for i, (bn, ang) in enumerate((("shell_1", -90), ("shell_2", 30), ("shell_3", 150))):
        t = math.radians(ang)
        d = Vector((math.cos(t), math.sin(t), 0))
        m = Mesh(arm, bn, mats)
        m.petal(d * 0.12 + Vector((0, 0, 0.1)), d * 0.2 + Vector((0, 0, -0.18)), 0.16, 0.03, 0, tuple(d * 0.06))
        m.capsule(d * 0.165 + Vector((0, 0, 0.08)), d * 0.22 + Vector((0, 0, -0.12)), 0.006, 0.006, 2, 6)   # 꽃잎 금빛 홈
        m.done(f"Drone_Shell{i}")
    shells = ["shell_1", "shell_2", "shell_3"]
    out_dirs = {"shell_1": (-20, 0, 0), "shell_2": (10, 17, 0), "shell_3": (10, -17, 0)}

    def idle(ph):
        return {"body": ((0, 0, 0), (0, 0, 0.04 * math.sin(ph * math.tau)), None)}

    L = 2.0
    keys = {"body": _loop(8, L, lambda ph: ((3 * math.sin(ph * math.tau), 0, 0), (0, 0, 0.04 * math.sin(ph * math.tau)), None)),
            "ring_a": _loop(8, L, lambda ph: ((360 * ph, 0, 0), None, None)),
            "ring_b": _loop(8, L, lambda ph: ((0, 0, -360 * ph), None, None))}
    _action(arm, "z_idle", L, keys)
    for name, tilt, sp in (("z_walk", 10, 1.4), ("z_run", 18, 2.0)):
        L2 = L / sp
        k2 = dict(keys)
        k2 = {"body": _loop(8, L2, lambda ph, tl=tilt: ((tl + 3 * math.sin(ph * math.tau), 0, 0), (0, 0, 0.03 * math.sin(ph * math.tau)), None)),
              "ring_a": _loop(8, L2, lambda ph: ((360 * ph, 0, 0), None, None)),
              "ring_b": _loop(8, L2, lambda ph: ((0, 0, -360 * ph), None, None))}
        _action(arm, name, L2, k2)
    # 쏘기: 꽃잎이 벌어지고 핵이 부풂(0.45초에 쏨) → 닫힘
    ka = {"body": [(0, (0, 0, 0), (0, 0, 0), 1.0), (0.35, (-8, 0, 0), (0, 0.04, 0), 1.25), (0.45, (6, 0, 0), (0, -0.06, 0), 0.9),
                   (0.9, (0, 0, 0), (0, 0, 0), 1.0)],
          "ring_a": [(0, (0, 0, 0), None, None), (0.45, (540, 0, 0), None, None), (0.9, (720, 0, 0), None, None)],
          "ring_b": [(0, (0, 0, 0), None, None), (0.45, (0, 0, -540), None, None), (0.9, (0, 0, -720), None, None)]}
    for s in shells:
        o = out_dirs[s]
        ka[s] = [(0, (0, 0, 0), None, None), (0.35, (o[0] * 2.4, o[1] * 2.4, 0), None, None), (0.55, (o[0] * 2.4, o[1] * 2.4, 0), None, None),
                 (0.9, (0, 0, 0), None, None)]
    _action(arm, "atk_shoot", 0.9, ka)
    _action(arm, "hit_chest", 0.4, {"body": [(0, (0, 0, 0), (0, 0, 0), None), (0.08, (-25, 12, 0), (0, 0.08, 0.03), None),
                                             (0.4, (0, 0, 0), (0, 0, 0), None)]})
    # 죽음: 고리가 멈칫, 핵이 꺼지듯 작아지며 떨어져 땅에 처박힘(게임 높이 2m → 뼈 body −2m)
    for name, side in (("death_a", 1), ("death_b", -1)):
        kd = {"body": [(0, (0, 0, 0), (0, 0, 0), 1.0), (0.25, (30, 20 * side, 0), (0, 0, 0.1), 1.0), (0.7, (80, 40 * side, 0), (0, 0, -2.0), 0.8),
                       (1.2, (90, 40 * side, 0), (0, 0, -2.05), 0.8)],
              "ring_a": [(0, (0, 0, 0), None, None), (0.7, (160, 0, 40), None, None), (1.2, (170, 0, 70), None, None)]}
        for s in shells:
            o = out_dirs[s]
            kd[s] = [(0, (0, 0, 0), None, None), (0.7, (o[0] * 3, o[1] * 3, 0), None, None), (1.2, (o[0] * 3.5, o[1] * 3.5, 0), None, None)]
        _action(arm, name, 1.2, kd)
    _export(arm, os.path.join(out, "drone.glb"))


def _leg_bones(n: int, rad: float, hip_z: float, knee: float, foot: float, side_angles: list[float], prefix: str = "leg"):
    """다리 n개 뼈 목록(몸 body 아래): 엉덩이 → 무릎(바깥 위) → 발(땅)."""
    out = []
    for i, ang in enumerate(side_angles):
        t = math.radians(ang)
        d = Vector((math.cos(t), math.sin(t), 0))
        hip = d * rad + Vector((0, 0, hip_z))
        kn = d * (rad + knee) + Vector((0, 0, hip_z + knee * 0.55))
        ft = d * (rad + knee + foot * 0.45) + Vector((0, 0, 0.0))
        out.append((f"{prefix}_{i}_a", "body", tuple(hip), tuple(kn)))
        out.append((f"{prefix}_{i}_b", f"{prefix}_{i}_a", tuple(kn), tuple(ft)))
    return out


def _gait(arm, names: list[str], period: float, lift: float, swing: float, groups: list[int], body_bob: float, n: int = 12) -> dict:
    """다리 걸음 한 바퀴: groups[i] = 다리 i의 박자 묶음(0/1 번갈아). 다리 a 뼈를 위로 들고 앞뒤로 흔든다."""
    keys = {}
    for i, nm in enumerate(names):
        off = 0.5 * groups[i]

        def f(ph, off=off):
            p = (ph + off) % 1.0
            up = max(0.0, math.sin(p * math.tau)) * lift
            fw = math.cos(p * math.tau) * swing
            return ((up, 0, fw), None, None)
        keys[f"{nm}_a"] = _loop(n, period, f)
    keys["body"] = _loop(n, period, lambda ph: ((0, 0, 0), (0, 0, body_bob * abs(math.sin(ph * math.tau * 2))), None))
    return keys


def _gait_ik(arm, legs: list[str], period: float, stride: float, lift: float, duty: float, offsets: list[float],
             body_bob: float, n: int = 16) -> dict:
    """발을 땅에 붙인 걸음(g1.3.219, 성훈 님 12-22 「걷는 모션도 없고 떠다닌다」): 다리마다 발끝 자리를 정하고
    두 마디 IK로 엉덩이·무릎 뼈 회전을 푼다. 디딘 동안(duty) 발끝은 땅(높이 0)에 붙은 채 몸 뒤로 stride만큼 곧게 밀리고,
    나머지는 lift 높이 호를 그리며 앞으로 옮긴다 → 동작 1배 보폭 = stride ÷ (duty × period) m/s.
    앞 = Blender −Y. offsets[i] = 다리 i의 위상(0..1). 무릎은 엉덩이·발을 잇는 세로 평면에서 위로 굽는다.
    전엔 엉덩이 뼈만 들고 흔들어(_gait) 발이 앞뒤로 거의 안 가고 땅 밑으로 들어갔다(gait_audit: 보폭 0.2m/s·땅 밑 0.45m)."""
    fwd = Vector((0, -1, 0))
    keys: dict = {}
    body_rest = arm.data.bones["body"].head_local.copy()
    bobs = [body_bob * abs(math.sin(i / n * math.tau * 2)) for i in range(n + 1)]
    keys["body"] = [(period * i / n, (0, 0, 0), (0, 0, bobs[i]), None) for i in range(n + 1)]
    for li, nm in enumerate(legs):
        ba = arm.data.bones[f"{nm}_a"]
        bb = arm.data.bones[f"{nm}_b"]
        hip0 = ba.head_local.copy()
        kn0 = ba.tail_local.copy()
        ft0 = bb.tail_local.copy()
        l1 = (kn0 - hip0).length
        l2 = (ft0 - kn0).length
        ma = ba.matrix_local.to_3x3()
        mb = bb.matrix_local.to_3x3()
        ra = (kn0 - hip0).normalized()
        rb = (ft0 - kn0).normalized()
        ka, kb = [], []
        for i in range(n + 1):
            ph = (i / n + offsets[li]) % 1.0
            if ph < duty:
                f = ft0 + fwd * stride * (0.5 - ph / duty)
            else:
                u = (ph - duty) / (1.0 - duty)
                f = ft0 + fwd * stride * (-0.5 + u) + Vector((0, 0, lift * math.sin(math.pi * u)))
            hip = hip0 + Vector((0, 0, bobs[i]))
            d = f - hip
            dl = min(d.length, (l1 + l2) * 0.999)
            dn = d.normalized()
            a = (l1 * l1 - l2 * l2 + dl * dl) / (2 * dl)
            h = math.sqrt(max(l1 * l1 - a * a, 0.0))
            upv = Vector((0, 0, 1)) - dn * dn.z
            upv = upv.normalized() if upv.length > 1e-4 else Vector((0, 0, 1))
            knee = hip + dn * a + upv * h
            da = (knee - hip).normalized()
            db = (hip + dn * dl - knee).normalized()
            qa = ra.rotation_difference(da)                    # 뼈대 공간에서 엉덩이 뼈를 돌리는 회전
            qa_loc = (ma.inverted() @ qa.to_matrix() @ ma).to_quaternion()
            rb_now = qa @ rb
            qb = rb_now.rotation_difference(db)
            mb_now = qa.to_matrix() @ mb
            qb_loc = (mb_now.inverted() @ qb.to_matrix() @ mb_now).to_quaternion()
            t = period * i / n
            ka.append((t, qa_loc, None, None))
            kb.append((t, qb_loc, None, None))
        keys[f"{nm}_a"] = ka
        keys[f"{nm}_b"] = kb
    return keys


def build_resonator(out: str) -> None:
    """공명 기계: 납작한 석재 등딱지(지름 0.8m) + 등 위 금빛 공명 핵 셋 + 합금 다리 넷(몸 높이 0.35m)."""
    _reset()
    angs = [45, 135, 225, 315]
    bones = [("root", None, (0, 0, 0), (0, 0, 0.2)), ("body", "root", (0, 0, 0.35), (0, 0, 0.6))]
    bones += _leg_bones(4, 0.22, 0.32, 0.22, 0.3, angs)
    arm = _armature("resonator", bones)
    mats = ["foe_stone", "foe_alloy", "foe_glow_gold"]
    m = Mesh(arm, "body", mats)
    m.ellipsoid((0, 0, 0.38), (0.36, 0.42, 0.16), 0, seg=18)            # 등딱지
    m.torus((0, 0, 0.36), 0.37, 0.02, 1, (0, 0, 1), 40, 6)               # 가장자리 합금 테
    for i, (x, y, r) in enumerate(((0, -0.08, 0.09), (0.12, 0.12, 0.06), (-0.12, 0.12, 0.06))):
        m.ellipsoid((x, y, 0.5), (r, r, r * 0.7), 2, seg=10)              # 공명 핵(등에 반쯤 묻힘)
        m.torus((x, y, 0.5), r * 1.15, 0.012, 1, (0, 0, 1), 20, 5)
    m.capsule((0, -0.4, 0.38), (0, -0.52, 0.42), 0.05, 0.02, 1, 8)       # 앞 감각 침
    m.done("Reso_Body")
    for i in range(4):
        a = arm.data.bones[f"leg_{i}_a"]
        b = arm.data.bones[f"leg_{i}_b"]
        m = Mesh(arm, f"leg_{i}_a", mats)
        m.capsule(a.head_local, a.tail_local, 0.035, 0.028, 1, 8)
        m.ellipsoid(tuple(a.tail_local), (0.035, 0.035, 0.035), 2, seg=8)
        m.done(f"Reso_LegA{i}")
        m = Mesh(arm, f"leg_{i}_b", mats)
        m.capsule(b.head_local, b.tail_local, 0.026, 0.008, 0, 8)
        m.done(f"Reso_LegB{i}")
    names = [f"leg_{i}" for i in range(4)]
    groups = [0, 1, 0, 1]
    _action(arm, "z_idle", 1.6, {"body": _loop(8, 1.6, lambda ph: ((0, 0, 0), (0, 0, 0.015 * math.sin(ph * math.tau)), None))})
    # 대각선 다리 짝(0·2 / 1·3)이 함께 딛는 걸음 — 발끝이 땅에 붙어 밀린다(g1.3.219 IK, 보폭 걷기 0.57·뛰기 1.6m/s)
    _action(arm, "z_walk", 0.7, _gait_ik(arm, names, 0.7, 0.24, 0.07, 0.6, [0.0, 0.5, 0.0, 0.5], 0.015))
    _action(arm, "z_run", 0.45, _gait_ik(arm, names, 0.45, 0.34, 0.1, 0.47, [0.0, 0.5, 0.0, 0.5], 0.025))
    # 터지기 직전: 몸을 낮췄다 들며 부르르 떪(게임 예고 0.9초 동안 되풀이) — 핵이 커짐
    kb = {"body": [(i * 0.05, (6 * (-1) ** i, 0, 4 * (-1) ** (i + 1)), (0, 0, -0.06 + 0.002 * i), 1.0 + 0.012 * i) for i in range(19)]}
    _action(arm, "atk_blast", 0.9, kb)
    _action(arm, "hit_chest", 0.35, {"body": [(0, (0, 0, 0), (0, 0, 0), None), (0.07, (-18, 0, 8), (0, 0.06, 0.02), None),
                                              (0.35, (0, 0, 0), (0, 0, 0), None)]})
    for name, sd in (("death_a", 1), ("death_b", -1)):
        kd = {"body": [(0, (0, 0, 0), (0, 0, 0), None), (0.3, (0, 25 * sd, 0), (0, 0, -0.18), None), (0.8, (0, 30 * sd, 0), (0, 0, -0.25), None)]}
        for i in range(4):
            kd[f"leg_{i}_a"] = [(0, (0, 0, 0), None, None), (0.3, (-40, 0, 0), None, None), (0.8, (-55, 0, 0), None, None)]
        _action(arm, name, 0.8, kd)
    _export(arm, os.path.join(out, "resonator.glb"))


def build_resonant(out: str) -> None:
    """공명체: 검자주 살 덩어리를 뚫고 나온 뒤틀린 결정 무리 — 땅 위 0.4m에 떠서 맥동."""
    _reset()
    arm = _armature("resonant", [("root", None, (0, 0, 0), (0, 0, 0.2)), ("body", "root", (0, 0, 0.6), (0, 0, 0.9)),
                                 ("crown", "body", (0, 0, 0.8), (0, 0, 1.0))])
    rng = random.Random(13)
    mats = ["rift_flesh", "crystal_twist", "glow_twist"]
    m = Mesh(arm, "body", mats)
    m.ellipsoid((0, 0, 0.62), (0.3, 0.3, 0.26), 0, seg=16)
    for _ in range(6):
        t = rng.uniform(0, math.tau)
        z = rng.uniform(-0.15, 0.1)
        d = Vector((math.cos(t), math.sin(t), z * 2)).normalized()
        m.shard(Vector((0, 0, 0.62)) + d * 0.22, rng.uniform(0.18, 0.3), 0.05, d, 1, rng)
    m.ellipsoid((0, -0.12, 0.66), (0.1, 0.06, 0.1), 2, seg=10)          # 안쪽 빛(살 틈)
    m.capsule((0, 0, 0.4), (0.05, 0.03, 0.05), 0.05, 0.01, 0, 8)        # 아래로 늘어진 살 꼬리
    m.done("Reso2_Body")
    m = Mesh(arm, "crown", mats)
    for k in range(4):
        t = math.tau * k / 4 + 0.4
        m.shard((math.cos(t) * 0.08, math.sin(t) * 0.08, 0.8), 0.32 + 0.05 * k, 0.055, (math.cos(t) * 0.4, math.sin(t) * 0.4, 1), 1, rng)
    m.done("Reso2_Crown")
    _action(arm, "z_idle", 1.4, {"body": _loop(8, 1.4, lambda ph: ((0, 0, 20 * ph), (0, 0, 0.05 * math.sin(ph * math.tau)),
                                                                   1.0 + 0.05 * math.sin(ph * math.tau * 2))),
                                 "crown": _loop(8, 1.4, lambda ph: ((0, 0, -40 * ph), None, None))})
    for name, L in (("z_walk", 1.0), ("z_run", 0.7)):
        _action(arm, name, L, {"body": _loop(8, L, lambda ph: ((12, 0, 30 * ph), (0, 0, 0.06 * math.sin(ph * math.tau)),
                                                               1.0 + 0.06 * math.sin(ph * math.tau * 2))),
                               "crown": _loop(8, L, lambda ph: ((0, 0, -60 * ph), None, None))})
    _action(arm, "atk_blast", 0.9, {"body": [(i * 0.05, (5 * (-1) ** i, 5 * (-1) ** (i + 1), 0), (0, 0, 0.01 * i), 1.0 + 0.02 * i) for i in range(19)],
                                    "crown": [(0, (0, 0, 0), None, 1.0), (0.9, (0, 0, 200), None, 1.35)]})
    _action(arm, "hit_chest", 0.35, {"body": [(0, (0, 0, 0), (0, 0, 0), 1.0), (0.07, (-15, 0, 0), (0, 0.05, 0), 0.9),
                                              (0.35, (0, 0, 0), (0, 0, 0), 1.0)]})
    for name in ("death_a", "death_b"):
        _action(arm, name, 0.8, {"body": [(0, (0, 0, 0), (0, 0, 0), 1.0), (0.5, (60, 0, 40), (0, 0, -0.4), 0.7), (0.8, (80, 0, 50), (0, 0, -0.5), 0.6)]})
    _export(arm, os.path.join(out, "resonant.glb"))


def build_rift_mother(out: str) -> None:
    """균열의 어미(보스): 몸 길이 약 2.6m·폭 1.8m(게임 크기 ×2 → 5m). 앞 몸(머리·집게) + 부푼 배(알주머니·결정) + 다리 여섯."""
    _reset()
    angs = [-35, 0, 35, 145, 180, 215]   # 오른쪽 셋(−x는 왼쪽) → x = cos
    bones = [("root", None, (0, 0, 0), (0, 0, 0.3)), ("body", "root", (0, 0, 0.75), (0, 0, 1.05)),
             ("abdomen", "body", (0, 0.35, 0.8), (0, 1.2, 0.95)), ("head", "body", (0, -0.45, 0.8), (0, -0.85, 0.8)),
             # 낫팔(g1.3.245): 어깨 → 높이 선 팔꿈치 → 앞으로 내리꽂히는 결정 낫(끝이 뼈 끝)
             ("arm_l", "body", (0.26, -0.42, 0.86), (0.6, -0.72, 1.32)), ("claw_l", "arm_l", (0.6, -0.72, 1.32), (0.34, -1.5, 0.5)),
             ("arm_r", "body", (-0.26, -0.42, 0.86), (-0.6, -0.72, 1.32)), ("claw_r", "arm_r", (-0.6, -0.72, 1.32), (-0.34, -1.5, 0.5))]
    legs = []
    for i, a in enumerate(angs):
        t = math.radians(a)
        d = Vector((math.cos(t), math.sin(t) * 0.55, 0)).normalized()
        hip = Vector((0.32 * d.x, 0.35 * math.sin(t) - 0.05, 0.72))
        kn = hip + d * 0.55 + Vector((0, 0, 0.45))
        ft = hip + d * 1.05 + Vector((0, 0, -0.72))
        legs += [(f"leg_{i}_a", "body", tuple(hip), tuple(kn)), (f"leg_{i}_b", f"leg_{i}_a", tuple(kn), tuple(ft))]
    arm = _armature("rift_mother", bones + legs)
    rift_body.build(arm)
    names = [f"leg_{i}" for i in range(6)]
    groups = [0, 1, 0, 1, 0, 1]   # 세 다리씩 번갈아(곤충 걸음)
    breathe = lambda ph: ((0, 0, 0), None, 1.0 + 0.04 * math.sin(ph * math.tau))  # noqa: E731
    k_idle = {"body": _loop(8, 2.4, lambda ph: ((2 * math.sin(ph * math.tau), 0, 0), (0, 0, 0.03 * math.sin(ph * math.tau)), None)),
              "abdomen": _loop(8, 2.4, breathe),
              "arm_l": _loop(8, 2.4, lambda ph: ((6 * math.sin(ph * math.tau), 0, 4), None, None)),
              "arm_r": _loop(8, 2.4, lambda ph: ((6 * math.sin(ph * math.tau + 1), 0, -4), None, None))}
    _action(arm, "z_idle", 2.4, k_idle)
    # 세 다리씩 번갈아(곤충 세발 걸음) — 발끝 결정 침이 땅에 박힌 채 밀린다(g1.3.219 IK, 보폭 걷기 0.77·뛰기 1.95m/s)
    for name, L, st, lift, duty in (("z_walk", 1.1, 0.55, 0.16, 0.65), ("z_run", 0.7, 0.75, 0.24, 0.55)):
        kw = _gait_ik(arm, names, L, st, lift, duty, [0.5 * g for g in groups], 0.04)
        kw["abdomen"] = _loop(8, L, lambda ph: ((3 * math.sin(ph * math.tau * 2), 4 * math.sin(ph * math.tau), 0), None, None))
        _action(arm, name, L, kw)
    # 낳기: 배를 떨며 부풀림(공명체를 낳는 기술 — 전투 스레드가 보스 기술에 쓸 수 있게)
    _action(arm, "atk_spawn", 1.4, {"abdomen": [(i * 0.1, (4 * (-1) ** i, 0, 0), None, 1.0 + 0.1 * math.sin(i / 14 * math.pi)) for i in range(15)],
                                    "body": [(0, (0, 0, 0), None, None), (0.7, (8, 0, 0), None, None), (1.4, (0, 0, 0), None, None)]})
    _action(arm, "hit_chest", 0.45, {"body": [(0, (0, 0, 0), (0, 0, 0), None), (0.1, (-6, 4, 0), (0, 0.08, 0), None), (0.45, (0, 0, 0), (0, 0, 0), None)],
                                     "abdomen": [(0, None, None, 1.0), (0.1, None, None, 0.94), (0.45, None, None, 1.0)]})
    for name, sd in (("death_a", 1), ("death_b", -1)):
        kd = {"body": [(0, (0, 0, 0), (0, 0, 0), None), (0.6, (0, 10 * sd, 0), (0, 0, -0.35), None), (1.6, (0, 14 * sd, 0), (0, 0, -0.55), None)],
              "abdomen": [(0, None, None, 1.0), (1.0, None, None, 0.85), (1.6, None, None, 0.8)]}
        for i in range(6):
            kd[f"leg_{i}_a"] = [(0, (0, 0, 0), None, None), (0.6, (-30, 0, 0), None, None), (1.6, (-60, 0, 10), None, None)]
        _action(arm, name, 1.6, kd)
    rift_clips.build(arm, _action)
    _export(arm, os.path.join(out, "rift_mother.glb"))


def build_aque_eater(out: str) -> None:
    """수로의 포식자(보스): 앞다리 둘과 긴 꼬리로 기는 물짐승. 길이 약 5.9m(게임 크기는 balance의 scale)."""
    _reset()
    arm = _armature("aque_eater", eater_body.bones())
    eater_body.build(arm)
    eater_clips.build(arm, _action)
    _export(arm, os.path.join(out, "aque_eater.glb"))


def build_lamp_eater(out: str) -> None:
    """등불을 삼키는 자(보스): 두 다리로 서서 긴 목을 세운 새 같은 짐승. 선 키 약 3.4m(게임 크기는 balance의 scale)."""
    _reset()
    arm = _armature("lamp_eater", lamp_body.bones())
    lamp_body.build(arm)
    lamp_clips.build(arm, _action)
    _export(arm, os.path.join(out, "lamp_eater.glb"))


def build_colossus_41(out: str) -> None:
    """깨어난 거상 마흔하나(보스): 두 손을 땅 가까이 늘어뜨린 무쇠 짐꾼. 선 키 약 3.0m(게임 크기는 balance의 scale)."""
    _reset()
    arm = _armature("colossus_41", carry_body.bones())
    carry_body.build(arm)
    carry_clips.build(arm, _action)
    _export(arm, os.path.join(out, "colossus_41.glb"))


def build_rust_mother(out: str) -> None:
    """녹물 어미(이름 있는 적): 등에 알을 박고 옆구리에 물알 넷을 단 넓적한 어미. 엎드린 키 약 1.2m(게임 크기는 balance의 scale)."""
    _reset()
    arm = _armature("rust_mother", rust_body.bones())
    rust_body.build(arm)
    rust_clips.build(arm, _action)
    _export(arm, os.path.join(out, "rust_mother.glb"))


def build_puff_lamp(out: str) -> None:
    """부푼 포자등(이름 있는 적): 수로 등을 삼키고 떠오른 포자 갓. 뿌리 끝에서 갓까지 약 1.5m."""
    _reset()
    arm = _armature("puff_lamp", rust_body.puff_bones())
    rust_body.build_puff(arm)
    rust_clips.build_puff(arm, _action)
    _export(arm, os.path.join(out, "puff_lamp.glb"))


def build_half_giant(out: str) -> None:
    """깨다 만 거상(중간 보스): 반은 자연석, 반은 다듬은 흰 돌. 다리 없이 두 손으로 몸을 끈다. 키 약 2.6m(게임 크기는 balance의 scale)."""
    _reset()
    arm = _armature("half_giant", cog_body.bones())
    cog_body.build(arm)
    cog_clips.build(arm, _action)
    _export(arm, os.path.join(out, "half_giant.glb"))


def build_grease_unit(out: str) -> None:
    """기름칠하는 기계(이름 있는 적): 기름통에 미끄럼발 셋, 긴 솔팔, 외눈 등. 키 약 2.0m."""
    _reset()
    arm = _armature("grease_unit", cog_body.grease_bones())
    cog_body.build_grease(arm)
    cog_clips.build_grease(arm, _action)
    _export(arm, os.path.join(out, "grease_unit.glb"))


def build_frost_lamp(out: str) -> None:
    """서리 등(이름 있는 적): 거꾸로 선 언 등이 굳은 사슬 하나로 뛴다. 키 약 2.3m."""
    _reset()
    arm = _armature("frost_lamp", cis_body.bones())
    cis_body.build_frost(arm)
    cis_clips.build(arm, _action)
    _export(arm, os.path.join(out, "frost_lamp.glb"))


def build_ember_eater(out: str) -> None:
    """잿불을 삼킨 것(보스): 삼킨 마을이 엉겨 붙은 네발 숯덩이. 어깨까지 약 2.2m, 지붕 끝 약 3.2m."""
    _reset()
    arm = _armature("ember_eater", ember_body.bones())
    ember_body.build(arm)
    ember_clips.build(arm, _action)
    _export(arm, os.path.join(out, "ember_eater.glb"))


def build_swarm_mother(out: str) -> None:
    """탐식 군체의 어미(보스): 떼가 들어 나르는 떠 있는 몸. 머리까지 약 2.7m, 날개 끝 약 3.2m."""
    _reset()
    arm = _armature("swarm_mother", swarm_body.bones())
    swarm_body.build(arm)
    swarm_clips.build(arm, _action)
    _export(arm, os.path.join(out, "swarm_mother.glb"))


def build_gate_warden(out: str) -> None:
    """마지막 수문장(보스): 속이 빈 문지기의 껍데기. 머리 볏까지 약 3.3m, 창 2.8m, 펼친 덧문 2.6m."""
    _reset()
    arm = _armature("gate_warden", warden_body.bones())
    warden_body.build(arm)
    warden_clips.build(arm, _action)
    _export(arm, os.path.join(out, "gate_warden.glb"))


BUILD = {"gate_warden": build_gate_warden, "swarm_mother": build_swarm_mother, "ember_eater": build_ember_eater, "frost_lamp": build_frost_lamp, "half_giant": build_half_giant, "grease_unit": build_grease_unit, "drone": build_drone, "resonator": build_resonator, "resonant": build_resonant, "rift_mother": build_rift_mother, "aque_eater": build_aque_eater, "lamp_eater": build_lamp_eater, "colossus_41": build_colossus_41, "rust_mother": build_rust_mother, "puff_lamp": build_puff_lamp}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    for n in (a.only.split(",") if a.only else BUILD):
        BUILD[n](a.out)


if __name__ == "__main__":
    main()
