"""모닥불가(HearthStage)에서 무기를 짚고 일어서는 동작(g1.3.400 → 403에서 팔을 다시 짬).

원본 = Quaternius Universal Animation Library 1(CC0)의 Sitting_Exit(걸터앉았다 일어섬)·GroundSit_Exit(땅을 짚고 일어섬)·
PickUp_Kneeling(한 무릎에서 일어섬). 몸·다리는 작가 동작이고, 무기가 가는 길을 먼저 정한 뒤 두 팔을 arm_solve가 관절 범위 안에서 푼다.
- 대검: 앞땅에 곧게 박힌 검의 자루를 두 손으로 쥐고(엄지가 위) 앉아 있다 → 눌러 짚으며 일어섬 → 무릎을 낮춰 힘을 모아 위로 뽑음
  → 날을 앞으로 눕히며 오른손, 왼손 차례로 바로 쥐고 겨눔. 검은 뽑힐 때까지 꼼짝하지 않는다.
- 등불 지팡이: 한 무릎을 꿇고 두 손으로 지팡이를 짚고 고개를 숙임 → 짚고 일어섬 → 두 손으로 등불을 높이 들었다가 땅을 내려찍음 → 서기.
- 활: 왼손의 활은 늘 몸 왼쪽 바깥에 있다. 땅에 앉은 자리는 오른손으로 땅을 짚고 일어섬.
이름: hs_<자리>_<무기>(머무는 고리) · hs_<자리>_<무기>_up(일어섬). 자리 = log 통나무 · gnd 땅바닥(활만) · knl 한 무릎.
무기가 손에 붙어 있지 않은 동안의 길은 <out>.json에 적고 hearth_moves.gd가 동작의 meta "rod"로 넣는다(CharacterModel이 그대로 그림).

  python3 tools/assets/forge/hearth.py <UAL1.glb> /tmp/hearth.glb
  godot --headless --path game -s res://tools/anim/hearth_moves.gd -- /tmp/hearth.glb      → assets/characters/hearth_moves.res
"""
import copy
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import arm_solve as A  # noqa: E402
import glb  # noqa: E402
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402
import retarget as R  # noqa: E402
from arm_solve import unit  # noqa: E402
from build_assets import _add_tracks  # noqa: E402

KINDS = {"gs": "gs_idle", "staff": "l_idle", "bow": "h_idle"}
SEATS = [("log", "gs"), ("log", "staff"), ("log", "bow"), ("gnd", "bow"), ("knl", "gs"), ("knl", "staff"), ("knl", "bow")]
STEP = {"log": 0.15, "gnd": 0.0, "knl": 0.0}     # 통나무에서는 일어나며 앞으로 15cm 나와 선다. 동작의 원점 = 다 선 자리
SPINE = ["spine_01", "spine_02", "spine_03"]
ROD = {"gs": (-0.345, 1.62), "staff": (-0.62, 1.30), "bow": (-0.856, 0.856)}   # 무기 원점에서 양 끝까지
ATTACH = {"gs": 0.1, "staff": 0.0, "bow": 0.0}   # 손에 붙은 무기에서 손바닥이 지나는 자리(원점에서 방향 쪽으로)
FINGERS = {"r": ("gs_idle", "gs"), "l": ("h_idle", "bow")}

# 손 뼈 안의 무기 틀(CharacterModel._attach_sword·_attach_class_weapon이 붙인 값): 날(자루) 방향 = 열 Y, 폭 = 열 X, 원점
WEAPON = {
    "gs": ("r", (-0.005157, 0.256458, 0.966542), (-0.063549, 0.964517, -0.25626), (-0.038753, 0.04197, -0.091918)),
    "staff": ("r", (-0.021429, 0.497355, 0.867282), (-0.060049, 0.865275, -0.497688), (-0.029101, 0.094668, -0.008974)),
    "bow": ("l", (0.005154, 0.256459, 0.966541), (0.063549, 0.964516, -0.256261), (0.029101, 0.094667, -0.008974)),
}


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


def sway(c, rod, foot, much, keys):
    """땅에 짚은 무기는 땅에 닿은 끝(원점에서 foot)을 축으로 몸이 가는 쪽을 따라 기운다 — 허공에 못 박힌 것처럼 서 있지 않게.
    much = 가슴이 움직인 몫 가운데 따라가는 비율 · keys = 짚고 있는 동안 1 [(t, w)]"""
    org, ax, wd = rod
    _, P = M.fk(c)
    d = P["spine_03"] - P["spine_03"].mean(0) if keys is None else P["spine_03"] - P["spine_03"][0]
    w = much * (np.ones(c.T) if keys is None else curve(c, keys))
    d = np.stack([A._soft(d[:, i], 5) * w for i in range(3)], 1) * [1.0, 0.0, 1.0]
    f = org + ax * foot
    r = np.linalg.norm(ax[0] * foot) * 1.7                       # 손이 쥐는 높이쯤
    s = np.sign(foot)
    new = unit(ax * r - s * d)                                   # 발끝에서 손 쪽으로 d만큼 넘어간다
    return f - new * foot, new, unit(wd - (wd * new).sum(1, keepdims=True) * new)


def idle_weapon(kind):
    """서기 동작에서 무기 원점·방향(모델 공간)."""
    c = M.load(KINDS[kind])
    side, a, w, o = WEAPON[kind]
    G, P = M.fk(c)
    q = G[f"hand_{side}"][:1]
    f = lambda v: M.qrot(q, np.asarray(v, float)[None])[0]
    return P[f"hand_{side}"][0] + f(o), f(a), f(w)


def shift(c, z):
    """몸 전체(뿌리 빼고)를 앞(+)뒤(-)로 옮김."""
    return M.move(c, "pelvis", [(0.0, (0.0, 0.0, z)), (c.length, (0.0, 0.0, z))])


def curve(c, keys):
    return M._keys_curve(c.times, keys, 1)[:, 0]


def rod_path(c, keys):
    """무기 길: keys = [(t, 원점, 방향, 폭 방향)] → 원점(T,3)·방향(T,3)·폭(T,3). 방향은 사이를 회전으로 잇는다."""
    org = M._keys_curve(c.times, [(k[0], tuple(k[1])) for k in keys], 3)
    qs = [M._mat2q(M._frame(np.asarray(k[2], float)[None], np.asarray(k[3], float)[None]))[0] for k in keys]
    for i in range(1, len(qs)):
        qs[i] = qs[i] * (1.0 if float(qs[i] @ qs[i - 1]) >= 0 else -1.0)
    q = np.zeros((c.T, 4))
    for i, t in enumerate(c.times):
        j = int(np.clip(np.searchsorted([k[0] for k in keys], t, "right") - 1, 0, len(keys) - 2))
        f = np.clip((t - keys[j][0]) / max(keys[j + 1][0] - keys[j][0], 1e-6), 0, 1)
        q[i] = M.qslerp(qs[j][None], qs[j + 1][None], np.array([f * f * (3 - 2 * f)]))[0]
    f = lambda v: M.qrot(q, np.repeat(np.array([v], float), c.T, 0))
    # M._frame의 열 차례를 몰라도 되게: 첫 열쇠의 틀에서 거꾸로 잰다
    B = M._frame(np.asarray(keys[0][2], float)[None], np.asarray(keys[0][3], float)[None])[0]
    return org, f(B.T @ unit(keys[0][2])), f(B.T @ unit(_square(keys[0][3], keys[0][2])))


def _square(w, a):
    a = unit(a)
    w = np.asarray(w, float)
    return w - a * float(w @ a)


ELBOW = {"r": (-0.75, -1.0, -0.35), "l": (0.75, -1.0, -0.35)}


def fingers(c, side):
    return M.copy_fingers(c, side, M.load(FINGERS[side][0]), 0.0)


def hands(c, side, rod, slide, weight, thumb=1.0, fix=None, kind="", stuck=None):
    """막대 rod를 side 손으로: slide = 쥐는 자리 [(t, s)] · weight [(t, w)] · fix = 무기가 손에 붙는 정도 [(t, w)].
    stuck = 막대가 주먹 구멍(0)에서 게임이 무기를 붙이는 자리(1)로 옮겨 가는 정도 [(t, w)] — 없으면 fix와 같다."""
    org, ax, wd = rod
    s = curve(c, slide)
    F = None if fix is None else np.stack([frame(kind, ax[i], wd[i]) for i in range(c.T)])
    palm = None
    if kind:
        _, a, _, o = WEAPON[kind]
        g = curve(c, stuck or fix)[:, None]
        palm = A.HOLE[side] * (1 - g) + (np.array(o) + np.array(a) * ATTACH[kind]) * g
    return A.hold(c, side, org + ax * s[:, None], ax, np.full(c.T, thumb), curve(c, weight), ELBOW[side], F, None if fix is None else curve(c, fix), palm)


def mix(a, b, w, side):
    """팔 하나를 두 동작 사이에서 섞는다(쥐는 손 바꾸기)."""
    out = a.copy()
    for n in ("clavicle", "upperarm", "lowerarm", "hand"):
        k = f"{n}_{side}"
        out.rot[k] = M.qslerp(a.rot[k], b.rot[k], w)
    return out


def on_knee(c, side, knee, weight):
    """빈손을 무릎에 얹는다(무릎 바로 위를 가로지르는 막대를 쥔 것으로 푼다)."""
    _, P = M.fk(c)
    p = P[f"calf_{knee}"] + np.array([0.0, 0.075, -0.05])
    x = -1.0 if side == "l" else 1.0
    return A.hold(c, side, p, np.repeat(np.array([[x, 0.0, 0.25]]), c.T, 0), np.ones(c.T), curve(c, weight), ELBOW[side])[0]


def kneel_fix(c, k):
    """PickUp_Kneeling은 땅에 손을 뻗느라 깊이 숙인다 → 윗몸을 세운다. k = [(t, 도)]"""
    return M.turn_spread(c, SPINE, [(t, (d, 0.0, 0.0)) for t, d in k])


# 대검: 원점(자루 가운데)·날 방향·폭. 날 끝은 원점에서 1.62m
PLANT = {
    "log": ((-0.14, 1.13, 0.38), (0.01, -0.995, 0.06), (1.0, 0.0, 0.0)),
    "knl": ((-0.16, 1.10, 0.43), (0.01, -0.995, 0.08), (1.0, 0.0, 0.0)),
}
# 등불 지팡이: 아래 끝이 원점에서 0.62m
STAND = {
    "log": ((-0.18, 0.62, 0.31), (0.0, 1.0, -0.02), (1.0, 0.0, 0.0)),
    "knl": ((-0.19, 0.62, 0.51), (0.0, 1.0, -0.02), (1.0, 0.0, 0.0)),
}
# 활: 몸 왼쪽 바깥
REST = {
    "log": ((0.44, 0.78, 0.16), (0.10, 0.80, 0.60), (0.3, -0.6, 0.75)),
    "gnd": ((0.44, 0.55, -0.05), (0.16, 0.55, 0.82), (0.3, -0.8, 0.5)),
    "knl": ((0.44, 0.88, 0.20), (0.05, 0.98, 0.18), (0.2, -0.2, 0.95)),
}


def base(seat, kind, ual, loop):
    """몸: 앉은 고리 또는 일어서는 동작(서기로 가라앉히기 전). 돌려주는 값 = (동작, 다 선 때)."""
    bow = kind == "bow"
    if seat == "log":
        lean = 12.0 if bow else 24.0
        if loop:
            c = M.load("sit_idle")
            c = M.turn_spread(c, SPINE, [(0.0, (lean, 0.0, 0.0)), (c.length, (lean, 0.0, 0.0))])
            return M.turn(c, "Head", [(0.0, (-lean * 0.5, 0.0, 0.0)), (c.length, (-lean * 0.5, 0.0, 0.0))]), 0.0
        c = M.warp(ual["Sitting_Exit"], [(0.0, 0.0), (0.35, 0.06), (0.75, 0.32), (1.15, 0.55), (1.6, 0.80), (1.75, 0.86)])
        c = M.turn_spread(c, SPINE, [(0.0, (lean, 0.0, 0.0)), (0.75, (lean * 0.7, 0.0, 0.0)), (1.2, (6.0, 0.0, 0.0)), (1.7, (0.0, 0.0, 0.0))])
        return M.turn(c, "Head", [(0.0, (-lean * 0.5, 0.0, 0.0)), (0.35, (-lean * 0.9, 0.0, 0.0)), (0.9, (-14.0, 0.0, 0.0)), (1.7, (0.0, 0.0, 0.0))]), 1.7
    if seat == "gnd":
        if loop:
            return M.load("sit_ground"), 0.0
        return M.warp(ual["GroundSit_Exit"], [(0.0, 0.0), (0.45, 0.42), (0.9, 0.80), (1.35, 1.12), (1.75, 1.40), (2.1, 1.66)]), 2.05
    k = ual["PickUp_Kneeling"]
    if loop:
        c = M.hold(k, 1.02, 3.0)
        n = c.length
        c = kneel_fix(c, [(0.0, -46.0), (n * 0.5, -48.0), (n, -46.0)])      # 숨
        return M.turn(c, "Head", [(0.0, (24.0, 0.0, 0.0)), (n, (24.0, 0.0, 0.0))]), 0.0
    c = M.warp(k, [(0.0, 1.02), (0.45, 1.05), (0.95, 1.22), (1.3, 1.40), (1.6, 1.62), (1.75, 1.75)])
    c = kneel_fix(c, [(0.0, -46.0), (0.45, -46.0), (0.95, -40.0), (1.3, -22.0), (1.6, -5.0), (1.75, 0.0)])
    return M.turn(c, "Head", [(0.0, (24.0, 0.0, 0.0)), (0.4, (-14.0, 0.0, 0.0)), (1.0, (-8.0, 0.0, 0.0)), (1.6, (0.0, 0.0, 0.0))]), 1.6


def loop_clip(seat, kind):
    c, _ = base(seat, kind, UAL, True)
    n = c.length
    on = [(0.0, 1.0), (n, 1.0)]
    if kind == "bow":
        rod = rod_path(c, [(0.0, *REST[seat]), (n, *REST[seat])])
        c, a = hands(fingers(c, "l"), "l", rod, [(0.0, 0.0), (n, 0.0)], on)
        if seat != "gnd":
            c = on_knee(c, "r", "r" if seat == "log" else "l", on)
        return c, None, 0.0, [("l", a)], bow_rod(c)
    P = (PLANT if kind == "gs" else STAND)[seat]
    rod = rod_path(c, [(0.0, *P), (n, *P)])
    rod = sway(c, rod, 1.4 if kind == "gs" else -0.62, 0.25 if kind == "gs" else 1.0, None)
    c = fingers(fingers(c, "l"), "r")
    s = GRIP.get(f"{seat}_{kind}", GRIP[kind])
    th = -1.0 if kind == "gs" else 1.0
    c, a = hands(c, "r", rod, [(0.0, s[0]), (n, s[0])], on, th)
    c, b = hands(c, "l", rod, [(0.0, s[1]), (n, s[1])], on, th)
    return c, rod, 99.0, [("r", a), ("l", b)], rod


GRIP = {"gs": (0.07, -0.08), "staff": (0.40, 0.22), "knl_staff": (0.24, 0.06)}     # 오른손·왼손이 쥐는 자리(무릎 꿇으면 어깨가 낮아 더 아래)


def bow_rod(c):
    """왼손에 붙은 활의 길(재는 데 씀)."""
    G, P = M.fk(c)
    _, a, w, o = WEAPON["bow"]
    f = lambda v: M.qrot(G["hand_l"], np.repeat(np.array([v], float), c.T, 0))
    return P["hand_l"] + f(o), f(a), f(w)


def rise(seat, kind):
    z = STEP[seat]
    idle = shift(M.load(KINDS[kind]), z)
    c, up = base(seat, kind, UAL, False)
    total = up + {"gs": 1.75, "staff": 2.15, "bow": 0.8}[kind]
    c = settle(pad(c, total), idle, up - 0.1, up + (0.4 if kind != "bow" else 0.65))
    io, ia, iw = idle_weapon(kind)
    io = io + np.array([0.0, 0.0, z])
    one = [(0.0, 1.0), (total - 0.3, 1.0), (total - 0.03, 0.0), (total, 0.0)]
    if kind == "bow":
        o, a, w = (np.array(v) for v in REST[seat])
        high = 0.45 if seat == "gnd" else 0.25
        # 일어서는 동안 활 든 손은 어깨 아래 바깥·조금 앞에 둔다(숙인 몸 뒤로 팔이 젖혀지지 않게)
        sh = M.fk(c)[1]["upperarm_l"]
        by = lambda t, off: sh[int(np.argmin(np.abs(c.times - t)))] + np.array(off)
        rod = rod_path(c, [(0.0, o, a, w), (high, o + np.array([0.02, 0.02, 0.02]), a, w),
                           (up * 0.55, by(up * 0.55, (0.25, -0.30, 0.24)), (0.12, 0.72, 0.66), w), (up * 0.8, by(up * 0.8, (0.28, -0.34, 0.16)), (0.08, 0.72, 0.66), w), (up, by(up, (0.22, -0.38, 0.12)), (0.06, 0.75, 0.6), w),
                           (up + 0.35, io + np.array([0.05, -0.02, 0.0]), ia, iw), (total, io, ia, iw)])
        # 다 서면 곧 서기 자세의 팔로 넘긴다(위팔이 덜 돌아가 소매가 벌어지지 않게)
        one = [(0.0, 1.0), (up - 0.15, 1.0), (up + 0.25, 0.0), (total, 0.0)]
        c, m = hands(fingers(c, "l"), "l", rod, [(0.0, 0.0), (total, 0.0)], one)
        if seat != "gnd":
            c = on_knee(c, "r", "r" if seat == "log" else "l", [(0.0, 1.0), (0.75, 1.0), (1.25, 0.0), (total, 0.0)])
        return c, None, 0.0, [("l", m)], bow_rod(c), {}
    c = fingers(fingers(c, "l"), "r")
    sr, sl = GRIP.get(f"{seat}_{kind}", GRIP[kind])
    if kind == "gs":
        o, a, w = (np.array(v) for v in PLANT[seat])
        a = unit(a)
        deep = 1.62 + o[1] / a[1]                        # 박힌 길이
        dip, out = up + 0.42, up + 0.74                  # 힘 모으기 · 날 끝이 땅에서 나오는 때
        c = heave(c, [(up - 0.35, 0.0, 0.0, 0.0), (up + 0.1, 0.0, 12.0, -0.05), (dip, -0.09, 21.0, -0.14), (out, 0.0, -2.0, -0.08), (out + 0.35, -0.03, 3.0, -0.03), (total - 0.25, 0.0, 0.0, 0.0)])
        top = o - a * (deep + 0.03)
        rod = rod_path(c, [
            (0.0, o, a, w), (dip, o, a, w), (out, top, a, w),
            (out + 0.28, (-0.33, 1.18, 0.31 + z), (0.05, -0.62, 0.78), (0.8, 0.45, 0.35)),
            (out + 0.55, (-0.33, 1.04, 0.24 + z), (0.05, 0.35, 0.93), (0.45, -0.75, 0.45)), (total - 0.12, io, ia, iw), (total, io, ia, iw)])
        rod = sway(c, rod, 1.4, 0.12, [(0.0, 0.0), (0.4, 1.0), (up, 1.0), (dip, 0.0), (total, 0.0)])
        r0, m0 = hands(c, "r", rod, [(0.0, sr), (total, sr)], [(0.0, 1.0), (total, 1.0)], -1.0)
        r1, m1 = hands(c, "r", rod, [(0.0, 0.1), (total, 0.1)], [(0.0, 1.0), (total, 1.0)], 1.0, None, "gs", [(0.0, 1.0), (total, 1.0)])
        k = curve(c, [(0.0, 0.0), (out - 0.02, 0.0), (out + 0.26, 1.0), (total, 1.0)])
        d = mix(r0, r1, k, "r")
        # 바로 쥔 뒤에는 검이 손을 따라 돈다: 뽑혀 나오는 동안 날의 폭을 그 손에 맞게 돌려 둔다
        G, _ = M.fk(r1)
        wh = M.qrot(G["hand_r"], np.repeat(np.array([WEAPON["gs"][2]], float), c.T, 0))
        rod = (rod[0], rod[1], roll(rod[1], rod[2], wh, curve(c, [(0.0, 0.0), (out - 0.02, 0.0), (out + 0.30, 1.0), (total, 1.0)])))
        e, m2 = hands(d, "l", rod, [(0.0, sl), (total, sl)], [(0.0, 1.0), (out + 0.10, 1.0), (out + 0.50, 0.0), (total, 0.0)], -1.0)
        return back_to(e, c, one), rod, out + 0.32, [("r", pick(m0, m1, k)), ("l", m2)], rod, {"pull": out - 0.12}
    o, a, w = (np.array(v) for v in STAND[seat])
    lift, top, slam = up + 0.30, up + 0.72, up + 1.12
    hit = np.array([-0.12, 0.62, 0.38 + z])
    c = heave(c, [(up + 0.05, 0.0, 0.0, 0.0), (lift, -0.05, 7.0, 0.0), (top, 0.0, -7.0, 0.0), (slam - 0.16, 0.0, -8.0, 0.0), (slam + 0.03, -0.11, 14.0, 0.0),
                  (slam + 0.40, -0.09, 11.0, 0.0), (total - 0.2, 0.0, 0.0, 0.0)])
    c = M.turn(c, "Head", [(0.0, (0.0, 0.0, 0.0)), (lift, (0.0, 0.0, 0.0)), (top, (-14.0, 0.0, 0.0)), (slam - 0.16, (-14.0, 0.0, 0.0)), (slam + 0.05, (-10.0, 0.0, 0.0)), (total - 0.2, (0.0, 0.0, 0.0))])
    hi = np.array([-0.05, 1.30, 0.39 + z])
    rod = rod_path(c, [(0.0, o, a, w), (lift - 0.05, o, a, w), (top, hi, (0.03, 0.985, 0.17), w), (slam - 0.16, hi + np.array([0.0, 0.03, -0.02]), (0.03, 0.99, 0.12), w),
                       (slam, hit, (0.0, 1.0, 0.03), w), (slam + 0.42, hit, (0.0, 1.0, 0.03), w), (total - 0.12, io, ia, iw), (total, io, ia, iw)])
    rod = sway(c, rod, -0.62, 0.32, [(0.0, 0.0), (0.4, 1.0), (up, 1.0), (lift, 0.0), (total, 0.0)])
    c0 = c
    c, m0 = hands(c, "r", rod, [(0.0, sr), (0.35, sr), (0.75, 0.62), (1.2, 0.64), (lift, 0.64), (top, 0.14), (slam - 0.16, 0.14), (slam, 0.46), (slam + 0.42, 0.46), (total - 0.12, 0.0), (total, 0.0)], [(0.0, 1.0), (total, 1.0)], 1.0,
                  [(0.0, 0.0), (slam + 0.6, 0.0), (total - 0.12, 1.0), (total, 1.0)], "staff")
    c, m1 = hands(c, "l", rod, [(0.0, sl), (0.65, sl), (1.0, 0.44), (1.35, 0.48), (lift, 0.48), (top, -0.12), (slam - 0.16, -0.12), (slam, 0.30), (total, 0.30)],
                  [(0.0, 1.0), (slam + 0.38, 1.0), (slam + 0.72, 0.0), (total, 0.0)], 1.0)
    return back_to(c, c0, [(0.0, 1.0), (total - 0.10, 1.0), (total - 0.02, 0.0), (total, 0.0)]), rod, total - 0.11, [("r", m0), ("l", m1)], rod, {"slam": slam, "lamp": top}


def roll(ax, w0, w1, k):
    """축 ax 둘레로 폭 방향을 w0에서 w1로 k만큼 돌린다."""
    w0 = unit(w0 - (w0 * ax).sum(1, keepdims=True) * ax)
    w1 = unit(w1 - (w1 * ax).sum(1, keepdims=True) * ax)
    a = np.unwrap(np.arctan2((np.cross(w0, w1) * ax).sum(1), (w0 * w1).sum(1)))
    return (A.about(ax, a * k) @ w0[:, :, None])[:, :, 0]


def pick(a, b, w):
    k = w > 0.5
    return {n: np.where(k[:, None] if a[n].ndim > 1 else k, b[n], a[n]) for n in a}


def back_to(c, raw, keys):
    """끝에서 원래 서기 자세로 돌려보낸다."""
    w = 1.0 - curve(c, keys)
    out = c
    for s in ("l", "r"):
        out = mix(out, raw, w, s)
    return out


def heave(c, keys):
    """힘쓰기: keys = [(t, 골반 높이, 윗몸 숙임 도, 골반 앞(+)뒤(-) m)] — 발은 제자리."""
    _, P = M.fk(c)
    feet = {s: P[f"foot_{s}"].copy() for s in ("l", "r")}
    t0, t1 = keys[0][0], keys[-1][0]
    ks = ([(0.0, 0.0, 0.0, 0.0)] if t0 > 0 else []) + list(keys) + [(c.length, 0.0, 0.0, 0.0)]
    c = M.move(c, "pelvis", [(k[0], (0.0, k[1], k[3])) for k in ks])
    c = _stand_feet(c, feet, t0, t1)
    return M.turn_spread(c, SPINE, [(k[0], (k[2], 0.0, 0.0)) for k in ks])


def _stand_feet(c, feet, t0, t1):
    """골반을 낮추는 동안 발은 제자리(원래 동작의 발 자리로 다시 디딤)."""
    for s in ("l", "r"):
        q = feet[s]
        side = 1.0 if s == "l" else -1.0
        w = M._keys_curve(c.times, [(0.0, 0.0), (t0, 0.0), (t0 + 0.03, 1.0), (t1 - 0.03, 1.0), (t1, 0.0), (c.length, 0.0)], 1)[:, 0]
        c = M._ik(c, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis",
                  [(float(c.times[i]), tuple(q[i]), float(w[i])) for i in range(c.T)], (0.2 * side, 0.0, 1.0), True)
    return c


def report(name, c, kind, arms, rod):
    """숫자로 보기: 손목이 사람 범위를 벗어난 도 · 손이 무기에 못 닿은 cm · 무기가 몸에 파고든 cm(어디·언제) · 발 미끄러짐."""
    org, ax, _ = rod
    d, n = A.pierce(c, org + ax * ROD[kind][0], org + ax * ROD[kind][1])
    i = int(d.argmax())
    arm = " · ".join(f"{'오른' if s == 'r' else '왼'}손목 넘침 {m['over'].max():3.0f}°@{c.times[int(m['over'].argmax())]:.2f} 못닿음 {m['miss'].max() * 100:4.1f}cm@{c.times[int(m['miss'].argmax())]:.2f}" for s, m in arms)
    _, P = M.fk(c)
    slide = 0.0
    for s in ("l", "r"):
        f = P[f"foot_{s}"]
        v = np.hypot(np.diff(f[:, 0]), np.diff(f[:, 2])) * M.FPS
        g = f[1:, 1] < 0.12
        slide = max(slide, float(np.percentile(v[g], 95)) if g.any() else 0.0)
    print(f"  {name:16s} {c.length:.2f}초 · {arm} · 뚫음 {d.max() * 100:4.1f}cm {n[i]}@{c.times[i]:.2f} · 발 {slide:.2f}m/s")


UAL = {}


def main():
    src, out_path = sys.argv[1], sys.argv[2]
    UAL.update({n: source(src, n) for n in ("Sitting_Exit", "GroundSit_Exit", "PickUp_Kneeling")})
    clips, extra = {}, {}
    for seat, kind in SEATS:
        n = f"hs_{seat}_{kind}"
        for name, got in ((n, loop_clip(seat, kind) + ({},)), (n + "_up", rise(seat, kind))):
            c, rod, held, arms, seen, marks = got
            report(name, c, kind, arms, seen)
            z = -STEP[seat]
            clips[name] = shift(c, z)
            extra[name] = dict(marks)
            if rod is not None:       # 무기가 손에 붙기 전까지의 길: 장마다 [원점 3, 방향 3, 폭 3]
                k = c.times <= held + 1e-6
                o = rod[0] + np.array([0.0, 0.0, z])
                extra[name].update(held=held, fps=M.FPS, rod=np.concatenate([o, rod[1], rod[2]], 1)[k].round(5).tolist())
    g = M.base()
    o = glb.GlbOut()
    o.j = copy.deepcopy(g.j)
    o.blob = bytearray(g.bin)
    o.j["animations"] = []
    nodes = {n["name"]: i for i, n in enumerate(o.j["nodes"])}
    for n, c in clips.items():
        _add_tracks(o, nodes, n, c.times, {b: v.astype(np.float32) for b, v in c.rot.items()}, {"pelvis": c.pos["pelvis"].astype(np.float32)})
    o.write(out_path)
    json.dump(extra, open(out_path.replace(".glb", ".json"), "w"))


if __name__ == "__main__":
    main()
