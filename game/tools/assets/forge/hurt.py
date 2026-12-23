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

g1.3.393부터 넘어짐·일어남(x_knock_*·x_rise_*)은 실제 사람 몸짓 기록(CMU, 자유롭게 씀, BVH는 저장소에 안 올림 — 환경 변수 MOCAP_BVH)에서:
90_18(발이 쓸려 등으로 떨어짐, 0.4초에 땅) → 140_09(손 안 짚고 윗몸 일으켜 쪼그렸다 섬)을 tools/assets/mocap.py로 옮겨 직업마다 빠르기만 다르게.
무기는 steer_path = 아래팔을 둘러싼 쥔 손 원뿔(사람 손목 20~45°) 안에서만 돌리고 한 장면 14°까지, 누우면 땅에 납작(ground_roll),
일어날 때는 손을 누운 자리 → 가슴 옆 → 서기 자리로 나르고(carry_hand) 무기를 서기 방향으로 늦게 돌림(steer_weapon).
옛 knock_*·rise_*(391·392)는 견주려고 남겨 둠.
g1.3.394: 맞자마자 몸이 떠서(AIR_UP) 뒤로 날아가 떨어지고(게임이 2m 밀어 냄), 일어나는 몸을 직업마다 다른 기록으로 —
파수꾼 140_03(한 무릎 꿇고 섬) + 대검 끝을 앞 땅에 짚고 버팀, 길잡이 90_01(뒤로 짚고 넘어 구름, 게임도 ROLL_H만큼 옮김),
점등사 140_09 + 지팡이 물미를 앞 땅에 짚고 붙잡고 섬(lean_on: 짚은 끝은 땅에 두고 손은 무기 길이의 구 위로만).

  python3 hurt.py          # 아홉 동작을 hero_m.glb에 씀
  python3 hurt.py --dry    # 재기만
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402
import archery as A  # noqa: E402
import mocap as MC  # noqa: E402

BANK = os.environ.get("MOTION_BANK", "/mnt/project-files/motion-1223/bank/motion_bank.glb")
CMU = os.environ.get("MOCAP_BVH", "/mnt/project-files/motion-1223/bvh")   ## CMU 몸짓 기록 BVH(저장소에 안 올림 — 원본 되팔기 금지)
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
    tgt[:, 1] = np.maximum(tgt[:, 1] * (1 - w) + 0.09 * w, 0.08)
    c = M.reach(c, s, [(t, tuple(tgt[i]), float(w[i])) for i, t in enumerate(c.times)], pole=(0.0, 1.0, 0.0), keep_hand=False)
    return aim_weapon(c, cls, -d if cls == "b" else d, wkeys)


def wrist_deg(c, side):
    G, P = M.fk(c)
    fa = _u(P[f"hand_{side}"] - P[f"lowerarm_{side}"])
    hy = _u(M.qrot(G[f"hand_{side}"], np.repeat(np.array([[0.0, 1.0, 0.0]]), c.T, 0)))
    return np.degrees(np.arccos(np.clip(np.sum(hy * fa, -1), -1, 1)))


def limit_wrist(c, side, mx=45.0, mask=None):
    """손목이 아래팔에서 mx°를 넘게 꺾인 장면만 손을 아래팔 쪽으로 돌려 mx°로(쥔 무기 방향도 함께 바뀜). 사람 쥔 손 20~45°.
    mask(장면마다 0~1) = 0인 장면은 그대로(무기를 땅에 짚은 동안 — 돌리면 짚은 끝이 땅에서 떨어지거나 땅을 뚫음)."""
    G, P = M.fk(c)
    fa = _u(P[f"hand_{side}"] - P[f"lowerarm_{side}"])
    hy = _u(M.qrot(G[f"hand_{side}"], np.repeat(np.array([[0.0, 1.0, 0.0]]), c.T, 0)))
    a = np.degrees(np.arccos(np.clip(np.sum(hy * fa, -1), -1, 1)))
    over = np.clip(a - mx, 0.0, None)
    k = np.array([1, 2, 3, 2, 1], float) / 9.0
    over = np.maximum(np.convolve(np.pad(over, 2, mode="edge"), k, mode="valid"), over * 0.0)
    if mask is not None:
        over = over * mask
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


def sword_plant(c, palm_keys, dir_keys, wkeys, left=True, pole=(-0.8, -1.0, -0.3)):
    """대검을 땅에 박아 짚음: 오른손 손바닥 점을 palm_keys에, 날을 dir_keys 방향(아래)으로, 면은 옆으로. 왼손은 자루 위(자루 끝 쪽 20cm)를 함께 쥠."""
    blade, flat, palm = _sword_frame()
    d = _u(cv(c, dir_keys, 3))
    w = cv(c, wkeys)[:, 0]
    for _ in range(2):
        c = aim_weapon(c, "b", d, wkeys)
        c = put_grip(c, "r", palm, cv(c, palm_keys, 3), w, pole)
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


PLANT_B = {"x_stag_b": [(0.17, 0.55)], "x_rise_b": [(0.3, 1.05)], "x_rise_m": [(0.3, 0.85)]}   ## 대검을 일부러 땅에 박는 동안(땅 밑 재기에서 뺌)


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


# ---------------------------------------------------------------- g1.3.393 실제 사람 기록으로 다시(넘어짐·일어남)
# 성훈 님 12-23 22:00 「나란히 넘어지고 일어나는 게 너무 이상하다 — 모션도 멍청하고 느릿느릿하고 멋이 없다」.
# 392까지는 작가 동작(서서 맞고 물러나는 Hit_Knockback·눕는 Death01·LayToIdle)을 이어 붙이고 숫자로 튐·무릎을 얹어서
# 서 있다 갑자기 눕고, 누운 채 오래 있고, 일어날 때 대검을 머리 위로 들었다 짚었음 → 실제 사람이 넘어지고 일어나는 몸짓 기록(CMU)으로.
#   넘어짐 = 90_18(발이 쓸려 등으로 떨어짐: 0.4초 만에 엉덩이가 먼저 쾅 닿고 등·머리가 따라 떨어지며 몸이 튐)
#   일어남 = 140_09(누운 데서 윗몸 일으키기, 손 안 짚음) → 88_04(앉은 데서 앞으로 몸을 실어 한 무릎 딛고 튀어 섬, 실제로 0.8초)
# 셋 다 몸은 같은 사람 기록, 직업마다 빠르기·무게(파수꾼 느리고 깊게, 길잡이 빠르게)·무기 다루기만 다름.

def cmu(name, t0, t1):
    """BVH 전체를 우리 뼈대로 옮긴 뒤(바닥은 전체 기록의 발로 잼) t0~t1초를 자르고, 첫 장면 엉덩이를 원점에."""
    c = M.seg(MC.retarget(MC.load(os.path.join(CMU, name + ".bvh"))), t0, t1)
    _, P = M.fk(c)
    return M.move(c, "pelvis", [(0.0, (-float(P["pelvis"][0, 0]), 0.0, -float(P["pelvis"][0, 2])))])


def lowest_body(c):
    """몸에서 가장 낮은 곳(골반·등·머리·어깨·팔꿈치·손·무릎·발)의 높이 — 장면마다."""
    _, P = M.fk(c)
    return np.min(np.stack([P[b][:, 1] for b in ("pelvis", "spine_02", "spine_03", "Head", "upperarm_l", "upperarm_r",
                                                  "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "calf_l", "calf_r", "foot_l", "foot_r")]), 0)


def align_after(a, b):
    """b를 a 끝에 잇도록: b 첫 장면의 엉덩이 방향·자리를 a 마지막 장면에 맞춘다(온몸을 세로축으로 돌리고 옮김)."""
    ya = float(M.hip_yaw(a)[-1])
    yb = float(M.hip_yaw(b)[0])
    b = MC.yaw_by(b, np.array(ya - yb))
    _, Pa = M.fk(a)
    _, Pb = M.fk(b)
    d = Pa["pelvis"][-1] - Pb["pelvis"][0]
    return M.move(b, "pelvis", [(0.0, (float(d[0]), 0.0, float(d[2])))])


def home(c, t0, t1):
    """t0~t1초 동안 엉덩이 자리(가로)·방향을 원점·앞(+z)으로 천천히 되돌린다 — 끝나면 서기 동작과 같은 자리."""
    _, P = M.fk(c)
    w = np.clip((c.times - t0) / max(t1 - t0, 1e-3), 0.0, 1.0)
    w = w * w * (3 - 2 * w)
    off = -P["pelvis"][-1].copy()
    off[1] = 0.0
    c = M.move(c, "pelvis", [(t, tuple(off * float(w[i]))) for i, t in enumerate(c.times)])
    y = M.hip_yaw(c)
    want = y * (1 - w) + np.round(y[-1] / 360.0) * 360.0 * w
    return M.face(c, [(t, float(want[i])) for i, t in enumerate(c.times)])


def fall_body(k=1.0, back=0.55):
    """실제 사람 넘어짐(90_18) — k배 빠르게. 몸이 맞은 쪽 반대로 back m 더 뒤로 떨어지게(발은 게임이 1.2m 밀어 냄)."""
    f = M.speed(cmu("90_18", 0.62, 1.62), k)
    tl = 0.38 / k   # 엉덩이가 땅에 닿는 때(원본 1.0초)
    f = M.move(f, "pelvis", [(0.0, (0, 0, 0)), (0.06 / k, (0, 0, 0)), (tl, (0, 0, -back * 0.85)), (tl + 0.15, (0, 0, -back)), (9.0, (0, 0, -back))])
    return f, tl


def floor_fix(c, lo=0.05, t0=0.0):
    """t0초부터 몸이 땅을 뚫는 장면만 골반을 그만큼 올림(부드럽게)."""
    low = lowest_body(c)
    pen = np.clip(lo - low, 0.0, None)
    pen[c.times < t0] = 0.0
    n = len(pen)
    q = np.array([pen[max(0, i - 3):i + 4].max() for i in range(n)])
    q = np.convolve(np.pad(q, 2, mode="edge"), np.array([1, 2, 3, 2, 1], float) / 9.0, mode="valid")
    return M.move(c, "pelvis", [(t, (0.0, float(q[i]), 0.0)) for i, t in enumerate(c.times)])


def knock_mc(cls, k, hold_to, knee_roll=0.0):
    """맞는 순간 0.06초 윗몸이 젖혀지고 머리가 뒤로 꺾임 → 실제 사람 넘어짐 → 누운 채(숨만) hold_to초까지.
    무기는 날리는 동안 손을 따라가고(손목은 원본 그대로), 땅에 닿을 무렵 몸 옆 땅 위로."""
    f, tl = fall_body(k)
    c = M.cat(M.hold(M.load(IDLE[cls]), 0.0, 0.04), f, blend=0.04)   # g1.3.394: 서서 머뭇거리지 않고 맞자마자(393은 0.08초 섞음)
    if c.length < hold_to:
        c = M.cat(c, M.hold(c, c.length, hold_to - c.length + 0.02), blend=0.0)
    # g1.3.394 날려 뜸: 맞는 순간 몸이 떠서(골반 +16cm, 발이 땅을 떠남) 뒤로 날아가다 등으로 떨어짐 — 게임이 2m 밀어 냄(balance knock.push)
    c = M.move(c, "pelvis", [(0.0, (0, 0, 0)), (0.04, (0, 0.07, 0)), (0.11, (0, AIR_UP, 0)), (0.2, (0, AIR_UP * 0.75, 0)),
                             (max(tl - 0.03, 0.22), (0, 0, 0)), (9.0, (0, 0, 0))])
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.03, (-16, 0, 0)), (0.09, (-30, 3, 0)), (0.2, (-12, 0, 0)), (0.32, (0, 0, 0))])
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (0.04, (-30, 0, 0)), (0.14, (-12, 0, 0)), (0.24, (0, 0, 0)),
                           (tl + 0.02, (0, 0, 0)), (tl + 0.1, (14, 0, 0)), (tl + 0.2, (0, 0, 0)), (tl + 0.45, (0, 20, 0)), (9.0, (0, 20, 0))])
    if knee_roll:
        c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (tl + 0.2, (0, 0, 0)), (tl + 0.45, (0, knee_roll, 0)), (9.0, (0, knee_roll, 0))])
    c = M.sink(c, [(0.0, (0, 0, 0)), (tl + 0.5, (0, 0, 0)), (tl + 0.75, (0, 0.006, 0)), (tl + 1.0, (0, -0.004, 0)), (tl + 1.25, (0, 0.006, 0))])
    c = floor_fix(c, 0.05, tl - 0.1)
    c = grip_fingers(c, cls)
    _, da, _, _ = idle_weapon_dirs(cls)
    d = body_dir(c)[min(int(round((tl + 0.2) * 30)), c.T - 1)]
    dl = _u(-d if cls == "b" else d)      # 누운 때 무기 방향(lay_weapon과 같음)
    w = np.clip(c.times / max(tl, 1e-3), 0.0, 1.0)[:, None]
    w = w * w * (3 - 2 * w)
    c = steer_path(c, cls, _u(np.asarray(da, float)[None] * (1 - w) + dl[None] * w))   # 날리는 동안 무기가 손 따라 홱 돌지 않게
    c = lay_weapon(c, cls, [(0.0, 0.0), (tl - 0.08, 0.0), (tl + 0.12, 1.0), (9.0, 1.0)])
    return finish_mc(c, cls), tl


def weapon_dir(c, cls):
    """장면마다 무기 축(모델 공간, 단위)."""
    G, _ = M.fk(c)
    return _u(M.qrot(G[f"hand_{HAND[cls]}"], np.repeat(weapon_axis(cls)[None], c.T, 0)))


def steer_weapon(c, cls, d0, t0, t1, fade=None, via=()):
    """t0초엔 d0(누운 때 무기 방향) → (via = [(t, 방향)] 들러) → t1초엔 서기 때 무기 방향으로 무기 축을 천천히 돌림
    (사이 장면에 손 따라 휘둘리지 않게)."""
    _, da, _, _ = idle_weapon_dirs(cls)
    keys = [(t0, _u(np.asarray(d0, float)))] + [(t, _u(np.asarray(v, float))) for t, v in via] + [(t1, _u(np.asarray(da, float)))]
    dirs = np.zeros((c.T, 3))
    for i, t in enumerate(c.times):
        if t <= keys[0][0]:
            dirs[i] = keys[0][1]
            continue
        if t >= keys[-1][0]:
            dirs[i] = keys[-1][1]
            continue
        k = max(j for j in range(len(keys) - 1) if keys[j][0] <= t)
        (ta, a), (tb, b) = keys[k], keys[k + 1]
        w = (t - ta) / max(tb - ta, 1e-3)
        w = w * w * (3 - 2 * w)
        om = np.arccos(np.clip(np.dot(a, b), -1, 1))
        dirs[i] = b if om < 1e-3 else (np.sin((1 - w) * om) * a + np.sin(w * om) * b) / np.sin(om)
    # 쥔 주먹은 무기가 아래팔과 거의 직각 — 원하는 방향에서 아래팔 성분을 빼야 손목이 꺾이지 않음(빼지 않으면 손목 한도가 무기를 홱 돌림).
    # 원하는 방향이 아래팔과 거의 나란하면 뺀 나머지가 이리저리 튀므로 앞 장면 방향을 이어 씀, 그리고 앞뒤 장면과 고르게.
    wk = ((0.0, 1.0), (9.0, 1.0)) if fade is None else ((0.0, 0.0), (0.1, 0.0), (0.3, 1.0), (fade[0], 1.0), (fade[1], 0.0), (9.0, 0.0))
    return steer_path(c, cls, dirs, wk, cone_end=None if fade is None else (t0 + (t1 - t0) * 0.5, t1))


def idle_cone(cls):
    """서기 동작에서 무기 축과 아래팔 사이 각의 cos(쥔 손목이 꺾인 만큼 — 끝에서 서기 쥔 손과 같아지게)."""
    i = M.load(IDLE[cls])
    return float(np.dot(weapon_dir(i, cls)[0], forearm(i, HAND[cls])[0]))


def cap_elev(c, cls, dirs, floor=0.06):
    """손 높이로는 무기 두 끝이 다 땅 위에 있을 수 없는 기울기를 잘라 냄(방위는 그대로) — 쪼그린 채 긴 지팡이를 세우면 물미가 땅을 뚫음."""
    _, P = M.fk(c)
    h = np.maximum(P[f"hand_{HAND[cls]}"][:, 1] - floor, 0.0)
    a, b = REACH[cls]
    hi = np.minimum(h / -b, 1.0) if b < 0 else np.ones(c.T)
    lo = -np.minimum(h / a, 1.0) if a > 0 else -np.ones(c.T)
    if cls == "m":
        lo = np.maximum(lo, -0.05)   # 지팡이는 등불을 아래로 거꾸로 들지 않음
    y = np.clip(dirs[:, 1], lo, hi)
    hz = dirs.copy()
    hz[:, 1] = 0.0
    n = np.linalg.norm(hz, axis=1, keepdims=True)
    hz = np.where(n > 1e-4, hz / np.maximum(n, 1e-6), np.array([[0.0, 0.0, -1.0]]))
    return hz * np.sqrt(np.maximum(1 - y * y, 0.0))[:, None] + np.array([0.0, 1.0, 0.0]) * y[:, None]


def steer_path(c, cls, dirs, wkeys=((0.0, 1.0), (9.0, 1.0)), cone_end=None):
    """무기 축을 dirs 쪽에 가장 가깝되 쥔 손목이 곧은 방향으로 — 무기 축과 손 +Y 사이 각(지팡이 60°·활 75°·대검 ≈90°)을
    아래팔과 지키며 아래팔 둘레로만 돌림. dirs가 아래팔과 거의 나란한 장면은 앞 장면 방향을 이어 씀, 앞뒤 장면과 고르게."""
    ca0 = float(np.dot(_u(weapon_axis(cls)), np.array([0.0, 1.0, 0.0])))
    ca = np.full(c.T, ca0)
    if cone_end is not None:   # (t0, t1): 이 동안 서기 때 쥔 손목 각으로 옮겨 감(끝에서 서기 동작과 같게 — 섞을 때 무기가 머리 위로 넘어가지 않게)
        w = np.clip((c.times - cone_end[0]) / max(cone_end[1] - cone_end[0], 1e-3), 0.0, 1.0)
        ca = ca0 * (1 - w) + idle_cone(cls) * w
    sa = np.sqrt(np.maximum(1.0 - ca * ca, 0.0))
    dirs = cap_elev(c, cls, _u(dirs))
    for _ in range(2):
        fa = forearm(c, HAND[cls])
        pr = np.zeros_like(dirs)
        prev = None
        for i in range(c.T):
            p = dirs[i] - np.dot(dirs[i], fa[i]) * fa[i]
            if np.linalg.norm(p) < 0.35 and prev is not None:
                p = prev - np.dot(prev, fa[i]) * fa[i]
            p = _u(p)
            if prev is not None:   # 한 장면에 14°보다 많이 돌지 않게(원하는 방향이 아래팔을 넘어가면 반대쪽으로 홱 뒤집히던 것)
                q = _u(prev - np.dot(prev, fa[i]) * fa[i])
                ang = np.arccos(np.clip(np.dot(q, p), -1, 1))
                lim = np.radians(14.0)
                if ang > lim:
                    ax = _u(np.cross(q, p)) if np.linalg.norm(np.cross(q, p)) > 1e-6 else fa[i]
                    p = _u(q * np.cos(lim) + np.cross(ax, q) * np.sin(lim))
            pr[i] = p
            prev = p
        k = np.array([1, 2, 3, 4, 3, 2, 1], float) / 16.0
        pr = _u(np.stack([np.convolve(np.pad(pr[:, j], 3, mode="edge"), k, mode="valid") for j in range(3)], 1))
        pr = _u(pr - np.sum(pr * fa, -1, keepdims=True) * fa)
        pr = ground_roll(c, cls, pr, fa, ca, sa)
        c = aim_weapon(c, cls, pr * sa[:, None] + fa * ca[:, None], list(wkeys))
    return c


REACH = {"m": (STAFF_TOP, STAFF_BOT), "h": (BOW_HALF, -BOW_HALF), "b": (SWORD_TIP, SWORD_POMMEL)}


def ground_roll(c, cls, pr, fa, ca, sa, floor=0.07):
    """무기 끝이 땅 밑으로 가는 장면만 아래팔 둘레로 돌려 땅 위로(손목은 그대로 곧게). 도는 각은 앞 장면과 이어지게 고르고
    한 장면에 20°까지만(반대쪽 답으로 홱 뒤집히지 않게). 391·392의 clear는 손을 IK로 들며 손 방향을 그대로 둬서 손목이 120~150° 꺾였음."""
    _, P = M.fk(c)
    h = P[f"hand_{HAND[cls]}"][:, 1]
    L = REACH[cls]
    cand = np.radians(np.arange(-180, 181, 10, dtype=float))
    th = np.zeros(c.T)
    prev = 0.0
    for i in range(c.T):
        dy = np.array([((pr[i] * np.cos(a) + np.cross(fa[i], pr[i]) * np.sin(a)) * sa[i] + fa[i] * ca[i])[1] for a in cand])
        lo = h[i] + np.minimum(dy * L[0], dy * L[1])
        ok = (lo >= floor) & ((dy >= -0.05) if cls == "m" else True)
        jump = np.abs((cand - prev + np.pi) % (2 * np.pi) - np.pi)
        if ok.any():
            cost = np.abs(cand) + 3.0 * jump
            cost[~ok] = 1e9
            want = float(cand[int(np.argmin(cost))])
        else:
            want = float(cand[int(np.argmax(lo - 0.02 * jump))])
        d = (want - prev + np.pi) % (2 * np.pi) - np.pi
        prev = prev + float(np.clip(d, -np.radians(20), np.radians(20)))
        th[i] = prev
    th = np.convolve(np.pad(th, 2, mode="edge"), np.array([1, 2, 3, 2, 1], float) / 9.0, mode="valid")
    return _u(pr * np.cos(th)[:, None] + np.cross(fa, pr) * np.sin(th)[:, None])


def lift_hand(c, cls, floor=0.02, ramp=0.0, mask=None):
    """그래도 무기 끝이 땅 밑인 장면(손이 땅 가까이)만 팔째 들어 올림 — 손은 아래팔을 따라 돌아 손목이 그대로.
    팔꿈치 방향: 누운·앉은 동안(골반 0.5m 아래)은 위로(땅 쪽으로 굽히면 팔이 뒤집혀 무기가 섬), 선 동안은 아래로."""
    s = HAND[cls]
    for _ in range(4):
        _, P = M.fk(c)
        pen = np.clip(floor - lowest(c, cls), 0.0, None)
        if mask is not None:
            pen = pen * ((mask > 0.98) | (pen > 0.04))   # 짚은 동안은 짚은 끝이 땅에 살짝 닿는 것은 두고, 깊이 뚫는 장면만 듦
        if pen.max() < 0.005:
            break
        n = len(pen)
        q = np.array([pen[max(0, i - 3):i + 4].max() for i in range(n)])
        q = np.convolve(np.pad(q, 2, mode="edge"), np.array([1, 2, 3, 2, 1], float) / 9.0, mode="valid")
        w = np.clip(q / 0.015, 0.0, 1.0) * (np.clip(c.times / ramp, 0.0, 1.0) if ramp > 0 else 1.0)
        tgt = P[f"hand_{s}"] + np.stack([np.zeros(n), q + 0.005 * (q > 0), np.zeros(n)], 1)
        low = np.clip((0.55 - P["pelvis"][:, 1]) / 0.1, 0.0, 1.0)
        down = (-0.6, -1.0, -0.3) if s == "r" else (0.6, -1.0, -0.3)
        # 조금 드는 것이라 손 방향은 그대로(무기 방향 그대로 위로 옮김) — 방향까지 아래팔을 따르게 하면 누운 팔이 돌며 무기가 섰음
        c = M.reach(c, s, [(t, tuple(tgt[i]), float(w[i] * low[i])) for i, t in enumerate(c.times)], pole=(0.0, 1.0, 0.0), keep_hand=True)
        c = M.reach(c, s, [(t, tuple(tgt[i]), float(w[i] * (1 - low[i]))) for i, t in enumerate(c.times)], pole=down, keep_hand=True)
    return c


def finish_mc(c, cls, ramp=0.0, mask=None):
    """실제 사람 기록 동작의 마지막 손질: 무기는 steer_path가 손목 곧게·땅 위로 정했으니 손목 한도·땅 피하기를 다시 돌리지 않고
    (그것이 손목을 다시 꺾었음) 빈손 손목만 80° 안, 무기 끝이 그래도 땅 밑이면 팔째 들기."""
    off = "l" if HAND[cls] == "r" else "r"
    c = limit_wrist(c, off, 80.0)
    c = lift_hand(c, cls, ramp=ramp, mask=mask)
    return limit_wrist(c, HAND[cls], 55.0, mask)   # 손을 든 장면이 손목을 조금 꺾을 수 있어 마지막에 한 번 더(땅 위 확인은 재기에서)


def rise_mc(cls, kc, ks):
    """누운 끝 자세에서 실제 사람 일어남(140_09: 손 짚지 않고 윗몸을 일으켜 앉음 → 두 발을 엉덩이 밑으로 당겨 쪼그림 → 튀어 섬)을
    도막마다 ks = (앉기, 쪼그리기, 서기) 배 빠르게. 서는 도막부터 싸울 자세로 섞음(선 다음에 자세를 잡지 않게).
    (88_04 앞으로 몸 실어 서기는 원본이 서며 145° 돌아 윗몸이 크게 휘둘려 뺌.) 무기 든 손은 carry_hand로 고르게 옮김."""
    src = cmu("140_09", 1.3, 4.3)
    parts = [M.speed(M.seg(src, 0.0, 1.1), ks[0]), M.speed(M.seg(src, 1.1, 2.4), ks[1]), M.speed(M.seg(src, 2.4, 3.0), ks[2])]
    body = M.cat(M.cat(parts[0], parts[1], blend=0.0), parts[2], blend=0.0)
    lie = M.hold(kc, kc.length, 0.04)
    body = align_after(lie, body)
    c = M.cat(lie, body, blend=0.08)
    c = home(c, 0.15, c.length)
    stance = c.length - parts[2].length * 0.85
    c = M.cat(c, M.hold(M.load(IDLE[cls]), 0.0, 0.2), blend=c.length - stance)
    c = floor_fix(c, 0.05, 0.0)
    c = grip_fingers(c, cls)
    c = lay_weapon(c, cls, [(0.0, 1.0), (0.1, 1.0), (0.3, 0.0)])
    c = carry_hand(c, cls, 0.06, stance, (stance, stance + 0.22))
    # 긴 지팡이는 쪼그린 동안 등불을 어깨 뒤 위로 메듯(앞으로 눕히면 창처럼 보이고, 일찍 세우면 물미가 땅을 뚫음)
    via = [(stance - 0.25, (-0.2, 0.5, -0.84))] if cls == "m" else []
    c = steer_weapon(c, cls, weapon_dir(kc, cls)[-1], 0.1, stance + 0.1, fade=(stance + 0.02, stance + 0.24), via=via)   # 뒤쪽은 서기 동작(겨눔)으로 섞이는 몸을 그대로 따름
    return finish_mc(c, cls, ramp=0.15)   # 첫 장면은 넘어짐 끝과 같게(들어 올림은 천천히)


def carry_hand(c, cls, t0, t1, out):
    """무기 든 손을 누운 때 자리(몸 옆 땅)에서 싸울 자세 자리까지 골반을 따라 고르게 옮김(IK) — 원본 기록의 팔은 빈손으로
    휘둘러 무기가 한 장면에 80~150°씩 홱 돌았음. 가운데쯤엔 손이 엉덩이 옆 낮게 지나감(몸을 뚫지 않게)."""
    s = HAND[cls]
    _, P = M.fk(c)
    pel = P["pelvis"]
    r0 = P[f"hand_{s}"][0] - pel[0]
    r1 = P[f"hand_{s}"][-1] - pel[-1]
    side = 1.0 if s == "l" else -1.0
    mid = np.array([0.32 * side, 0.05, 0.12]) if cls != "m" else np.array([0.2 * side, 0.42, 0.22])   # 점등사: 가슴 앞(지팡이를 어깨 뒤로 메듯)
    w = np.clip((c.times - t0) / max(t1 - t0, 1e-3), 0.0, 1.0)
    w = w * w * (3 - 2 * w)
    a = np.clip(w * 2.0, 0.0, 1.0)[:, None]
    b = np.clip(w * 2.0 - 1.0, 0.0, 1.0)[:, None]
    rel = np.where(w[:, None] < 0.5, r0 * (1 - a) + mid * a, mid * (1 - b) + r1 * b)
    tgt = pel + rel
    tgt[:, 1] = np.maximum(tgt[:, 1], 0.08)
    wt = np.clip(c.times / 0.06, 0.0, 1.0) * np.clip((out[1] - c.times) / max(out[1] - out[0], 1e-3), 0.0, 1.0)
    pole = (-0.8, -0.6, -0.3) if s == "r" else (0.8, -0.6, -0.3)
    return M.reach(c, s, [(t, tuple(tgt[i]), float(wt[i])) for i, t in enumerate(c.times)],
                   pole=pole, keep_hand=False)


AIR_UP = 0.16                                   ## 날려 뜨는 높이(골반, m) — g1.3.394
KNOCK_K = {"b": 0.95, "h": 1.12, "m": 1.05}    ## 넘어지는 빠르기(파수꾼 무겁게)
RISE_K = {"b": (3.4, 4.6, 2.6), "h": (3.8, 5.0, 3.0), "m": (3.5, 4.8, 2.8)}   ## 일으켜 앉기·쪼그리기·서기 빠르기(원본 1.1·1.3·0.6초)
KNOCK_HOLD = 0.8                                 ## 넘어짐 동작 길이(누운 채 숨까지) — balance knock.time 0.75와 맞춤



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


# ---------------------------------------------------------------- g1.3.394 일어나는 몸을 직업마다(실제 사람 기록 셋)
# 393은 세 직업이 같은 기록(140_09)으로 나란히 같은 박자·같은 자세로 일어남 — 391의 교훈(「무기만 다르다」)을 어김.
#   파수꾼 = 140_03(윗몸 일으켜 한 무릎 꿇고 섬) + 대검 끝을 앞 땅에 짚고 두 손으로 자루를 눌러 버티며 일어남(머리 위로 들지 않음:
#            누운 채 발 쪽으로 눕혀 둔 칼끝이 땅을 따라 앞으로 미끄러져 박힘 → 손이 칼 길이만큼 떨어진 구 위로만 오름)
#   길잡이 = 90_01(뒤로 짚고 넘어 구름) — 누운 데서 다리를 머리 위로 넘겨 손으로 땅을 밀고 쪼그려 내려섬, 몸이 뒤로 ROLL_H m 감
#            (게임도 일어나는 동안 같은 거리를 같은 박자로 옮김 — balance knock.rise_move.hunter)
#   점등사 = 140_09(손 안 짚고 일으켜 쪼그렸다 섬) + 지팡이 물미를 오른쪽 앞 땅에 짚고 붙잡고 일어남(393의 「앞으로 눕힌 창」 없앰)

def hand_point(c, cls):
    """장면마다 무기 쥔 자리(대검 = 손바닥 날 줄 점, 지팡이 = 주먹 구멍, 활 = 손잡이)."""
    G, P = M.fk(c)
    s = HAND[cls]
    off = {"b": _sword_frame()[2], "m": np.asarray(A.R_GRIP, float), "h": np.asarray(A.BOW_GRIP, float)}[cls]
    return P[f"hand_{s}"] + M.qrot(G[f"hand_{s}"], np.repeat(np.asarray(off, float)[None], c.T, 0))


def best_anchor(H, R, sel, box):
    """sel 장면 동안 손(H)에서 무기 길이 R만큼 떨어진 땅 위 한 점 — box = (x0, x1, z0, z1) 안 격자에서 |H − 점| − R 제곱 합이 가장 작은 곳."""
    best, bp = 1e9, None
    for x in np.arange(box[0], box[1] + 1e-6, 0.05):
        for z in np.arange(box[2], box[3] + 1e-6, 0.05):
            p = np.array([x, 0.0, z])
            e = np.sum((np.linalg.norm(H[sel] - p, axis=1) - R) ** 2)
            if e < best:
                best, bp = e, p
    return bp


def lean_on(c, cls, anchor, R, wkeys, rel=None, rel_w=None):
    """무기 한 끝(대검 끝·지팡이 물미)을 땅의 anchor 점(장면마다, T×3)에 두고 손은 그 점에서 R m 떨어진 구 위에서
    지금 손 쪽을 따라감 — 무기를 짚고 버팀. 무기 축은 손 → 짚은 점(대검) / 짚은 점 → 손(지팡이).
    rel = 골반에서 손이 갈 자리(가슴 앞 — 원본 기록의 손은 땅을 짚어 무기가 땅에 납작해짐), rel_w = 그 무게(장면마다)."""
    H = hand_point(c, cls)
    if rel is not None:
        _, P = M.fk(c)
        H = H * (1 - rel_w[:, None]) + (P["pelvis"] + np.asarray(rel, float)) * rel_w[:, None]
    k = np.array([1, 2, 3, 2, 1], float) / 9.0
    H = np.stack([np.convolve(np.pad(H[:, j], 2, mode="edge"), k, mode="valid") for j in range(3)], 1)
    u = _u(H - anchor)
    G = anchor + u * R
    ks = lambda v: [(t, tuple(v[i])) for i, t in enumerate(c.times)]  # noqa: E731
    if cls == "b":   # 팔꿈치를 옆으로 — 아래팔이 안쪽을 향해 아래로 박힌 칼과 직각(쥔 주먹)
        return sword_plant(c, ks(G), ks(-u), wkeys, left=True, pole=(-1.0, 0.1, -0.3))
    return staff_plant(c, ks(anchor), ks(G), wkeys)


def grip_elbow(c, side, w, it=2):
    """쥔 손(무기 방향)은 그대로 두고 팔꿈치만 옮겨 아래팔이 손 +Y 쪽을 향하게 — 손목이 곧게(w = 장면마다 무게).
    무기를 짚은 채로는 손목 한도로 손을 돌릴 수 없어(짚은 끝이 떨어짐) 팔꿈치 쪽을 맞춤. 팔꿈치 자리 = 손목 − 아래팔 길이 × 손 +Y."""
    for _ in range(it):
        G, P = M.fk(c)
        W = P[f"hand_{side}"]
        S = P[f"upperarm_{side}"]
        b = np.linalg.norm(W - P[f"lowerarm_{side}"], axis=1, keepdims=True)
        hy = _u(M.qrot(G[f"hand_{side}"], np.repeat(np.array([[0.0, 1.0, 0.0]]), c.T, 0)))
        pole = (W - b * hy) - S
        c = M.reach(c, side, [(t, tuple(W[i]), float(w[i])) for i, t in enumerate(c.times)], pole=pole, keep_hand=True)
    return c


def parts_body(name, cuts, ks):
    src = cmu(name, cuts[0], cuts[-1])
    ps = [M.speed(M.seg(src, a - cuts[0], b - cuts[0]), k) for a, b, k in zip(cuts[:-1], cuts[1:], ks)]
    body = ps[0]
    for p in ps[1:]:
        body = M.cat(body, p, blend=0.0)
    return body, ps


def rise_lean(cls, kc, name, cuts, ks, box, rel, lean_from=0.12, keep=0.0):
    """누운 끝 → 실제 사람 일어남(cuts 도막마다 ks배) → 마지막 도막부터 싸울 자세로 섞음. 그동안 무기를 땅에 짚고 버팀(lean_on)."""
    body, ps = parts_body(name, cuts, ks)
    lie = M.hold(kc, kc.length, 0.04)
    body = align_after(lie, body)
    c = M.cat(lie, body, blend=0.08)
    c = home(c, 0.15, c.length)
    stance = c.length - ps[-1].length * 0.85
    c = M.cat(c, M.hold(M.load(IDLE[cls]), 0.0, 0.2), blend=c.length - stance)
    c = floor_fix(c, 0.05, 0.0)
    c = grip_fingers(c, cls)
    c = lay_weapon(c, cls, [(0.0, 1.0), (0.1, 1.0), (0.3, 0.0)])
    R = SWORD_TIP if cls == "b" else abs(M.STAFF_BOTTOM)
    rw = np.clip((c.times - 0.12) / 0.3, 0.0, 1.0) * np.clip((stance + 0.1 - c.times) / 0.2, 0.0, 1.0)
    rw = rw * rw * (3 - 2 * rw)
    _, P = M.fk(c)
    H = hand_point(c, cls) * (1 - rw[:, None]) + (P["pelvis"] + np.asarray(rel, float)) * rw[:, None]
    sel = (c.times > 0.3) & (c.times < stance)
    a = best_anchor(H, R, sel, box)
    a0 = (weapon_ends(c, cls)[0] if cls == "b" else weapon_ends(c, cls)[1])[0].copy()   # 누운 때 칼끝·물미
    a0[1] = 0.0
    w = np.clip((c.times - 0.05) / 0.35, 0.0, 1.0)[:, None]
    w = w * w * (3 - 2 * w)
    anchor = a0 * (1 - w) + a * w     # 누운 때 자리에서 땅을 따라 미끄러져 짚는 자리로
    off = stance + keep
    lk = [(0.0, 0.0), (lean_from, 0.0), (lean_from + 0.18, 1.0), (off, 1.0), (off + 0.2, 0.0), (9.0, 0.0)]
    c = lean_on(c, cls, anchor, R, lk, rel, rw)
    print(f"  {cls} 짚는 점 {np.round(a, 2)}  일어남 {c.length:.2f}초  서는 때 {stance:.2f}")
    pw = cv(c, lk)[:, 0]
    c = finish_mc(c, cls, ramp=0.15, mask=1.0 - pw)
    # g1.3.395: 짚는 동안·짚고 놓는 장면에 손목이 76~132° 꺾이던 것 — 손(무기 방향)은 두고 팔꿈치로 맞춤, 그 사이 물미가 땅을 뚫는 장면은 팔째 듦
    for _ in range(2):
        wd = wrist_deg(c, HAND[cls])
        w2 = np.maximum(pw, np.clip((wd - 30.0) / 15.0, 0.0, 1.0))
        w2 = np.array([w2[max(0, i - 2):i + 3].max() for i in range(c.T)]) * np.clip((c.times - 0.14) / 0.1, 0.0, 1.0)   # 첫 장면들은 넘어짐 끝과 같게
        c = grip_elbow(c, HAND[cls], w2)
        c = lift_hand(c, cls, mask=1.0 - pw)
    return grip_elbow(c, HAND[cls], w2, it=1)


ROLL_H = (2.24, 0.05, 0.62)   ## 길잡이 구르며 일어남: 게임이 몸을 뒤로 옮기는 거리(m)·시작·끝(초, 동작 빠르기 1) — balance knock.rise_move.hunter와 같게


def roll_move(t):
    d, a, b = ROLL_H
    w = np.clip((np.asarray(t, float) - a) / (b - a), 0.0, 1.0)
    return d * w * w * (3 - 2 * w)


def rise_roll_h(kc, k=1.7, cuts=(3.38, 5.0)):
    """길잡이 — 뒤로 짚고 넘어 구르며 일어남(90_01): 다리를 머리 위로 넘기고 두 손으로 땅을 밀어 쪼그려 내려서 바로 활을 낮게 쥔 채 섬.
    몸이 실제로 뒤로 가는 만큼 게임이 옮기므로(roll_move) 동작 안의 골반은 그만큼 앞으로 되돌려 둠 → 화면의 몸 = 기록 그대로."""
    body = M.speed(cmu("90_01", cuts[0], cuts[1]), k)
    lie = M.hold(kc, kc.length, 0.04)
    body = align_after(lie, body)
    c = M.cat(lie, body, blend=0.12)
    _, P = M.fk(c)
    print(f"  h 구르기 전 골반 z {P['pelvis'][0, 2]:+.2f} → 끝 {P['pelvis'][-1, 2]:+.2f}(게임이 옮기는 거리 {ROLL_H[0]})")
    c = M.move(c, "pelvis", [(t, (0.0, 0.0, float(roll_move(t)))) for t in c.times])
    c = home(c, 0.1, c.length)
    stance = c.length - 0.18
    c = M.cat(c, M.hold(M.load(IDLE["h"]), 0.0, 0.2), blend=c.length - stance)
    c = floor_fix(c, 0.04, 0.0)
    c = grip_fingers(c, "h")
    c = lay_weapon(c, "h", [(0.0, 1.0), (0.08, 1.0), (0.2, 0.0)])
    c = steer_weapon(c, "h", weapon_dir(kc, "h")[-1], 0.1, stance + 0.1, fade=(stance + 0.02, stance + 0.2))
    return finish_mc(c, "h", ramp=0.15)


def bake():
    out = {"x_stag_b": stagger_b(), "x_stag_h": stagger_h(), "x_stag_m": stagger_m()}
    for _c in "bhm":   # g1.3.393: 실제 사람 기록으로(옛 knock_*·rise_*는 비교용으로 남김)
        out["x_knock_" + _c], _tl = knock_mc(_c, KNOCK_K[_c], KNOCK_HOLD, {"b": -10.0, "h": 14.0, "m": 10.0}[_c])
    # g1.3.394: 일어나는 몸을 직업마다
    out["x_rise_b"] = rise_lean("b", out["x_knock_b"], "140_03", (2.3, 3.6, 4.6, 5.2, 6.1), (4.0, 3.2, 4.5, 3.0), (-0.35, 0.0, 0.9, 1.3), (-0.12, 0.42, 0.38))
    out["x_rise_h"] = rise_roll_h(out["x_knock_h"])
    out["x_rise_m"] = rise_lean("m", out["x_knock_m"], "140_09", (1.3, 2.4, 3.7, 4.3), RISE_K["m"], (-0.45, -0.2, 0.5, 0.85), (-0.2, 0.7, 0.25))
    return out


if __name__ != "hurt":   # 실행·미리보기(exec)일 때만 굽는다 — import hurt(forge/show.py 등)는 도우미만 씀(g1.3.397)
    out = bake()

if __name__ == "__main__":
    for k_, v in out.items():
        lo = lowest(v, k_[-1])
        for t0, t1 in PLANT_B.get(k_, []):
            lo[(v.times >= t0) & (v.times <= t1)] = 1.0   # 일부러 박은 동안은 빼고 잼
        print(f"{k_:10s} {v.length:4.2f}초  무기 끝 가장 낮음 {lo.min():+.3f}m  땅 밑 장면 {np.mean(lo < -0.01) * 100:3.0f}%")
    if "--dry" not in sys.argv:
        M.write(out)
