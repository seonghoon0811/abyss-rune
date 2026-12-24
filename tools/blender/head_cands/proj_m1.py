# m1 그림의 얼굴을 얼굴 점(mediapipe 468개) 삼각형끼리 맞춰 Vitruvian 정면 정사영 그림 자리로 옮김
# 빛 덜기: 밝기(LAB L)의 큰 흐림을 빼고 고른 밝기로 → DL 비율만큼 섞음. 얼굴 밖은 m1 볼 피부색으로 채우고 가장자리를 부드럽게
#   mpenv proj_m1.py m1.jpg 대상_ortho.png 출력_tex.png [DL=0.7]
import sys, numpy as np, cv2, mediapipe as mp
from mediapipe.tasks import python as mpp
from mediapipe.tasks.python import vision
src,tgt,dst=sys.argv[1:4]; DL=float(sys.argv[4]) if len(sys.argv)>4 else 0.7
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=mpp.BaseOptions(model_asset_path='/tmp/mpm/face_landmarker.task'),num_faces=1))
def lm(p):
    im=mp.Image.create_from_file(p); r=det.detect(im); return np.array([[q.x*im.width,q.y*im.height] for q in r.face_landmarks[0]])
A=cv2.cvtColor(cv2.imread(src),cv2.COLOR_BGR2RGB); T0=cv2.imread(tgt); N=T0.shape[0]
La=lm(src)[:468]; Lt=lm(tgt)[:468]
# 빛 덜기
lab=cv2.cvtColor(A,cv2.COLOR_RGB2LAB).astype(np.float32)
fm=np.zeros(A.shape[:2],np.uint8); cv2.fillConvexPoly(fm,cv2.convexHull(La.astype(np.int32)),255)
Lc=lab[...,0]; big=cv2.GaussianBlur(Lc,(0,0),A.shape[1]*0.06); mean=Lc[fm>0].mean()
lab[...,0]=Lc*(1-DL)+(Lc-big+mean)*DL
# 얼굴 안 낮은 대비 그늘(콧날 옆 등)은 남기되 전체 밝기를 게임용으로 약간 낮춤
lab[...,0]*=float(__import__('os').environ.get('LMUL','0.95'))
A2=cv2.cvtColor(np.clip(lab,0,255).astype(np.uint8),cv2.COLOR_LAB2RGB)
# 볼 피부색
inner=cv2.erode(fm,np.ones((25,25),np.uint8))>0; px=A2[inner].astype(np.float32); lum=px.mean(1); sel=(lum>np.percentile(lum,40))&(lum<np.percentile(lum,80)); cheek=np.median(px[sel],0)
out=np.ones((N,N,3),np.float32)*cheek
acc=np.zeros((N,N),np.float32)
# 들로네 삼각형(대상 점 기준)
sd=cv2.Subdiv2D((0,0,N,N))
for p in Lt: sd.insert((float(np.clip(p[0],0,N-1)),float(np.clip(p[1],0,N-1))))
idx={ (round(p[0],1),round(p[1],1)):i for i,p in enumerate(np.clip(Lt,0,N-1)) }
tris=[]
for t in sd.getTriangleList():
    P=t.reshape(3,2); ii=[]
    for p in P:
        d=np.linalg.norm(np.clip(Lt,0,N-1)-p,axis=1); j=int(d.argmin())
        if d[j]>0.5: break
        ii.append(j)
    if len(ii)==3: tris.append(ii)
for tri in tris:
    s=La[tri].astype(np.float32); d=Lt[tri].astype(np.float32)
    x,y,w,h=cv2.boundingRect(d)
    if w<=0 or h<=0: continue
    M=cv2.getAffineTransform(s,d-np.array([x,y],np.float32))
    patch=cv2.warpAffine(A2.astype(np.float32),M,(w,h),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT)
    m=np.zeros((h,w),np.float32); cv2.fillConvexPoly(m,(d-np.array([x,y])).astype(np.int32),1.0)
    y0,y1,x0,x1=max(y,0),min(y+h,N),max(x,0),min(x+w,N)
    if y1<=y0 or x1<=x0: continue
    pm=m[y0-y:y1-y,x0-x:x1-x]; pp=patch[y0-y:y1-y,x0-x:x1-x]
    out[y0:y1,x0:x1]=out[y0:y1,x0:x1]*(1-pm[...,None])+pp*pm[...,None]; acc[y0:y1,x0:x1]=np.maximum(acc[y0:y1,x0:x1],pm)
# 가장자리 부드럽게: 얼굴 윤곽 안쪽으로 부드러운 가면
hull=np.zeros((N,N),np.uint8); cv2.fillConvexPoly(hull,cv2.convexHull(Lt.astype(np.int32)),255)
soft=cv2.GaussianBlur(cv2.erode(hull,np.ones((int(N*0.035),int(N*0.035)),np.uint8)).astype(np.float32)/255,(0,0),N*0.012)
fill=np.ones_like(out)*cheek
# 이목구비 자리(눈·눈썹·입술·콧구멍)는 그대로, 그 밖에서 너무 어둡거나(머리카락·짙은 그늘) 너무 밝은(그림 빛) 곳은 피부색 쪽으로
feat=np.zeros((N,N),np.uint8)
for ids in ([33,246,161,160,159,158,157,173,133,155,154,153,145,144,163,7],[263,466,388,387,386,385,384,398,362,382,381,380,374,373,390,249],
            [70,63,105,66,107,55,65,52,53,46],[300,293,334,296,336,285,295,282,283,276],[61,185,40,39,37,0,267,269,270,409,291,375,321,405,314,17,84,181,91,146],
            [98,97,2,326,327,294,278,344,440,275,4,45,220,115,48,64]):
    cv2.fillPoly(feat,[cv2.convexHull(Lt[ids].astype(np.int32))],255)
feat=cv2.GaussianBlur(cv2.dilate(feat,np.ones((int(N*0.025),)*2,np.uint8)).astype(np.float32)/255,(0,0),N*0.01)
fl=cheek.mean(); ol=out.mean(2)
k=np.clip((0.72*fl-ol)/(0.25*fl),0,1)+np.clip((ol-1.22*fl)/(0.2*fl),0,1)
olab=cv2.cvtColor(np.clip(out,0,255).astype(np.uint8),cv2.COLOR_RGB2LAB).astype(np.float32); flab=cv2.cvtColor(np.uint8([[cheek]]),cv2.COLOR_RGB2LAB).astype(np.float32)[0,0]
chr_=np.hypot(olab[...,1]-128,olab[...,2]-128); fch=np.hypot(flab[1]-128,flab[2]-128)
k=k+np.clip((0.7*fch-chr_)/(0.3*fch),0,1)
k=cv2.GaussianBlur(np.clip(k,0,1).astype(np.float32),(0,0),N*0.006)*(1-feat)
good=((1-np.clip(k*3,0,1))*(acc>0.5)).astype(np.float32)
sg=N*0.03; num=cv2.GaussianBlur(out*good[...,None],(0,0),sg); den=cv2.GaussianBlur(good,(0,0),sg)[...,None]
clean=np.where(den>0.05,num/np.maximum(den,1e-3),fill); clean=clean*np.clip(den/0.3,0,1)+fill*(1-np.clip(den/0.3,0,1))
out=out*(1-k[...,None])+clean*k[...,None]
res=out*soft[...,None]+fill*(1-soft[...,None])
# 얼굴 위쪽(이마 머리카락 자리)은 m1에서 머리카락이라 피부로 덮음: 눈썹 윗선 위로 점점 피부
brow_top=Lt[[70,63,105,66,107,336,296,334,293,300]][:,1].min()
yy=np.arange(N)[:,None].astype(np.float32); fade=np.clip((brow_top-N*0.05-yy)/(N*0.05),0,1)
res=res*(1-fade[...,None])+fill*fade[...,None]
cv2.imwrite(dst,cv2.cvtColor(np.clip(res,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
print('PROJ OK tris',len(tris),'cheek',cheek.round())
