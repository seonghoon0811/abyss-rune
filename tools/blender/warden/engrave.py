# 새김 무늬 높이 지도(우리 것: 깨진 태양 고리 + 각진 룬 획 + 테 띠). 흰=솟음, 검=판 홈
import numpy as np, math, random
from PIL import Image, ImageDraw, ImageFilter
R=random.Random(3); N=2048
def base(): return Image.new('L',(N,N),150)
def blur(im,r): return im.filter(ImageFilter.GaussianBlur(r))
# 1) 가슴판용: 가운데 깨진 태양 고리 + 방사 획 + 테두리 띠
im=base(); d=ImageDraw.Draw(im)
cx,cy=N//2,int(N*0.42)
for r,w in ((330,26),(250,14),(170,22)):
    for k in range(12):
        a0=k*30+R.uniform(2,6); a1=a0+30-R.uniform(5,11)
        d.arc((cx-r,cy-r,cx+r,cy+r),a0,a1,fill=60,width=w)
for k in range(12):
    a=math.radians(k*30+15); r0,r1=360,640 if k%3==0 else 520
    x0,y0=cx+math.cos(a)*r0,cy+math.sin(a)*r0; x1,y1=cx+math.cos(a)*r1,cy+math.sin(a)*r1
    d.line((x0,y0,x1,y1),fill=60,width=18)
    # 각진 가지
    xm,ym=(x0+x1)/2,(y0+y1)/2; b=a+math.radians(35)
    d.line((xm,ym,xm+math.cos(b)*90,ym+math.sin(b)*90),fill=60,width=12)
d.ellipse((cx-70,cy-70,cx+70,cy+70),fill=210)
d.ellipse((cx-40,cy-40,cx+40,cy+40),fill=60)
# 테 띠(이중 선 + 사이 마름모)
for m in (60,110):
    d.rectangle((m,m,N-m,N-m),outline=70,width=14)
for t in range(0,N-200,90):
    for (x,y) in ((85+t+100,85),(85,85+t+100),(N-85,85+t+100),(85+t+100,N-85)):
        d.polygon([(x,y-20),(x+20,y),(x,y+20),(x-20,y)],fill=200)
h=np.array(blur(im,3)).astype(np.float32)
# 망치 자국·긁힘
rng=np.random.default_rng(1)
dent=np.zeros((N,N),np.float32)
for _ in range(900):
    x,y=rng.integers(0,N,2); r=rng.integers(8,40)
    yy,xx=np.ogrid[-r:r,-r:r]; m=(1-(xx*xx+yy*yy)/(r*r)).clip(0)
    x0,y0=max(x-r,0),max(y-r,0); x1,y1=min(x+r,N),min(y+r,N)
    dent[y0:y1,x0:x1]-=m[(y0-(y-r)):(y1-(y-r)),(x0-(x-r)):(x1-(x-r))]*6
h=(h+dent).clip(0,255)
Image.fromarray(h.astype(np.uint8)).save('/tmp/war/tex/engrave_chest.png')
# 2) 둘레용 띠 무늬(어깨·팔목·무릎): 가로로 이어지는 꺾쇠 + 점
im=base(); d=ImageDraw.Draw(im)
for row in range(8):
    y=row*256+128
    d.line((0,y-90,N,y-90),fill=70,width=12); d.line((0,y+90,N,y+90),fill=70,width=12)
    for x in range(0,N+128,128):
        d.line((x,y-50,x+64,y+40,x+128,y-50),fill=60,width=14)
        d.ellipse((x+54,y-70,x+74,y-50),fill=210)
h=np.array(blur(im,3)).astype(np.float32)+dent
Image.fromarray(h.clip(0,255).astype(np.uint8)).save('/tmp/war/tex/engrave_band.png')
print('ok')
