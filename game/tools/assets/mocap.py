"""몸짓 기록(BVH)을 우리 사람 뼈대로 옮기기 — CMU 모션 캡처(카네기멜런 대학, mocap.cs.cmu.edu, 자유 사용)의 BVH판(B. Hahne).

  load(path)            : BVH를 읽어 30fps로 뼈마다 세계 회전·자리(첫 장면 = T자세)
  retarget(m, t0, t1)   : 구간을 우리 뼈대 Clip으로(motion_forge.Clip). 골반은 다리 길이 비율로 옮기고 처음 자리·보는 쪽을 0으로 맞춘다
  stay(c)               : 제자리 동작 — 골반이 떠도는 것을 줄이고 발이 바닥에 붙은 동안은 못 움직이게 묶는다
  cycle(c)              : 걷기·뛰기 — 왼발 디딤에서 다음 왼발 디딤까지 가장 잘 이어지는 한 걸음(두 발)을 골라 제자리 고리로 만들고
                          디딘 발이 몸이 가는 만큼 정확히 뒤로 밀리게 묶는다. (Clip, 땅 속도 m/s)를 돌려준다

원본 뼈의 '처음 T자세에서 세계 기준으로 돈 만큼'을 옮긴다(retarget.py와 같은 생각). 팔다리는 T자세의 뼈 방향이 서로 달라
(원본 다리는 20° 벌어짐 등) 우리 쉬는 자세의 뼈 방향을 원본 방향에 먼저 맞춘 뒤 돌린다.
"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import motion_forge as F  # noqa: E402

UP = np.array([0.0, 1.0, 0.0])
## 우리 뼈 ← (원본 뼈, 방향을 잴 원본 자식, 방향을 잴 우리 자식). 방향이 None이면 돈 만큼만 옮긴다.
MAP = {
    "pelvis": ("Hips", None, None),
    "spine_01": ("LowerBack", None, None),
    "spine_02": ("Spine", None, None),
    "spine_03": ("Spine1", None, None),
    "neck_01": ("Neck1", None, None),
    "Head": ("Head", None, None),
    "clavicle_l": ("LeftShoulder", None, None),
    "upperarm_l": ("LeftArm", "LeftForeArm", "lowerarm_l"),
    "lowerarm_l": ("LeftForeArm", "LeftHand", "hand_l"),
    "hand_l": ("LeftHand", None, None),
    "clavicle_r": ("RightShoulder", None, None),
    "upperarm_r": ("RightArm", "RightForeArm", "lowerarm_r"),
    "lowerarm_r": ("RightForeArm", "RightHand", "hand_r"),
    "hand_r": ("RightHand", None, None),
    "thigh_l": ("LeftUpLeg", "LeftLeg", "calf_l"),
    "calf_l": ("LeftLeg", "LeftFoot", "foot_l"),
    "foot_l": ("LeftFoot", None, None),
    "ball_l": ("LeftToeBase", None, None),
    "thigh_r": ("RightUpLeg", "RightLeg", "calf_r"),
    "calf_r": ("RightLeg", "RightFoot", "foot_r"),
    "foot_r": ("RightFoot", None, None),
    "ball_r": ("RightToeBase", None, None),
}


class Mocap:
    def __init__(self, names, parent, G, P):
        self.names, self.parent, self.G, self.P = names, parent, G, P   # G[뼈][T,4], P[뼈][T,3](원본 단위)

    @property
    def T(self) -> int:
        return len(self.G[self.names[0]])


def load(path: str) -> Mocap:
    names: list[str] = []
    parent: dict[str, str | None] = {}
    off: dict[str, np.ndarray] = {}
    chans: list[tuple[str, str]] = []
    stack: list[str | None] = []
    cur: str | None = None
    with open(path) as f:
        lines = f.read().split("\n")
    i = 0
    skip = False
    while not lines[i].startswith("MOTION"):
        w = lines[i].split()
        i += 1
        if not w:
            continue
        if w[0] in ("ROOT", "JOINT"):
            parent[w[1]] = cur
            stack.append(cur)
            cur = w[1]
            names.append(cur)
        elif w[0] == "End":
            skip = True
        elif w[0] == "OFFSET" and not skip:
            off[cur] = np.array(w[1:4], float)
        elif w[0] == "CHANNELS":
            chans += [(cur, c) for c in w[2:]]
        elif w[0] == "}":
            if skip:
                skip = False
            else:
                cur = stack.pop()
    dt = float(lines[i + 2].split(":")[1])
    data = np.array([ln.split() for ln in lines[i + 3:] if ln.strip()], float)
    keep = np.concatenate([[0], np.round(np.arange(1, len(data) - 1, 1.0 / (F.FPS * dt))).astype(int)])
    data = data[np.unique(keep)]
    if np.allclose(data[1], 0.0):       # 두 번째 줄이 비어 있는 파일이 있다
        data = np.delete(data, 1, 0)
    T = len(data)
    col: dict[tuple[str, str], np.ndarray] = {c: data[:, k] for k, c in enumerate(chans)}
    ax = {"X": np.array([1.0, 0, 0]), "Y": UP, "Z": np.array([0, 0, 1.0])}
    G: dict[str, np.ndarray] = {}
    P: dict[str, np.ndarray] = {}
    for n in names:
        q = np.repeat([[0, 0, 0, 1.0]], T, 0)
        for (b, c) in chans:
            if b == n and c.endswith("rotation"):
                h = np.radians(col[(b, c)]) * 0.5
                q = F.qmul(q, np.concatenate([ax[c[0]][None] * np.sin(h)[:, None], np.cos(h)[:, None]], -1))
        p = parent[n]
        if p is None:
            G[n] = q
            P[n] = np.stack([col[(n, a + "position")] for a in "XYZ"], -1)
        else:
            G[n] = F.qnorm(F.qmul(G[p], q))
            P[n] = P[p] + F.qrot(G[p], np.repeat(off[n][None], T, 0))
    return Mocap(names, parent, G, P)


def _rest() -> tuple[dict, dict]:
    c = F.Clip([0.0, 1 / F.FPS], {b: np.repeat(F._rest(b)[0][None], 2, 0) for b in F._skel()},
               {b: np.repeat(F._rest(b)[1][None], 2, 0) for b in F._skel()})
    G, P = F.fk(c)
    return {b: v[0] for b, v in G.items()}, {b: v[0] for b, v in P.items()}


_FINGERS: F.Clip | None = None


def _leg(a, b, c) -> float:
    return float(np.linalg.norm(b - a) + np.linalg.norm(c - b))


def smooth(v: np.ndarray, n: int) -> np.ndarray:
    """앞뒤 n장 가운데 평균(처음·끝은 붙잡음)."""
    if n <= 0:
        return v
    k = np.hanning(2 * n + 3)[1:-1]
    k /= k.sum()
    e = np.concatenate([np.repeat(v[:1], n, 0), v, np.repeat(v[-1:], n, 0)])
    return np.stack([np.convolve(e[:, j], k, "valid") for j in range(v.shape[1])], -1)


def retarget(m: Mocap, t0: float = 0.0, t1: float = 1e9, soft: int = 1) -> F.Clip:
    """t0~t1초를 우리 뼈대로. soft = 떨림 지우기(앞뒤 장 수). 손가락은 서기 동작의 힘 뺀 손."""
    global _FINGERS
    if _FINGERS is None:
        _FINGERS = F.load("idle")
    a = 1 + int(round(t0 * F.FPS))
    b = min(m.T, 1 + int(round(t1 * F.FPS)) + 1)
    T = b - a
    RG, RP = _rest()
    par = F._parent_names()
    G: dict[str, np.ndarray] = {}
    for ours, (src, sc, oc) in MAP.items():
        d = F.qmul(m.G[src][a:b], np.repeat(F.qinv(m.G[src][:1]), T, 0))
        r = RG[ours][None]
        if sc is not None:
            r = F.qmul(F.qfrom_to((RP[oc] - RP[ours])[None], (m.P[sc][0] - m.P[src][0])[None]), r)
        g = F.qnorm(F.qmul(d, np.repeat(r, T, 0)))
        for k in range(1, T):
            if np.dot(g[k], g[k - 1]) < 0:
                g[k] = -g[k]
        G[ours] = F.qnorm(smooth(g, soft + (2 if ours.startswith("hand") else 0)))
    k = _leg(RP["thigh_l"], RP["calf_l"], RP["foot_l"]) / _leg(*(m.P[n][0] for n in ("LeftUpLeg", "LeftLeg", "LeftFoot")))
    hip_src = (m.P["LeftUpLeg"] + m.P["RightUpLeg"])[a:b] * 0.5 * k
    # 골반 뼈는 엉덩이 두 관절 가운데가 원본과 같은 자리에 오게 둔다
    mid = (RP["thigh_l"] + RP["thigh_r"]) * 0.5 - RP["pelvis"]
    mid_l = F.qrot(F.qinv(RG["pelvis"]), mid)
    pel = hip_src - F.qrot(G["pelvis"], np.repeat(mid_l[None], T, 0))
    rot = {n: np.repeat(F._rest(n)[0][None], T, 0) for n in F._skel()}
    pos = {n: np.repeat(F._rest(n)[1][None], T, 0) for n in F._skel()}
    for n in F.FINGERS_L + F.FINGERS_R:
        rot[n] = np.repeat(_FINGERS.rot[n][:1], T, 0)
    root_q = rot["root"]
    for n in MAP:
        p = par[n]
        pg = G[p] if p in G else root_q
        rot[n] = F.qnorm(F.qmul(F.qinv(pg), G[n]))
    c = F.Clip(np.arange(T) / F.FPS, rot, pos)
    _set_pelvis(c, smooth(pel, soft))
    return place(flat(c))


def flat(c: F.Clip) -> F.Clip:
    """디디고 선 동안 발바닥이 바닥과 나란하게: 사람마다 표식 붙인 자리가 달라 발끝이 들리거나 처진 것을 늘 같은 각으로 바로잡는다."""
    _, R = _rest()
    out = c
    for s in ("l", "r"):
        ft, bl = f"foot_{s}", f"ball_{s}"
        G, P = F.fk(out)
        y = P[ft][:, 1]
        sp = np.linalg.norm(np.gradient(P[ft], 1 / F.FPS, axis=0), axis=-1)
        rank = np.argsort(np.argsort(sp)) + 1.5 * np.argsort(np.argsort(y))
        on = rank <= np.quantile(rank, 0.3)
        d = P[bl] - P[ft]
        up = np.degrees(np.arctan2(d[:, 1], np.linalg.norm(d[:, [0, 2]], axis=-1)))
        r = R[bl] - R[ft]
        want = np.degrees(np.arctan2(r[1], np.hypot(r[0], r[2])))
        fix = float(np.clip(want - np.median(up[on]), -30, 30))
        side = np.cross(d, UP[None])                     # 이 축으로 +면 발끝이 올라간다
        side /= np.linalg.norm(side, axis=-1, keepdims=True)
        ax = np.median(F.qrot(F.qinv(G[ft]), side)[on], axis=0)
        out = out.copy()
        out.rot[ft] = F.qnorm(F.qmul(out.rot[ft], np.repeat(F.qaxis(ax, fix)[None], c.T, 0)))
        # 발가락은 쉬는 각에서 앞으로 꺾이는 것만 작게 남긴다
        r0 = np.repeat(F._rest(bl)[0][None], c.T, 0)
        m = np.median(out.rot[bl][on], axis=0, keepdims=True)
        rel = F.qmul(F.qinv(m / np.linalg.norm(m)), out.rot[bl])
        out.rot[bl] = F.qnorm(F.qmul(r0, F.qslerp(np.repeat([[0, 0, 0, 1.0]], c.T, 0), rel, np.full(c.T, 0.7))))
    return out


def _set_pelvis(c: F.Clip, world: np.ndarray) -> None:
    rq, rp = c.rot["root"], c.pos["root"]
    c.pos["pelvis"] = F.qrot(F.qinv(rq), world - rp)


def _pelvis(c: F.Clip) -> tuple[np.ndarray, np.ndarray]:
    return F.qmul(c.rot["root"], c.rot["pelvis"]), c.pos["root"] + F.qrot(c.rot["root"], c.pos["pelvis"])


def yaw_by(c: F.Clip, deg: np.ndarray, shift: np.ndarray | None = None) -> F.Clip:
    """장면마다 온몸을 원점 둘레로 deg° 돌리고 shift만큼 옮긴다."""
    q, p = _pelvis(c)
    h = np.radians(np.broadcast_to(deg, (c.T,))) * 0.5
    y = np.concatenate([UP[None] * np.sin(h)[:, None], np.cos(h)[:, None]], -1)
    out = c.copy()
    out.rot["pelvis"] = F.qnorm(F.qmul(F.qinv(c.rot["root"]), F.qmul(y, q)))
    w = F.qrot(y, p)
    _set_pelvis(out, w if shift is None else w + shift)
    return out


def floor_y(c: F.Clip) -> float:
    """발볼·발목이 바닥에 닿은 높이와 쉬는 자세 높이의 차(m)."""
    _, P = F.fk(c)
    _, R = _rest()
    lo = [np.percentile(P[b][:, 1], 5) - R[b][1] for b in ("ball_l", "ball_r", "foot_l", "foot_r")]
    return float(min(lo))


def place(c: F.Clip) -> F.Clip:
    """처음 자리를 원점, 처음 보는 쪽을 앞(+z)으로, 발바닥을 바닥으로."""
    y0 = float(np.median(F.hip_yaw(c)[:6]))
    c = yaw_by(c, np.array(-y0))
    _, p = _pelvis(c)
    s = -p[0].copy()
    s[1] = -floor_y(c)
    return yaw_by(c, np.array(0.0), s[None])


def contacts(c: F.Clip, side: str, h: float = 0.035, v: float = 0.35, flow: np.ndarray | None = None) -> np.ndarray:
    """그 발이 바닥을 디딘 장면(낮고 느림). flow = 땅이 흐르는 속도(제자리 걸음)."""
    _, P = F.fk(c)
    _, R = _rest()
    p = P[f"ball_{side}"]
    vel = np.gradient(p, 1 / F.FPS, axis=0)
    if flow is not None:
        vel = vel - flow
    on = (p[:, 1] - R[f"ball_{side}"][1] < h) & (np.linalg.norm(vel[:, [0, 2]], axis=-1) < v)
    # 한두 장 빈틈은 잇고, 너무 짧은 디딤은 버린다
    for _ in range(2):
        on = on | (np.roll(on, 1) & np.roll(on, -1))
    out = on.copy()
    i = 0
    while i < len(on):
        if on[i]:
            j = i
            while j < len(on) and on[j]:
                j += 1
            if j - i < 3:
                out[i:j] = False
            i = j
        else:
            i += 1
    return out


def pin(c: F.Clip, flow: np.ndarray | None = None, loop: bool = False, ease: int = 5, **kw) -> F.Clip:
    """디딘 동안 발이 바닥(또는 흐르는 땅)에 붙어 있게 다리를 푼다. 디딤 앞뒤 ease장은 부드럽게 이어 붙인다."""
    out = c
    fl = np.zeros(3) if flow is None else flow
    drift = np.arange(c.T)[:, None] / F.FPS * fl[None]
    _, R = _rest()
    for s in ("l", "r"):
        _, P = F.fk(out)
        foot = P[f"foot_{s}"]
        on = contacts(c, s, flow=flow, **kw)
        if not on.any():
            continue
        fix = np.zeros((c.T, 3))
        n = c.T - 1 if loop else c.T
        runs = _runs(on[:n], loop)
        cnt = np.zeros(c.T)
        for idx in runs:
            un = np.array([k if k < n else k - n for k in idx])
            lap = np.array([0 if k < n else 1 for k in idx])
            rel = foot[un] - drift[un] - lap[:, None] * (drift[n] if loop else 0)
            tgt = np.median(rel, axis=0)
            d = tgt - rel
            d[:, 1] = 0.0
            fix[un] = d
            cnt[un] = 1
            for e in range(1, ease + 1):
                w = 1 - F._smooth(e / (ease + 1.0))
                for k, base in ((idx[-1] + e, d[-1]), (idx[0] - e, d[0])):
                    if loop:
                        k %= n
                    if 0 <= k < c.T and cnt[k] < 1:
                        fix[k] = fix[k] + base * w if cnt[k] > 0 else base * w
        if loop:
            fix[-1] = fix[0]
        tgt = foot + fix
        # 발목이 쉬는 높이 아래로 가라앉지 않게
        tgt[:, 1] = np.maximum(tgt[:, 1], R[f"foot_{s}"][1] - 0.012)
        out = legs(out, s, tgt)
    return out


def _runs(on: np.ndarray, loop: bool) -> list[list[int]]:
    n = len(on)
    if on.all():
        return [list(range(n))]
    start = int(np.argmin(on)) if loop else 0
    seq = [(start + k) for k in range(n)]
    out: list[list[int]] = []
    cur: list[int] = []
    for k in seq:
        if on[k % n]:
            cur.append(k)
        elif cur:
            out.append(cur)
            cur = []
    if cur:
        out.append(cur)
    return out


def legs(c: F.Clip, s: str, tgt: np.ndarray) -> F.Clip:
    """발목을 tgt[T,3]로(무릎은 지금 굽은 쪽 그대로, 발바닥 방향도 그대로). 다 편 다리는 99.5%까지만."""
    G, P = F.fk(c)
    up, lo, ft = f"thigh_{s}", f"calf_{s}", f"foot_{s}"
    S, E, W = P[up], P[lo], P[ft]
    a, b = np.linalg.norm(E - S, axis=-1), np.linalg.norm(W - E, axis=-1)
    dv = tgt - S
    d = np.linalg.norm(dv, axis=-1)
    u = dv / d[:, None]
    dc = np.clip(d, np.abs(a - b) + 1e-3, (a + b) * 0.995)
    fwd = F.qrot(G["pelvis"], np.repeat(F.qrot(F.qinv(_rest()[0]["pelvis"]), np.array([0, 0, 1.0]))[None], c.T, 0))
    old = E - (S + W) * 0.5
    bend = np.linalg.norm(np.cross(E - S, W - S), axis=-1) / np.maximum(np.linalg.norm(W - S, axis=-1), 1e-6)
    w = np.clip(bend / 0.06, 0, 1)[:, None]
    pv = old / np.maximum(np.linalg.norm(old, axis=-1, keepdims=True), 1e-6) * w + fwd * (1 - w)
    n = pv - np.sum(pv * u, -1, keepdims=True) * u
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ca = np.clip((a * a + dc * dc - b * b) / (2 * a * dc), -1, 1)
    E2 = S + u * (a * ca)[:, None] + n * (a * np.sqrt(1 - ca * ca))[:, None]
    q1 = F.qfrom_to(E - S, E2 - S)
    Gu = F.qnorm(F.qmul(q1, G[up]))
    W1 = E2 + F.qrot(q1, W - E)
    q2 = F.qfrom_to(W1 - E2, S + u * dc[:, None] - E2)
    Gl = F.qnorm(F.qmul(q2, F.qmul(q1, G[lo])))
    out = c.copy()
    out.rot[up] = F.qnorm(F.qmul(F.qinv(G["pelvis"]), Gu))
    out.rot[lo] = F.qnorm(F.qmul(F.qinv(Gu), Gl))
    out.rot[ft] = F.qnorm(F.qmul(F.qinv(Gl), G[ft]))
    return out


def pose_gap(c: F.Clip, i: int, js: np.ndarray, turn_free: bool = True) -> np.ndarray:
    """장면 i와 장면들 js의 자세 차이(m, 관절 자리를 골반·보는 쪽 기준으로)."""
    X = _local(c)
    V = np.gradient(X, 1 / F.FPS, axis=0) * 0.08
    return np.sqrt(((X[js] - X[i]) ** 2).sum(-1).mean(-1)) + np.sqrt(((V[js] - V[i]) ** 2).sum(-1).mean(-1))


JOINTS = ["Head", "hand_l", "hand_r", "lowerarm_l", "lowerarm_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]


def _local(c: F.Clip) -> np.ndarray:
    _, P = F.fk(c)
    y = -np.radians(F.hip_yaw(c)) * 0.5
    q = np.concatenate([UP[None] * np.sin(y)[:, None], np.cos(y)[:, None]], -1)
    base = P["pelvis"].copy()
    base[:, 1] = 0
    return np.stack([F.qrot(q, P[b] - base) for b in JOINTS], 1)


def close(c: F.Clip, n: int) -> F.Clip:
    """고리: 끝 장면과 첫 장면의 차이를 온 길이에 나눠 갚는다(마지막에만 몰아 섞으면 그 자리에서 굳어 보인다)."""
    out = c.copy()
    w = np.linspace(0, 1, c.T)
    for b in c.rot:
        q0, q1 = c.rot[b][:1], c.rot[b][-1:]
        if np.dot(q0[0], q1[0]) < 0:
            q1 = -q1
        d = F.qmul(F.qinv(q1), q0)          # 끝에서 이만큼 더 돌면 처음과 같다
        part = F.qslerp(np.repeat([[0, 0, 0, 1.0]], c.T, 0), np.repeat(d, c.T, 0), w)
        out.rot[b] = F.qnorm(F.qmul(c.rot[b], part))
        out.pos[b] = c.pos[b] + (c.pos[b][:1] - c.pos[b][-1:]) * w[:, None]
        out.rot[b][-1], out.pos[b][-1] = out.rot[b][0], out.pos[b][0]
    return out


def cycle(c: F.Clip, lo: float = 0.55, hi: float = 1.9, t0: float = 0.0, t1: float = 1e9, strides: int = 1,
          way: str = "f") -> tuple[F.Clip, float]:
    """가장 잘 이어지는 걸음 고리. 가는 길은 곧게 펴고(보는 쪽 = 앞) 제자리로. strides = 고리에 담을 걸음(두 발) 수.
    way = f 앞으로(가는 쪽이 앞) · b 뒷걸음 · s 옆걸음(골반이 보는 쪽이 앞)."""
    X = _local(c)
    V = np.gradient(X, 1 / F.FPS, axis=0) * 0.08
    lead = X[:, JOINTS.index("foot_l"), 2] - X[:, JOINTS.index("foot_r"), 2]
    if way == "s":
        lead = X[:, JOINTS.index("foot_l"), 0] - X[:, JOINTS.index("foot_r"), 0]
        lead = lead - np.median(lead)
    ups = [i for i in range(1, c.T) if lead[i - 1] <= 0 < lead[i] and t0 <= c.times[i] <= t1]
    best = None
    for k, i in enumerate(ups):
        for j in ups[k + strides:k + strides + 1]:
            if not lo <= (j - i) / F.FPS / strides <= hi:
                continue
            for jj in (j - 1, j, j + 1):
                if jj >= c.T:
                    continue
                gap = np.sqrt(((X[jj] - X[i]) ** 2).sum(-1).mean()) + np.sqrt(((V[jj] - V[i]) ** 2).sum(-1).mean())
                _, P = _pelvis(c)
                d1 = P[jj] - P[i]
                bend = abs(((F.hip_yaw(c)[jj] - F.hip_yaw(c)[i]) + 180) % 360 - 180) / 90.0
                if best is None or gap + bend < best[0]:
                    best = (gap + bend, i, jj, float(np.hypot(d1[0], d1[2]) * F.FPS / (jj - i)))
    if best is None:
        raise ValueError("걸음을 못 찾음")
    gap, i, j, v = best
    s = F.Clip(c.times[i:j + 1] - c.times[i], {b: q[i:j + 1].copy() for b, q in c.rot.items()}, {b: p[i:j + 1].copy() for b, p in c.pos.items()})
    _, p = _pelvis(s)
    d = p[-1] - p[0]
    if way == "f":
        s = yaw_by(s, np.array(-np.degrees(np.arctan2(d[0], d[2]))))
    else:
        y = np.radians(F.hip_yaw(s))
        s = yaw_by(s, np.array(-np.degrees(np.arctan2(np.sin(y).mean(), np.cos(y).mean()))))
    _, p = _pelvis(s)
    d = p[-1] - p[0]
    w = np.linspace(0, 1, s.T)[:, None]
    line = p[0] + (p[-1] - p[0]) * w
    s = yaw_by(s, np.array(0.0), -np.stack([line[:, 0], np.zeros(s.T), line[:, 2]], -1))
    s = close(s, 0)
    s = yaw_by(s, np.array(0.0), np.array([[0.0, -floor_y(s), 0.0]]))
    flow = np.array([0.0, 0.0, -v]) if way == "f" else np.array([-d[0], 0.0, -d[2]]) / s.length
    s = pin(s, flow, loop=True, v=0.3 + 0.35 * v, h=0.045)
    s = close(s, 0)
    s.gap = gap
    return s, v


def stay(c: F.Clip, keep: float = 0.35, loop: bool = True) -> F.Clip:
    """제자리에서 하는 동작: 골반이 천천히 떠도는 것(1.5초 평균)을 keep만큼만 남기고 디딘 발을 묶는다. loop면 처음과 끝을 잇는다."""
    s = pin(c)
    if loop:
        s = close(s, 0)
        s = pin(s, loop=True)
        s = close(s, 0)
    return s


def best_loop(c: F.Clip, lo: float, hi: float) -> F.Clip:
    """lo~hi초 길이 가운데 처음과 끝 자세·빠르기가 가장 비슷한 구간."""
    X = _local(c)
    _, P = _pelvis(c)
    X = X + (P * np.array([1.0, 0, 1.0]))[:, None] * 0.7
    V = np.gradient(X, 1 / F.FPS, axis=0) * 0.25
    A = np.concatenate([X, V], 1).reshape(c.T, -1)
    a, b = int(lo * F.FPS), int(min(hi * F.FPS, c.T - 1))
    best = (1e9, 0, c.T - 1)
    for i in range(0, max(1, c.T - a), 2):
        js = np.arange(i + a, min(c.T, i + b + 1))
        if len(js) == 0:
            continue
        g = np.sqrt(((A[js] - A[i]) ** 2).mean(-1)) - 0.0004 * (js - i) / F.FPS
        k = int(np.argmin(g))
        if g[k] < best[0]:
            best = (float(g[k]), i, int(js[k]))
    _, i, j = best
    s = F.Clip(c.times[i:j + 1] - c.times[i], {k: q[i:j + 1].copy() for k, q in c.rot.items()}, {k: p[i:j + 1].copy() for k, p in c.pos.items()})
    s.gap = best[0]
    return s


def slide(c: F.Clip, flow: float = 0.0) -> float:
    """디딘 발이 미끄러지는 빠르기(m/s, 가운데값) — 확인용."""
    _, P = F.fk(c)
    _, R = _rest()
    out = []
    for s in ("l", "r"):
        p = P[f"ball_{s}"]
        v = np.gradient(p, 1 / F.FPS, axis=0) - np.array([0, 0, -flow])
        on = p[:, 1] - R[f"ball_{s}"][1] < 0.02
        out += list(np.linalg.norm(v[on][:, [0, 2]], axis=-1))
    return float(np.median(out)) if out else 0.0
