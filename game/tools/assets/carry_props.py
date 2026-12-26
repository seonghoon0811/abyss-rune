"""깨어난 거상 마흔하나 싸움의 물건(g1.3.673): 덜 만든 작은 손(cp_part), 쇳물 도랑(cp_pool), 던지는 쇳덩이(cp_ingot), 흩뿌린 쇳물(cp_melt).

부품 = 그와 똑같이 생겼으나 사람 키만 한, 손가락 하나가 덜 부어진 손이다. 그가 집어 들고 오래 들여다본다.

  /tmp/bpy311/bin/python tools/assets/carry_props.py --chars assets/characters
"""
import argparse
import math
import os
import sys

import bpy  # noqa: F401  (mathutils보다 먼저)
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import carry_body as C  # noqa: E402
import fort_lord as L  # noqa: E402
import stone_giant as S  # noqa: E402

X, Y, Z = S.X, S.Y, S.Z
MELT = "foe_glow_melt"


def save(b, chars: str, name: str) -> None:
    b.write(os.path.join(chars, "..", "env", name + ".glb"))


def part(chars: str) -> None:
    """바닥에 손바닥을 위로 하고 누운 작은 손. 손목의 잘린 면이 앞(-Y)."""
    b = L.loose(chars)
    fe, br = S.Masonry(b), S.Masonry(b)
    c = Vector((0, 0, 0.20))
    fe.block("", [(c - Y * 0.95, 0.17, 0.14), (c - Y * 0.55, 0.21, 0.17), (c - Y * 0.32, 0.19, 0.15)], X, Z, 0.36, 0.014, C.IRON)
    for y in (-0.88, -0.62):
        fe.block("", [(c + Y * y, 0.225, 0.185), (c + Y * (y + 0.05), 0.225, 0.185)], X, Z, 0.36, 0.006, C.VERD)
    fe.block("", [(c - Y * 1.04, 0.05, 0.05), (c - Y * 0.94, 0.07, 0.07)], X, Z, 0.5, 0.006, C.RAW)          # 속의 심
    fe.block("", [(c - Y * 0.30, 0.24, 0.11), (c - Y * 0.10, 0.34, 0.13), (c + Y * 0.12, 0.33, 0.10)], X, Z, 0.32, 0.012, C.IRON)
    br.block("", [(c + Vector((0, -0.10, 0.12)), 0.25, 0.14), (c + Vector((0, -0.10, 0.15)), 0.21, 0.11)], X, Y, 0.40, 0.008, C.BRASS)
    for i, x in enumerate((-0.215, 0.0, 0.215)):
        p, long = c + Vector((x, 0.12, 0)), (0.24, 0.26, 0.10)[i]
        fe.block("", [(p, 0.088, 0.082), (p + Y * long + Z * 0.02, 0.078, 0.072)], X, Z, 0.32, 0.008, C.IRON)
        if i < 2:
            q = p + Y * long + Z * 0.02
            fe.block("", [(q, 0.076, 0.070), (q + Y * 0.12 + Z * 0.10, 0.062, 0.056), (q + Y * 0.17 + Z * 0.17, 0.040, 0.036)], X, Z, 0.34, 0.008, C.RAW)
        else:                                                                    # 덜 부어진 손가락: 거친 단면
            fe.block("", [(p + Y * long, 0.060, 0.055), (p + Y * (long + 0.03), 0.045, 0.040)], X, Z, 0.4, 0.004, (0.03, 0.028, 0.028))
    t = c + Vector((0.30, -0.12, 0.02))
    fe.block("", [(t, 0.085, 0.080), (t + Vector((0.20, 0.13, 0.05)), 0.070, 0.066), (t + Vector((0.25, 0.29, 0.13)), 0.044, 0.042)], (X - Y).normalized(), Z, 0.34, 0.008, C.RAW)
    fe.block("", [(c + Vector((-0.20, -0.42, 0.10)), 0.055, 0.055), (c + Vector((-0.22, -0.42, 0.34)), 0.050, 0.050), (c + Vector((-0.23, -0.42, 0.42)), 0.075, 0.075)], X, Y, 0.5, 0.006, C.RAW)   # 탕구
    fe.done("Cp_Iron", "boss_iron")
    br.done("Cp_Brass", "boss_iron")
    save(b, chars, "cp_part")


def pool(chars: str) -> None:
    """바닥에 박힌 둥근 도랑(반지름 2.1): 이 빠진 무쇠 테와 가로지른 살, 그 아래 쇳물 바닥."""
    b = L.loose(chars)
    fe, li = S.Masonry(b), S.Masonry(b)
    n = 20
    for i in range(n):
        a0, a1 = math.tau * (i + 0.04) / n, math.tau * (i + 0.96) / n
        p, q = (Vector((math.cos(a), math.sin(a), 0)) for a in (a0, a1))
        h = 0.10 + 0.05 * ((i * 7) % 5) / 4
        fe.block("", [(p * 2.12 + Z * h * 0.4, 0.17, h * 0.7), (q * 2.12 + Z * h * 0.4, 0.17, h * 0.7)], (p + q).normalized(), Z, 0.3, 0.016, C.RAW if i % 6 == 0 else C.IRON)
    for a in (0.35, 0.35 + math.pi / 2):
        d = Vector((math.cos(a), math.sin(a), 0))
        for s in (1, -1):
            fe.block("", [(d * s * 2.0 + Z * 0.05, 0.09, 0.05), (d * s * 0.62 + Z * 0.05, 0.08, 0.05)], d.cross(Z), Z, 0.3, 0.012, C.IRON)
    for i in range(12):
        a0, a1 = math.tau * i / 12, math.tau * (i + 0.94) / 12
        p, q = (Vector((math.cos(a), math.sin(a), 0)) * 0.60 + Z * 0.05 for a in (a0, a1))
        fe.block("", [(p, 0.09, 0.055), (q, 0.09, 0.055)], (p + q).normalized(), Z, 0.3, 0.010, C.IRON)
    for r0, r1 in ((0.0, 0.7), (0.7, 1.4), (1.4, 2.02)):                         # 쇳물 바닥(결이 촘촘하도록 나눈다)
        for i in range(24):
            a0, a1 = math.tau * i / 24, math.tau * (i + 1) / 24
            v = [Vector((r * math.cos(a), r * math.sin(a), 0.025)) for r, a in ((r0, a0), (r1, a0), (r1, a1), (r0, a1))]
            if r0 == 0.0:
                v = v[1:]
                v.append(Vector((0, 0, 0.025)))
            k = len(li.v)
            li.v += v
            li.f.append(list(range(k, k + len(v))))
            li.w += [{"": 1.0}] * len(v)
            li.c += [(0.5, 0.5, 0.5)] * len(v)
    fe.done("Cp_Rim", "boss_iron")
    li.done("Cp_Melt", MELT)
    save(b, chars, "cp_pool")


def ingot(chars: str) -> None:
    b = L.loose(chars)
    fe, li = S.Masonry(b), S.Masonry(b)
    fe.block("", [((0, -0.62, 0), 0.30, 0.20), ((0, -0.56, 0), 0.36, 0.25), ((0, 0.56, 0), 0.36, 0.25), ((0, 0.62, 0), 0.30, 0.20)], X, Z, 0.32, 0.020, C.RAW, 0.03)
    for y in (-0.30, 0.30):
        li.block("", [((0, y - 0.035, 0), 0.372, 0.262), ((0, y + 0.035, 0), 0.372, 0.262)], X, Z, 0.32, 0)
    fe.done("Cp_Ingot", "boss_iron")
    li.done("Cp_Seam", MELT)
    save(b, chars, "cp_ingot")


def melt(chars: str) -> None:
    """앞(-Y)이 둥글고 뒤로 가늘게 늘어진 쇳물 한 덩이."""
    b = L.loose(chars)
    li = S.Masonry(b)
    secs = []
    for i in range(11):
        t = i / 10
        r = 0.02 + 0.30 * math.sin(math.pi * min(t * 1.5, 1) ** 0.7) * (t < 0.67) + (0.16 * (1 - t) if t >= 0.6 else 0)
        secs.append((Vector((0.05 * math.sin(i * 2.1), 0.9 * t - 0.3, 0.05 * math.cos(i * 1.6))), r, r * 0.86))
    li.block("", secs, X, Z, 0.58, 0)
    li.done("Cp_Drop", MELT)
    save(b, chars, "cp_melt")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--chars", default="assets/characters")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    for f in (part, pool, ingot, melt):
        f(a.chars)
