"""기단의 수호자(g1.3.661): 대성당 맨 아래에서 하늘의 빛을 모으던 고리 셋을 떠받치고 선 고대 장치.

사람도 거인도 아니다. 기둥이 걷는 몸이다: 발 = 기둥 받침, 다리와 몸통 = 홈을 판 기둥, 어깨 = 고리 축, 머리 = 구멍 뚫린 쐐기돌,
손 자리에는 고리를 받치는 두 갈래 멍에. 거상(stone_giant.py)의 각진 덩이·해 고리·주먹과 닮지 않게, 세로 홈과 둥근 마디로만 짓는다.
몸통의 쪽 사이로 모아 둔 하늘빛(진주)이 새고, 허리에 두른 돌판 여섯에 왕국 여섯의 색이 하나씩 박혔다.

  /tmp/bpy311/bin/python tools/assets/ring_keeper.py --chars assets/characters
→ foe_ring_keeper.glb(뼈대 = foe_colossus.glb 그대로), env/rk_ring_0~2.glb(고리 셋, 게임 안 크기 m), env/rk_stone.glb(끌려 내려오는 돌)
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (bmesh·mathutils보다 먼저)
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import giant_body as G  # noqa: E402
import stone_giant as S  # noqa: E402

MARBLE = np.array((0.300, 0.305, 0.315))   # 볕을 못 본 흰 돌
SHADE = np.array((0.110, 0.118, 0.140))    # 안쪽 돌
BRONZE = (0.095, 0.080, 0.060)
PEARL = "foe_glow_pearl"
SIX = [f"foe_glow_six_{k}" for k in range(6)]
X, Y, Z = S.X, S.Y, S.Z
RINGS = ((1.55, 24), (2.15, 30), (2.80, 36))   # 반지름 m, 조각 수


def fluted(kit, bone: str, a, c, r0: float, r1: float, n: int, u, belly: float = 0.0, col=MARBLE, gap: float = 0.80, flat: float = 1.0) -> None:
    """세로 쪽 n개를 둥글게 세운 기둥. a·c = 두 끝, belly = 가운데가 부른 만큼, flat = 둘째 축의 납작한 비율."""
    a, c, u = Vector(a), Vector(c), Vector(u).normalized()
    d = (c - a).normalized()
    v = d.cross(u).normalized()
    for i in range(n):
        k = math.tau * (i + 0.5) / n
        out = u * math.cos(k) + v * math.sin(k) * flat
        side = d.cross(out).normalized()
        nor = side.cross(d).normalized()
        secs = []
        for t in (0.0, 0.5, 1.0):
            r = r0 + (r1 - r0) * t + belly * math.sin(math.pi * t)
            secs.append((a + (c - a) * t + out * r * 0.86, r * math.pi / n * gap, r * 0.16))
        kit.block(bone, secs, side, nor, 0.42, 0.0045, col)


def drum(kit, bone: str, a, c, r0: float, r1: float, col, bevel: float = 0.005) -> None:
    d = (Vector(c) - Vector(a)).normalized()
    u = d.cross(Vector((0.2, 0.3, 1)) if abs(d.z) < 0.9 else X).normalized()
    kit.block(bone, [(a, r0, r0), (c, r1, r1)], u, d.cross(u), 0.58, bevel, col)


def keeper(b: G.Body) -> None:
    st, iron, gl = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    six = [S.Masonry(b) for _ in range(6)]
    glow = (1, 1, 1)
    # 몸통 = 홈 판 기둥. 쪽 사이로 속의 빛이 샌다
    drum(gl, "spine_02", (0, 0.03, 1.14), (0, 0.03, 1.30), 0.098, 0.128, glow, 0)
    drum(gl, "spine_03", (0, 0.045, 1.30), (0, 0.05, 1.47), 0.130, 0.150, glow, 0)
    drum(iron, "spine_01", (0, 0.03, 1.02), (0, 0.03, 1.15), 0.125, 0.112, BRONZE)
    fluted(st, "spine_02", (0, 0.03, 1.135), (0, 0.04, 1.292), 0.158, 0.196, 11, X, 0.004, flat=0.84)
    fluted(st, "spine_03", (0, 0.04, 1.306), (0, 0.055, 1.470), 0.200, 0.232, 13, X, 0.010, flat=0.84)
    for z, r, bone in ((1.128, 0.150, "spine_01"), (1.299, 0.196, "spine_02")):
        iron.block(bone, [((0, 0.035, z - 0.012), r, r * 0.86), ((0, 0.035, z + 0.012), r, r * 0.86)], X, Y, 0.55, 0.004, BRONZE)
    # 기둥머리: 위로 갈수록 넓어지는 판 셋 위에 어깨와 쐐기돌이 얹혔다
    for z, h, w, d in ((1.485, 0.018, 0.205, 0.180), (1.522, 0.020, 0.250, 0.205), (1.566, 0.024, 0.300, 0.175)):
        st.block("spine_03", [((0, 0.060, z - h), w * 0.94, d * 0.94), ((0, 0.060, z + h), w, d)], X, Y, 0.16, 0.007, panel=0.0)
    for x in (-0.20, -0.10, 0.0, 0.10, 0.20):
        gl.block("spine_03", [((x - 0.026, -0.117, 1.568), 0.008, 0.004), ((x + 0.026, -0.117, 1.568), 0.008, 0.004)], Z, Y, bevel=0)
    # 머리 = 구멍 뚫린 쐐기돌: 아래는 좁고 위는 넓다. 구멍 안에 작은 고리와 빛
    drum(iron, "neck_01", (0, 0.045, 1.58), (0, 0.035, 1.66), 0.060, 0.050, BRONZE)
    for x in (1, -1):
        st.block("Head", [((x * 0.040, 0.02, 1.640), 0.030, 0.062), ((x * 0.102, 0.02, 1.745), 0.040, 0.070), ((x * 0.128, 0.02, 1.850), 0.040, 0.070), ((x * 0.112, 0.02, 1.945), 0.050, 0.064)], X, Y, 0.30, 0.007)
    st.block("Head", [((-0.150, 0.02, 1.985), 0.034, 0.066), ((0, 0.02, 1.995), 0.044, 0.074), ((0.150, 0.02, 1.985), 0.034, 0.066)], Z, Y, 0.30, 0.007)
    st.block("Head", [((-0.055, 0.02, 1.672), 0.030, 0.060), ((0.055, 0.02, 1.672), 0.030, 0.060)], Z, Y, 0.30, 0.006)
    n = 10
    for i in range(n):
        a = math.tau * (i + 0.5) / n
        p = lambda k, r=0.070: Vector((math.cos(k) * r, 0.02, 1.825 + math.sin(k) * r))   # noqa: E731
        iron.block("Head", [(p(a - 0.27), 0.011, 0.040), (p(a + 0.27), 0.011, 0.040)], (math.cos(a), 0, math.sin(a)), Y, 0.3, 0.003, BRONZE)
    for y0, y1 in ((-0.012, -0.030), (0.052, 0.070)):
        gl.block("Head", [((0, y0, 1.825), 0.044, 0.044), ((0, y1, 1.825), 0.036, 0.036)], X, Z, 0.58, 0)
    # 허리에 두른 돌판 여섯: 왕국 여섯의 룬이 하나씩
    st.block("pelvis", [((0, 0.03, 0.905), 0.130, 0.110), ((0, 0.03, 0.985), 0.188, 0.150), ((0, 0.03, 1.030), 0.178, 0.142)], X, Y, 0.45, 0.007)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6 - math.pi / 2
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        at = lambda r, z: Vector((0, 0.03, z)) + Vector((out.x * r, out.y * r * 0.86, 0))   # noqa: E731
        low = 0.60 if out.y < 0 else 0.47
        lean = Vector((out.x * 0.20, out.y * 0.20, 1)).normalized()
        nor = side.cross(lean).normalized()
        st.block("pelvis", [(at(0.186, 1.010), 0.066, 0.022), (at(0.216, 0.850), 0.086, 0.026), (at(0.262, low + 0.06), 0.076, 0.022), (at(0.272, low), 0.044, 0.016)], side, nor, 0.30, 0.007)
        for s in (1, -1):
            c = at(0.230, 0.800) + nor * 0.030 * s
            six[k].block("pelvis", [(c, 0.036, 0.036), (c + nor * 0.004 * s, 0.032, 0.032)], side, lean, 0.58, 0)
            c = at(0.250, 0.690) + nor * 0.027 * s
            six[k].block("pelvis", [(c - lean * 0.040, 0.007, 0.004), (c + lean * 0.040, 0.007, 0.004)], side, nor, bevel=0)

    for s, x in (("l", 1), ("r", -1)):
        q = lambda a, y, z: (x * a, y, z)   # noqa: E731
        up, lo, hd = f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}"
        # 어깨 = 앞뒤로 뚫린 축
        drum(iron, f"clavicle_{s}", q(0.255, -0.055, 1.480), q(0.255, 0.195, 1.480), 0.062, 0.062, BRONZE)
        st.block(f"clavicle_{s}", [(q(0.255, -0.020, 1.480), 0.112, 0.112), (q(0.255, 0.160, 1.480), 0.112, 0.112)], X, Z, 0.58, 0.012)
        for y0, y1 in ((-0.055, -0.066), (0.195, 0.206)):
            gl.block(f"clavicle_{s}", [(q(0.255, y0, 1.480), 0.044, 0.044), (q(0.255, y1, 1.480), 0.034, 0.034)], X, Z, 0.58, 0)
        drum(iron, up, q(0.27, 0.07, 1.46), q(0.45, 0.07, 1.46), 0.056, 0.050, BRONZE)
        fluted(st, up, q(0.330, 0.07, 1.46), q(0.436, 0.07, 1.46), 0.088, 0.080, 8, Y)
        # 팔뚝: 손 쪽으로 굵어지는 홈 기둥, 끝에 두 갈래 멍에
        drum(iron, lo, q(0.430, 0.07, 1.46), q(0.700, 0.07, 1.46), 0.062, 0.068, BRONZE)
        iron.block(lo, [(q(0.450, 0.07, 1.46), 0.086, 0.086), (q(0.474, 0.07, 1.46), 0.086, 0.086)], Y, Z, 0.55, 0.005, BRONZE)
        fluted(st, lo, q(0.486, 0.07, 1.46), q(0.668, 0.07, 1.46), 0.094, 0.126, 9, Y, 0.004)
        gl.block(lo, [(q(0.672, 0.07, 1.46), 0.104, 0.104), (q(0.686, 0.07, 1.46), 0.104, 0.104)], Y, Z, 0.55, 0)
        st.block(hd, [(q(0.694, 0.07, 1.46), 0.128, 0.128), (q(0.735, 0.07, 1.46), 0.140, 0.140), (q(0.765, 0.07, 1.46), 0.110, 0.130)], Y, Z, 0.40, 0.010)
        for k in (1, -1):
            st.block(hd, [(q(0.745, 0.07, 1.46 + k * 0.095), 0.070, 0.042), (q(0.850, 0.07, 1.46 + k * 0.140), 0.062, 0.040), (q(0.955, 0.07, 1.46 + k * 0.118), 0.044, 0.028), (q(1.000, 0.07, 1.46 + k * 0.092), 0.026, 0.016)], Y, Z, 0.32, 0.008)
            gl.block(hd, [(q(0.795, 0.07, 1.46 + k * 0.077), 0.012, 0.004), (q(0.900, 0.07, 1.46 + k * 0.094), 0.012, 0.004)], Y, Z, 0.3, 0)
        # 다리 = 짧은 기둥 두 마디, 발 = 두 단 받침
        th, ca, ft = f"thigh_{s}", f"calf_{s}", f"foot_{s}"
        drum(iron, th, q(0.095, 0.04, 0.99), q(0.092, 0.04, 0.53), 0.058, 0.050, BRONZE)
        fluted(st, th, q(0.108, 0.035, 0.900), q(0.098, 0.030, 0.600), 0.092, 0.080, 8, X, 0.006)
        st.block(ca, [(q(0.092, -0.010, 0.600), 0.066, 0.072), (q(0.092, -0.020, 0.548), 0.082, 0.088), (q(0.092, 0.005, 0.496), 0.066, 0.076)], X, Y, 0.45, 0.007)
        gl.block(ca, [(q(0.092, -0.106, 0.548), 0.024, 0.024), (q(0.092, -0.112, 0.548), 0.018, 0.018)], X, Z, 0.58, 0)
        drum(iron, ca, q(0.092, 0.05, 0.53), q(0.09, 0.09, 0.08), 0.052, 0.054, BRONZE)
        fluted(st, ca, q(0.092, 0.045, 0.480), q(0.092, 0.080, 0.165), 0.080, 0.104, 9, X, 0.004)
        st.block(ca, [(q(0.092, 0.080, 0.158), 0.112, 0.118), (q(0.092, 0.080, 0.112), 0.122, 0.128)], X, Y, 0.40, 0.007)
        st.block(ft, [(q(0.092, 0.045, 0.108), 0.118, 0.142), (q(0.092, 0.040, 0.062), 0.126, 0.152)], X, Y, 0.18, 0.008)
        st.block(ft, [(q(0.092, 0.035, 0.056), 0.138, 0.166), (q(0.092, 0.035, 0.004), 0.142, 0.170)], X, Y, 0.18, 0.008, col=SHADE)
        st.block(f"ball_{s}", [(q(0.092, -0.148, 0.050), 0.108, 0.034), (q(0.092, -0.156, 0.004), 0.114, 0.040)], X, Y, 0.18, 0.006)
    st.done("Keeper_Stone", "boss_marble")
    iron.done("Keeper_Joint", "boss_iron")
    gl.done("Keeper_Light", PEARL)
    for k in range(6):
        six[k].done(f"Keeper_Six_{k}", SIX[k])


def loose(chars: str) -> G.Body:
    """뼈 없는 물건을 짓는 자리."""
    b = G.Body(os.path.join(chars, "foe_colossus.glb"))
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    b.arm = None
    return b


def ring(chars: str, k: int) -> None:
    """고리 하나: 물린 돌 조각을 이어 붙였고 한 조각이 빠졌다. 윗면과 옆면의 살깃 무늬가 도는 쪽을 가리킨다(왼돌이 +)."""
    b = loose(chars)
    r, n = RINGS[k]
    st, iron, gl = S.Masonry(b), S.Masonry(b), S.Masonry(b)
    six = [S.Masonry(b) for _ in range(6)]
    hu, hv = 0.150 + 0.012 * k, 0.125 + 0.012 * k      # 반폭(밖으로)·반높이
    half = math.pi / n * r
    for i in range(n):
        if i == n - 4:
            continue
        a = math.tau * (i + 0.5) / n
        out, along = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        big = i % 3 == 0
        g = 1.16 if big else 1.0
        st.block("", [(out * r - along * half * 0.90, hu * g, hv * g), (out * (r + 0.01), hu * g * 1.04, hv * g * 1.04), (out * r + along * half * 0.90, hu * g, hv * g)], out, Z, 0.30, 0.012, MARBLE if big else MARBLE * 0.78)
        if big:
            c = SIX.index(SIX[(i // 3) % 6])
            for s in (1, -1):
                p = out * r + Z * hv * g * 1.05 * s
                six[c].block("", [(p, hu * 0.62, hu * 0.62), (p + Z * 0.012 * s, hu * 0.54, hu * 0.54)], out, along, 0.58, 0)
            p = out * (r + hu * g * 1.05)
            six[c].block("", [(p, hv * 0.62, hv * 0.62), (p + out * 0.012, hv * 0.54, hv * 0.54)], along, Z, 0.58, 0)
        else:                                               # 살깃: 두 획이 앞에서 만난다
            for s in (1, -1):
                for v in (1, -1):
                    tip = out * r + along * half * 0.52 + Z * hv * 1.05 * v
                    tail = out * (r + s * hu * 0.62) - along * half * 0.42 + Z * hv * 1.05 * v
                    d = (tip - tail).normalized()
                    gl.block("", [(tail, 0.020, 0.008), (tip, 0.020, 0.008)], d.cross(Z), Z, 0.2, 0)
        if i % 6 == 2:                                      # 밖으로 난 이
            st.block("", [(out * (r + hu * 0.9), half * 0.46, hv * 0.62), (out * (r + hu * 1.9), half * 0.26, hv * 0.40)], along, Z, 0.25, 0.010, MARBLE * 0.9)
    # 안쪽을 도는 청동 테
    m = n * 2
    for i in range(m):
        a = math.tau * (i + 0.5) / m
        out, along = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        c = out * (r - hu * 1.10)
        iron.block("", [(c - along * half * 0.54, 0.026, 0.060), (c + along * half * 0.54, 0.026, 0.060)], out, Z, 0.3, 0.0, BRONZE)
    st.done("Ring_Stone", "boss_marble")
    iron.done("Ring_Joint", "boss_iron")
    gl.done("Ring_Light", PEARL)
    for j in range(6):
        if six[j].v:
            six[j].done(f"Ring_Six_{j}", SIX[j])
    b.write(os.path.join(chars, "..", "env", f"rk_ring_{k}.glb"))


def stone(chars: str) -> None:
    """고리가 거꾸로 돌 때 위에서 끌려 내려오는 돌: 홈 판 기둥 토막."""
    b = loose(chars)
    st, gl = S.Masonry(b), S.Masonry(b)
    fluted(st, "", (0, 0, -0.52), (0, 0, 0.44), 0.40, 0.36, 11, X, 0.01)
    drum(gl, "", (0, 0, -0.50), (0, 0, 0.42), 0.27, 0.25, (1, 1, 1), 0)
    st.block("", [((0, 0, -0.66), 0.46, 0.46), ((0, 0, -0.52), 0.42, 0.42)], X, Y, 0.45, 0.02, SHADE)
    st.block("", [((0.03, 0.02, 0.44), 0.32, 0.30), ((0.10, 0.05, 0.66), 0.13, 0.10)], X, Y, 0.45, 0.02, MARBLE * 0.9)
    st.done("Fall_Stone", "boss_marble")
    gl.done("Fall_Light", PEARL)
    b.write(os.path.join(chars, "..", "env", "rk_stone.glb"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", required=True)
    a = ap.parse_args(sys.argv[1:])
    S.GROOVES = S.GROOVES + (PEARL, *SIX)
    b = G.Body(os.path.join(a.chars, "foe_colossus.glb"))
    keeper(b)
    b.write(os.path.join(a.chars, "foe_ring_keeper.glb"))
    for k in range(3):
        ring(a.chars, k)
    stone(a.chars)


if __name__ == "__main__":
    main()
