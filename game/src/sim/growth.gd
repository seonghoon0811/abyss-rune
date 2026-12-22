class_name Growth
extends RefCounted
## 캐릭터 하나의 성장 상태(5단계 성장 설계 v2 — knowledge/claude/5단계-성장-설계안-v2.md).
## 「성장 = 룬을 다루는 힘」: 몸(직업 기술)은 레벨로 오는 단련 점으로 배우고, 빛(룬)은 탐험에서 얻는다(✅ 12-20 확정).
## 규칙 세계(Player)에 붙어 있고, 저장(SaveStore)은 to_dict / from_dict 하나로 이 상태를 통째로 쓴다.
## 수치는 balance.json growth 칸(위임 결정 값). 화면은 이 객체를 읽기만 한다.
##
## 여기 있는 것:
##  - 레벨·경험치: 다음 레벨까지 = round(xp_k × L^xp_pow × 초반 줄임 × 대심연 늘림), 상한 max_level(100, g1.3.192).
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
var learned: Dictionary = {}    ## 기술 id(String) → 랭크(1..rank_max). g1.3.178부터 칸 키가 아니라 기술 id(직업-기술-전체-목록-v1)
var skill_slots: Dictionary = {}   ## 칸 키(skill_q…ult) → 끼운 기술 id. 장비 칸 이름 equip은 장비 작업 몫으로 비워 둠
var default_slots: Dictionary = {} ## 직업 기본 칸(balance classes.<직업>.loadout) — 빈 칸·옛 저장 옮기기
var evo: Dictionary = {}        ## 기술 id → 고른 진화 갈래("a"|"b", g1.3.194 기술 진화 — 언제든 무료로 바꿈)
var mods: Dictionary = {}       ## 기술 id → 끼운 룬 변형 돌(칸 차례, {} = 빈 칸). 돌 = {id, kind: "rune_mod", mod, val, lv}
var free_art := ""              ## 배운 채 시작하는 첫 몸 기술(= 기본 Q 칸, 시트 성장_해금 lv001.1 「첫 기술은 공짜로 배운 채 시작」) — 단련 점을 쓰지 않음
var glyphs: Array = []          ## 가진 룬 글자 id(룬 문자 기준서 v3 — 글자 자료는 직업 스레드가 data/runes.json으로 만든다)
var runes: Array = []           ## 가진 그릇 룬 id("직업.자동키", 예: berserker.afterimage)
var vessel: Array = []          ## 그릇 칸(앞에서부터). 값 = 그릇 룬 id, "" = 빈 칸. 길이 = 지금 열린 칸 수
var codex: Dictionary = {}      ## 룬 id → "known"(읽을 줄 앎) · "seen"(본 적만 있음 = 미확인)
var shards := 0                 ## 빛 조각(쓰러진 몸의 룬이 흩어진 것 = 돈)
var offered := 0                ## 야영지 룬 횃불에 바친 잿불(빛 조각) 누계
var oaths: Array = []           ## 켠 맹세 id
var bag: Array = []             ## 물건 칸. 물건 하나 = {id, kind, ...}(장비 구조는 3번 장비 작업)
var flags: Dictionary = {}      ## 한 번뿐인 일(첫 룬 선물·첫 거점·첫 네임드·첫 보스 …)
var play_time := 0.0            ## 이 캐릭터로 논 시간(초)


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
## = 반올림(xp_k × L^xp_pow × 초반 줄임 × 대심연 늘림) — g1.3.192 시트 레벨_점검 탭(최고 100 · 레벨 12까지 약 42분).
##   초반 줄임: 1레벨 early_xp배에서 early_xp_until 레벨까지 고르게 1배로(성훈 님 12-22 10:58 「초반 빡센 레벨업 싫다」).
##   대심연 늘림: late_xp_from 레벨 1배에서 late_xp_to 레벨 late_xp배까지 고르게.
func xp_need(lv: int = -1) -> float:
	var l := level if lv < 0 else lv
	var need := float(cfg.get("xp_k", 120.0)) * pow(float(l), float(cfg.get("xp_pow", 1.85)))
	var e_to := float(cfg.get("early_xp_until", 1))
	if e_to > 1.0:
		need *= lerpf(float(cfg.get("early_xp", 1.0)), 1.0, clampf((float(l) - 1.0) / (e_to - 1.0), 0.0, 1.0))
	var l_from := float(cfg.get("late_xp_from", 0))
	var l_to := float(cfg.get("late_xp_to", 0))
	if l_from > 0.0 and l_to > l_from:
		need *= lerpf(1.0, float(cfg.get("late_xp", 1.0)), clampf((float(l) - l_from) / (l_to - l_from), 0.0, 1.0))
	return roundf(need)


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


## 칸 키나 기술 id → 기술 id(정의에 id가 있으면 그것).
func skill_id(key: StringName, def: Dictionary = {}) -> String:
	if def.has("id"):
		return str(def["id"])
	var k := str(key)
	return str(skill_slots[k]) if skill_slots.has(k) else k


## 직업 기본 칸을 넣는다. 빈 칸을 채우고, 옛 저장(칸 키로 배운 것)을 기술 id로 옮긴다.
func set_default_slots(lo: Dictionary) -> void:
	default_slots = lo.duplicate()
	free_art = str(lo.get("skill_q", ""))
	for k: String in KEYS:
		if not skill_slots.has(k) and default_slots.has(k):
			skill_slots[k] = default_slots[k]
		if learned.has(k):   # g1.3.138 저장: learned 키가 칸 키였다
			var to := str(default_slots.get(k, k))
			learned[to] = maxi(int(learned.get(to, 0)), int(learned[k]))
			learned.erase(k)
	_grant_free_art()


## 첫 몸 기술은 배운 채(랭크 1) — 1레벨부터 쓸어버리는 기술로 싸운다(12-22 10:58 성훈 님 「저랩부터 손맛」).
func _grant_free_art() -> void:
	if free_art != "" and not learned.has(free_art):
		learned[free_art] = 1


func rank(key: StringName, def: Dictionary = {}) -> int:
	var id := skill_id(key, def)
	if str(def.get("kind", "")) == "word":   # 낱말 = 두 글자 랭크의 낮은 쪽(따로 배우지 않음)
		var pr: Array = def.get("pair", [])
		if pr.size() == 2:
			return mini(rank(StringName(pr[0])), rank(StringName(pr[1])))
	if open_all and not learned.has(id):
		return 1
	return int(learned.get(id, 0))


## 쓴 단련 점 = 배운 기술 수 + 올린 랭크 수(첫 기술의 랭크 1은 빼고).
func spent() -> int:
	var n := 0
	for k: String in learned:
		n += int(learned[k])
	if learned.has(free_art):   # 첫 기술의 랭크 1은 공짜
		n -= 1
	return n


## 남은 단련 점 = (레벨 − 1) − 쓴 점.
func train_pts() -> int:
	return maxi(level - 1 - spent(), 0)


## 칸이 열렸나(레벨).
func slot_open(key: StringName) -> bool:
	return open_all or level >= unlock_level(key)


## 이 칸의 기술을 배울 수 있는 조건을 갖췄나(칸 레벨 + 기술 조건). 이유가 있으면 그 말, 없으면 "".
func blocked_reason(key: StringName, def: Dictionary) -> String:
	if open_all:
		return ""
	if KEYS.has(key) and level < unlock_level(key):
		return "레벨 %d에 열림" % unlock_level(key)
	return item_blocked(def)


## 기술 하나의 조건(칸과 상관없이): 몸 기술 = 레벨, 룬 글자 = 찾았나, 낱말 = 두 글자를 배웠나.
func item_blocked(def: Dictionary) -> String:
	if open_all:
		return ""
	if level < int(def.get("lv", 1)):
		return "레벨 %d에 열림" % int(def.get("lv", 1))
	var g := str(def.get("letter", def.get("glyph", "")))
	if g != "" and not glyphs.has(g):
		return "룬 글자를 찾아야 함"
	if str(def.get("kind", "")) == "word":
		var pr: Array = def.get("pair", [])
		if pr.size() == 2 and (rank(StringName(pr[0])) <= 0 or rank(StringName(pr[1])) <= 0):
			return "두 글자를 먼저"
	return ""


## 지금 쓸 수 있나(배웠고 조건이 그대로).
func can_use(key: StringName, def: Dictionary) -> bool:
	if open_all:
		return true
	return rank(key, def) > 0 and blocked_reason(key, def) == ""


## 배우기(1점). key = 칸 키 또는 기술 id. 낱말은 배우지 않는다(두 글자로 켜짐). 성공하면 true.
func learn(key: StringName, def: Dictionary) -> bool:
	if open_all or str(def.get("kind", "")) == "word" or rank(key, def) > 0 or train_pts() <= 0:
		return false
	if (KEYS.has(key) and blocked_reason(key, def) != "") or item_blocked(def) != "":
		return false
	learned[skill_id(key, def)] = 1
	return true


## 랭크 올리기(1점, 최대 rank_max). 랭크마다 그 기술 피해 +rank_k.
func rank_up(key: StringName, def: Dictionary = {}) -> bool:
	var id := skill_id(key, def)
	var r := int(learned.get(id, 0))
	if r <= 0 or r >= rank_max() or train_pts() <= 0:
		return false
	learned[id] = r + 1
	return true


## 기술 피해 배수 = 1 + rank_k × (랭크 − 1).
func rank_k(key: StringName, def: Dictionary = {}) -> float:
	return 1.0 + float(cfg.get("rank_k", 0.1)) * float(maxi(rank(key, def) - 1, 0))


## 칸에 기술을 끼운다(언제든 공짜). Q·W = 몸 기술, E·R = 룬 글자. 다른 칸에 같은 기술이 있으면 두 칸을 맞바꾼다.
## 낱말(F)은 끼우지 않는다 — Player가 E·R 짝으로 정한다. 성공하면 true.
func equip(key: StringName, def: Dictionary) -> bool:
	var want := {&"skill_q": "art", &"skill_w": "art", &"skill_e": "letter", &"skill_r": "letter"}
	if not want.has(key) or str(def.get("kind", "")) != want[key]:
		return false
	var id := str(def.get("id", ""))
	if id == "":
		return false
	var old := str(skill_slots.get(str(key), ""))
	for k: String in skill_slots:
		if k != str(key) and str(skill_slots[k]) == id:
			skill_slots[k] = old
	skill_slots[str(key)] = id
	return true


## 단련 점을 모두 되돌린다(야영지 룬 횃불, 무료).
func reset_training() -> void:
	learned.clear()
	skill_slots = default_slots.duplicate()
	_grant_free_art()


# ------------------------------------------------------------------ 기술 진화·룬 변형(g1.3.194)
## 진화 줄 하나 = balance classes.<직업>.arts.<기술>.evo.<키> {rank, branch?, name, desc, mul, cd_mul, …}(ArtForge 머리말).
## 갈래 = branch 칸, 없으면 키 첫 글자(a·a2 → a, b·b2 → b, 그 밖 = 어느 갈래든 고르면 켜짐). 기술 랭크가 rank 이상일 때 켜진다.

static func evo_branch(key: String, e: Dictionary) -> String:
	if e.has("branch"):
		return str(e["branch"])
	var c := key.substr(0, 1)
	return c if c == "a" or c == "b" else ""


## 고를 수 있는 갈래(차례대로)와 그 갈래가 열리는 랭크.
func evo_choices(def: Dictionary) -> Dictionary:
	var out := {}
	var ev: Dictionary = def.get("evo", {})
	for k: String in ev:
		var br := evo_branch(k, ev[k])
		if br == "":
			continue
		var r := int((ev[k] as Dictionary).get("rank", rank_max()))
		out[br] = mini(int(out.get(br, r)), r)
	return out


## 켜진 진화 키 — 고른 갈래에서 지금 랭크로 닿은 가장 높은 줄 하나만(시트 진화_낱말 g1.3.195:
## 「a2·b2 숫자는 원래 기술 대비 최종값 — 고른 한 줄만 읽고 a + a2를 더하지 않는다」). 갈래 없는 줄(공용)은 그 앞에 둔다.
## 고른 갈래가 없으면 빈 목록.
func evo_keys(id: String, def: Dictionary) -> Array:
	var ev: Dictionary = def.get("evo", {})
	var pick := str(evo.get(id, ""))
	if ev.is_empty() or pick == "":
		return []
	var r := rank_max() if open_all else int(learned.get(id, 0))
	var best := ""
	var best_r := -1
	var common: Array = []
	for k: String in ev:
		var br := evo_branch(k, ev[k])
		var kr := int((ev[k] as Dictionary).get("rank", rank_max()))
		if kr > r:
			continue
		if br == "":
			common.append(k)
		elif br == pick and (kr > best_r or (kr == best_r and k > best)):
			best = k
			best_r = kr
	common.sort()
	if best != "":
		common.append(best)
	return common


## 갈래 고르기(무료, 언제든). br = "" 이면 고른 것을 지운다. 그 갈래가 열리는 랭크에 닿아야 한다.
func pick_evo(id: String, br: String, def: Dictionary) -> bool:
	if br == "":
		evo.erase(id)
		return true
	var ch := evo_choices(def)
	if not ch.has(br):
		return false
	var r := rank_max() if open_all else int(learned.get(id, 0))
	if r < int(ch[br]):
		return false
	evo[id] = br
	return true


## 지금 레벨에 열린 룬 변형 칸 수(growth.mod_slots = 칸이 열리는 레벨들, 시트 성장_해금 lv007.2·lv036.1).
func mod_slots() -> int:
	var lv: Array = cfg.get("mod_slots", [7, 36])
	if open_all:
		return lv.size()
	var n := 0
	for v: Variant in lv:
		if level >= int(v):
			n += 1
	return n


## 기술에 끼운 돌(열린 칸 안만, 빈 칸 뺌).
func mods_of(id: String) -> Array:
	var out: Array = []
	var arr: Array = mods.get(id, [])
	for i in mini(arr.size(), mod_slots()):
		if arr[i] is Dictionary and not (arr[i] as Dictionary).is_empty():
			out.append(arr[i])
	return out


## 짐의 돌(bag_i)을 기술 칸 i에 끼운다. 그 칸에 있던 돌은 짐으로 돌아간다.
func socket_mod(id: String, i: int, bag_i: int) -> bool:
	if i < 0 or i >= mod_slots() or bag_i < 0 or bag_i >= bag.size():
		return false
	var st: Dictionary = bag[bag_i]
	if str(st.get("kind", "")) != "rune_mod":
		return false
	var arr: Array = (mods.get(id, []) as Array).duplicate()
	while arr.size() <= i:
		arr.append({})
	bag.remove_at(bag_i)
	if arr[i] is Dictionary and not (arr[i] as Dictionary).is_empty():
		bag.append(arr[i])
	arr[i] = st
	mods[id] = arr
	return true


## 칸 i의 돌을 짐으로 뺀다(짐이 차면 안 됨).
func unsocket_mod(id: String, i: int) -> bool:
	var arr: Array = mods.get(id, [])
	if i < 0 or i >= arr.size() or not (arr[i] is Dictionary) or (arr[i] as Dictionary).is_empty():
		return false
	if bag.size() >= bag_size():
		return false
	bag.append(arr[i])
	arr[i] = {}
	return true


## 변형 돌 하나 굴리기: kind = balance mods 키, u = 0..1 무작위. 값은 steps 칸으로 끊는다(시트 룬변형 「굴리는 칸」).
static func roll_mod(mods_cfg: Dictionary, kind: String, u: float, lv: int) -> Dictionary:
	var row: Dictionary = mods_cfg.get(kind, {})
	if row.is_empty():
		return {}
	var lo := float(row.get("min", 0.0))
	var hi := float(row.get("max", lo))
	var steps := maxi(int(row.get("steps", 5)), 1)
	var v := lo if steps <= 1 else lo + (hi - lo) * roundf(clampf(u, 0.0, 1.0) * (steps - 1)) / float(steps - 1)
	if str(row.get("unit", "")) in ["마리", "갈래", "개"]:
		v = roundf(v)
	return {"id": "mod_%s_%d" % [kind, int(u * 1000000.0)], "kind": "rune_mod", "mod": kind, "val": snappedf(v, 0.01), "lv": lv}


## 이 레벨에 떨어질 수 있는 변형 종류와 무게(시트 룬변형 「나오기 시작 레벨」·「떨어질 무게」).
static func mod_table(mods_cfg: Dictionary, lv: int) -> Dictionary:
	var out := {}
	for k: String in mods_cfg:
		if k.begins_with("_") or not (mods_cfg[k] is Dictionary):
			continue
		var row: Dictionary = mods_cfg[k]
		if lv >= int(row.get("from_lv", 1)):
			out[k] = float(row.get("weight", 1.0))
	return out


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


# ------------------------------------------------------------------ 저장

func to_dict() -> Dictionary:
	return {"level": level, "xp": xp, "learned": learned.duplicate(), "skill_slots": skill_slots.duplicate(), "glyphs": glyphs.duplicate(),
		"runes": runes.duplicate(), "vessel": vessel.duplicate(), "codex": codex.duplicate(), "shards": shards,
		"offered": offered, "oaths": oaths.duplicate(), "bag": bag.duplicate(true), "flags": flags.duplicate(),
		"play_time": play_time, "evo": evo.duplicate(), "mods": mods.duplicate(true)}


func load_dict(d: Dictionary) -> void:
	level = clampi(int(d.get("level", 1)), 1, max_level())
	xp = maxf(float(d.get("xp", 0.0)), 0.0)
	learned = {}
	for k: Variant in (d.get("learned", {}) as Dictionary):
		learned[str(k)] = clampi(int(d["learned"][k]), 1, rank_max())
	skill_slots = {}
	for k: Variant in (d.get("skill_slots", {}) as Dictionary):
		skill_slots[str(k)] = str(d["skill_slots"][k])
	if not default_slots.is_empty():
		set_default_slots(default_slots)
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
	evo = {}
	for k: Variant in (d.get("evo", {}) as Dictionary):
		evo[str(k)] = str(d["evo"][k])
	mods = (d.get("mods", {}) as Dictionary).duplicate(true)
	_fit_vessel()
	while spent() > level - 1 and not learned.is_empty():   # 손댄 저장 파일: 점보다 많이 쓴 것은 되돌림
		learned.clear()
	_grant_free_art()
