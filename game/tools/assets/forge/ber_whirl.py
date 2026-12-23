"""대검 Q 잿불 폭풍(회오리) 동작 다시 짓기(g1.3.381 — 성훈 님 12-23 「굳은 자세 한 개로만 돌려」「진짜 에바야」).

옛 b_whirl(g1.3.152)은 「칼 뻗은 자세」 한 장을 붙잡아 두고 몸 돌림은 화면이 한다고 했다. 362에서 화면 쪽 돌림(초당 720°)을 붙였지만
자세는 그대로라, 굳은 사람 인형을 통째로 돌려 커서 쪽으로 밀어 보내는 꼴이었다(발·골반·팔이 4cm도 안 움직임).

새 동작은 몸이 스스로 돈다(동작 안에서 골반이 0.5초에 한 바퀴 = 규칙 쪽 720°/초, 화면 쪽 돌림 없음):
- 발: 한 바퀴에 네 걸음. 왼발·오른발이 번갈아 0.25초마다 한 번씩 들려 옮겨 디딘다. 디딘 발은 땅에 붙은 채 몸이 그 위로 116° 돌고
  (앞볼로 비빔), 들린 발은 몸 옆을 따라 반 바퀴 앞질러 가 다시 디딘다 — 오른쪽으로 도는 사람의 발(왼발은 앞으로 감아 디디고
  오른발은 뒤로 빼 디딤).
- 달리며 도는 판(b_whirl_run): 규칙이 도는 동안 커서 쪽으로 초속 6.4m 끌고 가므로, 디딘 발이 땅(세상)에 붙어 있게 모델 기준으로
  뒤로 흘려 보낸다. 디딜 때 앞(가는 쪽)으로 0.5m 앞서 디디고 뒤로 0.5m까지 간 뒤 들린다. 제자리에서 돌 땐 b_whirl.
- 골반: 디딜 때마다 2.5cm 내려앉음(한 바퀴 네 번). 높이 0.70m(서기 0.93m)로 낮게.
- 윗몸: 옛 동작처럼 앞으로 55° 숙이지 않고 25°만. 어깨가 골반보다 12° 앞서 돌고(칼에 끌려감) ±5°로 출렁, 머리는 20° 먼저 본다.
- 칼: 오른손은 옆으로 뻗어 칼날이 땅과 나란히 바깥을 향하고(옛 동작의 손목 각 그대로), 한 바퀴에 한 번 ±8° 오르내림(무거운 칼의 흔들림).
  왼팔은 팔꿈치를 굽혀 반대쪽으로 벌려 몸을 받침.
- 감기(처음 0.2초)는 옛 동작 그대로(큰 휩쓸기 heavy_c 0.25~0.5초, 몸이 −140° 돎) — 발은 감기부터 같은 걸음 규칙을 따름.
고리 = [0.7, 1.2](둘째 바퀴, 첫 바퀴는 들어가는 걸음). 동작 길이 1.7초.

  cd game/tools/assets && python3 forge/ber_whirl.py [--write]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402

REV = 0.5          ## 한 바퀴(초) — 규칙·화면이 말하던 720°/초
WIND = 0.2         ## 감기
N_REV = 3          ## 감기 뒤 굽는 바퀴(첫 바퀴 = 들어가는 걸음, 둘째 = 고리, 셋째 = 고리 끝 여유)
STEP = REV / 2.0   ## 한 발이 다시 들리기까지(한 바퀴에 발마다 두 번)
LEAD = 58.0        ## 디딜 때 발이 옆에서 앞선 각(°). 디딘 동안 몸이 2×LEAD 돈다 → 디딘 시간 = 2·LEAD/720
R_FOOT = 0.17      ## 발이 도는 원 반지름(m)
FOOT_Y = 0.085     ## 디딘 발목 높이(서기와 같음)
LIFT = 0.11        ## 옮기는 발 높이
PEL_Y = 0.70       ## 골반 높이
BOB = 0.025        ## 디딜 때 내려앉음
RUN_V = 6.4        ## 달리며 돌 때 빠르기(balance player.speed × 회리 move_k 1.0)
SPINE3 = ["spine_01", "spine_02", "spine_03"]
SIDES = {"l": 90.0, "r": -90.0}
PHASE = {"l": 0.0, "r": STEP / 2.0}

heavy = M.load("heavy_c")


def _dir(deg):
    a = np.radians(deg)
    return np.stack([np.sin(a), np.zeros_like(a), np.cos(a)], -1)


def _rot_y(v, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.stack([v[..., 0] * c + v[..., 2] * s, v[..., 1], -v[..., 0] * s + v[..., 2] * c], -1)


def upper_body() -> M.Clip:
    """감기 + 도는 윗몸(발은 아직 옛 자세 — feet()가 덮음). 몸 방향은 hip_yaw로 읽는다."""
    wind = M.retime(M.seg(heavy, 0.25, 0.5), WIND)
    spin = M.hold(heavy, 0.5, REV * N_REV)
    ref = spin.copy()
    _, P = M.fk(spin)
    px, py, pz = P["pelvis"][0]
    spin = M.move(spin, "pelvis", [(0.0, (-px, PEL_Y - py, -pz))])   # 도는 축 = 모델 원점(게임의 주인공 자리)
    spin = M.turn_spread(spin, SPINE3, [(0.0, (-30.0, 0.0, 0.0))])  # 앞으로 55° 숙인 것을 25°로
    spin = M.grip(spin, "r", ref, 0.0)                               # 칼날은 땅과 나란히 바깥(옛 손목 각)
    spin = M.reach(spin, "r", [(0.0, (-0.66, PEL_Y + 0.30, 0.32), 1.0)], pole=(0.0, -1.0, -0.4))
    spin = M.grip(spin, "r", ref, 0.0)
    spin = M.reach(spin, "l", [(0.0, (0.42, PEL_Y + 0.30, 0.06), 1.0)], pole=(0.4, -1.0, -1.0))   # 왼팔은 굽혀 반대쪽 뒤로
    t = spin.times
    k = [(float(x), (0.0, -12.0 + 5.0 * np.sin(2 * np.pi * 4 * x / REV), 0.0)) for x in t]
    spin = M.turn_spread(spin, SPINE3, k)                            # 어깨가 앞서 돌며 출렁
    spin = M.turn(spin, "Head", [(0.0, (0.0, -20.0, 0.0))])
    spin = M.turn(spin, "upperarm_r", [(float(x), (0.0, 0.0, 8.0 * np.sin(2 * np.pi * x / REV))) for x in t])  # 칼 오르내림
    land0 = STEP - 2 * LEAD / 720.0
    bob = [(float(x), (0.0, -BOB * 0.5 * (1.0 + np.cos(2 * np.pi * (x - land0) * 4.0 / REV)), 0.0)) for x in t]
    spin = M.move(spin, "pelvis", bob)
    # 감기 끝 몸 방향(≈ +3°)에서 이어 오른쪽으로(− 쪽) 한 바퀴 0.5초
    yw = float(M.hip_yaw(wind)[-1])
    spin = M.face(spin, [(float(x), yw - 360.0 * (float(x) + 1.0 / M.FPS) / REV) for x in t])
    # 감기 골반도 모델 원점 쪽으로 옮겨 둠(감는 동안 무게가 가운데로 들어옴)
    _, Pw = M.fk(wind)
    wx, wy, wz = Pw["pelvis"][-1]
    wind = M.move(wind, "pelvis", [(0.0, (0.0, 0.0, 0.0)), (WIND, (-wx, PEL_Y - wy, -wz))])
    return M.cat(wind, spin, blend=0.0)


def feet(c: M.Clip, v: float) -> M.Clip:
    """두 발을 걸음 규칙으로(다리 IK). v = 모델 앞(+z)으로 가는 빠르기 — 디딘 발은 세상에 붙어 모델 기준 뒤로 흐른다."""
    t = c.times
    th = M.hip_yaw(c)                     # 몸 방향(이어진 값)
    _, P0 = M.fk(c)
    org = np.stack([np.zeros_like(t), np.zeros_like(t), v * t], -1)   # 세상 기준 주인공 자리(모델 원점)
    out = c
    plant_t = STEP - 2 * LEAD / 720.0    # 옮기는 시간
    for s, cdeg in SIDES.items():
        lifts = [PHASE[s] + k * STEP for k in range(int(t[-1] / STEP) + 3)]
        pos_w = np.zeros((len(t), 3))
        # 처음 디딘 자리(동작 처음 발 자리, 들리기 전까지의 가운데에 오게 앞으로)
        cur_w = P0["foot_" + s][0].copy()
        cur_w[1] = FOOT_Y
        cur_w[2] += v * lifts[0] * 0.5
        seg = [(-1.0, lifts[0], cur_w)]     # (디딘 때, 들릴 때, 세상 자리)
        for k, tl in enumerate(lifts):
            tland = tl + plant_t
            i = int(np.clip(np.searchsorted(t, tland), 0, len(t) - 1))
            thl = float(np.interp(tland, t, th))
            e = np.array([0.0, FOOT_Y, v * tland]) + R_FOOT * _dir(thl + cdeg - LEAD) + np.array([0.0, 0.0, v * (STEP - plant_t) * 0.5])
            seg.append((tland, tland + (STEP - plant_t), e))
        for j, x in enumerate(t):
            for a in range(len(seg)):
                t_on, t_off, pw = seg[a]
                if t_on <= x <= t_off or (a == 0 and x <= t_off):
                    pos_w[j] = pw
                    break
                if a + 1 < len(seg) and t_off < x < seg[a + 1][0]:
                    # 옮김: 몸 기준(골반 둘레) 좌표를 각·반지름으로 이어 감
                    nb_on = seg[a + 1][0]
                    u = (x - t_off) / max(nb_on - t_off, 1e-6)
                    e_ = u * u * (3 - 2 * u)
                    o0 = np.array([0.0, 0.0, v * t_off])
                    o1 = np.array([0.0, 0.0, v * nb_on])
                    th0 = float(np.interp(t_off, t, th))
                    th1 = float(np.interp(nb_on, t, th))
                    r0 = _rot_y(pw - o0, -th0)
                    r1 = _rot_y(seg[a + 1][2] - o1, -th1)
                    a0 = np.degrees(np.arctan2(r0[0], r0[2]))
                    a1 = np.degrees(np.arctan2(r1[0], r1[2]))
                    da = (a1 - a0 + 180.0) % 360.0 - 180.0
                    rad = np.hypot(r0[0], r0[2]) * (1 - e_) + np.hypot(r1[0], r1[2]) * e_
                    rel = rad * _dir(a0 + da * e_)
                    pos_w[j] = np.array([0.0, 0.0, v * x]) + _rot_y(rel, float(th[j]))
                    pos_w[j][1] = FOOT_Y + LIFT * np.sin(np.pi * u)
                    break
        tgt = pos_w - org
        fwd = _dir(th)
        left = _dir(th + 90.0)
        side = 1.0 if s == "l" else -1.0
        pole = fwd + left * 0.15 * side
        keys = [(float(x), tuple(tgt[j]), 1.0) for j, x in enumerate(t)]
        out = M._ik(out, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis", keys, pole, True)
    return out


def probe(c: M.Clip, v: float, name: str) -> None:
    """세상 기준 발 미끄러짐(디딘 동안)·발 높이·손발 움직임."""
    _, P = M.fk(c)
    t = c.times
    org = np.stack([np.zeros_like(t), np.zeros_like(t), v * t], -1)
    for s in ("l", "r"):
        w = P["foot_" + s] + org
        low = w[:, 1] < FOOT_Y + 0.02
        sp = np.linalg.norm(np.diff(w[:, [0, 2]], axis=0), axis=1) * M.FPS
        ok = low[1:] & low[:-1]
        print(f"  {name} {s}: 디딘 장면 {ok.sum()}/{len(ok)} · 디딘 동안 미끄러짐 가운데 {np.median(sp[ok]) if ok.any() else 0:.2f}m/s "
              f"· 가장 큼 {sp[ok].max() if ok.any() else 0:.2f} · 발 높이 {w[:, 1].min():.3f}~{w[:, 1].max():.3f}")
    hy = M.hip_yaw(c)
    print(f"  {name} 골반 방향 {hy[0]:.0f}° → {hy[-1]:.0f}° · 골반 높이 {P['pelvis'][:, 1].min():.2f}~{P['pelvis'][:, 1].max():.2f}")
    # 다리 길이 넘침(IK가 닿지 못한 자리)
    for s in ("l", "r"):
        d = np.linalg.norm(P["foot_" + s] - P["thigh_" + s], axis=1)
        print(f"  {name} {s} 엉덩이~발목 {d.min():.2f}~{d.max():.2f}m(다리 0.89)")


if __name__ == "__main__":
    up = upper_body()
    out = {"b_whirl": feet(up, 0.0), "b_whirl_run": feet(up, RUN_V)}
    for k, v in out.items():
        print(k, round(v.length, 2))
        probe(v, RUN_V if k.endswith("run") else 0.0, k)
    if "--write" in sys.argv:
        M.write(out)
