# 정면 정사영 점토 그림에서 얼굴 점을 찾아, 같은 자리에 피부·눈썹·눈동자·입술·눈매 선을 그림(간단한 칠)
import sys, numpy as np, mediapipe as mp, cv2
from mediapipe.tasks import python as mpp
from mediapipe.tasks.python import vision
src,dst=sys.argv[1],sys.argv[2]
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=mpp.BaseOptions(model_asset_path='/tmp/mpm/face_landmarker.task'),num_faces=1))
im=mp.Image.create_from_file(src); r=det.detect(im); N=im.width
L=np.array([[p.x*N,p.y*N] for p in r.face_landmarks[0]])
m1=cv2.cvtColor(cv2.imread('/tmp/fm/m1.jpg'),cv2.COLOR_BGR2RGB)
skin=np.array([218,170,146],np.float32); lipc=np.array([160,82,78],np.float32); brow=np.array([38,30,28],np.float32)
T=np.ones((N,N,3),np.float32)*skin
def poly(idx,scale=1.0,dy=0.0):
    P=L[idx].copy(); c=P.mean(0); P=c+(P-c)*scale; P[:,1]+=dy; return P.astype(np.int32)
def blend(mask,col,a):
    global T; m=(mask.astype(np.float32)/255.0*a)[...,None]; T=T*(1-m)+np.array(col,np.float32)*m
def maskfill(P,blur=0):
    M=np.zeros((N,N),np.uint8); cv2.fillPoly(M,[P],255)
    if blur: M=cv2.GaussianBlur(M,(0,0),blur)
    return M
# 볼 붉은기·눈두덩 그늘(아주 약하게)
for c in (L[50],L[280]):
    M=np.zeros((N,N),np.uint8); cv2.circle(M,tuple(c.astype(int)),int(N*0.05),255,-1); blend(cv2.GaussianBlur(M,(0,0),N*0.03),(220,150,140),0.25)
# 입술
outer=[61,185,40,39,37,0,267,269,270,409,291,375,321,405,314,17,84,181,91,146]; inner=[78,191,80,81,82,13,312,311,310,415,308,324,318,402,317,14,87,178,88,95]
blend(maskfill(poly(outer),2),lipc,0.85)
M=np.zeros((N,N),np.uint8); cv2.polylines(M,[poly(inner)],True,255,2); blend(cv2.GaussianBlur(M,(0,0),1.2),(90,45,45),0.8)
# 눈: 흰자·홍채·동공·눈매 선·눈두덩 그늘
for eye,up,ic,ring in (([33,246,161,160,159,158,157,173,133,155,154,153,145,144,163,7],[33,246,161,160,159,158,157,173,133],468,[469,470,471,472]),
                       ([263,466,388,387,386,385,384,398,362,382,381,380,374,373,390,249],[263,466,388,387,386,385,384,398,362],473,[474,475,476,477])):
    E=poly(eye,1.15); blend(maskfill(E,1),(222,214,208),1.0)
    c=L[ic]; rad=np.linalg.norm(L[ring]-c,axis=1).mean()*1.05
    M=np.zeros((N,N),np.uint8); cv2.circle(M,tuple(c.astype(int)),int(rad),255,-1); M=cv2.GaussianBlur(M,(0,0),1)
    blend(M,(70,48,36),1.0)
    M2=np.zeros((N,N),np.uint8); cv2.circle(M2,tuple(c.astype(int)),int(rad),255,max(2,int(rad*0.18))); blend(cv2.GaussianBlur(M2,(0,0),1),(30,22,18),0.8)
    M3=np.zeros((N,N),np.uint8); cv2.circle(M3,tuple(c.astype(int)),int(rad*0.42),255,-1); blend(cv2.GaussianBlur(M3,(0,0),1),(12,10,10),1.0)
    U=L[up].copy(); U[:,1]-=1.5
    sh=np.zeros((N,N),np.uint8); P=np.vstack([U,(U[::-1]+np.array([0,-rad*2.2]))]).astype(np.int32); cv2.fillPoly(sh,[P],255); blend(cv2.GaussianBlur(sh,(0,0),rad*0.6),(150,95,85),0.35)
    M=np.zeros((N,N),np.uint8); cv2.polylines(M,[U.astype(np.int32)],False,255,max(3,int(rad*0.33))); blend(cv2.GaussianBlur(M,(0,0),1),(25,18,16),0.95)
    lo=L[eye[8:]+[eye[0]]]; M=np.zeros((N,N),np.uint8); cv2.polylines(M,[lo.astype(np.int32)],False,255,max(1,int(rad*0.1))); blend(cv2.GaussianBlur(M,(0,0),1),(90,60,55),0.6)
# 눈썹: m1처럼 굵고 곧게(점 다각형을 두껍게) + 결
rng=np.random.default_rng(3)
for up,lo in (([70,63,105,66,107],[46,53,52,65,55]),([300,293,334,296,336],[276,283,282,295,285])):
    U=L[up]; D=L[lo]; mid=(U+D)/2; th=np.linalg.norm(U-D,axis=1).mean()
    U2=mid+(U-mid)*1.7; D2=mid+(D-mid)*1.25; sh_=float(__import__('os').environ.get('BROWDY','0'))*th; U2[:,1]+=sh_; D2[:,1]+=sh_
    P=np.vstack([U2,D2[::-1]]).astype(np.int32); M=maskfill(P,1.5); blend(M,brow,0.75)
    inner_x=U[-1][0]; outer_x=U[0][0]
    for _ in range(260):
        t=rng.random(); i=t*(len(U)-1); k=int(min(i,len(U)-2)); f=i-k
        p0=D2[k]*(1-f)+D2[k+1]*f; p1=U2[k]*(1-f)+U2[k+1]*f; s=rng.random(); p=p0*(1-s)+p1*s
        ang=np.arctan2(*(U2[0]-U2[-1])[::-1]) + (0.9 if t>0.75 else 0.25)*(1 if U2[0][0]<U2[-1][0] else -1)*0.6
        dl=th*0.55*np.array([np.cos(ang),np.sin(ang)]); q=p+dl*(1 if U2[0][0]<U2[-1][0] else -1)
        Mi=np.zeros((N,N),np.uint8); cv2.line(Mi,tuple(p.astype(int)),tuple(q.astype(int)),255,1,cv2.LINE_AA)
        blend((Mi*(M/255.0)).astype(np.uint8),(20,15,14),0.5)
cv2.imwrite(dst,cv2.cvtColor(np.clip(T,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR)[::1])
print('P2 OK')
