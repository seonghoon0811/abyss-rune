"""연장질의 때마다 몸 자세를 찾는다(12-23): 연장 머리가 닿을 자리와 자루 방향을 정해 주면, 손목·팔꿈치가 사람 범위 안이고 팔과 자루가
몸통·허벅지를 뚫지 않는 골반·허리·손 자리를 고른다. 결과 표(work_keys.py)를 work_moves.py가 읽어 이어 붙인다.
쓰는 법: python tools/assets/work_solve.py [mine chop shovel sweep rake]
"""
from __future__ import annotations

import pprint
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

import motion_forge as F
import work_moves as W

OUT = Path(__file__).with_name("work_keys.py")
STAND = str(Path(__file__).parents[2] / "assets/characters/life_moves.glb")
#           옆    위   앞(골반)     굽힘 돌림 기움     손 옆 위 앞      방향 옆 앞   다른손   팔꿈치 왼 오른
SPREAD = np.array([0.05, 0.05, 0.06, 9, 10, 4, 0.08, 0.10, 0.10, 7, 7, 0.05, 25, 25])
LOW = np.array([-0.10, -0.30, -0.14, -18, -32, -9, -0.45, 0.4, -0.1, -35, -35, 0, -50, -50])
HIGH = np.array([0.10, 0.02, 0.14, 62, 32, 9, 0.45, 2.1, 0.9, 35, 35, 9, 60, 60])


def _away(q, a, b):
    """점 q에서 선분 ab까지의 벡터."""
    d = b - a
    u = np.clip(((q - a) * d).sum(-1) / (d * d).sum(-1), 0, 1)[..., None]
    return q - a - d * u


def _full(x: np.ndarray, key: tuple) -> np.ndarray:
    """찾는 값의 방향(옆 °, 위 °)을 진짜 방향으로 바꿔 work_moves.pose가 읽는 꼴로."""
    way = np.array(key[2], float) / np.linalg.norm(key[2])
    side = np.cross([0, 1.0, 0], way)
    side = side / np.linalg.norm(side) if np.linalg.norm(side) > 1e-3 else np.array([1.0, 0, 0])
    up = np.cross(way, side)
    d = way + side * np.tan(np.radians(x[:, 9:10])) + up * np.tan(np.radians(x[:, 10:11]))
    return np.concatenate([x[:, :9], d / np.linalg.norm(d, axis=-1, keepdims=True), x[:, 11:]], 1)


def cost(spec: dict, base: F.Clip, x: np.ndarray, key: list, prior: np.ndarray) -> np.ndarray:
    """x[N, 14] 저마다의 자세 값 → 벌점[N]. key = (머리 자리, 머리 자리의 무게, 자루 방향, 방향 무게)."""
    full = _full(x, key)
    c, at, d = W.pose(spec, base, full)
    G, P = F.fk(c)
    head, hw, way, ww = key
    e = (((at + d * spec["far"] - np.array(head)) * np.array(hw)) ** 2).sum(-1) * 900
    way = np.array(way, float) / np.linalg.norm(way)
    e += (1 - (d * way).sum(-1)) * 60 * ww
    e += (((x - prior) / SPREAD) ** 2).sum(-1) * 0.035
    side = P["upperarm_l"] - P["upperarm_r"]
    side /= np.linalg.norm(side, axis=-1, keepdims=True)
    points = {}
    for s in "lr":
        grip = P[f"hand_{s}"] + F.qrot(G[f"hand_{s}"], np.repeat(W._hole(s)[0][None], c.T, 0))
        line = at if s == spec["hold"] else at + d * (spec["far"] - x[:, 11:12])
        e += (np.linalg.norm(grip - line, axis=-1) / 0.02) ** 2 * 2
        up, lo = P[f"lowerarm_{s}"] - P[f"upperarm_{s}"], P[f"hand_{s}"] - P[f"lowerarm_{s}"]
        up, lo = up / np.linalg.norm(up, axis=-1, keepdims=True), lo / np.linalg.norm(lo, axis=-1, keepdims=True)
        bend = np.degrees(np.arccos(np.clip((up * lo).sum(-1), -1, 1)))
        e += (np.maximum(18 - bend, 0) / 8) ** 2 + (np.maximum(bend - 112, 0) / 10) ** 2
        y = F.qrot(G[f"hand_{s}"], np.repeat([[0, 1.0, 0]], c.T, 0))
        wrist = np.degrees(np.arccos(np.clip((y * lo).sum(-1), -1, 1)))
        e += (np.maximum(wrist - 32, 0) / 7) ** 2
        for w in (0.0, 0.3, 0.6, 0.85):
            points[s, w] = (P[f"hand_{s}"] * (1 - w) + P[f"lowerarm_{s}"] * w, 0.045)
        points["elbow", s] = (P[f"lowerarm_{s}"], 0.02)
    for back in (-0.10, 0.0, 0.1, 0.2, 0.3, 0.45):
        points["bar", back] = (at + d * back, 0.02)
    for (_k, _w), (q, r) in points.items():
        for a, b, wide, deep in (("pelvis", "spine_03", 0.165, 0.135), ("spine_03", "neck_01", 0.175, 0.145), ("neck_01", "Head", 0.09, 0.13)):
            v = _away(q, P[a], P[b])
            sx = (v * side).sum(-1, keepdims=True)
            rest = v - side * sx
            f = np.sqrt((sx[:, 0] / (wide + r)) ** 2 + (np.linalg.norm(rest, axis=-1) / (deep + r)) ** 2)
            e += (np.maximum(1.05 - f, 0) / 0.12) ** 2
        for s in "lr":
            v = np.linalg.norm(_away(q, P[f"thigh_{s}"], P[f"calf_{s}"]), axis=-1)
            e += (np.maximum(0.09 + r - v, 0) / 0.03) ** 2
    return e


def solve(name: str, rounds: int = 45, crowd: int = 70) -> list:
    spec = W.TOOLS[name]
    stand = F.load("l_stand_calm", STAND)
    rng = np.random.default_rng(7)
    keys = spec["keys"]
    K = len(keys)
    start = np.array([k["guess"] for k in keys], float)
    base = W.stance(stand, 1.0, *spec["feet"])
    mean, sd = start.copy(), np.repeat(SPREAD[None], K, 0)
    best, score = start.copy(), np.full(K, 1e9)
    for r in range(rounds):
        x = mean[:, None] + sd[:, None] * rng.standard_normal((K, crowd, 14))
        x[:, 0] = best
        x = np.clip(x, LOW, HIGH)
        x[..., 11] = np.clip(x[..., 11], *spec["other"])
        e = np.stack([cost(spec, base, x[k], keys[k]["aim"], start[k]) for k in range(K)])
        for k in range(K):
            o = np.argsort(e[k])[:12]
            if e[k][o[0]] < score[k]:
                best[k], score[k] = x[k][o[0]], e[k][o[0]]
            mean[k] = 0.3 * mean[k] + 0.7 * x[k][o].mean(0)
            sd[k] = np.maximum(0.35 * sd[k] + 0.65 * x[k][o].std(0), SPREAD * 0.02)
    print(name, "벌점", np.round(score, 1))
    return [(k["t"], [round(float(q), 3) for q in _full(best[i:i + 1], k["aim"])[0]]) for i, k in enumerate(keys)]


if __name__ == "__main__":
    names = sys.argv[1:] or list(W.TOOLS)
    with Pool(4) as pool:
        table = {**W.KEYS, **dict(zip(names, pool.map(solve, names, chunksize=1)))}
    OUT.write_text('"""work_solve.py가 찾은 연장질 자세 표 — 손으로 고치지 말고 work_moves.TOOLS를 고쳐 다시 찾을 것."""\nKEYS = ' + pprint.pformat(table, width=170, sort_dicts=False) + "\n")
