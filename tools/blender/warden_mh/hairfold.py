# 메타휴먼 옆 넘김 앞머리(카드)를 이마 선에서 위·뒤로 접어 올려(m1처럼 넘긴 앞머리) + 한쪽으로 쓸기. args: in.blend out.blend k=v...
import bpy, sys, math, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]
P=dict(CY=-0.005,CZ=1.70,EH=27.0,K=1.0,BUL=0.012,XW=0.07,XF=0.03,SW=0.25,SIDE=1.0,LIFT=0.0,EXP=1.0)
for s in a[2:]: k,v=s.split('='); P[k]=float(v)
bpy.ops.wm.open_mainfile(filepath=src)
eh=math.radians(P['EH'])
for o in [o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('Hair')]:
    me=o.data; co=np.zeros(len(me.vertices)*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
    mw=np.array(o.matrix_world); W=co@mw[:3,:3].T+mw[:3,3]
    f=-(W[:,1]-P['CY']); u=W[:,2]-P['CZ']; r=np.hypot(f,u); e=np.arctan2(u,f)
    ax=np.abs(W[:,0]); wx=np.clip(1-(ax-P['XW'])/P['XF'],0,1)          # 가운데 앞만
    front=(f>0)
    de=np.clip(eh-e,0,None)*wx*front                                     # 이마 선 아래로 내려온 만큼
    e2=e+de*(1+P['K'])
    r2=r+P['BUL']*np.sqrt(np.clip(de/0.6,0,1))*1.0+P['LIFT']*wx*front*(np.clip((e-eh+0.6)/0.6,0,1)*np.clip((1.5-e)/0.8,0,1) if P.get('LW',0)==0 else np.clip((e2-eh-0.15)/0.4,0,1)*np.clip((1.9-e2)/0.6,0,1))
    W2=W.copy(); W2[:,1]=P['CY']-r2*np.cos(e2); W2[:,2]=P['CZ']+r2*np.sin(e2)
    W2[:,0]+=P['SIDE']*P['SW']*r2*np.clip(de,0,0.8)                    # 접힌 만큼 한쪽으로
    # 위쪽 부피(정수리 앞) 키우기
    Pv=np.linalg.inv(mw); co2=W2@Pv[:3,:3].T+Pv[:3,3]
    me.vertices.foreach_set('co',co2.ravel()); me.update()
    print(o.name,'folded',int((de>0.01).sum()))
bpy.ops.wm.save_as_mainfile(filepath=dst)
