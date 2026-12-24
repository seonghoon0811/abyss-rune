# 무료 기본형 머리(Blender Studio Human Base Meshes v1.4.0, CC0)에 m1 얼굴 입히기

바탕: download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.0.zip
(README: "All provided assets are public domain under the CC0 license.") — 파일 자체는 저장소에 올리지 않음.

차례 (/tmp/hb 기준, bpy = /tmp/bpyenv, 얼굴 점 = /tmp/mpenv + face_proj/lm.py)
1. prep.py: GEO-head_sculpting_realistic(+홍채·흰자) 붙여 옴 → hb0.blend
2. front.py hb0 → 정면 직교 그림 + json, lm.py로 점 → fit.py(x·z RBF, SIG 0.016) → hb2
3. fit.py EYES=1 SIG=0.0045 K=3 (눈꺼풀만) → hb3
4. face_proj/warp.py, sym.py → delight.py(BROWTHIN=0) → lid.py 0.86(눈두덩 밝은 띠 누름)
5. paint.py(BROWDY=0.035 BROWW=1.45) 결 있는 눈썹 → hybrid.py(SKFILL=168,183,218: 번진 눈썹 지우고 눈썹 위는 고른 피부)
6. mask3.py(FADEUP=26) → proj.py(UVMap에 구움) → render.py(DIST=0.75, 홍채는 흰자 재질에서 위치로 그림)

## 12-24 이어서
7. sculpt.py(JAWX=0.80 LOWZ=0.93 CHINZ=0.655): 눈 바깥쪽 얼굴만 좁히고 코 아래를 짧게 → hb6b
8. depth.py(SOCK=0.0035 BROW=0.002 CHEEK=0.003 NOSE=0.86 ALAR=0.002): 눈두덩 얕게·눈썹뼈 낮게·광대 앞으로·코끝 작게 → hb8
9. paint.py BROWDY=0.06 BROWW=1.25 BROWLEN=0.15 BROWFLAT=0.5 (길고 곧은 눈썹), hybrid.py CHROMA=195 HICOMP=0.6 (구운 밝은 띠 누르고 피부색 맞춤). 굽기는 hb3에(그림 틀이 hb2라서), 깎은 몸엔 UV로 그대로 씀.
10. hair.py N=2400 CH=26 SPREAD=0.006 WAVE=0.004 H=0.065 SW=1.6 CW=0.12 CWR=0.07 FWD=1.4 TAPER=0.25 → 두피 가닥, render.py MEL=0.97 VIEWS=m1:15,front:0,side:88
