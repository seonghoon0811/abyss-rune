"""메뉴 룬 문양 12개 — 512 흑백 마스크(흰 = 새긴 홈)."""
import math, sys
from PIL import Image, ImageDraw, ImageFilter
S=512; C=S//2
def new(): im=Image.new('L',(S,S),0); return im, ImageDraw.Draw(im)
def L(d,pts,w=18): d.line(pts,fill=255,width=w,joint='curve')
def O(d,r,w=16,c=(C,C)): d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],outline=255,width=w)
def A(d,r,a0,a1,w=16,c=(C,C)): d.arc([c[0]-r,c[1]-r,c[0]+r,c[1]+r],a0,a1,fill=255,width=w)
def P(r,a,c=(C,C)): a=math.radians(a); return (c[0]+r*math.cos(a), c[1]+r*math.sin(a))
def dia(d,c,r,w=12): L(d,[(c[0],c[1]-r),(c[0]+r*.6,c[1]),(c[0],c[1]+r),(c[0]-r*.6,c[1]),(c[0],c[1]-r)],w)
G={}
def g(f): G[f.__name__]=f; return f
@g
def char_info(d):  # 서 있는 이 + 둘레 고리
    O(d,150,14); L(d,[(C,150),(C,380)],20); O(d,30,16,(C,118)); L(d,[(C-80,250),(C,210),(C+80,250)],16); L(d,[(C-60,420),(C,380),(C+60,420)],16)
@g
def gear(d):  # 곧은 칼 + 코등이
    L(d,[(C-28,150),(C,440),(C+28,150)],14); L(d,[(C,170),(C,390)],8); L(d,[(C-100,150),(C-40,130),(C+40,130),(C+100,150)],16); L(d,[(C,130),(C,80)],16); dia(d,(C,62),26,10)
@g
def skill(d):  # 세 갈래 불꽃
    L(d,[(C,420),(C,110)],20); L(d,[(C,330),(C-110,170),(C-90,90)],16); L(d,[(C,330),(C+110,170),(C+90,90)],16); A(d,70,200,340,14,(C,420))
@g
def lantern(d):  # 등불: 마름모 속 불
    dia(d,(C,C+10),190,16); L(d,[(C,70),(C,120)],14); L(d,[(C,C+90),(C-40,C+10),(C,C-80),(C+40,C+10),(C,C+90)],14); O(d,18,12,(C,C+20))
@g
def oath(d):  # 맹세: 엇갈린 두 줄 + 고리
    L(d,[(130,130),(380,380)],18); L(d,[(380,130),(130,380)],18); O(d,70,16); L(d,[(C,60),(C,120)],14); L(d,[(C,390),(C,450)],14)
@g
def worldmap(d):  # 나침 별
    O(d,70,16)
    for a in (0,90,180,270): L(d,[P(70,a),P(210,a)],16)
    for a in (45,135,225,315): L(d,[P(90,a),P(140,a)],12)
    dia(d,(C,C),40,10)
@g
def quest(d):  # 굽은 길과 끝 표
    L(d,[(140,420),(170,330),(320,300),(340,200),(250,130)],16); dia(d,(250,110),40,12); O(d,18,12,(140,430))
@g
def record(d):  # 기록: 겹친 판과 눈
    for y in (170,250,330): L(d,[(150,y),(362,y)],14)
    A(d,110,200,340,14,(C,300)); A(d,110,20,160,14,(C,200)); O(d,22,12,(C,250)); L(d,[(C,80),(C,130)],14); L(d,[(C,380),(C,440)],14)
@g
def depth(d):  # 대심연 깊이: 내려가는 겹꺾쇠
    for i,y in enumerate((130,220,310)): L(d,[(C-130+i*25,y),(C,y+70),(C+130-i*25,y)],16)
    dia(d,(C,440),30,12)
@g
def foes(d):  # 적: 뿔 달린 얼굴
    A(d,120,20,160,16,(C,250)); L(d,[(C-110,220),(C-160,100)],16); L(d,[(C+110,220),(C+160,100)],16); L(d,[(C-50,250),(C-20,270)],14); L(d,[(C+50,250),(C+20,270)],14); L(d,[(C,330),(C,410)],14)
@g
def relic(d):  # 유물: 깎은 보석
    L(d,[(C,90),(C+140,200),(C,420),(C-140,200),(C,90)],16); L(d,[(C-140,200),(C+140,200)],12); L(d,[(C-60,200),(C,90),(C+60,200),(C,420),(C-60,200)],10)
@g
def rubbing(d):  # 탁본: 네모 판 속 소용돌이
    L(d,[(130,130),(382,130),(382,382),(130,382),(130,130)],14)
    pts=[P(10+i*2.1, i*9) for i in range(0,60)]; L(d,pts,12)
def make(name,out):
    im,d=new(); G[name](d); im=im.filter(ImageFilter.GaussianBlur(6)); im.save(out)
if __name__=='__main__':
    for n in G: make(n,f'game/tools/ui/menu_rune/out/g_{n}.png')
    print(list(G))
