# 투사 가면: 얼굴 윤곽 안(살짝 줄임) − 이마 위 머리카락. args: warp.png dst_lm.npy out_mask.png
import sys, numpy as np, cv2
w,dl,out=sys.argv[1:4]; I=cv2.imread(w); L=np.load(dl)[:,:2]
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
c=L[OVAL].mean(0); poly=(c+(L[OVAL]-c)*np.array([0.97,1.0])).astype(np.int32)
m=np.zeros(I.shape[:2],np.uint8); cv2.fillPoly(m,[poly],255)
# 목·턱 아래도 살짝 이어감(턱선 아래 40px는 반만)
lum=cv2.cvtColor(I,cv2.COLOR_BGR2GRAY)
browy=L[[105,334,66,296]][:,1].min()
yy=np.arange(I.shape[0])[:,None]; xx=np.arange(I.shape[1])[None,:]
hair=(((lum<95)&(yy<browy-12))|((yy<browy-10)&(np.abs(xx-512)>105))).astype(np.uint8)*255
hair=cv2.dilate(hair,np.ones((9,9),np.uint8))
m=cv2.subtract(m,hair)
m=cv2.erode(m,np.ones((7,7),np.uint8)); m=cv2.GaussianBlur(m,(0,0),10)
cv2.imwrite(out,m); print('mask ok', browy)
