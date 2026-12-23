"""길잡이 활 쏘기 틀(g1.3.188, 성훈 님 12-21 「쏘는 동작 매우 어색」·「활 모델 볼품없음」).

옛 동작(작가 bow_notch·bow_shoot를 잘라 이음)의 문제를 재서 찾은 것:
  - 매 발마다 활을 몸 옆 서기 자세로 내렸다가 다시 들어 올림(연사하면 활이 위아래로 퍼덕임).
  - 3타·꿰뚫는 별: 오른손이 얼굴 뒤 1.25m까지 — 팔을 등 뒤로 젖힌 십자가 자세.
  - 시위가 안 당겨지고 손에 화살이 없음(모델의 곧은 시위 한 줄).
그래서 쏘기를 '자세 값의 시간 곡선'으로 새로 짓는다:
  raise(0 = 낮게 든 준비, 1 = 겨눔) · draw(0 = 시위에 손가락, 1 = 턱까지) · loose(놓은 뒤 손이 뒤·옆으로 튐)
  · kick(놓을 때 활이 앞으로 기욺) · cant(활을 오른쪽으로 눕힌 각) · pitch(위로 겨눈 각) · yaw(옆으로 겨눈 각)
  · recoil(몸통이 뒤로 젖힘, 골반 뒤로).
겨눔 몸통은 작가 bow_aim(어깨 줄이 과녁을 향함 −93°, 다리 = 서기와 같은 발자리)이고, 낮은 준비는 같은 다리에 가슴만 연 몸.
두 팔은 IK: 활 손 = 어깨에서 닿는 자리(턱 옆 '닻'에서 화살 줄을 앞으로 그어 활 손잡이가 그 줄 위에 오게),
시위 손 = 게임이 시위를 그리는 바로 그 손가락(middle_02_r)이 활 국소 좌표의 시위 자리에 오게.
게임(CharacterModel._tick_bow)은 손가락이 쉬는 시위 둘레에 오면 시위를 잡아 V로 당기고 빛 화살을 건다 — 그래서
여기서 손가락 자리를 활 기준으로 정확히 맞춘다(활 틀 = Godot _hand_frame과 같은 계산).
"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import motion_forge as M  # noqa: E402

F = 1 / 30
REST_X = -0.0984          ## 쉬는 시위(활 국소 X) — class_weapons.bow 시위 두 점
ARROW_Y = 0.085           ## 화살 높이(활 국소 Y, 받침 턱)
ARMS = M.ARM_L + M.ARM_R + M.FINGERS_L + M.FINGERS_R
TORSO = ["spine_01", "spine_02", "spine_03", "neck_01", "Head"]


def _u(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def _hand_frame(side: str):
    """Godot CharacterModel._hand_frame과 같은 계산(쉬는 자세 손가락 자리) → (fwd, axis, flat, 손잡이 밀기) 손 국소."""
    pi = M._rest(f"index_01_{side}")[1]
    pp = M._rest(f"pinky_01_{side}")[1]
    pm = M._rest(f"middle_01_{side}")[1]
    axis = _u(pi - pp)
    finger = _u(pm)
    fwd = _u(finger - axis * finger.dot(axis))
    flat = _u(np.cross(fwd, axis))
    # 쥐는 자리 = 주먹 구멍 가운데(g1.3.384, Godot과 같게). 옛 「pm × 0.62 − flat × 0.03」은 왼손에선 손등 쪽이라 활이 손등 밖 6cm에 붙었다.
    palm = -flat if side == "r" else flat
    return fwd, axis, flat, pm * 0.89 + palm * 0.023 - axis * 0.016


BOW_FWD, BOW_AXIS, BOW_FLAT, BOW_GRIP = _hand_frame("l")     ## 활 국소 X(과녁)·Y(위)·Z, 손잡이 원점 — 왼손 국소
R_FWD, R_AXIS, R_FLAT, R_GRIP = _hand_frame("r")
FING_R = M._rest("middle_01_r")[1] + M.qrot(M._rest("middle_01_r")[0], M._rest("middle_02_r")[1])   ## 시위 거는 손가락(오른손 국소)


def _bow_origin(G, P, i):
    """그 순간 활 손잡이 원점과 활 축(모델 공간)."""
    q = G["hand_l"][i]
    o = P["hand_l"][i] + M.qrot(q, BOW_GRIP)
    return o, M.qrot(q, BOW_FWD), M.qrot(q, BOW_AXIS), M.qrot(q, BOW_FLAT)


def stance(length: float, src: str = "bow_aim", t0: float = 0.15):
    """겨눔 몸(HIGH)과 낮은 준비 몸(LOW) — 같은 다리·발자리, 숨쉬기 그대로."""
    s = M.load(src)
    L = length
    if L <= s.length - t0 - 0.05:
        hi = M.seg(s, t0, t0 + L)
    else:
        hi = M.seg(s, t0, s.length - 0.05)
        while hi.length < L:
            hi = M.cat(hi, M.seg(s, t0, s.length - 0.05), blend=0.3)
        hi = M.seg(hi, 0.0, L)
    lo = M.turn_spread(hi, ["spine_01", "spine_02", "spine_03"], [(0.0, (0, 42, 0))])
    lo = M.turn_spread(lo, ["neck_01", "Head"], [(0.0, (-4, -38, 0))])
    return hi, lo


# 낮은 준비 = 서기(g1.3.386, 성훈 님 12-23 17:58 「활을 잡는 모션」 + 기준 그림): 왼손이 손잡이를 쥐고 활을 왼 엉덩이 앞에
# 낮게 가로로 든다 — 위 끝은 몸 앞을 가로질러 오른쪽, 시위는 몸 쪽 위, 오른손 손가락은 시위 가운데에 가볍게.
# 예전(g1.3.188) = 가슴 아래에서 앞·오른쪽 위로 45° 비스듬히 세움(손 골반 위 0.2m).
LOW_L = np.array((0.13, 0.05, 0.27))    ## 낮은 준비: 활 손(골반 기준, m)
LOW_UP = _u((-0.95, 0.15, 0.25))        ## 활 위 끝 — 몸 앞을 가로질러 오른쪽(조금 위·앞)
LOW_FWD = _u((0.05, -0.55, 0.83))       ## 활 앞(과녁 쪽) — 아래팔을 따라 앞 아래(시위가 몸 쪽 위로)
REST_UP = _u((-0.45, 0.75, 0.5))         ## 서기·걷기 활 위 끝(g1.3.402): 몸 앞 대각으로 48° 세움 — LOW_UP(9°)은 정면에서 엉덩이 앞 가로 막대처럼 보였음(코디 12-23)
REST_FWD = _u((-0.1, -0.5, 0.85))        ## 그때 활 앞 — 왼 손목 54°(LOW_FWD면 58~60°)
REST_L = np.array((0.16, 0.03, 0.3))     ## 그때 활 손(골반 기준)
FREE_R = np.array((-0.21, 0.05, 0.06))  ## 시위를 놓고 쉬는 오른손(골반 기준)


def orient_bow(c, keys_up, keys_fwd, weight_keys=None):
    """왼손 방향: 활 위 끝 → keys_up, 활 앞(과녁 쪽) → keys_fwd."""
    return M.orient(c, "hand_l", BOW_AXIS, keys_up, BOW_FWD, keys_fwd, weight_keys)


def _curve(c, keys, default):
    if keys is None:
        return np.full(c.T, float(default))
    if np.isscalar(keys):
        return np.full(c.T, float(keys))
    return M._keys_curve(c.times, keys, 1)[:, 0]


def _rm(fwd, ax, lfwd, lax, lflat):
    """손 국소 틀(lfwd·lax·lflat) → 모델 공간(fwd·ax·그 곱) 회전 행렬."""
    fl = _u(np.cross(fwd, ax))
    ax2 = _u(np.cross(fl, fwd))
    Mw = np.stack([fwd, ax2, fl], -1)
    Ml = np.stack([lfwd, lax, lflat], -1)
    return Mw @ Ml.T


def solve(hi, lo, raise_keys, draw, loose=None, kick=None, cant=None, pitch=None, yaw=None, free=None,
          low_l=None, anchor=(0.07, -0.05, 0.09), pole_l=(0.7, -0.7, 0.0), pole_r="aim", low_up=None, low_fwd=None):
    """두 몸(hi 겨눔·lo 준비)과 자세 곡선으로 한 동작을 짓는다.
    raise: 활 손 낮은 준비(0) ↔ 겨눔(1) — 몸통도 같이(가슴을 열었다 → 어깨 줄을 과녁으로).
    draw: 시위 손가락 쉬는 시위(0) ↔ 닻(1). loose: 놓은 뒤 손이 뒤·옆으로 튐(0~1). kick: 놓을 때 활 앞으로 기욺.
    cant(°): 활을 오른쪽으로 눕힘. pitch·yaw(°): 겨눔 방향. free: 1이면 오른손이 시위를 놓고 허벅지 곁으로.
    pole_r(g1.3.217, 성훈 님 12-22 「팔이 이상하게 굽고 팔꿈치가 머리 뒤」): 옛 (0.35, 0.25, −1)은 끝까지 당겼을 때 시위 팔꿈치가
    어깨보다 23cm·머리 관절보다 10cm 높이 머리 바로 뒤로 솟았다 → (0.2, −0.2, −1): 팔꿈치가 어깨 위 5cm, 화살 줄(턱 높이)과 나란히."""
    T = hi.T
    rs = _curve(hi, raise_keys, 1.0)
    dr = _curve(hi, draw, 0.0)
    lo_ = _curve(hi, loose, 0.0)
    kk = _curve(hi, kick, 0.0)
    ca = np.radians(_curve(hi, cant, 12.0))
    pt = np.radians(_curve(hi, pitch, 0.0))
    yw = np.radians(_curve(hi, yaw, 0.0))
    fr = _curve(hi, free, 0.0)
    c = hi.copy()
    for b in TORSO:
        c.rot[b] = M.qslerp(lo.rot[b], hi.rot[b], rs)
    G, P = M.fk(c)
    head, shl, pel = P["Head"], P["upperarm_l"], P["pelvis"]
    aim = np.stack([np.sin(yw) * np.cos(pt), np.sin(pt), np.cos(yw) * np.cos(pt)], -1)
    wup = np.array((0.0, 1.0, 0.0))
    up0 = _u(wup - aim * (aim @ wup)[:, None])
    right = _u(np.cross(aim, up0))
    bup = _u(up0 * np.cos(ca)[:, None] + right * np.sin(ca)[:, None])
    bup = _u(bup + aim * (0.35 * kk)[:, None])
    anc = head + right * anchor[0] + up0 * anchor[1] + aim * anchor[2]
    ll = LOW_L if low_l is None else np.asarray(low_l, float)
    lu = LOW_UP if low_up is None else _u(low_up)      # g1.3.402: 서기·걷기만 활을 세워 듦(low_up)
    lf = LOW_FWD if low_fwd is None else _u(low_fwd)
    hand_l = np.zeros((T, 3))
    up_l = np.zeros((T, 3))
    fwd_l = np.zeros((T, 3))
    for i in range(T):
        best = None
        for s in np.linspace(0.4, 0.8, 41):
            o = anc[i] + aim[i] * s - bup[i] * ARROW_Y
            wrist = o - _rm(aim[i], bup[i], BOW_FWD, BOW_AXIS, BOW_FLAT) @ BOW_GRIP
            d = np.linalg.norm(wrist - shl[i])
            if best is None or abs(d - 0.475) < best[0]:
                best = (abs(d - 0.475), wrist)
        hi_pos = best[1] + aim[i] * (0.03 * kk[i])
        w = rs[i]
        hand_l[i] = (pel[i] + ll) * (1 - w) + hi_pos * w
        up_l[i] = _u(lu * (1 - w) + bup[i] * w)
        fwd_l[i] = _u(lf * (1 - w) + aim[i] * w)
    c = M.reach(c, "l", [(t, tuple(hand_l[i]), 1.0) for i, t in enumerate(c.times)], pole=pole_l, keep_hand=False)
    c = orient_bow(c, [(t, tuple(up_l[i])) for i, t in enumerate(c.times)], [(t, tuple(fwd_l[i])) for i, t in enumerate(c.times)])
    G, P = M.fk(c)
    wr = np.zeros((T, 3))
    rfw = np.zeros((T, 3))
    rup = np.zeros((T, 3))
    for i in range(T):
        o, bx, by, bz = _bow_origin(G, P, i)
        full_x = float(np.clip(-np.dot(anc[i] - o, bx), 0.5, 0.78))
        x = REST_X - dr[i] * (full_x - 0.03 + REST_X)
        lat = bz if np.dot(bz, right[i]) > 0 else -bz
        fing = o + bx * x + by * ARROW_Y + bx * (-0.1 * lo_[i]) + lat * (0.14 * lo_[i]) + by * (0.03 * lo_[i])
        Rm = _rm(bx, by, R_FWD, R_AXIS, R_FLAT)
        w_on = fing - Rm @ FING_R
        w_free = pel[i] + FREE_R
        wr[i] = w_on * (1 - fr[i]) + w_free * fr[i]
        rfw[i] = _u(bx * (1 - fr[i]) + np.array((0.0, -1.0, 0.1)) * fr[i])
        rup[i] = _u(by * (1 - fr[i]) + np.array((0.0, 0.0, 1.0)) * fr[i])
    if isinstance(pole_r, str):   # "aim"(g1.3.398): 시위 팔꿈치를 화살 줄 뒤로 — 하늘·땅으로 겨눌 때 손목이 80°+ 꺾이던 것
        pr = _u(-aim + np.array((0.15, -0.25, 0.0)))
        pr = _u(np.array((0.2, -0.2, -1.0)) * (1 - rs[:, None]) + pr * rs[:, None])
    elif pole_r and isinstance(pole_r[0], tuple) and len(pole_r[0]) == 2:   # [(t, (x, y, z))] 시간에 따라
        pr = M._keys_curve(hi.times, pole_r, 3)
    else:
        pr = pole_r
    c = M.reach(c, "r", [(t, tuple(wr[i]), 1.0) for i, t in enumerate(c.times)], pole=pr, keep_hand=False)
    c = M.orient(c, "hand_r", R_FWD, [(t, tuple(rfw[i])) for i, t in enumerate(c.times)],
                 R_AXIS, [(t, tuple(rup[i])) for i, t in enumerate(c.times)])
    c = fingers(c)
    rel = np.clip((lo_ - 0.15) / 0.3, 0.0, 1.0)   # 놓은 뒤 튀는 손(시위에서 떨어짐)은 손목을 50° 안으로(g1.3.398, 80°+로 꺾여 튐)
    if rel.max() > 0.0:
        import hurt as H   # hurt가 archery를 가져가므로 여기서
        c = H.limit_wrist(c, "r", 50.0, mask=rel)
    return c


def legs(c, pel=None, rot=None, l=None, r=None, toe_l=None, toe_r=None, pole_l=(0.2, 0.0, 1.0), pole_r=(-0.6, 0.0, 0.8)):
    """기술마다 다른 하체(g1.3.398, 12-23 「서로 비슷한 스킬」): 골반을 옮기고(pel, m)·돌리고(rot, °) 두 발을 처음 자리에서 옮긴다(l·r, m —
    y가 0보다 크면 땅에서 뜸). toe_l·toe_r(°) = 발볼을 땅에 둔 채 뒤꿈치를 듦(발목이 그만큼 올라감). 무릎은 발끝 쪽(pole)으로 굽음."""
    G0, P0 = M.fk(c)
    out = c
    if rot:
        out = M.turn(out, "pelvis", rot)
    if pel:
        out = M.move(out, "pelvis", pel)
    T = c.times
    for s, keys, toe, pole in (("l", l, toe_l, pole_l), ("r", r, toe_r, pole_r)):
        tgt = P0[f"foot_{s}"] + M._keys_curve(T, keys or [(0.0, (0.0, 0.0, 0.0))], 3)
        th = np.radians(M._keys_curve(T, toe or [(0.0, 0.0)], 1)[:, 0])
        fwd = P0[f"ball_{s}"] - P0[f"foot_{s}"]
        h = np.linalg.norm(fwd[:, [0, 2]], axis=-1)
        v = -fwd[:, 1]
        tgt[:, 1] += v * np.cos(th) + h * np.sin(th) - v
        out = M._ik(out, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(T)], pole, True)
        G1, _ = M.fk(out)   # 발은 처음 방향 그대로(골반을 돌려도 발끝이 따라 돌며 땅을 쓸지 않게)
        out.rot[f"foot_{s}"] = M.qnorm(M.qmul(M.qinv(G1[f"calf_{s}"]), G0[f"foot_{s}"]))
        if toe:
            G, _ = M.fk(out)
            fh = fwd.copy()
            fh[:, 1] = 0.0
            ax = _u(np.cross(fh, np.array((0.0, 1.0, 0.0))))   # 발끝 쪽을 아래로 = 발 옆축으로 돌림
            q = np.stack([M.qaxis(ax[i], -np.degrees(th[i])) for i in range(len(T))])
            par = M._parent_names()[f"foot_{s}"]
            out.rot[f"foot_{s}"] = M.qnorm(M.qmul(M.qinv(G[par]), M.qmul(q, G[f"foot_{s}"])))
    return out


def lowest(c, bones=("foot_l", "foot_r", "ball_l", "ball_r", "calf_l", "calf_r")):
    """땅에 닿는 뼈 가운데 가장 낮은 높이(장면마다) — 굽고 나서 땅 뚫음·뜸을 잰다."""
    _, P = M.fk(c)
    return np.min(np.stack([P[b][:, 1] for b in bones]), 0)


def fingers(c, src="m_bow_pull", t_src=1.0):
    """시위 거는 손가락 모양(오른손)·줌통 감싼 왼손 — 작가 당기기 동작의 끝까지 당긴 순간."""
    s = M.load(src)
    c = M.copy_fingers(c, "r", s, t_src)
    return M.copy_fingers(c, "l", s, t_src)


def recoil(c, keys):
    """놓을 때 몸이 뒤로: keys = [(t, 세기)] — 몸통 뒤로 젖힘(°) + 골반 뒤로(m)."""
    k2 = [(t, (-7.0 * v, 0.0, 0.0)) for t, v in keys]
    c = M.turn_spread(c, ["spine_02", "spine_03"], k2)
    return M.sink(c, [(t, (0.0, -0.01 * v, -0.035 * v)) for t, v in keys])


def shot(length, raise_keys, draw, loose=None, src="bow_aim", t0=0.15, body=None, **kw):
    """한 번 쏘기 동작 전체. body(hi, lo) → (hi, lo)로 몸을 먼저 다듬을 수 있다(낮추기·젖히기 등)."""
    hi, lo = stance(length, src, t0)
    if body is not None:
        hi, lo = body(hi, lo)
    return solve(hi, lo, raise_keys, draw, loose, **kw)


def check(c, name, hits=()):
    """시위 손가락이 활 기준 어디 있는지(게임 시위 잡기 규칙과 같은 틀) — 맞는 순간들을 찍어 본다."""
    G, P = M.fk(c)
    fing = P["middle_02_r"]
    for t in hits:
        i = int(np.argmin(np.abs(c.times - t)))
        o, bx, by, bz = _bow_origin(G, P, i)
        d = fing[i] - o
        loc = (float(d @ bx), float(d @ by), float(d @ bz))
        head = np.linalg.norm(fing[i] - P["Head"][i])
        print(f"  {name} t={t:.2f} 손가락(활 국소) x={loc[0]:+.3f} y={loc[1]:+.3f} z={loc[2]:+.3f} · 머리까지 {head:.2f}m "
              f"· 활 손 팔 {np.linalg.norm(P['hand_l'][i] - P['upperarm_l'][i]):.2f}")
