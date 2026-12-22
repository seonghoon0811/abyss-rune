class_name Growth
extends RefCounted
## 캐릭터 하나의 성장 상태(5단계 성장 설계 v2 — knowledge/claude/5단계-성장-설계안-v2.md).
## 「성장 = 룬을 다루는 힘」: 몸(직업 기술)은 레벨로 오는 단련 점으로 배우고, 빛(룬)은 탐험에서 얻는다(✅ 12-20 확정).
## 규칙 세계(Player)에 붙어 있고, 저장(SaveStore)은 to_dict / from_dict 하나로 이 상태를 통째로 쓴다.
## 수치는 balance.json growth 칸(위임 결정 값). 화면은 이 객체를 읽기만 한다.
##
## 여기 있는 것:
##  - 레벨·경험치: 다음 레벨까지 = round(xp_k × L^xp_pow), 상한 max_level(60).
##  - 단련 점: 레벨이 하나 오를 때마다 1점. 칸(Q·W·E·R·F)이 열린 기술을 배우는 데 1점, 랭크를 올리는 데 1점(최대 rank_max).
##    되돌리기는 야영지에서 무료(Growth.reset_training).
##  - 칸 열림: growth.unlock(키 → 레벨). E·R은 룬 문자 기준서 v3 4-1대로 기술 정의에 glyph가 있으면 그 글자를 가져야 쓴다.
##    F(낱말)는 E·R 둘 다 배워야 켜진다.
##  - 그릇(자동 칸): 칸 수는 레벨이 연다(growth.vessel 표). 그릇 룬은 탐험으로 얻어(첫 룬 = 세라의 선물, 거점 해방·네임드·보스 첫 처치)
##    빈 칸에 담긴다. 담긴 룬만 스스로 터진다(World.auto_ready).
##  - 도감(codex) · 빛 조각(shards = 화폐) · 야영지 빛 단계(camp_light, 잿불 바치기) · 맹세(oaths) · 가방(bag).
##    NPC 스레드(행상인·세라 창)가 shards·offer_shards·oath_slots·set_oath·bag_add를 부른다.

## 시험·촬영 도구용: 모든 칸이 열리고 직업의 그릇 룬이 다 담긴 상태로 시작(성장 v2 2-2 「시험용 '모두 열기' 설정」).
## 사람이 켜는 게임(main.gd)만 false로 바꾼다 — 단위 시험·봇·촬영이 지금처럼 모든 기술을 쓰게.
static var open_all_default := true

const KEYS: Array[StringName] = [&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult"]

var cfg: Dictionary = {}
var class_id := "berserker"
var open_all := false

var level := 1
var xp := 0.0                   ## 이번 레벨 안에서 모은 경험치
var learned: Dictionary = {}    ## 기술 키(String) → 랭크(1..rank_max)
var glyphs: Array = []          ## 가진 룬 글자 id(룬 문자 기준서 v3 — 글자 자료는 직업 스레드가 data/runes.json으로 만든다)
var runes: Array = []           ## 가진 그릇 룬 id("직업.자동키", 예: berserker.afterimage)
var vessel: Array = []          ## 그릇 칸(앞에서부터). 값 = 그릇 룬 id, "" = 빈 칸. 길이 = 지금 열린 칸 수
var codex: Dictionary = {}      ## 룬 id → "known"(읽을 줄 앎) · "seen"(본 적만 있음 = 미확인)
var shards := 0                 ## 빛 조각(쓰러진 몸의 룬이 흩어진 것 = 돈)
var shop := {"gen": -1, "gear": [], "buyback": []}   ## 행상인 진열(g1.3.198): gen = 진열한 restocks, gear = 파는 장비, buyback = 판 것(최근 12)
var restocks := 0   ## 야영지 들판으로 돌아온 횟수(진열이 바뀜)
var chase := {}     ## 노리는 전리품 불운 막이(g1.3.223): "boss:지도" · "named:이름" → 놓친 만큼 오른 확률
var chase_got := {} ## 처음 잡아 확정 고유를 받은 보스 "boss:지도" → true
var stones := {}   ## 룬석 주머니(g1.3.197): "빛색:등급" → 개수
var mats := {"cinder": 0, "dust": 0, "carve_shard": 0}   ## 손보기 재료(g1.3.195): 꺼지지 않는 불씨(빛 축)·룬 먼지·각인 파편(룬 축) — 빛 조각은 shards
var offered := 0                ## 야영지 룬 횃불에 바친 잿불(빛 조각) 누계
var oaths: Array = []           ## 켠 맹세 id
var bag: Array = []             ## 물건 칸. 물건 하나 = {id, kind, ...}(장비 구조는 3번 장비 작업)
var flags: Dictionary = {}      ## 한 번뿐인 일(첫 룬 선물·첫 거점·첫 네임드·첫 보스 …)
var play_time := 0.0            ## 이 캐릭터로 논 시간(초)
var equip: Dictionary = {}      ## 장비 칸(Gear.EQUIP_KEYS) → 장비(Gear 장비 사전). 빈 칸은 키 없음
var next_uid := 1               ## 다음 장비 번호(떨굼마다 +1, 저장됨)
var gear_cfg: Dictionary = {}   ## balance gear(Player가 넣음)
var _gear_sum: Dictionary = {}  ## 낀 장비 능력치 합(끼우고 뺄 때 다시 셈)


func _init(growth_cfg: Dictionary = {}, cid: String = "berserker") -> void:
	cfg = growth_cfg
	class_id = cid
	open_all = open_all_default
	_fit_vessel()


## 모두 열기를 켜고 끈다(그릇 칸 수가 바뀜).
func set_open_all(on: bool) -> void:
	open_all = on
	_fit_vessel()


# ------------------------------------------------------------------ 레벨·경험치

func max_level() -> int:
	return int(cfg.get("max_level", 60))


## 다음 레벨까지 필요한 경험치(레벨 lv 기준, 기본 = 지금 레벨).
func xp_need(lv: int = -1) -> float:
	var l := level if lv < 0 else lv
	return roundf(float(cfg.get("xp_k", 120.0)) * pow(float(l), float(cfg.get("xp_pow", 1.85))))


## 경험치를 더한다. 돌려주는 값 = 오른 레벨 수. 오를 때마다 그릇 칸이 열리면 빈 칸이 붙는다.
func add_xp(v: float) -> int:
	if level >= max_level() or v <= 0.0:
		return 0
	xp += v
	var ups := 0
	while level < max_level() and xp >= xp_need():
		xp -= xp_need()
		level += 1
		ups += 1
	if level >= max_level():
		xp = 0.0
	if ups > 0:
		_fit_vessel()
	return ups


## 적 하나를 쓰러뜨려 얻는 경험치: 종류 값 × 순위 배율 × (1 + enemy_xp_lv × (적 레벨 − 1)).
func kill_xp(base: float, rank: String, enemy_lv: int) -> float:
	var mul := 1.0
	if rank == "named":
		mul = float(cfg.get("named_xp", 5.0))
	elif rank == "boss":
		mul = float(cfg.get("boss_xp", 15.0))
	return base * mul * (1.0 + float(cfg.get("enemy_xp_lv", 0.12)) * float(maxi(enemy_lv - 1, 0))) * (1.0 + oath("xp"))


# ------------------------------------------------------------------ 능력치(성장 v2 5장 — 분배 없이 자동)

## 직업의 레벨당 능력치 오름(근력·기민·룬 감응).
func _per_level() -> Dictionary:
	return ((cfg.get("stats", {}) as Dictionary).get(class_id, {"str": 1, "agi": 1, "aff": 1})) as Dictionary


## 능력치 점수: str 근력 · agi 기민 · aff 룬 감응. Lv1 = 0(직업 기본 수치가 1레벨 값).
func stat(name: String) -> int:
	return int(_per_level().get(name, 0)) * (level - 1)


## 이 직업의 주 능력치(파수꾼 근력 · 길잡이 기민 · 점등사 룬 감응) — 모든 피해에 복리로 붙는다.
func prime() -> String:
	return str((cfg.get("prime", {}) as Dictionary).get(class_id, "str"))


## 주 능력치가 주는 피해 배수 = (1 + prime_k)^점수. 레벨 몫(성장 v2 8-3 「레벨 약 40%」)을 적 체력 오름(1.09^L)의
## 0.4제곱 = 레벨당 약 3.5%에 맞춘 값(3점 × 1.15%).
func prime_k() -> float:
	return pow(1.0 + float(cfg.get("prime_k", 0.0115)), float(stat(prime())))


## 생명의 빛(최대 체력) 배수 = life_lv^(L−1) — 적 피해 오름(1.065^L)의 0.4제곱.
func life_k() -> float:
	return pow(float(cfg.get("life_lv", 1.025)), float(level - 1))


func crit_bonus() -> float:
	return float(stat("agi")) * float(cfg.get("agi_crit", 0.0005))


func rune_bonus() -> float:
	return float(stat("aff")) * float(cfg.get("aff_rune", 0.5))


## 그릇 룬(자동 칸) 피해 배수 — 룬 감응.
func vessel_k() -> float:
	return 1.0 + float(stat("aff")) * float(cfg.get("aff_vessel", 0.005))


# ------------------------------------------------------------------ 단련 점·칸 열림

func unlock_level(key: StringName) -> int:
	return int((cfg.get("unlock", {}) as Dictionary).get(str(key), 1))


func rank_max() -> int:
	return int(cfg.get("rank_max", 5))


func rank(key: StringName) -> int:
	if open_all and not learned.has(str(key)):
		return 1
	return int(learned.get(str(key), 0))


## 쓴 단련 점 = 배운 기술 수 + 올린 랭크 수.
func spent() -> int:
	var n := 0
	for k: String in learned:
		n += int(learned[k])
	return n


## 남은 단련 점 = (레벨 − 1) − 쓴 점.
func train_pts() -> int:
	return maxi(level - 1 - spent(), 0)


## 칸이 열렸나(레벨).
func slot_open(key: StringName) -> bool:
	return open_all or level >= unlock_level(key)


## 이 칸의 기술을 배울 수 있는 조건을 갖췄나(레벨·글자·낱말). 이유가 있으면 그 말, 없으면 "".
func blocked_reason(key: StringName, def: Dictionary) -> String:
	if open_all:
		return ""
	if level < unlock_level(key):
		return "레벨 %d에 열림" % unlock_level(key)
	var g := str(def.get("glyph", ""))
	if g != "" and not glyphs.has(g):
		return "룬 글자를 찾아야 함"
	if key == &"ult" and (rank(&"skill_e") <= 0 or rank(&"skill_r") <= 0):
		return "E·R 두 글자를 먼저"
	return ""


## 지금 쓸 수 있나(배웠고 조건이 그대로).
func can_use(key: StringName, def: Dictionary) -> bool:
	if open_all:
		return true
	return rank(key) > 0 and blocked_reason(key, def) == ""


## 배우기(1점). 성공하면 true.
func learn(key: StringName, def: Dictionary) -> bool:
	if open_all or rank(key) > 0 or train_pts() <= 0 or blocked_reason(key, def) != "":
		return false
	learned[str(key)] = 1
	return true


## 랭크 올리기(1점, 최대 rank_max). 랭크마다 그 기술 피해 +rank_k.
func rank_up(key: StringName) -> bool:
	var r := int(learned.get(str(key), 0))
	if r <= 0 or r >= rank_max() or train_pts() <= 0:
		return false
	learned[str(key)] = r + 1
	return true


## 기술 피해 배수 = 1 + rank_k × (랭크 − 1).
func rank_k(key: StringName) -> float:
	var r := rank(key)
	if r > 0:
		r += roundi(gear("rank:" + str(key)))   # 장비 「단련」 룬 줄: 배운 기술만 랭크 +1
	return 1.0 + float(cfg.get("rank_k", 0.1)) * float(maxi(r - 1, 0))


## 단련 점을 모두 되돌린다(야영지 룬 횃불, 무료).
func reset_training() -> void:
	learned.clear()


# ------------------------------------------------------------------ 그릇·그릇 룬

## 지금 레벨에 열린 그릇 칸 수.
func vessel_slots() -> int:
	if open_all:
		return 5
	var n := 0
	for lv: Variant in cfg.get("vessel", []):
		if level >= int(lv):
			n += 1
	return n


func _fit_vessel() -> void:
	var n := vessel_slots()
	while vessel.size() < n:
		vessel.append("")
	while vessel.size() > n:
		var last: String = vessel.pop_back()
		if last != "" and vessel.has(""):
			vessel[vessel.find("")] = last


static func rune_id(cid: String, auto_key: String) -> String:
	return "%s.%s" % [cid, auto_key]


## 이 자동 칸(그릇 룬)이 지금 터지나: 그릇에 담겨 있어야 함.
func vessel_has(auto_key: String) -> bool:
	return open_all or vessel.has(rune_id(class_id, auto_key))


## 그릇 룬을 얻는다(도감에 '읽을 줄 앎'으로). 빈 그릇 칸이 있으면 바로 담는다. 새로 얻었으면 true.
func give_rune(id: String) -> bool:
	codex[id] = "known"
	if runes.has(id):
		return false
	runes.append(id)
	var free := vessel.find("")
	if free >= 0:
		vessel[free] = id
	return true


## 그릇 칸 i에 룬을 담는다(가진 룬만, 같은 룬이 다른 칸에 있으면 자리를 바꿈). "" = 비우기.
func set_vessel(i: int, id: String) -> bool:
	if i < 0 or i >= vessel.size():
		return false
	if id != "" and not runes.has(id):
		return false
	var j := vessel.find(id) if id != "" else -1
	if j >= 0:
		vessel[j] = vessel[i]
	vessel[i] = id
	return true


## 이 직업의 그릇 룬 중 아직 갖지 않은 첫 번째(얻는 차례 = balance 직업 auto 칸 순서). 없으면 "".
func next_rune(auto_keys: Array) -> String:
	for k: Variant in auto_keys:
		var id := rune_id(class_id, str(k))
		if not runes.has(id):
			return id
	return ""


## 직업을 바꿨을 때: 그릇에서 다른 직업 룬을 빼고 이 직업 룬을 다시 담는다(가진 룬은 그대로 남음).
func set_class(cid: String) -> void:
	class_id = cid
	for i in vessel.size():
		if str(vessel[i]).get_slice(".", 0) != cid:
			vessel[i] = ""
	for id: String in runes:
		if id.get_slice(".", 0) == cid and not vessel.has(id) and vessel.has(""):
			vessel[vessel.find("")] = id
	# 다른 직업 무기는 짐으로(잃지 않게 짐이 차도 넣음) — 그 직업으로 돌아오면 다시 낌
	if equip.has("weapon") and str(equip["weapon"].get("cls", cid)) != cid:
		bag.append(equip["weapon"])
		equip.erase("weapon")
		_recount_gear()


# ------------------------------------------------------------------ 빛 조각·잿불·맹세·가방(NPC 창이 부른다)

func add_shards(n: int) -> void:
	shards = maxi(shards + n, 0)


func spend_shards(n: int) -> bool:
	if n < 0 or shards < n:
		return false
	shards -= n
	return true


## 야영지 빛 단계(바친 잿불 누계로 오름, growth.camp_light 표의 문턱).
func camp_light() -> int:
	var lv := 0
	for need: Variant in cfg.get("camp_light", []):
		if offered >= int(need):
			lv += 1
	return lv


## 잿불(빛 조각)을 룬 횃불에 바친다. 돌려주는 값 = 오른 빛 단계 수(-1 = 조각이 모자람).
func offer_shards(n: int) -> int:
	if n <= 0 or not spend_shards(n):
		return -1
	var before := camp_light()
	offered += n
	return camp_light() - before


## 켤 수 있는 맹세 수(불씨 칸) = oath_base + 빛 단계.
func oath_slots() -> int:
	return int(cfg.get("oath_base", 2)) + camp_light()


## 맹세 켜기·끄기(교체 무료). 칸이 모자라거나 없는 맹세면 false.
func set_oath(id: String, on: bool) -> bool:
	if not on:
		oaths.erase(id)
		return true
	if oaths.has(id):
		return true
	if not (cfg.get("oaths", {}) as Dictionary).has(id) or oaths.size() >= oath_slots():
		return false
	oaths.append(id)
	return true


## 켠 맹세들이 이 효과(effect 이름)에 더하는 합.
func oath(effect: String) -> float:
	var t := 0.0
	var defs: Dictionary = cfg.get("oaths", {})
	for id: Variant in oaths:
		var d: Dictionary = defs.get(str(id), {})
		if str(d.get("effect", "")) == effect:
			t += float(d.get("val", 0.0))
	return t


## 처치 하나의 빛 조각(쓰러진 몸의 룬이 흩어짐 — 성장 v2 6-6) = shard_kill × 순위 배수 × (1 + 탐욕의 맹세).
func kill_shards(rank: String) -> int:
	var n := float(cfg.get("shard_kill", 1))
	if rank == "named":
		n *= float(cfg.get("named_shards", 8.0))
	elif rank == "boss":
		n *= float(cfg.get("boss_shards", 30.0))
	return roundi(n * (1.0 + oath("shards")))


func bag_size() -> int:
	return int(cfg.get("bag_size", 40))


func bag_add(item: Dictionary) -> bool:
	if bag.size() >= bag_size():
		return false
	bag.append(item)
	return true


func bag_remove(i: int) -> Dictionary:
	if i < 0 or i >= bag.size():
		return {}
	return bag.pop_at(i)


# ------------------------------------------------------------------ 장비(장비 기준서 v1 · 성장 v2 6장)

## 낀 장비가 주는 능력치 합(이름은 Gear 첫머리). 기술 랭크는 gear("rank:skill_q").
func gear(stat: String) -> float:
	return float(_gear_sum.get(stat, 0.0))


func _recount_gear() -> void:
	_gear_sum = {}
	for k: String in equip:
		var st := Gear.stats_of(equip[k])
		var ss := Gear.socket_stats(gear_cfg, equip[k])   # 박힌 룬석(g1.3.197)
		for s: String in ss:
			st[s] = float(st.get(s, 0.0)) + float(ss[s])
		for s: String in st:
			_gear_sum[s] = float(_gear_sum.get(s, 0.0)) + float(st[s])
	var rb := Gear.resonance_bonus(gear_cfg, equip)   # 빛 색 공명(g1.3.195)
	for s: String in rb:
		_gear_sum[s] = float(_gear_sum.get(s, 0.0)) + float(rb[s])


## 낀 고대 유물 고유 룬 id 목록(효과 = World.uniq가 봄).
func unique_ids() -> Array:
	var out: Array = []
	for k: String in equip:
		var it: Dictionary = equip[k]
		if it.has("unique"):
			out.append(str(it["unique"].get("id", "")))
	return out


## 낀 고유 룬 하나(id) — 없으면 {}.
func unique_on(id: String) -> Dictionary:
	for k: String in equip:
		var it: Dictionary = equip[k]
		if it.has("unique") and str(it["unique"].get("id", "")) == id:
			return it["unique"]
	return {}


## 낀 고대 유물 고유 룬 고치기 목록(기술 정의에 얹음 — Player.apply_gear).
func gear_mods() -> Array:
	var out: Array = []
	for k: String in equip:
		var it: Dictionary = equip[k]
		if it.has("unique"):
			out.append_array(it["unique"].get("mods", []))
	return out


## 이 장비를 이 직업이 낄 수 있나(무기는 제 직업 무기만).
func can_equip(it: Dictionary) -> bool:
	if it.is_empty() or not it.has("slot"):
		return false
	return str(it["slot"]) != "weapon" or str(it.get("cls", class_id)) == class_id


## 이 장비가 들어갈 칸(반지 = 빈 쪽, 둘 다 차면 점수 낮은 쪽).
func equip_key_for(it: Dictionary) -> String:
	var slot := str(it.get("slot", ""))
	if slot != "ring":
		return slot
	if not equip.has("ring1"):
		return "ring1"
	if not equip.has("ring2"):
		return "ring2"
	return "ring1" if Gear.score(gear_cfg, equip["ring1"]) <= Gear.score(gear_cfg, equip["ring2"]) else "ring2"


## 짐 칸 i의 장비를 낀다(있던 것은 그 자리로 돌아옴). 돌려줌 = 낀 칸 이름("" = 못 낌).
func equip_from_bag(i: int, key: String = "") -> String:
	if i < 0 or i >= bag.size():
		return ""
	var it: Dictionary = bag[i]
	if not can_equip(it):
		return ""
	var k := key if key != "" else equip_key_for(it)
	if Gear.slot_of_key(k) != str(it["slot"]):
		return ""
	if equip.has(k):
		bag[i] = equip[k]
	else:
		bag.remove_at(i)
	equip[k] = it
	_recount_gear()
	return k


## 칸 k의 장비를 짐으로 뺀다(짐이 차 있으면 false).
func unequip(k: String) -> bool:
	if not equip.has(k) or bag.size() >= bag_size():
		return false
	bag.append(equip[k])
	equip.erase(k)
	_recount_gear()
	return true


## 짐 칸 i를 빛 조각으로 부순다. 돌려줌 = 받은 빛 조각.
func salvage(i: int) -> int:
	return int(salvage_mats(i).get("light", 0))


## 부수기(g1.3.195): 짐 i를 재료로. 받은 재료 {light, dust, shard, core}({} = 없음).
func salvage_mats(i: int) -> Dictionary:
	if i < 0 or i >= bag.size():
		return {}
	var it: Dictionary = bag.pop_at(i)
	var got := Gear.salvage_yield(gear_cfg, it)
	add_mats(got)
	return got


## 재료 n개 수(light = 빛 조각).
## 룬석 주머니에 넣기·꺼내기(n < 0). 돌려줌 = 됐나.
func add_stone(id: String, n := 1) -> bool:
	var have := int(stones.get(id, 0))
	if have + n < 0:
		return false
	if have + n == 0:
		stones.erase(id)
	else:
		stones[id] = have + n
	return true


func mat(m: String) -> int:
	return shards if m == "light" else int(mats.get(m, 0))


func add_mats(d: Dictionary) -> void:
	for m: String in d:
		if m == "light":
			add_shards(int(d[m]))
		else:
			mats[m] = int(mats.get(m, 0)) + int(d[m])


func has_mats(cost: Dictionary) -> bool:
	for m: String in cost:
		if mat(m) < int(cost[m]):
			return false
	return true


## 모자란 재료 {이름: 모자란 수}.
func short_mats(cost: Dictionary) -> Dictionary:
	var out := {}
	for m: String in cost:
		if mat(m) < int(cost[m]):
			out[m] = int(cost[m]) - mat(m)
	return out


func spend_mats(cost: Dictionary) -> bool:
	if not has_mats(cost):
		return false
	for m: String in cost:
		if m == "light":
			shards -= int(cost[m])
		else:
			mats[m] = int(mats.get(m, 0)) - int(cost[m])
	return true


## 짐에서 지금 낀 것보다 점수가 높은 것을 모두 낀다(봇·시험용 — 사람은 짐 창에서 고름).
func auto_equip() -> int:
	var n := 0
	var changed := true
	while changed:
		changed = false
		for i in bag.size():
			var it: Dictionary = bag[i]
			if not can_equip(it):
				continue
			var k := equip_key_for(it)
			if Gear.score(gear_cfg, it) > Gear.score(gear_cfg, equip.get(k, {})) + 0.001:
				equip_from_bag(i, k)
				n += 1
				changed = true
				break
	return n


# ------------------------------------------------------------------ 저장

func to_dict() -> Dictionary:
	return {"level": level, "xp": xp, "learned": learned.duplicate(), "glyphs": glyphs.duplicate(),
		"runes": runes.duplicate(), "vessel": vessel.duplicate(), "codex": codex.duplicate(), "shards": shards,
		"offered": offered, "oaths": oaths.duplicate(), "bag": bag.duplicate(true), "flags": flags.duplicate(),
		"play_time": play_time, "equip": equip.duplicate(true), "next_uid": next_uid, "mats": mats.duplicate(), "stones": stones.duplicate(), "shop": shop.duplicate(true), "restocks": restocks,
		"chase": chase.duplicate(), "chase_got": chase_got.keys()}


func load_dict(d: Dictionary) -> void:
	level = clampi(int(d.get("level", 1)), 1, max_level())
	xp = maxf(float(d.get("xp", 0.0)), 0.0)
	learned = {}
	for k: Variant in (d.get("learned", {}) as Dictionary):
		learned[str(k)] = clampi(int(d["learned"][k]), 1, rank_max())
	glyphs = (d.get("glyphs", []) as Array).duplicate()
	runes = (d.get("runes", []) as Array).duplicate()
	vessel = []
	for v: Variant in d.get("vessel", []):
		vessel.append(str(v) if runes.has(str(v)) else "")
	codex = (d.get("codex", {}) as Dictionary).duplicate()
	shards = maxi(int(d.get("shards", 0)), 0)
	offered = maxi(int(d.get("offered", 0)), 0)
	oaths = (d.get("oaths", []) as Array).duplicate()
	bag = (d.get("bag", []) as Array).duplicate(true)
	flags = (d.get("flags", {}) as Dictionary).duplicate()
	play_time = maxf(float(d.get("play_time", 0.0)), 0.0)
	equip = {}
	var eq: Dictionary = d.get("equip", {})
	for k: Variant in eq:
		var it: Variant = eq[k]
		if str(k) in Gear.EQUIP_KEYS and it is Dictionary and Gear.slot_of_key(str(k)) == str((it as Dictionary).get("slot", "")):
			equip[str(k)] = (it as Dictionary).duplicate(true)
	next_uid = maxi(int(d.get("next_uid", 1)), 1)
	mats = {"cinder": 0, "dust": 0, "carve_shard": 0}
	var md: Dictionary = d.get("mats", {})
	for m: String in mats:
		mats[m] = maxi(int(md.get(m, 0)), 0)
	restocks = maxi(int(d.get("restocks", 0)), 0)
	chase = (d.get("chase", {}) as Dictionary).duplicate()
	chase_got = {}
	for k: Variant in (d.get("chase_got", []) as Array):
		chase_got[str(k)] = true
	var shd: Dictionary = d.get("shop", {})
	shop = {"gen": int(shd.get("gen", -1)), "gear": (shd.get("gear", []) as Array).duplicate(true), "buyback": (shd.get("buyback", []) as Array).duplicate(true),
		"bought": (shd.get("bought", {}) as Dictionary).duplicate()}
	stones = {}
	var sd: Dictionary = d.get("stones", {})
	for k: Variant in sd:
		if str(k).get_slice(":", 0) in Gear.HUES and int(sd[k]) > 0:
			stones[str(k)] = int(sd[k])
	_recount_gear()
	_fit_vessel()
	while spent() > level - 1 and not learned.is_empty():   # 손댄 저장 파일: 점보다 많이 쓴 것은 되돌림
		learned.clear()
