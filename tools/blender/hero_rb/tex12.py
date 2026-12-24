# Rocketbox 10번 얼굴 그림을 m1 쪽으로: 고운 피부, 옛 눈썹·수염 자국 지우고 굵고 곧은 눈썹, 윗눈꺼풀 선, 입술 빛, 검은 머리
import cv2, numpy as np, sys, os
S='/tmp/rb/rbx/Assets/Avatars/Adults/Male_Adult_10/Textures/'; O='/tmp/rb/t12/'
P=dict(BW=17,BLEN=0.95,BY=0,LINER=9,SKIN=0.6,LIGHT=14)
for s in sys.argv[1:]: k,v=s.split('='); P[k]=float(v)
from PIL import Image as PI
im=np.array(PI.open(S+'m024_head_color.tga').convert('RGB'))[...,::-1].copy()
H,W=im.shape[:2]; cx=1022
face=np.zeros((H,W),np.uint8); cv2.ellipse(face,(cx,640),(330,330),0,0,360,255,-1); face=cv2.GaussianBlur(face,(0,0),25)/255.0
# 1 고운 피부
sm=im.copy()
for _ in range(2): sm=cv2.bilateralFilter(sm,11,30,9)
im=(im*(1-P['SKIN']*face[...,None])+sm*(P['SKIN']*face[...,None])).astype(np.uint8)
# 2 옛 눈썹·수염 지움
mask=np.zeros((H,W),np.uint8)
for (x0,y0,x1,y1) in ((790,490,975,545),(1068,488,1255,545)):
    sub=cv2.cvtColor(im[y0:y1,x0:x1],cv2.COLOR_BGR2GRAY).astype(np.float32); loc=cv2.GaussianBlur(sub,(0,0),12)
    mask[y0:y1,x0:x1]=np.where(sub<loc-6,255,0).astype(np.uint8)
x0,y0,x1,y1=895,745,1150,800; sub=cv2.cvtColor(im[y0:y1,x0:x1],cv2.COLOR_BGR2GRAY).astype(np.float32); loc=cv2.GaussianBlur(sub,(0,0),14)
mask[y0:y1,x0:x1]=np.maximum(mask[y0:y1,x0:x1],np.where(sub<loc-3,255,0).astype(np.uint8))
mask=cv2.dilate(mask,np.ones((5,5),np.uint8)); im=cv2.inpaint(im,mask,9,cv2.INPAINT_TELEA)
b2=cv2.GaussianBlur(im,(0,0),4); mm=cv2.GaussianBlur(cv2.dilate(mask,np.ones((9,9),np.uint8)).astype(np.float32),(0,0),5)[...,None]/255
im=(im*(1-mm)+b2*mm).astype(np.uint8)
# 3 피부 밝게·덜 노랗게
lab=cv2.cvtColor(im,cv2.COLOR_BGR2LAB).astype(np.float32); f=face
lab[...,0]+=P['LIGHT']*2.55*f*0.5; fw=np.maximum(f,0.75); lab[...,1]=128+(lab[...,1]-128)*(1-0.35*fw); lab[...,2]=128+(lab[...,2]-128)*(1-0.6*fw)
im=cv2.cvtColor(lab.clip(0,255).astype(np.uint8),cv2.COLOR_LAB2BGR)
# 4 입술
lm=np.zeros((H,W),np.float32); cv2.ellipse(lm,(cx,826),(92,24),0,0,360,1,-1); lm=cv2.GaussianBlur(lm,(0,0),8)[...,None]
im=(im*(1-0.38*lm)+np.array([110,105,190],np.float32)*(0.38*lm)).astype(np.uint8)
# 5 굵고 곧은 눈썹(결 획)
rng=np.random.default_rng(4); ov=np.zeros((H,W),np.float32)
def brow(sgn):
    ix,iy=cx+sgn*(-58),543+P['BY']; ox,oy=cx+sgn*(-58-180*P['BLEN']),545+P['BY']
    for t in np.linspace(0,1,700):
        x=ix+(ox-ix)*t; y=iy+(oy-iy)*t - 7*np.exp(-((t-0.62)/0.28)**2)
        w=P['BW']*(0.75+0.25*min(1,t/0.1) if t<0.75 else 1-(t-0.75)/0.25*0.6)
        for _ in range(3):
            yy=y+rng.uniform(-w/2,w/2); xx=x+rng.uniform(-3,3)
            ang=(-55+300*t if t<0.12 else -18+10*t)*np.pi/180   # 안쪽은 위로 선 결, 나머지는 바깥으로 누운 결
            L=rng.uniform(10,18); dx=np.cos(ang)*L*(-sgn); dy=np.sin(ang)*L
            cv2.line(ov,(int(xx),int(yy)),(int(xx+dx),int(yy+dy)),float(rng.uniform(0.4,0.75)),1,cv2.LINE_AA)
brow(1); brow(-1)
ov=np.clip(cv2.GaussianBlur(ov,(0,0),1.0)*1.25,0,0.93)[...,None]
im=(im*(1-ov)+np.array([12,12,16],np.float32)*ov).astype(np.uint8)
# 5b 눈두덩 그늘(깊은 눈매)·광대 아래 그늘(V턱)
sh=np.zeros((H,W),np.float32)
for sgn in (1,-1):
    cv2.ellipse(sh,(cx+sgn*(-122),548),(68,12),0,0,360,0.5,-1)
    cv2.ellipse(sh,(cx+sgn*(-185),735),(40,70),sgn*15,0,360,0.35,-1)
sh=cv2.GaussianBlur(sh,(0,0),10)[...,None]
im=(im*(1-sh*0.35)+np.array([60,70,105],np.float32)*(sh*0.35)).astype(np.uint8)
# 6 윗눈꺼풀 선
ln=np.zeros((H,W),np.float32)
for sgn in (1,-1):
    pts=np.array([[cx+sgn*(-70),568],[cx+sgn*(-100),561],[cx+sgn*(-140),560],[cx+sgn*(-172),565],[cx+sgn*(-196),558]],np.int32)
    cv2.polylines(ln,[pts],False,1.0,int(P['LINER']),cv2.LINE_AA)
ln=cv2.GaussianBlur(ln,(0,0),1.5)[...,None]*0.6
im=(im*(1-ln)+np.array([20,18,22],np.float32)*ln).astype(np.uint8)
# 7 머리카락 검게(얼굴 밖 어두운 곳)
g=cv2.cvtColor(im,cv2.COLOR_BGR2GRAY).astype(np.float32); hm=np.clip((95-g)/40,0,1)*(1-face*0.95); hm=cv2.GaussianBlur(hm,(0,0),2)[...,None]
dark=(cv2.cvtColor(im,cv2.COLOR_BGR2GRAY)[...,None]*np.array([0.42,0.40,0.40])).astype(np.float32)
im=(im*(1-hm)+dark*hm).astype(np.uint8)
cv2.imwrite(O+'m024_head_color.png',im)
op=np.array(PI.open(S+'m024_opacity_color.tga').convert('RGBA'))[...,[2,1,0,3]].copy(); g=cv2.cvtColor(op[...,:3],cv2.COLOR_BGR2GRAY)
op[...,:3]=(g[...,None]*np.array([0.42,0.40,0.40])).astype(np.uint8); cv2.imwrite(O+'m024_opacity_color.png',op)
cv2.imwrite('/tmp/rb/t10_face.jpg',im[400:900,700:1350])
print('TEX OK')
