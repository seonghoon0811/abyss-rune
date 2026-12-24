# Vitruvian 작가 설정만으로 m1 비율에 맞추는 좌표 탐색(점토 정면, mediapipe 비율)
import subprocess, json, math, sys
FIX={'Gender_Male':1.0,'Eyes_EyelidsCrease':0.8,'Nose_BridgeProminence':0.6,'Cheeks_BuccalFat':-0.4}
P={'Race_EastAsian':0.5,'Eyes_Size':0.0,'Eyes_UpperLidOpenness':0.0,'Eyes_EyelidsAngle':0.0,'Eyes_Distance':0.0,'Nose_NostrilSize':0.0,'Nose_NoseHeight':0.0,
   'Mouth_Lips_Length':0.0,'Mouth_Lips_Height':0.0,'Chin_Height':0.0,'Chin_Width':0.0,'Jaw_Width':0.0,'Face_BrowRidge_Raise':0.0}
W={'cheek':1,'jaw':1,'face_h':1,'eye_w':2,'eye_h':2,'nose_w':1,'nose_l':1,'mouth_w':1.5,'chin':1,'brow_eye':1.5,'lip_h':1.5}
cache={}
def ev(P):
    key=tuple(round(v,3) for v in P.values())
    if key in cache: return cache[key]
    ms=','.join(f'{k}={v}' for k,v in {**FIX,**P}.items() if v)
    subprocess.run(['/tmp/bpyenv/bin/python','-I','clay.py','--','vit','/tmp/cand/s/opt',ms],cwd='/tmp/candtools',env={'FRONTONLY':'1','PATH':'/usr/bin:/bin'},capture_output=True)
    o=subprocess.run(['/tmp/mpenv/bin/python','-I','/tmp/fm/meas.py','/tmp/fm/m1.jpg','/tmp/cand/s/opt_front.png'],capture_output=True,text=True).stdout
    r={}
    for l in o.splitlines():
        t=l.split()
        if len(t)==4 and t[0] in W:
            try: r[t[0]]=float(t[3])
            except: pass
    if len(r)<len(W): cache[key]=(9e9,r); return cache[key]
    e=sum(W[k]*math.log(r[k])**2 for k in W)+0.002*sum(v*v for v in P.values())
    cache[key]=(e,r); return cache[key]
best,br=ev(P); print('start',round(best,4),br,flush=True)
for step in (0.6,0.3,0.15):
    for it in range(2):
        for k in list(P):
            for d in (step,-step):
                Q=dict(P); Q[k]=max(-1.5,min(1.5,P[k]+d)); e,r=ev(Q)
                if e<best: best,br,P=e,r,Q; print(step,k,round(Q[k],2),round(best,4),flush=True); break
print('BEST',json.dumps({**FIX,**P}),br)
json.dump({**FIX,**P},open('/tmp/cand/s/best.json','w'))
