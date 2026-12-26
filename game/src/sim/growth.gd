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
## 전직(g1.3.289, 시트 02 「전직」): 고른 갈래 id(예 "gs.hwatotjigi"), "" = 아직 안 고름. 레벨 15에 갈래의 대표 기술(adv 1)을 배우는 순간
## 그 갈래로 정해지고, 레벨 45에 같은 갈래의 둘째 기술(adv 2)이 열린다. 바꾸기 = 야영지에서 단련 되돌리기(무료)와 함께 풀림.
var path := ""
## 무기(12-23, 기획서 03 2-2): 쥔 무기 id(""= 직업 첫 무기) · 무기마다 마지막으로 짜 둔 Q·W와 전직 갈래.
## 단련 점은 무기마다 따로 찍는다 — 몸·전직 기술은 그 무기 몫만 세고(art_weapon), 글자·낱말은 무기 넷이 함께 씀.
var weapon := ""
var weapon_slots: Dictionary = {}   ## 무기 id → {skill_q, skill_w}
var weapon_path: Dictionary = {}    ## 무기 id → 전직 갈래 id
var art_weapon: Dictionary = {}     ## 몸·전직 기술 id → 무기 id(Player가 GameData.art_weapons로 넣음, 저장 안 함)
var free_art := ""              ## 배운 채 시작하는 첫 무기 기술(= 기본 Q 칸, 시트 성장_해금 lv001.1 「첫 기술은 공짜로 배운 채 시작」) — 단련 점을 쓰지 않음
var glyphs: Array = []          ## 가진 룬 글자 id(룬 문자 기준서 v3 — 글자 자료는 직업 스레드가 data/runes.json으로 만든다)
var runes: Array = []           ## 가진 자동 룬 id("직업.자동키", 예: berserker.afterimage)
var vessel: Array = []          ## 그릇 칸(앞에서부터). 값 = 자동 룬 id, "" = 빈 칸. 길이 = 지금 열린 칸 수
var codex: Dictionary = {}      ## 룬 id → "known"(읽을 줄 앎) · "seen"(본 적만 있음 = 미확인)
var shards := 0                 ## 빛 조각(쓰러진 몸의 룬이 흩어진 것 = 돈)
var shop := {"gen": -1, "gear": [], "buyback": [], "bought": {}}   ## 행상인 진열(g1.3.198): gen = 진열한 restocks, gear = 파는 장비, buyback = 판 것(최근 12)
var restocks := 0   ## 야영지 들판으로 돌아온 횟수(진열이 바뀜)
var chase := {}     ## 노리는 전리품 불운 막이(g1.3.223): "boss:지도" · "named:이름" → 놓친 만큼 오른 확률
var chase_got := {} ## 처음 잡아 확정 고유를 받은 보스 "boss:지도" → true
var mats := {"dust": 0}   ## 손보기 재료: 룬 먼지(12-23 장비 판 8 — 불씨·각인 파편·룬석은 뺌, 옛 저장은 룬 먼지로) — 빛 조각은 shards
var offered := 0                ## 야영지 룬 횃불에 바친 잿불(빛 조각) 누계
var oaths: Array = []           ## 켠 맹세 id
var bag: Array = []             ## 물건 칸. 물건 하나 = {id, kind, ...}(장비 구조는 3번 장비 작업)
var flags: Dictionary = {}      ## 한 번뿐인 일(첫 룬 선물·첫 거점·첫 네임드·첫 보스 …)
var perk_cap := 0.0   ## 끝낸 부탁이 남긴 숨등 담는 양 +비율(Settlements.refresh_perks가 조건에서 셈 — 저장하지 않음)
var perk_bag := 0     ## 끝낸 부탁이 남긴 짐 칸
var play_time := 0.0            ## 이 캐릭터로 논 시간(초)
var offhand_kind := ""   ## 쥔 무기가 보조 칸에 쓰는 것(shield·axe·crossbow, "" = 양손 무기 — 낀 보조는 잠김). Player.set_growth가 채움
var equip: Dictionary = {}      ## 장비 칸(Gear.EQUIP_KEYS) → 장비(Gear 장비 사전). 빈 칸은 키 없음
var next_uid := 1               ## 다음 장비 번호(떨굼마다 +1, 저장됨)
var gear_cfg: Dictionary = {}   ## balance gear(Player가 넣음)
var _gear_sum: Dictionary = {}  ## 낀 장비 능력치 합(끼우고 뺄 때 다시 셈)
var _lamp_sum: Dictionary = {}  ## 숨등 심지(칸 "lamp") 접사 합 — 다른 장비 능력치와 섞지 않음(lamp_mods)
## 패시브 나무(12-23 성훈 님 「A 패시브 나무 하나」, balance passive · 규칙 PassiveTree): 무기 id → {pts: 길 → 점수, pick: "길.점" → "a"|"b"}.
## 점수는 무기 넷이 함께 쓰고(레벨 − 1), 찍은 모양은 무기마다 따로 기억했다가 무기를 바꾸면 따라 바뀐다(시트 03 패시브_규칙 per_weapon).
var tree: Dictionary = {}
var foes: Dictionary = {}       ## 도감(12-23 메뉴 룬 고리): 쓰러뜨린 적 key → {kind, name, rank, n}. 네임드·보스는 이름마다, 보통·정예는 종류마다
var relics: Dictionary = {}     ## 도감: 손에 넣은 유물 id → {name, slot}
var tree_cfg: Dictionary = {}   ## balance passive(Player가 넣음)
var tree_alt: Dictionary = {}   ## 모양 저장 둘째 벌(레벨 save2_lv부터, 무기마다): 무기 → 지금 안 쓰는 모양 {pts, pick}
var tree_slot: Dictionary = {}  ## 무기 → 지금 쓰는 벌(0 첫째 · 1 둘째, 창 글자)
var _on: Dictionary = {}        ## 지금 켜진 큰 칸 id → 칸 정의(모양이 바뀔 때 다시 셈)
var _on_w := "?"
var lantern: Lantern = Lantern.new(self)   ## 등불: 모은 룬 · 켠 단 · 기술에 건 룬(12-23, balance lantern — Player가 cfg를 넣음)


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
	elif rank == "elite":   # 정예 하나에 드는 시간이 무리 하나와 비슷해(0041) 경험치도 그만큼(0043)
		mul = float(cfg.get("elite_xp", 1.0))
	mul *= float(cfg.get("kill_xp_k", 1.0))   # 퀘스트가 7막까지 들어와 2.5에서 1.75로(0046): 막 끝 레벨이 계획(20·28·35·43·51·60·70)과 맞는 값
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
	if str(def.get("kind", "")) == "word":   # 낱말 = 두 룬 기술 랭크의 낮은 쪽(따로 배우지 않음)
		var pr: Array = def.get("pair", [])
		if pr.size() == 2:
			return mini(rank(StringName(pr[0])), rank(StringName(pr[1])))
	if open_all and not learned.has(id):
		return 1
	return int(learned.get(id, 0))


## 쓴 단련 점 = 배운 기술 수 + 올린 랭크 수(첫 기술의 랭크 1은 빼고).
func spent() -> int:
	var n := 0
	var cur := _cur_weapon()
	for k: String in learned:
		if art_weapon.has(k) and str(art_weapon[k]) != cur:   # 다른 무기의 몸·전직 기술은 그 무기의 점
			continue
		n += int(learned[k])
	if learned.has(free_art):   # 첫 기술의 랭크 1은 공짜
		n -= 1
	return n


## 쥔 무기 id(art_weapon의 값과 같은 이름). 첫 무기면 기본 Q 기술의 무기.
func _cur_weapon() -> String:
	if weapon != "":
		return weapon
	return str(art_weapon.get(str(default_slots.get("skill_q", "")), ""))


## 남은 단련(기술) 점 = (레벨 − 1, 끝 passive.skill_pts_max) − 쓴 점. 패시브 나무 점은 따로(tree_left).
func train_pts() -> int:
	return maxi(train_max() - spent(), 0)


## 지금까지 받은 기술 점(레벨 2부터 1점씩, 시트 03 패시브_규칙 skill_pts = 49에서 끝).
func train_max() -> int:
	var cap := int(tree_cfg.get("skill_pts_max", 0))
	return mini(level - 1, cap) if cap > 0 else level - 1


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
	var pb := path_blocked(def)
	if pb != "":
		return pb
	var g := str(def.get("letter", def.get("glyph", "")))
	if g != "" and not glyphs.has(g):
		return "필요: 룬 기술 획득"
	if str(def.get("kind", "")) == "word":
		var pr: Array = def.get("pair", [])
		if pr.size() == 2 and (rank(StringName(pr[0])) <= 0 or rank(StringName(pr[1])) <= 0):
			return "두 룬 기술을 먼저"
	return ""


## 전직 기술의 조건: 다른 갈래를 골랐으면 못 배움, 둘째 기술은 대표 기술을 배운 뒤, 전직 시험(growth.path_trial이 켜졌을 때)을 마쳐야 함.
func path_blocked(def: Dictionary) -> String:
	var pid := str(def.get("path", ""))
	if pid == "":
		return ""
	var pdef: Dictionary = (cfg.get("paths", {}) as Dictionary).get(pid, {})
	var pname := str(pdef.get("name", pid))
	if path != "" and path != pid:
		var other: Dictionary = (cfg.get("paths", {}) as Dictionary).get(path, {})
		return "「%s」 전직의 기술(지금 「%s」)" % [pname, str(other.get("name", path))]
	if int(def.get("adv", 1)) >= 2 and path != pid:
		return "「%s」 대표 기술을 먼저" % pname
	if bool(cfg.get("path_trial", false)) and path == "" and not flags.has("trial_" + str(pdef.get("weapon", ""))):
		return "필요: 전직 시험 「%s」 완료" % str(pdef.get("trial", ""))
	return ""


## 전직 갈래 정의(balance growth.paths) — 없으면 {}.
func path_def(pid: String = "") -> Dictionary:
	return (cfg.get("paths", {}) as Dictionary).get(path if pid == "" else pid, {})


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
	if str(def.get("path", "")) != "" and path == "":   # 대표 기술을 배우는 순간 그 갈래로 전직
		path = str(def["path"])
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
	var r := rank(key, def)
	if r > 0:
		r += roundi(gear("rank:" + str(key)))   # 장비 「단련」 룬 줄: 배운 기술만 그 칸 랭크 +1
	return 1.0 + float(cfg.get("rank_k", 0.1)) * float(maxi(r - 1, 0))


## 칸에 기술을 끼운다(언제든 공짜). Q·W = 몸 기술, E·R = 룬 글자. 다른 칸에 같은 기술이 있으면 두 칸을 맞바꾼다.
## 낱말(F)은 끼우지 않는다 — Player가 E·R 짝으로 정한다. 성공하면 true.
func slot_skill(key: StringName, def: Dictionary) -> bool:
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
	path = ""   # 전직 바꾸기(시트 02 전직 「야영지 룬 횃불에서 언제든 무료」)
	skill_slots = default_slots.duplicate()
	_grant_free_art()


# ------------------------------------------------------------------ 패시브 나무(12-23, 시트 03 패시브_나무·패시브_규칙)
## 길 넷(str 힘 · agi 민첩 · int 지능 · vit 체력)에 레벨마다 1점. 한 길 끝 path_cap. 길 점수가 steps(4·9·18·28·40)에 닿으면
## 그 자리의 큰 칸 가(a)·나(b) 가운데 하나를 고른다(고르기 전엔 꺼짐). 가·나는 점을 빼지 않고 바꾼다. 다시 찍기는 거저(tree_reset).

const TREE_PATHS: Array[String] = ["str", "agi", "int", "vit"]


## 쥔 무기의 나무 모양(없으면 빈 모양을 만듦).
func _shape() -> Dictionary:
	var k := _cur_weapon()
	if not tree.has(k):
		tree[k] = {"pts": {}, "pick": {}}
	return tree[k]


func tree_steps() -> Array:
	return (tree_cfg.get("steps", [4, 9, 18, 28, 40]) as Array).map(func(x: Variant) -> int: return int(x))


## 받은 패시브 점 = (레벨 − 1) × pts_lv.
func tree_max() -> int:
	return (level - 1) * int(tree_cfg.get("pts_lv", 1))


## 이 길에 찍은 점수(쥔 무기 모양). 캐릭터 창의 힘·민첩·지능·체력 숫자가 이것.
func tree_pts(p: String) -> int:
	return int((_shape()["pts"] as Dictionary).get(p, 0))


func tree_spent() -> int:
	var n := 0
	for p: String in TREE_PATHS:
		n += tree_pts(p)
	return n


## 남은 패시브 점.
func tree_left() -> int:
	return maxi(tree_max() - tree_spent(), 0)


## 길에 점 n을 찍는다(남은 점·한 길 끝까지). 돌려주는 값 = 실제로 찍은 수.
func tree_add(p: String, n := 1) -> int:
	if not TREE_PATHS.has(p) or n <= 0:
		return 0
	var add := mini(n, mini(tree_left(), int(tree_cfg.get("path_cap", 40)) - tree_pts(p)))
	if add <= 0:
		return 0
	(_shape()["pts"] as Dictionary)[p] = tree_pts(p) + add
	_on_w = "?"
	return add


## 큰 칸 하나를 고른다(그 길 점수가 at에 닿아야). side = "a" 가 | "b" 나 | "" 비움.
func tree_pick(p: String, at: int, side: String) -> bool:
	if not TREE_PATHS.has(p) or not tree_steps().has(at) or not side in ["a", "b", ""] or tree_pts(p) < at:
		return false
	var pk: Dictionary = _shape()["pick"]
	if side == "":
		pk.erase("%s.%d" % [p, at])
	else:
		pk["%s.%d" % [p, at]] = side
	_on_w = "?"
	return true


## 이 자리에서 고른 쪽("a"|"b", 안 골랐거나 점이 모자라면 "").
func tree_side(p: String, at: int) -> String:
	if tree_pts(p) < at:
		return ""
	return str((_shape()["pick"] as Dictionary).get("%s.%d" % [p, at], ""))


## 쥔 무기의 나무를 모두 되돌림(야영지·마을에서 거저 — 자리는 창이 정함).
func tree_reset() -> void:
	tree[_cur_weapon()] = {"pts": {}, "pick": {}}
	_on_w = "?"


## 모양 저장 둘째 벌이 열렸나(레벨 passive.save2_lv — 시트 03 save2 75).
func tree_save2_open() -> bool:
	return level >= int(tree_cfg.get("save2_lv", 75))


## 쥔 무기의 지금 벌(0 | 1).
func tree_slot_now() -> int:
	return int(tree_slot.get(_cur_weapon(), 0))


## 쥔 무기의 두 벌을 맞바꿈(사냥용 ↔ 보스용 — 점수는 함께, 바꾸는 자리는 창이 정함: 야영지). 안 열렸으면 false.
## 바꾼 뒤 Player.tree_changed()를 부를 것(생명·룬빛 최대가 길 점수를 따름).
func tree_swap() -> bool:
	if not tree_save2_open():
		return false
	var k := _cur_weapon()
	var cur: Dictionary = _shape()
	var other: Dictionary = tree_alt.get(k, {"pts": {}, "pick": {}})
	tree[k] = other
	tree_alt[k] = cur
	tree_slot[k] = 1 - tree_slot_now()
	_on_w = "?"
	return true


## 켜진 큰 칸의 정의(꺼졌으면 {}). id = 시트 id(예 "str.burst1").
func tree_node(id: String) -> Dictionary:
	if _on_w != _cur_weapon():
		_tree_recount()
	return _on.get(id, {})


func tree_on(id: String) -> bool:
	return not tree_node(id).is_empty()


## 켜진 큰 칸 id 모두(창·시험).
func tree_nodes_on() -> Array:
	if _on_w != _cur_weapon():
		_tree_recount()
	return _on.keys()


func _tree_recount() -> void:
	_on_w = _cur_weapon()
	_on = {}
	var nodes: Dictionary = tree_cfg.get("nodes", {})
	for id: String in nodes:
		var nd: Dictionary = nodes[id]
		if tree_side(str(nd["path"]), int(nd["at"])) == str(nd["side"]):
			_on[id] = nd
	_on.merge(lantern.nodes_on(nodes), true)


## 켜진 칸을 다음에 다시 세게(등불이 부름).
func tree_dirty() -> void:
	_on_w = "?"


## 길이 주는 1점 몫의 합(키: dmg 힘 · crit agi · dash_cd 민첩 둘째 · area 지능 · rune 지능 둘째 · hp 체력).
func tree_stat(key: String) -> float:
	var t := 0.0
	var paths: Dictionary = tree_cfg.get("paths", {})
	for p: String in paths:
		var v: Variant = (paths[p] as Dictionary).get(key, null)
		if v != null:
			t += float(v) * float(tree_pts(p))
	return t


## 레벨이 내려갔거나 손댄 저장: 무기마다 받은 점보다 많이 찍은 것·한 길 끝을 넘은 것은 그 모양을 되돌림.
func _tree_fit() -> void:
	for set: Dictionary in [tree, tree_alt]:
		for k: String in set:
			if _tree_bad(set[k]):
				set[k] = {"pts": {}, "pick": {}}
	_on_w = "?"


func _tree_bad(sh: Dictionary) -> bool:
	var cap := int(tree_cfg.get("path_cap", 40))
	var n := 0
	for p: Variant in (sh["pts"] as Dictionary):
		var v := int(sh["pts"][p])
		n += v
		if not TREE_PATHS.has(str(p)) or v < 0 or v > cap:
			return true
	return n > tree_max()


func _load_shapes(src: Variant) -> Dictionary:
	var out := {}
	if not src is Dictionary:
		return out
	for k: Variant in src:
		var sh: Variant = src[k]
		if sh is Dictionary:
			out[str(k)] = {"pts": ((sh as Dictionary).get("pts", {}) as Dictionary).duplicate(), "pick": ((sh as Dictionary).get("pick", {}) as Dictionary).duplicate()}
	return out


## 봇·시험용: "str=29:aaba,int=4" → 길마다 점수와 고른 쪽(steps 차례, 빈 칸은 a). 남은 점을 넘으면 넘는 만큼 안 찍힘.
func tree_set_text(s: String) -> void:
	tree_reset()
	for part: String in s.split(",", false):
		var kv := part.split("=")
		if kv.size() != 2:
			continue
		var p := kv[0].strip_edges()
		var bits := kv[1].split(":")
		tree_add(p, int(bits[0]))
		var picks := bits[1] if bits.size() > 1 else ""
		var i := 0
		for at: Variant in tree_steps():
			if tree_pts(p) >= int(at):
				tree_pick(p, int(at), picks.substr(i, 1) if i < picks.length() else "a")
			i += 1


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
	out.append_array(lantern.stones(id))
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
func kill_shards(rank: String) -> float:   # 반올림은 World가 모아서(0044): 하나씩 반올림하면 보통 적의 1.2가 늘 1이 되어 탐욕의 맹세가 안 먹었다
	var n := float(cfg.get("shard_kill", 1))
	if rank == "named":
		n *= float(cfg.get("named_shards", 8.0))
	elif rank == "boss":
		n *= float(cfg.get("boss_shards", 30.0))
	return n * (1.0 + oath("shards"))


func bag_size() -> int:
	return int(cfg.get("bag_size", 40)) + perk_bag


func bag_add(item: Dictionary) -> bool:
	if bag.size() >= bag_size():
		return false
	bag.append(item)
	note_relic(item)
	return true


## 도감: 쓰러뜨린 적 하나를 적는다(World._on_kill).
func note_foe(kind: String, name: String, rank: String, nid := "") -> void:
	var big := rank == "named" or rank == "boss"
	var key := ("%s:%s" % [rank, name]) if big and name != "" else kind
	var row: Dictionary = foes.get(key, {"kind": kind, "name": name if big else "", "rank": rank if big else "normal", "n": 0, "nid": nid})
	row["n"] = int(row["n"]) + 1
	foes[key] = row


## 도감: 유물(고대 유물 등급)을 손에 넣으면 적는다.
func note_relic(item: Dictionary) -> void:
	var u: Dictionary = item.get("unique", {})
	if u.is_empty() or relics.has(str(u.get("id", ""))):
		return
	relics[str(u.get("id", ""))] = {"name": str(u.get("name", "")), "slot": str(u.get("slot", ""))}


## 짐 정리(12-22 짐 창): 잠근 것 먼저 → 부위(무기 → … → 반지) → 등급 높은 것 → 아이템 레벨 높은 것. 빈칸 없이 앞으로 모음.
func bag_sort() -> void:
	bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la := bool(a.get("locked", false))
		var lb := bool(b.get("locked", false))
		if la != lb:
			return la
		var sa := Gear.SLOTS.find(str(a.get("slot", "")))
		var sb := Gear.SLOTS.find(str(b.get("slot", "")))
		if sa != sb:
			return sa < sb
		if int(a.get("grade", 1)) != int(b.get("grade", 1)):
			return int(a.get("grade", 1)) > int(b.get("grade", 1))
		return int(a.get("ilvl", 1)) > int(b.get("ilvl", 1)))


## 짐 칸 i의 장비를 j 자리로 옮긴다(끌어 놓기). j가 짐 끝 너머면 맨 끝으로.
func bag_move(i: int, j: int) -> bool:
	if i < 0 or i >= bag.size() or i == j:
		return false
	var it: Dictionary = bag.pop_at(i)
	bag.insert(clampi(j, 0, bag.size()), it)
	return true


## 잠그기: 잠근 장비는 부수기·팔기·모으기에서 빠진다.
func bag_toggle_lock(i: int) -> void:
	if i >= 0 and i < bag.size():
		var it: Dictionary = bag[i]
		if bool(it.get("locked", false)):
			it.erase("locked")
		else:
			it["locked"] = true


## 여럿 부수기: 고른 짐 번호들(잠근 것은 건너뜀). 돌려줌 = 받은 재료 합.
func salvage_many(idx: Array) -> Dictionary:
	var order := idx.duplicate()
	order.sort()
	order.reverse()   # 뒤 번호부터 빼야 앞 번호가 안 밀림
	var got := {}
	for i: Variant in order:
		var n := int(i)
		if n < 0 or n >= bag.size() or bool((bag[n] as Dictionary).get("locked", false)):
			continue
		var m := salvage_mats(n)
		for k: String in m:
			got[k] = int(got.get(k, 0)) + int(m[k])
	return got


func bag_remove(i: int) -> Dictionary:
	if i < 0 or i >= bag.size():
		return {}
	return bag.pop_at(i)


# ------------------------------------------------------------------ 장비(장비 기준서 v1 · 성장 v2 6장)

## 낀 장비가 주는 능력치 합(이름은 Gear 첫머리). 기술 랭크는 gear("rank:skill_q").
func gear(stat: String) -> float:
	return float(_gear_sum.get(stat, 0.0))


## 숨등 심지(12-23 성훈 님 A안 — UI·UX 기획서 v2 「숨등 칸」): 장비 창 가운데 아래 칸 "lamp"에 낀 심지의 접사 합.
## 키(값은 바탕 값에 더하는 몫): sip 한 번 붓는 양 · burst 바로 낫는 몫 · wait 다시 붓기 초 · gain_k 처치 담김 배(+) ·
## trickle 1초에 저절로 · boon_t 직업 덤 초 · boon_rune 부을 때 룬빛 · boon_push 부을 때 둘레 적 밀침 세기 · boon_cleanse(아직 풀 것 없음) ·
## pour_hurt 붓는 동안 받는 피해 +(대신 낫는 양 +, 유물) · low_full 생명이 낮을 때만 붓고 한꺼번에 나음(유물). 규칙 = Player.pour.
func lamp_mods() -> Dictionary:
	return _lamp_sum


func lamp(stat: String) -> float:
	return float(_lamp_sum.get(stat, 0.0))


## 낀 보조가 지금 쥔 무기와 맞아 힘을 쓰나(쥔 무기 kits.<무기>.offhand와 같은 종류).
func offhand_on() -> bool:
	return equip.get("offhand") is Dictionary and offhand_kind != "" and str((equip["offhand"] as Dictionary).get("kind", "")) == offhand_kind


## 등불 룬 하나의 피해 배(장비 「폭발의 룬 피해」 …). id = 등불 룬 id.
func rune_dmg(id: String) -> float:
	return 1.0 + Gear.capped("rune_" + id, gear("rune_" + id))


func _recount_gear() -> void:
	_gear_sum = {}
	_lamp_sum = Gear.stats_of(equip["lamp"]) if equip.get("lamp") is Dictionary else {}
	for k: String in equip:
		if k == "lamp":
			continue
		if k == "offhand" and not offhand_on():
			continue   # 양손 무기를 쥐면 낀 보조는 잠김(능력치 안 셈, 12-23 장비 12칸)
		var st := Gear.stats_of(equip[k])
		for s: String in st:
			_gear_sum[s] = float(_gear_sum.get(s, 0.0)) + float(st[s])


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
	if str(it["slot"]) == "offhand" and (offhand_kind == "" or str(it.get("kind", "")) != offhand_kind):
		return false   # 보조 칸: 지금 무기가 받는 보조(방패·한손 도끼·석궁)만 — 양손 무기면 잠김
	return not (str(it["slot"]) in ["weapon", "offhand"]) or str(it.get("cls", class_id)) == class_id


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


## 아직 비어 있는 부위(낀 것도 없고, 짐·바닥에 낄 것도 없음) → 무게 배(gear.slot_empty_k). 반지는 두 칸을 다 채울 때까지.
func empty_slot_k(floor_items: Array = []) -> Dictionary:
	var k := float(gear_cfg.get("slot_empty_k", 1.0))
	var have := {}
	for key: String in equip:
		var s := Gear.slot_of_key(key)
		have[s] = int(have.get(s, 0)) + 1
	for it: Dictionary in bag + floor_items:
		if can_equip(it):
			var s := str(it.get("slot", ""))
			have[s] = int(have.get(s, 0)) + 1
	var out := {}
	for s: String in Gear.SLOTS:
		if int(have.get(s, 0)) < (2 if s == "ring" else 1):
			out[s] = k
	return out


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
	var got := salvage_mats(i)
	return -1 if got.is_empty() else int(got.get("light", 0))


## 부수기(g1.3.195): 짐 i를 재료로. 받은 재료 {light, dust, shard, core}({} = 없음).
func salvage_mats(i: int) -> Dictionary:
	if i < 0 or i >= bag.size() or bool((bag[i] as Dictionary).get("locked", false)):
		return {}   # 잠근 장비는 어느 길로도 부수지 않음(12-22 점검: 한 개 부수기는 잠금을 안 봤음)
	var it: Dictionary = bag.pop_at(i)
	var got := Gear.salvage_yield(gear_cfg, it)
	add_mats(got)
	return got


## 재료 n개 수(light = 빛 조각).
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
	return {"level": level, "xp": xp, "learned": learned.duplicate(), "skill_slots": skill_slots.duplicate(), "glyphs": glyphs.duplicate(),
		"runes": runes.duplicate(), "vessel": vessel.duplicate(), "codex": codex.duplicate(), "shards": shards,
		"offered": offered, "oaths": oaths.duplicate(), "bag": bag.duplicate(true), "flags": flags.duplicate(),
		"play_time": play_time, "evo": evo.duplicate(), "mods": mods.duplicate(true),
		"equip": equip.duplicate(true), "next_uid": next_uid, "mats": mats.duplicate(), "shop": shop.duplicate(true), "restocks": restocks,
		"chase": chase.duplicate(), "chase_got": chase_got.keys(), "path": path,
		"weapon": weapon, "weapon_slots": weapon_slots.duplicate(true), "weapon_path": weapon_path.duplicate(), "tree": tree.duplicate(true),
		"tree_alt": tree_alt.duplicate(true), "tree_slot": tree_slot.duplicate(), "foes": foes.duplicate(true), "relics": relics.duplicate(true),
		"lantern": lantern.to_dict()}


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
	foes = (d.get("foes", {}) as Dictionary).duplicate(true)
	relics = (d.get("relics", {}) as Dictionary).duplicate(true)
	bag = (d.get("bag", []) as Array).duplicate(true)
	flags = (d.get("flags", {}) as Dictionary).duplicate()
	play_time = maxf(float(d.get("play_time", 0.0)), 0.0)
	evo = {}
	for k: Variant in (d.get("evo", {}) as Dictionary):
		evo[str(k)] = str(d["evo"][k])
	path = str(d.get("path", ""))
	if path != "" and not (cfg.get("paths", {}) as Dictionary).has(path):
		path = ""
	weapon = str(d.get("weapon", ""))
	weapon_slots = (d.get("weapon_slots", {}) as Dictionary).duplicate(true)
	weapon_path = (d.get("weapon_path", {}) as Dictionary).duplicate()
	mods = (d.get("mods", {}) as Dictionary).duplicate(true)
	equip = {}
	var eq: Dictionary = d.get("equip", {})
	for k: Variant in eq:
		var it: Variant = eq[k]
		if str(k) in Gear.EQUIP_KEYS and it is Dictionary and Gear.slot_of_key(str(k)) == str((it as Dictionary).get("slot", "")):
			equip[str(k)] = (it as Dictionary).duplicate(true)
	next_uid = maxi(int(d.get("next_uid", 1)), 1)
	var md: Dictionary = d.get("mats", {})
	mats = {"dust": maxi(int(md.get("dust", 0)), 0)}
	# 장비 판 8(12-23): 옛 각인 파편·불씨·룬석·박힌 룬석은 룬 먼지로 돌려줌, 뺀 룬 줄·빛 색·홈은 고침
	var back := maxi(int(md.get("carve_shard", 0)), 0) * int(Gear.V8_DUST["carve_shard"]) + maxi(int(md.get("cinder", 0)), 0) * int(Gear.V8_DUST["cinder"])
	var sd: Dictionary = d.get("stones", {})
	for k: Variant in sd:
		back += maxi(int(sd[k]), 0) * int(Gear.V8_DUST["stone"]) * maxi(int(str(k).get_slice(":", 1)), 1)
	restocks = maxi(int(d.get("restocks", 0)), 0)
	chase = (d.get("chase", {}) as Dictionary).duplicate()
	chase_got = {}
	for k: Variant in (d.get("chase_got", []) as Array):
		chase_got[str(k)] = true
	var shd: Dictionary = d.get("shop", {})
	shop = {"gen": int(shd.get("gen", -1)), "gear": (shd.get("gear", []) as Array).duplicate(true), "buyback": (shd.get("buyback", []) as Array).duplicate(true),
		"bought": (shd.get("bought", {}) as Dictionary).duplicate()}
	for k: String in equip:
		back += Gear.migrate_v8(gear_cfg, equip[k])
	for it: Variant in bag:
		if it is Dictionary:
			back += Gear.migrate_v8(gear_cfg, it)
	for it: Variant in (shop["gear"] as Array):
		if it is Dictionary:
			Gear.migrate_v8(gear_cfg, it)
	for b2: Variant in (shop["buyback"] as Array):
		if b2 is Dictionary and (b2 as Dictionary).get("item") is Dictionary:
			Gear.migrate_v8(gear_cfg, b2["item"])
	mats["dust"] = int(mats["dust"]) + back
	_recount_gear()
	_fit_vessel()
	tree = _load_shapes(d.get("tree", {}))
	tree_alt = _load_shapes(d.get("tree_alt", {}))
	tree_slot = {}
	var ts: Variant = d.get("tree_slot", {})
	if ts is Dictionary:
		for k: Variant in ts:
			tree_slot[str(k)] = clampi(int(ts[k]), 0, 1)
	_tree_fit()
	lantern.load_dict(d.get("lantern", {}), glyphs)
	while spent() > train_max() and not learned.is_empty():   # 손댄 저장 파일: 점보다 많이 쓴 것은 되돌림
		learned.clear()
	_grant_free_art()


## 초반에 받는 피해 배: early_hurt_from 레벨까지 early_hurt배 → early_hurt_until 레벨에 1배(고르게).
## 성훈 님 12-22 15:37 「시작하자마자 나가서 뒤지면 말이 되냐」 — 낮은 레벨에서는 가만히 서 있어야 죽고,
## 때리거나 움직이면 안 죽는다. 적 레벨이 아니라 내 레벨을 보므로 높은 적·네임드를 만나도 지켜 준다.
func early_hurt_k() -> float:
	var to := float(cfg.get("early_hurt_until", 1))
	var from := float(cfg.get("early_hurt_from", 1))
	if to <= 1.0 or float(level) >= to:
		return 1.0
	return lerpf(float(cfg.get("early_hurt", 1.0)), 1.0, clampf((float(level) - from) / maxf(to - from, 1.0), 0.0, 1.0))
