"""몸짓 기록 묶음(character-motion-clip JSON: ACCAD·100STYLE)을 우리 사람 뼈대로 옮기기.

  load(path, t0, t1) → motion_forge.Clip (30fps, 처음 자리·보는 쪽 0) — 그다음은 mocap.py의 stay·cycle·pin으로 다듬는다

자료(github.com/fr4j4/pixel-series-mocap — 원본을 53뼈 사람에 옮겨 둔 것):
  ACCAD Open Motion Project, The Ohio State University (CC BY 3.0)
  100STYLE Dataset, Ian Mason (CC BY 4.0)
→ 게임의 만든 사람들·LICENSES.md에 두 이름을 꼭 적는다.

그 뼈대의 쉬는 자세가 공개돼 있지 않아, 같은 묶음에 든 Quaternius 동작(우리도 가진 동작)을 두 뼈대에서 견줘 뼈마다 축 차이 CAL을 구했다.
두 뼈대 모두 뼈가 제 +Y로 뻗어, 팔다리는 뻗은 쪽이 딱 맞게 비튼 각만 남겼다.
"""
from __future__ import annotations

import gzip
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mocap as M  # noqa: E402
import motion_forge as F  # noqa: E402

NAMES = {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest", "neck_01": "Neck", "Head": "Head"}
PARENT: dict[str, str | None] = {"Hips": None, "Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
for _s, _S in (("l", "Left"), ("r", "Right")):
    NAMES.update({f"clavicle_{_s}": _S + "Shoulder", f"upperarm_{_s}": _S + "UpperArm", f"lowerarm_{_s}": _S + "LowerArm", f"hand_{_s}": _S + "Hand",
                  f"thigh_{_s}": _S + "UpperLeg", f"calf_{_s}": _S + "LowerLeg", f"foot_{_s}": _S + "Foot", f"ball_{_s}": _S + "Toes"})
    PARENT.update({_S + "Shoulder": "UpperChest", _S + "UpperArm": _S + "Shoulder", _S + "LowerArm": _S + "UpperArm", _S + "Hand": _S + "LowerArm",
                   _S + "UpperLeg": "Hips", _S + "LowerLeg": _S + "UpperLeg", _S + "Foot": _S + "LowerLeg", _S + "Toes": _S + "Foot"})
HIPS = 1.012          ## 우리 골반 높이 ÷ 그쪽
## 우리 뼈 세계 회전 = 그쪽 뼈 세계 회전 · CAL
CAL = {
    "pelvis": (-0.1425, -0.0, 0.0, -0.9898),
    "spine_01": (-0.0104, 0.0, -0.0, 0.9999),
    "spine_02": (-0.0577, -0.0003, -0.0105, -0.9983),
    "spine_03": (-0.098, 0.0193, -0.0004, 0.995),
    "neck_01": (-0.2215, -0.0128, 0.0048, -0.9751),
    "Head": (-0.1505, -0.02, -0.0141, -0.9883),
    "clavicle_l": (0.0896, 0.1505, 0.1017, 0.9793),
    "upperarm_l": (-0.0, 0.9948, -0.0, 0.1022),
    "lowerarm_l": (-0.0, -0.9941, -0.0, -0.1084),
    "hand_l": (0.0236, 0.9757, 0.0369, 0.2148),
    "thigh_l": (-0.0, 0.0516, -0.0, 0.9987),
    "calf_l": (0.0, -0.0193, -0.0, 0.9998),
    "foot_l": (0.0, -0.3231, 0.0, 0.9464),
    "ball_l": (-0.0541, -0.6527, 0.0697, -0.7525),
    "clavicle_r": (-0.0969, 0.1467, 0.134, -0.9753),
    "upperarm_r": (-0.0, -0.985, 0.0, 0.1726),
    "lowerarm_r": (0.0, 0.9861, -0.0, -0.1661),
    "hand_r": (-0.0241, 0.9787, 0.0366, -0.2008),
    "thigh_r": (0.0, -0.1456, -0.0, 0.9893),
    "calf_r": (0.0, -0.0208, -0.0, -0.9998),
    "foot_r": (0.0, 0.3166, -0.0, 0.9486),
    "ball_r": (-0.0393, 0.6508, -0.0732, -0.7547),
}


def tuck(G: dict, deg: float) -> None:
    """옆으로 벌어져 늘어진 팔을 몸 쪽으로 deg° 모은다(ACCAD 기록은 가만히 서도 팔이 30°쯤 벌어짐). 들어 올린 팔일수록 덜."""
    for s, sign in (("l", -1.0), ("r", 1.0)):
        T = len(G["spine_03"])
        d = F.qrot(G[f"upperarm_{s}"], np.repeat([[0.0, 1.0, 0.0]], T, 0))
        w = np.clip((-d[:, 1] - 0.2) / 0.6, 0, 1)
        fwd = F.qrot(G["pelvis"], np.repeat([[0.0, 0.0, 1.0]], T, 0))
        fwd[:, 1] = 0
        fwd /= np.linalg.norm(fwd, axis=-1, keepdims=True) + 1e-9
        h = np.radians(deg) * 0.5 * w * sign
        q = np.concatenate([fwd * np.sin(h)[:, None], np.cos(h)[:, None]], -1)
        for b in ("upperarm", "lowerarm", "hand"):
            G[f"{b}_{s}"] = F.qnorm(F.qmul(q, G[f"{b}_{s}"]))


def load(path: str, t0: float = 0.0, t1: float = 1e9, soft: int = 1) -> F.Clip:
    with (gzip.open(path) if path.endswith("gz") else open(path)) as f:
        j = json.load(f)
    fps = float(j["fps"])
    n = len(j["frames"])
    at = np.arange(max(0.0, t0) * fps, min(n - 1, t1 * fps) + 1e-6, fps / F.FPS).round().astype(int)
    fr = [j["frames"][i] for i in at]
    T = len(fr)
    src: dict[str, np.ndarray] = {}
    for b, p in PARENT.items():
        q = np.array([f["q"].get(b, [0, 0, 0, 1]) for f in fr], float)
        src[b] = q if p is None else F.qnorm(F.qmul(src[p], q))
    G: dict[str, np.ndarray] = {}
    for ours, b in NAMES.items():
        g = F.qnorm(F.qmul(src[b], np.repeat(np.array(CAL[ours], float)[None], T, 0)))
        for k in range(1, T):
            if np.dot(g[k], g[k - 1]) < 0:
                g[k] = -g[k]
        G[ours] = F.qnorm(M.smooth(g, soft + (2 if ours.startswith("hand") else 0)))
    if "accad" in path:
        tuck(G, 20.0)
    if M._FINGERS is None:
        M._FINGERS = F.load("idle")
    rot = {b: np.repeat(F._rest(b)[0][None], T, 0) for b in F._skel()}
    pos = {b: np.repeat(F._rest(b)[1][None], T, 0) for b in F._skel()}
    for b in F.FINGERS_L + F.FINGERS_R:
        rot[b] = np.repeat(M._FINGERS.rot[b][:1], T, 0)
    par = F._parent_names()
    for b in NAMES:
        p = par[b]
        rot[b] = F.qnorm(F.qmul(F.qinv(G[p] if p in G else rot["root"]), G[b]))
    c = F.Clip(np.arange(T) / F.FPS, rot, pos)
    M._set_pelvis(c, M.smooth(np.array([f["hips"] for f in fr], float) * HIPS, soft))
    return M.place(M.flat(c))
