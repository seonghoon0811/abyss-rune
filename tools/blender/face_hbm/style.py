# 미형 쪽 큰 손질: 눈 크게(눈꺼풀+눈알), 코 전체 작게. args: in.blend out.blend lm.npy lm.json  env: EYE NOSEALL EYER NOSER
import bpy, sys, os, json, numpy as np, mathutils
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
E=lambda k,d: float(os.environ.get(k,d))
L=np.load(a[2]); J=json.load(open(a[3])); S=J['S']; cz=J['cz']
P=lambda i: np.array([(L[i,0]/1024-0.5)*S, cz-(L[i,1]/1024-0.5)*S])
h=bpy.data.objects['FaceMesh_hb']; me=h.data; n=len(me.vertices)
co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); M=np.array(h.matrix_world); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
front=(W[:,1]<-0.05).astype(float)
D=np.zeros_like(W)
eyes=[o for o in bpy.data.objects if 'sclera' in o.name or 'iris' in o.name]
for side in ('L','R'):
    sc=[o for o in eyes if o.name.endswith(side) and 'sclera' in o.name][0]
    V=np.array([sc.matrix_world@v.co for v in sc.data.vertices]); c=(V.min(0)+V.max(0))/2
    k=E('EYE',1.12)-1; r=E('EYER',0.016)
    d2=(W[:,0]-c[0])**2+(W[:,2]-c[2])**2; w=np.exp(-d2/(2*r*r))*front
    D[:,0]+=(W[:,0]-c[0])*k*w; D[:,2]+=(W[:,2]-c[2])*k*w
    for o in [x for x in eyes if x.name.endswith(side)]:
        f=1+k*0.9; o.matrix_world=mathutils.Matrix.Translation(mathutils.Vector(c))@mathutils.Matrix.Scale(f,4)@mathutils.Matrix.Translation(mathutils.Vector(-c))@o.matrix_world
# 코 전체
nc=(P(6)*0.35+P(2)*0.65); fr=W[(np.abs(W[:,0]-nc[0])<0.003)&(np.abs(W[:,2]-nc[1])<0.003)]
ny=fr[:,1].min() if len(fr) else -0.15
c3=np.array([nc[0],ny+0.018,nc[1]]); r=E('NOSER',0.02)
d2=((W-c3)**2).sum(1); w=np.exp(-d2/(2*r*r))*front; k=1-E('NOSEALL',0.88)
D+=-(W-c3)*k*w[:,None]
W2=W+D; Lc=(np.c_[W2,np.ones(n)]@np.linalg.inv(M).T)[:,:3]; me.vertices.foreach_set('co',Lc.ravel()); me.update()
print('STYLE max %.4f'%np.abs(D).max())
bpy.ops.wm.save_as_mainfile(filepath=a[1])
