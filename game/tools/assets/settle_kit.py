"""거점 마을 물건(g1.3.191) — ruins_kit.py가 불러 makers()에 더한다. 늦불 마을 = 재벽돌로 짓는 사람들.
  st_kiln(재벽돌 가마: 겹겹이 쌓은 둥근 가마 + 불 드는 아궁이 + 바람 구멍 + 옆에 식히는 벽돌) · st_brickrow(말리는 벽돌 줄).
좌표: Blender Z 위, 바닥 가운데 원점, 앞(아궁이) = -y(게임 +z)."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = C = K2 = None
BR, DK, IR, AP, WD, AL = range(6)
MATS = ["ash_brick", "rune_crack", "iron_dark", "ash_pile", "ruin_wood", "alloy_plate"]


def _box(bm, c, s, mat, a=0.0, bevel=0.0): C._box(bm, c, s, Matrix.Rotation(a, 4, "Z"), mat, bevel)


def _tube(bm, prof, mat, n=20, at=(0, 0)):
    K2._loft(bm, [[Vector((math.cos(math.tau * k / n) * r + at[0], math.sin(math.tau * k / n) * r + at[1], z)) for k in range(n)] for z, r in prof], mat, True, True)


def _brick(bm, rng, x, y, z, a):
    _box(bm, (x, y, z + 0.075), (0.34, 0.17, 0.15), BR, a + rng.uniform(-0.05, 0.05), 0.012)


def make_kiln(seed):
    rng = random.Random(seed); bm = bmesh.new()
    n, z, row = 18, 0.0, 0
    prof = lambda h: 1.62 if h < 0.9 else 1.62 * math.sqrt(max(0.05, 1 - ((h - 0.9) / 1.75) ** 2))
    while z < 2.3:                                            # 벽돌 줄: 줄마다 반 장씩 어긋남, 위로 갈수록 오므라듦
        r = prof(z + 0.1)
        for k in range(n):
            a = math.tau * (k + 0.5 * (row % 2)) / n
            front = abs((a + math.pi / 2 + math.pi) % math.tau - math.pi)
            if (z < 0.85 and front < 0.36) or (1.25 < z < 1.45 and k % 5 == 0): continue   # 아궁이 · 바람 구멍
            K2._ann_slab(bm, max(0.1, r - 0.4), r + rng.uniform(-0.025, 0.025), a + 0.012, a + math.tau / n - 0.012, z, z + 0.185, BR, 0.02, 2)
        z += 0.2; row += 1
    _tube(bm, [(0.02, 1.3), (1.2, 1.25), (2.2, 0.5)], DK)
    _tube(bm, [(2.25, 0.5), (2.75, 0.4), (2.8, 0.46), (2.9, 0.44)], BR, 12)   # 굴뚝 목
    for s in (-1, 1): _box(bm, (s * 0.68, -1.72, 0.48), (0.3, 0.42, 0.96), BR, 0, 0.02)
    _box(bm, (0, -1.72, 1.05), (1.75, 0.46, 0.2), AL, 0, 0.02)
    _tube(bm, [(0.0, 0.75), (0.08, 0.5), (0.13, 0.05)], AP, 12, (0.1, -2.1))
    _box(bm, (0.98, -1.85, 0.42), (0.62, 0.05, 0.8), IR, 1.2)                 # 열어 둔 쇠문
    for i in range(3):                                        # 옆에 식히는 벽돌 더미
        for j in range(4 - i):
            for q in range(2): _brick(bm, rng, 1.95 + q * 0.38, 0.55 - (j + i * 0.5) * 0.2, i * 0.155, 0)
    return C._finish("st_kiln", bm, MATS, 0.7)


def make_brickrow(seed):
    """널 위에 세워 말리는 벽돌(2.4m)."""
    rng = random.Random(seed); bm = bmesh.new()
    for y in (-0.3, 0.3): _box(bm, (0, y, 0.04), (2.4, 0.16, 0.08), WD)
    for i in range(9):
        for j in range(2):
            if rng.random() < 0.08: continue
            _box(bm, (-1.05 + i * 0.262, -0.25 + j * 0.5, 0.25), (0.13, 0.34, 0.33), BR, rng.uniform(-0.07, 0.07), 0.012)
    for i in range(3): _brick(bm, rng, -0.8 + i * 0.7, 0.0, 0.415, rng.uniform(-0.2, 0.2) + 1.57)
    return C._finish("st_brickrow", bm, MATS, 0.7)


def makers(ruins_kit, camp_kit, camp_kit2) -> dict:
    global R, C, K2
    R, C, K2 = ruins_kit, camp_kit, camp_kit2
    for name in MATS:
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (0.45, 0.42, 0.38, 1), 0.0, 0.9)
    return {"st_kiln": lambda: make_kiln(811), "st_brickrow": lambda: make_brickrow(812)}
