"""맹세 열두 개 문양(12-23) — 둥근 인장 테 + 속 문양. 512 흑백 마스크. python oath_glyphs.py <out폴더>"""
import sys
from PIL import ImageFilter
from glyphs import new, L, O, A, P, dia, C
R={}
def g(f): R[f.__name__]=f; return f
def seal(d): O(d,200,12); 
@g
def might(d): seal(d); L(d,[(170,170),(342,342)],18); L(d,[(342,170),(170,342)],18); L(d,[(150,200),(200,150)],12); L(d,[(362,200),(312,150)],12)
@g
def life(d): seal(d); L(d,[(C,130),(C-90,290),(C-60,350),(C,375),(C+60,350),(C+90,290),(C,130)],16)
@g
def guard(d): seal(d); L(d,[(C-100,150),(C+100,150),(C+100,260),(C,380),(C-100,260),(C-100,150)],16); L(d,[(C,170),(C,340)],12)
@g
def mend(d): seal(d); pts=[P(8+i*2.6,i*11) for i in range(0,55)]; L(d,pts,14)
@g
def gale(d): seal(d); [L(d,[(150,y),(330,y-30),(370,y)],14) for y in (190,260,330)]
@g
def time(d): seal(d); L(d,[(170,140),(342,140),(C,C),(342,372),(170,372),(C,C),(170,140)],16)
@g
def edge(d): seal(d); L(d,[(C,110),(C+40,C),(C,400),(C-40,C),(C,110)],16); L(d,[(C-90,C+40),(C+90,C+40)],12)
@g
def wisdom(d): seal(d); A(d,130,200,340,14,(C,C+60)); A(d,130,20,160,14,(C,C-60)); O(d,34,14)
@g
def kindle(d): seal(d); L(d,[(C,380),(C-70,280),(C,120),(C+70,280),(C,380)],16); dia(d,(C,300),34,10)
@g
def hero(d): seal(d); [L(d,[P(40,a+45),P(170,a),P(40,a-45)],14) for a in (-90,0,90,180)]
@g
def alchemy(d): seal(d); L(d,[(C-30,120),(C-30,220),(C-110,370),(C+110,370),(C+30,220),(C+30,120)],16); L(d,[(C-60,120),(C+60,120)],12); L(d,[(C-80,310),(C+80,310)],10)
@g
def greed(d): seal(d); O(d,70,16,(C,C+30)); L(d,[(C-70,C-110),(C,C-40),(C+70,C-110)],14); L(d,[(C,C+100),(C,C+170)],12)
if __name__=='__main__':
    out=sys.argv[1]
    for n,f in R.items():
        im,d=new(); f(d); im.filter(ImageFilter.GaussianBlur(6)).save(f'{out}/og_{n}.png')
    print(list(R))
