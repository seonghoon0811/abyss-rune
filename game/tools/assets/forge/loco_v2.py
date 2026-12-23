"""몸동작 다시(g1.3.217) — 성훈 님 12-22 「모션 진짜 거지 같다」「대쉬 모션 짜침」「다리도 무슨 모이고 이상하고」.

  python3 game/tools/assets/forge/loco_v2.py

재서 찾은 원인(tools/assets/forge/loco_v2.py check()가 같은 값을 다시 찍는다):
  - 달리기 윗몸이 너무 숙여짐: 길잡이 h_run 34°(조깅 25° + 질주 37°를 섞고 다시 10° 숙임) · 파수꾼 run_heavy 26° · 점등사 19°.
    쿼터뷰(내려다봄 55°)에서는 숙인 윗몸과 망토가 엉덩이·허벅지를 덮어 두 다리가 한 줄(외다리)로 보였다.
    자연스러운 달리기 윗몸(골반→목)은 10~14°.
  - 발 자취 너비가 엉덩이 너비(0.18m) 그대로 — 굵은 실사 허벅지가 서로 붙어 다리가 '모여' 보였다 → 허벅지를 5° 벌리고
    정강이는 반쯤 되돌려(무릎 0.26m · 발 0.29m) 위에서 봐도 두 다리가 갈라져 보이게.
  - 멈춤 동작이 없음: 달리던 자세에서 0.2초 섞어 바로 서기로 → '미끄러져 멈춤'. 앞발을 디디며 뒤로 버티고 가라앉았다 서는
    멈춤(왼발·오른발 두 벌 — 게임이 그 순간 앞에 나간 발로 고름)을 새로 굽는다.
  - 대시: 파수꾼은 작가 칼 돌진(m_sword_dash_rm)의 칼을 머리 위로 든 자세가 0.5초 굳어 있었다 → 낮추며 박차고 →
    대검을 뒤로 끌며 낮게 미끄러지고 → 앞발을 디뎌 버티며 멈추는 b_dash를 새로. 길잡이·점등사도 같은 세 박자로 다시.

굽는 것: h_run · l_run · b_run(파수꾼 달리기, 칼은 게임의 StanceIK가 낮게 끎) · h_stop_l/r · l_stop_l/r · b_stop_l/r ·
b_dash · h_dash · l_dash. 끝에 STOP 표(달리기 위상 → 멈춤 동작)를 찍는다 — character_model.gd STOPS에 옮김.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import archery as A  # noqa: E402
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402

STAFF_UP = M.STAFF_UP
STAFF_SIDE = (0, 1, 0)
SPINE3 = ["spine_01", "spine_02", "spine_03"]
FPS = M.FPS
out = {}


def lean(c):
    """윗몸 기울기(골반 → 목, 세로에서 °) 평균."""
    _, P = M.fk(c)
    v = P["neck_01"] - P["pelvis"]
    v = v / np.linalg.norm(v, axis=-1, keepdims=True)
    return float(np.degrees(np.arccos(np.clip(v[:, 1], -1, 1))).mean())


def spread(c):
    """무릎·발 옆 너비(엉덩이 줄 기준, m)."""
    _, P = M.fk(c)
    hl = P["thigh_l"] - P["thigh_r"]
    hl[:, 1] = 0
    L = hl.mean(0)
    L /= np.linalg.norm(L)
    return float(((P["calf_l"] - P["calf_r"]) @ L).mean()), float(((P["foot_l"] - P["foot_r"]) @ L).mean())


def upright(c, deg, head=0.35):
    """윗몸을 deg° 세운다(척추 셋에 나눠) — 머리는 그 head 비율만큼 다시 숙여 시선이 앞 땅에 머물게."""
    c = M.turn_spread(c, SPINE3, [(0.0, (-deg, 0, 0))])
    return M.turn_spread(c, ["neck_01", "Head"], [(0.0, (deg * head, 0, 0))])


def widen(c, deg=5.0, shin=0.5):
    """허벅지를 바깥으로 deg°, 정강이는 shin 비율만큼 되돌림(무릎이 안으로 모이지 않게), 발바닥은 땅과 나란히."""
    c = M.turn(c, "thigh_l", [(0.0, (0, 0, deg))])
    c = M.turn(c, "thigh_r", [(0.0, (0, 0, -deg))])
    c = M.turn(c, "calf_l", [(0.0, (0, 0, -deg * shin))])
    c = M.turn(c, "calf_r", [(0.0, (0, 0, deg * shin))])
    c = M.turn(c, "foot_l", [(0.0, (0, 0, -deg * (1 - shin)))])
    return M.turn(c, "foot_r", [(0.0, (0, 0, deg * (1 - shin)))])


def calm(c, k):
    """골반 위아래 출렁임을 k배로(g1.3.382): 디딘 발은 땅에 그대로 두고, 든 발은 골반을 따라 같이 옮긴다(다리 IK)."""
    _, P = M.fk(c)
    y = P["pelvis"][:, 1]
    d = (y - y.mean()) * (k - 1.0)
    out = M.move(c, "pelvis", [(t, (0.0, float(d[i]), 0.0)) for i, t in enumerate(c.times)])
    for s_, side in (("l", 1.0), ("r", -1.0)):
        fy = P["foot_" + s_][:, 1]
        by = P["ball_" + s_][:, 1]
        h = np.minimum(fy - fy.min(), by - by.min())
        w = np.clip(1.0 - (h - 0.03) / 0.08, 0.0, 1.0)   # 땅에 닿음 1 → 11cm 넘게 듦 0
        tgt = P["foot_" + s_].copy()
        tgt[:, 1] += d * (1.0 - w)
        keys = [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)]
        out = M._ik(out, f"thigh_{s_}", f"calf_{s_}", f"foot_{s_}", "pelvis", keys, (0.15 * side, 0.0, 1.0), True)
    return out


def squeeze(c, k):
    """걸음 폭만 k배로(g1.3.383): 두 발의 앞뒤 자리(골반 기준)를 줄이고 다리 IK로 맞춘다 — 박자·무릎 끌어올림·팔 흔들기는 그대로.
    디딘 발이 뒤로 밀리는 빠르기(땅 속도)도 k배가 된다."""
    _, P = M.fk(c)
    out = c
    for s_, side in (("l", 1.0), ("r", -1.0)):
        tgt = P["foot_" + s_].copy()
        tgt[:, 2] = P["pelvis"][:, 2] + (tgt[:, 2] - P["pelvis"][:, 2]) * k
        keys = [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)]
        out = M._ik(out, f"thigh_{s_}", f"calf_{s_}", f"foot_{s_}", "pelvis", keys, (0.15 * side, 0.0, 1.0), True)
    return out


def feet_to(c, P):
    """두 발을 P(모델 공간 발 자리)로 다리 IK — 몸을 옮긴 뒤 발은 그대로 두기(발 방향 그대로)."""
    for s_, side in (("l", 1.0), ("r", -1.0)):
        keys = [(t, tuple(P["foot_" + s_][i]), 1.0) for i, t in enumerate(c.times)]
        c = M._ik(c, f"thigh_{s_}", f"calf_{s_}", f"foot_{s_}", "pelvis", keys, (0.15 * side, 0.0, 1.0), True)
    return c


def _contact(P, s_):
    """발이 땅을 디딘 무게(0~1, 장면마다)."""
    fy, by = P["foot_" + s_][:, 1], P["ball_" + s_][:, 1]
    h = np.minimum(fy - fy.min(), by - by.min())
    return np.clip(1.0 - (h - 0.02) / 0.06, 0.0, 1.0)


def crouch(c, dy):
    """골반을 dy m 낮추고 발은 그 자리에(무릎을 더 굽힌 낮은 달리기). dy < 0이면 키를 세움."""
    _, P = M.fk(c)
    return feet_to(M.move(c, "pelvis", [(0.0, (0.0, -dy, 0.0))]), P)


def tilt(c, deg):
    """골반째 몸 전체를 deg° 뒤로 세우고(다리도 같이) 발은 그 자리에 — 윗몸만 젖히면 허리가 뒤로 휘어 보인다."""
    _, P = M.fk(c)
    return feet_to(M.turn(c, "pelvis", [(0.0, (-deg, 0.0, 0.0))]), P)


def sway(c, amp, roll=0.0):
    """디딘 발 쪽으로 골반이 amp m 옮겨 실리고(무게 옮김), 윗몸은 roll°만큼 반대로 기울어 버팀 — 무거운 달리기."""
    _, P = M.fk(c)
    s = _contact(P, "l") - _contact(P, "r")
    s = (np.roll(s, 1) + 2 * s + np.roll(s, -1)) / 4.0
    out = M.move(c, "pelvis", [(t, (amp * float(s[i]), 0.0, 0.0)) for i, t in enumerate(c.times)])
    out = feet_to(out, P)
    if roll:
        out = M.turn_spread(out, SPINE3, [(t, (0.0, 0.0, -roll * float(s[i]))) for i, t in enumerate(c.times)])
    return out


def knee_lift(c, k):
    """든 발 높이(땅에서)를 k배 — 무릎을 높이 끌어올림(k > 1) · 낮게 스치듯(k < 1)."""
    _, P = M.fk(c)
    Q = {}
    for s_ in ("l", "r"):
        f = P["foot_" + s_].copy()
        g = f[:, 1].min()
        f[:, 1] = g + (f[:, 1] - g) * k
        Q["foot_" + s_] = f
    return feet_to(c, Q)


def run_legs(src, speed, steps, up, bob_k, width=5.0):
    """달리기 다리(g1.3.383): 힘 있게 뛰는 질주 한 벌(src)을 1초 steps걸음 박자로 맞추고 걸음 폭을 줄여 게임 빠르기(speed m/s)에
    딱 맞춘다(재생 배율 1) → 윗몸 up° 세움 · 다리 벌림 · 골반 출렁 bob_k배.
    옛 판(조깅 8 : 질주 2)은 한 걸음 2.8m로 겅중겅중 떴고, 382(느긋이 뛰는 사람 기록 + 질주 반반)는 두 동작을 섞어 자세가 뭉개지고
    무릎이 내내 굽은 채 다리가 늘어져 흐느적거렸다(성훈 님 12-23 16:14). 섞지 않고 한 동작의 무릎 끌어올림·팔 치기를 살린다."""
    c = M.load(src)
    _, P = M.fk(c)
    fy = P["foot_l"][:, 1]
    on = fy < fy.min() + 0.03
    n = int(np.sum(on & ~np.roll(on, 1))) * 2   # 한 고리의 걸음 수(왼발 디딤 × 2)
    c = M.speed(c, steps * c.length / max(n, 1))
    c = squeeze(c, speed / M.ground_speed(c))
    return calm(widen(upright(c, up), width), bob_k)


def _lean_fwd(c):
    """윗몸 앞 숙임(골반 → spine_03, 앞뒤 면에서 세로로부터 °) 평균."""
    _, P = M.fk(c)
    v = P["spine_03"] - P["pelvis"]
    return float(np.degrees(np.arctan2(v[:, 2], v[:, 1])).mean())


def style_run(src, speed, steps, lean_t, bob, width, dy=0.0, sw=0.0, roll=0.0, knee=1.0, twist=0.0, arm_l=0.0, arm_r=0.0, pel=0.0):
    """직업마다 다른 달리기(g1.3.385, 성훈 님 12-23 17:52 「뛰는 모션이 다 똑같아 전사 법사 궁사 다 다르게」).
    384까지 셋 다 숙임 22~26° · 한 걸음 2.1~2.3m · 무릎 27~29° · 발 너비 0.26~0.28m로 거의 같았다.
    한 질주(src)의 박자를 1초 steps걸음에 맞추고 → 윗몸 숙임이 lean_t°가 되게 세움(되풀이로 맞춤) → 몸째 뒤로 pel° ·
    골반 dy m 낮춤 · 디딘 발 쪽으로 sw m 실리며 윗몸 roll° 버팀 · 든 발 높이 knee배 · 몸통 비틀기 (1−twist)배 ·
    두 팔 흔들기 (1−arm)배 → 마지막에 걸음 폭만 줄여 땅 속도를 speed에 딱(재생 배율 1).
    섞지 않는다(382 교훈: 성격 다른 두 달리기를 섞으면 자세가 뭉개짐)."""
    base = run_legs(src, speed, steps, 0.0, 1.0, width=0.0)
    up = (_lean_fwd(base) - lean_t) * 1.6
    for _ in range(3):
        c = run_legs(src, speed, steps, up, bob, width=width)
        if pel:
            c = tilt(c, pel)
        if dy:
            c = crouch(c, dy)
        if sw:
            c = sway(c, sw, roll)
        if knee != 1.0:
            c = knee_lift(c, knee)
        if twist:
            c = M.damp(c, ["spine_02", "spine_03"], twist)
        if arm_l:
            c = M.damp(c, ["upperarm_l", "lowerarm_l"], arm_l)
        if arm_r:
            c = M.damp(c, ["upperarm_r", "lowerarm_r"], arm_r)
        e = _lean_fwd(c) - lean_t
        if abs(e) < 1.0:
            break
        up += e * 1.4
    return squeeze(c, speed / M.ground_speed(c))


def contact_start(c, bone):
    """앞볼이 땅에 막 닿는 순간(초) — 앞발을 내딛는 때."""
    _, P = M.fk(c)
    h = P[bone][:, 1]
    low = h < h.min() + 0.03
    n = len(low)
    for i in range(n):
        if low[i] and not low[i - 1]:
            return float(c.times[i])
    return 0.0


def settle_feet(c, t0, t1, lift=0.09):
    """t0~t1 사이 두 발이 옮겨 가는 길을 걸음으로(g1.3.275): 섞기(cat)로 자세를 바꾸면 두 발이 땅을 쓸며 동시에 미끄러진다
    → 다리 IK로 각 발을 들어 옮긴다. 많이 옮길 발이 먼저(앞 70%), 적게 옮길 발이 나중(뒤 55%), 3cm 안이면 그대로 둔다.
    발 방향은 섞인 그대로(keep_hand)."""
    _, P = M.fk(c)
    i0 = int(np.argmin(np.abs(c.times - t0)))
    i1 = int(np.argmin(np.abs(c.times - t1)))
    dist = {}
    for s_ in ("l", "r"):
        dv = P["foot_" + s_][i1] - P["foot_" + s_][i0]
        dist[s_] = float(np.hypot(dv[0], dv[2]))
    order = sorted(dist, key=lambda k: -dist[k])
    span = t1 - t0
    wins = {order[0]: (t0, t0 + 0.7 * span), order[1]: (t0 + 0.45 * span, t1)}
    for s_ in ("l", "r"):
        if dist[s_] < 0.03:
            continue
        a, b = wins[s_]
        p0, p1 = P["foot_" + s_][i0].copy(), P["foot_" + s_][i1].copy()
        h = min(lift, 0.03 + 0.25 * dist[s_])
        keys = []
        for tt in c.times:
            f = float(np.clip((tt - a) / max(b - a, 1e-3), 0.0, 1.0))
            e = f * f * (3 - 2 * f)
            q = p0 * (1 - e) + p1 * e
            q[1] += h * np.sin(np.pi * f)
            w = float(np.clip((tt - (t0 - 0.03)) / 0.03, 0.0, 1.0)) * float(np.clip(1.0 - (tt - t1) / 0.1, 0.0, 1.0))
            keys.append((tt, tuple(q), w))
        side = 1.0 if s_ == "l" else -1.0
        c = M._ik(c, f"thigh_{s_}", f"calf_{s_}", f"foot_{s_}", "pelvis", keys, (0.15 * side, 0.0, 1.0), True)
    return c


def stop(run, idle, foot, idle_t=0.0, back=5.0, dip=0.07, length=0.62, settle=0.32):
    """멈춤: 달리다 앞발(foot)을 디디는 순간에서 → 뒤로 버티며(윗몸 back°) 골반이 dip m 가라앉고 → 뒷발이 들려 앞으로 와
    디디고, 이어 앞발이 짧게 고쳐 디뎌 서기로.
    g1.3.275: 예전엔 0.1초 붙잡기 위에 0.36초 섞기를 얹었는데 섞기가 붙잡기 길이(4장면)로 잘려 0.1초 만에
    달리기 → 서기로 바뀌어 발이 초속 9~16m로 미끄러져 튀었다(게임 안 발 기록). 이제 붙잡기를 섞기만큼 늘리고,
    두 발은 다리 IK로 땅에서 들어 옮긴다(미끄러지지 않고 걸음으로 읽히게, 뒷발 먼저·앞발 나중)."""
    t = contact_start(run, "ball_" + foot)
    plant = M.hold(run, t, 0.06 + settle)
    rest = M.seg(idle, idle_t, idle_t + length)
    c = M.cat(plant, rest, blend=settle)
    c = M.turn_spread(c, SPINE3, [(0.0, (0, 0, 0)), (0.1, (-back, 0, 0)), (0.28, (-back * 0.4, 0, 0)), (0.5, (0, 0, 0))])
    c = M.sink(c, [(0.0, (0, 0, 0)), (0.12, (0, -dip, 0)), (0.3, (0, -dip * 0.35, 0)), (0.5, (0, 0, 0))])
    c = settle_feet(c, 0.06, 0.06 + settle)
    return c, t


# ---------------------------------------------------------------- 길잡이
def h_run():
    """달리기: 윗몸 세운 빠른 달리기, 활은 왼손에 앞·위로 비스듬히(위에서 봐도 활이 몸 앞으로 뻗어 보이게), 오른팔은 흔듦."""
    # 가볍고 빠른 정찰병(g1.3.385): 질주를 7m/s·1초 3.3걸음(셋 중 가장 잦게), 윗몸 30° 앞으로 숙여 파고듦, 조금 낮게,
    # 발은 한 줄에 가깝게 좁게, 무릎 높이, 몸통 비틀기는 작고 빠르게.
    c = style_run("sprint", 7.0, 3.3, 30, 0.45, 1.5, dy=0.05, knee=1.1, twist=0.3)
    legs = c
    # 활 손은 흔들지 않고 왼 엉덩이 앞에 붙든다: 팔을 흔들면(옛 판 흔들림 55%) 뒤로 젖힐 때마다 활이 어깨 위로 넘어가
    # 쿼터뷰에서 「등에 멘 긴 흰 줄」로 보였다(성훈 님 12-22 캡처 셋째). 몸 들썩임만 따라간다.
    # g1.3.386(성훈 님 「활 잡고 뛰는 모션」): 활을 왼손에 쥐고 팔을 내린 채 엉덩이 옆에 낮게 — 위 끝은 앞으로 27°만 들고
    # 시위는 몸 쪽. 예전엔 골반 위 0.1m 몸 앞에서 45° 세워 들어(위에서 보면 가슴 앞 사선) 서기와 같은 자세였다.
    c = M.reach(c, "l", _follow(c, (0.24, -0.02, 0.06)), pole=(1.0, -0.2, -0.6), keep_hand=False)
    c = M.damp(c, ["upperarm_r", "lowerarm_r"], 0.1)
    c = A.orient_bow(c, [(0, A._u((0.02, 0.45, 0.89)))], [(0, A._u((0.95, -0.3, 0.0)))])
    c = bow_swing(c, legs, (0.3, 0.35, 0.35), 9.0)   # g1.3.384: 활 손도 팔 흔들기 박자대로(앞뒤 ±0.1m) — 어깨 위로 넘어가지 않게 작게
    c = A.fingers(c)
    return M.damp(c, ["neck_01", "Head"], 0.4)


def l_run():
    """점등사 달리기: 몸은 곧게, 등불 지팡이를 두 손으로 가슴 앞에 비스듬히 받쳐 듦(staff_two_hands). 다리는 길잡이와 다른 질주."""
    # 곧게 선 등불지기(g1.3.385): 다른 질주(Mesh2Motion)를 6.2m/s·1초 2.9걸음, 몸째 뒤로 세워 숙임 약 7°, 키 큰 채 출렁 작게,
    # 무릎은 낮게 스치듯, 몸통 비틀기 반, 빈 왼팔은 몸 가까이 작게 — 등불이 흔들리지 않게 고르게 미끄러지듯.
    c = style_run("m_m2m_sprint", 6.2, 2.9, 7, 0.35, 4.0, knee=0.65, twist=0.5, arm_l=0.5, pel=14.0)
    # g1.3.386: 지팡이를 두 손으로 가슴 앞에 비스듬히 받쳐 들고 뜀(쥐는 자리를 가슴 높이로 올리자 한 손으로 흔들면
    # 물미가 발목 높이에서 다리 사이로 휘둘렸다). 384의 한 손 흔들기(staff_swing)는 걷기에 남김.
    c = staff_two_hands(c, (-0.17, 0.03, 0.30), (-0.55, 0.82, 0.15))
    return M.damp(c, ["neck_01", "Head"], 0.4)


def bow_swing(c, src, k, amp, lag=0.06, both=False):
    """활 쥔 왼손을 src(같은 박자의 맨손 동작)의 왼손 흔들기 × k만큼 옮기고(손 방향 그대로), 활을 손이 앞으로 갈 때
    위 끝이 뒤로 amp°만큼 기울게(g1.3.384, 예전 = 골반 앞 한 자리에 묶여 활이 허공에 고정). both = 시위에 건 오른손도 같이 옮김(걷기)."""
    _, P0 = M.fk(src)
    d = P0["hand_l"] - P0["pelvis"]
    d = (d - d.mean(axis=0)) * np.asarray(k)
    G, P = M.fk(c)
    for s_ in ("lr" if both else "l"):
        tgt = P[f"hand_{s_}"] + d
        pole = (1.0, -0.4, -0.5) if s_ == "l" else (-0.2, -0.3, -1.0)
        c = M.reach(c, s_, [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)], pole=pole, keep_hand=True)
    G, _ = M.fk(c)
    up = M.qrot(G["hand_l"], np.repeat(np.asarray(A.BOW_AXIS)[None], c.T, 0))
    fw = M.qrot(G["hand_l"], np.repeat(np.asarray(A.BOW_FWD)[None], c.T, 0))
    sw = d[:, 2] / max(float(np.abs(d[:, 2]).max()), 1e-6)
    L = c.length
    a = np.radians(-amp * np.interp((c.times - lag) % L, c.times, sw, period=L))
    ca, sa = np.cos(a), np.sin(a)
    rot = lambda v: np.stack([v[:, 0], v[:, 1] * ca - v[:, 2] * sa, v[:, 1] * sa + v[:, 2] * ca], 1)   # 옆축(x)으로: 위 끝이 앞(+)·뒤(−)
    up, fw = rot(up), rot(fw)
    return A.orient_bow(c, [(t, tuple(up[i])) for i, t in enumerate(c.times)], [(t, tuple(fw[i])) for i, t in enumerate(c.times)])


def staff_swing(c, base, k, tilt0, tilt_amp, lag=0.06, bend=0.55, pole=(-0.6, -1, -0.35)):
    """지팡이 쥔 오른팔을 원본 동작의 팔 흔들기 박자대로 흔든다(g1.3.384, 성훈 님 12-23 「지팡이는 허공에 고정이고
    오른손을 대충 박아 둔 것뿐」). 예전 = 손을 골반 앞 한 자리에 묶고 지팡이를 늘 똑바로 세움(손 흔들림 0).
    손 = 골반 + base + (원본 손 자리 − 그 평균) × k(옆·위·앞뒤) — 다리와 반대 박자는 원본 그대로.
    지팡이 = 앞으로 tilt0° 기울고, 손이 앞으로 갈 때 위 끝이 뒤로 tilt_amp°(팔째 흔들리는 막대처럼), lag초 늦게 따라옴."""
    _, P = M.fk(c)
    pel = P["pelvis"]
    h = P["hand_r"] - pel
    d = h - h.mean(axis=0)
    tgt = pel + np.asarray(base) + d * np.asarray(k)
    c = M.reach(c, "r", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)], pole=pole, keep_hand=False)   # 팔꿈치는 옆구리 아래로
    sw = d[:, 2] / max(float(np.abs(d[:, 2]).max()), 1e-6)
    L = c.length
    sw = np.interp((c.times - lag) % L, c.times, sw, period=L)
    a = np.radians(tilt0 - tilt_amp * sw)
    up = [(t, (-0.08, float(np.cos(a[i])), float(np.sin(a[i])))) for i, t in enumerate(c.times)]
    return M.hold_staff(c, up, [(0, (0, -0.3, 0.95))], bend)


def staff_two_hands(c, off, top, s_left=-0.40, sway=(0.015, 0.02, 0.02), lag=0.05):
    """점등사 달리기 지팡이(g1.3.386, 성훈 님 12-23 17:58 「지팡이도 두 손으로 잡고 뛰거나」 · 검은사막 위자드처럼 가슴 높이를 쥠):
    두 손으로 가슴 앞에 비스듬히 받쳐 든다 — 오른손은 등롱 아래(가슴 오른쪽), 왼손은 s_left m 아래 자루(배 앞 왼쪽),
    등롱은 오른 뺨 옆 머리 높이, 물미는 왼 정강이 바깥으로. 낮게 들면 골프채·몽둥이처럼, 앞을 겨누면 창처럼 보인다
    (No Rest for the Wicked·Last Epoch 이용자 지적) → 높게, 비스듬히, 앞으로 겨누지 않게.
    손 = 가슴(spine_03) + off(달리며 몸 출렁·비틀림을 따라감) + 원본 오른손 흔들기 박자로 sway만큼 작게."""
    _, P = M.fk(c)
    ch = P["spine_03"]
    h = P["hand_r"] - P["pelvis"]
    d = h - h.mean(axis=0)
    d = d / max(float(np.abs(d).max()), 1e-6)
    L = c.length
    d = np.stack([np.interp((c.times - lag) % L, c.times, d[:, k], period=L) for k in range(3)], 1)
    tgt = ch + np.asarray(off) + d * np.asarray(sway)
    c = M.reach(c, "r", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(c.times)], pole=(-0.7, -1.0, -0.2), keep_hand=False)
    top = np.asarray(top, float) / np.linalg.norm(top)
    c = M.hold_staff(c, [(0, tuple(top))], [(0, (0.3, -0.2, 0.95))], 1.0)
    for _ in range(2):
        G, P = M.fk(c)
        g = P["hand_r"] + M.qrot(G["hand_r"], np.repeat(np.asarray(A.R_GRIP)[None], c.T, 0))
        ax = M.qrot(G["hand_r"], np.repeat(np.asarray(STAFF_UP)[None], c.T, 0))
        pl = g + ax * s_left
        fa = P["hand_l"] - P["lowerarm_l"]
        c = M.orient(c, "hand_l", A.BOW_AXIS, [(t, tuple(ax[i])) for i, t in enumerate(c.times)],
                     A.BOW_FWD, [(t, tuple(fa[i])) for i, t in enumerate(c.times)])
        G, _ = M.fk(c)
        hp = pl - M.qrot(G["hand_l"], np.repeat(np.asarray(A.BOW_GRIP)[None], c.T, 0))
        c = M.reach(c, "l", [(t, tuple(hp[i]), 1.0) for i, t in enumerate(c.times)], pole=(0.8, -1.0, -0.3), keep_hand=True)
    return M.copy_fingers(c, "l", M.load("m_bow_pull"), 1.0)


def _sword_frame():
    """오른손 국소: 대검 날 방향(새끼 → 검지)·폭(손가락)·면, 날 줄이 지나는 손바닥 점 — Godot _attach_sword와 같은 셈."""
    pi, pp, pm = M._rest("index_01_r")[1], M._rest("pinky_01_r")[1], M._rest("middle_01_r")[1]
    blade = A._u(pi - pp)
    f = A._u(pm)
    width = A._u(f - blade * f.dot(blade))
    flat = A._u(np.cross(width, blade))
    return blade, width, flat, pm * 0.62 - flat * 0.035


def sword_shoulder(c, d=(-0.35, 0.55, -0.76), dist=0.22, rest=(-0.04, 0.07, 0.0)):
    """대검을 오른 어깨에 걸친다(g1.3.386, 성훈 님 12-23 17:58 「대검은 뒤로 끌듯이 가지고 가지만 이런 모션일 수도」 +
    어깨에 걸친 기준 그림, 검은사막 워리어 각성 그림): 날이 오른 어깨 위에 얹혀 뒤로 거의 눕고(12° 솟음),
    오른손은 어깨 바로 앞에서 날밑 아래를 쥐며 팔꿈치는 가슴 앞 아래로. 손목은 아래팔과 나란히 날 둘레로만 돌려 맞춤
    (손을 가슴 앞에 두고 팔꿈치를 옆으로 빼면 손목이 65~100° 꺾였다 → 손을 어깨 바깥 앞까지 올려 45°, 얼굴 옆에 붙지 않게).
    어깨 자리(위팔 뿌리 + rest)를 장면마다 따라가 걸어도 칼이 어깨에서 안 뜬다.
    g1.3.402: 날이 12°만 솟아 뒤로 1.6m 눕던 것(위·앞에서 머리 뒤를 가로지르는 긴 막대로 보임) → 33° 솟고 오른 바깥으로 20° 벌림
    (칼끝 뒤 1.0m·오른쪽 0.6m·높이 2.1m). 로스트아크 슬레이어·검은사막 워리어 각성 서기처럼 어깨에서 위 뒤로 비스듬히."""
    blade, width, flat, palm = _sword_frame()
    d = A._u(d)
    for _ in range(5):
        G, P = M.fk(c)
        S = P["upperarm_r"] + np.asarray(rest)
        fa = P["hand_r"] - P["lowerarm_r"]
        c = M.orient(c, "hand_r", blade, [(0, tuple(d))], (0.0, 1.0, 0.0), [(t, tuple(fa[i])) for i, t in enumerate(c.times)])
        G, _ = M.fk(c)
        hp = S - d * dist - M.qrot(G["hand_r"], np.repeat(palm[None], c.T, 0))
        c = M.reach(c, "r", [(t, tuple(hp[i]), 1.0) for i, t in enumerate(c.times)], pole=(-0.5, -1.0, 0.3), keep_hand=True)
    return c


def shoulder_clips(wk):
    """파수꾼 어깨에 걸친 서기(b_idle_sh, 한동안 가만히 서 있으면)·걷기(b_walk_sh). 달리기는 그대로 뒤로 끎(b_run + StanceIK)."""
    idle = M.load("idle")
    bi = sword_shoulder(idle)
    bi = M.damp(bi, ["upperarm_l", "lowerarm_l"], 0.0)
    bw = sword_shoulder(wk)
    return {"b_idle_sh": bi, "b_walk_sh": M.damp(bw, ["spine_03", "neck_01", "Head"], 0.2)}


def _follow(c, off, bone="pelvis"):
    _, P = M.fk(c)
    p = P[bone]
    return [(t, (p[i, 0] + off[0], p[i, 1] + off[1], p[i, 2] + off[2]), 1.0) for i, t in enumerate(c.times)]


def b_run():
    """파수꾼 달리기: 무거운 달리기(run_heavy), 낮고 넓게 좌우로 실리며 — 대검은 게임의 StanceIK가 오른 엉덩이 옆에서 낮게 끎."""
    # g1.3.385: 무거운 달리기를 6.4m/s·1초 2.7걸음(셋 중 가장 느린 박자), 골반 7cm 낮추고 발 넓게(허벅지 8°),
    # 디딜 때마다 골반이 디딘 발 쪽으로 3cm 실리고 윗몸은 반대로 5° 버팀, 어깨는 크게 돌림 — 쿵쿵 무게가 실리는 달리기.
    return style_run("run_heavy", 6.4, 2.7, 16, 1.0, 8.0, dy=0.07, sw=0.03, roll=5.0, twist=-0.5)


# ---------------------------------------------------------------- 대시(세 박자: 낮추며 박차기 → 미끄러지듯 → 디뎌 멈춤)
def _dash_body(lead_t, glide_len, stop_len, crouch=0.14, glide_lean=26.0, plant_dip=0.22, src="sprint"):
    """다리·몸통 뼈대: 질주에서 보폭이 가장 긴 순간을 붙잡아 미끄러지고, 앞발을 디뎌 무릎을 깊이 굽혀 버팀."""
    sp = M.load(src)
    _, P = M.fk(sp)
    gap = np.linalg.norm(P["foot_l"] - P["foot_r"], axis=-1)
    t_long = float(sp.times[int(np.argmax(gap))]) if lead_t is None else lead_t
    glide = M.hold(sp, t_long, glide_len + stop_len)
    glide = widen(glide, 4.0)
    T = glide_len
    glide = M.turn_spread(glide, SPINE3, [(0.0, (glide_lean * 0.6, 0, 0)), (0.05, (glide_lean, 0, 0)), (T, (glide_lean, 0, 0)),
                                          (T + 0.08, (-4.0, 0, 0)), (T + stop_len, (2.0, 0, 0))])
    glide = M.sink(glide, [(0.0, (0, -crouch, 0)), (0.05, (0, -crouch * 1.1, 0)), (T, (0, -crouch, 0)),
                           (T + 0.08, (0, -plant_dip, -0.05)), (T + stop_len, (0, -plant_dip * 0.7, -0.03))])
    return glide


def b_dash():
    """파수꾼: 어깨부터 낮게 박차고(0.05초) → 대검을 뒤로 끌며 낮게 미끄러짐(0.22초까지, 규칙의 대시 시간) →
    앞발을 디뎌 무릎을 깊이 굽히고 윗몸을 젖혀 버팀(0.22~0.42) → 대검 서기로 일어섬(0.75). 칼은 StanceIK가 끎."""
    body = _dash_body(None, 0.22, 0.2, crouch=0.16, glide_lean=30.0, plant_dip=0.24, src="run_heavy")
    body = M.damp(body, ["upperarm_l", "lowerarm_l"], 0.0)
    # 왼팔: 박찰 때 앞으로 내지르고(균형), 미끄러지는 동안 뒤로, 디딜 때 옆으로 벌려 버팀
    _, P = M.fk(body)
    pel = P["pelvis"]
    kl = [(0.0, (0.2, 0.45, 0.35)), (0.06, (0.22, 0.5, 0.42)), (0.2, (0.3, 0.3, -0.2)), (0.3, (0.48, 0.32, 0.12)), (0.42, (0.42, 0.25, 0.15))]
    cur = M._keys_curve(body.times, kl, 3)
    tgt = pel + cur
    body = M.reach(body, "l", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(body.times)], pole=(1.0, -0.5, -0.3), keep_hand=False)
    rise = M.seg(M.load("gs_idle"), 0.0, 0.4)
    c = M.cat(body, rise, blend=0.22)
    return settle_feet(c, body.length - 0.24, body.length + 0.02)


def h_dash():
    """길잡이: 웅크려 박차고 → 질주 보폭으로 낮게 미끄러짐(활은 뒤로 눕혀 끎, 0.3초까지) → 앞발을 디디고 오른손으로 땅을 짚어
    미끄러지다 멈춤(0.3~0.5) → 낮은 준비로 일어섬."""
    body = _dash_body(None, 0.3, 0.2, crouch=0.14, glide_lean=24.0, plant_dip=0.3)
    _, P = M.fk(body)
    pel = P["pelvis"]
    wb = M._keys_curve(body.times, [(0.0, 0.0), (0.06, 1.0), (0.28, 1.0), (0.36, 0.0)], 1)[:, 0][:, None]
    kl = [(0.0, (0.15, 0.2, 0.3)), (0.3, (0.15, 0.2, 0.3)), (0.38, (0.46, 0.25, 0.22)), (0.5, (0.4, 0.22, 0.26))]
    back_l = P["upperarm_l"] + np.array((0.12, -0.33, -0.32))
    tl = (pel + M._keys_curve(body.times, kl, 3)) * (1 - wb) + back_l * wb
    body = M.reach(body, "l", [(t, tuple(tl[i]), 1.0) for i, t in enumerate(body.times)], pole=(1.0, -0.3, -0.2), keep_hand=False)
    _, P = M.fk(body)
    kr = [(0.0, (-0.2, 0.06, 0.08)), (0.3, (-0.2, 0.06, 0.08)), (0.38, (-0.4, -0.72, 0.2)), (0.5, (-0.38, -0.7, 0.18))]
    back_r = P["upperarm_r"] + np.array((-0.12, -0.33, -0.3))
    tgt = (pel + M._keys_curve(body.times, kr, 3)) * (1 - wb) + back_r * wb
    tgt[:, 1] = np.maximum(tgt[:, 1], 0.1)   # 짚는 손은 땅 위
    body = M.reach(body, "r", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(body.times)], pole=(-1.0, -0.3, 0.2), keep_hand=False)
    body = A.orient_bow(body, [(0.0, A.LOW_UP), (0.06, A._u((0.15, 0.2, -0.97))), (0.28, A._u((0.15, 0.2, -0.97))),
                               (0.38, A._u((-0.1, 0.8, 0.55))), (0.5, A._u((-0.2, 0.75, 0.6)))],
                        [(0.0, A.LOW_FWD), (0.06, A._u((0.95, -0.3, 0.0))), (0.28, A._u((0.95, -0.3, 0.0))),
                         (0.38, A._u((0.7, -0.1, 0.7))), (0.5, A._u((0.5, -0.2, 0.8)))])
    body = M.orient(body, "hand_r", A.R_FWD, [(0.0, (0, -1, 0.1)), (0.34, (0.0, -1.0, 0.3)), (0.5, (0.0, -1.0, 0.3))],
                    A.R_AXIS, [(0.0, (0, 0, 1)), (0.34, (0.0, 0.3, 1.0)), (0.5, (0.0, 0.3, 1.0))])
    body = A.fingers(body)
    tail = A.solve(*A.stance(0.36, t0=0.1), 0.0, 0.0)
    c = M.cat(body, tail, blend=0.22)
    return settle_feet(c, body.length - 0.24, body.length + 0.02)


def l_dash():
    """점등사 빛 건너기(점멸 0.12초): 낮게 웅크려 지팡이를 앞으로 기울이며 빛으로 접힘(0~0.12, 이 사이 자리가 바뀜) →
    건너편에서 앞발을 디디며 내려서 지팡이를 땅에 짚고 버팀(0.12~0.34) → 서기."""
    idle = M.load("l_idle")
    sp = M.load("sprint")
    _, P = M.fk(sp)
    gap = np.linalg.norm(P["foot_l"] - P["foot_r"], axis=-1)
    t_long = float(sp.times[int(np.argmax(gap))])
    fold = M.hold(idle, 0.0, 0.12)
    fold = M.sink(fold, [(0.0, (0, 0, 0)), (0.1, (0, -0.2, 0))])
    fold = M.turn_spread(fold, SPINE3, [(0.0, (0, 0, 0)), (0.1, (22, 0, 0))])
    land = M.splice(M.hold(idle, 0.0, 0.3), widen(M.hold(sp, t_long, 0.3), 4.0), M.LEGS, weight=0.55, b_time="same")
    land = M.sink(land, [(0.0, (0, -0.2, 0.05)), (0.12, (0, -0.16, 0.03)), (0.3, (0, -0.04, 0))])
    land = M.turn_spread(land, SPINE3, [(0.0, (14, 0, 0)), (0.14, (-4, 0, 0)), (0.3, (0, 0, 0))])
    c = M.cat(fold, land, blend=0.04)
    _, P = M.fk(c)
    pel = P["pelvis"]
    # 오른손 지팡이: 접힐 때 앞으로 기울였다가 내려서며 앞 땅을 짚음, 왼손은 옆으로 펼쳐 빛을 털어냄
    # g1.3.386: 지팡이를 가슴 높이로 쥐자(물미가 손 아래 1.27m) 예전 손 높이로는 물미가 땅 밑 15cm까지 들어갔다 →
    # 접힐 때는 손을 들어 지팡이를 앞으로 기울이고, 내려설 때는 손을 높이 든 채 물미를 앞 땅에 꽂아 버팀(위 끝은 뒤로).
    kr = [(0.0, (-0.3, 0.35, 0.24)), (0.1, (-0.24, 0.42, 0.36)), (0.2, (-0.3, 0.44, 0.24)), (0.42, (-0.3, 0.35, 0.24))]
    tr = pel + M._keys_curve(c.times, kr, 3)
    c = M.reach(c, "r", [(t, tuple(tr[i]), 1.0) for i, t in enumerate(c.times)], pole=(-1, -0.4, -0.4), keep_hand=False)
    c = M.hold_staff(c, [(0.0, (-0.05, 1, 0.08)), (0.1, (-0.05, 0.8, 0.6)), (0.2, (-0.08, 0.92, -0.38)), (0.3, (-0.08, 0.95, -0.3)),
                         (0.42, (-0.05, 1, 0.08))],
                     [(0.0, (0, -0.3, 1)), (0.42, (0, -0.3, 1))], bend=0.9)
    kl = [(0.0, (0.25, 0.25, 0.15)), (0.1, (0.2, 0.15, 0.3)), (0.2, (0.62, 0.42, 0.1)), (0.42, (0.3, 0.2, 0.1))]
    tl = pel + M._keys_curve(c.times, kl, 3)
    c = M.reach(c, "l", [(t, tuple(tl[i]), 1.0) for i, t in enumerate(c.times)], pole=(1.0, -0.3, -0.3), keep_hand=False)
    L = c.length
    c = M.cat(c, M.seg(idle, 0.0, 0.4), blend=0.24)
    return settle_feet(c, L - 0.26, L + 0.02)


def walks():
    """걷기 셋: 가져온 걷기(walk)는 발 자취가 엉덩이 너비보다 좁아(무릎 0.17 · 발 0.16m) 걸을 때 다리가 모여 보였다 →
    허벅지 5° 벌려 다시 굽고(이미 벌린 판이면 그대로 — 다시 돌려도 같은 결과), 그 다리로 길잡이·점등사 걷기도 다시 짓는다
    (윗몸·팔은 hunter.walk · locomotion l_walk와 같은 방법). 파수꾼 겨눈 걷기(guard_walk)는 walk 다리를 그대로 쓴다."""
    wk = M.load("walk")
    _, P = M.fk(wk)
    hl = P["thigh_l"] - P["thigh_r"]
    hl[:, 1] = 0
    L = hl / np.linalg.norm(hl, axis=1, keepdims=True)
    fmin = float(np.einsum("ij,ij->i", P["foot_l"] - P["foot_r"], L).min())
    res = {}
    if fmin < 0.2:
        wk = widen(wk, 5.0)
        res["walk"] = wk
    hw = A.solve(wk, wk, 0.0, 0.0, low_up=A.REST_UP, low_fwd=A.REST_FWD, low_l=A.REST_L)   # g1.3.402: 서기와 같이 활을 세워 듦
    hw = bow_swing(hw, wk, (0.3, 0.4, 0.4), 5.0, lag=0.08, both=True)   # g1.3.384: 낮게 든 활과 시위 손이 걸음 박자로 함께 흔들림
    res["h_walk"] = M.damp(hw, ["spine_03", "neck_01", "Head"], 0.3)
    lw = staff_swing(wk, (-0.29, 0.34, 0.22), (0.5, 0.6, 0.7), tilt0=4.0, tilt_amp=9.0, lag=0.08)
    res["l_walk"] = M.damp(lw, ["upperarm_l", "lowerarm_l"], 0.3)
    res.update(shoulder_clips(wk))
    return res


def lead_phase(c):
    """왼발이 골반보다 가장 앞에 오는 위상(0~1) — character_model.gd GAIT_PHASE(걷다 뛸 때 같은 발을 잇기)."""
    _, P = M.fk(c)
    d = P["foot_l"][:, 2] - P["pelvis"][:, 2]
    return float(c.times[int(np.argmax(d))] / c.length)


def check(c, name):
    k, f = spread(c)
    _, P = M.fk(c)
    vmax = max(float((np.linalg.norm(np.diff(P[b], axis=0), axis=1) / np.diff(c.times)).max()) for b in ("foot_l", "foot_r"))
    print(f"  {name:10s} {c.length:4.2f}초 · 윗몸 {lean(c):4.1f}° · 무릎 너비 {k:.3f} · 발 너비 {f:.3f} · 발 가장 빠름 {vmax:4.1f}m/s")


if __name__ == "__main__":
    out["h_run"] = h_run()
    out["l_run"] = l_run()
    out["b_run"] = b_run()
    stops = {}
    for run_name, idle_name, pre in (("h_run", "h_idle", "h"), ("l_run", "l_idle", "l"), ("b_run", "gs_idle", "b")):
        run = out[run_name]
        idle = M.load(idle_name)
        lst = []
        for foot in ("l", "r"):
            c, t = stop(run, idle, foot)
            out[f"{pre}_stop_{foot}"] = c
            lst.append((round(t / run.length, 3), f"{pre}_stop_{foot}"))
        stops[run_name] = lst
    out.update(walks())
    out["b_dash"] = b_dash()
    out["h_dash"] = h_dash()
    out["l_dash"] = l_dash()
    for k in [k for k in out if k.startswith("l_")]:   # g1.3.386: 물미가 땅 밑으로 들어가는 장면만 손을 들어 올림
        out[k] = M.staff_clear(out[k])
    for k, v in out.items():
        check(v, k)
    print("  달리기 땅 속도", {k: round(M.ground_speed(out[k]), 2) for k in ("h_run", "l_run", "b_run")})
    print("STOPS", stops)
    print("GAIT_PHASE", {k: round(lead_phase(out[k]), 3) for k in ("h_run", "l_run", "b_run")})
    if "--write" in sys.argv:
        M.write(out)
