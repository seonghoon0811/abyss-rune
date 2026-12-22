import sys; import os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import motion_forge as M, numpy as np
F=1/30
FWD=(0,0,1)
notch=M.load('bow_notch'); shoot=M.load('bow_shoot'); pull=M.load('m_bow_pull'); rel=M.load('m_bow_release')
idle=M.load('h_idle')
DRAW=M.seg(notch,0.55,1.1)
REL=M.seg(shoot,0,0.6)

def settle(c, tail=0.18):
    """끝을 길잡이 서기 자세로 섞어 닫는다."""
    return M.cat(c, M.hold(idle,0.0,tail+0.1), blend=tail)

def shot(draw_len, rel_k=1.0, draw=DRAW, release=REL):
    return M.cat(M.retime(draw, draw_len - F), M.speed(release, rel_k), blend=0.0)

out={}
# 평타 1: 허리에서 채듯 짧게 당겨 쏨 — 몸통이 쏘는 순간 확 돌았다 돌아옴
a=shot(0.17, 1.4, draw=M.seg(notch,0.75,1.1))
a=M.aim_at(a,0.17,FWD)
a=M.turn_spread(a,['spine_02','spine_03'],[(0.0,(0,8,0)),(0.15,(0,8,0)),(0.2,(-3,-6,0)),(0.4,(0,0,0))])
a=M.sink(a,[(0.1,(0,0,0)),(0.18,(0,-0.04,-0.03)),(0.4,(0,0,0))])
out['h_atk1']=settle(a)
# 평타 2: 활을 25° 눕혀 빠르게 한 대 더 — 몸을 왼쪽으로 기울임
b=shot(0.15, 1.5, draw=M.seg(notch,0.8,1.1))
b=M.aim_at(b,0.15,FWD)
b=M.turn(b,'hand_l',[(0.0,(0,0,0)),(0.12,(0,0,-45)),(0.4,(0,0,-30)),(0.6,(0,0,0))])
b=M.turn_spread(b,['spine_01','spine_02','spine_03'],[(0.0,(0,0,0)),(0.12,(6,-10,-16)),(0.4,(4,-6,-12)),(0.62,(0,0,0))])
b=M.sink(b,[(0.0,(0,0,0)),(0.12,(-0.2,-0.09,0)),(0.4,(-0.2,-0.08,0)),(0.62,(0,0,0))])
out['h_atk2']=settle(b)
# 평타 3 꿰는 화살: 다리를 벌려 낮추고 끝까지 당겨(깊은 당김) → 놓는 순간 몸이 뒤로 튐
dp=M.seg(pull,0.25,1.18)
c=M.cat(M.retime(dp,0.36-F), M.speed(M.seg(rel,0,0.5),2.0), blend=0.0)
c=M.cat(c, M.speed(M.seg(shoot,0.3,0.6),1.0), blend=0.08)
c=M.aim_at(c,0.36,FWD)
c=M.sink(c,[(0.0,(0,-0.02,0)),(0.3,(0,-0.12,0)),(0.36,(0,-0.13,0)),(0.44,(0,-0.08,-0.12)),(0.8,(0,0,0))])
c=M.turn_spread(c,['spine_01','spine_02','spine_03'],[(0.3,(0,0,0)),(0.36,(0,0,0)),(0.42,(-10,0,0)),(0.75,(0,0,0))])
out['h_atk3']=settle(c,0.2)
# Q 갈래 화살: 활을 거의 눕혀(70°) 당기고, 놓는 순간 몸통을 좌→우로 쓸며 부채꼴
q=shot(0.26,1.2)
q=M.aim_at(q,0.26,FWD)
q=M.turn(q,'hand_l',[(0.0,(0,0,0)),(0.18,(0,0,-70)),(0.5,(0,0,-70)),(0.7,(0,0,0))])
q=M.turn_spread(q,['spine_01','spine_02','spine_03'],[(0.0,(0,0,0)),(0.24,(0,22,0)),(0.27,(0,22,0)),(0.40,(0,-22,0)),(0.7,(0,0,0))])
q=M.sink(q,[(0.1,(0,0,0)),(0.26,(0,-0.07,0)),(0.7,(0,0,0))])
out['h_fan']=settle(q)
# W 신호 화살: 몸을 젖혀 하늘로(55°) 쏘아 올림
w=shot(0.34,1.1)
w=M.aim_at(w,0.34,(0,np.sin(np.radians(55)),np.cos(np.radians(55))),keys_w=[(0.0,0.0),(0.26,1.0),(0.5,1.0),(0.75,0.0)])
w=M.sink(w,[(0.0,(0,0,0)),(0.3,(0,-0.05,0.04)),(0.75,(0,0,0))])
out['h_sky']=settle(w)
# E 물러서며 쏘기: 뒤로 뛰는 다리(m_dodge_back) + 공중에서 당겨 쏘는 상체
leg=M.seg(M.load('m_dodge_back'),0,0.95)
up=M.cat(shot(0.22,1.3,draw=M.seg(notch,0.8,1.1)), M.hold(shoot,0.6,0.5), blend=0.1)
e=M.splice(leg, up, M.UPPER, b_time='same')
e=M.aim_at(e,0.22,FWD)
out['h_leap']=settle(e,0.15)
# R 관통 사격: 한쪽 무릎을 꿇으며 끝까지 당김 → 놓는 순간 반동으로 뒤로 밀림
kn=M.load('kneel_fix'); kn_legs=M.hold(kn,1.0,1.4)
dp2=M.cat(M.retime(M.seg(pull,0.2,1.18),0.6-F), M.speed(M.seg(rel,0,0.5),1.6), blend=0.0)
dp2=M.cat(dp2, M.seg(shoot,0.25,0.6), blend=0.1)
r=M.splice(dp2, kn_legs, M.LEGS, b_time='same')
r=M.splice(r, idle, M.LEGS, weight=1.0, b_time='same') if False else r
legw=[(0.0,0.0),(0.25,1.0),(0.8,1.0),(1.05,0.0)]
r2=M.splice(dp2, kn_legs, M.LEGS, b_time='same')
# 다리: 처음엔 서 있다가 꿇었다가 일어남
wcurve=M._keys_curve(dp2.times,legw,1)[:,0]
for bn in M.LEGS:
    r2.rot[bn]=M.qslerp(dp2.rot[bn], r2.rot[bn], wcurve)
    r2.pos[bn]=dp2.pos[bn]*(1-wcurve[:,None])+r2.pos[bn]*wcurve[:,None]
r=M.aim_at(r2,0.6,FWD)
r=M.sink(r,[(0.0,(0,0,0)),(0.3,(0,-0.12,0)),(0.6,(0,-0.12,0)),(0.7,(0,-0.12,-0.22)),(1.0,(0,-0.06,-0.25)),(1.25,(0,0,-0.1))])
r=M.turn_spread(r,['spine_02','spine_03'],[(0.58,(0,0,0)),(0.64,(-12,0,0)),(0.95,(0,0,0))])
out['h_pierce']=settle(r,0.2)
# F 새벽 화살비: 웅크렸다 튀어 오르며 하늘 높이(80°) 쏘아 올림
f=shot(0.5,1.0)
f=M.aim_at(f,0.5,(0,np.sin(np.radians(78)),np.cos(np.radians(78))),keys_w=[(0.0,0.0),(0.4,1.0),(0.7,1.0),(0.95,0.0)])
f=M.move(f,'pelvis',[(0.0,(0,0,0)),(0.25,(0,-0.22,0)),(0.42,(0,0.18,0)),(0.55,(0,0.28,0)),(0.72,(0,0.05,0)),(0.8,(0,-0.12,0)),(1.0,(0,0,0))])
out['h_dawn']=settle(f)
# 회피: 몸을 낮게 숙여 박차고 나감(질주 한 걸음) → 오른손으로 땅을 짚고 옆으로 미끄러지며 멈춤 → 활을 든 채 일어남
run=M.load('h_run')
burst=M.retime(M.seg(run,0.0,0.44),0.22)
burst=M.turn_spread(burst,['spine_01','spine_02'],[(0,(18,0,0))])
burst=M.move(burst,'pelvis',[(0,(0,-0.06,0)),(0.22,(0,-0.22,0))])
cr=M.load('crouch'); stop=M.hold(cr,1.0,0.3)
stop=M.turn_spread(stop,['spine_01','spine_02'],[(0,(10,-25,0))])
stop=M.sink(stop,[(0,(0,-0.05,0))])
d=M.cat(burst,stop,blend=0.08)
d=M.cat(d,M.retime(M.cat(M.hold(cr,1.0,0.05),M.hold(idle,0,0.1),blend=0.1),0.25),blend=0.1)
gr=lambda t: tuple(M.where(d,'foot_r',t)+np.array([-0.25,0.02,0.15]))
d=M.reach(d,'r',[(0.14,gr(0.3),0.0),(0.24,gr(0.3),1.0),(0.42,gr(0.3),1.0),(0.55,gr(0.3),0.0)],pole=(-1,0.2,-0.5))
out['h_dash']=settle(d,0.12)
for k,v in out.items(): print(k, round(v.length,2))
M.write(out)
