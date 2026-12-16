"""게임에 쓰는 바깥 자료 목록 — 출처·라이선스·가져올 파일.

모두 CC0(공개 도메인)이라 상업 판매·수정·재배포가 자유롭다. 그래도 출처는 game/assets/LICENSES.md에 남긴다.
원본은 저장소에 넣지 않고(무거움), build_assets.py가 줄이고 고친 결과만 game/assets/에 넣는다.
"""

# 저장소 이름 → (GitHub 주소, 설명)
REPOS = {
    "tilakverse-assets": ("https://github.com/tilakpatell/tilakverse-assets.git",
                          "Quaternius Universal Animation Library 1·2 원본 사본(CC0)"),
    "polyhaven-models-nature": ("https://github.com/zuujis-cc0/polyhaven-models-nature.git", "Poly Haven 모델 사본(CC0)"),
    "polyhaven-models-nature-3": ("https://github.com/zuujis-cc0/polyhaven-models-nature-3.git", "Poly Haven 모델 사본(CC0)"),
    "polyhaven-models-nature-5": ("https://github.com/zuujis-cc0/polyhaven-models-nature-5.git", "Poly Haven 모델 사본(CC0)"),
    "polyhaven-models-containers-and-storage": (
        "https://github.com/zuujis-cc0/polyhaven-models-containers-and-storage.git", "Poly Haven 모델 사본(CC0)"),
    "polyhaven-models-lighting": ("https://github.com/zuujis-cc0/polyhaven-models-lighting.git", "Poly Haven 모델 사본(CC0)"),
    "polyhaven-models-architecture": ("https://github.com/zuujis-cc0/polyhaven-models-architecture.git",
                                      "Poly Haven 모델 사본(CC0)"),
    "polyhaven-textures-ground-and-terrain-2": (
        "https://github.com/zuujis-cc0/polyhaven-textures-ground-and-terrain-2.git", "Poly Haven 질감 사본(CC0)"),
    "polyhaven-textures-stone-2": ("https://github.com/zuujis-cc0/polyhaven-textures-stone-2.git", "Poly Haven 질감 사본(CC0)"),
    "ambientcg-materials-bark": ("https://github.com/zuujis-cc0/ambientcg-materials-bark.git", "ambientCG 질감 사본(CC0)"),
    "polyhaven-textures-wood-2": ("https://github.com/zuujis-cc0/polyhaven-textures-wood-2.git", "Poly Haven 질감 사본(CC0)"),
    "mesh2motion-assets": ("https://github.com/Mesh2Motion/mesh2motion-assets.git",
                           "Mesh2Motion 동작 모음(Quaternius 뼈대용 .blend, CC0) + Quaternius 옷 모음 무료판 사본"),
    "ubc-assets": ("https://github.com/NafisRayan/Animate-Rigged-Humanoid-No-Blender.git",
                   "Quaternius Universal Base Characters 무료판 사본(CC0) — 머리·눈·눈썹·머리카락"),
}

# 주인공(광전사·남) 몸: 옷 = Quaternius Modular Character Outfits – Fantasy(Ranger, 무료판),
# 머리 = Quaternius Universal Base Characters(Superhero_Male, 무료판). 둘 다 UAL과 같은 65뼈 뼈대.
# 조립은 hero_assemble.py(Blender), 색 바꾸기·망토·방패 질감은 hero_tex.py.
OUTFIT_DIR = "CC0-packs/Quaternius/Modular Character Outfits - Fantasy[Standard]/"
UBC_DIR = "Universal Base Characters[Standard]/Universal Base Characters[Standard]/"
HERO = {
    "outfit": ("mesh2motion-assets", OUTFIT_DIR + "Exports/glTF (Godot-Unreal)/Outfits/Male_Ranger.gltf"),
    "outfit_tex": ("mesh2motion-assets", OUTFIT_DIR + "Textures/"),
    "body": ("ubc-assets", UBC_DIR + "Base Characters/Godot - UE/Superhero_Male_FullBody.gltf"),
    "hair_dir": ("ubc-assets", UBC_DIR + "Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/"),
}
# 룬 감염자(굶주린 망자, g1.3.0): 농부 옷 + 주인공과 같은 머리(목 위) — ghoul_assemble.py
GHOUL = {
    "outfit": ("mesh2motion-assets", OUTFIT_DIR + "Exports/glTF (Godot-Unreal)/Outfits/Male_Peasant.gltf"),
    "body": HERO["body"],
}
GHOUL_TEX = {
    "rags": {"diff": ("outfit_tex", "Peasant/T_Peasant_BaseColor.png"), "nor": ("outfit_tex", "Peasant/T_Peasant_Normal.png"),
             "size": 512},
    "skin": {"diff": ("outfit_tex", "Base/T_Regular_Male_Dark_BaseColor.png"),
             "nor": ("outfit_tex", "Base/T_Regular_Male_Normal.png"), "size": 512},
    "face": {"diff": ("body_dir", "T_Superhero_Male_Dark.png"), "nor": ("body_dir", "T_Superhero_Male_Normal.png"),
             "size": 512},
}
# 잿불 야영지 사람들(g1.3.3): 게임 안 이름 → 옷 · 몸(머리) · 머리카락 · 두건 · 목 자르는 높이 — npc_assemble.py
_OUTFITS = OUTFIT_DIR + "Exports/glTF (Godot-Unreal)/Outfits/"
_BODIES = UBC_DIR + "Base Characters/Godot - UE/"
NPCS = {
    "npc_m": {"outfit": ("mesh2motion-assets", _OUTFITS + "Male_Peasant.gltf"),
              "body": ("ubc-assets", _BODIES + "Superhero_Male_FullBody.gltf"), "hair": ["Hair_Buzzed", "Hair_Beard"],
              "hood": False, "neck": 1.5},
    "npc_hood": {"outfit": ("mesh2motion-assets", _OUTFITS + "Male_Ranger.gltf"),
                 "body": ("ubc-assets", _BODIES + "Superhero_Male_FullBody.gltf"), "hair": ["Hair_Beard"],
                 "hood": True, "neck": 1.46},
    "npc_f": {"outfit": ("mesh2motion-assets", _OUTFITS + "Female_Peasant.gltf"),
              "body": ("ubc-assets", _BODIES + "Superhero_Female_FullBody.gltf"), "hair": ["Hair_Buns"],
              "hood": False, "neck": 1.46},
}
NPC_TEX = {   # 옷: 농부(남·여 같은 질감) / 사냥꾼(주인공 옷과 같은 원본, 색은 따로) · 여자 얼굴
    "peasant": {"diff": ("outfit_tex", "Peasant/T_Peasant_BaseColor.png"), "nor": ("outfit_tex", "Peasant/T_Peasant_Normal.png"),
                "size": 512},
    "ranger": {"diff": ("outfit_tex", "Ranger/T_Ranger_3_BaseColor.png"), "nor": ("outfit_tex", "Ranger/T_Ranger_Normal.png"),
               "size": 512},
    "face_f": {"diff": ("body_dir", "T_Superhero_Female_Dark_BaseColor.png"), "nor": ("body_dir", "T_Superhero_Female_Normal.png"),
               "size": 512},
}
HERO_HAIR = ["Hair_SimpleParted"]  # 수염 없이(20대 초중반 인상 — 아트 규칙 3-1 「20~30대 방랑자」 중 젊은 쪽)
# 질감: 게임 안 이름 → (원본 경로(HERO 기준 폴더 안), 크기). 색 바꾸기는 build_assets.build_hero에서.
HERO_TEX = {
    "outfit": {"diff": ("outfit_tex", "Ranger/T_Ranger_BaseColor.png"), "nor": ("outfit_tex", "Ranger/T_Ranger_Normal.png"),
               "arm": ("outfit_tex", "Ranger/T_Ranger_ORM.png"), "size": 1024},
    "skin": {"diff": ("outfit_tex", "Base/T_Regular_Male_Dark_BaseColor.png"),
             "nor": ("outfit_tex", "Base/T_Regular_Male_Normal.png"),
             "rough": ("outfit_tex", "Base/T_Regular_Male_Roughness.png"), "size": 512},
    "face": {"diff": ("body_dir", "T_Superhero_Male_Dark.png"), "nor": ("body_dir", "T_Superhero_Male_Normal.png"),
             "rough": ("body_dir", "T_Superhero_Male_Roughness.png"), "size": 1024},
    "hair": {"diff": ("body_dir", "T_Hair_1_BaseColor.png"), "nor": ("body_dir", "T_Hair_1_Normal.png"), "size": 512},
    "eyes": {"diff": ("body_dir", "T_Eye_Brown.png"), "size": 256},
}
HAIR_COLOR = (40, 31, 25)  # 어두운 잿빛 갈색(20~30대)

# Mesh2Motion 동작: .blend(조종 뼈대 147개)라 Blender(bpy)로 변형 뼈만 구워 glb로 뽑은 뒤(m2m_export.py)
# 뼈대 쉬는 자세 차이를 세계 회전 기준으로 옮겨(retarget) UAL 몸에 붙인다.
M2M_DIR = "rigs/human/"
M2M = {
    "polearm_idle": "combat/melee/animation-human-polearm-idle.blend",
    "polearm_run": "combat/melee/animation-human-polearm-run.blend",
    "two_hand_swing": "combat/melee/animation-human-two-handed-horizontal-swing.blend",
    "two_hand_slam": "combat/melee/animation-human-two-handed-overhead-slam.blend",
    "weapon_draw": "combat/melee/animation-human-weapon-draw.blend",
    "power_burst": "abilities/animation-human-power-burst.blend",
}

UAL1 = ("tilakverse-assets", "quaternius/universal-animation-library/Unreal-Godot/UAL1.glb")
UAL2 = ("tilakverse-assets", "quaternius/universal-animation-library-2/Unreal-Godot/UAL2.glb")

# 섞어 만드는 동작(anim_blend.py): (게임 안 이름, (출처, 원래 이름) A, (출처, 원래 이름) B, B 비율, 골반 출렁임 배율)
BLENDS = [
    # g1.3.35 대검 달리기: 묵직한 장병기 달리기 + 질주 반반 → 제 속도 5.8m/s, 6.4m/s에서 초당 2.9걸음·한 걸음 2.2m,
    # 엉덩이 출렁 6.5cm(옛 Jog 25cm). 사람이 6m/s로 달릴 때 박자·보폭과 같다.
    ("run_heavy", (("m2m", "polearm_run"), ""), (UAL1, "Sprint_Loop"), 0.5, 0.7),
]

# 사람 동작: (출처, 원래 이름) → 게임 안 이름. 게임 코드는 오른쪽 이름만 쓴다.
ANIMS = [
    # 주인공 — 서기·걷기·뛰기 (대검 두손 서기는 Mesh2Motion 장병기 서기)
    (UAL1, "Idle_Loop", "idle"),
    (("m2m", "polearm_idle"), "", "gs_idle"),
    (("m2m", "polearm_run"), "", "gs_run"),
    (("m2m", "two_hand_swing"), "", "gs_swing"),
    (("m2m", "two_hand_slam"), "", "gs_slam"),
    (("m2m", "weapon_draw"), "", "gs_draw"),
    (("m2m", "power_burst"), "", "power_burst"),
    (UAL1, "Sword_Idle", "sword_idle"),
    (UAL1, "Walk_Loop", "walk"),
    (UAL1, "Jog_Fwd_Loop", "jog"),
    (UAL1, "Sprint_Loop", "sprint"),
    # 주인공 — 대검 베기(준비+타격 / 마무리)
    (UAL2, "Sword_Heavy_A", "heavy_a"),
    (UAL2, "Sword_Heavy_A_Rec", "heavy_a_rec"),
    (UAL2, "Sword_Heavy_B", "heavy_b"),
    (UAL2, "Sword_Heavy_B_Rec", "heavy_b_rec"),
    (UAL2, "Sword_Heavy_C", "heavy_c"),
    (UAL2, "Sword_Heavy_C_Rec", "heavy_c_rec"),
    (UAL2, "Sword_Regular_A", "regular_a"),
    (UAL2, "Sword_Regular_A_Rec", "regular_a_rec"),
    (UAL2, "Sword_Regular_B", "regular_b"),
    (UAL2, "Sword_Regular_B_Rec", "regular_b_rec"),
    (UAL2, "Sword_Regular_C", "regular_c"),
    (UAL2, "Sword_Dash", "sword_dash"),
    (UAL2, "Sword_GroundPound", "ground_pound"),
    (UAL2, "Sword_UpperCut", "uppercut"),
    (UAL1, "Sword_Attack", "sword_spin"),
    # 주인공 — 피하기·맞기·죽기·쓰기
    (UAL1, "Roll", "roll"),
    (UAL1, "Dodge_Left", "dodge_left"),
    (UAL1, "Dodge_Right", "dodge_right"),
    (UAL1, "Hit_Chest", "hit_chest"),
    (UAL1, "Hit_Head", "hit_head"),
    (UAL2, "Hit_Knockback", "knockback"),
    (UAL1, "Death01", "death_a"),
    (UAL1, "Death02", "death_b"),
    (UAL2, "Consume", "consume"),
    (UAL2, "Chest_Open", "chest_open"),
    # 야영지 사람들(g1.3.3) — 앉기·말하기·팔짱·등불 들기·망치질·무릎 꿇고 고치기·두리번
    (UAL1, "GroundSit_Idle_Loop", "sit_ground"),
    (UAL1, "Sitting_Talking_Loop", "sit_talk"),
    (UAL1, "Idle_Talking_Loop", "talk"),
    (UAL2, "Idle_FoldArms_Loop", "fold_arms"),
    (UAL2, "Idle_Lantern_Loop", "lantern"),
    (UAL2, "Mining_Loop", "hammer"),
    (UAL1, "Fixing_Kneeling", "kneel_fix"),
    (UAL1, "Idle_LookAround_Loop", "look_around"),
    # 적(망자 계열) — 4단계에서 씀
    (UAL2, "Zombie_Idle_Loop", "z_idle"),
    (UAL2, "Zombie_Walk_Fwd_Loop", "z_walk"),
    (UAL2, "Zombie_Run_Fwd_Loop", "z_run"),
    (UAL2, "Zombie_Scratch", "z_scratch"),
    (UAL2, "Zombie_Bite", "z_bite"),
    (UAL2, "Zombie_Spawn", "z_spawn"),
    # 적(궁수) — 4단계
    (UAL2, "Bow_Aim_Neutral", "bow_aim"),
    (UAL2, "Bow_Shoot", "bow_shoot"),
    (UAL2, "Bow_Notch", "bow_notch"),
]

# 환경 모델(Poly Haven 1k): 게임 안 이름 → (저장소, 폴더, 목표 삼각형 수, 질감 크기)
MODELS = {
    "rock_dark_a": ("polyhaven-models-nature-5", "rock_09", 1600, 512),
    "rock_dark_b": ("polyhaven-models-nature-5", "rock_07", 1600, 512),
    "rock_moss_set": ("polyhaven-models-nature-5", "rock_moss_set_01", 2400, 512),
    "rock_grey": ("polyhaven-models-nature-3", "moon_rock_03", 1400, 512),
    "boulder_big": ("polyhaven-models-nature-3", "namaqualand_boulder_04", 1800, 512),
    "stump": ("polyhaven-models-nature-5", "tree_stump_01", 1400, 512),
    "fallen_log": ("polyhaven-models-nature", "dead_tree_trunk", 1600, 512),
    "barrel": ("polyhaven-models-containers-and-storage", "wine_barrel_01", 900, 512),
    "crate": ("polyhaven-models-containers-and-storage", "wooden_crate_01", 700, 512),
    "chest": ("polyhaven-models-containers-and-storage", "treasure_chest", 1600, 512),
    "lantern": ("polyhaven-models-lighting", "wooden_lantern_01", 900, 512),
    "fire_pit": ("polyhaven-models-architecture", "stone_fire_pit", 1800, 512),
}
# 가장자리 바위 띠용 아주 가벼운 판(같은 모델, 삼각형 더 적게)
EDGE_MODELS = {
    "rock_dark_a_lo": ("rock_dark_a", 500),
    "rock_dark_b_lo": ("rock_dark_b", 500),
    "rock_grey_lo": ("rock_grey", 450),
}

# 폐허·잔해·룬 유물(ruins_kit.py가 Blender로 직접 지음, 외부 자료 없음): 이름 → 삼각형 상한(넘으면 줄임).
RUINS = {"ruin_wall_tall": 1600, "ruin_wall_half": 1600, "ruin_wall_low": 1200, "ruin_wall_window": 1600,
         "ruin_corner": 2000, "ruin_tower": 4000, "rubble_a": 1400, "rubble_b": 1800, "ruin_beam": 400,
         "curb_stones": 600, "rune_stone": 1600, "conduit_frag": 1000, "rune_lamp": 1600,
         "statue_buried": 4000, "palisade": 1800, "camp_gate": 3000, "camp_tent": 3000,
         # 잿불 야영지(camp_kit.py, g1.2.0)
         "camp_hearth": 4200, "rune_menhir": 260, "camp_lodge": 6000, "archive_hut": 5000, "smithy": 4800, "merchant_wagon": 2600,
         "camp_well": 2000, "fort_wall": 1700, "fort_wall_low": 1000, "weapon_rack": 500,
         "log_bench": 300, "flagstones": 600, "grass_tuft": 120, "grass_short": 100,
         "firewood": 2000, "hide_rack": 900, "cauldron": 1000, "sacks": 1000,   # 야영지 살림(g1.3.24)
         # 묘역 던전 꾸밈(crypt_kit.py, g1.3.2)
         "grave_slab": 300, "grave_mound": 700, "crypt_candles": 700, "sarcophagus": 600, "broken_column": 900,
         "dirt_heap": 1800, "wall_slump": 2400, "column_stub": 500, "ledger_stone": 600, "crypt_entrance": 2000, "great_pillar": 4200, "crypt_stair": 6000,
         # 길가 이야기 소품(road_kit.py, g1.3.6)
         "cart_wreck": 3200, "cairn": 900, "wayside_shrine": 1400, "banner_pole": 900, "traveler_pack": 1200,
         "ward_post": 900, "grave_marker": 700,
         # 성문 앞 마당(g1.3.11)
         "rune_fountain": 1600,
         # 재로 굳은 시체(ash_kit.py, g1.3.39 — UAL1 마네킹 자세를 굳혀 다시 지음)
         "ash_lying_a": 1700, "ash_lying_b": 1700, "ash_kneel": 1700, "ash_crawl": 1700, "ash_huddle": 1700}

# 바닥·벽 질감(1k): 게임 안 이름 → (저장소, 폴더)
TEXTURES = {
    "ground_dirt": ("polyhaven-textures-ground-and-terrain-2", "forest_ground_04"),
    "ground_moss": ("polyhaven-textures-ground-and-terrain-2", "forrest_ground_01"),
    "ground_farm": ("polyhaven-textures-ground-and-terrain-2", "farm_soil"),
    "ground_trail": ("polyhaven-textures-ground-and-terrain-2", "dry_ground_rocks"),
    "stone_road": ("polyhaven-textures-stone-2", "grey_stone_path"),
    "road_cobble": ("polyhaven-textures-stone-2", "mossy_cobblestone"),   # 큰길 포장(길 방향으로 줄 맞춘 돌, g1.2.5)
    "stone_floor": ("polyhaven-textures-stone-2", "monastery_stone_floor"),
    "stone_wall": ("polyhaven-textures-stone-2", "mossy_stone_wall"),
    "plank": ("polyhaven-textures-wood-2", "old_planks_02"),   # 야영지 판자 지붕·벽(삼면 투영)
}
BARK = ("ambientcg-materials-bark", "Bark001")
