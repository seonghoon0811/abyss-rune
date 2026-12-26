class_name CharacterModel
extends Node3D
## 주인공 모델(광전사·남: g1.3.88부터 MakeHuman 실사 몸 + 방랑자 차림 + 기운 망토) + 동작 + 손에 든 대검.
## 몸·질감은 tools/assets/build_assets.py build --only hero_mh 로 굽는다(동작 묶음은 예전 hero_m.glb — --only hero).
## 모델 정면은 +Z라서 안쪽에서 90° 돌려 ActorView 규칙(정면 +X)에 맞춘다.
## 동작 이름은 tools/assets/sources.py ANIMS의 오른쪽 이름(idle, walk, heavy_a …).

const ACTOR_LAYER := 1 << 1   ## 몸 층(2번, g1.3.56): 바닥 자국(Decal)은 이 층을 칠하지 않는다
const HERO_LAYER := 1 << 2    ## 주인공 층(3번, g1.3.83): 허리 등불 빛이 제 몸(0.1m 옆)을 하얗게 태우지 않게 — 등불 빛만 이 층을 뺀다. 바닥 자국도 안 묻음
const SCENE: PackedScene = preload("res://assets/characters/hero_m.glb")   ## 동작 묶음(예전 주인공 몸 + 동작 61개) — 모든 사람 몸이 같이 씀
## 주인공 몸(g1.3.88, 컨셉 대조표 6줄 · 시안 full_warrior_m): MakeHuman CC0 실사 몸 + 방랑자 차림(두건 목도리·누빈 웃옷·가죽끈·
## 팔 보호대·쇠 무릎 덮개·긴 장화) + 기운 망토(망토 뼈). tools/assets/hero_mh.py. 뼈대가 hero_m과 같아 동작은 SCENE 묶음을 붙인다
const HERO_BODY: PackedScene = preload("res://assets/characters/hero_mh.glb")
const GHOUL: PackedScene = preload("res://assets/characters/ghoul_m.glb")   ## 룬 감염자 몸(동작 없음 — 주인공 동작 묶음을 같이 씀)
## 지상 밤짐승(g1.3.27): Mesh2Motion 여우 뼈대·동작(CC0). 몸 glb + 동작 glb 하나씩(같은 뼈대라 트랙 경로가 같다) →
## 우리 동작 이름(z_idle·z_walk·z_run·beast_bite·hit_chest·death_a/b)으로 묶음 하나를 지어 모든 짐승이 같이 씀.
const BEAST: PackedScene = preload("res://assets/characters/beast/beast.glb")
const BEAST_FUR: Texture2D = preload("res://assets/characters/beast/beast_fur.png")
const BEAST_ANIMS := {
	"z_idle": "res://assets/characters/beast/anim_idle.glb", "z_walk": "res://assets/characters/beast/anim_walk.glb",
	"z_run": "res://assets/characters/beast/anim_run.glb", "beast_bite": "res://assets/characters/beast/anim_bite.glb",
	"hit_chest": "res://assets/characters/beast/anim_shake-off.glb", "death_a": "res://assets/characters/beast/anim_death.glb",
	"death_b": "res://assets/characters/beast/anim_death.glb", "z_alert": "res://assets/characters/beast/anim_idle-alert.glb",
	"z_howl": "res://assets/characters/beast/anim_howl.glb",
}
static var _beast_lib: AnimationLibrary
static var _beast_mat: StandardMaterial3D
## 여우 뼈대 몸 변형(g1.3.129, 6단계 월드 v1 세력표 · 몬스터 종류 전수표 v1): 같은 뼈대라 밤짐승 동작 묶음을 같이 쓴다.
## 몸 모양·덧붙인 것(쇠 목줄·뼈판 갈기·결정 비늘)은 tools/assets/beast_variants.py가 여우 몸을 고쳐 굽는다.
const BEAST_DIR := "res://assets/characters/beast/"
const BEAST_MOVES := "res://assets/characters/beast/beast_moves.res"
const BOSS_MOVES := "res://assets/characters/boss_moves.res"
const HEARTH_MOVES := "res://assets/characters/hearth_moves.res"   ## 모닥불가에서 일어서는 동작(g1.3.400, tools/assets/forge/hearth.py)
const LIE_MOVES := "res://assets/characters/lie_moves.res"   ## 누워 자는 동작(tools/anim/lie_moves.gd)
const LIFE_MOVES := "res://assets/characters/life_moves.glb"
const BEAST_VARIANTS := ["night_beast", "hound", "chain_hound", "beast_alpha", "rift_beast", "crystal_predator",
	"beast_howler", "beast_mane", "beast_hunger", "beast_barq", "beast_ear", "beast_reed", "beast_cliff", "beast_den", "beast_cinder", "beast_salt", "beast_deer", "beast_boar", "beast_root", "beast_cub", "beast_bridle", "beast_stag"]   # beast_howler부터 = 이름 있는 짐승의 제 몸(g1.3.481·607·837)
## 새로 빚은 짐승(tools/assets/beast_kit.py)의 눈구멍 자리: 머리 뼈에서 [앞, 위, 옆] ÷ 몸길이(엉덩이~머리). 표에 없는 몸 = 옛 여우 머리
const BEAST_EYES := {"night_beast": [0.112, 0.004, 0.043], "hound": [0.112, 0.004, 0.041], "chain_hound": [0.112, 0.004, 0.047],
	"beast_alpha": [0.112, 0.004, 0.046], "rift_beast": [0.112, 0.004, 0.043], "crystal_predator": [0.114, 0.004, 0.047],
	"beast_howler": [0.052, 0.122, 0.042], "beast_mane": [0.112, 0.004, 0.049], "beast_hunger": [0.112, 0.004, 0.048],
	"beast_barq": [0.112, 0.004, 0.046], "beast_ear": [0.112, 0.004, 0.042], "beast_reed": [0.112, 0.004, 0.05], "beast_cliff": [0.112, 0.004, 0.048],
	"beast_den": [0.112, 0.004, 0.052], "beast_cinder": [0.112, 0.004, 0.043], "beast_salt": [0.112, 0.004, 0.05],
	"beast_deer": [0.01, 0.276, 0.043], "beast_boar": [0.053, -0.114, 0.05],
	"beast_root": [0.112, 0.004, 0.052], "beast_cub": [0.112, 0.004, 0.048], "beast_bridle": [0.112, 0.004, 0.044], "beast_stag": [0.104, 0.008, 0.037, 0.5]}   # 넷째 = 눈 크기(없으면 1): 풀 뜯는 짐승은 눈이 작게 박힌다
## 새 몸 틀(g1.3.129): 몸·뼈대·동작이 glb 하나에 든 몸 — ⑥ 고대 기계(파수병·룬 핵 드론·공명 기계·파수 거상),
## ⑦ 결정·그림자 덩어리(공명체·균열의 어미). tools/assets/creature_kit.py가 Blender로 짓고 동작까지 굽는다.
## 동작 이름은 감염자와 같은 이름(z_idle·z_walk·z_run·hit_chest·death_a·death_b) + 몸마다 공격(atk_*)·기술(skill_*).
const RIG_DIR := "res://assets/characters/creatures/"
const RIG_BODIES := ["drone", "resonator", "resonant", "rift_mother", "aque_eater", "lamp_eater", "colossus_41", "rust_mother", "puff_lamp", "half_giant", "grease_unit", "ember_eater", "swarm_mother", "gate_warden", "frost_lamp"]   # tools/assets/creature_kit.py
## 까마귀 동작 묶음(tools/anim/crow_moves.gd): 날갯짓 한 바퀴 위에 몸·날개·목을 얹어 구운 서기·걷기·맞기·떨어지기와
## 검은 깃 어미의 제 동작(mc_*). 예전에는 죽을 때 날아오르고 기술마다 같은 날갯짓이 나왔다(g1.3.834).
const CROW_MOVES := "res://assets/characters/animals/crow_moves.res"
## 몸 = tools/assets/crow_kit.py(깃 한 장씩 붙인 몸, g1.3.836)
const CROWS := {"crow": "res://assets/characters/animals/crow_carrion.glb", "crow_mother": "res://assets/characters/animals/crow_mother.glb"}
static var _crow_mats := {}
## 야영지 사람들(g1.3.3 → g1.3.40 9종): 농부·사냥꾼 옷 조각을 섞어 입고 머리카락·수염·두건·옷 색이 저마다 다름
## (tools/assets/sources.py NPCS). 동작은 주인공 묶음(앉기·말하기·망치질 …)
const CAMP_M: PackedScene = preload("res://assets/characters/camp_m.glb")
const CAMP_F: PackedScene = preload("res://assets/characters/camp_f.glb")
const NPC_BODIES := {
	# 야영지 사람(g1.3.68): MakeHuman 실사 몸 세 벌 — 남자(짧은 머리·가죽 조끼) · 두건 쓴 남자 · 여자(머릿수건·긴 치마).
	# 지도 데이터의 몸 이름(npc_m … npc_f4)은 그대로 두고 새 몸으로 잇는다. 사람마다 옷·살갗·머리 색은 tint·look으로 곱한다.
	# (옛 Quaternius 몸 npc_*.glb는 build_assets 'npc' 단계 결과로 남아 있으나 게임은 더 쓰지 않는다)
	"npc_m": CAMP_M,
	"npc_m2": CAMP_M,
	"npc_m3": CAMP_M,
	"npc_m4": CAMP_M,
	"npc_hood": CAMP_M,
	"npc_f": CAMP_F,
	"npc_f2": CAMP_F,
	"npc_f3": CAMP_F,
	"npc_f4": CAMP_F,
	# g1.3.87(컨셉 대조표 6줄 — 예전엔 모두 타이츠 '쫄쫄이' 몸): 방랑자 긴 외투(시안 i04b·i05b) · 두건 + 외투(발굴꾼) ·
	# 가죽 앞치마(대장장이) · 깊은 두건·긴 옷(가면 행상인, 시안 j03) · 늙은 여자·긴 옷(횃불지기 세라, 시안 j01)
	"npc_coat_m": CAMP_M,
	"npc_coat_f": CAMP_F,
	"npc_dig": CAMP_M,
	"npc_smith": CAMP_M,
	"npc_merchant": CAMP_M,
	"npc_elder": CAMP_F,
	# 아이(g1.3.202): 몸 원본은 어른과 같고 키를 줄이면서 머리·손은 덜 줄인다(CHILD_BONES) — 어른을 통째로 줄이면 난쟁이로 보인다
	"npc_child_f": CAMP_F,
	"npc_child_m": CAMP_M,
	# 사람 적(g1.3.66): MakeHuman 실사 몸 + 거친 웃옷·가죽 자락·장화 — 약탈자는 두건·어깨 천, 노예상은 맨머리
	"raider_mh": preload("res://assets/characters/raider_mh.glb"),
	"slaver_mh": preload("res://assets/characters/slaver_mh.glb"),
	# 사람 뼈대 적 새 몸(g1.3.129, tools/assets/mh_foes.py): 묘역의 문지기·갱도의 감독관 모르크(보스) · 룬 사제 망자 · 석궁수
	"foe_gatekeeper": preload("res://assets/characters/foe_gatekeeper.glb"),
	"foe_morc": preload("res://assets/characters/foe_morc.glb"),
	"foe_priest": preload("res://assets/characters/foe_priest.glb"),
	"foe_xbow": preload("res://assets/characters/foe_xbow.glb"),
	# 꺼진 등불 수도원(지상 던전 기준서 v1 4장): 등불지기 망자 · 보스 마지막 등불지기 오르엔
	"foe_lamp_husk": preload("res://assets/characters/foe_lamp_husk.glb"),
	"foe_lampkeeper": preload("res://assets/characters/foe_lampkeeper.glb"),
	# 무너진 외성 보루의 잠식된 수비대(g1.3.178, 지상 던전 기준서 v1 5장): 바랜 수비대 외투 + 몸에 녹아 붙은 고대 합금판
	"foe_garrison_husk": preload("res://assets/characters/foe_garrison_husk.glb"),
	"foe_garrison_archer": preload("res://assets/characters/foe_garrison_archer.glb"),
	"foe_faceless_shield": preload("res://assets/characters/foe_faceless_shield.glb"),
	"foe_gatebearer": preload("res://assets/characters/foe_gatebearer.glb"),
	# 룬 결정이 끄는 몸(g1.3.409, tools/assets/rune_husks.py): 룬이 먹은 자리가 종류마다 다르다
	"foe_rune_arm": preload("res://assets/characters/foe_rune_arm.glb"), "foe_rune_pick": preload("res://assets/characters/foe_rune_pick.glb"),
	"foe_rune_yoke": preload("res://assets/characters/foe_rune_yoke.glb"), "foe_rune_stilt": preload("res://assets/characters/foe_rune_stilt.glb"),
	"foe_rune_hulk": preload("res://assets/characters/foe_rune_hulk.glb"), "foe_rune_shard": preload("res://assets/characters/foe_rune_shard.glb"),
	"foe_rune_ash": preload("res://assets/characters/foe_rune_ash.glb"), "foe_rune_dart": preload("res://assets/characters/foe_rune_dart.glb"),
	"foe_rune_crawl": preload("res://assets/characters/foe_rune_crawl.glb"), "foe_rune_twin": preload("res://assets/characters/foe_rune_twin.glb"),
	"foe_rune_host": preload("res://assets/characters/foe_rune_host.glb"),
	# 여섯째 징발군(g1.3.434, tools/assets/levy_kit.py): 한 벌로 맞춘 등갓 투구와 외투, 하는 일마다 다른 연장
	"foe_crown_shield": preload("res://assets/characters/foe_crown_shield.glb"), "foe_crown_spear": preload("res://assets/characters/foe_crown_spear.glb"),
	"foe_crown_bow": preload("res://assets/characters/foe_crown_bow.glb"),
	"foe_levy_shield": preload("res://assets/characters/foe_levy_shield.glb"), "foe_levy_bow": preload("res://assets/characters/foe_levy_bow.glb"),
	"foe_levy_catch": preload("res://assets/characters/foe_levy_catch.glb"), "foe_levy_draw": preload("res://assets/characters/foe_levy_draw.glb"),
	"foe_levy_chief": preload("res://assets/characters/foe_levy_chief.glb"), "foe_levy_clerk": preload("res://assets/characters/foe_levy_clerk.glb"),
	# 징발군 우두머리 둘의 제 몸(g1.3.544, tools/assets/levy_heads.py)
	"foe_berhan": preload("res://assets/characters/foe_berhan.glb"), "foe_sien": preload("res://assets/characters/foe_sien.glb"),
	# 고대 룬 기계(살 없는 몸, tools/assets/machine_foes.py): 파수병·파수 거상 — 사람 동작 그대로
	"foe_sentinel": preload("res://assets/characters/foe_sentinel.glb"),
	"foe_seven": preload("res://assets/characters/foe_seven.glb"),
	"foe_colossus": preload("res://assets/characters/foe_colossus.glb"),
	"foe_fort_lord": preload("res://assets/characters/foe_fort_lord.glb"),   # 얼굴 없는 영주(g1.3.669, tools/assets/fort_lord.py)
	"foe_bargon": preload("res://assets/characters/foe_bargon.glb"),   # 묘지의 군주 바르곤(g1.3.681, tools/assets/bargon.py)
	"foe_ice_lord": preload("res://assets/characters/foe_ice_lord.glb"),   # 저수조의 얼음 군주(g1.3.674, tools/assets/ice_lord.py)
	"foe_kinan": preload("res://assets/characters/foe_kinan.glb"),   # 줄을 쥔 키난(g1.3.749, tools/assets/kinan_body.py)
	"foe_shrine_priest": preload("res://assets/characters/foe_shrine_priest.glb"),   # 교단 사제장(g1.3.671, tools/assets/shrine_priest.py)
	"foe_ring_keeper": preload("res://assets/characters/foe_ring_keeper.glb"),   # 기단의 수호자(g1.3.661, tools/assets/ring_keeper.py)
}
const CHILD_SIZE := 0.67                 ## 아이 키 비율(어른 1.0 → 약 1.2m)
const CHILD_BONES := {"head": 1.3, "hand_l": 1.12, "hand_r": 1.12, "foot_l": 1.1, "foot_r": 1.1}   ## 키에 견줘 큰 곳(여섯 등신)
const GREATSWORD: PackedScene = preload("res://assets/weapons/greatsword.glb")
## 직업 무기(g1.3.114, 직업 기준서 v2): 길잡이 활(왼손)·점등사 등불 지팡이(오른손). 대검과 달리 자세 IK·열쇠 동작 없이
## 손 뼈에만 붙이고, 몸은 작가 동작(Mesh2Motion 활 당기기·주문 쏘기)이 움직인다.
## rot = 손 틀(손가락 방향·주먹 구멍·손바닥) 기준 무기 회전(도), off = 손 틀 기준 밀기(m). clip_film --kind로 맞춰 봄.
## 지팡이 rot (0,0,-15) = 자루가 주먹 구멍을 지나 손가락 쪽으로 15° 기욺(g1.3.384, 옛 60°는 자루가 손 옆을 사선으로 지나 쥔 것으로 안 보였음 —
## 성훈 님 12-23 「지팡이는 허공에 고정이고 오른손을 대충 박아 둔 것」). 동작 쪽 짝 = motion_forge.STAFF_UP.
const CLASS_WEAPONS := {
	"bow": {"scene": "res://assets/weapons/bow.glb", "side": "l", "rot": Vector3(0, 0, 0), "off": Vector3.ZERO},
	"lamp_staff": {"scene": "res://assets/weapons/lamp_staff.glb", "side": "r", "rot": Vector3(0, 0, -15), "off": Vector3.ZERO},
}
## 무기 종류별 서기·걷기·뛰기 동작(대검은 열쇠 자세 겨눔 — locomote 참고).
const KIND_MOVES := {
	# 달리기(g1.3.124, 성훈 님 12-21 「뛰는 모션 궁수 법사 심각」): 팔을 크게 흔드는 맨손 뛰기(jog)는 활·지팡이가 함께 휘둘려
	# 날뛰었다 → 두 손으로 무기를 가슴 앞에 쥔 채 뛰는 Mesh2Motion Rifle_Run(로스트아크 원거리 직업처럼 무기를 붙들고 뛴다).
	# g1.3.127 동작 대장간(tools/assets/motion_forge.py, 성훈 님 12-21 「궁수 뛰는 모션 산책 나가는 느낌」「다 겉보기용」):
	# 빌린 소총 달리기(m_rifle_run — 제 속도 3.2m/s를 1.25배로 돌려 종종걸음 + 발 미끄러짐)를 버리고 직업마다 새로 구움.
	# 길잡이 = 몸을 숙인 빠른 달리기(조깅·질주를 왼발 디딤에 맞춰 8:2로 섞음, 6.44m/s) + 활을 왼손에 비스듬히 붙든 상체(IK).
	# 점등사 = 같은 다리, 몸은 곧게, 등불 지팡이를 오른손에 세워 듦. 서기·걷기도 무기를 제대로 쥔 자세로.
	"bow": {"idle": "h_idle", "walk": "h_walk", "run": "h_run"},
	"lamp_staff": {"idle": "l_idle", "walk": "l_walk", "run": "l_run"},
}
## 살·천·쇠를 새로 빚은 사람 뼈대 보스(g1.3.474, tools/assets/giant_body.py): 색은 정점 색에 있다
const GIANT_BODIES := ["foe_lampkeeper", "foe_gatekeeper", "foe_morc", "foe_colossus", "foe_ring_keeper", "foe_fort_lord", "foe_shrine_priest", "foe_kinan", "foe_ice_lord", "foe_bargon", "foe_gatebearer",
	"raider_mh", "slaver_mh", "foe_xbow", "foe_priest", "foe_sentinel", "foe_seven",
	"foe_garrison_husk", "foe_garrison_archer", "foe_faceless_shield", "foe_lamp_husk", "foe_berhan", "foe_sien"]
const RIM_SHADER: Shader = preload("res://src/view/shaders/rim.gdshader")
const BEHIND_SHADER: Shader = preload("res://src/view/shaders/behind.gdshader")
const BEHIND_FOE_SHADER: Shader = preload("res://src/view/shaders/behind_foe.gdshader")
const BEHIND_MARK_SHADER: Shader = preload("res://src/view/shaders/behind_mark.gdshader")
## g1.3.65: 몸에 박힌 룬 결정도 배경의 빛 결정과 같은 셰이더(어두운 유리 몸 + 모서리·안쪽 결만 빛남)로 —
## 통째로 빛나는 재질은 고급 그래픽에서 납작한 주황 꽃잎처럼 보였다(실사 몸 캡처)
const RUNE_STONE_SHADER: Shader = preload("res://src/view/shaders/rune_husk.gdshader")
const CRYSTAL_SHADER: Shader = preload("res://src/view/shaders/rune_crystal_body.gdshader")
const CRYSTAL_NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")
const METAL_ENV: Shader = preload("res://src/view/shaders/metal_env.gdshader")
## 뼈에 다는 장비. g1.3.88: 예전 어깨 강철(pauldron_l·r)은 뺐다 — 시안 full_warrior_m은 두 어깨를 갈색 두건 목도리가 덮고,
## 강철은 무릎 덮개뿐(아트 규칙 3-1-1 시작 단계 「주워 입은 철 조각」). 어깨·팔 보호대는 고대 장비를 얻으며 붙는다(3-1-1 2단계)
const GEAR := [["runebox", "pelvis"]]
const METAL_MATS := ["hero_iron", "blade", "edge"]   ## 하늘을 비칠 쇠 재질(흉갑·방패 테·문장 / 대검 날 몸·세운 날)
const LOOPS := ["idle", "sword_idle", "gs_idle", "gs_run", "run_heavy", "walk", "jog", "sprint", "z_idle", "z_walk", "z_run",
	"bow_aim", "sit_ground", "sit_talk", "talk", "fold_arms", "lantern", "hammer", "kneel_fix", "look_around",
	"sit_idle", "sit_nod", "tired", "rail", "bandage", "crouch", "h_idle", "h_walk", "h_run", "l_idle", "l_walk", "l_run", "b_run",
	"show_b", "show_h", "show_m"]
## 걷기·뛰기 동작이 원래 속도(1배)로 재생될 때 실제 이동 속도(m/s). 발이 미끄러지지 않게 재생 속도를 맞춘다.
## 잰 방법: 땅에 닿은 발(가장 낮은 발 1cm 안)이 뒤로 움직이는 속도의 중앙값(240Hz 샘플).
## 주인공 몸(g1.2.0)에서 다시 잼. g1.3.403: 직업 달리기 h_run·l_run·b_run은 383에 다시 구운 뒤 옛 값(7.01·6.21·6.38)이 남아 발이
## 초속 0.6~1.3m 뒤로 미끄러졌다(tests/leg_audit.gd --base로 게임 안 자세를 잼) → 같은 방법(test_character)으로 다시 잼. run_heavy(g1.3.35) = 장병기 달리기 + 질주를 섞어 구운 대검 달리기(tools/assets/anim_blend.py). 망자 동작(z_*)은 옛 마네킹에서 잰 값 — 망자 몸을 만들 때 다시 잰다.
const STRIDE := {"walk": 1.03, "jog": 6.14, "m_rifle_run": 5.1, "gs_run": 3.56, "run_heavy": 5.83, "sprint": 9.75, "z_walk": 0.98, "z_run": 3.86,
	"h_run": 8.58, "l_run": 6.83, "h_walk": 1.03, "l_walk": 1.03, "b_run": 7.26, "lg_back": 3.06}   # lg_back = 뒷걸음(legs_dir.py가 잼, g1.3.403)
## 멈춤(g1.3.217, 성훈 님 12-22 「모션 거지 같다」 — 달리다 손을 떼면 0.2초 섞어 바로 서기로 미끄러졌다):
## 달리기 위상(0~1)마다 그때 앞에 나가 디디는 발의 멈춤 동작 — 앞발을 디뎌 뒤로 버티며 가라앉았다 섬(0.67초).
## 값은 tools/assets/forge/loco_v2.py가 찍는 STOPS(앞볼이 땅에 막 닿는 위상).
const STOPS := {
	"h_run": [[0.056, "h_stop_l"], [0.611, "h_stop_r"]],
	"l_run": [[0.095, "l_stop_l"], [0.619, "l_stop_r"]],
	"b_run": [[0.909, "b_stop_l"], [0.5, "b_stop_r"]],
}
## 파수꾼 대검 들기(g1.3.386, 성훈 님 12-23 17:58 「대검은 뒤로 끌듯이 가지고 가지만 이런 모션일 수도」 + 어깨에 걸친 그림):
## 싸우고 나서 SHOULDER_AFTER초 넘게 가만히 서 있으면 두 손 겨눔(guard_idle) → 어깨에 걸친 서기(b_idle_sh), 걷기 = 어깨에 걸침(b_walk_sh),
## 달리기 = 뒤로 낮게 끎(b_run + StanceIK). 기술·공격·움직임이 있으면 시계를 다시 잰다.
const SHOULDER_AFTER := 3.0
const IDLE_ANIMS := ["gs_idle", "idle", "h_idle", "l_idle", "b_idle_sh"]
const STOP_MIN_RUN := 0.3   ## 이만큼(초) 넘게 달렸을 때만 멈춤 동작(잠깐 움찔한 이동은 바로 서기)
## 대검을 든 채라도 왼손을 손잡이에서 떼는 동작(구르기·쓰러짐·줍기·물약 등). 나머지는 두 손으로 쥔다(GripIK).
const ONE_HAND := ["x_recall_l", "x_recall_r", "x_recall_m", "x_getup", "x_stag_b", "x_knock_b", "x_rise_b", "x_stag_h", "x_knock_h", "x_rise_h", "x_stag_m", "x_knock_m", "x_rise_m", "b_whirl", "b_whirl_run", "b_exec", "roll", "death_a", "death_b", "chest_open", "consume", "knockback", "hit_chest", "hit_head",
	"dodge_left", "dodge_right", "bow_aim", "bow_notch", "bow_shoot", "z_bite", "z_idle", "z_run", "z_scratch",
	"z_spawn", "z_walk", "idle", "jog", "sprint", "h_idle", "h_walk", "h_run", "l_idle", "l_walk", "l_run",
	"h_stop_l", "h_stop_r", "l_stop_l", "l_stop_r", "b_idle_sh", "b_walk_sh", "show_b", "show_h", "show_m"]
const GRIP_BLEND := 0.15   ## 왼손을 쥐고 놓는 데 걸리는 시간(초)
const STANCE_BLEND := 0.12  ## 대검 자세 층(StanceIK)을 켜고 끄는 시간(초) — 베기·구르기로 들어가고 나올 때
const CARRY_BLEND := 0.28  ## 서기(두 손 쥠) ↔ 걷고 달릴 때 들고 감 바꾸는 시간(초)
const STANCE_ANIMS := ["gs_idle", "walk", "jog", "gs_run", "run_heavy", "sprint", "b_run", "b_stop_l", "b_stop_r", "b_dash"]   ## 대검 자세 층을 쓰는 동작
const CARRY_ANIMS := ["walk", "jog", "gs_run", "run_heavy", "sprint", "b_run", "b_dash"]   ## 오른손에 대검을 낮게 끌 듯 들고 가는 동작
const CLOAK_CHAINS := ["r", "c", "l"]
const CLOAK_RADIUS := 0.03      ## 망토 관절 두께(m) — 충돌 캡슐과의 거리
const CLOAK_STIFFNESS := 3.0    ## 동작 자세로 돌아가려는 힘
const CLOAK_DRAG := 0.65        ## 흔들림이 잦아드는 정도(0~1)
const CLOAK_GRAVITY := 1.0
const CLOAK_WIND := 0.06        ## 달리는 속도(m/s)당 뒤로 미는 힘
const CLOAK_BRAKE := 0.05       ## 감속(m/s²)당 앞으로 미는 힘
const CLOAK_SWING := 0.04       ## (회전 라디안/초 × m/s)당 바깥으로 미는 힘
## 이동 기울임(BodyLean): 다리가 늦게 따라오는 최대 각·풀리는 시간, 출발·멈춤 기울임, 도는 동안 안쪽 기울임
const LOCOMOTION := ["gs_idle", "idle", "walk", "jog", "gs_run", "run_heavy", "sprint", "h_idle", "h_walk", "h_run", "l_idle", "l_walk", "l_run",
	"b_run", "h_stop_l", "h_stop_r", "l_stop_l", "l_stop_r", "b_stop_l", "b_stop_r", "b_idle_sh", "b_walk_sh"]
const LEAN_LAG_MAX := 0.55      ## 라디안(약 32°)
const LEAN_LAG_TAU := 0.09      ## 초
const LEAN_SPEED_TAU := 0.25    ## 느린 속도(기울임 기준) 따라붙는 시간
const LEAN_ACCEL := 0.012       ## 가속 1 m/s² 당 앞 기울임(라디안)
const LEAN_FWD_MAX := 0.1
const LEAN_PER_SPEED := 0.004   ## 달리는 동안 늘 조금 앞으로(6.4 m/s → 약 1.5°)
const LEAN_BANK := 0.018        ## (회전 라디안/초 × m/s) 당 안쪽 기울임
const LEAN_SIDE_MAX := 0.13
## 적의 걸음(g1.3.250): 쿼터뷰에서 읽히게 주인공보다 크게 기울고, 머리가 도는 쪽을 먼저 본다
const FOE_LEAN := 2.4
const FOE_LOOK := 0.14         ## 회전 1라디안/초 당 머리 돌림(라디안)
const FOE_LOOK_MAX := 0.45
## 걸음 동작마다 왼발이 가장 앞에 오는 자리(한 바퀴 = 1). 걷다 뛸 때 같은 발을 잇는 데 쓴다. 표에 없으면 0.
const GAIT_PHASE := {"sprint": 0.85, "h_run": 0.833, "l_run": 0.857, "b_run": 0.727, "z_trot": 0.275}
const HURT_BEND_MIN := 0.16     ## 맞은 반응 윗몸 꺾임(라디안, 약한 맞음 ~9°)
const HURT_BEND_MAX := 0.42     ## 큰 맞음 ~24°
const HURT_SLIDE_MIN := 0.06    ## 몸이 밀리는 거리(m, 보이는 것만)
const HURT_SLIDE_MAX := 0.2
## 망토가 뚫지 않을 몸: [뼈, 반지름, 길이(0이면 구)]
const CLOAK_COLLIDERS := [["thigh_l", 0.09, 0.42], ["thigh_r", 0.09, 0.42], ["calf_l", 0.07, 0.44],
	["calf_r", 0.07, 0.44], ["pelvis", 0.16, 0.0], ["spine_02", 0.15, 0.0]]

var anim: AnimationPlayer
var skeleton: Skeleton3D
var weapon: Node3D
var weapon_off: Node3D   ## 왼손(보조) 무기 — 새 무기 방패·도끼·석궁(KitView model.off), 없으면 null
var _off_ride: Node3D      ## 보조 무기를 발밑에 깐 사본(방패 타기 — KitView ride)
const BLADE_EDGE := [Vector3(0, 0.55, 0), Vector3(0, 1.6, 0)]   ## 대검의 날 안쪽·끝(무기 기준 m)
var weapon_kind := "greatsword"   ## greatsword · bow · lamp_staff (g1.3.114)
var current := ""
var grip: GripIK
var stance: StanceIK
var rig: MotionRig          ## 대검 열쇠 자세 동작(g1.3.50) — 켜져 있으면 StanceIK 대신
var blade_glow := 0.0       ## 대검 룬 빛 더함(0~1, 열쇠 glow — 화면 연출이 읽어 칼 룬 재질을 밝힌다)
var _rune_mats := {}                     ## 이 무기의 룬 재질 사본들 → 원래 밝기
var glow_req := 0.0          ## 칼 룬 빛 세기 요청(작가 동작 스킬 — 룬 해방 등, ActorView가 정함)
var motion_name := ""       ## 지금 열쇠 자세 동작(없으면 "")
var _rig_goal := 0.0
var _rig_speed := 1.0
var _rig_blend := 0.1
var cloak: SpringBoneSimulator3D
var lean: BodyLean
var physique: Physique   ## 이름 있는 사람의 몸집과 자세(g1.3.487), 없으면 null
var heave: HoldHeave         ## 겨눈 채 버티는 몸짓(적만, brace가 단다)
var drape: SkirtDrape        ## 드리운 천(12-23) — 천 뼈가 없는 몸은 null
var plant: FootPlant                 ## 디딘 발 붙이기(적, g1.3.403) — plant_feet()를 부른 몸에만 있다
var legs: LegLayer           ## 걸으며 쏘기 다리(g1.3.403, walk_legs)
var _last_yaw := 0.0
var _hurt_age := 99.0       ## 맞은 뒤 지난 시간(g1.3.142 맞은 반응 — 보이는 것만)
var _hurt_amp := 0.0        ## 이번 맞음의 세기(0~1)
var _hurt_dir := Vector2.ZERO   ## 몸 기준 밀린 쪽(x = 앞 +, y = 왼쪽 +)
var _hurt_mat_red := false
var _hurt_bend := Vector2.ZERO   ## 지금 꺾인 만큼·밀린 만큼(이어서 움직인다)
var _hurt_slide := Vector2.ZERO
var _hurt_lean := Vector2.ZERO  ## 지난 프레임에 기울임에 얹은 몫(다음 프레임 계산 전에 걷어 낸다)
var _turn_rate := 0.0
var _speed := 0.0
var _run_since := 0     ## 지금 달리기를 시작한 때(ms) — 멈춤 동작을 고를지
var _still_t := 0.0     ## 마지막으로 움직이거나 기술·공격을 한 뒤 지난 게임 시간(초) — 파수꾼이 대검을 어깨에 걸칠지(SHOULDER_AFTER). 벽시계가 아니라 delta로 셈(느린 화면·멈춤에서 일찍 걸치지 않게)
var _stopping := ""    ## 재생 중인 멈춤 동작
var _speed_slow := 0.0
var foe_gait := 0.0         ## 적: 지금 걸음 동작 중이면 기울임 배수, 아니면 0(EnemyView가 정함)
var heed := 0.0         ## 고개로 쳐다보는 각(라디안, + = 왼쪽) — 마을 사람(NpcReact)
var _model: Node3D
var _grip_goal := 0.0
var _stance_goal := 0.0
var _carry_goal := 0.0
static var _shared_lib: AnimationLibrary   ## 주인공 glb의 동작 묶음(감염자도 같은 뼈 이름이라 그대로 붙인다)


var look_seed := 0
var free_look := false      ## 이름 있는 사람처럼 생김을 못박지 않은 사람
var look := {}             ## 마을 사람 생김(VillagerLook.pick)
var body_name := "hero"   ## setup에 받은 몸 이름


func setup(with_sword: bool, body := "hero", kind := "greatsword") -> void:
	body_name = body
	weapon_kind = kind if with_sword else ""
	_made_of = body
	if body == "ghoul" or NPC_BODIES.has(body):
		_model = (GHOUL if body == "ghoul" else NPC_BODIES[body] as PackedScene).instantiate()
		_model.rotation.y = PI * 0.5
		add_child(_model)
		anim = AnimationPlayer.new()
		_model.add_child(anim)
		_moves = AnimationLibrary.new()
		anim.add_animation_library("", _moves)
		skeleton = _model.find_child("Skeleton3D", true, false)
		if body == "ghoul" or body.begins_with("foe_"):
			_ghoul_glow(FOE_RAGS_TINT.get(body, Color.WHITE))
		if GIANT_BODIES.has(body):
			_tune_creature_mats()
		if PeopleLook.FACES.has(body):
			PeopleLook.dress_foe(_model, body)
		if body == "foe_gatekeeper":
			_add_slab()
		elif body == "foe_morc":
			_add_pick()
			_add_helm()
		elif body == "foe_lampkeeper":
			_add_lamp_gear()
	elif RIG_BODIES.has(body):
		# 동작이 몸 glb 안에 있다(AnimationPlayer를 그대로 씀)
		_model = (load(RIG_DIR + body + ".glb") as PackedScene).instantiate()
		_model.rotation.y = PI * 0.5
		add_child(_model)
		anim = _model.find_child("AnimationPlayer", true, false)
		skeleton = _model.find_child("Skeleton3D", true, false)
		for n: String in LOOPS:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		for n in anim.get_animation_list():   # 보스 걸음·숨쉬기(g1.3.245)
			if n.get_slice("_", 0) in ["rm", "ae", "rz", "pz", "hz", "gz", "fz", "ee", "hv"] and n.get_slice("_", 1) in ["idle", "wait", "kneel", "walk", "run", "back", "side"]:
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_tune_creature_mats()
		_ghoul_glow()   # 고대 석재·합금·금빛 핵 재질(foe_*)
	elif CROWS.has(body):
		_model = (load(CROWS[body]) as PackedScene).instantiate()
		_model.rotation.y = PI * 0.5
		add_child(_model)
		anim = AnimationPlayer.new()
		_model.add_child(anim)
		anim.add_animation_library("", load(CROW_MOVES) as AnimationLibrary)
		skeleton = _model.find_child("Skeleton3D", true, false)
		_crow_look()
	elif body == "beast" or BEAST_VARIANTS.has(body):
		_model = (BEAST if body == "beast" else load(BEAST_DIR + body + ".glb") as PackedScene).instantiate()
		_model.rotation.y = PI * 0.5   # 여우 뼈대는 +Z가 앞 → 게임 앞(+X)으로
		add_child(_model)
		anim = AnimationPlayer.new()
		_model.add_child(anim)
		anim.add_animation_library("", _beast_library())
		skeleton = _model.find_child("Skeleton3D", true, false)
		_beast_look()
	else:
		_model = HERO_BODY.instantiate()
		_model.rotation.y = PI * 0.5
		add_child(_model)
		anim = AnimationPlayer.new()
		_model.add_child(anim)
		anim.add_animation_library("", _hero_library())
		skeleton = _model.find_child("Skeleton3D", true, false)
	for n: String in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	inert = InertialBlend.new()   # 맨 처음 뼈 보정: 동작이 바뀔 때 자세 차이를 풀어 준다(g1.3.194)
	skeleton.add_child(inert)
	inert.active = false
	if body == "hero":
		legs = LegLayer.new()   # 걸으며 쏘기 다리(g1.3.403, 주인공만): 동작 바꿈 풀기 다음, 기울임 앞 — 꺾인 몸·손 IK는 달리는 다리 위에서
		if legs.setup(skeleton):
			skeleton.add_child(legs)
		else:
			legs = null
	lean = BodyLean.new()
	if lean.setup(skeleton):
		skeleton.add_child(lean)   # 왼손 IK(GripIK)·망토보다 먼저 — 기울어진 몸 위에서 손·망토를 맞춘다
	else:
		lean = null
	drape = SkirtDrape.new()
	if drape.setup(skeleton):
		skeleton.add_child(drape)   # 드리운 천(치마·외투): 기울인 몸과 다리가 정해진 뒤에 덮는다
	else:
		drape.free()
		drape = null
	if with_sword:
		if KitView.ready(kind):
			_attach_kit(kind)
		elif CLASS_WEAPONS.has(kind):
			_attach_class_weapon(kind)
		else:
			_attach_sword()
		if body == "hero":
			_attach_gear()
		_add_rim()
		_add_cloak_spring()
	if body.begins_with("npc_child"):
		for b: String in CHILD_BONES:
			var bi := skeleton.find_bone(b)
			if bi >= 0:
				skeleton.set_bone_pose_scale(bi, Vector3.ONE * float(CHILD_BONES[b]))
	if body in CAMP_BODY:
		vary(hash(body))
	FoeBow.attach(self, body)
	_add_metal_env(self)
	# g1.3.56: 몸은 '몸 층'(2번)에만 — 바닥 자국(Decal)이 어깨·머리 윗면에 묻어 하얗게 보였다(도약 내려찍기 시범 캡처)
	for c: Node in find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers = ACTOR_LAYER
	play(str(loco_of(kind)["idle"]) if with_sword and not loco_of(kind).is_empty() else "gs_idle" if with_sword else ("z_idle" if body == "ghoul" or body == "beast" or has_move("z_idle") else "idle"), 0.0)


static func _beast_library() -> AnimationLibrary:
	if _beast_lib == null:
		_beast_lib = AnimationLibrary.new()
		for n: String in BEAST_ANIMS:
			var inst := (load(BEAST_ANIMS[n]) as PackedScene).instantiate()
			var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
			if ap != null and not ap.get_animation_list().is_empty():
				var a := ap.get_animation(ap.get_animation_list()[0]).duplicate() as Animation
				a.loop_mode = Animation.LOOP_LINEAR if n in ["z_idle", "z_walk", "z_run", "z_alert"] else Animation.LOOP_NONE
				_beast_lib.add_animation(n, a)
			inst.free()
		var own: AnimationLibrary = load(BEAST_MOVES)   # 짐승 공격 동작(g1.3.232, tools/anim/beast_moves.gd): b_crouch·b_pounce·b_snap …
		for n in own.get_animation_list():
			_beast_lib.add_animation(n, own.get_animation(n))
		if _beast_lib.has_animation("z_walk"):
			_beast_lib.add_animation("z_trot", trot_from_walk(_beast_lib.get_animation("z_walk"), "front_leg", TROT_SHIFT))
	return _beast_lib


## 속보(g1.3.219, 코디 「네발짐승은 걷기·속보·달리기가 달라야」): 여우 동작 묶음엔 걷기(네 박자: 앞오른 → 뒤왼 → 앞왼 → 뒤오른,
## 발 드는 때 0.05·0.29·0.47·0.80바퀴 — tests/gait_audit.gd로 잼)와 질주뿐이다 → 걷기에서 앞다리 트랙만 shift바퀴 늦춰
## 대각선 다리 짝(앞오른+뒤왼 · 앞왼+뒤오른)이 함께 딛게 한다. 화면이 걷기보다 빠른 배속(TROT_AT)으로 튼다.
const TROT_SHIFT := 0.27


static func trot_from_walk(walk: Animation, leg_key: String, shift: float) -> Animation:
	var t := walk.duplicate(true) as Animation
	var L := t.length
	for ti in t.get_track_count():
		if not str(t.track_get_path(ti)).contains(leg_key):
			continue
		var keys: Array = []
		for ki in t.track_get_key_count(ti):
			keys.append([fposmod(t.track_get_key_time(ti, ki) + L * shift, L), t.track_get_key_value(ti, ki)])
		while t.track_get_key_count(ti) > 0:
			t.track_remove_key(ti, 0)
		for k: Array in keys:
			t.track_insert_key(ti, float(k[0]), k[1])
	t.loop_mode = Animation.LOOP_LINEAR
	return t


## 까마귀 겉감(g1.3.836): 살은 정점 색 그대로 거칠게, 깃은 가장자리가 뜯긴 깃 그림, 부리와 발톱은 닳은 뿔. 눈은 눈구멍 자리에.
func _crow_look() -> void:
	if _crow_mats.is_empty():
		for n: String in ["crow_hide", "crow_plume", "crow_horn"]:
			var m := StandardMaterial3D.new()
			m.resource_name = n
			m.vertex_color_use_as_albedo = true
			m.roughness = {"crow_hide": 0.82, "crow_plume": 0.6, "crow_horn": 0.38}[n]
			m.metallic_specular = {"crow_hide": 0.18, "crow_plume": 0.2, "crow_horn": 0.32}[n]
			if n == "crow_plume":
				m.albedo_texture = load("res://assets/characters/animals/crow_feather.png") as Texture2D
				m.albedo_color = Color(0.6, 0.66, 0.6)   # 들판 달빛 아래서 연보라 새로 보였다(g1.3.855)
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.42
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_crow_mats[n] = m
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, _crow_mats[mi.mesh.surface_get_material(i).resource_name])
	var head := skeleton.find_bone("head")
	if _eye_mesh == null:
		_make_eye_mesh()
	var hr := skeleton.get_bone_global_rest(head)
	var att := BoneAttachment3D.new()
	att.bone_name = skeleton.get_bone_name(head)
	skeleton.add_child(att)
	for sgn: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = _eye_mesh
		e.scale = Vector3.ONE * 0.6
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = hr.affine_inverse() * (hr.origin + Vector3(0.092 * sgn, 0.03, 0.115))
		att.add_child(e)


## 새 몸 틀 재질(g1.3.129): glb 안 재질 이름으로 게임 재질을 끼운다 — 결정은 몸에 박힌 룬 결정 셰이더(빛 룬 호박·뒤틀린 자주·
## 흰 결정), 빛 재질(이름이 glow_로 시작)은 빛 세기를 맞춘다. 같은 재질은 모든 같은 몸이 나눠 씀.
func _tune_creature_mats() -> void:
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m == null:
				continue
			var nm := m.resource_name
			if nm.begins_with("crystal_twist"):
				mi.set_surface_override_material(i, crystal_material(true, 0.9))
			elif nm.begins_with("crystal_light"):
				mi.set_surface_override_material(i, crystal_material(false, 0.5))
			elif nm.begins_with("crystal_glade"):
				mi.set_surface_override_material(i, glade_crystal_material())
			elif nm.begins_with("crystal_pale"):
				mi.set_surface_override_material(i, pale_crystal_material())
			elif nm.begins_with("crystal_eaten"):
				mi.set_surface_override_material(i, eaten_light_material())
			elif nm.begins_with("fox_material") or nm.begins_with("beast_fur"):
				if _beast_mat == null:
					_beast_look_mat()
				mi.set_surface_override_material(i, _beast_mat)
			elif nm.begins_with("fur_"):
				mi.set_surface_override_material(i, _variant_fur(nm))
			elif nm in ["eater_gut", "lamp_gut", "rust_gut", "puff_gut"]:
				mi.set_surface_override_material(i, gut_mat(nm))
			elif nm == "boss_ice":
				mi.set_surface_override_material(i, rime_mat())
			elif nm == "levy_sap":
				mi.set_surface_override_material(i, sap_mat())
			elif nm in ["ember_wall", "ember_roof", "ember_wood", "warden_shell", "kinan_rope"]:
				mi.set_surface_override_material(i, hide_mat(nm))
			elif nm in ["ember_crust", "ember_pane", "ember_hearth", "swarm_sac", "swarm_paper", "swarm_plate", "swarm_wing", "warden_name"]:
				mi.set_surface_override_material(i, ember_mat(nm))
			elif nm in ["half_light", "grease_light", "frost_light", "mote_light"]:
				mi.set_surface_override_material(i, cog_mat(nm))
			elif nm == "carry_core":
				mi.set_surface_override_material(i, core_mat())
			elif nm == "rift_sac" or (nm == "beast_chitin" and str(mi.name).begins_with("Mother_")):
				mi.set_surface_override_material(i, hide_mat("rift_sac"))
			elif nm == "beast_tuft" and str(mi.name).begins_with("Salt_"):   # 소금 짐승의 등: 털 재질을 쓰던 소금 덩이가 구겨진 종이 상자로 보였다
				mi.set_surface_override_material(i, hide_mat("beast_salt"))
			elif nm == "beast_hide" and body_name == "beast_deer":
				mi.set_surface_override_material(i, hide_mat("deer_hide"))
			elif nm in ["eater_hide", "eater_fin", "beast_hide", "beast_tuft", "beast_chitin", "boss_skin"]:
				mi.set_surface_override_material(i, hide_mat(nm))
			elif nm in ["boss_cloth", "boss_iron", "boss_stone", "boss_marble", "boss_tablet"]:
				mi.set_surface_override_material(i, hide_mat(nm))
			elif PART_TONES.has(nm):
				mi.set_surface_override_material(i, hide_mat(nm))
			elif nm == "glow_twist":   # 균열 몸 안쪽 빛·알주머니(탁한 자주 — 균열의 어미 고유 색)
				mi.set_surface_override_material(i, _twist_glow_mat())


## 짐승 변형 털 색(짐승 털 질감에 곱함, g1.3.129): 들개 = 잿빛 황토 · 사냥개 = 검은 갈색 · 우두머리 = 거의 검정 · 포식자 = 검푸른 잿빛
const BEAST_FUR_TINT := {"fur_hound": Color(1.12, 1.02, 0.86), "fur_chain_hound": Color(0.72, 0.6, 0.5),
	"fur_beast_alpha": Color(0.36, 0.36, 0.38), "fur_crystal_predator": Color(0.42, 0.46, 0.55)}
static var _fur_mats: Dictionary = {}


## 새로 빚은 짐승의 살과 털(tools/assets/beast_kit.py): 색은 정점 색에 있고, 살은 주름 결을 얹는다. 다섯 종류가 같은 재질을 나눠 쓴다.
## 새로 빚은 몸(tools/assets/beast_kit.py·giant_body.py·band_kit.py)의 재질(g1.3.560 foe_hide). 색은 정점 색에 있고 종류는 표로 가른다.
## tone = 밝기 배율. 가벼운 그리기는 빛을 화면 색에서 더해 어두우므로 GL_TONE을 더 곱한다. 눈으로 볼 때는 꼭 고급 그리기로(tests/named_line.gd --gfx=2).
const HIDE_SHADER: Shader = preload("res://src/view/shaders/foe_hide.gdshader")
const GL_TONE := 1.7
const HIDE_LOOKS := {
	"beast_hide": {"tone": 0.95, "nor": "hide", "depth": 0.9, "rough": 0.72, "spec": 0.35, "rim": 0.1, "keep": 0.75, "stain": 0.4, "mangy": 0.9, "rag": 2.3},
	"deer_hide": {"tone": 0.95, "nor": "hide", "depth": 0.9, "rough": 0.72, "spec": 0.35, "rim": 0.1, "keep": 0.75, "stain": 0.4, "mangy": 0.9, "rag": 2.3, "glut": 1.0},   # 빛 먹은 큰 사슴
	"beast_chitin": {"tone": 0.95, "nor": "hide", "depth": 0.45, "rough": 0.46, "spec": 0.5, "rim": 0.15, "keep": 0.8, "stain": 0.35},   # 굳은 껍질: 젖은 듯 윤이 난다
	"rift_sac": {"tone": 0.95, "nor": "hide", "depth": 0.6, "rough": 0.46, "spec": 0.5, "rim": 0.15, "keep": 0.8, "stain": 0.35, "sac": 1.0},   # 균열의 어미의 몸통과 거기서 난 공명체: 등은 껍질, 배는 알이 비치는 막(g1.3.928). 전에는 허연 찰흙 덩이로 보였다
	"eater_hide": {"tone": 1.05, "nor": "hide", "depth": 0.55, "rough": 0.30, "spec": 0.55, "rim": 0.10, "keep": 0.92, "stain": 0.15},   # 물에 젖은 살(수로의 포식자)
	"eater_fin": {"tone": 1.05, "nor": "hide", "depth": 0.25, "rough": 0.36, "spec": 0.5, "rim": 0.30, "keep": 0.92, "stain": 0.10},
	"beast_tuft": {"tone": 0.8, "nor": "", "rough": 0.95, "spec": 0.15, "rim": 0.08, "keep": 0.7, "stain": 0.4, "mangy": 0.55, "rag": 2.3},
	"beast_bone": {"tone": 1.0, "nor": "hide", "depth": 0.5, "rough": 0.62, "spec": 0.4, "rim": 0.05, "keep": 1.0, "stain": 0.30, "horn": 1.0, "uv": 1.6},
	"beast_salt": {"tone": 0.60, "nor": "rock", "depth": 1.3, "rough": 0.42, "spec": 0.55, "rim": 0.12, "keep": 0.6, "stain": 0.70, "cracks": 0.85, "horn": 0.8, "uv": 1.4},
	"beast_iron": {"tone": 2.1, "nor": "iron", "depth": 1.0, "rough": 0.50, "spec": 0.5, "rim": 0.0, "metal": 0.7, "keep": 0.8, "stain": 0.60, "rust": true, "uv": 1.6},
	"beast_leather": {"tone": 1.0, "nor": "coat", "depth": 0.8, "rough": 0.84, "spec": 0.2, "rim": 0.05, "keep": 0.85, "stain": 0.50, "uv": 1.6},
	"boss_skin": {"tone": 0.82, "nor": "hide", "depth": 0.55, "rough": 0.70, "spec": 0.15, "rim": 0.12, "keep": 0.70, "stain": 0.45, "mangy": 0.55, "rag": 1.8},
	"boss_cloth": {"tone": 0.86, "nor": "coat", "depth": 0.9, "rough": 0.94, "spec": 0.15, "rim": 0.08, "keep": 0.62, "stain": 0.60, "torn": 0.55, "rag": 7.0},   # 구김에 낀 때와 실밥(g1.3.919)
	"boss_iron": {"tone": 1.55, "nor": "iron", "depth": 1.0, "rough": 0.50, "spec": 0.5, "rim": 0.0, "metal": 0.7, "keep": 0.80, "stain": 0.38, "rust": true},   # 벼린 쇠(g1.3.938): 구슬을 박은 은빛 점토로 보였다
	"boss_marble": {"tone": 1.2, "nor": "rock", "depth": 0.7, "rough": 0.66, "spec": 0.4, "rim": 0.0, "keep": 0.45, "stain": 0.45, "cracks": 0.85},   # 볕을 못 본 흰 돌(기단의 수호자)
	"boss_tablet": {"tone": 0.82, "nor": "rock", "depth": 0.45, "rough": 0.70, "spec": 0.4, "rim": 0.0, "keep": 0.80, "stain": 0.16, "cracks": 0.35},   # 손때 묻은 이름돌(바르곤, g1.3.681): 얼룩을 줄여 한 장씩 읽히게
	"ember_wall": {"tone": 1.15, "nor": "rock", "depth": 0.5, "rough": 0.86, "spec": 0.25, "rim": 0.0, "keep": 0.85, "stain": 0.45, "cracks": 0.5},   # 그을린 회벽(잿불을 삼킨 것, g1.3.704)
	"ember_roof": {"tone": 1.10, "nor": "rock", "depth": 0.35, "rough": 0.78, "spec": 0.3, "rim": 0.0, "keep": 0.95, "stain": 0.30},   # 마을마다 빛깔이 다른 지붕
	"ember_wood": {"tone": 1.05, "nor": "coat", "depth": 0.5, "rough": 0.84, "spec": 0.25, "rim": 0.0, "keep": 0.90, "stain": 0.30},
	"kinan_rope": {"tone": 1.0, "nor": "coat", "depth": 0.7, "rough": 0.82, "spec": 0.25, "rim": 0.0, "metal": 0.0, "keep": 1.0, "stain": 0.10},   # 키난의 몸에 감긴 금빛 줄
	"warden_shell": {"tone": 1.15, "nor": "iron", "depth": 0.55, "rough": 0.50, "spec": 0.5, "rim": 0.0, "metal": 0.35, "keep": 0.92, "stain": 0.32},   # 속이 빈 문지기의 판(마지막 수문장)
	"boss_stone": {"tone": 1.00, "nor": "rock", "depth": 1.1, "rough": 0.82, "spec": 0.3, "rim": 0.0, "keep": 0.60, "stain": 0.50, "cracks": 1.0},   # 다듬은 고대 돌
}
## 짐승 몸에 붙은 것들의 바탕색(정점 색이 없다). 전에는 한 색짜리 재질이라 뿔과 이빨이 상아색 플라스틱으로 보였다(g1.3.931).
const PART_TONES := {"beast_iron": Color(0.30, 0.285, 0.27), "beast_leather": Color(0.22, 0.15, 0.105), "beast_bone": Color(0.50, 0.46, 0.39)}
## 망자들의 해진 옷(g1.3.918): 결 그림은 몸에 든 것을 쓰고, 무늬 없던 민짜 천에 물들인 색·때·뚫린 자리를 얹는다. 사람 여섯 종류가 허연 속옷 바람의 찰흙 인형으로 보였다.
const RAG_LOOKS := {
	"husk_cloth": {"tone": Vector4(1.95, 1.84, 1.66, 1.0), "torn": 1.0, "stain": 0.45, "uv": 4.0},
	"husk_coat": {"tone": Vector4(1.8, 1.6, 1.38, 1.0), "torn": 0.9, "stain": 0.42, "uv": 4.0},
	"husk_hair": {"tone": Vector4(0.62, 0.52, 0.45, 1.0), "torn": 0.75, "stain": 0.25, "uv": 13.0},   # 듬성듬성 빠진 머리: 매끈한 한 겹이라 마네킹 머리로 보였다(g1.3.933)
	"husk_leather": {"tone": Vector4(2.6, 2.15, 1.75, 1.0), "torn": 0.45, "stain": 0.55, "uv": 5.0},   # 트고 갈라진 가죽 조끼와 앞치마: 검은 고무로 보였다
}
const HIDE_NOR := {"coat": "res://assets/characters/textures/camp_coat_nor.jpg", "iron": "res://assets/textures/forged_iron_nor.jpg",
	"rock": "res://assets/textures/cliff_rock_nor.jpg"}
static var _hide_mats: Dictionary = {}
static var _guts: Dictionary = {}   ## 재질 이름 → ShaderMaterial
static var _fixture: ShaderMaterial


static func rag_mat(nm: String, worn: StandardMaterial3D) -> ShaderMaterial:
	if not _hide_mats.has(nm):
		var d: Dictionary = RAG_LOOKS[nm]
		var m := ShaderMaterial.new()
		m.resource_name = nm
		m.shader = HIDE_SHADER
		var k := 1.0 if Graphics.is_forward_plus() else GL_TONE * 0.8
		m.set_shader_parameter(&"tone", (d["tone"] as Vector4) * Vector4(k, k, k, 1.0))
		m.set_shader_parameter(&"albedo_tex", worn.albedo_texture)
		m.set_shader_parameter(&"normal_tex", worn.normal_texture)
		m.set_shader_parameter(&"normal_depth", 1.3)
		m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		m.set_shader_parameter(&"rough", 0.95)
		m.set_shader_parameter(&"spec", 0.12)
		m.set_shader_parameter(&"rim_light", 0.30)
		m.set_shader_parameter(&"keep_color", 0.9)
		m.set_shader_parameter(&"stain", Color(0.17, 0.13, 0.10))
		m.set_shader_parameter(&"stain_amount", float(d["stain"]))
		m.set_shader_parameter(&"torn", float(d["torn"]))
		m.set_shader_parameter(&"uv_scale", float(d["uv"]))
		_hide_mats[nm] = m
	return _hide_mats[nm]


static func hide_mat(nm: String) -> ShaderMaterial:
	if not _hide_mats.has(nm):
		var d: Dictionary = HIDE_LOOKS[nm]
		var m := ShaderMaterial.new()
		m.resource_name = nm
		m.shader = HIDE_SHADER
		var k := float(d["tone"]) * (1.0 if Graphics.is_forward_plus() else GL_TONE)
		var tone := Vector4(k * 1.04, k, k * 0.86, 1.0) if nm == "boss_cloth" or nm == "boss_skin" else Vector4(k, k, k, 1.0)   # 천과 살의 푸른 기를 덜어 흙빛 땅에 맞춘다
		if nm == "boss_stone":   # 바위 사진이 누렇고 어두워 그만큼 들어 올린다
			tone = Vector4(k * 1.15, k * 1.4, k * 1.75, 1.0)
			m.set_shader_parameter(&"albedo_tex", load("res://assets/textures/cliff_rock_diff.jpg"))
		elif nm == "boss_tablet":
			m.set_shader_parameter(&"albedo_tex", load("res://assets/textures/lime_plaster_diff.jpg"))
			m.set_shader_parameter(&"stain", Color(0.10, 0.13, 0.09))
		elif nm == "ember_wall":
			m.set_shader_parameter(&"albedo_tex", load("res://assets/textures/lime_plaster_diff.jpg"))
			m.set_shader_parameter(&"stain", Color(0.075, 0.062, 0.055))
		elif nm == "boss_marble":
			tone = Vector4(k * 0.98, k, k * 1.06, 1.0)
			m.set_shader_parameter(&"albedo_tex", load("res://assets/textures/lime_plaster_diff.jpg"))
			m.set_shader_parameter(&"stain", Color(0.12, 0.13, 0.17))
		if bool(d.get("rust", false)):
			m.set_shader_parameter(&"albedo_tex", load("res://assets/textures/forged_iron_diff.jpg"))
		if PART_TONES.has(nm):
			var base := (PART_TONES[nm] as Color).srgb_to_linear()
			tone = Vector4(base.r * k, base.g * k, base.b * k, 1.0)
		m.set_shader_parameter(&"tone", tone)
		m.set_shader_parameter(&"uv_scale", float(d.get("uv", 1.0)))
		m.set_shader_parameter(&"horn", float(d.get("horn", 0.0)))
		var nor := str(d["nor"])
		if nor != "":
			m.set_shader_parameter(&"normal_tex", load(BEAST_DIR + "hide_nor.png") if nor == "hide" else load(str(HIDE_NOR[nor])))
			m.set_shader_parameter(&"normal_depth", float(d["depth"]))
		m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		m.set_shader_parameter(&"rough", float(d["rough"]))
		m.set_shader_parameter(&"spec", float(d["spec"]))
		m.set_shader_parameter(&"metal", float(d.get("metal", 0.0)))
		m.set_shader_parameter(&"rim_light", float(d["rim"]))
		m.set_shader_parameter(&"keep_color", float(d["keep"]))
		m.set_shader_parameter(&"stain_amount", float(d["stain"]))
		m.set_shader_parameter(&"cracks", float(d.get("cracks", 0.0)))
		m.set_shader_parameter(&"torn", float(d.get("torn", 0.0)))
		m.set_shader_parameter(&"rag_scale", float(d.get("rag", 1.0)))
		m.set_shader_parameter(&"mangy", float(d.get("mangy", 0.0)))
		m.set_shader_parameter(&"glut", float(d.get("glut", 0.0)))
		m.set_shader_parameter(&"sac", float(d.get("sac", 0.0)))
		if bool(d.get("rust", false)):
			m.set_shader_parameter(&"stain", Color(0.27, 0.16, 0.10))
		_hide_mats[nm] = m
	return _hide_mats[nm]


## 수로의 포식자의 비치는 배(g1.3.670): 삼킨 빛이 얇은 살 뒤에서 일렁이고, 핏줄과 도관 토막이 그늘로 비친다. power = 삼킨 빛의 양.
static func gut_mat(nm := "eater_gut") -> ShaderMaterial:
	if not _guts.has(nm):
		var m := ShaderMaterial.new()
		m.resource_name = nm
		m.shader = preload("res://src/view/shaders/eater_gut.gdshader")
		m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		m.set_shader_parameter(&"normal_tex", load(BEAST_DIR + "hide_nor.png"))
		if nm == "lamp_gut":   # 등불을 삼키는 자의 목주머니: 등불빛(누런 도관 빛보다 붉다)
			m.set_shader_parameter(&"hot", WICK)
			m.set_shader_parameter(&"deep", Color(0.74, 0.17, 0.05))
		elif nm in ["rust_gut", "puff_gut"]:   # 녹물 어미의 알과 물알 · 포자등의 갓(g1.3.693)
			m.set_shader_parameter(&"hot", Color(1.0, 0.52, 0.16) if nm == "rust_gut" else Color(0.96, 0.78, 0.36))
			m.set_shader_parameter(&"deep", Color(0.62, 0.16, 0.03) if nm == "rust_gut" else Color(0.42, 0.24, 0.05))
			m.set_shader_parameter(&"rough", 0.44 if nm == "rust_gut" else 0.62)
			m.set_shader_parameter(&"spec", 0.4)
			m.set_shader_parameter(&"grain", 2.6)
			m.set_shader_parameter(&"wart", 1.0 if nm == "puff_gut" else 0.6)
			m.set_shader_parameter(&"power", 0.55 if nm == "rust_gut" else 1.35)
		_guts[nm] = m
	return _guts[nm]


## 얼음 군주의 손과 등, 그가 던지고 솟게 하는 얼음(g1.3.674). 하나를 나눠 쓴다.
static func rime_mat() -> ShaderMaterial:
	if _rime == null:
		_rime = ShaderMaterial.new()
		_rime.resource_name = "boss_ice"
		_rime.shader = preload("res://src/view/shaders/rime.gdshader")
		_rime.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	return _rime


## 징발군이 유리통에 뽑아 담은 룬(g1.3.936). 병사와 시엔이 하나를 나눠 쓴다.
static func sap_mat() -> ShaderMaterial:
	if _sap == null:
		_sap = ShaderMaterial.new()
		_sap.resource_name = "levy_sap"
		_sap.shader = preload("res://src/view/shaders/sap_tank.gdshader")
		_sap.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	return _sap


## 수도원의 식은 불: 심만 밝고 가장자리는 짙은 푸른빛으로 스러진다.
static func cold_flame() -> ShaderMaterial:
	if _cold == null:
		_cold = pent_light(Color(0.62, 0.84, 1.0), Color(0.05, 0.16, 0.52))
		_cold.set_shader_parameter(&"power", 0.85)
	return _cold


## 깨어난 거상 마흔하나의 빈 가슴과 눈(g1.3.673): 식은 쇠 속에 남은 옅은 청록빛. 하나를 나눠 쓴다.
static func core_mat() -> ShaderMaterial:
	if _core == null:
		_core = pent_light(CORE, Color(0.10, 0.36, 0.34))
		_core.set_shader_parameter(&"power", 0.8)
	return _core


## 7막 보스의 살과 살림(g1.3.704, 군체의 어미 g1.3.706). 잿불을 삼킨 것: 불기 남은 숯 · 삼킨 창 서른(lit = 아직 켜진 몫) · 대문 속의 불.
static func ember_mat(nm: String) -> ShaderMaterial:
	if not _guts.has(nm):
		var m := ShaderMaterial.new()
		m.shader = {"ember_hearth": preload("res://src/view/shaders/ember_hearth.gdshader"), "ember_crust": preload("res://src/view/shaders/ember_crust.gdshader"), "ember_pane": preload("res://src/view/shaders/ember_pane.gdshader"),
			"swarm_sac": preload("res://src/view/shaders/swarm_sac.gdshader"), "swarm_paper": preload("res://src/view/shaders/swarm_paper.gdshader"), "swarm_plate": preload("res://src/view/shaders/swarm_plate.gdshader"), "swarm_wing": preload("res://src/view/shaders/swarm_wing.gdshader"), "warden_name": preload("res://src/view/shaders/warden_name.gdshader")}[nm]
		m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		m.resource_name = nm
		_guts[nm] = m
	return _guts[nm]


## 기관 홀의 둘(g1.3.694): 깨다 만 거상의 꺼져 가는 흰 금빛 · 기름칠하는 기계의 기름통과 등.
static func cog_mat(nm: String) -> ShaderMaterial:
	if not _guts.has(nm):
		var look: Array = {"half_light": [Color(1.0, 0.90, 0.66), Color(0.46, 0.34, 0.16), 0.75], "mote_light": [Color(1.0, 0.82, 0.50), Color(0.50, 0.27, 0.08), 0.85], "grease_light": [Color(0.95, 0.56, 0.20), Color(0.20, 0.085, 0.02), 0.42],
			"frost_light": [Color(1.0, 0.84, 0.50), Color(0.80, 0.32, 0.07), 1.15]}[nm]   # 서리 등: 푸른 얼음 속에 굳은 불꽃은 아직 호박빛이다
		_guts[nm] = pent_light(look[0] as Color, look[1] as Color)
		(_guts[nm] as ShaderMaterial).set_shader_parameter(&"power", float(look[2]))
	return _guts[nm]


## 갇혀 흐르는 빛 하나(g1.3.670). 물건마다 따로 켜고 끄므로 부를 때마다 새로 만든다. power = 0이면 빈 유리.
static func pent_light(hot := GULP, deep := Color(0.80, 0.36, 0.08)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/shaders/pent_light.gdshader")
	m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	m.set_shader_parameter(&"hot", hot)
	m.set_shader_parameter(&"deep", deep)
	return m


## 싸움 자리에 서 있는 큰 쇠 물건(도관·성소의 등): 구운 색 그대로. 몸의 쇠(hide_mat)는 발치의 진흙과 녹이 묻어, 바닥에 선 것이 새까맣게 보인다.
static func fixture_mat() -> ShaderMaterial:
	if _fixture == null:
		_fixture = RelicLook.painted()
	return _fixture


static func _variant_fur(nm: String) -> StandardMaterial3D:
	if not _fur_mats.has(nm):
		if _beast_mat == null:
			_beast_look_mat()
		var m := _beast_mat.duplicate() as StandardMaterial3D
		m.resource_name = nm
		m.albedo_color = BEAST_FUR_TINT.get(nm, Color.WHITE)
		_fur_mats[nm] = m
	return _fur_mats[nm]


## 새 몸에 덧붙인 것 재질(쇠·가죽·뼈·고대 석재·흰빛 합금): [색, 거칠기, 쇠 느낌]
static var _twist_glow: StandardMaterial3D


static func _twist_glow_mat() -> StandardMaterial3D:
	if _twist_glow == null:   # 젖은 알: 속이 어둡고 테두리로 빛이 샌다. 고르게 빛나면 분홍 스티커로 보였다(g1.3.928)
		_twist_glow = StandardMaterial3D.new()
		_twist_glow.resource_name = "glow_twist"
		_twist_glow.albedo_color = Color(0.075, 0.018, 0.062)
		_twist_glow.emission_enabled = true
		_twist_glow.emission = Color(0.34, 0.10, 0.30)
		_twist_glow.emission_energy_multiplier = 0.42
		_twist_glow.roughness = 0.12
		_twist_glow.metallic_specular = 0.7
		_twist_glow.rim_enabled = true
		_twist_glow.rim = 0.8
		_twist_glow.rim_tint = 0.7
	return _twist_glow


static var _pale_mat: ShaderMaterial
## 흰 청빛 결정(결정 포식자 — 보스끼리 같은 색 금지, 아트 규칙 3-4): 몸에 박힌 결정 셰이더를 흰 청빛으로.
static func pale_crystal_material() -> ShaderMaterial:
	if _pale_mat == null:
		_pale_mat = ShaderMaterial.new()
		_pale_mat.shader = CRYSTAL_SHADER
		_pale_mat.set_shader_parameter(&"noise_tex", CRYSTAL_NOISE)
		_pale_mat.set_shader_parameter(&"body", Color(0.05, 0.06, 0.08))
		_pale_mat.set_shader_parameter(&"glow", Color(0.62, 0.8, 0.95))
		_pale_mat.set_shader_parameter(&"energy", 1.5)
	return _pale_mat


static var _eaten_mat: ShaderMaterial
## 삼킨 빛(빛 먹은 큰 사슴, g1.3.607): 숲의 빛 결정을 뜯어 먹어 뿔과 등에 맺힌 옅은 금빛.
static func eaten_light_material() -> ShaderMaterial:
	if _eaten_mat == null:
		_eaten_mat = ShaderMaterial.new()
		_eaten_mat.shader = CRYSTAL_SHADER
		_eaten_mat.set_shader_parameter(&"noise_tex", CRYSTAL_NOISE)
		_eaten_mat.set_shader_parameter(&"body", Color(0.17, 0.14, 0.085))
		_eaten_mat.set_shader_parameter(&"glow", Color(1.0, 0.88, 0.58))
		_eaten_mat.set_shader_parameter(&"energy", 2.2)
	return _eaten_mat
static var _glade_mat: ShaderMaterial
## 빛 결정 숲의 청록 결정: 뿔끝에 돋은 가는 조각이라 큰 결정보다 세게 빛나야 게임 거리에서 읽힌다(큰 사슴).
static func glade_crystal_material() -> ShaderMaterial:
	if _glade_mat == null:
		_glade_mat = ShaderMaterial.new()
		_glade_mat.shader = CRYSTAL_SHADER
		_glade_mat.set_shader_parameter(&"noise_tex", CRYSTAL_NOISE)
		_glade_mat.set_shader_parameter(&"body", Color(0.06, 0.25, 0.24))
		_glade_mat.set_shader_parameter(&"glow", Color(0.3, 0.95, 0.88))
		_glade_mat.set_shader_parameter(&"energy", 3.6)
	return _glade_mat


static func _beast_look_mat() -> void:
	_beast_mat = StandardMaterial3D.new()
	_beast_mat.resource_name = "beast_fur"
	_beast_mat.albedo_texture = BEAST_FUR
	_beast_mat.roughness = 1.0
	_beast_mat.metallic_specular = 0.25
	_beast_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## 밤짐승 털(g1.3.27): 여우 색 질감 → 잿빛 털(빛을 받으면 따뜻하게, 아니면 잿빛 — 아트 규칙 0장). 모든 짐승이 같은 재질.
func _beast_look() -> void:
	if _beast_mat == null:
		_beast_look_mat()
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.name.begins_with("Icosphere"):
			mi.visible = false
			continue
		for i in mi.mesh.get_surface_count():
			# 변형 몸(g1.3.129)의 덧붙인 것(쇠·가죽·결정)은 제 재질 — 여우 털 재질만 잿빛 털로
			var m := mi.mesh.surface_get_material(i)
			if m == null or m.resource_name.begins_with("fox") or m.resource_name.begins_with("beast_fur"):
				mi.set_surface_override_material(i, _beast_mat)
	_tune_creature_mats()


static func _hero_library() -> AnimationLibrary:
	if _shared_lib == null:
		var hero := SCENE.instantiate()
		var ap: AnimationPlayer = hero.find_child("AnimationPlayer", true, false)
		_shared_lib = ap.get_animation_library("")
		for n: String in LOOPS:
			if _shared_lib.has_animation(n):
				_shared_lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		hero.free()
		var own: AnimationLibrary = load(BOSS_MOVES)   # 보스 몸마다 짠 동작(g1.3.241, tools/anim/giant_moves.gd): g_ = 묘역의 문지기
		for n in own.get_animation_list():
			_shared_lib.add_animation(n, own.get_animation(n))
		own = load(HEARTH_MOVES)
		for n in own.get_animation_list():
			_shared_lib.add_animation(n, own.get_animation(n))
		if ResourceLoader.exists(LIE_MOVES):   # 처음 구울 때는 아직 없다
			own = load(LIE_MOVES)
			for n in own.get_animation_list():
				_shared_lib.add_animation(n, own.get_animation(n))
		_add_life(_shared_lib)
		_add_kits(_shared_lib)
	return _shared_lib


## 살아가는 동작(l_ 걷기·기다림·일·마음, tools/assets/life_moves.py가 구움)을 사람 동작 묶음에 더한다.
static func _add_life(lib: AnimationLibrary) -> void:
	var src := (load(LIFE_MOVES) as PackedScene).instantiate()
	var life: AnimationLibrary = (src.find_child("AnimationPlayer", true, false) as AnimationPlayer).get_animation_library("")
	for n in life.get_animation_list():
		if lib.has_animation(n):   # 점등사 달리기(l_run)를 덮을 뻔했다
			push_error("살아가는 동작 이름이 주인공 동작과 겹침: " + n)
			continue
		var a := life.get_animation(n)
		a.loop_mode = Animation.LOOP_NONE if LifeTable.ONCE.has(str(n)) else Animation.LOOP_LINEAR
		lib.add_animation(n, a)
	src.free()


## 새 무기 동작(KitView moves — 무기마다 따로 구운 묶음)을 사람 동작 묶음에 더한다. 되풀이 동작은 KitView loops.
static func _add_kits(lib: AnimationLibrary) -> void:
	for path: String in KitView.moves_files():
		var kl := load(path) as AnimationLibrary
		for n in kl.get_animation_list():
			if lib.has_animation(n):
				push_error("무기 동작 이름이 이미 있음: %s (%s)" % [n, path])
				continue
			lib.add_animation(n, kl.get_animation(n))
	for n: String in KitView.gather("loops"):
		if lib.has_animation(n):
			lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR


## 이 동작이 1배로 돌 때 땅 빠르기(m/s). 걸음이 아니면 0.
static func stride(anim_name: String) -> float:
	var ks: Dictionary = KitView.gather("stride")
	if ks.has(anim_name):
		return float(ks[anim_name])
	return float(STRIDE.get(anim_name, LifeTable.STRIDE.get(anim_name, 0.0)))


## 무기 종류의 서기·걷기·뛰기 이름(새 무기 = KitView loco, 직업 무기 = KIND_MOVES). 대검은 {}(열쇠 자세 — locomote).
static func loco_of(kind: String) -> Dictionary:
	var kd := KitView.of(kind)
	if kd.has("loco"):
		return kd["loco"]
	return KIND_MOVES.get(kind, {})


## 감염자 빛(룬 핏줄·눈·가슴 결정): 가져온 재질의 빛 세기를 맞춘다(가져온 재질은 모든 감염자가 같이 씀 → 한 번만).
## 빛 색은 호박빛 잿불(룬). 너무 세면 하얗게 날아가 결정 모양이 안 읽힌다(g1.3.0 동작 낱장에서 확인).
## 사람 뼈대 적 몸마다 누더기 색(같은 감염자 천을 같이 쓰되 보스는 제 색으로): 문지기 = 녹회 수의
const ANCIENT_STONE: Texture2D = preload("res://assets/textures/ancient_stone_diff.jpg")
const ANCIENT_STONE_NOR: Texture2D = preload("res://assets/textures/ancient_stone_nor.jpg")
const FOE_RAGS_TINT := {"foe_gatekeeper": Color(1.1, 1.14, 1.14),
	"foe_lamp_husk": Color(0.62, 0.6, 0.57), "foe_lampkeeper": Color(0.6, 0.59, 0.57),   # 재색 수의
	# 바랜 수비대 외투(먼지 앉은 검푸른 회색) — 드랄은 조금 더 짙게
	"foe_garrison_husk": Color(0.44, 0.47, 0.53), "foe_garrison_archer": Color(0.44, 0.47, 0.53),
	"foe_faceless_shield": Color(0.42, 0.45, 0.51), "foe_gatebearer": Color(0.36, 0.39, 0.45)}
## 꺼진 등불 수도원의 식은 푸른 불(오르엔 고유 색 — 다른 보스 녹회·호박·흰 금·탁한 자주·흰 청빛 결정과 겹치지 않게 불꽃 푸른빛)
const LAMP_COLD := Color(0.5, 0.74, 1.0)
## 교대 없는 문지기 드랄의 회로 빛: 가슴에 박힌 룬이 문짝까지 흘려 보내는 잿불빛. 예전 노란 연두는 이 세상의 룬 빛이 아니라 뺐다(g1.3.560)
const DRALL_SIGNAL := Color(1.0, 0.56, 0.22)
const GROOVE_SHADER: Shader = preload("res://src/view/shaders/rune_groove.gdshader")
const FLAME_SHADER: Shader = preload("res://src/view/shaders/lamp_flame.gdshader")
static var _grooves: Dictionary = {}
## 홈에서 타는 빛의 색(여기 없으면 드랄의 잿불빛). 여섯 = 왕국 여섯의 룬(기단의 수호자의 허리 판·고리·바닥 칸).
const SIX := [Color(1.0, 0.62, 0.2), Color(0.34, 0.86, 0.5), Color(0.36, 0.66, 1.0), Color(0.66, 0.44, 1.0), Color(0.78, 0.92, 0.32), Color(0.26, 0.88, 0.84)]
const PEARL := Color(0.92, 0.94, 1.0)
const GULP := Color(1.0, 0.86, 0.46)       ## 수로의 포식자가 삼킨 빛
const CORE := Color(0.66, 1.0, 0.90)      ## 깨어난 거상 마흔하나의 빛
static var _rime: ShaderMaterial
static var _core: ShaderMaterial
static var _sap: ShaderMaterial
static var _cold: ShaderMaterial
const WICK := Color(1.0, 0.60, 0.28)      ## 등불을 삼키는 자의 목에서 타는 등불들
const JADE := Color(0.50, 1.0, 0.74)   ## 얼굴 없는 영주의 짐표와 창, 봉해 둔 짐에서 새는 빛
const GRAVE := Color(0.72, 1.0, 0.74)         ## 바르곤의 이름돌(g1.3.681)


## 홈 속에서 타는 룬의 빛(g1.3.561). 둘째 UV에 면의 크기를 담아 구운 메시(tools/assets/stone_giant.py)에만 쓴다.
static func groove_mat(nm: String) -> ShaderMaterial:
	if not _grooves.has(nm):
		var m := ShaderMaterial.new()
		m.resource_name = nm
		m.shader = GROOVE_SHADER
		if nm == "foe_glow_gold":   # 돌 거상: 드랄보다 누런 불
			m.set_shader_parameter(&"hot", Color(1.0, 0.68, 0.26))
			m.set_shader_parameter(&"warm", Color(0.60, 0.20, 0.04))
		elif nm == "foe_glow_pearl" or nm.begins_with("foe_glow_six_"):
			var c: Color = PEARL if nm == "foe_glow_pearl" else SIX[int(nm.trim_prefix("foe_glow_six_"))]
			m.set_shader_parameter(&"hot", c)
			m.set_shader_parameter(&"warm", c * c * 0.42)
		elif nm == "foe_glow_eater":   # 도관에 남은 빛
			m.set_shader_parameter(&"hot", GULP)
			m.set_shader_parameter(&"warm", Color(0.42, 0.30, 0.08))
		elif nm == "foe_glow_lamp":   # 등불을 삼키는 자의 눈
			m.set_shader_parameter(&"hot", WICK)
			m.set_shader_parameter(&"warm", Color(0.50, 0.16, 0.05))
		elif nm == "foe_glow_shrine":   # 성소의 등
			m.set_shader_parameter(&"hot", Color(1.0, 0.93, 0.80))
			m.set_shader_parameter(&"warm", Color(0.50, 0.36, 0.20))
		elif nm == "foe_glow_priest":   # 사제장의 가슴: 마지막 등을 삼키기 전에는 비어 있다(PriestView)
			m.set_shader_parameter(&"hot", Color(1.0, 0.93, 0.80))
			m.set_shader_parameter(&"warm", Color(0.50, 0.36, 0.20))
			m.set_shader_parameter(&"power", 0.0)
		elif nm == "foe_glow_kinan":   # 키난의 돋보기 두 알
			m.set_shader_parameter(&"hot", Color(1.0, 0.86, 0.55))
			m.set_shader_parameter(&"warm", Color(0.42, 0.26, 0.08))
		elif nm.begins_with("foe_glow_bargon"):   # 이름돌에 새긴 획: 풀빛 도는 흰 무덤 빛
			m.set_shader_parameter(&"hot", GRAVE.lerp(Color.WHITE, 0.3) if nm.ends_with("eye") else GRAVE)
			m.set_shader_parameter(&"warm", GRAVE * GRAVE * 0.40)
			m.set_shader_parameter(&"power", 1.9)   # 획이 가늘어 게임 거리에서 점선처럼 끊겨 보였다
		elif nm.begins_with("foe_glow_lord"):
			m.set_shader_parameter(&"hot", JADE.lerp(Color.WHITE, 0.35) if nm.ends_with("eye") else JADE)
			m.set_shader_parameter(&"warm", JADE * JADE * 0.45)
			if nm != "foe_glow_lord":   # 짐표와 투구 틈은 꺼져 있다가 싸움에서 켜진다(FortLordView)
				m.set_shader_parameter(&"power", 0.0)
		_grooves[nm] = m
	return _grooves[nm]


static func grooved(mesh: Mesh, surface: int) -> bool:
	return mesh is ArrayMesh and ((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0


## 등피 속의 식은 불(g1.3.561). 불꽃이 설 자리를 그 겉면의 크기로 잡는다.
static func flame_mat(mesh: Mesh, surface: int) -> ShaderMaterial:
	var pts: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	var m := ShaderMaterial.new()
	m.shader = FLAME_SHADER
	m.set_shader_parameter(&"middle", box.get_center())
	m.set_shader_parameter(&"extent", box.size * 0.5)
	return m


func _ghoul_glow(rags_tint := Color.WHITE) -> void:
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			if m.resource_name.begins_with("foe_glow_") and grooved(mi.mesh, i):
				mi.mesh.surface_set_material(i, groove_mat(m.resource_name))
				continue
			if m.has_meta("tuned"):
				continue
			m.set_meta("tuned", true)
			match m.resource_name:
				"ghoul_rune":
					# g1.3.65: 통째로 빛나던 결정이 실사 몸 위에서 납작한 주황 종이처럼 읽혔다 → 빛 결정 셰이더(가장자리·속결만 빛남)
					mi.mesh.surface_set_material(i, crystal_material(false))
				"husk_rune":
					mi.mesh.surface_set_material(i, rune_stone(false))
				"husk_cloth", "husk_coat", "husk_hair":
					mi.mesh.surface_set_material(i, rag_mat(m.resource_name, m))
				"foe_leather":
					if m.albedo_texture != null and m.albedo_color.r > 0.9:   # 망자의 것만. 징발군의 가죽은 제 물색이 있다
						mi.mesh.surface_set_material(i, rag_mat("husk_leather", m))
				"ghoul_eyes":
					m.emission = Color(1.0, 0.6, 0.3)
					m.emission_energy_multiplier = 2.2
				"foe_lamp":   # 모르크 투구의 깨진 갱도 등불
					m.emission = Color(1.0, 0.62, 0.3)
					m.emission_energy_multiplier = 3.0
				"foe_lamp_cold":   # 수도원 등불(등불지기 망자·오르엔): 식은 푸른 불. 고르게 빛나던 때는 흰 종이로 접은 마름모였다(g1.3.939)
					mi.mesh.surface_set_material(i, cold_flame())
				"levy_plate":   # 징발군 갑옷: 쇠 질감이 어두워 밤에 묻힌다 → 청동 섞인 잿빛으로 밝힌다
					m.albedo_color = Color(1.08, 0.99, 0.87)
					m.metallic = 0.55
				"levy_glass":   # 추출병의 유리: 속의 룬이 비쳐야 하므로 얇게 비친다
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color = Color(0.72, 0.8, 0.84, 0.3)
				"levy_sap":   # 뽑아 담은 룬: 징발군에서 빛나는 것은 이것뿐
					mi.mesh.surface_set_material(i, sap_mat())
				"foe_stone":   # 고대 검은 석재(이음매 없이 매끈, 살짝 윤)
					m.albedo_color = Color(0.2, 0.2, 0.22)
					m.roughness = 0.42
					if m.albedo_texture == null:   # 기계 몸(질감 없이 구움) — 고대 석재 결을 삼면 투영으로(윤은 낮게: 첫 판이 검은 플라스틱 같았다)
						m.albedo_texture = ANCIENT_STONE
						m.albedo_color = Color(0.3, 0.3, 0.32)
						m.normal_enabled = true
						m.normal_texture = ANCIENT_STONE_NOR
						m.normal_scale = 0.35
						m.roughness = 0.5
						m.uv1_triplanar = true
						m.uv1_scale = Vector3.ONE * 0.9
				"foe_alloy":   # 흰빛 합금
					m.albedo_texture = null
					m.albedo_color = Color(0.86, 0.85, 0.8)
					m.metallic = 0.85
					m.roughness = 0.28
				"foe_glow_gold":   # 고대 기계 금빛 회로·룬 핵(공방 = 금빛 회로, 아트 규칙 0-4). 고르게 빛나던 때는 노란 형광등으로 보였다(g1.3.934)
					mi.mesh.surface_set_material(i, vein_mat(Color(1.0, 0.78, 0.42), Color(0.46, 0.22, 0.05), 1.0, 2.4))
				"foe_glow_drall":   # 드랄 성문·볏의 회로
					m.albedo_texture = null
					m.albedo_color = DRALL_SIGNAL * 0.6
					m.emission_enabled = true
					m.emission = DRALL_SIGNAL
					m.emission_energy_multiplier = 0.9
				"foe_glow_gk":   # 문지기 룬 홈 — 녹회빛으로 희미하게 숨 쉼(보스 고유 색)
					m.albedo_color = Color(0.5, 0.62, 0.54)
					m.emission_enabled = true
					m.emission = Color(0.42, 0.66, 0.5)
					m.emission_energy_multiplier = 1.1
				"ghoul_rags":
					m.albedo_color = rags_tint
				"ghoul_skin", "ghoul_face":
					m.emission = Color(1.0, 0.55, 0.25)
					m.emission_energy_multiplier = 1.1


## 룬 박힌 거구(정예, g1.3.7): 등·어깨를 뚫고 솟은 룬 결정 7개 — 같은 감염자 몸이라도 멀리서 실루엣으로 구별되게
## (디아블로4·POE2: 정예는 몸에 붙은 덩어리·크기로 먼저 읽힌다). 결정 7개를 메시 하나로 묶어 가슴 뼈(spine_03)에
## 붙인다 → 그리기 1번, 동작을 그대로 따라감. 위치는 뼈대 공간(위 +Y, 앞 +Z, 왼쪽 +X) 쉬는 자세 기준.
const CRYSTALS := [
	# [자리, 솟는 방향, 길이, 굵기] — 등 뒤로 비스듬히(머리 둘레 왕관처럼 보이지 않게 위쪽 성분은 작게)
	[Vector3(0.0, 1.4, -0.15), Vector3(0.0, 0.35, -1.0), 0.52, 0.085],
	[Vector3(0.1, 1.34, -0.14), Vector3(0.55, 0.25, -1.0), 0.4, 0.07],
	[Vector3(-0.11, 1.38, -0.13), Vector3(-0.5, 0.4, -1.0), 0.44, 0.07],
	[Vector3(0.05, 1.22, -0.15), Vector3(0.3, 0.05, -1.0), 0.3, 0.055],
	[Vector3(-0.06, 1.18, -0.14), Vector3(-0.25, 0.1, -1.0), 0.26, 0.05],
	[Vector3(0.18, 1.48, -0.07), Vector3(0.7, 0.6, -0.6), 0.32, 0.06],
	[Vector3(-0.2, 1.47, -0.08), Vector3(-0.6, 0.6, -0.7), 0.27, 0.055],
]
static var _crystal_mesh: ArrayMesh
static var _crown_mesh := {}     ## 왕관 결정(g1.3.25): "light"(빛 룬 잿불빛) · "twisted"(뒤틀린 룬 탁한 자주) — 모두가 나눠 씀

## 정예·네임드 표식(g1.3.25, 아트 규칙 3-4-1 「룬 결정 왕관」): 정수리 둘레로 솟은 룬 결정 6개(긴 것·짧은 것 번갈아).
## 정예 = 빛 룬 잿불빛(등 결정과 같은 색, 더 밝게), 네임드·보스 = 뒤틀린 룬 탁한 자주 #9a5a86 → 등 결정의 잿불빛과
## 「서로 다른 색 2곳」. 머리 뼈에 붙여 동작을 그대로 따라감(그리기 1번).
func add_rune_crown(twisted: bool) -> void:
	var bone_name := "Head" if skeleton.find_bone("Head") >= 0 else "head"
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var key := "twisted" if twisted else "light"
	if not _crown_mesh.has(key):
		var rest := skeleton.get_bone_global_rest(bone)
		var top := rest.origin + Vector3(0, 0.15, -0.01)
		var list: Array = []
		for i in 6:
			var a := TAU * float(i) / 6.0 + 0.5
			var out := Vector3(cos(a), 0, sin(a))
			var ln := 0.17 if i % 2 == 0 else 0.1
			list.append([top + out * 0.075 - Vector3(0, 0.045, 0), (out * 0.6 + Vector3.UP).normalized(), ln, 0.026])
		var glow := Color(0.6, 0.35, 0.53) if twisted else Color(1.0, 0.42, 0.16)
		_crown_mesh[key] = _build_crystals(rest.affine_inverse(), list, glow, 0.95 if twisted else 0.5)
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skeleton.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = _crown_mesh[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	att.add_child(mi)


## 밤짐승 등 룬 가시(g1.3.27): 「덜 뒤틀린 짐승」(바이블 2) — 등줄기에 작은 룬 결정 넷만(감염자 거구보다 훨씬 작게).
## 머리·엉덩이 뼈로 몸 앞쪽·길이를 재서 놓는다(가져온 뼈대의 축을 가정하지 않음).
static var _beast_shard_mesh: ArrayMesh


static var _beast_shard_twist: ArrayMesh


## twisted = 작은 심연의 뒤틀린 짐승(g1.3.61): 같은 자리에 뒤틀린 룬(탁한 자주 #9a5a86, 아트 규칙 0-4) 결정이 더 크게 돋음.
func add_beast_shards(twisted := false) -> void:
	var b := skeleton.find_bone("spine_2")
	var head := skeleton.find_bone("head")
	var hips := skeleton.find_bone("hips")
	if b < 0 or head < 0 or hips < 0:
		return
	var rest := skeleton.get_bone_global_rest(b)
	if (_beast_shard_twist if twisted else _beast_shard_mesh) == null:
		var span := skeleton.get_bone_global_rest(head).origin - skeleton.get_bone_global_rest(hips).origin
		var body := span.length()
		var fwd := Vector3(span.x, 0.0, span.z).normalized()
		var side := fwd.cross(Vector3.UP).normalized()
		var list: Array = []
		for k: Array in [[0.05, 0.0, 0.26, 0.05], [-0.12, 0.45, 0.19, 0.04], [0.2, -0.4, 0.17, 0.036], [-0.28, -0.25, 0.13, 0.03],
				[0.34, 0.3, 0.12, 0.028]]:
			var at: Vector3 = rest.origin + fwd * body * float(k[0]) + Vector3.UP * body * 0.1 + side * body * 0.04 * float(k[1])
			var dir: Vector3 = Vector3.UP + side * float(k[1]) - fwd * 0.55
			var grow := 1.7 if twisted else 1.0
			list.append([at, dir.normalized(), body * float(k[2]) * grow, body * float(k[3]) * grow])
		if twisted:
			_beast_shard_twist = _build_crystals(rest.affine_inverse(), list, Color(0.6, 0.35, 0.53), 0.95)
		else:
			_beast_shard_mesh = _build_crystals(rest.affine_inverse(), list, Color(1.0, 0.42, 0.16), 0.8)
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_2"
	skeleton.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = _beast_shard_twist if twisted else _beast_shard_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	att.add_child(mi)
	_beast_eyes(skeleton.find_bone("head"))


## 어둠 속 잿불 눈 둘(아트 규칙 4-1 「어둠은 정보를 숨기지 않는다」 — 털이 어두워도 짐승이 어디 있는지 보이게).
## 불빛은 늘리지 않고 빛나는 점만. 머리 뼈에 붙음.
static var _eye_mesh: SphereMesh


## 제 결정을 가진 변형 몸(결정 포식자 등, g1.3.129)은 등 가시 없이 눈만.
## col·size: 보스는 제 눈빛(결정 포식자 = 흰 청빛)·작은 눈(몸이 크면 눈도 같이 커져 장난감처럼 보였다).
func add_beast_eyes(col := Color(0, 0, 0, 0), size := 1.0) -> void:
	_beast_eyes(skeleton.find_bone("head"), col, size)


func _beast_eyes(head: int, col := Color(0, 0, 0, 0), size := 1.0) -> void:
	var hips := skeleton.find_bone("hips")
	if head < 0 or hips < 0:
		return
	if _eye_mesh == null:
		_make_eye_mesh()
	var hr := skeleton.get_bone_global_rest(head)
	var span := hr.origin - skeleton.get_bone_global_rest(hips).origin
	var body := span.length()
	var fwd := Vector3(span.x, 0.0, span.z).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var att := BoneAttachment3D.new()
	att.bone_name = skeleton.get_bone_name(head)
	skeleton.add_child(att)
	eyes.clear()
	var to_bone := hr.affine_inverse()
	var at: Array = BEAST_EYES.get(body_name, [0.2, 0.035, 0.055])
	if at.size() > 3:
		size *= float(at[3])
	for sgn: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = _eye_mesh
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = to_bone * (hr.origin + (fwd * float(at[0]) + Vector3.UP * float(at[1]) + side * float(at[2]) * sgn) * body)
		e.scale = Vector3.ONE * size
		if col.a > 0.0:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = col
			e.material_override = m
		e.set_meta(&"size", size)
		eyes.append(e)
		att.add_child(e)


var eyes: Array[MeshInstance3D] = []


## 눈을 부릅뜸(짐승 공격 예고, g1.3.232): 1 = 평소.
func glare(k: float) -> void:
	for e in eyes:
		e.scale = Vector3.ONE * float(e.get_meta(&"size")) * k


## 몸만 어둠에 잠김(눈은 그대로): 0 보임 ~ 1 안 보임.
func sink(k: float) -> void:
	for c: Node in _model.find_children("*", "GeometryInstance3D", true, false):
		if not eyes.has(c):
			(c as GeometryInstance3D).transparency = k


## 몸 없이 눈 한 쌍(어둠 속에서 답하는 짐승). 앞 = -Z.
static func eye_pair() -> Node3D:
	if _eye_mesh == null:
		_make_eye_mesh()
	var n := Node3D.new()
	for sgn: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = _eye_mesh
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = Vector3(0.075 * sgn, 0.0, 0.0)
		n.add_child(e)
	return n


static func _make_eye_mesh() -> void:
	_eye_mesh = SphereMesh.new()
	_eye_mesh.radius = 0.05
	_eye_mesh.height = 0.07
	_eye_mesh.radial_segments = 6
	_eye_mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.62, 0.26)
	_eye_mesh.material = m


static var _crystal_twist: ArrayMesh


## twisted = 뒤틀린 룬 결정(자주, g1.3.61 — 작은 심연의 거구·결정에 먹힌 자).
func add_rune_crystals(twisted := false) -> void:
	var bone := skeleton.find_bone("spine_03")
	if bone < 0:
		return
	var rest := skeleton.get_bone_global_rest(bone)
	if _crystal_mesh == null:
		_crystal_mesh = _build_crystals(rest.affine_inverse())
	if twisted and _crystal_twist == null:
		_crystal_twist = _build_crystals(rest.affine_inverse(), CRYSTALS, Color(0.6, 0.35, 0.53), 0.9)
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_03"
	skeleton.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = _crystal_twist if twisted else _crystal_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	att.add_child(mi)


## 네임드가 지닌 물건(g1.3.210): assets/env/nm_<이름>.glb. 원점 = 등뼈 spine_03, 앞 +z · 위 +y(뼈대 공간).
static var _relic_kit: EnvKit


var relic: Node3D                     ## 지닌 물건(던지는 동안 감춘다, g1.3.212)


## fit = [앞으로 m, 위로 m, 크기] (몸에 맞춰 옮길 때만).
func add_relic(what: String, fit: Array = []) -> void:
	var bone_name := "spine_03"
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skeleton.add_child(att)
	relic = att
	var rest := skeleton.get_bone_global_rest(bone)
	if _relic_kit == null:
		_relic_kit = EnvKit.new()
	for m in RelicLook.dress(_relic_kit, "nm_" + what):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.transform = Transform3D(rest.basis.inverse(), Vector3.ZERO)
		if fit.size() == 3:
			mi.transform = mi.transform * Transform3D(Basis.from_scale(Vector3.ONE * float(fit[2])), Vector3(0.0, float(fit[1]), float(fit[0])))
		att.add_child(mi)


## 몸에 박힌 큰 룬 하나(g1.3.557, RuneHeart). def = [룬, 뼈, 자리(쉬는 자세 뼈대 좌표: 위 +Y 앞 +Z 왼쪽 +X), [위로 젖힘, 왼쪽으로 돌림](도), 크기(m)].
## 이 룬이 힘의 자리이므로 몸 여기저기 흩어진 작은 결정은 걷어 낸다.
var heart: RuneHeart
const WOUND_SHADER: Shader = preload("res://src/view/shaders/rune_wound.gdshader")
var _socket: Node3D              ## 룬이 박힌 자리(룬이 떨어져 나가도 남는다)
var _wound: ShaderMaterial
var _wound_size := 1.0
var _overlay_rune: ShaderMaterial   ## 박힌 룬과 둘레 조각의 덧그리기: 몸과 같되 그을음과 금(_wound)을 덮지 않는다
const SHARDS := ["husk_rune", "ghoul_rune", "crystal_light", "foe_glow_gold"]
static var _bare: Dictionary = {}   ## 원래 메시 → 결정을 뺀 메시


## 보스는 몸에 돋은 빛이 저마다의 표시라 그대로 둔다(bare = false).
func add_heart(def: Array, bare := true) -> void:
	if bare:
		for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
			_strip_shards(n as MeshInstance3D)
	var bone := skeleton.find_bone(str(def[1]))
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = str(def[1])
	skeleton.add_child(att)
	var size := float(def[4])
	heart = RuneHeart.new()
	heart.setup(str(def[0]), size)
	var at: Array = def[2]
	var tilt: Array = def[3]
	var face := Basis(Vector3.UP, deg_to_rad(float(tilt[1]))) * Basis(Vector3.RIGHT, -deg_to_rad(float(tilt[0])))
	# 룬은 얹힌 공이 아니라 속에서 뚫고 나온 것: 조금 묻고, 둘레에 뒤집힌 조각을 두르고, 겉면을 그을려 금을 낸다(rune_wound)
	_socket = Node3D.new()
	_socket.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * Transform3D(face, Vector3(float(at[0]), float(at[1]), float(at[2])) - face.z * size * 0.28)
	att.add_child(_socket)
	_socket.add_child(heart)
	_socket.add_child(RuneHeart.splinters(size))
	_wound = ShaderMaterial.new()
	_wound.shader = WOUND_SHADER
	_wound_size = size
	_overlay_rune = ShaderMaterial.new()
	_overlay_rune.shader = OVERLAY_SHADER


func _strip_shards(mi: MeshInstance3D) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null:
		return
	var mats: Array[Material] = []
	var cut: Array[int] = []
	for i in src.get_surface_count():
		if src.surface_get_name(i) in SHARDS or _shard_mat(mi.get_active_material(i)):
			cut.append(i)
		else:
			mats.append(mi.get_active_material(i))
	if cut.is_empty() or mats.is_empty():
		return
	if not _bare.has(src):
		var d := src.duplicate() as ArrayMesh
		cut.reverse()
		for i in cut:
			d.surface_remove(i)
		_bare[src] = d
	mi.mesh = _bare[src]
	for i in mats.size():
		mi.set_surface_override_material(i, mats[i])


static func _shard_mat(m: Material) -> bool:
	return m != null and (m == rune_stone(false) or m == rune_stone(true) or m == crystal_material(false) or m.resource_name in SHARDS)


## 이름 있는 사람마다 다른 몸집(balance named.foes.*.build). 폭·키는 모델 크기로, 나머지는 뼈 보정으로.
func set_build(build: Dictionary) -> void:
	if drape != null and (build.has("hem") or build.has("flare")):
		drape.set_hem(build.get("hem", [1.0, 1.0, 1.0, 1.0]), float(build.get("flare", 0.0)))
	physique = Physique.new()
	if not physique.setup(skeleton, build):
		physique.free()
		physique = null
		return
	skeleton.add_child(physique)
	skeleton.move_child(physique, lean.get_index() + 1)   # 기울임 다음, 드리운 천과 발 붙이기 앞


## 무기나 투구 장식이 몸에 붙어 구워진 몸들(tools/assets/band_kit.py). 제 것을 들고 쓰면 붙어 있던 것을 잘라 낸다.
const GEARED := ["raider_mh", "slaver_mh", "foe_xbow", "foe_garrison_husk", "foe_garrison_archer", "foe_faceless_shield"]
const OFF_N := Vector3(0.84, 0.45, 0.30)    ## 왼손 방패의 앞면(쉬는 자세)
const OFF_U := Vector3(-0.54, 0.68, 0.49)   ## 그 위쪽
const OWN_BLADE := ["raider_mh", "slaver_mh"]
const HEAD_AT := Vector3(0.0, 1.71, 0.0)   ## 머리 한가운데(쉬는 자세, 뼈대 좌표)
var headgear: Node3D
var _made_of := ""   ## 어느 몸으로 지었는지(setup의 body)


## 머리에 쓴 것(g1.3.490, named_gear.py nm_c_*).
func add_headgear(what: String) -> void:
	var h := skeleton.find_bone("Head")
	if h < 0:
		return
	if _made_of in GEARED and not PeopleLook.FACES.has(_made_of):   # 새 몸이 쓴 천과 입 가리개는 그대로 둔다
		GearTrim.cut(skeleton, _model, "Head", HEAD_AT, 0.165)
	if _relic_kit == null:
		_relic_kit = EnvKit.new()
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"
	skeleton.add_child(att)
	headgear = att
	for m in RelicLook.dress(_relic_kit, "nm_c_" + what):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.transform = skeleton.get_bone_global_rest(h).affine_inverse() * Transform3D(Basis.IDENTITY, HEAD_AT)
		att.add_child(mi)


var held_pole: Node3D      ## 손에 쥔 물건의 자루(+Y = 끝 쪽). 없으면 null
var off_held: Node3D = null         ## 왼손에 든 방패(add_off)
var held_reach := 0.0      ## 쥔 데서 끝까지(m)


## 손에 쥔 물건(g1.3.405, named_kit.py nm_h_*): 자루가 오른손 뼈를 따라가고, 등불 장대면 등불이 끝에 매달려 흔들린다.
func add_held(what: String) -> void:
	var h := skeleton.find_bone("hand_r")
	if h < 0:
		return
	if _relic_kit == null:
		_relic_kit = EnvKit.new()
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	skeleton.add_child(att)
	var rest := skeleton.get_bone_global_rest(h)
	var grip := rest.origin.lerp(skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_r")).origin, 0.75)
	if _made_of in OWN_BLADE:
		GearTrim.cut(skeleton, _model, "hand_r", grip, 0.0, ["ppl_iron", "ppl_leather"])
	elif _made_of in GEARED:
		GearTrim.cut(skeleton, _model, "hand_r", grip, 0.09)
	var pole := Node3D.new()
	pole.transform = rest.affine_inverse() * Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), grip)
	att.add_child(pole)
	held_pole = pole
	for m in RelicLook.dress(_relic_kit, "nm_h_" + what):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		pole.add_child(mi)
		held_reach = maxf(held_reach, m.get_aabb().end.y)
	if what == "lamppole":
		var lamp := HangingLamp.new()
		lamp.position = LAMP_HOOK
		pole.add_child(lamp)
		lamp.setup(RelicLook.dress(_relic_kit, "nm_h_lamp"), _relic_kit.named("lamp_crystal"))


const LAMP_HOOK := Vector3(0.0, 0.98, 0.36)   ## 등불 장대 틀에서 등불이 걸리는 점


## 몸에 돋은 결정을 뒤틀린 룬 색으로(작은 심연의 망자, g1.3.409).
func twist_crystals() -> void:
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			if mi.get_active_material(i) == rune_stone(false):
				mi.set_surface_override_material(i, rune_stone(true))


## 묘역의 문지기가 등에 진 묘문 한 짝(g1.3.241, tools/assets/boss_kit.py). 셋째 단계에서 떨어져 바닥에 남는다 → relic을 끄고 같은 모델을 놓는다.
const GK_SLAB := "res://assets/env/gk_slab.glb"
static var _gk_mats: Dictionary = {}


func _add_slab() -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_03"
	skeleton.add_child(att)
	relic = att
	var s := gk_model(GK_SLAB, "tomb")
	s.transform = Transform3D(skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).basis.inverse(), Vector3.ZERO)
	att.add_child(s)


## 모르크의 망치 곡괭이: 오른손에. 모델은 자루 = +Y, 망치 머리 = +Z → 쉬는 자세(두 팔 벌림)의 손에서는 자루 = 앞, 머리 = 위.
func _add_pick() -> void:
	add_tool(1.0)


## 망치 곡괭이를 오른손에(size = 몸에 견준 크기): 모르크와 그가 부리는 벽의 일꾼들.
## 왼손에 든 방패(nm_o_*): 문짝을 든 보스와 같은 쉬는 방향이라 동작의 sn·su 칸이 그대로 듣는다(giant_moves.gd GATE_N·GATE_U).
func add_off(what: String) -> Node3D:
	var h := skeleton.find_bone("hand_l")
	if h < 0:
		return null
	if _relic_kit == null:
		_relic_kit = EnvKit.new()
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_l"
	skeleton.add_child(att)
	var rest := skeleton.get_bone_global_rest(h)
	var n := OFF_N.normalized()
	var u := (OFF_U - n * OFF_U.dot(n)).normalized()
	var held := Node3D.new()
	held.name = "Off"
	held.transform = rest.affine_inverse() * Transform3D(Basis(u.cross(n), u, n), rest.origin.lerp(skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_l")).origin, 0.75))
	att.add_child(held)
	for m in RelicLook.dress(_relic_kit, "nm_o_" + what):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		held.add_child(mi)
	off_held = held
	return held


func add_tool(size: float, what := "mr_pick") -> void:
	var h := skeleton.find_bone("hand_r")
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	skeleton.add_child(att)
	relic = att
	var s := gk_model("res://assets/env/%s.glb" % what, "sooty" if what == "lk_crook" else "mine")
	var rest := skeleton.get_bone_global_rest(h)
	var grip := rest.origin.lerp(skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_r")).origin, 0.75)
	s.transform = rest.affine_inverse() * Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP).scaled(Vector3.ONE * size), grip)
	att.add_child(s)


## 모르크의 투구: 셋째 단계를 열며 벗어 던진다(WardenView가 끄고 날린다).
var helm: Node3D

func _add_helm() -> void:
	var h := skeleton.find_bone("Head")
	helm = BoneAttachment3D.new()
	(helm as BoneAttachment3D).bone_name = "Head"
	skeleton.add_child(helm)
	var s := gk_model("res://assets/env/mr_helm.glb", "mine")
	s.transform = skeleton.get_bone_global_rest(h).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, 0.0))
	helm.add_child(s)


## 오르엔의 장대·등불·등 틀(g1.3.247). 등불은 장대 끝에서 늘 아래로 늘어지고(KeeperView가 흔든다), 틀은 셋째 단계에 내려놓는다.
var frame: Node3D
var lantern: Node3D
const CROOK_HOOK := Vector3(0.0, 1.24, 0.2)   ## 장대 틀에서 등불이 걸리는 점

func _add_lamp_gear() -> void:
	add_tool(1.0, "lk_crook")
	lantern = gk_model("res://assets/env/lk_lantern.glb", "sooty")
	(relic.get_child(0) as Node3D).add_child(lantern)
	lantern.position = CROOK_HOOK
	var b := skeleton.find_bone("spine_02")
	frame = BoneAttachment3D.new()
	(frame as BoneAttachment3D).bone_name = "spine_02"
	skeleton.add_child(frame)
	var s := gk_model("res://assets/env/lk_frame.glb", "sooty")
	s.transform = skeleton.get_bone_global_rest(b).affine_inverse() * Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 1.06, -0.4))
	frame.add_child(s)


## 재질 이름 뒤에 붙는 판(finish)마다 다른 빛깔. sooty = 오르엔의 그을린 놋쇠·숯 먹은 나무(전에는 밝은 쇠라 등불에 아이보리 덩어리로 떴다).
const GK_FINISH := {
	"gk_metal:sooty": [Color(0.24, 0.17, 0.095), 0.8, 0.42], "gk_iron:sooty": [Color(0.13, 0.125, 0.13), 0.7, 0.5],
	"gk_wood:sooty": [Color(0.085, 0.065, 0.052), 0.0, 0.85], "gk_stone:sooty": [Color(0.42, 0.44, 0.5), 0.0, 0.8],
	"gk_stone:tomb": [Color(0.36, 0.44, 0.50), 0.0, 0.9], "gk_iron:tomb": [Color(0.16, 0.155, 0.15), 0.7, 0.5], "gk_metal:tomb": [Color(0.2, 0.17, 0.12), 0.75, 0.5],
	"gk_stone:mine": [Color(0.15, 0.13, 0.12), 0.75, 0.42], "gk_iron:mine": [Color(0.15, 0.13, 0.12), 0.75, 0.42], "gk_metal:mine": [Color(0.34, 0.23, 0.12), 0.8, 0.38], "gk_wood:mine": [Color(0.13, 0.085, 0.055), 0.0, 0.8],
}


static func gk_model(path: String, finish := "") -> Node3D:
	var s := (load(path) as PackedScene).instantiate() as Node3D
	for c: Node in s.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(i).resource_name
			mi.set_surface_override_material(i, flame_mat(mi.mesh, i) if nm == "gk_cold" and finish == "sooty" else _gk_mat(nm, finish))
	return s


## 물건에 박힌 홈과 불기: 깊은 곳에서만 새는 빛.
static func vein_mat(hot: Color, deep: Color, power := 1.0, grain := 1.0, stretch := Vector3.ONE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/shaders/vein_light.gdshader")
	m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	m.set_shader_parameter(&"hot", hot)
	m.set_shader_parameter(&"deep", deep)
	m.set_shader_parameter(&"power", power)
	m.set_shader_parameter(&"grain", grain)
	m.set_shader_parameter(&"stretch", stretch)
	return m


## 물건의 쇠·놋쇠·나무·살에 결을 입힌다(g1.3.934): [바탕 그림, 결 그림, 바탕 그림의 평균 밝기, 되풀이(1/m), 결 깊이].
## 펼친 자리가 없는 모델이라 세 쪽에서 비춘다. 전에는 한 색짜리여서 투구는 검은 공, 망치는 상자로 보였다.
const GK_GRAIN := {
	"gk_iron": ["res://assets/textures/forged_iron_diff.jpg", "res://assets/textures/forged_iron_nor.jpg", 0.40, 1.6, 1.0],
	"gk_metal": ["res://assets/textures/forged_iron_diff.jpg", "res://assets/textures/forged_iron_nor.jpg", 0.40, 1.9, 0.8],
	"gk_wood": ["res://assets/textures/rough_wood_diff.jpg", "res://assets/textures/rough_wood_nor.jpg", 0.12, 1.6, 1.0],
	"gk_flesh": ["res://assets/textures/cliff_rock_diff.jpg", "res://assets/characters/beast/hide_nor.png", 0.10, 1.8, 0.9],
}


static func _grain(m: StandardMaterial3D, kind: String) -> void:
	var g: Array = GK_GRAIN[kind]
	m.albedo_texture = load(str(g[0]))
	var lit := m.albedo_color.srgb_to_linear() / float(g[2])
	m.albedo_color = Color(lit.r, lit.g, lit.b).linear_to_srgb()
	m.normal_enabled = true
	m.normal_texture = load(str(g[1]))
	m.normal_scale = float(g[4])
	if kind != "gk_wood" and kind != "gk_flesh":   # 닳은 데는 반들거리고 골은 거칠다
		m.roughness_texture = m.albedo_texture
		m.roughness = minf(m.roughness * 2.0, 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * float(g[3])


static func _gk_mat(nm: String, finish := "") -> Material:
	var key := nm + ":" + finish
	if GK_FINISH.has(key):
		if not _gk_mats.has(key):
			var f := _gk_mat(nm).duplicate() as StandardMaterial3D
			f.albedo_color = GK_FINISH[key][0]
			f.metallic = GK_FINISH[key][1]
			f.roughness = GK_FINISH[key][2]
			if GK_GRAIN.has(nm):
				_grain(f, nm)
			if finish == "mine" and nm == "gk_stone":   # 곡괭이 모서리는 돌이 아니라 두드려 편 쇠
				_grain(f, "gk_iron")
			if finish == "tomb" and nm == "gk_stone":   # 고대 벽 돌은 녹빛·흰 얼룩이 잘아 문짝이 지글거렸다
				f.albedo_texture = load("res://assets/textures/cliff_rock_diff.jpg")
				f.normal_texture = load("res://assets/textures/cliff_rock_nor.jpg")
				f.uv1_scale = Vector3.ONE * 0.55
			_gk_mats[key] = f
		return _gk_mats[key]
	if nm == "gk_pale":
		return pale_crystal_material()
	if nm in ["gk_violet", "gk_ember", "gk_glow"]:
		if not _gk_mats.has(nm):
			var of: Array = {"gk_violet": [Color(0.70, 0.32, 0.86), Color(0.24, 0.05, 0.32)], "gk_ember": [Color(1.0, 0.52, 0.18), Color(0.55, 0.12, 0.02)],
				"gk_glow": [Color(0.46, 0.76, 0.58), Color(0.07, 0.20, 0.13)]}[nm]   # 균열의 자주 · 광석 룬 호박 · 문지기의 룬 홈 녹회
			_gk_mats[nm] = vein_mat(of[0] as Color, of[1] as Color, 1.0, 1.6)
		return _gk_mats[nm]
	if not _gk_mats.has(nm):
		var m := StandardMaterial3D.new()
		m.roughness = 0.85
		match nm:
			"gk_stone":   # 묘지에 오래 선 잿빛 돌(어두운 납골당에서 몸과 갈라져 보이게 밝게)
				m.albedo_texture = ANCIENT_STONE
				m.albedo_color = Color(1.25, 1.35, 1.5)
				m.normal_enabled = true
				m.normal_texture = ANCIENT_STONE_NOR
				m.normal_scale = 0.8
				m.uv1_triplanar = true
				m.uv1_scale = Vector3.ONE * 1.3
			"gk_groove":
				m.albedo_color = Color(0.07, 0.07, 0.07)
			"gk_metal":
				m.albedo_color = Color(0.5, 0.47, 0.4)
				m.metallic = 0.75
				m.roughness = 0.45
			"gk_iron":
				m.albedo_color = Color(0.5, 0.47, 0.44)
				m.metallic = 0.7
				m.roughness = 0.5
			"gk_wood":
				m.albedo_color = Color(0.3, 0.21, 0.14)
				m.roughness = 0.8
			"gk_flesh":   # 균열의 살: 젖은 검자주
				m.albedo_color = Color(0.2, 0.12, 0.17)
				m.roughness = 0.35
			"gk_cold":   # 식은 등불(수도원, 오르엔)
				m.albedo_color = LAMP_COLD * 0.5
				m.emission_enabled = true
				m.emission = LAMP_COLD
				m.emission_energy_multiplier = 3.0
			"gk_amber":   # 바위에 박힌 광석 결정: 속에서만 은은하게
				m.albedo_color = Color(0.62, 0.34, 0.12)
				m.roughness = 0.25
				m.emission_enabled = true
				m.emission = Color(1.0, 0.42, 0.1)
				m.emission_energy_multiplier = 0.28
			_:   # 룬 홈: 녹회빛(이 보스의 색)
				m.albedo_color = Color(0.3, 0.42, 0.34)
				m.emission_enabled = true
				m.emission = Color(0.42, 0.72, 0.54)
				m.emission_energy_multiplier = 1.3
		if GK_GRAIN.has(nm):
			_grain(m, nm)
		_gk_mats[nm] = m
	return _gk_mats[nm]


static func _build_crystals(to_bone: Transform3D, list: Array = CRYSTALS, glow := Color(1.0, 0.42, 0.16),
		energy := 0.2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # 면마다 꺾인 그늘(g1.3.25) — 매끈한 뿔이 아니라 깨진 결정으로 읽히게
	var sides := 5
	for c: Array in list:
		var at: Vector3 = c[0]
		var dir: Vector3 = (c[1] as Vector3).normalized()
		var ln: float = c[2]
		var r: float = c[3]
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := side.cross(dir).normalized()
		# 몸 속에서 시작(0.08 묻힘) → 가운데 조금 불룩 → 뾰족한 끝
		var rings: Array[Array] = []
		for k: Array in [[-0.08, 1.0], [0.38, 1.08], [0.78, 0.55]]:
			var ring: Array[Vector3] = []
			for i in sides:
				var a := TAU * float(i) / float(sides) + 0.3
				ring.append(to_bone * (at + dir * ln * float(k[0]) + (side * cos(a) + up * sin(a)) * r * float(k[1])))
			rings.append(ring)
		var tip := to_bone * (at + dir * ln)
		for j in rings.size() - 1:
			for i in sides:
				var a0: Vector3 = rings[j][i]
				var a1: Vector3 = rings[j][(i + 1) % sides]
				var b0: Vector3 = rings[j + 1][i]
				var b1: Vector3 = rings[j + 1][(i + 1) % sides]
				for v: Vector3 in [a0, b0, b1, a0, b1, a1]:
					st.add_vertex(v)
		for i in sides:
			for v: Vector3 in [rings[2][i], tip, rings[2][(i + 1) % sides]]:
				st.add_vertex(v)
	st.generate_normals()
	# 검은 결정 + 속에서 새는 잿불빛(면마다 반사로 모양이 읽히게) — 통째로 빛나면 "불꽃 왕관"처럼 보임.
	# g1.3.65: 배경 빛 결정과 같은 셰이더로(고급 그래픽에서 표준 재질 빛이 주황 꽃잎처럼 떴다)
	st.set_material(crystal_material(glow.b > 0.3, energy))
	return st.commit()


static var _crystal_mats := {}
## 몸에 박힌 룬 결정 재질(같은 세기끼리 나눠 씀): 빛 룬 = 잿불 호박빛, 뒤틀린 룬 = 탁한 자주(#9a5a86 계열).
## strength = 옛 표준 재질 빛 세기(등 결정 0.2 · 정예 왕관 0.5 · 짐승 가시 0.8 · 뒤틀림 0.9~0.95) — 왕관이 더 밝아
## 등급이 읽히는 차이(아트 규칙 3-4-1)는 그대로 둔다.
static func rune_stone(twisted: bool) -> ShaderMaterial:
	var key := "stone|%s" % twisted
	if not _crystal_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = RUNE_STONE_SHADER
		m.set_shader_parameter(&"noise_tex", CRYSTAL_NOISE)
		if twisted:
			m.set_shader_parameter(&"stone", Color(0.085, 0.07, 0.09))
			m.set_shader_parameter(&"glow", Color(0.8, 0.4, 0.86))
		_crystal_mats[key] = m
	return _crystal_mats[key]


static func crystal_material(twisted: bool, strength := 0.2) -> ShaderMaterial:
	var key := "%s|%d" % [twisted, roundi(strength * 20.0)]
	if not _crystal_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = CRYSTAL_SHADER
		m.set_shader_parameter(&"noise_tex", CRYSTAL_NOISE)
		if twisted:
			m.set_shader_parameter(&"body", Color(0.052, 0.026, 0.046))
			m.set_shader_parameter(&"glow", Color(0.62, 0.30, 0.50))
		else:
			m.set_shader_parameter(&"body", Color(0.07, 0.035, 0.02))
			m.set_shader_parameter(&"glow", Color(1.0, 0.5, 0.2))
		m.set_shader_parameter(&"energy", 0.6 + 1.2 * strength)
		_crystal_mats[key] = m
	return _crystal_mats[key]


## 덧그리기(맞은 순간 번쩍 + 커서 집기 외곽 빛) — 적 하나마다 재질 하나. 둘 다 0이면 떼어 낸다(덧그리기 비용 0).
const OVERLAY_SHADER: Shader = preload("res://src/view/shaders/enemy_overlay.gdshader")
const ASH_SHADER: Shader = preload("res://src/view/shaders/ash_dissolve.gdshader")
var _overlay: ShaderMaterial
var _overlay_on := false
var _ash_mat: ShaderMaterial
var inert: InertialBlend
var _stop_t := 0.0          ## 타격 멈춤(히트스톱) 남은 시간
var _speed_req := 1.0       ## 멈춤이 끝나면 돌아갈 재생 속도
var _hang: Node3D           ## 손에 매단 등불(늘 아래로 늘어지게 매 프레임 맞춤)
var _hang_from: Node3D      ## 등불 고리를 쥔 주먹 자리(뼈에 붙음)
var _hang_swing := Vector3.ZERO
var _staff: Node3D          ## 짚은 지팡이(g1.3.87 세라): 땅 짚은 끝에서 손을 지나 위로 — 매 프레임 맞춤(_plant_staff)
var _staff_tip: Node3D      ## 지팡이 끝 불(늘 위로 서게 지팡이와 따로 둠)
var _staff_grip: Node3D     ## 지팡이를 쥔 주먹 자리(뼈에 붙음)
var _staff_foot := Vector3.ZERO   ## 이 몸 공간(앞 +X)의 짚는 자리


var _rim: ShaderMaterial      ## 주인공 외곽 빛(덧그리기)
var _behind: ShaderMaterial   ## 큰 몸 뒤 실루엣


## 늘 켜진 옅은 윤곽(g1.3.202, 0 = 없음) — 어두운 땅에 묻히는 작은 몸·밤짐승. set_edge로 한 번 정한다.
var overlay_edge := 0.0


func set_edge(k: float, c: Color, top := 0.0) -> void:
	overlay_edge = k
	if k > 0.0:
		if _overlay == null:
			_overlay = ShaderMaterial.new()
			_overlay.shader = OVERLAY_SHADER
		_overlay.set_shader_parameter(&"edge", k)
		_overlay.set_shader_parameter(&"edge_color", c)
		_overlay.set_shader_parameter(&"edge_top", top)
	set_overlay(0.0, 0.0)


## 가려져도 자리가 보이게(이름 있는 적). set_edge로 덧그리기가 켜져 있어야 한다.
func show_behind() -> void:
	if _overlay != null and (_overlay.next_pass == null or _overlay.next_pass == _wound):
		var mark := ShaderMaterial.new()
		mark.shader = BEHIND_MARK_SHADER
		mark.render_priority = 1   # 보이는 몸의 표시가 모두 그려진 뒤
		var line := ShaderMaterial.new()
		line.shader = BEHIND_FOE_SHADER
		line.render_priority = 2   # 가려진 몸 안쪽이 모두 적힌 뒤
		mark.next_pass = line
		if _wound != null:
			_wound.next_pass = mark
			_overlay_rune.next_pass = mark
		else:
			_overlay.next_pass = mark


## 몸에 붙은 불·전기(룬을 건 기술에 맞음). RuneFx가 매 프레임 줄여 넣고, set_overlay가 그린다.
var burn := 0.0
var burn_color := Color(1.0, 0.5, 0.13)


## rune = 켜진 룬이 차오른 높이 0~1(음수면 꺼짐), rune_power = 그 빛의 세기, body_h = 몸 높이(m).
func set_overlay(flash_amount: float, hover_amount: float, rune := -1.0, rune_power := 1.0, body_h := 1.8) -> void:
	var on := flash_amount > 0.001 or hover_amount > 0.001 or rune >= 0.0 or overlay_edge > 0.001 or burn > 0.001 or _wound != null
	if on and _overlay == null:
		_overlay = ShaderMaterial.new()
		_overlay.shader = OVERLAY_SHADER
	if _wound != null and _socket.is_inside_tree():
		if _overlay.next_pass == null:
			_overlay.next_pass = _wound
		_wound.set_shader_parameter(&"wound", Projection((_socket.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * _wound_size), Vector3.ZERO)).affine_inverse()))
		_wound.set_shader_parameter(&"power", heart.lit())
	if on != _overlay_on:
		_overlay_on = on
		for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
			if not _is_line(c):
				(c as MeshInstance3D).material_overlay = (_overlay_rune if c.has_meta(&"rune") else _overlay) if on else _rim_of(c)
	if _overlay_rune != null:
		_overlay_rune.set_shader_parameter(&"flash", flash_amount)
		_overlay_rune.set_shader_parameter(&"hover", hover_amount)
	if on:
		_overlay.set_shader_parameter(&"flash", flash_amount)
		_overlay.set_shader_parameter(&"hover", hover_amount)
		_overlay.set_shader_parameter(&"rune", rune)
		_overlay.set_shader_parameter(&"burn", burn)
		if burn > 0.001:
			_overlay.set_shader_parameter(&"burn_color", Vector3(burn_color.r, burn_color.g, burn_color.b))
		if rune >= 0.0:
			_overlay.set_shader_parameter(&"rune_power", rune_power)
			_overlay.set_shader_parameter(&"base_y", global_position.y)
			_overlay.set_shader_parameter(&"body_h", body_h)


## 잿빛 돌로 굳힘(죽음): 몸 전체에 재 셰이더를 씌운다. crumble 0→1로 위에서부터 부서진다.
func petrify(base_y: float, top_y: float) -> void:
	if _ash_mat == null:
		_ash_mat = ShaderMaterial.new()
		_ash_mat.shader = ASH_SHADER
	_ash_mat.set_shader_parameter(&"base_y", base_y)
	_ash_mat.set_shader_parameter(&"top_y", top_y)
	_ash_mat.set_shader_parameter(&"crumble", 0.0)
	_ash_mat.set_shader_parameter(&"vein", 1.0)
	_ash_mat.set_shader_parameter(&"burn", clampf(burn * 3.0, 0.0, 1.0))
	if burn > 0.001:
		_ash_mat.set_shader_parameter(&"ember", burn_color)
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if _is_line(mi):
			mi.visible = false   # 시위 띠는 재 셰이더로 그리면 2m 판이 됨 — 굳는 동안 숨김
			continue
		mi.material_override = _ash_mat
		mi.material_overlay = null
	_overlay_on = false


func crumble(amount: float, vein: float) -> void:
	if _ash_mat != null:
		_ash_mat.set_shader_parameter(&"crumble", amount)
		_ash_mat.set_shader_parameter(&"vein", vein)


## 되살아남: 굳힘을 걷어 낸다.
func unpetrify() -> void:
	for c: Node in _model.find_children("*", "MeshInstance3D", true, false):
		if _is_line(c):
			(c as MeshInstance3D).visible = true
			continue
		(c as MeshInstance3D).material_override = null
		(c as MeshInstance3D).material_overlay = _rim_of(c)


## 덧씌운 것을 걷은 뒤 돌아갈 덧그리기: 주인공은 외곽 테두리(없앤 채로 두면 한 대 맞은 뒤로 테두리 빛과 큰 보스 뒤 실루엣이
## 그 판 내내 꺼졌다, g1.3.399), 나머지는 없음.
func _rim_of(c: Node) -> Material:
	return c.get_meta(&"rim") if c.has_meta(&"rim") else null   # 기본값 null은 메타가 없을 때마다 오류를 찍는다


## 타격 멈춤: t초 동안 동작을 거의 멈춘다(맞히는 손맛). 규칙 세계는 멈추지 않는다.
func hitstop(t: float) -> void:
	if t <= 0.0:
		return
	_stop_t = maxf(_stop_t, t)
	anim.speed_scale = 0.06


## 맞은 반응(g1.3.142, QA 12-21 「내가 맞았는지 모르겠음」): 몸이 붉게 번쩍 + 윗몸이 맞은 반대쪽으로 꺾였다
## 돌아옴 + 몸이 한 뼘 밀렸다 돌아옴. push = 세계 바닥 좌표(x, z)에서 밀리는 쪽, k = 세기 0~1(체력 대비 피해).
## 동작(클립)은 건드리지 않는다 — 어떤 동작 위에도 얹힌다(직업별 피격 동작은 따로).
func hurt(push: Vector2, k: float, red := true) -> void:
	k = clampf(k, 0.0, 1.0)
	if _hurt_age < 0.12:
		k = maxf(k, _hurt_amp)   # 연달아 맞으면 큰 쪽
	_hurt_age = 0.0
	_hurt_amp = k
	var f := Vector3(push.x, 0.0, push.y)
	var fwd := _model.global_basis.z.normalized() if _model != null else Vector3.FORWARD
	var left := _model.global_basis.x.normalized() if _model != null else Vector3.LEFT
	_hurt_dir = Vector2(f.dot(fwd), f.dot(left)).normalized() if f.length_squared() > 1e-6 else Vector2(-1, 0)
	if cloak != null:
		cloak.external_force = f * (2.0 + 3.0 * k)
	if not red:
		return
	if _overlay == null:
		set_overlay(0.01, 0.0)
	_overlay.set_shader_parameter(&"flash_color", Color(1.0, 0.16, 0.08))
	_hurt_mat_red = true
	if k > 0.5:
		hitstop(0.05)


## 몬스터가 맞은 반응: 꺾임·밀림만(번쩍임·멈춤은 EnemyView가 따로).
func flinch(push: Vector2, k: float) -> void:
	hurt(push, k, false)


func _tick_hurt(delta: float) -> void:
	if _hurt_age > 0.8:
		return
	_hurt_age += delta
	var t := _hurt_age
	# 0.15초 시정수로 풀리는 꺾임을 0.025초 뒤따라간다 → 바로 반응하되, 풀리기 전에 또 맞아도 몸이 제자리로 튀지 않는다(g1.3.195)
	var c := exp(-t / 0.15) if t < 0.7 else 0.0
	var k := 1.0 - exp(-delta / 0.025)
	_hurt_bend = _hurt_bend.lerp(_hurt_dir * c * (HURT_BEND_MIN + (HURT_BEND_MAX - HURT_BEND_MIN) * _hurt_amp), k)
	_hurt_slide = _hurt_slide.lerp(_hurt_dir * c * (HURT_SLIDE_MIN + (HURT_SLIDE_MAX - HURT_SLIDE_MIN) * _hurt_amp), k)
	if _hurt_age > 0.8:
		_hurt_bend = Vector2.ZERO
		_hurt_slide = Vector2.ZERO
	if lean != null:
		_hurt_lean = Vector2(_hurt_bend.x, _hurt_bend.y * 0.8)
		lean.lean_fwd += _hurt_lean.x
		lean.lean_side += _hurt_lean.y
	if _model != null:
		var off := _model.global_basis.z.normalized() * _hurt_slide.x + _model.global_basis.x.normalized() * _hurt_slide.y
		var loc := global_basis.inverse() * Vector3(off.x, 0.0, off.z)
		_model.position.x = loc.x
		_model.position.z = loc.z
	if not _hurt_mat_red:
		return
	var fl := clampf(1.0 - t / 0.22, 0.0, 1.0)
	set_overlay(fl * fl * (0.4 + 0.35 * _hurt_amp), 0.0)
	if fl <= 0.0 and _hurt_mat_red:
		_hurt_mat_red = false
		set_overlay(0.0, 0.0)


## 대검을 한 손으로 휘두르는 동작(평타 1·2타): 왼손을 손잡이에서 놓는다(play 뒤에 부름).
func set_one_hand(on: bool) -> void:
	_grip_goal = 0.0 if on else 1.0


## 다음 동작으로 넘어가기 직전: 지금 보이는 자세를 담아 두고 풀어 준다. blend = 예전 섞는 시간(짧은 것도 최소 SOFT_MIN초).
func soften(blend: float) -> void:
	if inert != null and blend > 0.0:
		inert.begin(clampf(blend * 1.5, SOFT_MIN, 0.3))


const SOFT_MIN := 0.12
const STOP_EASE := 0.04


## 지금 동작의 빠르기만 바꾼다(보스 기술의 준비 버팀 → 내려침, g1.3.110).
func set_anim_speed(speed: float) -> void:
	_speed_req = speed
	if _stop_t <= 0.0:
		anim.speed_scale = speed


## 같은 동작이라도 처음부터 다시(맞아 움찔 등).
func restart(anim_name: String, blend := 0.06, speed := 1.0) -> void:
	current = ""
	play(anim_name, blend, speed)
	anim.seek(0.0, true)


## 동작을 중간(offset초)부터 재생하고, 끝나면 next를 이어 붙인다(공격 → 마무리 동작).
func play_from(anim_name: String, offset: float, speed: float, blend := 0.06, next := "") -> void:
	current = ""
	play(anim_name, blend, speed)
	anim.seek(offset, true)
	anim.clear_queue()
	if next != "" and has_move(next):
		anim.queue(next)


## 망토 흔들림(엔진 스프링 뼈): 망토 뼈 세 줄(cloak_r/c/l_1~3, hero_assemble.py가 만듦)이 동작 위에서
## 관성·중력으로 늦게 따라온다 — 달리면 뒤로 날리고, 멈추면 앞으로 한 번 흔들렸다 가라앉고, 돌면 옆으로 쓸린다.
## 다리·골반 충돌(캡슐·구)로 망토가 다리를 뚫지 않게 한다. 계산은 관절 12개뿐이라 가볍다.
## 순간 이동(지도 바꿈) 뒤에는 reset_cloak()으로 흔들림을 지운다(안 그러면 한 번 크게 휘날림).
func _add_cloak_spring() -> void:
	if skeleton.find_bone("cloak_c_1") < 0:
		return
	cloak = SpringBoneSimulator3D.new()
	cloak.name = "CloakSpring"
	skeleton.add_child(cloak)
	cloak.setting_count = CLOAK_CHAINS.size()
	for i in CLOAK_CHAINS.size():
		var c: String = CLOAK_CHAINS[i]
		cloak.set_root_bone_name(i, "cloak_%s_1" % c)
		cloak.set_end_bone_name(i, "cloak_%s_3" % c)
		cloak.set_extend_end_bone(i, true)
		cloak.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		cloak.set_end_bone_length(i, 0.2)
		cloak.set_radius(i, CLOAK_RADIUS)
		cloak.set_stiffness(i, CLOAK_STIFFNESS)
		cloak.set_drag(i, CLOAK_DRAG)
		cloak.set_gravity(i, CLOAK_GRAVITY)
		cloak.set_gravity_direction(i, Vector3.DOWN)
		cloak.set_enable_all_child_collisions(i, true)
		# 몸 기준으로 흔든다(세계 기준이면 순간 가속(0→6.4m/s를 3프레임에) 때문에 망토가 수평으로 튀어 오른다).
		# 달리기·꺾기의 바람은 아래 _drive_lean에서 외력으로 따로 준다.
		cloak.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		cloak.set_center_node(i, cloak.get_path_to(self))
	for spec: Array in CLOAK_COLLIDERS:
		var bone_name: String = spec[0]
		var radius: float = spec[1]
		var length: float = spec[2]
		if skeleton.find_bone(bone_name) < 0:
			continue
		if length > 0.0:
			var cap := SpringBoneCollisionCapsule3D.new()
			cap.bone_name = bone_name
			cap.radius = radius
			cap.height = length + radius * 2.0
			cap.position_offset = Vector3(0.0, length * 0.5, 0.0)   # 뼈의 +Y = 뼈 방향(자식 쪽)
			cloak.add_child(cap)
		else:
			var ball := SpringBoneCollisionSphere3D.new()
			ball.bone_name = bone_name
			ball.radius = radius
			ball.position_offset = Vector3(0.0, 0.06, 0.0)
			cloak.add_child(ball)


func reset_cloak() -> void:
	if cloak != null:
		cloak.reset()


## 주인공 외곽 테두리 빛(rim.gdshader): 몸·옷·검 메시마다 덧그리기 재질 하나를 같이 쓴다.
func _add_rim() -> void:
	var rim := ShaderMaterial.new()
	rim.shader = RIM_SHADER
	# 손에 든 무기에는 빛을 얹지 않는다(세기 0, 가림 표시만 남김). 칼날·활대·자루는 2~4cm라 거의 모든 면이 화면과 비스듬해
	# 통째로 테두리 빛을 받고, 게임 거리에서는 화소 사이로 끊겨 흰 점선이 됐다(성훈 님 12-22 「등에 흰 점선」, 12-24 윈도우판 대검 날).
	# 룬 덩어리도 잔 모서리마다 흰 점이 찍혀 속불이 묻혔다.
	var mark := ShaderMaterial.new()
	mark.shader = RIM_SHADER
	mark.set_shader_parameter(&"rim_strength", 0.0)
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		if _is_line(n):
			continue
		var held := (weapon != null and weapon.is_ancestor_of(n)) or (weapon_off != null and weapon_off.is_ancestor_of(n))
		(n as MeshInstance3D).material_overlay = mark if held else rim
		n.set_meta(&"rim", mark if held else rim)
	_rim = rim


## 큰 보스 몸 뒤에 가려진 자리를 옅은 실루엣으로 보인다(0 = 끔). 꺼져 있으면 덧그리기 자체를 떼어 비용이 없다.
func see_through(k: float) -> void:
	if _rim == null or (k <= 0.0 and _rim.next_pass == null):
		return
	if _behind == null:
		_behind = ShaderMaterial.new()
		_behind.shader = BEHIND_SHADER
		_behind.render_priority = 1   # 모든 조각의 테두리(스텐실 표시)가 먼저 그려진 뒤
	_behind.set_shader_parameter(&"strength", k)
	_rim.next_pass = _behind if k > 0.0 else null


## 쇠 재질에 하늘 반사 덧칠(metal_env.gdshader)을 next_pass로 단다. 가져온 재질은 모든 인스턴스가 같이 쓰므로
## 한 번만 달린다(next_pass가 이미 있으면 건너뜀). 전역 하늘 반사(Environment)보다 훨씬 싸다 — 쇠 점에서만 계산.
func _add_metal_env(root: Node) -> void:
	for c: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null or not METAL_MATS.has(m.resource_name) or m.next_pass != null:
				continue
			var p := ShaderMaterial.new()
			p.shader = METAL_ENV
			p.set_shader_parameter("albedo_tex", m.albedo_texture)
			if m.roughness_texture != null:
				p.set_shader_parameter("mr_tex", m.roughness_texture)
			p.set_shader_parameter("albedo_color", m.albedo_color)
			p.set_shader_parameter("metallic", m.metallic)
			p.set_shader_parameter("roughness", m.roughness)
			m.next_pass = p


var tool: WorkTool          ## 두 손으로 쓰는 연장(빗자루·갈퀴·삽·곡괭이)


## 주먹 안(쥔 자리)에 붙은 빈 노드. 뼈가 없으면 null.
func fist(side: String) -> Node3D:
	var hand := skeleton.find_bone("hand_" + side)
	var knuckle := skeleton.find_bone("middle_01_" + side)
	if hand < 0 or knuckle < 0:
		return null
	var attach := BoneAttachment3D.new()
	attach.bone_name = "hand_" + side
	skeleton.add_child(attach)
	var at := Node3D.new()
	at.position = (skeleton.get_bone_global_rest(hand).affine_inverse() * skeleton.get_bone_global_rest(knuckle)).origin * 0.85
	attach.add_child(at)
	return at


## 주먹 구멍(자루가 지나가는 곳) — tools/assets/work_moves.py _hole과 같은 셈.
func grip_hole(side: String) -> Node3D:
	var at := fist(side)
	if at == null:
		return null
	var inv := skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + side)).affine_inverse()
	var pick := func(b: String) -> Vector3: return inv * skeleton.get_bone_global_rest(skeleton.find_bone(b + "_01_" + side)).origin
	var axis: Vector3 = (pick.call("index") - pick.call("pinky")).normalized()
	var finger: Vector3 = (pick.call("middle") as Vector3).normalized()
	var fwd := (finger - axis * finger.dot(axis)).normalized()
	at.position = (pick.call("middle") as Vector3) * 0.89 + fwd.cross(axis) * (0.023 if side == "l" else -0.023) - axis * 0.016
	return at


## 대장장이의 왼손: 달군 쇠를 문 집게. 모루 위에 닿는 자리는 tools/assets/work_moves.py TONGS가 정한다.
func _hold_tongs(iron: Material) -> void:
	var at := grip_hole("l")
	if at == null:
		return
	var inv := skeleton.get_bone_global_rest(skeleton.find_bone("hand_l")).affine_inverse()
	var pinky := inv * skeleton.get_bone_global_rest(skeleton.find_bone("pinky_01_l")).origin
	var y := (inv * skeleton.get_bone_global_rest(skeleton.find_bone("index_01_l")).origin - pinky).normalized()
	at.basis = Basis(Quaternion(Vector3.UP, y))
	for s: float in [-1.0, 1.0]:
		var arm := CylinderMesh.new()
		arm.top_radius = 0.006
		arm.bottom_radius = 0.008
		arm.height = 0.5
		arm.radial_segments = 5
		arm.rings = 1
		at.add_child(_part(arm, iron, Transform3D(Basis(Vector3.RIGHT, s * 0.05), Vector3(0, 0.16, 0))))
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.5, 0.16, 0.05)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.34, 0.08)
	hot.emission_energy_multiplier = 1.6
	hot.roughness = 0.7
	var billet := BoxMesh.new()
	billet.size = Vector3(0.035, 0.2, 0.03)
	at.add_child(_part(billet, hot, Transform3D(Basis(), Vector3(0, 0.47, 0))))


## 손에 드는 것(야영지 사람들, g1.3.3): "hammer" = 대장장이 망치(오른손, 자루가 주먹을 꿰뚫음),
## "lantern" = 등불(왼손 고리에 매달려 늘 아래로 늘어짐 — 손 자세와 상관없이 무게로 처진다),
## "staff" = 세라의 룬 불꽃 지팡이(g1.3.87, 시안 j01: 오른손, 땅을 짚은 채 손이 움직이면 기울고 끝에 룬 불꽃).
func hold(item: String) -> void:
	if WorkTool.has_kind(item):
		var right := grip_hole("r")
		var left := grip_hole("l")
		if right == null or left == null:
			return
		tool = WorkTool.new()
		add_child(tool)
		var sh := _skel_to_self() * skeleton.get_bone_global_rest(skeleton.find_bone("upperarm_r")).origin
		tool.setup(self, item, right, left, signf(sh.z))
		return
	var side := "l" if item == "lantern" else "r"
	var hand := skeleton.find_bone("hand_" + side)
	if hand < 0:
		return
	var inv := skeleton.get_bone_global_rest(hand).affine_inverse()
	var p_index := inv * skeleton.get_bone_global_rest(skeleton.find_bone("index_01_" + side)).origin
	var p_pinky := inv * skeleton.get_bone_global_rest(skeleton.find_bone("pinky_01_" + side)).origin
	var p_middle := inv * skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_" + side)).origin
	var axis := (p_index - p_pinky).normalized()   # 주먹 구멍 방향(새끼 → 검지)
	var finger := p_middle.normalized()
	var fwd := (finger - axis * finger.dot(axis)).normalized()
	var flat := fwd.cross(axis).normalized()
	var palm := p_middle * 0.62 - flat * 0.03
	var attach := BoneAttachment3D.new()
	attach.bone_name = "hand_" + side
	skeleton.add_child(attach)
	var grip_at := Node3D.new()
	grip_at.transform = Transform3D(Basis(fwd, axis, flat), palm)
	attach.add_child(grip_at)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.09, 0.085, 0.08)
	iron.metallic = 0.6
	iron.roughness = 0.5
	match item:
		"hammer":
			var wood := StandardMaterial3D.new()
			wood.albedo_color = Color(0.22, 0.16, 0.11)
			wood.roughness = 0.85
			var handle := CylinderMesh.new()
			handle.top_radius = 0.016
			handle.bottom_radius = 0.02
			handle.height = 0.44
			handle.radial_segments = 6
			handle.rings = 1
			grip_at.add_child(_part(handle, wood, Transform3D(Basis(), Vector3(0, 0.08, 0))))
			var head := BoxMesh.new()
			head.size = Vector3(0.17, 0.065, 0.065)   # 망치 머리는 자루와 직각(손가락 쪽으로 내려침)
			grip_at.add_child(_part(head, iron, Transform3D(Basis(), Vector3(0.02, 0.29, 0))))
			_hold_tongs(iron)
		"staff":
			_hold_staff(grip_at)
		"spear":
			_hold_staff(grip_at, true)
		"lantern":
			_hang_from = grip_at
			_hang = Node3D.new()
			_hang.top_level = true
			add_child(_hang)
			var cage := CylinderMesh.new()
			cage.top_radius = 0.06
			cage.bottom_radius = 0.075
			cage.height = 0.2
			cage.radial_segments = 6
			cage.rings = 1
			_hang.add_child(_part(cage, iron, Transform3D(Basis(), Vector3(0, -0.2, 0))))
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.35, 0.22, 0.1)
			glass.emission_enabled = true
			glass.emission = Color(1.0, 0.66, 0.32)
			glass.emission_energy_multiplier = 2.4
			var core := CylinderMesh.new()
			core.top_radius = 0.05
			core.bottom_radius = 0.06
			core.height = 0.15
			core.radial_segments = 6
			core.rings = 1
			_hang.add_child(_part(core, glass, Transform3D(Basis(), Vector3(0, -0.2, 0))))
			var bail := TorusMesh.new()
			bail.inner_radius = 0.045
			bail.outer_radius = 0.055
			bail.rings = 8
			bail.ring_segments = 4
			_hang.add_child(_part(bail, iron, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.06, 0))))


## 이 몸의 모든 그림 층을 바꾼다(주인공 = HERO_LAYER).
func set_layers(mask: int) -> void:
	for c: Node in find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers = mask


const BELT_LANTERN_SCALE := 1.4   ## 허리 등불 크기 배율(아래 add_belt_lantern)


## 룬 방랑자의 허리 등불(g1.3.83, 컨셉 대조표 3줄 · 시안 i02b 「광전사 — 손에 든 등불」 · o01 「룬 등불 — 호박 결정」):
## 예전엔 주인공 머리 위 2.6m에 안 보이는 빛만 있어 '이유 없이 밝은 곳'이 생겼다 → 빛은 보이는 등불에서 나온다.
## 손에 든 등을 보이거나 감추고, 불을 켜거나 끈다(프롤로그의 그란, g1.3.366).
func hand_lantern(shown: bool, burning: bool) -> void:
	_show_hang(shown, burning)


## 허리의 등을 보이거나 감추고, 불을 켜거나 끈다(프롤로그에서는 받아 들기 전까지 없다, g1.3.366).
func belt_lantern(shown: bool, burning: bool) -> void:
	_show_hang(shown, burning)


var _hang_state := -1

func _show_hang(shown: bool, burning: bool) -> void:
	var now := (1 if shown else 0) + (2 if burning else 0)
	if _hang == null or now == _hang_state:
		return
	_hang_state = now
	_hang.visible = shown
	for n: Node in _hang.find_children("*", "MeshInstance3D", true, false):
		var mat := (n as MeshInstance3D).get_active_material(0) as StandardMaterial3D
		if mat != null and mat.emission_enabled:
			if not mat.has_meta("glow"):
				mat.set_meta("glow", mat.emission_energy_multiplier)
			mat.emission_energy_multiplier = float(mat.get_meta("glow")) if burning else 0.0


## 왼 허리 뒤(룬 함 뒤쪽)에 사슬로 매달아 늘 아래로 처지고 걸음에 흔들린다(_swing_hang). 돌려주는 자리 = 결정 가운데(빛을 붙일 곳).
func add_belt_lantern() -> Node3D:
	var hip := skeleton.find_bone("pelvis")
	if hip < 0 or _hang != null:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = "pelvis"
	skeleton.add_child(att)
	var hook := Node3D.new()
	# 쉬는 자세 뼈대 공간: 앞 +Z, 왼쪽 +X(룬 함이 x 0.21에 있음) → 룬 함 뒤, 허리띠 높이
	hook.transform = skeleton.get_bone_global_rest(hip).affine_inverse() * Transform3D(Basis(), Vector3(0.17, 0.98, -0.11))
	att.add_child(hook)
	_hang_from = hook
	_hang = Node3D.new()
	_hang.top_level = true
	add_child(_hang)
	var brass := StandardMaterial3D.new()   # 오래된 놋쇠(검게 삭은 금빛) — 새 금속 광택 금지(아트 규칙 6장)
	brass.albedo_color = Color(0.2, 0.15, 0.09)
	brass.metallic = 0.7
	brass.roughness = 0.5
	var glass := StandardMaterial3D.new()   # 호박빛 유리
	glass.albedo_color = Color(0.3, 0.17, 0.06)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.55, 0.2)
	glass.emission_energy_multiplier = 1.8
	glass.roughness = 0.25
	var crystal := StandardMaterial3D.new()  # 안에서 타는 빛 룬 결정(핵은 흰빛에 가깝게, 아트 규칙 0-4 「빛 룬」)
	crystal.albedo_color = Color(1.0, 0.8, 0.5)
	crystal.emission_enabled = true
	crystal.emission = Color(1.0, 0.72, 0.36)
	crystal.emission_energy_multiplier = 4.0
	crystal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# 실제 크기(높이 0.22m)는 기본 줌에서 5화소 남짓이라 '빛이 나오는 곳'으로 안 읽혔다(z83 가까이 캡처) → 1.4배로 키운다
	# (디아블로·POE류 주인공 소품처럼 읽히게 과장). 빛(socket)은 키운 몸통 밖에 둬 빛 범위가 크기에 끌려가지 않게 한다.
	var body := Node3D.new()
	body.scale = Vector3.ONE * BELT_LANTERN_SCALE
	_hang.add_child(body)
	var bail := TorusMesh.new()
	bail.inner_radius = 0.022
	bail.outer_radius = 0.03
	bail.rings = 8
	bail.ring_segments = 4
	body.add_child(_part(bail, brass, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.035, 0))))
	var cap := CylinderMesh.new()            # 지붕(육각 뿔)
	cap.top_radius = 0.012
	cap.bottom_radius = 0.06
	cap.height = 0.045
	cap.radial_segments = 6
	cap.rings = 1
	body.add_child(_part(cap, brass, Transform3D(Basis(), Vector3(0, -0.075, 0))))
	var pane := CylinderMesh.new()           # 육각 유리 몸통
	pane.top_radius = 0.042
	pane.bottom_radius = 0.046
	pane.height = 0.11
	pane.radial_segments = 6
	pane.rings = 1
	body.add_child(_part(pane, glass, Transform3D(Basis(), Vector3(0, -0.155, 0))))
	for k in 6:                              # 놋쇠 기둥 여섯(유리 모서리)
		var a := TAU * (float(k) + 0.5) / 6.0
		var bar := BoxMesh.new()
		bar.size = Vector3(0.008, 0.12, 0.008)
		body.add_child(_part(bar, brass, Transform3D(Basis(), Vector3(cos(a) * 0.046, -0.155, sin(a) * 0.046))))
	var base := CylinderMesh.new()
	base.top_radius = 0.05
	base.bottom_radius = 0.036
	base.height = 0.03
	base.radial_segments = 6
	base.rings = 1
	body.add_child(_part(base, brass, Transform3D(Basis(), Vector3(0, -0.225, 0))))
	var gem := PrismMesh.new()               # 결정: 위아래로 뾰족한 두 뿔
	gem.size = Vector3(0.03, 0.05, 0.03)
	body.add_child(_part(gem, crystal, Transform3D(Basis(), Vector3(0, -0.13, 0))))
	body.add_child(_part(gem, crystal, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.18, 0))))
	var socket := Node3D.new()
	socket.position = Vector3(0, -0.155 * BELT_LANTERN_SCALE, 0)
	_hang.add_child(socket)
	_swing_hang(0.016)
	return socket


## 옷 색 바꾸기(야영지 사람마다 조금씩): 옷 재질만 이 사람 것으로 복사해 색을 곱한다.
func tint_cloth(c: Color) -> void:
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m != null and m.resource_name.begins_with("npc_cloth"):   # 농부 조각·사냥꾼 조각(g1.3.40)
				var m2 := m.duplicate() as StandardMaterial3D
				m2.albedo_color = c
				mi.set_surface_override_material(i, m2)


## 옷 갈래마다 다른 색(12-24, 머리부터 발까지 한 색이면 찰흙 인형처럼 보임): dye = 그 사람의 물들인 천, seed = 사람마다 고정된 수.
## 속옷은 물들이지 않은 아마, 바지는 어두운 모직(꼭짓점 색), 머릿수건·숄은 dye와 가장 먼 색, 가죽은 갈색 셋 가운데 하나.
const CAMP_BODY := ["npc_m", "npc_m2", "npc_m3", "npc_m4", "npc_hood", "npc_f", "npc_f2", "npc_f3", "npc_f4", "npc_coat_m", "npc_coat_f",
	"npc_dig", "npc_smith", "npc_merchant", "npc_elder", "npc_child_f", "npc_child_m"]
const WRAPS: Array[Color] = [Color(0.42, 0.27, 0.2), Color(0.66, 0.3, 0.25), Color(0.4, 0.46, 0.34), Color(0.36, 0.42, 0.52), Color(0.34, 0.33, 0.35), Color(0.7, 0.5, 0.28)]   # 두건·숄: 아마 윗옷보다 늘 짙게(12-24 우물 두 사람이 머리부터 허리까지 한 색)
const LINENS: Array[Color] = [Color(1.24, 1.21, 1.13), Color(0.98, 0.98, 0.97), Color(1.12, 0.98, 0.82), Color(0.82, 0.8, 0.74)]   # 속옷·앞치마: 바랜 흰색·잿빛·호두 물·때 탄 것
const HIDES: Array[Color] = [Color(2.1, 1.65, 1.4), Color(2.5, 1.85, 1.45), Color(1.6, 1.42, 1.35)]


## 지도에 적힌 옷 색을 염색한 모직답게: 색은 조금 더 뚜렷하게, 밝기는 낮게(속옷·살갗과 갈린다).
static func dye_of(c: Color) -> Color:
	var m := (c.r + c.g + c.b) / 3.0
	var v := minf(m * 0.85, 0.92)
	var f := func(x: float) -> float: return clampf(1.0 + (x / m - 1.0) * 0.72, 0.6, 1.3) * v
	return Color(f.call(c.r), f.call(c.g), f.call(c.b))


## 얼굴·머리 모양·수염·살빛·체형을 이 수로 고른다(12-24). want로 몇 칸만 정할 수도 있다(이름 있는 사람).
func vary(seed_: int, want := {}) -> void:
	look = VillagerLook.pick(body_name, seed_, want)
	look_seed = seed_
	free_look = want.is_empty()
	VillagerLook.wear(_model, skeleton, look)


## 둘레 사람과 얼굴·머리 모양이 겹치면 다른 수로 다시 고른다(used = 얼굴 이름, 성별+머리 모양).
func look_apart(used: Dictionary) -> void:
	if look.is_empty() or not free_look:
		return
	var best := look
	var least := 9
	for k in 12:
		var o := look if k == 0 else VillagerLook.pick(body_name, look_seed + k * 101)
		var same := (2 if used.has(o["face"]) else 0) + (1 if used.has(str(o["face"]).left(1) + str(o["hair"])) else 0)
		if same < least:
			least = same
			best = o
		if same == 0:
			break
	if best != look:
		look = best
		VillagerLook.wear(_model, skeleton, look)


func tint_outfit(c: Color, seed_: int) -> void:
	if not look.is_empty():      # 새 마을 사람은 옷 색까지 한 벌로 지어져 있다(tools/assets/people.py)
		return
	var dye := dye_of(c)
	var wrap := WRAPS[seed_ % WRAPS.size()]
	var other := WRAPS[(seed_ / 7 + 3) % WRAPS.size()]
	var far := func(a: Color) -> float: return absf(a.r - dye.r) + absf(a.g - dye.g) + absf(a.b - dye.b)
	if far.call(other) > far.call(wrap):
		wrap = other
	var tones := {"npc_cloth_mh": dye, "camp_wrap": wrap, "camp_plain": LINENS[seed_ % LINENS.size()],
		"camp_leather": HIDES[seed_ / 3 % HIDES.size()]}
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or not tones.has(m.resource_name):
				continue
			var m2 := m.duplicate() as StandardMaterial3D
			var t: Color = tones[m.resource_name]
			m2.albedo_color = Color(t.r, t.g, t.b)
			m2.vertex_color_use_as_albedo = true      # 주름 골의 그늘(tools/assets/folds.py)
			match m.resource_name:
				"camp_plain":
					m2.uv1_scale = Vector3(1.25, 1.25, 1.0)      # 고운 아마
			mi.set_surface_override_material(i, m2)


## 외투 색(g1.3.87): 방랑자 긴 외투·행상인 덧옷(camp_coat)만 이 사람 것으로 복사해 색을 곱한다(안 옷·목도리는 tint_cloth).
func tint_coat(c: Color) -> void:
	if not look.is_empty():
		return
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m != null and m.resource_name == "camp_coat":
				var m2 := m.duplicate() as StandardMaterial3D
				m2.albedo_color = c
				m2.vertex_color_use_as_albedo = true
				mi.set_surface_override_material(i, m2)


## 사람마다 피부·머리카락 색을 조금씩(g1.3.40, 「NPC가 다 똑같이 생겼어」): 얼굴 원본이 남녀 하나씩이라 색·머리 모양으로 가른다.
func tint_look(skin: Color, hair: Color, grey := false) -> void:
	if not look.is_empty():      # 새 마을 사람은 살빛·머리 색이 사람마다 정해져 있다
		return
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m == null:
				m = mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			var c := Color.WHITE
			if m.resource_name in ["hero_skin", "hero_face", "npc_face_f"]:
				c = skin
			elif m.resource_name == "hero_hair":
				c = hair
				if grey:   # g1.3.87 세라의 흰 머리: 머리카락 질감이 갈색이라 곱하기로는 안 희어진다 → 질감 빼고 색만(결은 법선 지도로)
					var mg := m.duplicate() as StandardMaterial3D
					mg.albedo_texture = null
					mg.albedo_color = Color(hair.r * 0.62, hair.g * 0.62, hair.b * 0.62)
					mi.set_surface_override_material(i, mg)
					continue
			else:
				continue
			var m2 := m.duplicate() as StandardMaterial3D
			m2.albedo_color = c
			mi.set_surface_override_material(i, m2)


const SPEAR_LEN := 2.05     ## 하늬재 군사의 창 자루(m)
const STAFF_LEN := 1.62     ## 세라 지팡이 길이(m, 세라 키 약 1.6m — 시안 j01처럼 머리 위로 조금 솟게)


## 뼈대 공간 → 이 몸(CharacterModel, 앞 +X) 공간.
func _skel_to_self() -> Transform3D:
	var rel := Transform3D.IDENTITY
	var n: Node = skeleton
	while n != null and n != self:
		rel = (n as Node3D).transform * rel
		n = n.get_parent()
	return rel


## 세라의 지팡이(g1.3.87, 시안 j01 「룬 불꽃 지팡이」): 비틀린 나무 자루 + 끝의 쇠테에 박힌 호박 룬 돌 + 룬 불꽃(FireFx "rune").
## 자루는 손에 박아 두지 않고 '땅을 짚은 끝 → 주먹'을 잇는 선 위에 세운다 — 말하며 손짓해도 끝은 땅에 붙어 있고 자루만 기운다.
## 짚는 자리 = 쉬는 자세 오른 어깨를 땅에 내린 곳에서 바깥 0.12m·앞 0.1m(손을 늘어뜨린 손 밑).
## 창 한 자루(g1.3.208, 하늬재 군사): 지팡이처럼 땅을 짚고 선다. 곧은 자루 + 주워 간 합금 날(가로 막이·깃발 없음).
func _spear_parts() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.17, 0.125, 0.09)
	wood.roughness = 0.82
	var pole := CylinderMesh.new()
	pole.top_radius = 0.014
	pole.bottom_radius = 0.018
	pole.height = SPEAR_LEN
	pole.radial_segments = 6
	pole.rings = 1
	_staff.add_child(_part(pole, wood, Transform3D(Basis(), Vector3(0, SPEAR_LEN * 0.5, 0))))
	var alloy := StandardMaterial3D.new()
	alloy.albedo_color = Color(0.42, 0.42, 0.4)
	alloy.metallic = 0.7
	alloy.roughness = 0.42
	var bind := CylinderMesh.new()
	bind.top_radius = 0.02
	bind.bottom_radius = 0.023
	bind.height = 0.13
	bind.radial_segments = 6
	bind.rings = 1
	_staff.add_child(_part(bind, alloy, Transform3D(Basis(), Vector3(0, SPEAR_LEN - 0.03, 0))))
	var blade := PrismMesh.new()
	blade.size = Vector3(0.062, 0.3, 0.016)
	_staff.add_child(_part(blade, alloy, Transform3D(Basis(), Vector3(0, SPEAR_LEN + 0.18, 0))))


func _hold_staff(grip_at: Node3D, spear := false) -> void:
	_staff_grip = grip_at
	var sh := _skel_to_self() * skeleton.get_bone_global_rest(skeleton.find_bone("upperarm_r")).origin
	var side := Vector3(0.0, 0.0, sh.z).normalized()
	_staff_foot = Vector3(0.1, 0.0, sh.z) + side * 0.12
	_staff = Node3D.new()
	_staff.top_level = true
	add_child(_staff)
	if spear:
		_spear_parts()
		_plant_staff()
		return
	var wood := StandardMaterial3D.new()   # 손때 묻은 검은 나무(바탕색은 잿빛 판화 — 짙은 갈색)
	wood.albedo_color = Color(0.13, 0.095, 0.07)
	wood.roughness = 0.8
	for k in 2:   # 두 가닥을 꼬아 올린 자루(가닥마다 반 바퀴씩 비틀린 얇은 기둥 여러 마디)
		for i in 8:
			var t0 := float(i) / 8.0
			var seg := CylinderMesh.new()
			seg.top_radius = 0.014
			seg.bottom_radius = 0.016
			seg.height = STAFF_LEN / 8.0 + 0.01
			seg.radial_segments = 5
			seg.rings = 1
			var a := TAU * (t0 * 2.5 + float(k) * 0.5)
			var off := Vector3(cos(a), 0.0, sin(a)) * 0.008
			_staff.add_child(_part(seg, wood, Transform3D(Basis(Vector3.UP, a), off + Vector3(0, (t0 + 0.0625) * STAFF_LEN, 0))))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.09, 0.08, 0.075)
	iron.metallic = 0.6
	iron.roughness = 0.5
	var ring := TorusMesh.new()   # 돌을 죈 쇠테 둘
	ring.inner_radius = 0.026
	ring.outer_radius = 0.034
	ring.rings = 10
	ring.ring_segments = 4
	_staff.add_child(_part(ring, iron, Transform3D(Basis(), Vector3(0, STAFF_LEN - 0.05, 0))))
	_staff.add_child(_part(ring, iron, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, STAFF_LEN - 0.02, 0))))
	var stone := StandardMaterial3D.new()   # 호박 룬 돌(빛 룬 — 핵은 흰빛에 가깝게, 아트 규칙 0-4)
	stone.albedo_color = Color(0.5, 0.3, 0.1)
	stone.emission_enabled = true
	stone.emission = Color(1.0, 0.64, 0.28)
	stone.emission_energy_multiplier = 2.2
	var gem := PrismMesh.new()
	gem.size = Vector3(0.036, 0.05, 0.036)
	_staff.add_child(_part(gem, stone, Transform3D(Basis(), Vector3(0, STAFF_LEN - 0.005, 0))))
	_staff.add_child(_part(gem, stone, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, STAFF_LEN - 0.055, 0))))
	_staff_tip = Node3D.new()
	_staff_tip.top_level = true
	add_child(_staff_tip)
	# 쿼터뷰 거리에서 점이 아니라 불로 읽히게 벽 횃불(r 0.07·h 0.56)보다 조금 작게
	_staff_tip.add_child(FireFx.flame(Vector3.ZERO, 0.06, 0.44, "rune", "torch"))
	_plant_staff()


## 지팡이 세우기: 짚은 끝(이 몸 공간 → 세계)에서 주먹을 잇는 방향으로. 너무 누우면(손을 크게 휘저을 때) 세로에서 25°까지만.
func _plant_staff() -> void:
	var foot := global_transform * _staff_foot
	var up := _staff_grip.global_position - foot
	if up.length() < 0.2:
		up = Vector3.UP
	up = up.normalized()
	var tilt := up.angle_to(Vector3.UP)
	if tilt > deg_to_rad(25.0):
		up = Vector3.UP.slerp(up, deg_to_rad(25.0) / tilt).normalized()
	_staff.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), foot)
	if _staff_tip != null:
		_staff_tip.global_position = foot + up * (STAFF_LEN + 0.015)


## 얼굴 가면(g1.3.77 → g1.3.87 다시, 시안 j03 「가면 행상인 — 두건·뼈 가면」): 깊은 두건 그늘 속에 뜨는 창백한 은빛 뼈 가면.
## 예전 가면(흰 반구 + 분홍 빛 한 획)은 '흰 빵'으로 읽혔다(성훈 님 12-20) → 긴 얼굴(이마 넓고 턱 쪽으로 좁게) + 콧날 능선 +
## 검게 파인 아몬드 눈구멍 + 입 자리 가는 홈, 빛나는 획은 뺐다(시안 j03에 없음). 바탕색은 삭은 은·뼈(새 금속 광택 금지, 아트 6장).
const MASK_AT := Vector3(0.0, 0.06, 0.1)   ## g1.3.87: 0.085는 깊은 두건 몸(camp_merchant)의 코끝이 가면을 뚫었다

func wear_mask() -> void:
	var hb := skeleton.find_bone("Head")
	if hb < 0:
		return
	var rest := skeleton.get_bone_global_rest(hb)
	# 모델 공간(앞 = +Z, 게임 앞 +X로 돌리기 전) → 뼈대 공간. 이 노드 공간은 앞이 +X라 가면이 머리 옆에
	# 붙었다(g1.3.77 가까이 캡처) → _model에서 뼈대까지 부모 사슬의 local transform만 곱한다.
	var rel := Transform3D.IDENTITY
	var n: Node = skeleton
	while n != null and n != _model:
		rel = (n as Node3D).transform * rel
		n = n.get_parent()
	var to_skel := rel.affine_inverse()
	var face := Transform3D(to_skel.basis, rest.origin + to_skel.basis * MASK_AT)
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"
	skeleton.add_child(att)
	var holder := Node3D.new()
	holder.transform = rest.affine_inverse() * face
	att.add_child(holder)
	var bone_mat := StandardMaterial3D.new()
	bone_mat.albedo_color = Color(0.5, 0.49, 0.46)
	bone_mat.metallic = 0.35
	bone_mat.roughness = 0.42
	var shell := SphereMesh.new()
	shell.radius = 0.1
	shell.height = 0.1
	shell.is_hemisphere = true
	shell.radial_segments = 16
	shell.rings = 6
	# 위(이마) 넓고 아래(턱) 좁은 긴 얼굴: 반구 둘을 겹친다 — 위는 넓고 얕게, 아래는 좁고 길게 내려 뾰족한 턱
	holder.add_child(_part(shell, bone_mat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(0.74, 0.9, 0.6)),
		Vector3(0, 0.022, 0))))
	holder.add_child(_part(shell, bone_mat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(0.5, 1.15, 0.52)),
		Vector3(0, -0.018, 0.004))))
	var ridge := PrismMesh.new()   # 콧날: 이마에서 내려와 코끝에서 끝나는 세모 능선
	ridge.size = Vector3(0.03, 0.085, 0.03)
	holder.add_child(_part(ridge, bone_mat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.25),
		Vector3(0, 0.0, 0.05)).rotated_local(Vector3.RIGHT, -0.12)))
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.015, 0.013, 0.015)
	dark.roughness = 1.0
	var eye := SphereMesh.new()   # 아몬드 눈구멍(납작한 타원 — 그늘 속에서도 해골처럼 읽히게 크게)
	eye.radius = 0.024
	eye.height = 0.02
	eye.radial_segments = 8
	eye.rings = 3
	for sx: float in [-1.0, 1.0]:
		holder.add_child(_part(eye, dark, Transform3D(Basis(Vector3.BACK, sx * 0.32).scaled(Vector3(1.0, 0.72, 0.5)),
			Vector3(sx * 0.032, 0.022, 0.054))))
	var slit := BoxMesh.new()   # 입 자리 가는 홈
	slit.size = Vector3(0.03, 0.004, 0.01)
	holder.add_child(_part(slit, dark, Transform3D(Basis(), Vector3(0, -0.05, 0.05))))


## 행상인 장신구(g1.3.87, 시안 j03 「등불·장신구」): 가슴에 늘어뜨린 구슬 줄 셋(청록·호박 유리 + 뼈·나무 구슬) + 줄 끝 매단 것
## (작은 병·놋 원판·뼈 이빨). 쉬는 자세 몸 앞면(camp_merchant.glb에서 잰 앞 겉면 + 2cm)을 따라 늘어진 줄을 가슴뼈(spine_03)에 붙인다.
## 유리 구슬만 아주 조금 빛나게(어두운 천막에서 색 점으로 읽히게, 바탕은 잿빛 — 색은 빛에만).
func wear_beads() -> void:
	var sb := skeleton.find_bone("spine_03")
	if sb < 0:
		return
	var rel := Transform3D.IDENTITY
	var n: Node = skeleton
	while n != null and n != _model:
		rel = (n as Node3D).transform * rel
		n = n.get_parent()
	var to_skel := rel.affine_inverse()
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_03"
	skeleton.add_child(att)
	var holder := Node3D.new()
	holder.transform = skeleton.get_bone_global_rest(sb).affine_inverse() * Transform3D(to_skel.basis, to_skel.origin)
	att.add_child(holder)
	# 줄: [목 옆 x, 가장 낮은 곳 높이, 가운데 치우침, 구슬 수]
	var strands := [[0.07, 1.27, 0.0, 22], [0.085, 1.17, 0.02, 28], [0.1, 1.07, -0.025, 34]]
	var cols := [Color(0.16, 0.38, 0.35, 1.0), Color(0.5, 0.3, 0.12, 1.0), Color(0.5, 0.47, 0.41, 0.0), Color(0.24, 0.16, 0.1, 0.0),
		Color(0.3, 0.26, 0.34, 0.0), Color(0.42, 0.4, 0.36, 0.0)]
	var xfs: Array[Transform3D] = []
	var cs: Array[Color] = []
	var ends: Array[Vector3] = []
	for si in strands.size():
		var st: Array = strands[si]
		var cnt := int(st[3])
		for i in cnt + 1:
			var t := float(i) / float(cnt)
			var u := t * 2.0 - 1.0                       # -1(왼 목) ~ 1(오른 목)
			var y := lerpf(1.47, float(st[1]), 1.0 - u * u)   # 늘어진 줄(포물선)
			var x := u * float(st[0]) + float(st[2]) * (1.0 - u * u)
			var p := Vector3(x, y, _chest_front(y) + 0.02)
			xfs.append(Transform3D(Basis().scaled(Vector3.ONE * float(BEAD_K[(i * 7 + si * 3) % 4])), p))
			cs.append(cols[(i * 5 + si * 3) % cols.size()])
			if i == cnt >> 1:
				ends.append(p)
	var bead := SphereMesh.new()
	bead.radius = 0.0085
	bead.height = 0.016
	bead.radial_segments = 6
	bead.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bead
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.material_override = _bead_material()
	holder.add_child(mmi)
	# 줄 끝 매단 것: 작은 병(청록 유리) · 놋 원판 · 뼈 이빨
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.3, 0.28)
	glass.emission_enabled = true
	glass.emission = Color(0.25, 0.6, 0.55)
	glass.emission_energy_multiplier = 0.5
	glass.roughness = 0.2
	var bottle := CylinderMesh.new()
	bottle.top_radius = 0.008
	bottle.bottom_radius = 0.016
	bottle.height = 0.045
	bottle.radial_segments = 6
	bottle.rings = 1
	holder.add_child(_part(bottle, glass, Transform3D(Basis(), ends[0] + Vector3(0, -0.03, 0.005))))
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.24, 0.18, 0.1)
	brass.metallic = 0.7
	brass.roughness = 0.45
	var disc := CylinderMesh.new()
	disc.top_radius = 0.022
	disc.bottom_radius = 0.022
	disc.height = 0.005
	disc.radial_segments = 10
	disc.rings = 1
	holder.add_child(_part(disc, brass, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), ends[1] + Vector3(0, -0.028, 0.008))))
	var tooth_mat := StandardMaterial3D.new()
	tooth_mat.albedo_color = Color(0.55, 0.52, 0.46)
	tooth_mat.roughness = 0.6
	var tooth := PrismMesh.new()
	tooth.size = Vector3(0.018, 0.045, 0.012)
	holder.add_child(_part(tooth, tooth_mat, Transform3D(Basis(Vector3.RIGHT, PI), ends[2] + Vector3(0, -0.03, 0.006))))


## 쉬는 자세 행상인 몸(camp_merchant.glb, 어깨 망토 포함) 앞 겉면 z(모델 공간, 앞 +Z) — x 0·0.08에서 잰 값 중 큰 쪽.
func _chest_front(y: float) -> float:
	var ys := [1.0, 1.05, 1.1, 1.15, 1.2, 1.25, 1.3, 1.35, 1.4, 1.45, 1.5]
	var zs := [0.148, 0.157, 0.142, 0.14, 0.145, 0.146, 0.156, 0.154, 0.137, 0.116, 0.103]
	if y <= ys[0]:
		return zs[0]
	for i in ys.size() - 1:
		if y <= ys[i + 1]:
			return lerpf(zs[i], zs[i + 1], (y - ys[i]) / (ys[i + 1] - ys[i]))
	return zs[zs.size() - 1]


const BEAD_K := [1.0, 1.5, 0.8, 1.2]   ## 구슬 크기 섞기(고른 크기는 전구 줄처럼 읽혔다)
static var _bead_mat: ShaderMaterial

## 구슬 재질: 색은 인스턴스 색(rgb), 빛남은 알파(유리 1 · 뼈·나무 0).
static func _bead_material() -> ShaderMaterial:
	if _bead_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_back;
varying vec4 col;
void vertex() { col = COLOR; }
void fragment() {
	ALBEDO = col.rgb;
	ROUGHNESS = mix(0.6, 0.25, col.a);
	METALLIC = 0.1;
	EMISSION = col.rgb * col.a * 0.12;
}
"""
		_bead_mat = ShaderMaterial.new()
		_bead_mat.shader = sh
	return _bead_mat


func _part(mesh: Mesh, mat: Material, t: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 매단 등불: 주먹 자리를 따라가되 몸통은 늘 아래로(손이 움직이면 살짝 흔들리다 가라앉음).
func _swing_hang(delta: float) -> void:
	var top := _hang_from.global_position
	var prev := _hang.global_position
	var vel := (top - prev) / maxf(delta, 0.001)
	_hang_swing = _hang_swing.lerp(Vector3(-vel.x, 0.0, -vel.z) * 0.06, clampf(delta * 6.0, 0.0, 1.0))
	var down := (Vector3.DOWN + _hang_swing).normalized()
	var b := Basis(Quaternion(Vector3.DOWN, down))
	_hang.global_transform = Transform3D(b, top)


## 광전사 덧장비(g1.3.52, tools/assets/procgen.py hero_gear): 쉬는 자세 뼈대 공간에서 지은 조각을 뼈에 붙인다.
## 조각 변환 = 그 뼈 쉬는 자세의 역행렬 → 쉬는 자세에서 지은 자리 그대로, 움직이면 뼈를 따라간다(굳은 판·털 깃이라 피부 입힘 불필요).
func _attach_gear() -> void:
	for pair: Array in GEAR:
		var bone := skeleton.find_bone(str(pair[1]))
		if bone < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = str(pair[1])
		skeleton.add_child(att)
		var piece := (load("res://assets/characters/gear/%s.glb" % pair[0]) as PackedScene).instantiate() as Node3D
		piece.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
		att.add_child(piece)


## 칼 룬 글자 재질을 이 칼만의 사본으로(룬 해방을 모을 때 이 칼만 달아오르게 — blade_glow).
func _own_rune_mat() -> void:
	_rune_mats.clear()
	for c: Node in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null and m.resource_name.begins_with("rune"):   # 룬 덩어리("rune")와 날·활대의 홈("rune_blade")
				var own := m.duplicate() as BaseMaterial3D
				if Graphics.is_forward_plus():   # 고급 그리기에서는 불빛까지 받아 호박빛이 흰빛으로 탄다(g1.3.581)
					own.albedo_color = Color(own.albedo_color.r * 0.25, own.albedo_color.g * 0.25, own.albedo_color.b * 0.25)
					own.emission_energy_multiplier *= 0.6
				mi.set_surface_override_material(i, own)
				_rune_mats[own] = own.emission_energy_multiplier
			elif m != null and m.resource_name == "edge" and m.roughness < 0.65 and Graphics.is_forward_plus():
				# 갈아 세운 날(0.9 밝기의 매끈한 쇠)은 윈도우판에서 빛을 정면으로 되비춰, 오른쪽 아래를 볼 때 칼이 흰 줄 하나로 보였다.
				# 덜 밝고 거칠게 바꾸고 하늘 반사 덧칠도 뺀다. 이미 거칠게 지은 날은 건드리지 않는다.
				var steel := m.duplicate() as BaseMaterial3D
				steel.albedo_color = Color(0.27, 0.27, 0.28)
				steel.metallic = 0.4
				steel.roughness = 0.72
				steel.next_pass = null
				mi.set_surface_override_material(i, steel)


func _attach_sword() -> void:
	# 손 뼈의 쉬는 자세에서 손가락 위치를 읽어 쥐는 방향을 계산한다(다른 체형에도 그대로 맞음).
	var hand := skeleton.find_bone("hand_r")
	var inv := skeleton.get_bone_global_rest(hand).affine_inverse()
	var p_index := inv * skeleton.get_bone_global_rest(skeleton.find_bone("index_01_r")).origin
	var p_pinky := inv * skeleton.get_bone_global_rest(skeleton.find_bone("pinky_01_r")).origin
	var p_middle := inv * skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_r")).origin
	var blade_dir := (p_index - p_pinky).normalized()  # 새끼 → 검지 쪽으로 날이 나온다
	var finger := p_middle.normalized()
	var width_dir := (finger - blade_dir * finger.dot(blade_dir)).normalized()  # 날의 폭 = 손가락 방향(칼날이 주먹 앞쪽)
	var flat_dir := width_dir.cross(blade_dir).normalized()
	var palm := p_middle * 0.62 - flat_dir * 0.035  # 손바닥 가운데에서 손바닥 쪽으로 조금
	var attach := BoneAttachment3D.new()
	attach.bone_name = "hand_r"
	skeleton.add_child(attach)
	weapon = GREATSWORD.instantiate()
	_own_rune_mat()
	var b := Basis(width_dir, blade_dir, flat_dir)
	weapon.transform = Transform3D(b, palm - blade_dir * 0.1)  # 손잡이 위쪽(날밑 가까이)을 쥔다
	attach.add_child(weapon)
	stance = StanceIK.new()   # GripIK보다 먼저: 오른손(대검)을 자세 자리로 옮긴 뒤 왼손이 따라 쥔다
	if stance.setup(skeleton):
		skeleton.add_child(stance)
	else:
		stance = null
	rig = MotionRig.new()     # 열쇠 자세 동작(대검 자세·기술): StanceIK 뒤, GripIK 앞
	if rig.setup(skeleton):
		skeleton.add_child(rig)
	else:
		rig = null
	grip = GripIK.new()
	if grip.setup(skeleton):
		skeleton.add_child(grip)
		grip.influence = 0.0
	else:
		grip = null


## 손 뼈 틀: [붙일 BoneAttachment3D, Basis(손가락 방향, 주먹 구멍 새끼→검지, fwd×axis), 주먹 구멍 가운데].
## 쥐는 자리(g1.3.384) = 쥔 손가락 마디들의 가운데(작가 지팡이 동작에서 잼) = 가운뎃손가락 뿌리 × 0.89 + 손바닥 쪽 2.3cm − 구멍 축 1.6cm.
## 예전엔 「손바닥 가운데 − fwd×axis 3cm」였는데, fwd×axis는 왼손에선 손등 쪽이라 활이 손등 밖 6cm에 붙었고,
## 오른손도 주먹 구멍보다 2.7cm 손목 쪽이었다.
func _hand_frame(side: String) -> Array:
	var hand := skeleton.find_bone("hand_" + side)
	var inv := skeleton.get_bone_global_rest(hand).affine_inverse()
	var p_index := inv * skeleton.get_bone_global_rest(skeleton.find_bone("index_01_" + side)).origin
	var p_pinky := inv * skeleton.get_bone_global_rest(skeleton.find_bone("pinky_01_" + side)).origin
	var p_middle := inv * skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_" + side)).origin
	var axis := (p_index - p_pinky).normalized()
	var finger := p_middle.normalized()
	var fwd := (finger - axis * finger.dot(axis)).normalized()
	var flat := fwd.cross(axis).normalized()
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_" + side
	skeleton.add_child(att)
	var palm := -flat if side == "r" else flat   # 손가락이 말려 들어가는 쪽
	return [att, Basis(fwd, axis, flat), p_middle * 0.89 + palm * 0.023 - axis * 0.016]


## 새 무기 쥐기(KitView model): 오른손 main · 왼손 off를 손 뼈에 붙임(대검 자세 IK·두 손 쥐기 없이 — 몸은 무기 동작이 움직임).
func _attach_kit(kind: String) -> void:
	var md: Dictionary = KitView.of(kind).get("model", {})
	for slot: String in ["main", "off"]:
		if not md.has(slot):
			continue
		var w: Dictionary = md[slot]
		var fr := _hand_frame(str(w.get("side", "r" if slot == "main" else "l")))
		var rot: Vector3 = w.get("rot", Vector3.ZERO)
		var n := (load(str(w["scene"])) as PackedScene).instantiate() as Node3D
		var b: Basis = fr[1] * Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
		n.transform = Transform3D(b, fr[2] + (fr[1] as Basis) * (w.get("off", Vector3.ZERO) as Vector3))
		(fr[0] as Node3D).add_child(n)
		CrossbowRig.attach(n, kind == "heavy_crossbow")   # 쇠뇌면 활대·시위·탄창이 움직인다
		if slot == "main":
			weapon = n
			_own_rune_mat()
		else:
			weapon_off = n


## 쥔 무기의 날 [안쪽, 끝](세상 자리): 휘두른 자국과 불티가 무기 길이에 맞게 붙는다. 새 무기는 KitView edge, 나머지는 대검 길이.
func blade_points(off := false) -> Array[Vector3]:
	var n := weapon_off if off else weapon
	var e: Array = (KitView.of(weapon_kind).get("model", {}) as Dictionary).get("off" if off else "main", {}).get("edge", BLADE_EDGE)
	return [n.global_transform * (e[0] as Vector3), n.global_transform * (e[1] as Vector3)]


## 왼손에도 날이 있는 무기인지(쌍도끼 — 방패는 아님).
func has_off_blade() -> bool:
	return weapon_off != null and (KitView.of(weapon_kind).get("model", {}) as Dictionary).get("off", {}).has("edge")


## 손의 무기를 숨기고 보임(던진 방패·도끼 — KitView thrown). ride가 있으면 보조 무기를 손 대신 몸 틀 그 자리(발밑)에 깐다.
func show_kit(main_on: bool, off_on: bool, ride: Dictionary = {}) -> void:
	if weapon != null:
		weapon.visible = main_on
	if weapon_off == null:
		return
	weapon_off.visible = off_on and ride.is_empty()
	if ride.is_empty():
		if _off_ride != null:
			_off_ride.visible = false
		return
	if _off_ride == null:
		_off_ride = weapon_off.duplicate() as Node3D
		skeleton.add_child(_off_ride)
	_off_ride.visible = true
	var r: Vector3 = ride.get("rot", Vector3.ZERO)
	var b := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	_off_ride.transform = Transform3D(b, ride.get("pos", Vector3.ZERO))


## 직업 무기 쥐기(활·등불 지팡이): 손 뼈에 붙이고 끝. 룬 재질은 대검처럼 사본(blade_glow가 밝힘).
func _attach_class_weapon(kind: String) -> void:
	var w: Dictionary = CLASS_WEAPONS[kind]
	var fr := _hand_frame(str(w["side"]))
	var rot: Vector3 = w["rot"]
	weapon = (load(str(w["scene"])) as PackedScene).instantiate() as Node3D
	var b: Basis = fr[1] * Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	weapon.transform = Transform3D(b, fr[2] + (fr[1] as Basis) * (w["off"] as Vector3))
	(fr[0] as Node3D).add_child(weapon)
	_own_rune_mat()
	if kind == "bow":
		_make_bow_string()


## 길잡이 활 시위·빛 화살(g1.3.188, 성훈 님 12-21 「쏘는 동작 매우 어색」): 시위는 모델에 없고 여기서 두 토막 빛 실로 그린다.
## 쏘는 동작(h_* 중 서기·걷기·달리기·대시 빼고)에서 오른손 손가락이 시위 자리(쉬는 시위 ±0.1m)에 오면 시위를 잡고,
## 그다음엔 손가락을 따라 시위가 V로 꺾이며 빛 화살이 걸린다. 손이 잡는 틀 밖으로 튀거나(놓는 동작) 화살이 실제로
## 나가면(bow_loose — ClassFx가 proj_fire에서 부름) 놓고, 시위가 잠깐 떨리며 제자리로. 동작만 바르게 지으면 모든 쏘기에 맞는다.
const BOW_NOCKS: Array[Vector3] = [Vector3(-0.0984, 0.7801, 0.0), Vector3(-0.0984, -0.7801, 0.0)]   ## class_weapons.bow가 찍은 값
const BOW_REST := Vector3(0.03, 0.086, 0.022)   ## 화살 받침(손잡이 위 과녁 쪽 턱, 옆)
const BOW_ARROW_LEN := 0.84
const BOW_IDLE_ANIMS := ["h_idle", "h_walk", "h_run", "h_dash", "h_stop_l", "h_stop_r"]
const THIN_LINE: Shader = preload("res://src/view/shaders/thin_line.gdshader")
var _bow_seg: Array[MeshInstance3D] = []
var _bow_arrow: Node3D
var _bow_hold := false
var _bow_form := 0.0        ## 빛 화살이 맺히는 정도(0~1)
var _bow_snap := 0.0        ## 놓은 뒤 지난 시간(떨림), 음수 = 떨림 없음
var _bow_cool := 0.0        ## 놓은 직후 다시 잡지 않는 시간
var _bow_finger := -1
var _bow_anim := ""
var _bow_fresh := 0.0
var bow_draw := 0.0         ## 지금 당긴 길이(m, 쉬는 시위에서) — 시험·이펙트가 읽음


func _bow_mat(col: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


## 가는 줄 띠 메시(네 점, 국소 Y = 길이 −0.5~0.5, X = ±1 옆) — thin_line 셰이더가 카메라를 보게 펴고 최소 화소 굵기를 지킨다.
static var _line_mesh: ArrayMesh


static func line_mesh() -> ArrayMesh:
	if _line_mesh == null:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -0.5, 0), Vector3(1, -0.5, 0), Vector3(-1, 0.5, 0), Vector3(1, 0.5, 0)])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3])
		_line_mesh = ArrayMesh.new()
		_line_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_line_mesh.custom_aabb = AABB(Vector3(-0.15, -0.6, -0.15), Vector3(0.3, 1.2, 0.3))   # 셰이더가 옆으로 펴는 만큼 넉넉히
	return _line_mesh


## 가는 줄 띠인지 — 몸 전체에 씌우는 재질(테두리 빛·맞음 번쩍·재 굳힘)은 보통 꼭짓점 변환이라 이 띠를 2m 판으로 그린다.
static func _is_line(n: Node) -> bool:
	return _line_mesh != null and n is MeshInstance3D and (n as MeshInstance3D).mesh == _line_mesh


static func line_mat(col: Color, energy: float, radius: float, min_px: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = THIN_LINE
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("min_px", min_px)
	return m


func _make_bow_string() -> void:
	_bow_finger = skeleton.find_bone("middle_02_r")
	# g1.3.217: 시위 = 화면 최소 굵기를 지키는 띠(thin_line) — 4mm 원기둥 + 빛 2.2배는 쿼터뷰에서 흰 점선이 되었다.
	# 빛도 낮춰(흰빛 번짐 → 호박빛 실) 활대보다 튀지 않게.
	var smat := line_mat(Color(0.60, 0.46, 0.33), 0.55, 0.0035, 1.3)   # 12-24: 활에 박은 룬보다 시위가 더 밝던 것 → 마른 힘줄 빛깔
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = line_mesh()
		mi.material_override = smat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		weapon.add_child(mi)
		_bow_seg.append(mi)
	# 빛 화살: 원점 = 오늬(시위에 거는 끝), +X = 촉 쪽
	_bow_arrow = Node3D.new()
	weapon.add_child(_bow_arrow)
	var shaft := MeshInstance3D.new()
	shaft.mesh = line_mesh()
	shaft.material_override = line_mat(Color(1.0, 0.74, 0.4), 1.5, 0.0055, 2.0)
	# 띠의 길이 축(국소 Y)을 화살 방향(+X)으로
	shaft.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(BOW_ARROW_LEN - 0.07, 0, 0), Vector3(0, 0, 1)),
		Vector3((BOW_ARROW_LEN - 0.07) * 0.5, 0, 0))
	_bow_arrow.add_child(shaft)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0
	hm.bottom_radius = 0.013
	hm.height = 0.075
	hm.radial_segments = 4
	hm.rings = 1
	hm.material = _bow_mat(Color(1.0, 0.9, 0.7), 4.5)
	head.mesh = hm
	head.rotation = Vector3(0, 0, -PI * 0.5)
	head.position = Vector3(BOW_ARROW_LEN - 0.035, 0, 0)
	_bow_arrow.add_child(head)
	for k in 2:   # 깃 둘(빛 날개, 엇갈려)
		var f := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.11, 0.028)
		q.material = _bow_mat(Color(1.0, 0.62, 0.26), 1.6, 0.7)
		(q.material as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		f.mesh = q
		f.position = Vector3(0.075, 0, 0)
		f.rotation = Vector3(PI * 0.5 * k, 0, 0)
		_bow_arrow.add_child(f)
	for c: Node in _bow_arrow.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bow_arrow.visible = false
	_place_bow_string(Vector3(BOW_NOCKS[0].x, 0.0, 0.0))


## 화살이 실제로 나간 순간(ClassFx proj_fire) — 시위를 놓는다.
## 걸린 빛 화살의 촉 자리(세계 좌표, g1.3.189 — 매의 눈 겨눔 줄·모이는 빛이 여기서). 활이 없으면 가슴 높이.
## 화살이 활을 떠나는 자리(세계 좌표, g1.3.217): 시위 받침(손잡이 위 과녁 쪽 턱) 조금 앞. 활이 없으면 가슴 높이.
func bow_launch_point() -> Vector3:
	if weapon == null or _bow_seg.is_empty() or not weapon.is_inside_tree():
		return global_position + Vector3(0, 1.3, 0)
	return weapon.global_transform * (BOW_REST + Vector3(0.12, 0, 0))


func bow_tip() -> Vector3:
	if weapon == null or _bow_seg.is_empty() or not weapon.is_inside_tree():
		return global_position + Vector3(0, 1.3, 0)
	if _bow_hold:
		return weapon.global_transform * (_bow_arrow.transform * Vector3(BOW_ARROW_LEN, 0, 0))
	return weapon.global_transform * BOW_REST


func bow_loose() -> void:
	if _bow_seg.is_empty():
		return
	if _bow_hold:
		_bow_hold = false
		_bow_snap = 0.0
		_bow_cool = 0.05   # 다시 잡기까지(질풍 연사가 0.133초마다 쏨 — 놓고 0.067초 뒤 다시 시위)
	_bow_arrow.visible = false


static func seg_between(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var ln := maxf(d.length(), 0.001)
	var y := d / ln
	var x := y.cross(Vector3(0, 0, 1))
	if x.length() < 0.01:
		x = Vector3(1, 0, 0)
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x, y * ln, z), (a + b) * 0.5)


func _place_bow_string(nock: Vector3) -> void:
	seg_between(_bow_seg[0], BOW_NOCKS[0], nock)
	seg_between(_bow_seg[1], nock, BOW_NOCKS[1])


func _tick_bow(delta: float) -> void:
	if weapon == null or not weapon.is_inside_tree() or _bow_finger < 0:
		return
	var rest_x := BOW_NOCKS[0].x
	var fin := (skeleton.global_transform * skeleton.get_bone_global_pose(_bow_finger)).origin
	var p := weapon.global_transform.affine_inverse() * fin
	var gate := current.begins_with("h_") and not BOW_IDLE_ANIMS.has(current)
	if current != _bow_anim:
		_bow_anim = current
		_bow_fresh = 0.16 if gate else 0.0   # 쏘기 동작이 막 시작됨 — 섞이는 동안 손가락이 이미 당기고 있어도 잡는다
	_bow_fresh = maxf(_bow_fresh - delta, 0.0)
	_bow_cool = maxf(_bow_cool - delta, 0.0)
	if _bow_hold:
		if not gate or p.x < -0.98 or absf(p.z) > 0.085 or absf(p.y) > 0.32 or p.x > rest_x + 0.08:
			_bow_hold = false
			_bow_snap = 0.0
			_bow_cool = 0.05   # 다시 잡기까지(질풍 연사가 0.133초마다 쏨 — 놓고 0.067초 뒤 다시 시위)
	elif gate and _bow_cool <= 0.0 and absf(p.y) < 0.24 and absf(p.z) < 0.075 \
			and (absf(p.x - rest_x) < 0.11 or (_bow_fresh > 0.0 and p.x < rest_x and p.x > -0.8)):
		_bow_hold = true
		_bow_form = 0.0
	var nock := Vector3(rest_x, 0.08, 0.0)
	if _bow_hold:
		nock = Vector3(minf(p.x, rest_x), clampf(p.y, -0.2, 0.24), clampf(p.z, -0.05, 0.05))
		_bow_form = minf(_bow_form + delta / 0.09, 1.0)
		bow_draw = rest_x - nock.x
	else:
		bow_draw = 0.0
		if _bow_snap >= 0.0:
			_bow_snap += delta
			var k := exp(-_bow_snap / 0.07)
			nock.x = rest_x + 0.045 * k * sin(_bow_snap * TAU * 22.0)
			nock.y = 0.08 * k
			if _bow_snap > 0.35:
				_bow_snap = -1.0
	_place_bow_string(nock)
	_bow_arrow.visible = _bow_hold
	if _bow_hold:
		var dir := (BOW_REST - nock).normalized()
		var up := Vector3(0, 1, 0)
		var side := dir.cross(up).normalized()
		var s := 0.25 + 0.75 * _bow_form
		_bow_arrow.transform = Transform3D(Basis(dir * s, side.cross(dir).normalized() * s, side * s), nock)


## 발이 닿는 자리(세계) — 발밑 그림자가 쓴다. 뛰어오른 동작이면 그만큼 높다.
func foot() -> Vector3:
	return _model.global_position if _model != null else global_position


## 사람 뼈대 적과 마을 사람은 쓰는 동작만 그때그때 담는다(g1.3.423). 동작 묶음이 487개(트랙 2만 9천 개)로 늘어,
## 몸 하나를 새로 지을 때마다 재생기가 그것을 모두 훑느라 한 장이 0.05~0.1초 멈췄다. 주인공은 통째로 담는다(null).
var _moves: AnimationLibrary

## 이 몸이 그 동작을 할 수 있나. 묶음에 있으면 이 몸에 담아 둔다 → 동작이 있는지는 anim.has_animation이 아니라 이것으로 물을 것.
func has_move(n: String) -> bool:
	if anim.has_animation(n):
		return true
	if _moves == null or not _hero_library().has_animation(n):
		return false
	_moves.add_animation(n, _hero_library().get_animation(n))
	return true


## 그 동작(없으면 null). 몸에 아직 안 담긴 동작도 찾으므로 anim.get_animation 대신 쓴다.
func move_of(n: String) -> Animation:
	return anim.get_animation(n) if has_move(n) else null


## 안 보이는 몸은 통째로 재운다(g1.3.479): 뼈대·동작 재생기·덧손질이 숨은 채로도 매 장 돌고 있었다(들판에서 60구 남짓).
func wake(on: bool) -> void:
	var want := Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if process_mode != want:
		process_mode = want


const REST_EVERY := 4           ## 화면 밖 몸은 이만큼의 장마다 한 번만 동작을 흘린다(그동안의 시간은 모아서)
var _rest_i := 0
var _rest_dt := 0.0


## 화면 밖 몸의 동작 재생기를 손으로 흘린다(set_detail(false)인 동안 _process가 부름).
func _rest_tick(delta: float) -> void:
	_rest_dt += delta
	_rest_i += 1
	if _rest_i >= REST_EVERY:
		_rest_i = 0
		anim.advance(_rest_dt)
		_rest_dt = 0.0


var _detail := true
var _rested: Array[SkeletonModifier3D] = []

## 화면 밖에 있는 몸은 뼈 덧손질(발 딛기·기울임·천·손)을 쉰다(g1.3.423). 동작은 그대로 흘러 다시 보일 때 이어진다.
## 들판 무리에서 뼈 덧손질 300개가 한 장의 3분의 1을 썼는데, 그 대부분이 화면 밖 몸이었다.
func set_detail(on: bool) -> void:
	if on == _detail or skeleton == null:
		return
	_detail = on
	if anim != null:
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE if on else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if on and _rest_dt > 0.0 and anim.active:
			anim.advance(_rest_dt)
		_rest_dt = 0.0
		_rest_i = randi() % REST_EVERY   # 여럿이 같은 장에 몰리지 않게
	if on:
		for m in _rested:
			m.active = true
		_rested.clear()
		if plant != null:
			plant.drop()
		if drape != null:
			drape.still()
		return
	inert.clear()
	for c in skeleton.get_children():
		if c is SkeletonModifier3D and c != inert and (c as SkeletonModifier3D).active:
			_rested.append(c)
			(c as SkeletonModifier3D).active = false


## 자리 p를 가운데로 한 반지름 r의 공이 카메라에 보이는 범위(planes = Camera3D.get_frustum())에 걸치나.
static func in_sight(planes: Array[Plane], p: Vector3, r: float) -> bool:
	for pl in planes:
		if pl.distance_to(p) > r:
			return false
	return true


## 겨누고 멈춘 동안 힘을 모으는 몸짓을 단다(적). 몸이 기운 다음, 천과 발을 맞추기 전에 얹는다.
func brace(big: float, side: float) -> void:
	heave = HoldHeave.new()
	if not heave.setup(skeleton):
		heave.free()
		heave = null
		return
	heave.big = big
	heave.seed_side = side
	skeleton.add_child(heave)
	var after: Node = lean if lean != null else inert
	skeleton.move_child(heave, after.get_index() + 1)
	heave.feet = plant


func _process(delta: float) -> void:
	_still_t += delta
	if heave != null and _stop_t <= 0.0:
		heave.tick(delta)
	if not _detail and anim != null and anim.active:
		_rest_tick(delta)
	if _hang != null:
		_swing_hang(delta)
	if _staff != null:
		_plant_staff()
	if tool != null and visible:
		tool.tick(delta)
	if not _bow_seg.is_empty():
		_tick_bow(delta)
	if _stop_t > 0.0:
		_stop_t -= delta
		# 멈춤이 끝날 때 툭 풀리지 않게 마지막 STOP_EASE초 동안 제 빠르기로 돌아온다
		anim.speed_scale = _speed_req * maxf(0.06, 1.0 - clampf(_stop_t / STOP_EASE, 0.0, 1.0))
	if anim.current_animation != current and anim.current_animation != "":
		current = anim.current_animation   # 이어 붙인 동작(queue)으로 넘어감
	_tick_rig(delta)
	if stance != null:
		stance.weight = move_toward(stance.weight, _stance_goal if _rig_goal < 0.5 else 0.0, delta / STANCE_BLEND)
		# 메고 내리기는 조금 천천히(대검 무게) — 걸음을 떼면 어깨로 올리고, 서면 앞으로 내려 두 손으로 쥔다
		stance.carry = move_toward(stance.carry, _carry_goal, delta / CARRY_BLEND)
	if grip != null:
		var goal := _grip_goal
		if rig != null and _rig_goal > 0.5 and not rig.pose.is_empty():
			goal = float(rig.pose["two_hand"])   # 열쇠 자세가 정한다(어깨 돌진처럼 한 손으로 끄는 구간)
		elif stance != null and _stance_goal > 0.5:
			goal = clampf(1.0 - stance.carry * 1.6, 0.0, 1.0)   # 들고 가면 왼손은 놓고 흔든다
		grip.influence = move_toward(grip.influence, goal, delta / GRIP_BLEND)
	_drive_lean(delta)
	_drive_rod()


## 동작에 무기 길이 적혀 있으면(meta rod: hs_* — 땅에 박힌 검, 짚은 지팡이) 손에 붙이지 않고 그 길대로 그린다.
## 길이 끝나면(held초) 손에 붙은 제자리로 — 동작이 그 순간 손과 무기를 딱 맞춰 둔다.
var _rod_rest := Transform3D()

func _drive_rod() -> void:
	if weapon == null:
		return
	var a: Animation = anim.get_animation(current) if anim.has_animation(current) else null
	var t := anim.current_animation_position
	var on := a != null and a.has_meta("rod") and anim.assigned_animation == current and t <= float(a.get_meta("held"))
	if not on:
		if weapon.top_level:
			weapon.top_level = false
			weapon.transform = _rod_rest
		return
	if not weapon.top_level:
		_rod_rest = weapon.transform
		weapon.top_level = true
	var rod: Array = a.get_meta("rod")
	var f := t * float(a.get_meta("fps"))
	var i := clampi(int(f), 0, rod.size() - 1)
	weapon.global_transform = skeleton.global_transform * (rod[i] as Transform3D).interpolate_with(rod[mini(i + 1, rod.size() - 1)], f - floorf(f))


## 열쇠 자세 동작 재생: 동작 아래에 깔 가져온 동작(base)을 틀고, 열쇠 자세를 blend초에 걸쳐 올린다.
## from = 시작 시간(초), speed = 재생 속도. 같은 동작을 다시 부르면 처음부터(기술을 연달아 쓸 때).
func play_motion(name: String, speed := 1.0, from := 0.0, blend := 0.08) -> void:
	if rig == null or not MotionLib.has(name):
		return
	var m := MotionLib.get_motion(name)
	var restart_same := name == motion_name and not bool(m["loop"])
	if name != motion_name or restart_same:
		rig.set_motion(m, from, blend)
	motion_name = name
	_rig_speed = speed
	_rig_goal = 1.0
	_rig_blend = maxf(blend, 0.001)
	var base := str(m["base"])
	if has_move(base) and current != base:
		soften(blend)
		current = base
		anim.play(base, 0.0)
		anim.advance(0.0)   # 끝나 멈춰 있던 재생기는 다음 프레임에야 새 자세를 낸다 → 지금 내서 자세 차이를 바로 잰다
	_speed_req = speed
	if _stop_t <= 0.0:
		anim.speed_scale = speed
	_stance_goal = 0.0
	_grip_goal = 1.0
	if name != "guard_idle":
		_still_t = 0.0
	if blend <= 0.0:
		rig.weight = 1.0


## 지금 열쇠 자세 동작이 끝나기까지 남은 시간(초). 되풀이 동작·동작 없음 = 0.
func motion_left() -> float:
	if rig == null or rig.motion.is_empty() or motion_name == "" or bool(rig.motion["loop"]):
		return 0.0
	var keys: Array = rig.motion["keys"]
	return maxf(float(keys[keys.size() - 1]["t"]) - rig.time, 0.0)


## 열쇠 자세를 내린다(가져온 동작으로 돌아감).
func stop_motion(blend := 0.12) -> void:
	_rig_goal = 0.0
	_rig_blend = maxf(blend, 0.001)
	motion_name = ""


func _tick_rig(delta: float) -> void:
	if rig == null:
		return
	var stopped := _stop_t > 0.0
	if not rig.motion.is_empty():
		rig.time += delta * _rig_speed * (0.06 if stopped else 1.0)
	rig.xf_t += delta
	rig.weight = move_toward(rig.weight, _rig_goal, delta / _rig_blend)
	if rig.weight <= 0.0 and _rig_goal <= 0.0:
		rig.motion = {}
	# 몸째 돌기·뛰어오름은 모델 노드에(뼈가 아니라) — 망토·그림자가 같이 간다
	var spin := 0.0
	var lift := 0.0
	if not rig.pose.is_empty():
		spin = deg_to_rad(float(rig.pose["spin"])) * rig.weight   # spin_rate는 MotionRig가 지금 각도로 접어 둠(g1.3.107)
		lift = float(rig.pose["lift"]) * rig.weight
		blade_glow = float(rig.pose["glow"]) * rig.weight
	else:
		blade_glow = 0.0
	blade_glow = maxf(blade_glow, glow_req)   # 작가 동작 스킬(g1.3.128)은 ActorView가 정한다
	for m: BaseMaterial3D in _rune_mats:
		m.emission_energy_multiplier = float(_rune_mats[m]) * (1.0 + 2.6 * blade_glow)
	_model.rotation.y = PI * 0.5 + spin
	_model.position.y = lift


## 몸 방향·속도 변화에서 기울임 값을 만든다(BodyLean). 몸 방향은 ActorView가 돌린 이 노드의 세계 회전.
func _drive_lean(delta: float) -> void:
	if lean == null or delta <= 0.0:
		return
	lean.lean_fwd -= _hurt_lean.x
	lean.lean_side -= _hurt_lean.y
	_hurt_lean = Vector2.ZERO
	var yaw := global_rotation.y
	var dyaw := wrapf(yaw - _last_yaw, -PI, PI)
	_last_yaw = yaw
	if absf(dyaw) > 2.5:   # 순간 이동·첫 프레임
		dyaw = 0.0
	var moving := foe_gait > 0.0 or current in LOCOMOTION
	var lag_max := LEAN_LAG_MAX if moving else LEAN_LAG_MAX * 0.5
	lean.yaw_lag = clampf(lean.yaw_lag + dyaw, -lag_max, lag_max) * exp(-delta / LEAN_LAG_TAU)
	_turn_rate = lerpf(_turn_rate, dyaw / delta, 1.0 - exp(-delta / 0.1))
	var prev_s := _speed_slow
	_speed_slow = lerpf(_speed_slow, _speed, 1.0 - exp(-delta / LEAN_SPEED_TAU))
	var accel := (_speed - _speed_slow) / LEAN_SPEED_TAU
	var big := maxf(foe_gait, 1.0)
	var fwd := (clampf(accel * LEAN_ACCEL, -LEAN_FWD_MAX, LEAN_FWD_MAX) + _speed_slow * LEAN_PER_SPEED) * big
	var side := clampf(_turn_rate * _speed_slow * LEAN_BANK, -LEAN_SIDE_MAX, LEAN_SIDE_MAX) * big if moving else 0.0
	var k := 1.0 - exp(-delta / 0.06)
	lean.lean_fwd = lerpf(lean.lean_fwd, fwd if moving or absf(prev_s) > 0.3 else 0.0, k)
	lean.lean_side = lerpf(lean.lean_side, side, k)
	if foe_gait <= 0.0:
		lean.look = heed
	else:
		var look := clampf(_turn_rate * FOE_LOOK, -FOE_LOOK_MAX, FOE_LOOK_MAX)
		lean.look = move_toward(lerpf(lean.look, look, 1.0 - exp(-delta / 0.1)), look, delta * 0.02)
	if cloak != null and _model != null:
		# 망토 바람: 달리는 만큼 뒤로, 도는 동안 바깥으로(원심), 멈추면 앞으로 잠깐(속도가 느린 속도보다 작을 때)
		var fwd_dir := _model.global_basis.z.normalized()
		var left_dir := _model.global_basis.x.normalized()
		var wind := -fwd_dir * (_speed_slow * CLOAK_WIND + clampf(accel, -8.0, 0.0) * CLOAK_BRAKE)
		wind += -left_dir * clampf(_turn_rate * _speed_slow * CLOAK_SWING, -0.6, 0.6)
		cloak.external_force = wind
	_tick_hurt(delta)


## 다른 몸과 숨쉬는 박자를 맞춘다(캐릭터 고르는 불가의 인물 → 놀이의 주인공). 둘 다 서기일 때만 뜻이 있다.
func keep_time(from: CharacterModel) -> void:
	if current == from.current and from.anim.is_playing():
		anim.seek(from.anim.current_animation_position, true)
	if rig != null and from.rig != null and motion_name == from.motion_name:
		rig.time = from.rig.time


func play(anim_name: String, blend := 0.12, speed := 1.0) -> void:
	if not has_move(anim_name):
		return
	if anim_name == current and anim.is_playing():
		_speed_req = speed
		if _stop_t <= 0.0:
			anim.speed_scale = speed
		return
	soften(blend)
	current = anim_name
	anim.play(anim_name, 0.0)
	anim.advance(0.0)   # 끝나 멈춰 있던 재생기는 다음 프레임에야 새 자세를 낸다 → 지금 내서 자세 차이를 바로 잰다
	if anim_name not in LOCOMOTION and anim_name not in IDLE_ANIMS:
		_still_t = 0.0
	if _rig_goal > 0.0:
		stop_motion(maxf(blend, 0.06))
	_speed_req = speed
	if _stop_t <= 0.0:
		anim.speed_scale = speed
	_grip_goal = 0.0 if anim_name in ONE_HAND or anim_name.begins_with("hs_") else 1.0
	_stance_goal = 1.0 if weapon != null and anim_name in STANCE_ANIMS else 0.0
	_carry_goal = 1.0 if anim_name in CARRY_ANIMS else 0.0
	if blend <= 0.0:   # 섞지 않고 바로 바꾸는 재생(시험 캡처 등)이면 손·자세도 바로
		if stance != null:
			stance.weight = _stance_goal
			stance.carry = _carry_goal
		if grip != null:
			grip.influence = _grip_goal if _stance_goal < 0.5 else clampf(1.0 - _carry_goal * 1.6, 0.0, 1.0)


## 지금 걸음의 재생 빠르기만 바꾼다(같은 걸음으로 조금 빨라지고 느려질 때).
func pace(speed: float) -> void:
	_speed_req = speed
	if _stop_t <= 0.0:
		anim.speed_scale = speed


## 걸음 동작 재생(적, g1.3.250): 걸음끼리 바뀌면 내딛던 발을 이어 가고, 서 있다 걸으면 start(0~1) 자리에서 시작한다.
## 무리가 같은 박자로 발을 맞추지 않게 start는 개체마다 다르게 준다.
func play_gait(anim_name: String, blend: float, speed: float, start: float, from_gait: bool) -> void:
	if (anim_name == current and anim.is_playing()) or not has_move(anim_name):
		play(anim_name, blend, speed)
		return
	var at := start
	var trot := float(GAIT_PHASE["z_trot"])   # 짐승마다 제 속보도 받은 속보와 같은 때에 딛는다
	if from_gait and anim.current_animation != "" and anim.current_animation_length > 0.0:
		at = anim.current_animation_position / anim.current_animation_length - float(GAIT_PHASE.get(current, trot if current.ends_with("_trot") else 0.0))
	play(anim_name, blend, speed)
	anim.seek(fposmod(at + float(GAIT_PHASE.get(anim_name, trot if anim_name.ends_with("_trot") else 0.0)), 1.0) * anim.current_animation_length, true)


## 디딘 발을 땅에 붙인다(적). 몸 기울임 뒤, 손·망토 앞에 끼운다. 다리가 없는 몸이면 plant는 null로 남는다.
func plant_feet() -> void:
	plant = FootPlant.new()
	if not plant.setup(skeleton):
		plant.free()
		plant = null
		return
	skeleton.add_child(plant)
	var after: Node = heave if heave != null else lean if lean != null else inert
	skeleton.move_child(plant, after.get_index() + 1)
	if heave != null:
		heave.feet = plant


## 제자리에서 도는 빠르기(라디안/초, 0.1초 평균).
func turn_rate() -> float:
	return _turn_rate


## 기울임 계산에 쓰는 이동 속도만 알린다(베기·대시처럼 동작을 직접 고를 때).
func set_speed(speed: float) -> void:
	_speed = speed


const LEGS_BLEND := 0.15   ## 걸으며 쏘기 다리를 켜고 끄는 시간(초)


## 걸으며 쏘기 다리(g1.3.403, LegLayer): on이면 다리만 vel(세상 좌표 m/s) 쪽으로 달리고 윗몸은 지금 동작 그대로.
## 앞·옆 = 이 무기의 달리기 다리를 가는 쪽으로 돌림, 뒤 = 뒷걸음(lg_back). 간 거리만큼 걸음이 나아감(발 미끄러짐 없음).
func walk_legs(vel: Vector3, on: bool, delta: float) -> void:
	if legs == null or anim == null:
		return
	var sp := Vector2(vel.x, vel.z).length()
	var run := _leg_cycle()
	if on and sp > 0.3 and not legs.ready_for(run) and anim.has_animation(run) and anim.has_animation(LegLayer.BACK):
		legs.set_cycles(run, anim.get_animation(run), anim.get_animation(LegLayer.BACK))
	var goal := 1.0 if on and sp > 0.3 and legs.ready_for(run) else 0.0
	legs.weight = move_toward(legs.weight, goal, delta / LEGS_BLEND)
	if sp > 0.3:
		var loc := skeleton.global_transform.basis.inverse() * vel
		legs.angle = atan2(loc.x, loc.z)
	if legs.weight > 0.0:
		var k := maxf(scale.x, 0.01)
		legs.tick(delta, sp / k, stride(run) if stride(run) > 0.0 else 6.4, float(STRIDE[LegLayer.BACK]))
	else:
		legs.back_k = 0.0


## 걸으며 쏘기 다리가 앞으로 달릴 때 쓰는 고리 = 이 무기의 달리기.
func _leg_cycle() -> String:
	var mv := loco_of(weapon_kind)
	if not mv.is_empty():
		return str(mv["run"])
	return "b_run"


## 이동 속도(m/s)에 맞춰 서기·걷기·뛰기를 고르고 재생 속도를 맞춘다.
## 대검을 든 사람: 서기·걷기 = 두 손 가운데 겨눔(MotionRig 열쇠 자세 guard_idle·guard_walk, g1.3.50 — 이전 '낮은 겨눔'은
## 성훈 님 12-16 「너무 별로」), 달리기 = 대검 달리기(run_heavy, 칼은 StanceIK가 낮게 끌 듯 든다).
func locomote(speed: float, armed: bool) -> void:
	_speed = speed
	if speed >= 0.25:
		_still_t = 0.0
	if speed < 0.25 and _stop_step():
		return
	if speed >= 0.25:
		_stopping = ""
	var mv := loco_of(weapon_kind)
	if armed and not mv.is_empty():
		if speed < 0.25:
			play(str(mv["idle"]), 0.2)
		elif speed < 1.8:
			play(str(mv["walk"]), 0.15, clampf(speed / maxf(stride(str(mv["walk"])), 0.1), 0.6, 1.8))
		else:
			_run(str(mv["run"]), clampf(speed / maxf(stride(str(mv["run"])), 0.1), 0.6, 1.4))
		return
	var guard := armed and rig != null
	if speed < 0.25:
		if guard and has_move("b_idle_sh") and _still_t > SHOULDER_AFTER:
			play("b_idle_sh", 0.45)   # g1.3.386: 한동안 가만히 서 있으면 대검을 오른 어깨에 걸침
		elif guard:
			play_motion("guard_idle", 1.0, 0.0, 0.22)   # 두 손 가운데 겨눔(열쇠 자세, g1.3.50)
		else:
			play("gs_idle" if armed else "idle", 0.2)
	elif speed < 1.8:
		var k := clampf(speed / STRIDE["walk"], 0.6, 1.8)
		if guard and has_move("b_walk_sh"):
			play("b_walk_sh", 0.18, k)   # g1.3.386: 걸을 땐 대검을 어깨에 걸치고(달릴 땐 뒤로 끎)
		elif guard:
			play_motion("guard_walk", k, 0.0, 0.18)    # 겨눈 채 걷기(다리는 가져온 걷기)
		else:
			play("walk", 0.15, k)
	elif speed < 7.5:
		# g1.3.217: 파수꾼 달리기 = b_run(run_heavy를 윗몸 26° → 18°로 세우고 다리를 벌림 — 쿼터뷰에서 두 다리가 한 줄로 붙어 보였다)
		_run("b_run" if armed and has_move("b_run") else "run_heavy", clampf(speed / STRIDE["b_run" if armed else "run_heavy"], 0.55, 1.3))
	else:
		play("sprint", 0.15, clampf(speed / STRIDE["sprint"], 0.8, 1.3))


## 달리기 재생(처음 들어갈 때 시각을 적어 멈춤 동작을 고를 수 있게).
func _run(anim_name: String, rate: float) -> void:
	if current != anim_name:
		_run_since = Time.get_ticks_msec()
	play(anim_name, 0.15, rate)


## 서려는 순간: 달리던 중이면 그 위상의 앞발 멈춤 동작을 틀고, 멈춤 동작이 도는 동안은 그대로 둔다. 처리했으면 true.
func _stop_step() -> bool:
	if _stopping != "":
		if current == _stopping and anim.is_playing() and anim.current_animation_position < anim.current_animation_length - 0.1:
			return true
		_stopping = ""
		return false
	var stops: Dictionary = KitView.gather("stops")
	stops.merge(STOPS)
	if not stops.has(current) or not anim.is_playing() or Time.get_ticks_msec() - _run_since < int(STOP_MIN_RUN * 1000.0):
		return false
	var ph := anim.current_animation_position / maxf(anim.current_animation_length, 0.01)
	var best := ""
	var best_d := 9.0
	for e: Array in stops[current]:
		var d := absf(wrapf(ph - float(e[0]), -0.5, 0.5))
		if d < best_d and has_move(str(e[1])):
			best_d = d
			best = str(e[1])
	if best == "":
		return false
	play(best, 0.12, 1.0)
	_stopping = best
	return true


## 몸 색 곱(g1.3.61 — 적 집단마다 몸빛: 광부 먼지·노예 잿빛·뒤틀린 자주). 같은 색끼리 재질 사본을 같이 쓴다.
static var _tinted: Dictionary = {}


## 같은 몸의 다른 얼굴·옷(사람 적). 색을 입히거나 무기를 잘라 내기 전에 부른다.
func other_face(k: int) -> void:
	if PeopleLook.FACES.has(_made_of):
		PeopleLook.dress_foe(_model, _made_of, k)


## 이름 있는 적의 정해진 얼굴·옷(balance named foes의 who = characters/people/<who>.glb).
func dress_as(who: String) -> void:
	if who != "":
		PeopleLook.dress_as(_model, who)


## lift = 이름 있는 적을 졸개보다 밝히는 배율. 고급 그리기용으로 따로 밝힌 살·천(hide_mat)에는 곱하지 않는다.
const BOOT_MUD := Color(0.36, 0.31, 0.28)

func tint_body(tone: Color, lift := 1.0) -> void:
	var plain := tone == Color.WHITE and lift == 1.0
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var hide := mi.get_active_material(i) as ShaderMaterial
			if hide != null and hide.shader == HIDE_SHADER:
				if plain:
					continue
				var up := lift if RAG_LOOKS.has(hide.resource_name) else 1.0   # 해진 옷은 몸에 든 천 그림 그대로라 같이 밝힌다
				var hk := "%d|%s|%s" % [hide.get_instance_id(), tone, up]
				if not _tinted.has(hk):
					var h := hide.duplicate() as ShaderMaterial
					var t: Vector4 = hide.get_shader_parameter(&"tone")
					h.set_shader_parameter(&"tone", Vector4(t.x * tone.r * up, t.y * tone.g * up, t.z * tone.b * up, 1.0))
					_tinted[hk] = h
				mi.set_surface_override_material(i, _tinted[hk])
				continue
			var m := mi.get_active_material(i) as StandardMaterial3D
			var boots := m != null and m.resource_name == "ppl_boots"
			if m == null or (plain and not boots):
				continue
			var c := Color(tone.r * lift, tone.g * lift, tone.b * lift, tone.a)
			if boots:   # 사람 적의 장화가 살빛 버선처럼 떠 보였다 → 진흙 밴 가죽(g1.3.888)
				c = c.lerp(Color(lift, lift, lift), 0.5) * BOOT_MUD
				c.a = 1.0
			var key := "%d|%s" % [m.get_instance_id(), c]
			if not _tinted.has(key):
				var d := m.duplicate() as StandardMaterial3D
				d.albedo_color = Color(m.albedo_color.r * c.r, m.albedo_color.g * c.g, m.albedo_color.b * c.b, m.albedo_color.a)
				_tinted[key] = d
			mi.set_surface_override_material(i, _tinted[key])


## 몸 조각 묶기(g1.3.294): 갈비뼈·가시·판금이 조각마다 메시 하나라 거상은 40번, 들개는 10번(윤곽 덧그리기·그림자까지 세 배) 그렸다.
## 같은 뼈대·같은 재질의 조각을 한 겹으로 합친다. 모양·색·동작은 그대로. 합친 메시는 몸 종류마다 한 벌만 만들어 나눠 쓴다.
## 재질을 다 입힌 뒤(EnemyView.setup 끝)에 부른다. keep = 따로 껐다 켜는 조각 이름.
static var _merged: Dictionary = {}

func merge_parts(keep: Array[String] = []) -> void:
	var parts: Array[MeshInstance3D] = []
	var n := 0
	for c: Node in skeleton.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not mi.visible or mi.skin == null or not mi.mesh is ArrayMesh or mi.mesh.get_blend_shape_count() > 0 \
				or str(mi.name) in keep or mi.material_override != null or not mi.transform.is_equal_approx(Transform3D.IDENTITY):
			continue
		if not parts.is_empty() and not _same_skin(parts[0].skin, mi.skin):
			continue
		parts.append(mi)
		n += mi.mesh.get_surface_count()
	if parts.size() < 2:
		return
	var groups := {}   # 재질 + 꼭짓점 짜임 → [[메시, 면 번호] …]
	var key := ""
	for mi in parts:
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			var g := "%d|%d" % [m.get_instance_id() if m != null else 0, (mi.mesh as ArrayMesh).surface_get_format(i)]
			key += "%d.%d>%s;" % [mi.mesh.get_instance_id(), i, g]
			if not groups.has(g):
				groups[g] = [m]
			(groups[g] as Array).append([mi.mesh, i])
	if groups.size() >= n:
		return
	if not _merged.has(key):
		_merged[key] = _merge_mesh(groups)
	var whole := parts[0].duplicate(0) as MeshInstance3D
	whole.name = "Body_merged"
	for i in parts[0].mesh.get_surface_count():
		whole.set_surface_override_material(i, null)
	whole.mesh = _merged[key]
	whole.material_overlay = parts[0].material_overlay
	skeleton.add_child(whole)
	whole.skeleton = NodePath("..")
	for mi in parts:
		skeleton.remove_child(mi)
		mi.queue_free()


static func _same_skin(a: Skin, b: Skin) -> bool:
	if a == b:
		return true
	if a.get_bind_count() != b.get_bind_count():
		return false
	for i in a.get_bind_count():
		if a.get_bind_name(i) != b.get_bind_name(i) or a.get_bind_bone(i) != b.get_bind_bone(i) or not a.get_bind_pose(i).is_equal_approx(b.get_bind_pose(i)):
			return false
	return true


static func _merge_mesh(groups: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	for g: String in groups:
		var list: Array = groups[g]
		var all: Array = []
		all.resize(Mesh.ARRAY_MAX)
		var ids := PackedInt32Array()
		var base := 0
		var flags := 0
		for k in range(1, list.size()):
			var mesh := list[k][0] as ArrayMesh
			var arr := mesh.surface_get_arrays(int(list[k][1]))
			flags = mesh.surface_get_format(int(list[k][1])) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			var count := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if arr[Mesh.ARRAY_INDEX] == null:
				for q in count:
					ids.append(base + q)
			else:
				for q in arr[Mesh.ARRAY_INDEX] as PackedInt32Array:
					ids.append(base + q)
			for a in Mesh.ARRAY_MAX:
				if a == Mesh.ARRAY_INDEX or arr[a] == null:
					continue
				if all[a] == null:
					all[a] = arr[a]
				else:
					all[a] = all[a] + arr[a]
			base += count
		all[Mesh.ARRAY_INDEX] = ids
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, flags)
		out.surface_set_material(out.get_surface_count() - 1, list[0] as Material)
	return out


## 사람 적(룬 약탈자·노예상, g1.3.61)의 한손 무기: 대검을 0.6배로 줄여 손에 쥔 칼(자세 IK·열쇠 동작 없이 손 뼈에만 붙음).
func hold_blade(scale_k := 0.6) -> void:
	if _made_of in OWN_BLADE:   # 몸에 제 칼이 붙어 구워졌다(tools/assets/foes.py)
		return
	var hand := skeleton.find_bone("hand_r")
	if hand < 0:
		return
	var inv := skeleton.get_bone_global_rest(hand).affine_inverse()
	var p_index := inv * skeleton.get_bone_global_rest(skeleton.find_bone("index_01_r")).origin
	var p_pinky := inv * skeleton.get_bone_global_rest(skeleton.find_bone("pinky_01_r")).origin
	var p_middle := inv * skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_r")).origin
	var blade_dir := (p_index - p_pinky).normalized()
	var finger := p_middle.normalized()
	var width_dir := (finger - blade_dir * finger.dot(blade_dir)).normalized()
	var flat_dir := width_dir.cross(blade_dir).normalized()
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	skeleton.add_child(att)
	var w := GREATSWORD.instantiate() as Node3D
	w.transform = Transform3D(Basis(width_dir, blade_dir, flat_dir).scaled(Vector3.ONE * scale_k), p_middle * 0.62 - blade_dir * 0.06)
	att.add_child(w)
