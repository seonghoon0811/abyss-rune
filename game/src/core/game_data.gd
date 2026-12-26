class_name GameData
extends RefCounted
## 게임 숫자 묶음. JSON을 읽고 DataSchema로 검사한다.
## 규칙 코드는 이 객체를 생성자로 받아 쓰고(전역 싱글턴 없음), 필요한 값은 시작할 때
## 타입 있는 칸으로 옮겨 둔다 → 매 프레임 사전 찾기를 하지 않는다.

const BALANCE_PATH := "res://data/balance.json"
const INPUT_PATH := "res://data/input.json"
const MAP_DIR := "res://data/maps"
const PROLOGUE_PATH := "res://data/prologue.json"   ## 게임 첫 5분의 이야기(PrologueTale)
const QUESTS_PATH := "res://data/quests.json"   ## 메인 이야기(시트 09)
const RECORDS_PATH := "res://data/records.json"   ## 기록 창의 글(일지·조각·곳마다 묶은 글, 시트 09 「기록」)
const SETTLEMENTS_PATH := "res://data/settlements.json"   ## 거점의 부탁·불 지키기·떠돌이·소문(거점-마을-만남 기획서)
const NPCS_PATH := "res://data/npcs.json"   ## 야영지 사람 말 걸기(NPC 상호작용 기준서 v1)
const RUNES_PATH := "res://data/runes.json"   ## 룬 글자·낱말(g1.3.155, 직업-기술-전체-목록-v1)
const SLOTS: Array[String] = ["skill_q", "skill_w", "skill_e", "skill_r", "ult"]
const POOLS := {"arts": "art", "letters": "letter", "words": "word"}   ## balance classes.<직업>의 기술 묶음 → 종류

var balance: Dictionary = {}
var input: Dictionary = {}
var runes: Dictionary = {}   ## runes.json — letters(글자 id → 이름·뜻·얻는 곳) · words(낱말 id → 두 글자 짝)
var npcs: Dictionary = {}   ## npcs.json people — 말 걸 수 있는 사람(talk 키 → 이름·인사말·화제·시설)
var prologue: Dictionary = {}   ## prologue.json — 게임 첫 5분의 사람·말(g1.3.366)
var quests: Dictionary = {}   ## quests.json — 메인 이야기 단계·걸으며 듣는 말(g1.3.275)
var records: Dictionary = {}   ## records.json — 기록 창의 글(g1.3.464)
var settlements: Dictionary = {}   ## settlements.json — 야영지 밖 거점·떠돌이(g1.3.201)
var errors: PackedStringArray = []
var warnings: PackedStringArray = []
var _maps: Dictionary = {}   ## id → MapDef (한 번 읽으면 재사용)
var map_seed: int = 1        ## 만들어 쓰는 지도(던전)의 시드. 판(World)마다 정한다
var _generated: Dictionary = {}   ## 만들어 쓰는 지도 id → true
## 지금 직업(g1.3.113, 직업 3종 기준서): balance classes.<직업>에 같은 이름 칸(player·combo·dash·skills·auto·ward…)이 있으면
## section()이 그 칸을 돌려준다 — 직업마다 다른 수치를 규칙 코드를 고치지 않고 바꿔 끼운다. 광전사는 맨 위 칸 그대로.
var class_id: String = "berserker"
## 지금 쥔 무기(12-23, 기획서 03 「직업마다 무기 넷」): "" = 직업의 첫 무기. balance classes.<직업>.kits의 열쇠.
## World.set_weapon이 바꾼다 — skill_pool·loadout·section이 이 무기의 기술·처음 칸·평타를 돌려준다.
var weapon_id: String = ""
## 연출 전 기술 켜기(12-23): balance growth.wip_on이 꺼져 있어도 켠다 — 시험·진화 봇·판정 그림·촬영·게임 --wip.
static var wip_force := false


## 기본 데이터 파일을 읽어 검사한 결과. ok()가 false면 게임을 시작하지 않는다.
static func load_default() -> GameData:
	var data := GameData.new()
	data.balance = data._read_json(BALANCE_PATH)
	data.input = data._read_json(INPUT_PATH)
	data.npcs = data._read_json(NPCS_PATH).get("people", {})
	data.runes = data._read_json(RUNES_PATH)
	data.settlements = data._read_json(SETTLEMENTS_PATH)
	data.quests = data._read_json(QUESTS_PATH)
	data.records = data._read_json(RECORDS_PATH)
	data.prologue = data._read_json(PROLOGUE_PATH)
	data._drop_wip()
	Gear.overlay(data.balance.get("gear", {}) as Dictionary)
	data._check()
	if data.ok():
		for map_id: String in data.balance["world"]["maps"]:
			data.map(map_id)
		data.map(str(data.balance["world"]["start_map"]))
	return data


## 무기 꾸러미(kits)가 아직 없는 무기의 이름
const WEAPON_NAMES := {"staff": "등불 지팡이", "jav": "투창", "orb": "룬 구슬", "tome": "룬 책", "chain": "사슬등"}
## 무기 정의(kits)가 아직 없는 무기의 특성(시트 02 무기 탭). 정의가 생기면 그쪽 trait를 쓴다.
const WEAPON_TRAITS := {
	"jav": "박힌 창이 곧 표식이다. 거두면 표식이 터진다.",
	"orb": "새긴 문자가 구슬에 담겨 나를 따라다닌다.",
	"tome": "한 번 새긴 문자를 되풀이해 읽는다.",
	"chain": "등불이 지나간 자취가 문자가 된다.",
}


## 연출 전 기술 빼기(12-23, 성훈 님 12-21 「빌려 쓴 동작·자리 채움으로 내놓지 말 것」): 정의에 wip true인 기술은
## growth.wip_on도 wip_force도 꺼져 있으면 기술 묶음에서 지우고, 직업의 wip_off(처음 칸 loadout · 열리는 레벨 lv)를 덮어쓴다.
## 규칙·진화·룬 변화는 그대로 남아 있어 스위치만 켜면 돌아온다.
func _drop_wip() -> void:
	if wip_force or bool((balance.get("growth", {}) as Dictionary).get("wip_on", false)):
		return
	var classes: Dictionary = balance.get("classes", {})
	for cid: Variant in classes:
		if str(cid).begins_with("_") or not classes[cid] is Dictionary:
			continue
		var cl: Dictionary = classes[cid]
		for pool: String in POOLS:
			var d: Dictionary = cl.get(pool, {})
			for id: String in d.keys():
				if d[id] is Dictionary and bool((d[id] as Dictionary).get("wip", false)):
					if (d[id] as Dictionary).has("path"):   # 전직 탭이 이름·그림을 「준비 중」으로 보여 줌(지운 기술의 id가 날것으로 보였음)
						var soon_a: Dictionary = cl.get_or_add("arts_soon", {})
						soon_a[id] = {"name": d[id].get("name", id), "icon": d[id].get("icon", ""), "icon_new": d[id].get("icon_new", ""), "soon": true}
					d.erase(id)
		var ks: Dictionary = cl.get("kits", {})
		for wid: String in ks.keys():
			if ks[wid] is Dictionary and bool((ks[wid] as Dictionary).get("wip", false)):
				var soon: Dictionary = cl.get_or_add("kits_soon", {})   # 직업 소개에는 이름과 특성을 「준비 중」으로 보여 준다
				soon[wid] = {"name": ks[wid].get("name", ""), "trait": ks[wid].get("trait", {})}
				ks.erase(wid)
		var off: Dictionary = cl.get("wip_off", {})
		if off.get("loadout") is Dictionary and cl.get("loadout") is Dictionary:
			(cl["loadout"] as Dictionary).merge(off["loadout"], true)
		var lv: Dictionary = off.get("lv", {})
		var arts: Dictionary = cl.get("arts", {})
		for id: String in lv:
			if arts.get(id) is Dictionary:
				arts[id]["lv"] = int(lv[id])


## 지도 id → 적 레벨 범위 Vector2i(낮음, 높음). data/world.json 마디의 map·lv("3~6")를 읽는다(세계 구조 스레드가 정하는 값 —
## 여기서는 읽기만). 같은 지도가 여러 마디에 있으면 처음 것. 한 번 읽고 기억한다.
static var _map_lv: Dictionary = {}
static var _map_lv_read := false
const WORLD_PATH := "res://data/world.json"


static func map_levels() -> Dictionary:
	if _map_lv_read:
		return _map_lv
	_map_lv_read = true
	if not FileAccess.file_exists(WORLD_PATH):
		return _map_lv
	var w: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORLD_PATH))
	if not w is Dictionary:
		return _map_lv
	for n: Variant in (w as Dictionary).get("nodes", []):
		if not n is Dictionary:
			continue
		var m := str((n as Dictionary).get("map", ""))
		var lv := str((n as Dictionary).get("lv", ""))
		if m == "" or lv == "" or _map_lv.has(m):
			continue
		var parts := lv.split("~")
		var lo := parts[0].strip_edges().to_int()
		var hi := parts[parts.size() - 1].strip_edges().to_int()
		if lo >= 1 and hi >= lo:
			_map_lv[m] = Vector2i(lo, hi)
			# 한 던전이 여러 장이면(룬 대성당 넷, 교단 성소 둘) 첫 장은 범위를 다 쓰고, 뒤 장은 그만큼 높은 쪽에서 시작한다.
			# 여기에 없으면 레벨 1로 섰다(12-24 대성당 종탑·하층, 성소 안채의 적이 모두 레벨 1이었다)
			var sheets: Array = (n as Dictionary).get("sheets", [])
			for i in range(1, sheets.size()):
				if not _map_lv.has(str(sheets[i])) and not ((w as Dictionary).get("zones", {}) as Dictionary).has(str(sheets[i])):
					_map_lv[str(sheets[i])] = Vector2i(lo + roundi(float(hi - lo) * i / (sheets.size() - 1) * 0.7), hi)
	# 세계 지도 마디가 아직 없는 지도(짓는 중인 들판 장): 구역 레벨 표의 가장 낮은 값 ~ 높은 값
	var zs: Dictionary = (w as Dictionary).get("zones", {})
	for mid: String in zs:
		if _map_lv.has(mid):
			continue
		var r := Vector2i(999, 1)
		for zid: String in zs[mid]:
			var a: Array = zs[mid][zid]
			r = Vector2i(mini(r.x, int(a[0])), maxi(r.y, int(a[1])))
		_map_lv[mid] = r
	return _map_lv


## 지도 id → {구역 id: Vector2i(낮음, 높음)} — data/world.json zones(g1.3.240, 한 지도 안에서도 곳마다 레벨이 다르다).
static var _zone_lv: Dictionary = {}
## 지도 id → 마디 gate {kind, why 막힌 까닭, how 여는 방법}
static var _gates: Dictionary = {}
static var _zones_read := false


static func zone_levels() -> Dictionary:
	_read_zones()
	return _zone_lv


static func gate_of(map_id: String) -> Dictionary:
	_read_zones()
	return _gates.get(map_id, {})


static func _read_zones() -> void:
	if _zones_read:
		return
	_zones_read = true
	if not FileAccess.file_exists(WORLD_PATH):
		return
	var w: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORLD_PATH))
	if not w is Dictionary:
		return
	var zs: Dictionary = (w as Dictionary).get("zones", {})
	for m: String in zs:
		var one := {}
		for z: String in zs[m]:
			var a: Array = zs[m][z]
			one[z] = Vector2i(int(a[0]), int(a[1]))
		_zone_lv[m] = one
	for n: Dictionary in (w as Dictionary).get("nodes", []):
		if n.has("map") and n.has("gate"):
			_gates[str(n["map"])] = n["gate"]


## 큰 들판(잿빛 들판 아홉 장)을 한 들판으로 묶는 표 — data/field.json(tools/maps/field_index.py가 만듦). 장 하나가 1MB라
## 세계 지도·길안내·소문이 장을 열지 않고 여기서 읽는다. {장 id: {bounds, spawn, lamps, exits, walks, settle, rumors, ids, zones}}
const FIELD_PATH := "res://data/field.json"
static var _field: Dictionary = {}


static func field() -> Dictionary:
	if _field.is_empty() and FileAccess.file_exists(FIELD_PATH):
		_field = JSON.parse_string(FileAccess.get_file_as_string(FIELD_PATH))
	return _field


## 표식 id가 있는 들판 장("" = 없음).
static func sheet_of(id: String) -> String:
	for s: String in field():
		if (_field[s]["ids"] as Dictionary).has(id):
			return s
	return ""


## 시험용: 사전을 바로 넣어 만든다(수치를 바꾼 판을 돌릴 때).
static func from_dicts(balance_dict: Dictionary, input_dict: Dictionary = {}) -> GameData:
	var data := GameData.new()
	data.balance = balance_dict.duplicate(true)
	data.input = input_dict.duplicate(true)
	if FileAccess.file_exists(RUNES_PATH):
		data.runes = JSON.parse_string(FileAccess.get_file_as_string(RUNES_PATH))
	data._check()
	return data


func str_of(path: String) -> String:
	var node: Variant = balance
	for key in path.split("."):
		if not node is Dictionary or not (node as Dictionary).has(key):
			push_error("GameData.str_of: 없는 칸 %s" % path)
			return ""
		node = (node as Dictionary)[key]
	return str(node)


## 말 걸 수 있는 사람 하나(없으면 빈 사전).
func person(who: String) -> Dictionary:
	return npcs.get(who, {})


func ok() -> bool:
	return errors.is_empty()


## 지도 읽기(+검사). 문제가 있으면 errors에 쌓고 그래도 MapDef를 돌려준다.
func map(map_id: String) -> MapDef:
	if _maps.has(map_id):
		return _maps[map_id]
	var m := read_map(map_id)
	_maps[map_id] = m
	return m


func has_map(map_id: String) -> bool:
	return _maps.has(map_id)


## 뒤에서(다른 실에서) read_map으로 읽어 둔 지도를 넣는다. 이미 있으면 있던 것을 쓴다.
func adopt_map(m: MapDef) -> MapDef:
	if not _maps.has(m.id):
		_maps[m.id] = m
	return _maps[m.id]


## 지도 파일을 읽어 새 MapDef로(기억해 두지 않는다).
func read_map(map_id: String) -> MapDef:
	var path := MAP_DIR.path_join(map_id + ".json")
	var raw := _read_json(path)
	if raw.has("generate"):
		# 조리법 지도: 시드로 지어서 일반 지도와 똑같이 검사한다
		raw = DungeonGen.generate(raw, map_seed)
		_generated[map_id] = true
	DataSchema.validate(raw, DataSchema.MAP, "map " + map_id, errors, warnings)
	var m := MapDef.parse(raw)
	errors.append_array(m.errors)
	if m.id != map_id:
		errors.append("%s: 파일 이름과 id가 다름(%s)" % [path, m.id])
	return m


## 만들어 쓰는 지도의 시드를 바꾼다(바뀌면 다음 map() 때 새로 짓는다).
func set_map_seed(s: int) -> void:
	if s == map_seed:
		return
	map_seed = s
	for id: String in _generated:
		_maps.erase(id)
	_generated.clear()


func section(name: String) -> Dictionary:
	var cl: Dictionary = (balance.get("classes", {}) as Dictionary).get(class_id, {})
	if name == "skills" and cl.has("loadout"):   # g1.3.155: 칸 → 기술 id(loadout)로 칸별 정의를 만든다
		return loadout_skills(class_id)
	var k := kit()
	if k.get(name) is Dictionary:   # 무기마다 다른 칸(평타 combo 등)
		return k[name]
	if cl.has(name) and cl[name] is Dictionary:
		return cl[name]
	return balance.get(name, {})


## 직업의 기술 전체(g1.3.155): 기술 id → 정의(+ "id" · "kind" = art 몸 기술 / letter 룬 글자 / word 낱말).
func skill_pool(cid: String = "") -> Dictionary:
	var cl: Dictionary = class_info(cid)
	var out := {}
	var wid := weapon(cid)
	var w0 := default_weapon(cid)
	for pool: String in POOLS:
		var d: Dictionary = cl.get(pool, {})
		for id: String in d:
			if id.begins_with("_") or not (d[id] is Dictionary):
				continue
			if pool == "arts" and str((d[id] as Dictionary).get("weapon", w0)) != wid:   # 몸·전직 기술은 쥔 무기 것만
				continue
			var def: Dictionary = (d[id] as Dictionary).duplicate()
			def["id"] = id
			def["kind"] = POOLS[pool]
			if pool == "words":   # 낱말의 두 글자 짝은 runes.json
				def["pair"] = ((runes.get("words", {}) as Dictionary).get(id, {}) as Dictionary).get("pair", [])
			out[id] = def
	return out


## 처음 끼워 둔 기술(칸 키 → 기술 id). 첫 무기가 아니면 Q·W는 그 무기의 처음 칸(E·R·F 글자는 무기 넷이 함께 씀).
func loadout(cid: String = "") -> Dictionary:
	var lo := (class_info(cid).get("loadout", {}) as Dictionary).duplicate()
	if weapon(cid) != default_weapon(cid):
		lo.merge(kit(cid).get("loadout", {}) as Dictionary, true)
	return lo


## 직업의 무기들(balance classes.<직업>.kits: 무기 id → {name, kind, loadout, combo, speed_k…}). 없으면 {}.
func kits(cid: String = "") -> Dictionary:
	var out := {}
	var ks: Dictionary = class_info(cid).get("kits", {})
	for wid: String in ks:
		if ks[wid] is Dictionary:   # "_note" 같은 글 칸은 빼고
			out[wid] = ks[wid]
	return out


## 직업의 첫 무기 id(kits 가운데 kind가 직업 weapon과 같은 것, 없으면 직업 weapon 그대로).
func default_weapon(cid: String = "") -> String:
	var w0 := str(class_info(cid).get("weapon", ""))
	var ks := kits(cid)
	for wid: String in ks:
		if ks[wid] is Dictionary and str((ks[wid] as Dictionary).get("kind", "")) == w0:
			return wid
	return w0


## 지금 쥔 무기 id(다른 직업을 물으면 그 직업의 첫 무기).
func weapon(cid: String = "") -> String:
	var c := cid if cid != "" else class_id
	if c == class_id and weapon_id != "" and kits(c).has(weapon_id):
		return weapon_id
	return default_weapon(c)


## 무기 특성(12-23 성훈 님 스킬 창 A안 — 패시브 탭 「무기 특성」, 늘 켜짐): {name, desc}. 무기 꾸러미가 없는 직업(점등사)은 직업 칸 trait.
## wid를 비우면 지금 쥔 무기. 글의 숫자는 규칙 값과 맞춰 둠(tests/unit/test_lamp_wick.gd test_weapon_traits가 견줌).
func weapon_trait(cid: String = "", wid: String = "") -> Dictionary:
	var c := cid if cid != "" else class_id
	var w := wid if wid != "" else weapon(c)
	var k: Variant = kits(c).get(w, {})
	if k is Dictionary and (k as Dictionary).get("trait") is Dictionary:
		return (k as Dictionary)["trait"]
	var t: Variant = class_info(c).get("trait", {})
	return t if t is Dictionary else {}


## 직업 소개에 보일 무기 넷(전직 표 growth.paths 차례, 첫 무기가 맨 앞): [{id, name, trait, ready}]. ready = 지금 게임에서 쥘 수 있음.
func class_weapons(cid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ks := kits(cid)
	var soon: Dictionary = class_info(cid).get("kits_soon", {})
	for p: Dictionary in weapon_paths(cid, ""):
		var wid := str(p["weapon"])
		if out.any(func(w: Dictionary) -> bool: return str(w["id"]) == wid):
			continue
		var ready := ks.has(wid) or wid == default_weapon(cid)
		var k: Dictionary = ks.get(wid, soon.get(wid, {}))
		out.append({"id": wid, "name": str(k.get("name", WEAPON_NAMES.get(wid, wid))), "ready": ready,
			"trait": weapon_trait(cid, wid) if ready else k.get("trait", {"name": "", "desc": WEAPON_TRAITS.get(wid, "")})})
	return out


## 직업의 전직 갈래(무기를 비우면 모두): growth.paths의 정의들.
func weapon_paths(cid: String, wid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ps: Dictionary = (balance.get("growth", {}) as Dictionary).get("paths", {})
	for id: String in ps:
		if ps[id] is Dictionary and str(ps[id].get("cls", "")) == cid and (wid == "" or str(ps[id]["weapon"]) == wid):
			out.append(ps[id])
	return out


## 쥔 무기의 정의(없으면 {}).
func kit(cid: String = "") -> Dictionary:
	var k: Variant = kits(cid).get(weapon(cid), {})
	return k if k is Dictionary else {}


## 직업의 몸·전직 기술 id → 무기 id(무기마다 따로 찍는 단련 점 셈 — Growth.art_weapon).
func art_weapons(cid: String = "") -> Dictionary:
	var out := {}
	var w0 := default_weapon(cid)
	var arts: Dictionary = class_info(cid).get("arts", {})
	for id: String in arts:
		if arts[id] is Dictionary:
			out[id] = str((arts[id] as Dictionary).get("weapon", w0))
	return out


## 칸 키 → 정의. slots가 비면 기본 loadout.
func loadout_skills(cid: String = "", slots: Dictionary = {}) -> Dictionary:
	var pool := skill_pool(cid)
	var lo := slots if not slots.is_empty() else loadout(cid)
	var out := {}
	for k: String in SLOTS:
		var id := str(lo.get(k, ""))
		if pool.has(id):
			out[k] = pool[id]
	return out


## 두 글자로 켜지는 낱말 id(짝이 없으면 "").
func word_for(a: String, b: String) -> String:
	var w: Dictionary = runes.get("words", {})
	for id: String in w:
		var pr: Array = (w[id] as Dictionary).get("pair", [])
		if pr.size() == 2 and ((pr[0] == a and pr[1] == b) or (pr[0] == b and pr[1] == a)):
			return id
	return ""


## 직업 목록(고르는 차례대로)과 직업 하나의 정보(이름·출신·말·특색·무기).
func class_ids() -> Array:
	return (balance.get("classes", {}) as Dictionary).get("order", ["berserker"])


func class_info(cid: String = "") -> Dictionary:
	return (balance.get("classes", {}) as Dictionary).get(cid if cid != "" else class_id, {})



## 점으로 이은 경로의 숫자. 시작할 때 한 번 읽는 용도(매 프레임 쓰지 않는다).
func num(path: String) -> float:
	var node: Variant = balance
	for key in path.split("."):
		if not node is Dictionary or not (node as Dictionary).has(key):
			push_error("GameData.num: 없는 칸 %s" % path)
			return 0.0
		node = (node as Dictionary)[key]
	return float(node)


func describe_problems() -> String:
	var lines: PackedStringArray = []
	for e in errors:
		lines.append("오류  " + e)
	for w in warnings:
		lines.append("경고  " + w)
	return "\n".join(lines)


func _check() -> void:
	DataSchema.validate(balance, DataSchema.BALANCE, "", errors, warnings)
	# 직업 칸: 맨 위와 같은 이름 칸은 같은 기준으로 검사(직업 전용 칸은 test_classes.gd가 확인)
	var classes: Dictionary = balance.get("classes", {})
	for cid: Variant in classes:
		if str(cid).begins_with("_") or not classes[cid] is Dictionary:
			continue
		for name: String in ["player", "dash", "combo"]:
			if (classes[cid] as Dictionary).has(name):
				DataSchema.validate(classes[cid][name], DataSchema.BALANCE[name], "classes.%s.%s" % [cid, name], errors, warnings)
	if not input.is_empty():
		DataSchema.validate(input, DataSchema.INPUT, "input", errors, warnings)
	errors.append_array(NpcTalk.check(npcs))
	errors.append_array(Settlements.check(settlements, npcs))
	errors.append_array(Quests.check(quests, self))
	errors.append_array(RecordBook.check(records, quests))
	errors.append_array(PrologueTale.check(prologue))


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("%s: 파일 없음" % path)
		return {}
	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		errors.append("%s:%d JSON 오류 — %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		errors.append("%s: 최상위가 사전이 아님" % path)
		return {}
	return json.data
