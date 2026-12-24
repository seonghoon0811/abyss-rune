# 깊이(y) 손질: 눈두덩 얕게·눈썹뼈 낮게·광대 앞으로·코끝 작게. args: in.blend out.blend lm.npy lm.json  env: SOCK BROW CHEEK NOSE ALAR
import bpy, sys, os, json, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
E=lambda k,d: float(os.environ.get(k,d))
L=np.load(a[2]); J=json.load(open(a[3])); S=J['S']; cz=J['cz']
P=lambda i: np.array([(L[i,0]/1024-0.5)*S, cz-(L[i,1]/1024-0.5)*S])
h=bpy.data.objects['FaceMesh_hb']; me=h.data; n=len(me.vertices)
co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); M=np.array(h.matrix_world); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
front=W[:,1]<-0.06
D=np.zeros_like(W)
def bump(xz,r,dv):
    d2=(W[:,0]-xz[0])**2+(W[:,2]-xz[1])**2; w=np.exp(-d2/(2*r*r))*front; D[:]+=w[:,None]*np.array(dv)
for e,b in ((159,105),(386,334)):
    m=(P(e)+P(b))/2; bump(m,0.009,(0,-E('SOCK',0.002),0))
    bump(P(b)+np.array([0,0.004]),0.011,(0,E('BROW',0.0015),0))
for c in (117,346): bump(P(c),0.016,(0,-E('CHEEK',0.002),0))
for al,sx in ((64,1),(294,-1)): bump(P(al),0.007,(sx*E('ALAR',0.0015),0,0))
# 코끝 작게: 코끝 중심으로 당김
nc=P(4); ny=W[np.argmin((W[:,0]-nc[0])**2+(W[:,2]-nc[1])**2+W[:,1]*0.0),1]
c3=np.array([nc[0],W[front][np.argmin(((W[front][:,[0,2]]-nc)**2).sum(1)),1]+0.006,nc[1]])
d2=((W-c3)**2).sum(1); w=np.exp(-d2/(2*0.011**2))*front; k=1-E('NOSE',0.9)
D+= -(W-c3)*k*w[:,None]
W2=W+D; Lc=(np.c_[W2,np.ones(n)]@np.linalg.inv(M).T)[:,:3]; me.vertices.foreach_set('co',Lc.ravel()); me.update()
print('DEPTH max %.4f'%np.abs(D).max())
bpy.ops.wm.save_as_mainfile(filepath=a[1])
