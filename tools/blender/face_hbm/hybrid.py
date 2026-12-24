# m1 칠(빛 덜어 낸 것)에서 번진 눈썹을 지우고, 깔끔한 눈썹을 새로 얹음. args: m1.png paint.png lm.npy out.png
import sys, numpy as np, cv2
A=cv2.imread(sys.argv[1]); P=cv2.imread(sys.argv[2]).astype(np.float32); B=cv2.imread(sys.argv[2].replace('.png','_brow.png'),0).astype(np.float32)/255
L=np.load(sys.argv[3])[:,:2]; d=np.linalg.norm(L[33]-L[263])
er=np.zeros(A.shape[:2],np.uint8)
for br in ([46,53,52,65,55,107,66,105,63,70],[276,283,282,295,285,336,296,334,293,300]):
    h=cv2.convexHull(L[br].astype(np.int32)); cv2.fillPoly(er,[h],255)
er=cv2.dilate(er,np.ones((int(d*0.06),int(d*0.14)),np.uint8))
Af=A.astype(np.float32); Y=Af.mean(2)
# 지울 자리 둘레 밝은 피부만 모아 흐려서 채움(어두운 눈썹·속눈썹은 빼고)
ring=cv2.dilate(er,np.ones((25,25),np.uint8))>0
ok=(Y>np.percentile(Y[ring],40))&(Y<np.percentile(Y[ring],75))&ring
W=cv2.GaussianBlur(ok.astype(np.float32),(0,0),12)+1e-4
F=cv2.GaussianBlur(Af*ok[...,None],(0,0),12)/W[...,None]
e=cv2.GaussianBlur(er.astype(np.float32)/255,(0,0),4)[...,None]
C=F*e+Af*(1-e)
# 이마(눈썹 위)는 그림 속 머리카락·관자 빛이 섞여 있으니 고른 피부로
fx=L[[9,151]].mean(0).astype(int); patch=C[fx[1]-15:fx[1]+15,fx[0]-15:fx[0]+15].reshape(-1,3); sk=np.median(patch,0); import os
if os.environ.get('SKFILL'): sk=np.array([float(v) for v in os.environ['SKFILL'].split(',')])
by=L[[70,63,105,66,107,300,293,334,296,336]][:,1].min()
yy=np.arange(C.shape[0])[:,None].astype(np.float32)
bu=L[[70,63,105,66,107,336,296,334,293,300]]; o=np.argsort(bu[:,0]); bu=bu[o]
xs=np.arange(C.shape[1]).astype(np.float32); yt=np.interp(xs,bu[:,0],bu[:,1])
cols=np.where(B.max(0)>0.3)[0]
top=np.array([np.argmax(B[:,x]>0.3) if B[:,x].max()>0.3 else 0 for x in range(C.shape[1])],np.float32)
yt=np.where(top>0,np.minimum(top,yt),yt)
fh=np.clip(((yt[None,:]-3)-yy)/10,0,1)[...,None]
C=C*(1-fh)+sk*fh
HC=float(os.environ.get('HICOMP','0'))
if HC>0:   # 그림에 구운 밝은 띠(콧대·이마) 누르기
    Y=C.mean(2); mean=cv2.GaussianBlur(Y,(0,0),40); over_=np.clip(Y-mean,0,None)
    C=C*((Y-over_*HC)/(Y+1e-3))[...,None]
if os.environ.get('CHROMA'):
    lab=cv2.cvtColor(np.clip(C,0,255).astype(np.uint8),cv2.COLOR_BGR2LAB).astype(np.float32)
    fm=np.zeros(C.shape[:2],np.uint8); OV=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
    cv2.fillPoly(fm,[L[OV].astype(np.int32)],1)
    for eye in ([33,246,161,160,159,158,157,173,133,155,154,153,145,144,163,7],[263,466,388,387,386,385,384,398,362,382,381,380,374,373,390,249]):
        cv2.fillPoly(fm,[L[eye].astype(np.int32)],0)
    fm=fm>0; am=np.median(lab[...,1][fm]); bm=np.median(lab[...,2][fm])
    w=np.clip((lab[...,0]-90)/40,0,1)*fm
    lab[...,1]=np.maximum(lab[...,1],lab[...,1]*(1-w)+am*w); lab[...,2]=np.maximum(lab[...,2],lab[...,2]*(1-w)+bm*w)
    tgt=float(os.environ.get('CHROMA'))   # 얼굴 가운데 밝기를 바탕 피부에 맞춤
    lm_=np.median(lab[...,0][fm]); lab[...,0]=np.where(fm,lab[...,0]*(1+(tgt/lm_-1)*0.7),lab[...,0])
    lab[...,0]=cv2.GaussianBlur(lab[...,0],(0,0),0.01)
    C=cv2.cvtColor(np.clip(lab,0,255).astype(np.uint8),cv2.COLOR_LAB2BGR).astype(np.float32)
O=C*(1-B[...,None])+P*B[...,None]
cv2.imwrite(sys.argv[4],np.clip(O,0,255).astype(np.uint8)); print('hybrid ok')
