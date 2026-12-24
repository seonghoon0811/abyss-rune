# 얼굴 아래쪽을 좁히고 짧게(V턱). args: in.blend out.blend  env: JAWX LOWZ
import bpy, sys, os, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
h=bpy.data.objects['FaceMesh_hb']; me=h.data; n=len(me.vertices)
co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); M=np.array(h.matrix_world); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
JX=float(os.environ.get('JAWX','0.93')); LZ=float(os.environ.get('LOWZ','0.96'))
eye_z=0.80; nose_z=float(os.environ.get('NOSEZ','0.717')); chin_z=float(os.environ.get('CHINZ','0.62'))
print('chin',chin_z)
fy=np.clip((0.05-W[:,1])/0.07,0,1)        # 앞쪽일수록(귀 앞) 많이
t=np.clip((eye_z-W[:,2])/(eye_z-chin_z),0,1.2)   # 눈 0 → 턱 1
k=(1-JX)*np.clip(t*1.6,0,1)**0.6*fy
ax=np.abs(W[:,0]); ex=np.clip(ax-0.03,0,None)
W2=W.copy(); W2[:,0]=np.sign(W[:,0])*(ax-ex*k)
below=np.clip((nose_z-W[:,2])/0.02,0,1)*fy
W2[:,2]=W2[:,2]-(W[:,2]-nose_z).clip(max=0)*(1-LZ)*(-1)*below*0+np.where(W[:,2]<nose_z,(nose_z-W[:,2])*(1-LZ),0)*below
# 목은 턱 아래로 갈수록 원래대로
neck=np.clip((chin_z-0.01-W[:,2])/0.04,0,1)[:,None]; W2=W2*(1-neck)+W*neck
L=(np.c_[W2,np.ones(n)]@np.linalg.inv(M).T)[:,:3]; me.vertices.foreach_set('co',L.ravel()); me.update()
bpy.ops.wm.save_as_mainfile(filepath=a[1])
