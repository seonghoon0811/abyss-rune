class_name SoundDirector
extends Node
## 소리 관리자(g1.3.128): 규칙 소식(SimEvents) + 규칙 상태 훑기로 소리를 고르고, 위치·버스·동시 수·변형을 다룬다.
##
## 소리 목록 = data/sound_bank.json(game/tools/audio/build.py가 굽는다). id 하나 = 게임 사건 하나, 변형 여럿 중 하나를
## 고르고(같은 것 연달아 X) 음높이를 조금 흔든다. 규칙은 소리를 모른다(소식만 넣음) — 화면과 같은 한 방향.
##
## 버스: Master ← World(멈춤 때 먹먹하게) ← Music · Ambience · SFX · Voice / Master ← UI
## 귀(AudioListener3D)는 주인공 머리 위에 두고 카메라 방향을 따른다(쿼터뷰 카메라는 멀어서 거기 두면 다 작게 들림).

const BANK_PATH := "res://data/sound_bank.json"
## g1.3.502: 장면 기록(tests/sound_scene.gd)으로 재 보니 싸움 중 음악이 효과음보다 17~20dB, 들판 바탕이 28dB 작아 거의 안 들림 → 음악 −9→−5, 바탕 −5→−1
const BUSES := {"World": ["Master", 0.0], "Music": ["World", -5.0], "Ambience": ["World", -1.0], "SFX": ["World", -1.0],
	"Voice": ["World", -2.0], "UI": ["Master", -4.0]}
const POOL_3D := 40
const POOL_2D := 20
const MAX_EMITTERS := 14

## 바닥 재질(주인공 발소리): 지도 성격·구역 → r_hero 바닥 이름
const SURFACE_THEME := {"crypt": "stone", "mine": "gravel", "vault": "ancient", "rift": "crystal", "abbey": "stone", "minster": "stone", "fort": "stone", "aqueduct": "stone", "shrine": "stone", "foundry": "ancient", "cistern": "crystal", "tomb": "stone", "ember": "stone", "echo": "crystal", "seal": "ancient", "under": "stone"}
const SURFACE_ZONE := {"z0": "stone", "z2": "grass", "z5": "grass", "z6": "grass", "z7": "gravel", "z9": "gravel", "z10": "stone"}
## 구역 → 바탕 소리 · 배경음
const BED_ZONE := {"z0": "camp", "z1": "ruin_wall", "z2": "farm", "z3": "ruin_wall", "z4": "brazier", "z5": "field", "z6": "forest",
	"z7": "sunken", "z8": "raider", "z9": "mine_mouth", "z10": "dig"}
const MUSIC_ZONE := {"z0": "camp", "z1": "field", "z2": "field", "z3": "field_dark", "z4": "field", "z5": "field", "z6": "field",
	"z7": "field_dark", "z8": "field_dark", "z9": "field_dark", "z10": "field_dark"}
## 구역 이름에 든 낱말 → 바탕 소리(g1.3.423). 앞에서부터 먼저 맞는 것. BED_ZONE(옛 들판 id)이 있으면 그것이 먼저.
const PLACE_WORD := [["도관이 새는", "forest"], ["협곡", "heights"], ["줄마루", "heights"], ["광맥", "quarry"], ["도관", "ruin_wall"], ["사슬", "raider"], ["오두막", "quarry"], ["뿌리 굴", "forest"], ["이끼", "forest"], ["거꾸로 비친 못", "lake"], ["이벤", "dark_wood"], ["능선", "heights"], ["야영지", "camp"], ["선발대", "fort"], ["화로", "brazier"], ["불탄", "burnt"], ["불 놓은", "burnt"],
	["소금", "salt"], ["가라앉은", "sunken"], ["습지", "lake"], ["갈대", "lake"], ["나루", "lake"], ["물 먹은", "lake"], ["저수", "lake"],
	["여울", "river"], ["다리", "river"], ["강", "river"], ["물레방아", "river"], ["광석", "quarry"], ["돌 깎", "quarry"], ["구멍", "quarry"],
	["굴", "quarry"], ["광산", "mine_mouth"], ["발굴", "dig"], ["벼랑", "heights"], ["고개", "heights"], ["고갯", "heights"], ["언덕", "heights"],
	["바람받이", "heights"], ["오르막", "heights"], ["솔숲", "dark_wood"], ["사냥꾼", "dark_wood"], ["숲", "forest"], ["목장", "pasture"],
	["양치기", "pasture"], ["마구간", "pasture"], ["목책", "raider"], ["약탈단", "raider"], ["초소", "fort"], ["방책", "fort"], ["병영", "fort"],
	["무기고", "fort"], ["성문", "fort"], ["숙소", "fort"], ["보루", "fort"], ["아랫문", "fort"], ["야적장", "fort"], ["바라크", "fort"],
	["마을", "town"], ["거리", "town"], ["성읍", "town"], ["역참", "town"], ["여관", "town"], ["구호소", "town"], ["살림터", "town"],
	["부엌", "town"], ["식당", "town"], ["장원", "farm"], ["농가", "farm"], ["곳간", "farm"], ["봉화", "ruin_wall"], ["성벽", "ruin_wall"],
	["무너진 성", "ruin_wall"], ["담", "ruin_wall"], ["등탑", "ruin_wall"], ["회랑", "abbey"], ["홀", "abbey"], ["각인실", "abbey"],
	["납골", "night_field"], ["무덤", "night_field"], ["묘지", "night_field"], ["비석", "night_field"], ["등불", "night_field"],
	["꺼진", "night_field"], ["밭", "meadow"], ["과수원", "meadow"], ["풀밭", "meadow"], ["들", "meadow"], ["해마루", "ruin_wall"], ["기운 ", "ruin_wall"], ["숙영지", "fort"], ["공물 창고", "fort"], ["배급소", "fort"], ["등 없는", "ruin_wall"], ["학교", "ruin_wall"], ["우물", "ruin_wall"], ["대성당", "ruin_wall"], ["성 뒷길", "ruin_wall"], ["공방 거리", "ruin_wall"], ["물가 집", "lake"], ["접힌 거리", "ruin_wall"], ["짐 마당", "ruin_wall"], ["성문 앞", "ruin_wall"], ["쉼터", "ruin_wall"]]
const DARK_BED := {"night_field": true, "dark_wood": true, "burnt": true, "sunken": true, "raider": true, "quarry": true}
## 바탕 → 가끔 들리는 소리(amb/one/*, 무게). 주인공 둘레 10~30m 어딘가에서 몇 초마다 하나(g1.3.423)
## 지하 던전은 바탕 소리를 나눠 쓰므로, 제 가끔 소리가 있는 곳은 지도 성격(theme)으로 먼저 찾는다
const SPICE_THEME := {
	"ember": [["creak", 2], ["pebble", 1], ["tick", 1]],
	"echo": [["rumble", 2], ["pebble", 2], ["drip_cave", 1]],
	"seal": [["creak", 1], ["pebble", 1], ["rumble", 1]],
}
const SPICE := {
	"field": [["crow", 3], ["songbird", 1], ["insect", 1], ["rustle", 1], ["howl", 1], ["wings", 1]],
	"meadow": [["songbird", 3], ["insect", 2], ["cricket", 2], ["crow", 1], ["rustle", 1]],
	"night_field": [["cricket", 3], ["owl", 2], ["howl", 1], ["crow", 1], ["twig", 1]],
	"lake": [["frog", 3], ["duck", 2], ["water_plop", 2], ["songbird", 1], ["insect", 1]],
	"river": [["songbird", 2], ["water_plop", 2], ["duck", 1], ["frog", 1], ["crow", 1]],
	"town": [["dog_far", 2], ["wood_creak", 2], ["goat", 1], ["crow", 1], ["songbird", 1]],
	"fort": [["crow", 2], ["chain", 2], ["wood_creak", 1], ["dog_far", 1], ["hawk", 1]],
	"burnt": [["crow", 3], ["creak", 1], ["howl", 1], ["rustle", 1]],
	"quarry": [["pebble", 4], ["rockfall_far", 2], ["hawk", 1], ["crow", 1]],
	"heights": [["hawk", 2], ["pebble", 2], ["crow", 1], ["elk", 1]],
	"salt": [["hawk", 1], ["pebble", 1], ["crow", 1]],
	"pasture": [["goat", 3], ["songbird", 2], ["insect", 2], ["dog_far", 1]],
	"dark_wood": [["owl", 3], ["twig", 3], ["rustle", 2], ["howl", 1], ["elk", 1], ["cricket", 1]],
	"forest": [["songbird", 2], ["twig", 2], ["rustle", 2], ["owl", 1], ["elk", 1], ["insect", 1]],
	"hold": [["dog_far", 2], ["goat", 1], ["wood_creak", 2], ["crow", 1], ["songbird", 1]],
	"tower_in": [["wood_creak", 3], ["wings", 2], ["rat", 1], ["crow", 1], ["drip_cave", 1]],
	"camp": [["crow", 2], ["wood_creak", 1], ["dog_far", 1], ["songbird", 1]],
	"farm": [["crow", 2], ["wood_creak", 2], ["goat", 1], ["insect", 1], ["rustle", 1]],
	"ruin_wall": [["crow", 2], ["pebble", 2], ["wings", 1], ["hawk", 1]],
	"brazier": [["crow", 1], ["pebble", 1], ["creak", 1]],
	"sunken": [["frog", 2], ["water_plop", 2], ["crow", 1], ["wood_creak", 1]],
	"raider": [["crow", 2], ["chain", 2], ["dog_far", 1], ["wood_creak", 1]],
	"mine_mouth": [["pebble", 3], ["rockfall_far", 1], ["pick", 2], ["crow", 1]],
	"dig": [["pebble", 3], ["rockfall_far", 1], ["pick", 2], ["crow", 1]],
	"crypt": [["drip_cave", 3], ["rat", 2], ["chain", 1], ["stone", 2], ["whisper", 1], ["rumble", 1]],
	"mine": [["drip_cave", 3], ["pebble", 3], ["pick", 1], ["rockfall_far", 1], ["rat", 1], ["creak", 1]],
	"foundry": [["drip_cave", 2], ["steam", 2], ["tick", 2], ["rumble", 1], ["pebble", 1]],
	"rift_whisper": [["whisper", 3], ["crystal", 1], ["rumble", 1], ["pebble", 1], ["drip_cave", 1]],
	"rift_crystal": [["crystal", 3], ["whisper", 1], ["rumble", 1], ["pebble", 1], ["drip_cave", 1]],
	"abbey": [["crow", 2], ["wings", 2], ["wood_creak", 2], ["rat", 1], ["drip_cave", 1]],
	"under": [["drip_cave", 4], ["pebble", 3], ["rat", 1], ["rumble", 1], ["rockfall_far", 1]],
}
## 지도 성격 → 엔진 잔향(SFX·Voice 버스): [방 크기, 젖음]
const REVERB := {"field": [0.35, 0.06], "camp": [0.4, 0.09], "crypt": [0.75, 0.24], "mine": [0.6, 0.2], "vault": [0.9, 0.26],
	"rift": [0.95, 0.3], "abbey": [0.85, 0.22], "minster": [0.92, 0.26], "fort": [0.7, 0.2], "aqueduct": [0.88, 0.28], "shrine": [0.6, 0.16], "foundry": [0.9, 0.26], "cistern": [0.92, 0.3], "tomb": [0.78, 0.22], "ember": [0.6, 0.16], "echo": [0.98, 0.34], "seal": [0.95, 0.3], "under": [0.65, 0.2], "abyss": [0.98, 0.3]}
## 적 몸 재질(맞는 소리)·처치 결
const MATERIAL := {"husk": "husk", "beast": "flesh", "bridled": "flesh", "lunger": "husk", "brute": "stone", "dummy": "wood", "raider": "flesh",
	"slaver": "metal", "thrall": "flesh", "miner": "husk", "crawler": "husk", "warden": "metal", "rift_beast": "crystal",
	"shardling": "crystal", "rift_brute": "crystal",
	"husk_priest": "husk", "xbow": "flesh", "gatekeeper": "stone", "cathedral_guardian": "stone", "fort_lord": "metal", "aque_eater": "flesh", "shrine_priest": "metal", "lamp_eater": "flesh", "ember_eater": "stone", "gate_warden": "metal", "kinan_rope": "flesh", "swarm_mother": "flesh", "colossus_41": "metal", "ice_lord": "stone", "bargon": "stone", "morc": "flesh", "hound": "flesh", "chain_hound": "flesh",
	"beast_alpha": "flesh", "ash_husk": "husk", "ash_runner": "husk", "crystal_predator": "crystal", "carrion_crow": "flesh", "colossus": "metal", "drone": "metal",
	"resonator": "metal", "resonant": "crystal", "rift_mother": "crystal", "lamp_husk": "husk", "lampkeeper": "husk",
	"levy_shield": "metal", "levy_bow": "flesh", "levy_catch": "flesh", "levy_draw": "flesh", "levy_chief": "metal", "levy_clerk": "flesh",
	"crown_shield": "wood", "crown_spear": "metal", "crown_bow": "flesh",
	"rust_mother": "flesh", "puff_lamp": "husk", "half_giant": "stone", "grease_unit": "metal", "frost_lamp": "crystal",
	"garrison_husk": "metal", "garrison_archer": "husk", "faceless_shield": "metal", "gatebearer": "metal", "root_mother": "flesh"}
## 제 소리를 아직 굽지 않은 종류 → 빌려 쓸 목소리
const VOICE_AS := {}   # g1.3.463: 징발군 여섯도 제 목소리(tools/audio/r_levy.py)
## 새 보스 기술의 소리(g1.3.242~): 제 소리가 만들어지기 전까지 몸놀림이 비슷한 기술의 소리를 쓴다(목록에 제 이름이 생기면 그것이 먼저).
## 보스 기술이 제 소리가 없을 때 빌려 쓸 비슷한 기술. g1.3.315·376부터 보스 일곱·오르반·우리 스물여섯의 기술은 모두
## 판정 박자에 맞춘 제 소리가 있다(tools/audio/r_bossrule.py) — 새 기술은 먼저 여기 넣고, 소리를 구우면 줄을 뺀다.
const MOVE_LIKE := {}

const BIG := {"brute": true, "slaver": true, "warden": true, "rift_brute": true, "gatekeeper": true, "morc": true,
	"crystal_predator": true, "colossus": true, "cathedral_guardian": true, "fort_lord": true, "aque_eater": true, "shrine_priest": true, "lamp_eater": true, "ember_eater": true, "gate_warden": true, "kinan_rope": true, "swarm_mother": true, "colossus_41": true, "ice_lord": true, "bargon": true, "rift_mother": true, "rust_mother": true, "half_giant": true, "lampkeeper": true, "gatebearer": true, "root_mother": true}
## 적 몸 → 쓰러지는 소리 enemy/fall_<몸>(g1.3.426). 없으면 공용 enemy/collapse.
const FOE_BODY := {"husk": "husk", "lunger": "husk", "miner": "husk", "crawler": "husk", "husk_priest": "husk", "ash_husk": "husk",
	"ash_runner": "husk", "lamp_husk": "husk", "lampkeeper": "husk", "garrison_archer": "husk",
	"raider": "flesh", "thrall": "flesh", "xbow": "flesh", "morc": "flesh",
	"beast": "beast", "bridled": "beast", "hound": "beast", "chain_hound": "beast", "beast_alpha": "beast", "rift_beast": "beast", "root_mother": "beast",
	"slaver": "armor", "warden": "armor", "garrison_husk": "armor", "faceless_shield": "armor", "gatebearer": "armor",
	"levy_shield": "armor", "levy_chief": "armor", "levy_bow": "flesh", "levy_catch": "flesh", "levy_draw": "flesh", "levy_clerk": "flesh",
	"crown_shield": "armor", "crown_spear": "armor", "crown_bow": "flesh",
	"brute": "big", "gatekeeper": "big",
	"shardling": "crystal", "rift_brute": "crystal", "crystal_predator": "crystal", "resonant": "crystal", "rift_mother": "crystal",
	"colossus": "machine", "drone": "machine", "resonator": "machine", "carrion_crow": "fly",
	"cathedral_guardian": "machine", "fort_lord": "armor", "aque_eater": "big", "shrine_priest": "armor", "lamp_eater": "big", "ember_eater": "heavy", "gate_warden": "armor", "kinan_rope": "flesh", "swarm_mother": "fly", "colossus_41": "machine", "ice_lord": "big", "bargon": "heavy", "rust_mother": "big", "puff_lamp": "flesh", "half_giant": "machine", "grease_unit": "machine", "frost_lamp": "machine"}
## 적이 걷는 동안 가끔 나는 몸 소리 enemy/move_<결>(갑옷 짤랑·사슬 끌림·뼈 달그락·결정·서보·옷자락·끄는 몸).
const FOE_MOVE := {"husk": "bone", "miner": "bone", "ash_husk": "bone", "ash_runner": "bone", "garrison_archer": "bone",
	"lunger": "drag", "crawler": "drag", "rust_mother": "drag", "half_giant": "drag", "grease_unit": "drag", "frost_lamp": "chain", "puff_lamp": "robe", "husk_priest": "robe", "lamp_husk": "robe", "lampkeeper": "robe", "kinan_rope": "robe",
	"slaver": "chain", "thrall": "chain", "chain_hound": "chain",
	"warden": "armor", "garrison_husk": "armor", "faceless_shield": "armor", "gatebearer": "armor", "raider": "armor",
	"levy_shield": "armor", "levy_chief": "armor", "levy_catch": "chain", "levy_draw": "robe", "levy_clerk": "robe",
	"crown_shield": "armor", "crown_spear": "armor", "crown_bow": "robe",
	"shardling": "crystal", "rift_brute": "crystal", "crystal_predator": "crystal", "resonant": "crystal", "rift_mother": "crystal",
	"rift_beast": "crystal", "colossus": "machine", "resonator": "machine"}
const PAW := {"beast": true, "bridled": true, "rift_beast": true, "hound": true, "chain_hound": true, "beast_alpha": true}
## 적 룬 예고(소리 기획서 12 「적의 룬은 어긋난 음을 내고 그 음이 끊길 때 피한다」, g1.3.196 시험 — 거구만):
## 준비 동작에 들어서면 어긋난 음이 차오르고, 몸 방향이 굳는 순간(windup × RUNE_CUT — 그 뒤엔 피할 틈)에 뚝 끊는다.
const RUNE_TELL := {"brute": true}
## 하늘 공격(ReachFx sky.what) → 떨어지는 소리·박히는 소리 이름 끝
const SKY_WHAT := {"bone": "bone", "crystal": "crystal"}
## 걸음 소리: 몸 재질 → 발소리(g1.3.219 걷는 동작과 맞춤). 기계는 다리 서보.
const STEP_MAT := {"husk": "enemy/step_husk", "metal": "enemy/step_armor", "crystal": "enemy/step_crystal", "stone": "enemy/step_husk"}
const MACHINE := {"colossus": true, "resonator": true, "drone": true}
const SKY_FALL := 0.55   ## 떨어지는 바람 길이(박히기 이만큼 앞에서 시작)
const BREATH_FLY := 0.55   ## 숨등: 빛이 몸에 닿기까지(숨등 스레드 값)
const RUNE_CUT := 0.7
## 나는 적(발소리 대신 날갯짓·기관 소리)
const FLY := {"carrion_crow": "enemy/fly_wings", "drone": "enemy/fly_hum"}
## 적 탄 모양(balance enemies.*.shot.look과 같게) → enemy/shot/<모양>_fire·_end
const SHOT_LOOK := {"husk_priest": "orb", "xbow": "bolt", "levy_bow": "bolt", "crown_bow": "bolt", "garrison_archer": "bolt", "drone": "ray"}
## 자폭 결(기계 / 결정)
const BLAST := {"drone": "enemy/blast_machine", "resonator": "enemy/blast_machine", "colossus": "enemy/blast_machine"}
## 전리품 등급(0 보통 … 3 전설) → 떨어지는 소리
const LOOT_DROP := ["loot/drop_common", "loot/drop_magic", "loot/drop_rare", "loot/drop_legendary"]
## 지도 꾸밈(props.m) → 자리 소리
const PROP_EMIT := {"rune_lamp": "emit/rune_lamp", "crystal_cluster_a": "emit/crystal", "crystal_cluster_b": "emit/crystal",
	"conduit_frag": "emit/conduit", "rt_ring_gate": "emit/rune_gate", "rt_ring_inner": "emit/conduit", "cauldron": "emit/cauldron",
	"smithy": "emit/forge", "banner_pole": "emit/flag", "laundry_line": "emit/flag", "camp_tent": "emit/flag", "cage": "emit/cage",
	"mule": "emit/mule", "crow": "emit/crows", "npc": "emit/npc_murmur", "glow_shrooms": "emit/shrooms", "rune_fountain": "emit/water_pool",
	"camp_well": "emit/water_pool", "fort_tower": "emit/wind_ruin", "mine_entrance": "emit/wind_ruin", "ore_vein": "emit/conduit",
	"rune_menhir": "emit/conduit", "camp_hearth": "emit/fire_big"}

var bank: Dictionary = {}
var missing: Dictionary = {}   ## 불렀는데 소리 목록에 없는 이름(시험이 0개인지 본다)
var played: Dictionary = {}    ## 이름 → 울린 횟수(시험·점검용)
## 소리 장면 기록(g1.3.502, tests/sound_scene.gd): 켜면 울린 소리마다 [때, 종류, 이름, 파일, dB, 빠르기, 버스, 자리, 닿는 거리, 단위 거리]를
## 적어 둔다 → tools/audio/scene_mix.py가 게임과 같은 크기·거리로 다시 섞어 장면 소리를 만든다(구름 컴퓨터엔 소리 장치가 없어서).
var trace_on := false
var trace: Array = []
var world: World
var view: WorldView
var hud: Hud
var listener: AudioListener3D

var _streams: Dictionary = {}   ## 파일 경로 → AudioStream
var _last_pick: Dictionary = {} ## id → 마지막 변형 번호
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _playing_id: Dictionary = {}   ## 재생기 → id
var _cool: Dictionary = {}         ## 이름 → 다시 울릴 수 있는 시각(같은 소리 몰림 막기)
var _now := 0.0
var _rng := RandomNumberGenerator.new()
var _sched: Array = []             ## [시각, Callable]
var _loops: Dictionary = {}        ## 이름 → 재생기(따로 켜고 끄는 반복 소리)
var _bed: Array[AudioStreamPlayer] = []     ## 바탕 소리 두 개(바꿀 때 겹쳐 녹임)
var _music: Array[AudioStreamPlayer] = []
var _bed_id := ""
var _music_id := ""
var _zone_wait := -1.0   ## 구역이 바뀐 뒤 바탕·곡을 바꾸기까지 남은 초(경계에서 갔다 왔다 하지 않게)
var _music_override := ""          ## 보스·제목 등 구역 곡보다 앞서는 곡
var _fight_track := ""             ## 보통 싸움 곡(g1.3.426~427): 무리에 붙으면 켜지고 조용해지면 꺼짐 — 보스 곡보다 뒤, 구역 곡보다 앞
var _fight_hot := 0.0              ## 싸움이 이어진 초(켜기 문턱)
var _foes_near := 0                 ## 붙어 싸우는 적의 무게(보통 1, 정예 3)
var _fight_cool := 0.0             ## 조용해진 초(끄기 문턱)
var _zone_kinds: Dictionary = {}   ## 땅 효과 id → 종류(flare·rain·lantern·glyph·fire)
var _emitters: Array = []          ## [{id, pos, dist, player}]
var _emit_t := 0.0
var _reverb: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter
# 주인공 상태 훑기
var _p_act := -1
var _p_act_t := 0.0
var _p_combo := -1
var _p_skill := &""
var _p_flask := -1
var _abyss_still := false
var _bags: Dictionary = {}
var _hurt_until := -1.0
## 겹칠 때 크기(g1.3.235): 같은 갈래가 이미 n개 울리면 새 소리를 DENSE_DB × log2(1+n)만큼 줄임(무리를 한꺼번에 베도 귀가 안 터지게)
const DENSE_CAT := {"impact": true, "enemy_vox": true, "enemy_act": true, "foot": true, "weapon": true, "death": true}
const DENSE_DB := 2.5
## 자주 나는 소리는 크기를 조금씩 흔듦(±dB)
const JITTER_CAT := {"impact": 1.2, "foot": 1.5, "weapon": 1.0, "enemy_vox": 1.5, "enemy_act": 1.0, "loot": 0.8}
## 주인공이 맞은 순간 SIDE_SEC초 동안 새로 나는 싸움 소리를 SIDE_DB만큼 낮춤(맞은 걸 귀로 놓치지 않게)
const SIDE_SEC := 0.25
const SIDE_DB := 4.0
var _p_full := false
var _p_pour := 0
var _p_dry := 0
var _p_embers := 0
var _p_ward := 0.0
var _p_ward_broke := 0
var _p_hp_low := false
var _p_class := ""
var _step_acc := 0.0
var _last_pos := Vector3.INF
var _tired_t := 0.0
var _guard_until := -1.0
# 적 상태 훑기
var _e_state: Dictionary = {}      ## 적 id → 이전 상태
var _e_step: Dictionary = {}       ## 적 id → [마지막 자리, 걸은 거리]
var _shot_look: Dictionary = {}    ## 적 탄 id → 모양(orb·bolt·ray)
var _idle_t := 4.0
var _boss_ids: Dictionary = {}     ## 싸우고 있는 보스·네임드
# UI 훑기
var _ui_vis: Dictionary = {}
var _menu_hover := -1
var _class_hover := -1


func setup(w: World, v: WorldView, h: Hud) -> void:
	world = w
	view = v
	hud = h
	_rng.seed = 1234
	_make_buses()
	var f := FileAccess.open(BANK_PATH, FileAccess.READ)
	if f == null:
		push_warning("소리 목록 없음: " + BANK_PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		bank = (parsed as Dictionary).get("sounds", {})
		for mv: String in MOVE_LIKE:
			if not bank.has("boss/move_" + mv):
				bank["boss/move_" + mv] = bank.get("boss/move_" + str(MOVE_LIKE[mv]), {})
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		p.attenuation_filter_db = -18.0
		add_child(p)
		_p3.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_p2.append(p)
	for i in 2:
		var b := AudioStreamPlayer.new()
		b.bus = &"Ambience"
		add_child(b)
		_bed.append(b)
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		add_child(m)
		_music.append(m)
	listener = AudioListener3D.new()
	add_child(listener)
	listener.make_current()
	if hud != null:
		hud.menu.chosen.connect(func(_a: String) -> void: play_ui("ui/click"))
		hud.class_select.chosen.connect(_on_class_chosen)
		hud.slots.play.connect(func(_i: int) -> void: _on_class_chosen("berserker"))
		hud.slots.begin.connect(func(_i: int, cid: String, _n: String, _w: bool) -> void: _on_class_chosen(cid))
	apply_volumes()


## 소리 파일을 노는 동안 뒤에서 조금씩 모두 읽어 둔다(g1.3.475): 처음 울리는 소리를 그 자리에서 디스크에서 읽으면
## 느린 디스크에서 그 프레임이 멈칫한다. 한 프레임에 READ_AHEAD개까지만 맡기고, 다 읽힌 것만 받는다(기다리지 않음).
const READ_AHEAD := 4
var _ahead_files: Array = []       ## 아직 안 맡긴 것 [경로, 되풀이]
var _ahead_wait: Array = []        ## 뒤에서 읽는 중인 것 [경로, 되풀이]
var _ahead_listed := false


func _tick_read_ahead() -> void:
	if not _ahead_listed:
		_ahead_listed = true
		if DisplayServer.get_name() == "headless" or OS.has_feature("web"):   # 시험은 소리를 안 내고, 웹판은 실이 없다
			return
		for id: String in bank:
			var e: Dictionary = bank[id]
			for path: String in e["files"]:
				_ahead_files.append([path, bool(e.get("loop", false))])
		_ahead_files.reverse()   # 뒤에서 꺼낸다
	for i in range(_ahead_wait.size() - 1, -1, -1):
		var w: Array = _ahead_wait[i]
		if ResourceLoader.load_threaded_get_status(w[0]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var s := ResourceLoader.load_threaded_get(w[0]) as AudioStream
			_ahead_wait.remove_at(i)
			if s != null and not _streams.has(w[0]):
				if s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = w[1]
				_streams[w[0]] = s
	while _ahead_wait.size() < READ_AHEAD and not _ahead_files.is_empty():
		var f: Array = _ahead_files.pop_back()
		if not _streams.has(f[0]) and ResourceLoader.load_threaded_request(f[0]) == OK:
			_ahead_wait.append(f)


func _make_buses() -> void:
	for bus_name: String in BUSES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, StringName(BUSES[bus_name][0]))
		AudioServer.set_bus_volume_db(i, float(BUSES[bus_name][1]))
	_reverb = AudioEffectReverb.new()
	_reverb.room_size = 0.35
	_reverb.damping = 0.6
	_reverb.wet = 0.06
	_reverb.dry = 1.0
	_reverb.predelay_msec = 20.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), _reverb)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Voice"), _reverb)
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = 900.0
	var wi := AudioServer.get_bus_index("World")
	AudioServer.add_bus_effect(wi, _muffle)
	AudioServer.set_bus_effect_enabled(wi, 0, false)
	var comp := AudioEffectCompressor.new()   # 큰 기술이 겹칠 때 귀가 아프지 않게 마지막에 살짝 누름
	comp.threshold = -8.0
	comp.ratio = 3.0
	comp.attack_us = 2000.0
	comp.release_ms = 180.0
	AudioServer.add_bus_effect(0, comp)


# ------------------------------------------------------------------ 재생

func _stream(path: String, loop: bool) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var t0 := Time.get_ticks_usec()
	var s: AudioStream = load(path)
	HitchLog.add(&"소리 읽기", t0)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = loop
	_streams[path] = s
	return s


func has_sound(id: String) -> bool:
	return bank.has(id)


## 목록에 있나. 없으면 한 번만 알리고 missing에 적는다(이름 틀린 소리를 시험이 잡게).
func _known(id: String) -> bool:
	if bank.has(id):
		return true
	if not missing.has(id):
		missing[id] = true
		push_warning("소리 없음: " + id)
	return false


func _pick_file(id: String) -> String:
	var files: Array = (bank[id] as Dictionary)["files"]
	if files.size() == 1:
		return files[0]
	# 섞은 주머니(g1.3.235): 한 바퀴 다 쓰기 전엔 같은 파일이 다시 안 나옴 + 새 바퀴 첫 개가 방금 것과 같지 않게.
	# 발소리·평타·맞는 소리처럼 1초에 몇 번씩 나는 소리의 「똑같은 게 또 나온다」 티를 줄임.
	var bag: Array = _bags.get(id, [])
	if bag.is_empty():
		for j in files.size():
			bag.append(j)
		bag.shuffle()
		if int(bag[0]) == int(_last_pick.get(id, -1)):
			bag.append(bag.pop_front())
	var k := int(bag.pop_front())
	_bags[id] = bag
	_last_pick[id] = k
	return files[k]


func _active_cat(cat: String) -> int:
	var n := 0
	for p: Node in _playing_id:
		if is_instance_valid(p) and (p as Variant).playing and str((bank.get(_playing_id[p], {}) as Dictionary).get("cat", "")) == cat:
			n += 1
	return n


func _active(id: String) -> int:
	var n := 0
	for p: Node in _playing_id:
		if _playing_id[p] == id and (p as Variant).playing:
			n += 1
	return n


## 소리 한 번. at = 세계 자리(Vector3, 위치 소리) — Vector3.INF면 귀 바로 옆(2D). vol = 추가 크기(dB).
func play(id: String, at: Vector3 = Vector3.INF, vol: float = 0.0, pitch: float = 1.0) -> Node:
	if not _known(id) or Settings.vol_master <= 0.0:
		return null
	played[id] = int(played.get(id, 0)) + 1
	var e: Dictionary = bank[id]
	if _active(id) >= int(e.get("max", 4)):
		return null
	var fpath := _pick_file(id)
	var s := _stream(fpath, bool(e.get("loop", false)))
	var pv := float(e.get("pitch", 0.03))
	var ps := pitch * (1.0 + _rng.randf_range(-pv, pv))
	var db := float(e.get("vol", 0.0)) + vol
	var cat := str(e.get("cat", ""))
	db += _rng.randf_range(-1.0, 1.0) * float(JITTER_CAT.get(cat, 0.0))
	if DENSE_CAT.has(cat):
		var same := _active_cat(cat)
		if same > 0:
			db -= DENSE_DB * log(1.0 + same) / log(2.0)
	if id == "hero/hurt_body":
		_hurt_until = _now + SIDE_SEC
	elif _now < _hurt_until and (DENSE_CAT.has(cat) or cat.begins_with("skill")):
		db -= SIDE_DB
	var bus := StringName(str(e.get("bus", "SFX")))
	if at != Vector3.INF and bool(e.get("pos", true)):
		var p := _free3()
		if p == null:
			return null
		var dist := float(e.get("dist", 30.0))
		if trace_on:
			trace.append([_now, "one", id, fpath, db, ps, str(bus), [at.x, at.y, at.z], dist, maxf(dist * 0.22, 3.0)])
		p.stream = s
		p.bus = bus
		p.volume_db = db
		p.pitch_scale = ps
		p.max_distance = dist
		p.unit_size = maxf(dist * 0.22, 3.0)
		p.global_position = at
		p.play()
		_playing_id[p] = id
		return p
	var q := _free2()
	if q == null:
		return null
	if trace_on:
		trace.append([_now, "one", id, fpath, db, ps, str(bus), null, 0.0, 0.0])
	q.stream = s
	q.bus = bus
	q.volume_db = db
	q.pitch_scale = ps
	q.play()
	_playing_id[q] = id
	return q


func play_ui(id: String) -> void:
	play(id)


func _free3() -> AudioStreamPlayer3D:
	for p in _p3:
		if not p.playing and not _loops.values().has(p):
			return p
	return null


func _free2() -> AudioStreamPlayer:
	for p in _p2:
		if not p.playing and not _loops.values().has(p):
			return p
	return null


## 같은 이름으로 sec초 안에 다시 부르면 무시(같은 소리 몰림).
func _ok(key: String, sec: float) -> bool:
	if _now < float(_cool.get(key, -1.0)):
		return false
	_cool[key] = _now + sec
	return true


func later(sec: float, f: Callable) -> void:
	_sched.append([_now + sec, f])


## 따로 켜고 끄는 반복 소리(회오리·신호탄·귀환 시전 등).
func loop_start(key: String, id: String, at: Vector3 = Vector3.INF, vol: float = 0.0) -> void:
	loop_stop(key)
	var p := play(id, at, vol)
	if p != null:
		_loops[key] = p


func loop_stop(key: String, fade_sec: float = 0.25) -> void:
	if not _loops.has(key):
		return
	var p: Node = _loops[key]
	_loops.erase(key)
	if p == null or not is_instance_valid(p):
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -60.0, fade_sec)
	tw.tween_callback(func() -> void: (p as Variant).stop())


# ------------------------------------------------------------------ 바탕 소리·배경음

func _crossfade(pair: Array[AudioStreamPlayer], id: String, sec: float, base_db: float) -> void:
	var cur := pair[0]
	var nxt := pair[1]
	pair.reverse()
	if cur.playing:
		if trace_on:
			trace.append([_now, "stop", "", "", 0.0, 1.0, str(cur.bus), null, sec, 0.0])
		var tw := create_tween()
		tw.tween_property(cur, "volume_db", -60.0, sec)
		tw.tween_callback(cur.stop)
	if id == "" or not _known(id):
		return
	played[id] = int(played.get(id, 0)) + 1
	var e: Dictionary = bank[id]
	var lpath := _pick_file(id)
	nxt.stream = _stream(lpath, true)
	nxt.volume_db = -60.0
	var len_s := nxt.stream.get_length()
	var from := _rng.randf_range(0.0, maxf(0.0, len_s - 1.0))
	nxt.play(from)
	if trace_on:
		trace.append([_now, "loop", id, lpath, base_db + float(e.get("vol", 0.0)), 1.0, str(nxt.bus), null, sec, from])
	var tw2 := create_tween()
	tw2.tween_property(nxt, "volume_db", base_db + float(e.get("vol", 0.0)), sec)


func set_bed(place: String) -> void:
	var id := "amb/bed/" + place if place != "" else ""
	if id == _bed_id:
		return
	_bed_id = id
	_crossfade(_bed, id, 2.5, 0.0)


func set_music(track: String) -> void:
	var id := "music/" + track if track != "" else ""
	if id == _music_id:
		return
	_music_id = id
	_crossfade(_music, id, 1.2 if track.begins_with("boss") else (2.0 if track.begins_with("fight") else 3.0), 0.0)


func _place() -> Array:
	## [바탕 이름, 곡 이름, 잔향 이름, 바닥]
	if world == null or world.map == null:
		return ["", "", "field", "ash"]
	var m := world.map
	if m.kind == "dungeon":
		var th := m.theme
		var bed: String = {"crypt": "crypt", "mine": "mine", "vault": "foundry", "abbey": "abbey", "minster": "abbey", "fort": "foundry", "aqueduct": "under", "shrine": "crypt", "foundry": "foundry", "cistern": "under", "tomb": "crypt", "ember": "crypt", "echo": "mine", "seal": "crypt", "under": "under", "tower": "tower_in"}.get(th, "")
		var mus: String = {"crypt": "crypt", "mine": "mine", "vault": "foundry", "abbey": "crypt", "minster": "crypt", "fort": "foundry", "aqueduct": "mine", "shrine": "crypt", "foundry": "foundry", "cistern": "mine", "tomb": "crypt", "ember": "crypt", "echo": "mine", "seal": "crypt", "under": "mine", "tower": "crypt"}.get(th, "")
		if th == "rift":
			bed = "rift_crystal" if m.id.ends_with("02") else "rift_whisper"
			mus = bed
		return [bed, mus, th, SURFACE_THEME.get(th, "stone")]
	if m.theme == "under":
		return ["under", "field_dark", "under", "stone"]
	if m.theme == "abyss":
		# 대심연(기획서 20 깊이_고요): 평소·싸움엔 음악 없음 — 바탕의 낮은 맥동만. 곡은 전망 자리에서만.
		var az := world.zone_id
		var abed := "abyss_quiet" if az == "quiet" else "abyss_sand"
		return [abed, "abyss_vista" if az == "vista" else "", "abyss", "ash"]
	var z := world.zone_id
	if m.theme == "hold":
		return ["hold", "camp", "camp", "stone"]
	if m.id == "field_01" and BED_ZONE.has(z):
		return [BED_ZONE[z], MUSIC_ZONE.get(z, "field"), "camp" if z == "z0" else "field", SURFACE_ZONE.get(z, "ash")]
	var pb := place_bed(_zone_name(z))
	var mz := "camp" if pb == "camp" else ("field_dark" if DARK_BED.has(pb) else "field")
	return [pb, mz, "camp" if pb == "camp" else "field", SURFACE_ZONE.get(z, "ash")]


## 구역 이름 → 바탕 소리 이름(PLACE_WORD 낱말). 맞는 게 없으면 들판.
static func place_bed(zone_name: String) -> String:
	for pw: Array in PLACE_WORD:
		if zone_name.contains(str(pw[0])):
			return str(pw[1])
	return "field"


func _zone_name(z: String) -> String:
	if world == null or world.map == null:
		return ""
	for zz: Dictionary in world.map.zones:
		if str(zz.get("id", "")) == z:
			return str(zz.get("name", ""))
	return ""


## 가끔 들리는 소리: 지금 바탕의 목록에서 무게대로 하나 골라 주인공 둘레 10~30m 어딘가에서 울림.
## 보스와 싸우는 동안은 쉰다(싸움 소리를 가리지 않게). 대심연은 고요가 규칙이라 없음.
var _spice_t := 6.0
func _tick_spice(delta: float, ear: Vector3) -> void:
	_spice_t -= delta
	if _spice_t > 0.0:
		return
	var dungeon := world.map != null and world.map.kind == "dungeon"
	_spice_t = _rng.randf_range(4.0, 10.0) if dungeon else _rng.randf_range(3.5, 9.0)
	if not _boss_ids.is_empty() or _bed_id == "":
		return
	var list: Array = SPICE.get(_bed_id.trim_prefix("amb/bed/"), [])
	if world != null and world.map != null and SPICE_THEME.has(world.map.theme):
		list = SPICE_THEME[world.map.theme]
	if list.is_empty():
		return
	var total := 0.0
	for it: Array in list:
		total += float(it[1])
	var r := _rng.randf() * total
	var id := ""
	for it: Array in list:
		r -= float(it[1])
		if r <= 0.0:
			id = "amb/one/" + str(it[0])
			break
	if id == "" or not has_sound(id):
		return
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(10.0, 30.0)
	play(id, Vector3(ear.x + cos(a) * d, _ground_y() + _rng.randf_range(0.3, 6.0), ear.z + sin(a) * d), _rng.randf_range(-3.0, 0.0))


static func voice_kind(kind: String) -> String:
	return str(VOICE_AS.get(kind, kind))


func refresh_place() -> void:
	var pl := _place()
	set_bed(str(pl[0]))
	var mus := str(pl[1])
	if _fight_track != "" and mus != "" and str(pl[2]) != "camp":
		mus = _fight_track
	set_music(_music_override if _music_override != "" else mus)
	var rv: Array = REVERB.get(str(pl[2]), REVERB["field"])
	if _reverb != null:
		_reverb.room_size = float(rv[0])
		_reverb.wet = float(rv[1])


## 지도가 바뀌었거나 다시 지어졌을 때: 자리 소리를 새로 모은다(불빛·꾸밈).
func rebuild_emitters() -> void:
	for em: Dictionary in _emitters:
		var p: Variant = em.get("player")
		if p != null and is_instance_valid(p):
			(p as Node).queue_free()
	_emitters.clear()
	if view == null:
		return
	var lights: Variant = view.get("_flicker")
	if lights is Array:
		for l: Variant in lights:
			if not (l is OmniLight3D) or not is_instance_valid(l):
				continue
			var o := l as OmniLight3D
			var id := "emit/fire_torch"
			if o.omni_range > 9.0:
				id = "emit/fire_big"
			elif o.omni_range > 4.5:
				id = "emit/fire_camp"
			_add_emitter(id, o.global_position)
	if world != null and world.map != null:
		# 거점 생활 소리(PR #18 지도 표시 type "settle"): 마을 가운데에서
		for mk: Dictionary in world.map.markers:
			if str(mk.get("type", "")) == "settle" and mk.has("at"):
				var sa: Array = mk["at"]
				_add_emitter("emit/settle/" + str(mk.get("id", "")), Vector3(float(sa[0]), 1.5, float(sa[1])))
			elif str(mk.get("type", "")) == "interact" and str(mk.get("what", "")) == "window" and mk.has("at"):
				var wa: Array = mk["at"]
				_add_emitter("emit/abyss_window", Vector3(float(wa[0]), 2.0, float(wa[1])))
		for pr: Dictionary in world.map.props:
			var m := str(pr.get("m", ""))
			if pr.has("emit"):   # 이야기 속 소리(감방에서 쇠 두드리는 소리): 그 사람이 있는 동안만, 싸움이 붙으면 그친다
				var ea: Array = pr["at"]
				_add_emitter(str(pr["emit"]), Vector3(float(ea[0]), 1.0, float(ea[1])))
				if not _emitters.is_empty() and str(_emitters.back()["id"]) == str(pr["emit"]):
					_emitters.back()["prop"] = pr
			elif PROP_EMIT.has(m):
				var at: Array = pr["at"]
				_add_emitter(PROP_EMIT[m], Vector3(float(at[0]), 1.0, float(at[1])))
	_emit_t = 0.0


func _add_emitter(id: String, at: Vector3) -> void:
	if not _known(id):
		return
	# 같은 소리가 아주 가까이 겹치면 하나만(횃불 여러 개가 한 화로에 붙어 있음)
	for em: Dictionary in _emitters:
		if em["id"] == id and (em["pos"] as Vector3).distance_to(at) < 2.5:
			return
	played[id] = int(played.get(id, 0)) + 1
	_emitters.append({"id": id, "pos": at, "dist": float((bank[id] as Dictionary).get("dist", 15.0)), "player": null})


func _tick_emitters(ear: Vector3) -> void:
	_emit_t -= get_process_delta_time()
	if _emit_t > 0.0:
		return
	_emit_t = 0.3
	var near: Array = []
	for em: Dictionary in _emitters:
		var d := (em["pos"] as Vector3).distance_to(ear)
		if em.has("prop") and (_foes_near >= 1 or not world.shown(em["prop"])):
			continue
		if d < float(em["dist"]) * 1.1:
			near.append([d, em])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var keep := {}
	for k in mini(near.size(), MAX_EMITTERS):
		keep[near[k][1]] = true
	for em: Dictionary in _emitters:
		var p: Variant = em.get("player")
		var on := keep.has(em)
		if on and p == null:
			var np := AudioStreamPlayer3D.new()
			var e: Dictionary = bank[em["id"]]
			var epath := _pick_file(em["id"])
			np.stream = _stream(epath, true)
			np.bus = &"Ambience"
			np.max_distance = float(em["dist"])
			np.unit_size = maxf(float(em["dist"]) * 0.2, 2.0)
			np.attenuation_filter_db = -12.0
			np.volume_db = float(e.get("vol", 0.0))
			add_child(np)
			np.global_position = em["pos"]
			np.play(_rng.randf_range(0.0, maxf(0.0, np.stream.get_length() - 1.0)))
			if trace_on:
				var ep: Vector3 = em["pos"]
				trace.append([_now, "emit", em["id"], epath, np.volume_db, 1.0, "Ambience", [ep.x, ep.y, ep.z], np.max_distance, np.unit_size])
			em["player"] = np
		elif not on and p != null:
			if trace_on:
				var sp: Vector3 = em["pos"]
				trace.append([_now, "unemit", em["id"], "", 0.0, 1.0, "Ambience", [sp.x, sp.y, sp.z], 0.0, 0.0])
			if is_instance_valid(p):
				(p as Node).queue_free()
			em["player"] = null


# ------------------------------------------------------------------ 소식 → 소리

func _wpos(v2: Variant, h: float = 1.0) -> Vector3:
	if v2 is Vector2:
		return Vector3((v2 as Vector2).x, _ground_y() + h, (v2 as Vector2).y)
	if v2 is Vector3:
		return v2
	return Vector3.INF


func _ground_y() -> float:
	return view.player_view.position.y if view != null and view.player_view != null else 0.0


func _enemy(id: int) -> Enemy:
	for e: Enemy in world.enemies:
		if e.id == id:
			return e
	return null


func _cls() -> String:
	return world.player.class_id if world != null and world.player != null else "berserker"


## 주인공 목소리 성별(g1.3.425): 직업마다 남·여 목소리가 따로 있다(hero/<직업>/vo_* = 남, hero/<직업>/f/vo_* = 여).
## Player에 gender("m"·"f")가 있으면 그것, 없으면 voice_gender(시작 인자 --voice=f 또는 설정)를 쓴다.
var voice_gender := ""


func gender() -> String:
	if world != null and world.player != null and "gender" in world.player:
		var g := str(world.player.get("gender"))
		if g == "f" or g == "m":
			return g
	if voice_gender == "":
		voice_gender = "m"
		for a: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
			if a == "--voice=f":
				voice_gender = "f"
	return voice_gender


## 그 직업·성별의 주인공 목소리 이름.
func vo(what: String, cls: String = "") -> String:
	var c := cls if cls != "" else _cls()
	return "hero/%s/f/%s" % [c, what] if gender() == "f" else "hero/%s/%s" % [c, what]


## 표로 처리하는 소식(g1.3.429): 소식 → [소리 이름, 같은 소식 최소 간격(초), 크기 dB]. 자리는 소식의 pos·at·to·from·pts[0]·path[0] 순으로 찾고,
## 없으면 화면 소리. 퀘스트·무기 바꾸기·룬 변형·패시브 발동·던전 규칙·망루 등 소리가 없던 소식들(tools/audio/r_events.py).
const EVENT_SND := {
	# 이름 있는 적의 규칙(FoeRules, r_chain.py): 부른 이름 · 빚 장부
	&"hound_called": ["boss/rule_hound", 0.5, 0.0], &"hound_lost": ["boss/rule_hound_lost", 0.5, 0.0], &"debt_line": ["boss/rule_debt", 0.15, 0.0],
	&"off_broken": ["boss/rule_door_break", 0.5, 0.0], &"wet_set": ["boss/rule_wet_burst", 0.1, 0.0], &"log_doused": ["boss/rule_log_doused", 0.4, 0.0], &"ear_listen": ["boss/rule_ear_knock", 0.5, 0.0], &"ear_fooled": ["boss/rule_ear_answer", 0.5, 0.0], &"shield_laid": ["boss/rule_door_laid", 0.5, 0.0], &"row_joined": ["boss/rule_row_joined", 0.5, 0.0], &"roe_burst": ["boss/rule_roe_pop", 0.15, 0.0], &"roe_full": ["boss/rule_roe_full", 0.5, 0.0], &"bale_spared": ["boss/rule_bale_spared", 0.5, 0.0], &"bales_lit": ["boss/rule_bales_lit", 0.5, 0.0], &"foe_stuck": ["boss/rule_foe_stuck", 0.5, 0.0], &"rope_lost": ["boss/rule_rope_lost", 0.5, 0.0], &"order_wait": ["boss/rule_order_wait", 0.5, 0.0], &"king_door_shut": ["boss/rule_king_shut", 0.5, 0.0], &"king_door_open": ["boss/rule_king_open", 0.5, 0.0], &"case_touched": ["boss/rule_case_touched", 0.5, 0.0], &"ticket_given": ["boss/rule_ticket_given", 0.5, 0.0], &"ticket_call": ["boss/rule_ticket_call", 0.5, 0.0], &"case_fell": ["boss/rule_case_fell", 0.5, 0.0], &"rime_set": ["boss/rule_rime_set", 0.5, 0.0], &"foe_slipped": ["boss/rule_foe_slipped", 0.5, 0.0], &"hole_open": ["boss/rule_hole_open", 0.08, 0.0], &"hole_bite": ["boss/rule_hole_bite", 0.5, 0.0],
	&"quest_step": ["ui/quest_step", 0.5, 0.0], &"quest_done": ["ui/quest_done", 0.5, 0.0], &"quest_paid": ["ui/quest_paid", 0.5, 0.0],
	&"quest_line": ["ui/quest_line", 1.5, 0.0], &"glyph_gained": ["ui/glyph_gained", 0.5, 0.0], &"lantern_rune": ["ui/glyph_gained", 0.5, 0.0],
	&"threshold_zone": ["ui/threshold_warn", 3.0, 0.0], &"threshold_exit": ["ui/threshold_clear", 3.0, 0.0],
	&"rune_lit": ["ui/rune_lit", 0.1, 0.0], &"kindle_step": ["ui/kindle_step", 0.5, 0.0], &"kindle_banked": ["ui/kindle_bank", 0.5, 0.0],
	&"prologue_done": ["music/sting_discover", 1.0, 0.0],
	# 보스 규칙(g1.3.672, tools/audio/r_bossword.py)
	&"panel_step": ["boss/guard_panel", 0.1, 0.0], &"ring_down": ["boss/guard_ring", 0.3, 0.0], &"load_open": ["boss/lord_open", 0.2, 0.0],
	&"spark_fall": ["boss/ember_fall", 0.3, 0.0], &"spark_take": ["boss/ember_take", 0.2, 0.0], &"spark_gone": ["boss/ember_gone", 0.3, 0.0], &"home_lit": ["boss/ember_home", 0.5, 0.0],
	&"peg_weave": ["boss/kinan_weave", 0.2, 0.0], &"peg_off": ["boss/kinan_off", 0.2, 0.0], &"peg_pull": ["boss/kinan_strain", 0.3, 0.0], &"peg_yank": ["boss/kinan_yank", 0.3, 0.0],
	&"rack_take": ["boss/warden_take", 0.3, 0.0], &"rack_back": ["boss/warden_walk", 0.3, 0.0], &"rack_full": ["boss/warden_put", 0.3, 0.0],
	&"seal_sip": ["boss/hive_sip", 0.5, 0.0], &"seal_torn": ["boss/hive_torn", 0.3, 0.0], &"seal_crack": ["boss/hive_crack", 0.5, 0.0], &"seal_light": ["boss/hive_light", 0.3, 0.0], &"swarm_rows": ["boss/hive_rows", 0.3, 0.0],
	&"altar_warm": ["boss/lamp_warm", 0.3, 0.0], &"crack_open": ["boss/ice_crack", 0.3, 0.0], &"crack_mend": ["boss/ice_mend", 0.3, 0.0],
	&"grave_shut": ["boss/tomb_shut", 0.6, 0.0], &"grave_open": ["boss/tomb_open", 0.6, 0.0], &"grave_bed": ["boss/tomb_rattle", 0.6, 0.0], &"king_shut": ["boss/tomb_king", 0.6, 0.0], &"part_taken": ["boss/carry_take", 0.3, 0.0], &"pipe_choke": ["boss/eater_choke", 0.5, 0.0],
	&"weapon_swap_start": ["hero/weapon_swap", 0.3, 0.0], &"kit_gift": ["hero/weapon_ready", 0.3, 0.0], &"weapon_changed": ["hero/weapon_ready", 0.3, 0.0],
	&"weapon_swap_cut": ["hero/weapon_swap_cut", 0.3, 0.0],
	&"freeze": ["mod/freeze", 0.15, 0.0], &"frost_burst": ["mod/frost_burst", 0.15, 0.0], &"ice_ring": ["mod/ice_ring", 0.3, 0.0],
	&"shatter": ["mod/shatter", 0.12, 0.0], &"melt_burst": ["mod/melt_burst", 0.2, 0.0], &"root_burst": ["mod/root_burst", 0.2, 0.0],
	&"thorn_spread": ["mod/thorn", 0.25, 0.0], &"bind": ["mod/bind", 0.2, 0.0], &"net_spread": ["mod/net", 0.3, 0.0],
	&"mark_burst": ["mod/mark_burst", 0.12, 0.0], &"mark_spread": ["mod/mark_spread", 0.2, 0.0], &"wound_burst": ["mod/wound_burst", 0.15, 0.0],
	&"weaken": ["mod/weaken", 0.4, 0.0], &"ember_refund": ["mod/refund", 0.3, 0.0], &"rune_refund": ["mod/refund", 0.3, 0.0],
	# 직업 장치·모두 깨어남(g1.3.506): 우선 가까운 뜻의 소리를 빌림 — 제 소리는 소리 스레드가 구우면 바꿈
	&"ember_flare": ["device/ember_flare", 0.2, 0.0], &"chase_line": ["device/chase_line", 0.12, 0.0], &"glyph_link": ["device/glyph_link", 0.15, 0.0], &"auto_rush": ["device/auto_rush", 1.0, 0.0],
	&"ember_burst": ["mod/ember_burst", 0.15, 0.0], &"star_pop": ["mod/star_pop", 0.1, 0.0], &"stars_fall": ["mod/stars_fall", 0.3, 0.0],
	&"grenade_chain": ["mod/grenade", 0.12, 0.0], &"trap_chain": ["mod/trap_snap", 0.15, 0.0], &"trap_revive": ["mod/trap_set", 0.3, 0.0],
	&"sweep_mark": ["mod/sweep_mark", 0.3, 0.0], &"petal": ["mod/petal", 0.12, 0.0], &"light_jump": ["mod/light_jump", 0.1, 0.0],
	&"kill_split": ["mod/split", 0.2, 0.0], &"kill_turn": ["mod/turn", 0.2, 0.0], &"skill_link": ["mod/link", 0.25, 0.0],
	&"fire_link": ["mod/fire_link", 0.2, 0.0], &"orbit_on": ["mod/orbit_on", 0.5, 0.0], &"orbit_end": ["mod/orbit_end", 0.5, 0.0],
	&"ring_wave": ["mod/ring_wave", 0.2, 0.0], &"wall_add": ["mod/wall_up", 0.3, 0.0], &"wall_block": ["mod/wall_block", 0.12, 0.0],
	&"proj_seek": ["mod/proj_turn", 0.2, 0.0], &"proj_turn": ["mod/proj_turn", 0.2, 0.0], &"proj_hold": ["mod/proj_hold", 0.4, 0.0],
	&"proj_grind": ["mod/proj_grind", 0.4, 0.0], &"proj_retrace": ["mod/proj_retrace", 0.3, 0.0], &"pulse_set": ["mod/pulse_set", 0.3, 0.0],
	&"wind_stage": ["mod/wind_stage", 0.4, 0.0], &"ghost_drop": ["mod/ghost_drop", 0.3, 0.0], &"ghost_swap": ["mod/ghost_swap", 0.3, 0.0],
	&"ghost_volley": ["mod/ghost_volley", 0.3, 0.0], &"glyph_chain": ["mod/glyph", 0.15, 0.0], &"glyph_hop": ["mod/glyph", 0.15, 0.0],
	&"glyph_jolt": ["mod/glyph", 0.15, 0.0], &"glyph_stack": ["mod/glyph", 0.15, 0.0], &"glyph_array": ["mod/glyph_array", 0.4, 0.0],
	&"letters_write": ["mod/letters_write", 0.3, 0.0], &"sentence_on": ["mod/sentence_on", 0.5, 0.0], &"sentence_grow": ["mod/sentence_grow", 0.15, 0.0],
	&"sentence_end": ["mod/sentence_end", 0.4, 0.0], &"lanterns_up": ["mod/lanterns_up", 0.5, 0.0], &"beam_on": ["mod/beam_on", 0.3, 0.0],
	&"beam_off": ["mod/beam_off", 0.3, 0.0], &"tower_sweep": ["mod/tower_sweep", 0.5, 0.0], &"catch_shots": ["mod/catch", 0.12, 0.0],
	&"unique_proc": ["mod/unique", 0.4, 0.0],
	# 점등사 기술 변화(12-24, GlyphForms) — 있는 소리를 나눠 씀
	&"form_step": ["mod/glyph", 0.12, -3.0], &"form_chain": ["mod/link", 0.4, 0.0], &"form_ray": ["mod/beam_on", 0.2, 0.0],
	&"form_hurl": ["mod/letters_write", 0.3, 0.0], &"form_swallow": ["mod/sentence_grow", 0.3, 0.0], &"form_tri": ["mod/glyph_array", 0.4, 0.0],
	&"tree_burst": ["mod/tree_burst", 0.3, 0.0], &"tree_shock": ["mod/tree_shock", 0.3, 0.0], &"tree_arc": ["mod/tree_shock", 0.3, 0.0],
	&"tree_fire": ["mod/tree_fire", 0.5, 0.0], &"tree_color": ["mod/tree_burst", 0.3, 0.0], &"tree_push": ["mod/tree_push", 0.4, 0.0],
	&"tree_empty": ["mod/tree_burst", 0.4, -2.0], &"tree_feast": ["mod/tree_heal", 0.6, 0.0], &"tree_spree": ["mod/tree_tick", 0.6, 0.0],
	&"tree_cheat": ["mod/tree_tick", 0.6, 0.0], &"tree_free": ["mod/tree_tick", 0.6, 0.0], &"tree_twin": ["mod/tree_tick", 0.6, 0.0],
	&"tree_echo": ["mod/tree_tick", 0.6, 0.0], &"tree_linger": ["mod/tree_tick", 0.6, 0.0], &"tree_dodge_cut": ["mod/tree_cut", 0.4, 0.0],
	&"tree_dodge_storm": ["mod/tree_push", 0.4, 0.0],
	&"tree_wave": ["skill/berserker/neoseol_rock", 0.3, -3.0], &"tree_gale": ["mod/wind_stage", 0.5, 0.0], &"tree_gale_end": ["mod/tree_push", 0.5, -8.0],
	&"bell_warn": ["world/bell_warn", 2.0, 0.0], &"bell_bow": ["world/bell_bow", 3.0, 0.0], &"coffin_open": ["world/coffin_open", 0.4, 0.0],
	&"crypt_quiet": ["world/crypt_quiet", 3.0, 0.0], &"law_beam_warn": ["world/law_warn", 0.6, 0.0], &"law_red_warn": ["world/law_warn", 0.6, 0.0],
	&"law_edict_soon": ["world/law_edict", 2.0, 0.0], &"law_shadow_kept": ["world/law_shadow", 1.0, 0.0],
	&"crack_spread": ["world/crack_spread", 0.4, 0.0], &"rune_break": ["world/rune_break", 0.15, 0.0], &"light_trail": ["world/light_trail", 2.0, 0.0],
	&"edge_fall": ["boss/edge_fall", 1.0, 0.0], &"slab_drop": ["boss/slab_drop", 0.3, 0.0], &"frame_down": ["boss/frame_down", 0.5, 0.0],
	&"cover_hit": ["boss/cover_hit", 0.15, 0.0], &"cover_down": ["boss/cover_down", 0.5, 0.0], &"wax_hard": ["boss/wax_hard", 0.5, 0.0],
	&"lamp_spill": ["boss/lamp_spill", 0.5, 0.0], &"leaf_set": ["boss/leaf_set", 0.5, 0.0], &"arena_done": ["boss/arena_done", 2.0, 0.0],
	&"plan_cut": ["boss/plan_cut", 0.5, 0.0], &"boss_away": ["boss/away", 2.0, 0.0],
	&"foe_signal": ["enemy/foe_signal", 3.0, 0.0], &"beast_dusk": ["enemy/beast_dusk", 10.0, 0.0], &"beast_eyes": ["enemy/beast_eyes", 4.0, 0.0],
	&"beast_gorge": ["enemy/beast_gorge", 2.0, 0.0], &"beast_growl": ["enemy/beast_alpha/vo_idle", 2.0, 0.0],
	&"enemy_rise": ["enemy/rise", 0.2, 0.0], &"thrall_loose": ["interact/cage_break", 0.3, 0.0], &"feud_hit": ["hit/blade_flesh", 0.15, -4.0],
	&"kindle_elite": ["tell/named", 2.0, 0.0], &"fall": ["enemy/collapse", 0.15, 0.0],
	&"watch_called": ["world/watch_horn", 3.0, 0.0], &"watch_warn": ["world/watch_warn", 3.0, 0.0], &"watch_fell": ["world/watch_fell", 0.5, 0.0],
	&"watch_settled": ["world/watch_settled", 3.0, 0.0], &"watch_tangle": ["world/watch_tangle", 1.0, 0.0], &"watch_truce": ["world/watch_truce", 3.0, 0.0],
	&"horde_hush": ["world/horde_hush", 3.0, 0.0], &"lamp_pool": ["hero/lamp_pool", 0.5, 0.0], &"lamp_push": ["hero/lamp_push", 0.4, 0.0],
	&"player_react": ["hero/hurt_blunt", 0.3, -3.0],   # 비틀·넘어짐(규칙은 꺼 둠)
	# 징발군(g1.3.442)·늦게 터지는 살·연쇄 끝 벼락 — g1.3.463부터 제 소리(r_levy.py)
	&"troop_called": ["enemy/troop_called", 2.0, 0.0], &"troop_fall": ["enemy/troop_fall", 2.0, 0.0], &"troop_draw": ["enemy/troop_draw", 0.5, 0.0],
	&"proj_stick": ["proj/stick", 0.1, 0.0], &"end_bolt": ["mod/end_bolt", 0.12, 0.0],
}


func _event_pos(e: Dictionary) -> Variant:
	for key: String in ["pos", "at", "to", "from", "center"]:
		var v: Variant = e.get(key)
		if v is Vector2:
			return v
	for key: String in ["pts", "path"]:
		var a: Variant = e.get(key)
		if a is Array and not (a as Array).is_empty() and (a as Array)[0] is Vector2:
			return (a as Array)[0]
	return null


func _on_table_event(k: StringName, e: Dictionary) -> void:
	var row: Array = EVENT_SND[k]
	if not _ok("ev_" + str(k), float(row[1])):
		return
	var p: Variant = _event_pos(e)
	if p != null:
		play(str(row[0]), _wpos(p, 1.0), float(row[2]))
	else:
		play(str(row[0]), Vector3.INF, float(row[2]))


func on_events(list: Array[Dictionary]) -> void:
	if world == null or bank.is_empty():
		return
	for e in list:
		var k: StringName = e["kind"]
		if EVENT_SND.has(k):
			_on_table_event(k, e)
			continue
		match k:
			&"map_loaded":
				_abyss_still = false
				_e_state.clear()
				_e_step.clear()
				_shot_look.clear()
				_boss_ids.clear()
				_music_override = ""
				_fight_track = ""
				_fight_hot = 0.0
				_stop_skill_loops()
				refresh_place()
				rebuild_emitters()
				if world.map.kind == "dungeon":
					play("music/sting_dungeon")
			&"zone_entered":
				# g1.3.502: 구역 경계를 따라 걸으면 바탕·곡이 0.3초 만에 갔다 왔다 했음(들판 장면 기록) → 1.5초 머문 뒤 바꿈
				_zone_wait = 1.5
			&"boss_phase":
				# 보스 2단계(g1.3.427): 네임드가 아닌 보스는 곡이 더 빠르고 빽빽한 2단계로 넘어감
				var bp := _enemy(int(e.get("id", -1)))
				if bp != null and bp.rank == "boss" and int(e.get("phase", 1)) >= 2 and _music_override.begins_with("boss"):
					_music_override = "boss_p2"
					refresh_place()
				if world.map.theme == "abyss":
					# 대심연엔 「구역 들어섬」 쿵 소리를 내지 않음(고요). 멈춰 서는 곳에 처음 들 때만 낮은 현 한 숨.
					if world.zone_id == "quiet" and not _abyss_still:
						_abyss_still = true
						play("music/sting_abyss_still")
				elif _ok("zone", 4.0):
					play("world/zone_enter")
			&"hit":
				_on_hit(e)
			&"swing":
				_on_swing(e)
			&"skill_strike":
				_on_skill_strike(e)
			&"delayed_strike":
				var sub := str(e.get("sub", ""))
				if _sid(str(e.get("key", ""))) == "sareum":
					play("skill/berserker/ult_blast", _wpos(e.get("center", e.get("pos"))))
				elif sub == "burst" or str(e.get("src", "")) == "auto":
					play("auto/burst", _wpos(e.get("center", e.get("pos"))))
			&"auto_afterimage":
				later(float(e.get("delay", 0.15)) * 0.5, func() -> void: play("auto/afterimage", _wpos(e["pos"])))
			&"auto_wave":
				play("auto/hunter/seek_arrow" if _cls() == "hunter" else "auto/wave", _wpos(e["pos"]))
			&"auto_chain":
				play("auto/hunter/chain_bolt", _wpos(e.get("pos", world.player.pos)))
			&"auto_dash_mark":
				play("auto/mage/frost_glyph" if _cls() == "mage" else "auto/hunter/trap_set", _wpos(e.get("pos", world.player.pos)))
			&"proj_fire":
				_on_proj_fire(e)
			&"proj_end":
				var st := str(e.get("style", ""))
				if bool(e.get("caught", false)):
					play("skill/berserker/paengi_catch", _wpos(world.player.pos, 1.2))
				if st.begins_with("arrow") and _ok("arrow_end", 0.12):
					play("proj/arrow_ground", _wpos(e["pos"], 0.2), -4.0)
			&"proj_bounce":
				play("skill/hunter/mulsujebi_skip", _wpos(e["pos"], 1.0), 0.0, 1.0 + 0.07 * float(e.get("n", 0)))
			&"proj_hit":
				if str(e.get("style", "")) == "arrow_seek" and _ok("seek_dive", 0.05):
					play("skill/hunter/jachwi_dive", _wpos(e["pos"], 1.0))
			&"strings_pluck":   # 하늘을 매는 시위(빌린 소리)
				if _ok("pluck", 0.1):
					play("skill/hunter/q_fan", _wpos(e["pos"], 1.0), -3.0, 1.25)
			&"strings_snap":
				play("skill/hunter/deot_snap", _wpos(e["pos"], 1.0), 2.0)
			&"star_mark":   # 샛별 터짐
				var sp: Vector2 = e["pos"]
				later(float(e.get("delay", 0.15)), func() -> void: play("proj/bolt_burst", _wpos(sp, 1.0), 2.0))
			&"sky_wave":   # 멸망의 화살비 물결
				var wp: Vector2 = e["pos"]
				later(float(e.get("delay", 1.0)), func() -> void: play("skill/hunter/sonagi_shot", _wpos(wp, 1.0), 2.0, 0.8))
			&"sky_pillars":
				var stp := float(e.get("step", 0.1))
				var spots: Array = e.get("spots", [])
				for j in spots.size():
					var pt: Vector2 = spots[j]
					later(stp * j, func() -> void: play("skill/hunter/w_flare_land", _wpos(pt, 0.4)))
			&"trap_snap":
				play("skill/hunter/deot_snap", _wpos(e["pos"], 0.4))
			&"proj_burst":
				play("proj/bolt_burst", _wpos(e["pos"]), 2.0 if str(e.get("style", "")) == "bolt_big" else 0.0)
			&"zone_add":
				_on_zone_add(e)
			&"zone_end":
				_on_zone_end(e)
			&"zone_tick":
				if _zone_kind(int(e["id"])) == "glyph" and int(e.get("hits", 0)) > 0 and _ok("ztick%d" % int(e["id"]), 0.8):
					play("hit/rune_flesh", _wpos(e["pos"]), -4.0)
			&"glyph_read":
				play("rune/glyph_read", _wpos(e["pos"]))
				var g := str(e.get("glyph", ""))
				if g == "frost":
					play("skill/mage/q_frost_burst", _wpos(e["pos"]))
				elif g == "ember":
					play("skill/mage/w_ember_burst", _wpos(e["pos"]))
			&"mark_set":
				play("skill/hunter/mark_set", _wpos(e["pos"]))
			&"mark_hop":
				play("skill/hunter/mark_hop", _wpos(e.get("pos", world.player.pos)))
			&"mark_clear":
				play("skill/hunter/mark_clear")
			&"player_hurt":
				_on_player_hurt(e)
			&"pro_cue":
				_on_pro_cue(e)
			&"player_down":
				_stop_skill_loops()
				play("hero/down")
				play(vo("vo_down"))
				_duck_music(4.0)
				play("music/sting_death")
			&"player_revived":
				play("hero/revive")
				later(0.3, func() -> void: play(vo("vo_revive")))
			&"level_up":
				play("ui/level_up")
			&"enemy_died":
				_on_enemy_died(e)
			&"foe_cue" when str(e["cue"]) == "jeer":   # 둘레에서 지켜보는 무리가 하나씩 으르렁댄다(g1.3.913)
				var gr := _enemy(int(e["id"]))
				if gr != null:
					play("enemy/%s/vo_idle" % voice_kind(gr.kind), _wpos(gr.pos, gr.height * 0.8), -4.0)
			&"enemy_strike":
				var en := _enemy(int(e["id"]))
				if en != null and en.rank != "boss":
					play("enemy/%s/attack" % voice_kind(en.kind), _wpos(en.pos))
			&"enemy_tele":
				var o: Dictionary = e.get("o", {})
				var shp := str(o.get("shape", "circle"))
				var at := _wpos(o.get("center", o.get("from", Vector2.ZERO)), 0.2)
				if _ok("tele", 0.25):
					play("tell/charge" if shp == "line" or shp == "path" else "tell/ground", at)
				reach_tele(int(e.get("id", -1)), o)
			&"enemy_tele_cancel":
				# 예고가 취소됨(맞아서 끊기거나 죽음): 룬 음을 조용히 거둠 — 「끊김 딸깍」은 내지 않음(피하라는 신호가 아니므로)
				var rk := "rt%d" % int(e.get("id", -1))
				if _loops.has(rk):
					loop_stop(rk, 0.1)
			&"boss_move":
				var en2 := _enemy(int(e["id"]))
				var mv := str(e.get("move", ""))
				if en2 != null:
					play("boss/move_" + mv, _wpos(en2.pos))
					if _ok("bossvo", 1.2):
						play("enemy/%s/vo_attack" % voice_kind(en2.kind), _wpos(en2.pos, 2.0), 3.0, 0.85)
			&"interact_start":
				_on_interact_start(e)
			&"interact_hit":
				var wh := str(e.get("what", ""))
				play("interact/cage_hit" if wh in ["cage", "post"] else "interact/rubble_hit", _wpos(e["pos"], 0.5))
			&"interact_done":
				loop_stop("use", 0.15)
				var wd := str(e.get("what", ""))
				var at_d := _wpos(e.get("pos", world.player.pos), 0.6)
				if str(e.get("sound", "")) != "":
					play(str(e["sound"]), at_d)
					wd = "own"
				match wd:
					"own":
						pass
					"remains":
						play("interact/remains_done", at_d)
					"cover":
						play("hero/cloth", at_d, 4.0)
					"stele":
						play("interact/stele_done", at_d)
					"altar":
						play("interact/altar_done")
					"window":
						play("world/abyss_window_off", at_d)
					_:
						play("interact/cache_done", at_d)
			&"interact_broken":
				loop_stop("use", 0.15)
				play("interact/cage_break" if str(e.get("what", "")) in ["cage", "post"] else "interact/rubble_break", _wpos(e["pos"], 0.4))
			&"interact_cancel":
				loop_stop("use", 0.15)
				play("interact/cancel")
			&"interact_guarded":
				play("interact/guarded")
			&"interact_none":
				pass
			&"npc_talk":
				if str(e.get("who", "")) == "vault":
					play("camp/stash", _wpos(e.get("pos", world.player.pos), 1.0))
				else:
					play("world/npc_greet", _wpos(e.get("pos", world.player.pos), 1.6))
				play_ui("ui/window_open")
			&"npc_talk_end":
				play_ui("ui/window_close")
			&"embers_offered":
				play("camp/ember_offer", _wpos(world.player.pos, 1.0))
				if bool(e.get("up", false)):
					later(0.5, func() -> void: play("camp/light_up"))
					_duck_music(4.0)
			&"oath_set":
				play("camp/oath_on" if bool(e.get("on", false)) else "camp/oath_off")
			&"bought":
				play("camp/buy")
			&"shards_gained":
				if _ok("shards", 0.2):
					play("loot/shards")
			&"rune_gained":
				play("world/rune_gained")
				_duck_music(3.5)
			&"enemy_blink":
				play("enemy/blink", _wpos(e["from"], 1.0))
				later(0.12, func() -> void: play("enemy/blink", _wpos(e["to"], 1.0), -4.0))
			&"enemy_summoned":
				if not e.get("runs", false) and _ok("summon", 0.2):
					play("enemy/summon", _wpos(e["pos"], 0.2))
			&"shot_fired":
				var sk := _enemy(int(e.get("from", -1)))
				var look: String = SHOT_LOOK.get(sk.kind, "orb") if sk != null else "orb"
				_shot_look[int(e.get("id", -1))] = look
				if _ok("shot_" + look, 0.08):
					play("enemy/shot/%s_fire" % look, _wpos(e["pos"], 1.2))
			&"shot_end":
				var look2: String = _shot_look.get(int(e.get("id", -1)), "orb")
				_shot_look.erase(int(e.get("id", -1)))
				if str(e.get("why", "")) != "fade" and _ok("shotend", 0.06):
					play("enemy/shot/%s_end" % look2, _wpos(e["pos"], 0.6), -3.0)
			&"enemy_blast":
				var bk := _enemy(int(e.get("id", -1)))
				var bmat: String = MATERIAL.get(bk.kind, "") if bk != null else ""
				var bid: String = BLAST.get(bk.kind if bk != null else "", "enemy/blast_crystal" if bmat == "crystal" else "enemy/blast_machine")
				play(bid, _wpos(e["pos"], 0.4))
			&"loot_drop":
				var g := clampi(int(e.get("grade", 0)), 0, LOOT_DROP.size() - 1)
				if g >= 2 or _ok("ldrop", 0.1):
					later(0.12, func() -> void: play(LOOT_DROP[g], _wpos(e["pos"], 0.2)))
			&"loot_pick":
				if _ok("lpick", 0.06):
					play("loot/pickup", _wpos(e["pos"], 0.3))
			&"bag_full":
				if _ok("bagfull", 0.8):
					play("loot/bag_full")
			&"forged":
				play("loot/shards" if str(e.get("what", "")) == "salvage" else "camp/forge")
			&"stash_changed":
				play("camp/stash")
			&"door_opened":
				play("world/stone_door", _wpos(e.get("pos", world.player.pos), 1.0))
			&"locked", &"gear_denied":
				if _ok("locked", 0.8):
					play("world/locked")
			# ---- g1.3.196: 장비 손보기(PR #12) ----
			&"crafted":
				_on_crafted(e)
			&"sold":
				play("camp/sell")
			&"vault_changed":
				play("camp/stash")
			&"gear_locked":
				play("ui/lock")
			&"bag_sorted":
				play("ui/bag_sort")
			# ---- 거점(PR #18) ----
			&"settle_entered":
				play("world/settle_enter")
				later(1.2, func() -> void: play("hero/breath_refill"))   # 거점의 큰 불에서 숨등이 다시 참
				if bool(e.get("first", false)):
					later(0.6, func() -> void: play("music/sting_discover"))
			&"home_set":
				play("world/home_set")
			&"vigil_started":
				play("world/vigil_start")
			&"vigil_done":
				play("world/vigil_done")
			&"vigil_failed":
				play("world/vigil_fail")
			&"place_solved":
				play("world/place_solved")
			&"mark_added":
				if _ok("mark", 0.5):
					play("ui/map_mark")
			# ---- 수도원 무리 막기(PR #15) ----
			&"watch_horn":
				play("world/watch_horn")
			&"troop_horn":   # 조장의 나팔: 담의 나팔보다 짧고 높다. 끊기면 소리도 끊긴다
				later(0.35, func() -> void:
					var bl := _enemy(int(e["id"]))
					if bl != null and bl.duty == "horn":
						play("world/watch_horn", _wpos(e["pos"], 1.6), -7.0, 1.45))
			&"troop_horn_cut":
				play("enemy/blast_machine", _wpos(e["pos"], 1.4), -12.0, 1.6)
			&"troop_form":
				play("world/stone_door", _wpos(e["pos"], 0.5), -8.0, 1.7)
			&"troop_raised":
				play("enemy/rise", _wpos(e["pos"], 0.3))
			&"player_snared":
				play("hero/pulled", Vector3.INF, -6.0)
			&"law_knock":
				play("boss/move_death_bell", _wpos(e["pos"], 1.2), -12.0, 0.6)
			&"law_burst":
				play("world/stone_door", _wpos(e["pos"], 0.6), -2.0, 1.2)
				play("enemy/rise", _wpos(e["pos"], 0.3))
			&"law_edict":
				if e["duty"]:
					play("boss/move_death_bell", Vector3.INF, -10.0, 1.9)
			&"law_beam":
				if _ok("lawbeam", 0.1):
					play("enemy/blast_machine", _wpos(e["pos"], 0.6), -4.0, 1.3)
			&"law_pour", &"law_red":
				play("enemy/blast_crystal", _wpos(e["pos"], 1.0), 0.0, 0.8)
			&"bell_big":
				play("boss/move_death_bell")
			&"bell_small":
				play("boss/move_death_bell", _wpos(e["pos"], 1.4), -9.0 if e["auto"] else -4.0, 1.7)
			&"horde_start":
				play("world/horde_start")
			&"horde_wave":
				play("world/horde_wave")
			&"horde_rise":
				if _ok("hrise", 0.12):
					play("enemy/rise", _wpos(e.get("pos", world.player.pos), 0.3))
			&"horde_done":
				play("world/horde_done")
			&"horde_lost":
				play("world/horde_lost")
			&"boss_strike":
				var o2: Dictionary = e.get("o", {})
				var land := reach_land_id(o2)
				if land != "":
					if bool(e.get("landed", true)) and _ok("bland" + land, 0.08):
						play(land, _wpos(o2.get("center", Vector2.ZERO), 0.2))
				elif _ok("bstrike", 0.15):
					play("boss/strike_land", _wpos(o2.get("center", Vector2.ZERO), 0.2))
			# --- 보스 일곱의 그 싸움에만 있는 규칙(BossRules, g1.3.314): 소리가 규칙을 알려 준다
			&"rift_voice":
				# 균열의 어미: 바닥 밑 한쪽에서 사람 목소리 — 어미는 이 소리가 나지 않은 쪽에서 솟는다(방향이 또렷해야 함)
				play("boss/rule_rift_voice", _wpos(e.get("pos", Vector2.ZERO), 0.3))
			&"load_count":
				play("boss/lord_count", _wpos(e.get("pos", Vector2.ZERO), 1.4))
			&"load_push":
				play("boss/lord_push", _wpos(e.get("pos", Vector2.ZERO), 0.6))
			&"pipe_bite":
				play("boss/eater_drink", _wpos(e.get("pos", Vector2.ZERO), 1.6))
			&"pipe_set":
				play("boss/eater_pipe_on" if bool(e["on"]) else "boss/eater_pipe_off", _wpos(e.get("pos", Vector2.ZERO), 2.0))
			&"altar_lamp":
				if str(e["why"]) != "gulp":   # 삼켜지는 등은 bait_fed가 소리 낸다
					play("boss/priest_lamp_on" if bool(e["on"]) else "boss/priest_lamp_off", _wpos(e.get("pos", Vector2.ZERO), 2.0))
			&"bait_fed":
				play("boss/gulper_swallow", _wpos(e.get("pos", Vector2.ZERO), 2.4))
			&"bait_choke":
				play("boss/gulper_choke", _wpos(e.get("pos", Vector2.ZERO), 2.0))
			&"relay_lit":
				play("boss/rule_relay_lit", _wpos(e.get("pos", Vector2.ZERO), 3.0))
			&"relay_bell":
				# 드랄의 교대 나팔(종 아님). 그 순간 룬에 서 있었으면 문짝을 내려놓는다
				play("boss/rule_relay_bell")
				if bool(e.get("took", false)):
					var eb := _enemy(int(e.get("id", -1)))
					if eb != null:
						var at_b := _wpos(eb.pos, 0.2)
						later(0.45, func() -> void: play("boss/rule_relay_took", at_b))
			&"vein_down":
				var vp := _wpos(e.get("pos", Vector2.ZERO), 0.5)
				if str(e.get("who", "")) == "root_mother":
					play("boss/rule_root_break", vp)
				elif str(e.get("why", "")) == "crash":
					play("boss/rule_vein_crash", vp)
				else:
					later(0.12, func() -> void: play("boss/rule_vein_eat", vp))
			&"vein_hit":
				play("boss/rule_root_hit", _wpos(e.get("pos", Vector2.ZERO), 0.8))
			&"cub_cry":
				play("boss/rule_cub_cry", _wpos(e.get("pos", Vector2.ZERO), 0.4))
			&"boss_shell":
				var es := _enemy(int(e.get("id", -1)))
				if es != null:
					var grow := int(e.get("n", 0)) > int(e.get("was", 0))
					play("boss/rule_shell_up" if grow else "boss/rule_shell_off", _wpos(es.pos, 1.0))
			&"lamp_set":
				var why := str(e.get("why", ""))
				if why == "snuff":
					play("boss/rule_lamp_snuff", _wpos(e.get("pos", Vector2.ZERO), 1.6))
				elif why == "relight":
					play("boss/rule_lamp_relight", _wpos(e.get("pos", Vector2.ZERO), 1.6))
			&"pool_set":
				if not bool(e["on"]):
					play("boss/carry_set", _wpos(e["pos"], 0.4))
				elif _ok("poolset", 0.5):   # 넷이 한꺼번에 차도 한 번만
					play("boss/carry_flow", _wpos(e["pos"], 0.4))
			&"lamp_warm":
				if float(e.get("k", 0.0)) > 0.0 and _ok("lampwarm", 0.5):
					play("boss/rule_lamp_warm", _wpos(e.get("pos", Vector2.ZERO), 1.4))
			&"light_gain":
				# 숨등(숨등 스레드): 쓰러뜨린 적의 빛이 날아와 몸에 닿을 때 담기는 소리
				var big := str(e.get("rank", "")) != ""
				later(BREATH_FLY, func() -> void:
					if big:
						play("hero/breath_take_big")
					elif _ok("btake", 0.07):
						play("hero/breath_take"))
			&"boss_groggy":
				play("boss/groggy", _wpos(e["pos"]))
			&"enemy_bark":
				_on_bark(e)
			&"lamp_lit":
				if not bool(e.get("quiet", false)):
					play("world/lamp_lit", _wpos(world.player.pos, 1.5))
					later(0.6, func() -> void: play("hero/breath_refill"))
			&"record_read":
				play("world/record_read")
				later(0.4, func() -> void: play("music/sting_discover"))
			&"hold_progress":
				play("world/hold_progress")
			&"hold_freed":
				play("world/hold_freed")
				_duck_music(5.0)
			&"hold_locked":
				if _ok("hold_locked", 3.0):
					play("world/hold_locked")
			&"taint_warn":
				play("world/taint_warn")
				loop_start("taint", "amb/bed/taint")
			&"taint_full":
				play("world/taint_full")
			&"taint_hurt":
				play("world/taint_hurt")
			&"taint_clear":
				loop_stop("taint", 2.0)
				play("world/taint_clear")
			&"recall_started":
				loop_start("recall", "world/recall_cast")
			&"recall_cancelled":
				loop_stop("recall")
				play("world/recall_cancel")
			&"recall_done":
				loop_stop("recall", 0.1)
				play("world/recall_arrive")
			&"portal_used":
				loop_stop("recall", 0.1)
				play("world/gate_enter")
			&"recall_denied":
				if _ok("denied", 0.5):
					play("world/denied")
			&"exit_used":
				play("world/exit_use")
			&"pack_respawned":
				if _ok("pack", 6.0):
					play("world/pack_wake", _wpos(e["at"]))
			&"class_changed":
				_p_class = ""
				_stop_skill_loops()


## 주인공이 무엇에 맞았나(g1.3.428): 근접 = 때린 적의 몸(짐승·감염자 발톱 / 사람 날붙이 / 거구·기계 둔기 / 결정),
## 탄 = 살, 터짐·장판 = 휩쓸림. 모르면 예전 둔탁한 타격.
const HURT_BY_BODY := {"beast": "claw", "husk": "claw", "fly": "claw", "flesh": "blade", "armor": "blade",
	"big": "blunt", "machine": "blunt", "crystal": "crystal"}


func hurt_kind_id(e: Dictionary) -> String:
	var how := str(e.get("how", ""))
	if how == "shot":
		return "hero/hurt_pierce"
	if how == "blast" or how == "area":
		return "hero/hurt_blast"
	if how == "melee":
		var en := _enemy(int(e.get("id", -1)))
		if en != null:
			var hk := str(HURT_BY_BODY.get(str(FOE_BODY.get(en.kind, "")), ""))
			if hk != "" and has_sound("hero/hurt_" + hk):
				return "hero/hurt_" + hk
	return "hero/hurt_body"


## 무기 → 맞히는 소리 결(g1.3.428): 대검 = blade, 검과 방패 = sword, 도끼 둘 = axe, 장궁 = arrow, 쇠뇌 둘 = bolt, 점등사 = rune.
const WEAPON_HIT := {"greatsword": "blade", "sns": "sword", "greataxe": "axe", "dual_axe": "axe",
	"bow": "arrow", "dual_crossbow": "bolt", "heavy_crossbow": "bolt"}


func hit_kind() -> String:
	var c := _cls()
	if c == "mage":
		return "rune"
	var w := str(world.player.weapon) if world != null and world.player != null else ""
	return str(WEAPON_HIT.get(w, "blade" if c == "berserker" else "arrow"))


## 평타·스킬·자동 칸이 적에게 닿음: 직업 무기 결 × 적 몸 재질 + 적 아픔 소리.
func _on_hit(e: Dictionary) -> void:
	var en := _enemy(int(e["id"]))
	var mat: String = MATERIAL.get(en.kind, "flesh") if en != null else "flesh"
	var at := _wpos(e["pos"], 1.0)
	var crit := bool(e.get("crit", false))
	var src := str(e.get("src", ""))
	if src == "auto":
		if _ok("autohit", 0.07):
			play("auto/blade_hit", at, -2.0)
	else:
		var weapon := hit_kind()
		var id := "hit/%s_%s" % [weapon, mat]
		if crit and has_sound(id + "_crit"):
			id += "_crit"
		if _ok("hit", 0.035):
			play(id, at, 2.0 if crit else 0.0)
	# g1.3.502: 보스 장면 40초에 보스 아픈 목소리가 58번(맞을 때마다) — 사람 귀엔 녹음 되풀이로 들림 →
	# 한 적마다 쉬는 때를 몸집에 따라(보통 0.9초·정예 1.4초·보스 2.4초), 맞을 때마다가 아니라 셋에 둘꼴로만.
	var rest := 2.4 if en != null and (en.rank == "boss" or en.rank == "named") else (1.4 if en != null and en.rank == "elite" else 0.9)
	if en != null and not bool(e.get("died", false)) and (crit or _rng.randf() < 0.65) and _ok("ehurt%d" % en.id, rest) and _ok("ehurt", 0.2):
		play("enemy/%s/vo_hurt" % voice_kind(en.kind) if en.kind != "dummy" else "enemy/dummy/creak", _wpos(en.pos, 1.6), -2.0)


func _on_swing(e: Dictionary) -> void:
	var c := _cls()
	var hits: Array = world.player.combo_hits
	if c == "berserker" and int(e["combo"]) >= hits.size() - 1:
		play("hero/berserker/slam3", _wpos(world.player.pos + (e["dir"] as Vector2) * 1.6, 0.1))


## 기술 판정 소리 — 칸 키가 아니라 그 칸에 끼운 기술 id로 고른다(g1.3.193: 스킬 창에서 칸마다 기술을 바꿔 끼움).
func _on_skill_strike(e: Dictionary) -> void:
	var sid := _sid(str(e.get("key", "")))
	var i := int(e.get("i", 0))
	var at := _wpos(e.get("center", e.get("pos")), 0.5)
	if str(e.get("shape", "")) == "stroke":
		play("rune/glyph_stroke", at)
		return
	match sid:
		"salbyeol":
			play("skill/berserker/r_slam", at)
		"jat":
			if i > 0 or _now > _guard_until - 0.2:
				play("skill/berserker/e_counter", at)
		"sareum":
			if i == 0:
				play("skill/berserker/ult_strike", at)
		"gareum":
			if bool(e.get("reset", false)):
				later(0.2, func() -> void: play("skill/berserker/w_reset"))
		"neoseol":
			play("skill/berserker/neoseol_rock", at, 0.0, 1.0 + 0.05 * float(i))
		"chidaleum":
			if i >= 1:
				play("skill/berserker/chidaleum_rise", at)
		"me":
			play("skill/berserker/me_slam", at)
		"dorikkae":
			if i < 4:
				play("skill/berserker/dorikkae_chop", at, 0.0, 1.0 + 0.03 * float(i))
			else:
				play("skill/berserker/dorikkae_sweep", at)
		# g1.3.289 대검 전직 기술 넷 — 소리는 있는 것을 빌려 씀(소리 작업 멈춤 동안, 연출 전)
		"hwatotbul":
			if i == 0:
				play("skill/berserker/me_slam", at)
			elif i == 2:
				play("skill/berserker/neoseol_rock", at, 0.0, 1.15)
		"deulbul":
			if i == 0:
				play("skill/berserker/dorikkae_sweep", at)
			else:
				play("skill/berserker/kalbaram_big", at)
		"hankal":
			play("skill/berserker/w_sweep" if i == 0 else "skill/berserker/me_slam", at)
		"gareuma":
			play("skill/berserker/kalbaram_big", at, 0.0, 0.85 if i == 0 else 0.7)


func _on_proj_fire(e: Dictionary) -> void:
	var st := str(e.get("style", ""))
	var at := _wpos(e["pos"], 1.3)
	var skey := str(e.get("skey", ""))
	var sid := _sid(skey)
	var fly := at + Vector3((e["dir"] as Vector2).x, 0, (e["dir"] as Vector2).y) * 4.0
	match st:
		"arrow", "arrow_heavy":
			if sid == "bitsal":
				if _ok("hq", 0.2):
					play("skill/hunter/q_fan", at)
			elif sid == "sonagi":   # 연사 마지막 한 대(깊게 당겨 꿰뚫음)
				play("hero/hunter/shot_pierce", at, 1.0)
			elif sid == "matbaram":
				pass
			elif skey == "" or skey == "combo":
				if _ok("shot", 0.06):
					play("hero/hunter/shot", at)
					if _rng.randf() < 0.35 and _ok("vo_atk", 0.8):
						play(vo("vo_attack", "hunter"))
			if _ok("afly", 0.05):
				play("proj/arrow_fly", fly, -2.0)
		"arrow_pierce":
			if sid == "sal":
				play("skill/hunter/r_release", at)
			else:
				play("hero/hunter/shot_pierce", at)
		"arrow_spear":   # 질풍 연사 여덟째(창만 한 빛, g1.3.294) — 깊게 당겨 꿰뚫는 소리를 빌려 씀
			play("hero/hunter/shot_pierce", at, 1.0)
			if _ok("afly", 0.05):
				play("proj/arrow_fly", fly, -2.0)
		"arrow_rapid":
			play("skill/hunter/sonagi_shot", at)
			if _ok("afly", 0.09):
				play("proj/arrow_fly", fly, -4.0)
		"arrow_whirl":
			play("skill/hunter/dolgae_release", at)
		"arrow_skip":
			play("skill/hunter/mulsujebi_shot", at)
		"arrow_hawk":
			play("skill/hunter/maenun_loose", at)
		"arrow_seek":
			if _ok("seek_up", 0.06):
				play("skill/hunter/jachwi_launch", at)
		"spin_blade":
			play("skill/berserker/paengi_throw", at)
		"crescent", "crescent_r":
			play("skill/berserker/kalbaram_wave", at)
		"crescent_big":
			play("skill/berserker/kalbaram_big", at)
		"feather":
			play("auto/hunter/seek_arrow", at)
		"bolt", "bolt_big":
			if _ok("bolt", 0.05):
				play("hero/mage/bolt_cast", at, 2.0 if st == "bolt_big" else 0.0)
				play("proj/bolt_fly", at + Vector3((e["dir"] as Vector2).x, 0, (e["dir"] as Vector2).y) * 3.0)
				if _rng.randf() < 0.3 and _ok("vo_atk", 0.8):
					play(vo("vo_attack", "mage"))
		"book":
			play("auto/mage/book_bolt", at)
		"lantern":
			play("auto/mage/spark_jump", at)
		"glyph_garum":
			play("rune/glyph_fly", at)
		_:
			if _ok("proj", 0.08):
				play("proj/arrow_fly", at)


## 칸 키(skill_q…ult) → 지금 그 칸에 끼운 기술 id("" = 칸 아님·평타).
func _sid(key: String) -> String:
	if key == "" or world == null or world.player == null:
		return ""
	return str((world.player.skills.get(StringName(key), {}) as Dictionary).get("id", ""))


## 소식 dict의 "kind"는 소식 이름으로 덮인다(SimEvents.push) → 땅 효과 종류는 규칙 세계 목록에서 찾는다.
func _zone_kind(id: int) -> String:
	if _zone_kinds.has(id):
		return str(_zone_kinds[id])
	if world != null and world.combat != null:
		for z: Dictionary in world.combat.zones:
			if int(z["id"]) == id:
				_zone_kinds[id] = str(z["kind"])
				return str(z["kind"])
	return ""


## 손으로 하는 상호작용: 시작 소리 + 하는 동안 되풀이(끝·끊김·움직이면 멈춤).
## 장비 손보기(PR #12 World.craft_*): what별 소리. 빛 붓기가 룬 깨우기 단(+5·+10·+15)에 닿으면 깨우기 소리.
func _on_crafted(e: Dictionary) -> void:
	match str(e.get("what", "")):
		"salvage":
			play("loot/shards")
		"pour":
			var lit := int(e.get("lit", 0))
			if lit > 0 and lit % 5 == 0:
				play("craft/awaken")
			else:
				play("craft/pour", Vector3.INF, 0.0, 1.0 + 0.02 * lit)
		"fuse":
			play("craft/fuse")
		"reread":
			play("craft/reread")
		"reread_pick":
			play("craft/pick")
		_:
			play("camp/forge")


func _on_interact_start(e: Dictionary) -> void:
	var at := _wpos(world.player.pos, 0.6)
	match str(e.get("what", "")):
		"remains":
			play("interact/remains_start", at)
			loop_start("use", "interact/rummage_loop", at, -2.0)
		"cover":
			play("interact/remains_start", at)
		"stele":
			play("interact/stele_start", at)
			loop_start("use", "interact/rub_loop", at)
		"altar":
			play("interact/altar_start", at)
			loop_start("use", "interact/hum_loop", at)
		"rubble", "cage":
			loop_start("use", "interact/strain_loop", at)
		_:
			play("interact/cache_start", at)
			loop_start("use", "interact/rummage_loop", at)


func _on_zone_add(e: Dictionary) -> void:
	var kd := _zone_kind(int(e["id"]))
	var at := _wpos(e["pos"], 0.3)
	var zid := "zone%d" % int(e["id"])
	match kd:
		"trap":
			play("skill/hunter/deot_plant", at)
		"flare":
			play("skill/hunter/w_flare_land", at)
			loop_start(zid, "skill/hunter/w_flare_loop", at)
		"rain", "light_rain", "storm_rain":
			loop_start(zid, "skill/hunter/ult_rain_loop", at)
		"sky_gate":
			play("skill/hunter/w_flare_land", at)
		"lantern":
			loop_start(zid, "skill/mage/e_lamp_loop", at)
		"glyph":
			if str(e.get("glyph", "")) == "ember":
				loop_start(zid, "skill/mage/w_ember_burn_loop", at)
				later(4.0, func() -> void: loop_stop(zid, 0.8))
		"fire":
			if float(e.get("r", 0.0)) >= 4.0:
				play("skill/mage/ult_impact", at)
				loop_start(zid, "skill/mage/ult_burn_loop", at)
			elif _ok("trail", 0.3):
				play("skill/berserker/q_trail", at)


func _on_zone_end(e: Dictionary) -> void:
	var zid := "zone%d" % int(e["id"])
	var kd := _zone_kind(int(e["id"]))
	_zone_kinds.erase(int(e["id"]))
	if kd == "lantern" and _loops.has(zid):
		play("skill/mage/e_lamp_end", (_loops[zid] as Node3D).global_position if _loops[zid] is Node3D else Vector3.INF)
	loop_stop(zid, 0.6)


func _on_player_hurt(e: Dictionary) -> void:
	var c := _cls()
	if world.player.act == Player.Act.SKILL and _sid(str(world.player.skill_key)) == "jat":
		play("skill/berserker/e_block", _wpos(world.player.pos, 1.2))
		return
	if world.player.ward > 0.0 and c == "mage":
		return   # 등불막이 받음 — 훑기에서 소리
	if _ok("hurt_body", 0.12):
		play(hurt_kind_id(e))
	var big := float(e.get("dmg", 0.0)) >= world.player.hp_max * 0.15
	if _ok("vo_hurt", 0.55 if not big else 0.3):
		play(vo("vo_hurt_big" if big else "vo_hurt", c))


func _on_enemy_died(e: Dictionary) -> void:
	var en := _enemy(int(e["id"]))
	var kind := en.kind if en != null else "husk"   # 소식의 "kind"는 소식 이름(enemy_died)
	var at := _wpos(e["pos"], 1.0)
	if en != null and en.loose:   # 죽은 것이 아니라 사슬이 끊겼다
		if _ok("loose", 0.12):
			play("interact/cage_break", at)
		return
	var mat: String = MATERIAL.get(kind, "flesh")
	if kind != "dummy" and _ok("edie", 0.08):
		play("enemy/%s/vo_death" % voice_kind(kind), _wpos(e["pos"], 1.4))
	var death := "death/ash"
	if mat == "crystal":
		death = "death/crystal" if kind != "rift_beast" else "death/shadow"
	if mat in ["husk", "crystal"] and _ok("death_fx", 0.06):
		later(0.15, func() -> void: play(death, at))
	if _ok("collapse", 0.1):
		var fall := "enemy/fall_%s" % str(FOE_BODY.get(kind, ""))
		if not has_sound(fall):
			fall = "enemy/collapse"
		later(0.35 if kind != "carrion_crow" else 0.05, func() -> void: play(fall, _wpos(e["pos"], 0.2)))
		if BIG.has(kind):
			later(0.45, func() -> void: play("enemy/fall_heavy", _wpos(e["pos"], 0.1)))
	if _ok("shard", 0.05):
		later(0.55, func() -> void: play("death/rune_shard"))
	if _boss_ids.has(int(e["id"])):
		_boss_ids.erase(int(e["id"]))
		if _boss_ids.is_empty():
			_music_override = ""
			_duck_music(5.0)
			play("music/sting_victory")
			later(1.0, refresh_place)


func _on_bark(e: Dictionary) -> void:
	var when := str(e.get("when", ""))
	var en := _enemy(int(e["id"]))
	if when == "spot" and en != null and (en.rank == "boss" or en.rank == "named"):
		if _boss_ids.is_empty():
			play("tell/named")
			play("boss/appear")
			_music_override = boss_track(en, world.map.theme if world.map != null else "")
			refresh_place()
		_boss_ids[en.id] = true


func _on_class_chosen(cid: String) -> void:
	var i := ["berserker", "hunter", "mage"].find(cid)
	play("ui/class_confirm" if i >= 0 else "ui/confirm")
	_music_override = ""
	later(0.6, refresh_place)


func _duck_music(sec: float) -> void:
	var mi := AudioServer.get_bus_index("Music")
	var base := bus_db("Music")
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(mi, v), base, base - 12.0, 0.3)
	tw.tween_interval(maxf(0.1, sec - 1.8))
	tw.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(mi, v), base - 12.0, base, 1.5)


func _stop_skill_loops() -> void:
	for k: String in _loops.keys():
		if k != "taint":
			loop_stop(k, 0.2)


# ------------------------------------------------------------------ 매 프레임: 상태 훑기

## 적 룬 예고 한 틱: 준비에 들어서면 어긋난 음 시작, 몸 방향이 굳는 순간(= 피할 때) 또는 준비가 끊기면(비틀 등) 끊음.
## 적 장판 스레드 g1.3.225 ReachFx의 닿는 길: 하늘(sky)·땅속(under)·늦게 터짐(fuse)·밀려오는 벽(wall).
## 예고(enemy_tele) 때 시작 소리, 박힐 때(boss_strike)는 reach_land_id. 화면을 안 봐도 「위에서 온다 / 밑에서 온다」가 들리게.
func reach_tele(eid: int, o: Dictionary) -> void:
	var at := _wpos(o.get("center", o.get("from", Vector2.ZERO)), 0.2)
	var delay := float(o.get("delay", 1.0))
	if o.has("sky"):
		var sky: Dictionary = o["sky"] if o["sky"] is Dictionary else {}
		var what := str(SKY_WHAT.get(str(sky.get("what", "")), "rock"))
		var en := _enemy(eid)
		if en != null and _ok("skyup%d" % eid, 0.3):
			play("reach/sky_launch", _wpos(en.pos, en.height))
		later(maxf(0.0, delay - SKY_FALL), func() -> void: play("reach/sky_fall_" + what, at))
	elif o.has("under"):
		later(maxf(0.0, delay - 1.0), func() -> void: play("reach/under_run", at))
	elif float(o.get("fuse", 0.0)) > 0.0:
		play("reach/fuse_plant", at)
	elif str(o.get("shape", "")) == "wall" and _ok("wall", 0.5):
		play("reach/wall_rise", at)


func reach_land_id(o: Dictionary) -> String:
	if o.has("sky"):
		var sky: Dictionary = o["sky"] if o["sky"] is Dictionary else {}
		return "reach/sky_land_" + str(SKY_WHAT.get(str(sky.get("what", "")), "rock"))
	if o.has("under"):
		return "reach/under_burst"
	if float(o.get("fuse", 0.0)) > 0.0:
		return "reach/fuse_blast"
	return ""


## 몸 재질별 발소리(망자 끌림·갑옷·결정·기계 다리). 큰 몸·발톱·나는 것은 따로.
static func step_id(kind: String) -> String:
	if MACHINE.has(kind):
		return "enemy/step_machine"
	return str(STEP_MAT.get(str(MATERIAL.get(kind, "")), "enemy/step_light"))


func rune_tell_update(en: Enemy, st: int, prev: int, at: Vector3) -> void:
	if not RUNE_TELL.has(en.kind):
		return
	var rk := "rt%d" % en.id
	if st == Enemy.State.WINDUP and prev != Enemy.State.WINDUP and en.state_t < en.windup * RUNE_CUT:
		loop_start(rk, "tell/rune_hold", at)
	if not _loops.has(rk):
		return
	if st != Enemy.State.WINDUP:
		loop_stop(rk, 0.03)
	elif en.state_t >= en.windup * RUNE_CUT:
		loop_stop(rk, 0.02)
		play("tell/rune_cut", at)


func tick(delta: float, paused: bool) -> void:
	_now += delta
	if bank.is_empty() or world == null:
		return
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("World"), 0, paused)
	var i := 0
	while i < _sched.size():
		if _now >= float(_sched[i][0]):
			var f: Callable = _sched[i][1]
			_sched.remove_at(i)
			f.call()
		else:
			i += 1
	for p: Node in _playing_id.keys():
		if not is_instance_valid(p) or not (p as Variant).playing:
			_playing_id.erase(p)
	_tick_read_ahead()
	_tick_ui()
	if view == null or view.player_view == null:
		return
	var ear := view.player_view.position + Vector3(0, 1.6, 0)
	if view.camera != null:
		listener.global_transform = Transform3D(view.camera.global_basis, ear)
	_tick_emitters(ear)
	if paused:
		return
	_tick_spice(delta, ear)
	_tick_fight(delta)
	if _zone_wait > 0.0:
		_zone_wait -= delta
		if _zone_wait <= 0.0:
			refresh_place()
	_tick_player(delta)
	_tick_enemies(delta)


## 보스 곡 고르기(g1.3.427): 네임드 = 짧고 날 선 곡, 막 끝 보스 = 무거운 곡, 균열·대심연 쪽 = 결정 곡, 나머지 = 보스 곡.
static func boss_track(en: Enemy, theme: String) -> String:
	if en == null:
		return "boss"
	if en.rank == "named":
		return "boss_named"
	if en.act_boss:
		return "boss_great"
	if theme == "rift" or theme == "abyss":
		return "boss_rift"
	return "boss"


## 보통 싸움 곡(g1.3.427): 18m 안에서 나를 쫓거나 치려는 적이 셋 이상(정예·네임드면 하나)인 채 1.2초 지나면 켜고,
## 둘 아래로 8초 조용하면 끈다. 대심연(음악 없음 규칙)·야영지·보스 곡 중엔 안 켬.
func _tick_fight(delta: float) -> void:
	if world.map == null or world.player == null:
		return
	var me := world.player.pos
	var n := 0
	for en: Enemy in world.enemies:
		var st := int(en.state)
		if not (st in [Enemy.State.CHASE, Enemy.State.WINDUP, Enemy.State.RECOVER, Enemy.State.HURT]):
			continue
		if en.pos.distance_to(me) > 18.0 or en.kind == "dummy" or en.loose:
			continue
		n += 3 if en.rank == "elite" else 1
	_foes_near = n
	var quiet := world.map.theme == "abyss" or world.map.theme == "hold"
	if n >= 3 and not quiet:
		_fight_hot += delta
		_fight_cool = 0.0
	else:
		_fight_hot = 0.0
		_fight_cool += delta
	var want := _fight_track
	if _fight_hot > 1.2:
		want = "fight_deep" if world.map.kind == "dungeon" or world.map.theme == "under" else "fight"
	elif _fight_cool > 15.0:   # g1.3.502: 8초 → 15초(무리 사이 잠깐 조용할 때 들판 곡과 싸움 곡이 번갈아 바뀌던 것)
		want = ""
	if want != _fight_track:
		_fight_track = want
		refresh_place()


func _tick_player(delta: float) -> void:
	var pl := world.player
	var c := pl.class_id
	if c != _p_class:
		_p_class = c
		_p_embers = pl.embers
		_p_flask = pl.flask_charges
		_p_pour = pl.pour_n
		_p_dry = pl.dry_n
		_p_ward = pl.ward
		_p_ward_broke = pl.ward_broke_n
	var act := int(pl.act)
	# 행동 시작 알아보기
	var started := act != _p_act or pl.act_t < _p_act_t - 0.001
	if act == Player.Act.ATTACK and (started or pl.combo_i != _p_combo):
		_on_attack_start(pl)
	if act == Player.Act.SKILL and (started or pl.skill_key != _p_skill):
		_on_skill_start(pl)
	if act == Player.Act.DASH and started:
		_on_dash_start(pl)
	if _p_act == Player.Act.SKILL and act != Player.Act.SKILL:
		if _loops.has("spin"):
			loop_stop("spin", 0.15)
			play("skill/berserker/q_spin_end", _wpos(pl.pos, 1.0))
	_p_act = act
	_p_act_t = pl.act_t
	_p_combo = pl.combo_i
	_p_skill = pl.skill_key
	# 숨등
	if pl.pour_n > _p_pour:
		play("hero/breath_pour")
		later(0.7, func() -> void: play(vo("vo_drink", c)))
	elif _p_flask >= 0 and pl.flask_charges > _p_flask:
		play("hero/breath_gain")
	_p_flask = pl.flask_charges
	_p_pour = pl.pour_n
	if pl.dry_n > _p_dry:
		play("hero/breath_empty")
	_p_dry = pl.dry_n
	# 숨등이 가득 참(숨등 스레드의 Player.light·light_cap — 그 가지가 합쳐지기 전에는 칸이 없어 건너뜀)
	var lt: Variant = pl.get("light")
	var cap: Variant = pl.get("light_cap")
	if lt != null and cap != null and float(cap) > 0.0:
		var full := float(lt) >= float(cap) - 0.001
		if full and not _p_full:
			play("hero/breath_full")
		_p_full = full
	# 불씨(파수꾼)
	if pl.ember_max > 0:
		if pl.embers > _p_embers:
			play("hero/berserker/ember_gain", Vector3.INF, 0.0, 1.0 + 0.06 * pl.embers)
			if pl.embers >= pl.ember_max:
				play("hero/berserker/ember_full")
		elif pl.embers < _p_embers:
			if pl.embers == 0 and _p_embers >= 2 and act == Player.Act.SKILL:
				play("hero/berserker/ember_burn")
			elif _ok("ember_fade", 0.5):
				play("hero/berserker/ember_fade")
		_p_embers = pl.embers
	# 등불막(점등사)
	if pl.ward_max > 0.0:
		if pl.ward_broke_n > _p_ward_broke:
			play("skill/mage/ward_break")
		elif pl.ward < _p_ward - 0.5 and _ok("ward_abs", 0.25):
			play("skill/mage/ward_absorb")
		elif _p_ward < pl.ward_max - 0.5 and pl.ward >= pl.ward_max - 0.01 and _p_ward > 0.0:
			play("skill/mage/ward_full")
		_p_ward = pl.ward
		_p_ward_broke = pl.ward_broke_n
	# 생명 적음: 심장 + 거친 숨
	var low := pl.hp > 0.0 and pl.hp < pl.hp_max * 0.3
	if low and not _p_hp_low:
		loop_start("heart", "hero/heartbeat")
	elif not low and _p_hp_low:
		loop_stop("heart", 1.0)
	_p_hp_low = low
	if low:
		_tired_t -= delta
		if _tired_t <= 0.0:
			_tired_t = _rng.randf_range(4.0, 7.0)
			play(vo("vo_breath_tired", c))
	# 발소리: 걸은 거리로(뛰는 빠르기면 한 걸음 1.25m)
	if view == null or view.player_view == null:   # 그리는 쪽 없이 도는 시험
		return
	var p3 := view.player_view.position
	if _last_pos != Vector3.INF and act != Player.Act.DOWN and act != Player.Act.DASH:
		var d := Vector2(p3.x - _last_pos.x, p3.z - _last_pos.z).length()
		if d < 2.0:
			_step_acc += d
		# g1.3.502: 뛸 때 1.25m마다면 초당 5걸음(장면 기록) — 사람 뜀은 초당 3걸음 남짓 → 뛰기 1.9m·걷기 1.0m
		var stride := 1.9 if d / maxf(delta, 0.001) > 4.0 else 1.0
		if _step_acc >= stride:
			_step_acc = 0.0
			var surf := str(_place()[3])
			var run := d / maxf(delta, 0.001) > 4.0
			play("hero/step_%s_%s" % [surf, "run" if run else "walk"], p3 + Vector3(0, 0.1, 0), 0.0)
			if pl.mire_t > 0.0:   # 젖은 자리에 발이 빠진다(g1.3.654)
				play("amb/one/water_plop", p3 + Vector3(0, 0.1, 0), -5.0)
			if run and _rng.randf() < 0.12:
				play("hero/gear_rattle", p3 + Vector3(0, 1.0, 0), -4.0)
	_last_pos = p3


func _on_attack_start(pl: Player) -> void:
	var c := pl.class_id
	if c != "berserker":
		return   # 활·지팡이는 쏘는 순간(proj_fire)에
	var h: Dictionary = pl.combo_hits[clampi(pl.combo_i, 0, pl.combo_hits.size() - 1)]
	var wind := float(h.get("windup", 0.2))
	var n := clampi(pl.combo_i, 0, 2) + 1
	later(maxf(0.0, wind - 0.18), func() -> void: play("hero/berserker/swing%d" % n, _wpos(pl.pos, 1.2)))
	if _rng.randf() < (0.3 if n < 3 else 0.7) and _ok("vo_atk", 0.7):
		later(maxf(0.0, wind - 0.12), func() -> void: play(vo("vo_heavy" if n == 3 else "vo_attack", "berserker")))


## 기술 시작 소리 — 끼운 기술 id로 고른다(g1.3.193). 몸 기술 여섯씩은 판정 소식(skill_strike·proj_fire)이 나머지를 낸다.
func _on_skill_start(pl: Player) -> void:
	var c := pl.class_id
	var sid := _sid(str(pl.skill_key))
	var at := _wpos(pl.pos, 1.2)
	var say := func(kind: String) -> void:
		if _ok("vo_skill", 0.6):
			play(vo(kind, c))
	match sid:
		# 파수꾼
		"hoeri":
			play("skill/berserker/q_spin_start", at)
			later(0.12, func() -> void: loop_start("spin", "skill/berserker/q_spin_loop", Vector3.INF))
			say.call("vo_attack")
		"gareum":
			play("skill/berserker/w_windup", at)
			later(0.2, func() -> void: play("skill/berserker/w_sweep", _wpos(world.player.pos, 1.2)))
			later(0.3, func() -> void: say.call("vo_heavy"))
		"hwatotbul", "hankal", "gareuma", "deulbul":   # g1.3.289 대검 전직(빌린 소리)
			play("skill/berserker/me_gather" if sid != "hankal" else "skill/berserker/w_windup", at)
			later(0.35, func() -> void: say.call("vo_heavy" if sid != "deulbul" else "vo_shout"))
		"jat":
			_guard_until = _now + 0.8
			play("skill/berserker/e_guard", at)
		"salbyeol":
			play("skill/berserker/r_jump", at)
			say.call("vo_heavy")
		"sareum":
			play("skill/berserker/ult_gather", at)
			later(0.9, func() -> void: say.call("vo_shout"))
		"neoseol":
			later(0.12, func() -> void: play("skill/berserker/neoseol_drive", _wpos(world.player.pos, 1.0)))
			later(0.3, func() -> void: say.call("vo_heavy"))
		"chidaleum":
			play("skill/berserker/chidaleum_rush", at)
			say.call("vo_shout")
		"paengi":
			say.call("vo_attack")
		"kalbaram":
			later(0.2, func() -> void: say.call("vo_attack"))
		"me":
			play("skill/berserker/me_gather", at)
			later(0.85, func() -> void: say.call("vo_heavy"))
		"dorikkae":
			later(0.1, func() -> void: say.call("vo_shout"))
		# 길잡이
		"bitsal":
			say.call("vo_attack")
		"hwae":
			play("skill/hunter/w_flare_shot", at)
		"matbaram":
			play("skill/hunter/e_leap_shot", at)
			say.call("vo_dash")
		"sal":
			play("skill/hunter/r_draw", at)
			later(0.3, func() -> void: say.call("vo_heavy"))
		"gatbalgi":
			play("skill/hunter/ult_launch", at)
			say.call("vo_shout")
		"sonagi", "deot", "mulsujebi", "jachwi":
			say.call("vo_attack")
		"dolgae":
			later(0.3, func() -> void: say.call("vo_heavy"))
		"maenun":
			play("skill/hunter/maenun_draw", at)
			later(0.9, func() -> void: say.call("vo_heavy"))
		# g1.3.297 활 전직 넷 — 소리는 있는 것을 빌려 씀(소리 작업 멈춤 동안, 연출 전)
		"saetbyeol":
			play("skill/hunter/r_draw", at)
			later(0.4, func() -> void: say.call("vo_heavy"))
		"oejul", "eoksu":
			play("skill/hunter/ult_launch", at)
			later(0.3, func() -> void: say.call("vo_shout"))
		"yeoubi":
			play("skill/hunter/w_flare_shot", at)
			say.call("vo_attack")
		# 점등사
		"doenseori":
			play("skill/mage/q_frost_write", at)
		"ingeol":
			play("skill/mage/w_ember_write", at)
		"chorong":
			play("skill/mage/e_lamp_place", at)
		"daenggim":
			play("skill/mage/r_chant", at)
			say.call("vo_heavy")
		"haeneomi":
			play("skill/mage/ult_summon", at)
			say.call("vo_shout")
		# g1.3.308·309 다시 짠 지팡이 기술 — 소리는 있는 것을 빌려 씀(소리 작업 멈춤 동안, 연출 전)
		"byeorak", "geuneul":
			play("skill/mage/q_frost_write", at)
		"sareoreum", "jinggeomdari":
			play("skill/mage/w_ember_write", at)
		"bandi", "ieumjul":
			play("skill/mage/r_chant", at)
		"deungdae":
			play("skill/mage/e_lamp_place", at)
			say.call("vo_heavy")
		"haetgwi", "boreumdal", "siltarae":
			play("skill/mage/ult_summon", at)
			say.call("vo_shout")
		_:
			play("rune/glyph_stroke", at)


func _on_dash_start(pl: Player) -> void:
	var c := pl.class_id
	var at := _wpos(pl.pos, 1.0)
	if c == "mage":
		play("hero/mage/blink", at)
	else:
		play("hero/%s/dash" % c, at)
	if _rng.randf() < 0.45:
		play(vo("vo_dash", c))
	later(0.32, func() -> void: play("hero/land_%s" % str(_place()[3]).replace("grass", "ash"), _wpos(world.player.pos, 0.1), -6.0))


func _tick_enemies(delta: float) -> void:
	var me := world.player.pos
	var seen := {}
	var idle_cands: Array = []
	var light_steps := 0
	for en: Enemy in world.enemies:
		var d := en.pos.distance_to(me)
		if d > 38.0 or en.kind == "dummy":   # 먼저 거른다(g1.3.423): 들판 적 수백 마리를 매 장 사전에 적던 것
			continue
		seen[en.id] = true
		var st := int(en.state)
		var prev := int(_e_state.get(en.id, st))
		_e_state[en.id] = st
		var at := _wpos(en.pos, en.height * 0.8)
		if st != prev:
			if st == Enemy.State.CHASE and (prev == Enemy.State.IDLE or prev == Enemy.State.MOVE or prev == Enemy.State.RETURN):
				if _ok("spot_pack%d" % en.pack, 3.0) and _ok("spot", 0.35):
					play("enemy/%s/vo_spot" % voice_kind(en.kind), at)
			elif st == Enemy.State.WINDUP and en.rank != "boss":
				if _ok("ewind%d" % en.id, 0.6) and _rng.randf() < 0.6 and _ok("ewind", 0.15):
					play("enemy/%s/vo_attack" % voice_kind(en.kind), at, -2.0)
				if not RUNE_TELL.has(en.kind) and (en.poise or BIG.has(en.kind)) and _ok("tswing", 0.3):
					play("tell/swing", at)
		elif st == Enemy.State.IDLE and d < 16.0:
			idle_cands.append(en)
		rune_tell_update(en, st, prev, at)
		# 발소리(가까운 것만)
		var rec: Array = _e_step.get(en.id, [en.pos, 0.0])
		var moved := (rec[0] as Vector2).distance_to(en.pos)
		rec[0] = en.pos
		if moved < 2.0:
			rec[1] = float(rec[1]) + moved
		_e_step[en.id] = rec
		if FLY.has(en.kind):
			if float(rec[1]) > 2.5 and d < 16.0 and light_steps < 3:
				rec[1] = 0.0
				light_steps += 1
				play(str(FLY[en.kind]), _wpos(en.pos, en.height), -4.0)
		elif BIG.has(en.kind):
			if float(rec[1]) > 1.4 and d < 30.0:
				rec[1] = 0.0
				play("enemy/%s/step" % voice_kind(en.kind), _wpos(en.pos, 0.1))
		elif PAW.has(en.kind):
			if float(rec[1]) > 0.7 and d < 14.0 and light_steps < 3:
				rec[1] = 0.0
				light_steps += 1
				play("enemy/step_paw", _wpos(en.pos, 0.1))
		elif float(rec[1]) > 0.95 * en.height / 1.8 and d < 12.0 and light_steps < 3:
			# 보폭은 몸 크기에 맞춤(g1.3.219 잰 보폭×몸 배율) — 작은 몸은 더 자주 디딤
			rec[1] = 0.0
			light_steps += 1
			play(step_id(en.kind), _wpos(en.pos, 0.1))
		# 몸 소리(g1.3.426): 걷는 동안 가끔 갑옷·사슬·뼈·결정·서보·옷자락(가까운 몇 마리만, 한 마리는 1.6초, 같은 결은 0.5초에 한 번)
		if moved > 0.02 and d < 14.0 and FOE_MOVE.has(en.kind) and _rng.randf() < 0.035:
			var mv := "enemy/move_" + str(FOE_MOVE[en.kind])
			if _ok("fm%d" % en.id, 1.6) and _ok(mv, 0.5) and _ok("fmove", 0.18):
				play(mv, _wpos(en.pos, en.height * 0.5), -2.0)
	for id: int in _e_state.keys():
		if not seen.has(id):
			_e_state.erase(id)
			loop_stop("rt%d" % id, 0.03)
			_e_step.erase(id)
	_idle_t -= delta
	if _idle_t <= 0.0 and not idle_cands.is_empty():
		_idle_t = _rng.randf_range(3.5, 8.0)
		var en: Enemy = idle_cands[_rng.randi_range(0, idle_cands.size() - 1)]
		play("enemy/%s/vo_idle" % voice_kind(en.kind), _wpos(en.pos, en.height * 0.8), -3.0)


func _tick_ui() -> void:
	if hud == null:
		return
	_ui_edge("window", hud.window.visible, "ui/window_open", "ui/window_close")
	_ui_edge("map", hud.world_map.visible, "ui/map_open", "ui/map_close")
	_ui_edge("menu", hud.menu.visible, "ui/menu_open", "ui/menu_close")
	var cs_vis := hud.class_select.visible or hud.slots.visible
	if cs_vis and not bool(_ui_vis.get("class", false)):
		_music_override = "title"
		refresh_place()
	_ui_vis["class"] = cs_vis
	var mh := int(hud.menu.get("_hover")) if hud.menu.visible else -1
	if mh != _menu_hover and mh >= 0:
		play("ui/hover")
	_menu_hover = mh
	var ch := hud.slots.hovered if hud.slots.visible else (int(hud.class_select.get("_hover")) if cs_vis else -1)
	if ch != _class_hover and ch >= 0:
		var snd := "ui/class_hover"
		if bank.has(snd):
			var files: Array = (bank[snd] as Dictionary)["files"]
			var q := _free2()
			if q != null and ch < files.size():
				q.stream = _stream(files[ch], false)
				q.bus = &"UI"
				q.volume_db = float((bank[snd] as Dictionary).get("vol", 0.0))
				q.pitch_scale = 1.0
				q.play()
	_class_hover = ch


func _ui_edge(key: String, vis: bool, on_id: String, off_id: String) -> void:
	var was := bool(_ui_vis.get(key, false))
	if vis and not was:
		play(on_id)
	elif was and not vis:
		play(off_id)
	_ui_vis[key] = vis


# ------------------------------------------------------------------ 설정(Settings 「소리」 칸)

const BUS_VOL := {"Music": "vol_music", "Ambience": "vol_amb", "SFX": "vol_sfx", "UI": "vol_sfx", "Voice": "vol_voice"}


## 버스 음량 = 기본 섞기 값 + 사람이 고른 크기. 0이면 끈다.
func bus_db(bus_name: String) -> float:
	var v := Settings.get_vol(str(BUS_VOL.get(bus_name, "")))
	return float(BUSES[bus_name][1]) + linear_to_db(maxf(v, 0.0001))


func apply_volumes() -> void:
	Settings.load_all()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.vol_master, 0.0001)))
	AudioServer.set_bus_mute(0, Settings.vol_master <= 0.0)
	for bn: String in BUS_VOL:
		var i := AudioServer.get_bus_index(bn)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, bus_db(bn))
			AudioServer.set_bus_mute(i, Settings.get_vol(str(BUS_VOL[bn])) <= 0.0)


# ------------------------------------------------------------------ 점검용

func emitter_count() -> int:
	return _emitters.size()


func bed_id() -> String:
	return _bed_id


func music_id() -> String:
	return _music_id


## 프롤로그의 일(PrologueTale): 바위가 쏟아짐 · 등을 끄고 켬 · 군대가 지나감 · 대롱에 찔림 · 쓰러짐 · 불가에서 깨어남.
func _on_pro_cue(e: Dictionary) -> void:
	var at := _wpos(e["pos"], 0.5)
	match str(e["what"]):
		"rocks":
			play("reach/sky_land_rock", at)
			later(0.35, func() -> void: play("interact/rubble_break", at, -2.0, 0.8))
			later(0.9, func() -> void: play("interact/rubble_break", at, -6.0, 0.7))
		"lamp_out":
			play("skill/mage/e_lamp_end", at, 2.0)
		"lamp_on":
			play("emit/fire_torch", at, -2.0)
		"march":   # 여럿이 맞춰 걷는 갑옷 발소리
			for i in 44:
				later(0.55 * i, func() -> void: play("enemy/step_armor", _wpos(MarchView.at(e["way"], 0.55 * i), 0.1), 4.0, 0.9 if i % 2 == 0 else 1.0))
		"prick":
			play("hero/%s/vo_hurt_big" % _cls(), at)
		"drop":
			play("hero/down")
			_duck_music(6.0)
		"wake":
			play("hero/revive")
