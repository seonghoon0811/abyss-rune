# 깨끗한 게임풍 얼굴 칠(그림 빛 없이): 눈썹·속눈썹 선·쌍꺼풀 선·입술·볼 홍조를 정면 직교 틀에 그림.
# args: lm.npy out.png  (1024 정면 틀, 바탕 피부색)  env: SKIN=r,g,b BROW=gain
import sys, os, numpy as np, cv2
L=np.load(sys.argv[1])[:,:2]; out=sys.argv[2]; R=1024
skin=np.array([float(v) for v in os.environ.get('SKIN','226,192,176').split(',')])[::-1]  # BGR
I=np.ones((R,R,3),np.float32)*skin
d=np.linalg.norm(L[33]-L[263]); rng=np.random.default_rng(3); BM=np.zeros((R,R),np.float32)
def layer(): return np.zeros((R,R),np.float32)
def over(I,m,col,a=1.0):
    m=np.clip(m*a,0,1)[...,None]; return I*(1-m)+np.array(col[::-1],np.float32)*m
def smooth_curve(P,n=60):
    P=np.asarray(P,np.float32); t=np.linspace(0,1,len(P)); tt=np.linspace(0,1,n)
    return np.c_[np.interp(tt,t,P[:,0]),np.interp(tt,t,P[:,1])]
# 피부: 볼 홍조, 콧날 살짝 밝게, 눈 밑 아주 옅게
m=layer()
for c in (L[[50,101,36]].mean(0),L[[280,330,266]].mean(0)): cv2.circle(m,tuple(int(v) for v in c),int(d*0.22),1.0,-1)
m=cv2.GaussianBlur(m,(0,0),d*0.16); I=over(I,m,(222,160,150),0.35)
# 눈썹: 위·아래 선으로 띠, 꼬리는 가늘게, 결 무늬
for up,lo in (([46,53,52,65,55],[70,63,105,66,107]),([276,283,282,295,285],[300,293,334,296,336])):
    U=smooth_curve(L[lo]); D=smooth_curve(L[up])   # mediapipe: 70.. 위, 46.. 아래
    # 안쪽(코 쪽)에서 꼬리 쪽 순서로 맞춤
    inner_first = abs(U[0,0]-L[168,0]) < abs(U[-1,0]-L[168,0])
    if not inner_first: U=U[::-1]
    if abs(D[0,0]-L[168,0]) > abs(D[-1,0]-L[168,0]): D=D[::-1]
    n=len(U); t=np.linspace(0,1,n)[:,None]
    mid=(U+D)/2; half=(U-D)/2
    EXT=float(os.environ.get('BROWLEN','0')); FL=float(os.environ.get('BROWFLAT','0'))
    if EXT>0:   # 꼬리 쪽으로 늘림
        dv=mid[-1]-mid[-8]; dv=dv/np.linalg.norm(dv)
        L0=np.linalg.norm(mid[-1]-mid[0]); s_=np.linspace(0,1,n)
        mid=np.r_[mid[:-1],[mid[-1]+dv*L0*EXT*k for k in np.linspace(0,1,12)]]; half=np.r_[half[:-1],[half[-1]]*12]
        U=mid+half; D=mid-half; n=len(mid); t=np.linspace(0,1,n)[:,None]
    if FL>0:    # 곧게: 머리~꼬리 직선 쪽으로 당김
        line=mid[0]+(mid[-1]-mid[0])*t; mid=mid*(1-FL)+line*FL
    w=float(os.environ.get('BROWW','1'))*np.clip(1.15-0.75*t**1.6,0,None)*np.clip(t*6+0.5,0,1)   # 꼬리 가늘게, 머리 둥글게
    mid=mid+np.c_[np.zeros(n),float(os.environ.get('BROWDY','-0.02'))*d*np.ones(n)]
    poly=np.r_[mid+half*w*1.1, (mid-half*w*0.9)[::-1]].astype(np.int32)
    m=layer(); cv2.fillPoly(m,[poly],1.0)
    # 결: 비스듬한 짧은 선
    s=layer()
    for k in range(900):
        i=rng.integers(0,n); p=mid[i]+half[i]*rng.uniform(-1,1)*w[i]
        ang=np.arctan2(mid[min(i+1,n-1),1]-mid[max(i-1,0),1],mid[min(i+1,n-1),0]-mid[max(i-1,0),0])-0.35*np.sign(mid[-1,0]-mid[0,0])
        ln=d*0.05; q=p+ln*np.array([np.cos(ang),np.sin(ang)])*np.sign(mid[-1,0]-mid[0,0])
        cv2.line(s,tuple(p.astype(int)),tuple(q.astype(int)),1.0,1,cv2.LINE_AA)
    m=cv2.GaussianBlur(m,(0,0),1.6); m=np.clip(m*(0.72+0.28*cv2.GaussianBlur(s,(0,0),0.6)),0,1)
    fade=np.zeros_like(m); 
    I=over(I,m,(48,36,32),float(os.environ.get('BROW','0.92')))
    BM=np.maximum(BM,m)
# 윗속눈썹 선(아이라인): 윗꺼풀 선을 따라 굵게, 바깥 끝은 살짝 빼서 올림
for lid,out_i,in_i in (([33,246,161,160,159,158,157,173,133],33,133),([263,466,388,387,386,385,384,398,362],263,362)):
    P=smooth_curve(L[lid],80); 
    if abs(P[0,0]-L[168,0])<abs(P[-1,0]-L[168,0]): P=P[::-1]   # 바깥→안
    n=len(P); t=np.linspace(0,1,n)
    th=(d*0.020)*(1.0-0.7*t)+1
    m=layer()
    for i in range(n-1): cv2.line(m,tuple(P[i].astype(int)),tuple(P[i+1].astype(int)),1.0,max(1,int(th[i])),cv2.LINE_AA)
    sx=np.sign(P[0,0]-L[168,0]); wing=P[0]+np.array([sx*d*0.07,-d*0.03])
    cv2.line(m,tuple(P[0].astype(int)),tuple(wing.astype(int)),1.0,max(1,int(th[0]*0.7)),cv2.LINE_AA)
    I=over(I,cv2.GaussianBlur(m,(0,0),1.0),(30,22,20),0.95)
    # 쌍꺼풀 선: 윗꺼풀에서 위로 띄워 옅게
    c=layer(); Q=P+np.c_[np.zeros(n),-d*0.07*np.sin(np.pi*np.clip(t*1.1,0,1))**0.7]
    for i in range(int(n*0.1),n-int(n*0.15)): cv2.line(c,tuple(Q[i].astype(int)),tuple(Q[i+1].astype(int)),1.0,2,cv2.LINE_AA)
    I=over(I,cv2.GaussianBlur(c,(0,0),1.5),(150,105,95),0.45)
    # 눈두덩 옅은 음영(갈색)
    sh=layer(); cv2.fillPoly(sh,[np.r_[P,Q[::-1]].astype(np.int32)],1.0); I=over(I,cv2.GaussianBlur(sh,(0,0),d*0.04),(175,125,110),0.35)
# 아랫속눈썹 아주 옅게
for lid in ([33,7,163,144,145,153,154,155,133],[263,249,390,373,374,380,381,382,362]):
    P=smooth_curve(L[lid],60); m=layer()
    for i in range(59): cv2.line(m,tuple(P[i].astype(int)),tuple(P[i+1].astype(int)),1.0,1,cv2.LINE_AA)
    I=over(I,cv2.GaussianBlur(m,(0,0),1.2),(90,60,55),0.35)
# 입술
OUT=[61,185,40,39,37,0,267,269,270,409,291,375,321,405,314,17,84,181,91,146]
INN=[78,191,80,81,82,13,312,311,310,415,308,324,318,402,317,14,87,178,88,95]
m=layer(); cv2.fillPoly(m,[L[OUT].astype(np.int32)],1.0); m=cv2.GaussianBlur(m,(0,0),2.0)
I=over(I,m,(200,128,122),0.75)
lo=layer(); cv2.fillPoly(lo,[L[[61,146,91,181,84,17,314,405,321,375,291,308,324,318,402,317,14,87,178,88,95,78]].astype(np.int32)],1.0)
I=over(I,cv2.GaussianBlur(lo,(0,0),3)*0.0+0,(0,0,0),0)
line=layer(); P=L[[78,95,88,178,87,14,317,402,318,324,308]]
for i in range(len(P)-1): cv2.line(line,tuple(P[i].astype(int)),tuple(P[i+1].astype(int)),1.0,2,cv2.LINE_AA)
I=over(I,cv2.GaussianBlur(line,(0,0),1.2),(120,70,68),0.8)
cv2.imwrite(out,np.clip(I,0,255).astype(np.uint8)); cv2.imwrite(out.replace('.png','_brow.png'),(BM*255).astype(np.uint8)); print('paint ok')
