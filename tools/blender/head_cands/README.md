# 무료 머리 후보 거르기 (12-24 밤)
손대지 않은 머리를 같은 회색 점토·같은 빛(Workbench 스튜디오)·같은 각도(85mm, 정면·35°)로 찍어 m1 옆에 놓고 비교.
- 받기: `GIT_LFS_SKIP_SMUDGE=1 git clone --filter=blob:none --no-checkout https://github.com/Upliner/CharMorph-Vitruvian vit` 뒤 `git checkout HEAD -- morphs/L1 faces.npy morphs/L2/<이름>.npz` (Reom = seenbuklee/CharMorph-Reom, char.blend는 LFS 아님).
- Vitruvian의 char.blend(칠 자리 UV)는 Git LFS라 이 컨테이너에선 못 받음 → 점 위치(morphs/L1/Default.npy)+면(faces.npy)으로 점토만 찍음.
- 찍기: `bpy -I clay.py -- vit|reom 출력앞 [Gender_Male=1,Race_EastAsian=1]` (모델에 든 설정만 켬, 앞 = -y)
- 라이선스: Vitruvian config.yaml `license: CC0`, Reom config.yaml `license: CC-BY`(만든 이 ComplexAce, 모프·그림 Hope, 판 번호 없음). MB-Lab 남자는 AGPL(만든 모델도 AGPL) → 판매 게임에서 뺌.

## Vitruvian 작가 설정 시험 (12-24 밤, 멈춤)
- opt.py: 작가 설정 13가지를 좌표 탐색으로 m1 비율(mediapipe 11가지)에 맞춤 → 손으로 콧대·광대·턱선 더함 = vitruvian_m1_settings.txt (잰 비율 m1과 9% 안).
- 칠: `bpy paintface.py -- stage1 설정 앞` (정면 정사영 점토) → `mpenv paint2d.py 앞_ortho.png 앞_tex.png` (얼굴 점 자리에 피부·눈썹·홍채·눈매 선·입술) → `bpy paintface.py -- stage3 설정 앞` (정면 투사 UV, Cycles).
- 결과: 비율은 맞아도 둥근 눈·높게 뜬 눈썹·넓은 코끝으로 평범한 청년 얼굴, m1에 뚜렷이 다가가지 않아 멈춤. 그림 work/hero-head-1224/Vitruvian-설정시험-m1옆.jpg.

## m1 그림 투사 시험 (12-24 밤, 얼굴 시험 끝)
- `mpenv proj_m1.py m1.jpg 앞_ortho.png 앞_m1tex.png 0.7` — m1과 정사영 점토의 얼굴 점 468개로 들로네 삼각형끼리 옮김. 빛 덜기(LAB 밝기 큰 흐림 빼기 70%), 이목구비 밖의 너무 어둡거나 밝거나 잿빛인 곳은 둘레 피부를 흐려 채움.
- `TEX=앞_m1tex.png bpy paintface.py -- stage3 설정 앞` (고른 빛 정면·옆), `GAME=1` 붙이면 등불 하나 + 어두운 둘레, 위 30°.
- 결과(그림 work/hero-head-1224/m1투사-시험-정면옆게임빛.jpg): m1의 굵은 눈썹·가는 눈은 정면·옆에서 제자리에 남음. 하지만 왼 볼 잿빛 얼룩·얼굴 가장자리 이음선·눈 밑 짙은 얼룩, 이마의 m1 머리카락 자국, 게임 빛에선 그림에 박힌 그늘이 더럽게 보임.
