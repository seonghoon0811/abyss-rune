"""맞기·넘어짐·일어나기(g1.3.390) — 직업마다 무기를 쥔 채로.

규칙(balance player.hurt, 기획서 스레드 12-23 답): 보통 맞음은 안 멈춤(CharacterModel.hurt — 윗몸만 움찔), 정예 이상이 최대 생명 15%를
넘게 친 한 방에 0.4초 비틀거림(x_stag_*), 보스·네임드의 찍기·도약·돌진에 넘어져 누웠다가(x_knock_*) 일어남(x_rise_*).
누운 채 대시를 누르면 대시 동작으로 구르며 일어난다(따로 굽지 않음).

참고: 로스트아크(넘어짐 → 누움 → 일어날 때 무적, 스페이스로 구르며 기상), 패스 오브 엑자일 2(가벼운 기절 = 하던 동작이 짧게 끊김),
gamedeveloper 「맞는 동작은 섞는 시간 0으로 바로 시작해 천천히 끝나야 둥둥 떠 보이지 않는다」.

재료: 모션 자료 묶음(/mnt/project-files/motion-1223/bank/motion_bank.glb, 저장소에 안 올림 — 환경 변수 MOTION_BANK로 바꿀 수 있음)의
b_knocked(Quaternius UAL2 Hit_Knockback, CC0)·b_wake(UAL2 LayToIdle, CC0)·b_roll(UAL1 Roll, CC0)·b_death(UAL1 Death01, CC0).
모두 CC0라 이름 밝힐 의무 없음. g1.3.391부터 직업마다 몸이 다름(아래 stagger_*·knock_*·rise_*).
무기: 쥔 손가락은 직업 서기 동작에서 옮기고, 누워 있는 동안은 무기를 몸 옆 땅 위에 눕힌다(활·지팡이·대검이 땅을 뚫지 않게 —
g1.3.389까지 직업 공통 death_a·x_getup에서 활 56%·지팡이 53% 장면이 땅을 뚫었음). 몸 비율이 바뀌면 이 스크립트를 다시 돌린다.

  python3 hurt.py          # 아홉 동작을 hero_m.glb에 씀
  python3 hurt.py --dry    # 재기만
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402
import archery as A  # noqa: E402

BANK = os.environ.get("MOTION_BANK", "/mnt/project-files/motion-1223/bank/motion_bank.glb")
IDLE = {"b": "gs_idle", "h": "h_idle", "m": "l_idle"}
HAND = {"b": "r", "h": "l", "m": "r"}          ## 무기 쥔 손
SPINE = ["spine_01", "spine_02", "spine_03"]
STAFF_TOP, STAFF_BOT = 0.58, M.STAFF_BOTTOM       ## 지팡이 끝·물미(쥔 자리에서, 자루 방향)
BOW_HALF = 0.72                                   ## 활 위아래 끝(손잡이에서, 활 축 방향) — 대략
SWORD_TIP, SWORD_POMMEL = 1.35, -0.3              ## 대검 끝·자루 끝(손바닥 날 줄에서, 날 방향) — 대략


def _u(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)


def _sword_frame():
    """오른손 국소: 대검 날 방향·면, 날 줄이 지나는 손바닥 점 — loco_v2._sword_frame과 같은 셈."""
    pi, pp, pm = M._rest("index_01_r")[1], M._rest("pinky_01_r")[1], M._rest("middle_01_r")[1]
    blade = A._u(pi - pp)
    f = A._u(pm)
    width = A._u(f - blade * f.dot(blade))
    flat = A._u(np.cross(width, blade))
    return blade, flat, pm * 0.62 - flat * 0.035


def weapon_ends(c, cls):
    """장면마다 무기 두 끝(모델 공간)."""
    G, P = M.fk(c)
    T = c.T
    if cls == "m":
        q = G["hand_r"]
        g = P["hand_r"] + M.qrot(q, np.repeat(np.asarray(A.R_GRIP)[None], T, 0))
        ax = M.qrot(q, np.repeat(np.asarray(M.STAFF_UP)[None], T, 0))
        return g + ax * STAFF_TOP, g + ax * STAFF_BOT
    if cls == "h":
        q = G["hand_l"]
        o = P["hand_l"] + M.qrot(q, np.repeat(np.asarray(A.BOW_GRIP)[None], T, 0))
        ax = M.qrot(q, np.repeat(np.asarray(A.BOW_AXIS)[None], T, 0))
        return o + ax * BOW_HALF, o - ax * BOW_HALF
    blade, _, palm = _sword_frame()
    q = G["hand_r"]
    p0 = P["hand_r"] + M.qrot(q, np.repeat(palm[None], T, 0))
    d = M.qrot(q, np.repeat(blade[None], T, 0))
    return p0 + d * SWORD_TIP, p0 + d * SWORD_POMMEL


def lowest(c, cls):
    a, b = weapon_ends(c, cls)
    return np.minimum(a[:, 1], b[:, 1])


def body_dir(c):
    """장면마다 골반 → 머리의 땅 위 방향(누운 몸의 길이 방향)."""
    _, P = M.fk(c)
    d = P["Head"] - P["pelvis"]
    d[:, 1] = 0.0
    n = np.linalg.norm(d, axis=1, keepdims=True)
    return np.where(n > 1e-3, d / np.maximum(n, 1e-6), np.array([[0.0, 0.0, -1.0]]))


WEAPON_AXIS = {"m": M.STAFF_UP, "h": A.BOW_AXIS}   ## 손 국소 무기 축(대검은 _sword_frame의 날)


def weapon_axis(cls):
    return np.asarray(_sword_frame()[0] if cls == "b" else WEAPON_AXIS[cls], float)


def forearm(c, side):
    _, P = M.fk(c)
    return _u(P[f"hand_{side}"] - P[f"lowerarm_{side}"])


def aim_weapon(c, cls, dirs, wkeys):
    """무기 축을 dirs(T×3) 쪽으로 — 둘째 축은 손 +Y를 지금 아래팔 쪽으로(손목이 곧게, g1.3.392).
    391까지는 둘째 축을 고정 방향(위·옆·서기 때 손 방향)으로 줘서 팔이 다른 데 있으면 손목이 117~172° 꺾였음(성훈 님 「연체동물」)."""
    s = HAND[cls]
    for _ in range(2):
        fa = forearm(c, s)
        ks = lambda v: [(t, tuple(v[i])) for i, t in enumerate(c.times)]  # noqa: E731
        c = M.orient(c, f"hand_{s}", weapon_axis(cls), ks(dirs), (0.0, 1.0, 0.0), ks(fa), weight_keys=wkeys)
    return c


def lay_weapon(c, cls, wkeys):
    """누운 동안 무기를 몸 옆 땅 위에 눕힌다(wkeys = [(t, 무게)]): 무기 든 팔을 몸 옆으로 뻗어(손은 어깨 옆 40cm 땅 위)
    아래팔과 무기가 직각이 되게 — 지팡이는 등불을 머리 쪽으로, 활은 몸과 나란히, 대검은 날을 발 쪽으로.
    391까지는 팔은 원본 그대로 두고 무기만 몸과 나란히 돌려 손목이 뒤로 꺾였음."""
    s = HAND[cls]
    d = body_dir(c)
    up = np.array([0.0, 1.0, 0.0])
    right = _u(np.cross(up, d))          # 등을 대고 누운 몸의 오른쪽
    outw = right if s == "r" else -right
    _, P = M.fk(c)
    w = cv(c, wkeys)[:, 0]
    tgt = P[f"upperarm_{s}"] + outw * 0.42 - d * 0.1
    tgt[:, 1] = np.maximum(tgt[:, 1] * (1 - w) + 0.07 * w, 0.06)
    c = M.reach(c, s, [(t, tuple(tgt[i]), float(w[i])) for i, t in enumerate(c.times)], pole=(0.0, 1.0, 0.0), keep_hand=False)
    return aim_weapon(c, cls, -d if cls == "b" else d, wkeys)


def wrist_deg(c, side):
    G, P = M.fk(c)
    fa = _u(P[f"hand_{side}"] - P[f"lowerarm_{side}"])
    hy = _u(M.qrot(G[f"hand_{side}"], np.repeat(np.array([[0.0, 1.0, 0.0]]), c.T, 0)))
    return np.degrees(np.arccos(np.clip(np.sum(hy * fa, -1), -1, 1)))


def limit_wrist(c, side, mx=45.0):
    """손목이 아래팔에서 mx°를 넘게 꺾인 장면만 손을 아래팔 쪽으로 돌려 mx°로(쥔 무기 방향도 함께 바뀜). 사람 쥔 손 20~45°."""
    G, P = M.fk(c)
    fa = _u(P[f"hand_{side}"] - P[f"lowerarm_{side}"])
    hy = _u(M.qrot(G[f"hand_{side}"], np.repeat(np.array([[0.0, 1.0, 0.0]]), c.T, 0)))
    a = np.degrees(np.arccos(np.clip(np.sum(hy * fa, -1), -1, 1)))
    over = np.clip(a - mx, 0.0, None)
    k = np.array([1, 2, 3, 2, 1], float) / 9.0
    over = np.maximum(np.convolve(np.pad(over, 2, mode="edge"), k, mode="valid"), over * 0.0)
    ax = np.cross(hy, fa)
    n = np.linalg.norm(ax, axis=1, keepdims=True)
    ax = np.where(n > 1e-5, ax / np.maximum(n, 1e-9), np.array([[1.0, 0.0, 0.0]]))
    h = np.radians(over) * 0.5
    q = np.concatenate([ax * np.sin(h)[:, None], np.cos(h)[:, None]], 1)
    Gn = M.qnorm(M.qmul(q, G[f"hand_{side}"]))
    out = c.copy()
    out.rot[f"hand_{side}"] = M.qnorm(M.qmul(M.qinv(G[f"lowerarm_{side}"]), Gn))
    return out


def grip_fingers(c, cls):
    """무기 쥔 손가락 = 그 직업 서기 동작의 쥔 손."""
    return M.copy_fingers(c, HAND[cls], M.load(IDLE[cls]), 0.0)


def step(c, side, keys):
    """한 발을 keys = [(t, (dx, dy, dz))]만큼 옮겨 딛는다(다리 IK, 무릎은 앞으로) — 나머지 발은 그대로."""
    _, P = M.fk(c)
    d = M._keys_curve(c.times, keys, 3)
    tgt = P[f"foot_{side}"] + d
    sg = 1.0 if side == "l" else -1.0
    return M._ik(c, f"thigh_{side}", f"calf_{side}", f"foot_{side}", "pelvis", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)],
                 (0.15 * sg, 0.0, 1.0), True)


def cv(c, keys, dim=1):
    return M._keys_curve(c.times, keys, dim)


def put_grip(c, side, off, pts, w, pole):
    """손 국소 off 점(쥔 자리)을 장면마다 pts(T×3)에 둔다 — 손 방향은 그대로, w(T) 무게."""
    for _ in range(2):
        G, _ = M.fk(c)
        wrist = pts - M.qrot(G[f"hand_{side}"], np.repeat(np.asarray(off, float)[None], c.T, 0))
        c = M.reach(c, side, [(t, tuple(wrist[i]), float(w[i])) for i, t in enumerate(c.times)], pole=pole, keep_hand=True)
    return c


def fist(c, side, wkeys):
    """손을 꽉 쥠(활 쥔 왼손 손가락을 거울로) — 대검 자루를 두 손으로 쥘 때."""
    src = M.load("m_bow_pull")
    f = M.copy_fingers(c, side, src, 1.0) if side == "l" else c
    w = cv(c, wkeys)[:, 0]
    out = c.copy()
    for b in (M.FINGERS_L if side == "l" else []):
        out.rot[b] = M.qslerp(c.rot[b], f.rot[b], w)
    return out


def sword_plant(c, palm_keys, dir_keys, wkeys, left=True):
    """대검을 땅에 박아 짚음: 오른손 손바닥 점을 palm_keys에, 날을 dir_keys 방향(아래)으로, 면은 옆으로. 왼손은 자루 위(자루 끝 쪽 20cm)를 함께 쥠."""
    blade, flat, palm = _sword_frame()
    d = _u(cv(c, dir_keys, 3))
    w = cv(c, wkeys)[:, 0]
    for _ in range(2):
        c = aim_weapon(c, "b", d, wkeys)
        c = put_grip(c, "r", palm, cv(c, palm_keys, 3), w, (-0.8, -1.0, -0.3))
    c = aim_weapon(c, "b", d, wkeys)
    if left:
        G, P = M.fk(c)
        p0 = P["hand_r"] + M.qrot(G["hand_r"], np.repeat(palm[None], c.T, 0))
        dw = M.qrot(G["hand_r"], np.repeat(blade[None], c.T, 0))
        lp = p0 - dw * 0.2 + np.array([0.05, 0.0, 0.0])
        c = M.reach(c, "l", [(t, tuple(lp[i]), float(w[i])) for i, t in enumerate(c.times)], pole=(0.8, -1.0, -0.3), keep_hand=False)
        c = fist(c, "l", wkeys)
    return c


def staff_plant(c, butt_keys, hand_keys, wkeys):
    """지팡이 물미를 땅(butt_keys)에 짚고 오른손이 자루를 쥔 채 hand_keys 쪽에 — 지팡이 길이(쥔 자리~물미 1.27m)를 지키려고
    손 자리는 물미에서 그 방향으로 1.27m인 점으로 고친다."""
    B = cv(c, butt_keys, 3)
    Hd = cv(c, hand_keys, 3)
    u = _u(Hd - B)
    G = B + u * abs(M.STAFF_BOTTOM)
    w = cv(c, wkeys)[:, 0]
    for _ in range(2):
        c = aim_weapon(c, "m", u, wkeys)
        c = put_grip(c, "r", A.R_GRIP, G, w, (-0.6, -1.0, -0.3))
    return aim_weapon(c, "m", u, wkeys)


def arm(c, side, keys, pole=None):
    """손목을 keys = [(t, (x, y, z), 무게)]로(팔 IK)."""
    pole = pole or ((-1, -0.3, -0.5) if side == "r" else (1, -0.3, -0.5))
    return M.reach(c, side, keys, pole=pole, keep_hand=False)


def clear(c, cls, floor=0.03, skip=None):
    """무기 끝이 땅(floor) 밑으로 들어가는 장면만 무기 손을 그만큼 들어 올린다(M.staff_clear를 세 무기로).
    skip = [(t0, t1)] — 일부러 땅에 박는 동안(대검 짚기)은 그대로."""
    s = HAND[cls]
    for _ in range(3):
        _, P = M.fk(c)
        pen = np.clip(floor - lowest(c, cls), 0.0, None)
        for t0, t1 in (skip or []):
            pen[(c.times >= t0) & (c.times <= t1)] = 0.0
        if pen.max() < 0.004:
            break
        n = len(pen)
        q = np.array([pen[max(0, i - 3):i + 4].max() for i in range(n)])
        k = np.array([1, 2, 3, 2, 1], float) / 9.0
        q = np.convolve(np.pad(q, 2, mode="edge"), k, mode="valid")
        w = np.clip(q / 0.015, 0.0, 1.0)
        tgt = P[f"hand_{s}"] + np.stack([np.zeros(n), q + 0.004 * (q > 0), np.zeros(n)], 1)
        pole = (-0.6, -1.0, -0.3) if s == "r" else (0.6, -1.0, -0.3)
        c = M.reach(c, s, [(t, tuple(tgt[i]), float(w[i])) for i, t in enumerate(c.times)], pole=pole, keep_hand=True)
    return c


PLANT_B = {"x_stag_b": [(0.17, 0.55)], "x_rise_b": [(0.55, 1.22)]}   ## 대검을 일부러 땅에 박는 동안(땅 밑 재기에서 뺌)


# ---------------------------------------------------------------- 비틀거림(직업마다 몸이 다름, g1.3.391)

def stagger_b():
    """파수꾼 0.8초 — 대검을 땅에 박아 버팀: 0.05초 맞아 윗몸이 젖혀짐 → 0.17초에 두 발이 뒤로 20cm 밀려 미끄러지며
    대검 끝을 앞 땅에 박고(날은 앞 아래로) 두 손으로 자루를 쥐고 무릎을 깊이 굽혀 칼에 몸을 실음 → 0.55초부터 칼을 뽑아 겨눔으로."""
    c = M.hold(M.load(IDLE["b"]), 0.0, 0.8)
    c = step(c, "r", [(0.0, (0, 0, 0)), (0.05, (0, 0, 0)), (0.17, (0.0, 0.0, -0.22)), (0.55, (0, 0, -0.22)), (0.66, (0, 0.05, -0.1)), (0.78, (0, 0, 0))])
    c = step(c, "l", [(0.0, (0, 0, 0)), (0.05, (0, 0, 0)), (0.17, (0.02, 0.0, -0.18)), (0.55, (0.02, 0, -0.18)), (0.62, (0.01, 0.05, -0.07)), (0.72, (0, 0, 0))])
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.05, (0, -0.05, -0.12)), (0.17, (0, -0.22, -0.27)), (0.55, (0, -0.2, -0.25)), (0.8, (0, 0, 0))])
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.05, (-16, 0, 4)), (0.17, (22, -6, 0)), (0.55, (18, -4, 0)), (0.8, (0, 0, 0))])
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (0.05, (-16, 0, 0)), (0.17, (8, 0, 0)), (0.55, (4, 0, 0)), (0.8, (0, 0, 0))])
    c = sword_plant(c, [(0.0, (-0.08, 0.9, 0.2)), (0.17, (-0.06, 0.84, 0.26)), (0.55, (-0.06, 0.86, 0.25)), (0.8, (-0.08, 0.95, 0.2))],
                    [(0.0, (0, -0.75, 0.66)), (0.8, (0, -0.75, 0.66))],
                    [(0.0, 0.0), (0.08, 0.0), (0.17, 1.0), (0.55, 1.0), (0.72, 0.0)])
    return finish(c, "b", "x_stag_b")


def stagger_h():
    """길잡이 0.75초 — 가볍게 뒤로 뛰어 물러남: 0.06초 맞아 젖혀짐 → 두 발로 뒤로 32cm 뛰어(8cm 뜸) 0.26초에 낮게 웅크려 내려섬,
    활 든 왼팔은 옆으로 뻗어 몸을 잡고 오른손은 뒤로 → 0.48초부터 오른발·왼발 차례로 앞으로 디뎌 제자리로."""
    c = M.hold(M.load(IDLE["h"]), 0.0, 0.75)
    for sd, dl in (("r", 0.0), ("l", 0.02)):
        c = step(c, sd, [(0.0, (0, 0, 0)), (0.06 + dl, (0, 0, 0)), (0.15 + dl, (0, 0.09, -0.17)), (0.25 + dl, (0, 0.0, -0.32)), (0.48, (0, 0, -0.32))]
                 + ([(0.55, (0, 0.08, -0.16)), (0.62, (0, 0, 0))] if sd == "r" else [(0.58, (0, 0, -0.32)), (0.65, (0, 0.08, -0.14)), (0.72, (0, 0, 0))]))
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.06, (0, -0.06, 0)), (0.15, (0, 0.04, -0.17)), (0.27, (0, -0.2, -0.34)), (0.46, (0, -0.13, -0.3)),
                   (0.6, (0, -0.05, -0.12)), (0.75, (0, 0, 0))])
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.06, (-12, 0, 0)), (0.15, (-4, 6, 0)), (0.27, (24, 10, 0)), (0.46, (14, 6, 0)), (0.75, (0, 0, 0))])
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (0.06, (-14, 0, 0)), (0.27, (-14, -8, 0)), (0.46, (-6, -4, 0)), (0.75, (0, 0, 0))])
    c = arm(c, "l", [(0.0, (0.22, 0.96, 0.17), 0.0), (0.1, (0.45, 1.1, 0.05), 1.0), (0.27, (0.62, 0.92, -0.1), 1.0), (0.46, (0.55, 0.9, -0.05), 1.0), (0.7, (0.22, 0.96, 0.17), 0.0)])
    c = arm(c, "r", [(0.0, (0.14, 1.05, 0.04), 0.0), (0.12, (-0.4, 1.0, -0.2), 1.0), (0.27, (-0.48, 0.7, -0.15), 1.0), (0.46, (-0.4, 0.75, -0.1), 1.0), (0.7, (0.14, 1.05, 0.04), 0.0)])
    return finish(c, "h", "x_stag_h")


def stagger_m():
    """점등사 0.8초 — 지팡이에 기대어 버팀: 0.05초 맞아 젖혀짐 → 0.16초에 지팡이를 오른쪽 앞 땅에 짚고(쥔 손은 어깨 높이 그대로)
    무릎이 풀려 골반이 18cm 내려앉으며 몸이 지팡이 쪽으로 쏠림(윗몸 앞 24°·오른쪽 12°, 머리 떨굼), 왼손은 배를 움켜쥠 → 0.5초부터 서기로."""
    c = M.hold(M.load(IDLE["m"]), 0.0, 0.8)
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.05, (0, -0.04, -0.08)), (0.16, (-0.06, -0.18, -0.1)), (0.5, (-0.05, -0.16, -0.08)), (0.8, (0, 0, 0))])
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.05, (-14, 0, 0)), (0.16, (24, -8, -12)), (0.5, (20, -6, -10)), (0.8, (0, 0, 0))])
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (0.05, (-12, 0, 0)), (0.16, (18, 0, 0)), (0.5, (14, 0, 0)), (0.8, (0, 0, 0))])
    c = staff_plant(c, [(0.0, (-0.21, 0.0, -0.02)), (0.16, (-0.52, 0.0, 0.42)), (0.5, (-0.52, 0.0, 0.42)), (0.8, (-0.21, 0.0, -0.02))],
                    [(0.0, (-0.29, 1.26, 0.15)), (0.16, (-0.36, 1.2, 0.3)), (0.5, (-0.36, 1.2, 0.3)), (0.8, (-0.29, 1.26, 0.15))],
                    [(0.0, 0.0), (0.06, 0.0), (0.16, 1.0), (0.5, 1.0), (0.72, 0.0)])
    c = arm(c, "l", [(0.0, (0.33, 0.97, 0.0), 0.0), (0.16, (0.06, 1.0, 0.18), 1.0), (0.5, (0.07, 1.02, 0.17), 1.0), (0.75, (0.33, 0.97, 0.0), 0.0)])
    c = fist_l(c, [(0.0, 0.0), (0.12, 0.0), (0.2, 1.0), (0.5, 1.0), (0.7, 0.0)])
    c = M.alive(c, 0.2, 0.5, amp=1.2, hz=5.0, fade=0.06)
    return finish(c, "m", "x_stag_m")


def fist_l(c, wkeys):
    return fist(c, "l", wkeys)


# ---------------------------------------------------------------- 넘어짐

def land_time(c, after=0.1, y=0.2):
    _, P = M.fk(c)
    i = int(np.argmax((c.times > after) & (P["pelvis"][:, 1] < y)))
    return float(c.times[i])


def land_impact(c, cls, tl, knee="l", roll=12.0):
    """땅에 등이 닿는 tl초에 부딪힘(g1.3.392, 성훈 님 「졸라맨이 툭 넘어지는 느낌」): 골반이 6cm 튀었다 가라앉고 두 다리가 20cm 튀어
    올랐다 떨어지며 머리가 늦게 따라 끄덕, 빈손은 땅을 치며 옆으로 뻗음 → 0.3초 뒤부터 한쪽 무릎을 세우고 윗몸이 옆으로 돌아
    고개를 돌린 채 누움(판자처럼 곧게 눕지 않게)."""
    c = M.move(c, "pelvis", [(0.0, (0, 0, 0)), (tl - 0.01, (0, 0, 0)), (tl + 0.05, (0, 0.06, 0)), (tl + 0.12, (0, 0, 0)),
                             (tl + 0.18, (0, 0.015, 0)), (tl + 0.25, (0, 0, 0))])
    _, P = M.fk(c)
    d = body_dir(c)[min(int(round((tl + 0.35) * 30)), c.T - 1)]
    w = np.clip((c.times - (tl - 0.03)) / 0.03, 0.0, 1.0)
    for sd in "lr":
        keys = [(0.0, (0, 0, 0)), (tl, (0, 0, 0)), (tl + 0.07, (0, 0.2, 0)), (tl + 0.18, (0, 0, 0))]
        if sd == knee:
            keys += [(tl + 0.3, (0, 0, 0)), (tl + 0.52, tuple(d * 0.3)), (9.0, tuple(d * 0.3))]
        tgt = P[f"foot_{sd}"] + cv(c, keys, 3)
        c = M._ik(c, f"thigh_{sd}", f"calf_{sd}", f"foot_{sd}", "pelvis", [(t, tuple(tgt[i]), float(w[i])) for i, t in enumerate(c.times)],
                  (0.0, 1.0, 0.0), True)
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (tl - 0.02, (0, 0, 0)), (tl + 0.04, (-18, 0, 0)), (tl + 0.12, (12, 0, 0)), (tl + 0.22, (0, 0, 0)),
                           (tl + 0.5, (0, 24, 0)), (9.0, (0, 24, 0))])
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (tl + 0.25, (0, 0, 0)), (tl + 0.5, (0, roll, 0)), (9.0, (0, roll, 0))])
    off = "l" if HAND[cls] == "r" else "r"
    up = np.array([0.0, 1.0, 0.0])
    right = _u(np.cross(up, body_dir(c)))
    outw = -right if off == "l" else right
    _, P = M.fk(c)
    tgt = P[f"upperarm_{off}"] + outw * 0.45 + body_dir(c) * 0.12
    tgt[:, 1] = 0.06
    wa = cv(c, [(0.0, 0.0), (tl - 0.03, 0.0), (tl + 0.05, 1.0), (9.0, 1.0)])[:, 0]
    return M.reach(c, off, [(t, tuple(tgt[i]), float(wa[i])) for i, t in enumerate(c.times)], pole=(0.0, 1.0, 0.0), keep_hand=False)


def finish(c, cls, name):
    """마지막 손질: 무기 든 손목은 45°, 빈손은 80°를 넘지 않게(원본 땅 짚는 손 90°) + 무기 끝이 땅을 뚫는 장면만 손을 듦."""
    off = "l" if HAND[cls] == "r" else "r"
    for _ in range(3):   # 땅 피하기(손 듦)가 아래팔을 바꾸면 손목이 다시 꺾이므로 번갈아
        c = limit_wrist(c, HAND[cls], 45.0)
        c = limit_wrist(c, off, 80.0)
        c = clear(c, cls, skip=PLANT_B.get(name))
    c = limit_wrist(c, HAND[cls], 45.0)
    return limit_wrist(c, off, 80.0)


def knocked(damp):
    k = M.load("b_knocked", BANK)
    _, Pk = M.fk(k)
    hop = np.clip(Pk["pelvis"][:, 1] - 0.93, 0.0, None) * damp   # 원본은 서기보다 골반이 30cm 넘게 뛰어올라 「뛰는」 것처럼 보임
    return M.move(k, "pelvis", [(t, (0.0, -float(hop[i]), 0.0)) for i, t in enumerate(k.times)])


def knock_b():
    """파수꾼 1.2초 — 무겁게 뒤로 날려 등으로 떨어짐(덜 뜸, 원본 뛰어오름 90% 줄임) → 누움(숨만). 대검은 땅에 닿는 0.26~0.44초에 몸 옆에 눕힘."""
    k = knocked(0.6)   # 392: 뛰어오름을 덜 지워(90% → 60%) 발이 땅을 떠 날려 감 — 다 지우면 발을 축으로 판자처럼 넘어갔음
    c = M.cat(M.hold(M.load(IDLE["b"]), 0.0, 0.06), k, blend=0.1)
    c = M.cat(c, M.hold(k, k.length, 1.2 - c.length + 0.05), blend=0.0)
    c = M.retime(c, 1.2) if abs(c.length - 1.2) > 0.02 else c
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.04, (-8, 0, 0)), (0.1, (-24, 4, 0)), (0.2, (-10, 2, 0)), (0.3, (0, 0, 0))])   # 원본은 앞으로 접힘 → 맞은 쪽으로 젖힘
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (0.05, (-22, 0, 0)), (0.16, (-10, 0, 0)), (0.26, (0, 0, 0))])
    c = grip_fingers(c, "b")
    c = to_idle_grip(c, "b", [(0.0, 1.0), (0.2, 1.0), (0.32, 0.0)])   # 날리는 동안 대검이 손목 따라 휘둘리지 않게
    c = lay_weapon(c, "b", [(0.0, 0.0), (0.3, 0.0), (0.46, 1.0), (1.2, 1.0)])
    c = land_impact(c, "b", land_time(c), knee="l", roll=-10.0)
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.75, (0, 0, 0)), (0.9, (0, 0.006, 0)), (1.05, (0, -0.004, 0)), (1.2, (0, 0.006, 0))])
    return finish(c, "b", "x_knock_b")


def knock_h():
    """길잡이 1.2초 — 가볍게 높이 날려(원본 뛰어오름 절반) 등으로 떨어지고, 그 힘에 다리가 머리 위로 넘어갔다(뒤구르기 반) 다시 누움."""
    k = knocked(0.5)
    roll = M.move(M.hold(M.load("b_roll", BANK), 0.6, 0.2), "pelvis", [(0.0, (0.0, -0.04, -0.33))])
    c = M.cat(M.hold(M.load(IDLE["h"]), 0.0, 0.05), M.seg(k, 0.0, 0.4), blend=0.08)
    c = M.cat(c, roll, blend=0.1)
    c = M.cat(c, M.hold(k, k.length, 1.2 - c.length + 0.18), blend=0.18)
    c = M.retime(c, 1.2) if abs(c.length - 1.2) > 0.02 else c
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.85, (0, 0, 0)), (1.0, (0, 0.006, 0)), (1.2, (0, -0.004, 0))])
    c = grip_fingers(c, "h")
    c = lay_weapon(c, "h", [(0.0, 0.0), (0.24, 0.0), (0.4, 1.0), (1.2, 1.0)])
    c = land_impact(c, "h", 0.58, knee="r", roll=14.0)   # 뒤구르기 반 뒤 다시 등이 닿는 때
    return finish(c, "h", "x_knock_h")


def knock_m():
    """점등사 1.2초 — 다리가 풀려 무너짐: 무릎이 꺾여 주저앉으며 뒤로 넘어가 누움(b_death를 1.6배로). 넘어가는 동안 다리가 앞으로 미끄러져
    누운 자리가 다른 넘어짐과 같아짐(일어남이 이어지게). 지팡이는 땅에 닿는 0.45~0.62초에 몸 옆에 눕힘."""
    d = M.speed(M.seg(M.load("b_death", BANK), 0.22, 1.4), 1.6)   # 392: 원본 앞 0.22초(서서 버팀)를 빼 맞자마자 무너짐
    c = M.cat(M.hold(M.load(IDLE["m"]), 0.0, 0.05), d, blend=0.08)
    c = M.cat(c, M.hold(d, d.length, 1.2 - c.length + 0.05), blend=0.0)
    c = M.retime(c, 1.2) if abs(c.length - 1.2) > 0.02 else c
    c = M.move(c, "pelvis", [(0.0, (0, 0, 0)), (0.3, (0, 0, 0)), (0.7, (0, 0, 0.33)), (1.2, (0, 0, 0.33))])
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.8, (0, 0, 0)), (0.95, (0, 0.006, 0)), (1.1, (0, -0.004, 0)), (1.2, (0, 0.004, 0))])
    c = grip_fingers(c, "m")
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.05, (-14, 0, 0)), (0.14, (-4, 0, 0)), (0.22, (0, 0, 0))])
    c = to_idle_grip(c, "m", [(0.0, 1.0), (0.3, 1.0), (0.42, 0.0)])   # 무너지는 동안 지팡이는 서 있게(원본 팔 따라 옆으로 눕던 것)
    c = lay_weapon(c, "m", [(0.0, 0.0), (0.36, 0.0), (0.52, 1.0), (1.2, 1.0)])
    c = land_impact(c, "m", land_time(c, 0.2), knee="r", roll=10.0)
    return finish(c, "m", "x_knock_m")


def idle_weapon_dirs(cls):
    """서기 동작 첫 장면의 무기 쥔 손 방향(모델 공간 두 축) — 일어나며 이 쥔 자세로 돌아옴."""
    i = M.load(IDLE[cls])
    G, _ = M.fk(i)
    s = HAND[cls]
    q = G[f"hand_{s}"][0]
    if cls == "m":
        return M.STAFF_UP, M.qrot(q, np.asarray(M.STAFF_UP, float)), (0.0, 1.0, 0.0), M.qrot(q, np.array([0.0, 1.0, 0.0]))
    if cls == "h":
        return A.BOW_AXIS, M.qrot(q, np.asarray(A.BOW_AXIS, float)), A.BOW_FWD, M.qrot(q, np.asarray(A.BOW_FWD, float))
    blade, flat, _ = _sword_frame()
    return blade, M.qrot(q, blade), flat, M.qrot(q, flat)


def to_idle_grip(c, cls, wkeys):
    """무기 축만 서기 때 방향으로(손 +Y는 아래팔 쪽 — 손목이 곧게)."""
    _, da, _, _ = idle_weapon_dirs(cls)
    return aim_weapon(c, cls, np.repeat(np.asarray(da, float)[None], c.T, 0), wkeys)


# ---------------------------------------------------------------- 일어남(넘어진 끝 자세에서 이어 시작)

def from_lying(knock_clip, body):
    return M.cat(M.hold(knock_clip, knock_clip.length, 0.06), body, blend=0.2)


def rise_b(kb):
    """파수꾼 — 대검을 짚고 일어남: 팔로 짚어 윗몸을 일으키고(b_wake) 쪼그려 앉는 0.62초에 대검을 앞 땅에 곧게 박고 두 손으로 자루를 쥠 →
    칼에 기대 몸을 밀어 올려 서며(손이 1.2m까지 올라가며 칼이 뽑힘) → 겨눔으로."""
    c = from_lying(kb, M.cat(M.load("b_wake", BANK), M.hold(M.load(IDLE["b"]), 0.0, 0.35), blend=0.3))
    c = grip_fingers(c, "b")
    c = lay_weapon(c, "b", [(0.0, 1.0), (0.4, 1.0), (0.6, 0.0)])
    c = to_idle_grip(c, "b", [(0.0, 0.0), (1.2, 0.0), (1.5, 1.0), (9.0, 1.0)])
    c = sword_plant(c, [(0.0, (-0.08, 0.7, 0.45)), (0.62, (-0.08, 0.86, 0.45)), (0.95, (-0.08, 0.95, 0.42)), (1.22, (-0.1, 1.22, 0.35)), (1.5, (-0.24, 1.09, 0.2))],
                    [(0.0, (0, -0.96, 0.28)), (1.22, (0, -0.96, 0.28))],
                    [(0.0, 0.0), (0.44, 0.0), (0.62, 1.0), (1.22, 1.0), (1.45, 0.0)])
    return finish(c, "b", "x_rise_b")


def rise_h(kh):
    """길잡이 — 굴러 일어남: 누운 채 무릎을 가슴으로 당겨 뒤로 굴렀다가(다리가 머리 위로) 그 반동으로 앞으로 굴러 쪼그려 앉고 바로 섬(b_roll 뒷부분).
    활은 구르는 동안 몸 옆에 붙였다가 앉는 0.55초부터 쥔 자세로."""
    r = M.move(M.seg(M.load("b_roll", BANK), 0.56, 1.47), "pelvis", [(0.0, (0.0, 0.0, -0.12))])
    c = from_lying(kh, M.cat(r, M.hold(M.load(IDLE["h"]), 0.0, 0.35), blend=0.3))
    c = grip_fingers(c, "h")
    c = lay_weapon(c, "h", [(0.0, 1.0), (0.3, 1.0), (0.5, 0.0)])
    c = to_idle_grip(c, "h", [(0.0, 0.0), (0.5, 0.0), (0.9, 1.0), (9.0, 1.0)])
    return finish(c, "h", "x_rise_h")


def rise_m(km):
    """점등사 — 지팡이에 기대 일어남: 팔로 짚어 윗몸을 일으키고(b_wake) 0.6초에 지팡이 물미를 오른쪽 앞 땅에 짚어 두 손으로 자루를 높이 붙잡음 →
    지팡이를 타고 끌어올리듯 일어섬(물미는 땅에 그대로, 손이 몸 쪽으로 따라옴) → 1.25초부터 지팡이를 들어 서기로."""
    c = from_lying(km, M.cat(M.load("b_wake", BANK), M.hold(M.load(IDLE["m"]), 0.0, 0.35), blend=0.3))
    c = grip_fingers(c, "m")
    c = lay_weapon(c, "m", [(0.0, 1.0), (0.4, 1.0), (0.58, 0.0)])
    c = to_idle_grip(c, "m", [(0.0, 0.0), (1.2, 0.0), (1.5, 1.0), (9.0, 1.0)])
    c = staff_plant(c, [(0.0, (-0.45, 0.0, 0.55)), (1.25, (-0.45, 0.0, 0.55))],
                    [(0.0, (-0.25, 0.8, 0.2)), (0.62, (-0.28, 0.8, 0.2)), (0.95, (-0.3, 1.0, 0.25)), (1.25, (-0.32, 1.2, 0.3))],
                    [(0.0, 0.0), (0.45, 0.0), (0.62, 1.0), (1.25, 1.0), (1.5, 0.0)])
    c = on_shaft_l(c, -0.32, [(0.0, 0.0), (0.55, 0.0), (0.7, 1.0), (1.2, 1.0), (1.35, 0.0)])
    return finish(c, "m", "x_rise_m")


def on_shaft_l(c, s_left, wkeys, pole=(0.8, -1.0, -0.3)):
    """왼손으로 지팡이 자루를 함께 쥠(forge/mage.on_shaft와 같은 셈)."""
    w = cv(c, wkeys)[:, 0]
    for _ in range(2):
        G, P = M.fk(c)
        g = P["hand_r"] + M.qrot(G["hand_r"], np.repeat(np.asarray(A.R_GRIP)[None], c.T, 0))
        ax = M.qrot(G["hand_r"], np.repeat(np.asarray(M.STAFF_UP)[None], c.T, 0))
        pl = g + ax * s_left
        fa = P["hand_l"] - P["lowerarm_l"]
        c = M.orient(c, "hand_l", A.BOW_AXIS, [(t, tuple(ax[i])) for i, t in enumerate(c.times)], A.BOW_FWD, [(t, tuple(fa[i])) for i, t in enumerate(c.times)], weight_keys=wkeys)
        G, _ = M.fk(c)
        hp = pl - M.qrot(G["hand_l"], np.repeat(np.asarray(A.BOW_GRIP)[None], c.T, 0))
        c = M.reach(c, "l", [(t, tuple(hp[i]), float(w[i])) for i, t in enumerate(c.times)], pole=pole, keep_hand=True)
    return c


out = {"x_stag_b": stagger_b(), "x_stag_h": stagger_h(), "x_stag_m": stagger_m()}
out["x_knock_b"], out["x_knock_h"], out["x_knock_m"] = knock_b(), knock_h(), knock_m()
out["x_rise_b"], out["x_rise_h"], out["x_rise_m"] = rise_b(out["x_knock_b"]), rise_h(out["x_knock_h"]), rise_m(out["x_knock_m"])

if __name__ == "__main__":
    for k_, v in out.items():
        lo = lowest(v, k_[-1])
        for t0, t1 in PLANT_B.get(k_, []):
            lo[(v.times >= t0) & (v.times <= t1)] = 1.0   # 일부러 박은 동안은 빼고 잼
        print(f"{k_:10s} {v.length:4.2f}초  무기 끝 가장 낮음 {lo.min():+.3f}m  땅 밑 장면 {np.mean(lo < -0.01) * 100:3.0f}%")
    if "--dry" not in sys.argv:
        M.write(out)
