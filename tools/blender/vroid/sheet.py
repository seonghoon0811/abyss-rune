import sys
from PIL import Image, ImageDraw, ImageFont
tag=sys.argv[1]; out=sys.argv[2]; title=sys.argv[3]
F='/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc'
import os
if not os.path.exists(F):
    import glob; c=glob.glob('/usr/share/fonts/**/*CJK*.tt*',recursive=True)+glob.glob('/usr/share/fonts/**/*Nanum*.ttf',recursive=True); F=c[0] if c else None
fn=ImageFont.truetype(F,28) if F else ImageFont.load_default()
H=640
def fit(p,h=H):
    im=Image.open(p).convert('RGB'); return im.resize((int(im.width*h/im.height),h))
row=[fit(f'/tmp/vr/m1{tag}_full.png'),fit(f'/tmp/vr/m1{tag}_head.png'),fit(f'/tmp/vr/f1{tag}_full.png'),fit(f'/tmp/vr/f1{tag}_head.png')]
ref=Image.open('/mnt/project-files/hero-mh/refs-12-23/남캐-기준-로아·아이온2.jpg').convert('RGB')
W=sum(i.width for i in row)
ref=ref.resize((W,int(ref.height*W/ref.width)))
S=Image.new('RGB',(W,50+H+40+ref.height),(14,16,22)); d=ImageDraw.Draw(S)
d.text((16,10),title,font=fn,fill=(235,225,205))
x=0
for im in row: S.paste(im,(x,50)); x+=im.width
d.text((16,50+H+6),'아래: 성훈 님 기준(로아·아이온2 남캐)',font=fn,fill=(180,170,150))
S.paste(ref,(0,50+H+40)); S.save(out,quality=90)
print(S.size)
