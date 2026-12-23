# 좌우 평균(빛 치우침 줄이기) + 한쪽 머리카락은 반대쪽으로 채움. args: warp.png lm.npy out.png
import sys, numpy as np, cv2
w,dl,out=sys.argv[1:4]; I=cv2.imread(w).astype(np.float32); L=np.load(dl)[:,:2]
F=I[:,::-1]   # 중심 x=512
lum=cv2.cvtColor(I.astype(np.uint8),cv2.COLOR_BGR2GRAY)
browy=L[[105,334,66,296]][:,1].min()
hair=((lum<70)&(np.arange(I.shape[0])[:,None]<browy+5)&(np.abs(np.arange(1024)[None,:]-512)>60)).astype(np.uint8)
# 눈썹은 머리카락 아님: 눈썹 띠 제외
by=L[[70,63,105,66,107,336,296,334,293,300]][:,1]; hair[int(by.min())-6:int(by.max())+8,:]=0
hair=cv2.dilate(hair,np.ones((11,11),np.uint8)); hm=cv2.GaussianBlur(hair.astype(np.float32),(0,0),4)[...,None]
hf=hm[:,::-1]
S=(I+F)/2
O=S*(1-hm-hf).clip(0,1)+F*hm*(1-hf)+I*hf*(1-hm)
cv2.imwrite(out,O.clip(0,255).astype(np.uint8)); print('sym ok')
