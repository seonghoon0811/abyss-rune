"""두 손으로 무기(막대)를 쥔 팔을 사람 관절 범위 안에서 푼다(g1.3.403 — 성훈 님 12-23 「팔이 뒤틀림」「팔이 꺾임」).

motion_forge._ik는 위팔·아래팔을 가장 짧은 길로 돌리기만 해서 팔꿈치가 접히는 축이 틀어졌다(아래팔 살이 꼬여 보임).
여기서는 작가 동작(UAL1 22개)에서 잰 규칙을 지킨다:
- 아래팔 뼈의 접히는 축은 늘 자기 X축이다(잰 퍼짐 1°). 위팔은 X축에서 약 17° 돈 축이고 어깨 돌림으로 조금 더 돈다.
- 손목: 비틀림(Y) -69~+67°, 앞뒤 꺾임(X) ±25°, 옆 꺾임(Z) 오른손 -74~+22°(왼손은 반대).
팔꿈치가 도는 각(psi)과 막대를 쥔 손이 막대 둘레로 도는 각(phi)을 장마다 여러 값 놓아 보고,
관절이 편하고 몸통을 뚫지 않으면서 앞뒤 장과 이어지는 길을 고른다(비터비).
"""
import numpy as np
import motion_forge as M

HOLE = {"r": np.array([-0.031, 0.093, -0.005]), "l": np.array([0.031, 0.095, -0.012])}   # 쥔 주먹의 구멍 가운데(손가락 뼈 자리로 잼)
THUMB = np.array([0.0, 0.2564, 0.9666])                                                   # 막대가 엄지 쪽으로 나가는 방향
HINGE_U = {"r": np.array([0.957, 0.0, -0.291]), "l": np.array([0.871, 0.0, 0.491])}
MEAN = {"r": np.array([0.093, 0.136, -0.072, 0.984]), "l": np.array([0.079, -0.081, 0.056, 0.992])}
LIMIT = {"r": ((-24, 28), (-69, 60), (-74, 22)), "l": ((-22, 20), (-60, 67), (-22, 72))}     # 평균 자세에서 축마다(도)
NPSI, NPHI = 24, 24


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def _basis(y, x):
    """Y축 = y, X축 = x에 가까운 직교 틀(열)."""
    y = unit(y)
    x = unit(x - (x * y).sum(-1, keepdims=True) * y)
    return np.stack([x, y, np.cross(x, y)], -1)


def _local(y, x):
    return _basis(np.asarray(y, float)[None], np.asarray(x, float)[None])[0]


def rotv(q):
    """회전 → 축마다 도(작은 회전 벡터 꼴)."""
    q = q * np.where(q[..., 3:] < 0, -1.0, 1.0)
    return 2 * np.degrees(np.arcsin(np.clip(q[..., :3], -1, 1)))


def wrist_over(side, hand_local):
    """손목이 범위를 얼마나 벗어나나(도, 장마다 가장 큰 축)."""
    v = rotv(M.qmul(np.broadcast_to(M.qinv(MEAN[side][None]), hand_local.shape), hand_local))
    lim = np.array(LIMIT[side], float)
    return np.maximum(np.maximum(v - lim[:, 1], lim[:, 0] - v), 0.0).max(-1), v


def about(axis, ang):
    """axis(…,3) 둘레 ang(…) 회전 행렬."""
    a = unit(axis)
    c, s = np.cos(ang)[..., None, None], np.sin(ang)[..., None, None]
    K = np.zeros(a.shape + (3,))
    K[..., 0, 1], K[..., 0, 2], K[..., 1, 0] = -a[..., 2], a[..., 1], a[..., 2]
    K[..., 1, 2], K[..., 2, 0], K[..., 2, 1] = -a[..., 0], -a[..., 1], a[..., 0]
    return np.eye(3) * c + s * K + (1 - c) * a[..., :, None] * a[..., None, :]


def shoulder(side, local):
    """위팔이 바탕 자세에서 벗어난 만큼(도): 제 축 둘레 비틀림 · 기울기."""
    r0, _ = M._rest(f"upperarm_{side}")
    _, off = M._rest(f"lowerarm_{side}")
    ax = np.asarray(off, float) / np.linalg.norm(off)
    d = M.qmul(M.qinv(np.repeat(np.asarray(r0, float)[None], len(local), 0)), local)
    d = d * np.where(d[:, 3:] < 0, -1.0, 1.0)
    a = d[:, :3] @ ax
    tw = 2 * np.degrees(np.arctan2(a, d[:, 3]))
    return (tw + 180) % 360 - 180, 2 * np.degrees(np.arccos(np.clip(np.hypot(d[:, 3], a), 0, 1)))


def _reach(c, side, point, weight):
    """팔을 몸 앞으로 뻗거나 가로지를 때 빗장뼈가 먼저 따라 나간다(많아야 22도)."""
    G, P = M.fk(c)
    b = f"clavicle_{side}"
    v = unit(P[f"upperarm_{side}"] - P[b])
    d = unit(point - P[f"upperarm_{side}"])
    ang = np.degrees(np.arccos(np.clip((v * d).sum(1), -1, 1)))
    k = np.clip((ang - 45) / 60, 0, 1) * np.clip(weight, 0, 1)
    h = np.radians(_soft(22.0 * k)) * 0.5
    q = np.concatenate([unit(np.cross(v, d)) * np.sin(h)[:, None], np.cos(h)[:, None]], 1)
    up = M.qmul(G[b], M.qinv(c.rot[b]))                       # 부모(윗가슴)의 방향
    out = c.copy()
    out.rot[b] = M.qnorm(M.qmul(M.qinv(up), M.qmul(q, G[b])))
    return out


def hold(c, side, point, axis, thumb, weight, elbow, fixed=None, fix_w=None, palm=None):
    """side 손으로 막대를 쥔다.
    point(T,3) 막대 위 쥐는 자리 · axis(T,3) 막대 방향 · thumb(T) +1이면 엄지가 axis 쪽, -1이면 반대쪽
    weight(T) 0이면 원래 동작 · elbow 팔꿈치가 향하기 좋은 쪽(모델 공간)
    fixed(T,3,3)·fix_w(T) 무기가 손에 붙은 뒤의 손 방향(그때는 막대 둘레로 돌지 못함)
    palm(T,3) 손 뼈 안에서 막대가 지나는 자리 — 없으면 주먹 구멍 가운데
    돌려주는 값 = (동작, 재는 값)"""
    T = c.T
    palm = np.repeat(HOLE[side][None], T, 0) if palm is None else palm
    c = _reach(c, side, point, weight)
    G, P = M.fk(c)
    S = P[f"upperarm_{side}"]
    la = float(np.linalg.norm(P[f"lowerarm_{side}"][0] - S[0]))
    lb = float(np.linalg.norm(P[f"hand_{side}"][0] - P[f"lowerarm_{side}"][0]))
    axis = unit(axis) * np.asarray(thumb, float)[:, None]
    ref = np.where(np.abs(axis[:, :1]) > 0.9, np.array([[0.0, 0.0, 1.0]]), np.array([[1.0, 0.0, 0.0]]))
    H0 = _basis(axis, ref) @ _local(THUMB, [1.0, 0.0, 0.0]).T                 # 손 뼈 → 모델, 막대 둘레 0도
    phi = np.arange(NPHI) * 2 * np.pi / NPHI
    psi = np.arange(NPSI) * 2 * np.pi / NPSI
    out_i, best = None, None
    chest = P["spine_03"], P["pelvis"]

    def pose(phi_, psi_):
        """phi_(T,k)·psi_(T,k) → 손 방향·손목·팔꿈치·접히는 축."""
        R = about(np.repeat(axis[:, None], phi_.shape[1], 1), phi_) @ H0[:, None]
        if fixed is not None:
            q = M._mat2q(R.reshape(-1, 3, 3))
            f = M._mat2q(np.repeat(fixed[:, None], phi_.shape[1], 1).reshape(-1, 3, 3))
            q = M.qslerp(q, f, np.repeat(fix_w, phi_.shape[1]))
            R = _q2m(q).reshape(R.shape)
        W = point[:, None] - (R @ palm[:, None, :, None])[..., 0]
        d = W - S[:, None]
        L = np.linalg.norm(d, axis=-1)
        D = np.clip(L, abs(la - lb) + 0.02, (la + lb) * 0.995)
        u = d / np.maximum(L, 1e-6)[..., None]
        W2 = S[:, None] + u * D[..., None]
        pole = np.broadcast_to(unit(elbow), u.shape)
        n = unit(pole - (pole * u).sum(-1, keepdims=True) * u)
        n = (about(u, psi_) @ n[..., None])[..., 0]
        ca = np.clip((la * la + D * D - lb * lb) / (2 * la * D), -1, 1)
        E = S[:, None] + u * (la * ca)[..., None] + n * (la * np.sqrt(1 - ca * ca))[..., None]
        return R, W2, E, L - D

    def frames(R, W2, E):
        up, fo = unit(E - S[:, None]), unit(W2 - E)
        hinge = unit(np.cross(up, fo))
        Fm = _basis(fo, hinge)                                                   # 아래팔: 접히는 축 = 자기 X
        Um = _basis(up, hinge) @ _local([0, 1, 0], HINGE_U[side]).T
        return Um, Fm

    # 비용
    PH, PS = np.meshgrid(phi, psi, indexing="ij")
    k = PH.size
    R, W2, E, miss = pose(np.repeat(PH.reshape(1, -1), T, 0), np.repeat(PS.reshape(1, -1), T, 0))
    Um, Fm = frames(R, W2, E)
    hl = M._mat2q((np.swapaxes(Fm, -1, -2) @ R).reshape(-1, 3, 3))
    over, v = wrist_over(side, hl)
    cost = (np.abs(v) / np.array([30.0, 60.0, 45.0])) ** 2
    cost = cost.sum(-1).reshape(T, k) + (over.reshape(T, k) / 8.0) ** 2
    turn = M._mat2q((np.swapaxes(np.repeat(_q2m(G[f"upperarm_{side}"])[:, None], k, 1), -1, -2) @ Um).reshape(-1, 3, 3))
    cost += 0.35 * (np.abs(rotv(turn)[:, 1]).reshape(T, k) / 60.0) ** 2           # 어깨 돌림이 작을수록
    tw, sw = shoulder(side, M._mat2q((np.swapaxes(np.repeat(_q2m(G[f"clavicle_{side}"])[:, None], k, 1), -1, -2) @ Um).reshape(-1, 3, 3)))
    cost += ((np.maximum(np.abs(tw) - 45, 0) / 18) ** 2 + (np.maximum(sw - 90, 0) / 12) ** 2).reshape(T, k)   # 어깨 천이 찢기지 않는 범위
    cost += 3.5 * (1 - np.cos(PS.reshape(1, -1)))                                   # 팔꿈치가 편한 쪽
    cost += (np.abs(miss) / 0.01) ** 1.5
    cost += (np.maximum(E[..., 1] - S[:, None, 1] + 0.05, 0) / 0.05) ** 2          # 팔꿈치가 어깨 위로 들리지 않게
    for q, rad in ((E, 0.21), ((E + W2) * 0.5, 0.17)):
        a, b = chest[1][:, None], (P["neck_01"])[:, None]
        t = np.clip(((q - a) * (b - a)).sum(-1) / ((b - a) ** 2).sum(-1), 0, 1)[..., None]
        cost += (np.maximum(rad - np.linalg.norm(q - (a + (b - a) * t), axis=-1), 0) / 0.02) ** 2
    dph = np.abs((PH.reshape(-1, 1) - PH.reshape(1, -1) + np.pi) % (2 * np.pi) - np.pi)
    dps = np.abs((PS.reshape(-1, 1) - PS.reshape(1, -1) + np.pi) % (2 * np.pi) - np.pi)
    trans = 9.0 * (dph ** 2 + dps ** 2)
    acc = cost[0].copy()
    back = np.zeros((T, k), int)
    for i in range(1, T):
        m = acc[:, None] + trans
        back[i] = m.argmin(0)
        acc = m.min(0) + cost[i] * (0.05 + 0.95 * weight[i])
    path = np.zeros(T, int)
    path[-1] = acc.argmin()
    for i in range(T - 1, 0, -1):
        path[i - 1] = back[i][path[i]]
    ph, ps = (_soft(np.unwrap(x.reshape(-1)[path])) for x in (PH, PS))
    R, W2, E, miss = pose(ph[:, None], ps[:, None])
    Um, Fm = frames(R, W2, E)
    gu, gf, gh = (M._mat2q(x[:, 0]) for x in (Um, Fm, R))
    out = c.copy()
    cl = G[f"clavicle_{side}"]
    for b, q in ((f"upperarm_{side}", M.qmul(M.qinv(cl), gu)), (f"lowerarm_{side}", M.qmul(M.qinv(gu), gf)), (f"hand_{side}", M.qmul(M.qinv(gf), gh))):
        out.rot[b] = M.qslerp(c.rot[b], M.qnorm(q), weight)
    over, v = wrist_over(side, out.rot[f"hand_{side}"])
    return out, {"over": over, "wrist": v, "miss": np.abs(miss[:, 0]) * weight}


def _soft(x, r=4):
    ker = np.hanning(2 * r + 3)[1:-1]
    return np.convolve(np.pad(x, r, mode="edge"), ker / ker.sum(), "valid")


def _q2m(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float), -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1),
                     np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


# ------------------------------------------------------------------ 무기가 몸을 뚫나

BODY = [("pelvis", "spine_02", 0.15), ("spine_02", "neck_01", 0.155), ("neck_01", "Head", 0.07), ("thigh_l", "calf_l", 0.085), ("thigh_r", "calf_r", 0.085),
        ("calf_l", "foot_l", 0.06), ("calf_r", "foot_r", 0.06), ("upperarm_l", "lowerarm_l", 0.055), ("upperarm_r", "lowerarm_r", 0.055)]


def pierce(c, a, b, rad=0.02):
    """막대(a→b, 장마다)가 몸에 파고든 깊이(m)와 가장 깊은 데 이름."""
    _, P = M.fk(c)
    s = np.linspace(0, 1, 40)
    rod = a[:, None] + (b - a)[:, None] * s[None, :, None]
    deep, name = np.zeros(c.T), np.array(["-"] * c.T, object)
    parts = [(P[x], P[y], r, x) for x, y, r in BODY]
    hd = P["Head"] + unit(P["Head"] - P["neck_01"]) * 0.09
    parts.append((hd, hd + 1e-4, 0.115, "Head"))
    for p, q, r, n in parts:
        d = (q - p)[:, None]
        t = np.clip(((rod - p[:, None]) * d).sum(-1) / np.maximum((d ** 2).sum(-1), 1e-9), 0, 1)[..., None]
        x = r + rad - np.linalg.norm(rod - (p[:, None] + d * t), axis=-1).min(1)
        k = x > deep
        deep[k], name[k] = x[k], n
    return deep, name
