"""얼음 갇힌 저수조의 이름 있는 적의 뼈대와 몸(g1.3.695).

서리 등(frost_lamp): 저수조 천장에 매달려 있던 등이 얼어 떨어졌다. 거꾸로 선 채, 매달던 사슬이 굳은 것을 다리 삼아 뛰어다닌다.
  갓 = 아래(종 모양 쇠갓) · 유리통 = 가운데, 바람에 쏠린 채 굳은 호박빛 불꽃이 아래로 뻗어 있다 · 받침 접시 = 위
  접시 가장자리의 고드름은 매달려 있을 때 아래로 자란 것이라 지금은 위로 솟았다 · 한쪽 옆구리는 얼음이 덮어 갈기처럼 뻗는다
  발 = 천장에 걸려 있던 갈고리 · 앞 = 여닫는 유리문 하나(문이 열리면 언 빛이 줄기로 나온다)
본 것: 바이칼 호숫가의 얼어붙은 등대와 난간, 뒤집힌 샹들리에, 외다리로 뛰는 가라카사.
단위 = 뼈대 m(게임 크기는 balance의 scale). 앞 = Blender −Y.

  /tmp/bpy311/bin/python -I tools/assets/creature_kit.py --out assets/characters/creatures --only frost_lamp
"""
import math

import numpy as np
from mathutils import Vector

import stone_giant as S
from cog_body import _Bare, shapes

X, Y, Z = S.X, S.Y, S.Z
IRON, WORN = (0.085, 0.095, 0.105), (0.17, 0.165, 0.155)
BRASS = (0.30, 0.215, 0.115)
HOARF = (0.55, 0.62, 0.66)                         # 서리 앉은 쇠
LIGHT = "frost_light"
LINKS, FOOT, HIP = 6, 0.16, 1.00                   # 사슬 고리 수, 갈고리 윗끝, 갓 꼭지
CORE = (0.0, 0.0, 1.62)


def bones() -> list:
    out = [("root", None, (0, 0, 0), (0, 0, 0.1)), ("body", "root", (0, 0, 1.55), (0, 0, 2.0)), ("door", "body", (0.23, -0.30, 1.62), (0.23, -0.30, 1.90)),
           ("hook", "root", (0, 0, FOOT), (0, 0, 0.0))]
    step = (HIP - FOOT) / LINKS
    for i in range(LINKS):
        z = HIP - step * (i + 0.5)
        out.append((f"c{i}", "root", (0, 0, z + step * 0.5), (0, 0, z - step * 0.5)))
    for s, x in (("l", 1), ("r", -1)):
        out.append((f"drop_{s}", "body", (x * 0.50, 0.02, 1.30), (x * 0.50, 0.02, 0.96)))
    return out


def _shard(kit, bone, p, d, length, r, twist, col, tip=0.12) -> None:
    """얼음 결정 하나: 비틀린 여섯모 기둥이 끝에서 비스듬히 잘린다."""
    p, d = Vector(p), Vector(d).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    c, s = math.cos(twist), math.sin(twist)
    u, v = u * c + v * s, v * c - u * s
    kit.block(bone, [(p, r * 0.92, r * 0.72), (p + d * length * 0.30, r, r * 0.80), (p + d * length * 0.72, r * 0.70, r * 0.56), (p + d * length, r * tip, r * tip)], u, v, 0.45, 0, col)


def build_frost(arm) -> None:
    b = _Bare(arm, 48)
    fe, br, ice, li = S.Masonry(b), S.Masonry(b), S.Masonry(b), S.Masonry(b)
    drum, lathe, rod, hoop = shapes(b)
    # 발: 천장 갈고리. 둥근 고리가 바닥을 딛고 끝이 앞으로 말린다
    pts = [Vector((0, -0.15 * math.sin(a), 0.155 - 0.15 * math.cos(a) * 0.9)) for a in (math.radians(d) for d in range(-150, 111, 26))]
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        w = 0.050 - 0.0022 * i
        fe.block("hook", [(p, w, w * 0.9), (q, w - 0.0022, w * 0.9)], X, (q - p).cross(X), 0.4, 0, WORN)
    drum(fe, "hook", (0, 0.0, 0.29), Z, 0.050, 0.030, IRON, 0.004)
    # 다리: 굳은 사슬 고리 여섯. 고리마다 얼음이 물렸다
    step = (HIP - FOOT) / LINKS
    for i in range(LINKS):
        z = HIP - step * (i + 0.5)
        ax = X if i % 2 else Y
        side = Y if i % 2 else X
        ring = [Vector((0, 0, z)) + side * 0.088 * math.cos(a) + Z * 0.106 * math.sin(a) for a in (math.tau * k / 10 for k in range(11))]
        for p, q in zip(ring, ring[1:]):
            fe.block(f"c{i}", [(p, 0.031, 0.031), (q, 0.031, 0.031)], ax, (q - p).cross(ax), 0.4, 0, WORN if i % 2 else IRON)
        for k in range(2):
            a = 2.4 * i + 2.6 * k
            _shard(ice, f"c{i}", (0.03 * math.cos(a), 0.03 * math.sin(a), z), (math.cos(a), math.sin(a), 0.7 - 0.5 * k), 0.13 + 0.03 * ((i + k) % 3), 0.034, a, HOARF)
    # 갓: 종 모양 쇠갓이 뒤집혀 유리통을 받친다. 골 열둘
    lathe(fe, "body", Z, [((0, 0, 0.93), 0.055), ((0, 0, 0.99), 0.085), ((0, 0, 1.03), 0.075), ((0, 0, 1.08), 0.150), ((0, 0, 1.17), 0.265), ((0, 0, 1.27), 0.385), ((0, 0, 1.335), 0.445), ((0, 0, 1.36), 0.450), ((0, 0, 1.37), 0.36)], IRON, 24)
    for k in range(12):
        a = math.tau * k / 12
        o = Vector((math.cos(a), math.sin(a), 0))
        fe.block("body", [(o * 0.160 + Z * 1.075, 0.012, 0.012), (o * 0.280 + Z * 1.165, 0.016, 0.014), (o * 0.400 + Z * 1.265, 0.018, 0.014), (o * 0.460 + Z * 1.345, 0.020, 0.016)], o.cross(Z), (o * 0.6 - Z * 0.8), 0.2, 0, BRASS if k % 3 == 0 else WORN)
    hoop(br, "body", (0, 0, 1.352), Z, 0.452, 0.018, 0.020, BRASS, 24)
    # 유리통: 기둥 여덟 사이의 언 유리. 앞 둘은 문이라 비운다
    n = 8
    for k in range(n):
        a = math.radians(-90 + 22.5 + 360 / n * k)
        o = Vector((math.cos(a), math.sin(a), 0))
        fe.block("body", [(o * 0.335 + Z * 1.36, 0.017, 0.020), (o * 0.335 + Z * 1.88, 0.017, 0.020)], o.cross(Z), o, 0.2, 0.003, WORN)
    for z in (1.45, 1.80):
        hoop(fe, "body", (0, 0, z), Z, 0.342, 0.012, 0.012, IRON, 24, (-62, 242))
    # 문: 얼음꽃 핀 둥근 창틀
    hoop(br, "door", (0.0, -0.345, 1.62), Y, 0.235, 0.028, 0.028, BRASS, 20)
    for d in (0, 60, 120):
        o = Vector((math.cos(math.radians(d + 90)), 0, math.sin(math.radians(d + 90))))
        c = Vector((0.0, -0.345, 1.62))
        fe.block("door", [(c - o * 0.23, 0.010, 0.010), (c + o * 0.23, 0.010, 0.010)], o.cross(Y), Y, 0.2, 0, WORN)
        for s in (-1, 1):
            for w in (-1, 1):                                                                   # 살마다 곁가지: 눈꽃
                p = c + o * 0.115 * s
                fe.block("door", [(p, 0.006, 0.008), (p + (o * s + o.cross(Y) * w).normalized() * 0.055, 0.005, 0.008)], Y, (o * s + o.cross(Y) * w).cross(Y), 0.2, 0, HOARF)
    for z in (1.54, 1.70):
        drum(br, "door", (0.225, -0.325, z), Z, 0.020, 0.030, BRASS, 0)
    # 언 불꽃: 옆으로 쏠린 혀 넷. 매달려 있을 때 위로 타던 것이라 지금은 아래로 뻗는다
    for k, (dx, dy, ln, r) in enumerate(((0.10, 0.0, 0.47, 0.165), (-0.12, 0.05, 0.36, 0.115), (0.02, -0.12, 0.34, 0.110), (0.19, -0.05, 0.27, 0.085))):
        rows, base = [], Vector((dx * 0.4, dy * 0.4, 1.84))
        for i, (u, w) in enumerate(((0, 0.45), (0.16, 0.95), (0.36, 1.0), (0.62, 0.62), (0.84, 0.28), (1.0, 0.05))):
            rows.append((base + Vector((dx * 1.2 * u * u + 0.022 * math.sin(5 * u + k), dy * u, -ln * u)), r * w, r * w * 0.85))
        li.block("body", rows, X, Y, 0.55, 0)
    drum(br, "body", (0, 0, 1.865), Z, 0.11, 0.025, BRASS)
    # 받침 접시(지금은 위): 세 겹 테와 끊긴 기름받이, 위로 솟은 고드름
    lathe(fe, "body", Z, [((0, 0, 1.87), 0.36), ((0, 0, 1.90), 0.44), ((0, 0, 1.935), 0.455), ((0, 0, 1.955), 0.40), ((0, 0, 1.99), 0.24), ((0, 0, 2.02), 0.10)], IRON, 24)
    hoop(br, "body", (0, 0, 1.915), Z, 0.458, 0.016, 0.018, BRASS, 24)
    lathe(br, "body", Z, [((0, 0, 2.01), 0.07), ((0, 0, 2.05), 0.085), ((0, 0, 2.09), 0.045), ((0, 0, 2.13), 0.06), ((0, 0, 2.17), 0.012)], BRASS, 14)
    for k in range(19):
        a = math.tau * k / 19 + 0.1 * math.sin(3 * k)
        side = 0.5 + 0.5 * math.cos(a - math.radians(40))                                       # 왼뒤가 길다
        ln = 0.10 + 0.17 * ((k * 7) % 5) / 4 + 0.22 * side ** 2
        r0 = 0.43 - 0.03 * (k % 2)
        _shard(ice, "body", (r0 * math.cos(a), r0 * math.sin(a), 1.93), (0.10 * math.cos(a), 0.10 * math.sin(a), 1), ln, 0.026 + 0.018 * side, a, HOARF, 0.08)
    # 얼음 갈기: 왼쪽 뒤를 덮고 바람 불던 쪽으로 뻗는다
    rng = np.random.default_rng(7)
    for k in range(24):
        a = math.radians(48 + rng.normal(0, 34))
        z = 1.20 + 0.72 * rng.random()
        o = Vector((math.cos(a), math.sin(a), 0))
        d = o * 0.8 + Vector((0.55, 0.45, 0.30 + 0.35 * (z - 1.5)))
        _shard(ice, "body", o * (0.37 + 0.05 * rng.random()) + Z * z, d, 0.26 + 0.46 * rng.random() ** 1.4, 0.060 + 0.055 * rng.random(), rng.uniform(0, 3), HOARF)
    for k in range(9):                                                                          # 밑을 메운 얼음 덩이
        a = math.radians(6 + 11 * k)
        o = Vector((math.cos(a), math.sin(a), 0))
        _shard(ice, "body", o * 0.40 + Z * (1.34 + 0.05 * (k % 3)), o * 0.25 + Z * (1 if k % 2 else -0.4), 0.34, 0.115, 0.7 * k, HOARF, 0.45)
    # 양옆의 늘어진 유리 추: 뛸 때마다 부딪친다
    for s, x in (("l", 1), ("r", -1)):
        rod(fe, "body", (x * 0.43, 0.02, 1.35), (x * 0.50, 0.02, 1.33), 0.012, 0.010, WORN)
        for i in range(3):
            hoop(fe, f"drop_{s}", (x * 0.50, 0.02, 1.27 - 0.052 * i), Y if i % 2 else X, 0.026, 0.007, 0.007, WORN, 8)
        _shard(ice, f"drop_{s}", (x * 0.50, 0.02, 1.13), (0, 0, -1), 0.26, 0.045, 0.4, HOARF, 0.10)
        li.block(f"drop_{s}", [((x * 0.50, 0.02, 1.10), 0.012, 0.012), ((x * 0.50, 0.02, 0.98), 0.012, 0.012)], X, Y, 0.4, 0)
    fe.done("Frost_Iron", "boss_iron")
    br.done("Frost_Brass", "boss_iron")
    ice.done("Frost_Ice", "boss_ice")
    li.done("Frost_Light", LIGHT)
