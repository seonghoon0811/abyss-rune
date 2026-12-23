# m1 그림을 정면 직교 틀(s2.png)로 랜드마크 맞춰 휘기. args: src.png src_lm.npy dst_lm.npy out.png
import sys, numpy as np, cv2
s,sl,dl,out=sys.argv[1:5]
I=cv2.imread(s); A=np.load(sl)[:,:2].astype(np.float32); B=np.load(dl)[:,:2].astype(np.float32)
N=1024
# 대칭으로 만든 목표 쪽 랜드마크는 그대로(B는 실제 메시 렌더)
M,_=cv2.estimateAffinePartial2D(A,B)
base=cv2.warpAffine(I,M,(N,N),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT)
# 가장자리 점: 화면 모서리·변(닮음 변환으로 대응)
edge=np.array([[x,y] for x in (0,N/2,N-1) for y in (0,N/2,N-1) if not (x==N/2 and y==N/2)],np.float32)
Mi=cv2.invertAffineTransform(M); edgeA=(np.c_[edge,np.ones(len(edge))]@Mi.T).astype(np.float32)
P_src=np.r_[A,edgeA]; P_dst=np.r_[B,edge]
sub=cv2.Subdiv2D((-10,-10,N+20,N+20))
for i,p in enumerate(P_dst): sub.insert((float(p[0]),float(p[1])))
tris=sub.getTriangleList()
def idx(pt): return int(np.argmin(((P_dst-pt)**2).sum(1)))
O=base.copy()
for t in tris:
    pd=t.reshape(3,2); ii=[idx(p) for p in pd]
    if max(((P_dst[ii]-pd)**2).sum(1))>1: continue
    src=P_src[ii]; dst=P_dst[ii]
    r=cv2.boundingRect(dst); x,y,w,h=r
    if w<=0 or h<=0: continue
    x0,y0=max(x,0),max(y,0); x1,y1=min(x+w,N),min(y+h,N)
    if x1<=x0 or y1<=y0: continue
    Ma=cv2.getAffineTransform(src,(dst-[x0,y0]).astype(np.float32))
    patch=cv2.warpAffine(I,Ma,(x1-x0,y1-y0),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT)
    mask=np.zeros((y1-y0,x1-x0),np.uint8); cv2.fillConvexPoly(mask,(dst-[x0,y0]).astype(np.int32),255,lineType=cv2.LINE_AA)
    m=mask[...,None]/255.0; O[y0:y1,x0:x1]=(O[y0:y1,x0:x1]*(1-m)+patch*m).astype(np.uint8)
cv2.imwrite(out,O); print('warp ok')
