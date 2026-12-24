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
