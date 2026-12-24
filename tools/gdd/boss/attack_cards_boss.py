import sys;sys.path.insert(0,'/tmp/w/bc')
from cards import *
SQ=g['boss']['seqs'];NM={'lampkeeper':'마지막 등불지기 오르엔','gatekeeper':'묘역의 문지기','gatebearer':'교대 없는 문지기 드랄','morc':'갱도의 감독관 모르크','colossus':'공방의 파수 거상','rift_mother':'균열의 어미','crystal_predator':'결정 포식자'}
allm=[]
for b,nm in NM.items():
    seen={};its=[]
    for i,p in enumerate(SQ[b]['phases']):
        pc='처음부터' if i==0 else f"체력 {round(p['at']*100)}% 아래"
        ops=p.get('open');ops=[ops] if isinstance(ops,str) else (ops or [])
        for m in ops:
            m=m if isinstance(m,str) else m[0]
            if m not in seen: seen[m]=1;its.append((m,M[m],f"{pc} · 「{p['name']}」 · 단계를 여는 기술"))
        for slot in p['bar']:
            for c in slot:
                m=c[0] if isinstance(c,list) else c
                if m not in seen: seen[m]=1;its.append((m,M[m],f"{pc} · 「{p['name']}」"))
    allm+=its;n=len(its);k=math.ceil(n/7);per=math.ceil(n/k)
    print(b,n,[p.get('open') for p in SQ[b]['phases']],[m for m,_,_ in its if m not in dodge or not dodge[m]])
    for j in range(k):
        sheet(f"{nm}의 공격"+(f" ({j+1}/{k})" if k>1 else ''),'붉은 곳이 맞는 자리, 흰 화살촉은 보스(위쪽이 앞), 파란 점은 바로 옆 안전한 자리다. 보스는 칸 가운데 있다.',its[j*per:(j+1)*per],f'/tmp/w/bc/{b}_{j+1}.jpg')
print(len(allm))
