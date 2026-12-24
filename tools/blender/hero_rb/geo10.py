# Rocketbox 머리 모양을 m1 쪽으로: V턱, 또렷한 턱끝, 광대, 콧대
import numpy as np, os
from mathutils import Vector
G=dict(JX=0.16,CH=0.009,CB=0.03,NB=0.004,EYE=1.08,NOSEX=0.9,EYEZ=1.0,EYEX=1.0,HV=0.0,HS=1.0)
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
