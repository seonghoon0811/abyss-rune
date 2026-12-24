# 잘게 나눈 RB 머리에서 눈꺼풀 주름·입술 면·코 밑 다듬기(geo11 다음). 환경 SC="FOLD=..,LIPV=..,NSM=.."
import numpy as np, os
from mathutils import Vector
S=dict(FOLD=0.0015,LIPV=0.002,NSM=6,LINE=0.0008)
for kv in os.environ.get('SC','').split(','):
    if '=' in kv: k_,v_=kv.split('='); S[k_]=float(v_)
for o in MS:
    me=o.data; mw=o.matrix_world; inv=mw.inverted(); V=np.array([mw@v.co for v in me.vertices])
    fr=np.clip(((V[:,1]-ey)*d+0.05)/0.04,0,1); z=V[:,2]; ax=np.abs(V[:,0])
    uv2=np.zeros((len(V),2))
    for l in me.loops: uv2[l.vertex_index]=me.uv_layers[0].data[l.index].uv
    ball=(uv2[:,0]>0.18)&(uv2[:,0]<0.37)&(uv2[:,1]<0.17)
    for sx in (1,-1):   # 쌍꺼풀: 눈 위 7~11mm 띠를 안으로, 3~7mm(눈꺼풀)는 밖으로
        ec=E[np.sign(E[:,0])==sx].mean(0); dx=np.abs(V[:,0]-ec[0]); dz=z-ec[2]
        wx=np.clip(1-dx/0.018,0,1)**0.7*fr*(~ball)
        crease=np.exp(-((dz-0.0085)/0.0018)**2); lid=np.exp(-((dz-0.0045)/0.0018)**2)
        V[:,1]-=d*S['FOLD']*crease*wx; V[:,1]+=d*S['FOLD']*0.6*lid*wx
    if nt is not None:
        mz_=ntz-G['MZ']
        wx=np.exp(-(V[:,0]/0.016)**2)*fr
        up=np.exp(-((z-(mz_+0.0055))/0.0035)**2); lo=np.exp(-((z-(mz_-0.0065))/0.0042)**2); ln=np.exp(-((z-mz_)/0.0012)**2)
        V[:,1]+=d*S['LIPV']*(up*0.8+lo)*wx; V[:,1]-=d*S['LINE']*ln*wx
        # 코 밑·콧방울 각 다듬기: 이웃 평균(라플라스) 몇 번
        nb=[[] for _ in range(len(V))]
        for e in me.edges: a,b=e.vertices; nb[a].append(b); nb[b].append(a)
        reg=np.where((np.abs(z-(ntz-0.008))<0.016)&(ax<0.028)&(fr>0.5))[0]
        for _ in range(int(S['NSM'])):
            Vn=V.copy()
            for i in reg:
                if nb[i]: Vn[i]=V[i]*0.5+V[nb[i]].mean(0)*0.5
            V=Vn
    for i,v in enumerate(me.vertices): v.co=inv@Vector(V[i])
    print('SCULPT',o.name,len(V))
