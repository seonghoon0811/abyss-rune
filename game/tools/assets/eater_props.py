"""수로의 포식자 싸움의 물건(g1.3.670): 빛이 흐르는 도관(ae_pipe), 뱉어 낸 빛 덩이(ae_glob).

도관 = 고대 수로가 물이 아니라 빛을 나르던 관. 갈빗대 여덟이 빛 기둥을 붙잡고, 위에서 꺾여 벽 쪽으로 가다 끊겼다.
싸움 자리를 보는 앞쪽(-Y)은 이미 한 번 물어뜯겨 갈빗대가 벌어졌다: 그가 매달릴 자리가 멀리서도 보인다.
빛은 Pipe_Light 하나에만 있어 화면 쪽(src/view/eater_view.gd)이 도관마다 켜고 끈다.

  /tmp/bpy311/bin/python tools/assets/eater_props.py --chars assets/characters
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (mathutils보다 먼저)
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fort_lord as L  # noqa: E402
import stone_giant as S  # noqa: E402

X, Y, Z = S.X, S.Y, S.Z
BRONZE = np.array((0.40, 0.31, 0.19))
WORN = np.array((0.30, 0.33, 0.27))          # 녹청이 앉은 테
STONE = np.array((0.36, 0.35, 0.31))
LIGHT = "foe_glow_eater"
RIBS = 8


def _ring(kit, z0: float, z1: float, r: float, col, k: float = 0.0) -> None:
    kit.block("", [((0, 0, z0), r - k, r - k), ((0, 0, z0 + (z1 - z0) * 0.25), r, r), ((0, 0, z1 - (z1 - z0) * 0.25), r, r), ((0, 0, z1), r - k, r - k)], X, Y, 0.58, 0.018, col)


def pipe(chars: str) -> None:
    b = L.loose(chars)
    st, br, li = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    st.block("", [((0, 0, -0.10), 0.98, 0.98), ((0, 0, 0.16), 0.92, 0.92)], X, Y, 0.58, 0.03, STONE * 0.8, 0.02)
    st.block("", [((0, 0, 0.16), 0.76, 0.76), ((0, 0, 0.40), 0.66, 0.66)], X, Y, 0.58, 0.03, STONE)
    for i in range(4):                                                                 # 바닥으로 파고든 뿌리 관
        a = math.tau * (i + 0.5) / 4
        d = Vector((math.cos(a), math.sin(a), 0))
        br.block("", [(d * 0.62 + Z * 0.52, 0.13, 0.13), (d * 0.90 + Z * 0.34, 0.13, 0.12), (d * 1.10 - Z * 0.08, 0.14, 0.12)], d.cross(Z), Z, 0.5, 0.012, BRONZE * 0.8)
    _ring(br, 0.40, 0.66, 0.58, BRONZE, 0.05)
    _ring(br, 2.72, 2.92, 0.54, WORN, 0.04)
    _ring(br, 3.62, 3.92, 0.60, BRONZE, 0.05)
    li.block("", [((0, 0, 0.60), 0.33, 0.33), ((0, 0, 1.5), 0.36, 0.36), ((0, 0, 3.70), 0.33, 0.33)], X, Y, 0.58, 0)
    for i in range(RIBS):
        a = math.tau * (i + 0.5) / RIBS - math.pi / 2
        d = Vector((math.cos(a), math.sin(a), 0))
        s = d.cross(Z)
        if i in (0, RIBS - 1):                                                         # 물어뜯긴 앞쪽 둘: 가운데가 끊겨 벌어졌다
            w = s * (0.30 if i == 0 else -0.30) * (1 if s.x * (1 if i == 0 else -1) * d.x > 0 else -1)
            br.block("", [(d * 0.47 + Z * 0.62, 0.075, 0.06), (d * 0.54 + Z * 0.95, 0.07, 0.05), (d * 0.86 + w + Z * 1.22, 0.05, 0.035), (d * 1.02 + w * 1.5 + Z * 1.16, 0.02, 0.012)], s, d, 0.3, 0.010, BRONZE * 1.1)
            br.block("", [(d * 0.47 + Z * 2.76, 0.075, 0.06), (d * 0.52 + Z * 2.40, 0.07, 0.05), (d * 0.74 + w * 0.8 + Z * 2.10, 0.05, 0.035), (d * 0.80 + w * 1.3 + Z * 1.90, 0.02, 0.012)], s, d, 0.3, 0.010, BRONZE * 1.1)
        else:
            br.block("", [(d * 0.47 + Z * 0.62, 0.075, 0.06), (d * 0.52 + Z * 1.6, 0.060, 0.055), (d * 0.47 + Z * 2.76, 0.075, 0.06)], s, d, 0.3, 0.010, BRONZE * (0.9 + 0.12 * (i % 2)))
        br.block("", [(d * 0.45 + Z * 2.88, 0.07, 0.06), (d * 0.45 + Z * 3.66, 0.07, 0.06)], s, d, 0.3, 0.010, WORN)
    for z in (1.02, 2.25):                                                             # 뒤쪽만 감싼 테
        for i in range(1, RIBS - 2):
            a0, a1 = (math.tau * (i + 0.5 + k) / RIBS - math.pi / 2 for k in (0, 1))
            p0, p1 = (Vector((math.cos(a), math.sin(a), 0)) * 0.52 + Z * z for a in (a0, a1))
            br.block("", [(p0, 0.055, 0.030), (p1, 0.055, 0.030)], Z, (p1 - p0).cross(Z), 0.3, 0.006, WORN * 0.9)
    # 위: 바깥(+Y)으로 꺾여 가다 끊긴 관
    path = [(0, 0.0, 3.90), (0, 0.06, 4.18), (0, 0.30, 4.46), (0, 0.66, 4.60), (0, 1.20, 4.62)]
    path = [Vector(p) for p in path]
    for i in range(len(path) - 1):
        ax = (path[i + 1] - path[i]).normalized()
        br.block("", [(path[i] - ax * 0.03, 0.46, 0.46), (path[i + 1] + ax * 0.03, 0.44, 0.44)], X, ax.cross(X), 0.58, 0.02, BRONZE * (0.85 if i % 2 else 1.0))
    for i in range(6):                                                                 # 끊긴 끝의 찢긴 날
        a = math.tau * i / 6
        o = Vector((math.cos(a) * 0.38, 0, math.sin(a) * 0.38))
        br.block("", [(path[-1] + o, 0.13, 0.05), (path[-1] + o * 1.2 + Y * (0.16 + 0.14 * (i * 5 % 3)), 0.02, 0.012)], o.cross(Y), o, 0.3, 0.006, BRONZE * 1.2)
    li.block("", [(path[-1] - Y * 0.1, 0.30, 0.30), (path[-1] + Y * 0.10, 0.24, 0.24)], X, Z, 0.58, 0)
    st.done("Pipe_Stone", "boss_marble")
    br.done("Pipe_Bronze", "boss_iron")
    li.done("Pipe_Light", LIGHT)
    b.write(os.path.join(chars, "..", "env", "ae_pipe.glb"))


def glob(chars: str) -> None:
    """게워 낸 빛 한 덩이(반지름 0.4 m): 끈끈한 막에 싸여 일그러진 방울과 떨어져 나온 작은 방울 둘."""
    b = L.loose(chars)
    li = S.Masonry(b)
    for c, r, sq in (((0, 0, 0), 0.40, 0.85), ((0.30, 0.16, 0.20), 0.16, 1.0), ((-0.26, 0.30, -0.10), 0.12, 1.0)):
        secs = []
        for i in range(9):
            t = math.pi * (i + 0.25) / 8.5
            w = r * math.sin(t) * (1 + 0.10 * math.sin(i * 2.3))
            secs.append((Vector(c) + Z * (-math.cos(t) * r * sq), max(w, 0.01), max(w * 0.92, 0.01)))
        li.block("", secs, X, Y, 0.58, 0)
    li.done("Glob", LIGHT)
    b.write(os.path.join(chars, "..", "env", "ae_glob.glb"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    S.GROOVES = S.GROOVES + (LIGHT,)
    pipe(a.chars)
    glob(a.chars)
