# m1 랜드마크에 맞춰 메타휴먼 얼굴 비율 맞추기(x·z, 선택적으로 깊이). args: in.blend out.blend target_lm.npy [K=1 SIG=0.014 DEP=0]
import bpy, sys, json, numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,dst,tl=a[:3]
P=dict(K=1.0,SIG=0.014,DEP=0.0)
for s in a[3:]: k,v=s.split('='); P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=src)
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]; me=face.data
n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
M=np.array(face.matrix_world); Mi=np.linalg.inv(M); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
names=[m.name for m in me.materials]; mi=np.empty(len(me.polygons),dtype=np.int32); me.polygons.foreach_get('material_index',mi)
vm=np.full(n,-1)
for p,m in zip(me.polygons,mi):
    for v in p.vertices:
        if vm[v]<0: vm[v]=m
isin=lambda pre: np.isin(vm,[i for i,x in enumerate(names) if x.startswith(pre)])
head=isin('head_shader'); eyeL=isin('eyeLeft'); eyeR=isin('eyeRight')
J=json.load(open('/tmp/fx/mh_front.png.json')); S=J['S']; cz=J['cz']
import os; A=np.load(os.environ.get('SRCLM','/tmp/fx/mh_front_lm.npy')); T=np.load(tl)
def pix2w(L): return np.c_[(L[:,0]/1024-0.5)*S, cz-(L[:,1]/1024-0.5)*S]
Aw=pix2w(A[:468])
def nz(L):
    eL=L[[33,133]].mean(0); eR=L[[362,263]].mean(0); m=(eL+eR)/2; d=np.linalg.norm((eR-eL)[:2]); return m,d
mA,dA=nz(A); mT,dT=nz(T)
Tn=(T-mT)/dT; An=(A-mA)/dA
# 좌우 짝(MH는 대칭): 거울 짝 찾아 목표를 대칭으로
mir=np.array([np.argmin(((An[:468,:2]-An[i,:2]*np.array([-1,1]))**2).sum(1)) for i in range(468)])
Ts=Tn[:468].copy(); Ts[:,0]=(Tn[:468,0]-Tn[mir,0])/2; Ts[:,1]=(Tn[:468,1]+Tn[mir,1])/2; Ts[:,2]=(Tn[:468,2]+Tn[mir,2])/2
Tp=Ts*dA+mA[None,:]
Tw=pix2w(Tp)
# 대응 점: 정면에서 가장 앞에 있는 head 점
H=np.where(head)[0]; Hx=W[H][:,[0,2]]
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
ez=W[eyeL|eyeR][:,2].mean(); ey=W[eyeL|eyeR][:,1].mean()
src_i=[]; keep=[]
for i,p in enumerate(Aw):
    if i in OVAL and i!=152:
        if p[1]>ez+0.02: continue
        c=np.where((np.abs(W[H,2]-p[1])<0.0015)&(W[H,1]<ey+0.03)&(np.sign(W[H,0])==np.sign(p[0])))[0]
        if len(c)==0: continue
        src_i.append(H[c[np.argmax(np.abs(W[H[c],0]))]]); keep.append(i); continue
    d2=((Hx-p)**2).sum(1); cand=np.where(d2<(0.0015)**2)[0]
    if len(cand)==0: cand=np.argsort(d2)[:5]
    src_i.append(H[cand[np.argmin(W[H[cand],1])]]); keep.append(i)
src_i=np.array(src_i); keep=np.array(keep)
dxz=(Tw-Aw)*P['K']
# 얼굴 바깥(옆 머리)은 잡아둠: 귀 뒤·정수리 고정점
use=keep
Ps=W[src_i]; Dv=np.zeros((len(use),3)); Dv[:,0]=dxz[use,0]; Dv[:,2]=dxz[use,1]
# 짝 평균으로 대칭 이동(같은 점이 여러 번 잡히면 평균)
if P['DEP']:
    dz=(T[use,2]/dT-A[use,2]/dA)*dA/1024*S; Dv[:,1]=dz*P['DEP']
# 고정점: 머리 뒤쪽·위쪽 head 점 일부
back=H[(W[H,1]>W[H,1].min()+0.06)][::40]
Ps=np.r_[Ps,W[back]]; Dv=np.r_[Dv,np.zeros((len(back),3))]
sig=P['SIG']
def interp(X):
    out=np.zeros_like(X); 
    for s in range(0,len(X),4000):
        x=X[s:s+4000]; d2=((x[:,None,:]-Ps[None])**2).sum(2); w=np.exp(-d2/(2*sig*sig))+1e-12
        out[s:s+4000]=(w[:,:,None]*Dv[None]).sum(1)/w.sum(1)[:,None]*(1-np.exp(-w.sum(1)/0.5))[:,None]
    return out
D=interp(W)
for em in (eyeL,eyeR):   # 눈알은 통째로
    c=W[em].mean(0); D[em]=interp(c[None])[0]
W2=W+D
L=(np.c_[W2,np.ones(n)]@Mi.T)[:,:3]; me.vertices.foreach_set('co',L.ravel()); me.update()
print('FIT max move %.4f mean %.4f'%(np.abs(D).max(),np.linalg.norm(D,axis=1)[head].mean()))
bpy.ops.wm.save_as_mainfile(filepath=dst)
