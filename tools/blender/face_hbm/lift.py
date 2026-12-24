# 얼굴 아래쪽 자리 통째로 올리기(코·입·턱). args: in.blend out.blend  env: ZN(코끝 높이) ZM(입) ZC(턱) DN DM DC (올릴 양 m)
import bpy, sys, os, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
E=lambda k,d: float(os.environ.get(k,d))
h=bpy.data.objects['FaceMesh_hb']; me=h.data; n=len(me.vertices)
co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); M=np.array(h.matrix_world); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
zs=[E('ZE',0.766),E('ZN',0.72),E('ZM',0.69),E('ZC',0.655),E('ZK',0.60)]
ds=[0,E('DN',0.0047),E('DM',0.0063),E('DC',0.004),0]
dz=np.interp(W[:,2],zs[::-1],ds[::-1])
fy=np.clip((0.03-W[:,1])/0.08,0,1)   # 귀 뒤·뒤통수는 그대로
W[:,2]+=dz*fy
Lc=(np.c_[W,np.ones(n)]@np.linalg.inv(M).T)[:,:3]; me.vertices.foreach_set('co',Lc.ravel()); me.update()
print('LIFT ok')
bpy.ops.wm.save_as_mainfile(filepath=a[1])
