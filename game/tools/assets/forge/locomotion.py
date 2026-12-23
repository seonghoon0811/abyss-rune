import sys; import os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import motion_forge as M, numpy as np
BOW_UP=(0,0,1); BOW_ARROW=(0,1,0)          # 활: 손 국소 +Z = 활 위 끝, +Y = 아래팔 연장
STAFF_UP=M.STAFF_UP; STAFF_SIDE=(0,1,0)   # 등불 지팡이: 무기 +Y(등불 쪽)를 손 국소로

def follow(c, off, bone='pelvis'):
    G,P=M.fk(c); p=P[bone]
    return [(t,(p[i,0]+off[0],p[i,1]+off[1],p[i,2]+off[2]),1.0) for i,t in enumerate(c.times)]

legs=M.blend_loops(M.load('jog'),M.load('sprint'),0.2,bob=0.55)
out={}
# 길잡이 서기·걷기·달리기는 g1.3.188부터 forge/hunter.py(낮은 준비 자세·시위 손가락과 함께)
# 점등사 달리기: 몸은 곧게, 지팡이는 오른손에 세워 들고(등불이 위), 왼팔만 흔듦
m=M.turn_spread(legs,['spine_01','spine_02'],[(0,(-12,0,0))])
m=M.reach(m,'r',follow(m,(-0.27,0.12,0.22)),pole=(-1,-0.2,-0.6),keep_hand=False)
m=M.orient(m,'hand_r',STAFF_UP,[(0,(-0.1,0.97,0.0))],STAFF_SIDE,[(0,(0,-0.3,0.95))])
m=M.damp(m,['upperarm_l','lowerarm_l'],0.25); m=M.damp(m,['spine_03','neck_01','Head'],0.4)
out['l_run']=m
# 서기
idle=M.load('idle')
# g1.3.384: 손을 아래팔이 눕는 높이(골반 위 0.35m, 팔꿈치는 옆구리 아래)로 들고 손목은 거의 편 채 지팡이를 쥠(M.hold_staff) — 예전엔 골반 위 0.2m에서
# 아래팔이 36° 숙고 손목을 꺾어 자루를 세웠다.
li=M.reach(idle,'r',follow(idle,(-0.3,0.35,0.24)),pole=(-0.6,-1,-0.3),keep_hand=False)   # 팔꿈치는 옆구리 아래로
li=M.hold_staff(li,[(0,(-0.05,1,0.08))],[(0,(0,-0.3,1))],0.55)
out['l_idle']=li
wk=M.load('walk')
lw=M.reach(wk,'r',follow(wk,(-0.3,0.2,0.2)),pole=(-1,-0.4,-0.4),keep_hand=False)
lw=M.orient(lw,'hand_r',STAFF_UP,[(0,(-0.05,1,0.1))],STAFF_SIDE,[(0,(0,-0.3,1))])
lw=M.damp(lw,['upperarm_l','lowerarm_l'],0.3)
out['l_walk']=lw
out={k:M.staff_clear(v) for k,v in out.items()}   # g1.3.386: 물미가 땅 밑으로 들어가는 장면만 손을 들어 올림
for k,v in out.items(): print(k, round(v.length,2), 'speed' , round(M.ground_speed(v),2) if 'run' in k else '')
M.write(out)
