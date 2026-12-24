# Rocketbox 10번 얼굴 그림을 m1 쪽으로: 고운 피부, 옛 눈썹·수염 자국 지우고 굵고 곧은 눈썹, 윗눈꺼풀 선, 입술 빛, 검은 머리
import cv2, numpy as np, sys, os
S='/tmp/rb/rbx/Assets/Avatars/Adults/Male_Adult_10/Textures/'; O='/tmp/rb/t15/'
P=dict(BW=21,BLEN=0.95,BY=-6,LINER=8,SKIN=0.6,LIGHT=6)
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
        w=P['BW']*(0.8+0.2*min(1,t/0.15) if t<0.45 else 1-(t-0.45)/0.55*0.7)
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
    pts=np.array([[cx+sgn*(-72),575],[cx+sgn*(-100),568],[cx+sgn*(-140),566],[cx+sgn*(-172),570],[cx+sgn*(-196),567]],np.int32)
    cv2.polylines(ln,[pts],False,1.0,int(P['LINER']),cv2.LINE_AA)
ln=cv2.GaussianBlur(ln,(0,0),1.2)[...,None]*0.8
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
# --- 13: 또렷한 입술(윗입술 활 모양·도톰한 아랫입술), 큰 홍채, 흰자 가라앉힘 ---
im=cv2.imread(O+'m024_head_color.png')
mx,my=1025,824
def lipmask(pts):
    m=np.zeros((H,W),np.float32); cv2.fillPoly(m,[np.array(pts,np.int32)],1.0); return cv2.GaussianBlur(m,(0,0),3.5)
up=[(mx-98,my+1),(mx-60,my-12),(mx-22,my-20),(mx,my-15),(mx+22,my-20),(mx+60,my-12),(mx+98,my+1),(mx+50,my+2),(mx,my+3),(mx-50,my+2)]
lo=[(mx-96,my+2),(mx-50,my+4),(mx,my+5),(mx+50,my+4),(mx+96,my+2),(mx+58,my+22),(mx,my+31),(mx-58,my+22)]
mu,ml=lipmask(up),lipmask(lo)
lipc=np.array([92,92,168],np.float32)   # BGR 장밋빛 갈색
a=(np.maximum(mu*0.55,ml*0.48))[...,None]; im=(im*(1-a)+lipc*a).astype(np.float32)
ln=np.zeros((H,W),np.float32); cv2.polylines(ln,[np.array([(mx-96,my+2),(mx-50,my+3),(mx,my+5),(mx+50,my+3),(mx+96,my+2)],np.int32)],False,1.0,4,cv2.LINE_AA)
ln=cv2.GaussianBlur(ln,(0,0),1.6)[...,None]*0.55; im=im*(1-ln)+np.array([50,45,80],np.float32)*ln
hl=np.zeros((H,W),np.float32); cv2.ellipse(hl,(mx,my+17),(34,6),0,0,360,1.0,-1); hl=cv2.GaussianBlur(hl,(0,0),5)[...,None]*0.22
im=im*(1-hl)+np.array([200,205,235],np.float32)*hl
im=im.clip(0,255).astype(np.uint8)
# 눈알: 홍채 1.45배·짙게, 흰자 덜 하얗게
ix,iy,ir=540,1905,31
sub=im[iy-120:iy+120,ix-120:ix+120].copy()
big=cv2.resize(sub,None,fx=1.45,fy=1.45,interpolation=cv2.INTER_CUBIC); c=big.shape[0]//2; big=big[c-120:c+120,c-120:c+120]
yy,xx=np.mgrid[-120:120,-120:120]; rr=np.hypot(xx,yy); m=np.clip((ir*1.45+3-rr)/4,0,1)[...,None]
sub=(sub*(1-m)+big*0.82*m)
scl=np.clip((rr-ir*1.45)/6,0,1)[...,None]*np.clip((110-rr)/10,0,1)[...,None]
sub=sub*(1-0.22*scl)+np.array([150,160,175],np.float32)*0.22*scl
im[iy-120:iy+120,ix-120:ix+120]=sub.clip(0,255).astype(np.uint8)
cv2.imwrite(O+'m024_head_color.png',im); cv2.imwrite('/tmp/fm/t13_face.jpg',im[480:900,780:1270]); print('TEX13 OK')
# --- 14: 눈꺼풀 그늘(깊이)·아래 속눈썹 선 ---
im=cv2.imread(O+'m024_head_color.png').astype(np.float32)
sh=np.zeros((H,W),np.float32); ll=np.zeros((H,W),np.float32)
for sgn in (1,-1):
    cv2.ellipse(sh,(cx+sgn*(-135),556),(78,11),0,0,360,1.0,-1)
    pts=np.array([[cx+sgn*(-95),598],[cx+sgn*(-140),601],[cx+sgn*(-180),594],[cx+sgn*(-200),584]],np.int32)
    cv2.polylines(ll,[pts],False,1.0,3,cv2.LINE_AA)
sh=cv2.GaussianBlur(sh,(0,0),7)[...,None]*0.32; ll=cv2.GaussianBlur(ll,(0,0),1.5)[...,None]*0.4
im=im*(1-sh)+np.array([70,72,110],np.float32)*sh; im=im*(1-ll)+np.array([40,38,50],np.float32)*ll
cv2.imwrite(O+'m024_head_color.png',im.clip(0,255).astype(np.uint8)); cv2.imwrite('/tmp/fm/t14_face.jpg',im[480:900,780:1270].clip(0,255).astype(np.uint8)); print('TEX14 OK')
# --- 15: 윤곽 칠(광대 아래·턱 옆·콧대 옆 그늘, 콧등·이마 가운데·턱끝 빛) — 빛이 평평해도 얼굴 굴곡이 읽히게 ---
im=cv2.imread(O+'m024_head_color.png').astype(np.float32)
sh=np.zeros((H,W),np.float32); hl=np.zeros((H,W),np.float32)
for sgn in (1,-1):
    cv2.ellipse(sh,(cx+sgn*(-200),720),(34,80),sgn*-18,0,360,1.0,-1)     # 광대 아래
    cv2.ellipse(sh,(cx+sgn*(-235),830),(30,90),sgn*-10,0,360,0.8,-1)     # 턱 옆
    cv2.ellipse(sh,(cx+sgn*(-42),640),(12,70),0,0,360,0.6,-1)           # 콧대 옆
    cv2.ellipse(sh,(cx+sgn*(-150),540),(60,14),0,0,360,0.5,-1)          # 눈썹뼈 아래
cv2.ellipse(hl,(cx,640),(13,85),0,0,360,1.0,-1)      # 콧등
cv2.ellipse(hl,(cx,450),(60,40),0,0,360,0.6,-1)      # 이마 가운데
cv2.ellipse(hl,(cx,905),(30,16),0,0,360,0.7,-1)      # 턱끝
cv2.ellipse(hl,(cx,800),(14,8),0,0,360,0.6,-1)       # 윗입술 위 활
sh=cv2.GaussianBlur(sh,(0,0),16)[...,None]*0.30; hl=cv2.GaussianBlur(hl,(0,0),12)[...,None]*0.16
im=im*(1-sh)+np.array([75,85,125],np.float32)*sh
im=im*(1-hl)+np.array([235,240,250],np.float32)*hl
cv2.imwrite(O+'m024_head_color.png',im.clip(0,255).astype(np.uint8)); cv2.imwrite('/tmp/fm/t15_face.jpg',im[400:950,700:1350].clip(0,255).astype(np.uint8)); print('TEX15 OK')
# 옛 눈썹 지운 자리(눈썹 위 밝은 네모) 둘레 피부색으로 맞춤
im=cv2.imread(O+'m024_head_color.png').astype(np.float32)
for (x0,y0,x1,y1) in ((770,470,995,524),(1048,468,1275,524)):
    ref=im[y0-25:y0-8,x0:x1].mean((0,1))
    m=np.zeros((H,W),np.float32); cv2.rectangle(m,(x0+8,y0+6),(x1-8,y1-6),1.0,-1); m=cv2.GaussianBlur(m,(0,0),5)[...,None]*0.85
    im=im*(1-m)+ref*m
cv2.imwrite(O+'m024_head_color.png',im.clip(0,255).astype(np.uint8)); cv2.imwrite('/tmp/fm/t15_face.jpg',im[400:950,700:1350].clip(0,255).astype(np.uint8)); print('TEX15b OK')
