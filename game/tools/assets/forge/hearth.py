"""모닥불가(HearthStage)에서 일어서는 동작(g1.3.400 — 성훈 님 12-23 「검을 짚고 일어나거나 이런 것도 아니고」).

원본 = Quaternius Universal Animation Library 1(CC0)의 Sitting_Exit(걸터앉았다 일어섬)·GroundSit_Exit(땅을 짚고 일어섬).
몸·다리는 작가 동작을 그대로 두고(때만 늘임) 무기 쥔 손을 코드로 짠다:
- 대검: 날 끝이 앞땅에 비스듬히 박혀 있고 오른손이 자루를 쥔 채 앉아 있다 → 검에 기대 윗몸을 앞으로 → 왼손으로 무릎을 짚고 일어섬
  (그동안 검은 땅에 박힌 채 꼼짝하지 않는다: 손의 자리·방향을 모델 공간에 못박음) → 힘주어 뒤로 뽑아 듦 → 서기.
- 등불 지팡이: 땅에 세운 지팡이를 쥐고 끌어당기며 일어섬 → 들었다 한 번 짚음 → 서기.
- 활: 왼손에 쥔 활을 무릎에 얹어 두었다가 일어서며 들어 올림. 땅에 앉은 자리는 작가 동작대로 오른손으로 땅을 짚음.
이름: hs_<자리>_<무기>(앉은·선 고리) · hs_<자리>_<무기>_up(일어섬). 자리 = log · gnd · std.

  python3 tools/assets/forge/hearth.py <UAL1.glb> /tmp/hearth.glb
  godot --headless --path game -s res://tools/anim/hearth_moves.gd -- /tmp/hearth.glb      → assets/characters/hearth_moves.res
"""
import copy
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import glb  # noqa: E402
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402
import retarget as R  # noqa: E402
from build_assets import _add_tracks  # noqa: E402

UP = np.array([0.0, 1.0, 0.0])
KINDS = {"gs": "gs_idle", "staff": "l_idle", "bow": "h_idle"}

# 손 뼈 안의 무기 틀(CharacterModel._attach_sword·_attach_class_weapon이 붙인 값): 날(자루) 방향 = 열 Y, 폭 = 열 X, 원점
WEAPON = {
    "gs": ("r", (-0.005157, 0.256458, 0.966542), (-0.063549, 0.964517, -0.25626), (-0.038753, 0.04197, -0.091918)),
    "staff": ("r", (0.052456, -0.707067, 0.705199), (-0.036241, 0.704358, 0.708919), (-0.034279, 0.06793, 0.00468)),
    "bow": ("l", (0.005154, 0.256459, 0.966541), (0.063549, 0.964516, -0.256261), (-0.025599, 0.071694, 0.004)),
}


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def source(path, name):
    src = glb.GltfIn(path)
    i = [a["name"] for a in src.j["animations"]].index(name)
    t, rot, pos = R.retarget(src, M.base(), i)
    r, p = {}, {}
    for b in M._skel():
        r0, p0 = M._rest(b)
        r[b] = np.asarray(rot[b], float) if b in rot else np.repeat(r0[None], len(t), 0)
        p[b] = np.asarray(pos[b], float) if b in pos else np.repeat(p0[None], len(t), 0)
    c = M.Clip(t, r, p)
    n = int(round(t[-1] * M.FPS)) + 1
    grid = np.linspace(0.0, t[-1], n)
    c = M._resample(c, grid)
    c.times = grid
    return c


def frame(kind, along, wide):
    """무기의 자루 방향 along, 폭 방향 wide(모델 공간)일 때 손 방향 행렬(손 뼈 → 모델)."""
    _, a, w, _ = WEAPON[kind]
    A = M._frame(np.asarray(a, float)[None], np.asarray(w, float)[None])[0]
    B = M._frame(np.asarray(along, float)[None], np.asarray(wide, float)[None])[0]
    return B @ A.T


def wrist(kind, origin, along, wide):
    """무기 원점이 origin에 오게 하는 손목 자리."""
    return np.asarray(origin, float) - frame(kind, along, wide) @ np.asarray(WEAPON[kind][3], float)


def carry(c, kind, keys, pole, stuck=None):
    """무기 손을 짠다. keys = [(t, 원점, 자루 방향, 폭 방향, 무게)] — 사이는 부드럽게, 무게 0이면 원래 동작.
    stuck = (박힌 점까지의 길이, 떨어지는 때): 그때까지 땅에 닿은 점은 꼼짝하지 않고, 몸이 멀어져 팔이 모자라면 무기가 그 점을 축으로 몸 쪽으로 기운다."""
    side, a, w, _ = WEAPON[kind]
    al = [(k[0], tuple(unit(k[2]))) for k in keys]
    wd = [(k[0], tuple(unit(k[3]))) for k in keys]
    wt = [(k[0], k[4]) for k in keys]
    org = M._keys_curve(c.times, [(k[0], k[1]) for k in keys], 3)
    A = M._keys_curve(c.times, al, 3)
    W = M._keys_curve(c.times, wd, 3)
    if stuck is not None:
        org, A = _lean(c, kind, org, A, W, stuck)
    tgt = np.stack([wrist(kind, org[i], unit(A[i]), W[i]) for i in range(c.T)])
    wk = M._keys_curve(c.times, wt, 1)[:, 0]
    c = _ik_exact(c, side, tgt, wk, pole)
    hd, lo = f"hand_{side}", f"lowerarm_{side}"
    G, _ = M.fk(c)
    Gt = M._mat2q(np.stack([frame(kind, unit(A[i]), W[i]) for i in range(c.T)]))
    out = c.copy()
    out.rot[hd] = M.qslerp(c.rot[hd], M.qnorm(M.qmul(M.qinv(G[lo]), Gt)), wk)
    return out


def _lean(c, kind, org, A, W, stuck):
    far, until = stuck
    s = WEAPON[kind][0]
    _, P = M.fk(c)
    S = P[f"upperarm_{s}"]
    arm = np.linalg.norm(P[f"lowerarm_{s}"] - S, axis=1) + np.linalg.norm(P[f"hand_{s}"] - P[f"lowerarm_{s}"], axis=1)
    pin = org[0] + unit(A[0]) * far
    o2, a2 = org.copy(), A.copy()
    dd = np.zeros((c.T, 3))
    for i in range(c.T):
        if c.times[i] > until:
            break
        o, a = org[i].copy(), unit(A[i])
        for _ in range(12):
            d = wrist(kind, o, a, W[i]) - S[i]
            over = np.linalg.norm(d) - arm[i] * 0.985
            if over <= 0:
                break
            o = o - unit(d) * over
            a = unit(pin - o) * np.sign(far)
            o = pin - a * far
        dd[i] = o - org[i]
    n = int(np.searchsorted(c.times, until, "right"))
    ker = np.array([1, 2, 3, 2, 1]) / 9.0        # 팔이 다 펴지는 순간 꺾여 보이지 않게
    e = np.pad(dd[:n], ((2, 2), (0, 0)), mode="edge")
    dd[:n] = np.stack([np.convolve(e[:, k], ker, "valid") for k in range(3)], 1)
    for i in range(n):
        o2[i] = org[i] + dd[i]
        a2[i] = unit(pin - o2[i]) * np.sign(far)
        o2[i] = pin - a2[i] * far
    last, la = o2[n - 1] - org[n - 1], a2[n - 1] - unit(A[n - 1])
    for i in range(n, c.T):                       # 떨어진 뒤 0.25초에 걸쳐 원래 길로
        k = np.clip((c.times[i] - until) / 0.25, 0, 1)
        k = 1 - k * k * (3 - 2 * k)
        o2[i] = org[i] + last * k
        a2[i] = unit(unit(A[i]) + la * k)
    return o2, a2


def _ik_exact(c, side, tgt, wk, pole):
    """장면마다 손목 자리를 그대로 준다(열쇠 사이를 다시 부드럽게 하지 않음 — 박힌 검이 흔들리지 않게)."""
    keys = [(float(c.times[i]), tuple(tgt[i]), float(wk[i])) for i in range(c.T)]
    return M.reach(c, side, keys, pole, True)


def settle(c, idle, t0, t1):
    """t0~t1에 서기(idle) 첫 자세로 녹인다. 발은 들어 옮긴다."""
    k = np.clip((c.times - t0) / (t1 - t0), 0, 1)
    k = k * k * (3 - 2 * k)
    out = c.copy()
    for b in c.rot:
        out.rot[b] = M.qslerp(c.rot[b], np.repeat(idle.rot[b][:1], c.T, 0), k)
        out.pos[b] = c.pos[b] * (1 - k[:, None]) + idle.pos[b][:1] * k[:, None]
    _, Pc = M.fk(c)
    _, Pi = M.fk(idle)
    for n, s in enumerate(("r", "l")):
        a = t0 + (t1 - t0) * 0.5 * n
        b = a + (t1 - t0) * 0.5
        f = np.clip((c.times - a) / (b - a), 0, 1)
        e = f * f * (3 - 2 * f)
        i0 = int(np.argmin(np.abs(c.times - t0)))
        p0, p1 = Pc[f"foot_{s}"][i0], Pi[f"foot_{s}"][0]
        far = float(np.linalg.norm((p1 - p0)[[0, 2]]))
        q = p0[None] * (1 - e[:, None]) + p1[None] * e[:, None]
        q[:, 1] += min(0.09, 0.3 * far) * np.sin(np.pi * f)
        w = np.clip((c.times - t0 + 0.034) / 0.034, 0, 1)
        side = 1.0 if s == "l" else -1.0
        out = M._ik(out, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis",
                    [(float(c.times[i]), tuple(q[i]), float(w[i])) for i in range(c.T)], (0.2 * side, 0.0, 1.0), True)
    return out


def pad(c, length):
    """끝 자세로 length초까지 늘인다."""
    return c if c.length >= length else M.warp(c, [(0.0, 0.0), (c.length, c.length), (length, c.length)])


def press_knee(c, t0, t1, t2):
    """왼손: 왼 무릎 위를 짚고 있다가(t0~t1) 몸이 펴지면 놓는다(t2)."""
    _, P = M.fk(c)
    k = P["calf_l"] + np.array([0.02, 0.09, -0.07])
    f = [(0.0, 0.0), (t0, 1.0), (t1, 1.0), (t2, 0.0), (c.length, 0.0)]
    w = M._keys_curve(c.times, f, 1)[:, 0]
    return M.reach(c, "l", [(float(c.times[i]), tuple(k[i]), float(w[i])) for i in range(c.T)], (1.0, 0.1, -0.5), False)


# ------------------------------------------------------------------ 자리마다 무기를 짚은 모양

# 대검: 원점(자루 가운데)·날 방향. 날 끝은 원점에서 1.62m → 땅속으로 25~30cm 박힘
GS = {
    "log": ((-0.31, 1.0, 0.16), (-0.05, -0.80, 0.60)),
    "gnd": ((-0.36, 1.0, 0.08), (-0.10, -0.80, 0.60)),
    "std": ((-0.24, 1.06, 0.30), (0.05, -0.84, 0.54)),
}
GS_WIDE = (0.35, 0.55, 0.75)     # 날 폭이 서는 쪽 = 손가락 쪽: 손등이 바깥 위
# 지팡이: 아래 끝이 원점에서 0.62m → 원점 높이 0.6이면 땅을 짚음. 앉아선 높은 데를 못 쥐므로 조금 기울임
STAFF = {
    "log": ((-0.34, 0.60, 0.10), (-0.04, 0.985, -0.12)),
    "gnd": ((-0.44, 0.60, 0.02), (-0.06, 0.985, -0.10)),
}
STAFF_WIDE = (0.55, 0.0, 0.83)
# 활: 왼 무릎 바깥에 줌통을 얹고 활대를 앞뒤로 눕힘(자리는 무릎에서)
BOW_AT = np.array([0.15, 0.15, -0.12])
BOW = ((0.12, 0.50, 0.86), (0.35, -0.82, 0.45))


# 통나무에서는 일어나며 앞으로 15cm 나와 선다(종아리가 통나무에 묻히지 않게). 동작의 원점 = 다 선 자리이므로 앉은 몸은 그만큼 뒤에 있다
STEP = {"log": 0.15, "gnd": 0.0, "std": 0.0}


def shift(c, z):
    """몸 전체(뿌리 빼고)를 앞(+)뒤(-)로 옮김."""
    return M.move(c, "pelvis", [(0.0, (0.0, 0.0, z)), (c.length, (0.0, 0.0, z))])


def idle_weapon(kind):
    """서기 동작에서 무기 원점·방향(모델 공간)."""
    c = M.load(KINDS[kind])
    side, a, w, o = WEAPON[kind]
    G, P = M.fk(c)
    q = G[f"hand_{side}"][:1]
    f = lambda v: M.qrot(q, np.asarray(v, float)[None])[0]
    return P[f"hand_{side}"][0] + f(o), f(a), f(w)


def grips(c, kind):
    side = WEAPON[kind][0]
    return M.copy_fingers(c, side, M.load(KINDS[kind]), 0.0)


def sit_loop(seat, kind):
    base = {"log": "sit_idle", "gnd": "sit_ground", "std": KINDS[kind]}[seat]
    c = M.load(base)
    if seat == "log":
        c = M.turn_spread(c, ["spine_01", "spine_02", "spine_03"], [(0.0, (9.0, 0.0, 0.0)), (c.length, (9.0, 0.0, 0.0))])
    return dress(c, seat, kind)


def dress(c, seat, kind):
    c = grips(c, kind)
    end = c.length
    if kind == "gs":
        o, a = GS[seat]
        return carry(c, kind, [(0.0, o, a, GS_WIDE, 1.0), (end, o, a, GS_WIDE, 1.0)], (-1.0, -0.35, -0.5))
    if seat == "std":                             # 지팡이와 활은 서기 동작 그대로 쥐고 선다
        return c
    if kind == "staff":
        o, a = STAFF[seat]
        return carry(c, kind, [(0.0, o, a, STAFF_WIDE, 1.0), (end, o, a, STAFF_WIDE, 1.0)], (-1.0, -0.8, -0.3))
    # 활: 왼 무릎 위에 줌통을 얹고 활대를 비스듬히 눕힘
    _, P = M.fk(c)
    k = P["calf_l"][0] + BOW_AT
    a, w = BOW
    return carry(c, kind, [(0.0, tuple(k), a, w, 1.0), (end, tuple(k), a, w, 1.0)], (1.0, -0.3, -0.6))


def rise(seat, kind, ual):
    """일어섬. 돌려주는 값 = (동작, 무기가 땅에서 떨어지는 때)."""
    idle = shift(M.load(KINDS[kind]), STEP[seat])
    lean = ["spine_01", "spine_02", "spine_03"]
    if seat == "log":      # 원본 1.03초 → 1.75초: 기대기 0.55 · 힘주기 · 서기
        c = M.warp(ual["Sitting_Exit"], [(0.0, 0.0), (0.3, 0.06), (0.75, 0.36), (1.15, 0.55), (1.6, 0.80), (1.75, 0.86)])
        c = M.turn_spread(c, lean, [(0.0, (9.0, 0.0, 0.0)), (0.75, (13.0, 0.0, 0.0)), (1.2, (8.0, 0.0, 0.0)), (1.7, (0.0, 0.0, 0.0))])
        up = 1.7
    elif seat == "gnd":    # 원본 2.17초 → 발을 당기고 · 땅을 짚고 · 무릎 세워 섬
        c = M.warp(ual["GroundSit_Exit"], [(0.0, 0.0), (0.45, 0.42), (0.9, 0.80), (1.35, 1.12), (1.75, 1.40), (2.1, 1.66)])
        up = 2.05
    else:
        c = M.hold(idle, 0.0, 0.5)
        up = 0.45
    if seat != "std":
        c = M.turn(c, "Head", [(0.0, (0.0, 0.0, 0.0)), (0.3, (-16.0, 0.0, 0.0)), (0.7, (-6.0, 0.0, 0.0)), (up, (0.0, 0.0, 0.0))])
    pull = up + (0.12 if kind == "gs" else 0.05)
    total = {"gs": pull + 1.05, "staff": pull + 0.95, "bow": up + 0.75}[kind]
    c = pad(c, total)
    c = settle(c, idle, up - 0.1, total - 0.12)
    c = grips(c, kind)
    if seat == "log":
        c = press_knee(c, 0.4, 1.15, 1.55) if kind != "bow" else c
    elif seat == "gnd" and kind != "bow":
        c = press_knee(c, 0.75, 1.55, 1.95)
    io, ia, iw = idle_weapon(kind)
    io = io + np.array([0.0, 0.0, STEP[seat]])
    if kind == "gs":
        o, a = (np.array(v) for v in GS[seat])
        a = unit(a)
        deep = (1.62 * -a[1] - o[1]) / -a[1]     # 박힌 길이(날 방향)
        # 뽑기: 무릎을 살짝 낮춰 힘을 모으고(0.12초) 날 방향 그대로 뒤로 당겨 빼고(0.22초) 앞으로 넘겨 쥔다
        _, P = M.fk(c)
        feet = {s: P[f"foot_{s}"].copy() for s in ("l", "r")}
        c = M.move(c, "pelvis", [(0.0, (0, 0, 0)), (pull - 0.22, (0, 0, 0)), (pull, (0, -0.075, 0.03)), (pull + 0.22, (0, -0.02, -0.05)), (pull + 0.6, (0, 0, 0))])
        c = _stand_feet(c, feet, pull - 0.25, pull + 0.65)
        c = M.turn_spread(c, lean, [(0.0, (0, 0, 0)), (pull - 0.22, (0, 0, 0)), (pull, (9, 10, 0)), (pull + 0.22, (-6, -20, 0)), (pull + 0.65, (0, 0, 0))])
        free = o - a * (deep + 0.05)
        lift = o - a * (deep + 0.12) + np.array([0.02, 0.06, 0.0])
        c = carry(c, kind, [
            (0.0, o, a, GS_WIDE, 1.0), (pull, o, a, GS_WIDE, 1.0), (pull + 0.20, free, a, GS_WIDE, 1.0),
            (pull + 0.38, lift, unit(a + np.array([0.05, 0.42, 0.25])), GS_WIDE, 1.0),
            (pull + 0.78, io, ia, iw, 1.0), (total, io, ia, iw, 1.0)], (-1.0, -0.35, -0.5), (o[1] / -a[1], pull))
        return c, pull + 0.17
    if kind == "staff":
        hi = np.array([-0.36, 1.16, 0.30 + STEP[seat]])       # 등불을 높이 들어 앞을 비춘다
        up_a, top = (-0.03, 0.995, 0.05), (0.06, 0.97, 0.22)
        if seat == "std":
            c = carry(c, kind, [(0.0, io, ia, iw, 1.0), (pull - 0.1, io - np.array([0.0, 0.04, 0.0]), ia, iw, 1.0), (pull + 0.32, hi, top, STAFF_WIDE, 1.0),
                                (pull + 0.52, hi, top, STAFF_WIDE, 1.0), (total - 0.05, io, ia, iw, 1.0), (total, io, ia, iw, 1.0)], (-1.0, -0.8, -0.3))
            return c, pull
        o, a = (np.array(v) for v in STAFF[seat])
        off = up * 0.62                           # 짚고 버티다 몸이 반쯤 서면 지팡이 끝이 땅에서 떨어진다
        c = carry(c, kind, [
            (0.0, o, a, STAFF_WIDE, 1.0), (off, o, a, STAFF_WIDE, 1.0), (up, o + np.array([0.0, 0.32, 0.10]), up_a, STAFF_WIDE, 1.0),
            (up + 0.30, hi, top, STAFF_WIDE, 1.0), (up + 0.45, hi, top, STAFF_WIDE, 1.0),
            (total - 0.05, io, ia, iw, 1.0), (total, io, ia, iw, 1.0)], (-1.0, -0.8, -0.3), (-0.62, off))
        return c, off
    if seat != "std":
        _, P = M.fk(c)
        k = P["calf_l"][0] + BOW_AT
        a, w = BOW
        mid = (0.34, 0.86, 0.22)
        c = carry(c, kind, [(0.0, tuple(k), a, w, 1.0), (up * 0.45, tuple(k + np.array([0.02, 0.03, 0.02])), a, w, 1.0),
                            (up * 0.9, mid, (0.15, 0.85, 0.5), (0.2, -0.5, 0.85), 1.0), (total - 0.1, io, ia, iw, 1.0), (total, io, ia, iw, 1.0)], (1.0, -0.3, -0.6))
    return c, up


def _stand_feet(c, feet, t0, t1):
    """골반을 낮추는 동안 발은 제자리(원래 동작의 발 자리로 다시 디딤)."""
    for s in ("l", "r"):
        q = feet[s]
        side = 1.0 if s == "l" else -1.0
        w = M._keys_curve(c.times, [(0.0, 0.0), (t0, 0.0), (t0 + 0.03, 1.0), (t1 - 0.03, 1.0), (t1, 0.0), (c.length, 0.0)], 1)[:, 0]
        c = M._ik(c, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis",
                  [(float(c.times[i]), tuple(q[i]), float(w[i])) for i in range(c.T)], (0.2 * side, 0.0, 1.0), True)
    return c


def report(name, c, kind, free):
    """숫자로 보기: 짚은 점이 흔들리나 · 무기가 얼마나 기우나 · 손목 · 발 미끄러짐."""
    side, a, _, o = WEAPON[kind]
    G, P = M.fk(c)
    q = G[f"hand_{side}"]
    org = P[f"hand_{side}"] + M.qrot(q, np.repeat(np.asarray(o, float)[None], c.T, 0))
    d = M.qrot(q, np.repeat(np.asarray(a, float)[None], c.T, 0))
    still = c.times <= (free - 0.18 if kind == "gs" else free - 0.03)
    org = org + d * {"gs": org[0][1] / max(-d[0][1], 0.1), "staff": -0.62, "bow": 0.0}[kind]      # 땅에 닿은 점
    drift = float(np.linalg.norm(org[still] - org[0], axis=1).max()) if still.any() and kind != "bow" else 0.0
    turn = float(np.degrees(np.arccos(np.clip((d[still] * d[0]).sum(1), -1, 1))).max()) if still.any() and kind != "bow" else 0.0
    fore = P[f"hand_{side}"] - P[f"lowerarm_{side}"]
    mid = M.qrot(q, np.repeat(np.array([[0.0, 1.0, 0.0]]), c.T, 0))
    bend = np.degrees(np.arccos(np.clip((fore / np.linalg.norm(fore, axis=1, keepdims=True) * mid).sum(1), -1, 1)))
    slide = 0.0
    for s in ("l", "r"):
        f = P[f"foot_{s}"]
        v = np.hypot(np.diff(f[:, 0]), np.diff(f[:, 2])) * M.FPS
        g = f[1:, 1] < 0.12
        slide = max(slide, float(np.percentile(v[g], 95)) if g.any() else 0.0)
    print(f"  {name:16s} {c.length:.2f}초 · 짚은 무기 흔들림 {drift * 100:4.1f}cm {turn:4.1f}° · 손목 꺾임 {bend.min():3.0f}~{bend.max():3.0f}° · 발 {slide:.2f}m/s · 무기 떼는 때 {free:.2f}")


def main():
    src, out_path = sys.argv[1], sys.argv[2]
    ual = {n: source(src, n) for n in ("Sitting_Exit", "GroundSit_Exit")}
    clips = {}
    for seat in ("log", "gnd", "std"):
        for kind in KINDS:
            n = f"hs_{seat}_{kind}"
            clips[n] = sit_loop(seat, kind)
            clips[n + "_up"], free = rise(seat, kind, ual)
            report(n, clips[n], kind, 99.0)
            report(n + "_up", clips[n + "_up"], kind, free)
            for k in (n, n + "_up"):
                clips[k] = shift(clips[k], -STEP[seat])
    g = M.base()
    o = glb.GlbOut()
    o.j = copy.deepcopy(g.j)
    o.blob = bytearray(g.bin)
    o.j["animations"] = []
    nodes = {n["name"]: i for i, n in enumerate(o.j["nodes"])}
    for n, c in clips.items():
        _add_tracks(o, nodes, n, c.times, {b: v.astype(np.float32) for b, v in c.rot.items()}, {"pelvis": c.pos["pelvis"].astype(np.float32)})
    o.write(out_path)


if __name__ == "__main__":
    main()
