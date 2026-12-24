"""새 무기(12-24) 동작을 열쇠 자세로 짓는 틀 — 검과 방패(sns.py) · 양손도끼(greataxe.py) · 쌍도끼(dual_axe.py)가 같이 쓴다.

자세 하나 = 필요한 칸만 적은 사전. 칸마다 따로 시간 곡선을 만들어(적지 않은 칸은 앞뒤 열쇠로 이어짐) 한꺼번에 푼다.
  pel (x, y, z)        골반을 서기에서 옮김(m, y < 0 = 낮춤)
  pr  (앞숙임, 돌림, 기울임)°  골반째 돌림 · sp (…)° 등뼈 셋에 나눠 돌림 · hd (…)° 고개(얼굴은 저절로 앞을 보려 함)
  lf·rf (x, z, 듦, 발끝 돌림°, 뒤꿈치 듦°)   두 발(모델 자리). +X = 몸 왼쪽, +Z = 앞
  sw  ((x, y, z), (dx, dy, dz))     오른손: 쥔 자리(두 어깨 가운데에서 m) · 무기 축(자루 끝 → 날 끝 방향)
  of  같은 꼴 — 왼손 무기(쌍도끼)    lh s   왼손이 오른손 무기 자루의 s m 자리를 함께 쥠(양손도끼, 음수 = 자루 끝 쪽)
  sh  ((x, y, z), N, U)              왼팔 방패: 손 자리 · 앞면이 보는 쪽 · 위쪽. 아래팔이 방패와 한 몸이라 손목은 늘 곧다
  ax·oax (x, y, z)   도끼날이 도는 축(오른손·왼손 무기). 날은 늘 축 × 무기 방향 쪽을 본다: (1,0,0) 내려찍기 · (0,1,0) 오른쪽→왼쪽 · (0,-1,0) 왼쪽→오른쪽 · (-1,0,0) 도끼 등
  lw·lp                왼손이 자루를 쥔 몫 0~1 · 놓았을 때 왼 손목 자리
  yaw °                              온몸 돌림(회오리). 판·팔·발 자리도 같이 돌고, steps를 주면 디딘 발은 땅에 박힌다
이음 = 단조 3차 곡선(PCHIP): 열쇠마다 멈춰 서지 않고 지나가며, 되돌아오는 자리에서만 멎는다 → 끊기는 로봇 느낌이 없음.
몸이 먼저, 등이 다음, 무기가 마지막에 오도록 골반·등 곡선을 조금 앞당긴다(LEAD). 무기 곡선은 적은 시각 그대로(판정 순간).
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import archery as A  # noqa: E402
import motion_forge as M  # noqa: E402

FPS = 60
SPINE = ["spine_01", "spine_02", "spine_03"]
LEAD = {"pel": 0.035, "pr": 0.035, "sp": 0.018, "hd": 0.03}
DIM = {"pel": 3, "pr": 3, "sp": 3, "hd": 3, "lf": 5, "rf": 5, "yaw": 1, "lh": 1, "pole": 3, "lpole": 3}
FRAME = {}
for _s in "lr":
    _f, _a, _z, _g = A._hand_frame(_s)
    FRAME[_s] = (np.asarray(_f), np.asarray(_a), np.asarray(_z), np.asarray(_g))


def u(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def pchip(kt, kv, t):
    """단조 3차 보간(Fritsch–Carlson). 열쇠 밖은 붙잡음."""
    kt = np.asarray(kt, float)
    kv = np.asarray(kv, float).reshape(len(kt), -1)
    if len(kt) == 1:
        return np.repeat(kv, len(t), 0)
    h = np.diff(kt)[:, None]
    d = np.diff(kv, axis=0) / h
    m = np.zeros_like(kv)
    if len(kt) > 2:
        w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
        same = d[:-1] * d[1:] > 0
        with np.errstate(divide="ignore", invalid="ignore"):
            hm = (w1 + w2) / (w1 / d[:-1] + w2 / d[1:])
        m[1:-1] = np.where(same, hm, 0.0)
    x = np.clip(t, kt[0], kt[-1])
    j = np.clip(np.searchsorted(kt, x, side="right") - 1, 0, len(kt) - 2)
    s = ((x - kt[j]) / h[j, 0])[:, None]
    hh = h[j]
    return ((1 + 2 * s) * (1 - s) ** 2) * kv[j] + s * (1 - s) ** 2 * hh * m[j] + s * s * (3 - 2 * s) * kv[j + 1] + s * s * (s - 1) * hh * m[j + 1]


def dirs(kt, kv, t):
    """방향 곡선: 이웃 열쇠 사이를 구면으로 잘게 나눈 뒤 이어 큰 휘두름도 몸을 뚫지 않고 돈다(이웃 열쇠 사이 170° 안)."""
    kv = u(np.asarray(kv, float).reshape(len(kt), 3))
    if len(kt) == 1:
        return np.repeat(kv, len(t), 0)
    ang = np.zeros(len(kt))
    for i in range(1, len(kt)):
        ang[i] = ang[i - 1] + max(np.arccos(np.clip(kv[i] @ kv[i - 1], -1, 1)), 1e-4)
    s = pchip(kt, ang, t)[:, 0]
    # 위치(ang) → 방향: 구면 위 캣멀롬
    out = []
    n = len(kt)
    for x in s:
        j = int(np.clip(np.searchsorted(ang, x, side="right") - 1, 0, n - 2))
        f = (x - ang[j]) / (ang[j + 1] - ang[j])
        out.append(_slerp(kv[j], kv[j + 1], f))
    out = np.array(out)
    k = np.array([1, 2, 3, 2, 1.0]) / 9
    sm = np.stack([np.convolve(np.pad(out[:, a], 2, mode="edge"), k, "valid") for a in range(3)], 1)
    return u(sm)


def _slerp(a, b, f):
    w = np.arccos(np.clip(a @ b, -1, 1))
    if w < 1e-4:
        return b
    return (np.sin((1 - f) * w) * a + np.sin(f * w) * b) / np.sin(w)


def rot_y(v, deg):
    a = np.radians(deg)
    x, y, z = v[..., 0], v[..., 1], v[..., 2]
    return np.stack([x * np.cos(a) + z * np.sin(a), y, -x * np.sin(a) + z * np.cos(a)], -1)


def K(t, v):
    return [(float(a), tuple(np.atleast_1d(b))) for a, b in zip(t, v)]


def basis(length, src="idle", fps=FPS):
    """곧게 선 바탕 자세 한 장을 length초로."""
    i = M.load(src)
    T = int(round(length * fps)) + 1
    return M.Clip(np.linspace(0, length, T), {b: np.repeat(v[:1], T, 0) for b, v in i.rot.items()}, {b: np.repeat(v[:1], T, 0) for b, v in i.pos.items()})


def resample(c, fps=FPS):
    T = int(round(c.length * fps)) + 1
    return M._resample(c, np.linspace(0, c.length, T))


_FOOT = {}


def _foot_ref(s):
    """평평히 디딘 발의 방향(발끝이 +Z)과 발목 높이, 발볼까지 앞·아래 거리."""
    if s not in _FOOT:
        c = M.hold(M.load("idle"), 0.0, 0.1)
        G, P = M.fk(c)
        v = P[f"ball_{s}"][0] - P[f"foot_{s}"][0]
        yaw = np.degrees(np.arctan2(v[0], v[2]))
        q = M.qmul(M.qaxis(np.array((0, 1.0, 0)), -yaw)[None], G[f"foot_{s}"][:1])[0]
        _FOOT[s] = (q, float(P[f"foot_{s}"][0, 1]), float(np.hypot(v[0], v[2])), float(-v[1]))
    return _FOOT[s]


def feet(c, L, R, face=0.0):
    """두 발을 절대 자리로: L·R = [T, 5] (x, z, 듦, 발끝°, 뒤꿈치°)."""
    for s, F in (("l", L), ("r", R)):
        q0, h0, fw, dn = _foot_ref(s)
        th, yw = np.radians(F[:, 4]), F[:, 3]
        fwd = np.stack([np.sin(np.radians(yw)), np.zeros(c.T), np.cos(np.radians(yw))], 1)
        tgt = np.stack([F[:, 0], h0 + F[:, 2], F[:, 1]], 1)
        # 뒤꿈치를 들면 발볼을 축으로 발목이 앞·위로
        tgt += fwd * (fw - (fw * np.cos(th) + dn * np.sin(th)))[:, None] + np.array([0, 1.0, 0]) * ((fw * np.sin(th) + dn * np.cos(th)) - dn)[:, None]
        sg = 1.0 if s == "l" else -1.0
        G, P = M.fk(c)
        hip = M.qrot(M.qmul(G["pelvis"], M.qinv(M.fk(M.hold(M.load("idle"), 0, 0.1))[0]["pelvis"][:1].repeat(c.T, 0))), np.repeat([[0.18 * sg, 0, 1.0]], c.T, 0))
        pole = u(u(fwd + np.array([0.12 * sg, 0, 0])) + u(hip) * 0.6)
        c = M._ik(c, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)], pole, True)
        G, _ = M.fk(c)
        side = np.stack([fwd[:, 2], np.zeros(c.T), -fwd[:, 0]], 1)
        q = np.stack([M.qmul(M.qaxis(side[i], float(np.degrees(th[i])))[None], M.qmul(M.qaxis(np.array((0, 1.0, 0)), float(yw[i]))[None], q0[None]))[0] for i in range(c.T)])
        c.rot[f"foot_{s}"] = M.qnorm(M.qmul(M.qinv(G[f"calf_{s}"]), q))
        # 발가락은 땅에 눕혀 둠(뒤꿈치를 든 만큼 되굽힘)
        G, _ = M.fk(c)
        qb = M.fk(M.hold(M.load("idle"), 0, 0.1))[0]
        rel = M.qmul(M.qinv(qb[f"foot_{s}"][:1]), qb[f"ball_{s}"][:1])
        flat = np.stack([M.qmul(M.qmul(M.qaxis(np.array((0, 1.0, 0)), float(yw[i]))[None], q0[None]), rel)[0] for i in range(c.T)])
        lift = np.clip(1 - F[:, 2] / 0.05, 0, 1)
        own = M.qmul(q, np.repeat(rel, c.T, 0))
        c.rot[f"ball_{s}"] = M.qnorm(M.qmul(M.qinv(q), M.qslerp(own, flat, lift)))
    return c


def shoulders(c):
    _, P = M.fk(c)
    return (P["upperarm_l"] + P["upperarm_r"]) * 0.5


def hand_rot(s, E, D):
    """손 전역 회전: 손 틀 X(손가락 쪽) = E, Y(주먹 구멍) = D."""
    f, a, z, _ = FRAME[s]
    D = u(D)
    E = u(E - D * np.sum(E * D, -1, keepdims=True))
    Z = np.cross(E, D)
    W = np.stack([E, D, Z], -1)
    Lc = np.stack([f, a, z], -1)
    return M._mat2q(np.einsum("tij,kj->tik", W, Lc))


def hold_weapon(c, s, pts, D, pole=None, edge=None, limit=58.0, n=36):
    """손 s가 pts(T×3, 모델 자리)에서 무기를 D 쪽으로 쥔다. 팔꿈치 자리는 어깨–손 줄 둘레를 훑어 손목이 가장 곧고
    자연스러운(아래·바깥) 자리를, 시간으로도 이어지게 골라(동적 계획) 정한다. 손목은 limit° 안."""
    f, a, z, gr = FRAME[s]
    sg = 1.0 if s == "l" else -1.0
    D = u(D)
    G, P = M.fk(c)
    S = P[f"upperarm_{s}"]
    la = float(np.linalg.norm(P[f"lowerarm_{s}"][0] - S[0]))
    lb = float(np.linalg.norm(P[f"hand_{s}"][0] - P[f"lowerarm_{s}"][0]))
    T = c.T
    nat = np.broadcast_to(np.asarray(pole if pole is not None else (0.75 * sg, -1.0, -0.25), float), (T, 3))
    hint = np.broadcast_to(np.asarray(edge if edge is not None else (0.0, -0.35, 0.0), float), (T, 3))
    W = pts - u(np.cross(D, np.array([[0.3 * sg, 0.2, 1.0]]))) * 0.0
    W = pts.copy()
    ang = np.linspace(-np.pi, np.pi, n, endpoint=False)
    best = None
    for it in range(3):
        v = W - S
        d = np.clip(np.linalg.norm(v, axis=1), abs(la - lb) + 0.02, (la + lb) * 0.985)
        dr = u(v)
        W = S + dr * d[:, None]
        e1 = u(nat - dr * np.sum(nat * dr, 1, keepdims=True))
        e2 = np.cross(dr, e1)
        ca = (la * la + d * d - lb * lb) / (2 * la * d)
        sa = np.sqrt(np.clip(1 - ca * ca, 0, 1))
        El = S[:, None] + dr[:, None] * (la * ca)[:, None, None] + (e1[:, None] * np.cos(ang)[None, :, None] + e2[:, None] * np.sin(ang)[None, :, None]) * (la * sa)[:, None, None]
        F = u(W[:, None] - El)                               # 아래팔 방향 [T,n,3]
        Ee = F + hint[:, None]
        Ee = u(Ee - D[:, None] * np.sum(Ee * D[:, None], -1, keepdims=True))
        # 손 뼈 +Y(손등 연장)의 모델 방향 = 0.965 X + 0.256 Y(틀) → 아래팔과의 각 = 손목 꺾임
        hy = Ee * f[1] + D[:, None] * a[1] + np.cross(Ee, np.broadcast_to(D[:, None], Ee.shape)) * z[1]
        bend = np.degrees(np.arccos(np.clip(np.sum(hy * F, -1), -1, 1)))
        # 몸통을 뚫는 팔꿈치는 비쌈
        cost = (np.clip(bend - 18, 0, None) / 18) ** 2 + 0.55 * (ang[None] / 1.0) ** 2
        J = cost[0].copy()
        back = np.zeros((T, n), int)
        dif = np.abs(ang[:, None] - ang[None])
        dif = np.minimum(dif, 2 * np.pi - dif)
        tr = (dif / 0.16) ** 2 * 0.35
        for t in range(1, T):
            m = J[None] + tr
            back[t] = np.argmin(m, 1)
            J = m[np.arange(n), back[t]] + cost[t]
        path = np.zeros(T, int)
        path[-1] = int(np.argmin(J))
        for t in range(T - 1, 0, -1):
            path[t - 1] = back[t, path[t]]
        th = np.unwrap(ang[path])
        k = np.hanning(11)[1:-1]
        k /= k.sum()
        m = min(len(k) // 2, max(T - 1, 0))
        th = np.convolve(np.pad(th, len(k) // 2, mode="edge"), k, "valid") if T > len(k) else th
        pl = e1 * np.cos(th)[:, None] + e2 * np.sin(th)[:, None]
        Eb = S + dr * (la * ca)[:, None] + pl * (la * sa)[:, None]
        Fb = u(W - Eb)
        Ex = Fb + hint
        q = hand_rot(s, Ex, D)
        W = pts - M.qrot(q, np.repeat(gr[None], T, 0))
        best = pl
    c = M._ik(c, f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}", f"clavicle_{s}", [(t, tuple(W[i]), 1.0) for i, t in enumerate(c.times)], best, True)
    G, P = M.fk(c)
    F = u(P[f"hand_{s}"] - P[f"lowerarm_{s}"])
    c.rot[f"hand_{s}"] = M.qnorm(M.qmul(M.qinv(G[f"lowerarm_{s}"]), hand_rot(s, F + hint, D)))
    c = _pronate(c, s)
    return _limit(_limit(c, s, limit), s, limit)


def _pronate(c, s):
    """아래팔도 손을 따라 절반 비틀어 손목에서만 꼬이지 않게."""
    G, P = M.fk(c)
    F = u(P[f"hand_{s}"] - P[f"lowerarm_{s}"])
    hx0 = M.qrot(G[f"lowerarm_{s}"], np.repeat([[1.0, 0, 0]], c.T, 0))
    hx1 = M.qrot(G[f"hand_{s}"], np.repeat([[1.0, 0, 0]], c.T, 0))
    p0 = u(hx0 - F * np.sum(hx0 * F, 1, keepdims=True))
    p1 = u(hx1 - F * np.sum(hx1 * F, 1, keepdims=True))
    an = np.unwrap(np.arctan2(np.sum(np.cross(p0, p1) * F, 1), np.sum(p0 * p1, 1)))
    an = (an + np.pi) % (2 * np.pi) - np.pi
    an = np.clip(an, -2.4, 2.4) * 0.5
    q = np.concatenate([F * np.sin(an / 2)[:, None], np.cos(an / 2)[:, None]], 1)
    par = M._parent_names()[f"lowerarm_{s}"]
    Gl = M.qnorm(M.qmul(q, G[f"lowerarm_{s}"]))
    c.rot[f"lowerarm_{s}"] = M.qnorm(M.qmul(M.qinv(G[par]), Gl))
    c.rot[f"hand_{s}"] = M.qnorm(M.qmul(M.qinv(Gl), G[f"hand_{s}"]))
    return c


def _limit(c, s, mx):
    import hurt as H
    return H.limit_wrist(c, s, mx)


def wrist(c, s):
    import hurt as H
    G, P = M.fk(c)
    fa = u(P[f"hand_{s}"] - P[f"lowerarm_{s}"])
    hy = u(M.qrot(G[f"hand_{s}"], np.repeat([[0.0, 1.0, 0.0]], c.T, 0)))
    return np.degrees(np.arccos(np.clip(np.sum(hy * fa, -1), -1, 1)))


def hold_shield(c, pts, N, U):
    """왼팔 방패: 아래팔 = 방패 가로축(앞면 N × 위 U = 손가락 쪽). 팔꿈치가 어깨에서 위팔 길이인 자리로 맞추고 손은 거기서 곧게."""
    f, a, z, gr = FRAME["l"]
    N = u(N)
    U = u(U - N * np.sum(U * N, 1, keepdims=True))
    fw = np.cross(N, U)
    q = hand_rot("l", fw, U)
    hy = M.qrot(q, np.repeat([[0.0, 1.0, 0.0]], c.T, 0))       # 아래팔이 놓일 방향(손목 곧게)
    G, P = M.fk(c)
    S = P["upperarm_l"]
    la = np.linalg.norm(P["lowerarm_l"][0] - S[0])
    lb = np.linalg.norm(P["hand_l"][0] - P["lowerarm_l"][0])
    W = pts - M.qrot(q, np.repeat(gr[None], c.T, 0))
    El = S + u(W - hy * lb - S) * la
    W = El + hy * lb
    c = M._ik(c, "upperarm_l", "lowerarm_l", "hand_l", "clavicle_l", [(t, tuple(W[i]), 1.0) for i, t in enumerate(c.times)], El - S, True)
    G, _ = M.fk(c)
    c.rot["hand_l"] = M.qnorm(M.qmul(M.qinv(G["lowerarm_l"]), q))
    return _pronate(c, "l")


_FIST = {}


def fists(c, sides="lr"):
    """자루 쥔 손가락: 오른손 = 대검 서기, 왼손 = 활 줌통 쥔 손."""
    if "r" in sides:
        c = M.copy_fingers(c, "r", M.load("gs_idle"), 0.0)
    if "l" in sides:
        c = M.copy_fingers(c, "l", M.load("m_bow_pull"), 1.0)
    return c


def weapon_point(c, s, local):
    """무기 위 점(무기 좌표 = 손 틀)의 모델 자리."""
    f, a, z, gr = FRAME[s]
    G, P = M.fk(c)
    v = gr + f * local[0] + a * local[1] + z * local[2]
    return P[f"hand_{s}"] + M.qrot(G[f"hand_{s}"], np.repeat(v[None], c.T, 0))


def shield_point(c, local, off):
    """방패 위 점(방패 좌표: 앞 +Z · 위 +Y)의 모델 자리. 손 틀에서 rot (0,180,0) + off."""
    return weapon_point(c, "l", (off[0] - local[0], off[1] + local[1], off[2] - local[2]))


def tracks(keys, length, T):
    tr = {}
    for t, p in keys:
        for k, v in p.items():
            tr.setdefault(k, {})[round(float(t), 4)] = v       # 같은 때는 나중에 적은 것
    return {k: sorted(v.items(), key=lambda q: q[0]) for k, v in tr.items()}


def cur(tr, k, t, default=None):
    if k not in tr:
        return np.repeat(np.atleast_2d(np.asarray(default, float)), len(t), 0)
    lead = LEAD.get(k, 0.0)
    kt = np.array([a for a, _ in tr[k]], float)
    x = t + lead * np.clip(t / 0.08, 0, 1) if lead else t     # 처음은 그대로, 곧 앞당김
    return pchip(kt, [np.atleast_1d(np.asarray(v, float)) for _, v in tr[k]], x)


def steps_lock(F, yaw, disp, t, steps, lift=0.09):
    """디딘 발을 땅에 박음: F = 몸 틀 발 곡선 [T,5]. steps = [(뗌, 디딤)]. 몸이 돌거나(yaw) 나아가도(disp) 디딘 동안은 그 자리."""
    p = rot_y(np.stack([F[:, 0], np.zeros(len(t)), F[:, 1]], 1), yaw) + disp
    W = np.stack([p[:, 0], p[:, 2], F[:, 3] + yaw], 1)
    marks = [0.0] + [x for s in steps for x in s] + [float(t[-1])]
    out = W.copy()
    lf = F[:, 2].copy()
    plants = [(marks[i], marks[i + 1]) for i in range(0, len(marks), 2)]
    val = []
    for n, (a, b) in enumerate(plants):
        m = a if n == 0 else (b if n == len(plants) - 1 else (a + b) * 0.5)
        if n == 0:
            m = a
        val.append(np.array([np.interp(m, t, W[:, j]) for j in range(3)]))
        w = (t >= a - 1e-6) & (t <= b + 1e-6)
        out[w] = val[-1]
    for n in range(len(plants) - 1):
        a, b = plants[n][1], plants[n + 1][0]
        w = (t > a) & (t < b)
        s = (t[w] - a) / (b - a)
        e = s * s * (3 - 2 * s)
        out[w] = val[n] * (1 - e)[:, None] + val[n + 1] * e[:, None]
        lf[w] = np.maximum(lf[w], lift * np.sin(np.pi * s) * min(1.0, np.linalg.norm(val[n + 1][:2] - val[n][:2]) / 0.12 + 0.3))
    out[:, :2] -= disp[:, [0, 2]]
    return np.stack([out[:, 0], out[:, 1], lf, out[:, 2], F[:, 4]], 1)


NEUTRAL = {"pel": (0, 0, 0), "pr": (0, 0, 0), "sp": (0, 0, 0), "hd": (0, 0, 0)}


def act(length, keys, base_pose=None, steps=None, disp=None, legs_from=None, look=0.65, sway=True, fps=FPS, src=None, floor=0.03, ground=()):
    """열쇠 자세 → 동작. disp = [(t, 앞으로 m)] 규칙이 몸을 옮기는 거리(발 박기 셈용). legs_from = (동작, 무게 열쇠) 다리를 다른 동작에서.
    ground = [(t0, t1)] 무기 끝이 일부러 땅에 닿는 동안(들어 올리지 않음)."""
    c = src.copy() if src is not None else basis(length, fps=fps)
    t = c.times
    if base_pose:
        keys = [(0.0, base_pose)] + [k for k in keys]
    tr = tracks(keys, length, c.T)
    yaw = cur(tr, "yaw", t, 0.0)[:, 0]
    pr = cur(tr, "pr", t, (0, 0, 0))
    pel = cur(tr, "pel", t, (0, 0, 0))
    sp = cur(tr, "sp", t, (0, 0, 0))
    hd = cur(tr, "hd", t, (0, 0, 0))
    if src is None or "pr" in tr:
        c = M.turn(c, "pelvis", K(t, pr))
    c = M.turn_spread(c, SPINE, K(t, sp))
    if np.abs(yaw).max() > 0:
        c = M.turn(c, "pelvis", K(t, np.stack([yaw * 0, yaw, yaw * 0], 1)))
    c = M.move(c, "pelvis", K(t, rot_y(pel, yaw)))
    if src is None:
        L, R = cur(tr, "lf", t, (0.11, 0, 0, 8, 0)), cur(tr, "rf", t, (-0.11, 0, 0, -8, 0))
        dz = pchip([a for a, _ in disp], [[b] for _, b in disp], t)[:, 0] if disp else np.zeros(c.T)
        dv = np.stack([dz * 0, dz * 0, dz], 1)
        if steps:
            L = steps_lock(L, yaw, dv, t, steps.get("l", []))
            R = steps_lock(R, yaw, dv, t, steps.get("r", []))
        elif np.abs(yaw).max() > 0:
            for F in (L, R):
                p = rot_y(np.stack([F[:, 0], F[:, 0] * 0, F[:, 1]], 1), yaw)
                F[:, 0], F[:, 1], F[:, 3] = p[:, 0], p[:, 2], F[:, 3] + yaw
        # 다리가 모자라면 골반을 내린다(발이 땅에서 뜨지 않게)
        c = _drop(c, L, R)
        c = feet(c, L, R)
    # 고개: 몸이 틀어져도 앞을 봄
    comp = np.stack([-0.55 * (sp[:, 0] + pr[:, 0]), -look * (sp[:, 1] + pr[:, 1]), -0.6 * (sp[:, 2] + pr[:, 2])], 1)
    v = rot_y(hd * 0 + comp * [1, 0, 1], yaw)
    c = M.turn(c, "neck_01", K(t, (v + comp * [0, 1, 0] + hd) * 0.4))
    c = M.turn(c, "Head", K(t, (v + comp * [0, 1, 0] + hd) * 0.6))
    # 빗장뼈: 손이 높거나 멀리 가면 어깨도 따라감
    mid = shoulders(c)
    for s, k in (("r", "sw"), ("l", "of" if "of" in tr else "sh")):
        if k in tr:
            p = pchip([a for a, _ in tr[k]], [x[0] for _, x in tr[k]], t)
            sg = 1.0 if s == "l" else -1.0
            up = np.clip(p[:, 1] / 0.5, -0.2, 1) * 16
            fw = np.clip(p[:, 2] / 0.5, -0.6, 1) * 14
            c = M.turn(c, f"clavicle_{s}", K(t, rot_y(np.stack([up * 0, -fw * sg, up * sg], 1), yaw)))
    mid = shoulders(c)

    def weapon(k):
        kt = [a for a, _ in tr[k]]
        p = pchip(kt, [x[0] for _, x in tr[k]], t)
        d = dirs(kt, [x[1] for _, x in tr[k]], t)
        return mid + rot_y(p, yaw), rot_y(d, yaw)

    def edge(k, d):
        """도끼날이 볼 쪽 = 도는 축 × 무기 방향(너무 나란하면 아래)."""
        if k not in tr:
            return None
        n = rot_y(dirs([a for a, _ in tr[k]], [x for _, x in tr[k]], t), yaw)
        return u(np.cross(n, d)) * 2.2

    pole = rot_y(cur(tr, "pole", t), yaw) if "pole" in tr else None
    lpole = rot_y(cur(tr, "lpole", t), yaw) if "lpole" in tr else None
    if pole is None and np.abs(yaw).max() > 0:
        pole = rot_y(np.repeat([[-0.75, -1.0, -0.25]], c.T, 0), yaw)
    if lpole is None and np.abs(yaw).max() > 0:
        lpole = rot_y(np.repeat([[0.75, -1.0, -0.25]], c.T, 0), yaw)
    if "sw" in tr:
        p, d = weapon("sw")
        c = hold_weapon(c, "r", p, d, pole, edge("ax", d))
        if "lh" in tr:
            s = cur(tr, "lh", t)[:, 0]
            w = np.clip(cur(tr, "lw", t, 1.0)[:, 0], 0, 1) if "lw" in tr else np.ones(c.T)
            f, a, z, gr = FRAME["r"]
            G, _ = M.fk(c)
            dd = M.qrot(G["hand_r"], np.repeat(a[None], c.T, 0))
            g = weapon_point(c, "r", (0, 0, 0))
            two = hold_weapon(c.copy(), "l", g + dd * s[:, None], dd, lpole)
            if "lw" in tr:                       # 한 손을 뗀 동안 왼손은 of 자리
                kt = [a_ for a_, _ in tr["lp"]]
                p = mid + rot_y(pchip(kt, [x for _, x in tr["lp"]], t), yaw)
                one = M.reach(c, "l", [(x, tuple(p[i]), 1.0) for i, x in enumerate(t)], pole=(0.8, -0.8, -0.3), keep_hand=False)
                for b in M.ARM_L:
                    two.rot[b] = M.qslerp(one.rot[b], two.rot[b], w)
            c = two
    if "of" in tr:
        p, d = weapon("of")
        c = hold_weapon(c, "l", p, d, lpole, edge("oax", d))
    if "sh" in tr:
        kt = [a for a, _ in tr["sh"]]
        p = mid + rot_y(pchip(kt, [x[0] for _, x in tr["sh"]], t), yaw)
        N = rot_y(dirs(kt, [x[1] for _, x in tr["sh"]], t), yaw)
        U = rot_y(dirs(kt, [x[2] if len(x) > 2 else (0, 1, 0) for _, x in tr["sh"]], t), yaw)
        c = hold_shield(c, p, N, U)
    return fists(c)


def _drop(c, L, R):
    _, P = M.fk(c)
    need = np.zeros(c.T)
    for s, F in (("l", L), ("r", R)):
        _, h0, fw, dn = _foot_ref(s)
        th = np.radians(F[:, 4])
        ank = np.stack([F[:, 0], h0 + F[:, 2] + fw * np.sin(th), F[:, 1]], 1)
        ln = np.linalg.norm(P[f"calf_{s}"][0] - P[f"thigh_{s}"][0]) + np.linalg.norm(P[f"foot_{s}"][0] - P[f"calf_{s}"][0])
        d = P[f"thigh_{s}"] - ank
        h = np.hypot(d[:, 0], d[:, 2])
        mx = np.sqrt(np.clip((ln * 0.985) ** 2 - h * h, 0.01, None))
        need = np.maximum(need, d[:, 1] - mx)
    need = np.clip(need, 0, None)
    k = np.hanning(9)[1:-1]
    sm = np.convolve(np.pad(need, 3, mode="edge"), k / k.sum(), "valid") if c.T > 9 else need
    return M.move(c, "pelvis", K(c.times, np.stack([need * 0, -np.maximum(need, sm), need * 0], 1)))


def swing(t0, t1, a0, a1, r=0.5, y0=-0.1, y1=-0.1, tilt0=0.0, tilt1=0.0, lead=20.0, n=5, cx=-0.1, cz=0.0):
    """가로 베기 호의 열쇠들: 손이 몸 앞을 a0° → a1°(0 = 앞, + = 왼쪽)로 돌고 날 끝은 lead°만큼 뒤따라오다 앞지른다."""
    out = []
    for i in range(n):
        f = i / (n - 1)
        a = a0 + (a1 - a0) * f
        w = a + lead * np.sign(a1 - a0) * (2 * f - 1)
        y = y0 + (y1 - y0) * f
        tl = np.radians(tilt0 + (tilt1 - tilt0) * f)
        ra, rw = np.radians(a), np.radians(w)
        out.append((t0 + (t1 - t0) * f, {"sw": ((cx + r * np.sin(ra), y, cz + r * np.cos(ra)), (np.cos(tl) * np.sin(rw), np.sin(tl), np.cos(tl) * np.cos(rw)))}))
    return out


def report(c, name, tips, hits=(), ground=()):
    """굽기 전 잼: 손목 꺾임 · 무기 끝 가장 낮은 높이 · 끝 가장 빠른 때 · 디딘 발 미끄럼."""
    _, P = M.fk(c)
    s = [f"{name:12s} {c.length:.2f}초"]
    s.append("손목 " + "/".join(f"{wrist(c, x).max():.0f}" for x in "rl"))
    for nm, pts in tips.items():
        v = np.linalg.norm(np.gradient(pts, c.times, axis=0), axis=1)
        s.append(f"{nm} 낮음 {pts[:, 1].min():+.2f}@{c.times[int(np.argmin(pts[:, 1]))]:.2f} 빠름 {v.max():.0f}@{c.times[int(np.argmax(v))]:.2f}")
    lo = min(P[b][:, 1].min() for b in ("foot_l", "foot_r", "ball_l", "ball_r"))
    s.append(f"발 {lo:+.3f}")
    print("  " + " · ".join(s))


def stride(t0, t1, foot, a, b, lift=0.08):
    """한 발을 a → b로 들어 옮김: 열쇠 셋. foot = 'lf'·'rf', a·b = (x, z, 듦, 발끝°, 뒤꿈치°)."""
    m = tuple((np.asarray(a, float) + np.asarray(b, float)) / 2 + np.array([0, 0, lift, 0, 14]))
    return [(t0, {foot: a}), ((t0 + t1) / 2, {foot: m}), (t1, {foot: b})]


def run_under(c, t0, t1, speed, src="sprint", fade=0.05, phase=0.0, lean=0.0):
    """t0~t1초 동안 다리를 내달리는 다리로 바꾼다(땅 속도 speed m/s에 발이 붙게 — 너무 빠르면 1초 9걸음까지만). 골반 높이·앞뒤는 그대로 두고
    발이 땅 밑이면 골반을 든다."""
    s = M.load(src)
    k = min(speed / M.ground_speed(s), 2.6)
    t = c.times
    b = M._resample(s, np.mod((t - t0) * k + phase, s.length))
    w = np.clip((t - t0) / fade, 0, 1) * np.clip((t1 - t) / fade, 0, 1)
    w = w * w * (3 - 2 * w)
    G0, _ = M.fk(c)
    Gb, _ = M.fk(b)
    out = c.copy()
    # 달리는 다리의 골반 대비 방향을 그대로(골반 숙임·돌림은 이쪽 것)
    for bn in M.LEGS[1:]:
        out.rot[bn] = M.qslerp(c.rot[bn], b.rot[bn], w)
    if lean:
        for s_ in "lr":
            out = M.turn(out, f"thigh_{s_}", K(t, np.stack([w * lean, w * 0, w * 0], 1)))
    lo = A.lowest(out, ("foot_l", "foot_r", "ball_l", "ball_r"))
    ref = A.lowest(M.hold(M.load("idle"), 0, 0.1), ("foot_l", "foot_r", "ball_l", "ball_r"))[0]
    need = np.clip(ref - lo, 0, None) * (w > 0)
    k5 = np.hanning(9)[1:-1]
    sm = np.convolve(np.pad(need, 3, mode="edge"), k5 / k5.sum(), "valid")
    return M.move(out, "pelvis", K(t, np.stack([sm * 0, np.maximum(sm, need), sm * 0], 1)))


def loop_keys(keys, length):
    """고리 동작: 첫 열쇠를 끝에 붙이고 앞뒤로 한 바퀴씩 이어 이음매에서도 곡선이 이어지게."""
    out = []
    for n in (-1, 0, 1):
        out += [(t + n * length, p) for t, p in keys]
    return sorted(out, key=lambda k: k[0])


def gait_arms(run, keyf, k=60, look=0.0):
    """걷기·달리기 위에 두 팔·무기를 얹는다. keyf(s) = 왼발 앞뒤 흔들림 s(-1~1, 모두 T장)로 만든 칸 사전 {칸: T장 배열들}."""
    c = resample(run)
    _, P = M.fk(c)
    d = P["foot_l"][:, 2] - P["foot_r"][:, 2]
    s = d / np.abs(d).max()
    y = P["pelvis"][:, 1]
    b = (y - y.mean()) / max(np.abs(y - y.mean()).max(), 1e-6)
    return c, s, b


def carry(run, sw=None, sh=None, of=None, lh=None, amp=1.0, sp=(0, 0, 0), damp=0.3, pole=None, ax=None, oax=None):
    """달리기·걷기에 무기 든 팔: 칸 = (자리, 방향…) 고정 + 걸음에 맞춘 흔들림. 다리와 반대 박자, 무기는 0.05초 늦게 따라온다."""
    c, s, b = gait_arms(run, None)
    T = c.T
    c = M.turn_spread(c, SPINE, [(0, sp)])
    c = M.damp(c, ["neck_01", "Head"], damp)
    lag = np.roll(s, int(0.05 * FPS))
    mid = shoulders(c)
    _, P = M.fk(c)
    ch = P["spine_03"]
    mid = mid - ch * 0
    def pos(p, k):
        off = np.asarray(p, float) + np.stack([0.012 * lag, -0.02 * np.roll(b, int(0.04 * FPS)), k * 0.055 * s], 1) * amp
        return mid + off
    def dr(d, k):
        a = lag * 6.0 * k * amp
        v = np.repeat(np.asarray(d, float)[None], T, 0)
        r = np.radians(a)
        y, z = v[:, 1] * np.cos(r) - v[:, 2] * np.sin(r), v[:, 1] * np.sin(r) + v[:, 2] * np.cos(r)
        return u(np.stack([v[:, 0], y, z], 1))
    if sw:
        d = dr(sw[1], 1.0)
        c = hold_weapon(c, "r", pos(sw[0], 1.0), d, pole, None if ax is None else u(np.cross(u(ax), d)) * 2.2)
        if lh is not None:
            f, a, z, gr = FRAME["r"]
            G, _ = M.fk(c)
            dd = M.qrot(G["hand_r"], np.repeat(a[None], T, 0))
            c = hold_weapon(c, "l", weapon_point(c, "r", (0, 0, 0)) + dd * lh, dd)
    if of:
        d = dr(of[1], -1.0)
        c = hold_weapon(c, "l", pos(of[0], -1.0), d, None, None if oax is None else u(np.cross(u(oax), d)) * 2.2)
    if sh:
        c = hold_shield(c, pos(sh[0], -0.7), dr(sh[1], -0.4), np.repeat([u(sh[2])], T, 0))
    # 한 바퀴 고리: 첫 장 = 끝 장
    c = fists(c)
    for bn in c.rot:
        c.rot[bn][-1] = c.rot[bn][0]
        c.pos[bn][-1] = c.pos[bn][0]
    return c


def on_chest(clip, sw=None, sh=None, of=None, lh=None, w=None, side_out=0.0, reach=(1.0, 0.7)):
    """누운·넘어지는 몸에 무기 든 팔을 얹는다: 자리·방향을 가슴 틀(바로 선 서기의 가슴 = 모델 축)로 준다. 칸 = [(t, (자리, 방향…)), …]."""
    c = resample(clip)
    t = c.times
    G, P = M.fk(c)
    G0, P0 = M.fk(M.hold(M.load("idle"), 0, 0.1))
    q = M.qmul(G["spine_03"], np.repeat(M.qinv(G0["spine_03"][:1]), c.T, 0))
    mid = shoulders(c)

    def tr(ks, i):
        kt = [a for a, _ in ks]
        v = pchip(kt, [x[i] for _, x in ks], t) if i == 0 else dirs(kt, [x[i] for _, x in ks], t)
        return M.qrot(q, v)

    def lift(p, d, ln):
        """무기 끝·손이 땅 밑이면 든다."""
        p = p.copy()
        p[:, 1] = np.maximum(p[:, 1], 0.09)
        need = (0.05 - (p + d * ln)[:, 1]) / ln
        d = d + np.stack([need * 0, np.clip(need, 0, None), need * 0], 1)
        return p, u(d)

    pole = M.qrot(q, np.repeat([[-0.75, -1.0, -0.25]], c.T, 0))
    lpole = M.qrot(q, np.repeat([[0.75, -1.0, -0.25]], c.T, 0))
    if sw:
        p, d = lift(mid + tr(sw, 0), tr(sw, 1), reach[0])
        c = hold_weapon(c, "r", p, d, pole)
        if lh is not None:
            f, a, z, gr = FRAME["r"]
            G, _ = M.fk(c)
            dd = M.qrot(G["hand_r"], np.repeat(a[None], c.T, 0))
            c = hold_weapon(c, "l", weapon_point(c, "r", (0, 0, 0)) + dd * lh, dd, lpole)
    if of:
        p, d = lift(mid + tr(of, 0), tr(of, 1), reach[1])
        c = hold_weapon(c, "l", p, d, lpole)
    if sh:
        c = hold_shield(c, mid + tr(sh, 0), tr(sh, 1), tr(sh, 2))
    return fists(c)


def finish_stand(c, idle, blend=0.25):
    """끝을 이 무기 서기로 섞어 이음."""
    n = int(blend * FPS)
    i = resample(idle)
    w = np.zeros(c.T)
    w[-n:] = np.linspace(0, 1, n)
    w = w * w * (3 - 2 * w)
    out = c.copy()
    for b in c.rot:
        out.rot[b] = M.qslerp(c.rot[b], np.repeat(i.rot[b][:1], c.T, 0), w)
        out.pos[b] = c.pos[b] * (1 - w[:, None]) + i.pos[b][:1] * w[:, None]
    return out


def bake(clips, res, fresh=True):
    """동작들 → 임시 glb → assets/characters/moves_<무기>.res."""
    import subprocess
    import tempfile
    tmp = os.path.join(tempfile.gettempdir(), os.path.basename(res) + ".glb")
    M.write(clips, out_path=tmp)
    game = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
    godot = os.environ.get("GODOT", os.path.expanduser("~/godot/godot"))
    subprocess.run([godot, "--headless", "--path", game, "-s", "res://tools/anim/kit_moves.gd", "--", tmp, res] + (["--fresh"] if fresh else []), check=True)
