"""보스·네임드 기술 하나하나를 「예고를 보고 RT초 뒤 걷기 시작하는 사람」이 걸어서 피하는가. 시간·모양은 enemy.gd _tick_move/_order, world.gd order_hits·wall_hits 그대로.
셈하지 않는 것: 벽·지형, 다른 적의 공격이 겹치는 것, 싸우느라 묶인 시간(그만큼 늦게 알아챈 것으로 봄).
쓰는 법(저장소 game/ 에서): python3 tools/balance/dodge.py [balance.json] [걷는 m/s=6.2] [기술,기술…] [늦은 초,초…=0.4,0.5]   (numpy·scipy)"""
import json,math,sys
import numpy as np
from scipy.ndimage import distance_transform_edt
B=json.load(open(sys.argv[1] if len(sys.argv)>1 else 'data/balance.json'))
bo=B['boss']; NM=B.get('named',{}).get('moves',{}); G=0.15; R=15.0; n=int(2*R/G)+1
ax=np.linspace(-R,R,n); X,Y=np.meshgrid(ax,ax,indexing='ij'); PR=0.4; DT=0.05
def hits(o,x,y,pad=0.0):
    pr=PR+pad; dx=x-o['c'][0]; dy=y-o['c'][1]; l=np.hypot(dx,dy); s=o['shape']
    if s=='ring': return (l<=o['r']+pr)&(l>=o['r0']-pr)
    if s=='cone':
        a=np.arctan2(dy,dx)-o['a']; a=np.abs((a+np.pi)%(2*np.pi)-np.pi)
        return (l-pr<=o['len'])&((l<.3)|(a<=math.radians(o['ang'])/2+np.arctan2(pr,l)))
    if s=='line':
        u=np.clip(dx*math.cos(o['a'])+dy*math.sin(o['a']),0,o['len'])
        return np.hypot(dx-u*math.cos(o['a']),dy-u*math.sin(o['a']))<=o['w']/2+pr
    return l<=o['r']+pr
def wall_hits(o,d,x,y,pad=0.0):
    """앞면이 d-DT*속력 → d로 가는 동안 닿는 자리(world.gd wall_hits)"""
    dx=x-o['c'][0]; dy=y-o['c'][1]; u=dx*math.cos(o['a'])+dy*math.sin(o['a']); s=-dx*math.sin(o['a'])+dy*math.cos(o['a'])
    h=o['thick']/2+PR+pad; bad=(u>=d-o['speed']*DT-h)&(u<=d+h)&(np.abs(s)<=o['w']/2+PR+pad)
    for g in o['gaps']: bad&=np.abs(s-g)>o['gap_w']/2-pad
    return bad
def struck(o,h,x,y,pad=0.0): return wall_hits(o,(h-o['h'][0])*o['speed'],x,y,pad) if o['shape']=='wall' else hits(o,x,y,pad)
def run(m,d,rt,spd,tempo,minlead,seed=0,start=0.0,dash=False):
    rng=np.random.default_rng(seed)
    p=np.array([d,0.0]); boss=np.zeros(2); face=0.0
    S=sorted(range(len(m['strikes'])),key=lambda i:0); st=m['strikes']
    lead=[max(s.get('lead',.4),minlead) for s in st]
    sent=0; live=[]; last=p.copy(); T=0.0; end=(max(s['t']+s.get('linger',0)+s.get('fuse',0)+(s['length']/s['speed'] if s['shape']=='wall' else 0) for s in st)+.1)*tempo
    hit=set(); leap=None; vis=None; acts=[a for a in m.get('acts',[]) if a['do']=='blink']; path=None; need=0
    while T<=end:
        t=T/tempo
        lp=m.get('leap')
        if lp and leap is None and t>=lp.get('lock',.4):
            v=p-boss; L=np.hypot(*v); leap=p.copy() if L<=lp['max'] else boss+v/L*lp['max']
        if acts and t>=acts[0]['t']:
            a=acts.pop(0); v=p-boss; L=max(np.hypot(*v),1e-6)
            boss=p+v/L*a.get('dist',2.0) if a.get('to')=='behind' else p-v/L*a.get('dist',2.0); q=p-boss; face=math.atan2(q[1],q[0])
        for lg in m.get('lunges',[]):
            if lg[0]<t<=lg[1]: boss=boss+np.array([math.cos(face),math.sin(face)])*lg[2]*DT/tempo/(lg[1]-lg[0])
        frozen=any(s['t']-lead[i]<=t<=s['t']+.1 for i,s in enumerate(st)) or leap is not None
        if not frozen:
            q=p-boss; w=math.atan2(q[1],q[0]); dd=(w-face+math.pi)%(2*math.pi)-math.pi; k=m.get('turn',5)*DT; face+=max(-k,min(k,dd))
        while sent<len(st) and t>=st[sent]['t']-lead[sent]:
            s=st[sent]; a=face+math.radians(s.get('ang',0)); u=np.array([math.cos(a),math.sin(a)]); on=s.get('on','self')
            c={'player':p+u*s.get('at',0),'leap':leap if leap is not None else p,'prev':last}.get(on, boss+u*s.get('at',0))
            c=np.array(c,float)
            if on=='self': c=c+np.array([-math.sin(a),math.cos(a)])*s.get('side',0)
            if s.get('scatter'): 
                q=rng.uniform(-math.pi,math.pi); c=c+np.array([math.cos(q),math.sin(q)])*rng.uniform(0,s['scatter'])
            last=c
            h=[T+(lead[sent]+s.get('fuse',0))*tempo]
            if s.get('linger'):
                k=h[0]; e=h[0]+s['linger']; tk=max(s.get('tick',.5),.2)
                while k+tk<=e+1e-6: k+=tk; h.append(k)
            if s['shape']=='wall': h=list(np.arange(h[0],h[0]+s['length']/(s['speed']/tempo),DT))
            live.append(dict(thick=s.get('thick',.8),speed=s.get('speed',6.5)/tempo,gaps=s.get('gaps',[]),gap_w=s.get('gap_w',2.4),shape=s['shape'],c=c,a=a,r=s.get('r',2.5),r0=s.get('r0',0),len=s.get('length',4),w=s.get('width',2),ang=s.get('angle',120),seen=T+rt,h=h,i=sent)); sent+=1
        # 판정
        for o in live:
            for h in o['h']:
                if T-DT/2<=h<T+DT/2 and struck(o,h,p[0],p[1]): hit.add(o['i'])
        # 아는 것만 보고 길 짜기(뒤에서부터 안전한 자리 줄이기)
        known=[o for o in live if o['seen']<=T+1e-6]
        ev={}
        for o in known:
            for h in o['h']:
                k=round((h-T)/DT)
                if k>=1: ev.setdefault(k,[]).append((o,h))
        key=(len(known),)
        if ev:
            if key!=vis:
                vis=key; K=max(ev); safe=np.ones((n,n),bool); lay={}
                for k in range(K,0,-1):
                    for o,h in ev.get(k,[]): safe&=~struck(o,h,X,Y,.05)
                    lay[k]=(safe,)
                    safe=distance_transform_edt(~safe,sampling=G)<=spd*DT+1e-9 if k%1==0 else safe
                path=(round(T/DT),lay)
            k=round(T/DT)-path[0]+1; L=path[1].get(k)
            if L is not None and L[0].any():
                s=L[0]; dist=np.hypot(X-p[0],Y-p[1]); dist=np.where(s,dist,1e9); j=np.unravel_index(dist.argmin(),dist.shape)
                v=np.array([X[j],Y[j]])-p; q=np.hypot(*v); p=p+(v if q<=spd*DT*1.02 else v/q*spd*DT)
        else: vis=key
        T+=DT
    return hit
def name_cfg(m): return 'named' if m in ('lash3','smash_s','charge_s') or m in NM else 'boss'
if __name__=='__main__':
    spd=float(sys.argv[2]) if len(sys.argv)>2 else 6.2
    out={}
    from multiprocessing import Pool
    jobs=[]; only=sys.argv[3].split(',') if len(sys.argv)>3 and sys.argv[3]!='all' else None; RTS=[float(x) for x in sys.argv[4].split(',')] if len(sys.argv)>4 else (0.4,0.5)
    for id,m in list(bo['moves'].items())+list(NM.items()):
        if only and id not in only or not m['strikes']: continue   # 때리지 않는 기술(울음 등)은 뺀다
        c=bo['named_cfg'] if name_cfg(id)=='named' else bo['boss_cfg']; ph=c['phase2_tempo'] if name_cfg(id)=='boss' else 1
        jobs.append((id,m,c,ph))
    def one(j):
        id,m,c,ph=j; lo,hi=m['range']; lo=max(lo,1.3); hi=min(hi,9); ds=[lo+(hi-lo)*k/4 for k in range(5)]; res={}
        for rt in RTS:
            tot=0;bad=0;w=0
            for tm in (c['tempo'],c['tempo']*ph):
                for d in ds:
                    for sd in range(3 if any('scatter' in s for s in m['strikes']) else 1):
                        h=run(m,d,rt,spd,tm,c['min_lead'],sd); tot+=1; bad+=bool(h); w=max(w,len(h))
            res[rt]=(bad,tot,w)
        return id,m['name'],res
    with Pool(4) as p:
        for id,nm,r in p.imap(one,jobs,1): print(f"{id:15s}{nm:12s}"+"  ".join(f"{rt}s: {b}/{t} (최대 {w}대)" for rt,(b,t,w) in r.items()),flush=True)
