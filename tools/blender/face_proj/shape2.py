# 얼굴 아래 폭 줄이기 + 눈썹 낮추기. args: in out [FX=0.08 BROW=0.0035]
import bpy, sys, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; P=dict(FX=0.08,BROW=0.0035)
for s in a[2:]: k,v=s.split('='); P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=a[0])
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]; me=face.data
n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
M=np.array(face.matrix_world); Mi=np.linalg.inv(M); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
names=[m.name for m in me.materials]; mi=np.empty(len(me.polygons),dtype=np.int32); me.polygons.foreach_get('material_index',mi)
vm=np.full(n,-1)
for p,m in zip(me.polygons,mi):
    for v in p.vertices:
        if vm[v]<0: vm[v]=m
isin=lambda pre: np.isin(vm,[i for i,x in enumerate(names) if x.startswith(pre)])
eye=isin('eyeLeft')|isin('eyeRight'); ez=W[eye][:,2].mean(); ey=W[eye][:,1].mean(); ex=np.abs(W[eye][:,0]).mean()
ss=lambda e0,e1,x: (lambda t: t*t*(3-2*t))(np.clip((x-e0)/(e1-e0),0,1))
# 아래 얼굴 폭: 눈 아래에서 턱으로 갈수록, 귀 앞쪽만
kz=ss(ez+0.01,ez-0.08,W[:,2]); ky=1-ss(ey+0.02,ey+0.11,W[:,1])
W[:,0]*=1-P['FX']*kz*ky*(~eye)
# 눈썹: 눈 위 0.5~3cm, 눈 바깥 범위
bz=np.exp(-((W[:,2]-(ez+0.02))/0.009)**2)*(1-ss(ex+0.01,ex+0.035,np.abs(W[:,0])))*(W[:,1]<ey+0.01)*(~eye)
W[:,2]-=P['BROW']*bz
L=(np.c_[W,np.ones(n)]@Mi.T)[:,:3]; me.vertices.foreach_set('co',L.ravel()); me.update()
bpy.ops.wm.save_as_mainfile(filepath=a[1])
