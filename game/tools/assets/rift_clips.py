"""균열의 어미(rift_mother) 보스 동작(g1.3.245): 여섯 다리로 땅을 짚고 두 낫팔로 치는 몸. creature_kit.build_rift_mother가 부른다.

자세 칸(적지 않은 칸은 앞 열쇠 값, stand = 선 자세로): 길이 = 뼈대 m, 각도 = 도. 자리는 모두 [왼쪽, 위, 앞].
  b 몸 옮김 · r 몸 [숙임, 왼쪽으로 돎, 왼쪽으로 기욺] · ab 배 [치켜듦, 왼쪽] · s 배 크기 · h 머리 [숙임, 왼쪽]
  cl·cr 낫 끝 자리(바닥 틀) · f0~f5 발끝을 선 자리에서 옮김 · p0~p5 발끝 자리를 바로 적음([왼쪽, 위, 앞], None = f로)
다리: 0 왼앞 · 1 왼쪽 · 2 왼뒤 · 3 오른뒤 · 4 오른쪽 · 5 오른앞. 세 다리씩(0·2·4 / 1·3·5) 번갈아 짚는다.
열쇠 사이는 단조 3차 보간, 다리와 팔은 두 마디 IK — 몸이 움직여도 짚은 발끝은 그 자리에 박혀 있다.
"""
import math

from mathutils import Matrix, Quaternion, Vector

FPS = 30
STAND = {"b": (0, 0, 0), "r": (0, 0, 0), "ab": (0, 0), "s": (1.0,), "h": (0, 0), "cl": (0.34, 0.62, 1.28), "cr": (-0.34, 0.62, 1.28),
         **{f"f{i}": (0, 0, 0) for i in range(6)}}
LOW = {"b": (0, -0.12, 0), "r": (4, 0, 0), "cl": (0.42, 0.5, 1.34), "cr": (-0.42, 0.5, 1.34)}
UP2 = {"cl": (0.62, 1.95, 0.95), "cr": (-0.62, 1.95, 0.95)}


def ring(deg: float, r: float, up: float = 0.0) -> tuple:
    """앞에서 왼쪽으로 deg 돈 자리."""
    a = math.radians(deg)
    return (math.sin(a) * r, up, math.cos(a) * r)


A = {0: 30, 2: 150, 4: -90}      # 두드리기에서 먼저 찍는 세 다리의 방향
B = {5: -30, 3: -150, 1: 90}
SINK = {**{f"p{i}": ring(d, 0.42, -1.3) for i, d in ((0, 50), (1, 90), (2, 130), (3, -130), (4, -90), (5, -50))}}


def legs(m: dict, r: float, up: float) -> dict:
    return {f"p{i}": ring(d, r, up) for i, d in m.items()}


def free(*ids) -> dict:
    return {f"p{i}": None for i in ids}


CLIPS = {
    "rm_idle": {"loop": True, "breathe": 1.0, "keys": [{"t": 0}, {"t": 1.1, "h": (4, 8), "cl": (0.36, 0.7, 1.24)}, {"t": 2.0, "h": (-2, -6), "cr": (-0.36, 0.7, 1.24), "cl": STAND["cl"]}, {"t": 3.0, "stand": 1}]},
    # 납작 엎드려 숨은 채 배만 떨고 있다가, 다리를 하나씩 펴며 일어선다
    "rm_wait": {"loop": True, "breathe": 0.6, "from": {"b": (0, -0.4, 0), "h": (16, 0), "cl": (0.2, 0.12, 1.05), "cr": (-0.2, 0.12, 1.05)}, "keys": [{"t": 0}, {"t": 3.0}]},
    "rm_rouse": {"keys": [{"t": 0, "b": (0, -0.4, 0), "h": (16, 0), "cl": (0.2, 0.12, 1.05), "cr": (-0.2, 0.12, 1.05)}, {"t": 0.4, "h": (-14, 26)}, {"t": 0.7}, {"t": 0.95, "h": (-14, -22), "b": (0, -0.3, 0)},
                          {"t": 1.25, "b": (0, 0.12, -0.1), "r": (-14, 0, 0), **UP2, "h": (10, 0)}, {"t": 1.8, "b": (0, 0.16, -0.12), "r": (-17, 0, 0), "s": (1.1,)}, {"t": 2.05, "cl": (0.5, 0.4, 1.4), "cr": (-0.5, 0.4, 1.4), "b": (0, -0.1, 0.05), "r": (5, 0, 0), "s": (1,)}, {"t": 2.4, "stand": 1}]},
    # 사이의 몸짓: 두 낫을 비벼 닦기 · 고개를 갸웃하며 듣기
    "rm_clean": {"keys": [{"t": 0}, {"t": 0.3, "cl": (0.06, 0.85, 1.05), "cr": (-0.1, 0.55, 1.2), "h": (12, 0)}, {"t": 0.5, "cl": (0.06, 0.6, 1.25), "cr": (-0.06, 0.9, 1.0)}, {"t": 0.7, "cl": (0.06, 0.9, 1.0), "cr": (-0.06, 0.6, 1.25)}, {"t": 0.9, "cl": (0.06, 0.6, 1.25), "cr": (-0.06, 0.9, 1.0)}, {"t": 1.15, "cl": (0.06, 0.88, 1.0), "cr": (-0.06, 0.62, 1.22)}, {"t": 1.7, "stand": 1}]},
    "rm_listen": {"keys": [{"t": 0}, {"t": 0.2, "h": (-8, 34), "r": (0, 6, 6), "b": (0, -0.05, 0)}, {"t": 0.8}, {"t": 0.95, "h": (-8, -34), "r": (0, -6, -6), "f5": (0, 0.25, 0.1)}, {"t": 1.15, "f5": (0, 0, 0)}, {"t": 1.45}, {"t": 1.7, "stand": 1}]},
    # 낫 두 자루로 왼쪽·오른쪽·함께 찍기 (1.0 · 1.7 · 2.75)
    "rm_stab": {"keys": [{"t": 0}, {"t": 0.55, "cl": (0.62, 1.85, 0.75), "r": (-7, -14, 0), "b": (0, 0.04, -0.12)}, {"t": 0.88, "cl": (0.64, 1.95, 0.7), "r": (-8, -17, 0)}, {"t": 1.0, "cl": (0.3, 0.02, 1.62), "r": (9, 10, 0), "b": (0, -0.12, 0.18)}, {"t": 1.14},
                         {"t": 1.42, "cr": (-0.62, 1.95, 0.8), "cl": (0.42, 0.5, 1.2), "r": (-7, 15, 0), "b": (0, 0.02, 0)}, {"t": 1.58}, {"t": 1.7, "cr": (-0.3, 0.02, 1.62), "r": (9, -10, 0), "b": (0, -0.12, 0.18)}, {"t": 1.86},
                         {"t": 2.3, **UP2, "r": (-20, 0, 0), "b": (0, 0.16, -0.18), "f0": (0, 0.35, 0.1), "f5": (0, 0.35, 0.1)}, {"t": 2.6}, {"t": 2.75, "cl": (0.24, 0.0, 1.66), "cr": (-0.24, 0.0, 1.66), "r": (14, 0, 0), "b": (0, -0.2, 0.22), "f0": (0, 0, 0), "f5": (0, 0, 0)}, {"t": 3.2}, {"t": 3.7, "stand": 1}]},
    # 두 낫을 옆으로 벌렸다가 가위처럼 모은다 (1.2 · 2.1)
    "rm_rake": {"keys": [{"t": 0}, {"t": 0.6, "cl": (1.5, 0.62, 0.55), "cr": (-1.5, 0.62, 0.55), "r": (-4, 0, 0), "b": (0, -0.05, -0.2), "h": (-10, 0)}, {"t": 1.06, "cl": (1.55, 0.66, 0.42), "cr": (-1.55, 0.66, 0.42), "b": (0, -0.05, -0.26)}, {"t": 1.24, "cl": (-0.35, 0.4, 1.5), "cr": (0.35, 0.52, 1.5), "b": (0, -0.1, 0.24), "r": (6, 0, 0)}, {"t": 1.45},
                         {"t": 1.75, "cl": (-0.55, 0.6, 1.25), "cr": (0.55, 0.7, 1.25), "b": (0, -0.12, 0)}, {"t": 1.98}, {"t": 2.16, "cl": (1.5, 0.45, 0.7), "cr": (-1.5, 0.45, 0.7), "b": (0, -0.05, 0.2), "h": (-14, 0)}, {"t": 2.5}, {"t": 3.1, "stand": 1}]},
    # 여섯 다리로 바닥 두드리기: 세 다리(0·2·4), 이어 나머지 셋 (1.1 · 1.9 · 2.7)
    "rm_drum": {"keys": [{"t": 0, **free(0, 1, 2, 3, 4, 5)}, {"t": 0.55, "b": (0, 0.18, 0), **legs(A, 1.35, 1.15), "cl": (0.5, 0.9, 1.0), "cr": (-0.5, 0.9, 1.0)}, {"t": 0.96, **legs(A, 1.4, 1.25), "b": (0, 0.2, 0)}, {"t": 1.1, **legs(A, 1.58, 0.0), "b": (0, -0.12, 0)}, {"t": 1.3},
                         {"t": 1.55, "b": (0, 0.16, 0), **legs(B, 1.4, 1.2), **free(0, 2, 4)}, {"t": 1.77}, {"t": 1.9, **legs(B, 1.58, 0.0), "b": (0, -0.12, 0)}, {"t": 2.08},
                         {"t": 2.35, "b": (0, 0.18, 0), **legs(A, 1.4, 1.2), **free(1, 3, 5)}, {"t": 2.57}, {"t": 2.7, **legs(A, 1.58, 0.0), "b": (0, -0.14, 0)}, {"t": 3.1}, {"t": 3.6, "stand": 1, **free(0, 2, 4)}]},
    # 웅크렸다 뛰어올라 배로 덮친다 (날기 .75~1.5, 닿음 1.5)
    "rm_pounce": {"keys": [{"t": 0}, {"t": 0.45, "b": (0, -0.38, -0.2), "r": (-8, 0, 0), "cl": (0.5, 0.5, 1.0), "cr": (-0.5, 0.5, 1.0)}, {"t": 0.72, "b": (0, -0.42, -0.24)}, {"t": 0.85, "b": (0, 0.1, 0.1), "r": (-16, 0, 0), **UP2, **{f"f{i}": (0, 0.0, -0.2) for i in range(6)}},
                           {"t": 1.12, **{f"f{i}": (0, 0.42, -0.1) for i in range(6)}, "r": (0, 0, 0), "ab": (-14, 0)}, {"t": 1.36, "r": (14, 0, 0), **{f"f{i}": (0, 0.12, 0.05) for i in range(6)}}, {"t": 1.5, "b": (0, -0.44, 0), "r": (6, 0, 0), "cl": (0.7, 0.02, 1.4), "cr": (-0.7, 0.02, 1.4), "ab": (4, 0), "s": (1.12,), **{f"f{i}": (0, 0, 0) for i in range(6)}}, {"t": 1.62, "s": (0.94,)}, {"t": 1.8, "s": (1,), "b": (0, -0.4, 0)}, {"t": 2.2}, {"t": 2.9, "stand": 1}]},
    # 낫을 앞으로 모으고 내달린다 (달림 1.0~1.8)
    "rm_rush": {"run": (1.0, 1.85, 0.34, 0.9), "keys": [{"t": 0}, {"t": 0.5, "b": (0, -0.24, -0.3), "r": (6, 0, 0), "cl": (0.5, 0.7, 0.85), "cr": (-0.5, 0.7, 0.85), "h": (-14, 0)}, {"t": 0.95, "b": (0, -0.26, -0.36)}, {"t": 1.08, "b": (0, -0.14, 0.15), "cl": (0.16, 0.42, 1.7), "cr": (-0.16, 0.42, 1.7), "r": (8, 0, 0)}, {"t": 1.8}, {"t": 1.98, "b": (0, -0.1, -0.12), "r": (-10, 0, 0), "cl": (0.7, 0.9, 1.3), "cr": (-0.7, 0.9, 1.3)}, {"t": 2.4}, {"t": 3.0, "stand": 1}]},
    # 배를 등 위로 넘겨 알주머니를 뱉는다 (1.3 · 1.85 · 2.4)
    "rm_spit": {"keys": [{"t": 0}, {"t": 0.6, "b": (0, -0.2, 0.05), "r": (16, 0, 0), "ab": (62, 0), "h": (-22, 0), "cl": (0.6, 0.08, 1.3), "cr": (-0.6, 0.08, 1.3)}, {"t": 1.1, "ab": (56, 0), "s": (1.16,)}, {"t": 1.3, "ab": (84, 0), "s": (0.9,), "b": (0, -0.28, 0.1)}, {"t": 1.6, "ab": (60, 14), "s": (1.14,), "b": (0, -0.2, 0.05)}, {"t": 1.72}, {"t": 1.85, "ab": (84, 14), "s": (0.9,), "b": (0, -0.28, 0.1)},
                         {"t": 2.15, "ab": (60, -14), "s": (1.14,), "b": (0, -0.2, 0.05)}, {"t": 2.27}, {"t": 2.4, "ab": (84, -14), "s": (0.88,), "b": (0, -0.28, 0.1)}, {"t": 2.75}, {"t": 3.4, "stand": 1}]},
    # 배를 땅에 대고 알을 밀어낸다 (1.5)
    "rm_brood": {"keys": [{"t": 0}, {"t": 0.5, "b": (0, 0.05, 0.1), "r": (-16, 0, 0), "ab": (-12, 0), "cl": (0.7, 1.1, 1.0), "cr": (-0.7, 1.1, 1.0), "s": (1.05,)}, {"t": 0.8, "ab": (-18, 5), "s": (1.18,)}, {"t": 1.0, "ab": (-14, -5), "s": (1.06,)}, {"t": 1.22, "ab": (-20, 5), "s": (1.22,)}, {"t": 1.5, "ab": (-8, 0), "s": (0.84,), "r": (-6, 0, 0)}, {"t": 2.0, "s": (0.88,)}, {"t": 2.6, "stand": 1}]},
    # 조용한 쪽: 바닥 밑으로 꺼진다(0.2~0.9) … 다른 자리에서 낫부터 솟아(1.75~) 양쪽을 덮쳐 찍는다(2.9)
    "rm_call": {"keys": [{"t": 0, **free(0, 1, 2, 3, 4, 5)}, {"t": 0.25, "b": (0, 0.1, 0), "r": (-6, 0, 0), **UP2, **legs({0: 60, 1: 90, 2: 120, 3: -120, 4: -90, 5: -60}, 1.1, 0.0)}, {"t": 0.85, "b": (0, -2.4, 0), "cl": (0.3, -0.7, 0.4), "cr": (-0.3, -0.7, 0.4), **SINK, "r": (0, 0, 0)}, {"t": 1.75},
                         {"t": 2.05, "b": (0, -1.7, 0), "cl": (0.5, 0.9, 0.6), "cr": (-0.5, 0.9, 0.6)}, {"t": 2.5, "b": (0, 0.05, -0.1), "r": (-20, 0, 0), "cl": (0.66, 2.05, 0.8), "cr": (-0.66, 2.05, 0.8), **legs({0: 62, 1: 90, 2: 118, 3: -118, 4: -90, 5: -62}, 1.3, 0.0)}, {"t": 2.76, "r": (-23, 0, 0)},
                         {"t": 2.9, "cl": (0.3, 0.0, 1.62), "cr": (-0.3, 0.0, 1.62), "r": (14, 0, 0), "b": (0, -0.2, 0.2), "h": (-10, 0)}, {"t": 3.6}, {"t": 4.2, "stand": 1, **free(0, 1, 2, 3, 4, 5)}]},
    # 2단계: 낫과 다리를 땅에 박아 결정이 다리 끝에서 뻗는다 (1.4 · 2.4)
    "rm_split": {"shake": (1.45, 3.1, 1.2), "keys": [{"t": 0, **free(0, 1, 2, 3, 4, 5)}, {"t": 0.6, "b": (0, 0.26, -0.1), "r": (-22, 0, 0), **UP2, **legs({0: 60, 5: -60}, 1.3, 0.9)}, {"t": 1.22, "s": (1.15,)}, {"t": 1.4, "b": (0, -0.3, 0.08), "r": (8, 0, 0), "cl": (0.3, -0.12, 1.5), "cr": (-0.3, -0.12, 1.5), **legs({0: 60, 5: -60}, 1.5, 0.0)}, {"t": 2.05, "s": (1.0,), "b": (0, -0.22, 0.08)}, {"t": 2.4, "b": (0, -0.36, 0.08), "s": (0.92,)}, {"t": 3.1}, {"t": 4.0, "stand": 1, **free(0, 1, 2, 3, 4, 5)}]},
    # 3단계: 배가 터질 듯 부풀었다 갈라진다 (1.9)
    "rm_burst": {"shake": (0.8, 1.85, 1.6), "keys": [{"t": 0}, {"t": 0.6, "b": (0, -0.1, 0), "r": (10, 0, 0), "ab": (24, 0), "s": (1.12,), "h": (20, 0), "cl": (0.5, 0.05, 1.3), "cr": (-0.5, 0.05, 1.3)}, {"t": 1.7, "s": (1.36,), "ab": (34, 0)}, {"t": 1.9, "s": (0.74,), "ab": (10, 0), "r": (-18, 0, 0), "b": (0, 0.2, 0.1), **UP2, "h": (-26, 0)}, {"t": 2.5, "s": (0.8,)}, {"t": 3.1, "stand": 1, "s": (0.82,)}]},
    "rm_reel": {"keys": [{"t": 0}, {"t": 0.12, "b": (0, 0.05, -0.3), "r": (-14, 0, 8), "cl": (0.9, 1.2, 0.8), "cr": (-0.9, 1.3, 0.7), "h": (-20, 14)}, {"t": 0.34, "f5": (0, 0.3, -0.2), "f0": (0, 0.2, -0.2)}, {"t": 0.6, "b": (0, -0.14, -0.2), "r": (4, 0, 0), "f5": (0, 0, 0), "f0": (0, 0, 0)}, {"t": 0.95, "stand": 1}]},
    "rm_fall": {"keys": [{"t": 0}, {"t": 0.2, "b": (0.1, 0.1, -0.15), "r": (-10, 0, -12), "cl": (0.9, 1.3, 0.8), "cr": (-0.9, 0.9, 0.9)}, {"t": 0.55, "b": (-0.05, -0.42, 0), "r": (8, 0, 9), "f1": (0.25, 0, 0), "f4": (-0.25, 0, 0)}, {"t": 0.75, "b": (0, -0.36, 0), "r": (8, 0, 4)}, {"t": 1.1, "b": (0, -0.44, 0), "r": (10, 0, 5), "h": (24, 10), "cl": (0.6, 0.03, 1.15), "cr": (-0.7, 0.03, 1.0)}]},
    "rm_kneel": {"loop": True, "breathe": 1.6, "from": {"b": (0, -0.44, 0), "r": (10, 0, 5), "h": (24, 10), "cl": (0.6, 0.03, 1.15), "cr": (-0.7, 0.03, 1.0), "f1": (0.25, 0, 0), "f4": (-0.25, 0, 0)}, "keys": [{"t": 0}, {"t": 1.4}]},
    # 끝: 뒤틀리다 무너지고, 다리가 안으로 오그라든다
    "rm_end": {"keys": [{"t": 0, **free(0, 1, 2, 3, 4, 5)}, {"t": 0.35, "b": (0.1, 0.15, -0.2), "r": (-20, 10, 10), **UP2, "h": (-24, 0)}, {"t": 0.8, "b": (-0.1, 0, -0.1), "r": (-6, -12, -12), "cl": (1.0, 0.9, 0.9), "cr": (-0.7, 1.7, 0.7)}, {"t": 1.3, "b": (0.05, -0.36, 0.05), "r": (-3, -8, 12), "s": (0.9,), "cl": (0.9, 0.05, 1.2), "cr": (-0.8, 0.1, 1.1), "h": (20, 16)},
                        {"t": 1.9, **legs({0: 58, 1: 90, 2: 122, 3: -122, 4: -90, 5: -58}, 1.0, 0.25)}, {"t": 2.6, **legs({0: 50, 1: 90, 2: 130, 3: -130, 4: -90, 5: -50}, 0.6, 0.55), "s": (0.78,), "cl": (0.35, 0.1, 0.95), "cr": (-0.3, 0.12, 0.95), "h": (12, 10)}, {"t": 3.0}]},
}

# 걸음: go [왼쪽, 앞] · stride 디딘 동안 몸이 가는 거리(m) → 1배 빠르기 = stride ÷ (duty × t)
GAITS = {
    "rm_walk": {"go": (0, 1), "stride": 0.5, "t": 0.9, "duty": 0.62, "lift": 0.2},
    "rm_run": {"go": (0, 1), "stride": 0.8, "t": 0.52, "duty": 0.52, "lift": 0.3},
    "rm_back": {"go": (0, -1), "stride": 0.44, "t": 0.9, "duty": 0.62, "lift": 0.18},
    "rm_side_l": {"go": (1, 0), "stride": 0.46, "t": 0.8, "duty": 0.6, "lift": 0.2},
    "rm_side_r": {"go": (-1, 0), "stride": 0.46, "t": 0.8, "duty": 0.6, "lift": 0.2},
}
PHASE = (0.0, 0.5, 0.08, 0.58, 0.04, 0.54)   # 세 다리씩, 앞다리가 먼저 떨어진다


# ------------------------------------------------------------------ 풀기

def _w(v) -> Vector:
    """[왼쪽, 위, 앞] → Blender(왼쪽 +X, 앞 −Y, 위 +Z)."""
    return Vector((v[0], -v[2], v[1]))


def _spin(pitch: float, yaw: float, roll: float = 0.0) -> Matrix:
    r = math.radians
    return Matrix.Rotation(r(yaw), 3, "Z") @ Matrix.Rotation(r(pitch), 3, "X") @ Matrix.Rotation(r(roll), 3, "Y")


def _fill(src: list, base: dict, foot: list) -> list:
    out, prev = [], {**STAND, **base}
    for raw in src:
        k = dict(prev)
        if raw.get("stand"):
            k = {**STAND, **base}
        k.update(raw)
        for i in range(6):
            if raw.get(f"p{i}", 0) is None:
                k.pop(f"p{i}", None)
        out.append(k)
        prev = {x: y for x, y in k.items() if x not in ("t", "stand")}
    for k in out:     # 발은 모두 바닥 틀 자리로 바꿔 둔다
        for i in range(6):
            p = k.pop(f"p{i}", None)
            f = foot[i]
            k[f"f{i}"] = tuple(p) if p is not None else tuple(f[j] + k[f"f{i}"][j] for j in range(3))
    return out


def _slope(ks, i, f, j) -> float:
    if i == 0 or i == len(ks) - 1:
        return 0.0
    h0, h1 = ks[i]["t"] - ks[i - 1]["t"], ks[i + 1]["t"] - ks[i]["t"]
    d0, d1 = (ks[i][f][j] - ks[i - 1][f][j]) / h0, (ks[i + 1][f][j] - ks[i][f][j]) / h1
    if d0 * d1 <= 0:
        return 0.0
    w1, w2 = 2 * h1 + h0, h1 + 2 * h0
    return (w1 + w2) / (w1 / d0 + w2 / d1)


def _at(ks: list, t: float) -> dict:
    i = 0
    while i + 2 < len(ks) and ks[i + 1]["t"] <= t:
        i += 1
    h = ks[i + 1]["t"] - ks[i]["t"]
    u = min(max((t - ks[i]["t"]) / h, 0.0), 1.0)
    u2, u3 = u * u, u ** 3
    return {f: [(2 * u3 - 3 * u2 + 1) * ks[i][f][j] + (u3 - 2 * u2 + u) * _slope(ks, i, f, j) * h
                + (3 * u2 - 2 * u3) * ks[i + 1][f][j] + (u3 - u2) * _slope(ks, i + 1, f, j) * h for j in range(len(STAND[f]))] for f in STAND}


def _two(arm, upper: str, lower: str, goal: Vector, pole: Vector) -> tuple:
    """몸 틀에서 두 마디를 풀어 두 뼈의 지역 회전을 돌려준다."""
    ba, bb = arm.data.bones[upper], arm.data.bones[lower]
    hip, kn0, ft0 = ba.head_local.copy(), ba.tail_local.copy(), bb.tail_local.copy()
    l1, l2 = (kn0 - hip).length, (ft0 - kn0).length
    ra, rb = (kn0 - hip).normalized(), (ft0 - kn0).normalized()
    ma, mb = ba.matrix_local.to_3x3(), bb.matrix_local.to_3x3()
    d = goal - hip
    dl = min(max(d.length, abs(l1 - l2) + 0.03), (l1 + l2) * 0.998)
    dn = d.normalized()
    a = (l1 * l1 - l2 * l2 + dl * dl) / (2 * dl)
    up = pole - dn * pole.dot(dn)
    up = up.normalized() if up.length > 1e-4 else Vector((0, 0, 1))
    knee = hip + dn * a + up * math.sqrt(max(l1 * l1 - a * a, 0.0))
    da, db = (knee - hip).normalized(), (hip + dn * dl - knee).normalized()
    qa = ra.rotation_difference(da)
    qb = (qa @ rb).rotation_difference(db)
    mn = qa.to_matrix() @ mb
    return ((ma.inverted() @ qa.to_matrix() @ ma).to_quaternion(), (mn.inverted() @ qb.to_matrix() @ mn).to_quaternion())


def _pose(arm, k: dict) -> dict:
    """자세 → {뼈: (회전, 옮김, 크기)}."""
    def loc(bone: str, r: Matrix) -> Quaternion:
        m = arm.data.bones[bone].matrix_local.to_3x3()
        return (m.inverted() @ r @ m).to_quaternion()
    body = arm.data.bones["body"]
    mb = body.matrix_local.to_3x3()
    r, off, c = _spin(*k["r"]), _w(k["b"]), body.head_local
    def into(p) -> Vector:
        return r.inverted() @ (_w(p) - c - off) + c
    s = k["s"][0]
    out = {"body": (loc("body", r), mb.inverted() @ off, None), "abdomen": (loc("abdomen", _spin(k["ab"][0], k["ab"][1])), None, (s, s, s)),
           "head": (loc("head", _spin(k["h"][0], k["h"][1])), None, None)}
    zup = r.inverted() @ Vector((0, 0, 1))
    for i in range(6):
        hip = arm.data.bones[f"leg_{i}_a"].head_local
        g = into(k[f"f{i}"])
        qa, qb = _two(arm, f"leg_{i}_a", f"leg_{i}_b", g, zup + Vector((hip.x, hip.y, 0)).normalized() * 0.5)
        out[f"leg_{i}_a"], out[f"leg_{i}_b"] = (qa, None, None), (qb, None, None)
    for n, sg in (("l", 1), ("r", -1)):
        qa, qb = _two(arm, f"arm_{n}", f"claw_{n}", into(k["c" + n]), Vector((sg * 0.75, 0.15, 1.0)))
        out[f"arm_{n}"], out[f"claw_{n}"] = (qa, None, None), (qb, None, None)
    return out


def build(arm, action) -> None:
    """모든 동작을 짓는다. action = creature_kit._action."""
    foot = []
    for i in range(6):
        p = arm.data.bones[f"leg_{i}_b"].tail_local
        foot.append((p.x, 0.0, -p.y))

    def bake(name: str, length: float, at) -> None:
        n = round(length * FPS)
        keys: dict = {}
        last: dict = {}
        for i in range(n + 1):
            for bone, (q, l, s) in _pose(arm, at(length * i / n)).items():
                if bone in last and last[bone].dot(q) < 0:
                    q = -q
                last[bone] = q
                keys.setdefault(bone, []).append((i / FPS, q, tuple(l) if l is not None else None, s))
        action(arm, name, length, keys, True)

    for name, c in CLIPS.items():
        ks = _fill(c["keys"], c.get("from", {}), foot)
        length = ks[-1]["t"]

        def at(t: float, c=c, ks=ks, length=length) -> dict:
            k = _at(ks, t)
            if "breathe" in c:
                u = math.sin(math.tau * t / length)
                k["s"][0] += 0.035 * c["breathe"] * u
                k["b"][1] += 0.02 * c["breathe"] * u
                k["ab"][0] += 2.0 * c["breathe"] * u
            if "shake" in c and c["shake"][0] <= t <= c["shake"][1]:
                k["r"][0] += math.sin(t * 47) * c["shake"][2]
                k["ab"][1] += math.sin(t * 61) * c["shake"][2] * 2
            if "run" in c:   # 달리는 동안 다리는 빠른 걸음으로
                t0, t1, per, st = c["run"]
                w = min(max((t - t0) / 0.08, 0), 1) * min(max((t1 - t) / 0.1, 0), 1)
                if w > 0:
                    for i in range(6):
                        g = _step((t - t0) / per + PHASE[i], 0.5, st, 0.3, (0, 1))
                        for j in range(3):
                            k[f"f{i}"][j] += g[j] * w
            return k
        bake(name, length, at)

    for name, g in GAITS.items():
        def walk(t: float, g=g) -> dict:
            p = t / g["t"]
            k = {f: list(v) for f, v in {**STAND, **LOW}.items()}
            w = math.sin(math.tau * p)
            k["b"][0] += 0.03 * w
            k["b"][1] += 0.03 * abs(math.sin(math.tau * p + 0.6))
            k["r"][1] += 3.0 * w * g["go"][1]
            k["r"][2] += 2.5 * w
            k["ab"] = [4.0 * math.sin(math.tau * 2 * p), -7.0 * w]
            k["h"] = [2.0 * math.sin(math.tau * 2 * p), -4.0 * w]
            k["cl"][2] += 0.1 * w
            k["cr"][2] -= 0.1 * w
            for i in range(6):
                s = _step(p + PHASE[i], g["duty"], g["stride"], g["lift"], g["go"])
                k[f"f{i}"] = [foot[i][j] + s[j] for j in range(3)]
            return k
        bake(name, g["t"], walk)


def _step(ph: float, duty: float, stride: float, lift: float, go: tuple) -> tuple:
    """한 다리의 위상 → 선 자리에서 옮긴 만큼 [왼쪽, 위, 앞]."""
    ph %= 1.0
    if ph < duty:
        d, up = stride * (0.5 - ph / duty), 0.0
    else:
        u = (ph - duty) / (1.0 - duty)
        d, up = stride * (u * u * (3 - 2 * u) - 0.5), lift * math.sin(math.pi * u) ** 0.8
    return (go[0] * d, up, go[1] * d)
