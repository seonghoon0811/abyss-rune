import sys, numpy as np, cv2
w,dl,out=sys.argv[1:4]; I=cv2.imread(w); L=np.load(dl)[:,:2]
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
c=L[OVAL].mean(0); poly=(c+(L[OVAL]-c)*np.array([0.95,1.0])).astype(np.int32)
m=np.zeros(I.shape[:2],np.float32); cv2.fillPoly(m,[poly],1.0)
browy=L[[105,334,66,296]][:,1].min()
yy=np.arange(I.shape[0])[:,None].astype(np.float32)
import os; FU=float(os.environ.get('FADEUP','14')); fade=np.clip((yy-(browy-FU))/16,0,1)  # 눈썹 위 45px부터 위로 부드럽게 사라짐
m=cv2.erode(m,np.ones((9,9),np.uint8)); m=cv2.GaussianBlur(m,(0,0),12)*fade
cv2.imwrite(out,(m*255).astype(np.uint8)); print('mask2', browy)
