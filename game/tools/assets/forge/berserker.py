import sys; import os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import motion_forge as M, numpy as np
## 파수꾼 Q·W 전용 동작 + 직업 공통 귀환·일어남(g1.3.152, 성훈 님 12-21 16:14 「피격·귀환 다 대충 겉보기용」).
## 예전 Q = 칼 연속베기(m_sword_combo)의 한 토막을 되풀이, W = 같은 동작 앞 토막 — 평타·가름과 같은 동작을 빌려 썼다.
F = 1/30
spin = M.load('sword_spin'); heavy = M.load('heavy_c'); gidle = M.load('gs_idle')
out = {}

# Q 회오리(b_whirl): 0.2초에 몸을 감았다 풀며 칼을 옆으로 뻗고(첫 판정 0.2초), 그 뒤는 뻗은 자세로 돈다.
# 몸 돌림은 화면(노드 회전 1080°/초)이 하므로 동작은 '뻗은 자세 + 도는 힘에 끌리는 윗몸·낮은 무릎·위아래 출렁임'.
# 뻗은 자세 = 큰 휩쓸기(heavy_c)의 칼이 옆으로 가장 멀리 뻗은 순간(0.5초) — 칼이 땅과 나란히 바깥을 가리킨다.
wind = M.retime(M.seg(heavy, 0.25, 0.5), 0.2)
pose = M.hold(heavy, 0.5, 0.6)
pose = M.turn_spread(pose, ['spine_01', 'spine_02', 'spine_03'], [(0.0, (4, -8, -4)), (0.3, (6, -12, -6)), (0.6, (4, -8, -4))])
pose = M.turn(pose, 'Head', [(0.0, (0, 14, 0)), (0.6, (0, 14, 0))])   # 머리는 도는 쪽을 먼저 본다
pose = M.sink(pose, [(0.0, (0, 0.04, 0)), (0.15, (0, 0.0, 0)), (0.3, (0, 0.04, 0)), (0.45, (0, 0.0, 0)), (0.6, (0, 0.04, 0))])
pose = M.loopify(pose, 0.15)
out['b_whirl'] = M.cat(wind, pose, blend=0.05)
# W 처형 베기(b_exec): 0~0.36 왼쪽 어깨 뒤로 크게 감음(윗몸 +40° 비틀고 무릎을 낮춤) → 0.36~0.48 반 걸음 내디디며
# 300° 휩쓸기(규칙 판정 0.48) → 윗몸이 반대로 -55°까지 끌려가며 멈춤 → 0.74 끊기 가능, 1.0에 서기.
hc = M.warp(heavy, [(0.0, 0.0), (0.36, 0.38), (0.48, 0.5), (0.74, 0.62), (1.0, 0.7)])
hc = M.turn_spread(hc, ['spine_01', 'spine_02', 'spine_03'],
                   [(0.0, (0, 0, 0)), (0.3, (6, 40, 4)), (0.38, (8, 44, 4)), (0.48, (4, -10, 0)), (0.62, (6, -55, -6)), (0.8, (2, -30, 0)), (1.0, (0, 0, 0))])
hc = M.sink(hc, [(0.0, (0, 0, 0)), (0.32, (0, -0.12, -0.05)), (0.48, (0, -0.16, 0.1)), (0.7, (0, -0.1, 0.08)), (1.0, (0, 0, 0))])
out['b_exec'] = M.cat(hc, M.hold(gidle, 0.0, 0.2), blend=0.12)

# 귀환(x_recall_l: 왼손 / x_recall_r: 오른손 — 길잡이는 왼손에 활): 한쪽 무릎을 꿇고 빈손을 머리 위 귀환 문자로 뻗는다.
kn = M.load('kneel_fix')
def recall(side: str, base: M.Clip) -> M.Clip:
    st = M.hold(base, 0.0, 0.55)
    k = M.splice(st, M.hold(kn, 1.0, 0.55), M.LEGS, b_time='same')
    w = M._keys_curve(st.times, [(0.0, 0.0), (0.45, 1.0)], 1)[:, 0]
    for bn in M.LEGS:   # 서 있다가 0.45초에 꿇음
        k.rot[bn] = M.qslerp(st.rot[bn], k.rot[bn], w)
        k.pos[bn] = st.pos[bn] * (1 - w[:, None]) + k.pos[bn] * w[:, None]
    x = 0.18 if side == 'l' else -0.18
    k = M.reach(k, side, [(0.0, tuple(M.where(k, 'hand_' + side, 0.0)), 0.0), (0.45, (x, 1.75, 0.3), 1.0), (0.55, (x, 1.78, 0.3), 1.0)],
                pole=(x * 4.0, -0.3, -1.0), keep_hand=False)
    k = M.turn_spread(k, ['spine_02', 'spine_03'], [(0.0, (0, 0, 0)), (0.45, (-10, 0, 0))])   # 문자를 올려다봄
    k = M.turn(k, 'Head', [(0.0, (0, 0, 0)), (0.45, (-22, 0, 0))])
    return k
out['x_recall_l'] = recall('l', gidle)
out['x_recall_r'] = recall('r', M.load('h_idle'))
out['x_recall_m'] = recall('l', M.load('l_idle'))   # 점등사: 오른손 지팡이는 서기 자세 그대로

# 일어남(x_getup): 쓰러진 자리(뒤로 누움, death_a 끝)에서 몸을 일으켜 무릎을 짚고 선다 — 쓰러짐(0.6~1.2초)을 거꾸로 느리게.
da = M.load('death_a')
up = M.warp(da, [(0.0, 2.4), (0.25, 1.2), (0.9, 0.7), (1.2, 0.6)])
up = M.reach(up, 'l', [(0.0, tuple(M.where(up, 'hand_l', 0.0)), 0.0), (0.2, (0.35, 0.05, -0.35), 1.0), (0.55, (0.3, 0.05, -0.2), 1.0), (0.8, tuple(M.where(up, 'hand_l', 0.8)), 0.0)],
             pole=(1.0, 0.0, -0.5), keep_hand=False)
out['x_getup'] = M.cat(up, M.hold(gidle, 0.0, 0.35), blend=0.3)

for k, v in out.items():
    print(k, round(v.length, 2))
M.write(out)
