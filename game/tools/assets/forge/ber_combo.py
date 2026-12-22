"""파수꾼 평타 1·2·3타 다시 짓기(g1.3.265 다듬기 — 성훈 님 12-22 「모션 진짜 개거지같은데」「다리도 무슨 모이고 이상하고」).

게임 안 발 기록(tests/move_film.gd → <out>.csv)으로 잰 원인:
- 1타 heavy_a: 허리가 −13° → −112°(감기) → +120°로 0.2초 만에 몸을 통째로 232° 돌리고(가슴은 뒤를 봄 +187°),
  골반이 0.91 → 0.52m(39cm) 주저앉는다. 오른발이 한 장면(0.033초)에 1.14m 앞으로 순간 이동(초속 35m).
- 2타 heavy_c: 웅크린 채 한 바퀴(−113° → −462°), 왼발 초속 22m. 1타 끝과 2타 처음의 허리가 228° 어긋나 이음매에서 몸이 튐.
- 3타 m_sword_attack_rm: 원래 앞으로 나가는(뿌리 이동) 동작을 제자리에서 틀어 왼발이 땅에 붙은 채 0.7m 뒤로 끌림.
쿼터뷰 위에서는 「몸이 바닥에서 팽이처럼 돌다 엎어지는」 것으로 보였다(게임 화면 78~107장면).

새로 짓는 방법(작가 동작의 팔·칼 궤적은 가슴 기준으로 그대로 두고 몸만 바로잡음):
- 허리·가슴 방향을 줄여 다시 그림: 1타 = 오른쪽으로 감았다(가슴 −30°) 왼쪽으로 크게 벰(끝 +60°),
  2타 = 1타 끝 자세에서 이어 되받아 오른쪽으로 벰(끝 −40°), 맞는 순간 가슴이 앞(±10°)을 봄.
- 웅크림은 원래의 45%(가장 낮을 때 약 0.73m)만.
- 두 발은 3타 시작 자세(왼발 앞·오른발 뒤, 어깨너비)에 디딘 채 — 서기에서 들어갈 때만 한 걸음 들어 옮김.
- 3타는 오른발 내딛고 왼발 빼는 자리 바꿈을 발을 들어 옮기는 걸음으로(끌림 없앰).
결과 이름 b_atk1·b_atk2·b_atk3 + 내딛는 짝 b_atk1s·2s·3s(heavy_a·heavy_c는 노예상 적이 그대로 씀 — 덮어쓰지 않음).

  cd game/tools/assets && python3 forge/ber_combo.py [--write]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402
import loco_v2 as L  # noqa: E402

SPINE3 = ["spine_01", "spine_02", "spine_03"]
STANCE = {"l": (0.21, -0.0, 0.1), "r": (-0.15, 0.0, -0.3)}   ## 디딘 자세(모델 공간 x·z, y는 발 높이로 채움) — 3타 시작 자세와 같게


def chest_yaw(P):
    v = P["clavicle_l"] - P["clavicle_r"]
    return np.degrees(np.unwrap(np.arctan2(-v[:, 2], v[:, 0])))


def _foot_fix(c, idle):
    """발 방향을 서기(gs_idle) 첫 장면의 모델 공간 방향으로 고정(디딘 발이 몸 따라 비틀리지 않게) + 발볼 펴기."""
    Gi, _ = M.fk(idle)
    G, _ = M.fk(c)
    out = c.copy()
    for s in ("l", "r"):
        g0 = np.repeat(Gi[f"foot_{s}"][:1], c.T, 0)
        out.rot[f"foot_{s}"] = M.qnorm(M.qmul(M.qinv(G[f"calf_{s}"]), g0))
        out.rot[f"ball_{s}"] = np.repeat(idle.rot[f"ball_{s}"][:1], c.T, 0)
    return out


def _plant(c, targets, step=None):
    """두 발을 targets 자리에 디딤(다리 IK, 무릎은 앞). step = (t0, t1, 시작 자리 dict) — 그 사이 발을 들어 옮김."""
    _, P = M.fk(c)
    for s in ("l", "r"):
        goal = np.array(targets[s], float)
        keys = []
        for i, t in enumerate(c.times):
            q = goal.copy()
            if step is not None:
                t0, t1, start = step
                if t < t1:
                    f = float(np.clip((t - t0) / (t1 - t0), 0.0, 1.0))
                    if s == "r":   # 뒷발 먼저, 앞발 나중
                        f = float(np.clip(f / 0.7, 0.0, 1.0))
                    else:
                        f = float(np.clip((f - 0.35) / 0.65, 0.0, 1.0))
                    e = f * f * (3 - 2 * f)
                    p0 = np.array(start[s], float)
                    q = p0 * (1 - e) + goal * e
                    q[1] += min(0.08, 0.03 + 0.25 * float(np.hypot(*(goal - p0)[[0, 2]]))) * np.sin(np.pi * f)
            keys.append((t, tuple(q), 1.0))
        side = 1.0 if s == "l" else -1.0
        c = M._ik(c, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis", keys, (0.15 * side, 0.0, 1.0), False)
    return c


def hit(src, hip0, chest0, k_hip, k_chest, crouch=0.45, step=None, lean_max=22.0):
    c = M.load(src)
    idle = M.load("gs_idle")
    _, P = M.fk(c)
    hy = M.hip_yaw(c)
    cy = chest_yaw(P)
    want_hip = hip0 + k_hip * (hy - hy[0])
    want_chest = chest0 + k_chest * (cy - cy[0])
    # 1) 허리 방향
    c = M.face(c, [(t, float(want_hip[i])) for i, t in enumerate(c.times)])
    # 2) 가슴 방향(몸통 세 마디에 나눠)
    _, P = M.fk(c)
    d = want_chest - chest_yaw(P)
    c = M.turn_spread(c, SPINE3, [(t, (0.0, float(d[i]), 0.0)) for i, t in enumerate(c.times)])
    # 3) 웅크림 줄임(골반만 올림 — 발은 아래에서 다시 디딤)
    _, P = M.fk(c)
    y = P["pelvis"][:, 1]
    y0 = 0.91
    lift = (y0 - y) * (1.0 - crouch)
    c = M.move(c, "pelvis", [(t, (0.0, float(lift[i]), 0.0)) for i, t in enumerate(c.times)])
    # 4) 숙임 줄임(골반→목이 lean_max°를 넘는 만큼, 기운 쪽의 반대로 세움 — 몸이 돌아 있어도 기운 방향 그대로)
    for _ in range(4):   # 마디가 골반 위에 있어 한 번에 다 서지 않음 — 되풀이
        c = unlean(c, lean_max)
        if lean_curve(c).max() < lean_max + 2.0:
            break
    # 5) 두 발 디딤 + 발 방향 고정
    _, P = M.fk(c)
    fy = {s: float(np.median(M.fk(idle)[1][f"foot_{s}"][:, 1])) for s in ("l", "r")}
    tg = {s: (STANCE[s][0], fy[s], STANCE[s][2]) for s in ("l", "r")}
    c = _plant(c, tg, step)
    return _foot_fix(c, idle)


def unlean(c, lean_max):
    _, P = M.fk(c)
    v = P["neck_01"] - P["pelvis"]
    vn = v / np.linalg.norm(v, axis=1, keepdims=True)
    tilt = np.degrees(np.arccos(np.clip(vn[:, 1], -1, 1)))
    ex = np.maximum(tilt - lean_max, 0.0)
    ax = np.cross(vn, np.array([0.0, 1.0, 0.0]))
    n = np.linalg.norm(ax, axis=1, keepdims=True)
    ax = np.where(n > 1e-6, ax / np.maximum(n, 1e-6), np.array([1.0, 0.0, 0.0]))
    par = M._parent_names()
    for b in SPINE3:
        G, _ = M.fk(c)
        q = np.stack([M.qaxis(ax[i], ex[i] / len(SPINE3)) for i in range(c.T)])
        Gn = M.qmul(q, G[b])
        c = c.copy()
        c.rot[b] = M.qnorm(M.qmul(M.qinv(G[par[b]]), Gn))
    return c


def lean_curve(c):
    """골반 → 목이 세로에서 기운 각(°) 장면마다."""
    _, P = M.fk(c)
    v = P["neck_01"] - P["pelvis"]
    return np.degrees(np.arccos(np.clip(v[:, 1] / np.linalg.norm(v, axis=1), -1, 1)))


def b_atk3():
    c = M.load("m_sword_attack_rm")
    return L.settle_feet(c, 0.34, 0.58, lift=0.1)


# 판정 박자(data/balance.json combo.hits)와 보기 재생 박자(ActorView.COMBO_CLIPS)를 그대로 옮김 — 둘을 바꾸면 여기도
HITS = {   # 이름: (from, hit, warp, windup, step)
    "b_atk1": (0.08, 0.42, [[0.33, 1.25], [0.42, 0.9], [9.0, 1.0]], 0.30, 0.30),
    "b_atk2": (0.12, 0.50, [[0.43, 1.4], [0.50, 1.0], [9.0, 1.0]], 0.29, 0.25),
    "b_atk3": (0.10, 0.55, [[0.40, 0.95], [0.55, 1.0], [0.90, 1.0], [9.0, 1.3]], 0.47, 0.30),
}


def sim_time(warp, a, b):
    """동작 시간 a → b를 재생 속도(warp)대로 틀면 걸리는 실제 시간(ActorView.clip_real_time과 같음)."""
    tot, t = 0.0, a
    for until, rate in warp:
        if t >= b:
            break
        if t < until:
            e = min(until, b)
            tot += (e - t) / rate
            t = e
    return tot


def body_u(name, c):
    """동작 장면마다 몸이 내딛기(step)를 얼마나 마쳤나 0~1 — 규칙(Player._tick_attack)은 준비 40%부터 판정까지 곧게 민다."""
    fr, _, warp, wu, _ = HITS[name]
    u = np.array([sim_time(warp, fr, t) if t > fr else 0.0 for t in c.times])
    return np.clip((u - 0.4 * wu) / (0.6 * wu), 0.0, 1.0)


def step_in(c, name, lift=0.08, rec=(0.03, 0.21)):
    """내딛기 동작(g1.3.265 다듬기): 규칙이 타마다 몸을 0.25~0.3m 앞으로 미는데(Player._tick_attack) 동작은 두 발을 디딘 채라
    게임 안에서 두 발이 초속 1.5~4m로 땅을 쓸었다(발 기록). → 앞발은 그 사이 들어 앞으로 내딛고(땅에서 본 발이 몸과 같이 감),
    뒷발은 땅에 그대로(모델 안에서는 뒤로 밀림), 판정 뒤 마무리에서 뒷발을 들어 끌어 붙인다(다음 타 시작 자세로 돌아옴).
    규칙이 앞에 적이 붙어 내딛지 않는 타(Player.step_on 거짓)는 원래 동작(디딘 채)을 튼다."""
    fr, hit_t, warp, wu, step = HITS[name]
    _, P = M.fk(c)
    u = body_u(name, c)
    i0 = int(np.argmax(u > 0.0))
    t0 = float(c.times[max(i0 - 1, 0)])
    lead, rear = ("l", "r") if P["foot_l"][i0][2] >= P["foot_r"][i0][2] else ("r", "l")
    ra, rb = hit_t + rec[0], hit_t + rec[1]
    for s_ in (lead, rear):
        keys = []
        for k, tt in enumerate(c.times):
            q = P["foot_" + s_][k].copy()
            if s_ == lead:
                e = u[k] * u[k] * (3 - 2 * u[k])
                q[2] += step * (e - u[k])
                q[1] += lift * np.sin(np.pi * u[k])
                w = float(np.clip((tt - (t0 - 0.03)) / 0.03, 0, 1)) * float(np.clip(1 - (tt - hit_t) / 0.06, 0, 1))
            else:
                v = float(np.clip((tt - ra) / (rb - ra), 0, 1))
                e = v * v * (3 - 2 * v)
                q[2] -= step * (u[k] - e)
                q[1] += lift * 0.75 * np.sin(np.pi * v)
                w = float(np.clip((tt - (t0 - 0.03)) / 0.03, 0, 1)) * float(np.clip(1 - (tt - rb) / 0.06, 0, 1))
            keys.append((tt, tuple(q), w))
        side = 1.0 if s_ == "l" else -1.0
        c = M._ik(c, f"thigh_{s_}", f"calf_{s_}", f"foot_{s_}", "pelvis", keys, (0.15 * side, 0.0, 1.0), True)
    return c


def world_slide(c, name, stepped):
    """게임처럼 틀었을 때(몸이 규칙대로 앞으로 밀림) 디딘 발(땅 3cm 안)이 땅 위에서 미끄러지는 가장 빠른 속도 m/s."""
    fr, hit_t, warp, wu, step = HITS[name]
    _, P = M.fk(c)
    u = body_u(name, c)
    body = step * u if stepped else np.zeros_like(u)
    sel = (c.times >= fr) & (c.times <= hit_t + 0.3)
    out = {}
    for s_ in ("l", "r"):
        f = (P["foot_" + s_] + P["ball_" + s_]) / 2
        z = f[:, 2] + body
        y = np.minimum(P["foot_" + s_][:, 1], P["ball_" + s_][:, 1])
        g = y < y[sel].min() + 0.03
        sp = np.hypot(np.diff(f[:, 0]), np.diff(z)) / np.diff(c.times)
        ok = sel[1:] & g[1:] & g[:-1]
        out[s_] = float(sp[ok].max()) if ok.any() else 0.0
    return out


def report(c, name):
    _, P = M.fk(c)
    vmax = max(float((np.linalg.norm(np.diff(P[b], axis=0), axis=1) / np.diff(c.times)).max()) for b in ("foot_l", "foot_r"))
    hy = M.hip_yaw(c)
    cy = chest_yaw(P)
    lc = lean_curve(c)
    print(f"  {name:7s} {c.length:4.2f}초 · 허리 {hy.min():+5.0f}~{hy.max():+5.0f}° · 가슴 {cy.min():+5.0f}~{cy.max():+5.0f}° · "
          f"골반 {P['pelvis'][:, 1].min():.2f}~{P['pelvis'][:, 1].max():.2f}m · 숙임 최대 {lc.max():4.1f}° · 발 가장 빠름 {vmax:4.1f}m/s")
    return hy, cy


if __name__ == "__main__":
    idle = M.load("gs_idle")
    _, Pi = M.fk(idle)
    start = {s: tuple(Pi[f"foot_{s}"][0]) for s in ("l", "r")}
    out = {}
    out["b_atk1"] = hit("heavy_a", 0.0, 0.0, 0.3, 0.3, step=(0.06, 0.24, start))
    _, P1 = M.fk(out["b_atk1"])
    h_end = float(M.hip_yaw(out["b_atk1"])[-1])
    c_end = float(chest_yaw(P1)[-1])
    out["b_atk2"] = hit("heavy_c", h_end, c_end, 0.3, 0.3)
    out["b_atk3"] = b_atk3()
    for k in ("b_atk1", "b_atk2", "b_atk3"):
        out[k + "s"] = step_in(out[k], k)
    for k in ("b_atk1", "b_atk2", "b_atk3"):
        a, b = world_slide(out[k], k, True), world_slide(out[k + "s"], k, True)
        print(f"  {k} 내딛을 때 디딘 발 미끄러짐: 원래 동작 왼 {a['l']:.2f}·오른 {a['r']:.2f} → 내딛는 동작 왼 {b['l']:.2f}·오른 {b['r']:.2f} m/s"
              f" | 안 내딛을 때 원래 동작 {max(world_slide(out[k], k, False).values()):.2f}")
    for k in ("heavy_a", "heavy_c", "m_sword_attack_rm"):
        report(M.load(k), k)
    for k, v in out.items():
        report(v, k)
    # 맞는 순간 가슴 방향(앞 = 0°)
    for k, th in (("b_atk1", 0.42), ("b_atk2", 0.50), ("b_atk3", 0.55)):
        c = out[k]
        i = int(np.argmin(np.abs(c.times - th)))
        _, P = M.fk(c)
        print(f"  {k} 맞는 순간({th}초) 가슴 {chest_yaw(P)[i]:+.0f}° · 칼 손 {np.round(P['hand_r'][i], 2)}")
    if "--write" in sys.argv:
        M.write(out)
        print("썼음", list(out))
