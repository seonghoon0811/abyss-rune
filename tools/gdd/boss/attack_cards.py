import json,math,openpyxl,sys
from PIL import Image,ImageDraw,ImageFont
g=json.load(open('/tmp/w/bo.json'));M=g['boss']['moves'];N=g['named']['moves']
s=openpyxl.load_workbook('/tmp/w/s05c.xlsx',data_only=True)['보스패턴'];dodge={s.cell(r,1).value:s.cell(r,25).value for r in range(3,546)}
FB='/tmp/w/wt9/game/assets/fonts/NotoSansKR-Bold.ttf'
import glob
reg=[p for p in glob.glob('/tmp/w/wt9/game/assets/fonts/*')+glob.glob('/usr/share/fonts/**/*',recursive=True) if p.endswith(('ttf','otf','ttc')) and ('NotoSansKR-R' in p or 'NotoSansKR-M' in p or 'NotoSansCJK-Regular' in p)]
FR=reg[0] if reg else FB
F=lambda p,z:ImageFont.truetype(p,z*2)
BG=(19,17,15);PN=(34,30,25);RED=(146,51,38);ED=(255,170,140);W=(246,236,214);BL=(74,163,240);LB=(150,205,250);OR=(232,178,106);GR=(190,180,165)
S=2
def wrap(d,t,f,w):
    out=[];cur=''
    for word in t.split(' '):
        n=(cur+' '+word).strip()
        if d.textlength(n,font=f)<=w: cur=n
        else: out.append(cur);cur=word
    return out+[cur]
def rot(x,y,a): a=math.radians(a);return x*math.cos(a)+y*math.sin(a),-x*math.sin(a)+y*math.cos(a)
def geo(k,me,prev,i):
    """(중심, 각, 종류) 보스 기준 앞이 +y"""
    on=k.get('on');ang=k.get('ang',0) or 0;at=k.get('at',0) or 0;side=k.get('side',0) or 0
    if on in('player','leap'): c=me
    elif on=='prev' and prev: c=prev
    else: c=(0,0)
    dx,dy=rot(side,at,ang);c=(c[0]+dx,c[1]+dy)
    sc=k.get('scatter') or 0
    if sc and i: a=i*137.5;c=(c[0]+rot(0,sc*.75,a)[0],c[1]+rot(0,sc*.75,a)[1])
    return c,ang
def hit(k,c,a,p):
    x,y=p[0]-c[0],p[1]-c[1];r=math.hypot(x,y);sh=k['shape'];m=.55
    if sh=='circle': return r<k['r']+m
    if sh=='ring': return k.get('r0',0)-m<r<k['r']+m
    lx,ly=rot(x,y,-a)
    if sh=='line': return abs(lx)<k['width']/2+m and -m<ly<k['length']+m
    if sh=='cone':
        d=abs(math.degrees(math.atan2(lx,ly)));return r<k['length']+m and (d<k['angle']/2+math.degrees(math.asin(min(1,m/max(r,.6)))) )
    if sh=='wall': return not any(abs(lx-q)<k['gap_w']/2-m*.6 for q in k['gaps'])
def poly(k,c,a):
    sh=k['shape'];P=[]
    if sh=='line':
        w=k['width']/2;P=[(-w,0),(w,0),(w,k['length']),(-w,k['length'])]
    elif sh=='cone':
        n=40;P=[(0,0)]+[(k['length']*math.sin(math.radians(-k['angle']/2+k['angle']*i/n)),k['length']*math.cos(math.radians(-k['angle']/2+k['angle']*i/n))) for i in range(n+1)]
    return [(c[0]+rot(x,y,a)[0],c[1]+rot(x,y,a)[1]) for x,y in P]
def groups(st):
    if not any(k.get('on')=='prev' for k in st): st=sorted(st,key=lambda k:k['t'])
    G=[]
    for i,k in enumerate(st):
        if G and k['t']-G[-1][-1][1]['t']<.06: G[-1].append((i,k))
        else: G.append([(i,k)])
    while len(G)>4:
        j=min(range(len(G)-1),key=lambda q:(G[q+1][0][1]['t']-G[q][-1][1]['t'],len(G[q])+len(G[q+1])));G[j:j+2]=[G[j]+G[j+1]]
    return G
def card(img,d,y,h,mv,k,lab):
    L=24;PW=138
    f1,f2,f3=F(FB,15),F(FB,23),F(FR,16.5 if 0 else 17)
    d.text((L*S,(y+12)*S),lab,font=f1,fill=OR);d.text((L*S,(y+32)*S),k['name'],font=f2,fill=W)
    st=k['strikes'];yy=y+64
    if st:
        t=f"첫 타 {st[0]['t']:.1f}초, 모두 {k['time']:.1f}초, 가장 센 한 대 {max(q['dmg'] for q in st):g}배"
    else: t=f"맞는 자리 없음, {k['time']:.1f}초"
    for l in wrap(d,t,F(FR,15),372*S): d.text((L*S,yy*S),l,font=F(FR,15),fill=GR);yy+=22
    for l in wrap(d,dodge.get(mv) or '',f3,372*S): d.text((L*S,yy*S),l,font=f3,fill=LB);yy+=25
    if not st: return
    G=groups(st);me=(0,4.0);prev=None;ext=6
    # 넓이
    pre=[]
    for q in G:
        cs=[];start=me
        for i,z in q:
            c,a=geo(z,me,prev,i);cs.append((z,c,a));prev=c
        best=None
        same=len(q)==1 or q[-1][1]['t']-q[0][1]['t']<.06
        for R in [i*.3 for i in range(0,46)]:
            for A in range(0,360,12):
                p=(me[0]+R*math.sin(math.radians(A)),me[1]+R*math.cos(math.radians(A)))
                if math.hypot(*p)<1.1: continue
                if not any(hit(z,c,a,p) for z,c,a in cs): best=p;break
            if best: break
        pre.append((q,cs,start,best));me=best or me
        for z,c,a in cs:
            e=max(abs(c[0]),abs(c[1]))+(z.get('r') or 0) if z['shape'] in('circle','ring') else max(max(abs(u),abs(v)) for u,v in poly(z,c,a)) if z['shape'] in('line','cone') else 8
            ext=max(ext,min(e+.6,13))
        if best: ext=max(ext,min(max(abs(best[0]),abs(best[1]))+.8,14))
    for n,(q,cs,start,best) in enumerate(pre):
        x0=(410+n*(PW+8))*S;y0=(y+10)*S;w=PW*S
        im=Image.new('RGB',(w,w),PN);dd=ImageDraw.Draw(im);sc=w/2/ext
        P=lambda p:(w/2+p[0]*sc,w/2-p[1]*sc)
        ov=Image.new('L',(w,w),0);od=ImageDraw.Draw(ov)
        for z,c,a in cs:
            cx,cy=P(c)
            if z['shape']=='circle': r=z['r']*sc;od.ellipse((cx-r,cy-r,cx+r,cy+r),fill=255)
            elif z['shape']=='ring':
                r=z['r']*sc;t=Image.new('L',(w,w),0);td=ImageDraw.Draw(t);td.ellipse((cx-r,cy-r,cx+r,cy+r),fill=255);r=z.get('r0',0)*sc;td.ellipse((cx-r,cy-r,cx+r,cy+r),fill=0);ov.paste(255,(0,0),t)
            elif z['shape']=='wall':
                hw=z['width']/2;yb=4;ed=[-hw]
                for gp in sorted(z['gaps']): ed+=[gp-z['gap_w']/2,gp+z['gap_w']/2]
                ed.append(hw)
                for u,v in zip(ed[::2],ed[1::2]):
                    if v>u: od.rectangle((P((u,yb+.5))+P((v,yb-.5))),fill=255)
            else: od.polygon([P(p) for p in poly(z,c,a)],fill=255)
        im.paste(RED,(0,0),ov)
        from PIL import ImageFilter,ImageChops
        e=ImageChops.subtract(ov,ov.filter(ImageFilter.MinFilter(5)));im.paste(ED,(0,0),e)
        dd=ImageDraw.Draw(im)
        if best:
            a,b=P(start),P(best);D=math.hypot(b[0]-a[0],b[1]-a[1]);u=0
            while u<D: p=(a[0]+(b[0]-a[0])*u/D,a[1]+(b[1]-a[1])*u/D);dd.ellipse((p[0]-2.5,p[1]-2.5,p[0]+2.5,p[1]+2.5),fill=LB);u+=11
        bx,by=w/2,w/2;dd.polygon([(bx,by-17),(bx+13,by+13),(bx,by+6),(bx-13,by+13)],fill=W,outline=(0,0,0))
        if best: b=P(best);dd.ellipse((b[0]-10,b[1]-10,b[0]+10,b[1]+10),fill=BL,outline=(255,255,255),width=3)
        img.paste(im,(int(x0),int(y0)))
        ts=q[0][1]['t'];te=q[-1][1]['t'];lb=f"{ts:.1f}초" if te-ts<.06 else f"{ts:.1f}~{te:.1f}초"
        f=F(FR,14);d.text((x0+w/2-d.textlength(lb,font=f)/2,y0+w+2),lb,font=f,fill=GR)
    f=F(FR,13);d.text((L*S,(y+h-22)*S),f"그림 한 칸 {round(ext*2)}m",font=f,fill=(130,122,110))
def sheet(title,sub,items,out):
    H=178;top=100;img=Image.new('RGB',(1000*S,(top+H*len(items)+10)*S),BG);d=ImageDraw.Draw(img)
    d.text((24*S,20*S),title,font=F(FB,28),fill=W);d.text((24*S,64*S),sub,font=F(FR,15),fill=GR)
    y=top
    for mv,k,lab in items:
        d.line((24*S,y*S,976*S,y*S),fill=(58,52,45),width=2);card(img,d,y,H,mv,k,lab);y+=H
    img=img.resize((1500,img.height*3//4),Image.LANCZOS);img.save(out,quality=90);print(out,img.size)
if __name__=='__main__':
    SQ=g['boss']['seqs'];print({k:(type(v).__name__,(list(v)[:3] if hasattr(v,'__iter__') else v)) for k,v in SQ.items()});print(json.dumps(SQ['gatekeeper'],ensure_ascii=False)[:1500]);print(FR)
