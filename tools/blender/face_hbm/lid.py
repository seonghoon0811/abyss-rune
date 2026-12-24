# 윗눈꺼풀~눈썹 사이 밝은 띠를 눌러 줌. args: in.png lm.npy out.png gain
import sys, numpy as np, cv2
I=cv2.imread(sys.argv[1]).astype(np.float32); L=np.load(sys.argv[2])[:,:2]; g=float(sys.argv[4])
m=np.zeros(I.shape[:2],np.float32)
for brow,lid in (([70,63,105,66,107],[33,246,161,160,159,158,157,173,133]),([300,293,334,296,336],[263,466,388,387,386,385,384,398,362])):
    poly=np.r_[L[brow][::-1] if L[brow[0],0]>L[brow[-1],0] else L[brow], L[lid][::-1] if L[lid[0],0]<L[lid[-1],0] else L[lid]]
    P=np.r_[L[brow],L[lid][::-1]]
    hull=cv2.convexHull(P.astype(np.int32)); cv2.fillPoly(m,[hull],1.0)
m=cv2.GaussianBlur(m,(0,0),6)
O=I*(1-m[...,None]*(1-g)); cv2.imwrite(sys.argv[3],np.clip(O,0,255).astype(np.uint8)); print('lid ok')
