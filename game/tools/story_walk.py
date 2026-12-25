"""이야기가 멈추는 자리 찾기: 메인과 부탁을 순서를 뒤섞어 끝까지 가 본다(싸움·거리·말은 다 된다고 치고 조건만 본다).
  python3 tools/story_walk.py [판 수=6] [시드=0]
어느 순서로 해도 메인 일곱 막이 끝나고, 맡은 부탁이 끝나거나 사람과 함께 사라져야 한다. 화살표가 지금 손댈 수 없는 것을 가리킨 자리도 적는다.
규칙을 바꾸면(quests.gd _opener·_missed) 여기도 같이 고칠 것."""
import collections
import glob
import json
import os
import random
import sys

B = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', '')
Q=json.load(open(B+'quests.json')); S=json.load(open(B+'settlements.json')); N=json.load(open(B+'npcs.json'))['people']
sheets=json.load(open(B+'field.json'))
M={}
for f in glob.glob(B+'maps/*.json'):
    n=f.split('/')[-1][:-5]
    if n.startswith('test') or n in('field_01',): continue
    M[n]=json.load(open(f))
def ok(need,F,cls):          # npc_talk need
    for p in str(need or '').split('&'):
        if p=='': continue
        neg=p.startswith('!'); p=p[1:] if neg else p
        k,_,a=p.partition(':')
        if k=='flag': v=a in F
        elif k=='class': v=a==cls
        elif k=='freed': v=a in F
        elif k=='visited': v='visited:'+a in F
        elif k=='lit': v=sum(1 for x in F if x.startswith('lamp:'))>=int(a)
        elif k=='records': v=sum(1 for x in F if x.startswith('read:'))>=int(a)
        elif k=='read': v='read:'+a in F
        elif k in('met','first','again'): v=True; 
        else: v=False; bad.add(p)
        if k in('met','first','again'): 
            continue
        if v==neg: return False
    return True
bad=set()
def hap(key,F):              # world.happened
    for p in str(key or '').split('&'):
        if p=='': continue
        neg=p.startswith('!'); p=p[1:] if neg else p
        if (p in F)==neg: return False
    return True
def shown(d,F):
    return hap(d.get('after'),F) and not (d.get('until') and hap(d['until'],F))
# producers
acts=[]  # (kind,name,map,fn enabled,set facts)
people=collections.defaultdict(list); first={}
for n,m in M.items():
    for x in m['props']+m['markers']:
        for i in {x.get('id'),x.get('talk')}-{None}: first.setdefault((n,i),x)
    for x in m['props']:
        if x.get('talk') and x.get('m')=='npc': people[(n,x['talk'])].append(x)
    for x in m['markers']:
        t=x['type']
        if t=='interact':
            if x.get('vigil'): fl=S['vigils'][x['vigil']]['flag']
            elif x['what']=='cage':
                acts.append(('hand',x['id'],n,(lambda F,c,x=x: shown(x,F) and hap(x.get('need'),F)),[x['id'],n+'/'+x['id']]+([x['flag']] if x.get('flag') else []))); continue
            elif x.get('flag') and x['what'] not in('bell','horn'): fl=x['flag']
            else: continue
            acts.append(('hand',x['id'],n,(lambda F,c,x=x: shown(x,F) and hap(x.get('need'),F)),[fl]))
        elif t=='reward' and x.get('flag'):
            acts.append(('fight',x['id'],n,(lambda F,c,x=x: hap(x.get('need'),F)),[x['flag']]))
        elif t=='lamp' and not x.get('lit'):
            acts.append(('lamp',x['id'],n,(lambda F,c:True),['lamp:'+n+'/'+x['id']]))
        elif t=='record':
            acts.append(('read',x['id'],n,(lambda F,c:True),['read:'+n+'/'+x['id']]))
        elif t=='settle' : acts.append(('been',x['id'],n,(lambda F,c:True),['been:'+x['id']]))
    for z in m.get('zones',[]):
        h=z.get('hold')
        if h: acts.append(('hold',z['id'],n,(lambda F,c:True),[z['id']]+([h['flag']] if h.get('flag') else [])))
    for x in m['props']: pass
for (n,t),ps in people.items():
    for tp in N.get(t,{}).get('topics',[]):
        if tp.get('set'): acts.append(('topic',t,n,(lambda F,c,ps=ps,tp=tp: any(shown(p,F) for p in ps) and ok(tp.get('need'),F,c)),[tp['set']]))
    v=[x for x in N.get(t,{}).get('topics',[]) if x.get('vigil')]
main=set(Q['quests'])
for s,sc in Q['scenes'].items():
    k=(sc['map'],sc['at'])
    def en(F,c,sc=sc,k=k,s=s):
        if not ok(sc['need'],F,c): return False
        if sc['quest'] not in main and k in people and not any(shown(p,F) for p in people[k]): return False
        return True
    acts.append(('scene',s,sc['map'],en,['said:'+s]+([sc['set']] if sc.get('set') else [])))
FIX=True
def missed(s,F):
    return any(p.startswith('!flag:') and p[6:] in F for p in Q['scenes'][s]['need'].split('&'))
def step_ok(st,F):
    k=st['kind']
    if k=='scene' and FIX and 'said:'+st['scene'] not in F and missed(st['scene'],F):
        F.add('said:'+st['scene']); F.add(Q['scenes'][st['scene']].get('set','_')); return True
    return {'light':lambda:'lamp:%s/%s'%(st['map'],st['target']) in F,'flag':lambda:st.get('flag') in F,'scene':lambda:'said:'+st.get('scene','') in F,
     'happened':lambda:hap(st.get('key'),F),'reach':lambda:'visited:'+st['map'] in F,'read':lambda:'read:%s/%s'%(st['map'],st['target']) in F}[k]()
def reach(F):
    R={'ash_01'}; todo=['ash_01']
    while todo:
        a=todo.pop()
        for x in M[a]['markers']:
            if x['type'] in('exit','walk') and x['to'] in M and x['to'] not in R and hap(x.get('need'),F) and not(x.get('bar') and hap(x['bar'],F)):
                R.add(x['to']); todo.append(x['to'])
    return R
def opener(id,mp,F,c):
    for i in range(4):
        x=first.get((mp,id),{})
        if 'm' in x: break
        nx=''
        for k in (str(x.get('after',''))+'&'+str(x.get('need',''))).split('&'):
            if k=='' or k.startswith('!') or k in F or k==id: continue
            sc=Q['scenes'].get(k,{})
            if sc.get('map')==mp and ok(sc['need'],F,c): return sc['at']
            if (mp,k) in first: nx=k; break
        if not nx: break
        id=nx
    return id
def aim(st,F,c):
    key=str(st.get('key',str(st.get('done','')).replace('flag:','')))
    if '&' in key:
        for k in key.split('&'):
            if k not in F and (st['map'],k) in first: return opener(k,st['map'],F,c)
    return opener(st['target'],st['map'],F,c)
free=set()
OPEN={f.get('open') for f in Q['favors']}
FAVF={p.replace('flag:','') for f in Q['favors'] for st in f.get('steps',[]) for p in st['done'].split('&')}
def run(seed,mode,cls):
    rng=random.Random(seed); F=set(FREE0)|{'pro_woke'}
    qi=0; si=0; order=Q['order']; badaim={}
    allf=[f for f in Q['favors'] if f.get('steps')]
    pend=list(range(len(acts))); trail=[]
    while True:
        while qi<len(order):
            st=Q['quests'][order[qi]]['steps']
            if step_ok(st[si],F):
                si+=1; F.add('%s.%d'%(order[qi],si))
                if si>=len(st): F.add(order[qi]); qi+=1; si=0
                continue
            break
        for g,l in S['all'].items():
            if g not in F and all(x in F for x in l): F.add(g)
        R=reach(F)
        for r in R: F.add('visited:'+r)
        en=[i for i in pend if acts[i][2] in R and acts[i][3](F,cls) and not all(x in F for x in acts[i][4])]
        # aim checks
        def chk(tag,st,opened):
            if st['map'] not in R: 
                return
            a=aim(st,F,cls); here=[i for i in en if acts[i][2]==st['map']]
            good=any(acts[i][1]==a or (acts[i][0]=='scene' and Q['scenes'][acts[i][1]]['at']==a) or a in acts[i][4] for i in here)
            if not good: badaim.setdefault((tag,st['text'],a),len(trail))
        if qi<len(order):
            q=Q['quests'][order[qi]]; st=q['steps'][si]
            o=q.get('offer')
            if si==0 and o and 'said:'+o['scene'] not in F:
                if not any(acts[i][1]==o['scene'] for i in en): badaim.setdefault((order[qi],'OFFER',o['scene']),len(trail))
            else: chk(order[qi]+'.%d'%si,st,True)
        for f in allf:
            if f['flag'] in F or not ok(f.get('need'),F,cls): continue
            if f.get('open') and f['open'] not in F: continue
            for st in f['steps']:
                if not ok(st['done'],F,cls):
                    if st['map'] in R: chk(f['flag'],st,True)
                    break
        out=[]
        for i in [*S['solved'],*order,*[f['flag'] for f in Q['favors']]]:
            if i in F and 'later:'+i not in F: out.append(i)
        if not en and not out: break
        def w(i):
            k=acts[i][0]; sc=Q['scenes'].get(acts[i][1],{}) if k=='scene' else {}
            if mode=='favlate':
                fav=k=='scene' and sc['quest'] not in main and acts[i][1] not in OPEN or any(y in FAVF for y in acts[i][4])
                return fav*10+rng.random()
            if mode=='rand': return rng.random()
            if mode=='noscene': return (k=='scene')*10+rng.random()
            if mode=='scenefirst': return (k!='scene')*10+rng.random()
            if mode=='mainlast': return (k=='scene' and sc['quest'] in main)*10+rng.random()
            if mode=='favlast': return (k=='scene' and sc['quest'] not in main)*10+rng.random()
        if out and (not en or rng.random()<(0.02 if mode!='scenefirst' else .3)):
            for i in out: F.add('later:'+i)
            trail.append('CAMP'); continue
        i=min(en,key=w); F.update(acts[i][4]); trail.append('%s:%s@%s'%acts[i][:3]); 
    stuckf=[f['flag'] for f in allf if f['flag'] not in F and 'class:' not in str(f.get('need')) and ok(f.get('need'), F, cls) and (not f.get('open') or f['open'] in F)]
    return (order[qi],si) if qi<len(order) else None, stuckf, badaim, trail, F
# atoms used but never produced
used=collections.Counter(); made={y for a in acts for y in a[4]}|main|{'%s.%d'%(q,i+1) for q in main for i in range(len(Q['quests'][q]['steps']))}|set(S['all'])
def atoms(s,where,npc):
    for p in str(s or '').split('&'):
        p=p.lstrip('!')
        if npc:
            k,_,a=p.partition(':')
            if k not in('flag','freed'): continue
            p=a
        if p and p not in made and not(p.startswith('later:') ): used[p]+=1; WH[p]=where
WH={}
for n,m in M.items():
    for x in m['markers']+m['props']:
        for k in('after','until','need','bar'): atoms(x.get(k),n+'/'+str(x.get('id',x.get('talk'))),False)
for s,sc in Q['scenes'].items(): atoms(sc['need'],s,True)
FREE0=[]
for k in used:
    if k.startswith('settled:') or k.startswith('w_') or k in('fading_gone',): acts.append(('free',k,'ash_01',(lambda F,c:True),[k]))
if __name__ == '__main__':
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 6
    s0 = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    halt, far = {}, {}
    modes = ('rand', 'noscene', 'scenefirst', 'mainlast', 'favlast', 'favlate')
    for mode in modes:
        for seed in range(s0, s0 + n):
            c = ['berserker', 'hunter', 'mage'][seed % 3]
            st, left, b, t, F = run(seed, mode, c)
            for x in ([('메인', *st)] if st else []) + [('부탁', x) for x in left]:
                halt.setdefault(x, []).append((mode, seed))
            for k in b:
                far.setdefault(k, (mode, seed))
    print('판 %d개 · 멈춘 자리 %d' % (n * len(modes), len(halt)))
    for k, v in halt.items():
        print('  멈춤', k, len(v), v[0])
    print('화살표를 눈으로 볼 자리 %d' % len(far))
    for k, v in sorted(far.items(), key=str):
        print('  ', k, v)
    sys.exit(1 if halt else 0)
