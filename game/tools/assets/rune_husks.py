"""룬 결정이 끄는 몸(g1.3.409) — Blender(bpy)로 실행한다. build_assets.py build --only rune 이 부른다.

  <bpy python> -I rune_husks.py --chars <game/assets/characters> --body arm|pick|yoke|stilt|hulk|shard|host --out <glb>

왜: 성훈 님 12-23 「몬스터 저거 뭐 좀비냐」 → 카드에서 「A. 룬 결정이 끄는 몸」을 고름. 회색 맨살에 반바지·맨발이던 망자 열 종류를 바꾼다.
이 몸을 움직이는 것은 사람이 아니라 룬이다: 룬이 먹은 자리가 큰 결정으로 자라 먼저 움직이고, 살아 있을 때 옷을 그대로 입은 몸은 그 뒤에 끌려간다.
결정이 먹은 자리가 종류마다 달라 멀리서도 실루엣으로 갈린다.
- arm   오른팔이 칼날 결정(굶주린 망자)                - ash   두 손이 짧은 발톱 결정, 재 벗겨진 맨몸(재 떼)
- dart  가슴에서 창날 결정이 솟아 앞으로 끌고 감(재 떼 달리는 자)  - crawl 다리가 없고 두 팔 결정으로 기어 옴(갱도를 기는 자)
- twin  머리가 결정에 묻히고 두 주먹이 바위 결정(균열 거구)
- pick  오른팔이 곡괭이 결정(광부)
- yoke  등과 목덜미에서 솟은 결정에 매달린 몸(노예)     - stilt 두 팔이 긴 다리 결정, 네 발로 달림(갈망하는 자)
- hulk  왼팔이 바위만 한 결정 주먹(거구)                - shard 허리 위가 통째로 결정(결정에 먹힌 자)
- host  얼굴 절반과 왼어깨만 먹힌 몸, 두 손은 성하다(손에 연장을 쥔 이름 있는 적)
몸 바탕은 야영지 사람(MakeHuman CC0, mh_human.py)이라 뼈대·무게·질감 좌표가 주인공과 같다.
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402

BASE = {"arm": "camp_m_coat", "pick": "camp_smith", "yoke": "camp_m", "stilt": "camp_m_hood", "hulk": "camp_smith",
        "shard": "camp_m_coat", "ash": "camp_m", "dart": "camp_m", "crawl": "camp_m", "twin": "camp_smith", "host": "camp_m_hood_coat"}
TRIS = 7000          # 몸(결정 빼고) 삼각형 — 한 화면에 마흔이 선다
RENAME = {"hero_skin": "ghoul_skin", "camp_eyes": "ghoul_eyes", "camp_coat": "husk_coat", "npc_cloth_mh": "husk_cloth",
          "camp_leather": "foe_leather", "hero_hair": "husk_hair"}
ARM_Y, ARM_Z = 0.07, 1.46     # T자로 편 팔의 축
ELBOW, WRIST = 0.44, 0.68

# 몸에서 덜어 낼 자리: 결정이 먹은 살과 옷. c = 면 가운데(왼쪽 +x, 앞 −y, 위 +z)
CUT = {
    "arm": lambda c: c.x < -ELBOW + 0.03,
    "pick": lambda c: c.x < -ELBOW - 0.05,
    "yoke": lambda c: False,
    "stilt": lambda c: abs(c.x) > ELBOW - 0.02,
    "hulk": lambda c: c.x > ELBOW - 0.08,
    "shard": lambda c: c.z > 1.2 or abs(c.x) > 0.3,
    "ash": lambda c: abs(c.x) > WRIST - 0.04,
    "dart": lambda c: False,
    "crawl": lambda c: abs(c.x) > ELBOW - 0.02 or c.z < 0.62,
    "twin": lambda c: abs(c.x) > ELBOW - 0.08 or c.z > 1.55,
    "host": lambda c: False,
}


def fan(rng: random.Random, n: int, at, spread: float, toward, wide: float, ln: tuple, r: tuple) -> list:
    """한자리에서 부챗살로 돋은 결정 n개: [자리, 방향, 길이, 굵기]."""
    out = []
    for _ in range(n):
        p = Vector(at) + Vector([rng.uniform(-spread, spread) for _ in range(3)])
        d = Vector(toward).normalized() + Vector([rng.uniform(-wide, wide) for _ in range(3)])
        k = rng.random()
        out.append((p, d, ln[0] + (ln[1] - ln[0]) * k, r[0] + (r[1] - r[0]) * k))
    return out


def crystals(body: str) -> dict[str, list]:
    """뼈마다 돋은 결정 {뼈: [(자리, 방향, 길이, 굵기, 납작함)…]}."""
    g = random.Random({"arm": 1, "pick": 2, "yoke": 3, "stilt": 4, "hulk": 5, "shard": 6, "host": 7, "ash": 8, "dart": 9, "crawl": 10, "twin": 11}[body])
    face = [((-.045, -.055, 1.69), (-.45, -.75, .5), .16, .055), ((-.07, -.01, 1.72), (-.8, .1, .8), .2, .05), ((-.05, -.06, 1.62), (-.6, -.8, -.1), .12, .042),
            ((-.02, -.05, 1.75), (-.2, -.5, 1), .15, .045)]
    if body == "arm":   # 칼날 하나가 주인, 곁가지는 팔꿈치 쪽으로 젖혀져 있다
        blade = [((-.36, ARM_Y, ARM_Z), (-1, 0, -.02), 1.08, .115, .5), ((-.38, ARM_Y, ARM_Z), (-1, -.34, .12), .68, .07), ((-.38, ARM_Y, ARM_Z), (-1, .3, .16), .6, .07),
                 ((-.36, ARM_Y, ARM_Z), (-.7, .1, .7), .34, .055), ((-.36, ARM_Y, ARM_Z), (-.7, .5, -.4), .3, .05)]
        return {"lowerarm_r": blade, "Head": face,
                "clavicle_r": [((-.2, .08, 1.5), (-.35, .4, 1), .44, .07), ((-.27, .06, 1.48), (-.8, .1, .8), .32, .055), ((-.13, .14, 1.44), (-.1, 1, .7), .34, .055), ((-.2, 0, 1.46), (-.5, -.8, .6), .22, .045)]}
    if body == "pick":   # 팔 끝에서 양쪽으로 갈라진 곡괭이 날
        x = -.8
        head = [((-.36, ARM_Y, ARM_Z), (-1, 0, 0), .56, .06), ((x, ARM_Y, ARM_Z), (-.18, -1, 0), .62, .085, .6), ((x, ARM_Y, ARM_Z), (-.1, 1, 0), .4, .075, .6), ((x + .02, ARM_Y, ARM_Z), (-1, 0, .1), .2, .07)]
        return {"lowerarm_r": head, "Head": face[:2],
                "spine_03": fan(g, 5, (-.1, .15, 1.38), .06, (-.3, 1, .6), .4, (.14, .34), (.035, .06)), "clavicle_r": [((-.22, .06, 1.49), (-.5, .1, 1), .26, .055)]}
    if body == "yoke":   # 목덜미에서 위로 솟아 몸을 낚아 올린 갈고리
        up = [((0, .12, 1.46), (0, .32, 1), .86, .1), ((.07, .13, 1.42), (.42, .45, 1), .62, .075), ((-.07, .13, 1.42), (-.42, .45, 1), .66, .075),
              ((.12, .12, 1.36), (.9, .5, .7), .4, .06), ((-.12, .12, 1.36), (-.9, .5, .7), .38, .06), ((0, .14, 1.26), (0, 1, .3), .3, .055), ((.03, .14, 1.16), (.2, 1, 0), .2, .045)]
        return {"spine_03": up, "Head": [((0, .07, 1.68), (0, 1, .8), .22, .05), ((.03, .05, 1.74), (.2, .7, 1), .17, .04)]}
    if body == "stilt":   # 팔꿈치 아래가 창 같은 다리 결정
        out = {}
        for s, n in ((1, "l"), (-1, "r")):
            out["lowerarm_" + n] = [((s * .4, ARM_Y, ARM_Z), (s, 0, 0), .86, .075, .7), ((s * .42, ARM_Y, ARM_Z), (s, .4, .1), .4, .05), ((s * .42, ARM_Y, ARM_Z), (s * .3, .9, .2), .24, .045)]
        out["spine_02"] = fan(g, 6, (0, .13, 1.3), .07, (0, 1, .5), .5, (.12, .34), (.035, .06))
        out["Head"] = [((0, -.09, 1.67), (0, -1, .25), .15, .06), ((.03, -.08, 1.63), (.5, -1, -.2), .11, .045), ((-.03, -.08, 1.71), (-.4, -1, .5), .13, .045)]
        return out
    if body == "hulk":   # 바위만 한 주먹 + 그쪽으로 기운 어깨
        fist = fan(g, 10, (.76, ARM_Y, ARM_Z), .08, (1, 0, 0), 1.0, (.26, .44), (.1, .17)) + [((.34, ARM_Y, ARM_Z), (1, 0, 0), .5, .13), ((.8, ARM_Y, ARM_Z), (1, -.2, 0), .3, .16)]
        return {"lowerarm_l": fist, "upperarm_l": [((.24, ARM_Y, ARM_Z), (.5, .3, 1), .34, .08), ((.32, ARM_Y, ARM_Z), (.7, .8, .5), .28, .07)],
                "clavicle_l": fan(g, 6, (.14, .1, 1.48), .06, (.35, .7, 1), .35, (.26, .56), (.06, .1)), 
                "Head": [((.05, -.05, 1.69), (.5, -.7, .5), .17, .055), ((.07, 0, 1.73), (.8, .1, .8), .2, .05)]}
    if body == "shard":   # 허리 위로 사람은 없다
        crown = [((0, .02, 1.1), (.05, .05, 1), .86, .17), ((.1, .02, 1.12), (.45, -.1, 1), .7, .12), ((-.1, .03, 1.12), (-.5, .05, 1), .74, .12), ((0, .1, 1.12), (.1, .7, 1), .62, .11), ((0, -.06, 1.12), (-.1, -.55, 1), .56, .11),
                 ((.14, .04, 1.1), (1, .1, .5), .46, .09), ((-.14, .04, 1.1), (-1, -.1, .5), .5, .09)]
        return {"spine_02": crown, "lowerarm_l": [((.3, ARM_Y, ARM_Z), (1, 0, 0), .5, .06)], "lowerarm_r": [((-.3, ARM_Y, ARM_Z), (-1, 0, 0), .56, .06)],
                "upperarm_l": [((.12, ARM_Y, ARM_Z), (1, 0, 0), .36, .075)], "upperarm_r": [((-.12, ARM_Y, ARM_Z), (-1, 0, 0), .36, .075)], "thigh_l": [((.12, 0, .84), (.6, -.8, .4), .18, .045)]}
    if body == "ash":
        out = {}
        for s, n in ((1, "l"), (-1, "r")):
            out["hand_" + n] = [((s * .64, ARM_Y - .02 * i, ARM_Z), (s, d, -.1), ln, .032) for i, d, ln in ((-1, .45, .3), (0, .08, .42), (1, -.25, .38), (2, -.6, .26))]
        out["Head"] = [((0, -.09, 1.58), (0, -1, -.5), .2, .05), ((.04, -.07, 1.58), (.5, -1, -.5), .14, .04), ((-.04, -.07, 1.58), (-.5, -1, -.5), .14, .04)]   # 턱이 먹혔다
        out["spine_02"] = [((0, .11, z), (0, 1, .35), .17, .04) for z in (1.16, 1.26)]
        out["spine_03"] = [((0, .13, z), (0, 1, .5), .2, .045) for z in (1.36, 1.44)]
        return out
    if body == "dart":
        return {"spine_03": [((0, -.02, 1.32), (0, -1, .12), .78, .1, .7), ((.07, -.04, 1.28), (.42, -1, -.1), .5, .065), ((-.07, -.04, 1.28), (-.42, -1, -.1), .46, .065), ((.05, -.04, 1.38), (.35, -1, .6), .4, .06),
                             ((-.05, -.04, 1.38), (-.4, -1, .55), .42, .06), ((0, .12, 1.34), (.1, 1, .1), .34, .07), ((-.05, .12, 1.28), (-.4, 1, -.2), .22, .05)]}
    if body == "crawl":
        out = {}
        for s, n in ((1, "l"), (-1, "r")):
            out["lowerarm_" + n] = [((s * .4, ARM_Y, ARM_Z), (s, 0, 0), .86, .085, .7), ((s * .44, ARM_Y, ARM_Z), (s * .6, .6, .5), .3, .055)]
        for i, (bone, z) in enumerate((("pelvis", .98), ("spine_01", 1.08), ("spine_02", 1.2), ("spine_03", 1.32), ("spine_03", 1.44))):   # 등뼈를 따라 돋은 지느러미
            out.setdefault(bone, []).append(((0, .1, z), (0, 1, .6), .26 + .06 * i, .055 + .006 * i))
        out["thigh_l"] = [((.1, .03, .68), (.1, .1, -1), .34, .075)]
        out["thigh_r"] = [((-.1, .03, .68), (-.1, .1, -1), .46, .075)]
        return out
    if body == "twin":
        out = {"neck_01": [((0, .04, 1.5), (0, -.15, 1), .5, .12), ((.07, .03, 1.5), (.5, -.3, 1), .36, .085), ((-.07, .05, 1.5), (-.55, .1, 1), .42, .09), ((0, -.02, 1.52), (.1, -1, .7), .26, .07)]}
        for s, n in ((1, "l"), (-1, "r")):
            out["lowerarm_" + n] = [((s * .34, ARM_Y, ARM_Z), (s, 0, 0), .76, .1), *fan(g, 7, (s * .96, ARM_Y, ARM_Z), .06, (s, 0, 0), .9, (.18, .34), (.08, .13))]
            out["clavicle_" + n] = [((s * .16, .1, 1.46), (s * .6, .5, 1), .42, .085), ((s * .24, .06, 1.46), (s, .2, .7), .3, .07)]
        return out
    mirror = [((-p[0], p[1], p[2]), (-d[0], d[1], d[2]), ln, r) for p, d, ln, r in face]
    return {"Head": mirror, "clavicle_l": [((.2, .04, 1.5), (.45, -.1, 1), .3, .065), ((.27, .04, 1.48), (.9, 0, .7), .24, .055), ((.16, -.04, 1.46), (.4, -.9, .5), .2, .05)],
            "upperarm_l": [((.32, ARM_Y, ARM_Z), (.5, -.2, 1), .18, .05)]}


def crystal(bm, at, d, ln: float, r: float, rng: random.Random, flat: float = 1.0) -> None:
    """육각 결정 하나: 몸에 묻힌 밑동, 굵어졌다가 비스듬히 깎인 끝."""
    d = Vector(d).normalized()
    at = Vector(at)
    u = d.orthogonal().normalized() if abs(d.y) > 0.9 else d.cross(Vector((0, 1, 0))).normalized()
    v = d.cross(u)
    rings = []
    for t, k in ((0.0, 0.6), (0.28, 1.0), (0.74, 0.7)):
        rings.append([bm.verts.new(at + d * ln * t + (u * math.cos(a) + v * math.sin(a) * flat) * r * k * rng.uniform(0.86, 1.14))
                      for a in (math.tau * i / 6 for i in range(6))])
    tip = bm.verts.new(at + d * ln + u * r * rng.uniform(-0.35, 0.35))
    uv = bm.loops.layers.uv.verify()   # rune_husk.gdshader의 좌표: u = 면 번호 + 면을 가로지른 자리, v = 밑동 0 ~ 끝 1
    first = 6 * (len(bm.faces) // 24)

    def face(verts, i: int, uvs) -> None:
        for lp, (a, t) in zip(bm.faces.new(verts).loops, uvs):
            lp[uv].uv = (first + i + 0.001 + 0.998 * a, t)

    for a, b, t0, t1 in ((rings[0], rings[1], 0.0, 0.28), (rings[1], rings[2], 0.28, 0.74)):
        for i in range(6):
            face((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i]), i, ((0, t0), (1, t0), (1, t1), (0, t1)))
    for i in range(6):
        face((rings[2][i], rings[2][(i + 1) % 6], tip), i, ((0, 0.74), (1, 0.74), (0.5, 1.0)))


def boots(o) -> None:
    """맨발에 가죽 신을 신긴다: 정강이 중간부터 아래 살갗 면을 가죽으로 바꾸고 조금 두껍게."""
    names = [m.name for m in o.data.materials]
    if "ghoul_skin" not in names or "foe_leather" not in names:
        return
    skin, hide = names.index("ghoul_skin"), names.index("foe_leather")
    grow = set()
    for p in o.data.polygons:
        if p.material_index == skin and p.center.z < 0.3:
            p.material_index = hide
            grow.update(p.vertices)
    for i in grow:
        v = o.data.vertices[i]
        v.co += v.normal * (0.012 if v.co.z > 0.03 else 0.004)


def build(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = H._import(os.path.join(a.chars, BASE[a.body] + ".glb"))
    arm = next(o for o in objs if o.type == "ARMATURE")
    body = next(o for o in objs if o.type == "MESH" and o.vertex_groups)
    for o in [o for o in bpy.data.objects if o.type == "MESH" and o is not body]:
        bpy.data.objects.remove(o)
    for m in body.data.materials:
        m.name = RENAME[m.name.split(".")[0]]
    names = [m.name for m in body.data.materials]
    cut = CUT[a.body]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    gone = [f for f in bm.faces if cut(f.calc_center_median()) or (a.body == "arm" and names[f.material_index] == "ghoul_eyes" and f.calc_center_median().x < 0)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(body.data)
    bm.free()
    if a.body == "hulk":   # 통째로 굵은 몸: 팔과 윗몸을 법선 쪽으로 불린다(머리와 앞치마 자락은 그대로)
        for v in body.data.vertices:
            v.co += v.normal * 0.045 * max(0.0, min(1.0, (1.56 - v.co.z) / 0.1)) * max(0.12, min(1.0, (v.co.z - 0.7) / 0.3))
    boots(body)
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    if tris > TRIS:
        H._decimate(body, TRIS / tris)
    rng = random.Random(11)
    for bone, specs in crystals(a.body).items():
        bm = bmesh.new()
        for s in specs:
            crystal(bm, *s[:4], rng, *s[4:])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        o = H._new_object("Rune_" + bone, bm, ["husk_rune"], arm)
        o.data.uv_layers[0].name = body.data.uv_layers.active.name   # 이름이 같아야 합칠 때 한 벌로 이어진다
        for p in o.data.polygons:
            p.use_smooth = False
        H._skin(o, arm, [{bone: 1.0}] * len(o.data.vertices))
    H._join_skinned(arm)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True, export_morph=False, export_yup=True,
                              export_image_format="NONE", export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--chars", required=True)
    p.add_argument("--body", required=True, choices=sorted(BASE))
    p.add_argument("--out", required=True)
    build(p.parse_args())


if __name__ == "__main__":
    main()
