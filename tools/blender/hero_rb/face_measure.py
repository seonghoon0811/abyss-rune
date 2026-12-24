import sys, numpy as np, mediapipe as mp
from mediapipe.tasks import python as mpp
from mediapipe.tasks.python import vision
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=mpp.BaseOptions(model_asset_path='/tmp/mpm/face_landmarker.task'),num_faces=1))
K=dict(cheek=(234,454),jaw=(172,397),face_h=(10,152),mid_h=(168,152),eye_w=(33,133),eye_h=(159,145),nose_w=(129,358),nose_l=(168,2),mouth_w=(61,291),chin=(17,152),brow_eye=(105,159),lip_h=(0,17))
res={}
for f in sys.argv[1:]:
    im=mp.Image.create_from_file(f); r=det.detect(im)
    if not r.face_landmarks: print(f,'none'); continue
    L=np.array([[p.x*im.width,p.y*im.height] for p in r.face_landmarks[0]])
    ipd=np.linalg.norm(L[468]-L[473]) if len(L)>473 else np.linalg.norm(L[33]-L[263])*0.7
    res[f]={k:np.linalg.norm(L[a]-L[b])/ipd for k,(a,b) in K.items()}
fs=list(res)
print('%-9s'%'', ' '.join('%8s'%f.split('/')[-1][:8] for f in fs), ' ratio(2nd/1st)')
for k in K:
    v=[res[f][k] for f in fs]; print('%-9s'%k,' '.join('%8.3f'%x for x in v), ('%6.2f'%(v[1]/v[0]) if len(v)>1 else ''))
