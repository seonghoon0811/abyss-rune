"""맞기·넘어짐·일어나기(g1.3.390) — 직업마다 무기를 쥔 채로.

규칙(balance player.hurt, 기획서 스레드 12-23 답): 보통 맞음은 안 멈춤(CharacterModel.hurt — 윗몸만 움찔), 정예 이상이 최대 생명 15%를
넘게 친 한 방에 0.4초 비틀거림(x_stag_*), 보스·네임드의 찍기·도약·돌진에 넘어져 누웠다가(x_knock_*) 일어남(x_rise_*).
누운 채 대시를 누르면 대시 동작으로 구르며 일어난다(따로 굽지 않음).

참고: 로스트아크(넘어짐 → 누움 → 일어날 때 무적, 스페이스로 구르며 기상), 패스 오브 엑자일 2(가벼운 기절 = 하던 동작이 짧게 끊김),
gamedeveloper 「맞는 동작은 섞는 시간 0으로 바로 시작해 천천히 끝나야 둥둥 떠 보이지 않는다」.

재료: 모션 자료 묶음(/mnt/project-files/motion-1223/bank/motion_bank.glb, 저장소에 안 올림 — 환경 변수 MOTION_BANK로 바꿀 수 있음)의
b_knocked(Quaternius UAL2 Hit_Knockback, CC0)·b_wake(UAL2 LayToIdle, CC0). 둘 다 CC0라 이름 밝힐 의무 없음.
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


def lay_weapon(c, cls, wkeys):
    """누운 동안 무기를 몸 옆 땅 위에 눕힌다(wkeys = [(t, 무게)]): 지팡이는 등불을 머리 쪽으로, 활은 몸과 나란히 납작하게,
    대검은 날을 발 쪽으로 면을 위로."""
    d = body_dir(c)
    up = np.array([0.0, 1.0, 0.0])
    side = _u(np.cross(up, d))   # 몸의 왼쪽(모델 +x가 왼쪽 — 누우면 방향이 바뀌므로 장면마다)
    ks = lambda v: [(t, tuple(v[i])) for i, t in enumerate(c.times)]  # noqa: E731
    if cls == "m":
        return M.orient(c, "hand_r", M.STAFF_UP, ks(d), (0.0, 1.0, 0.0), ks(np.repeat(up[None], c.T, 0)), weight_keys=wkeys)
    if cls == "h":
        return M.orient(c, "hand_l", A.BOW_AXIS, ks(d), A.BOW_FWD, ks(side), weight_keys=wkeys)
    blade, flat, _ = _sword_frame()
    return M.orient(c, "hand_r", blade, ks(-d), flat, ks(np.repeat(up[None], c.T, 0)), weight_keys=wkeys)


def clear(c, cls, floor=0.03):
    """무기 끝이 땅(floor) 밑으로 들어가는 장면만 무기 손을 그만큼 들어 올린다(M.staff_clear를 세 무기로)."""
    s = HAND[cls]
    for _ in range(3):
        _, P = M.fk(c)
        pen = np.clip(floor - lowest(c, cls), 0.0, None)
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


def stagger(cls):
    """비틀거림 0.7초(규칙 0.4초 묶임 + 풀림): 섞는 시간 없이 0.07초에 윗몸이 뒤로 26° 꺾이고 골반이 뒤로 밀리며 →
    0.1~0.28초에 오른발을 뒤로 한 걸음(28cm) 디뎌 버팀, 윗몸이 옆으로 틀림(머리가 늦게 따라옴) → 0.45초부터 서기 자세로(발은 제자리로 끌어옴).
    첫 판(윗몸 18°·발 그대로)은 게임 시점에서 거의 안 보였음. 무기는 쥔 채 몸을 따라감."""
    c = M.hold(M.load(IDLE[cls]), 0.0, 0.7)
    tw = {"b": -22, "h": 20, "m": -20}[cls]   # 둘째 판: 위에서 내려다보는 게임 시점에선 뒤로 젖힘이 잘 안 보여 몸을 옆으로 크게 틀고 기울임
    c = step(c, "r", [(0.0, (0, 0, 0)), (0.08, (0, 0.0, 0)), (0.17, (0.03, 0.1, -0.2)), (0.26, (0.05, 0.0, -0.36)), (0.48, (0.05, 0.0, -0.36)),
                      (0.58, (0.02, 0.06, -0.15)), (0.68, (0, 0, 0))])
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.06, (0, -0.06, -0.14)), (0.26, (0.03, -0.13, -0.22)), (0.48, (0.02, -0.1, -0.18)), (0.7, (0, 0, 0))])
    c = M.turn_spread(c, SPINE, [(0.0, (0, 0, 0)), (0.06, (-28, tw * 0.5, 10)), (0.18, (-20, tw, 14)), (0.34, (-8, tw * 0.6, 6)), (0.7, (0, 0, 0))])
    c = M.turn(c, "Head", [(0.0, (0, 0, 0)), (0.08, (-26, 0, 0)), (0.22, (-8, -tw * 0.5, 6)), (0.45, (5, 0, 0)), (0.7, (0, 0, 0))])
    if cls == "m":
        c = M.staff_clear(c)
    return clear(c, cls)


def knock(cls):
    """넘어짐 1.2초(규칙 time): 0.1초 만에 맞은 자세로 → 뒤로 날려 0.45초쯤 등으로 떨어짐 → 누움(숨만). 무기는 떨어지는 동안
    손에 쥔 채 휘둘리다 땅에 닿는 0.26~0.44초에 몸 옆 땅 위로 눕힌다(늦게 눕히면 떨어지는 동안 지팡이 물미가 땅을 45cm 뚫었음)."""
    k = M.load("b_knocked", BANK)
    _, Pk = M.fk(k)
    hop = np.clip(Pk["pelvis"][:, 1] - 0.93, 0.0, None) * 0.9   # 원본은 서기보다 골반이 30cm 넘게 뛰어올라 「뛰는」 것처럼 보임 → 덜 뜨게
    k = M.move(k, "pelvis", [(t, (0.0, -float(hop[i]), 0.0)) for i, t in enumerate(k.times)])
    c = M.cat(M.hold(M.load(IDLE[cls]), 0.0, 0.06), k, blend=0.1)
    c = M.cat(c, M.hold(k, k.length, 1.2 - c.length + 0.05), blend=0.0)
    c = M.retime(c, 1.2) if abs(c.length - 1.2) > 0.02 else c
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.7, (0, 0, 0)), (0.85, (0, 0.006, 0)), (1.0, (0, -0.004, 0)), (1.2, (0, 0.006, 0))])   # 누워 숨
    c = grip_fingers(c, cls)
    c = lay_weapon(c, cls, [(0.0, 0.0), (0.26, 0.0), (0.44, 1.0), (1.2, 1.0)])
    return clear(c, cls)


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


def rise(cls):
    """일어남(규칙 rise초, 화면은 빠르기로 맞춤): 누운 자세에서 팔로 짚고 무릎을 세워 일어섬(b_wake) → 끝 0.3초에 그 직업 서기 자세로.
    무기는 손이 땅을 짚는 동안(앞 0.45초) 땅 위에 눕혀 두고, 몸을 세우는 0.45~0.95초에 서기 때 쥔 방향으로 돌려 세움
    (지팡이는 곧추 세워 짚고 일어나는 꼴). 첫 판은 그 사이 원본 손 방향을 따라 지팡이가 가슴 높이에 가로로 누웠음."""
    w = M.load("b_wake", BANK)
    c = M.cat(w, M.hold(M.load(IDLE[cls]), 0.0, 0.35), blend=0.3)
    c = grip_fingers(c, cls)
    la, da, lb, db = idle_weapon_dirs(cls)
    c = M.orient(c, f"hand_{HAND[cls]}", la, [(0, tuple(da))], lb, [(0, tuple(db))], weight_keys=[(0.0, 0.0), (0.45, 0.0), (0.95, 1.0), (9.0, 1.0)])
    c = lay_weapon(c, cls, [(0.0, 1.0), (0.42, 1.0), (0.7, 0.0)])
    return clear(c, cls)


out = {}
for cl in ("b", "h", "m"):
    out[f"x_stag_{cl}"] = stagger(cl)
    out[f"x_knock_{cl}"] = knock(cl)
    out[f"x_rise_{cl}"] = rise(cl)

if __name__ == "__main__":
    for k_, v in out.items():
        lo = lowest(v, k_[-1])
        print(f"{k_:10s} {v.length:4.2f}초  무기 끝 가장 낮음 {lo.min():+.3f}m  땅 밑 장면 {np.mean(lo < -0.01) * 100:3.0f}%")
    if "--dry" not in sys.argv:
        M.write(out)
