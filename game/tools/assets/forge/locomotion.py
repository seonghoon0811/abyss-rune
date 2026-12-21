import sys; import os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import motion_forge as M, numpy as np
BOW_UP=(0,0,1); BOW_ARROW=(0,1,0)          # 활: 손 국소 +Z = 활 위 끝, +Y = 아래팔 연장
STAFF_UP=(0.052,-0.707,0.705); STAFF_SIDE=(0,1,0)   # 등불 지팡이: 무기 +Y(등불 쪽)를 손 국소로

def follow(c, off, bone='pelvis'):
    G,P=M.fk(c); p=P[bone]
    return [(t,(p[i,0]+off[0],p[i,1]+off[1],p[i,2]+off[2]),1.0) for i,t in enumerate(c.times)]

legs=M.blend_loops(M.load('jog'),M.load('sprint'),0.2,bob=0.55)
out={}
# 길잡이 달리기: 몸을 숙이고 활은 왼손에 비스듬히 붙들고 뜀
h=M.turn_spread(legs,['spine_01','spine_02'],[(0,(8,0,0))])
h=M.reach(h,'l',follow(h,(0.24,0.02,0.30)),pole=(1,-0.2,-0.8),keep_hand=False)
h=M.orient(h,'hand_l',BOW_UP,[(0,(0.15,0.85,0.5))],BOW_ARROW,[(0,(0.0,-0.3,0.95))])
h=M.damp(h,['upperarm_r','lowerarm_r'],0.35); h=M.damp(h,['spine_03','neck_01','Head'],0.4)
out['h_run']=h
# 점등사 달리기: 몸은 곧게, 지팡이는 오른손에 세워 들고(등불이 위), 왼팔만 흔듦
m=M.turn_spread(legs,['spine_01','spine_02'],[(0,(-12,0,0))])
m=M.reach(m,'r',follow(m,(-0.27,0.12,0.22)),pole=(-1,-0.2,-0.6),keep_hand=False)
m=M.orient(m,'hand_r',STAFF_UP,[(0,(-0.1,0.97,0.0))],STAFF_SIDE,[(0,(0,-0.3,0.95))])
m=M.damp(m,['upperarm_l','lowerarm_l'],0.25); m=M.damp(m,['spine_03','neck_01','Head'],0.4)
out['l_run']=m
# 서기
idle=M.load('idle')
hi=M.turn_spread(idle,['spine_01','spine_02'],[(0,(5,-12,0))])
hi=M.reach(hi,'l',follow(hi,(0.27,-0.06,0.14)),pole=(1,-0.3,-0.5),keep_hand=False)
hi=M.orient(hi,'hand_l',BOW_UP,[(0,(0.25,0.9,0.35))],BOW_ARROW,[(0,(0.1,-0.8,0.5))])
out['h_idle']=hi
li=M.reach(idle,'r',follow(idle,(-0.3,0.2,0.18)),pole=(-1,-0.4,-0.4),keep_hand=False)
li=M.orient(li,'hand_r',STAFF_UP,[(0,(-0.05,1,0.08))],STAFF_SIDE,[(0,(0,-0.3,1))])
out['l_idle']=li
wk=M.load('walk')
hw=M.reach(wk,'l',follow(wk,(0.26,-0.04,0.16)),pole=(1,-0.3,-0.5),keep_hand=False)
hw=M.orient(hw,'hand_l',BOW_UP,[(0,(0.25,0.9,0.35))],BOW_ARROW,[(0,(0.1,-0.8,0.5))])
out['h_walk']=hw
lw=M.reach(wk,'r',follow(wk,(-0.3,0.2,0.2)),pole=(-1,-0.4,-0.4),keep_hand=False)
lw=M.orient(lw,'hand_r',STAFF_UP,[(0,(-0.05,1,0.1))],STAFF_SIDE,[(0,(0,-0.3,1))])
lw=M.damp(lw,['upperarm_l','lowerarm_l'],0.3)
out['l_walk']=lw
for k,v in out.items(): print(k, round(v.length,2), 'speed' , round(M.ground_speed(v),2) if 'run' in k else '')
M.write(out)
