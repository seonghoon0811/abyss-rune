"""잠긴 수로의 이름 있는 적 둘의 동작(g1.3.693). creature_kit.build_rust_mother·build_puff_lamp가 부른다.

녹물 어미(rz_): 네 발로 엎드린 두꺼비. 자세 칸(적지 않은 칸은 앞 열쇠 값, stand = 선 자세로), 자리는 모두 [왼쪽, 위, 앞](m), 각도 = 도.
  b 몸 옮김 · r 몸 [숙임, 왼쪽으로 돎, 왼쪽으로 기욺] · c 가슴 [숙임, 왼쪽] · h 머리 [숙임, 왼쪽, 기욺] · j 턱 벌림 · p 목주머니 크기 · gi 아가미 펼침
  to 혀 [뻗은 길이 m, 숙임, 왼쪽으로 휨] · s 물알 넷의 크기 · al·ar 앞발, fl·fr 뒷발 자리(바닥 틀) · tl 꼬리 [치켜듦, 왼쪽]
부푼 포자등(pz_): 떠다니는 갓. b·r 같은 뜻 · c 갓 [퍼짐, 높이] · v 뿌리 [벌어짐, 말림, 비틂] · g 속불 크기
"""
import math

from mathutils import Matrix, Quaternion, Vector

import eater_clips
from rift_clips import FPS, _spin, _two, _w
from rust_body import JOINTS, ROOTS, TONGUE

STAND = {"b": (0, 0, 0), "r": (0, 0, 0), "c": (0, 0), "h": (0, 0, 0), "j": (0,), "p": (1.0,), "gi": (0,), "to": (0, 0, 0), "s": (1, 1, 1, 1),
         "al": (0.60, 0.07, 0.64), "ar": (-0.60, 0.07, 0.64), "fl": (0.74, 0.07, -0.46), "fr": (-0.74, 0.07, -0.46), "tl": (0, 0)}
REAR = {"b": (0, 0.16, -0.22), "r": (-30, 0, 0), "c": (-12, 0), "h": (16, 0, 0), "gi": (34,), "al": (0.72, 1.12, 0.86), "ar": (-0.72, 1.12, 0.86)}      # 앞몸을 세운다
SLAM = {"b": (0, -0.20, 0.16), "r": (9, 0, 0), "c": (6, 0), "h": (-12, 0, 0), "al": (0.66, 0.07, 0.84), "ar": (-0.66, 0.07, 0.84)}                     # 두 앞발로 내리친다
SUNK = {"b": (0, -1.55, 0), "r": (-16, 0, 0), "h": (-20, 0, 0), "al": (0.52, -1.30, 0.30), "ar": (-0.52, -1.30, 0.30), "fl": (0.60, -1.50, -0.40), "fr": (-0.60, -1.50, -0.40)}

CLIPS = {
    # 목주머니를 부풀렸다 꺼뜨리며 번갈아 두 쪽을 본다
    "rz_idle": {"loop": True, "breathe": 1.0, "keys": [{"t": 0}, {"t": 0.7, "p": (1.5,), "h": (-5, 6, 0)}, {"t": 1.1, "p": (1.05,), "h": (2, 10, 5)}, {"t": 1.8, "p": (1.6,), "h": (-6, -4, 0), "s": (1.06, 0.98, 1.05, 1.0)}, {"t": 2.2, "p": (1.0,), "h": (2, -12, -5), "s": (1, 1.05, 1, 1.06)}, {"t": 3.0, "stand": 1}]},
    # 몸을 납작 낮추고 등의 알을 흔들어 떨며 아가미를 편다
    "rz_look": {"shake": (0.45, 1.05, 1.4), "keys": [{"t": 0}, {"t": 0.4, "b": (0, -0.20, 0), "r": (4, 0, 0), "h": (-14, 0, 0), "gi": (40,), "j": (16,), "p": (1.7,)}, {"t": 1.05, "p": (1.2,), "s": (1.14, 1.14, 1.14, 1.14)}, {"t": 1.6, "stand": 1}]},
    # 녹물 밀어 올리기: 앞몸을 세웠다 두 발로 내리치고(0.9), 왼발로 한 번(1.5), 더 높이 섰다 배로 덮친다(2.1)
    "rz_wave": {"keys": [{"t": 0}, {"t": 0.5, **REAR}, {"t": 0.74, "b": (0, 0.20, -0.26), "r": (-34, 0, 0)}, {"t": 0.9, **SLAM, "j": (5,)}, {"t": 1.05, "b": (0, -0.24, 0.16)},
                         {"t": 1.32, "b": (-0.10, 0.02, -0.02), "r": (-12, -16, -12), "c": (-6, -12), "h": (6, -12, 0), "al": (0.98, 1.00, 0.70), "ar": (-0.62, 0.07, 0.66), "gi": (24,)}, {"t": 1.5, "b": (0.08, -0.18, 0.14), "r": (8, 12, 6), "c": (4, 10), "h": (-10, 8, 0), "al": (0.62, 0.07, 0.94), "j": (7,)}, {"t": 1.62},
                         {"t": 1.92, **REAR, "b": (0, 0.30, -0.26), "r": (-42, 0, 0), "j": (30,), "tl": (-24, 0)}, {"t": 2.1, **SLAM, "b": (0, -0.34, 0.24), "r": (6, 0, 0), "al": (0.98, 0.07, 0.80), "ar": (-0.98, 0.07, 0.80), "s": (1.2, 1.2, 1.2, 1.2), "h": (-24, 0, 0), "j": (16,), "tl": (26, 0)}, {"t": 2.35, "s": (0.94, 0.94, 0.94, 0.94)}, {"t": 3.0, "stand": 1}]},
    # 녹물 속으로: 발밑으로 가라앉고(~0.55), 다른 자리에서 입을 벌리고 솟는다(2.0)
    "rz_dive": {"keys": [{"t": 0}, {"t": 0.22, "b": (0, 0.10, -0.06), "r": (-12, 0, 0), "h": (10, 0, 0), "p": (1.6,)}, {"t": 0.60, **SUNK}, {"t": 1.78, "h": (-34, 0, 0), "r": (-40, 0, 0), "j": (30,)},
                         {"t": 2.0, "b": (0, 0.62, 0.06), "r": (-46, 0, 0), "c": (-10, 0), "h": (-18, 0, 0), "j": (52,), "gi": (44,), "p": (1.3,), "al": (0.95, 1.55, 0.72), "ar": (-0.95, 1.55, 0.72), "fl": (0.66, 0.30, -0.62), "fr": (-0.66, 0.30, -0.62), "tl": (-30, 0)},
                         {"t": 2.32, **SLAM, "b": (0, -0.26, 0.10), "fl": (0.82, 0.07, -0.42), "fr": (-0.82, 0.07, -0.42), "j": (12,), "tl": (24, 0)}, {"t": 2.5}, {"t": 3.2, "stand": 1}]},
    # 물알 터뜨리기: 몸을 이쪽저쪽 뒤틀어 물알을 하나씩 짜 터뜨린다(1.1 · 1.8 · 2.5 · 3.2)
    "rz_brood": {"keys": [{"t": 0}, {"t": 0.5, "b": (0, -0.22, 0), "r": (6, 0, 0), "h": (-10, 0, 0), "gi": (40,), "p": (1.6,), "s": (1.15, 1.15, 1.15, 1.15), "j": (10,)},
                          *[x for i, (t, k, sg, back) in enumerate(((1.1, 0, 1, 0), (1.8, 1, -1, 0), (2.5, 2, 1, 1), (3.2, 3, -1, 1)))
                            for x in ({"t": t - 0.22, "b": (-0.10 * sg, -0.10, 0), "r": (-4 + 12 * back, 10 * sg, -13 * sg), "c": (0, 9 * sg), "h": (0, 20 * sg, 8 * sg), "s": tuple(1.42 if q == k else 0.42 if q in (0, 1, 2, 3)[:i] else 1.12 for q in range(4))},
                                      {"t": t, "b": (0.10 * sg, -0.24, 0), "r": (4, -6 * sg, 12 * sg), "c": (0, -8 * sg), "h": (-14, 24 * sg, -8 * sg), "j": (15,), "s": tuple(0.42 if q in (0, 1, 2, 3)[:i + 1] else 1.12 for q in range(4))}, {"t": t + 0.16, "j": (5,)})],
                          {"t": 3.6, "s": (0.5, 0.5, 0.5, 0.5), "b": (0, -0.26, 0), "r": (6, 0, 0), "h": (12, 0, 0)}, {"t": 4.3, "stand": 1}]},
    # 녹물 묻은 혀: 몸을 뒤로 뺐다 혀를 쏘고(0.85), 붙은 채로 오른쪽을 훑는다(1.6)
    "rz_tongue": {"keys": [{"t": 0}, {"t": 0.42, "b": (0, -0.08, -0.26), "r": (-4, 0, 0), "h": (14, 0, 0), "p": (1.9,), "j": (6,), "gi": (20,)}, {"t": 0.72, "b": (0, -0.12, -0.32), "h": (18, 0, 0), "j": (24,)},
                           {"t": 0.85, "b": (0, 0.02, 0.20), "r": (-3, 0, 0), "h": (-14, 0, 0), "j": (32,), "to": (3.5, 18, 0), "p": (0.9,)}, {"t": 1.02, "to": (3.6, 18, 0)}, {"t": 1.30, "r": (3, 16, 4), "c": (0, 14), "h": (-14, 20, 0), "to": (2.7, 18, 28)},
                           {"t": 1.60, "r": (3, -20, -5), "c": (0, -18), "h": (-14, -26, 0), "to": (3.1, 19, -34), "b": (0, 0.0, 0.10)}, {"t": 1.80, "to": (2.7, 20, -46), "h": (-12, -32, 0)}, {"t": 2.05, "to": (0, 0, 0), "j": (10,), "r": (0, -6, 0), "c": (0, -4), "h": (6, -8, 0)}, {"t": 2.2, "j": (0,), "p": (1.6,)}, {"t": 2.7, "stand": 1}]},
    # 물알이 터진 쪽으로 움찔한다
    "rz_pop": {"keys": [{"t": 0}, {"t": 0.12, "b": (-0.12, -0.10, -0.10), "r": (-6, 10, 14), "h": (-20, 30, 12), "j": (44,), "gi": (46,)}, {"t": 0.5, "b": (-0.05, -0.20, -0.04), "r": (4, 4, 5), "h": (8, 24, 0), "j": (14,)}, {"t": 1.1, "h": (0, 18, 0), "j": (4,)}, {"t": 1.6, "stand": 1}]},
    "rz_reel": {"keys": [{"t": 0}, {"t": 0.12, "b": (0.05, -0.04, -0.22), "r": (-10, 9, 8), "h": (-20, 8, 14), "j": (40,), "gi": (44,), "tl": (20, 14)}, {"t": 0.4, "b": (0, -0.14, -0.10), "r": (5, -3, -3), "h": (8, 0, -6), "j": (10,)}, {"t": 0.85, "stand": 1}]},
    "rz_fall": {"keys": [{"t": 0}, {"t": 0.18, "r": (-14, 6, 10), "h": (-24, 0, 16), "j": (48,), "gi": (46,)}, {"t": 0.55, "b": (0.03, -0.30, 0), "r": (4, 0, 5), "h": (6, 10, 10), "j": (10,), "gi": (-14,), "al": (0.92, 0.07, 0.72), "ar": (-0.88, 0.07, 0.70), "fl": (0.98, 0.07, -0.40), "fr": (-0.98, 0.07, -0.40)}, {"t": 0.9, "h": (7, 10, 10)}]},
    "rz_kneel": {"loop": True, "breathe": 2.6, "from": {"b": (0.03, -0.30, 0), "r": (4, 0, 5), "h": (7, 10, 10), "j": (10,), "gi": (-14,), "al": (0.92, 0.07, 0.72), "ar": (-0.88, 0.07, 0.70), "fl": (0.98, 0.07, -0.40), "fr": (-0.98, 0.07, -0.40)}, "keys": [{"t": 0}, {"t": 1.8}]},
    # 끝: 물알이 차례로 꺼지고, 배를 깔며 옆으로 기운다
    "rz_end": {"keys": [{"t": 0}, {"t": 0.35, "r": (-20, 0, 8), "b": (0, 0.08, -0.1), "h": (-26, 0, 10), "j": (52,), "gi": (48,), "p": (1.8,), "al": (0.72, 0.60, 0.80)}, {"t": 0.8, "b": (0, -0.28, 0.05), "r": (4, 0, 6), "al": (0.95, 0.07, 0.72), "h": (0, 12, 10), "s": (0.4, 1, 1, 1)}, {"t": 1.2, "s": (0.35, 0.4, 0.9, 1), "r": (3, 4, 10), "j": (14,), "p": (0.9,)},
                        {"t": 1.9, "s": (0.3, 0.3, 0.35, 0.4), "b": (0.10, -0.36, 0.05), "r": (6, 6, 17), "h": (2, 20, 22), "j": (15,), "gi": (-24,), "fl": (1.02, 0.07, -0.36), "fr": (-1.0, 0.07, -0.44), "ar": (-0.80, 0.07, 0.86), "tl": (-10, 16)}, {"t": 2.6, "p": (0.7,), "j": (18,), "to": (0.35, 26, 12)}, {"t": 3.2}]},
}

# go [왼쪽, 앞] · stride 디딘 동안 몸이 가는 거리(m) → 1배 빠르기 = stride ÷ (duty × t)
GAITS = {
    "rz_walk": {"go": (0, 1), "stride": 0.52, "t": 1.00, "duty": 0.62, "lift": 0.20},
    "rz_run": {"go": (0, 1), "stride": 0.95, "t": 0.74, "duty": 0.42, "lift": 0.34},      # 두꺼비 뜀: 뒷발로 밀고 앞발로 받는다
    "rz_back": {"go": (0, -1), "stride": 0.42, "t": 0.96, "duty": 0.62, "lift": 0.18},
    "rz_side_l": {"go": (1, 0), "stride": 0.36, "t": 0.84, "duty": 0.62, "lift": 0.17},
    "rz_side_r": {"go": (-1, 0), "stride": 0.36, "t": 0.84, "duty": 0.62, "lift": 0.17},
}


def _loc(arm, bone: str, r: Matrix) -> Quaternion:
    m = arm.data.bones[bone].matrix_local.to_3x3()
    return (m.inverted() @ r @ m).to_quaternion()


def _rot(arm, bone: str, q: Quaternion) -> Matrix:
    m = arm.data.bones[bone].matrix_local.to_3x3()
    return m @ q.to_matrix() @ m.inverted()


def _pose(arm, k: dict, t: float) -> dict:
    """자세 → {뼈: (회전, 옮김, 크기)}."""
    bs = arm.data.bones
    r, off, c = _spin(*k["r"]), _w(k["b"]), bs["body"].head_local
    rc, cc = _spin(*k["c"]), bs["chest"].head_local
    out = {"body": (_loc(arm, "body", r), bs["body"].matrix_local.to_3x3().inverted() @ off, None), "chest": (_loc(arm, "chest", rc), None, None),
           "head": (_loc(arm, "head", _spin(*k["h"])), None, None), "jaw": (_loc(arm, "jaw", _spin(k["j"][0], 0)), None, None),
           "pouch": (Quaternion(), None, (1 + (k["p"][0] - 1) * 0.5, 1 + (k["p"][0] - 1) * 0.35, k["p"][0]))}
    wag = 4.0 * math.sin(math.tau * 0.9 * t)
    for s, sg in (("l", 1), ("r", -1)):
        out[f"gill_{s}"] = (_loc(arm, f"gill_{s}", _spin(-0.35 * k["gi"][0] + 0.6 * wag, -sg * 0.75 * k["gi"][0] + wag * sg)), None, None)
    for i in range(4):
        v = k["s"][i] * (1 + 0.020 * math.sin(math.tau * 0.8 * t + i * 1.7))
        out[f"sac_{i}"] = (Quaternion(), None, (v, v, v))
    out["tail"] = (_loc(arm, "tail", _spin(-k["tl"][0], k["tl"][1])), None, None)
    out["tail_1"] = (_loc(arm, "tail_1", _spin(-0.6 * k["tl"][0], 1.2 * k["tl"][1])), None, None)
    ln, dip, bend = k["to"]
    for i in range(TONGUE):
        q = _spin(dip if i == 0 else 0.0, bend / TONGUE)
        out[f"tongue_{i}"] = (_loc(arm, f"tongue_{i}", q), (0, ln / TONGUE * (0.35 if i == 0 else 1.217), 0), None)
    for s, sg in (("l", 1), ("r", -1)):
        # 뒷다리는 몸 틀, 앞다리는 가슴 틀에서 푼다
        foot = r.inverted() @ (_w(k["f" + s]) - c - off) + c
        qa, qb = _two(arm, f"thigh_{s}", f"shin_{s}", foot, r.inverted() @ Vector((sg * 0.31, -0.42, 0.28)))
        out[f"thigh_{s}"], out[f"shin_{s}"] = (qa, None, None), (qb, None, None)
        lift = max(k["f" + s][1] - 0.07, 0.0)
        up = r @ _rot(arm, f"thigh_{s}", qa) @ _rot(arm, f"shin_{s}", qb)
        out[f"toe_{s}"] = (_loc(arm, f"toe_{s}", up.inverted() @ _spin(min(lift * 170, 58), k["r"][1] * 0.6)), None, None)
        hand = r.inverted() @ (_w(k["a" + s]) - c - off) + c
        hand = rc.inverted() @ (hand - cc) + cc
        qa, qb = _two(arm, f"arm_{s}", f"fore_{s}", hand, (r @ rc).inverted() @ Vector((sg * 0.5, 0.8, 0.15)))
        out[f"arm_{s}"], out[f"fore_{s}"] = (qa, None, None), (qb, None, None)
        lift = max(k["a" + s][1] - 0.07, 0.0)
        up = r @ rc @ _rot(arm, f"arm_{s}", qa) @ _rot(arm, f"fore_{s}", qb)
        out[f"hand_{s}"] = (_loc(arm, f"hand_{s}", up.inverted() @ _spin(min(lift * 90, 62), (k["r"][1] + k["c"][1]) * 0.6)), None, None)
    return out


def _bake(arm, action, pose, name: str, length: float, at) -> None:
    n = round(length * FPS)
    keys: dict = {}
    last: dict = {}
    for i in range(n + 1):
        t = length * i / n
        for bone, (q, l, s) in pose(arm, at(t), t).items():
            if bone in last and last[bone].dot(q) < 0:
                q = -q
            last[bone] = q
            keys.setdefault(bone, []).append((i / FPS, q, tuple(l) if l is not None else None, s))
    action(arm, name, length, keys, True)


def _rows(c: dict, stand: dict) -> list:
    rows, prev = [], {**stand, **c.get("from", {})}
    for raw in c["keys"]:
        k = {**stand, **c.get("from", {})} if raw.get("stand") else dict(prev)
        k.update({x: y for x, y in raw.items() if x in stand})
        rows.append((raw["t"], k))
        prev = dict(k)
    return rows


def build(arm, action) -> None:
    for name, c in CLIPS.items():
        rows = _rows(c, STAND)
        length = rows[-1][0]

        def at(t: float, c=c, rows=rows, length=length) -> dict:
            k = eater_clips._mix(rows, t, STAND)
            if "breathe" in c:
                u = math.sin(math.tau * t / length)
                k["b"][1] += 0.014 * c["breathe"] * u
                k["c"][0] -= 1.2 * c["breathe"] * u
            if "shake" in c and c["shake"][0] <= t <= c["shake"][1]:
                k["r"][2] += math.sin(t * 52) * c["shake"][2] * 1.6
                k["b"][1] += abs(math.sin(t * 52)) * 0.012 * c["shake"][2]
            return k
        _bake(arm, action, _pose, name, length, at)

    for name, g in GAITS.items():
        def walk(t: float, g=g, run=name == "rz_run") -> dict:
            p = t / g["t"]
            k = {f: list(v) for f, v in STAND.items()}
            for f, ph in (("al", 0.0), ("fr", 0.06), ("ar", 0.5), ("fl", 0.56)) if not run else (("al", 0.46), ("ar", 0.52), ("fl", 0.0), ("fr", 0.03)):
                d, up = eater_clips._step(p + ph, g["duty"], g["stride"], g["lift"])
                k[f][0] += g["go"][0] * d
                k[f][1] += up
                k[f][2] += g["go"][1] * d
            if run:
                u = math.tau * (p + 0.02)
                k["b"][1] += 0.13 - 0.17 * math.cos(u - 2.9)
                k["r"][0] = 13.0 * math.sin(u - 2.6)
                k["h"][0] = -11.0 * math.sin(u - 2.6) - 6
                k["gi"] = [-18]
                k["tl"] = [14 * math.sin(u - 1.6), 0]
                k["s"] = [1 + 0.07 * math.sin(u + 1)] * 4
                return k
            q = math.sin(math.tau * (p - 0.08))
            fw = g["go"][1]
            k["b"][1] += 0.022 * math.cos(math.tau * 2 * p) - 0.03
            k["b"][0] = 0.055 * q
            k["r"][1] = -9.0 * q * (fw or 0.3)
            k["r"][2] = 4.5 * q
            k["c"][1] = 11.0 * q * (fw or 0.2)                                       # 도롱뇽처럼 몸을 S로 휜다
            k["h"][1] = -4.0 * q * (fw or 0.2)
            k["p"] = [1.12 + 0.12 * math.sin(math.tau * p)]
            k["tl"] = [4, -16 * math.sin(math.tau * (p - 0.25)) * (fw or 0.5)]
            k["s"] = [1 + 0.045 * math.sin(math.tau * (2 * p + i * 0.27)) for i in range(4)]
            return k
        _bake(arm, action, _pose, name, g["t"], walk)


# ------------------------------------------------------------------ 부푼 포자등

HANG = {"b": (0, 0, 0), "r": (0, 0, 0), "c": (1, 1), "v": (0, 0, 0), "g": (1,)}
PUFF = {
    # 부풀어 비추기: 숨을 들이켜듯 오므렸다(0.5) 갓이 터질 듯 부풀고(1.0), 한 번에 빛을 쏟으며 납작 퍼진다(1.2)
    "pz_swell": {"keys": [{"t": 0}, {"t": 0.42, "c": (0.80, 1.16), "b": (0, 0.10, 0), "v": (-10, 26, 30), "g": (0.6,)}, {"t": 1.04, "c": (1.24, 1.30), "b": (0, 0.24, 0), "v": (-14, 40, 70), "g": (1.7,)}, {"t": 1.2, "c": (1.50, 0.74), "b": (0, 0.02, 0), "v": (46, -30, 0), "g": (2.3,)}, {"t": 1.5, "c": (1.30, 0.80), "v": (34, -10, -20), "g": (1.2,)}, {"t": 2.0, "c": (0.90, 1.06), "v": (4, 8, 0), "g": (0.6,)}, {"t": 2.6, "stand": 1}]},
    # 떠서 다가오기: 몸을 뒤로 젖혔다(0.6) 갓을 세 번 오므리며 미끄러져 와 뿌리로 훑는다(1.15)
    "pz_drift": {"keys": [{"t": 0}, {"t": 0.6, "r": (-26, 0, 0), "b": (0, 0.16, -0.22), "c": (1.22, 0.86), "v": (24, -18, 0)}, {"t": 0.78, "r": (30, 0, 0), "c": (0.80, 1.20), "v": (-12, 20, 0), "b": (0, 0.02, 0.05), "g": (1.3,)}, {"t": 0.98, "r": (38, 0, 8), "c": (1.14, 0.90), "v": (6, 12, 0)}, {"t": 1.15, "r": (24, 0, -6), "c": (0.80, 1.18), "v": (40, -34, 40), "b": (0, -0.12, 0.10), "g": (1.6,)}, {"t": 1.4, "r": (-10, 0, 0), "c": (1.16, 0.90), "v": (16, -10, 0)}, {"t": 2.1, "stand": 1}]},
    # 꺼졌다 물 위에 다시 켜지기: 오므라들며 꺼지고(0.45), 다른 자리에서 쪼그라든 채 떨다 활짝 핀다(1.75)
    "pz_blink": {"keys": [{"t": 0}, {"t": 0.40, "c": (0.34, 0.50), "b": (0, -0.55, 0), "v": (-22, 60, 90), "g": (0.05,)}, {"t": 1.10, "c": (0.30, 0.46), "b": (0, -0.60, 0)}, {"t": 1.54, "c": (0.62, 0.90), "b": (0, -0.20, 0), "v": (-16, 40, 60), "g": (0.9,)}, {"t": 1.75, "c": (1.44, 0.82), "b": (0, 0.10, 0), "v": (44, -24, -20), "g": (2.2,)}, {"t": 2.1, "c": (0.92, 1.05), "v": (10, 0, 0), "g": (1.0,)}, {"t": 3.0, "stand": 1}]},
    # 포자 씨 날리기: 뿌리를 말아 꼬았다가(1.0) 풀며 두 바퀴 돌아 뿌리 끝의 씨를 털어 낸다(1.3~2.1)
    "pz_spore": {"keys": [{"t": 0}, {"t": 0.45, "c": (0.84, 1.14), "b": (0, 0.08, 0), "v": (-16, 50, 80), "g": (0.8,)}, {"t": 0.95, "c": (0.72, 1.22), "b": (0, -0.14, 0), "v": (-22, 64, 150), "g": (1.5,)}, {"t": 1.12, "c": (1.30, 0.84), "b": (0, 0.26, 0), "v": (54, -20, 60), "g": (1.9,)},
                         {"t": 1.35, "r": (8, 0, 10), "v": (62, -30, -40)}, {"t": 1.6, "c": (1.16, 0.96), "r": (-8, 0, 8), "v": (56, -26, -130), "b": (0, 0.30, 0)}, {"t": 1.85, "r": (-6, 0, -10), "v": (60, -30, -210), "g": (1.5,)}, {"t": 2.1, "r": (8, 0, -6), "c": (1.22, 0.88), "v": (48, -16, -260)}, {"t": 2.5, "r": (0, 0, 0), "c": (0.90, 1.04), "b": (0, 0.0, 0), "v": (6, 10, -200), "g": (0.5,)}, {"t": 3.3, "stand": 1}]},
    "pz_look": {"keys": [{"t": 0}, {"t": 0.4, "r": (0, 40, 14), "c": (1.10, 0.92), "v": (12, 0, 20), "g": (1.4,)}, {"t": 0.9, "r": (0, -40, -14), "c": (0.92, 1.08), "v": (2, 14, -20), "g": (0.7,)}, {"t": 1.4, "stand": 1}]},
    "pz_reel": {"keys": [{"t": 0}, {"t": 0.12, "r": (-34, 0, 16), "b": (0, 0.05, -0.25), "c": (1.24, 0.72), "v": (30, -20, 0), "g": (0.4,)}, {"t": 0.4, "r": (16, 0, -8), "c": (0.88, 1.12), "v": (-4, 10, 0)}, {"t": 0.85, "stand": 1}]},
    "pz_fall": {"keys": [{"t": 0}, {"t": 0.2, "r": (-24, 0, 22), "c": (1.2, 0.76), "g": (0.3,)}, {"t": 0.6, "b": (0, -0.62, 0), "r": (12, 0, 14), "c": (0.92, 0.80), "v": (40, 30, 0)}, {"t": 0.9}]},
    "pz_kneel": {"loop": True, "from": {"b": (0, -0.62, 0), "r": (12, 0, 14), "c": (0.92, 0.80), "v": (40, 30, 0), "g": (0.3,)}, "keys": [{"t": 0}, {"t": 0.7, "c": (1.0, 0.74), "g": (0.6,)}, {"t": 1.4, "stand": 1}]},
    # 끝: 갓이 마지막으로 부풀었다 쭈그러들며 뿌리 위로 내려앉는다
    "pz_end": {"keys": [{"t": 0}, {"t": 0.35, "c": (1.36, 1.24), "g": (2.2,), "v": (30, -20, 0), "b": (0, 0.18, 0)}, {"t": 0.6, "c": (1.10, 0.62), "g": (0.5,), "b": (0, -0.20, 0), "r": (0, 0, 14)}, {"t": 1.2, "c": (0.90, 0.60), "b": (0.05, -0.80, 0), "r": (10, 0, 26), "v": (60, 30, 20), "g": (0.25,)}, {"t": 1.9, "c": (0.98, 0.40), "b": (0.08, -1.00, 0), "r": (12, 0, 32), "v": (74, 24, 20), "g": (0.02,)}, {"t": 2.4}]},
}
DRIFTS = {"pz_idle": (2.4, 0, 0, 0.7), "pz_walk": (1.5, 15, 0, 1.0), "pz_run": (0.9, 27, 0, 1.25), "pz_back": (1.5, -13, 0, 1.0), "pz_side_l": (1.5, 3, 13, 1.0), "pz_side_r": (1.5, 3, -13, 1.0)}


def _pose_puff(arm, k: dict, t: float) -> dict:
    bs = arm.data.bones
    r = _spin(*k["r"])
    w, h = k["c"]
    out = {"body": (_loc(arm, "body", r), bs["body"].matrix_local.to_3x3().inverted() @ _w(k["b"]), None), "cap": (Quaternion(), None, (w, h, w)), "core": (Quaternion(), None, (k["g"][0],) * 3)}
    spread, curl, twist = k["v"]
    for i in range(ROOTS):
        a = math.tau * i / ROOTS + 0.26
        for j in range(JOINTS):
            sway = (5 + 3 * j) * math.sin(math.tau * 0.42 * t - 0.9 * j + 1.3 * i)
            open_ = (spread if j == 0 else curl * 0.6) + sway
            axis = Vector((-math.sin(a), math.cos(a), 0))                                # 바깥으로 여는 축
            m = Matrix.Rotation(math.radians(twist) / JOINTS, 3, "Z") @ Matrix.Rotation(-math.radians(open_), 3, axis)
            lag = _spin(-0.55 * k["r"][0] / JOINTS, 0, -0.55 * k["r"][2] / JOINTS) if j else _spin(-0.5 * k["r"][0], 0, -0.5 * k["r"][2])
            out[f"vine_{i}_{j}"] = (_loc(arm, f"vine_{i}_{j}", lag @ m), None, None)
    return out


def build_puff(arm, action) -> None:
    for name, c in PUFF.items():
        rows = _rows(c, HANG)

        def at(t: float, rows=rows) -> dict:
            return eater_clips._mix(rows, t, HANG)
        _bake(arm, action, _pose_puff, name, rows[-1][0], at)
    for name, (length, lean, side, amp) in DRIFTS.items():
        def swim(t: float, length=length, lean=lean, side=side, amp=amp) -> dict:
            p = t / length
            beat = max(math.sin(math.tau * p), 0.0) ** 1.4 - 0.35 * max(-math.sin(math.tau * p), 0.0)     # 해파리: 빨리 오므리고 천천히 편다
            up = math.sin(math.tau * (p - 0.16))
            return {"b": [0.03 * math.sin(math.tau * p), 0.075 * amp * up, 0], "r": [lean + 3 * up, 0, side + 2.5 * math.cos(math.tau * p)], "c": [1 - 0.13 * amp * beat, 1 + 0.12 * amp * beat], "v": [8 - 20 * amp * beat, 6 + 16 * amp * beat, 0], "g": [1 + 0.15 * beat]}

        def pose(a, k, t, length=length) -> dict:                                       # 뿌리 흔들림도 한 바퀴에 맞춰 이어 돈다
            return _pose_puff(a, k, t / length / 0.42)
        _bake(arm, action, pose, name, length, swim)
