# 기본형 머리를 목표 그림 얼굴 점(mediapipe)에 맞춤(x·z, RBF). args: in.blend out.blend src_lm.npy src.json target_lm.npy [K SIG]
import bpy, sys, json, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; src,dst,sl,sj,tl=a[:5]
P=dict(K=1.0,SIG=0.016)
for s in a[5:]: k,v=s.split('='); P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=src)
h=bpy.data.objects['FaceMesh_hb']; me=h.data
n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
M=np.array(h.matrix_world); Mi=np.linalg.inv(M); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
eyes=[o for o in bpy.data.objects if o.type=='MESH' and o!=h]
EW=np.array([o.matrix_world.translation[:] for o in eyes])
scl=[o for o in eyes if 'sclera' in o.name]
EC=np.array([np.mean([o.matrix_world@v.co for v in o.data.vertices],0) for o in scl]); ez=EC[:,2].mean(); ey=EC[:,1].mean()
J=json.load(open(sj)); S=J['S']; cz=J['cz']
A=np.load(sl); T=np.load(tl)
def pix2w(L): return np.c_[(L[:,0]/1024-0.5)*S, cz-(L[:,1]/1024-0.5)*S]
def nz(L):
    eL=L[[33,133]].mean(0); eR=L[[362,263]].mean(0); m=(eL+eR)/2; d=np.linalg.norm((eR-eL)[:2]); return m,d
mA,dA=nz(A); mT,dT=nz(T); Tn=(T-mT)/dT; An=(A-mA)/dA
mir=np.array([np.argmin(((An[:468,:2]-An[i,:2]*np.array([-1,1]))**2).sum(1)) for i in range(468)])
Ts=Tn[:468].copy(); Ts[:,0]=(Tn[:468,0]-Tn[mir,0])/2; Ts[:,1]=(Tn[:468,1]+Tn[mir,1])/2
Tw=pix2w(Ts*dA+mA[None,:]); Aw=pix2w(A[:468])
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
Hx=W[:,[0,2]]; src_i=[]; keep=[]
EYE=[33,7,163,144,145,153,154,155,133,173,157,158,159,160,161,246,263,249,390,373,374,380,381,382,362,398,384,385,386,387,388,466]
ONLY=EYE if P.get('EYES',0)>0 else None
front=W[:,1]<ey+0.03
for i,p in enumerate(Aw):
    if ONLY is not None and i not in ONLY: continue
    if i in OVAL and i!=152:
        if p[1]>ez+0.02: continue
        c=np.where((np.abs(W[:,2]-p[1])<0.002)&front&(np.sign(W[:,0])==np.sign(p[0])))[0]
        if len(c)==0: continue
        src_i.append(c[np.argmax(np.abs(W[c,0]))]); keep.append(i); continue
    d2=((Hx-p)**2).sum(1); d2[~front]=1e9; cand=np.where(d2<(0.002)**2)[0]
    if len(cand)==0: cand=np.argsort(d2)[:5]
    src_i.append(cand[np.argmin(W[cand,1])]); keep.append(i)
src_i=np.array(src_i); keep=np.array(keep)
dxz=(Tw-Aw)*P['K']
Ps=W[src_i]; Dv=np.zeros((len(keep),3)); Dv[:,0]=dxz[keep,0]; Dv[:,2]=dxz[keep,1]
back=np.where(W[:,1]>W[:,1].min()+0.07)[0][::25]; low=np.where(W[:,2]<W[src_i,2].min()-0.05)[0][::25]
Ps=np.r_[Ps,W[back],W[low]] if ONLY is None else Ps; back=back if ONLY is None else back[:0]; low=low if ONLY is None else low[:0]; Dv=np.r_[Dv,np.zeros((len(back)+len(low),3))]
sig=P['SIG']
def interp(X):
    out=np.zeros_like(X)
    for s in range(0,len(X),3000):
        x=X[s:s+3000]; d2=((x[:,None,:]-Ps[None])**2).sum(2); w=np.exp(-d2/(2*sig*sig))+1e-12
        out[s:s+3000]=(w[:,:,None]*Dv[None]).sum(1)/w.sum(1)[:,None]*(1-np.exp(-w.sum(1)/0.5))[:,None]
    return out
D=interp(W); W2=W+D
L=(np.c_[W2,np.ones(n)]@Mi.T)[:,:3]; me.vertices.foreach_set('co',L.ravel()); me.update()
for o in eyes:
    if o.parent is None or o.parent==h:
        c=np.mean([o.matrix_world@v.co for v in o.data.vertices],0); d=interp(c[None])[0]
        o.location=o.location+__import__('mathutils').Vector(d)
print('FIT max %.4f mean %.4f pts %d'%(np.abs(D).max(),np.linalg.norm(D,axis=1).mean(),len(keep)))
bpy.ops.wm.save_as_mainfile(filepath=dst)
