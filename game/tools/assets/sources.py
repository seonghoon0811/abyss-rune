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
# 잿불 야영지 사람들(g1.3.3 → g1.3.40 9종 — 야영지 사람 9명이 저마다 다름): 게임 안 이름 → 옷 조각들 · 몸(머리) · 머리카락 · 두건 · 목 자르는 높이 · 옷 질감.
# g1.3.40(성훈 님 「NPC가 다 똑같이 생겼어」): 모듈 옷 조각(농부·사냥꾼의 몸통·팔·다리·발·어깨받이)을 섞고,
# 머리카락·수염·두건과 옷 질감 색(아래 NPC_TEX 변형)을 사람마다 다르게. 피부·머리카락 색·키는 게임이 사람마다 조금씩.
_OUTFITS = OUTFIT_DIR + "Exports/glTF (Godot-Unreal)/Outfits/"
_PARTS = OUTFIT_DIR + "Exports/glTF (Godot-Unreal)/Modular Parts/"
_BODIES = UBC_DIR + "Base Characters/Godot - UE/"
_M, _F = ("ubc-assets", _BODIES + "Superhero_Male_FullBody.gltf"), ("ubc-assets", _BODIES + "Superhero_Female_FullBody.gltf")


def _parts(*names: str) -> list:
    return [("mesh2motion-assets", (_OUTFITS if n.count("_") == 1 else _PARTS) + n + ".gltf") for n in names]


NPCS = {
    # 대장장이: 농부 옷(갈색 셔츠) · 민머리 + 수염
    "npc_m": {"outfit": _parts("Male_Peasant"), "body": _M, "hair": ["Hair_Beard"],
              "hood": False, "neck": 1.5, "tex": {"cloth": "peasant_2"}},
    # 떠돌이 상인: 농부 윗옷(잿빛 셔츠) + 사냥꾼 바지·장화·어깨받이 · 가르마 머리 + 수염
    "npc_m2": {"outfit": _parts("Male_Peasant_Body", "Male_Peasant_Arms", "Male_Ranger_Legs", "Male_Ranger_Feet_Boots",
                                "Male_Ranger_Acc_Pauldron"),
               "body": _M, "hair": ["Hair_SimpleParted", "Hair_Beard"], "hood": False, "neck": 1.5,
               "tex": {"cloth": "peasant_ash", "cloth_r": "ranger_3"}},
    # 젊은 방랑자: 사냥꾼 윗옷(검붉은 천) + 농부 바지·신 · 가르마 머리, 수염 없음
    # (긴 머리 Hair_Long은 여자 머리에 맞춘 것이라 남자 머리에 씌우면 정수리가 비어 대머리처럼 보였다)
    "npc_m3": {"outfit": _parts("Male_Ranger_Body", "Male_Ranger_Arms", "Male_Peasant_Legs", "Male_Peasant_Feet"),
               "body": _M, "hair": ["Hair_SimpleParted"], "hood": False, "neck": 1.5,
               "tex": {"cloth": "peasant_2", "cloth_r": "ranger_wine"}},
    # 무기 손질하는 방랑자: 사냥꾼 윗옷·바지(바랜 흰 천) + 농부 신 · 짧은 머리, 수염 없음
    "npc_m4": {"outfit": _parts("Male_Ranger_Body", "Male_Ranger_Arms", "Male_Ranger_Legs", "Male_Peasant_Feet"),
               "body": _M, "hair": ["Hair_Buzzed"], "hood": False, "neck": 1.5, "tex": {"cloth": "peasant_2", "cloth_r": "ranger_3"}},
    # 두건 쓴 파수꾼(사냥꾼 옷 전부, 잿빛 푸른 천)
    "npc_hood": {"outfit": _parts("Male_Ranger"), "body": _M, "hair": ["Hair_Beard"], "hood": True, "neck": 1.46,
                 "tex": {"cloth_r": "ranger_slate"}},
    # 기록관: 농부 옷(빛바랜 녹슨 빛 셔츠) · 묶은 머리
    "npc_f": {"outfit": _parts("Female_Peasant"), "body": _F, "hair": ["Hair_Buns"], "hood": False, "neck": 1.46,
              "tex": {"cloth": "peasant_rust"}},
    # 두건 쓴 여자 방랑자(사냥꾼 옷 전부 — 어깨받이·띠·팔찌 포함)
    "npc_f2": {"outfit": _parts("Female_Ranger"), "body": _F, "hair": [], "hood": True,
               "neck": 1.46, "tex": {"cloth_r": "ranger_3"}},
    # 짧은 머리 여자 방랑자: 사냥꾼 윗옷(검붉은 천) + 농부 치마·신
    "npc_f4": {"outfit": _parts("Female_Ranger_Body", "Female_Ranger_Arms", "Female_Peasant_Legs", "Female_Peasant_Feet"),
               "body": _F, "hair": ["Hair_BuzzedFemale"], "hood": False, "neck": 1.46,
               "tex": {"cloth": "peasant_rust", "cloth_r": "ranger_wine"}},
    # 여자 방랑자: 농부 윗옷(갈색) + 사냥꾼 바지·장화 · 긴 머리
    "npc_f3": {"outfit": _parts("Female_Peasant_Body", "Female_Peasant_Arms", "Female_Ranger_Legs", "Female_Ranger_Feet"),
               "body": _F, "hair": ["Hair_Long"], "hood": False, "neck": 1.46,
               "tex": {"cloth": "peasant_2", "cloth_r": "ranger_slate"}},
}
# 옷 질감: 원본 둘(농부·사냥꾼)과 원본 변형(농부 2·사냥꾼 3) + 색 바꾼 것(셔츠 크림색 / 사냥꾼 초록 천만 바꿈) · 여자 얼굴
_PT, _RT = ("outfit_tex", "Peasant/T_Peasant_BaseColor.png"), ("outfit_tex", "Ranger/T_Ranger_BaseColor.png")
_PN, _RN = ("outfit_tex", "Peasant/T_Peasant_Normal.png"), ("outfit_tex", "Ranger/T_Ranger_Normal.png")
NPC_TEX = {
    "peasant_2": {"diff": ("outfit_tex", "Peasant/T_Peasant_2_BaseColor.png"), "nor": _PN, "size": 512,
                  "cream": (0.38, 0.33, 0.27)},                                              # 갈색 셔츠 + 짙은 삼베 소매
    "peasant_ash": {"diff": _PT, "nor": _PN, "size": 512, "cream": (0.24, 0.25, 0.28)},    # 잿빛 셔츠
    "peasant_rust": {"diff": _PT, "nor": _PN, "size": 512, "cream": (0.5, 0.33, 0.24)},    # 빛바랜 녹슨 빛 셔츠
    "ranger_3": {"diff": ("outfit_tex", "Ranger/T_Ranger_3_BaseColor.png"), "nor": _RN, "size": 512,
                 "cream": (0.3, 0.27, 0.23)},                                                # 바랜 삼베 천
    "ranger_wine": {"diff": _RT, "nor": _RN, "size": 512, "green": (0.42, 0.16, 0.15), "cream": (0.4, 0.36, 0.31)},   # 검붉은 천
    "ranger_slate": {"diff": _RT, "nor": _RN, "size": 512, "green": (0.2, 0.21, 0.24), "cream": (0.24, 0.23, 0.22)},  # 잿빛 천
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

# g1.3.111 평타·대시·스킬 동작 더하기(성훈 님 12-21 「다른 모션들을 보고 더 만들어 봐」): Mesh2Motion 칼·도끼·지팡이 동작.
# tools/assets/add_anims.py가 이미 구운 hero_m.glb에 옮겨 붙인다(m2m_export.py로 먼저 glb로 굽기).
M2M_EXTRA = {
    "jump_attack": "combat/melee/animation-human-jump-attack.blend",
    "air_vertical": "combat/melee/animation-human-sword-attack-air-vertical.blend",
    "one_hand_combo": "combat/melee/animation-human-one-hand-slash-combo.blend",
    "sword_dash_rm": "combat/melee/animation-human-sword-dash_RM.blend",
    "sword_combo": "combat/melee/animation-human-sword-regular-combo.blend",
    "staff_spin": "combat/melee/animation-human-staff-spin.blend",
    "staff_combo": "combat/melee/animation-human-staff-combo.blend",
    "dual_cross": "combat/melee/animation-human-dual-wield-cross-slash.blend",
    "sword_attack_rm": "combat/melee/animation-human-sword-attack_RM.blend",
    "chop_tree": "activities/animation-human-chop-tree.blend",
    "chop_wood": "activities/animation-human-chop-wood.blend",
    "dodge_back": "combat/defense/animation-human-dodge-back_RM.blend",
    "m2m_ground_pound": "abilities/animation-human-attack-ground-pound.blend",
    "two_hand_blast": "abilities/animation-human-two-hand-blast.blend",
    # g1.3.114 길잡이(활)·점등사(지팡이) 동작
    "bow_idle": "combat/ranged/animation-human-bow.blend",
    "bow_pull": "combat/ranged/animation-human-bow-pull.blend",
    "bow_hold": "combat/ranged/animation-human-bow-pull-hold.blend",
    "bow_release": "combat/ranged/animation-human-bow-release.blend",
    "spell_enter": "abilities/animation-human-spell-simple-enter.blend",
    "spell_idle": "abilities/animation-human-spell-simple-idle.blend",
    "spell_shoot": "abilities/animation-human-spell-simple-shoot.blend",
    "spell_exit": "abilities/animation-human-spell-simple-exit.blend",
    "power_up": "abilities/animation-human-power-up.blend",
    "levitate_idle": "abilities/animation-human-levitate-idle.blend",
    "roll_rm": "locomotion/animation-human-roll_RM.blend",
    "backflip": "locomotion/animation-human-backflip.blend",
    # g1.3.115 파수꾼 E 잿빛 방벽: 대검을 앞에 세워 버팀
    "defend": "combat/defense/animation-human-defend.blend",
    # g1.3.124 길잡이·점등사 달리기·피하기 후보(성훈 님 12-21 「뛰는 모션 심각, 구르는 거 좀 그런데」)
    "rifle_run": "combat/ranged/animation-human-rifle-run.blend",
    "m2m_sprint": "locomotion/animation-human-sprint.blend",
    "run_stealth": "locomotion/animation-human-run-stealth.blend",
    "slide_start": "locomotion/animation-human-slide-start.blend",
    "slide": "locomotion/animation-human-slide.blend",
    "slide_exit": "locomotion/animation-human-slide-exit.blend",
    "dodge_left_rm": "combat/defense/animation-human-dodge-left_RM.blend",
    "m2m_jog": "locomotion/animation-human-jog.blend",
}
ANIMS_EXTRA = [(k, "m_" + k) for k in M2M_EXTRA]

UAL1 = ("tilakverse-assets", "quaternius/universal-animation-library/Unreal-Godot/UAL1.glb")
UAL2 = ("tilakverse-assets", "quaternius/universal-animation-library-2/Unreal-Godot/UAL2.glb")

# 섞어 만드는 동작(anim_blend.py): (게임 안 이름, (출처, 원래 이름) A, (출처, 원래 이름) B, B 비율, 골반 출렁임 배율)
BLENDS = [
    # g1.3.35 대검 달리기: 묵직한 장병기 달리기 + 질주 반반 → 제 속도 5.8m/s, 6.4m/s에서 초당 2.9걸음·한 걸음 2.2m,
    # 엉덩이 출렁 6.5cm(옛 Jog 25cm). 사람이 6m/s로 달릴 때 박자·보폭과 같다.
    ("run_heavy", (("m2m", "polearm_run"), ""), (UAL1, "Sprint_Loop"), 0.5, 0.7),
    # g1.3.40 대장장이 망치질: 곡괭이질(땅까지 내리찍고 몸이 쏠림)에 서기를 45% 섞어 → 모루 높이에서 짧게 내리침, 박자는 곡괭이질 그대로
    ("hammer", (UAL2, "Mining_Loop"), (UAL1, "Idle_Loop"), 0.45, 1.0, True),
]
# 고리가 아닌 동작에서 가운데만 떼어 고리로(g1.3.40): 게임 안 이름 → (시작, 끝) 비율.
# 무릎 꿇고 고치기는 서기 → 꿇기 → 고치기 → 일어서기가 한 동작이라, 그대로 되풀이하면 앉았다 섰다 하며 걷는 듯 보였다(성훈 님 「모션도 이상해」).
TRIMS = {"kneel_fix": (0.24, 0.76)}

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
    # 야영지 사람들(g1.3.3) — 앉기·말하기·팔짱·등불 들기·무릎 꿇고 고치기·두리번 (망치질은 BLENDS)
    (UAL1, "GroundSit_Idle_Loop", "sit_ground"),
    (UAL1, "Sitting_Talking_Loop", "sit_talk"),
    (UAL1, "Idle_Talking_Loop", "talk"),
    (UAL2, "Idle_FoldArms_Loop", "fold_arms"),
    (UAL2, "Idle_Lantern_Loop", "lantern"),
    (UAL1, "Fixing_Kneeling", "kneel_fix"),
    (UAL1, "Idle_LookAround_Loop", "look_around"),
    # g1.3.40 사람마다 할 일 돌려 가며(쉬기 ↔ 몸짓): 앉아 쉼·끄덕임 · 지쳐 섬 · 난간에 기댐 · 마심 · 붕대 감기 · 쪼그려 앉음
    (UAL1, "Sitting_Idle_Loop", "sit_idle"),
    (UAL1, "Sitting_Nodding_Loop", "sit_nod"),
    (UAL1, "Idle_Tired_Loop", "tired"),
    (UAL2, "Idle_Rail_Loop", "rail"),
    (UAL1, "Drink", "drink"),
    (UAL2, "Bandage_Loop", "bandage"),
    (UAL1, "Crouch_Idle_Loop", "crouch"),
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

# 환경 모델(Poly Haven 1k): 게임 안 이름 → (저장소, 폴더, 삼각형 상한, 질감 크기)
# g1.3.82(원인 기준서 6번): 예전엔 700~2400개로 깎아(원본의 1~10%) 모서리가 각지고 스캔 모양이 뭉개졌다 →
# 원본이 상한보다 적으면 원본 그대로, 큰 스캔(수만~수십만 개)만 상한까지. 먼 거리는 Godot 자동 LOD(generate_lods)가 줄인다.
# 질감은 512 → 1024(가까이 당기면 512는 흐림 — 실험상 기본 줌에서는 +4%라 화면 전체 수치보다 확대 화면을 위해서).
MODELS = {
    "rock_dark_a": ("polyhaven-models-nature-5", "rock_09", 12500, 1024),
    "rock_dark_b": ("polyhaven-models-nature-5", "rock_07", 15000, 1024),
    "rock_moss_set": ("polyhaven-models-nature-5", "rock_moss_set_01", 16000, 1024),
    "rock_grey": ("polyhaven-models-nature-3", "moon_rock_03", 5600, 1024),
    "boulder_big": ("polyhaven-models-nature-3", "namaqualand_boulder_04", 16000, 1024),
    "stump": ("polyhaven-models-nature-5", "tree_stump_01", 12000, 1024),
    "fallen_log": ("polyhaven-models-nature", "dead_tree_trunk", 12000, 1024),
    "barrel": ("polyhaven-models-containers-and-storage", "wine_barrel_01", 10900, 1024),
    "crate": ("polyhaven-models-containers-and-storage", "wooden_crate_01", 6600, 1024),
    "chest": ("polyhaven-models-containers-and-storage", "treasure_chest", 20000, 1024),
    "lantern": ("polyhaven-models-lighting", "wooden_lantern_01", 8400, 1024),
    "fire_pit": ("polyhaven-models-architecture", "stone_fire_pit", 3900, 1024),
}
# 가장자리 바위 띠용 아주 가벼운 판(같은 모델, 삼각형 더 적게)
EDGE_MODELS = {
    "rock_dark_a_lo": ("rock_dark_a", 500),
    "rock_dark_b_lo": ("rock_dark_b", 500),
    "rock_grey_lo": ("rock_grey", 450),
}

# 폐허·잔해·룬 유물(ruins_kit.py가 Blender로 직접 지음, 외부 자료 없음): 이름 → 삼각형 상한(넘으면 줄임).
RUINS = {
    # g1.3.202 거점 마을(settle_kit.py). 집·등탑·담·샘(st_house_* · st_lamptower* · st_ringgate · st_well · st_fence)은 가지 claude/town-era-style-wip의 town_kit.py로 지은 것을 구운 채로 가져옴
    # 들판의 상징물(12-22 이름과 배경 맞추기, land_kit.py)
    "ld_wheel": 3200, "ld_nets": 2400, "ld_boat": 2200, "ld_sheaves": 5200, "ld_scare": 1200, "ld_ladder": 2600, "ld_barricade": 3600, "ld_beacon": 2800, "ld_fruit_a": 4600, "ld_fruit_b": 4000, "ld_char": 420, "ld_char_b": 460,
    "st_kiln": 7000, "st_brickrow": 900,
    # g1.3.207 곳마다 다른 한가운데
    "st_ringseat": 900, "st_oilstand": 5200, "st_maptable": 2200, "st_windbreak": 1900, "st_stove": 900, "st_longtable": 4200,
    "st_sorter": 3600, "st_transit": 1700, "st_stakes": 500, "st_wares": 4200,
    # 물 긷기·짐 싣기(12-23): 손수레·짐 받침·자루·마른풀 단·물동이·물통
    "st_handcart": 1400, "st_pallet": 320, "load_sack": 320, "load_hay": 3400, "st_pail": 760, "st_trough": 520,
    # g1.3.208 하늬재 망명 성채(hold_kit.py)
    "hd_wall": 4200, "hd_bastion": 5200, "hd_gate": 11000, "hd_beacon": 22000, "hd_row_a": 9000, "hd_row_b": 6500,
    "hd_seat": 5200, "hd_wallmap": 900, "hd_lampbed": 5200, "hd_copper": 3800, "hd_register": 3000, "hd_lamppost": 900, "hd_drill": 4000,
    # g1.3.178 꺼진 등불 수도원(abbey_kit.py)
    "ab_lamptower": 15000, "ab_pillar": 300, "ab_table": 1200, "ab_partition": 400, "ab_bed": 400, "ab_urns": 1000, "ab_urnrack": 3300, "ab_desk": 900, "ab_shelf": 1700, "ab_lectern": 300, "ab_beacon": 3000, "ab_hearth": 900, "ab_lamppost": 500, "ab_mill": 2000, "ab_slab": 700, "ab_niche": 400,
    "ab_plinth_a": 2600, "ab_plinth_b": 2600, "ab_plinth_end": 1400, "ab_sunring": 1700, "ab_wickrack": 3000, "ab_reaper": 1300, "ab_conduit": 400, "ab_lampshelf": 2600, "ab_fallring": 1300, "ab_drift": 400,
    "ab_sunmark": 500, "ab_cloth": 400, "ab_reliquary": 1300, "ab_rib": 900, "ab_ashvat": 900,
    # g1.3.210 네임드가 지닌 물건(named_kit.py)
    "nm_millstone": 9000, "nm_pot": 9000, "nm_ledger": 9000, "nm_climber": 9000, "nm_crowpole": 9000, "nm_gravestone": 9000, "nm_halo": 9000, "nm_wick": 9000, "nm_watchlamp": 9000, "nm_yoke": 9000, "nm_ember": 9000, "nm_quarry": 9000, "nm_urns26": 9000, "nm_t_mill": 9000, "nm_t_ring": 9000, "nm_t_stone": 9000, "nm_t_urn": 9000, "nm_t_block": 9000,
    "nm_h_crowpole": 9000, "nm_h_ladle": 9000, "nm_h_shovel": 9000, "nm_h_lamppole": 9000, "nm_h_lamp": 9000,   # g1.3.405 손에 쥔 것
    "nm_c_wolfhood": 6000, "nm_h_bonepipe": 5000, "nm_halters": 12500,   # 피리 부는 이벤
    "nm_h_doorbar": 5000, "nm_w_tools": 6000, "nm_c_permit": 5000, "nm_c_teller": 5000, "nm_c_plate": 5000, "nm_c_cage": 7500, "nm_c_sawcrown": 5000, "nm_c_shieldhat": 5000, "nm_c_miner": 5000, "nm_c_listen": 5000, "nm_c_stack": 5000, "nm_c_houndskull": 5000, "nm_c_bucket": 5000, "nm_c_plume": 5000, "nm_c_furcap": 5000, "nm_c_brazier": 5000, "nm_c_deedbox": 5000, "nm_c_folded": 5000, "nm_c_crest": 5000, "nm_c_arrows": 5000, "nm_c_key": 5000, "nm_c_millsack": 5000, "nm_c_potlid": 5000, "nm_c_nest": 5000, "nm_c_abacus": 5000, "nm_c_claymask": 5000, "nm_c_taper": 5000, "nm_c_widehat": 5000, "nm_c_chimney": 5000, "nm_c_halfcut": 5000, "nm_c_shardveil": 5000, "nm_c_braids": 5000, "nm_c_spyglass": 5000, "nm_h_weight": 5000, "nm_h_crowbar": 5000, "nm_h_hook": 5000, "nm_h_sawblade": 5000, "nm_h_boss": 5000, "nm_h_pick": 5000, "nm_h_drawhook": 10000, "nm_h_axe": 5000, "nm_h_firebasket": 5000, "nm_h_stamp": 5000, "nm_h_maul": 5000, "nm_h_flourpeel": 5000, "nm_h_chisel": 5000, "nm_h_censer": 5000,   # g1.3.490 이름 있는 적의 머리와 무기
    "nm_w_duct_cold": 9000, "nm_w_duct_mild": 6000, "nm_w_duct_hot": 6000, "nm_w_roomlamp": 1500, "nm_w_bedding": 2500,   # g1.3.580 도관 방·아이들 방
    # g1.3.556 떠도는 사람 아홉(named_gear_b.py)
    "nm_c_lintel": 5000, "nm_h_boom": 5000, "nm_permits": 9000, "nm_c_goggle": 5000, "nm_h_billspike": 5000, "nm_sandsack": 9000, "nm_c_shroud": 5000, "nm_h_lid": 5000, "nm_coffin": 9000, "nm_c_quills": 5000, "nm_h_pen": 5000, "nm_scrolls": 9000, "nm_c_ashbowl": 5000, "nm_h_ashrake": 5000, "nm_ashurn": 9000, "nm_c_threelamp": 5000, "nm_h_rail": 5000, "nm_axle": 9000, "nm_c_lockface": 5000, "nm_h_knocker": 5000, "nm_doorleaf": 9000, "nm_c_net": 8500, "nm_h_oar": 5000, "nm_hullribs": 9000, "nm_c_chainmaw": 5000, "nm_h_chainball": 9500, "nm_coils": 9000, "nm_t_bill": 5000, "nm_t_wheel": 8000,
    # g1.3.563 던전과 균열 깊은 곳의 넷(named_gear_c.py)
    "nm_c_crust": 5000, "nm_h_greatpick": 5000, "nm_wallslab": 9000, "nm_c_earhorn": 5000, "nm_h_tamper": 7000, "nm_kegs": 14500, "nm_t_pouch": 5000, "nm_c_firstface": 5000, "nm_h_gravestake": 5000, "nm_firstbody": 9000, "nm_c_surveyhat": 5000, "nm_h_transit": 5000, "nm_bells": 9000,
    # 새 땅의 이름 있는 적(named_gear_d.py, g1.3.690)
    "nm_c_muzzle": 6000, "nm_h_catchpole": 9000, "nm_leashes": 40000, "nm_c_tagcrown": 22000, "nm_h_padlock": 18000, "nm_chaincape": 14000, "nm_t_chainfence": 21000, "nm_t_tag": 1500,
    # 짐승과 등의 넷째 기술이 던지는 것(named_gear_n.py, g1.3.803)
    "nm_t_oldbone": 2200, "nm_t_icedrop": 1200, "nm_t_spore": 1500,
    "nm_t_saltpost": 20000, "nm_t_spine": 800, "nm_t_saw": 3000,   # 우두머리급의 다섯째 기술(named_gear_o.py, g1.3.814)
    # 이름만 빌려 서 있던 자리(named_gear_l.py, g1.3.750)
    "nm_c_slithood": 9000, "nm_h_shadehook": 9000, "nm_cracklamps": 14000, "nm_t_shade": 1800, "nm_c_crysbrow": 9000, "nm_h_crysbow": 9000, "nm_hawkstand": 14000, "nm_t_hawk": 2500, "nm_t_crystrap": 5500, "nm_t_crysarrow": 2500, "nm_c_queenjaw": 9000, "nm_h_queensting": 9000, "nm_queenwings": 14000, "nm_t_hivecell": 2500, "nm_c_numface": 9000, "nm_h_rollrod": 9000, "nm_o_rollbook": 6000, "nm_numrack": 14000, "nm_t_numplate": 2500, "nm_c_pitcap": 9000, "nm_h_pitprop": 9000, "nm_basestone": 14000, "nm_t_kingframe": 9200, "nm_t_kingleaf": 5600, "nm_t_kingbar": 900, "nm_t_deedcase": 14000, "nm_t_ticket1": 4000, "nm_t_ticket2": 4000, "nm_t_ticket3": 4000,   # 나머지 다섯(named_gear_m.py, g1.3.758)
    "nm_c_sheave": 9000, "nm_h_counter": 14500, "nm_tollchest": 14000, "nm_t_counter": 4000, "nm_c_wickdish": 9000, "nm_h_oilcan": 7000, "nm_oiljars": 16000, "nm_t_lampdish": 2500, "nm_c_dialface": 9000, "nm_h_press": 9000, "nm_ordertape": 16000,
    # 얼음 갇힌 저수조(named_gear_g.py, g1.3.695)
    "nm_lampcatch": 13000, "nm_c_frosthood": 6500, "nm_h_auger": 5000, "nm_t_drownlamp": 3000, "nm_t_icehook": 1500,
    # 대공동 외곽(named_gear_f.py, g1.3.692)
    "nm_packtower": 12000, "nm_c_browstrap": 6000, "nm_h_waylamp": 6000, "nm_t_bale": 3000, "nm_o_rowshield": 9000, "nm_c_rowhelm": 7000, "nm_h_rowblade": 3500, "nm_rowlinks": 11000,
    # 무너진 나라의 터(named_gear_e.py, g1.3.691)
    "nm_c_plumeless": 7000, "nm_h_flagpole": 10000, "nm_flagcase": 10000, "nm_t_banner": 4000, "nm_c_oathband": 9000, "nm_o_oathdoor": 9000, "nm_h_gravesword": 4000, "nm_oathspade": 12000, "nm_t_doorshard": 1000, "nm_t_grave": 7000,
    # 예산표에서 빠져 있던 것(g1.3.783): 지은 삼각형 그대로
    "nm_c_goldjaw": 4000, "nm_c_knockercrown": 5500, "nm_c_wethood": 3500, "nm_chaindrum": 16500, "nm_gatekeys": 13000, "nm_h_brandpole": 3000, "nm_h_gatebeam": 13000, "nm_h_rakehook": 6500, "nm_t_log": 1000, "nm_t_skin": 1500, "nm_waterskins": 10500,
    # g1.3.231 드랄의 옥탑 · 들판 네임드 둘 · 촛농 사제
    # g1.3.479 같은 몸을 쓰는 이름 있는 적 열하나의 등짐
    "nm_scrap": 9000, "nm_plates": 16500, "nm_props": 9000, "nm_scales": 9000, "nm_planks": 9000, "nm_bucket": 9000, "nm_standard": 9000, "nm_logs": 9000, "nm_collars": 9000, "nm_winder": 13500, "nm_shackles": 9000, "nm_horn": 9000, "nm_tally": 9000,
    "nm_glass": 9000, "nm_debts": 9000, "nm_candles": 9000, "bw_cover_a": 1400, "bw_cover_b": 1700, "bw_cover_c": 1500, "bw_relay": 900,
    "ruin_wall_tall": 3800, "ruin_wall_half": 3200, "ruin_wall_mid": 1800, "ruin_wall_low": 1100, "ruin_wall_window": 3500,
         "ruin_corner": 2000, "ruin_tower": 16000, "rubble_a": 1400, "rubble_b": 1800, "ruin_beam": 400,
         "curb_stones": 600, "rune_stone": 1600, "conduit_frag": 1000, "rune_lamp": 1600,
         "statue_buried": 4000, "palisade": 1800, "camp_gate": 9400, "camp_tent": 3000,
         "fallen_bastion": 30000,   # 무너진 나라의 등탑 보루(fallen_kit.py, g1.3.262) — giant_keep 자리
         "anc_ring": 2400, "anc_pylon": 1200, "anc_conduit": 1400, "anc_rib": 1100,   # 들판 가장자리 고대 문명 잔해(fallen_kit.py)
         "giant_keep": 29000,   # 무너진 성(castle_kit.py, g1.3.95 시안 a05)
         "giant_tree_a": 19000, "giant_tree_b": 19000, "giant_tree_c": 19000,   # 이끼 낀 거목(tree_kit.py, g1.3.96 시안 a02)
         "ore_cliff": 32000,   # 광맥 절벽(cliff_kit.py, g1.3.97 시안 a08)
         # 지하 필드(under_kit.py, 12-21 지하 컨셉 기준서 v1)
         "strata_wall_a": 9000, "strata_wall_b": 10000, "strata_wall_c": 7000, "great_conduit": 3200,
         "scaffold": 2600, "hang_roots": 4200, "sunken_house": 4500,
         "cave_pool": 5000,
         # 잿불 야영지(camp_kit.py, g1.2.0)
         "camp_hearth": 16000, "rune_menhir": 14000, "rune_menhir_b": 16500, "camp_lodge": 15200, "archive_hut": 12650, "smithy": 7000, "merchant_wagon": 2600,
         "camp_well": 2000, "fort_wall": 2700, "fort_wall_low": 1350, "weapon_rack": 500,
         "log_bench": 300, "flagstones": 600, "grass_tuft": 120, "grass_short": 100,
         "firewood": 2000, "hide_rack": 900, "cauldron": 1400, "sacks": 1000,   # 야영지 살림(g1.3.24)
         # 묘역 던전 꾸밈(crypt_kit.py, g1.3.2)
         "grave_slab": 300, "grave_mound": 700, "crypt_candles": 700, "sarcophagus": 600, "broken_column": 900,
         "dirt_heap": 1800, "wall_slump": 2400, "column_stub": 500, "ledger_stone": 600, "crypt_entrance": 2000, "great_pillar": 4200, "crypt_stair": 6900,
         # 길가 이야기 소품(road_kit.py, g1.3.6)
         "cart_wreck": 3200, "cairn": 900, "wayside_shrine": 1400, "banner_pole": 900, "traveler_pack": 1200,
         "ward_post": 900, "grave_marker": 700,
         # 성문 앞 마당(g1.3.11)
         "rune_fountain": 1600,
         # 재로 굳은 시체(ash_kit.py, g1.3.39 — UAL1 마네킹 자세를 굳혀 다시 지음)
         "ash_lying_a": 1700, "ash_lying_b": 1700, "ash_kneel": 1700, "ash_crawl": 1700, "ash_huddle": 1700,
         # 고대 룬 공학 유적·빛나는 자연(runetech_kit.py, g1.3.59 판타지 배경 시범)
         "rt_shard": 3000, "rt_ring_gate": 2400, "rt_ring_inner": 1400, "rt_core": 600, "rt_vein": 1600,
         "crystal_cluster_a": 400, "crystal_cluster_b": 300,
         # 세계 넓히기(world_kit.py, g1.3.61): 약탈자 감옥·광산·뒤틀린 땅·작은 심연 균열·봉인 금고·광맥
         "cage": 2400, "mine_support": 900, "mine_cart": 1800, "mine_entrance": 4200,
         "twist_spike": 900, "twist_spike_b": 1400, "rift_crack": 3600, "vault_door": 3200, "ore_vein": 1400,
         # 잿불 야영지 2판(camp_kit2.py, g1.3.77): 고대 룬 고리 바닥·담 변형·모서리 망루·행상인 천막·순례자 제단·살림 — g1.3.89 담·망루·문은 쌓은 돌 성벽(삼각형 늘림)
         "camp_ring": 40000, "fort_wall_b": 2950, "fort_tower": 9900, "merchant_tent": 3400, "pilgrim_shrine": 1250,
         "ore_pile": 720, "laundry_line": 260, "garden_rows": 1250,
         # R1 잿빛 폐허 성읍·농가 가장자리(town_kit.py, g1.3.129 — 시안 a01·a07, 월드 설계 v2 8장)
         # g1.3.131: 집·등·우물·아치를 잿빛 황혼 시대 양식으로 다시 지음(목골조 = 중세 금지) + 합금판 울타리
         "town_house_a": 5600, "town_house_b": 5700, "town_corner": 2600, "town_arch": 2600, "town_lamp": 1100,
         "town_lamp_b": 1500, "town_well": 1200, "town_fence": 460, "town_fence_b": 620, "field_dead": 4600, "hay_rot": 520,
         "ash_brazier": 600}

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
    "plank": ("polyhaven-textures-wood-2", "old_planks_02"),   # 야영지 판자 지붕·벽(g1.3.79부터 모델 UV — 결 방향)
    "rough_wood": ("polyhaven-textures-wood-3", "rough_wood"),   # 깎은 목재 기둥·들보(g1.3.79, 나무껍질 대신)
    "stone_block": ("polyhaven-textures-stone-3", "rock_08"),    # 따로 쌓은 돌 하나 = 통돌(g1.3.79, 돌벽 질감은 '돌 안의 돌')
    # g1.3.84: 고대 룬 고리·화톳불 받침 돌 한 덩이(이끼 낀 검은 바위 면). 예전 rt_floor·rt_stone은 판석 바닥 질감(줄눈 있는
    # monastery_stone_floor)이라 판 하나 안에 돌 여러 개가 비쳐 '그림 붙인 판'처럼 읽혔다
    "ancient_stone": ("polyhaven-textures-stone-2", "lichen_rock"),
}
BARK = ("ambientcg-materials-bark", "Bark001")
