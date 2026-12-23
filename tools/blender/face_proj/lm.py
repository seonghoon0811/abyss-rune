import sys, numpy as np, mediapipe as mp
from mediapipe.tasks import python as mpp
from mediapipe.tasks.python import vision
opt=vision.FaceLandmarkerOptions(base_options=mpp.BaseOptions(model_asset_path='/tmp/mpm/face_landmarker.task'),num_faces=1)
det=vision.FaceLandmarker.create_from_options(opt)
for f in sys.argv[1:]:
    im=mp.Image.create_from_file(f); r=det.detect(im)
    if not r.face_landmarks: print(f,'none'); continue
    L=np.array([[p.x*im.width,p.y*im.height,p.z*im.width] for p in r.face_landmarks[0]])
    np.save(f.rsplit('.',1)[0]+'_lm.npy',L); print(f,L.shape)
