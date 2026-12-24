# m1 얼굴 점에 맞춰 앞얼굴 정점을 화면 평면에서 옮김(thin-plate). geo11 다음에 실행. 환경 TPS=base(/tmp/fm/base), TPSK=세기
import json, numpy as np, os
from mathutils import Vector
TB=os.environ['TPS']; K=float(os.environ.get('TPSK','0.7'))
cam=json.load(open(TB+'_cam.json')); Cc=np.array(cam['C']); Pc=Cc+np.array([0,-cam['D'],0]); f=cam['lens']/cam['sensor']*max(cam['rx'],cam['ry']); px0,py0=cam['rx']/2,cam['ry']/2
Lr=np.load(TB+'_f_lm.npy'); Lm=np.load('/tmp/fm/m1_lm.npy')
BROW=[46,52,53,55,63,65,66,70,105,107,276,282,283,285,293,295,296,300,334,336]
TOP=[10,338,297,332,284,251,109,67,103,54,21,162,127,234,93,454,356,389,323,132,361]
use=[i for i in range(468) if i not in BROW+TOP]
anc=[33,133,263,362,1,61,291,152]
# m1 점을 렌더 틀로(닮음 변환: 배율+이동, 회전 없음)
A=Lm[anc]; B=Lr[anc]; am,bm=A.mean(0),B.mean(0); sc=np.sqrt(((B-bm)**2).sum()/((A-am)**2).sum())
Lm2=(Lm-am)*sc+bm
src=Lr[use]; dst=Lm2[use]; Dd=dst-src
def U(r): return np.where(r>0,r*r*np.log(r+1e-9),0)
n=len(src); Kx=U(np.linalg.norm(src[:,None]-src[None],axis=2)); Pm=np.hstack([np.ones((n,1)),src])
lam=float(os.environ.get('TPSL','300.0'))
M=np.zeros((n+3,n+3)); M[:n,:n]=Kx+lam*np.eye(n); M[:n,n:]=Pm; M[n:,:n]=Pm.T
W=np.linalg.solve(M,np.vstack([Dd,np.zeros((3,2))]))
def disp(q): return U(np.linalg.norm(q[:,None]-src[None],axis=2))@W[:n]+np.hstack([np.ones((len(q),1)),q])@W[n:]
print('TPS mean |d| px',np.abs(Dd).mean().round(2),'max',np.abs(Dd).max().round(1))
for o in MS:
    me=o.data; mw=o.matrix_world; inv=mw.inverted(); V=np.array([mw@v.co for v in me.vertices])
    dep=V[:,1]-Pc[1]; q=np.stack([px0+f*(V[:,0]-Pc[0])/dep, py0-f*(V[:,2]-Pc[2])/dep],1)
    fr=np.clip(((V[:,1]-ey)*d+0.05)/0.04,0,1)*np.clip((V[:,2]-(ez-0.2))/0.03,0,1)
    # 얼굴 점 영역 밖은 줄임(머리 덮개·목)
    inside=np.clip(1-np.maximum(0,(q[:,1]-src[:,1].max()))/30,0,1)*np.clip(1-np.maximum(0,(src[:,1].min()-q[:,1]))/30,0,1)
    dq=disp(q)*(K*fr*inside)[:,None]
    V[:,0]+=dq[:,0]*dep/f; V[:,2]-=dq[:,1]*dep/f
    for i,v in enumerate(me.vertices): v.co=inv@Vector(V[i])
