import json
from PIL import Image, ImageDraw, ImageFont
F='/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc'
f1=ImageFont.truetype(F,30); f2=ImageFont.truetype(F,21); f3=ImageFont.truetype(F,17)
BG=(38,38,42)
def zy(z): return int(500-(z-0.93)/2.05*1000)
cols=[('A_cur_m','지금 남자'),('A_new_m','새 남자'),('A_cur_f','지금 여자'),('A_new_f','새 여자')]
W=520; top=70; H=top+1000+150
S=Image.new('RGB',(W*4+560,H),BG); d=ImageDraw.Draw(S)
d.text((20,18),'우리 인체 비율 — 지금 vs 새 비율 (뼈 이름·차례 그대로, 길이·굵기만 바꿈 · 얼굴·옷은 아직 옛것)',font=f1,fill=(235,225,205))
for i,(k,lab) in enumerate(cols):
    st=json.load(open(k+'_stats.json')); im=Image.open(k+'_0.png').convert('RGBA')
    x0=i*W; panel=Image.new('RGBA',(W,1000),BG+(255,))
    pd=ImageDraw.Draw(panel)
    h=st['head']; n=0; z=0.0
    while z<=st['crown']+1e-3:
        y=zy(st['crown']-n*h); pd.line([(20,y),(W-20,y)],fill=(90,90,98),width=1)
        pd.text((W-48,y+2),str(n) if n else '',font=f3,fill=(140,140,150)); n+=1; z+=h
    pd.line([(20,zy(0)),(W-20,zy(0))],fill=(120,120,130),width=2)
    yh=zy(st['hip']); pd.line([(W-150,yh),(W-60,yh)],fill=(232,132,58),width=3); pd.text((W-150,yh+4),'다리 시작',font=f3,fill=(232,132,58))
    panel.alpha_composite(im); S.paste(panel.convert('RGB'),(x0,top))
    new='new' in k
    d.text((x0+20,top+1005),lab,font=f1,fill=(242,198,109) if new else (200,200,205))
    d.text((x0+20,top+1045),f"{st['heads']:.1f}등신 · 키 {st['crown']*100:.0f}cm",font=f2,fill=(225,225,225))
    d.text((x0+20,top+1075),f"다리 {st['leg']*100:.0f}% · 목 {st['neck']*100:.0f}cm · 어깨 {st['shoulder']*100:.0f}cm",font=f2,fill=(225,225,225))
# references
rx=W*4+20
d.text((rx,top),'참고 (외모 참고작 둘만)',font=f2,fill=(235,225,205))
r1=Image.open('bdo/c11.jpg').convert('RGB'); r1=r1.resize((int(r1.width*560/r1.height),560)); r1=r1.crop((0,0,min(r1.width,520),560))
S.paste(r1,(rx,top+35)); d.text((rx,top+600),'검은사막 공식 직업 그림 — 재 보니 약 8.6등신,',font=f3,fill=(200,200,205)); d.text((rx,top+622),'가랑이가 키의 55% 위치(굽 포함)',font=f3,fill=(200,200,205))
r2=Image.open('loa_full.jpg').convert('RGB').crop((890,140,1140,580)); r2=r2.resize((int(r2.width*300/r2.height),300))
S.paste(r2,(rx,top+660)); d.text((rx,top+968),'로아 스크린샷(성훈 님 기준 사진) — 위에서 찍어',font=f3,fill=(200,200,205)); d.text((rx,top+990),'숫자는 못 잼, 작은 얼굴·긴 목·긴 다리 인상만',font=f3,fill=(200,200,205))
S.save('/tmp/body/sheet_front.jpg',quality=90)
# quarter view
Q=Image.new('RGB',(400*4,560+60),BG); dq=ImageDraw.Draw(Q)
for i,(k,lab) in enumerate([('Q_cur_m','지금 남자'),('Q_new_m','새 남자'),('Q_cur_f','지금 여자'),('Q_new_f','새 여자')]):
    im=Image.open(k+'_35.png').convert('RGBA'); p=Image.new('RGBA',im.size,BG+(255,)); p.alpha_composite(im); Q.paste(p.convert('RGB'),(i*400,0))
    dq.text((i*400+16,566),lab+' · 게임 쿼터뷰 각도(위 45°)',font=f2,fill=(242,198,109) if 'new' in k else (200,200,205))
Q.save('/tmp/body/sheet_quarter.jpg',quality=90)
