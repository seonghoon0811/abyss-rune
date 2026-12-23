"""길잡이 전직 기술 제 동작(g1.3.405, 빌려 쓰던 h_pierce·h_sky·h_seek을 바꿈) — archery.py 쏘기 틀로 짓는다.

  python3 game/tools/assets/forge/hunter_adv.py [--only=h_star,h_star_c] [--dry]

hunter_arts.py와 같은 약속: 쏘기마다 두 벌(h_x = 낮은 준비에서, h_x_c = set에서), 놓는 순간 = 규칙 strikes[0].t.
  h_star     샛별 저격(별잡이 1차, 놓음 0.6초): 오른 무릎을 꿇고 오른 발뒤꿈치에 앉듯 낮게 내려앉으며 활 아래 끝을 땅에 세워 박고
             온몸을 실어 끝까지 당김 → 놓는 순간 반동에 활 끝이 땅에서 튀어 오르고 꿇은 몸이 뒤로 밀림 → 일어섬.
  h_strings  하늘을 매는 시위(별잡이 2차, 놓음 0.5초): 몸을 젖혀 활을 눕힌 채 하늘(56°)로 당겨 왼쪽에서 오른쪽으로 쓸며 흩어 쏨 →
             비운 시위 손을 머리 위로 뻗어 하늘의 줄을 움켜쥠 → 몸을 과녁 쪽으로 틀며 낮게 주저앉아 주먹째 땅으로 끌어내려 맴 → 일어섬.
  h_sunrain  광휘의 비(빛발꾼 1차, 걸으며, 마지막 놓음 0.4초): 가슴을 펴고 고개를 젖혀 하늘 높이(72°)로 0.12초마다 세 발 —
             왼쪽·가운데·오른쪽으로 조금씩 옮겨 쏨 → 활을 하늘로 든 채 0.3초 → 내림. 걸을 때 다리는 게임의 다리 층(403)이 맡음.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import archery as A  # noqa: E402
import motion_forge as M  # noqa: E402

SET = 0.55          ## 겨눔 준비 자세의 raise(hunter.py와 같게)
BOW_HALF = 0.72     ## 손잡이에서 활 끝까지(hurt.BOW_HALF와 같게)
out = {}
ready = {}


def both(name, build, ready_t):
    out[name] = build(0.0)
    out[name + "_c"] = build(SET)
    ready[name] = ready_t


def bow_low(c):
    """장면마다 활 아래 끝(모델 공간)."""
    G, P = M.fk(c)
    q = G["hand_l"]
    o = P["hand_l"] + M.qrot(q, np.repeat(np.asarray(A.BOW_GRIP)[None], c.T, 0))
    ax = M.qrot(q, np.repeat(np.asarray(A.BOW_AXIS)[None], c.T, 0))
    a, b = o + ax * BOW_HALF, o - ax * BOW_HALF
    return np.where((a[:, 1] < b[:, 1])[:, None], a, b)


STAR = 0.6   ## 샛별 놓는 순간(규칙 saetbyeol strikes[0].t)
STAR_PLANT = (0.22, 0.6)   ## 활 끝이 땅에 박혀 있는 동안


def star(r0, fix=None):
    """샛별 저격: 0.22초에 내려앉으며 활 끝을 땅에 박음 → 0.52초까지 온몸으로 당김(가슴을 활 쪽으로 기울였다가 당기며 세움) → 0.6초 놓음.
    fix = 활 끝 높이를 땅에 맞추려 골반에 더하는 높이(장면마다, 굽고 재서 두 번 고침)."""
    a = STAR

    def body(hi, lo):
        lk = [(0.0, (0, 0, 0)), (0.06, (0.02, 0.06, 0.08)), (0.18, (0.07, 0.0, 0.2)), (1.0, (0.07, 0.0, 0.2)), (1.2, (0.03, 0.04, 0.08)),
              (1.36, (0, 0, 0))]
        rk = [(0.0, (0, 0, 0)), (0.1, (-0.02, 0.05, -0.1)), (0.22, (-0.04, 0.0, -0.2)), (a, (-0.04, 0.0, -0.2)), (a + 0.06, (-0.04, 0.0, -0.34)),
              (a + 0.2, (-0.04, 0.0, -0.37)), (1.0, (-0.04, 0.0, -0.35)), (1.2, (-0.02, 0.05, -0.15)), (1.38, (0, 0, 0))]
        toe_r = [(0.0, 0.0), (0.12, 30.0), (0.22, 62.0), (1.02, 62.0), (1.22, 20.0), (1.38, 0.0)]
        pel = _pel_keys(hi, pel_keys(a), fix)
        hi = A.legs(hi, pel=pel, l=lk, r=rk, toe_r=toe_r, pole_l=(0.2, 0.4, 1.0), pole_r=(0.0, -1.0, 0.25))
        lo = A.legs(lo, pel=pel, l=lk, r=rk, toe_r=toe_r, pole_l=(0.2, 0.4, 1.0), pole_r=(0.0, -1.0, 0.25))
        lean = [(0.0, (0, 0, 0)), (0.22, (24, 0, 0)), (0.3, (22, -4, 0)), (0.52, (16, -10, 0)), (a, (16, -10, 0)), (a + 0.08, (6, -4, 0)),
                (1.0, (8, 0, 0)), (1.3, (0, 0, 0))]
        hi = M.turn_spread(hi, ["spine_01", "spine_02", "spine_03"], lean)
        lo = M.turn_spread(lo, ["spine_01", "spine_02", "spine_03"], lean)
        hi = M.turn(hi, "Head", [(0.0, (0, 0, 0)), (0.22, (8, 0, 0)), (0.5, (10, 4, 0)), (a + 0.06, (2, 0, 0)), (1.3, (0, 0, 0))])
        hi = A.recoil(hi, [(a - 0.005, 0.0), (a + 0.05, 2.4), (a + 0.35, 0.6), (1.1, 0.0)])
        return hi, lo
    return A.shot(1.4, [(0.0, r0), (0.12, 0.6), (0.24, 1.0), (1.0, 1.0), (1.2, SET), (1.38, 0.0)],
                  [(0.0, 0.0), (0.22, 0.2), (0.3, 0.45), (0.52, 1.08), (a, 1.1), (a + 0.05, 0.1), (1.0, 0.0)],
                  [(a - 0.005, 0.0), (a + 0.035, 1.7), (a + 0.25, 1.3), (1.05, 0.0)], body=body,
                  kick=[(a - 0.005, 0.0), (a + 0.04, 1.9), (a + 0.35, 0.3), (1.0, 0.0)],
                  pitch=[(0.0, 0.0)], cant=[(0.0, 6.0), (0.22, 2.0), (1.0, 2.0), (1.3, 6.0)])


def pel_keys(a):
    return [(0.0, (0, 0, 0)), (0.1, (0.0, -0.2, -0.02)), (0.22, (0.0, -0.6, -0.08)), (0.26, (0.0, -0.615, -0.085)),
            (0.52, (0.0, -0.6, -0.1)), (a, (0.0, -0.6, -0.1)), (a + 0.06, (0.0, -0.56, -0.24)), (a + 0.2, (0.0, -0.59, -0.27)),
            (1.0, (0.0, -0.58, -0.25)), (1.18, (0.0, -0.3, -0.12)), (1.38, (0, 0, 0))]


def _pel_keys(c, keys, fix):
    """골반 키에 장면마다의 높이 고침을 더해 장면마다 키로."""
    v = M._keys_curve(c.times, keys, 3)
    if fix is not None:
        v[:, 1] += np.interp(c.times, fix[0], fix[1])
    return [(float(t), tuple(v[i])) for i, t in enumerate(c.times)]


def star_fixed(r0):
    """활 끝을 땅에 맞춤: 박혀 있는 동안 활 아래 끝 높이 − 0.02m만큼 골반을 내리고(두 번 되풀이), 앞뒤 0.08초는 섞어 듦."""
    fix = None
    for _ in range(2):
        c = star(r0, fix)
        low = bow_low(c)[:, 1]
        t = c.times
        w = np.clip(np.minimum((t - (STAR_PLANT[0] - 0.08)) / 0.08, (STAR_PLANT[1] + 0.04 - t) / 0.06), 0.0, 1.0)
        err = (low - 0.02) * w
        f0 = np.zeros_like(t) if fix is None else np.interp(t, fix[0], fix[1])
        fix = (t, f0 - err)
    return star(r0, fix)


def fingers_to(c, side, src, t_src, wkeys):
    """손가락을 src 그 순간 모양으로 wkeys(0~1) 무게만큼(쥔 주먹 등)."""
    s = M.load(src)
    i = int(np.argmin(np.abs(s.times - t_src)))
    w = M._keys_curve(c.times, wkeys, 1)[:, 0]
    out = c.copy()
    for b in (M.FINGERS_L if side == "l" else M.FINGERS_R):
        out.rot[b] = M.qslerp(c.rot[b], np.repeat(s.rot[b][i:i + 1], c.T, 0), w)
    return out


def arm_dir(c, side, keys, pole):
    """팔을 어깨에서 keys의 방향(모델 공간, 무게)으로 곧게 뻗음 — 닿는 자리 = 어깨 + 방향 × 0.6m(팔 길이를 넘으면 곧게 펴짐)."""
    _, P = M.fk(c)
    sh = P[f"upperarm_{side}"]
    dv = M._keys_curve(c.times, [(t, d) for t, d, _ in keys], 3)
    dv = dv / np.maximum(np.linalg.norm(dv, axis=1, keepdims=True), 1e-6)
    w = M._keys_curve(c.times, [(t, (wt,)) for t, _, wt in keys], 1)[:, 0]
    tgt = sh + dv * 0.6
    return M.reach(c, side, [(float(t), tuple(tgt[i]), float(w[i])) for i, t in enumerate(c.times)], pole=pole, keep_hand=False)


TIE = 0.5    ## 하늘을 매는 시위 놓는 순간(규칙 oejul strikes[0].t)
TIE_GRAB, TIE_SLAM = 0.74, 0.98   ## 하늘의 줄을 움켜쥠 · 주먹이 땅에 닿음


def strings(r0):
    """하늘을 매는 시위: 쏘고(0.5) → 움켜쥐고(0.74) → 땅에 맴(0.98) → 1.3초부터 일어섬. 끝 = 낮은 준비."""
    a, g, s_ = TIE, TIE_GRAB, TIE_SLAM

    def body(hi, lo):
        pel = [(0.0, (0, 0, 0)), (0.14, (0.0, -0.08, -0.03)), (a, (0.0, -0.06, -0.05)), (a + 0.05, (0.0, -0.04, -0.09)), (g, (0.0, 0.02, -0.04)),
               (s_ - 0.06, (0.0, -0.3, 0.16)), (s_, (0.0, -0.38, 0.2)), (s_ + 0.06, (0.0, -0.36, 0.19)), (1.25, (0.0, -0.37, 0.19)),
               (1.45, (0.0, -0.1, 0.05)), (1.6, (0, 0, 0))]
        rot = [(0.0, (0, 0, 0)), (g - 0.06, (0, 0, 0)), (s_, (0, 34, 0)), (1.25, (0, 32, 0)), (1.55, (0, 0, 0))]
        lk = [(0.0, (0, 0, 0)), (0.08, (0.02, 0.05, 0.06)), (0.16, (0.04, 0.0, 0.12)), (1.3, (0.04, 0.0, 0.12)), (1.45, (0.02, 0.04, 0.06)), (1.58, (0, 0, 0))]
        rk = [(0.0, (0, 0, 0)), (g - 0.04, (0, 0, 0)), (g + 0.08, (-0.1, 0.1, 0.32)), (s_ - 0.04, (-0.16, 0.0, 0.64)), (1.28, (-0.16, 0.0, 0.64)),
              (1.42, (-0.08, 0.08, 0.32)), (1.56, (0, 0, 0))]
        toe_l = [(0.0, 0.0), (g, 0.0), (s_, 34.0), (1.28, 34.0), (1.45, 0.0)]
        for nm in ("hi", "lo"):
            c = A.legs(hi if nm == "hi" else lo, pel=pel, rot=rot, l=lk, r=rk, toe_l=toe_l, pole_l=(0.3, -0.3, 1.0), pole_r=(-0.4, 0.2, 1.0))
            if nm == "hi":
                hi = c
            else:
                lo = c
        lean = [(0.0, (0, 0, 0)), (0.2, (-12, 0, 0)), (a, (-14, 0, 0)), (g, (-8, 6, 0)), (s_, (30, 10, 0)), (1.25, (28, 8, 0)), (1.55, (0, 0, 0))]
        hi = M.turn_spread(hi, ["spine_01", "spine_02", "spine_03"], lean)
        lo = M.turn_spread(lo, ["spine_01", "spine_02", "spine_03"], lean)
        hi = M.turn(hi, "Head", [(0.0, (0, 0, 0)), (0.2, (-14, 0, 0)), (g, (-24, 0, 0)), (s_, (-18, 0, 0)), (1.3, (-16, 0, 0)), (1.55, (0, 0, 0))])
        hi = A.recoil(hi, [(a - 0.005, 0.0), (a + 0.04, 1.4), (a + 0.2, 0.3), (g, 0.0)])
        return hi, lo
    c = A.shot(1.6, [(0.0, r0), (0.2, 1.0), (1.22, 1.0), (1.42, SET), (1.58, 0.0)],
               [(0.0, 0.0), (0.18, 0.4), (0.38, 1.05), (a, 1.05), (a + 0.05, 0.1), (0.8, 0.0)],
               [(a - 0.005, 0.0), (a + 0.035, 1.5), (a + 0.12, 1.2), (0.8, 0.0)], body=body,
               kick=[(a - 0.005, 0.0), (a + 0.04, 1.0), (a + 0.25, 0.0)],
               pitch=[(0.0, 0.0), (0.2, 56.0), (g, 52.0), (s_, 34.0), (1.22, 32.0), (1.45, 8.0)],
               yaw=[(0.0, 0.0), (0.2, 22.0), (0.36, 20.0), (a, 2.0), (a + 0.12, -16.0), (g, -10.0), (s_, 0.0), (1.4, 0.0)],
               cant=[(0.0, 8.0), (0.2, 42.0), (a + 0.1, 42.0), (s_, 18.0), (1.22, 18.0), (1.45, 8.0)])
    # 비운 시위 손: 머리 위로 뻗어 움켜쥐고(0.74) → 몸 오른쪽 바깥으로 크게 돌려(0.86, 어깨 높이) → 오른 무릎 바깥 땅 쪽으로 끌어내림(0.98)
    # → 버팀 → 시위로 돌아감(1.42). 앞으로 곧장 내리면 허벅지·망토에 가려 어느 쪽에서도 안 보였음.
    up = (0.0, 1.0, 0.25)
    side = (-0.85, 0.05, 0.25)
    down = (-0.7, -0.6, 0.2)
    low = (-0.62, -0.76, 0.12)
    c = arm_dir(c, "r", [(0.0, up, 0.0), (a + 0.08, up, 0.0), (g - 0.08, up, 1.0), (g, up, 1.0), (0.86, side, 1.0), (s_ - 0.04, down, 1.0),
                         (s_, low, 1.0), (1.26, low, 1.0), (1.42, low, 0.0)], pole=(-0.2, -0.4, -0.9))
    c = fingers_to(c, "r", "gs_idle", 0.0, [(0.0, 0.0), (g - 0.1, 0.0), (g, 1.0), (1.3, 1.0), (1.42, 0.0)])
    return c


SUN = (0.16, 0.28, 0.4)   ## 광휘의 비 세 발(마지막 = 규칙 yeoubi strikes[0].t, 이때 빛기둥이 섬)


def sunrain(r0):
    """광휘의 비: 세 발을 0.12초마다 하늘(72°)로, 활은 왼쪽(+10°)·가운데·오른쪽(−10°)으로 옮겨 감. 놓을 때마다 가슴이 작게 튐."""
    last = SUN[-1]
    draw = [(0.0, 0.0), (0.12, 0.9)]
    loose = [(0.0, 0.0)]
    kick = [(0.0, 0.0)]
    rec = [(0.0, 0.0)]
    for k, t in enumerate(SUN):
        if k > 0:
            draw.append((round(t - 0.07, 3), 0.12))
        draw.append((t, 0.95 if t == last else 0.85))
        loose += [(round(t - 0.005, 3), 0.0), (round(t + 0.03, 3), 1.2 if t == last else 0.6)]
        kick += [(round(t - 0.005, 3), 0.0), (round(t + 0.035, 3), 0.8 if t == last else 0.45)]
        rec += [(t, 0.0), (round(t + 0.03, 3), 1.2 if t == last else 0.6)]
        if t != last:
            loose.append((round(t + 0.06, 3), 0.0))
            kick.append((round(t + 0.08, 3), 0.0))
            rec.append((round(t + 0.09, 3), 0.0))
    draw += [(last + 0.05, 0.1), (0.9, 0.0)]
    loose += [(last + 0.2, 1.0), (0.95, 0.0)]
    kick += [(last + 0.25, 0.0)]
    rec += [(last + 0.25, 0.3), (0.8, 0.0)]

    def body(hi, lo):
        pel = [(0.0, (0, 0, 0)), (0.1, (0.0, -0.05, 0.0)), (last, (0.0, -0.04, 0.0)), (last + 0.05, (0.0, -0.02, -0.04)), (0.85, (0.0, -0.03, -0.02)),
               (1.15, (0, 0, 0))]
        lk = [(0.0, (0, 0, 0)), (0.06, (0.02, 0.04, 0.04)), (0.12, (0.04, 0.0, 0.08)), (1.0, (0.04, 0.0, 0.08)), (1.1, (0.02, 0.03, 0.04)), (1.2, (0, 0, 0))]
        toe = [(0.0, 0.0), (0.1, 0.0), (last, 12.0), (0.75, 12.0), (0.95, 0.0)]
        hi = A.legs(hi, pel=pel, l=lk, toe_r=toe)
        lo = A.legs(lo, pel=pel, l=lk, toe_r=toe)
        arch = [(0.0, (0, 0, 0)), (0.12, (-14, 0, 0)), (last, (-18, 0, 0)), (0.8, (-16, 0, 0)), (1.12, (0, 0, 0))]
        hi = M.turn_spread(hi, ["spine_01", "spine_02", "spine_03"], arch)
        lo = M.turn_spread(lo, ["spine_01", "spine_02", "spine_03"], arch)
        hi = M.turn(hi, "Head", [(0.0, (0, 0, 0)), (0.12, (-18, 0, 0)), (last + 0.1, (-26, 0, 0)), (0.8, (-22, 0, 0)), (1.12, (0, 0, 0))])
        hi = A.recoil(hi, rec)
        return hi, lo
    return A.shot(1.4, [(0.0, r0), (0.12, 1.0), (0.82, 1.0), (1.0, SET), (1.15, SET), (1.38, 0.0)], draw, loose, body=body, kick=kick,
                  pitch=[(0.0, 0.0), (0.12, 72.0), (0.8, 70.0), (1.05, 10.0)],
                  yaw=[(0.0, 0.0), (0.1, 10.0), (SUN[0], 10.0), (SUN[1], 0.0), (last, -10.0), (0.8, -6.0), (1.05, 0.0)],
                  cant=[(0.0, 6.0), (0.12, 16.0), (0.8, 16.0), (1.05, 6.0)])


both("h_star", star_fixed, 1.2)
both("h_strings", strings, 1.42)
both("h_sunrain", sunrain, 1.15)

if __name__ == "__main__":
    import hurt as H
    for k, v in out.items():
        print(k, round(v.length, 2))
    for k in out:
        c = out[k]
        print(" ", k, "굳은 구간", M.held(c), "· 손목 최대 l%.0f r%.0f · 발 최저 %+.3f · 활 끝 최저 %+.3f" % (
            H.wrist_deg(c, "l").max(), H.wrist_deg(c, "r").max(), A.lowest(c).min(), bow_low(c)[:, 1].min()))
    for k, hits in (("h_strings", [TIE]), ("h_sunrain", list(SUN))):
        A.check(out[k], k, hits)
        c = out[k]
        G, P = M.fk(c)
        i = int(round(TIE_SLAM * 30))
        if k == "h_strings":
            print(f"  주먹 땅 {P['hand_r'][i, 1]:+.2f}m(0.98초) · 움켜쥔 손 {P['hand_r'][int(round(TIE_GRAB * 30)), 1]:.2f}m")
    for k, hits in (("h_star", [STAR]), ("h_star_c", [STAR])):
        A.check(out[k], k, hits)
        c = out[k]
        G, P = M.fk(c)
        low = bow_low(c)[:, 1]
        t = c.times
        m = (t >= STAR_PLANT[0]) & (t <= STAR_PLANT[1])
        print(f"  활 끝 박힘 {low[m].min():+.3f}~{low[m].max():+.3f} · 전체 최저 {low.min():+.3f} · 손목 l{H.wrist_deg(c, 'l').max():.0f} r{H.wrist_deg(c, 'r').max():.0f}"
              f" · 발 최저 {A.lowest(c).min():+.3f} · 오른 무릎 {P['calf_r'][m, 1].min():.2f}~{P['calf_r'][m, 1].max():.2f} · 골반 {P['pelvis'][:, 1].min():.2f}"
              f" · 머리 {P['Head'][m, 1].min():.2f}")
    print("READY", ready)
    only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
    if "--dry" not in sys.argv:
        M.write({k: v for k, v in out.items() if not only or k in only[0]})
