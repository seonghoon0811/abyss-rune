"""일하는 동작(12-23): 곡괭이·도끼·삽·비·갈퀴·망치질과 짐 다루기(우물 줄 당기기, 물동이, 자루·건초 단, 수레에 싣기).

성훈 님 12-23 「상체 하체는 그대로고 팔이 무슨 관절이 3개 이상 같아」 — 받아 온 곡괭이질·삽질은 손목이 84~104° 꺾여 있었고 손이 자루와 따로 놀았다.
그래서 자루가 지나는 길을 먼저 정하고, 허리·골반·무릎이 그 일을 하고, 두 손은 자루를 쥔 채 따라가게 짠다(손목은 WRIST°까지만 꺾인다).
때와 때 사이는 멈추지 않고 이어지는 곡선(PCHIP)이라 한 때마다 뚝뚝 서지 않는다. life_moves.py가 부른다.
좌표 = 모델 공간(x 왼쪽, y 위, z 앞, m). 짐이 놓이는 높이와 때(초)는 src/view/npc_work.gd·npc_well.gd의 표와, 쥔 자리는 work_tool.gd와 같아야 한다.
"""
from __future__ import annotations

import numpy as np
from scipy.interpolate import PchipInterpolator

import mocap as M
import motion_forge as F

WRIST = 42.0        ## 손목이 꺾이는 끝(°) — 사람이 연장을 쥘 때 20~45
POLE = {"l": (0.75, -1.0, -0.25), "r": (-0.75, -1.0, -0.25)}


def curve(keys: list, times: np.ndarray, loop: float = 0.0) -> np.ndarray:
    """[(초, 값들)] → 때마다의 값[T, n]. 때를 지나도 멈추지 않고, 넘치지도 않는다. loop = 되풀이 길이(초)."""
    t = np.array([k[0] for k in keys], float)
    v = np.array([np.atleast_1d(k[1]) for k in keys], float)
    if loop:
        t, v = np.concatenate([t - loop, t, t + loop]), np.concatenate([v, v, v])
    keep = np.concatenate([[True], np.diff(t) > 1e-6])
    t, v = t[keep], v[keep]
    if len(t) == 1:
        return np.repeat(v, len(times), 0)
    return PchipInterpolator(t, v, axis=0)(np.clip(times, t[0], t[-1]))


def dense(c: F.Clip, v: np.ndarray) -> list:
    return [(float(t), tuple(v[i])) for i, t in enumerate(c.times)]


def stance(stand: F.Clip, length: float, left: tuple, right: tuple) -> F.Clip:
    """두 발목을 (옆, 앞)에 놓고 선 바탕. 골반은 두 발 사이."""
    c = F.hold(stand, 0.0, length)
    _, P = F.fk(c)
    y = P["pelvis"][0][1]
    c = F.move(c, "pelvis", [(0, (0, -0.03, 0))])
    for s, (x, z) in (("l", left), ("r", right)):
        c = M.legs(c, s, np.repeat([[x, M._rest()[1][f"foot_{s}"][1], z]], c.T, 0))
    assert abs(y - 0.93) < 0.06
    return M.flat(c)


def body(c: F.Clip, hips: list, spine: list, loop: float = 0.0, look: float = 0.45) -> F.Clip:
    """골반을 옮기고(발은 그 자리) 허리를 굽히고 돌린다. spine = (앞으로 굽힘°, 왼쪽으로 돌림°, 오른쪽으로 기움°). 고개는 look만큼 되돌려 앞을 본다."""
    h, s = curve(hips, c.times, loop), curve(spine, c.times, loop)
    c = F.plant(c, F.move(c, "pelvis", dense(c, h)))
    hip = s * np.array([0.3, 0.35, 0.3])
    before = c
    c = F.turn(c, "pelvis", dense(c, hip))
    c = F.plant(before, c)
    c = F.turn_spread(c, ["spine_01", "spine_02", "spine_03"], dense(c, s - hip))
    return F.turn_spread(c, ["neck_01", "Head"], dense(c, s * np.array([-look, -look * 0.8, -look])))


def _hole(s: str) -> tuple:
    """손 국소: (주먹 구멍 가운데, 새끼 → 검지, 아래팔을 곧게 이은 쪽)."""
    pi, pp, pm = (F._rest(f"{b}_01_{s}")[1] for b in ("index", "pinky", "middle"))
    axis = (pi - pp) / np.linalg.norm(pi - pp)
    f = pm / np.linalg.norm(pm)
    fwd = f - axis * f.dot(axis)
    fwd /= np.linalg.norm(fwd)
    flat = np.cross(fwd, axis)
    return pm * 0.89 + flat * (0.023 if s == "l" else -0.023) - axis * 0.016, axis, np.array([0.0, 1.0, 0.0])


THUMB = ((-0.203, -0.001, -0.062), (1.152, 0.0, 0.09), (0.351, 0.0, -0.366))      ## 엄지 세 마디: 검지·중지 위를 덮는다(왼손, 회전 벡터)


def _vec(v) -> np.ndarray:
    v = np.asarray(v, float)
    a = np.linalg.norm(v)
    return np.array([*(v / a * np.sin(a / 2)), np.cos(a / 2)])


def fist(c: F.Clip, s: str, bend: tuple = (56.0, 68.0, 56.0)) -> F.Clip:
    """자루를 감아쥔 주먹. 대검 쥔 손(b_idle_sh)은 첫 마디만 굽고 나머지는 펴져 있어 가는 자루에서는 손을 편 것처럼 보인다 → 마디마다 말아 쥔다."""
    src = F.load("b_idle_sh")
    c = F.copy_fingers(c, s, src, 0.1)
    for f in ("index", "middle", "ring", "pinky"):
        rest = F._rest(f"{f}_01_{s}")[0]
        q = F.qmul(F.qinv(rest[None]), src.rot[f"{f}_01_{s}"][:1])[0]
        axis = q[:3] * (1 if q[3] >= 0 else -1)      # 이 손가락이 굽는 축(뼈 국소)
        axis = axis / np.linalg.norm(axis)
        for k, a in enumerate(bend):
            c.rot[f"{f}_0{k + 1}_{s}"] = np.repeat(F.qmul(F._rest(f"{f}_0{k + 1}_{s}")[0][None], _vec(axis * np.radians(a))[None]), c.T, 0)
    for k, v in enumerate(THUMB):
        turn = _vec(np.array(v) * ((1, 1, 1) if s == "l" else (1, -1, -1)))
        c.rot[f"thumb_0{k + 1}_{s}"] = np.repeat(F.qmul(F._rest(f"thumb_0{k + 1}_{s}")[0][None], turn[None]), c.T, 0)
    return c


def grip(c: F.Clip, s: str, at: np.ndarray, along: np.ndarray, pole=None, thumb: float = 0.0, most: float = WRIST) -> F.Clip:
    """손이 at[T,3]에서 along[T,3] 쪽으로 뻗은 자루를 쥐게. 손바닥이 아래팔을 가장 덜 꺾는 쪽으로 돌고, 그래도 most°를 넘으면 자루를 조금 비껴 쥔다.
    thumb = 1이면 엄지가 along 쪽, −1이면 반대쪽, 0이면 덜 꺾이는 쪽."""
    g0, axis, up = _hole(s)
    best = None
    along = along / np.linalg.norm(along, axis=-1, keepdims=True)
    for sign in ([thumb] if thumb else [1.0, -1.0]):
        out, R, fore = c, None, None
        for k in range(7):
            if k == 0:
                w = at - F.qrot(F.fk(c)[0][f"hand_{s}"], np.repeat(g0[None], c.T, 0))
            else:
                G, P = F.fk(out)
                fore = P[f"hand_{s}"] - P[f"lowerarm_{s}"]
                fore /= np.linalg.norm(fore, axis=-1, keepdims=True)
                want = F._frame(along * sign, fore)
                mine = F._frame(np.repeat(axis[None], c.T, 0), np.repeat(up[None], c.T, 0))
                R = F._mat2q(np.einsum("tij,tkj->tik", want, mine))
                y = F.qrot(R, np.repeat(up[None], c.T, 0))
                a = np.degrees(np.arccos(np.clip((y * fore).sum(-1), -1, 1)))
                R = F.qnorm(F.qmul(F.qslerp(np.repeat([[0, 0, 0, 1.0]], c.T, 0), F.qfrom_to(y, fore), np.clip((a - most) / np.maximum(a, 1e-3), 0, 1)), R))
                w = at - F.qrot(R, np.repeat(g0[None], c.T, 0))
            out = F.reach(c, s, [(float(t), tuple(w[i]), 1.0) for i, t in enumerate(c.times)], pole=POLE[s] if pole is None else pole, keep_hand=False)
        G, P = F.fk(out)
        out.rot[f"hand_{s}"] = F.qnorm(F.qmul(F.qinv(G[f"lowerarm_{s}"]), R))
        if best is None or a.mean() < best[0]:
            best = (a.mean(), out)
    return fist(best[1], s)


def ease_wrists(c: F.Clip, most: float, free: float = 34.0) -> F.Clip:
    """받아 온 동작의 꺾인 손목을 펴 준다: free°까지는 그대로, 그 위는 most°에 가까워질수록 덜 꺾이게(손목 자리는 그대로)."""
    for s in "lr":
        G, P = F.fk(c)
        fore = P[f"hand_{s}"] - P[f"lowerarm_{s}"]
        fore /= np.linalg.norm(fore, axis=-1, keepdims=True)
        y = F.qrot(G[f"hand_{s}"], np.repeat([[0, 1.0, 0]], c.T, 0))
        a = np.degrees(np.arccos(np.clip((y * fore).sum(-1), -1, 1)))
        if a.max() <= free:
            continue
        soft = np.where(a > free, free + (most - free) * np.tanh((a - free) / (most - free)), a)
        back = F.qslerp(np.repeat([[0, 0, 0, 1.0]], c.T, 0), F.qfrom_to(y, fore), 1 - soft / np.maximum(a, 1e-3))
        c = c.copy()
        c.rot[f"hand_{s}"] = F.qnorm(F.qmul(F.qinv(G[f"lowerarm_{s}"]), F.qmul(back, G[f"hand_{s}"])))
    return c


try:
    from work_keys import KEYS      # work_solve.py가 찾은 자세 표
except ImportError:
    KEYS = {}


def pose(spec: dict, base: F.Clip, x: np.ndarray, times: np.ndarray | None = None) -> tuple:
    """x[N, 15] = 골반 옮김 3, 허리 3, 자루 끝 손 자리 3, 그 손에서 머리 쪽 3, 머리에서 다른 손까지 1, 팔꿈치를 바깥으로 든 각 왼·오 2.
    → (N장짜리 동작, 자루 끝 손 자리, 자루 방향)."""
    n = len(x)
    c = F.Clip(np.arange(n) / F.FPS if times is None else times, {k: np.repeat(v[:1], n, 0) for k, v in base.rot.items()}, {k: np.repeat(v[:1], n, 0) for k, v in base.pos.items()})
    c = body(c, list(zip(c.times, x[:, :3])), list(zip(c.times, x[:, 3:6])))
    at, d = x[:, 6:9], x[:, 9:12] / np.linalg.norm(x[:, 9:12], axis=-1, keepdims=True)
    for i, s in enumerate("lr"):
        r = np.radians(x[:, 13 + i])
        pole = np.stack([(1 if s == "l" else -1) * (0.45 * np.cos(r) + np.sin(r)), -np.cos(r) + 0.45 * np.sin(r), np.full(n, -0.3)], 1)
        w = at if s == spec["hold"] else at + d * (spec["far"] - x[:, 12:13])
        c = grip(c, s, w, -d, pole, spec["thumb"][i])
    return c, at, d


def work(name: str, stand: F.Clip) -> F.Clip:
    spec = TOOLS[name]
    T = spec["length"]
    n = int(round(T * F.FPS)) + 1
    times = np.arange(n) / F.FPS
    x = curve(KEYS[name], times, T)
    c, _, _ = pose(spec, stance(stand, T, *spec["feet"]), x, times)
    return c


def _k(t: float, head: tuple, touch: float, way: tuple, hold: tuple, hips: tuple, spine: tuple, other: float) -> dict:
    """한 때: head = 연장 머리가 있을 자리, touch = 거기 꼭 닿아야 하는 만큼(0~1), way = 자루 끝에서 머리 쪽."""
    w = 1.0 + 9.0 * touch
    return {"t": t, "aim": (head, (w * 0.6, w * 1.5, w * 0.6), way, 0.3 if touch else 1.0), "guess": [*hips, *spine, *hold, 0, 0, other, 10, 10]}


## 연장질: hold = 자루 끝을 내내 쥔 손, far = 머리에서 그 손까지(work_tool.gd at·far와 같아야 함), other = 다른 손이 머리에서 떨어진 범위,
## thumb = 엄지가 자루 끝 쪽(1)인지 머리 쪽(−1)인지(왼, 오른), keys = 때마다 연장이 있을 자리와 몸의 어림값 → work_solve.py가 다듬어 work_keys.py에 적는다
TOOLS = {
    # 어깨 너머로 들어 올려 온몸을 접으며 내리찍고, 자루를 젖혀 뽑는다
    "mine": {"length": 2.5, "feet": ((0.19, 0.24), (-0.19, -0.20)), "hold": "l", "far": 0.95, "other": (0.28, 0.76), "thumb": (-1, -1), "keys": [
        _k(0.0, (-0.03, 0.05, 1.0), 1, (0, -0.7, 0.71), (0, 0.72, 0.42), (0, -0.17, 0.02), (52, 0, 0), 0.66),
        _k(0.42, (-0.10, 0.75, 1.15), 0, (-0.1, -0.1, 0.95), (0.02, 0.88, 0.40), (-0.02, -0.08, -0.02), (24, -10, 3), 0.45),
        _k(0.72, (-0.25, 1.75, 0.80), 0, (-0.25, 0.7, 0.45), (0.04, 1.10, 0.40), (-0.03, -0.02, -0.06), (2, -16, 5), 0.36),
        _k(0.98, (-0.18, 2.10, -0.25), 0, (-0.2, 0.68, -0.6), (0.04, 1.48, 0.32), (-0.03, 0.0, -0.08), (-13, -16, 5), 0.34),
        _k(1.16, (-0.06, 2.35, 0.25), 0, (-0.08, 0.9, -0.2), (0.02, 1.55, 0.42), (0, -0.01, -0.03), (0, -8, 2), 0.36),
        _k(1.28, (0, 1.55, 1.30), 0, (0, 0.3, 0.92), (0, 1.25, 0.52), (0.01, -0.09, 0.02), (28, -2, 0), 0.45),
        _k(1.40, (0, 0.03, 1.0), 1, (0, -0.7, 0.71), (0, 0.70, 0.45), (0.02, -0.21, 0.05), (58, 2, 0), 0.66),
        _k(1.62, (0, 0.03, 1.0), 1, (0, -0.72, 0.69), (0, 0.72, 0.42), (0.02, -0.21, 0.04), (58, 2, 0), 0.66),
        _k(2.0, (-0.02, 0.04, 0.92), 1, (0, -0.78, 0.62), (0, 0.78, 0.36), (0, -0.18, 0.0), (52, 0, 0), 0.66)]},
    # 모탕 위 통나무(높이 0.42m, 앞 0.88m)를 내리쪼갠다. 치고 나서 숨을 고르며 겨눈다
    "chop": {"length": 3.0, "feet": ((0.20, 0.10), (-0.20, -0.08)), "hold": "l", "far": 0.80, "other": (0.22, 0.62), "thumb": (-1, -1), "keys": [
        _k(0.0, (0, 0.55, 0.92), 0.3, (0, -0.4, 0.91), (0, 0.85, 0.30), (0, -0.06, 0), (20, 0, 0), 0.52),
        _k(0.6, (0, 0.54, 0.92), 0.3, (0, -0.4, 0.91), (0, 0.85, 0.30), (0, -0.07, 0), (22, 0, 0), 0.52),
        _k(0.92, (-0.08, 1.05, 1.05), 0, (-0.1, 0.2, 0.95), (0.02, 0.95, 0.35), (-0.01, -0.04, -0.02), (12, -6, 2), 0.36),
        _k(1.15, (-0.18, 1.85, 0.60), 0, (-0.2, 0.85, 0.25), (0.04, 1.15, 0.38), (-0.02, -0.01, -0.05), (0, -11, 3), 0.28),
        _k(1.38, (-0.14, 2.10, -0.10), 0, (-0.2, 0.7, -0.55), (0.04, 1.50, 0.34), (-0.03, 0.0, -0.07), (-13, -13, 4), 0.27),
        _k(1.56, (-0.06, 2.25, 0.25), 0, (-0.08, 0.9, -0.2), (0.02, 1.55, 0.42), (0, -0.01, -0.03), (-2, -6, 2), 0.28),
        _k(1.68, (0, 1.55, 1.15), 0, (0, 0.3, 0.92), (0, 1.28, 0.50), (0, -0.07, 0.02), (18, 0, 0), 0.36),
        _k(1.80, (0, 0.42, 0.95), 1, (0, -0.37, 0.93), (0, 0.72, 0.35), (0, -0.16, 0.05), (42, 2, 0), 0.54),
        _k(2.05, (0, 0.42, 0.95), 1, (0, -0.37, 0.93), (0, 0.72, 0.35), (0, -0.16, 0.05), (42, 2, 0), 0.54),
        _k(2.5, (0, 0.52, 0.92), 0.3, (0, -0.4, 0.91), (0, 0.83, 0.30), (0, -0.08, 0), (24, 0, 0), 0.53)]},
    # 날을 밀어 넣고, 젖혀 떠서, 왼쪽으로 몸을 돌려 던진다. 오른손이 자루 끝, 왼손이 날 가까이
    "shovel": {"length": 3.4, "feet": ((0.19, 0.18), (-0.18, -0.20)), "hold": "r", "far": 1.14, "other": (0.55, 0.92), "thumb": (-1, 1), "keys": [
        _k(0.0, (0.05, 0.10, 1.05), 0.5, (0.12, -0.80, 0.58), (-0.14, 1.02, 0.42), (0, -0.08, 0.02), (34, -12, 0), 0.80),
        _k(0.5, (0.05, 0.02, 1.12), 1, (0.12, -0.78, 0.60), (-0.14, 0.92, 0.48), (0.02, -0.14, 0.09), (46, -14, 0), 0.78),
        _k(0.9, (0.05, -0.05, 1.16), 1, (0.12, -0.75, 0.64), (-0.14, 0.82, 0.48), (0.02, -0.20, 0.09), (54, -14, 0), 0.74),
        _k(1.3, (0.05, 0.10, 1.18), 1, (0.14, -0.58, 0.80), (-0.18, 0.76, 0.34), (-0.01, -0.21, 0.0), (52, -12, 0), 0.70),
        _k(1.75, (0.10, 0.62, 1.20), 0, (0.24, -0.25, 0.94), (-0.22, 0.90, 0.26), (0.0, -0.08, -0.02), (28, 4, 0), 0.66),
        _k(2.15, (0.66, 0.85, 0.98), 0, (0.62, -0.10, 0.78), (-0.16, 1.00, 0.32), (0.05, -0.03, 0.02), (14, 26, -3), 0.66),
        _k(2.45, (0.82, 0.76, 0.94), 0, (0.70, -0.15, 0.70), (-0.14, 1.00, 0.34), (0.05, -0.03, 0.02), (16, 29, -3), 0.66),
        _k(2.95, (0.30, 0.42, 1.10), 0, (0.32, -0.50, 0.80), (-0.15, 1.02, 0.36), (0.0, -0.05, 0.0), (24, 4, 0), 0.74),
        _k(3.2, (0.12, 0.20, 1.07), 0, (0.18, -0.72, 0.67), (-0.14, 1.03, 0.40), (0, -0.07, 0.01), (30, -7, 0), 0.78)]},
    # 오른쪽에서 왼쪽 앞으로 길게 쓸고, 살짝 들어 되돌린다. 몸무게가 두 발 사이를 오간다
    "sweep": {"length": 1.9, "feet": ((0.18, 0.14), (-0.17, -0.10)), "hold": "r", "far": 1.45, "other": (0.98, 1.24), "thumb": (0, 1), "keys": [
        _k(0.0, (-0.38, 0.0, 1.05), 1, (-0.19, -0.83, 0.50), (-0.10, 1.20, 0.34), (-0.06, -0.04, 0.0), (20, -20, 3), 1.12),
        _k(0.45, (0.02, 0.0, 1.16), 1, (0.06, -0.825, 0.55), (-0.08, 1.20, 0.36), (0.0, -0.05, 0.02), (23, -8, 0), 1.12),
        _k(0.9, (0.36, 0.0, 1.06), 1, (0.28, -0.825, 0.47), (-0.06, 1.20, 0.36), (0.06, -0.05, 0.03), (23, 4, -3), 1.12),
        _k(1.1, (0.38, 0.06, 1.08), 0.5, (0.28, -0.80, 0.50), (-0.06, 1.22, 0.36), (0.06, -0.04, 0.03), (21, 4, -3), 1.12),
        _k(1.42, (0.0, 0.10, 1.16), 0.3, (0.05, -0.815, 0.57), (-0.08, 1.26, 0.35), (0.0, -0.02, 0.01), (17, -8, 0), 1.12),
        _k(1.72, (-0.34, 0.06, 1.05), 0.5, (-0.18, -0.825, 0.50), (-0.10, 1.24, 0.34), (-0.05, -0.02, 0.0), (18, -18, 3), 1.12)]},
    # 앞으로 뻗어 대고 뒤로 몸을 실어 긁어 온 뒤, 들어 다시 뻗는다
    "rake": {"length": 2.3, "feet": ((0.17, 0.24), (-0.17, -0.20)), "hold": "r", "far": 1.50, "other": (1.02, 1.30), "thumb": (0, 1), "keys": [
        _k(0.0, (0.0, 0.0, 1.62), 1, (0.05, -0.70, 0.71), (-0.10, 1.06, 0.52), (0, -0.07, 0.11), (36, -12, 0), 1.16),
        _k(0.55, (0.0, 0.0, 1.40), 1, (0.05, -0.74, 0.66), (-0.10, 1.12, 0.40), (0, -0.07, 0.02), (26, -4, 0), 1.16),
        _k(1.1, (0.0, 0.0, 1.12), 1, (0.06, -0.79, 0.60), (-0.11, 1.19, 0.24), (0, -0.07, -0.10), (14, 5, 0), 1.16),
        _k(1.35, (0.0, 0.08, 1.16), 0.5, (0.06, -0.76, 0.65), (-0.11, 1.22, 0.24), (0, -0.05, -0.10), (12, 5, 0), 1.16),
        _k(1.8, (0.0, 0.16, 1.45), 0.3, (0.05, -0.69, 0.72), (-0.10, 1.18, 0.38), (0, -0.03, 0.0), (18, -3, 0), 1.16),
        _k(2.1, (0.0, 0.08, 1.64), 0.5, (0.05, -0.68, 0.73), (-0.10, 1.08, 0.50), (0, -0.05, 0.09), (32, -11, 0), 1.16)]},
}


TOOL_CLIPS = [f"l_{n}" for n in TOOLS] + ["l_forge"]


def forge(stand: F.Clip) -> F.Clip:
    """대장질: 왼손 집게로 쇠를 모루에 눌러 두고, 오른손 망치를 어깨 뒤로 들어 허리를 접으며 내리친다. 큰 매 둘에 잔매 하나."""
    T = 2.6
    c = stance(stand, T, (0.19, 0.14), (-0.19, -0.14))
    hips, spine, right = [], [], []
    up = ((-0.02, -0.02, -0.03), (2, -14, 4)), ((-0.27, 1.40, 0.14), (0.05, 0.80, -0.60))
    hit = ((0.01, -0.08, 0.03), (25, 6, 0)), ((-0.07, 0.86, 0.49), (0.16, 0.02, 0.98))
    bounce = ((0.0, -0.06, 0.01), (20, 2, 0)), ((-0.13, 1.00, 0.44), (0.12, 0.45, 0.88))
    half = ((0.0, -0.05, 0.0), (15, -4, 2)), ((-0.20, 1.18, 0.34), (0.08, 0.80, 0.45))
    for t, (b, h) in ((0.0, hit), (0.12, bounce), (0.52, up), (0.62, up), (0.80, hit), (0.92, bounce), (1.32, up), (1.42, up), (1.60, hit), (1.72, bounce), (1.95, half), (2.10, hit), (2.22, bounce), (2.45, half)):
        hips.append((t, b[0]))
        spine.append((t, b[1]))
        right.append((t, (*h[0], *h[1])))
    c = body(c, hips, spine, T)
    v = curve(right, c.times, T)
    c = grip(c, "r", v[:, :3], v[:, 3:], None, 1.0)
    n = c.T
    return grip(c, "l", np.repeat([TONGS[0]], n, 0), np.repeat([TONGS[1]], n, 0), None, 1.0)


TONGS = ((0.33, 0.95, 0.42), (-0.74, -0.20, 0.62))      ## 왼손이 쥔 집게의 자리와 방향: 끝이 모루 위에 머문다


SPINE = ["spine_01", "spine_02", "spine_03"]
OUT = {"l": (0.7, -1.0, -0.6), "r": (-0.7, -1.0, -0.6)}     ## 팔꿈치가 향할 쪽
LOW = 0.52          ## 0.34m 받침에 누운 자루의 가운데 높이
BED = 0.97          ## 0.8m 짐칸에 누운 자루의 가운데 높이
AHEAD = 0.72        ## 몸에서 짐까지
HALF = 0.29         ## 짐 가운데에서 손까지(옆)
SHOULDER = (-0.25, 1.58, 0.33)      ## 어깨에 멘 짐의 앞을 잡은 오른손
PAIL_TOP = (-0.10, 1.30, 0.74)      ## 다 올라온 두레박 손잡이의 자리 — npc_well.gd와 같게
SIDE = {"l": (0.27, 0.84, 0.06), "r": (-0.27, 0.84, 0.06)}

NAMES = {"l_forge": True, "l_mine": True, "l_chop": True, "l_shovel": True, "l_sweep": True, "l_rake": True,
         "l_draw": True, "l_take_pail": False, "l_walk_pail": True, "l_pour": False, "l_sack_up": False, "l_sack_down": False,
         "l_sack_set": False, "l_sack_take": False, "l_walk_sack": True, "l_box_set": False, "l_box_take": False,
         "l_stand_sack": True, "l_stand_pail": True, "l_hang_pail": False}


def _still(c: F.Clip, length: float) -> F.Clip:
    """서 있는 자세에서 시작하는 한 번짜리 동작의 바탕(기록 속 서기는 몸무게를 옮겨 가며 서 있어 그대로 쓰면 골반이 흐른다)."""
    return F.alive(F.hold(c, 0.0, length), 0.0, length, 0.6)


def _hand(c: F.Clip, s: str, keys: list, pole=None) -> F.Clip:
    """손목을 keys = [(초, 자리)]로. 손은 아래팔을 따라간다."""
    v = curve(keys, c.times)
    return F.reach(c, s, [(t, at, 1.0) for t, at in dense(c, v)], pole=pole or OUT[s], keep_hand=False)


def _dip(c: F.Clip, keys: list) -> F.Clip:
    """무릎을 굽혀 골반을 옮긴다(발은 그 자리). keys = [(초, (옆, 위, 앞))]."""
    return F.plant(c, F.move(c, "pelvis", keys))


def _fists(c: F.Clip, sides: str = "lr") -> F.Clip:
    for s in sides:
        c = fist(c, s)
    return c


def _back(c: F.Clip) -> F.Clip:
    out = c.copy()
    for tab in (out.rot, out.pos):
        for b in tab:
            tab[b] = tab[b][::-1].copy()
    return out


def _planted(stand: F.Clip, length: float) -> F.Clip:
    """한 발을 반 걸음 앞에 디디고 선 바탕(짐을 들고 내릴 때)."""
    return _still(stance(stand, length, (0.13, 0.15), (-0.15, -0.13)), length)


def draw(stand: F.Clip) -> F.Clip:
    """두 손을 번갈아 줄을 당겨 내린다(2초에 두 번). 당길 때마다 무릎을 굽혀 몸무게로 끌고, 놓은 손을 올릴 때 다시 일어선다."""
    T = 2.0
    c = F.loopify(_planted(stand, T), 0.4)
    c = body(c, [(0, (0.02, -0.03, 0.07)), (0.6, (0, -0.15, -0.05)), (1.0, (-0.02, -0.03, 0.07)), (1.6, (0, -0.15, -0.05))],
             [(0, (12, 16, 0)), (0.6, (27, 2, 0)), (1.0, (12, -16, 0)), (1.6, (27, -2, 0))], T)
    for s, x, lag in (("l", 1.0, 0.0), ("r", -1.0, 1.0)):
        one = [(0.0, (x * 0.02, 1.56, 0.62)), (0.55, (x * 0.05, 1.08, 0.50)), (0.95, (x * 0.10, 0.88, 0.40)), (1.3, (x * 0.22, 1.02, 0.42)), (1.7, (x * 0.12, 1.42, 0.56))]
        keys = sorted((((t + lag + k * T), at) for k in (-1, 0, 1) for t, at in one), key=lambda q: q[0])
        c = _hand(c, s, keys)
    return _fists(c)


def take_pail(stand: F.Clip) -> F.Clip:
    """우물 위까지 올라온 두레박의 손잡이를 몸을 숙여 오른손으로 잡고, 둘레돌 위로 넘겨 몸 옆으로 내린다. 왼손은 그동안 줄을 붙잡는다."""
    c = _planted(stand, 2.8)
    c = body(c, [(0, (0, -0.03, 0.04)), (0.8, (0.02, -0.07, 0.14)), (1.1, (0.02, -0.09, 0.13)), (1.7, (0.02, -0.06, -0.05)), (2.4, (0.03, -0.02, 0))],
             [(0, (10, 0, 0)), (0.8, (30, 18, 0)), (1.1, (31, 18, 0)), (1.7, (4, -10, 6)), (2.4, (1, 0, 7)), (2.8, (1, 0, 7))])
    c = _hand(c, "r", [(0, (-0.10, 1.10, 0.40)), (0.8, PAIL_TOP), (1.1, PAIL_TOP), (1.45, (-0.22, 1.30, 0.42)), (1.85, (-0.36, 1.16, 0.14)), (2.4, (-0.31, 0.80, 0.05))])
    c = _hand(c, "l", [(0, (0.06, 1.12, 0.44)), (1.1, (0.06, 1.14, 0.46)), (1.8, (0.28, 1.02, 0.26)), (2.4, SIDE["l"])])
    return _fists(c, "r")


def walk_pail(walk: F.Clip) -> F.Clip:
    """오른손에 물이 든 동이: 오른팔은 곧게 늘어지고 몸은 왼쪽으로 버틴다."""
    c = F.turn_spread(walk, SPINE, [(0, (2, 0, 6))])
    c = F.turn(c, "neck_01", [(0, (0, 0, -4))])
    c = F.turn(c, "upperarm_l", [(0, (0, 0, 10))])
    c = _hand(c, "r", [(0, (-0.31, 0.80, 0.05))])
    return _fists(c, "r")


def pour(stand: F.Clip) -> F.Clip:
    """동이를 들어 왼손으로 밑을 받치고 앞에 놓인 통에 숙여 붓는다. 1.2~2.5초에 물이 나온다."""
    c = _planted(stand, 3.8)
    c = body(c, [(0, (0.03, -0.02, 0)), (0.45, (0.02, -0.13, 0.02)), (1.1, (0, -0.06, 0.10)), (2.5, (0, -0.11, 0.13)), (3.1, (0, -0.05, 0)), (3.8, (0.02, -0.02, 0))],
             [(0, (1, 0, 7)), (0.45, (16, -12, 4)), (1.1, (20, 0, 0)), (2.5, (32, 4, 0)), (3.1, (6, -4, 2)), (3.8, (0, 0, 4))])
    c = _hand(c, "r", [(0, (-0.31, 0.80, 0.05)), (0.6, (-0.16, 1.02, 0.46)), (1.1, (-0.08, 1.06, 0.62)), (1.7, (-0.08, 0.98, 0.70)), (2.5, (-0.08, 0.95, 0.72)), (3.0, (-0.20, 1.00, 0.46)), (3.6, (-0.31, 0.80, 0.05))])
    c = _hand(c, "l", [(0, SIDE["l"]), (0.6, (0.12, 0.60, 0.46)), (1.0, (0.10, 0.58, 0.52)), (1.5, (0.10, 0.76, 0.44)), (2.5, (0.10, 0.76, 0.46)), (3.0, (0.14, 0.80, 0.44)), (3.6, SIDE["l"])])
    return _fists(c, "r")


def sack_up(lift: F.Clip, load: F.Clip) -> F.Clip:
    """받침에 누운 자루를 들어 가슴에 안았다가 무릎을 튕겨 오른쪽 어깨에 멘다. 1.75초에 잡고 4.6초에 어깨에 얹힌다."""
    c = F.cat(lift, F.hold(lift, lift.length, 1.9), 0.05)
    c = _dip(c, [(3.0, (0, 0, 0)), (3.55, (0, -0.10, 0)), (3.95, (0, 0.0, 0)), (4.5, (0, -0.05, 0)), (5.0, (0, 0, 0))])
    c = F.turn_spread(c, SPINE, [(3.2, (0, 0, 0)), (3.6, (6, 12, 0)), (4.2, (-8, -10, 8)), (4.9, (-2, 0, 5))])
    c = F.turn(c, "neck_01", [(3.6, (0, 0, 0)), (4.3, (0, 0, 6)), (5.4, (0, 0, 4))])
    mid = [(1.0, (0, LOW, AHEAD)), (1.75, (0, LOW, AHEAD)), (2.0, (0, LOW, AHEAD)), (2.7, (0, 0.82, 0.52)), (3.5, (0, 1.05, 0.38))]
    for s, x in (("l", 1.0), ("r", -1.0)):
        keys = [(t, (at[0] + x * HALF, at[1] - 0.05, at[2] - 0.05), 0.0 if t < 1.5 else 1.0) for t, at in mid]
        if s == "r":
            keys += [(3.95, (-0.32, 1.32, 0.42), 1.0), (4.5, SHOULDER, 1.0)]
        else:
            keys += [(3.95, (0.10, 1.32, 0.34), 1.0), (4.35, (0.0, 1.44, 0.24), 1.0), (4.75, (0.10, 1.25, 0.30), 1.0), (5.3, SIDE["l"], 1.0)]
        c = F.grip(c, s, load, 0.3, [(1.0, 0.0), (1.75, 1.0), (3.6, 1.0), (4.2, 0.0)])
        c = F.reach(c, s, keys, pole=(OUT[s][0], -1.0, 0.0))
        c = F.copy_fingers(c, s, load, 0.3)
    return c


def walk_sack(walk: F.Clip) -> F.Clip:
    c = F.turn_spread(walk, SPINE, [(0, (5, 0, 5))])
    c = F.turn(c, "neck_01", [(0, (-3, 0, 4))])
    c = F.reach(c, "r", [(0, SHOULDER, 1.0)], pole=(-0.7, -1.0, 0.0), keep_hand=False)
    return _fists(c, "r")


def sack_set(stand: F.Clip) -> F.Clip:
    """어깨의 짐을 무릎을 튕겨 앞으로 넘기고, 몸을 숙여 짐칸에 눕힌다. 1.5초에 닿고 1.75초에 놓는다."""
    c = _planted(stand, 2.8)
    c = body(c, [(0, (0, -0.02, 0)), (0.4, (0, -0.13, -0.03)), (0.8, (0, -0.01, 0.02)), (1.5, (0, -0.12, 0.10)), (1.8, (0, -0.11, 0.09)), (2.6, (0, -0.01, 0))],
             [(0, (3, 0, 5)), (0.4, (-3, -12, 7)), (0.9, (8, 10, 0)), (1.5, (34, 0, 0)), (1.8, (32, 0, 0)), (2.6, (0, 0, 0))])
    end = lambda x: (x * HALF, BED - 0.05, AHEAD - 0.05)
    c = _hand(c, "r", [(0, SHOULDER), (0.5, (-0.27, 1.54, 0.40)), (1.0, (-0.30, 1.30, 0.62)), (1.5, end(-1.0)), (1.75, end(-1.0)), (2.1, (-0.34, 0.98, 0.42)), (2.7, SIDE["r"])], pole=(-0.7, -1.0, 0.0))
    c = _hand(c, "l", [(0, SIDE["l"]), (0.5, (0.02, 1.40, 0.30)), (1.0, (0.22, 1.26, 0.54)), (1.5, end(1.0)), (1.75, end(1.0)), (2.1, (0.34, 0.98, 0.42)), (2.7, SIDE["l"])], pole=(0.7, -1.0, 0.0))
    return c


def box_set(stand: F.Clip, load: F.Clip) -> F.Clip:
    """안고 온 상자를 무릎으로 받쳐 올려 짐칸에 숙여 놓는다. 1.1초에 닿고 1.35초에 놓는다."""
    c = _planted(stand, 2.4)
    c = body(c, [(0, (0, -0.02, 0)), (0.35, (0, -0.11, -0.04)), (0.7, (0, -0.02, 0.02)), (1.1, (0, -0.12, 0.12)), (1.4, (0, -0.12, 0.11)), (2.2, (0, -0.01, 0))],
             [(0, (0, 0, 0)), (0.35, (2, 0, 0)), (0.7, (-4, 0, 0)), (1.1, (30, 0, 0)), (1.4, (30, 0, 0)), (2.2, (0, 0, 0))])
    _, P = F.fk(load)
    for s, x in (("l", 1.0), ("r", -1.0)):
        off = np.median(P[f"hand_{s}"] - (P["middle_01_l"] + P["middle_01_r"]) * 0.5, axis=0)
        off[0] = x * max(abs(off[0]), 0.28)
        keys = [(t, tuple(np.array(at) + off), 1.0) for t, at in ((0, (0, 1.03, 0.42)), (0.35, (0, 0.98, 0.42)), (0.7, (0, 1.16, 0.50)), (1.1, (0, 0.95, AHEAD)), (1.35, (0, 0.95, AHEAD)))]
        keys += [(1.7, (x * 0.34, 0.98, 0.42), 1.0), (2.3, SIDE[s], 1.0)]
        c = F.grip(c, s, load, 0.3, [(0, 1.0), (1.35, 1.0), (1.8, 0.0)])
        c = F.reach(c, s, keys, pole=OUT[s])
        c = F.copy_fingers(c, s, load, 0.3)
    return c


def stand_sack(stand: F.Clip) -> F.Clip:
    """어깨에 짐을 멘 채 선 자세(놀라거나 말을 걸어 멈췄을 때)."""
    return walk_sack(F.loopify(_still(stand, 3.0), 0.4))


def stand_pail(stand: F.Clip) -> F.Clip:
    return walk_pail(F.loopify(_still(stand, 3.0), 0.4))


def make(name: str, get) -> tuple[F.Clip, bool]:
    """get(이름) = life_moves.py가 구운 바탕 동작."""
    stand = lambda: get("l_stand_calm")
    load = lambda: get("l_walk_load")
    c = {
        "l_forge": lambda: forge(stand()),
        **{f"l_{n}": (lambda n=n: work(n, stand())) for n in TOOLS},
        "l_draw": lambda: draw(stand()),
        "l_take_pail": lambda: take_pail(stand()),
        "l_walk_pail": lambda: walk_pail(get("l_walk_plain")),
        "l_pour": lambda: pour(stand()),
        "l_sack_up": lambda: sack_up(get("l_box_up"), load()),
        "l_sack_down": lambda: _back(sack_up(get("l_box_up"), load())),
        "l_sack_set": lambda: sack_set(stand()),
        "l_sack_take": lambda: _back(sack_set(stand())),
        "l_stand_sack": lambda: stand_sack(stand()),
        "l_stand_pail": lambda: stand_pail(stand()),
        "l_hang_pail": lambda: _back(take_pail(stand())),
        "l_walk_sack": lambda: walk_sack(get("l_walk_firm")),
        "l_box_set": lambda: box_set(stand(), load()),
        "l_box_take": lambda: _back(box_set(stand(), load())),
    }[name]()
    return c, NAMES[name]
