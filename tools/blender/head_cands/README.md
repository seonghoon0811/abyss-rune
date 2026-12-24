# 무료 머리 후보 거르기 (12-24 밤)
손대지 않은 머리를 같은 회색 점토·같은 빛(Workbench 스튜디오)·같은 각도(85mm, 정면·35°)로 찍어 m1 옆에 놓고 비교.
- 받기: `GIT_LFS_SKIP_SMUDGE=1 git clone --filter=blob:none --no-checkout https://github.com/Upliner/CharMorph-Vitruvian vit` 뒤 `git checkout HEAD -- morphs/L1 faces.npy morphs/L2/<이름>.npz` (Reom = seenbuklee/CharMorph-Reom, char.blend는 LFS 아님).
- Vitruvian의 char.blend(칠 자리 UV)는 Git LFS라 이 컨테이너에선 못 받음 → 점 위치(morphs/L1/Default.npy)+면(faces.npy)으로 점토만 찍음.
- 찍기: `bpy -I clay.py -- vit|reom 출력앞 [Gender_Male=1,Race_EastAsian=1]` (모델에 든 설정만 켬, 앞 = -y)
- 라이선스: Vitruvian config.yaml `license: CC0`, Reom config.yaml `license: CC-BY`(만든 이 ComplexAce, 모프·그림 Hope, 판 번호 없음). MB-Lab 남자는 AGPL(만든 모델도 AGPL) → 판매 게임에서 뺌.
