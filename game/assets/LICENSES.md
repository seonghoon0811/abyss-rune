# 넣은 그림·동작·글꼴의 출처와 라이선스

새 파일을 넣을 때마다 한 줄씩 적는다. 출처를 모르는 파일은 넣지 않는다.
Mixamo 원본 파일은 재배포가 금지라 이 공개 저장소에 올리지 않는다.

| 파일 | 출처 | 라이선스 | 메모 |
| --- | --- | --- | --- |
| fonts/NotoSansKR-Regular.ttf, fonts/NotoSansKR-Bold.ttf | Google Fonts `google/fonts` 저장소 `ofl/notosanskr/NotoSansKR[wght].ttf` | SIL OFL 1.1 (`fonts/OFL.txt`) | 굵기 400·700으로 고정하고 라틴·한글 음절 11,172자·기호만 남김(fontTools) |
| icon.svg (game/) | Claude 작성 | 이 프로젝트 | 임시 아이콘 |
| characters/mannequin.glb | Quaternius **Universal Animation Library 1·2**(`tilakpatell/tilakverse-assets` GitHub 사본) — 몸·뼈대는 UAL1, 동작 39종은 UAL1·UAL2에서 골라 합침. **대검 두손 동작 6종**(장병기 서기·달리기, 두손 가로 베기·내려찍기, 무기 뽑기, 힘 폭발)은 **Mesh2Motion** `Mesh2Motion/mesh2motion-assets`의 `rigs/human/*.blend` | CC0 1.0 (크레딧 권장: Quaternius, quaternius.com / Mesh2Motion) | `tools/assets/build_assets.py build --only character`. Mesh2Motion은 Blender(bpy)로 변형 뼈만 구운 뒤(`m2m_export.py`) 쉬는 자세 차이를 세계 회전 기준으로 옮김(`retarget.py`) |
| env/*.glb (소품·바위) | Poly Haven 모델 — rock_dark_a(rock_09), rock_dark_b(rock_07), rock_moss_set(rock_moss_set_01), rock_grey(moon_rock_03), boulder_big(namaqualand_boulder_04), stump(tree_stump_01), fallen_log(dead_tree_trunk), barrel(wine_barrel_01), crate(wooden_crate_01), chest(treasure_chest), lantern(wooden_lantern_01), fire_pit(stone_fire_pit) (`zuujis-cc0` GitHub 사본) | CC0 1.0 | 삼각형 줄임(meshoptimizer)·질감 512·바위 채도 낮춤. `*_lo.glb`는 같은 원본을 더 줄인 먼 거리용 |
| textures/ground_*, textures/stone_* | Poly Haven 질감 — ground_dirt(forest_ground_04), ground_moss(forrest_ground_01), ground_farm(farm_soil), ground_trail(dry_ground_rocks), stone_road(grey_stone_path), stone_floor(monastery_stone_floor), stone_wall(mossy_stone_wall) (`zuujis-cc0` GitHub 사본) | CC0 1.0 | 1k 원본을 512로 줄임 |
| textures/bark_* | ambientCG Bark001 (`zuujis-cc0` GitHub 사본) | CC0 1.0 | 가림 지도가 없어 높이 지도로 만듦 |
| env/dead_tree_a·b·c.glb, weapons/greatsword.glb, textures/noise_rg.png | Claude 작성(`tools/assets/procgen.py`, 나무껍질은 위 ambientCG) | 이 프로젝트 | 코드로 만든 마른 나무·대검·잡음 무늬 |

자료 굽기: `BPY_PYTHON=<bpy가 깔린 파이썬> python3 game/tools/assets/build_assets.py fetch --cache /tmp/assets` → `build --cache /tmp/assets`. bpy는 PyPI `bpy`(Blender 공식, Python 3.13용 5.3.1). 원본은 GitHub 공개 저장소에서만 받는다(성훈 님 손이 가는 내려받기·유료 구매 없음).
