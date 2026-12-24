CSS='''<meta charset=utf-8><style>@font-face{font-family:K;src:url(/tmp/w/g66/NotoSansKR-Regular.ttf);font-weight:400}@font-face{font-family:K;src:url(/tmp/w/g66/NotoSansKR-Bold.ttf);font-weight:700}
*{box-sizing:border-box;margin:0}body{font-family:K;background:#fbf9f4;color:#2b2520;padding:36px 40px;width:1500px;font-size:22px;line-height:1.45}h1{font-size:32px;margin-bottom:6px}.s{color:#6b6156;margin-bottom:26px}
.n{display:inline-block;width:34px;height:34px;border-radius:50%;background:#8a5a18;color:#fff;font-weight:700;text-align:center;line-height:34px;font-size:20px}</style>'''
steps=[('적을 처치','보통·정예·이름 있는 적·보스','무너진 광산의 뒤틀린 정예, 레벨 18'),('아이템 레벨','적 레벨. 이름 있는 적 +1, 보스 +2','18'),('부위','비어 있는 부위는 다섯 배','장갑'),('등급','깊이마다 다른 확률','각인된 장비'),('옵션 수','등급이 정한다. 각인된 장비는 셋이나 넷 (반반)','셋'),('옵션 뽑기','부위 표에서 하나씩. 뽑힌 옵션과 같은 묶음은 후보에서 빠진다','생명력 · 방어력 · 공격 속도'),('단계와 값','열린 단계 가운데 넷에서 뽑고, 그 안에서 값을 정한다','3단 · 3단 · 3단')]
h=CSS+'<h1>옵션이 정해지는 순서</h1><div class=s>적 하나가 장비 하나를 떨어뜨릴 때 위에서 아래로 한 번만 계산한다</div>'
h+='<style>.r{display:grid;grid-template-columns:60px 230px 640px 1fr;align-items:center;gap:18px;background:#fff;border:1.5px solid #cfc3ad;border-radius:10px;padding:13px 20px}.a{height:20px;margin-left:47px;width:4px;background:#b9a888}.e{background:#f4ead6;border-radius:8px;padding:8px 14px;color:#5d3d0f}.b{font-weight:700;font-size:24px}.f{display:grid;grid-template-columns:1fr 1fr 1fr;gap:16px;margin-top:28px}.f div{background:#efe9dd;border-radius:10px;padding:16px 20px;font-size:21px}.f b{display:block;font-size:23px;margin-bottom:4px}</style>'
h+='<div class=r style="background:none;border:0;padding:0 20px 8px;color:#6b6156"><i></i><span>단계</span><span>규칙</span><span>보기</span></div>'
for i,(a,b,c) in enumerate(steps):
    h+=(f'<div class=a></div>' if i else '')+f'<div class=r><span class=n>{i+1}</span><span class=b>{a}</span><span>{b}</span><span class=e>{c}</span></div>'
h+='<div class=f><div><b>후보가 모자라면</b>옵션을 덜 붙이고 멈춘다. 다른 부위의 옵션으로 채우지 않는다.</div><div><b>얻지 못한 룬이면</b>그 룬의 옵션은 처음부터 후보에 없다.</div><div><b>고대 유물이면</b>두 옵션은 정해져 있고 셋째만 6번에서 뽑는다.</div></div>'
open('g78.html','w').write(h)
# 79 화면
h=CSS+'''<h1>옵션이 보이는 두 화면</h1><div class=s>칸의 자리와 글을 정한 배치도. 색과 그림은 UI 기준서를 따른다</div><style>
.w{display:grid;grid-template-columns:560px 470px 1fr;gap:26px;align-items:start}.p{background:#26221e;color:#eae3d4;border-radius:8px;padding:22px 24px;position:relative;border:3px solid #6d5b3c}.p hr{border:0;border-top:1px solid #5b5043;margin:12px 0}.o{display:flex;justify-content:space-between;gap:12px;padding:4px 0}.d{color:#a89c88;font-size:18px}.t{color:#e7bd6b;font-weight:700}.u{color:#9fe08b}.v{color:#ff9384}.n{width:28px;height:28px;line-height:28px;font-size:17px;margin-right:8px;flex:none}.k{display:flex;margin-bottom:13px;font-size:20px;line-height:1.4}.cap{font-weight:700;margin-bottom:10px}.g{display:flex;align-items:center}</style>
<div class=w><div><div class=cap>장비 툴팁</div><div class=p><div class=t style="font-size:28px">마지막 불씨의 새벽날</div><div class=o><span class=d><span class=n>1</span>각인된 장비 · 대검</span><span class=d>아이템 레벨 100</span></div><hr>
<div class=o><span><span class=n>2</span>무기 공격력</span><b>+119%</b></div><div class=o><span style="padding-left:36px">불씨 소모 피해</span><b>+4%</b></div><hr>
<div class=o><span><span class=n>3</span>폭발의 룬 피해 증가</span><span><b>+15.3%</b> <span class=d>Ⅹ</span></span></div>
<div class=o><span style="padding-left:36px">다수 적 피해 증가</span><span><b>+26.2%</b> <span class=d>Ⅸ</span></span></div><div class=d style="padding-left:36px"><span class=n>4</span>주변 적이 일곱 이상일 때</div>
<div class=o><span style="padding-left:36px">불씨 소모 피해 증가</span><span><b>+7.7%</b> <span class=d>Ⅹ</span></span></div>
<div class=o><span style="padding-left:36px">불씨당 받는 피해 감소</span><span><b>+0.7%</b> <span class=d>Ⅷ</span></span></div><hr>
<div class=d><span class=n>5</span>바꿔 끼면</div><div class="o u"><span style="padding-left:36px">폭발의 룬 피해</span><b>+15.3%</b></div><div class="o v"><span style="padding-left:36px">피해 증가</span><b>−18%</b></div></div></div>
<div><div class=cap>능력치 창</div><div class=p style="font-size:21px"><div class=t>공격</div><div class=o><span>공격 속도</span><b>+9.1%</b></div><div class=o><span>치명타 확률</span><b>24.1%</b></div><div class=o><span><span class=n>6</span>치명타 피해</span><b>250% <span class=t>(최대)</span></b></div><hr><div class=t>룬</div><div class=o><span>폭발의 룬 피해</span><b>+26.8%</b></div><div class=o><span class=d>연쇄의 룬 피해</span><b class=d>없음</b></div><hr><div class=t>방어</div><div class=o><span>방어력</span><b>192</b></div><div class=d>레벨 100 적의 피해를 21.5% 막음</div><div class=o><span>받는 피해 감소</span><b>18.9%</b></div></div>
<div class=p style="margin-top:18px;font-size:20px"><div class=g><span class=n>7</span><b>치명타 피해</b></div><div class=d>바탕 160% + 장비 95%</div><div class=d>상한 250%. 넘은 5%는 적용되지 않음</div></div></div>
<div style="padding-top:42px">'''
for i,t in enumerate(['등급 이름과 아이템 레벨. 이름 글자의 색이 등급 색이다.','바탕 능력치. 선으로 옵션과 나눈다.','옵션은 이름, 값, 단계 순서. 이름만 읽어도 무엇이 커지는지 안다.','조건이 있는 옵션만 조건을 한 줄 덧붙인다.','지금 낀 장비와 견준 차이. 얻는 것은 초록, 잃는 것은 붉은 글.','상한에 닿으면 값 옆에 「(최대)」.','능력치에 마우스를 올리면 어디서 온 값인지와 버려지는 양을 보여 준다.'],1): h+=f'<div class=k><span class=n>{i}</span><span>{t}</span></div>'
open('g79.html','w').write(h+'</div></div>')
# 80 진행 예시
import math
def panel(t,sub,dmg,r,foes,note):
    s=f'<div class=q><div class=b>{t}</div><div class=s2>{sub}</div><svg viewBox="0 0 440 360" width="100%"><rect width=440 height=360 fill="#efe9dd" rx=8 /><circle cx=220 cy=180 r={r} fill="#e8a33d" fill-opacity=.28 stroke="#c47a14" stroke-width=3 />'
    s+='<circle cx=220 cy=180 r=24 fill="#7a4a12"/><text x=220 y=187 text-anchor=middle fill="#fff" font-size=19 font-family=K font-weight=700>처치</text>'
    k=0
    for x,y,hp in foes:
        hit=math.hypot(x,y)<=r; left=max(0,hp-dmg) if hit else hp; dead=left==0; k+=dead
        s+=f'<circle cx={220+x} cy={180+y} r=26 fill="{"#fff" if dead else "#4b5563"}" stroke="{"#b45309" if dead else "#2b3440"}" stroke-width=3 {"stroke-dasharray=6,5" if dead else ""} /><text x={220+x} y={187+y} text-anchor=middle fill="{"#b45309" if dead else "#fff"}" font-size=19 font-family=K font-weight=700>{"처치" if dead else round(left)}</text>'
    return s+f'</svg><div class=c>폭발 피해 {dmg:g} · 쓰러진 적 {k+1}마리</div><div class=s2>{note}</div></div>',k+1
F=[(-85,-45,250),(75,-70,300),(95,40,320),(-60,85,300),(-138,62,320),(150,-50,300)]
h=CSS+'<h1>폭발의 룬 옵션이 싸움을 바꾸는 순간</h1><div class=s>최대 생명력 400인 적 하나를 처치했을 때 처음 터지는 폭발. 원 안의 숫자는 남은 생명력. 폭발의 룬 3단(최대 생명력의 60%)</div><style>.x{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:26px}.q{background:#fff;border:1.5px solid #cfc3ad;border-radius:10px;padding:18px}.b{font-size:25px;font-weight:700}.s2{color:#5f564b;font-size:20px;min-height:58px}.c{font-weight:700;margin:10px 0 4px;color:#8a4b0a}</style><div class=x>'
for a in (('옵션 없음','400 × 60% = 240',240,125,F,'다친 적이 남아 한 번 더 때려야 한다'),('폭발의 룬 피해 +36%','400 × 60% × 1.36 = 326.4',326.4,125,F,'범위 안의 넷이 모두 쓰러지고, 저마다 다시 폭발한다(절반 세기)'),('폭발의 룬 범위 +25%','240 그대로, 반지름 4m에서 5m로',240,160,F,'더 멀리 닿지만 쓰러지지 않는다. 약한 적이 넓게 흩어진 곳에 맞는다')):
    p,k=panel(*a); h+=p; print(a[0],k)
open('g80.html','w').write(h+'</div>')
