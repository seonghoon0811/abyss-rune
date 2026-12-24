import sys;sys.path.insert(0,'/tmp/w/bc')
from cards import *
FO=g['named']['foes'];AN={'beast_ear':'외귀','beast_crow':'검은 깃 어미','beast_barq':'흰 이빨 바르크','beast_reed':'갈대 밑에 엎드린 것','beast_cliff':'벼랑을 타는 뿔','beast_den':'굴에서 나온 어미','beast_cinder':'재를 핥는 것','beast_salt':'소금에 전 이마'}
for b,nm in AN.items():
    f=FO[b];ph=f['seq']['phases'];p1=[c[0] for s in ph[0]['bar'] for c in s];its=[]
    op=[p.get('open') for p in ph[1:]]
    for m in f['moves']:
        lab='처음부터' if m in p1 else f"체력 {round(ph[1]['at']*100)}% 아래"
        if m in op: lab+=' · 절반에서 다시 여는 기술'
        its.append((m,N[m],lab))
        if m not in dodge: print('!!',m)
    print(b,[p['at'] for p in ph],[len(p['bar']) for p in ph],ph[0].get('gap',f['seq'].get('gap')),[p.get('gap') for p in ph[1:]])
    sheet(f"{nm}의 공격",'붉은 곳이 맞는 자리, 흰 화살촉은 짐승(위쪽이 앞), 파란 점은 바로 옆 안전한 자리다.',its,f'/tmp/w/bc/{b}.jpg')
for k,f in FO.items():
    if not k.startswith(('abbey','bw_')): print(k,f.get('tier'),[p['at'] for p in f.get('seq',{}).get('phases',[])])
