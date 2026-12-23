# Blender: stylize MetaHuman face toward game-style beauty. args: in.blend out.blend [k=v ...]
import bpy, sys, numpy as np
argv=sys.argv[sys.argv.index('--')+1:]
src,dst=argv[0],argv[1]
P=dict(eye_ex=1.0, eye_tilt=0.0, bridge=0.0, chin_fwd=0.0, chin_pt=0.0, eye=1.18, eye_r0=0.016, eye_r1=0.036, nose_x=0.84, nose_y=0.88, nose_tipup=0.002, mouth_x=0.9, jaw_k=0.13, lower_h=0.94, face_x=0.97)
for a in argv[2:]:
    k,v=a.split('=');P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=src)
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
me=face.data
n=len(me.vertices)
co=np.empty(n*3,dtype=np.float64); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
M=np.array(face.matrix_world); Mi=np.linalg.inv(M)
W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
# material id per vertex
mi=np.empty(len(me.polygons),dtype=np.int32); me.polygons.foreach_get('material_index',mi)
names=[m.name for m in me.materials]
vmat=np.full(n,-1)
for p,m in zip(me.polygons,mi):
    for v in p.vertices: 
        if vmat[v]<0: vmat[v]=m
def idx(prefix): return [i for i,nm in enumerate(names) if nm.startswith(prefix)]
def verts(prefix): return np.isin(vmat,idx(prefix))
eyeL=W[verts('eyeLeft')].mean(0); eyeR=W[verts('eyeRight')].mean(0)
head=verts('head_shader'); teeth=W[verts('teeth')]
eye_z=(eyeL[2]+eyeR[2])/2
H=W[head]
cen_mask=head&(np.abs(W[:,0])<0.006)
C=W[cen_mask]
noseC=C[(C[:,2]<eye_z-0.01)&(C[:,2]>eye_z-0.08)]; nose_tip=noseC[np.argmin(noseC[:,1])]
mouth=np.array([0, teeth[:,1].min(), teeth[:,2].mean()])
below=C[(C[:,2]<mouth[2]-0.02)&(C[:,2]>mouth[2]-0.09)]
chin=below[np.argmin(below[:,1]+0.3*(below[:,2]-mouth[2]))] if len(below) else mouth-np.array([0,0,0.05])
print('LM eyeL',eyeL.round(3),'eyeR',eyeR.round(3),'nose',nose_tip.round(3),'mouth',mouth.round(3),'chin',chin.round(3))
def ss(e0,e1,x):
    t=np.clip((x-e0)/(e1-e0),0,1); return t*t*(3-2*t)
D=np.zeros_like(W)
# eyes
eyeball=verts('eyeLeft')|verts('eyeRight')
for c,em in ((eyeL,verts('eyeLeft')),(eyeR,verts('eyeRight'))):
    d=np.linalg.norm((W-c)*np.array([1,0.7,1.25]),axis=1)
    w=np.where(em,1.0,np.where(eyeball,0.0,np.exp(-(np.maximum(d-P['eye_r0'],0)/P['eye_r1'])**2)))
    k=np.array([1,P.get('eye_yk',0.6),1])
    D+=(W-c)*k*(P['eye']-1)*w[:,None]
    sgn=np.sign(c[0])
    D[:,0]+=(W[:,0]-c[0])*(P['eye_ex']-1)*w
    wl=np.where(eyeball,0.0,np.exp(-(np.maximum(d-0.011,0)/0.01)**2))
    D[:,2]+=(W[:,2]-c[2])*(P.get('eye_open',1)-1)*wl*np.where(W[:,2]>c[2],1.0,0.5)
    D[:,2]+=(W[:,0]-c[0])*sgn*P['eye_tilt']*w
# nose (ellipsoid around nose mid)
nm=np.array([0,nose_tip[1]+0.012,nose_tip[2]+0.012])
d=np.linalg.norm((W-nm)/np.array([0.026,0.03,0.034]),axis=1); w=1-ss(0.55,1.0,d)
D[:,0]+=W[:,0]*(P['nose_x']-1)*w
ref_y=nose_tip[1]+0.03
D[:,1]+=(W[:,1]-ref_y)*(P['nose_y']-1)*w*(W[:,1]<ref_y)
D[:,2]+=P['nose_tipup']*w
# mouth
d=np.linalg.norm((W-mouth)/np.array([0.034,0.04,0.022]),axis=1); w=1-ss(0.6,1.0,d)
D[:,0]+=W[:,0]*(P['mouth_x']-1)*w
# lower face: narrow toward chin and shorten
z_top=eye_z-0.035; z_chin=chin[2]
t=np.clip((z_top-W[:,2])/(z_top-z_chin),0,1)
neckfade=1-ss(z_chin-0.055,z_chin-0.005,W[:,2])*0  # placeholder
fadeneck=ss(z_chin-0.06,z_chin-0.01,W[:,2])  # 0 below neck, 1 at chin
front=ss(0.03,-0.02,W[:,1])  # 1 for front of head (y<-0.02), 0 behind
sx=1-P['jaw_k']*t**1.4
D[:,0]+=W[:,0]*(sx-1)*fadeneck*front
# vertical shorten below nose base
zr=nose_tip[2]-0.01
dz=np.where(W[:,2]<zr,(W[:,2]-zr)*(P['lower_h']-1),0.0)
dz_chin=(z_chin-zr)*(P['lower_h']-1)
dz=np.where(W[:,2]<z_chin, dz_chin*fadeneck, dz)
D[:,2]+=dz*front
# mid face (under eyes -> nose base) shorten, everything below follows
zm=eye_z-0.012; km=P.get('mid_h',1)-1
dzm=np.where(W[:,2]<zm,(np.maximum(W[:,2],zr)-zm)*km,0.0)
dzm=np.where(W[:,2]<z_chin,(zr-zm)*km*fadeneck,dzm)
D[:,2]+=dzm*front
# overall face width around cheeks
cz=ss(eye_z+0.05,eye_z-0.01,W[:,2])*fadeneck
D[:,0]+=W[:,0]*(P['face_x']-1)*cz*front
# nose bridge forward between eyes and tip
zb0=eye_z+0.005; zb1=nose_tip[2]+0.012
wb=np.exp(-(W[:,0]/0.012)**2)*ss(zb1-0.01,zb1+0.008,W[:,2])*(1-ss(zb0,zb0+0.015,W[:,2]))*front
D[:,1]-=P['bridge']*wb
# chin: forward & pointed
wc=np.exp(-((W[:,2]-z_chin)/0.025)**2)*front*fadeneck
D[:,1]-=P['chin_fwd']*wc*np.exp(-(W[:,0]/0.04)**2)
D[:,2]-=P['chin_pt']*wc*np.exp(-(W[:,0]/0.02)**2)
# male: brow ridge forward, cheekbone out
wr=np.exp(-((W[:,2]-(eye_z+0.016))/0.008)**2)*np.exp(-(W[:,0]/0.045)**2)*front*(W[:,1]<eyeL[1]+0.01)
D[:,1]-=P.get('ridge',0)*wr
wk=np.exp(-((W[:,2]-(eye_z-0.028))/0.016)**2)*ss(0.035,0.055,np.abs(W[:,0]))*front
D[:,0]+=np.sign(W[:,0])*P.get('cheek',0)*wk
wh=np.exp(-((W[:,2]-(eye_z-0.058))/0.014)**2)*np.exp(-((np.abs(W[:,0])-0.048)/0.012)**2)*front
D[:,0]-=np.sign(W[:,0])*P.get('hollow',0)*wh
D[:,1]+=P.get('hollow',0)*0.5*wh
# chin narrowing near chin only (keeps jaw angle)
wcn=np.exp(-((W[:,2]-z_chin)/0.03)**2)*front*fadeneck
D[:,0]-=W[:,0]*P.get('chin_w',0)*wcn
# lips fuller: push lip region forward & taller
wlip=np.exp(-(((W[:,0])/0.025)**2+((W[:,2]-mouth[2])/0.009)**2))*(W[:,1]<mouth[1]+0.004)
D[:,1]-=P.get('lip',0)*wlip
D[:,2]+=(W[:,2]-mouth[2])*P.get('lip_h',0)*wlip
# cranium: shrink back of head and top
hc=np.array([0,eyeL[1]+0.09,eye_z+0.02])
back=ss(-0.02,0.05,W[:,1])*ss(z_chin,eye_z,W[:,2])
D[:,1]+=(W[:,1]-hc[1])*(P.get('skull_y',1)-1)*back*(W[:,1]>hc[1])
top=ss(eye_z+0.03,eye_z+0.12,W[:,2])
D[:,2]+=(W[:,2]-(eye_z+0.03))*(P.get('skull_z',1)-1)*top
W2=W+D
# ears: smaller and closer to head
ek=P.get('ear',1.0)
if ek!=1.0:
    for sg in (1,-1):
        m=(W[:,0]*sg>0.062)&(W[:,2]>eye_z-0.06)&(W[:,2]<eye_z+0.035)&(W[:,1]>eyeL[1]+0.06)
        if m.sum()>10:
            ec=W[m].mean(0); wE=ss(0.058,0.068,W[:,0]*sg)*ss(eye_z-0.075,eye_z-0.055,W[:,2])*(1-ss(eye_z+0.03,eye_z+0.045,W[:,2]))*ss(eyeL[1]+0.04,eyeL[1]+0.06,W[:,1])
            tgt=ec+(W-ec)*ek; tgt[:,0]-= (W[:,0]*sg-0.062).clip(0)*sg*(1-ek)*1.5
            D+= (tgt-W)*wE[:,None]
np.savez(dst.replace('.blend','_disp.npz'),W=W[head],D=D[head])
L=(np.c_[W2,np.ones(n)]@Mi.T)[:,:3]
me.vertices.foreach_set('co',L.ravel()); me.update()
bpy.ops.wm.save_as_mainfile(filepath=dst)
print('done',P)
