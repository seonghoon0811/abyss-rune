# 넣은 그림·동작·글꼴의 출처와 라이선스

새 파일을 넣을 때마다 한 줄씩 적는다. 출처를 모르는 파일은 넣지 않는다.
Mixamo 원본 파일은 재배포가 금지라 이 공개 저장소에 올리지 않는다.

| 파일 | 출처 | 라이선스 | 메모 |
| --- | --- | --- | --- |
| fonts/NotoSansKR-Regular.ttf, fonts/NotoSansKR-Bold.ttf | Google Fonts `google/fonts` 저장소 `ofl/notosanskr/NotoSansKR[wght].ttf` | SIL OFL 1.1 (`fonts/OFL.txt`) | 굵기 400·700으로 고정하고 라틴·한글 음절 11,172자·기호만 남김(fontTools) |
| icon.svg (game/) | Claude 작성 | 이 프로젝트 | 임시 아이콘 |
| characters/hero_m.glb, characters/textures/hero_* | 몸: Quaternius **Modular Character Outfits – Fantasy** 무료판(Male_Ranger, `Mesh2Motion/mesh2motion-assets`의 `CC0-packs/Quaternius` 사본) + Quaternius **Universal Base Characters** 무료판(Superhero_Male 머리·눈·눈썹, Hair_SimpleParted, `NafisRayan/Animate-Rigged-Humanoid-No-Blender` GitHub 사본). 동작: Quaternius **Universal Animation Library 1·2**(`tilakpatell/tilakverse-assets` 사본) 39종 + **Mesh2Motion** `rigs/human/*.blend` 대검 두손 동작 6종 | CC0 1.0 (각 팩 License_Standard.txt, 크레딧 권장: Quaternius, quaternius.com / Mesh2Motion) | Blender(bpy)로 조립(`tools/assets/hero_assemble.py`: 두건 빼기·어깨 갑옷 거울 복사·머리 잇기·장화 면 줄이기), 망토(뼈 9개 — 엔진 스프링 뼈로 흔들림)·연형 방패(성채 문장·금 간 자국)·흉갑·털 망토(g1.2.4)는 Claude가 코드로 만듦. 옷 색은 잿빛·흙빛으로 바꾸고 망토·털·나무·쇠 질감은 코드로 그림(`hero_tex.py`). 동작은 세계 회전 기준으로 옮김(`retarget.py`) |
| env/*.glb (소품·바위) | Poly Haven 모델 — rock_dark_a(rock_09), rock_dark_b(rock_07), rock_moss_set(rock_moss_set_01), rock_grey(moon_rock_03), boulder_big(namaqualand_boulder_04), stump(tree_stump_01), fallen_log(dead_tree_trunk), barrel(wine_barrel_01), crate(wooden_crate_01), chest(treasure_chest), lantern(wooden_lantern_01), fire_pit(stone_fire_pit) (`zuujis-cc0` GitHub 사본) | CC0 1.0 | 삼각형 줄임(meshoptimizer)·질감 512·바위 채도 낮춤. `*_lo.glb`는 같은 원본을 더 줄인 먼 거리용 |
| textures/ground_*, textures/stone_* | Poly Haven 질감 — ground_dirt(forest_ground_04), ground_moss(forrest_ground_01), ground_farm(farm_soil), ground_trail(dry_ground_rocks), stone_road(grey_stone_path), road_cobble(mossy_cobblestone, g1.2.5 큰길 포장), stone_floor(monastery_stone_floor), stone_wall(mossy_stone_wall) (`zuujis-cc0` GitHub 사본) | CC0 1.0 | 1k 원본을 512로 줄임(road_cobble은 가림·거칠기 지도도) |
| textures/bark_* | ambientCG Bark001 (`zuujis-cc0` GitHub 사본) | CC0 1.0 | 가림 지도가 없어 높이 지도로 만듦 |
| textures/plank_* | Poly Haven 질감 old_planks_02 (`zuujis-cc0/polyhaven-textures-wood-2` GitHub 사본) | CC0 1.0 | 야영지 판자 지붕·벽(512, g1.2.0) |
| env/dead_tree_a·b·c.glb, env/dead_pine_a·b·c.glb, weapons/greatsword.glb, weapons/textures/greatsword_blade_*, textures/noise_rg.png, textures/canvas_* | Claude 작성(`tools/assets/procgen.py`, 나무껍질은 위 ambientCG) | 이 프로젝트 | 코드로 만든 마른 나무·죽은 소나무(g1.2.2)·대검(홈 파인 날·날 질감·룬 함·가죽 손잡이)·잡음 무늬·천막 천 질감(평직 결·솔기·덧댄 조각) |
| env/ruin_*.glb, env/rubble_a·b.glb, env/curb_stones.glb, env/rune_stone.glb, env/conduit_frag.glb, env/statue_buried.glb, env/palisade.glb, env/camp_gate.glb, env/camp_tent.glb | Claude 작성(`tools/assets/ruins_kit.py`, Blender로 직접 지음) | 이 프로젝트 | 무너진 벽 4종·모서리·감시탑·흙더미 2종·불탄 들보·길가 돌·꺼진 룬 비석·고대 도관 파편·반쯤 묻힌 석상·잿불 야영지(말뚝 담·나무 망루 문·천막). 질감 파일 없음 — 재질 이름을 게임이 위 Poly Haven 돌·흙 질감(삼면 투영)으로 바꿔 끼움 |
| env/camp_hearth·rune_menhir·rune_lamp·camp_lodge·archive_hut·smithy·merchant_wagon·camp_well·fort_wall·fort_wall_low·weapon_rack·log_bench·flagstones·grass_tuft·grass_short.glb | Claude 작성(`tools/assets/camp_kit.py`, Blender 파이썬 — 외부 모델 없음, 질감은 게임이 위 CC0 질감으로 입힘) | 이 프로젝트 | 잿불 야영지·땅 꾸밈(g1.2.0), 잿불 화톳불·룬 선돌·매단 쇠 등 룬 등불(g1.2.1) |

자료 굽기: `BPY_PYTHON=<bpy가 깔린 파이썬> python3 game/tools/assets/build_assets.py fetch --cache /tmp/assets` → `build --cache /tmp/assets`. bpy는 PyPI `bpy`(Blender 공식, Python 3.13용 5.3.1). 원본은 GitHub 공개 저장소에서만 받는다(성훈 님 손이 가는 내려받기·유료 구매 없음).
