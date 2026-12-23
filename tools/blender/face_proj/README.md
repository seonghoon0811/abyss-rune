# 목표 그림 한 장 → 얼굴(메타휴먼 머리 모양 바탕)

차례 (m1 예):
1. `lm.py` (mediapipe 얼굴 점 478, Apache-2.0, 별도 venv) — 목표 그림·정면 렌더의 점을 *_lm.npy로.
2. `front.py` 정면 직교 렌더 → `fit.py`(점 맞추기, 좌우 대칭 목표, 윤곽 점은 옆선 점에 대응) → 필요하면 `shape2.py`(아래 얼굴 폭·눈썹 높이).
3. `warp.py` 목표 그림을 정면 틀로 점 맞춰 휨 → `sym.py` 좌우 평균(빛 치우침 줄임, 머리카락 쪽은 반대편으로 채움) → `mask.py` 얼굴 안·머리카락 뺀 가면.
4. `proj.py` 정면 투사로 Head_Basecolor_paint.png 굽기(정면 정도 × 가면으로 원래 피부와 섞음; 원래 피부는 미리 색 이득 맞춤).
5. `disp.py` → mh_stylize/dress.py → mh_stylize/lockhair.py(머리 카드: CARD=1, /tmp/fx/strands.png 결 알파) → mh_render.py(TEX=1 PAINT=1 NOBROW=1 LIPF=0 LINF=0 EYESHADE=0.3).
