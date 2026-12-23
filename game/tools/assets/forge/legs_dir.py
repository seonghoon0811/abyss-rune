"""걸으며·달리며 쏘기 다리(g1.3.403) — 기술을 쓰며 걸을 때(walk_k)·달리며 쏠 때(길잡이 combo.run_shoot) 윗몸은 기술 동작 그대로 두고
다리만 가는 쪽으로 달리게 하는 다리 층(src/view/leg_layer.gd)이 쓰는 고리 동작.

  python3 game/tools/assets/forge/legs_dir.py [--dry]

  lg_back  뒷걸음 달리기: 100STYLE Rushed_BR(motion_bank b_rush_runback, 초속 2.1m·한 바퀴 0.6초)의 발 길을 가는 쪽으로 1.45배 늘이고
           (보폭 1.24m → 1.8m) 비껴 가던 5°를 곧게 편 뒤 다리 IK로 다시 풂. 골반은 4cm 낮춰 무릎을 굽힌 채 뒤로 밟음.
앞·옆으로 갈 때는 직업 달리기(h_run·l_run·b_run)의 다리를 가는 쪽으로 돌려 씀(층이 골반을 반만 돌리고 등뼈가 나머지를 되돌림) —
그래서 구울 것은 뒷걸음 하나다. 값(STRIDE·왼발 딛는 위상)은 굽고 나서 찍는 값을 leg_layer.gd에 적는다.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import numpy as np  # noqa: E402
import motion_forge as M  # noqa: E402

BANK = "/mnt/project-files/motion-1223/bank/motion_bank.glb"
STRETCH = 1.45      ## 가는 쪽 보폭 늘림
LIFT = 1.25         ## 발 드는 높이 늘림
SINK = 0.04         ## 골반 낮춤(m)


def travel(c, thr=0.035):
    """땅에 닿은 앞볼이 뒤로 밀리는 빠르기의 중앙값 → 몸이 가는 쪽(x, z) m/s."""
    _, P = M.fk(c)
    lo = min(P["ball_l"][:, 1].min(), P["ball_r"][:, 1].min())
    vs = []
    for f in ("ball_l", "ball_r"):
        p = P[f]
        for i in range(c.T - 1):
            if p[i, 1] < lo + thr and p[i + 1, 1] < lo + thr:
                vs.append((p[i + 1] - p[i])[[0, 2]] * M.FPS)
    return -np.median(np.array(vs), axis=0)


def contact_phase(c, side="l", thr=0.035):
    """그 발 앞볼이 땅에 막 닿는 위상(0~1)."""
    _, P = M.fk(c)
    y = P[f"ball_{side}"][:, 1]
    lo = y.min()
    on = y < lo + thr
    for i in range(c.T):
        if on[i] and not on[i - 1]:
            return c.times[i] / c.length
    return 0.0


def back():
    src = M.load("b_rush_runback", BANK)
    v = travel(src)
    yaw = np.arctan2(v[0], -v[1])          # 뒤(−z)에서 비껴 간 각
    ca, sa = np.cos(-yaw), np.sin(-yaw)
    G0, P0 = M.fk(src)
    out = M.move(src, "pelvis", [(0.0, (0.0, -SINK, 0.0))])
    T = src.times
    for s, pole in (("l", (0.15, 0.0, 1.0)), ("r", (-0.15, 0.0, 1.0))):
        rel = P0[f"foot_{s}"] - P0["pelvis"]
        x, z = rel[:, 0] * ca - rel[:, 2] * sa, rel[:, 0] * sa + rel[:, 2] * ca   # 곧게 펴기
        zm = z.mean()
        z = zm + (z - zm) * STRETCH
        y0 = P0[f"foot_{s}"][:, 1]
        y = y0.min() + (y0 - y0.min()) * LIFT
        pel = P0["pelvis"] + np.array((0.0, -SINK, 0.0))
        tgt = np.stack([pel[:, 0] + x, y, pel[:, 2] + z], 1)
        out = M._ik(out, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis", [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(T)], pole, True)
        G1, _ = M.fk(out)   # 발 방향은 원본(곧게 편 만큼만 돌림)
        q = M.qaxis(np.array((0.0, 1.0, 0.0)), -np.degrees(yaw))
        want = np.stack([M.qmul(q, G0[f"foot_{s}"][i]) for i in range(len(T))])
        out.rot[f"foot_{s}"] = M.qnorm(M.qmul(M.qinv(G1[f"calf_{s}"]), want))
    return out


out = {"lg_back": back()}

if __name__ == "__main__":
    for k, c in out.items():
        v = travel(c)
        _, P = M.fk(c)
        lo = np.minimum(P["ball_l"][:, 1], P["ball_r"][:, 1])
        print(f"{k}: {c.length:.3f}초 가는 쪽 x{v[0]:+.2f} z{v[1]:+.2f} = 초속 {np.hypot(*v):.2f}m(STRIDE) 왼발 딛는 위상 {contact_phase(c, 'l'):.3f}"
              f" 오른발 {contact_phase(c, 'r'):.3f} 골반 {P['pelvis'][:, 1].mean():.2f} 앞볼 최저 {lo.min():.3f}~{lo.max():.3f}")
    if "--dry" not in sys.argv:
        M.write(out)
