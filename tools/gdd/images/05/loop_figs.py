import re,base64
src=open('/tmp/w/g78/gen.py').read();exec(src.split("steps=[")[0])
# 78 다시: 빈 부위 배율
h=open('/tmp/w/g78/g78.html').read().replace('비어 있는 부위는 다섯 배','비어 있는 부위는 세 배');open('78.html','w').write(h)
# 81 고리
h=CSS+'''<h1>장비 하나가 지나는 길</h1><div class=s>처치에서 시작해 재료로 돌아오는 고리. 어느 갈림길로 가도 버려지는 것이 없다</div><style>
.g{position:relative;height:890px}.x{position:absolute;background:#fff;border:1.5px solid #cfc3ad;border-radius:10px;padding:14px 18px;width:300px;min-height:112px}.x b{display:block;font-size:24px;margin-bottom:2px}.x span{font-size:19px;color:#5f564b;line-height:1.4;display:block}
.y{background:#f4ead6;border-color:#c79a4c}.d{background:#efe9dd}svg{position:absolute;left:0;top:0}.l{position:absolute;font-size:19px;color:#8a4b0a;font-weight:700;background:#fbf9f4;padding:0 6px}</style><div class=g>
<svg width=1420 height=890><defs><marker id=m viewBox="0 0 10 10" refX=9 refY=5 markerWidth=7 markerHeight=7 orient=auto><path d="M0 0L10 5L0 10z" fill="#8a5a18"/></marker></defs><g fill=none stroke="#8a5a18" stroke-width=3 marker-end="url(#m)">
<path d="M300 60H368"/><path d="M670 60H738"/><path d="M890 112V168"/><path d="M790 112V142H520V168"/><path d="M370 228H302"/>
<path d="M890 290V368"/><path d="M740 428H672"/><path d="M1040 428H1118"/><path d="M890 490V568"/><path d="M1270 490V568"/>
<path d="M740 640H672"/><path d="M370 640H302"/><path d="M520 580V492"/><path d="M1270 690V800H672"/><path d="M890 690V800"/><path d="M370 810H150V692"/></g></svg>'''
def bx(x,y,t,s,c=''): return f'<div class="x {c}" style="left:{x}px;top:{y}px"><b>{t}</b><span>{s}</span></div>'
h+=bx(0,0,'적을 처치','적의 종류와 깊이가 확률을 정한다')+bx(370,0,'떨어질까','보통 6%, 정예 35%에 한 마리 비율. 이름 있는 적과 보스는 반드시')+bx(740,0,'등급','빈 것 / 룬 스민 / 각인된 / 고대 유물')
h+=bx(740,170,'이름표가 뜬다','빛기둥과 소리로 등급을 안다')+bx(370,170,'빈 것','이름표 없이 빛 조각 1개','d')+bx(0,170,'빛 조각','짐 칸을 쓰지 않는다'.replace('짐','소지품'),'y')
h+=bx(740,370,'견주기','끼면 얻는 것과 잃는 것')+bx(370,370,'끼기','스킬 모양이나 처치 속도가 달라진다','y')+bx(1120,370,'필요 없음','다른 직업 것, 약한 것','d')
h+=bx(740,570,'옵션 하나만 아쉽다','해독가에게 다시 새기기. 룬 먼지 15 / 35 / 80')+bx(370,580,'빛 붓기','언제나 성공. +5, +10, +15에서 옵션 하나가 한 단계 오른다','y')+bx(0,570,'재료','빛 조각과 룬 먼지 둘뿐','y')
h+=bx(1120,570,'같은 등급이 셋','모으면 한 등급 위 하나. 각인된 셋이면 고대 유물')
h+=bx(370,770,'부수기','빛 조각과 룬 먼지. 부었던 빛 조각의 절반도 돌아온다','d')
h+='<div class=l style="left:900px;top:126px">룬 스민 이상</div><div class=l style="left:600px;top:128px">빈 것</div><div class=l style="left:1046px;top:392px">아니다</div><div class=l style="left:672px;top:392px">좋다</div><div class=l style="left:900px;top:515px">조금 아쉽다</div><div class=l style="left:1282px;top:515px">셋이 모이면</div><div class=l style="left:960px;top:770px">남는 것은 모두</div></div>'
# 화살표 정리: 다시 새기기 → 끼기
h=h.replace('<path d="M740 640H672"/>','<path d="M740 610H700V470H672"/>').replace('<path d="M370 640H302"/>','<path d="M300 640H368"/>').replace('<path d="M890 690V800"/>','').replace('<path d="M1270 690V800H672"/>','<path d="M1403 490V820H672"/>')
open('81.html','w').write(h)
# 82 갈아 끼우기
def bar(y,lab,base,add,note,col='#8a5a18'):
    k=1.0*13
    return f'<div class=b1><div class=lb>{lab}</div><div class=tr><i style="width:{base*k}px;background:#b9a888"></i><i style="width:{add*k}px;background:#e09a2b"></i><b>{base+add:.1f}%</b></div><div class=nt>{note}</div></div>'
h=CSS+'<h1>키운 대검을 새 대검으로 바꾸는 예시</h1><div class=s>무기 공격력. 회색은 주웠을 때의 바탕, 주황은 빛을 부어 늘어난 만큼</div><style>.b1{display:grid;grid-template-columns:330px 830px 1fr;align-items:center;gap:20px;background:#fff;border:1.5px solid #cfc3ad;border-radius:10px;padding:16px 20px;margin-bottom:14px}.lb{font-weight:700;font-size:23px}.tr{display:flex;align-items:center}.tr i{height:44px;display:block}.tr b{margin-left:14px;font-size:26px}.nt{font-size:19px;color:#5f564b}.m{display:grid;grid-template-columns:1fr 60px 1fr 60px 1fr;align-items:center;margin:26px 0;text-align:center}.m div{background:#f4ead6;border:1.5px solid #c79a4c;border-radius:10px;padding:16px;font-size:20px}.m div b{display:block;font-size:30px;color:#8a4b0a}.m span{font-size:34px;color:#8a5a18}</style>'
h+=bar(0,'1. 레벨 20 대검 +10',34.0,13.6,'빛 조각 660개를 부음')+bar(0,'2. 레벨 31 대검을 주움',47.2,0,'그대로 끼면 0.4%p 낮음')
h+='<div class=m><div>옛 대검을 부순다<b>빛 조각 338</b>등급 8 + 부은 660의 절반 330</div><span>▶</span><div>새 대검에 붓는다<b>빛 조각 336</b>12 × (1 + 2 + … + 7)</div><span>▶</span><div>남는다<b>빛 조각 2</b>룬 먼지 10도 함께</div></div>'
h+=bar(0,'3. 레벨 31 대검 +7',47.2,13.216,'옛 대검보다 12.8%p 높음')
open('82.html','w').write(h)
# 83 소지품 창(게임 화면)
im=base64.b64encode(open('/mnt/project-files/g1-shots/창-다시-12-24/소지품-6차-게임화면.png','rb').read()).decode()
P=[(1037,95,'장비 칸 열둘. 가운데 아래 숨등은 따로 센다. 칸 바탕의 색이 등급이다.'),(1190,276,'보조 칸. 양손 무기를 끼면 잠긴다.'),(1395,160,'공격력과 능력치 요약. 이름에 마우스를 올리면 어디서 온 값인지 나온다.'),(1330,395,'등불에 켠 룬과 장비 옵션에 가장 많은 룬.'),(1232,482,'부위로 거르기.'),(1440,482,'정렬과 분해. 잠근 장비는 분해에서 빠진다.'),(1270,595,'소지품 60칸. 테의 색이 등급이고, 새로 주운 것에 표시가 붙는다.'),(1290,714,'가진 빛 조각과 남은 칸.')]
x0,y0,w,hh=965,20,615,745;S=1.33
h=CSS+f'<h1>소지품 창</h1><div class=s>g1.3.559의 게임 화면. 번호는 이 절의 규칙과 이어진다</div><style>.a{{display:grid;grid-template-columns:{int(w*S)}px 1fr;gap:34px}}.v{{position:relative;width:{int(w*S)}px;height:{int(hh*S)}px;overflow:hidden;border-radius:8px}}.v img{{position:absolute;left:{-x0*S}px;top:{-y0*S}px;width:{1600*S}px}}.v .n{{position:absolute;margin:-17px 0 0 -17px;box-shadow:0 0 0 3px #fff}}.k{{display:flex;gap:14px;margin-bottom:20px}}.k .n{{flex:none}}</style><div class=a><div class=v><img src="data:image/png;base64,{im}">'
for i,(x,y,t) in enumerate(P,1): h+=f'<span class=n style="left:{(x-x0)*S}px;top:{(y-y0)*S}px">{i}</span>'
h+='</div><div>'+''.join(f'<div class=k><span class=n>{i}</span><span>{t}</span></div>' for i,(x,y,t) in enumerate(P,1))+'</div></div>'
open('83.html','w').write(h)
