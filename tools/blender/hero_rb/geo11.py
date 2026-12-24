# Rocketbox 머리 모양을 m1 쪽으로: V턱, 또렷한 턱끝, 광대, 콧대
import numpy as np, os
from mathutils import Vector
G=dict(JX=0.16,CH=0.009,CB=0.03,NB=0.004,EYE=1.08,NOSEX=0.9,EYEZ=1.0,EYEX=1.0,HV=0.0,HS=1.0,ESX=0.0,NOSEL=0.0,LIPS=1.0,LIPF=0.0,CHUP=0.0,SOCK=0.0,MZ=0.038,MW=1.0,LID=0.0,LIDX=0.0)
for kv in os.environ.get('GEO','').split(','):
    if '=' in kv: k,v=kv.split('='); G[k]=float(v)
MS=[o for o in (globals().get('new') or bpy.data.objects) if o.type=='MESH']; ez=None
for o in MS:
    me=o.data; mw=o.matrix_world
    V=np.array([mw@v.co for v in me.vertices]); uv=np.zeros((len(V),2))
    for l in me.loops: uv[l.vertex_index]=me.uv_layers[0].data[l.index].uv
    eye=(uv[:,0]>0.18)&(uv[:,0]<0.37)&(uv[:,1]<0.17)&(V[:,2]>V[:,2].max()-0.3)
    if eye.sum()>=20: E=V[eye]; ez=E[:,2].mean(); ey=E[:,1].mean(); print('EYES in',o.name)
ALL=np.concatenate([np.array([o.matrix_world@v.co for v in o.data.vertices]) for o in MS])
near=(np.abs(ALL[:,0])<0.01)&(np.abs(ALL[:,2]-(ez-0.04))<0.012); d=1 if (ALL[near,1].min()-ey)**2<(ALL[near,1].max()-ey)**2 and False else (1 if np.median(ALL[near,1])>ey else -1)
ny=ALL[near,1]; ny=ny[np.abs(ny-ey)<0.05]; d=1 if ny.mean()>ey else -1
for o in MS:
    me=o.data; mw=o.matrix_world; inv=mw.inverted(); V=np.array([mw@v.co for v in me.vertices])
    fr=np.clip(((V[:,1]-ey)*d+0.05)/0.04,0,1)   # 앞쪽일수록 1(귀 앞)
    z=V[:,2]; ax=np.abs(V[:,0])
    s=np.clip((ez-0.065-z)/0.07,0,1)**0.8*np.clip((ax-0.02)/0.05,0,1)*np.clip((z-(ez-0.17))/0.03,0,1)*fr
    V[:,0]*=1-G['JX']*s
    c=np.clip(1-ax/0.03,0,1)*np.clip((ez-0.10-z)/0.03,0,1)*np.clip((z-(ez-0.17))/0.02,0,1)*fr
    V[:,2]-=G['CH']*c; V[:,1]+=d*0.5*G['CH']*c
    cb=np.clip(1-np.abs(z-(ez-0.028))/0.02,0,1)*np.clip(1-np.abs(ax-0.05)/0.02,0,1)*fr
    V[:,0]*=1+G['CB']*cb
    nb=np.clip(1-ax/0.012,0,1)*np.clip(1-np.abs(z-(ez-0.012))/0.025,0,1)*fr
    V[:,1]+=d*G['NB']*nb
    for sx in (1,-1):   # 눈 둘레를 키움(눈꺼풀·눈알 같이)
        ec=E[np.sign(E[:,0])==sx].mean(0); r=np.linalg.norm((V-ec)*[1,0.6,1],axis=1); w=np.clip(1-r/0.03,0,1)**1.5*fr
        V[:,0]=ec[0]+(V[:,0]-ec[0])*(1+(G['EYE']*G['EYEX']-1)*w); V[:,2]=ec[2]+(V[:,2]-ec[2])*(1+(G['EYE']*G['EYEZ']-1)*w)
    nw=np.clip(1-ax/0.025,0,1)*np.clip(1-np.abs(z-(ez-0.04))/0.03,0,1)*fr; V[:,0]*=1-(1-G['NOSEX'])*nw
    # --- m1 비율 맞춤: 눈 사이 넓힘·코 짧게·입술 두껍게·턱끝 올림·눈두덩 깊게 ---
    mid=(ax<0.006)&(fr>0.5)
    if mid.sum()>10:
        prof=V[mid]
        sel=(prof[:,2]<ez-0.02)&(prof[:,2]>ez-0.075); nt=prof[sel][np.argmax(prof[sel][:,1]*d)] if sel.sum() else None
    else: nt=None
    if nt is not None:
        ntz=nt[2]; mz=ntz-G['MZ']   # 입 가운데(코끝 아래 약 3cm)
        if G['ESX']!=0:
            for sx in (1,-1):
                ec=E[np.sign(E[:,0])==sx].mean(0); r=np.linalg.norm((V-ec)*[1,1.4,1],axis=1); w=np.clip(1-r/0.04,0,1)**1.2*fr
                V[:,0]+=sx*G['ESX']*w
        if G['NOSEL']!=0:   # 코끝·콧방울을 위로(콧등은 그대로)
            w=np.clip(1-ax/0.03,0,1)*np.clip(1-np.abs(z-ntz)/0.022,0,1)*fr; V[:,2]+=G['NOSEL']*w
        if G['LIPS']!=1.0 or G['LIPF']!=0:
            w=np.clip(1-ax/0.032,0,1)**0.7*np.clip(1-np.abs(z-mz)/0.02,0,1)*fr
            V[:,2]=mz+(V[:,2]-mz)*(1+(G['LIPS']-1)*w); V[:,1]+=d*G['LIPF']*w
        if G['MW']!=1.0:
            w=np.clip(1-ax/0.04,0,1)**0.5*np.clip(1-np.abs(z-mz)/0.018,0,1)*fr; V[:,0]*=1+(G['MW']-1)*w
        if G['CHUP']!=0:
            w=np.clip((mz-0.012-z)/0.03,0,1)*np.clip(1-ax/0.05,0,1)*np.clip((z-(ez-0.17))/0.02,0,1)*fr; V[:,2]+=G['CHUP']*w
        if G['SOCK']!=0:   # 눈두덩·눈 안쪽 구석을 안으로(깊은 눈매), 눈썹뼈는 그대로
            for sx in (1,-1):
                ec=E[np.sign(E[:,0])==sx].mean(0); r=np.linalg.norm((V-ec)*[1,0,1.2],axis=1); w=np.clip(1-r/0.028,0,1)*fr
                V[:,1]-=d*G['SOCK']*w
        if G['LID']!=0 or G['LIDX']!=0:   # 윗눈꺼풀을 내려 홍채 위를 덮음(눈알은 그대로), 눈꼬리는 살짝 올림
            uv2=np.zeros((len(V),2))
            for l in me.loops: uv2[l.vertex_index]=me.uv_layers[0].data[l.index].uv
            ball=(uv2[:,0]>0.18)&(uv2[:,0]<0.37)&(uv2[:,1]<0.17)
            for sx in (1,-1):
                ec=E[np.sign(E[:,0])==sx].mean(0); dx=(V[:,0]-ec[0])*sx; dz=V[:,2]-ec[2]
                wx=np.clip(1-np.abs(dx)/0.019,0,1)**0.8
                wz=np.clip(dz/0.004,0,1)*np.clip(1-(dz-0.004)/0.012,0,1)
                w=wx*wz*fr*(~ball)
                V[:,2]-=G['LID']*w
                wo=np.clip((dx-0.004)/0.012,0,1)*np.clip(1-np.abs(dz)/0.012,0,1)*fr*(~ball)   # 눈꼬리 바깥
                V[:,2]+=G['LIDX']*wo
        print('PROF nose tip z',round(ntz,3),'mouth z',round(mz,3))
    if G['HV']>0 or G['HS']!=1.0:   # 머리카락 카드(opacity 재질)만: 정수리 쪽을 위로 세우고 부피를 키움
        hid=[i for i,m in enumerate(me.materials) if m and 'opacity' in m.name.lower()]
        hv=np.zeros(len(V),bool)
        for p_ in me.polygons:
            if p_.material_index in hid: hv[list(p_.vertices)]=True
        cH=np.array([0.0,ey-d*0.09,ez+0.02])
        up=np.clip((V[:,2]-(ez+0.025))/0.09,0,1)*hv
        V[hv]=cH+(V[hv]-cH)*G['HS']
        frt=np.clip(((V[:,1]-ey)*d+0.06)/0.06,0,1)
        V[:,2]+=G['HV']*up*(0.4+0.6*frt); V[:,1]-=d*G['HV']*0.5*up*frt
    for i,v in enumerate(me.vertices): v.co=inv@Vector(V[i])
    print('GEO',o.name,'ez',round(ez,3),'dir',d,'eyeverts',int(eye.sum()))
