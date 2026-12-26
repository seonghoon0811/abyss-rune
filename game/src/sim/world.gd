class_name World
extends RefCounted
## 규칙 세계. 노드·화면·입력 장치를 모른다 → 화면 없이 봇이 빠르게 돌릴 수 있다.
## step()은 정확히 1/hz초를 진행한다. 같은 시드 + 같은 명령 = 같은 결과.

var data: GameData
var rng: Rng
var wander_rng: Rng   ## 배회 몹의 다음 자리 고르기(전투 난수와 따로 — 치명타 순서가 바뀌지 않게)
var events := SimEvents.new()
var dt: float
var tick: int = 0
var time: float = 0.0

var map: MapDef
var nav: NavGrid
## 사람(NPC) 자리 — 적은 이 둘레(spawn.npc_guard) 안으로 쫓아 들어오지 않는다(g1.3.165, 지적 1·19번).
var safe_spots: Array[Vector2] = []
var safe_r: float = 10.0
## 입구 자리(g1.3.203, Spawner.entrance_spots) — 적은 이 둘레(spawn.entrance_guard) 안으로 쫓아 들어오지 않는다
var entry_spots: Array[Vector2] = []
var entry_r: float = 16.0
var _entry_rs: PackedFloat32Array = []   ## entry_spots와 같은 차례(_fit_entries)
const ENTRY_GAP := 3.0    ## 무리 집에서 이만큼은 안전 구역 밖
const BOSS_GAP := 22.0    ## 보스 집에서는 이만큼(보스 방 반지름 19m + 문턱) — 방 안까지 안전 구역이면 문 쪽으로 밀린 보스가 돌아가며 생명을 다 채웠다(g1.3.311)
const ENTRY_MIN := 4.0    ## 아무리 가까워도 입구 바로 앞은 안전
var _awake: Dictionary = {}          ## 이번 틱에 깨어 있는 무리 번호
var _max_awake := 2
var _awake_n := 0                    ## 깨어 있는 마리 수
var _grow: Dictionary = {}           ## spawn.pack_grow
var zone_id: String = ""
var down_who: String = ""      ## 나를 쓰러뜨린 적 이름(쓰러짐 화면, 기획서 01 8장)
var down_move: String = ""     ## 그 공격 이름(이름 없는 보통 공격은 "")
var retry_spot := Vector2.INF  ## 보스에게 졌을 때 다시 일어날 보스 앞(없으면 INF)
var _door_t: float = 0.0
var _boss_door := Vector2.INF  ## 보스 자리(ARENA_R) 밖에 마지막으로 서 있던 곳
var player: Player
var enemies: Array[Enemy] = []
## 깨어 있는 적(g1.3.179): 가까이 있거나 무언가 하는 중인 적만 매 칸 계산한다. 멀리(ACTIVE_R 밖) 가만히 있는 적은 화면에도 안 보이므로
## 재워 둔다 — 들판 146마리를 매 칸(1/60초) 다 계산하던 것이 규칙 시간의 대부분이었다. ACTIVE_EVERY칸마다 다시 고른다.
var active: Array[Enemy] = []
var _active_t := 0
const ACTIVE_R := 50.0       ## 화면에 그리는 거리(EnemyView.SHOW_DIST 42m)보다 넉넉히
const ACTIVE_EVERY := 10   ## 다친 보스는 멀어도 깨워 둔다: 방이 넓어져(12-23) 문 앞 쉼터가 50m를 넘으면 보스가 되찾지 않았다
var hash := SpatialHash.new(2.0)
const PATHS_PER_TICK := 3         ## 한 칸에 적이 길을 찾는 수(g1.3.196)
var _paths_left: int = PATHS_PER_TICK
var _by_id: Dictionary = {}          ## id → Enemy
var _packs: Dictionary = {}          ## 무리 번호 → Array[Enemy]
var kills: int = 0
var _shard_part := 0.0               ## 아직 하나가 못 된 빛 조각(탐욕의 맹세 +20% → 보통 적 다섯에 하나 더)
var spawn_enabled := true            ## 몹 배치(시험이 끌 수 있음)
static var spawn_default := true     ## 새 World의 spawn_enabled 처음 값(단위 시험은 끄고 시작)
const REVIVE_TIME := 3.0             ## 쓰러진 뒤 귀환 지점에서 일어나기까지(초)
## 네임드 이름(몬스터 설정 2-4 · 첫 조우 대사는 아트 단계): 감염자 계통
## g1.3.168: 「갱도의 마지막 광부」가 광산 아닌 숲 어귀 짐승 구역 네임드로 나오던 것 → 광부 이름은 광산(miners) 몫만
const NAMED_NAMES := ["굶주린 순례자 엘다", "탑의 서기 이온", "재를 뒤집어쓴 순례자 하르"]
## 집단별 네임드 이름(g1.3.61, 세계관 v0.7 · 심연-지층-크리처 3장): 룬을 악용하는 인간 조직 · 광산 · 룬 공방 · 작은 심연
const NAMED_BY_FACTION := {
	"beasts": ["잿빛 갈기", "밤을 우는 것", "들판 끝의 굶주림"],   # g1.3.129 밤짐승 우두머리(전엔 광부 이름이 붙었다)
	"raiders": ["룬 낙인꾼 오르사", "약탈단 두목 가르크"],
	"levy": ["셈이 빠른 조장 오드", "뽑는 조장 렌"],
	"miners": ["갱도의 마지막 광부", "막장을 떠나지 못한 레그", "무너진 갱의 감독관"],
	"vault": ["번호를 부르는 파수병", "꺼지지 않는 서기 이온", "룬 도관 관리인"],
	"rift": ["뒤틀린 순례자 엘다", "결정에 먹힌 사냥꾼", "균열을 기는 어미"],
}
## 밝힌 귀환 등불: "지도id/등불id" → true. 판 안에서 유지(지도를 바꿔 다시 와도 켜져 있음).
## 귀환 지점 = 지도 시작점(거점 문 앞) + 밝힌 등불(핵심 루프 3-1 「시설 없음, 이동·귀환만」).
var lit_lamps: Dictionary = {}
var auto_rush := 0.0   ## 자동 룬이 한꺼번에 터지는 남은 초(등불 깨움 셋째 단)
var _rush_ult := 0
## 거점 해방(g1.3.70, 디아블로4 거점 → 우리 '잿불 야영지 재정착'): 구역에 hold가 적힌 곳(사슬 약탈단의 목책·광산·발굴지)은
## 처음 자리가 그 구역인 무리를 모두 쓰러뜨리면 되찾는다 → 그 구역 등불이 켜져 귀환 지점이 되고, 약탈단은 다시 생기지 않으며,
## 풀려난 사람이 야영지에 자리를 잡는다(화면). "지도id/구역id" → true, 판 안에서 유지.
var freed: Dictionary = {}
## 던전 안에서 한 일(g1.3.178, 지상 던전 기준서 v1): 조건 이름 → true. 연 문은 "지도id/문id". 저장에 남는다.
## 적(보상 표식의 flag)·상호작용(표식의 flag)이 켜고, 문(need)·출구(need)·보스 무리(need)가 본다.
var flags: Dictionary = {}
var _due: Array[Dictionary] = []      ## 조건(need)을 기다리는 무리 — 조건이 켜지면 그 자리에 선다
var _locked_hint_t := -99.0
var rules := BossRules.new()           ## 그 싸움에만 있는 규칙(기획서 18)
var foe_rules := FoeRules.new()        ## 이름 있는 적의 것
var hordes := Hordes.new()            ## 몰려오는 떼(g1.3.211)
var laws := DeepLaws.new()           ## 깊은 던전 넷의 하나뿐인 규칙
var bells := CryptBells.new()         ## 묘소의 종(g1.3.336)
var troops := Troops.new()            ## 징발군의 조(g1.3.434)
var watch := Watch.new()              ## 교대 나팔(g1.3.213, 외성 보루)
var _named_i: int = 0              ## 이 지도에 세운 네임드 수(이름 돌려 쓰기)
var _pack_zone: Dictionary = {}      ## 무리 번호 → 처음 자리의 구역 id
var _hold_hint_t: Dictionary = {}    ## 구역 id → 마지막 '잠긴 등불' 알림 시각
## 지하 기록 조각(g1.3.74): "지도id/기록id" → true. 다가가면 한 번 읽힌다(판 안에서 유지).
var records_read: Dictionary = {}
var texts_read: Dictionary = {}   ## 읽은 글 전부(기록·탁본·잔해에 남은 글) "지도/id" → true, 읽은 차례(g1.3.464, 기록 창 — RecordBook). 조건(records:N)은 records_read만 센다
var taint := 0.0                     ## 작은 심연 잠식 0~1(g1.3.76): 빛 밖에서 차고 빛 안에서 빠진다
var _taint_full := false
var _taint_warned := false
var _taint_hurt_t := 0.0
var _next_id: int = 1
var _pending_map: String = ""
var _pending_arrive := Vector2.INF   ## 출구에 도착 자리가 적혀 있으면 새 지도의 그 자리에서 시작(g1.3.61)
var _exit_cool: float = 0.0
var _walked := false                 ## 지금 바꾸는 지도로 걸어서 넘어왔나(_check_walks)
## 지상 필드 몹 다시 생김(g1.3.29, 핵심 루프 3-2 규칙 C): 무리가 줄면 거점(첫 구역)에 다녀오거나
## spawn.respawn_time(지금 2분)이 지나면 — 먼저 오는 쪽 — 처음 배치 그대로 다시 놓는다.
## 눈앞에서 생기지 않게 플레이어가 spawn.respawn_far 밖이고 남은 무리가 제자리에 쉬고 있을 때만. 던전은 다시 생기지 않음.
var _pack_specs: Dictionary = {}     ## 무리 번호 → Spawner 무리(처음 배치)
var _pack_down_t: Dictionary = {}    ## 무리 번호 → 처음 줄어든 시각
var _camp_t: float = -1.0            ## 마지막으로 거점(첫 구역)에 들어간 시각
var _respawn_t: float = 0.0
## 늦게 터지는 판정(g1.3.53): 룬 해방의 두 번째 폭발 · 잔영 베기 · 룬 파열.
## {t: 남은 초, p: 판정 정의(strike_area), origin, dir, src, key, kind}
var _pending: Array[Dictionary] = []
## 무기 바꾸기(12-23): 바꿔 쥐는 중인 무기 id("" = 안 바꿈)·남은 초·시작할 때 생명(맞으면 끊김)
var swap_to := ""
var swap_t := 0.0
var swap_uid := 0   ## 바꿔 쥐면서 무기 칸에 낄 장비(0 = 없음, -1 = 무기 칸을 비움)
var _gift_t := 0.0
var _swap_hp := 0.0
## 보스·네임드가 굳힌 공격(g1.3.110): 예고 장판이 떠 있는 동안 기다렸다가 판정. {id, left, o(모양·자리·피해)}
var _enemy_pending: Array[Dictionary] = []
var _enemy_walls: Array[Dictionary] = []   ## 밀려오는 벽(g1.3.235): {id, o, at 앞면이 간 거리, hit 이미 맞힘}
## 자동 스킬 4종(g1.3.54, Q3 기준서 §2 · balance auto) — 평타·스킬과 함께 늘 돈다.
var auto_on := true
static var auto_default := true      ## 새 World의 auto_on 처음 값(단위 시험은 끄고 시작 — 자동 칸 시험만 켬)
var _lv_far := 1.0                   ## 이 지도에서 시작점에서 가장 먼 무리까지 거리(적 레벨 = 범위 안에서 멀수록 높음)
var seed_value := 0                  ## 이 판의 시드(저장에 남김)
var save_name := ""                  ## 캐릭터 이름(캐릭터 슬롯 — 없으면 시험·바로 시작)
var auto_rng: Rng                    ## 룬 파열 확률(전투 난수와 따로 — 치명타 순서가 바뀌지 않게)
var blades_t: float = 0.0            ## 룬 칼날 주기 안의 시간(켜짐 on초 → 꺼짐 off초)
var wave_t: float = 1.0              ## 다음 검기 파동까지
var waves: Array[Dictionary] = []    ## 날아가는 검기 {pos, dir, left, hit: {적 id: true}}
var _blade_hit: Dictionary = {}      ## "칼번호|적id" → 다시 맞힐 수 있는 시각
var _gap_hit: Dictionary = {}        ## 판정 gap(빛길 활강): "기술|판정번호" → {적id: 다시 맞힐 수 있는 시각}
var dmg_by: Dictionary = {}          ## 출처(combo·skill·auto) → 준 피해 합(자동 칸 비율 재기)
## 직업 전투 장치(g1.3.113): 화살·룬 탄 · 바닥에 남는 것 · 사냥감 표식 · 새긴 문자 · 대시 자리 룬
const ClassDevice := preload("res://src/sim/class_device.gd")
var device: ClassDevice          ## 직업 장치가 무리에게 하는 일(불 고리·이어 쫓기·이어 읽기)
var combat: ClassCombat
var thr := Threshold.new()   ## 레벨 문턱(g1.3.240)
var mods: SkillMods      ## 기술 진화·룬 변화가 싸움에서 하는 일(g1.3.195)
## 귀환(g1.3.102, balance recall): T로 모아 야영지로 → 야영지에 '돌아가는 문'이 서고, 들어가면 떠난 자리로.
## 떠난 지도의 적·무리 상태는 _stash에 그대로 두었다가 문으로 돌아가면 되돌린다(디아블로4 마을 귀환처럼 그 자리 그대로).
var recall_t: float = -1.0           ## 모으는 중이면 지난 시간(-1 = 아님)
var recall_cd: float = 0.0
var portal: Dictionary = {}          ## {map, pos, name, at(야영지 문 자리)} — 비면 문 없음
var _stash: Dictionary = {}          ## 지도 id → 떠날 때의 적·무리 상태
var _recall_hp: float = 0.0
var visited: Dictionary = {}         ## 가 본 지도 id → true(세계 지도가 밝힘)
## 적 투사체(g1.3.129 원거리 역할 — 석궁 볼트·룬 사제의 빛 덩이·룬 핵 드론의 빛살):
## {id, kind(쏜 적 종류), pos, prev, vel, r, dmg, life} — 벽에 닿거나 시간이 다하면 사라지고, 주인공 몸에 닿으면 피해(대시 무적이면 지나감).
var shots: Array[Dictionary] = []
var _shot_id: int = 0

## 탐험 상호작용(g1.3.126): 곳마다 다른 그릇·주검 뒤지기·룬 비석 탁본·룬 제단·부술 잔해·사슬 우리(Interacts)
var inter := Interacts.new()
## 야영지 밖 거점·상단·떠돌이(g1.3.201, 거점-마을-만남 기획서): 부탁이 풀렸을 때 · 불 지키기 · 자리 옮기기 · 귀환지
var places: Settlements
var quests: Quests          ## 메인 이야기(할 일 한 줄·걸으며 듣는 말·빛길, g1.3.275)
var tale: PrologueTale          ## 게임 첫 5분의 이야기(g1.3.366)
var turns: RuneTurns                 ## 켜진 룬·빛 끊기(g1.3.216·217)
var lob_clear: float = 0.0             ## 하늘로 쏘아 올린 것이 거의 다 떨어지는 때: 그 전에는 다른 적이 또 쏘아 올리지 않는다
var kindle: Kindle                   ## 타오름과 큰 무리(g1.3.218)
## 야영지 사람과 말 걸기(NPC 상호작용 기준서 v1, NpcTalk): 지금 말하는 사람(talk 키, "" = 없음)과 그 자리,
## 만난 사람·읽은 화제("사람/화제" → true) — 판 안에서 유지(저장이 생기면 같이 싣는다).
var talking: String = ""
var talk_pos := Vector2.ZERO
var talk_met: Dictionary = {}
var talk_seen: Dictionary = {}
var vault: Vault          ## 룬 금고(캐릭터 모두가 함께 — main이 SaveStore stash.json에서 읽고 씀, g1.3.199 탭 여럿)
## 옛 보관함 이름: 지금 보는 금고 탭의 장비 목록(같은 배열 — 고치면 금고가 바뀜).
var stash: Array:
	get:
		if vault == null:
			vault = Vault.new((data.balance.get("gear", {}) as Dictionary).get("vault", {}))
		return vault.items()
var uniq: UniqueProcs                 ## 고대 유물 고유 룬의 기술 밖 효과(g1.3.222)
var tree: PassiveTree                 ## 패시브 나무가 싸움에서 하는 일(12-23 — 피해 자리·터지는 적·휩쓰는 기세)
var loot := Loot.new()                ## 바닥에 떨어진 장비(g1.3.186)


## 시험용(g1.3.234): 세계와 딸린 규칙(combat·mods·places)이 서로를 쥐어 저절로 안 풀린다 → 시험 실행기가 파일 하나를 마칠 때마다
## 손을 놓게 해 준다(한 번에 다 돌리면 세계가 수백 개 쌓여 자동 검사 기계의 메모리가 모자랐다).
static var track_made := false
static var _made: Array[WeakRef] = []


static func release_made() -> void:
	for r in _made:
		var old := r.get_ref() as World
		if old != null:
			old.combat = null
			old.mods = null
			old.places = null
			old.quests = null
			old.tale = null
			old.rules = null
			old.foe_rules = null
			old.uniq = null
			old.device = null
			old.thr.drop()   # g1.3.340: 레벨 문턱도 세계를 쥐고 있어 하나도 안 풀렸다(전체 시험이 자동 검사 기계를 메모리로 껐다)
			old.tree = null
	_made.clear()


func _init(game_data: GameData, seed_value: int, map_id: String = "") -> void:
	data = game_data
	self.seed_value = seed_value
	data.set_map_seed(seed_value)   # 던전 모양도 판 시드를 따른다(같은 시드 = 같은 던전)
	rng = Rng.new(seed_value)
	wander_rng = Rng.new(seed_value * 31 + 7)
	auto_rng = Rng.new(seed_value * 17 + 3)
	dt = 1.0 / data.num("sim.hz")
	player = Player.new(data)
	_register(player)
	combat = ClassCombat.new(self)
	device = ClassDevice.new(self)
	thr.setup(self)
	mods = SkillMods.new(self)
	places = Settlements.new(self)
	quests = Quests.new(self)
	tale = PrologueTale.new(self)
	if track_made:
		_made.append(weakref(self))
	turns = RuneTurns.new(data.section("turns"))
	kindle = Kindle.new(data.section("kindle"))
	uniq = UniqueProcs.new(self)
	tree = PassiveTree.new(self)
	spawn_enabled = spawn_default
	auto_on = auto_default
	load_map(map_id if map_id != "" else data.str_of("world.start_map"))


## 직업을 바꾼다(g1.3.114 — 처음 고르기·야영지에서 바꾸기). 새 직업 수치로 주인공을 다시 만들고 자리·레벨·경험치·
## 숨등의 빛은 그대로 옮긴다. 바닥에 남은 것·날아가는 것·표식은 지운다. 같은 직업이면 아무것도 안 한다.
func set_class(cid: String) -> void:
	if cid == player.class_id or not data.class_ids().has(cid):
		return
	var old := player
	data.class_id = cid
	data.weapon_id = ""   # 새 직업은 첫 무기로
	old.growth.weapon = ""
	swap_to = ""
	_remake_player(old)
	events.push(&"class_changed", {"class": cid, "name": str(data.class_info().get("name", cid))})


## 지금 data(직업·무기)로 주인공을 다시 만들고 자리·성장·등불을 옮긴다. 바닥에 남은 것·날아가는 것·표식은 지운다.
func _remake_player(old: Player) -> Player:
	var np := Player.new(data)
	np.id = old.id
	np.pos = old.pos
	np.prev_pos = old.prev_pos
	np.facing = old.facing
	np.prev_facing = old.prev_facing
	np.set_growth(old.growth)   # 레벨·단련·룬·도감·빛 조각은 캐릭터 것 — 직업이 바뀌어도 그대로(그릇은 새 직업 룬으로)
	np.set_lamps(old.lamps_lit)
	np.light = minf(old.light, np.light_cap)
	np.nav = old.nav   # 길·벽(없으면 미끄러지는 스킬 — 길잡이 E 물러서며 쏘기 — 에서 멈췄다)
	np.regen_blocked = old.regen_blocked
	player = np
	combat.clear()
	device.clear()
	blades_t = 0.0
	wave_t = 0.0
	waves.clear()
	_pending.clear()
	return np


## 무기 바꾸기를 시작한다(12-23, 기획서 03 2-2): 싸움 밖(Player.is_calm)에서만, growth.swap_time초 동안 바꿔 쥐고
## 그동안 움직이거나 치거나 맞으면 끊긴다(원래 무기로 남음, 잃는 것 없음). 돌려줌 = 못 하는 까닭("" = 시작함).
func request_weapon(wid: String, uid := 0) -> String:
	if not data.kits().has(wid):
		return "없는 무기"
	if wid == data.weapon():
		return "이미 쥔 무기"
	if not player.is_calm():
		return "전투 중에는 무기를 바꿀 수 없습니다"
	swap_to = wid
	swap_uid = uid
	swap_t = swap_time()
	_swap_hp = player.hp
	events.push(&"weapon_swap_start", {"weapon": wid, "time": swap_t})
	return ""


func _tick_swap(moved: bool) -> void:
	if swap_to == "":
		return
	if moved or player.hp < _swap_hp or player.act != Player.Act.FREE:
		swap_to = ""
		events.push(&"weapon_swap_cut", {})
		return
	swap_t -= dt
	if swap_t <= 0.0:
		var wid := swap_to
		swap_to = ""
		if swap_uid > 0:   # 무기 칸의 장비와 손에 쥔 무기는 늘 같은 것 — 그 장비가 소지품에서 사라졌으면 바꾸지 않는다
			var i := bag_find(swap_uid)
			if i < 0 or player.growth.equip_from_bag(i) == "":
				events.push(&"weapon_swap_cut", {})
				return
		elif swap_uid < 0 and not player.growth.unequip("weapon"):
			events.push(&"bag_full", {"pos": player.pos})
			return
		set_weapon(wid)


func swap_time() -> float:
	return float((data.balance.get("growth", {}) as Dictionary).get("swap_time", 3.0))


## 소지품에서 이 번호의 장비 자리(-1 = 없음).
func bag_find(uid: int) -> int:
	for i in player.growth.bag.size():
		if int((player.growth.bag[i] as Dictionary).get("uid", 0)) == uid:
			return i
	return -1


## 지금 쥔 무기의 장비 종류(떨어지는 무기를 고를 때).
func held_kind() -> String:
	return str(data.kit().get("kind", data.class_info().get("weapon", "")))


## 이 무기 장비를 끼면 쥐게 되는 무기 id("" = 무기가 아니거나 아직 게임에 없는 무기).
func weapon_of(it: Dictionary) -> String:
	if str(it.get("slot", "")) != "weapon" or str(it.get("cls", player.class_id)) != player.class_id:
		return ""
	var kind := str(it.get("kind", ""))
	var ks := data.kits()
	for wid: String in ks:
		if str((ks[wid] as Dictionary).get("kind", "")) == kind:
			return wid
	return data.default_weapon() if kind == str(data.class_info().get("weapon", "")) else ""


## 소지품 i의 장비를 낀다. 손에 쥔 무기 = 무기 칸에 낀 장비(12-24): 다른 종류의 무기를 끼면 바꿔 쥐기(3초)를 거쳐
## 장비·무기·스킬이 한꺼번에 바뀐다. 돌려줌 = 못 끼는 까닭("" = 꼈거나 바꿔 쥐기 시작).
func equip_gear(i: int, key := "") -> String:
	var g := player.growth
	if i < 0 or i >= g.bag.size():
		return "낄 수 없습니다"
	var it: Dictionary = g.bag[i]
	if str(it.get("slot", "")) == "weapon" and g.can_equip(it) and (key == "" or key == "weapon"):
		var wid := weapon_of(it)
		if wid == "":
			return "아직 쓸 수 없는 무기입니다"
		if wid != data.weapon():
			return request_weapon(wid, int(it.get("uid", 0)))
	if g.equip_from_bag(i, key) == "":
		return "낄 수 없습니다"
	player.refresh_stats()
	return ""


## 칸 k의 장비를 뺀다. 무기 칸을 비우면 직업의 첫 무기(맨 장비)로 돌아간다 — 역시 바꿔 쥐기를 거친다. 돌려줌 = 못 빼는 까닭.
func unequip_gear(k: String) -> String:
	if k == "weapon" and data.weapon() != data.default_weapon():
		if player.growth.bag.size() >= player.growth.bag_size():
			return "소지품이 가득 찼습니다"
		return request_weapon(data.default_weapon(), -1)
	if not player.growth.unequip(k):
		return "소지품이 가득 찼습니다"
	player.refresh_stats()
	return ""


## 직업의 새 무기를 처음 만나는 길(12-24): growth.kit_gift_lv 레벨부터, 아직 받은 적 없는 무기를 하나씩 소지품에 넣어 준다.
func _kit_gift() -> void:
	var g := player.growth
	var gl: Dictionary = data.balance.get("growth", {})
	if g.open_all or not gl.has("kit_gift_lv") or g.level < int(gl["kit_gift_lv"]) or g.bag.size() >= g.bag_size():
		return
	var ks := data.kits()
	for wid: String in ks:
		if wid == data.default_weapon() or bool((ks[wid] as Dictionary).get("wip", false)) or g.flags.has("kit_" + wid):
			continue
		var kind := str((ks[wid] as Dictionary).get("kind", ""))
		if wid == data.weapon() or (g.bag + g.equip.values()).any(func(x: Dictionary) -> bool: return str(x.get("kind", "")) == kind):
			g.flags["kit_" + wid] = true   # 이미 주워 가졌으면 또 주지 않음
			continue
		var c := (data.balance.get("gear", {}) as Dictionary).duplicate()
		if c.is_empty():
			return
		c["own_weapon"] = 1.0
		c["held_weapon"] = 1.0
		var it := Gear.roll_item(c, maxi(g.level, 1), "named", rng, player.class_id, data.balance.get("classes", {}), g.next_uid, 2, "weapon", 2,
			{}, kind)
		g.next_uid += 1
		g.bag_add(it)
		g.flags["kit_" + wid] = true
		events.push(&"kit_gift", {"weapon": wid, "name": str((ks[wid] as Dictionary).get("name", wid))})
		return


## 저장을 불러올 때: 칸·갈래는 저장 그대로 두고 무기만 쥐어 몸을 다시 만든다(없는 무기·꺼 둔 무기면 첫 무기).
func load_weapon(wid: String) -> void:
	if not data.kits().has(wid) or wid == data.default_weapon():
		wid = ""
	swap_to = ""
	if wid == data.weapon_id:
		return
	data.weapon_id = wid
	_remake_player(player)


## 무기를 바로 바꾼다(바꿔 쥐는 시간이 끝났을 때). Q·W와 전직 갈래는 그 무기에 마지막으로 짜 둔 모습(처음이면
## 무기의 처음 칸), E·R·F 글자·생명·룬빛·기술 대기는 그대로 — 바꿔서 대기를 지우는 꼼수를 막는다.
func set_weapon(wid: String) -> void:
	if not data.kits().has(wid) or wid == data.weapon():
		return
	var old := player
	var g := old.growth
	var cur := data.weapon()
	g.weapon_slots[cur] = {"skill_q": str(g.skill_slots.get("skill_q", "")), "skill_w": str(g.skill_slots.get("skill_w", ""))}
	g.weapon_path[cur] = g.path
	data.weapon_id = "" if wid == data.default_weapon() else wid
	g.weapon = data.weapon_id
	g.path = str(g.weapon_path.get(wid, ""))
	var lo := data.loadout()
	var ws: Dictionary = g.weapon_slots.get(wid, {})
	for k: String in ["skill_q", "skill_w"]:
		g.skill_slots[k] = str(ws.get(k, lo.get(k, "")))
	var np := _remake_player(old)
	np.skill_cd = old.skill_cd.duplicate()
	np.hp = minf(old.hp, np.hp_max)
	np.rune = minf(old.rune, np.rune_max)
	events.push(&"weapon_changed", {"weapon": wid, "name": str(data.kit().get("name", wid))})


func step(cmd: PlayerCmd) -> void:
	player.save_prev()
	_active_t -= 1
	if _active_t <= 0:
		_pick_active()
	for e in active:
		e.save_prev()
	cmd = loot.pre_tick(self, cmd)
	cmd = _exit_input(cmd)
	cmd = inter.pre_tick(self, cmd)
	_tick_recall(cmd)
	_tick_swap(cmd.move_pressed or cmd.move_held or cmd.attack_pressed or cmd.attack_held or not cmd.presses.is_empty())
	_gift_t -= dt
	if _gift_t <= 0.0:
		_gift_t = 4.0
		_kit_gift()
	player.tick(cmd if recall_t < 0.0 else PlayerCmd.new(), dt, self)
	if player.act == Player.Act.SKILL and player.act_t <= player.act_dt + 1e-6:
		_leap_big()
	if player.trance_t > 0.0 and not player.trance_trail.is_empty():   # 무아지경 a2: 움직인 길마다 칼바람
		_trance_gale()
	inter.post_tick(self)
	mods.tick(dt)
	loot.post_tick(self)
	uniq.tick()
	if player.strike >= 0:
		_resolve_player_strike()
	if player.skill_strike >= 0:
		_resolve_skill_strike()
		for j in player.skill_strike_more:
			player.skill_strike = j
			_resolve_skill_strike()
	_tick_pending()
	tree.tick(dt)
	_tick_lamp_pools(dt)
	combat.tick(dt)
	device.tick(dt)
	player.device_speed = device.move_extra()
	player.device_hurt = device.hurt_k()
	_tick_burns()
	_tick_auto()
	_tick_growth()
	kindle.tick(self)
	turns.begin(self)
	watch.tick(self)
	troops.tick(self)
	_tick_enemies()
	_tick_shots()
	_check_down()
	_check_lamps()
	_check_records()
	_tick_dark()
	_check_exits()
	_check_walks()
	_check_portal()
	thr.tick()
	_check_zone()
	_mark_boss_door()
	_check_respawn()
	places.tick()
	tale.tick(cmd)
	quests.tick()
	hordes.tick(self)
	bells.tick(self)
	laws.tick(self)
	rules.tick(dt)
	foe_rules.tick(dt)
	tick += 1
	time = float(tick) * dt
	if _pending_map != "" and not travel_waiting():
		_go_pending()


## 화면이 켜 두면(main) 지도를 바꾸는 일을 바로 하지 않고 기다린다: 불러오는 화면을 먼저 띄운 뒤 go_through()로 넘어가게(g1.3.399).
## 들판 장 사이를 걸어 넘는 것(_walked)은 가림 없이 이어지므로 그대로 넘어간다.
var hold_travel := false
var _recall_wait := false


func travel_waiting() -> bool:
	return hold_travel and (_recall_wait or (_pending_map != "" and not _walked))


## 기다리던 이동을 한다.
func go_through() -> void:
	if _recall_wait:
		_recall_wait = false
		_do_recall()
	elif _pending_map != "":
		_go_pending()


func _go_pending() -> void:
	var next := _pending_map
	var arrive := _pending_arrive
	_pending_map = ""
	_pending_arrive = Vector2.INF
	load_map(next, arrive)


## 사람이 있는 거점 안인가(적이 쫓아 들어오지 않는 곳).
func in_safe(p: Vector2, but := Vector2.INF) -> bool:
	# but(적의 집)를 주면 안전 구역이 그 집 ENTRY_GAP 앞까지만 닿는다: 제집 앞 싸움에서 돌아서지 않게(g1.3.279)
	for c in safe_spots:
		if _covers(c, safe_r, p, but):
			return true
	# g1.3.203: 입구(시작점·출구·야영지·거점 문·쉼터·던전 등불) 둘레와 열린 귀환문 둘레 — 적이 쫓아 들어오지 않고, 안에 선 주인공을 알아채지 않는다
	for i in entry_spots.size():
		if _covers(entry_spots[i], _entry_rs[i] if i < _entry_rs.size() else entry_r, p, but):
			return true
	if not portal.is_empty() and str(portal.get("map", "")) == map.id and portal.get("pos") is Vector2:
		if _covers(portal["pos"], entry_r, p, but):
			return true
	return places.in_light(p) and (but == Vector2.INF or not places.in_light(but))


static func _covers(c: Vector2, r: float, p: Vector2, but: Vector2) -> bool:
	if but != Vector2.INF:
		r = minf(r, c.distance_to(but) - ENTRY_GAP)
	return r > 0.0 and p.distance_squared_to(c) < r * r


## 입구마다 안전한 반지름: 손으로 놓은 무리(수도원 네임드 등)가 쉼터 바로 곁에 살면 그 무리 앞까지만(g1.3.267).
## 무리 자리까지 안전 구역으로 덮으면 그 적은 맞아도 곧장 돌아서서 끝내 싸우지 않았다(솥을 진 부스 · 우리 스물여섯).
func _fit_entries() -> void:
	_entry_rs.clear()
	for c in entry_spots:
		var r := entry_r
		for e: Enemy in enemies:
			r = minf(r, c.distance_to(e.home) - (BOSS_GAP if e.rank == "boss" else ENTRY_GAP))
		_entry_rs.append(maxf(r, ENTRY_MIN))


## 망자가 나오지 않는 땅(g1.3.218): 구역이 있고 그 구역이 망자의 것(dead·sunken·post)이 아닌 곳. 큰길처럼 구역 없는 곳은 막지 않는다.
func lit_ground(p: Vector2) -> bool:
	var z := map.zone_at(p)
	return not z.is_empty() and Spawner.group_of(str(z.get("faction", map.faction))) != "dead"


## 한꺼번에 깨어 있을 수 있는 무리 수(g1.3.203, spawn.max_awake): 이미 그만큼 깨어 있으면 다른 무리는 주인공을 알아채지 않는다
## (때리면 깨어남 — wake_pack). 무리 수는 틱마다 한 번 센다(_count_awake).
func can_wake(pack_id: int) -> bool:
	if _awake.has(pack_id):
		return true
	var most := int(_grow.get("awake", 0))
	if most > 0:   # 큰 무리는 합친 마리 수로도 묶는다(g1.3.395)
		if not _awake.is_empty() and _awake_n + (_packs.get(pack_id, []) as Array).size() > most:
			return false
	return _awake.size() < _max_awake


func _count_awake() -> void:
	_awake.clear()
	_awake_n = 0
	for e: Enemy in active:   # 멀리서 쉬는 적은 어차피 IDLE
		if e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN and e.state != Enemy.State.DEAD and e.duty == "":
			_awake[e.pack] = true
			_awake_n += 1


# ------------------------------------------------------------------ 귀환(g1.3.102)

## 야영지(시작 지도의 첫 구역) 안인가.
func in_camp() -> bool:
	return map.id == data.str_of("world.start_map") and not map.zones.is_empty() \
		and zone_id == str(map.zones[0].get("id", ""))


## 귀환 키를 눌렀을 때: 모으기 시작(돌려주는 것: 시작했나). 못 쓰면 이유를 소식으로.
func start_recall() -> bool:
	if recall_t >= 0.0 or player.act == Player.Act.DOWN:
		return false
	if tale.running() or Prologue.active(self):
		events.push(&"recall_denied", {"why": "돌아갈 불이 아직 없습니다"})
		return false
	var hp := places.home_point()
	if (in_camp() and str(hp["id"]) == "") or (str(hp["zone"]) != "" and map.id == str(hp["map"]) and zone_id == str(hp["zone"])):
		events.push(&"recall_denied", {"why": "이미 야영지입니다" if str(hp["id"]) == "" else "이미 %s입니다" % hp["name"]})
		return false
	if recall_cd > 0.0:
		events.push(&"recall_denied", {"why": "아직 귀환할 수 없습니다"})
		return false
	recall_t = 0.0
	_recall_hp = player.hp
	player.stop()
	player.attack_target = -1
	events.push(&"recall_started", {"time": data.num("recall.time")})
	return true


func recall_time() -> float:
	return data.num("recall.time")


func _tick_recall(cmd: PlayerCmd) -> void:
	recall_cd = maxf(recall_cd - dt, 0.0)
	if cmd.pressed(&"recall") and recall_t < 0.0:
		start_recall()
		return
	if recall_t < 0.0:
		return
	# 움직이거나 다른 행동을 하거나 맞으면 끊긴다(디아블로4·POE 귀환과 같은 규칙)
	var acted := cmd.move_pressed or cmd.attack_pressed or not cmd.presses.is_empty()
	if acted or player.hp < _recall_hp - 0.01 or player.act == Player.Act.DOWN:
		recall_t = -1.0
		recall_cd = 0.5
		events.push(&"recall_cancelled", {})
		return
	_recall_hp = player.hp
	recall_t += dt
	if recall_t >= recall_time():
		recall_t = -1.0
		recall_cd = data.num("recall.cd")
		if hold_travel and _pending_map == "":
			_recall_wait = true
		else:
			_do_recall()


func _do_recall() -> void:
	var from_map := map.id
	var from_pos := player.pos
	var z := map.zone_at(from_pos)
	var place_name := str(z.get("name", map.name))
	_stash_map()
	var hp := places.home_point()   # 귀환지로 고른 거점(g1.3.206), 없으면 잿불 야영지
	var camp_map := str(hp["map"])
	var off: Array = data.section("recall").get("portal_off", [3.0, 2.0])
	portal = {"map": from_map, "pos": from_pos, "name": place_name, "map_name": map.name,
		"home": camp_map, "at": (hp["pos"] as Vector2) + Vector2(float(off[0]), float(off[1]))}
	if str(hp["id"]) != "":
		places.advance()   # 거점으로 돌아와도 나들이 하나가 끝난 것
	load_map(camp_map, hp["pos"] if str(hp["id"]) != "" else Vector2.INF)
	var near := nav.nearest_walkable(portal["at"], 4.0)
	if near != Vector2.INF:
		portal["at"] = near
	events.push(&"recall_done", {"from": from_map, "name": place_name, "portal": portal["at"], "home": str(hp["name"])})


## 돌아가는 문이 지금 지도에 서 있나.
func portal_here() -> bool:
	return not portal.is_empty() and map.id == str(portal.get("home", data.str_of("world.start_map")))


## 야영지의 돌아가는 문에 들어가면 떠난 자리로(그 지도 상태 그대로). 문은 쓰면 닫힌다.
func _check_portal() -> void:
	if not portal_here() or _exit_cool > 0.0:
		return
	var at: Vector2 = portal["at"]
	var r := data.num("recall.portal_r")
	if not _wants_exit("portal", at, r):
		return
	exit_want = ""
	var to_map := str(portal["map"])
	var to_pos: Vector2 = portal["pos"]
	var nm := str(portal["name"])
	portal = {}
	events.push(&"portal_used", {"to": to_map, "name": nm})
	_pending_map = to_map
	_pending_arrive = to_pos
	_pending_restore = true


var _pending_restore := false
## 던전 id → {map, at}: 그 던전에 마지막으로 들어간 출구가 정한 돌아갈 자리(_check_exits)
var return_point: Dictionary = {}


## 지금 지도의 적·무리 상태를 접어 둔다(귀환으로 떠날 때).
func _stash_map() -> void:
	_stash[map.id] = {"enemies": enemies.duplicate(), "by_id": _by_id.duplicate(), "packs": _packs.duplicate(),
		"due": _due.duplicate(), "specs": _pack_specs.duplicate(), "down_t": _pack_down_t.duplicate(), "pzone": _pack_zone.duplicate(), "hordes": hordes.done.duplicate(), "bells": bells.save(), "laws": laws.save()}


## 지도 바꾸기(던전 입구 등). 플레이어는 새 지도의 시작점으로.
func load_map(map_id: String, arrive := Vector2.INF) -> void:
	map = data.map(map_id)
	visited[map.id] = true
	if map.id == data.str_of("world.start_map"):
		Prologue.finish(self)
	nav = NavGrid.for_map(map, data.num("world.nav_cell"), data.num("world.clearance"))
	_apply_doors()
	player.nav = nav
	safe_r = float(data.section("spawn").get("npc_guard", 10.0))
	entry_spots = Spawner.entrance_spots(map, nav)
	# 보스가 선 자리 둘레의 입구·등불은 지키는 자리가 아니다: 외성 보루 옥탑처럼 올라오면 바로 싸움터인 곳에서 보스가 못 덤볐다
	for mk in map.markers_of("reward"):
		if str(mk.get("reward", "")) == "boss":
			var at := MapDef.marker_pos(mk)
			entry_spots = entry_spots.filter(func(q: Vector2) -> bool: return q.distance_to(at) > entry_r + 8.0)
	entry_r = float(data.section("spawn").get("entrance_guard", 16.0))
	_grow = data.section("spawn").get("pack_grow", {})
	_max_awake = int(data.section("spawn").get("max_awake", 2)) if map.kind == "field" else 99
	var start_at := map.spawn if arrive == Vector2.INF else arrive
	if map.kind == "dungeon" and arrive == Vector2.INF:
		# 던전에서 밝힌 등불이 있으면 다음엔 거기서 시작(지름길, 핵심 루프 10-2)
		for mk in map.markers_of("lamp"):
			if is_lamp_lit(str(mk["id"])):
				start_at = MapDef.marker_pos(mk) + Vector2(1.5, 1.5)
	var start := nav.nearest_walkable(start_at, 6.0)
	if start == Vector2.INF and arrive != Vector2.INF:   # 길목 가장자리로 넘어와 6m 안에 설 곳이 없다: 시작 자리로 튀지 않고 길목 안으로 들인다
		start = nav.nearest_walkable(start_at, 24.0)
	player.place(start if start != Vector2.INF else map.spawn)
	player.attack_target = -1
	_pending.clear()
	_enemy_pending.clear()
	_enemy_walls.clear()
	waves.clear()
	combat.clear()
	device.clear()
	if tree != null:
		tree.reset()
	uniq.reset()
	_blade_hit.clear()
	_gap_hit.clear()
	recall_t = -1.0
	hordes.reset()
	if _pending_restore and _stash.has(map.id):
		_restore_map(_stash[map.id])
		hordes.done = (_stash[map.id] as Dictionary).get("hordes", {})
	else:
		_spawn_enemies()
	_fit_entries()
	turns.reset()
	kindle.reset(player)
	if _pending_restore and _stash.has(map.id):
		bells.restore(self, (_stash[map.id] as Dictionary).get("bells", {}))
		laws.restore(self, (_stash[map.id] as Dictionary).get("laws", {}))
	else:
		bells.reset(self)
		laws.reset(self)
	_pending_restore = false
	_stash.erase(map.id)
	rules.load_map(self)
	foe_rules.load_map(self)
	_exit_cool = 1.0
	exit_want = ""
	_exit_hint = ""
	zone_id = ""
	_boss_door = Vector2.INF
	thr.on_map()
	places.on_map()   # 상단·떠돌이 자리(항목 목록보다 먼저 정한다)
	inter.load_map(self)
	troops.reset()
	watch.on_load(self)
	end_talk("map")
	loot.clear()
	var walked := _walked
	_walked = false
	if map.kind == "field" and player.growth != null and not walked:
		player.growth.restocks += 1   # 행상인 물건 바뀜(g1.3.198 — 야영지가 있는 들판으로 돌아올 때마다)
	events.push(&"map_loaded", {"id": map.id, "name": map.name, "depth": map.depth, "about": map.about, "walked": walked})
	_check_zone()


## 들판의 다음 장으로 걸어 넘어가기(표식 type "walk"): 같은 들판을 이은 장끼리는 좌표가 하나라 선 자리 그대로 이어 걷는다.
## 선(at)을 dir 쪽으로 half 안에서 넘으면 바뀐다. 두 장의 선은 6m 어긋나 있어 경계에서 서성여도 되풀이해 넘어가지 않는다.
## 떠난 장의 적은 그대로 두고 돌아오면 떠날 때 모습이다. 던전 문·귀환문은 여전히 눌러야 넘어간다.
func _check_walks() -> void:
	if _exit_cool > 0.0 or _pending_map != "":
		return
	for mk in map.markers_of("walk"):
		var d := player.pos - MapDef.marker_pos(mk)
		var dir := Vector2(float(mk["dir"][0]), float(mk["dir"][1]))
		if d.dot(dir) < 0.0 or d.dot(dir) > 12.0 or absf(d.dot(dir.orthogonal())) > float(mk["half"]):
			continue
		if Prologue.holds_road(self):
			_exit_cool = 4.0
			events.push(&"recall_denied", {"why": "수레와 사람들이 아직 뒤에 있습니다"})
			return
		_pending_map = str(mk["to"])
		_pending_arrive = player.pos
		_stash_map()
		_pending_restore = true
		_walked = true
		return


## 문·계단·구멍·야영지 귀환문은 닿기만 해서는 넘어가지 않는다(g1.3.193, 성훈 님 12-22 「그냥 비비면 원하지도 않게 다시 돌아가」).
## 넘어가는 법 = 가까이(반지름 + EXIT_KEY_R) 서서 G(상호작용) · 문을 좌클릭/우클릭(그리로 걸어가 닿으면 넘어감).
## 들판끼리 걸어서 이어지는 길만 다르다(_check_walks).
const EXIT_KEY_R := 2.5
const EXIT_CLICK_R := 1.2
var exit_want := ""                  ## 눌러서 가려는 출구 id("portal" = 야영지 귀환문, "" = 없음)
var _exit_hint := ""                 ## 마지막으로 「G — 이름」을 알린 출구(같은 문에 서 있는 동안 한 번만)


## 지금 지도의 출구들 [{id, at, r, name}] (+ 야영지 귀환문).
func exit_spots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mk in map.markers_of("exit"):
		out.append({"id": str(mk.get("id", "")), "at": MapDef.marker_pos(mk), "r": float(mk.get("r", 1.5)), "name": str(mk.get("name", ""))})
	if not portal.is_empty() and map.id == data.str_of("world.start_map"):
		out.append({"id": "portal", "at": portal["at"], "r": data.num("recall.portal_r"), "name": str(portal["name"])})
	return out


## 조건이 걸린 출구가 열렸나. 문 너머에 이미 가 본 저장은 늘 연다(g1.3.316 고대 문).
func exit_open(mk: Dictionary) -> bool:
	if str(mk.get("bar", "")) != "" and happened(str(mk["bar"])):   # 안에서 빗장을 질렀다(이미 들어가 본 문도 닫힌다)
		return false
	var need := str(mk.get("need", ""))
	if need == "" or flags.has(need) or visited.has(str(mk.get("to", ""))):
		return true
	# 이야기가 아직 게임에 없는 문(12-25: 4막부터 지도 26장이 이 때문에 닿지 않았다). 퀘스트가 들어오면 저절로 다시 잠긴다. 레벨 문턱은 그대로 막는다
	return need.begins_with("q_") and not (quests.cfg["quests"] as Dictionary).has(need.get_slice(".", 0))


## 닫힌 출구를 눌렀을 때 한 줄: 까닭(say) + 다음 할 일. 그 문의 퀘스트를 하는 중이면 지금 할 일, 아직이면 hint.
func exit_shut_text(mk: Dictionary) -> String:
	var out := str(mk.get("say", "아직 갈 수 없습니다"))
	if str(mk.get("bar", "")) != "" and happened(str(mk["bar"])):
		return out + (" · 할 일: " + quests.todo() if quests.scene == "" else "")
	if quests.cur != str(mk["need"]):
		return out + (" · " + str(mk["hint"]) if mk.has("hint") else "")
	return out + (" · 할 일: " + quests.todo() if quests.scene == "" else "")


## 이 출구를 막고 있는 보스(g1.3.241 문지기는 몸으로, 다른 보스는 제 방의 bars m 안 문을). 살아 있는 동안은 지나갈 수 없다. 없으면 null.
func exit_keeper(at: Vector2) -> Enemy:
	for e in enemies:
		if e.manner == null or e.state == Enemy.State.DEAD:
			continue
		if e.manner.post != Vector2.INF and e.manner.post.distance_squared_to(at) < 0.25:
			return e
		if e.home.distance_to(at) < float(e.manner.cfg.get("bars", 0.0)):   # 제 방에서 더 깊이 가는 길(g1.3.243): 싸우다 문을 눌러 나가 버리던 것
			return e
	return null


## 잠긴 출구 앞에 손댈 것(안에서 닫힌 문의 자물쇠 등)이 있으면 G는 그것부터다. 출구가 G를 가로채면 문을 열 길이 없어진다.
func _hand_before_door(id: String) -> bool:
	for mk in map.markers_of("exit"):
		if str(mk.get("id", "")) == id:
			if exit_open(mk):
				return false
			var i := inter.nearest(player.pos, float(data.section("interact").get("key_r", 3.5)))
			return i >= 0 and str(inter.items[i]["what"]) != "npc"
	return false


func _exit_input(cmd: PlayerCmd) -> PlayerCmd:
	var spots := exit_spots().filter(func(sp: Dictionary) -> bool:   # 싸우는 중에 문을 눌러 그리로 걸어가 버리지 않게
		var k := exit_keeper(sp["at"])
		return k == null or k.state == Enemy.State.IDLE)
	if spots.is_empty():
		exit_want = ""
		return cmd
	# 가까이 서면 한 번 알림(무슨 키로 어디로 가는지)
	var near := ""
	var near_name := ""
	for sp: Dictionary in spots:
		if player.pos.distance_to(sp["at"]) <= float(sp["r"]) + EXIT_KEY_R:
			near = str(sp["id"])
			near_name = str(sp["name"])
	if near != _exit_hint:
		_exit_hint = near
		if near != "":
			events.push(&"exit_near", {"id": near, "name": near_name})
	if cmd.pressed(&"interact") and near != "" and not _hand_before_door(near):
		exit_want = near
		var c := cmd.copy()
		c.presses.erase(&"interact")   # G로 고른 출구는 이 칸 _check_exits·_check_portal에서 바로 넘어감
		return c
	if (cmd.attack_pressed or cmd.move_pressed) and cmd.target_id < 0:
		for sp: Dictionary in spots:
			if cmd.cursor.distance_to(sp["at"]) <= float(sp["r"]) + EXIT_CLICK_R:
				exit_want = str(sp["id"])
				var c2 := cmd.copy()
				c2.attack_pressed = false
				c2.attack_held = false
				c2.use_id = -1
				c2.move_pressed = true
				c2.cursor = sp["at"]
				return c2
		exit_want = ""
	elif cmd.move_pressed or cmd.attack_pressed or cmd.pressed(&"dash"):
		exit_want = ""
	return cmd


func _wants_exit(id: String, at: Vector2, r: float) -> bool:
	if exit_want != id:
		return false
	var reach := r + (EXIT_KEY_R if _exit_hint == id else 0.0)
	return player.pos.distance_squared_to(at) <= reach * reach


func _check_exits() -> void:
	_exit_cool -= dt
	if _exit_cool > 0.0:
		return
	for mk in map.markers_of("exit"):
		var r := float(mk.get("r", 1.5))
		if _wants_exit(str(mk.get("id", "")), MapDef.marker_pos(mk), r):
			exit_want = ""
			var keeper := exit_keeper(MapDef.marker_pos(mk))
			if keeper != null:
				if time - _locked_hint_t > 4.0:
					_locked_hint_t = time
					events.push(&"locked", {"id": str(mk.get("id", "")), "text": str(keeper.manner.cfg.get("bar_say", "길을 막고 서 있다"))})
				keeper.wake()
				continue
			if not exit_open(mk):
				if time - _locked_hint_t > 4.0:
					_locked_hint_t = time
					events.push(&"locked", {"id": str(mk.get("id", "")), "text": exit_shut_text(mk)})
				continue
			if not thr.may_leave(mk):   # 레벨 문턱(g1.3.240): 경고 뒤 입장·닫힘
				continue
			_pending_map = str(mk["to"])
			if bool(mk.get("keep", false)):
				# 한 던전의 층 사이: 떠난 층의 적을 그대로 두고, 돌아온 층은 떠날 때 모습으로(계단 하나에 적이 되살아나지 않게)
				_stash_map()
				_pending_restore = true
			var arr: Array = mk.get("arrive", [])
			_pending_arrive = Vector2(float(arr[0]), float(arr[1])) if arr.size() == 2 else Vector2.INF
			# 들어온 곳으로 돌아 나오기(지하 필드 g1.3.126): 같은 던전에 들판·지하 필드 두 곳에서 들어갈 수 있다 —
			# 출구에 back_at이 있으면 그 던전의 '위로'(id back) 출구가 이 지도 이 자리로 돌려보낸다
			var ba: Array = mk.get("back_at", [])
			if ba.size() == 2:
				return_point[_pending_map] = {"map": map.id, "at": Vector2(float(ba[0]), float(ba[1]))}
			elif str(mk.get("id", "")) == "back" and return_point.has(map.id):
				var rp: Dictionary = return_point[map.id]
				_pending_map = str(rp["map"])
				_pending_arrive = rp["at"]
			events.push(&"exit_used", {"to": _pending_map, "name": str(mk.get("name", "")), "drop": bool(mk.get("drop", false))})
			return


# ------------------------------------------------------------------ 문·조건(g1.3.178)

## 지도의 문을 지금 상태(연 문은 flags에 남음)대로 길 격자에 맞춘다. 격자는 지도마다 하나를 나눠 쓰므로 들어올 때마다.
func _apply_doors() -> void:
	for dr in map.doors:
		nav.set_gate(str(dr["id"]), MapDef.door_block(dr), not door_open(dr))
	_apply_gates()


## 조건 길(g1.3.201): 부탁을 풀면 치워지는 잔해. 이야기 따라 놓이고 치워지는 소품(tied)도 보일 때만 막는다.
func _apply_gates() -> void:
	for gt in map.gates:
		nav.set_gate(str(gt["id"]), MapDef.gate_block(gt), not happened(str(gt["open"])))
	for i in map.tied.size():
		var pr := map.tied[i]
		nav.set_gate("tied_%d" % i, MapDef.prop_block(pr, MapDef.marker_pos(pr), float(pr["r"])), shown(pr))


func door_open(dr: Dictionary) -> bool:
	return flags.has(map.id + "/" + str(dr["id"]))


func door_by_id(door_id: String) -> Dictionary:
	for dr in map.doors:
		if str(dr["id"]) == door_id:
			return dr
	return {}


## 이 자리에서 문을 열 수 있나. 돌려줌 = "" 열 수 있음, 아니면 까닭 한 줄.
func door_blocked_by(dr: Dictionary, from: Vector2) -> String:
	if str(dr["kind"]) == "watch":
		return str(dr.get("say", "나팔이 울려야 열린다"))
	if str(dr["kind"]) == "seal":
		return "" if flags.has(str(dr.get("need", ""))) else str(dr.get("say", "룬 장막이 막고 있다"))
	var at := MapDef.marker_pos(dr)
	var side := MapShape._vec(dr["from"], "door.from", PackedStringArray()) - at
	return "" if (from - at).dot(side) > 0.0 else str(dr.get("say", "안쪽에서 빗장이 걸려 있다"))


func open_door(door_id: String) -> void:
	var dr := door_by_id(door_id)
	if dr.is_empty() or door_open(dr):
		return
	flags[map.id + "/" + door_id] = true
	nav.set_gate(door_id, MapDef.door_block(dr), false)
	events.push(&"door_opened", {"id": door_id, "name": str(dr.get("name", "")), "pos": MapDef.marker_pos(dr), "kind": str(dr["kind"]), "say": str(dr.get("opened", ""))})


## 조건 하나를 켠다: 그 조건을 기다리던 무리가 서고, 화면은 flag_set 소식으로 등불·장막을 바꾼다.
func set_flag(key: String) -> void:
	if key == "" or flags.has(key):
		return
	flags[key] = true
	events.push(&"flag_set", {"key": key, "map": map.id})
	_apply_gates()
	_spawn_due()
	_lure_away(key)
	_ease_packs(key)
	places.on_flag(key)


## 무리의 ease·end = 조건: ease가 켜지면 싸우다가도 무기를 내리고 제자리로 돌아가 서고, end가 켜지면 선 채로 멈춘다(공방의 제7호, 부탁 q_s05).
func _ease_packs(key: String) -> void:
	for pi: int in _packs:
		var pk: Dictionary = _pack_specs.get(pi, {})
		if key in [str(pk.get("ease", "")), str(pk.get("end", ""))]:
			for m: Enemy in _packs[pi]:
				_ease_foe(m, pk, false)


func _ease_foe(m: Enemy, pk: Dictionary, here: bool) -> void:
	m.stands = pk.has("ease")
	if flags.has(str(pk.get("ease", "-"))):
		_drop_enemy_pending(m.id)   # 들고 있던 공격도 거둔다
		m.ease(here)
	m.ended = m.eased and flags.has(str(pk.get("end", "-")))


## 거점의 lure = {flag, n}: 그 조건이 켜지면 무리 n이 자리를 비운다(담 위에서 눈을 끌어 줌 — 대본 q_m03). 이름 있는 적의 무리는 남는다.
func _lured(pk: Dictionary, zid: String, gone: Dictionary) -> bool:
	var lu: Dictionary = (_zone_by_id(zid).get("hold", {}) as Dictionary).get("lure", {})
	if lu.is_empty() or not flags.has(str(lu["flag"])) or int(gone.get(zid, 0)) >= int(lu["n"]):
		return false
	return not _has_name(pk)


static func _has_name(pk: Dictionary) -> bool:
	return pk["mobs"].any(func(m: Dictionary) -> bool: return str(m.get("rank", "")) != "")


## 지금 서 있는 무리 가운데 멀리(화면 밖) 있고 싸우지 않는 것부터 빠져나간다.
func _lure_away(key: String) -> void:
	for z in map.zones:
		var lu: Dictionary = (z.get("hold", {}) as Dictionary).get("lure", {})
		var zid := str(z["id"])
		if lu.is_empty() or str(lu["flag"]) != key or is_freed(zid):
			continue
		var far: Array[Vector2] = []   # (거리, 무리 번호)
		for pi: int in _pack_zone:
			if _pack_zone[pi] != zid or not _pack_specs.has(pi) or _has_name(_pack_specs[pi]):
				continue
			var near := INF
			for m: Enemy in _packs.get(pi, []):
				if m.alive and m.state != Enemy.State.DEAD:
					near = minf(near, m.pos.distance_to(player.pos) if m.state == Enemy.State.IDLE else 0.0)
			if near != INF and near > LURE_FAR:
				far.append(Vector2(near, pi))
		far.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
		for k in mini(int(lu["n"]), far.size()):
			var pi := int(far[k].y)
			for m: Enemy in _packs[pi]:
				m.alive = false
				_by_id.erase(m.id)
				enemies.erase(m)
				active.erase(m)
			_packs.erase(pi)
			_pack_specs.erase(pi)
			_pack_down_t.erase(pi)
			_pack_zone.erase(pi)


const LURE_FAR := 15.0
const RUSH_LEASH := 90.0   ## 몰려오는 무리(rush)가 나온 자리에서 쫓아가는 거리


func _spawn_due() -> void:
	var left: Array[Dictionary] = []
	for d in _due:
		var pk: Dictionary = d["pk"]
		if happened(str(pk["need"])):
			_pack_specs[d["pi"]] = pk
			_pack_zone[d["pi"]] = str(map.zone_at(pk["at"]).get("id", ""))
			_spawn_pack(d["pi"], pk)
			for e: Enemy in _packs[d["pi"]]:
				rules.post_crew(e)   # 지도를 열 때가 아니라 이제 섰으니 싸움 자리의 물건(관·도관·성소의 등…)도 이제 놓는다(g1.3.705)
			if pk.has("rush") and not (_packs[d["pi"]] as Array).is_empty():
				wake_pack(_packs[d["pi"]][0])
		else:
			left.append(d)
	if left.size() < _due.size():
		_fit_entries()   # 나중에 선 무리도 제집 앞까지는 쫓아올 수 있게
	_due = left


## 꺼진 등불(표식 type "lamp")에 가까이 가면 밝힌다 → 귀환 지점이 되고 소식(lamp_lit)을 낸다.
## 처음부터 켜진 등불(lit: true, 야영지 등)은 건너뛴다.
func _check_lamps() -> void:
	if Prologue.active(self):
		return
	for mk in map.markers_of("lamp"):
		if bool(mk.get("lit", false)):
			continue
		var key := map.id + "/" + str(mk["id"])
		if lit_lamps.has(key):
			continue
		var r := float(mk.get("r", 2.6))
		var hz := str(mk.get("hold", ""))
		if hz != "" and not is_freed(hz):
			# 약탈단이 지키는 등불: 거점을 되찾기 전엔 밝혀지지 않는다(다가가면 15초에 한 번 알림)
			if player.pos.distance_squared_to(MapDef.marker_pos(mk)) <= r * r \
					and time - float(_hold_hint_t.get(hz, -99.0)) > 15.0:
				_hold_hint_t[hz] = time
				events.push(&"hold_locked", {"id": hz, "name": str(_zone_by_id(hz).get("name", "")), "left": hold_left(hz)})
			continue
		if player.pos.distance_squared_to(MapDef.marker_pos(mk)) <= r * r:
			lit_lamps[key] = true
			player.set_lamps(lit_lamps.size())
			player.refill_flask()
			events.push(&"lamp_lit", {"id": str(mk["id"]), "name": str(mk.get("name", "")), "map": map.id})
			places.on_lamp()


## 기록 조각(표식 type "record")에 다가가면 한 번 읽는다 → record_read 소식(화면이 글 한 장을 띄움).
func _check_records() -> void:
	for mk in map.markers_of("record"):
		var key := map.id + "/" + str(mk["id"])
		if records_read.has(key):
			continue
		var r := float(mk.get("r", 2.4))
		if player.pos.distance_squared_to(MapDef.marker_pos(mk)) <= r * r:
			records_read[key] = true
			texts_read[key] = true
			events.push(&"record_read", {"id": str(mk["id"]), "title": str(mk.get("title", "")),
				"text": str(mk.get("text", "")), "place": map.name, "count": records_read.size()})


## 작은 심연의 어둠(g1.3.76, 세계 구조 개편안 6장 다음 제안 ② · 기록 「빛 밖에서는 내 목소리가 내 것이 아니다」):
## 빛(빛 결정·밝힌 등불·쉼터) 밖에 있으면 뒤틀린 룬이 몸에 스며 잠식이 찬다(dark.fill_s초에 가득). 가득 차면
## dark.hurt_every초마다 최대 체력의 dark.hurt_frac씩 깎인다 — 다만 dark.floor_frac 밑으로는 안 깎음(잠식만으로는 안 쓰러짐).
## 빛 안에서는 dark.drain_s초에 다 빠진다. 소식: taint_warn(반 넘음) · taint_full · taint_hurt · taint_clear.
func _tick_dark() -> void:
	player.regen_blocked = map.dark and taint >= 1.0
	if not map.dark or player.act == Player.Act.DOWN:
		taint = maxf(0.0, taint - dt / maxf(data.num("dark.drain_s"), 0.1)) if map.dark else 0.0
		return
	if in_light(player.pos):
		taint = maxf(0.0, taint - dt / maxf(data.num("dark.drain_s"), 0.1))
	else:
		taint = minf(1.0, taint + dt / maxf(data.num("dark.fill_s"), 0.1))
	if taint >= 0.5 and not _taint_warned:
		_taint_warned = true
		events.push(&"taint_warn", {})
	if taint >= 1.0:
		if not _taint_full:
			_taint_full = true
			_taint_hurt_t = data.num("dark.hurt_every")
			events.push(&"taint_full", {})
		_taint_hurt_t -= dt
		if _taint_hurt_t <= 0.0:
			_taint_hurt_t = data.num("dark.hurt_every")
			var floor_hp := player.hp_max * data.num("dark.floor_frac")
			var dmg := minf(player.hp_max * data.num("dark.hurt_frac"), player.hp - floor_hp)
			if dmg > 0.0:
				player.hp -= dmg
				events.push(&"taint_hurt", {"amount": dmg})
	elif taint <= 0.0 and (_taint_full or _taint_warned):
		_taint_full = false
		_taint_warned = false
		events.push(&"taint_clear", {})


## 이 자리가 빛 안인가(작은 심연 잠식): 빛 결정(표식 light, 반지름 r) · 밝힌 등불 · 쉼터 · 위로 올라가는 길(반지름 dark.lamp_r).
func in_light(p: Vector2) -> bool:
	if combat != null and combat.lit(p):
		return true   # 직업이 놓은 빛(신호 화살·새벽 화살비·등불 결계·대일몰 불길)
	for mk in map.markers_of("light"):
		var r := float(mk.get("r", 7.0))
		if p.distance_squared_to(MapDef.marker_pos(mk)) <= r * r:
			return true
	var lr := data.num("dark.lamp_r")
	for mk in map.markers_of("lamp"):
		if (bool(mk.get("lit", false)) or lit_lamps.has(map.id + "/" + str(mk["id"]))) \
				and p.distance_squared_to(MapDef.marker_pos(mk)) <= lr * lr:
			return true
	for kind: String in ["rest", "exit"]:
		for mk in map.markers_of(kind):
			if p.distance_squared_to(MapDef.marker_pos(mk)) <= lr * lr:
				return true
	var br := data.num("dark.boss_r")
	for e in active:   # 보스와 싸우는 동안 그 싸움터: 피할 수 없는 피해가 싸움에 얹히지 않는다(g1.3.763, 잿불을 삼킨 것과 군체의 어미 둘레 33m 안에 빛이 없었다)
		if e.rank == "boss" and not e.state in [Enemy.State.DEAD, Enemy.State.IDLE, Enemy.State.RETURN] and p.distance_squared_to(e.home) <= br * br:
			return true
	return false


func is_lamp_lit(lamp_id: String, map_id: String = "") -> bool:
	var mid := map_id if map_id != "" else map.id
	if lit_lamps.has(mid + "/" + lamp_id):
		return true
	var m := map if mid == map.id else data.map(mid)
	for mk in m.markers_of("lamp"):
		if str(mk["id"]) == lamp_id:
			return bool(mk.get("lit", false))
	return false


## 지금 지도의 귀환 지점(시작점 + 밝힌 등불) 위치.
func return_points() -> Array[Vector2]:
	var out: Array[Vector2] = [map.spawn]
	for mk in map.markers_of("lamp"):
		if is_lamp_lit(str(mk["id"])):
			out.append(MapDef.marker_pos(mk))
	out.append_array(places.return_points())
	return out


func _check_zone() -> void:
	var z := map.zone_at(player.pos)
	var zid := str(z.get("id", ""))
	if zid != "" and zid != zone_id:
		zone_id = zid
		var left := hold_left(zid) if z.has("hold") and not is_freed(zid) else -1
		events.push(&"zone_entered", {"id": zid, "name": str(z["name"]), "hold_left": left, "freed": is_freed(zid)})
		places.on_zone(zid)
	if map.kind == "field" and Spawner._camp_zone(map, z):
		_camp_t = time


## 1초마다 줄어든 무리를 살펴 다시 놓는다(규칙 C). 무리 수만큼만 훑으므로 가볍다.
func _check_respawn() -> void:
	if map.kind != "field" or _pack_specs.is_empty() or not map.buildings.is_empty() or not map.watch.is_empty():   # 지상 던전(수도원 g1.3.178·외성 보루 g1.3.336)은 나갔다 와야 다시 선다
		return
	_respawn_t -= dt
	if _respawn_t > 0.0:
		return
	_respawn_t = 1.0
	var s := data.section("spawn")
	var wait := float(s.get("respawn_time", 300.0))
	var far := float(s.get("respawn_far", 32.0))
	for pi: int in _pack_specs:
		var members: Array = _packs.get(pi, [])
		var down := false
		var resting := true
		for m: Enemy in members:
			if m.state == Enemy.State.DEAD or not m.alive:
				down = true
			elif m.state != Enemy.State.IDLE:
				resting = false
		if not down:
			continue
		if not _pack_down_t.has(pi):
			_pack_down_t[pi] = time
		var t0: float = _pack_down_t[pi]
		if not (time - t0 >= wait or _camp_t > t0):
			continue
		var pk: Dictionary = _pack_specs[pi]
		if not resting or player.pos.distance_to(pk["at"]) < far:
			continue
		for m: Enemy in members:
			m.alive = false
			_by_id.erase(m.id)
			enemies.erase(m)
			active.erase(m)
		_pack_down_t.erase(pi)
		_spawn_pack(pi, pk)
		events.push(&"pack_respawned", {"pack": pi, "at": pk["at"], "count": (_packs[pi] as Array).size()})


# ------------------------------------------------------------------ 몹·전투(g1.3.0)

func pack_of(pack: int) -> Array:
	return _packs.get(pack, [])


func enemy_by_id(eid: int) -> Enemy:
	return _by_id.get(eid)


## 무리 하나가 깨면 무리 전체가 쫓아온다(설계서 4장 무리 인식).
func wake_pack(e: Enemy) -> void:
	_active_t = 0
	var members: Array = _packs.get(e.pack, [e])
	if not _awake.has(e.pack):   # 같은 틱에 깨는 무리도 세어 둔다(can_wake)
		_awake[e.pack] = true
		_awake_n += members.size()
	for m: Enemy in members:
		m.wake()


## 몹 하나를 바로 놓는다(시험·연출용). 무리는 혼자.
func add_enemy(kind: String, at: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(kind, data.section("enemies")[kind], at)
	e.pack = -100 - _next_id   # 지운 뒤에도 겹치지 않는 번호
	_register(e)
	enemies.append(e)
	active.append(e)
	_by_id[e.id] = e
	_packs[e.pack] = [e]
	return e


func _spawn_enemies() -> void:
	enemies.clear()
	active.clear()
	_active_t = 0
	shots.clear()
	_by_id.clear()
	_packs.clear()
	_pack_specs.clear()
	_pack_down_t.clear()
	_pack_zone.clear()
	_due.clear()
	_named_i = 0
	_camp_t = -1.0
	if not spawn_enabled:
		return
	var packs := Spawner.packs_for(map, nav, data, rng, player.growth.level if player != null and player.growth != null else 1)
	_lv_far = 1.0
	for pk: Dictionary in packs:
		_lv_far = maxf(_lv_far, (pk["at"] as Vector2).distance_to(map.spawn))
	var arenas := _arenas(packs)
	var lured := {}   # 구역 → 이미 빠져나간 무리 수
	for pi in packs.size():
		var zid := str(map.zone_at(packs[pi]["at"]).get("id", ""))
		if _in_arena(packs[pi], arenas):
			continue
		if is_freed(zid):
			continue   # 되찾은 거점: 약탈단 무리는 다시 서지 않는다
		if _lured(packs[pi], zid, lured):
			lured[zid] = int(lured.get(zid, 0)) + 1
			continue
		if str(packs[pi].get("need", "")) != "" and not happened(str(packs[pi]["need"])):
			_due.append({"pi": pi, "pk": packs[pi]})
			continue
		_pack_specs[pi] = packs[pi]
		_pack_zone[pi] = zid
		_spawn_pack(pi, packs[pi])
	events.push(&"enemies_spawned", {"count": enemies.size(), "packs": packs.size()})


## 보스가 싸우는 자리(g1.3.303): 보통 무리가 끼어들면 보스의 몸짓과 바닥 예고가 묻힌다. 보스가 스스로 부르는 졸개는 그대로다.
const ARENA_R := 22.0
const ARENA_MID_R := 21.0   ## 중간 보스(이름 있는 적의 맨 위 등급) 자리: 깨우는 거리 밖까지(g1.3.313, 15m에선 옆 무리가 함께 몰려왔다)


## 비워 둘 자리들: (x, y, 반지름).
func _arenas(packs: Array) -> PackedVector3Array:
	var foes: Dictionary = data.section("named")["foes"]
	var out: PackedVector3Array = []
	for pk: Dictionary in packs:
		for m: Dictionary in pk["mobs"]:
			var at: Vector2 = m["at"]
			if str(m.get("rank", "")) == "boss":
				out.append(Vector3(at.x, at.y, ARENA_R))
			elif str((foes.get(str(m.get("named", "")), {}) as Dictionary).get("tier", "")) == "mid":
				out.append(Vector3(at.x, at.y, ARENA_MID_R))
	return out


func _in_arena(pk: Dictionary, arenas: PackedVector3Array) -> bool:
	for m: Dictionary in pk["mobs"]:
		if str(m.get("rank", "")) in ["boss", "named"]:
			return false
	for at in arenas:
		if Vector2(at.x, at.y).distance_to(pk["at"]) < at.z:
			return true
	return false


## 귀환 문으로 돌아왔을 때: 접어 둔 적·무리를 그대로 되돌린다(쫓던 적은 제자리로).
func _restore_map(st: Dictionary) -> void:
	enemies.clear()
	active.clear()
	_active_t = 0
	shots.clear()
	for e: Enemy in st["enemies"]:
		if e.alive and e.state != Enemy.State.DEAD and not e.called:
			enemies.append(e)   # 쓰러진 적은 되돌리지 않는다(무리 기록엔 남아 다시 생김 규칙이 그대로 돈다)
	_by_id = st["by_id"]
	_packs = st["packs"]
	_pack_specs = st["specs"]
	_pack_down_t = st["down_t"]
	_pack_zone = st["pzone"]
	_due.assign(st.get("due", []))
	_camp_t = -1.0
	for e in enemies:
		if e.alive and e.state != Enemy.State.DEAD:
			e.go_home()
	events.push(&"enemies_spawned", {"count": enemies.size(), "packs": _packs.size(), "restored": true})
	_spawn_due()   # 떠나 있는 동안 켜진 조건(등탑에서 큰 등불을 밝히고 뛰어내림)


## 이 구역에 자리를 받은 이름 있는 적(balance named.posts, g1.3.481). 전에는 이름표 없는 자리를 몇 안 되는 이름으로 돌려 채워
## 같은 엘다와 밤을 우는 것이 여덟 곳씩 나왔다.
func _posted(at: Vector2) -> String:
	var here: Dictionary = (data.section("named").get("posts", {}) as Dictionary).get(map.id, {})
	return str(here.get(str(map.zone_at(at).get("id", "")), "")) if not here.is_empty() else ""


## 무리 하나를 처음 배치대로 놓는다(처음 생김·다시 생김 같은 길).
func _spawn_pack(pi: int, pk: Dictionary) -> void:
	var cfg := data.section("enemies")
	var members: Array[Enemy] = []
	for m: Dictionary in pk["mobs"]:
		var kind := str(m["kind"])
		var nid := str(m.get("named", ""))
		if nid == "" and str(m.get("rank", "")) == "named" and str(pk.get("foe_name", "")) == "":
			nid = _posted(m["at"])
			if nid != "":
				kind = str(data.section("named")["foes"][nid]["kind"])
		var e := Enemy.new()
		e.setup(kind, cfg[kind], m["at"])
		var rk := str(m.get("rank", ""))
		var fac := Spawner.voice_of(str(pk.get("faction", map.faction)))
		var names: Array = NAMED_BY_FACTION.get(fac, NAMED_NAMES)
		var nm := ""
		if rk == "named" and str(pk.get("foe_name", "")) != "":
			nm = str(pk["foe_name"])
		elif rk == "named" and nid == "":
			nm = str(names[_named_i % names.size()])   # g1.3.168: 한 지도에 같은 이름 네임드가 둘 서던 것(무리 번호 나머지가 겹침)
			_named_i += 1
		if nid == "" and nm != "":
			nid = _foe_named(nm, kind)   # 이름이 정해진 이의 기술·크기를 그대로(g1.3.232: 짐승이 사람·거인 기술을 빌려 썼다)
		if nid != "":
			var nd := data.section("named")
			var foe: Dictionary = nd["foes"][nid]
			e.apply_named(nid, foe, nd["tiers"][str(foe["tier"])])
		else:
			e.apply_rank(rk, data.section("spawn"), map.boss_name if rk == "boss" else nm)
		e.least_lv = int(pk.get("lv", 0))
		level_enemy(e, _lv_far)
		if bool(pk.get("near", false)):
			# g1.3.203 입구 가까운 첫 무리: 한두 대에 쓰러지게(썰어 버리는 맛 — 성훈 님 12-22 「나오자마자 바로 죽음」)
			e.hp_max *= float(data.section("spawn").get("near_hp_k", 0.6))
			e.hp = e.hp_max
		if e.post != "" and e.rank == "normal" and str(pk.get("need", "")) != "":
			# 부탁에서 맞서는 조(g1.3.542): 길에서 만나는 조보다 버티고 더 아프다. 예전엔 아홉이 12초 만에 다치지도 않고 쓰러졌다
			var tr := data.section("troops")
			var led: bool = (pk["mobs"] as Array).any(func(o: Dictionary) -> bool: return str(o.get("rank", "normal")) in ["named", "boss"])
			e.hp_max *= float(tr.get("story_hp_led" if led else "story_hp", 1.0))   # 이름 있는 이 곁의 병사는 덜 버틴다(그와의 싸움이 늘어지지 않게)
			e.hp = e.hp_max
			e.dmg *= float(tr.get("story_dmg", 1.0))
			if e.post == "shield" or e.post == "chief":
				e.poise = true   # 방패와 조장은 맞아도 줄을 지킨다(맞을 때마다 움찔해 한 번도 못 휘두르던 것)
		give_moves(e)
		if e.rank == "normal":
			e.share = float(pk.get("share", 1.0))
		e.pack = pi
		e.faction = fac
		e.dark_bound = map.kind == "field" and str(pk.get("faction", map.faction)) in ["dead", "sunken", "post"] and not bool(pk.get("rush", false))   # 불빛을 보고 몰려온 이야기의 무리는 빛 앞에서 물러서지 않는다
		if bool(pk.get("rush", false)):   # 덤벼들던 무리가 나온 자리에서 스물몇 걸음 만에 돌아서, 막을 적이 안 오던 것(대성당 본당, g1.3.791)
			e.leash = maxf(e.leash, RUSH_LEASH)
		e.facing = float(m.get("facing", 0.0))
		e.home_facing = e.facing
		_stand_guard(e)
		e.prev_facing = e.facing
		_register(e)
		enemies.append(e)
		active.append(e)
		_by_id[e.id] = e
		members.append(e)
		_ease_foe(e, pk, true)
		if turns.covers(map.id, str(_pack_zone.get(pi, ""))):
			turns.enlist(e)
		if bool(pk.get("still", false)) and e.post == "":   # 징발군은 줄지어 서 있어도 다가오면 알아본다(g1.3.542)
			e.aggro = -1.0   # 다가가도 돌아보지 않는다. 하나를 건드리면 무리째 깬다
	# 배회 무리(g1.3.38): 앞 개체가 집 둘레를 천천히 돌아다니고, 나머지는 그 곁을 따라 걷는다
	var wander := float(pk.get("wander", 0.0))
	if wander > 0.0 and not members.is_empty():
		members[0].wander_r = wander
		for k in range(1, members.size()):
			members[k].leader = members[0]
	_packs[pi] = members


## 이름과 몸이 맞는 정해진 네임드(balance named.foes)의 이름표. 없으면 "".
func _foe_named(nm: String, kind: String) -> String:
	var foes: Dictionary = data.section("named")["foes"]
	for k: String in foes:
		if str(foes[k]["name"]) == nm and str(foes[k]["kind"]) == kind:
			return k
	return ""


## 플레이어 타격 순간: 부채꼴 안 적을 모두 벤다(공간 해시로 후보만).
func _resolve_player_strike() -> void:
	var h: Dictionary = player.combo_hits[player.strike]
	var last := player.strike == player.combo_hits.size() - 1
	if last and tree != null:
		tree.on_combo_last()   # 되치는 마무리(힘 40 나)
	if h.has("proj"):
		_fire_combo(h)
		return
	var rng_m := float(h["range"]) * player.ember_reach()
	var half := deg_to_rad(float(h["arc"])) * 0.5
	var knock := float(h.get("knock", 0.0))
	var hit_n := 0
	var killed := 0
	for c in hash.query(player.pos, rng_m + player.radius, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		var d := e.pos - player.pos
		if d.length() - e.radius > rng_m + player.radius:
			continue
		if d.length_squared() > 0.04 and absf(angle_difference(player.swing_dir.angle(), d.angle())) > half + atan2(e.radius, d.length()):
			continue
		var is_crit := rng.chance(player.crit)
		var amount := player.base_dmg * float(h["mul"]) * player.dmg_mul() * (player.crit_k(e) if is_crit else 1.0) * combat.dmg_k(e) * out_k(e, "combo", &"")
		var dir := d.normalized() if d.length_squared() > 1e-6 else player.swing_dir
		var died := e.take_hit(amount, dir, knock)
		if not died:
			died = _wound_hit(e, 0, &"combo")   # 쌍도끼: 평타도 상처를 냄
		wake_pack(e)
		hit_n += 1
		dmg_by["combo"] = float(dmg_by.get("combo", 0.0)) + amount
		events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": is_crit, "pos": e.pos, "dir": dir, "died": died,
			"combo": player.strike})
		uniq.on_hit(e, "combo")
		if died:
			killed += 1
			_on_kill(e, dir)
		if is_crit and tree != null:
			tree.on_crit(e, amount, "combo", &"", died)   # 튀는 치명타(민첩 4·28 가)
	inter.strike(self, "cone", player.pos, player.swing_dir, Vector2.ZERO, Vector2.ZERO, rng_m + player.radius, half, 1)
	combat.wall_struck(player.pos + player.swing_dir * rng_m * 0.5, rng_m * 0.5 + player.radius, &"combo")   # 천벽: 평타도 벽을 쏟음
	laws.struck(self, player.pos + player.swing_dir * rng_m * 0.5, rng_m * 0.5 + player.radius, &"combo")
	laws.echo(self, {"shape": "cone", "length": rng_m + player.radius, "angle": float(h["arc"]), "mul": float(h["mul"]), "knock": knock}, player.pos, player.swing_dir,
		player.pos + player.swing_dir * rng_m * 0.5, rng_m * 0.6)
	combat.combo_echo(player.pos, player.swing_dir)   # 남은 거신의 팔(거신의 팔 a2): 평타마다 함께 휘두름
	if hit_n > 0:
		player.add_ember(1)
		var cb := data.section("combo")
		player.add_rune(minf(float(cb["rune_gain"]) + float(cb["rune_extra"]) * float(hit_n - 1), float(cb["rune_max"])) * player.refill_k())
	events.push(&"swing", {"combo": player.strike, "dir": player.swing_dir, "hits": hit_n, "kills": killed})
	combat.read_glyphs_in(player.pos + player.swing_dir * rng_m * 0.5, rng_m * 0.5, &"combo")
	# 자동 1 · 잔영 베기: 3타째마다 룬빛 칼 잔상이 같은 궤적을 조금 늦게 한 번 더 벤다
	if auto_ready("afterimage") and player.strike == player.combo_hits.size() - 1:
		var ai: Dictionary = data.section("auto")["afterimage"]
		var q := {"shape": "cone", "length": rng_m + player.radius + 0.4, "angle": float(h["arc"]) + 20.0,
			"mul": float(h["mul"]) * float(ai["mul_k"]), "knock": float(ai.get("knock", 0.0))}
		_pending.append({"t": float(ai["delay"]), "p": q, "origin": player.pos, "dir": player.swing_dir,
			"src": "auto", "key": &"afterimage", "kind": "afterimage"})
		events.push(&"auto_afterimage", {"pos": player.pos, "dir": player.swing_dir, "delay": float(ai["delay"])})


## 활·지팡이 평타(g1.3.113): 부채꼴 대신 화살·룬 탄을 쏜다. 룬빛은 맞힌 순간(ClassCombat). 마지막 타면 메아리 화살 룬.
func _fire_combo(h: Dictionary) -> void:
	var p: Dictionary = (h["proj"] as Dictionary).duplicate()
	p["mul"] = float(h["mul"])
	p["knock"] = float(h.get("knock", 0.0))
	var from := player.pos + player.swing_dir * 0.5
	var shot := combat.fire(from, player.swing_dir, p, "combo", &"combo")
	if device.two_beat():
		shot["reads"] = player.strike == player.combo_hits.size() - 1   # 마지막 큰 탄만 문자를 읽음
	laws.echo_shot(self, p, from, player.swing_dir)
	events.push(&"swing", {"combo": player.strike, "dir": player.swing_dir, "hits": 0, "kills": 0, "ranged": true})
	if auto_ready("afterimage") and player.strike == player.combo_hits.size() - 1:
		var ai: Dictionary = data.section("auto")["afterimage"]
		var q := p.duplicate()
		q["mul"] = float(h["mul"]) * float(ai["mul_k"])
		q["knock"] = float(ai.get("knock", 0.0))
		q["mark"] = false
		q["rune"] = 0.0
		q["style"] = "shadow_" + str(p.get("style", "arrow"))
		_pending.append({"t": float(ai["delay"]), "proj": q, "origin": from, "dir": player.swing_dir, "src": "auto",
			"key": &"afterimage", "kind": "afterimage"})
		events.push(&"auto_afterimage", {"pos": player.pos, "dir": player.swing_dir, "delay": float(ai["delay"]), "ranged": true})


## 세 번째는 두 번(패시브 지능 40 가, Player.twin_now): 그 차례의 기술은 판정마다 gap초 뒤 k배로 한 번 더 — 룬빛·대기·셈 없음,
## 맺음 기술은 빼고. how = "p" 판정 · "fan" 화살·탄 · "zone" 바닥. 둘째는 룬 변화·속성 돌이 붙지 않음(quiet — 끝없이 겹치지 않게).
var _twin_cast := -1
func _twin(p: Dictionary, origin: Vector2, dir: Vector2, key: StringName, how: String) -> void:
	if not player.twin_now or key != player.skill_key or tree == null:
		return
	var tw := player.growth.tree_node("int.third_twice")
	if tw.is_empty():
		return
	var q: Dictionary = p.duplicate(true)
	_scale_mul(q, float(tw.get("k", 0.6)) * player.growth.rune_dmg("echo"))
	var pd := {"t": float(tw.get("gap", 0.25)), "origin": origin, "dir": dir, "src": "skill", "key": key, "kind": "twin", "quiet": true}
	pd[how] = q
	_pending.append(pd)
	if _twin_cast != player.cast_n:
		_twin_cast = player.cast_n
		events.push(&"tree_twin", {"key": key, "pos": player.pos, "gap": float(tw.get("gap", 0.25))})


## 평타 한 대(배 mul)의 피해 — 치명 없이, 평타가 받는 배수 그대로(스치는 칼바람·지나간 자리의 폭풍).
func combo_amt(e: Enemy, mul: float) -> float:
	return player.base_dmg * mul * player.dmg_mul() * combat.dmg_k(e) * out_k(e, "combo", &"")


## 큰 칸이 배 mul로 주는 피해(넘쳐흐르는 룬빛) — 치명 없이, 기술·평타·자동 룬 몫 없는 일반 배수만.
func tree_amt(e: Enemy, mul: float) -> float:
	return player.base_dmg * mul * player.dmg_mul() * combat.dmg_k(e) * out_k(e, "tree", &"")


## 되치는 마무리(패시브 힘 40 나): 그 기술의 판정을 k배로 한 번 더(평타 방향·지금 자리, 룬빛·대기·셈·룬 변화 덤 없음). 판정 사이 간격은 그대로.
func echo_skill(key: StringName, k: float) -> void:
	var def: Dictionary = player.skills.get(key, {})
	var sts: Array = player.skill_strikes(def)
	if sts.is_empty():
		return
	var dir := player.swing_dir
	var tgt := enemy_by_id(player.attack_target)
	var aim := tgt.pos if tgt != null and tgt.targetable() else player.pos + dir * 3.0
	var t0 := float((sts[0] as Dictionary).get("t", 0.0))
	for sp: Variant in sts:
		if not sp is Dictionary:
			continue
		var q: Dictionary = (sp as Dictionary).duplicate(true)
		_scale_mul(q, k)
		var shp := str(q.get("shape", "circle"))
		var how := "fan" if shp == "proj" else ("zone" if shp == "zone" else "p")
		var at := aim if bool(q.get("aim", false)) or how == "zone" else player.pos
		var pd := {"t": maxf(float(q.get("t", 0.0)) - t0, 0.0) + 0.05, "origin": at, "dir": dir, "src": "skill", "key": key, "kind": "echo", "quiet": true}
		pd[how] = q
		_pending.append(pd)
	events.push(&"tree_echo", {"key": key, "pos": player.pos, "dir": dir})


## 판정 정의 안의 모든 "mul"(끝 터짐·남는 바닥 등 안쪽까지)에 k를 곱함.
static func _scale_mul(d: Variant, k: float) -> void:
	if d is Dictionary:
		for key: Variant in (d as Dictionary).keys():
			var v: Variant = d[key]
			if str(key) == "mul" and (v is float or v is int):
				d[key] = float(v) * k
			elif v is Dictionary or v is Array:
				_scale_mul(v, k)
	elif d is Array:
		for v: Variant in d:
			if v is Dictionary or v is Array:
				_scale_mul(v, k)


## 늦게 터지는 판정 하나를 건다(덫 룬 등 — ClassCombat이 씀).
func add_pending(t: float, p: Dictionary, origin: Vector2, dir: Vector2, src: String, key: StringName, kind: String) -> void:
	_pending.append({"t": t, "p": p, "origin": origin, "dir": dir, "src": src, "key": key, "kind": kind})


## 적 하나에게 피해(화살·탄·자동 칸 공통): 치명타·표식·빛 기둥 배수 · 묶음 · 사건 · 쓰러짐 · 번개 사슬 룬.
func hit_enemy(e: Enemy, mul: float, knock: float, dir: Vector2, src: String, key: StringName, stun := 0.0, sure_crit := false) -> bool:
	var r := auto_rng if src == "auto" else rng
	var cb: float = mods.crit_bonus(e, key) if src == "skill" else 0.0
	var is_crit := r.chance(player.crit + cb) or sure_crit   # sure_crit = 매의 눈(g1.3.189)처럼 반드시 급소
	var amount := player.base_dmg * mul * player.dmg_mul() * (player.crit_k(e) if is_crit else 1.0) * combat.dmg_k(e) * out_k(e, src, key)
	var died := e.take_hit(amount, dir, knock, stun, 0.0, time)
	wake_pack(e)
	dmg_by[src] = float(dmg_by.get(src, 0.0)) + amount
	events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": is_crit, "pos": e.pos, "dir": dir, "died": died,
		"combo": 2 if src != "combo" else 0, "skill": key, "src": src, "auto": key if src == "auto" else &""})
	uniq.on_hit(e, src, amount, key)
	combat.bound_hit(e, src)   # 거수 포박: 사슬에 묶인 적을 치면 둘레로 번개
	if died:
		if src == "skill" or src == "device":   # 불씨를 태운 불꽃 고리도 그 기술이 쓰러뜨린 것(일도양단 불씨 돌려받기)
			mods.on_kill(e, key)
		_on_kill(e, dir)
	if src == "auto" and tree != null:
		tree.on_auto_hit(e, key, amount)
	if src == "skill" and tree != null:
		tree.on_skill_hit(e, amount, key, is_crit)   # 땅울림이 셀 피해(힘 28 나)
	if is_crit and tree != null:
		tree.on_crit(e, amount, src, key, died)   # 튀는 치명타·멈추지 않는 칼(민첩 4·28·40 가)
	if is_crit and src != "auto":
		_crit_chain(e)
	if src == "skill":
		skill_rider(e, key, amount)
	return died


## 자동 · 번개 사슬 룬(사냥꾼): 치명타가 나면 번개가 가까운 적 jumps마리에게 튄다.
func _crit_chain(from: Enemy) -> void:
	var au := data.section("auto")
	if not auto_ready("chain"):
		return
	var ch: Dictionary = au["chain"]
	var pts: Array = [from.pos]
	var done := {from.id: true}
	var at := from.pos
	for k in int(ch.get("jumps", 2)):
		var best: Enemy = null
		var best_d := float(ch.get("range", 6.0))
		for c in hash.query(at, best_d, 1.2):
			var e := c as Enemy
			if e == null or not e.targetable() or done.has(e.id):
				continue
			var dd := e.pos.distance_to(at)
			if dd < best_d:
				best_d = dd
				best = e
		if best == null:
			break
		done[best.id] = true
		pts.append(best.pos)
		_auto_hit(best, float(ch["mul"]), float(ch.get("knock", 0.0)), (best.pos - at).normalized(), &"chain", float(ch.get("stun", 0.0)))
		at = best.pos
	if pts.size() > 1:
		events.push(&"auto_chain", {"pts": pts})


# ------------------------------------------------------------------ 저장(캐릭터 슬롯 — SaveStore)

## 저장할 세계 쪽 상태: 지금 지도 · 자리 · 다녀간 곳 · 밝힌 등불 · 되찾은 거점 · 읽은 기록.
func save_state() -> Dictionary:
	return {"flags": flags.keys(), "map": map.id, "pos": [player.pos.x, player.pos.y], "seed": seed_value, "visited": visited.keys(),
		"lit": lit_lamps.keys(), "freed": freed.keys(), "records": records_read.keys(), "texts": texts_read.keys(),
		"talk_met": talk_met.keys(), "talk_seen": talk_seen.keys(), "places": places.save_state(), "quests": quests.save_state()}


## 저장 지점에서 다시 시작: 지상 들판이면 저장한 자리에서 가장 가까운 귀환 지점(야영지 문 앞·밝힌 등불),
## 던전·작은 심연이면 잿불 야영지(던전은 판마다 다시 생김 — 디아블로4처럼 마을에서 다시 시작).
func load_state(saved: Dictionary) -> void:
	var d := FieldWalk.move_save(saved, data.str_of("world.start_map"))
	for k: Variant in d.get("visited", []):
		visited[str(k)] = true
	for k: Variant in d.get("lit", []):
		lit_lamps[str(k)] = true
	player.set_lamps(lit_lamps.size())
	player.growth.lantern.fit()   # 등 수까지 넣은 뒤에 받은 빛과 맞춰 봄
	for k: Variant in d.get("freed", []):
		freed[str(k)] = true
	for k: Variant in d.get("flags", []):
		flags[str(k)] = true
	for k: Variant in d.get("records", []):
		records_read[str(k)] = true
	for k: Variant in d.get("texts", d.get("records", [])):   # 옛 저장: 읽은 기록만 옮겨 온다(탁본·잔해는 다시 읽으면 남는다)
		texts_read[str(k)] = true
	for k: Variant in d.get("talk_met", []):   # g1.3.176: 만난 사람·읽은 화제(◆ 새 화제 표시가 다시 켜지지 않게)
		talk_met[str(k)] = true
	for k: Variant in d.get("talk_seen", []):
		talk_seen[str(k)] = true
	places.load_state(d.get("places", {}) as Dictionary)
	quests.load_state(d.get("quests", {}) as Dictionary)
	var out := places.was_out
	places.was_out = false   # 지도를 여는 순간 야영지 어귀를 거치는 것은 나들이로 세지 않는다
	var start := data.str_of("world.start_map")
	var mid := str(d.get("map", start))
	var pa: Array = d.get("pos", [])
	var at := Vector2(float(pa[0]), float(pa[1])) if pa.size() == 2 else Vector2.INF
	var pro := flags.has(Prologue.ON) and mid == Prologue.MAP
	if mid != start and not pro and not (GameData.field().has(start) and GameData.field().has(mid) and _lit_on(mid)):
		mid = start   # 들판의 다른 장은 거기 밝힌 등불이 있을 때만 그 장에서 이어 한다
		at = Vector2.INF
	var rs := player.growth.restocks
	load_map(mid)   # 되찾은 거점·밝힌 등불을 알고 무리를 다시 놓는다
	player.growth.restocks = rs   # 껐다 켜는 것만으로 행상인 물건이 바뀌지 않게(g1.3.273)
	if at != Vector2.INF:
		var best := map.spawn
		for rp in return_points():
			if rp.distance_to(at) < best.distance_to(at):
				best = rp
		if pro:
			best = Prologue.revive_spot(self, at)
		var p := nav.nearest_walkable(best + (Vector2(1.5, 1.5) if best != map.spawn else Vector2.ZERO), 6.0)
		player.place(p if p != Vector2.INF else map.spawn)
		_check_zone()
	places.resume(out)


func _lit_on(mid: String) -> bool:
	for k: String in lit_lamps:
		if k.begins_with(mid + "/"):
			return true
	return false


# ------------------------------------------------------------------ 성장(5단계 성장 v2 — Growth)

## 이 자동 칸(그릇 룬)이 지금 터지나: 자동 칸이 켜져 있고(시험 스위치) · 이 직업에 그 칸이 있고 · 그릇에 담겨 있음.
func auto_ready(auto_key: String) -> bool:
	return auto_on and data.section("auto").has(auto_key) and player.growth.vessel_has(auto_key)


## 경험치를 더하고 레벨이 오르면 사건(level_up: 새 레벨·단련 점·새로 열린 칸·그릇 칸).
func gain_xp(v: float) -> void:
	var before := player.level
	var ups := player.add_xp(v)
	if ups <= 0:
		return
	var opened: Array = []
	for k: StringName in Player.SKILL_KEYS:
		var u := player.growth.unlock_level(k)
		if u > before and u <= player.level and player.skills.has(k):
			opened.append(str(k))
	events.push(&"level_up", {"level": player.level, "pos": player.pos, "ups": ups, "pts": player.growth.train_pts(),
		"opened": opened, "vessel": player.growth.vessel_slots()})


## 매 칸: 논 시간 · 세라의 첫 룬(레벨이 되고 야영지 안에 있으면 받음) · 세라의 첫 룬 글자(E 칸이 열린 레벨).
func _tick_growth() -> void:
	var g := player.growth
	g.play_time += dt
	if g.open_all or not in_camp():
		return
	if not g.flags.has("sera_gift") and g.level >= int(g.cfg.get("rune_gift_lv", 3)) and not quests.holds_gift():
		g.flags["sera_gift"] = true
		give_class_rune("sera_gift")
	if g.level >= g.unlock_level(&"skill_e"):
		letter_found("sera", {})


## 이야기 속에서 세라가 건네는 첫 룬과 첫 글자(q_m02 끝, g1.3.275). 이미 받았으면 그것은 건너뛴다.
func sera_gift() -> void:
	var g := player.growth
	if g.open_all:
		return
	if not g.flags.has("sera_gift"):
		g.flags["sera_gift"] = true
		give_class_rune("sera_gift")
	letter_found("sera", {})


## 등불에 걸 룬(balance lantern.runes.*.get)도 같은 자리에서 반드시 하나(사건 lantern_rune).
func _lantern_found(how: String, info: Dictionary) -> void:
	var lan := player.growth.lantern
	for rid: String in lan.ids():
		var gt: Dictionary = lan.rune(rid).get("get", {})
		if lan.owned.has(rid) or str(gt.get("how", "")) != how or not _found_here(gt, info):
			continue
		lan.gain(rid)
		events.push(&"lantern_rune", {"id": rid, "name": str(lan.rune(rid).get("name", rid)), "how": how, "pos": player.pos})


## 얻는 자리(get)가 이 지도·이 물건인가.
func _found_here(gt: Dictionary, info: Dictionary) -> bool:
	for a: Dictionary in gt.get("also", []):   # 같은 것이 있는 다른 자리(g1.3.353: 왕의 다리 비석 · 목책의 비석 조각)
		if str(a["map"]) == base_map_id(map.id) and str(a["id"]) == str(info.get("id", "")):
			return true
	if gt.has("map") and str(gt["map"]) != base_map_id(map.id):   # 던전 두 층은 한 곳으로 친다
		return false
	return not gt.has("id") or str(gt["id"]) == str(info.get("id", ""))


## 룬 글자를 정해진 곳에서 얻는다(g1.3.180, data/runes.json letters.*.get — 성훈 님 12-21 21:20 「글자는 확정, 변형만 무작위」).
## how = sera · stele · altar · named · boss, info = {id(항목·표식 id)}. 이 지도·방법에 맞는 글자 중 아직 없는 것을 준다(사건 glyph_gained).
func letter_found(how: String, info: Dictionary) -> void:
	var g := player.growth
	if g.open_all:
		return
	_lantern_found(how, info)
	var letters: Dictionary = data.runes.get("letters", {})
	for lid: String in letters:
		if lid.begins_with("_") or g.glyphs.has(lid):
			continue
		var lt: Dictionary = letters[lid]
		var gt: Dictionary = lt.get("get", {})
		if str(gt.get("how", "")) != how:
			continue
		if not _found_here(gt, info):
			continue
		g.glyphs.append(lid)
		var form: Dictionary = {}
		for d: Dictionary in data.skill_pool(player.class_id).values():
			if str(d.get("letter", "")) == lid:
				form = d
		events.push(&"glyph_gained", {"id": lid, "name": str(lt.get("name", lid)), "gloss": str(lt.get("gloss", "")),
			"desc": str(lt.get("desc", "")), "how": how, "form": str(form.get("name", "")), "pos": player.pos})


## 첫 거점 해방·첫 네임드·첫 보스 = 그릇 룬 하나(탐험으로 얻는 빛 — 성장 v2 2-1).
func _on_first_kill(e: Enemy) -> void:
	var g := player.growth
	if g.open_all:
		return
	var src := ""
	if e.rank == "named" and not g.flags.has("first_named"):
		src = "first_named"
	elif e.rank == "boss" and not g.flags.has("first_boss"):
		src = "first_boss"
	if src == "":
		return
	g.flags[src] = true
	give_class_rune(src)


## 이 직업의 아직 없는 다음 그릇 룬을 준다(사건 rune_gained: id·이름·어디서·담겼나). 다 가졌으면 빛 조각으로.
func give_class_rune(source: String) -> void:
	var g := player.growth
	var au := data.section("auto")
	var id := g.next_rune(au.keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_")))
	if id == "":
		var n := int(g.cfg.get("dup_shards", 25))
		g.add_shards(n)
		events.push(&"shards_gained", {"n": n, "pos": player.pos, "source": source})
		return
	g.give_rune(id)
	var key := id.get_slice(".", 1)
	var def: Dictionary = au.get(key, {})
	events.push(&"rune_gained", {"id": id, "key": key, "name": str(def.get("name", key)), "desc": str(def.get("desc", "")),
		"source": source, "in_vessel": g.vessel.has(id), "pos": player.pos})


## 이 지도에서 적 레벨 범위 [낮음, 높음](data/world.json 마디의 lv — 세계 구조가 정한 값을 읽기만).
func map_lv_range(map_id: String) -> Vector2i:
	var r: Variant = GameData.map_levels().get(map_id, null)
	if r is Vector2i:
		return r
	# 던전 아래층(g1.3.181, id_f2): 세계 구조 마디는 던전 하나 — 윗층이 낮음~높음을 다 쓰고, 아래층은 높음에 머문다
	# (예전 한 층 던전의 보스 자리 레벨과 같게 — 밸런스는 그대로, 길만 길어짐)
	var base: Variant = GameData.map_levels().get(base_map_id(map_id), null)
	if base is Vector2i:
		return Vector2i((base as Vector2i).y, (base as Vector2i).y)
	return Vector2i(1, 1)


## 층 지도의 첫 층 id(dungeon_01_f2 → dungeon_01). 층이 아니면 그대로.
static func base_map_id(map_id: String) -> String:
	var k := map_id.rfind("_f")
	if k > 0 and map_id.substr(k + 2).is_valid_int():
		return map_id.substr(0, k)
	return map_id


## 적 레벨을 정하고 체력·피해를 키운다: 지도 범위 안에서 들어온 곳(시작점)에서 멀수록 높음, 네임드 +named_lv, 보스 +boss_lv.
func level_enemy(e: Enemy, far: float) -> void:
	var g: Dictionary = player.growth.cfg
	var r := map_lv_range(map.id)
	var t := clampf(e.home.distance_to(map.spawn) / maxf(far, 1.0), 0.0, 1.0)
	var lv := r.x + roundi(float(r.y - r.x) * t)
	var zlv := thr.spawn_lv(e.home)   # 구역마다 레벨이 적힌 지도(g1.3.240)는 거리 대신 그 구역 레벨
	if zlv > 0:
		lv = zlv
	if e.rank == "named":
		lv += int(g.get("named_lv", 1))
	elif e.rank == "boss":
		lv = r.y + int(g.get("boss_lv", 2))
	lv = maxi(lv, e.least_lv)   # 이야기가 낮은 땅에 다시 부른 적(지도 표식·불 지키기의 lv): 그 막의 레벨로 선다
	if e.named_id != "":   # 이야기가 정한 적은 그 이야기의 레벨보다 낮아지지 않는다(g1.3.292)
		lv = maxi(lv, int((data.section("named")["foes"][e.named_id] as Dictionary).get("lv", 0)))
	var hp_lv := float(g.get("enemy_hp_lv", 1.09))
	if e.rank == "normal":   # 보통 적은 더 천천히 단단해진다: 레벨이 오를수록 빨리 쓸리게
		hp_lv = float(g.get("mob_hp_lv", hp_lv))
	var hp_k := pow(hp_lv, float(lv - 1))
	if e.rank == "named":   # 첫 네임드는 짧게(1레벨 early_named배 → early_hurt_until 레벨에 1배, g1.3.221)
		hp_k *= lerpf(float(g.get("early_named", 1.0)), 1.0, clampf(float(lv - 1) / maxf(float(g.get("early_hurt_until", 1)) - 1.0, 1.0), 0.0, 1.0))
	elif e.rank == "elite":   # 초반 정예도 짧게(1레벨 early_elite배 → early_hurt_until 레벨에 1배)
		hp_k *= lerpf(float(g.get("early_elite", 1.0)), 1.0, clampf(float(lv - 1) / maxf(float(g.get("early_hurt_until", 1)) - 1.0, 1.0), 0.0, 1.0))
	var dmg_k := pow(float(g.get("enemy_dmg_lv", 1.065)), float(lv - 1))
	if e.rank == "boss":
		dmg_k *= Enemy.boss_early(lv, data.section("spawn"))
	e.set_level(lv, hp_k, dmg_k)


## 레벨 차 배수: 적이 나보다 d레벨 높으면 주는 피해 −diff_k × d, 받는 피해 +diff_k × d(둘 다 ±diff_cap에서 멈춤).
func _diff(e: Enemy) -> float:
	var g: Dictionary = player.growth.cfg
	return clampf(float(e.level - player.level) * float(g.get("diff_k", 0.04)), -float(g.get("diff_cap", 0.4)), float(g.get("diff_cap", 0.4)))


## 내가 주는 피해에 성장이 곱하는 것: 레벨 차 · 기술 랭크(손 스킬) · 룬 감응(그릇 룬).
func out_k(e: Enemy, src: String, key: StringName) -> float:
	var k := 1.0 - _diff(e)
	if e.bowed():
		k *= bells.bow_dmg()
	var g := player.growth
	if src == "skill":
		var sd: Dictionary = player.skills.get(key, {})
		k *= g.rank_k(key, sd) * float(sd.get("dmg_k", 1.0)) * mods.dmg_k(e, key) * (1.0 + g.gear("skill"))   # 진화·룬 변형 피해 배(ArtForge) · 처형 · 쌓임
		k *= 1.0 + reso_k(skill_fam(key))   # 자동 룬 공명: 그 속성 돌을 낀 기술
	elif src == "auto":
		k *= g.vessel_k() * (1.0 + Gear.capped("vessel", g.gear("vessel"))) * (1.0 + reso_k(auto_fam(key)))
	elif src == "combo":
		k *= 1.0 + g.gear("atk")
	# 장비 룬(g1.3.209 — 시트 04 장비_룬줄): 겨눔(정예·이름 있는 적·보스) · 쓸기(둘레 적 여섯 넘음) · 되받음(회피 뒤 2초)
	if g.gear("elite_dmg") > 0.0 and (e.rank in ["elite", "named", "boss"] or e.heavy()):
		k *= 1.0 + g.gear("elite_dmg")
	if g.gear("crowd_dmg") > 0.0 and crowd_n() > CROWD_N:
		k *= 1.0 + g.gear("crowd_dmg")
	if player.riposte_t > 0.0:
		k *= 1.0 + g.gear("after_dash_dmg")
	if not lamp_pools.is_empty():
		k *= 1.0 + lamp_pool_k(e)   # 자리를 지키는 심지의 빛 웅덩이
	return k * tree.dmg_k(e, src, key)   # 패시브 나무: 힘 길 + 피해 큰 칸(자동 룬이면 더 튀는 자동 룬)을 한데 더한 뒤 한 번


## 자동 룬 공명(12-23 장비 판 8, balance growth.reso): 그릇의 자동 룬 계열 + 낀 기술의 속성 돌 계열을 함께 세어
## 같은 계열 need[i]개 이상이면 그 계열 피해(자동 룬·기술) × (1 + val[i]). 세기는 칸마다 한 번(같은 칸 안에서 바꾸면 reso_dirty).
var _reso := {}
var _reso_at := -99.0

func reso_counts() -> Dictionary:
	if _reso_at == time:
		return _reso
	_reso_at = time
	_reso = {}
	var rc: Dictionary = data.section("growth").get("reso", {})
	var fm: Dictionary = rc.get("fam", {})
	for id: Variant in player.growth.vessel:
		var f := str(fm.get(str(id), ""))
		if f != "":
			_reso[f] = int(_reso.get(f, 0)) + 1
	for k: StringName in Player.SKILL_KEYS:
		var f := skill_fam(k)
		if f != "":
			_reso[f] = int(_reso.get(f, 0)) + 1
	return _reso


func reso_dirty() -> void:
	_reso_at = -99.0


## 그 계열의 공명 덤(문턱 못 넘으면 0).
func reso_k(fam: String) -> float:
	if fam == "":
		return 0.0
	var n := int(reso_counts().get(fam, 0))
	var rc: Dictionary = data.section("growth").get("reso", {})
	var need: Array = rc.get("need", [])
	var val: Array = rc.get("val", [])
	var v := 0.0
	for i in mini(need.size(), val.size()):
		if n >= int(need[i]):
			v = float(val[i])
	return v


## 공명 색(물드는 자동 룬의 바탕 색): 가장 많이 모인 계열(같으면 그릇 앞쪽 자동 룬의 계열 → 기술 차례).
func reso_top() -> String:
	var rc := reso_counts()
	var best := ""
	var fm: Dictionary = (data.section("growth").get("reso", {}) as Dictionary).get("fam", {})
	var order: Array[String] = []
	for id: Variant in player.growth.vessel:
		order.append(str(fm.get(str(id), "")))
	for k: StringName in Player.SKILL_KEYS:
		order.append(skill_fam(k))
	for f: String in order:
		if f != "" and (best == "" or int(rc.get(f, 0)) > int(rc.get(best, 0))):
			best = f
	return best


func auto_fam(key: StringName) -> String:
	var fm: Dictionary = (data.section("growth").get("reso", {}) as Dictionary).get("fam", {})
	return str(fm.get(Growth.rune_id(player.growth.class_id, str(key)), ""))


## 기술의 계열 = 넣은 속성 돌 가운데 가장 센 것("" = 돌 없음).
func skill_fam(key: StringName) -> String:
	var els: Dictionary = (player.skills.get(key, {}) as Dictionary).get("elems", {})
	var best := ""
	for el: String in els:
		if best == "" or float(els[el]) > float(els[best]):
			best = el
	return best


## 자리를 지키는 심지(숨등 유물 lamp.pool, 12-23 장비 판 8): 부은 자리에 빛 웅덩이(flask.lamp pool_r m · pool_t초).
## 안의 적은 내게서 받는 피해 +v(웅덩이끼리 겹쳐도 가장 큰 하나), 안에 선 나는 1초마다 룬빛 pool_rune(겹쳐도 하나).
var lamp_pools: Array[Dictionary] = []

func add_lamp_pool(at: Vector2, v: float) -> void:
	var lc: Dictionary = data.section("flask").get("lamp", {})
	var pool := {"pos": at, "r": float(lc.get("pool_r", 3.0)), "left": float(lc.get("pool_t", 5.0)), "v": v, "rune": float(lc.get("pool_rune", 3.0))}
	lamp_pools.append(pool)
	events.push(&"lamp_pool", {"pos": at, "r": pool["r"], "time": pool["left"], "v": v})


func _tick_lamp_pools(dt: float) -> void:
	if lamp_pools.is_empty():
		return
	var rn := 0.0
	for i in range(lamp_pools.size() - 1, -1, -1):
		var lp: Dictionary = lamp_pools[i]
		lp["left"] = float(lp["left"]) - dt
		if float(lp["left"]) <= 0.0:
			lamp_pools.remove_at(i)
			continue
		if player.pos.distance_to(lp["pos"]) <= float(lp["r"]):
			rn = maxf(rn, float(lp["rune"]))
	if rn > 0.0 and player.act != Player.Act.DOWN:
		player.add_rune(rn * dt)


func lamp_pool_k(e: Enemy) -> float:
	var v := 0.0
	for lp: Dictionary in lamp_pools:
		if e.pos.distance_to(lp["pos"]) - e.radius <= float(lp["r"]):
			v = maxf(v, float(lp["v"]))
	return v


const CROWD_N := 6
const CROWD_R := 6.0
var _crowd_at := -1.0
var _crowd := 0


## 내 둘레 CROWD_R m 안의 살아 있는 적 수(한 틱에 한 번만 셈).
func crowd_n() -> int:
	if _crowd_at == time:
		return _crowd
	_crowd_at = time
	_crowd = 0
	for e: Enemy in enemies:
		if e.targetable() and e.pos.distance_squared_to(player.pos) <= CROWD_R * CROWD_R:
			_crowd += 1
	return _crowd


## 받는 피해 배수(레벨 차).
func in_k(e: Enemy) -> float:
	return 1.0 + _diff(e) if e != null else 1.0


func foe_lv(eid: int) -> int:
	var e := enemy_by_id(eid)
	return e.level if e != null else -1


## 빛 조각을 정수로: 하나가 못 된 나머지는 남겨 두었다가 다음 것과 합친다.
func whole_shards(amount: float) -> int:
	_shard_part += amount
	var n := int(_shard_part + 0.0001)
	_shard_part = maxf(_shard_part - float(n), 0.0)
	return n


## 적 하나를 쓰러뜨렸을 때(평타·스킬·자동 칸 공통): 처치 수 · 숨등에 담기는 빛 · 경험치(레벨이 오르면 level_up 사건).
func _on_kill(e: Enemy, dir: Vector2, depth := 0) -> void:
	kills += 1
	if player != null and player.growth != null:
		player.growth.note_foe(e.kind, e.name, e.rank, e.named_id)
	if e.crack_t > 0.0 and not e.crack_spread.is_empty():   # 천 개의 상처 a 번지는 금: 금 간 적이 쓰러지면 곁 적 n에게 금과 상처
		var sp := e.crack_spread
		var cr := {"t": e.crack_t, "mul": e.crack_mul, "spread": sp, "shatter": e.crack_shatter}
		var n := int(sp.get("n", 4))
		for c in hash.query(e.pos, float(sp.get("r", 4.0)) + 1.2, 1.2):
			var o := c as Enemy
			if n <= 0:
				break
			if o == null or o == e or not o.targetable() or o.crack_t > 0.0 or o.pos.distance_to(e.pos) - o.radius > float(sp.get("r", 4.0)):
				continue
			n -= 1
			var wk: Dictionary = data.kit().get("wounds", {})
			o.add_wound(int(sp.get("add", 2)), int(wk.get("max", 10)), float(wk.get("time", 6.0)))
			o.crack_t = float(cr["t"])
			o.crack_mul = float(cr["mul"])
			o.crack_spread = sp
			o.crack_shatter = cr["shatter"]
			o.crack_key = e.crack_key
			events.push(&"crack_spread", {"from": e.pos, "to": o.pos})
	for dz: Dictionary in combat.zones:   # 끊기지 않는 장단(광란의 장단 a2): 북이 울리는 동안 쓰러뜨릴 때마다 kill_ext초(kill_max까지)
		var dec: Dictionary = dz.get("echo_combo", {})
		if float(dec.get("kill_ext", 0.0)) > 0.0 and float(dz["left"]) > 0.0:
			var kadd := minf(float(dec["kill_ext"]), maxf(float(dec.get("kill_max", 2.0)) - float(dz.get("kill_sum", 0.0)), 0.0))
			dz["kill_sum"] = float(dz.get("kill_sum", 0.0)) + kadd
			dz["left"] = float(dz["left"]) + kadd
	if player.trance_t > 0.0 and player.trance_ext > 0.0 and player.trance_ext_sum < player.trance_ext_max:   # 무아지경 b2: 쓰러뜨릴 때마다 조금씩 길어짐
		var add := minf(player.trance_ext, player.trance_ext_max - player.trance_ext_sum)
		player.trance_ext_sum += add
		player.trance_t += add
		for z: Dictionary in combat.zones:
			if z["key"] == player.trance_key and str(z["kind"]) == "trance":
				z["left"] = float(z["left"]) + add
	mods.on_death(e)
	tree.on_kill(e)
	turns.on_kill(e, self, depth)
	kindle.on_kill(e, self)
	var lit := player.on_kill(e.rank, e.share)
	if lit > 0.0:
		events.push(&"light_gain", {"pos": e.pos, "amount": lit, "rank": e.rank})
	events.push(&"enemy_died", {"id": e.id, "kind": e.kind, "pos": e.pos, "dir": dir})
	var gain := player.growth.kill_xp(float(e.exp_value), e.rank, e.level) * e.share
	# 자동 4 · 룬 파열: 쓰러진 자리에서 확률로 룬 조각이 터진다
	combat.on_kill(e)
	uniq.on_kill(e)
	if auto_ready("spark"):
		# 자동 · 잿불 자국 룬(마법사): 쓰러진 자리에서 불씨가 가까운 적 하나에게 튄다
		var sp: Dictionary = data.section("auto")["spark"]
		var tgt: Enemy = null
		var best := float(sp.get("range", 7.0))
		for c in hash.query(e.pos, best, 1.2):
			var o := c as Enemy
			if o == null or o == e or not o.targetable():
				continue
			if o.pos.distance_to(e.pos) < best:
				best = o.pos.distance_to(e.pos)
				tgt = o
		if tgt != null and (auto_rush > 0.0 or auto_rng.chance(float(sp.get("chance", 1.0)))):   # 불씨에 쓰러진 적이 또 튀므로, 늘 튀면 무리 하나가 저절로 다 탄다(파편과 같은 규칙)
			_pending.append({"t": float(sp.get("delay", 0.15)), "p": {"shape": "circle", "radius": 0.9, "mul": float(sp["mul"]),
				"knock": float(sp.get("knock", 0.0))}, "origin": tgt.pos, "dir": (tgt.pos - e.pos).normalized(), "src": "auto",
				"key": &"spark", "kind": "spark", "from": e.pos})
	if auto_ready("burst"):
		var bu: Dictionary = data.section("auto")["burst"]
		if auto_rng.chance(float(bu["chance"]) if auto_rush <= 0.0 else 1.0):
			var q := {"shape": "circle", "radius": float(bu["radius"]), "mul": float(bu["mul"]), "knock": float(bu["knock"])}
			_pending.append({"t": float(bu["delay"]), "p": q, "origin": e.pos, "dir": dir, "src": "auto", "key": &"burst",
				"kind": "burst", "once": {e.id: true}})
	gain_xp(gain)
	var sh := 0
	if e.share >= 1.0 or rng.chance(e.share):   # 큰 무리에 더 세운 적은 가끔만 떨군다(개수는 그대로)
		sh = whole_shards(player.growth.kill_shards(e.rank) * e.shard_k)
	if sh > 0:
		player.growth.add_shards(sh)
		events.push(&"shards_gained", {"n": sh, "pos": e.pos, "source": "kill"})
	_on_first_kill(e)
	_check_pack_flag(e)
	loot.on_kill(self, e)
	if e.rank == "named" or e.rank == "boss":
		letter_found(e.rank, {"id": e.id})   # 정해진 네임드·보스가 지키던 룬 글자(g1.3.180)
	if (e.rank == "named" or e.rank == "boss") and not rules.speaks_for(e):
		events.push(&"enemy_bark", {"id": e.id, "when": "death", "faction": e.faction, "name": e.name, "named": e.named_id})
	places.on_kill(e)
	_check_hold(e)
	if e.named_id != "" and bool((data.section("named")["foes"][e.named_id] as Dictionary).get("keeper", false)):
		_loose_all(e)
	elif e.named_id != "" and bool((data.section("named")["foes"][e.named_id] as Dictionary).get("relief", false)):
		_stand_down(e)
	elif e.loose:
		events.push(&"thrall_loose", {"id": e.id, "pos": e.pos})


## 무리에 걸린 조건(표식의 flag)을 켠다: 이름 있는 적이 이끄는 무리는 그가 쓰러지면, 병사뿐인 무리는 모두 쓰러지면(g1.3.542).
func _check_pack_flag(e: Enemy) -> void:
	var key := str((_pack_specs.get(e.pack, {}) as Dictionary).get("flag", ""))
	if key == "" or flags.has(key):
		return
	if e.rank != "named" and e.rank != "boss":
		for o: Enemy in pack_of(e.pack):
			if o != e and o.post != "clerk" and (o.state != Enemy.State.DEAD or o.rank == "named" or o.rank == "boss"):
				return
	set_flag(key)


## 사슬 감독이 쓰러지면 그가 부리던 사람들의 사슬이 한꺼번에 풀린다(g1.3.292, 대본 q_m03).
func _loose_all(boss: Enemy) -> void:
	var zid := str(_pack_zone.get(boss.pack, ""))
	for o: Enemy in enemies.duplicate():
		if not o.loose or not o.alive or o.state == Enemy.State.DEAD:
			continue
		if o.summoner != boss.id and (zid == "" or str(_pack_zone.get(o.pack, "")) != zid):
			continue
		o.hp = 0.0
		o.drop_dead()
		_on_kill(o, Vector2.ZERO)


## 봉화지기가 교대를 받으면 그가 부리던 죽은 군사들도 창을 내려놓는다(g1.3.353, 대본 q_m02b). 이 지도의 같은 편 모두.
func _stand_down(boss: Enemy) -> void:
	for o: Enemy in enemies.duplicate():
		if o == boss or not o.alive or o.state == Enemy.State.DEAD or not _same_watch(boss, o):
			continue
		o.hp = 0.0
		o.drop_dead()
		_on_kill(o, Vector2.ZERO)
	for pi: int in _pack_specs.keys():
		if bool((_pack_specs[pi] as Dictionary).get("still", false)):
			_pack_specs.erase(pi)   # 줄지어 섰던 이들은 다시 생기지 않는다
			_pack_down_t.erase(pi)


## 같은 초소에 묶인 적인가: 제 무리의 편이 같거나 그가 부른 이.
func _same_watch(boss: Enemy, o: Enemy) -> bool:
	if o.summoner == boss.id:
		return true
	return _pack_specs.has(o.pack) and _pack_specs.has(boss.pack) \
		and str((_pack_specs[o.pack] as Dictionary).get("faction", "")) == str((_pack_specs[boss.pack] as Dictionary).get("faction", ""))


## 튄 빛에 쓰러짐(빛 끊기, RuneTurns). depth = 몇 번째로 튄 빛인가.
func kill_by_light(e: Enemy, dir: Vector2, depth: int) -> void:
	_on_kill(e, dir, depth)


# ------------------------------------------------------------------ 거점 해방(g1.3.70)

## 말 걸기 시작(Interacts가 사람 곁에 닿았을 때). 소식 npc_talk에 인사말을 실어 보낸다 — 화면이 창을 연다.
func start_talk(who: String, at: Vector2) -> void:
	var person := data.person(who)
	if person.is_empty():
		return
	if talking != "" and talking != who:
		end_talk("switch")
	talking = who
	talk_pos = at
	player.face_to(at)
	places.on_meet(who)
	events.push(&"npc_talk", {"who": who, "name": str(person["name"]), "greet": NpcTalk.greet(person, self, who), "pos": at})
	talk_met[who] = true


## 말 걸기 끝(멀어짐·다른 입력·Esc·작별). why는 화면이 연출을 고를 때만 쓴다.
func end_talk(why: String = "") -> void:
	if talking == "":
		return
	events.push(&"npc_talk_end", {"who": talking, "why": why})
	talking = ""


## 화제 하나를 읽었다(창에서 골랐을 때). 돌려줌 = 답 글("" = 지금 열리지 않은 화제).
func read_topic(topic_id: String) -> String:
	if talking == "":
		return ""
	for t in NpcTalk.topics(data.person(talking), self, talking):
		if str(t["id"]) == topic_id:
			talk_seen[talking + "/" + topic_id] = true
			set_flag(str(t.get("set", "")))   # 말로 전해 받거나 건네준 것(g1.3.201)
			if str(t.get("do", "")) == "rumor":
				return places.rumor()
			if str(t.get("do", "")) != "":
				places.start_vigil(str(t["do"]), talk_pos)
			return str(t["text"])
	return ""


## 지금 말 거는 사람이 이 시설을 갖고 있나(시설은 그 사람과 말하는 동안만 — 창 밖에서 부를 수 없게).
func has_service(service: String) -> bool:
	return talking != "" and (data.person(talking).get("services", []) as Array).has(service)


## 세라 「잿불 바치기」: 빛 조각 n을 룬 횃불에 바친다(Growth.offer_shards). 돌려주는 값 = 오른 빛 단계 수, -1 = 못 바침.
## 소식 embers_offered {n, up, stage, offered, slots} — 화면은 횃불이 확 일고 빛이 넓어진다(WorldView).
func offer_embers(n: int) -> int:
	if not has_service("offer"):
		return -1
	var g := player.growth
	var up := g.offer_shards(n)
	if up < 0:
		return -1
	events.push(&"embers_offered", {"n": n, "up": up, "stage": g.camp_light(), "offered": g.offered, "slots": g.oath_slots()})
	return up


## 세라 「맹세」: 켜기·끄기(무료 교체, 칸 = Growth.oath_slots). 능력치를 바로 다시 셈.
func set_oath(id: String, on: bool) -> bool:
	if not has_service("oath"):
		return false
	if not player.growth.set_oath(id, on):
		return false
	player.refresh_stats(false)
	events.push(&"oath_set", {"id": id, "on": on, "count": player.growth.oaths.size(), "slots": player.growth.oath_slots()})
	return true


## 거점 사람 「이곳을 귀환지로」(g1.3.206): 그 거점으로, 이미 그곳이면 잿불 야영지로 되돌린다. 돌려줌 = 거점이 귀환지가 됐나.
func choose_home() -> bool:
	if not has_service("home"):
		return false
	var id := places.home_of(talking)
	places.set_home("" if places.home == id else id)
	return places.home == id


## 행상인 「물건 보기」에서 사기(규칙 = Vendor). 돌려주는 값 = "" 성공, 아니면 못 산 까닭.
func buy(item_id: String) -> String:
	if not has_service("shop"):
		return "행상인과 말하는 중이 아님"
	return Vendor.buy(self, item_id)


## 이 일이 일어났나(g1.3.201): 되찾은 구역·부순 우리(지금 지도 또는 "지도/id") · 켜진 조건(flags). !는 반대, &는 모두.
func happened(key: String, map_id: String = "") -> bool:
	if key.contains("&"):
		for part in key.split("&"):
			if not happened(part, map_id):
				return false
		return true
	if key.begins_with("!"):
		return not happened(key.substr(1), map_id)
	return is_freed(key, map_id) or freed.has(key) or freed_somewhere(key)


## 지도의 소품·사람·항목이 지금 보이나: after(이 일 뒤에 나타남)·until(이 일 뒤에 사라짐)·group(자리를 옮기는 무리).
func shown(d: Dictionary) -> bool:
	if str(d.get("after", "")) != "" and not happened(str(d["after"])):
		return false
	if str(d.get("until", "")) != "" and happened(str(d["until"])):
		return false
	var gid := str(d.get("group", ""))
	if gid == "":
		return true
	return places.site_of(gid) == int(d["site"]) if d.has("site") else places.site_of(gid) >= 0   # site = 그 자리에 있을 때만


## 행상인에게 짐의 장비 팔기(g1.3.198). 돌려줌 = 받은 빛 조각(-1 = 못 팖). 판 것은 되사기 목록에 남는다.
func sell(bag_i: int) -> int:
	if not has_service("shop"):
		return -1
	return Vendor.sell(self, bag_i)


## 되사기: 판 값 그대로 다시 사서 짐으로.
func buy_back(k: int) -> String:
	if not has_service("shop"):
		return "행상인과 말하는 중이 아님"
	return Vendor.buy_back(self, k)


## 두르간 「대장간」(성장 v2 6-4, 실패 없음): where = "equip:칸" 또는 "bag:번호", what = reroll(다시 새기기)·upgrade(단계 올리기).
## 돌려주는 값 = "" 성공, 아니면 못 한 까닭. 값(빛 조각) = balance gear.forge.
func forge(where: String, what: String, line_i: int) -> String:
	if not has_service("forge"):
		return "대장장이와 말하는 중이 아님"
	var g := player.growth
	var it := gear_at(where)
	if it.is_empty():
		return "장비가 없음"
	var cfg: Dictionary = data.balance.get("gear", {})
	var cost := Gear.reroll_cost(cfg, it, line_i) if what == "reroll" else Gear.upgrade_cost(cfg, it, line_i)
	if cost < 0:
		return "이 줄은 더 손볼 수 없음"
	if not g.spend_shards(cost):
		return "빛 조각이 %d 모자람" % (cost - g.shards)
	var keys: Array = player.skills.keys().map(func(k: Variant) -> String: return str(k))
	if what == "reroll":
		Gear.reroll_line(cfg, it, line_i, rng, keys)
	else:
		Gear.upgrade_line(cfg, it, line_i, rng)
	if where.begins_with("equip:"):
		g._recount_gear()
		player.refresh_stats(false)
	events.push(&"forged", {"where": where, "what": what, "line": line_i, "cost": cost, "name": str(it["name"])})
	return ""


## 대장간 「부수기」: 짐의 장비를 빛 조각으로(Growth.salvage).
func forge_salvage(bag_i: int) -> int:
	if not has_service("forge"):
		return -1
	var n := player.growth.salvage(bag_i)
	if n >= 0:
		events.push(&"forged", {"where": "bag:%d" % bag_i, "what": "salvage", "shards": n})
	return n


## 두르간 「부수기」(g1.3.195): 짐 번호 여럿을 한 번에 재료로. 돌려줌 = 받은 재료 합({} = 못 함).
func craft_salvage(bag_ids: Array) -> Dictionary:
	if not has_service("forge"):
		return {}
	var ids := bag_ids.duplicate()
	ids.sort()
	ids.reverse()
	var total := {}
	var n := 0
	for i: Variant in ids:
		if int(i) >= 0 and int(i) < player.growth.bag.size() and bool((player.growth.bag[int(i)] as Dictionary).get("locked", false)):
			continue   # 잠근 장비는 부수지 않음(g1.3.200)
		var got := player.growth.salvage_mats(int(i))
		for m: String in got:
			total[m] = int(total.get(m, 0)) + int(got[m])
		n += 1 if not got.is_empty() else 0
	if n > 0:
		events.push(&"crafted", {"what": "salvage", "n": n, "got": total})
	return total


## 두르간 「빛 붓기」(g1.3.195 강화 — 룬과 빛): where 장비에 빛을 한 단 붓는다. 깨우기 단(+5·+10·+15)이면 line_i 줄 단계 +1.
## 깨우기 단은 가장 낮은 줄이 저절로(12-23 장비 판 8). 돌려줌 = "" 성공, 아니면 못 한 까닭. 실패 확률 없음(12-22 성훈 님 확정 성공).
func craft_pour(where: String, line_i := -1) -> String:
	if not has_service("forge"):
		return "대장장이와 말하는 중이 아님"
	var it := gear_at(where)
	if it.is_empty():
		return "장비가 없음"
	var cfg: Dictionary = data.balance.get("gear", {})
	var cost := Gear.pour_cost(cfg, it)
	if cost.is_empty():
		return "빛이 가득 참"
	var g := player.growth
	if not g.spend_mats(cost):
		return "재료가 모자람"
	var aw := Gear.pour_awakens(cfg, it) > 0 and not Gear.awaken_lines(it).is_empty()
	if aw and not Gear.awaken_lines(it).has(line_i):
		line_i = Gear.auto_awaken_line(it)   # 12-23 장비 판 8: 깨우기는 저절로(가장 낮은 단계 줄)
	Gear.pour(cfg, it, line_i, rng, cost)
	_gear_changed(where)
	events.push(&"crafted", {"what": "pour", "where": where, "lit": int(it["lit"]), "line": line_i if aw else -1, "name": str(it["name"])})
	return ""


func _gear_changed(where: String) -> void:
	if where.begins_with("equip:"):
		player.growth._recount_gear()
		player.refresh_stats(false)


## 두르간 「룬 모으기」(합치기): 짐 번호 셋(같은 등급)의 룬을 녹여 한 등급 위 장비 하나(짐에 들어감). slot = "" 이면 넣은 것 중 하나의 부위.
func craft_fuse(bag_ids: Array, slot := "") -> String:
	if not has_service("forge"):
		return "대장장이와 말하는 중이 아님"
	var g := player.growth
	var items := []
	for i: Variant in bag_ids:
		var ii := int(i)
		if ii < 0 or ii >= g.bag.size() or bag_ids.count(i) > 1:
			return "고른 장비가 맞지 않음"
		if bool((g.bag[ii] as Dictionary).get("locked", false)):
			return "잠근 장비는 모을 수 없음"
		items.append(g.bag[ii])
	var cfg: Dictionary = data.balance.get("gear", {})
	var cost := Gear.fuse_cost(cfg, items, slot != "")
	if cost.is_empty() and items.size() == 3 and Gear.fuse_ilvl(items) < int(cfg.get("unique_lv", 15)) \
			and items.all(func(it: Dictionary) -> bool: return int(it.get("grade", 1)) == 3):
		return "고대 유물은 레벨 %d 장비부터 모을 수 있음" % int(cfg.get("unique_lv", 15))
	if cost.is_empty():
		return "같은 등급 장비 %d개가 필요함(고대 유물은 합칠 수 없음)" % int((Gear.craft_cfg(cfg).get("fuse", {}) as Dictionary).get("n", 3))
	if not g.spend_mats(cost):
		return "재료가 모자람"
	var ids := bag_ids.duplicate()
	ids.sort()
	ids.reverse()
	for i: Variant in ids:
		g.bag.remove_at(int(i))
	for used: Dictionary in items:
		g.add_mats(Gear.poured_back(cfg, used))   # 부수기와 같이 부은 빛의 절반을 돌려받음
	var it := Gear.fuse(cfg, items, slot, rng, player.class_id, data.balance.get("classes", {}), g.next_uid, held_kind())
	g.next_uid += 1
	g.bag_add(it)
	events.push(&"crafted", {"what": "fuse", "name": str(it["name"]), "grade": int(it["grade"])})
	return ""


## 장비 잠그기·풀기(g1.3.200, 디아블로4 「아끼는 것」 표시): 잠근 장비는 부수기·팔기·룬 모으기·룬 뽑기에서 빠짐. 돌려줌 = 지금 잠김.
func gear_lock(where: String) -> bool:
	var it := gear_at(where)
	if it.is_empty():
		return false
	if bool(it.get("locked", false)):
		it.erase("locked")
	else:
		it["locked"] = true
	events.push(&"gear_locked", {"where": where, "on": it.has("locked")})
	return it.has("locked")


## 짐 정렬(디아블로4·POE2 짐 정리 단추): 부위 → 등급 높은 것 → 아이템 레벨 높은 것.
func bag_sort() -> void:
	player.growth.bag_sort()   # 짐 창 「정리」와 같은 차례(잠근 것 먼저)
	events.push(&"bag_sorted", {})


## 해독가 「다시 새기기」(g1.3.196): 값을 내고 후보 셋을 굴려 장비에 둔다(고르기 = craft_reread_pick). "" = 성공, 아니면 까닭.
func craft_reread(where: String, line_i: int) -> String:
	if not has_service("rune"):
		return "해독가와 말하는 중이 아님"
	var it := gear_at(where)
	if it.is_empty():
		return "장비가 없음"
	var cfg: Dictionary = data.balance.get("gear", {})
	var cost := Gear.reread_cost(cfg, it, line_i)
	if cost.is_empty():
		return "이 줄은 다시 새길 수 없음"
	if not player.growth.spend_mats(cost):
		return "재료가 모자람"
	var keys: Array = player.skills.keys().map(func(k: Variant) -> String: return str(k))
	Gear.reread_roll(cfg, it, line_i, rng, keys)
	events.push(&"crafted", {"what": "reread", "where": where, "line": line_i})
	return ""


## 다시 새기기 후보 고르기: k = 후보 번호, -1 = 지금 줄 그대로.
func craft_reread_pick(where: String, k: int) -> String:
	if not has_service("rune"):
		return "해독가와 말하는 중이 아님"
	var it := gear_at(where)
	if not Gear.reread_pick(data.balance.get("gear", {}), it, k):
		return "고를 후보가 없음"
	_gear_changed(where)
	events.push(&"crafted", {"what": "reread_pick", "where": where, "pick": k})
	return ""


## 금고 장비를 장비 판 8로 고침(12-23, 불러온 뒤 한 번). 박혀 있던 룬석 몫 룬 먼지는 지금 캐릭터에게.
func migrate_vault_v8() -> void:
	if vault == null:
		return
	var cfg: Dictionary = data.balance.get("gear", {})
	var back := 0
	for t: Dictionary in vault.tabs:
		for it: Variant in (t.get("items", []) as Array):
			if it is Dictionary:
				back += Gear.migrate_v8(cfg, it)
	if back > 0:
		player.growth.add_mats({"dust": back})


## where("equip:칸" · "bag:번호" · "stash:번호")가 가리키는 장비({} = 없음). 고치면 그 자리 장비가 바뀐다(같은 사전).
func gear_at(where: String) -> Dictionary:
	var g := player.growth
	var key := where.get_slice(":", 1)
	match where.get_slice(":", 0):
		"equip":
			return g.equip.get(key, {})
		"bag":
			var i := int(key)
			return g.bag[i] if i >= 0 and i < g.bag.size() else {}
		"stash":
			var j := int(key)
			return stash[j] if j >= 0 and j < stash.size() else {}
		"vault":   # "vault:탭:번호"
			var arr: Array = stash if vault == null else vault.items(int(key))
			var j2 := int(where.get_slice(":", 2))
			return arr[j2] if j2 >= 0 and j2 < arr.size() else {}
	return {}


## 두르간 「맡기기」 → 룬 금고(g1.3.199). 짐 i → 금고 탭 t(−1 = 지금 탭, 차면 다음 탭).
func stash_put(bag_i: int, t := -1) -> bool:
	if not has_service("stash"):
		return false
	var g := player.growth
	if bag_i < 0 or bag_i >= g.bag.size():
		return false
	var _s := stash   # 금고가 없으면 만듦
	var at := vault.put(g.bag[bag_i], t)
	if at < 0:
		events.push(&"gear_denied", {"why": "보관함이 가득 찼다"})   # 12-22 점검: 말없이 안 되던 것
		return false
	var it: Dictionary = g.bag.pop_at(bag_i)
	events.push(&"stash_changed", {"put": str(it.get("name", "")), "tab": at})
	return true


## 금고 탭 t(−1 = 지금 탭)의 j번째 → 짐.
func stash_take(j: int, t := -1) -> bool:
	if not has_service("stash"):
		return false
	var _s := stash
	var arr := vault.items(t)
	if j < 0 or j >= arr.size():
		return false
	if not player.growth.bag_add(arr[j]):
		events.push(&"bag_full", {})   # 12-22 점검: 짐이 차면 말없이 안 꺼내지던 것
		return false
	var it: Dictionary = vault.take(t, j)
	events.push(&"stash_changed", {"take": str(it.get("name", ""))})
	return true


## 금고 손보기: 탭 보기 · 탭 사기(빛 조각) · 이름 · 정렬 · 옮기기. 돌려줌 = "" 성공, 아니면 까닭.
func vault_do(what: String, a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null) -> String:
	if not has_service("stash"):
		return "금고 앞이 아님"
	var _s := stash
	match what:
		"tab":
			if int(a) < 0 or int(a) >= vault.tabs.size():
				return "없는 탭"
			vault.cur = int(a)
			return ""
		"buy_tab":
			var cost := vault.next_tab_cost()
			if cost.is_empty():
				return "탭을 더 늘릴 수 없음"
			if not player.growth.spend_mats(cost):
				return "빛 조각이 모자람"
			vault.buy_tab()
		"rename":
			if not vault.rename(int(a), str(b)):
				return "이름을 바꿀 수 없음"
		"sort":
			vault.sort_tab(vault.cur if a == null else int(a))
		"move":
			if not vault.move(int(a), int(b), int(c), int(d)):
				return "옮길 수 없음"
		_:
			return "모르는 일"
	events.push(&"vault_changed", {"what": what})
	return ""


func is_freed(zid: String, map_id: String = "") -> bool:
	return freed.has((map_id if map_id != "" else map.id) + "/" + zid)


## 자리를 모르고 이름으로만 묻는 것(대화 조건·풀려난 사람이 나타나는 조건): 큰 들판은 여러 장이라 거점과 우리가
## 야영지와 다른 장에 있다. 거점은 조건 이름(hold.flag)으로, 우리는 제 id로 찾는다.
func freed_somewhere(key: String) -> bool:
	if flags.has(key):
		return true
	for k: String in freed:
		if k.get_slice("/", 1) == key:
			return true
	return false


func _zone_by_id(zid: String) -> Dictionary:
	for z in map.zones:
		if str(z["id"]) == zid:
			return z
	return {}


## 거점 구역에 아직 남은(한 마리라도 서 있는) 무리 수.
func hold_left(zid: String) -> int:
	var n := 0
	for pi: int in _pack_zone:
		if _pack_zone[pi] != zid:
			continue
		for m: Enemy in _packs.get(pi, []):
			if m.alive and m.state != Enemy.State.DEAD:
				n += 1
				break
	return n


## 적이 쓰러질 때: 그 무리가 다 쓰러졌고 그 구역이 거점이면 남은 무리 수를 알리고, 0이면 해방.
## 네임드·보스 대사(g1.3.71, 로스트아크·디아블로4 이름 있는 적의 첫 마디 → 우리: 글로 머리 위에): 알아챘을 때 · 체력 반 · 쓰러질 때.
## 규칙은 '언제'만 알리고 무슨 말인지는 화면(EnemyView·Barks)이 집단·이름으로 고른다.
func _check_bark(e: Enemy) -> void:
	if (e.rank != "named" and e.rank != "boss") or rules.speaks_for(e):
		return
	if e.state == Enemy.State.DEAD:
		return
	if (e.barked & 1) == 0 and e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN:
		e.barked |= 1
		events.push(&"enemy_bark", {"id": e.id, "when": "spot", "faction": e.faction, "name": e.name, "named": e.named_id})
	elif (e.barked & 2) == 0 and e.hp < e.hp_max * 0.5:
		e.barked |= 2
		events.push(&"enemy_bark", {"id": e.id, "when": "half", "faction": e.faction, "name": e.name, "named": e.named_id})


func _check_hold(e: Enemy) -> void:
	if not _pack_zone.has(e.pack):
		return
	var zid: String = _pack_zone[e.pack]
	var z := _zone_by_id(zid)
	if not z.has("hold") or is_freed(zid):
		return
	for m: Enemy in _packs.get(e.pack, []):
		if m.alive and m.state != Enemy.State.DEAD:
			return
	var left := hold_left(zid)
	if left > 0:
		events.push(&"hold_progress", {"id": zid, "name": str(z["name"]), "left": left})
		return
	_free_hold(z)


func _free_hold(z: Dictionary) -> void:
	var zid := str(z["id"])
	freed[map.id + "/" + zid] = true
	var h: Dictionary = z["hold"]
	set_flag(str(h.get("flag", "")))   # 다른 장·야영지 사람들이 아는 이름
	_apply_gates()
	var lamp := str(h.get("lamp", ""))
	if lamp != "":
		lit_lamps[map.id + "/" + lamp] = true
		player.set_lamps(lit_lamps.size())
		var lamp_name := ""
		for mk in map.markers_of("lamp"):
			if str(mk["id"]) == lamp:
				lamp_name = str(mk.get("name", ""))
		events.push(&"lamp_lit", {"id": lamp, "name": lamp_name, "map": map.id, "quiet": true})
	player.refill_flask()
	for pi: int in _pack_zone:
		if _pack_zone[pi] == zid:
			_pack_specs.erase(pi)   # 다시 생기지 않음
			_pack_down_t.erase(pi)
	events.push(&"hold_freed", {"id": zid, "name": str(z["name"]), "text": str(h.get("text", "")), "lamp": lamp})
	if not player.growth.open_all and not player.growth.flags.has("first_hold"):
		player.growth.flags["first_hold"] = true
		give_class_rune("first_hold")   # 되찾은 거점의 등불 곁에서 룬 하나(탐험으로 얻는 빛)


## 시험·캡처용: 그 거점의 무리를 모두 쓰러뜨린 것으로 치고 해방한다.
func free_hold_for_test(zid: String) -> void:
	for pi: int in _pack_zone:
		if _pack_zone[pi] != zid:
			continue
		for m: Enemy in _packs.get(pi, []):
			if m.state != Enemy.State.DEAD:
				m.hp = 0.0
				m.state = Enemy.State.DEAD
				m.dead_t = 99.0
	var z := _zone_by_id(zid)
	if z.has("hold") and not is_freed(zid):
		_free_hold(z)


## 스킬 판정 순간(g1.3.53): 스킬의 strikes[i] 모양(원·띠·지나온 길·부채꼴)으로 벤다. then이 있으면 늦게 한 번 더(룬 해방).
func _resolve_skill_strike() -> void:
	var key := player.skill_key
	var def: Dictionary = player.skills[key]
	var strikes := player.skill_strikes(def)
	var i := player.skill_strike
	if i < 0 or i >= strikes.size():
		return
	var p: Dictionary = strikes[i]
	if i == 0 and player.burned > 0:
		device.on_burn(player.burned, key)
	if bool(p.get("need_block", false)) and player.guard_hits == 0:   # 거울 방패: 막은 것이 있어야 쏟아짐
		return
	if bool(p.get("need_beat", false)) and not player.beat_ok:   # 폭렬 도약: 나는 동안 다시 눌러야 아래로 쏨(def.beat 창)
		return
	if bool(p.get("fell_walls", false)):   # 벽을 쓰러뜨리다: 세워 둔 내 벽이 넘어지며 사라짐
		combat.end_walls(key)
	if bool(p.get("spin_end", false)) and def.get("loop") is Dictionary:   # 도는 빛길: 길을 끝낼 때 고리를 봄
		_spin_loop(def["loop"], key)
	# 양손도끼(12-23): 가진 불씨만큼 넓어짐(Player.area_k) · 거신의 팔 grow_hit {k, cap} — 이번 쓰기에서 맞힌 적 하나마다 다음 휘두름 +k배
	# (최대 cap) · 천둥의 삼박 beat — 박자에 맞춰 다시 눌렀으면 그 판정 def.beat.k배
	# (움켜쥔 팔 grow_hit.dmg — 크기 대신 피해가 맞힌 적 하나마다 +dmg배, 최대 cap)
	var szk := player.area_k
	var gk_mul := 1.0
	if def.get("grow_hit") is Dictionary and i > 0:
		var gh: Dictionary = def["grow_hit"]
		var gn := float(player.cast_hits)
		szk *= 1.0 + minf(float(gh.get("cap", 0.4)), float(gh.get("k", 0.04)) * gn)
		gk_mul = 1.0 + minf(float(gh.get("cap", 0.4)), float(gh.get("dmg", 0.0)) * gn)
	var beat := bool(p.get("beat", false)) and player.beat_ok
	if absf(szk - 1.0) > 1e-4 or beat or gk_mul > 1.0:
		p = p.duplicate(true)
		if absf(szk - 1.0) > 1e-4:
			ArtForge._scale(p, szk)
		if beat:
			p["mul"] = float(p.get("mul", 1.0)) * float((def.get("beat", {}) as Dictionary).get("k", 1.3))
		if gk_mul > 1.0:
			p["mul"] = float(p.get("mul", 1.0)) * gk_mul
	var origin := player.skill_to if bool(p.get("aim", false)) else player.pos
	if bool(p.get("spot", false)):   # 쓴 순간의 커서 자리(역천 강하: 뒤로 솟은 몸이 앞 커서 자리에 살비를 쏟음)
		origin = player.skill_spot
	if p.has("cursor"):   # 천공 폭격(대쇠뇌): 지금 커서 자리(cursor m까지) — 커서를 움직이면 포탄이 그 길을 따라 떨어짐
		var cat := player.pos + (player.cursor - player.pos).limit_length(float(p["cursor"]))
		if nav != null and not nav.walkable(cat):
			var cna := nav.nearest_walkable(cat, 3.0)
			cat = cna if cna != Vector2.INF else player.pos
		origin = cat
	var shp := str(p.get("shape", "circle"))
	if shp == "proj":   # 화살·탄을 부채꼴로(갈래 화살·물러서며 쏘기·관통 사격)
		var pp: Dictionary = p.duplicate()
		pp["is_last"] = i == int(def.get("last_i", -1))
		pp["si"] = i
		var pdir := player.skill_dir
		if int(p.get("sweep", 0)) != 0:   # 반대로 쓸어 쏨(빗살 a2 두 겹) — 같은 부채, 차례만 거꾸로(화면)
			pp["sweep"] = int(p["sweep"])
		combat.fire_fan(player.pos, pdir, pp, "skill", key)
		laws.echo_shot(self, pp, player.pos, pdir)
		mods.on_fire(pp, player.pos, pdir, key)
		_twin(pp, player.pos, pdir, key, "fan")
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": player.pos, "to": player.pos, "center": player.pos, "radius": 0.0, "shape": shp, "hits": 0, "kills": 0,
			"reset": false, "aim": player.skill_to})
		return
	if GlyphForms.SHAPES.has(shp):   # 점등사 기술 변화(12-24): 꺾이는 빛·글자 던지기·삼킨 빛·떠 있는 것 끝내기
		combat.forms.cast(p, key)
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": player.pos, "to": player.pos, "center": player.pos, "radius": 0.0, "shape": shp, "hits": 0, "kills": 0,
			"reset": false, "aim": player.skill_to})
		return
	if StaffArts.SHAPES.has(shp):   # 지팡이(g1.3.308): 등불·빛 줄기·문자 건너뛰기·문장·글자 폭풍
		combat.staff.cast(p, key)
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": player.pos, "to": player.pos, "center": player.pos, "radius": 0.0, "shape": shp, "hits": 0, "kills": 0,
			"reset": false, "aim": player.skill_to})
		return
	if shp == "ring_wave":   # 퍼지는 고리(달무리·타작마당)
		mods.ring_wave(p, player.pos, player.skill_dir, key)
		if p.has("end_at"):   # 얼음골: 파도가 다 덮친 자리에서 룬 변화 「끝」
			_pending.append({"t": float(p.get("delay", 0.0)) + absf(float(p.get("r1", 6.0)) - float(p.get("r0", 2.0))) / maxf(float(p.get("speed", 16.0)), 1.0),
				"end_at": player.pos + player.skill_dir * float(p["end_at"]), "ref": float(p.get("mul", 1.0)), "dir": player.skill_dir,
				"key": key})
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": player.pos, "to": player.pos, "center": player.pos, "radius": float(p.get("r1", 6.0)), "shape": shp, "hits": 0,
			"kills": 0, "reset": false, "aim": player.skill_to, "look": str(p.get("look", ""))})
		return
	if shp == "zig":   # 꺾어 달린 길(검과 방패 삼연 돌파): 마디마다 띠 판정(한 마디에 한 적 한 번) · 꺾인 자리에 빠르기 바닥
		var zp := player.zig_pts.duplicate()
		if zp.size() > 0 and (zp[zp.size() - 1] as Vector2).distance_to(player.pos) > 0.3:
			zp.append(player.pos)
		var zh := 0
		var zk := 0
		var ram_e: Enemy = null
		mods.ctx = {"i": i, "last": i == int(def.get("last_i", -1))}
		for zi in range(zp.size() - 1):
			var q: Dictionary = p.duplicate()
			q["shape"] = "seg"
			q["pa"] = zp[zi]
			q["pb"] = zp[zi + 1]
			var zonce := {}
			var zr := strike_area(q, zp[zi], ((zp[zi + 1] as Vector2) - (zp[zi] as Vector2)).normalized(), "skill", key, zonce)
			zh += int(zr["hits"])
			zk += int(zr["kills"])
			if ram_e == null and int(p.get("ram", 0)) > 1:   # 곧은 돌파: 이 마디에서 맞은 적 가운데 길 앞쪽에 가장 먼저 있던 적
				var best := INF
				for eid: int in zonce:
					var re := enemy_by_id(eid)
					var along := 0.0 if re == null else (re.pos - (zp[zi] as Vector2)).dot(((zp[zi + 1] as Vector2) - (zp[zi] as Vector2)).normalized())
					if re != null and re.targetable() and along < best:
						best = along
						ram_e = re
			if p.get("haste_z") is Dictionary:
				combat.add_zone(p["haste_z"], ((zp[zi] as Vector2) + (zp[zi + 1] as Vector2)) * 0.5, "skill", key)
		if ram_e != null:   # 곧은 돌파(삼연 돌파 b, 밸런스 12-23): 처음 부딪힌 적은 세 마디 몫을 다 맞음(ram번) — 다른 적은 한 번
			var rq: Dictionary = p.duplicate()
			rq["shape"] = "circle"
			rq["radius"] = 0.05
			rq["at"] = 0.0
			for rk in int(p["ram"]) - 1:
				if not ram_e.targetable():
					break
				var others := {}
				for c in hash.query(ram_e.pos, ram_e.radius + 2.0, 1.2):
					var oe := c as Enemy
					if oe != null and oe != ram_e:
						others[oe.id] = true
				var rr := strike_area(rq, ram_e.pos, player.skill_dir, "skill", key, others)
				zh += int(rr["hits"])
				zk += int(rr["kills"])
		if p.get("star") is Dictionary:   # 번개의 별(삼연 돌파 a2): 하나 건너 꺾인 자리끼리 빛줄로 이어 그 안을 벤다
			for zi in range(zp.size() - 2):
				var q2: Dictionary = (p["star"] as Dictionary).duplicate()
				q2["shape"] = "seg"
				q2["pa"] = zp[zi]
				q2["pb"] = zp[zi + 2]
				var sr := strike_area(q2, zp[zi], ((zp[zi + 2] as Vector2) - (zp[zi] as Vector2)).normalized(), "skill", key, {})
				zh += int(sr["hits"])
				zk += int(sr["kills"])
		mods.ctx = {}
		mods.on_strike(def, p, i, {"center": player.pos, "r": float(p.get("width", 4.0)) * 0.5, "a": zp[0] if zp.size() > 0 else player.pos,
			"b": player.pos, "hits": zh, "kills": zk}, key, player.skill_dir)
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": zp[0] if zp.size() > 0 else player.pos, "to": player.pos, "center": player.pos, "radius": float(p.get("width", 4.0)) * 0.5,
			"shape": shp, "hits": zh, "kills": zk, "reset": false, "aim": player.skill_to, "pts": zp})
		return
	if shp == "storm":   # 멸망의 화살비(g1.3.297 활 전직 빗발꾼 둘째): 하늘이 어두워진 뒤 화살 물결 → 가장 센 적에게 기둥 화살
		mods.storm(p, player.pos, player.skill_dir, key)
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": player.pos, "to": player.pos, "center": player.pos, "radius": float((p.get("pillars", {}) as Dictionary).get("r", 16.0)),
			"shape": shp, "hits": 0, "kills": 0, "reset": false, "aim": player.skill_to})
		return
	if shp == "wake_fires":   # 겁화(g1.3.289 대검 전직 화톳지기 둘째): 땅에 있는 내 불과 내 자리에서 불의 벽이 사방으로 달림
		var srcs := _wake_fires(p, key, def)
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": player.pos, "to": player.pos, "center": player.pos, "radius": float(p.get("r1", 9.0)), "shape": shp, "hits": 0,
			"kills": 0, "reset": false, "aim": player.skill_to, "srcs": srcs})
		return
	if shp == "zone":   # 바닥에 남는 것(빛 기둥·화살비·문자·등불·불길) — 놓는 자리에 다른 문자가 있으면 읽힘
		var at := origin
		if p.has("side"):   # 나란히 놓는 덫·곁 봉화(덫 a, 봉화대)
			at += Vector2(-player.skill_dir.y, player.skill_dir.x) * float(p["side"])
		var tdir := player.skill_dir.rotated(deg_to_rad(float(p.get("turn", 0.0))))   # 틀어 까는 장판(엇날 a2 찢긴 하늘: 갈라진 X의 길)
		if p.has("off"):   # [앞(m), 오른쪽(m)] — 고유 「짝 잃은 등지기」 등 두 개
			var off: Array = p["off"]
			var omk := player.meet_k if bool(p.get("meet", false)) else 1.0
			at += tdir * float(off[0]) * omk + Vector2(-tdir.y, tdir.x) * float(off[1])
		if (p.has("side") or p.has("off")) and nav != null and not nav.walkable(at):
			var na := nav.nearest_walkable(at, 3.0)
			at = na if na != Vector2.INF else origin
		if not bool(p.get("no_read", false)):   # 하늘에 뜨는 것(만월)은 놓을 때 문자를 읽지 않음 — 떠 있는 동안 터지는 문자를 받아야 함
			combat.read_glyphs_in(at, float(p.get("r", 3.0)) * 0.5, key)
		var zp: Dictionary = p.duplicate()
		zp["main"] = true
		zp["ref_mul"] = _main_mul(def)
		zp["home"] = origin   # 몰아넣기: 뇌관이 끝에 조여 올 가운데
		if bool(p.get("meet", false)) and p.get("hops") is Dictionary:   # 작열 유탄: 튀는 자리가 커서 거리를 따름(meet_k)
			var hp2: Dictionary = (p["hops"] as Dictionary).duplicate(true)
			var pts2: Array = []
			for pt: Array in hp2.get("pts", []):
				pts2.append([float(pt[0]) * player.meet_k, float(pt[1])])
			hp2["pts"] = pts2
			zp["hops"] = hp2
		if beat and p.has("beat_r"):   # 벼림: 모으는 끝에 맞춰 눌렀으면 줄기가 굵어짐
			zp["r"] = float(p.get("r", 3.0)) * float(p["beat_r"])
		var zdir := tdir
		if bool(p.get("on_path", false)):   # 달려온 길 위에 길게(양손도끼 고랑 a2 녹은 강): 출발점 → 지금 자리
			var pv := player.pos - player.skill_from
			if pv.length() > 0.5:
				at = player.skill_from
				zdir = pv.normalized()
				zp["length"] = pv.length()
		if p.get("rings") is Array:   # 사냥터 붕괴: 고리마다 [반지름, 수, 돌림°]으로 둘레에 흩어 깖(막힌 곳은 가까운 걸을 수 있는 곳, 없으면 뺌)
			var rn := 0
			for rg: Array in p["rings"]:
				for rk in int(rg[1]):
					var rat := at + tdir.rotated(deg_to_rad(float(rg[2]) + 360.0 * float(rk) / float(rg[1]))) * float(rg[0])
					if nav != null and not nav.walkable(rat):
						rat = nav.nearest_walkable(rat, 2.0)
						if rat == Vector2.INF:
							continue
					combat.add_zone(zp, rat, "skill", key, zdir)
					rn += 1
			events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
				"from": at, "to": at, "center": at, "radius": float(p.get("r", 3.0)), "shape": shp, "hits": 0, "kills": 0,
				"reset": false, "aim": player.skill_to, "n": rn})
			return
		var nz := maxi(int(p.get("count", 1)), 1)   # 세 갈래 볕(광휘의 비 a2): 빛기둥 여럿이 저마다 다른 적을 따라감
		for zj in nz:
			var zat := at
			if nz > 1:
				zat += player.skill_dir.rotated(TAU * float(zj) / float(nz)) * 2.0
			combat.add_zone(zp, zat, "skill", key, zdir)
			_twin(zp, zat, zdir, key, "zone")
		events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos, "dir": player.skill_dir,
			"from": at, "to": at, "center": at, "radius": float(p.get("r", 3.0)), "shape": shp, "hits": 0, "kills": 0,
			"reset": false, "aim": player.skill_to})
		return
	var sdir := player.skill_dir.rotated(deg_to_rad(float(p.get("turn", 0.0))))   # 갈라진 판정(룬 변형 갈라짐)은 옆으로 틀어 침
	var sp := p
	if p.get("no_block") is Dictionary and player.guard_hits == 0:   # 되치기: 막지 못하면 칼이 절반 길이
		sp = p.duplicate()
		sp.merge(p["no_block"], true)
	if def.has("spin_grow") and str(def.get("shape", "")) == "spin" and not bool(p.get("spin_end", false)):   # 번지는 불폭풍: 돌수록 넓어짐
		sp = p.duplicate()
		var u := clampf(player.act_t / maxf(float(def.get("time", 2.0)), 0.1), 0.0, 1.0)
		sp["radius"] = float(p.get("radius", 3.0)) * (1.0 + float(def["spin_grow"]) * u)
	mods.ctx = {"i": i, "last": i == int(def.get("last_i", -1)) and not bool(p.get("split_of", false)) and not _then_own(p)}   # then이 있으면 마지막은 그 뒤 판정(메 둘째 울림·일도양단 갈라짐) — 유물이 붙인 then은 빼고
	var gone := {}
	var gk := "%s|%d" % [key, i]
	if float(p.get("gap", 0.0)) > 0.0:   # 한 적은 gap초마다 한 번(빛길 활강: 스치면 한 번, 붙어 달리면 0.8초마다)
		var gm0: Dictionary = _gap_hit.get(gk, {})
		for id: Variant in gm0:
			if float(gm0[id]) > time:
				gone[id] = true
	var gone_n := gone.duplicate()
	var res := strike_area(sp, origin, sdir, "skill", key, gone)
	mods.ctx = {}
	_twin(sp, origin, sdir, key, "p")
	if float(p.get("gap", 0.0)) > 0.0:
		var gm: Dictionary = {}
		for id: Variant in gone:
			if not gone_n.has(id):
				gm[id] = time + float(p["gap"])
			elif float((_gap_hit.get(gk, {}) as Dictionary).get(id, 0.0)) > time:
				gm[id] = _gap_hit[gk][id]
		_gap_hit[gk] = gm
	if not bool(def.get("altar", false)) and not combat.altar_at(player.pos).is_empty():   # 잿불 제단 안: 대검 기술이 불길을 끌고 나감
		var al := combat.altar_at(player.pos)
		var lr := maxf(float(res["r"]), (res["a"] as Vector2).distance_to(res["b"]) * 0.5)
		combat.add_zone({"kind": "fire", "r": clampf(lr, 1.2, 3.5), "time": float(al.get("drag_t", 2.5)), "tick": 0.5, "burn": 2.0,
			"mul": float(al.get("drag_mul", 0.12)), "light": true, "max": 6, "drag": true}, res["center"], "skill", key)
	laws.echo(self, p, origin, sdir, res["center"], float(res["r"]), res["a"], res["b"])
	_skill_after(def, p, i, res, key, sdir)
	mods.on_strike(def, p, i, res, key, sdir)
	if int(res["hits"]) > 0 and not bool(def.get("burn", false)):
		player.add_ember(1)   # 불씨는 태우지 않는 기술이 맞혀도 찬다
	if def.has("trail") and player.trail_t <= player.act_t:   # 잿불 회오리: 지나간 자리에 짧은 불길(빛 놓기)
		var tr: Dictionary = def["trail"]
		player.trail_t = player.act_t + float(tr.get("every", 0.45))
		if def.has("spin_grow"):
			tr = tr.duplicate()
			tr["r"] = float(tr.get("r", 1.5)) * (1.0 + float(def["spin_grow"]) * clampf(player.act_t / maxf(float(def.get("time", 2.0)), 0.1), 0.0, 1.0))
		combat.add_zone(tr, player.pos, "skill", key)
	if p.has("read"):   # 서리 낭독: 둘레 문자를 모두 읽음
		combat.read_all(player.pos, float(p["read"]))
	if def.has("gain") and i == 0:
		player.add_rune(float(def["gain"]))
	var reset := bool(def.get("reset_on_kill", false)) and int(res["kills"]) > 0
	if reset:   # 처형 베기: 이 일격으로 쓰러뜨리면 재사용 대기가 바로 풀린다(디아블로4 죽음의 일격)
		player.skill_cd[key] = 0.0
	events.push(&"skill_strike", {"key": key, "i": i, "tick": player.skill_tick_n, "pos": player.pos,
		"dir": sdir, "from": res["a"], "to": res["b"], "center": res["center"], "radius": res["r"],
		"shape": str(p.get("shape", "circle")), "hits": res["hits"], "kills": res["kills"], "reset": reset, "aim": player.skill_to,
		"look": str(p.get("look", "")), "split": bool(p.get("split_of", false)), "spin_end": bool(p.get("spin_end", false))})
	if p.has("then"):
		var q: Dictionary = p["then"]
		_pending.append({"t": float(q.get("delay", 0.5)), "p": q, "origin": origin, "dir": sdir,   # 틀어 친 판정(천지 양단 a 엇갈림)은 뒤 판정도 그쪽으로
			"src": "skill", "key": key, "kind": "then", "last": not _then_own(q) and not bool(q.get("uniq", false))})
	var pz: Variant = p.get("pop_zones")
	if pz is Dictionary or (pz is bool and pz):   # 쌍도끼 쏜살 다시 쓰기: 깔아 둔 베인 자리가 한꺼번에 터짐(end_hit)
		var mids := combat.end_zones_of(key)
		if pz is Dictionary and mids.size() >= 3:   # 이어진 살기(a2): 줄들이 두른 안쪽이 통째로 벌어짐
			var pin: Dictionary = p["pop_zones"]
			var cen := Vector2.ZERO
			for m: Vector2 in mids:
				cen += m
			cen /= float(mids.size())
			var rr := 0.0
			for m: Vector2 in mids:
				rr += m.distance_to(cen)
			var iq := {"shape": "circle", "radius": clampf(rr / float(mids.size()) + 1.0, 3.0, 9.0), "mul": float(pin.get("mul", 1.0)),
				"knock": float(pin.get("knock", 0.6)), "look": "inner_burst"}
			var ir := strike_area(iq, cen, sdir, "skill", key, {})
			events.push(&"delayed_strike", {"key": key, "sub": "inner_burst", "src": "skill", "pos": cen, "dir": sdir, "center": cen,
				"radius": float(iq["radius"]), "shape": "circle", "hits": ir["hits"], "kills": ir["kills"], "from": cen, "elem": "",
				"look": "inner_burst", "a": cen, "b": cen})
	if def.get("kill_turn") is Dictionary and int(res["kills"]) > 0:   # 야성 해방 a2 굶주린 폭주: 쓰러뜨리면 가까운 적 쪽으로 틀어 나아감
		var kt: Dictionary = def["kill_turn"]
		if player.turn_n < int(kt.get("n", 4)):
			var ne := _near_enemy(player.pos, float(kt.get("r", 6.0)), {})
			if ne != null and ne.pos.distance_to(player.pos) > 0.3:
				player.turn_n += 1
				player.skill_dir = (ne.pos - player.pos).normalized()
				player.facing = player.skill_dir.angle()
				events.push(&"kill_turn", {"from": player.pos, "to": ne.pos, "skill": key})
	if player.trance_t > 0.0 and player.trance_echo > 0.0 and key != player.trance_key:   # 무아지경: 잔상이 같은 판정을 한 번 더(a: 두 번)
		var tp: Dictionary = sp.duplicate()
		tp["mul"] = float(sp.get("mul", 1.0)) * player.trance_echo
		tp.erase("then")
		tp.erase("crack")
		for tk in maxi(player.trance_n, 1):
			_pending.append({"t": 0.25 + 0.2 * float(tk), "p": tp, "origin": origin, "dir": sdir, "src": "skill", "key": key, "kind": "trance"})


# ------------------------------------------------------------------ 기술 진화·룬 변형(g1.3.194, ArtForge가 입힌 칸을 읽음)

## 겁화: 불의 벽 = 퍼지는 고리(SkillMods.ring_wave). 내 자리 + 가까운 내 불(최대 p.fires). 두 벽이 마주치는 자리(두 불 사이 가운데)에
## 불기둥 판정(pillar) — 벽이 그 자리에 닿는 때. 돌려줌 = 벽이 나간 자리들(화면 연출용).
## 진화: back = 끝까지 간 벽이 되돌아오며 한 번 더(a) · merge = 모든 불이 앞 한 줄로 합쳐 달림(b, pop이면 끝에서 터짐 b2) ·
## scorch = 벽이 지난 자리가 탐(a2). 룬 변화는 SkillMods.on_wake.
func _wake_fires(p: Dictionary, key: StringName, def: Dictionary = {}) -> Array:
	var srcs: Array = [player.pos]
	for z: Dictionary in combat.my_fires(player.pos, float(p.get("reach", 18.0)), int(p.get("fires", 3))):
		if (z["pos"] as Vector2).distance_to(player.pos) > 1.5:
			srcs.append(z["pos"])
			z["left"] = maxf(float(z["left"]), 1.0)   # 깨운 불은 벽이 다 나갈 때까지 남음
	var r0 := float(p.get("r0", 1.0))
	var r1 := float(p.get("r1", 9.0))
	var spd := maxf(float(p.get("speed", 14.0)), 1.0)
	var mids: Array = []
	if p.get("merge") is Dictionary:   # 한 줄기 겁화: 불마다 앞 한 줄로 모여 달림 — 불이 많을수록 길고 굵고 셈
		var mg: Dictionary = p["merge"]
		var extra := float(srcs.size() - 1)
		var ln := float(mg.get("length", 14.0)) + float(mg.get("per_len", 3.0)) * extra
		var q := {"shape": "line", "from": 0.5, "length": ln, "width": float(mg.get("width", 3.2)) + 0.6 * extra,
			"mul": float(p.get("mul", 3.0)) * (1.0 + float(mg.get("per_fire", 0.35)) * extra), "knock": float(p.get("knock", 1.0)),
			"look": "fire_river"}
		_pending.append({"t": float(mg.get("delay", 0.12)), "p": q, "origin": player.pos, "dir": player.skill_dir, "src": "skill",
			"key": key, "kind": "merge", "from": srcs})
		if mg.get("pop") is Dictionary:   # 불의 해일: 끝에서 파도가 덮쳐 터짐
			var pp: Dictionary = (mg["pop"] as Dictionary).duplicate()
			pp["shape"] = "circle"
			pp["look"] = "fire_tide"
			_pending.append({"t": float(mg.get("delay", 0.12)) + ln / maxf(float(mg.get("speed", 30.0)), 1.0), "p": pp,
				"origin": player.pos + player.skill_dir * (ln + 0.5 - float(pp.get("radius", 4.0)) * 0.5), "dir": player.skill_dir,
				"src": "skill", "key": key, "kind": "pop"})
		mods.on_wake(def, p, srcs, mids, key)
		return srcs
	for c: Vector2 in srcs:
		mods.ring_wave({"r0": r0, "r1": r1, "speed": spd, "width": float(p.get("width", 1.6)),
			"mul": float(p.get("mul", 3.0)), "knock": float(p.get("knock", 1.0)), "look": "fire_wall"}, c, player.skill_dir, key)
		if bool(p.get("back", false)):   # 두 번 도는 불: 끝까지 간 벽이 안으로 조여 오며 한 번 더
			mods.ring_wave({"r0": r1, "r1": r0, "speed": spd, "width": float(p.get("width", 1.6)), "delay": (r1 - r0) / spd + 0.1,
				"mul": float(p.get("back_mul", p.get("mul", 3.0))), "knock": 0.0, "look": "fire_wall_back"}, c, player.skill_dir, key)
		if p.get("scorch") is Dictionary:   # 불타는 지평선: 벽이 지난 자리가 탐
			var sc: Dictionary = (p["scorch"] as Dictionary).duplicate()
			sc["kind"] = "fire"
			sc["r"] = minf(float(sc.get("r", r1 * 0.7)), r1)
			sc["light"] = true
			combat.add_zone(sc, c, "skill", key)
	var pl: Dictionary = p.get("pillar", {})
	if not pl.is_empty():
		for a in srcs.size():
			for b in range(a + 1, srcs.size()):
				var pa: Vector2 = srcs[a]
				var pb: Vector2 = srcs[b]
				var half := pa.distance_to(pb) * 0.5
				if half > r1:
					continue
				var q := {"shape": "circle", "radius": float(pl.get("r", 1.8)), "mul": float(pl.get("mul", 1.5)),
					"knock": float(pl.get("knock", 1.2)), "launch": float(pl.get("launch", 0.8)), "look": "fire_pillar"}
				mids.append((pa + pb) * 0.5)
				_pending.append({"t": maxf(half - r0, 0.0) / spd + 0.02, "p": q, "origin": (pa + pb) * 0.5,
					"dir": player.skill_dir, "src": "skill", "key": key, "kind": "pillar"})
	mods.on_wake(def, p, srcs, mids, key)
	return srcs


## 이 판정 뒤에 제 판정(then)이 이어지나. 고유 룬(유물)이 붙인 then(uniq)은 「마지막 판정」을 가져가지 않는다(g1.3.380 — 밸런스 스레드: 떨어진 별의 쌍둥이가 낙성의 마지막 몫을 뺏음).
static func _then_own(p: Dictionary) -> bool:
	return p.get("then") is Dictionary and not bool((p["then"] as Dictionary).get("uniq", false))


## 근접 판정 뒤에 잇는 것: 남김(친 자리 장판) · 마지막 판정에서 터짐 · 되돌아옴 · 메아리 · 늘어남(앞으로 한 번 더).
func _skill_after(def: Dictionary, p: Dictionary, i: int, res: Dictionary, key: StringName, sdir: Vector2) -> void:
	var mech: Dictionary = def.get("mech", {})
	if mech.has("leave") and str(def.get("shape", "")) != "spin":
		if str(p.get("shape", "")) == "path":   # 돌진 + 남김 = 달린 길이 띠 장판으로 남음(룬 엮기 1판 숨등 「성문 돌파」, g1.3.387)
			leave_strip(res["a"], res["b"], clampf(float(res["r"]), 0.8, 1.6), float(mech["leave"]), key)
		else:
			var lr := maxf(float(res["r"]), (res["a"] as Vector2).distance_to(res["b"]) * 0.5)
			leave_zone(res["center"], clampf(lr, 1.2, 4.5), float(mech["leave"]), key)
	if i != int(def.get("last_i", -1)) or bool(p.get("split_of", false)) or str(def.get("shape", "")) == "spin":
		return
	var strikes: Array = def.get("strikes", [])
	var sum_mul := 0.0
	for s: Dictionary in strikes:
		if not bool(s.get("split_of", false)) and not bool(s.get("uniq", false)):   # 유물이 붙인 판정은 터짐 몫에 안 셈
			sum_mul += float(s.get("mul", 1.0))
	if mech.has("pop") and str(p.get("shape", "")) != "zone":   # 장판 끝 터짐은 ArtForge가 end_hit로 붙임
		# 파수꾼 넓은 베기는 칼이 지난 호 위 세 자리에서 차례로 터짐(룬 엮기 1판 폭발 「단죄」, g1.3.387).
		# 몫은 셋으로 나눠 한 적이 셋 다 맞아도 옛 한 번 몫을 넘지 않는다(기획서 스레드 12-23).
		var spots := pop_spots(p, res, sdir)
		var pk := 1.0 / float(spots.size())
		for j in spots.size():
			var q := {"shape": "circle", "radius": 2.4 if spots.size() == 1 else 2.0, "mul": sum_mul * float(mech["pop"]) * pk,
				"knock": 0.8, "launch": 0.4}
			_pending.append({"t": 0.22 + POP_STEP * j, "p": q, "origin": spots[j], "dir": sdir, "src": "skill", "key": key, "kind": "pop"})
	if mech.has("return"):   # 끝자리에서 몸 쪽으로 되짚어 오는 띠
		var back: Vector2 = player.pos - (res["center"] as Vector2)
		if back.length() > 1.0:
			var q := {"shape": "line", "from": 0.0, "length": back.length(), "width": 2.0,
				"mul": float(p.get("mul", 1.0)) * float(mech["return"]) * 1.5, "knock": 0.3}
			_pending.append({"t": 0.32, "p": q, "origin": res["center"], "dir": back.normalized(), "src": "skill", "key": key,
				"kind": "return", "from": res["center"]})
	if mech.has("echo"):   # 메아리: 같은 판정들이 룬빛 잔상으로 한 번 더
		for s: Dictionary in strikes:
			if str(s.get("shape", "circle")) in ["proj", "zone", "path"]:
				continue
			var q: Dictionary = s.duplicate()
			q["mul"] = float(s.get("mul", 1.0)) * float(mech["echo"])
			var org := player.skill_to if bool(s.get("aim", false)) else player.pos
			_pending.append({"t": 0.55 + float(s.get("t", 0.0)) - float(p.get("t", 0.0)) + 0.2, "p": q, "origin": org,
				"dir": player.skill_dir.rotated(deg_to_rad(float(s.get("turn", 0.0)))), "src": "skill", "key": key, "kind": "echo"})
	var more := int(def.get("more", 0))
	if more > 0:   # 늘어남(근접): 마지막 두 판정의 간격대로 앞으로 이어 친다
		var last: Dictionary = p
		var prev: Dictionary = strikes[i - 1] if i > 0 and str((strikes[i - 1] as Dictionary).get("shape", "")) == str(p.get("shape", "")) else {}
		var step_at := float(last.get("at", 0.0)) - float(prev.get("at", 0.0)) if not prev.is_empty() else float(last.get("radius", 2.0))
		var step_t := maxf(float(last.get("t", 0.0)) - float(prev.get("t", 0.0)), 0.1) if not prev.is_empty() else 0.15
		for j in more:
			var q: Dictionary = last.duplicate()
			q["at"] = float(last.get("at", 0.0)) + step_at * (j + 1)
			q.erase("then")
			_pending.append({"t": step_t * (j + 1), "p": q, "origin": player.pos, "dir": sdir, "src": "skill", "key": key, "kind": "more"})


## 도는 빛길(빛길 활강 a2): 달린 길(Player.zig_pts, 0.5m마다)이 고리로 이어졌으면 그 안이 터진다.
## 고리 = 나중 자리가 min_len m 넘게 달린 뒤 앞 자리에 close m 안으로 돌아옴. 가운데 = 고리 자리들의 평균, 넓이 = 평균 거리(2~8m).
func _spin_loop(lp: Dictionary, key: StringName) -> void:
	var pts := player.zig_pts
	var close := float(lp.get("close", 4.0))
	var need := float(lp.get("min_len", 10.0))
	for b in range(pts.size() - 1, 0, -1):
		var run := 0.0
		for a in range(b - 1, -1, -1):
			run += (pts[a] as Vector2).distance_to(pts[a + 1])
			if run >= need and (pts[a] as Vector2).distance_to(pts[b]) <= close:
				var c := Vector2.ZERO
				for k in range(a, b + 1):
					c += pts[k]
				c /= float(b - a + 1)
				var rr := 0.0
				for k in range(a, b + 1):
					rr += c.distance_to(pts[k])
				rr = clampf(rr / float(b - a + 1), 2.0, 8.0)
				var q := {"shape": "circle", "radius": rr, "mul": float(lp.get("mul", 2.5)), "knock": 1.2, "launch": 0.8,
					"stun": 0.3, "look": "loop_burst"}
				_pending.append({"t": 0.15, "p": q, "origin": c, "dir": player.skill_dir, "src": "skill", "key": key, "kind": "loop_burst"})
				return


## 친 자리에 남는 장판(룬 변형 남김): 잿불이면 불길, 그 밖은 룬빛 장판(서리 = 느려짐).
func leave_zone(at: Vector2, r: float, t: float, key: StringName) -> void:
	combat.add_zone(_leave_def(key, r, t), at, "skill", key)


## 남김 장판 꼴(속성 돌이 빛·불을 정함).
func _leave_def(key: StringName, r: float, t: float) -> Dictionary:
	var sd: Dictionary = player.skills.get(key, {})
	var el := str(sd.get("elem", ""))
	return {"kind": "fire" if el == "ember" or (el == "" and player.class_id == "berserker") else "rune", "elem": el,
		"r": r, "time": t, "tick": 0.5, "burn": t, "mul": 0.14, "light": true, "slow": 0.3 if el == "frost" else 0.0,
		"vuln": float(sd.get("elem_v", 0.0)) if el == "shadow" else 0.0}


## 띠 장판(돌진이 지나온 길): a에서 b까지, 반너비 r. 한 적은 띠 하나에서만 틱을 받는다(장판 여러 개를 겹쳐 깔지 않음).
func leave_strip(a: Vector2, b: Vector2, r: float, t: float, key: StringName) -> void:
	var d := b - a
	if d.length() < 1.0:
		leave_zone((a + b) * 0.5, maxf(r, 1.2), t, key)
		return
	var z := _leave_def(key, r, t)
	z["length"] = d.length()
	combat.add_zone(z, a, "skill", key, d.normalized())


const POP_STEP := 0.07   ## 호를 따라 터지는 간격(초)


## 터짐 자리: 파수꾼의 90° 넘는 부채꼴 베기는 호 위 셋을 칼이 지나간 차례로, 그 밖은 판정 가운데 하나.
## 차례 = 판정 칸 sweep(1 = 몸 왼쪽 → 오른쪽, 단죄 b_exec에서 잰 칼끝 길, −1 = 반대). Vector2.rotated(+) = 몸 오른쪽.
func pop_spots(p: Dictionary, res: Dictionary, sdir: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var ang := float(p.get("angle", 0.0))
	if player.class_id == "berserker" and str(p.get("shape", "")) == "cone" and ang >= 90.0:
		var o: Vector2 = res["a"]
		var rr := float(res["r"]) * 0.62
		var h := deg_to_rad(minf(ang, 300.0)) / 3.0
		var sw := -1.0 if float(p.get("sweep", 1.0)) < 0.0 else 1.0
		for j in 3:
			out.append(o + sdir.rotated(h * float(j - 1) * sw) * rr)
		return out
	out.append(res["center"])
	return out


## 기술이 적을 맞힐 때 붙는 것: 속성 돌 기본 효과·룬 변화 줄(SkillMods.on_hit)과 이음(다음 적으로 튐).
## 붙은 것끼리는 다시 붙지 않는다(src "rider").
func skill_rider(e: Enemy, key: StringName, amount: float) -> void:
	var sd: Dictionary = player.skills.get(key, {})
	mods.on_hit(e, key, amount)
	var mech: Dictionary = sd.get("mech", {})
	if mech.has("link") and _link_start_ok(key, int(mech["link"])):
		_link_from(e, key, amount, int(mech.get("link_tier", 1)))


var _link_src: Dictionary = {}   ## 기술 칸 → [첫 연쇄가 시작한 때, 그 뒤 시작한 수]


## 한 번 칠 때 연쇄가 시작되는 적의 수 = 이음 값(연쇄 룬 1·2·3단 = 1·2·3명). starts_s초 안에 맞은 적은 한 번 친 것으로 본다.
## 맞은 적마다 모두 이어지면 무리가 클수록 피해가 제곱으로 늘어, 먼저 맞은 적 몇에서만 이어지게 한다.
func _link_start_ok(key: StringName, most: int) -> bool:
	var lk: Dictionary = (data.balance.get("mods", {}) as Dictionary).get("link", {})
	var st: Array = _link_src.get(key, [-99.0, 0])
	if time - float(st[0]) >= float(lk.get("starts_s", 0.2)) - 0.0001:
		st = [time, 0]
	if int(st[1]) >= maxi(most, 1):
		return false
	st[1] = int(st[1]) + 1
	_link_src[key] = st
	return true


## 이음(룬 엮기 1판 연쇄, g1.3.387 — 기획서 스레드 12-23): 튀는 수는 돌 값이 아니라 룬의 단으로 정한다
## (balance mods.link.tier_n: 1단 둘 · 2단 넷). tier_fork = 처음 맞은 적에서 갈라지는 가지 수(2단부터 둘로 갈라짐).
## 한 번 튈 때마다 6m 안 가장 가까운, 아직 안 맞은 적에게 피해 50%. 3단은 가지 끝마다 벼락(end_bolt, 새 규칙 — 단이 들어오기 전엔 안 씀).
func _link_from(e: Enemy, key: StringName, amount: float, tier: int) -> void:
	var lk: Dictionary = (data.balance.get("mods", {}) as Dictionary).get("link", {})
	var ti := clampi(tier, 1, 3) - 1
	var ns: Array = lk.get("tier_n", [2, 4, 4])
	var fs: Array = lk.get("tier_fork", [1, 2, 2])
	var left := int(ns[mini(ti, ns.size() - 1)])
	var forks := int(fs[mini(ti, fs.size() - 1)])
	var r := float(lk.get("range", 6.0))
	var k := float(lk.get("mul", 0.5))
	var skip := {e.id: true}
	var heads: Array = []
	for f in forks:   # 처음 맞은 적에서 forks 갈래
		var nx := _near_enemy(e.pos, r, skip)
		if nx == null or left <= 0:
			break
		skip[nx.id] = true
		_rider_hit(nx, amount * k, e.pos, key, "link")
		heads.append(nx)
		left -= 1
	while left > 0 and not heads.is_empty():   # 갈래마다 한 칸씩 번갈아 이어 감
		var next: Array = []
		for h: Enemy in heads:
			if left <= 0:
				next.append(h)
				continue
			var nx := _near_enemy(h.pos, r, skip)
			if nx == null:
				continue
			skip[nx.id] = true
			_rider_hit(nx, amount * k, h.pos, key, "link")
			next.append(nx)
			left -= 1
		if next == heads:
			break
		heads = next
	var eb: Dictionary = lk.get("end_bolt", {})
	if tier >= 3 and not eb.is_empty():   # 끝난 자리 벼락: 가지 끝 적 둘레 r m에 처음 맞은 피해의 mul배
		var er := float(eb.get("r", 2.0))
		for h: Enemy in heads:
			var at := h.pos
			events.push(&"end_bolt", {"pos": at, "r": er, "skey": key})
			for c in hash.query(at, er + 1.0, 1.2):
				var o := c as Enemy
				if o != null and o.targetable() and o.pos.distance_to(at) - o.radius <= er:
					_rider_hit(o, amount * float(eb.get("mul", 0.6)), at, key, "end_bolt")


func near_enemy(at: Vector2, r: float, skip: Dictionary) -> Enemy:
	return _near_enemy(at, r, skip)


func rider_hit(e: Enemy, amount: float, from: Vector2, key: StringName, how: String) -> void:
	_rider_hit(e, amount, from, key, how)


## 늦게 나가는 판정 하나(진화·룬 변화가 씀): {t, p, origin, dir, src, key, kind, once?, quiet?, follow?, rider?, elem?}.
func schedule(pd: Dictionary) -> void:
	_pending.append(pd)


## 기술의 주 판정 배(장판 룬 변화의 기준): 첫 원·부채꼴 판정, 없으면 1.
func _main_mul(def: Dictionary) -> float:
	for s: Dictionary in def.get("strikes", []):
		if str(s.get("shape", "")) in ["circle", "cone", "line", "proj"]:
			return float(s.get("mul", 1.0))
		if s.has("snap"):
			return float((s["snap"] as Dictionary).get("mul", 1.0))
		if float(s.get("mul", 0.0)) > 0.0:
			return float(s["mul"])
	return 1.0


func _near_enemy(at: Vector2, r: float, skip: Dictionary) -> Enemy:
	var best: Enemy = null
	var best_d := r
	for c in hash.query(at, r, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or skip.has(e.id):
			continue
		var d := e.pos.distance_to(at)
		if d < best_d:
			best_d = d
			best = e
	return best


## 붙은 피해 하나(번개·이음·불탐): 치명타·배수 없이 그대로, 사건 skill_link(화면이 이어진 빛을 그림).
func _rider_hit(e: Enemy, amount: float, from: Vector2, key: StringName, how: String) -> void:
	var dir := (e.pos - from).normalized() if e.pos.distance_squared_to(from) > 1e-4 else Vector2.RIGHT
	var died := e.take_hit(amount, dir, 0.2 if how != "burn" else 0.0, 0.0, 0.0, time)
	wake_pack(e)
	dmg_by["skill"] = float(dmg_by.get("skill", 0.0)) + amount
	events.push(&"hit", {"id": e.id, "dmg": amount, "crit": false, "pos": e.pos, "dir": dir, "died": died,
		"combo": 2, "skill": key, "src": "rider", "rider": how})
	if how != "burn" and _link_line_ok(how):
		var sd: Dictionary = player.skills.get(key, {})
		events.push(&"skill_link", {"from": from, "to": e.pos, "how": how, "elem": str(sd.get("elem", "")), "skey": key})
	if died:
		mods.on_kill(e, key)
		_on_kill(e, dir)


var _line_cast := -1   ## 번개 줄을 세는 한 번 쓰기(player.cast_n)
var _line_n := 0


## 번개·이음 줄은 한 번 쓸 때 mods.link.lines_cap(16)개까지만 그린다. 넘친 것은 줄만 빼고 피해는 그대로(기획서 스레드 12-23).
func _link_line_ok(how: String) -> bool:
	if how != "link" and how != "bolt":
		return true
	if player.cast_n != _line_cast:
		_line_cast = player.cast_n
		_line_n = 0
	_line_n += 1
	return _line_n <= int(((data.balance.get("mods", {}) as Dictionary).get("link", {}) as Dictionary).get("lines_cap", 16))


## 불탐(룬 변형 잿불): 0.5초마다.
func _tick_burns() -> void:
	for e in enemies:
		if e.burn_t <= 0.0:
			continue
		e.burn_t = maxf(e.burn_t - dt, 0.0)
		e.burn_tick -= dt
		if e.burn_tick <= 0.0 and e.targetable():
			e.burn_tick = 0.5
			_rider_hit(e, e.burn_dps * 0.5, e.pos, player.skill_key, "burn")


## 판정 하나: p = {shape: circle|line|path|cone, radius|length|width|angle|at|from|ahead, mul, knock, stun, launch}.
## origin·dir = 판정 기준(보통 플레이어 자리·바라보는 쪽). once = 이미 맞은 적 id(한 번만 맞게). 돌려줌 = 모양·맞은 수.
## read = 이 판정이 새긴 문자를 덮치면 읽어 터뜨리나(문자 폭발·장판 자신은 false — 끝없이 이어지지 않게).
func strike_area(p: Dictionary, origin: Vector2, dir: Vector2, src: String, key: StringName, once: Dictionary, read := true) -> Dictionary:
	var shape := str(p.get("shape", "circle"))
	var mul := float(p.get("mul", 1.0))
	var knock := float(p.get("knock", 0.0))
	var stun := float(p.get("stun", 0.0))
	var launch := float(p.get("launch", 0.0))
	var a := origin
	var b := origin
	var reach := 0.0
	var half := PI
	var center := origin
	match shape:
		"path":    # 돌진해 지나온 길(출발점 → 지금 자리 조금 앞)
			a = player.skill_from
			b = player.pos + dir * float(p.get("ahead", 1.0))
			reach = float(p.get("width", 2.0)) * 0.5
			center = (a + b) * 0.5
		"stroke":   # 룬 문자의 한 획(g1.3.125 룬 문자 시험): a·b = [앞(m), 오른쪽(m)] — 바라보는 쪽 기준 선분, width = 획 굵기
			var side := Vector2(-dir.y, dir.x)
			var pa: Array = p.get("a", [1.0, 0.0])
			var pb: Array = p.get("b", [4.0, 0.0])
			var mk := player.meet_k if bool(p.get("meet", false)) else 1.0   # 쌍익 투척: 만나는 자리까지 앞 칸을 줄임
			a = origin + dir * float(pa[0]) * mk + side * float(pa[1])
			b = origin + dir * float(pb[0]) * mk + side * float(pb[1])
			reach = float(p.get("width", 1.4)) * 0.5
			center = (a + b) * 0.5
		"line":
			a = origin + dir * float(p.get("from", 0.4))
			b = origin + dir * float(p.get("length", 6.0))
			reach = float(p.get("width", 2.0)) * 0.5
			center = (a + b) * 0.5
		"seg":   # 정한 두 점 사이(되짚는 돌진 길·덫 사이 번개·탄이 지난 줄)
			a = p["pa"]
			b = p["pb"]
			reach = float(p.get("width", 2.0)) * 0.5
			center = (a + b) * 0.5
		"ring":   # 퍼지는 고리 한 겹: radius ± width/2
			center = origin + dir * float(p.get("at", 0.0))
			a = center
			b = center
			reach = float(p.get("radius", 3.0)) + float(p.get("width", 1.4)) * 0.5
		"cone":
			reach = float(p.get("length", 5.0))
			half = deg_to_rad(float(p.get("angle", 60.0))) * 0.5
			b = origin + dir * reach
			center = origin + dir * reach * 0.5
			if half > PI * 0.5:   # 뒤까지 감싸는 넓은 부채꼴(처형 베기 300°): 찾는 원을 몸 가운데로
				b = origin
				center = origin
		_:
			center = origin + dir * float(p.get("at", 0.0)) + Vector2(-dir.y, dir.x) * float(p.get("side", 0.0))
			a = center
			b = center
			reach = float(p.get("radius", 3.0))
	var query_r := a.distance_to(b) * 0.5 + reach + 1.5
	if combat != null and (src == "combo" or src == "skill") and not bool(p.get("no_shatter", false)):   # 천벽: 내 공격이 빛의 벽에 닿으면 그 부분이 앞으로 쏟아짐(벽 제 틱은 빼고)
		combat.wall_struck(center, a.distance_to(b) * 0.5 + reach, key)
		laws.struck(self, center, a.distance_to(b) * 0.5 + reach, key)
	var slow_k := float(p.get("slow", 0.0))
	if read and combat != null:
		combat.read_glyphs_in(center, a.distance_to(b) * 0.5 + reach, key)
	var hit_n := 0
	var killed := 0
	var bloom: Array[Vector2] = []   # 상처가 터진 자리(꽃잎이 옆 적에게 — wound_spread)
	var hit_at: Array = []   # 맞은 적 자리(전격 봉쇄망 그물 번짐)
	var dead_at: Array[Vector2] = []   # 이 판정에 쓰러진 자리(마지막 황혼 a2 — 빛이 다음 적에게 옮아감)
	var gather_id := -1
	if bool(p.get("gather", false)):   # 상흔 개화 b 한 송이: 둘레 상처를 가장 상처가 많은 적 하나에게 모음(그 적만 맞음, 다른 적의 상처는 사라짐)
		var best: Enemy = null
		var tot := 0
		for c in hash.query(center, query_r, 1.2):
			var ge := c as Enemy
			if ge == null or not ge.targetable() or ge.wounds <= 0 or ge.pos.distance_to(center) - ge.radius > reach:
				continue
			tot += ge.wounds
			if best == null or ge.wounds > best.wounds or (ge.wounds == best.wounds and ge.pos.distance_to(center) < best.pos.distance_to(center)):
				best = ge   # 같으면 가운데에 가까운 적
		if best != null:
			for c in hash.query(center, query_r, 1.2):
				var ge := c as Enemy
				if ge != null and ge != best and ge.wounds > 0 and ge.pos.distance_to(center) - ge.radius <= reach:
					events.push(&"petal", {"from": ge.pos, "to": best.pos, "skill": key})
					ge.wounds = 0
			best.wounds = mini(tot, int(p.get("gather_max", 30)))
			gather_id = best.id
	for c in hash.query(center, query_r, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or once.has(e.id):
			continue
		var from_pt := center
		if shape == "line" or shape == "path" or shape == "stroke" or shape == "seg":
			from_pt = Geometry2D.get_closest_point_to_segment(e.pos, a, b)
			if e.pos.distance_to(from_pt) - e.radius > reach:
				continue
		elif shape == "ring":
			var rd := e.pos.distance_to(center)
			if absf(rd - float(p.get("radius", 3.0))) - e.radius > float(p.get("width", 1.4)) * 0.5:
				continue
			if p.has("angle") and rd > 0.2 and absf(angle_difference(dir.angle(), (e.pos - center).angle())) > deg_to_rad(float(p["angle"])) * 0.5 + atan2(e.radius, rd):
				continue   # 부채꼴 파도(얼음골): 고리 가운데 angle°만
		elif shape == "cone":
			from_pt = origin
			var d := e.pos - origin
			if d.length() - e.radius > reach:
				continue
			if d.length_squared() > 0.04 and absf(angle_difference(dir.angle(), d.angle())) > half + atan2(e.radius, d.length()):
				continue
		elif e.pos.distance_to(center) - e.radius > reach:
			continue
		if bool(p.get("wounded_only", false)) and e.wounds <= 0:
			continue   # 쌍도끼 상흔 개화·마지막 황혼: 상처 난 적만
		if bool(p.get("gather", false)) and e.id != gather_id:
			continue
		var emul := mul
		var popped := false
		if float(p.get("per_wound", 0.0)) > 0.0 and e.wounds >= int(p.get("wound_need", 1)):   # 상처를 터뜨림: 수만큼 세게
			emul += float(p["per_wound"]) * float(e.wounds) * (1.0 + player.growth.gear("wound_dmg"))   # 쌍도끼 옵션 「상처」
			popped = bool(p.get("consume", true))
		var is_crit := (auto_rng if src == "auto" else rng).chance(player.crit + (mods.crit_bonus(e, key) if src == "skill" else 0.0))
		var amount := player.base_dmg * emul * player.dmg_mul() * (player.crit_k(e) if is_crit else 1.0) * combat.dmg_k(e) * out_k(e, src, key)
		if src == "skill" and key == player.skill_key:
			amount *= player.burn_k   # 불씨를 태운 무거운 기술
			if player.guard_hits > 0 and float(p.get("counter_k", 0.0)) > 0.0:
				amount *= float(p["counter_k"])   # 잿빛 방벽: 버틴 뒤 받아치기
			if float(p.get("per_block", 0.0)) > 0.0:   # 불락의 성벽: 막은 만큼 두꺼워진 성벽
				amount *= 1.0 + float(p["per_block"]) * float(mini(player.guard_hits, int(p.get("block_cap", 8))))
		var away := e.pos - from_pt
		if shape == "line" or shape == "path" or shape == "stroke" or shape == "seg":   # 띠에 맞으면 앞으로 밀리며 옆으로 비킨다
			away = dir * 0.6 + (away.normalized() if away.length_squared() > 1e-6 else Vector2.ZERO) * 0.4
			if bool(p.get("side_knock", false)):   # 문을 부수는 자: 길 밖으로 크게 튕김
				away = (away - dir * away.dot(dir)).normalized() + dir * 0.3 if (away - dir * away.dot(dir)).length_squared() > 1e-4 else dir.orthogonal()
		var hdir := away.normalized() if away.length_squared() > 1e-6 else dir
		var brk: float = float(p.get("break", 1.0)) * (mods.break_k(e, key) if src == "skill" else 1.0)
		var died := e.take_hit(amount, hdir, knock, stun, launch, time, brk)
		if popped:
			events.push(&"wound_burst", {"id": e.id, "pos": e.pos, "n": e.wounds, "skill": key})
			e.wounds = 0
			bloom.append(e.pos)
		if not died and not popped and (src == "skill" or src == "combo"):
			died = _wound_hit(e, int(p.get("wound_add", 0)), key)
			if p.get("crack") is Dictionary:   # 천 개의 상처: 금이 감
				_crack(e, p["crack"], key)
		if slow_k > 0.0:
			e.slow(slow_k, 1.5)
		if float(p.get("freeze", 0.0)) > 0.0 and not died and e.freeze(float(p["freeze"])):   # 얼음 파도에 갇힘(얼음골)
			events.push(&"freeze", {"id": e.id, "pos": e.pos, "t": float(p["freeze"])})
		once[e.id] = true
		wake_pack(e)
		hit_n += 1
		dmg_by[src] = float(dmg_by.get(src, 0.0)) + amount
		events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": is_crit, "pos": e.pos, "dir": hdir, "died": died,
			"combo": 2, "skill": key, "src": src, "launch": launch if not e.poise else 0.0})
		uniq.on_hit(e, src, amount, key)
		hit_at.append(e.pos)
		if combat != null:
			combat.bound_hit(e, src)   # 거수 포박: 사슬에 묶인 적을 치면 둘레로 번개
		if died:
			killed += 1
			dead_at.append(e.pos)
			if src == "skill" or src == "device":
				mods.on_kill(e, key)
				if p.get("kill_split") is Dictionary:
					_kill_split(p["kill_split"], e.pos, hdir, key)
			_on_kill(e, hdir)
		if src == "skill" and tree != null:
			tree.on_skill_hit(e, amount, key, is_crit)
		if is_crit and tree != null:
			tree.on_crit(e, amount, src, key, died)
		if is_crit and src != "auto":
			_crit_chain(e)
		if src == "auto" and tree != null:
			tree.on_auto_hit(e, key, amount)
		if src == "skill" and (read or bool(mods.ctx.get("snap", false))):   # 장판 틱(read = false)에는 붙지 않음 — 번개·이음이 끝없이 튀지 않게
			skill_rider(e, key, amount)
		elif src == "skill" and bool(mods.ctx.get("zone", false)):   # 기술의 주 장판(잉걸 문자) 틱: 룬 변화 「맞힐 때」만
			mods.on_hit(e, key, amount)
		elif src == "glyph" and mods.ctx.has("glyph"):   # 문자가 읽혀 터짐: 새긴 기술의 룬 변화(된서리 — 「마지막」 = 터짐에 맞음)
			skill_rider(e, mods.ctx["glyph"], amount)
	if p.get("wound_spread") is Dictionary and not bloom.is_empty():   # 상흔 개화: 터진 꽃의 꽃잎 칼날이 옆 적(맞지 않은)에게 날아가 새 상처
		var ws: Dictionary = p["wound_spread"]
		var wq := {"shape": "circle", "radius": 0.05, "mul": float(ws.get("mul", 0.2)), "wound_add": int(ws.get("add", 1)) - 1}
		for bp: Vector2 in bloom:
			for k in int(ws.get("n", 2)):
				var ne := _near_enemy(bp, float(ws.get("r", 4.0)), once)
				if ne == null:
					break
				var others := {}
				for c2 in hash.query(ne.pos, ne.radius + 2.0, 1.2):
					if c2 != ne and c2 is Enemy:
						others[(c2 as Enemy).id] = true
				var sr := strike_area(wq, ne.pos, dir, src, key, others, false)
				once[ne.id] = true
				hit_n += int(sr["hits"])
				killed += int(sr["kills"])
				events.push(&"petal", {"from": bp, "to": ne.pos, "skill": key})
	if p.get("kill_jump") is Dictionary and not dead_at.is_empty():   # 마지막 황혼 a2: 쓰러진 적의 빛이 가장 가까운 다음 적에게(쓰러뜨리면 또, n번까지)
		var kj: Dictionary = p["kill_jump"]
		var jq := {"shape": "circle", "radius": 0.05, "mul": float(kj.get("mul", 0.5)), "look": "light_jump"}
		var left := int(kj.get("n", 4))
		while left > 0 and not dead_at.is_empty():
			var from_pt: Vector2 = dead_at.pop_front()
			var ne := _near_enemy(from_pt, float(kj.get("r", 6.0)), once)
			if ne == null:
				continue
			left -= 1
			var others := {}
			for c2 in hash.query(ne.pos, ne.radius + 2.0, 1.2):
				if c2 != ne and c2 is Enemy:
					others[(c2 as Enemy).id] = true
			var to_pt := ne.pos
			var jr := strike_area(jq, ne.pos, dir, src, key, others, false)
			once[ne.id] = true
			hit_n += int(jr["hits"])
			killed += int(jr["kills"])
			events.push(&"light_jump", {"from": from_pt, "to": to_pt, "skill": key})
			if int(jr["kills"]) > 0:
				dead_at.append(to_pt)
	if combat != null and not hit_at.is_empty():   # 그물 위의 적을 맞히면 그물 안 다른 적 모두에게 번짐(대쇠뇌 전격 봉쇄망)
		combat.net_spread(hit_at, mul, src, key, once)
	if src != "auto":
		if shape == "cone":
			inter.strike(self, "cone", origin, dir, a, b, reach, half, 2)
		else:
			inter.strike(self, "seg", origin, dir, a, b, reach, half, 2)
	return {"a": a, "b": b, "r": reach, "center": center, "hits": hit_n, "kills": killed}


var _gale_from := Vector2.INF
## 바람을 부르는 춤(무아지경 a2): 무아지경 동안 every m 움직일 때마다 그 자리에 칼바람 장판.
func _trance_gale() -> void:
	var tt := player.trance_trail
	if _gale_from == Vector2.INF or _gale_from.distance_to(player.pos) > 30.0:
		_gale_from = player.pos
	if _gale_from.distance_to(player.pos) < float(tt.get("every", 1.5)):
		return
	_gale_from = player.pos
	combat.add_zone({"kind": "gale", "r": float(tt.get("r", 2.0)), "time": float(tt.get("time", 2.0)), "tick": float(tt.get("tick", 0.5)),
		"burn": float(tt.get("time", 2.0)), "mul": float(tt.get("mul", 0.1)), "max": int(tt.get("max", 8))}, player.pos, "skill", player.trance_key)


## 거수 사냥(쌍도끼, 12-23): 막 쓴 도약 기술에 leap_big이 있으면 커서 둘레(leap_big m)에서 가장 큰 적(정예·무거운 몸·생명 최대)
## 에게 뛰어 그 몸 위에 내림. 큰 적이 없으면 커서 자리(무리 한가운데) 그대로.
func _leap_big() -> void:
	var def: Dictionary = player.skills.get(player.skill_key, {})
	if not def.has("leap_big") or not def.has("leap"):
		return
	var best: Enemy = null
	for c in hash.query(player.skill_cursor, float(def["leap_big"]), 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or not (e.heavy() or e.rank != "normal"):
			continue
		if e.pos.distance_to(player.pos) > float(def["leap"]) + e.radius:
			continue
		if best == null or e.hp_max > best.hp_max:
			best = e
	if best != null:
		var to := best.pos - player.skill_dir * minf(best.radius * 0.5, 0.5)
		if nav == null or nav.walkable(to):
			player.skill_to = to
			player.skill_dir = (to - player.pos).normalized() if to.distance_to(player.pos) > 0.2 else player.skill_dir


## 천 개의 상처: 금(crack {t, mul, spread, shatter, end_k}). spread = 금 간 적이 쓰러지면 곁 적에게 금이 번짐(a),
## shatter = 터진 금이 곁의 금 간 적까지(a2), end_k = 금이 끝날 때 남은 상처가 모두 한꺼번에 터짐(b2).
func _crack(e: Enemy, cr: Dictionary, key: StringName) -> void:
	e.crack_t = float(cr.get("t", 6.0))
	e.crack_mul = float(cr.get("mul", 1.0))
	e.crack_spread = cr.get("spread", {})
	e.crack_shatter = cr.get("shatter", {})
	e.crack_key = key
	if float(cr.get("end_k", 0.0)) > 0.0:
		_pending.append({"t": e.crack_t - 0.05, "crack_end": float(cr["end_k"]), "follow": e.id, "key": key, "src": "skill"})   # 금이 끝나기 바로 앞


## 쌍도끼 상처(12-23 g1.3.334): 쌍도끼(kits.<무기>.wounds)로 맞은 적에게 상처 1 + more. 금이 간 적(crack_t)은 먼저 상처 하나가 터져
## crack_mul배 한 대 더. 돌려줌: 그 한 대로 쓰러졌나(쓰러짐 처리는 부른 쪽이).
func _wound_hit(e: Enemy, more: int, key: StringName) -> bool:
	var wk: Dictionary = data.kit().get("wounds", {})
	if wk.is_empty():
		return false
	var died := false
	if e.crack_t > 0.0 and e.wounds > 0:   # 금 하나가 터짐(이 한 대는 새 상처를 내지 않음, 금이 다 터지면 끝)
		e.wounds -= 1
		if e.wounds == 0:
			e.crack_t = 0.0
		var ck := e.crack_key if e.crack_key != &"" else key   # 터짐은 금을 낸 기술의 피해 배(진화 hit_k)를 따름
		var amt := player.base_dmg * e.crack_mul * player.dmg_mul() * combat.dmg_k(e) * out_k(e, "skill", ck)
		var ld0 := e.last_dmg   # 부른 쪽의 맞음 사건이 제 한 대 값을 쓰도록 되돌려 둠
		var lb0 := e.last_blocked
		died = e.take_hit(amt, Vector2.ZERO, 0.0, 0.0, 0.0, time)
		dmg_by["skill"] = float(dmg_by.get("skill", 0.0)) + amt
		events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": false, "pos": e.pos, "dir": Vector2.ZERO,
			"died": died, "combo": 2, "skill": ck, "src": "skill", "launch": 0.0, "crack": true})
		e.last_dmg = ld0
		e.last_blocked = lb0
		if not e.crack_shatter.is_empty():   # 천 개의 상처 a2 산산조각: 터진 금이 곁의 금 간 적까지 깨뜨림
			var cs := e.crack_shatter
			for c in hash.query(e.pos, float(cs.get("r", 2.5)) + 1.2, 1.2):
				var o := c as Enemy
				if o == null or o == e or not o.targetable() or o.crack_t <= 0.0 or o.pos.distance_to(e.pos) - o.radius > float(cs.get("r", 2.5)):
					continue
				var oa := player.base_dmg * float(cs.get("mul", 0.5)) * player.dmg_mul() * combat.dmg_k(o) * out_k(o, "skill", ck)
				var od := o.take_hit(oa, (o.pos - e.pos).normalized(), 0.3, 0.0, 0.0, time)
				dmg_by["skill"] = float(dmg_by.get("skill", 0.0)) + oa
				events.push(&"hit", {"id": o.id, "dmg": o.last_dmg, "block": o.last_blocked, "crit": false, "pos": o.pos, "dir": Vector2.ZERO,
					"died": od, "combo": 2, "skill": ck, "src": "skill", "launch": 0.0, "shatter": true})
				if od:
					_on_kill(o, Vector2.ZERO)
		return died   # 쓰러짐 처리(_on_kill)는 부른 쪽이
	e.add_wound(1 + more, int(wk.get("max", 10)), float(wk.get("time", 6.0)))
	return false


## 절명의 일격(양손도끼, 12-23): 이 판정에 쓰러진 적이 두 쪽으로 갈라져 맞은 쪽(뒤)으로 날아가 무리에 부딪힘.
## ks = {n 조각 수, spread 벌어짐°, length, width, mul, knock, delay}. 조각은 다시 갈라지지 않는다(이 칸이 없는 판정).
func _kill_split(ks: Dictionary, at: Vector2, dir: Vector2, key: StringName) -> void:
	var n := maxi(int(ks.get("n", 2)), 1)
	var spread := deg_to_rad(float(ks.get("spread", 40.0)))
	for j in n:
		var a := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(j) / float(n - 1))
		var q := {"shape": "line", "from": 0.3, "length": float(ks.get("length", 5.0)), "width": float(ks.get("width", 1.6)),
			"mul": float(ks.get("mul", 1.0)), "knock": float(ks.get("knock", 1.2)), "look": "split_half"}
		schedule({"t": float(ks.get("delay", 0.06)), "p": q, "origin": at, "dir": dir.rotated(a), "src": "skill", "key": key,
			"kind": "kill_split"})
	events.push(&"kill_split", {"pos": at, "dir": dir, "n": n, "skey": key})


## 심연 개방(양손도끼 파암꾼, 12-23): 틈 위의 약한 적이 떨어져 사라짐(보통 적만 — 정예·이름난 적·보스는 안 떨어짐).
func fall_kill(e: Enemy, key: StringName) -> void:
	if e == null or not e.targetable() or e.rank != "normal":
		return
	var died := e.take_hit(e.hp + 1.0, Vector2.ZERO, 0.0, 0.0, 0.0, time, 0.0)
	events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": false, "crit": false, "pos": e.pos, "dir": Vector2.ZERO, "died": died,
		"combo": 2, "skill": key, "src": "skill", "fall": true})
	events.push(&"fall", {"id": e.id, "pos": e.pos, "skey": key})
	if died:
		mods.on_kill(e, key)
		_on_kill(e, Vector2.ZERO)


func _tick_pending() -> void:
	for j in range(_pending.size() - 1, -1, -1):
		var pd: Dictionary = _pending[j]
		pd["t"] = float(pd["t"]) - dt
		if float(pd["t"]) > 0.0:
			continue
		_pending.remove_at(j)
		if pd.has("proj"):   # 늦게 나가는 화살(메아리 화살 룬)
			combat.fire(pd["origin"], pd["dir"], pd["proj"], str(pd["src"]), pd["key"])
			continue
		if pd.has("fan"):   # 늦게 나가는 부채꼴 화살·탄(세 번째는 두 번의 둘째)
			combat.fire_fan(pd["origin"], pd["dir"], pd["fan"], str(pd["src"]), pd["key"])
			continue
		if pd.has("zone"):   # 늦게 까는 바닥(쉬지 않는 비)
			combat.add_zone(pd["zone"], pd["origin"], str(pd["src"]), pd["key"], pd["dir"])
			continue
		if pd.has("pick"):   # 가장 센 적에게 하나씩(멸망의 화살비 기둥 화살·산만 한 화살)
			_drop_picks(pd)
			continue
		if pd.has("end_at"):   # 룬 변화 「끝」을 그 자리에(얼음골 파도 끝)
			mods.end_here(pd["key"], pd["end_at"], float(pd.get("ref", 1.0)), pd["dir"])
			continue
		if pd.has("crack_end"):   # 만 개의 상처(천 개의 상처 b2): 금이 끝날 때 남은 상처가 모두 한꺼번에 터짐
			var ce := enemy_by_id(int(pd["follow"]))
			if ce != null and ce.targetable() and ce.wounds > 0 and ce.crack_t <= 0.1:   # 금이 새로 덮였으면 그 금의 끝에서
				var n := ce.wounds
				ce.wounds = 0
				ce.crack_t = 0.0
				_rider_hit(ce, player.base_dmg * ce.crack_mul * float(pd["crack_end"]) * float(n) * player.dmg_mul() * combat.dmg_k(ce) * out_k(ce, "skill", pd["key"]),
					ce.pos, pd["key"], "crack_end")
			continue
		if pd.has("rider"):   # 늦은 한 번 더(룬 변화 다시 베기·그림자): 그 적이 아직 있으면 그대로
			var te := enemy_by_id(int(pd.get("follow", -1)))
			if te != null and te.targetable():
				_rider_hit(te, float(pd["rider"]), te.pos, pd["key"], str(pd.get("how", "blade")))
			continue
		var once: Dictionary = pd.get("once", {})
		var cap: Dictionary = pd.get("cap", {})   # 한 적이 이 묶음에 많아야 n번(천 글자의 폭풍 글자 — 한 적에 셋까지)
		if not cap.is_empty():
			once = {}
			var cnt0: Dictionary = cap["cnt"]
			for id: Variant in cnt0:
				if int(cnt0[id]) >= int(cap.get("n", 3)):
					once[id] = true
		var once_n := once.size()
		var p: Dictionary = pd["p"]
		var origin: Vector2 = pd["origin"]
		if pd.has("follow"):   # 그 적 자리에(벼락·벌집·매가 내린다)
			var fe := enemy_by_id(int(pd["follow"]))
			if fe != null and fe.targetable():
				origin = fe.pos
		var dir: Vector2 = pd["dir"]
		mods.ctx = {"last": bool(pd.get("last", false)), "i": -1, "fam": bool(pd.get("fam", false))}
		var res := strike_area(p, origin, dir, str(pd["src"]), pd["key"], once, not bool(pd.get("quiet", false)))
		mods.ctx = {}
		if not cap.is_empty() and once.size() > once_n:   # 새로 맞은 적(once에 새로 든 id)만 셈
			var cnt: Dictionary = cap["cnt"]
			for id: Variant in once:
				if int(cnt.get(id, 0)) < int(cap.get("n", 3)):
					cnt[id] = int(cnt.get(id, 0)) + 1
		if bool(pd.get("silent", false)):
			continue
		events.push(&"delayed_strike", {"key": pd["key"], "sub": str(pd["kind"]), "src": str(pd["src"]),   # "kind"는 사건 이름 자리라 덮어써짐 → "sub"
			"pos": origin, "dir": dir, "center": res["center"], "radius": res["r"], "shape": str(p.get("shape", "circle")),
			"hits": res["hits"], "kills": res["kills"], "from": pd.get("from", origin), "elem": str(pd.get("elem", "")),
			"look": str(p.get("look", "")), "a": res["a"], "b": res["b"]})
		if p.has("then"):   # 이어지는 판정(고유 「빈 옥좌의 칙령」·「해가 진 날의 고리」 — then 안의 then)
			var q: Dictionary = p["then"]
			_pending.append({"t": float(q.get("delay", 0.4)), "p": q, "origin": origin, "dir": dir, "src": str(pd["src"]),
				"key": pd["key"], "kind": str(pd["kind"]), "last": (str(pd["kind"]) == "then" or bool(pd.get("then_last", false))) and not _then_own(q) and not bool(q.get("uniq", false)),
				"then_last": bool(pd.get("then_last", false))})


## 기둥 화살(pick): 그때 둘레 r m 안의 가장 센 적 n에게 step초 사이로 하나씩 내리꽂음(적이 적으면 한 적이 여럿). 적이 없으면 앞으로 줄지어.
## 다 꽂힌 뒤 룬 변화 「끝」(at pillars)이 꽂힌 자리마다.
func _drop_picks(pd: Dictionary) -> void:
	var pk: Dictionary = pd["pick"]
	var origin: Vector2 = pd["origin"]
	var dir: Vector2 = pd["dir"]
	var n := maxi(int(pk.get("n", 1)), 1)
	var tg := combat.pick_strong(origin, float(pk.get("r", 16.0)), n)
	var spots: Array[Vector2] = []
	var q: Dictionary = pk.duplicate()
	q["shape"] = "circle"
	for j in n:
		var at := origin + dir * (4.0 + 2.5 * j)
		var sub := {"t": float(pk.get("fall", 0.0)) + float(pk.get("step", 0.1)) * j + 0.001, "p": q, "origin": at, "dir": dir, "src": str(pd["src"]), "key": pd["key"],
			"kind": str(pk.get("look", "sky_pillar")), "last": bool(pk.get("last", true))}
		if j < tg.size():
			at = tg[j].pos
			sub["origin"] = at
			sub["follow"] = tg[j].id
		spots.append(at)
		_pending.append(sub)
	events.push(&"sky_pillars", {"pos": origin, "spots": spots, "ids": tg.map(func(e: Enemy) -> int: return e.id), "skey": pd["key"],
		"look": str(pk.get("look", "sky_pillar")), "step": float(pk.get("step", 0.1)), "fall": float(pk.get("fall", 0.0))})
	mods.on_spots(spots, float(pk.get("mul", 1.0)), pd["key"], bool(pk.get("last", true)))


## 자동 2 · 룬 칼날(켜짐/꺼짐 주기로 몸 둘레를 도는 칼 3자루) · 자동 3 · 검기 파동(주기마다 가까운 적 쪽으로 날아감).
func _tick_auto() -> void:
	if not auto_on or data.section("auto").is_empty() or player.act == Player.Act.DOWN:
		waves.clear()
		return
	var au: Dictionary = data.section("auto")
	_tick_auto_rush()
	if au.has("blades") and auto_ready("blades"):
		_tick_blades(au["blades"])
	if au.has("wave") and auto_ready("wave"):
		_tick_wave(au["wave"])


## 모두 깨어남(등불 깨움의 룬 셋째 단): 맺음 기술을 쓰면 t초 동안 자동 룬이 쉬지 않고 터진다 — 비검은 every초마다, 검륜은 쉬지 않고, 파편은 반드시.
func _tick_auto_rush() -> void:
	var nd := player.growth.tree_node("int.auto_all")
	if player.ult_n != _rush_ult:
		if player.ult_n > _rush_ult and not nd.is_empty():
			auto_rush = float(nd.get("t", 4.0))
			events.push(&"auto_rush", {"pos": player.pos, "t": auto_rush})
		_rush_ult = player.ult_n
	auto_rush = maxf(auto_rush - dt, 0.0)
	if auto_rush > 0.0:
		wave_t = minf(wave_t, float(nd.get("every", 0.35)))
		blades_t = 0.0


func _tick_blades(bl: Dictionary) -> void:
	var on := float(bl["on"])
	blades_t = fposmod(blades_t + dt, on + float(bl["off"]))
	if blades_t < on:
		for k in int(bl["count"]):
			var bp := blade_pos(k)
			var hr := float(bl["hit_r"])
			for c in hash.query(bp, hr + 1.0, 1.2):
				var e := c as Enemy
				if e == null or not e.targetable() or e.pos.distance_to(bp) - e.radius > hr:
					continue
				var hk := "%d|%d" % [k, e.id]
				if float(_blade_hit.get(hk, -1.0)) > time:
					continue
				_blade_hit[hk] = time + float(bl["rehit"])
				_auto_hit(e, float(bl["mul"]), float(bl.get("knock", 0.0)), (e.pos - player.pos).normalized(), &"blades")


## 자동 · 파동 룬(광전사 초승달) / 추적 깃 룬(사냥꾼) / 떠도는 책 룬(마법사): 주기마다 가까운 적 쪽으로 날아감.
## style이 있으면 화살·탄(ClassCombat — count마리에게 하나씩, homing이면 휘어 감), 없으면 땅을 스치는 초승달(waves).
func _tick_wave(wv: Dictionary) -> void:
	wave_t -= dt
	if wave_t <= 0.0 and wv.has("style"):
		var tg := _wave_targets(float(wv["seek"]), int(wv.get("count", 1)))
		if tg.is_empty():
			wave_t = 0.2
		else:
			wave_t = float(wv["period"])
			var p := wv.duplicate()
			p["pierce"] = 0
			for e: Enemy in tg:
				var d := (e.pos - player.pos).normalized()
				combat.fire(player.pos + d * 0.4, d, p, "auto", &"wave", e.id if bool(wv.get("homing", false)) else -1)
			events.push(&"auto_wave", {"pos": player.pos, "dir": (tg[0].pos - player.pos).normalized(), "speed": float(wv["speed"]),
				"range": float(wv["range"]), "width": float(wv["width"]), "style": str(wv["style"])})
		return
	if wave_t <= 0.0:
		var tgt := _wave_target(float(wv["seek"]))
		if tgt != null:
			var d := (tgt.pos - player.pos).normalized()
			waves.append({"pos": player.pos + d * 0.6, "dir": d, "left": float(wv["range"]), "hit": {}})
			events.push(&"auto_wave", {"pos": player.pos + d * 0.6, "dir": d, "speed": float(wv["speed"]),
				"range": float(wv["range"]), "width": float(wv["width"])})
			wave_t = float(wv["period"])
		else:
			wave_t = 0.2
	for j in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[j]
		var step := minf(float(wv["speed"]) * dt, float(w["left"]))
		var a: Vector2 = w["pos"]
		var b: Vector2 = a + (w["dir"] as Vector2) * step
		var hit: Dictionary = w["hit"]
		for c in hash.query((a + b) * 0.5, step + float(wv["width"]), 1.2):
			var e := c as Enemy
			if e == null or not e.targetable() or hit.has(e.id):
				continue
			var near := Geometry2D.get_closest_point_to_segment(e.pos, a, b)
			if e.pos.distance_to(near) - e.radius > float(wv["width"]) * 0.5:
				continue
			hit[e.id] = true
			_auto_hit(e, float(wv["mul"]), float(wv.get("knock", 0.0)), w["dir"], &"wave")
		w["pos"] = b
		w["left"] = float(w["left"]) - step
		if float(w["left"]) <= 0.0 or (nav != null and not nav.walkable(b)):
			waves.remove_at(j)


## 룬 칼날 k번째의 지금 자리(화면도 같은 식으로 그린다).
func blade_pos(k: int) -> Vector2:
	var bl: Dictionary = data.section("auto")["blades"]
	var n := int(bl["count"])
	return player.pos + Vector2.from_angle(time * float(bl["spin"]) + TAU * float(k) / float(n)) * float(bl["radius"])


## 룬 칼날이 지금 켜져 있나, 켜짐/꺼짐이 몇 초 남았나(화면·막대 칸 표시).
func blades_state() -> Dictionary:
	var bl: Dictionary = data.section("auto")["blades"]
	var on := float(bl["on"])
	var active := blades_t < on and auto_ready("blades")
	return {"active": active, "left": (on - blades_t) if active else (on + float(bl["off"]) - blades_t),
		"len": on if active else float(bl["off"])}


## 가까운 적 n마리(쉬고 있는 먼 무리는 깨우지 않음).
func _wave_targets(seek: float, n: int) -> Array:
	var list: Array = []
	for c in hash.query(player.pos, seek, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or e.pos.distance_squared_to(player.pos) > seek * seek:
			continue
		if e.state == Enemy.State.IDLE and e.pos.distance_squared_to(player.pos) > 25.0:
			continue
		list.append(e)
	list.sort_custom(func(x: Enemy, y: Enemy) -> bool: return x.pos.distance_squared_to(player.pos) < y.pos.distance_squared_to(player.pos))
	return list.slice(0, n)


func _wave_target(seek: float) -> Enemy:
	var best: Enemy = null
	var best_d := seek * seek
	for c in hash.query(player.pos, seek, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		if e.state == Enemy.State.IDLE and e.pos.distance_squared_to(player.pos) > 25.0:
			continue   # 쉬고 있는 먼 무리를 깨우지 않게
		var d2 := e.pos.distance_squared_to(player.pos)
		if d2 < best_d:
			best_d = d2
			best = e
	return best


func _auto_hit(e: Enemy, mul: float, knock: float, dir: Vector2, key: StringName, stun := 0.0) -> void:
	var is_crit := auto_rng.chance(player.crit)
	var amount := player.base_dmg * mul * player.dmg_mul() * (player.crit_k(e) if is_crit else 1.0) * combat.dmg_k(e) * out_k(e, "auto", key)
	var died := e.take_hit(amount, dir, knock, stun, 0.0, time)
	wake_pack(e)
	dmg_by["auto"] = float(dmg_by.get("auto", 0.0)) + amount
	events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": is_crit, "pos": e.pos, "dir": dir, "died": died,
		"combo": 0, "src": "auto", "auto": key})
	uniq.on_hit(e, "auto", amount, key)
	if died:
		_on_kill(e, dir)
	if tree != null:
		tree.on_auto_hit(e, key, amount)   # 더 튀는·물드는 자동 룬(지능 4·18 가)
		if is_crit:
			tree.on_crit(e, amount, "auto", key, died)


## 깨워 둘 적 고르기: 가까운 적 + 쉬는 중이 아닌 적(쫓기·돌아가기·쓰러짐은 멀어도 끝까지 계산).
func _pick_active() -> void:
	_active_t = ACTIVE_EVERY
	active.clear()
	var c := player.pos
	for e in enemies:
		if e.state != Enemy.State.IDLE or e.pos.distance_squared_to(c) < ACTIVE_R * ACTIVE_R \
				or (e.rank == "boss" and (e.hp < e.hp_max or e.phase > 1)) \
				or (e.leader != null and e.leader.pos.distance_squared_to(c) < ACTIVE_R * ACTIVE_R):   # 앞 개체가 깨어 걸으면 따르는 개체도 깬다(g1.3.292)
			active.append(e)
		else:
			e.save_prev()   # 잠든 자리에서 떨리지 않게(보간의 앞 자리 = 지금 자리)


## 보스는 체력이 한 구간 깎일 때마다 빛을 흘린다(핵심 루프 「보스방」 — 처치할 적이 없는 싸움에서도 숨등이 찬다).
## 도로 회복해도 같은 구간을 두 번 흘리지 않는다.
func _boss_spill(e: Enemy) -> void:
	var f := data.section("flask")
	var i := floori((1.0 - e.hp / maxf(e.hp_max, 1.0)) / float(f["boss_step"]) + 0.0001)
	if i <= e.spill_i:
		return
	var got := player.add_light(float(f["boss_spill"]) * (i - e.spill_i))
	e.spill_i = i
	if got > 0.0:
		events.push(&"light_gain", {"pos": e.pos, "amount": got, "rank": "boss"})


func _tick_enemies() -> void:
	_paths_left = PATHS_PER_TICK
	hash.clear()
	for e in active:
		if e.state != Enemy.State.DEAD:
			hash.insert(e)
	_apply_auras()
	_swarm_turns()
	_count_awake()
	for e: Enemy in active.duplicate():   # 도중에 새 적이 서거나(부르기) 사라져도(떨어짐) 이번 칸은 원래 있던 적만
		if not e.alive:
			continue
		var before := e.state
		var before_n := e.move_n
		e.tick(dt, self)
		if e.state == Enemy.State.WINDUP and before != Enemy.State.WINDUP:
			events.push(&"enemy_windup", {"id": e.id})
		if e.rank == "boss" and e.state != Enemy.State.DEAD:
			_boss_spill(e)
		if e.strike_now:
			_resolve_enemy_strike(e)
		for o: Dictionary in e.orders:
			if not _off_floor(o):
				_enemy_order(e, o)
		for rq: Dictionary in e.requests:
			_boss_act(e, rq)
		if e.move_n != before_n:
			events.push(&"boss_move", {"id": e.id, "move": str(e.move.get("id", "")), "phase": e.phase})
		if e.phase_new:
			e.phase_new = false
			events.push(&"boss_phase", {"id": e.id, "phase": e.phase, "name": str(e._phase().get("name", ""))})
		if e.groggy_new:
			e.groggy_new = false
			if e.daze_why == "down":
				events.push(&"enemy_bark", {"id": e.id, "when": "death", "faction": e.faction, "name": e.name, "named": e.named_id})
			else:
				events.push(&"boss_groggy", {"id": e.id, "pos": e.pos, "time": e.hurt_t, "why": e.daze_why})
			_drop_enemy_pending(e.id)
		_check_bark(e)
	_tick_enemy_pending()
	_separate_enemies()
	_give_room(dt)
	# 죽은 몸은 부서지고 나서 치운다
	for i in range(active.size() - 1, -1, -1):
		var e := active[i]
		if e.state == Enemy.State.DEAD and e.respawn < 0.0 and e.dead_t > e.body_time():
			e.alive = false
			_by_id.erase(e.id)
			enemies.erase(e)
			active.remove_at(i)


## 바닥 밖 허공에 뜨는 둥근 자리인가(g1.3.248): 방 가장자리에서 싸우면 자리 표시가 벼랑 너머 공중에 떠 보였다. 이름표(tag)가 달린 자리는 규칙이 쓰므로 그대로 둔다.
func _off_floor(o: Dictionary) -> bool:
	if str(o["shape"]) != "circle" or str(o["tag"]) != "" or nav.walkable(o["center"]):
		return false
	var c: Vector2 = o["center"]
	return nav.nearest_walkable(c, float(o["r"])).distance_to(c) > float(o["r"]) * 0.5


## 적이 길을 찾아도 되나(한 칸 몫을 하나 씀).
func take_path() -> bool:
	_paths_left -= 1
	return _paths_left >= 0


## 겹침 풀기: 이웃 몹·주인공과 몸이 겹치지 않게(밀린 자리가 벽이면 그대로).
## g1.3.196: 자리·반지름을 숫자 배열에 옮겨 놓고 이웃 칸만 본다 — 무리 수십 마리가 붙으면 이 단계가 규칙에서 가장 무거웠다.
func _separate_enemies() -> void:
	const CELL := 1.0
	const ROW := 100003   # 칸 번호 = y × ROW + x(지도 폭보다 훨씬 큰 소수)
	var body: Array[Enemy] = []
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var rs := PackedFloat32Array()
	var next := PackedInt32Array()   # 같은 칸의 다음 몸(-1 = 끝)
	var head := {}
	var max_r := 0.0
	for e in active:
		if e.state == Enemy.State.DEAD or e.gone:
			continue
		var i := body.size()
		var k := floori(e.pos.y / CELL) * ROW + floori(e.pos.x / CELL)
		body.append(e)
		xs.append(e.pos.x)
		ys.append(e.pos.y)
		rs.append(e.radius * e.room_k)
		next.append(head.get(k, -1))
		head[k] = i
		max_r = maxf(max_r, e.radius * e.room_k)
	for i in body.size():
		var e := body[i]
		var x := xs[i]
		var y := ys[i]
		var r := rs[i]
		var reach := r + max_r
		var x1 := floori((x + reach) / CELL)
		var y1 := floori((y + reach) / CELL)
		var moved := false
		for cy in range(floori((y - reach) / CELL), y1 + 1):
			for cx in range(floori((x - reach) / CELL), x1 + 1):
				var j: int = head.get(cy * ROW + cx, -1)
				while j >= 0:
					var dx := x - xs[j]
					var dy := y - ys[j]
					var md := r + rs[j]
					var l2 := dx * dx + dy * dy
					if l2 < md * md and l2 >= 1e-8 and j != i:
						var l := sqrt(l2)
						var push := (md - l) * 0.5 / l
						x += dx * push
						y += dy * push
						moved = true
					j = next[j]
		var keep := e.pos
		if moved:
			e.pos = Vector2(x, y)
		if player.act != Player.Act.DOWN and not player.zig_on and not player.ghost_on:   # 꺾어 달리는·스쳐 지나가는 동안은 꿰뚫고 지나감
			if e.heavy() and player.act != Player.Act.DASH:
				_block_player(e)
			else:
				e.separate(player, 1.0)
		if e.pos != keep:
			if not nav.walkable(e.pos):
				e.pos = keep
			xs[i] = e.pos.x
			ys[i] = e.pos.y


## 이름 있는 적과 보스 곁은 비운다(g1.3.556): 졸개가 몸에 붙어 서면 위에서 볼 때 그 사람의 몸짓이 다 가려졌다.
## 치고 있는 졸개는 그대로 두고, 걷거나 기다리는 졸개만 천천히 바깥으로 흘려보낸다.
const ROOM := 1.5         ## 몸과 몸 사이에 비워 두는 거리(m)
const ROOM_SPEED := 3.2   ## 가장 가까울 때 흘려보내는 빠르기(m/s)
func _give_room(dt: float) -> void:
	var heads: Array[Enemy] = []
	for e in active:
		if (e.rank == "named" or e.rank == "boss") and e.targetable() and e.state != Enemy.State.IDLE:
			heads.append(e)
	if heads.is_empty():
		return
	for o in active:
		if o.rank != "normal" or o.state != Enemy.State.CHASE:
			continue
		for h in heads:
			var d := o.pos - h.pos
			var l := d.length()
			var far := h.radius + o.radius + ROOM
			if l >= far or l < 1e-3:
				continue
			var to := o.pos + d / l * minf(ROOM_SPEED * (far - l) / ROOM * dt, far - l)
			if nav.walkable(to):
				o.pos = to


## 무거운 몸(정예·네임드·보스, g1.3.34): 주인공이 몸으로 밀어도 꿈쩍하지 않고, 주인공이 막힌다.
## 주인공을 밀어낼 자리가 벽이면 그때만 적을 민다(벽과 거구 사이에 끼어 겹친 채 남지 않게).
## 대시 중에는 막지 않는다(구르기가 몸에 걸려 멈추지 않게) — 대시가 끝나면 그 자리에서 밀려난다.
func _block_player(e: Enemy) -> void:
	var d := player.pos - e.pos
	var min_d := e.radius + player.radius
	var l2 := d.length_squared()
	if l2 >= min_d * min_d:
		return
	var l := sqrt(l2)
	var n := d / l if l > 1e-4 else Vector2.from_angle(e.facing + PI)
	var to := e.pos + n * min_d
	if nav.walkable(to):
		player.pos = to
		return
	# 기술로 밀고 들어오는 몸(돌진)은 벽에 몰린 사람에게 막혀 서지 않는다: 옆으로 비켜 밀어낸다(g1.3.295, 기둥 앞에 선 사람이 돌진을 멈춰 세웠다)
	if e.state == Enemy.State.MOVE:
		for k: float in [0.25, -0.25, 0.5, -0.5, 0.9, -0.9, 1.4, -1.4]:
			to = e.pos + n.rotated(k) * min_d
			if nav.walkable(to):
				player.pos = to
				return
	e.separate(player, 1.0)


## 재 떼의 때리는 차례(g1.3.211): 한꺼번에 때리는 수 = spawn.horde.attack_cap. 준비를 시작한 뒤 다시 칠 수 있을 때까지 차례를 쥐고,
## 빈 차례는 가장 오래 못 때린 떼부터 받는다(늘 같은 몇 마리만 때리지 않게).
func _swarm_turns() -> void:
	var busy := 0
	var wants: Array[Enemy] = []
	for e in active:
		if not e.swarm or e.state == Enemy.State.DEAD:
			continue
		e.turn = false
		if e.state == Enemy.State.WINDUP or e.state == Enemy.State.RECOVER or e.cd_t > 0.0:
			busy += 1
		elif e.turn_want:
			wants.append(e)
		e.turn_want = false
	var free := int((data.section("spawn").get("horde", {}) as Dictionary).get("attack_cap", 3)) - busy
	if free <= 0 or wants.is_empty():
		return
	wants.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.turn_at < b.turn_at)
	for i in mini(free, wants.size()):
		wants[i].turn = true
		wants[i].turn_at = time


## 몹 하나를 흔적 없이 지운다(떼가 도로 재가 됨).
func remove_enemy(e: Enemy) -> void:
	e.alive = false
	_by_id.erase(e.id)
	_packs.erase(e.pack)
	enemies.erase(e)
	active.erase(e)
	_drop_enemy_pending(e.id)


## 몹 하나만 지운다(무리의 나머지는 그대로 — g1.3.213 망루에서 떨어진 병사).
func drop_enemy(e: Enemy) -> void:
	var members: Array = _packs.get(e.pack, [])
	members.erase(e)
	e.alive = false
	_by_id.erase(e.id)
	enemies.erase(e)
	active.erase(e)
	_drop_enemy_pending(e.id)


## 혼자 놓은 몹을 다른 무리에 넣는다.
## whole = 제 무리는 이 몹 하나뿐이었다(통째로 지운다). false = 무리에서 이 몹만 옮긴다(징발군이 다른 조에 합칠 때).
func join_pack(e: Enemy, pack: int, whole := true) -> void:
	var key := str((_pack_specs.get(e.pack, {}) as Dictionary).get("flag", ""))
	if key != "" and _pack_specs.has(pack) and str((_pack_specs[pack] as Dictionary).get("flag", "")) == "":
		_pack_specs[pack]["flag"] = key   # 조건이 걸린 조가 옆 조로 물러나면 합친 조를 다 쓰러뜨려야 켜진다
	if whole:
		_packs.erase(e.pack)
	else:
		(_packs[e.pack] as Array).erase(e)
	e.pack = pack
	(_packs[pack] as Array).append(e)


## 떼를 다 베었을 때: 빛 조각과 경험치(지도 레벨만큼).
func horde_reward(cfg: Dictionary) -> void:
	var n := int(cfg.get("shards", 15))
	player.growth.add_shards(n)
	events.push(&"shards_gained", {"n": n, "pos": player.pos, "source": "horde"})
	gain_xp(player.growth.kill_xp(float(cfg.get("exp", 120)), "", thr.place_lv(map.id, player.pos).x))


## 둘레 강화(등불지기 망자): 살아 있는 강화 몹 둘레 r 안 동료의 haste = 가장 큰 배수(겹쳐 곱하지 않음). 강화 몹 자신은 그대로.
func _apply_auras() -> void:
	var src: Array[Enemy] = []
	for e in active:
		e.haste = 1.0
		if not e.aura.is_empty() and e.state != Enemy.State.DEAD:
			src.append(e)
	for a in src:
		var r := float(a.aura.get("r", 7.0))
		var k := float(a.aura.get("speed", 1.3))
		for o in hash.query(a.pos, r, 0.0):   # 적이 수백인 지도에서 등불지기마다 모두를 훑지 않게(g1.3.211)
			var e := o as Enemy
			if e != a and e.pos.distance_squared_to(a.pos) <= r * r:
				e.haste = maxf(e.haste, k)


## 몹 타격 순간: 닿는 거리·부채꼴 안이면 피해(대시 무적이면 피함). 원거리는 투사체를 띄우고, 자폭은 둘레를 치고 부서진다(g1.3.129).
func _resolve_enemy_strike(e: Enemy) -> void:
	if not e.shot.is_empty():
		_fire_shot(e)
		return
	if e.blast_r > 0.0:
		_blast(e)
		return
	var d := player.pos - e.pos
	var gap := d.length() - e.radius - player.radius
	var ok := gap <= e.reach + 0.25 and absf(angle_difference(e.attack_dir.angle(), d.angle())) <= deg_to_rad(e.arc) * 0.5 + 0.2
	var landed := ok and player.take_hit(e.dmg * in_k(e), e.level, e.pos)
	events.push(&"enemy_strike", {"id": e.id, "landed": landed})
	if landed:
		events.push(&"player_hurt", {"dmg": e.dmg, "from": e.pos, "hp": player.hp, "how": "melee", "id": e.id})
		if player.act == Player.Act.DOWN:
			_fall(e)
		_hit_react(e, "", e.pos)


func _fire_shot(e: Enemy) -> void:
	var sh := e.shot
	var dir := e.attack_dir.normalized()
	_shot_id += 1
	var at := e.pos + dir * (e.radius + 0.35)
	var spd := float(sh.get("speed", 14.0))
	shots.append({"id": _shot_id, "from": e.id, "kind": e.kind, "pos": at, "prev": at, "vel": dir * spd, "r": float(sh.get("r", 0.25)),
		"dmg": e.dmg * in_k(e), "lv": e.level, "life": float(sh.get("life", 1.6)), "fly": e.fly})
	events.push(&"enemy_strike", {"id": e.id, "landed": false})
	events.push(&"shot_fired", {"id": _shot_id, "from": e.id, "kind": e.kind, "pos": at, "dir": dir})


func _tick_shots() -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var p: Vector2 = s["pos"]
		s["prev"] = p
		var nxt: Vector2 = p + (s["vel"] as Vector2) * dt
		s["life"] = float(s["life"]) - dt
		var end := ""
		# 몸에 닿음: 이번 칸에 지나간 선분과 주인공 원(대시 무적이면 그대로 지나감)
		var r := float(s["r"]) + player.radius
		var walled := combat.wall_stops(p, nxt)   # 천벽: 빛의 벽이 탄을 막음(벽 뒤의 몸까지 오지 않음)
		if walled:
			end = "wall"
		if not walled and player.act != Player.Act.DOWN and Geometry2D.get_closest_point_to_segment(player.pos, p, nxt).distance_to(player.pos) <= r:
			if player.take_hit(float(s["dmg"]), int(s.get("lv", -1)), p):   # 방패는 탄이 날아온 쪽을 봄
				events.push(&"player_hurt", {"dmg": float(s["dmg"]), "from": p, "hp": player.hp, "how": "shot"})
				if player.act == Player.Act.DOWN:
					_fall(enemy_by_id(int(s.get("from", -1))))
				_hit_react(enemy_by_id(int(s.get("from", -1))), "", p)
				end = "hit"
		if end == "" and rules.stops_shot(nxt):
			end = "wax"
		if end == "" and not nav.walkable(nxt):
			end = "wall"
		if end == "" and float(s["life"]) <= 0.0:
			end = "fade"
		s["pos"] = nxt
		if end != "":
			events.push(&"shot_end", {"id": int(s["id"]), "pos": nxt, "why": end, "kind": str(s["kind"])})
			shots.remove_at(i)


## 자폭: 둘레 blast_r 안이면 피해(대시 무적이면 피함) → 스스로 부서짐(처치로 친다 — 경험치·거점 해방 그대로).
func _blast(e: Enemy) -> void:
	var landed := false
	if e.pos.distance_to(player.pos) <= e.blast_r + player.radius:
		landed = player.take_hit(e.dmg * in_k(e), e.level, e.pos)
	events.push(&"enemy_strike", {"id": e.id, "landed": landed})
	events.push(&"enemy_blast", {"id": e.id, "pos": e.pos, "r": e.blast_r, "kind": e.kind})
	if landed:
		events.push(&"player_hurt", {"dmg": e.dmg, "from": e.pos, "hp": player.hp, "how": "blast"})
		if player.act == Player.Act.DOWN:
			_fall(e, "자폭")
		_hit_react(e, "", e.pos)
	e.blow_up()
	_on_kill(e, Vector2.ZERO)

## 보스·네임드 기술 묶음 달기(g1.3.110, balance boss): 등급·종류에 맞는 기술 이름들 + 단계·무력화 설정.
func give_moves(e: Enemy) -> void:
	if not data.balance.has("boss") or (e.rank != "boss" and e.rank != "named"):
		return
	var b := data.section("boss")
	if e.named_id != "":
		var nd := data.section("named")
		var defs: Dictionary = (b["moves"] as Dictionary).duplicate()
		defs.merge(nd["moves"] as Dictionary)
		var foe: Dictionary = nd["foes"][e.named_id]
		var tc: Dictionary = (nd["tiers"][e.tier] as Dictionary).duplicate()
		if foe.has("seq"):
			tc["seq"] = foe["seq"]
		if foe.has("guard"):   # 이름 있는 방패병은 앞이 덜 단단하다: 기술이 여럿이라 뒤로 돌 틈이 짧다(g1.3.336)
			e.guard = foe["guard"]
		if foe.has("wards"):
			_count_wards(e, foe["wards"])
		if foe.has("manner"):   # 기술 사이의 몸가짐(g1.3.302)
			tc["manner"] = foe["manner"]
		for id: String in foe.get("anims", {}):   # 같은 기술이라도 저마다 제 몸과 든 것으로 친다(tools/anim/named_anims.py)
			var own: Dictionary = (defs[id] as Dictionary).duplicate()
			own["anim"] = foe["anims"][id]
			own["anim_claw"] = foe["anims"][id]
			defs[id] = own
		e.set_moves(defs, foe["moves"], tc)
		return
	var kits: Dictionary = b.get("kits", {})
	var key := e.kind if kits.has(e.kind) else "default"
	var by_map: Dictionary = b.get("kits_by_map", {})
	if e.rank == "boss" and map != null and not kits.has(e.kind) and by_map.has(base_map_id(map.id)):
		kits = by_map   # 지도마다 그 보스만의 기술 묶음(g1.3.129) — 층 지도는 첫 층 id로(g1.3.181)
		key = base_map_id(map.id)
	var names: Array = (kits.get(key, []) as Array) if e.rank == "boss" else (b.get("named_kit", []) as Array)
	if e.rank == "named" and (b.get("named_kits", {}) as Dictionary).has(e.kind):
		names = (b["named_kits"] as Dictionary)[e.kind]   # g1.3.168: 몸마다 다른 네임드 기술(지적 14)
	var cfg: Dictionary = (b.get("boss_cfg", {}) as Dictionary).duplicate() if e.rank == "boss" else (b.get("named_cfg", {}) as Dictionary).duplicate()
	cfg["tempo"] = float(cfg.get("tempo", 1.0)) * float((b.get("tempo_by_kind", {}) as Dictionary).get(e.kind, 1.0))
	if e.rank == "boss" and (b.get("seqs", {}) as Dictionary).has(e.kind):
		cfg["seq"] = (b["seqs"] as Dictionary)[e.kind]
	if e.rank == "boss" and (b.get("manners", {}) as Dictionary).has(e.kind):
		cfg["manner"] = (b["manners"] as Dictionary)[e.kind]
	e.set_moves(b.get("moves", {}), names, cfg)


## 묶인 사람을 앞세우는 적(foes wards): 아직 부수지 않은 말뚝(표식 post)을 센다. 말뚝을 부술 때마다 다시 부른다.
func _count_wards(e: Enemy, cfg: Dictionary) -> void:
	e.ward_k = float(cfg["k"])
	e.ward_n = 0
	for id: String in cfg["posts"]:
		var i := inter.index_of(id)
		if i >= 0 and not inter.is_done(inter.items[i]):
			e.ward_n += 1


func recount_wards() -> void:
	for e in enemies:
		if e.ward_k > 0.0 and e.named_id != "":
			var was := e.ward_n
			_count_wards(e, data.section("named")["foes"][e.named_id]["wards"])
			if e.ward_n < was and (e.barked & 1) != 0 and (e.barked & 8) == 0 and e.hp > 0.0:   # 첫 사람을 놓쳤을 때 한 번
				e.barked |= 8
				events.push(&"enemy_bark", {"id": e.id, "when": "ward", "faction": e.faction, "name": e.name, "named": e.named_id})


## 지키는 자리가 있는 보스(BossManner.post)는 방 가운데가 아니라 그 앞에 등을 보이고 서 있다.
func _stand_guard(e: Enemy) -> void:
	if e.manner == null:
		return
	for mk in map.markers:
		if str(mk.get("id", "")) != str(e.manner.cfg.get("post", "")):
			continue
		var at := MapDef.marker_pos(mk)
		if at.distance_to(e.pos) > 30.0:
			continue
		e.manner.post = at
		var d := (e.pos - at).normalized()
		var p := nav.nearest_walkable(at + d * float(e.manner.cfg.get("open_at", 2.4)), 3.0)
		if p != Vector2.INF:
			e.teleport(p)
			e.home = p
		e.facing = (at - e.pos).angle()
		return


## 부르면 화면 밖에서 달려오는 산 것들(g1.3.922). 나머지 — 죽은 것과 균열의 것 — 은 그 자리에서 일어난다.
const COMES_RUNNING := ["hound", "chain_hound", "carrion_crow", "bridled", "thrall", "levy_shield"]
const COME_FAR := [17.0, 14.0, 11.0]   ## 주인공에게서 이만큼 떨어진 데서 온다. 방이 좁으면 다음 값
const COME_WALK := 26.0                ## 실제로 걷는 길이 이보다 길면 너무 늦게 닿는다
const SUMMON_RISE := 0.8


## 불린 산 것이 달려 들어올 자리: 부른 이의 등 뒤쪽부터 찾는다. 없으면 INF.
func _come_from(e: Enemy) -> Vector2:
	var back := (e.pos - player.pos).angle()
	for far: float in COME_FAR:
		for k: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
			var at := nav.nearest_walkable(player.pos + Vector2.from_angle(back + k) * far, 1.5)
			if at == Vector2.INF or at.distance_to(player.pos) < far - 2.0:
				continue
			var walk := nav.path_length(at, player.pos)
			if walk > 0.0 and walk < COME_WALK:
				return at
	return Vector2.INF


## 보스 기술 행동(g1.3.129): summon = 졸개 부르기(kind, n, r, cap = 동시에 살아 있는 최대), blink = 순간이동
## (to: behind = 상대 등 뒤 dist m · player = 상대 곁 · back = 뒤로 물러남).
func _boss_act(e: Enemy, rq: Dictionary) -> void:
	match str(rq.get("do", "")):
		"summon":
			var kind := str(rq.get("kind", "husk"))
			if not data.section("enemies").has(kind):
				return
			var alive := 0
			for o in enemies:
				if o.summoner == e.id and o.state != Enemy.State.DEAD:
					alive += 1
			var n := mini(int(rq.get("n", 2)), int(rq.get("cap", 6)) - alive)
			var r := float(rq.get("r", 3.0))
			var from := _come_from(e) if n > 0 and kind in COMES_RUNNING else Vector2.INF
			for i in n:
				var a := TAU * float(i) / float(maxi(n, 1)) + rng.range_f(-0.4, 0.4)
				var at := nav.nearest_walkable(e.pos + Vector2.from_angle(a) * r, 2.5)
				if from != Vector2.INF:   # 한쪽에서 몰려온다
					at = nav.nearest_walkable(from + Vector2.from_angle(a) * (0.6 + 0.35 * n), 2.5)
				if at == Vector2.INF:
					continue
				var m := add_enemy(kind, at)
				m.summoner = e.id
				if m.swarm:
					level_enemy(m, _lv_far)
				m.faction = e.faction
				if turns.covers(map.id, zone_id):
					turns.enlist(m)
				m.aggro = 99.0
				m.facing = (player.pos - at).angle()
				m.prev_facing = m.facing
				m.wake()
				if not kind in COMES_RUNNING:
					m.rise(SUMMON_RISE + 0.12 * i)
				events.push(&"enemy_summoned", {"id": m.id, "by": e.id, "pos": at, "runs": kind in COMES_RUNNING})
		"away", "back":   # 하늘이나 땅속으로 사라짐·돌아옴(Enemy._tick_away): 화면과 소리만
			events.push(&"boss_away", {"id": e.id, "by": str(rq["by"]), "back": rq["do"] == "back", "pos": e.pos})
		"say":       # 기술에 붙은 말(한 싸움에 한 번)
			if (e.barked & 4) == 0:
				e.barked |= 4
				events.push(&"enemy_bark", {"id": e.id, "when": str(rq["when"]), "faction": e.faction, "name": e.name, "named": e.named_id})
		"signal":    # 봉화지기의 불빛(g1.3.353): 하나 = 냄비를 뿌린다 · 둘 = 모두 멈춘다 · 셋 = 군사들이 달려든다. 몸보다 불빛이 먼저 오른다
			events.push(&"foe_signal", {"id": e.id, "n": int(rq["n"]), "time": float(rq.get("time", 2.6))})
		"halt":      # 「둘이다, 둘!」: 둘레의 군사들이 그 자리에 멈춰 선다
			for o in enemies:
				if o != e and o.pos.distance_to(e.pos) < float(rq.get("r", 30.0)):
					o.bow(float(rq.get("time", 1.8)))
		"dusk":      # 울음에 둘레 빛이 흔들린다(화면만 — 길과 적은 그대로 보인다)
			events.push(&"beast_dusk", {"id": e.id, "pos": e.pos, "time": float(rq.get("time", 5.0))})
		"eyes":      # 어둠 속에서 짐승들이 답한다: 눈빛만 켜졌다 꺼진다(때리지 않음)
			var spots: Array[Vector2] = []
			var a0 := rng.range_f(-PI, PI)
			for i in int(rq.get("n", 4)):
				spots.append(player.pos + Vector2.from_angle(a0 + TAU * float(i) / float(rq.get("n", 4)) + rng.range_f(-0.3, 0.3)) * rng.range_f(8.0, 10.5))
			events.push(&"beast_eyes", {"id": e.id, "at": spots, "to": player.pos, "time": float(rq.get("time", 2.4))})
		"growl":     # 어디서 튀어나올지 알려 주는 짧은 울음
			events.push(&"beast_growl", {"id": e.id, "pos": e.pos})
		"gorge":     # 쓰러진 것을 뜯어 먹는다: 그사이 맞았으면 못 먹는다
			if e.hits_taken == e.fed_at:
				e.hp = minf(e.hp + e.hp_max * float(rq.get("hp", 0.02)), e.hp_max)
				events.push(&"beast_gorge", {"id": e.id, "pos": e.pos})
			e.fed_at = e.hits_taken
		"echo":
			rules.echo(e, bool(rq.get("next", false)))
		"voice":
			rules.voice(e, rq)
		"eat":
			rules.eat(e)
		"unshell":
			rules.unshell(e)
		"snuff":
			rules.snuff(e)
		"blink":
			var to_pl := player.pos - e.pos
			var n := to_pl.normalized() if to_pl.length_squared() > 1e-4 else Vector2.from_angle(e.facing)
			var dist := float(rq.get("dist", 2.5))
			var goal := player.pos + n * dist
			match str(rq.get("to", "behind")):
				"player":
					goal = player.pos - n * dist
				"back":
					goal = e.pos - n * dist
				"quiet":   # 목소리가 나지 않은 쪽(rules.voice가 정해 둔 자리)
					goal = rules.quiet if rules.quiet != Vector2.INF else player.pos - n * dist
			var at := nav.nearest_walkable(goal, 3.0)
			if at == Vector2.INF:
				return
			var from := e.pos
			e.teleport(at)
			e.attack_dir = (player.pos - at).normalized() if player.pos.distance_squared_to(at) > 1e-4 else e.attack_dir
			e.facing = e.attack_dir.angle()
			e.prev_facing = e.facing
			events.push(&"enemy_blink", {"id": e.id, "from": from, "to": at})


## 기술이 굳힌 공격 하나: 예고 사건을 내고 delay초 뒤 판정(0이면 바로).
func _enemy_order(e: Enemy, o: Dictionary) -> void:
	if o.has("safe") and foe_rules.spares(e):   # 깨다 만 거상은 등짐 곁을 비켜 짚는다(g1.3.694)
		o["safe"] = foe_rules.spared
		o["safe_r"] = foe_rules.spare_r()
	elif o.has("safe") and not rules.cfg.has("rounds") and not rules.cfg.has("homes"):   # 등이 있는 뜰 밖에서는 가려 줄 자리가 없다
		o.erase("safe")
	elif o.has("safe"):
		o["safe"] = rules.warm
		o["safe_r"] = rules.warm_r()
	if o.has("shade") and not nav.walkable(o["center"]):   # 벽 속에서 나오지 않게: 같은 줄을 반대 끝에서 달린다
		var far: Vector2 = (o["center"] as Vector2) + (o["dir"] as Vector2) * float(o["length"])
		if nav.walkable(far):
			o["center"] = far
			o["dir"] = -(o["dir"] as Vector2)
	events.push(&"enemy_tele", {"id": e.id, "o": o})
	if float(o["delay"]) <= 0.0:
		_resolve_order(e.id, o)
	else:
		_enemy_pending.append({"id": e.id, "left": float(o["delay"]), "o": o})


func _drop_enemy_pending(eid: int) -> void:
	for j in range(_enemy_pending.size() - 1, -1, -1):
		if int(_enemy_pending[j]["id"]) == eid:
			_enemy_pending.remove_at(j)
	for j in range(_enemy_walls.size() - 1, -1, -1):
		if int(_enemy_walls[j]["id"]) == eid:
			_enemy_walls.remove_at(j)
	events.push(&"enemy_tele_cancel", {"id": eid})


func _tick_enemy_pending() -> void:
	for j in range(_enemy_pending.size() - 1, -1, -1):
		var pd: Dictionary = _enemy_pending[j]
		pd["left"] = float(pd["left"]) - dt
		if float(pd["left"]) > 1e-6:
			continue
		_enemy_pending.remove_at(j)
		(pd["o"] as Dictionary)["late"] = minf(float(pd["left"]), 0.0)   # 남는 장판이 다음 판정을 이만큼 당김(g1.3.350)
		var e := enemy_by_id(int(pd["id"]))
		if e == null or e.state == Enemy.State.DEAD:
			continue
		_resolve_order(e.id, pd["o"])
	for j in range(_enemy_walls.size() - 1, -1, -1):
		var w: Dictionary = _enemy_walls[j]
		var o: Dictionary = w["o"]
		var d0 := float(w["at"])
		w["at"] = d0 + float(o["speed"]) * dt
		if not bool(w["hit"]) and wall_hits(o, d0, float(w["at"]), player.pos, player.radius) \
				and player.take_hit(float(o["dmg"]) * in_k(enemy_by_id(int(w["id"]))), foe_lv(int(w["id"])), _hit_from(o, int(w["id"]))):
			w["hit"] = true
			_hurt_by_order(o, int(w["id"]))
		if float(w["at"]) >= float(o["length"]):
			_enemy_walls.remove_at(j)


## 밀려오는 벽의 앞면이 d0 → d1로 가는 동안 주인공에 닿나. 가운데가 빈틈 안이면 안 맞는다.
static func wall_hits(o: Dictionary, d0: float, d1: float, p: Vector2, pr: float) -> bool:
	var q: Vector2 = p - (o["center"] as Vector2)
	var dir: Vector2 = o["dir"]
	var ahead := q.dot(dir)
	var side := q.dot(Vector2(-dir.y, dir.x))
	var half := float(o["thick"]) * 0.5 + pr
	if ahead < d0 - half or ahead > d1 + half or absf(side) > float(o["width"]) * 0.5 + pr:
		return false
	for g: Variant in o["gaps"]:
		if absf(side - float(g)) <= float(o["gap_w"]) * 0.5:
			return false
	return true


## 모양 안에 주인공이 있나(몸 반지름 포함). circle·ring(r0~r) · cone(자리에서 dir로 length, angle) · line(자리에서 dir로 length, 폭 width).
static func order_hits(o: Dictionary, p: Vector2, pr: float) -> bool:
	for s: Vector2 in o.get("safe", []):
		if p.distance_to(s) <= float(o["safe_r"]):
			return false
	var c: Vector2 = o["center"]
	var d := p - c
	match str(o["shape"]):
		"ring":
			var l := d.length()
			return l <= float(o["r"]) + pr and l >= float(o["r0"]) - pr
		"cone":
			var l := d.length()
			if l - pr > float(o["length"]):
				return false
			if l < 0.3:
				return true
			var dir: Vector2 = o["dir"]
			return absf(angle_difference(dir.angle(), d.angle())) <= deg_to_rad(float(o["angle"])) * 0.5 + atan2(pr, l)
		"line":
			var dir: Vector2 = o["dir"]
			var q := Geometry2D.get_closest_point_to_segment(p, c, c + dir * float(o["length"]))
			return p.distance_to(q) <= float(o["width"]) * 0.5 + pr
	return d.length() <= float(o["r"]) + pr


func _resolve_order(eid: int, o: Dictionary) -> void:
	if bool(o.get("live", false)):   # 몸으로 하는 공격(물기): 예고 때 자리가 아니라 지금 주둥이가 있는 자리
		var body := enemy_by_id(eid)
		if body != null:
			o["center"] = body.pos + (o["dir"] as Vector2) * float(o["at"])
	if str(o["shape"]) == "wall":   # 이제부터 간다 — 맞는지는 _tick_enemy_pending이 틱마다
		_enemy_walls.append({"id": eid, "o": o, "at": 0.0, "hit": false})
		events.push(&"boss_strike", {"id": eid, "o": o, "landed": false})
		return
	var dot_k := 1.0 - Gear.capped("dot_res", player.growth.gear("dot_res")) if o.has("lingering") else 1.0   # 지속 피해 감소(판 10): 남아서 태우는 자리만
	var landed := order_hits(o, player.pos, player.radius) and player.take_hit(float(o["dmg"]) * in_k(enemy_by_id(eid)) * dot_k * rules.blow_k(enemy_by_id(eid)), foe_lv(eid), _hit_from(o, eid))
	events.push(&"boss_strike", {"id": eid, "o": o, "landed": landed})
	rules.on_strike(enemy_by_id(eid), o)
	foe_rules.struck(enemy_by_id(eid), o, landed)
	laws.foe_struck(self, enemy_by_id(eid), o)
	if landed and float(o.get("snare", 0.0)) > 0.0:
		player.snare(float(o["snare"]))
		events.push(&"player_snared", {"time": float(o["snare"]), "pos": player.pos})
	if landed and o.has("slow"):
		player.mire(float(o["slow"]), maxf(float(o.get("tick", 0.5)), 0.5) + 0.2)   # 다음 판정까지 이어지고, 벗어나면 곧 풀린다
	if landed and float(o.get("push", 0.0)) > 0.0 and player.alive:
		player.push(o["dir"] as Vector2, float(o["push"]) * player.tenacity_k())
	# 남는 장판: tick초마다 같은 자리 다시 판정(예고 없이 짧게 깜박이며) — linger초 동안
	var lg := float(o.get("linger", 0.0))
	if o.has("lingering") and lg <= 0.0:
		rules.harden(o)
	if lg > 0.0:
		var nx := o.duplicate()
		var tk := maxf(float(o.get("tick", 0.5)), 0.2)
		nx["linger"] = lg - tk
		nx["delay"] = tk + float(o.get("late", 0.0))   # g1.3.350: 늦은 만큼 당겨 tick초 간격을 지킴(예전엔 한 번마다 1/60초씩 밀림)
		nx["dmg"] = float(o["dmg"]) * (0.35 if not o.has("lingering") else 1.0)
		nx["lingering"] = true
		var e := enemy_by_id(eid)
		if e != null and e.state != Enemy.State.DEAD:
			_enemy_order(e, nx)
	if landed:
		_hurt_by_order(o, eid)


## 적 기술의 판정이 온 쪽: 친 적이 선 자리(적이 없으면 판정의 가운데).
func _hit_from(o: Dictionary, eid: int) -> Vector2:
	var e := enemy_by_id(eid)
	return e.pos if e != null else o.get("center", Vector2.INF)


func _hurt_by_order(o: Dictionary, eid := -1) -> void:
	events.push(&"player_hurt", {"dmg": float(o["dmg"]), "from": o["center"], "hp": player.hp, "how": "ground" if o.has("lingering") else "area", "id": int(o.get("id", eid)), "move": str(o.get("move", ""))})
	var e := enemy_by_id(eid)
	if player.act == Player.Act.DOWN:
		_fall(e, _move_name(str(o.get("move", ""))))
	var lin := o.has("lingering")   # 남는 장판의 다시 맞음은 넘어뜨리지 않음
	_hit_react(e, "" if lin else str(o.get("fx", "")), e.pos if e != null else o["center"], "" if lin else str(o.get("move", "")))


## 맞은 뒤 비틀거림·넘어짐(g1.3.390, balance player.hurt): 친 적의 등급·기술·판정 모양으로 Player가 정한다.
func _hit_react(e: Enemy, fx: String, from: Vector2, move := "") -> void:
	if e == null or player.act == Player.Act.DOWN:
		return
	var k := player.hurt_react(e.rank, fx, from, move)
	if k != "":
		events.push(&"player_react", {"how": k, "from": from, "t": player.held_t})


## 보스·이름 있는 적의 공격 이름(보통 공격은 "").
func _move_name(id: String) -> String:
	for sec: String in ["named", "boss"]:
		var m: Dictionary = data.section(sec)["moves"]
		if m.has(id):
			return str((m[id] as Dictionary).get("name", ""))
	return ""


## 쓰러진 순간: 누구의 무슨 공격이었나, 어디서 다시 일어나나.
func _fall(e: Enemy, move := "") -> void:
	down_who = e.name if e != null else ""
	down_move = move
	retry_spot = _boss_door if _boss_on() != null else Vector2.INF
	events.push(&"player_down", {"who": down_who, "move": down_move, "retry": retry_spot != Vector2.INF})


## 자리를 비워 두는 보스(보스·중간 보스)인가.
func _holds_arena(e: Enemy) -> bool:
	return e.rank == "boss" or (e.named_id != "" and str((data.section("named")["foes"].get(e.named_id, {}) as Dictionary).get("tier", "")) == "mid")


## 지금 싸우고 있는 보스(내가 그 자리 둘레에 있을 때).
func _boss_on() -> Enemy:
	for e in active:
		if e.rank in ["boss", "named"] and not e.state in [Enemy.State.IDLE, Enemy.State.RETURN, Enemy.State.DEAD] \
				and _holds_arena(e) and e.home.distance_to(player.pos) <= ARENA_R * 1.5:
			return e
	return null


## 보스 자리 밖에 있는 동안 선 곳을 0.25초마다 적어 둔다. 자리에 들어서면 멈추므로 마지막 값 = 보스 앞.
func _mark_boss_door() -> void:
	_door_t -= dt
	if _door_t > 0.0 or player.act == Player.Act.DOWN:
		return
	_door_t = 0.25
	for e in enemies:
		if e.rank in ["boss", "named"] and e.state != Enemy.State.DEAD and e.home.distance_to(player.pos) <= ARENA_R and _holds_arena(e):
			return
	if nav.walkable(player.pos):
		_boss_door = player.pos


## 쓰러지면 REVIVE_TIME 뒤 가장 가까운 귀환 지점에서 일어나고, 몹은 제자리로 돌아간다. 보스와 싸우다 졌으면 그 보스 앞에서.
func _check_down() -> void:
	if player.act != Player.Act.DOWN or player.down_t < REVIVE_TIME or tale.held:
		return
	var best := map.spawn
	for p in return_points():
		if p.distance_squared_to(player.pos) < best.distance_squared_to(player.pos):
			best = p
	places.on_down()
	var pro := Prologue.revive_spot(self, player.pos)
	if pro != Vector2.INF:
		best = pro
	var at := nav.nearest_walkable(best + Vector2(1.5, 1.5), 6.0)
	if retry_spot != Vector2.INF and pro == Vector2.INF:
		at = retry_spot
	retry_spot = Vector2.INF
	player.revive_at(at if at != Vector2.INF else best)
	for e in enemies:
		e.go_home()
	_active_t = 0
	events.push(&"player_revived", {"at": player.pos})


func _register(e: Entity) -> void:
	e.id = _next_id
	_next_id += 1
