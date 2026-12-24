# 메타휴먼 몸(비율 바꾼 것)에 기본형 머리+머리카락을 바꿔 끼움. args: body.blend head.blend out.blend  env: HS(머리 크기 배) ZCUT(목 자를 높이, 머리 공간)
import bpy, sys, os, numpy as np
from mathutils import Matrix, Vector
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
arm=bpy.data.objects['root.001']
fm=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
F=np.array([fm.matrix_world@v.co for v in fm.data.vertices]); top=F[:,2].max(); FF=F[F[:,2]>top-0.25]; i=np.argmin(FF[:,1]); fy=FF[i,1]; nz=FF[i,2]
# 메타휴먼 눈 높이: 얼굴 메시 앞쪽 두 눈알 근처 = 머리 꼭대기에서 아래로 (꼭대기-턱)*0.45 근사 대신 head 뼈 사용
hb=arm.matrix_world@arm.pose.bones['head'].head
print('MH top',top,'front y',fy,'head bone',tuple(hb))
for o in list(bpy.data.objects):
    if o.type=='MESH' and (o.name.startswith(('Hair','Eyebrows','LockHair'))): bpy.data.objects.remove(o)
with bpy.data.libraries.load(a[1]) as (src,dst): dst.objects=[n for n in src.objects if n.startswith(('FaceMesh_hb','GEO-head','Hair_m1','HairCards'))]
HS=float(os.environ.get('HS','1.0'))
for o in dst.objects: bpy.context.scene.collection.objects.link(o)
bpy.context.view_layer.update()
# 기본형: 꼭대기 0.879, 귀 밑(머리뼈 자리) ≈ 0.72
hh=bpy.data.objects['FaceMesh_hb']; VV=np.array([hh.matrix_world@v.co for v in hh.data.vertices]); htop=VV[:,2].max(); W_=VV[VV[:,2]>htop-0.25]; j=np.argmin(W_[:,1]); hz_n=W_[j,2]
s=(top-nz)/(htop-hz_n)*HS
print('MH nose z',nz,'HB nose z',hz_n)
T=Matrix.Translation(Vector((0,0,top)))@Matrix.Scale(s,4)@Matrix.Translation(Vector((0,0,-htop)))
# 앞뒤: 코끝을 메타휴먼 얼굴 앞과 맞춤
for o in dst.objects:
    o.matrix_world=T@o.matrix_world
h=bpy.data.objects['FaceMesh_hb']; Vh=np.array([h.matrix_world@v.co for v in h.data.vertices])
dy=fy-Vh[:,1].min()
for o in dst.objects: o.location.y+=dy
# 목 아래 잘라냄(몸 목 안으로 겹치게)
import bmesh
ZJ=float(os.environ.get('ZJ','1.665'))   # 목 가운데에서 잇기: 아래 = 메타휴먼 목, 위 = 기본형 머리
zc=ZJ-0.012
bm=bmesh.new(); bm.from_mesh(h.data); Mw=h.matrix_world
bmesh.ops.delete(bm,geom=[v for v in bm.verts if (Mw@v.co).z<zc],context='VERTS'); bm.to_mesh(h.data); bm.free()
fm.data=fm.data.copy(); bm=bmesh.new(); bm.from_mesh(fm.data); Mf=fm.matrix_world
bmesh.ops.delete(bm,geom=[v for v in bm.verts if (Mf@v.co).z>ZJ+0.012],context='VERTS'); bm.to_mesh(fm.data); bm.free()
# 기본형 목 아랫단을 메타휴먼 목 단면에 맞춤(각도마다 반지름)
F2=np.array([Mf@v.co for v in fm.data.vertices]); Hm=np.array(Mw); Hmi=np.linalg.inv(Hm)
ring=F2[np.abs(F2[:,2]-ZJ)<0.006]; cxy=ring[:,:2].mean(0)
ang=np.arctan2(ring[:,1]-cxy[1],ring[:,0]-cxy[0]); rad=np.linalg.norm(ring[:,:2]-cxy,axis=1)
bins=np.linspace(-np.pi,np.pi,37); R=np.array([rad[(ang>=bins[k])&(ang<bins[k+1])].max() if ((ang>=bins[k])&(ang<bins[k+1])).any() else np.nan for k in range(36)])
R=np.where(np.isnan(R),np.nanmean(R),R)
V=np.array([Mw@v.co for v in h.data.vertices])
w=np.clip((ZJ+0.035-V[:,2])/0.035,0,1)
a_=np.arctan2(V[:,1]-cxy[1],V[:,0]-cxy[0]); k=np.clip(((a_+np.pi)/(2*np.pi)*36).astype(int),0,35)
r0=np.linalg.norm(V[:,:2]-cxy,axis=1)+1e-9; r1=R[k]*0.995
f=(1-w)+w*(r1/r0)
V2=V.copy(); V2[:,0]=cxy[0]+(V[:,0]-cxy[0])*f; V2[:,1]=cxy[1]+(V[:,1]-cxy[1])*f
L2=(np.c_[V2,np.ones(len(V2))]@Hmi.T)[:,:3]; h.data.vertices.foreach_set('co',L2.ravel()); h.data.update()
fm.data.materials.clear()
print('JOIN',ZJ,'MH ring r',R.min(),R.max())
print('HEAD scale',s,'dy',dy,'zcut',zc)
bpy.ops.wm.save_as_mainfile(filepath=a[2])
