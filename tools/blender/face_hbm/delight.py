# 그림에 구워진 빛을 덜어 냄: 밝기의 저주파를 피부 기준 밝기로 끌어당기고, 눈가 주황을 누그러뜨림
import sys, numpy as np, cv2
sym,lmf,base,out,K=sys.argv[1],sys.argv[2],sys.argv[3],sys.argv[4],float(sys.argv[5])
I=cv2.imread(sym).astype(np.float32); L=np.load(lmf)[:,:2]
B=cv2.imread(base).astype(np.float32); h,w=B.shape[:2]
skin=np.median(B[int(h*.45):int(h*.6),int(w*.3):int(w*.4)].reshape(-1,3),0)
Y=I.mean(2); Yc=skin.mean()
Ib=cv2.GaussianBlur(I,(0,0),28)
f=((1-K)*Ib+K*skin)/np.maximum(Ib,1)
J=I*f
# 눈가(눈 점 둘레) 채도 낮춤
m=np.zeros(Y.shape,np.float32)
for idx in ([33,133,159,145,160,144,158,153,157,154,173,155,246,7],[263,362,386,374,387,373,385,380,384,381,398,382,466,249]):
    p=L[idx]; c=p.mean(0); r=np.abs(p-c).max(0)*np.array([1.5,2.6])
    cv2.ellipse(m,tuple(int(v) for v in c),tuple(int(v) for v in r),0,0,360,1,-1)
m=cv2.GaussianBlur(m,(0,0),8)[...,None]
g=J.mean(2,keepdims=True); J=J*(1-0.45*m)+g*(0.45*m)
# BROWTHIN: 눈썹(눈 위 띠)의 어두운 부분을 깎아 가늘고 옅게
import os
bt=int(os.environ.get('BROWTHIN','0'))
if bt:
    bm_=np.zeros(Y.shape,np.float32)
    for idx in ([70,63,105,66,107,46,53,52,65,55],[300,293,334,296,336,276,283,282,295,285]):
        p=L[idx]; c=p.mean(0); r=np.abs(p-c).max(0)*np.array([1.25,2.2])
        cv2.ellipse(bm_,tuple(int(v) for v in c),tuple(int(v) for v in r),0,0,360,1,-1)
    bm_=cv2.GaussianBlur(bm_,(0,0),5)[...,None]
    Jd=cv2.dilate(J,np.ones((bt,bt),np.uint8))   # 밝은 쪽이 번짐 = 어두운 털이 가늘어짐
    J=J*(1-bm_)+(0.55*Jd+0.45*J)*bm_
cv2.imwrite(out,np.clip(J,0,255).astype(np.uint8)); print('skin',skin,'Yc',Yc)
