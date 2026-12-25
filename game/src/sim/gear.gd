class_name Gear
extends RefCounted
## 장비(성장 설계 v2 6장 · knowledge/claude/장비-파밍-등급-기준서-v1.md): 등급 = 깃든 룬 문자의 온전함.
## 장비 하나 = Dictionary(저장 파일에 그대로 들어감):
##   {uid, slot(weapon|helm|armor|gloves|boots|amulet|ring), kind(무기 종류 또는 slot), cls(무기면 직업),
##    grade 1~4(빈 것·룬 스민·각인된·고대 유물), ilvl, name, base: {능력치: 값}, lines: [{rune, stat, tier, val, skill?}],
##    unique?: {id, text, mods: [{skill, path, add}]}}
## 능력치 이름(Growth.gear가 모아 Player·World가 읽음):
##   wdmg 무기 피해 % · dmg 모든 피해 % · atk 평타 % · skill 스킬 % · vessel 그릇 룬 % · hp 생명 + · hp_pct 생명 % ·
##   guard 받는 피해 −% · regen 초당 생명 · rune 룬빛 최대 + · rune_regen 룬빛 회복 % · crit 치명 확률 · crit_mul 치명 피해 ·
##   speed 이동 % · cd 재사용 대기 −% · kill_hp 처치 때 생명 · rank(skill) 기술 랭크 +1.
## 규칙만 — 그리기·입력은 모른다. 난수는 World가 넘긴 Rng(같은 시드 = 같은 떨굼).

## 부위(12-23 성훈 님 장비 12칸: 무기·보조 + 투구·견갑·상의·장갑·하의·장화 + 목걸이·허리띠·반지 둘, 귀걸이 없음).
## 보조(offhand) = 한손 무기 쪽 손(방패·손도끼·손석궁 — 무기 kits.<무기>.offhand). 양손 무기를 쥐면 낀 채로 잠김(능력치 안 셈).
const SLOTS := ["weapon", "offhand", "helm", "shoulder", "armor", "gloves", "pants", "boots", "amulet", "belt", "ring"]
## 장착 칸 12(반지 둘). 칸 이름 → 받는 부위
const EQUIP_KEYS := ["weapon", "offhand", "helm", "shoulder", "armor", "gloves", "pants", "boots", "amulet", "belt", "ring1", "ring2"]
## 룬 줄 세기(배) — 시트 04 장비_부위 O열 line_k(12칸이 되어 칸이 늘어난 만큼 새 칸의 줄을 약하게: 합이 옛 8칸과 비슷하게).
## 값은 굴릴 때가 아니라 능력치를 셀 때·글로 보일 때 곱한다(stats_of·line_shown) — 다시 새기기·깨우기·빛 붓기가 모두 같은 원래 값을 다룸.
const LINE_K := {"offhand": 0.36, "shoulder": 0.5, "pants": 0.5, "belt": 0.5}
const LINE_K_SHIELD := 0.45

## 장비 옵션 판 10(balance gear.opt10, 12-24): 켜져 있으면 새 옵션·방어력·부위 배수를 쓴다. Growth가 만들어질 때 넣는다.
## off면 {} — 옛 규칙 그대로(새 옵션은 안 나오고, 이미 가진 장비의 줄은 그대로 남는다).
static var opt10 := {}
## 지금 주인공이 얻은 등불 룬 id. 룬 피해 옵션은 얻은 룬만 나온다(못 쓰는 옵션이 붙지 않게).
static var owned_runes: Array = []


## 켜져 있으면 판 10의 옵션 줄·점수 무게·바탕 값을 gear 칸에 덮는다(GameData가 읽을 때 한 번). 옛 값은 balance에 그대로 남아
## opt10.on을 false로 바꾸면 옛 규칙으로 돌아간다. 줄 id가 같아 옛 저장의 장비도 그대로 읽힌다.
static func overlay(cfg: Dictionary) -> void:
	use_opt10(cfg)
	var o := opt10
	if o.is_empty():
		return
	(cfg["lines"] as Dictionary).merge(o.get("lines", {}) as Dictionary, true)
	(cfg["score_w"] as Dictionary).merge(o.get("score_w", {}) as Dictionary, true)
	var base: Dictionary = o.get("base", {})
	for slot: String in base:
		for f: Dictionary in (cfg.get("families", {}) as Dictionary).get(slot, []):
			if (base[slot] as Dictionary).has(str(f.get("id", ""))):
				f["stats"] = base[slot][str(f["id"])]


static func use_opt10(cfg: Dictionary) -> void:
	var o: Dictionary = cfg.get("opt10", {})
	opt10 = o if bool(o.get("on", false)) else {}


## 장비·등불·맹세를 더한 값의 상한(balance gear.opt10.caps). 꺼져 있거나 없으면 v 그대로.
static func capped(stat: String, v: float) -> float:
	var c: Dictionary = opt10.get("caps", {})
	return minf(v, float(c[stat])) if c.has(stat) else v


## 보이는 바탕 수치: 갑옷 바탕의 생명력 %를 생명력과 방어력으로 나눈다. 저장된 값(it.base)은 안 건드려
## 옛 저장·빛 붓기와 그대로 맞고, 스위치를 끄면 옛 값으로 돌아간다.
static func base_of(it: Dictionary) -> Dictionary:
	var out: Dictionary = (it.get("base", {}) as Dictionary).duplicate()
	if opt10.is_empty() or not out.has("hp_pct"):
		return out
	var raw := float(out["hp_pct"])
	out["hp_pct"] = raw * float(opt10.get("hp_k", 1.0))
	out["armor"] = float(out.get("armor", 0.0)) + raw * float(opt10.get("armor_k", 0.0))
	return out
const GRADE_NAMES := ["", "빈 것", "룬 스민", "각인된", "고대 유물", "왕국 세트"]
const TIER_NAMES := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]   ## 노토 산스에 로마 숫자 글자(Ⅰ U+2160)가 없어 라틴 글자로


static func slot_of_key(key: String) -> String:
	return "ring" if key.begins_with("ring") else key


## 등급 색(바닥 빛기둥·칸 테·이름).
static func grade_color(grade: int) -> Color:
	match grade:
		2:
			return Color(0.62, 0.8, 1.0)
		3:
			return Color(1.0, 0.8, 0.35)
		4:
			return Color(1.0, 0.5, 0.18)
		5:
			return Color(0.5, 1.0, 0.55)
	return Color(0.62, 0.6, 0.56)


## 이 아이템 레벨에서 열린 가장 높은 룬 줄 단계(tier_lv = 단계가 열리는 레벨들).
static func top_tier(cfg: Dictionary, ilvl: int) -> int:
	var gates: Array = cfg.get("tier_lv", [1])
	var top := 1
	for i in gates.size():
		if ilvl >= int(gates[i]):
			top = i + 1
	return top


## 룬 줄의 단계: 열린 단계 중 하나를 무게로 굴림. tier_w = 가장 높은 단계부터 아래로의 무게(높을수록 드묾),
## 무게가 끝난 아래 단계는 안 나온다(깊은 곳에서 첫 단계가 나오지 않게).
static func roll_tier(cfg: Dictionary, ilvl: int, rng: Rng) -> int:
	var top := top_tier(cfg, ilvl)
	var w: Array = cfg.get("tier_w", [1])
	var tot := 0.0
	for x: Variant in w:
		tot += float(x)
	var r := rng.roll() * tot
	for i in w.size():
		r -= float(w[i])
		if r <= 0.0:
			return maxi(top - i, 1)
	return maxi(top - w.size() + 1, 1)


## 이 줄이 오를 수 있는 끝 단계.
static func max_tier(cfg: Dictionary, rid: String) -> int:
	return (((cfg.get("lines", {}) as Dictionary).get(rid, {}) as Dictionary).get("tiers", [[1, 1]]) as Array).size()


## 이 무기 종류(kind)에서 줄이 나올 무게: lines.w_by[kind]가 있으면 그것, 없으면 lines.w(없으면 100).
static func line_w(cfg: Dictionary, rid: String, kind := "") -> float:
	var ld: Dictionary = cfg["lines"][rid]
	return float((ld.get("w_by", {}) as Dictionary).get(kind, ld.get("w", 100.0)))


## 이미 붙은 옵션(have = 줄 id들)과 같은 옵션·같은 묶음(룬 · 조건부 · 무기 · 직업)을 뺀 후보. 한 장비에 묶음마다 하나씩만 붙는다(판 10).
static func pool_left(cfg: Dictionary, pool: Array, have: Array) -> Array:
	var lines: Dictionary = cfg["lines"]
	var taken := {}
	for rid: Variant in have:
		var b := str((lines.get(rid, {}) as Dictionary).get("bundle", ""))
		if b != "" and not opt10.is_empty():
			taken[b] = true
	return pool.filter(func(x: Variant) -> bool: return not have.has(x) and not taken.has(str((lines[x] as Dictionary).get("bundle", ""))))


## 줄 하나 고르기: 줄마다 나올 무게(lines.w, 없으면 100)로.
static func pick_line(cfg: Dictionary, pool: Array, rng: Rng, kind := "") -> String:
	var tot := 0.0
	var ws: Array[float] = []
	var lines: Dictionary = cfg["lines"]
	var n_rune := pool.filter(func(x: Variant) -> bool: return (lines[x] as Dictionary).has("rune")).size()
	for rid: Variant in pool:   # 룬 피해 옵션은 얻은 룬이 몇이든 한 옵션 몫만 나온다
		ws.append(line_w(cfg, str(rid), kind) / (float(n_rune) if (lines[rid] as Dictionary).has("rune") else 1.0))
		tot += ws[-1]
	var r := rng.roll() * tot
	for i in pool.size():
		var rid: Variant = pool[i]
		r -= ws[i]
		if r <= 0.0:
			return str(rid)
	return str(pool[pool.size() - 1])


## 이 칸에 붙을 수 있는 룬 줄(balance gear.lines 중 slots에 이 칸이 있는 것).
static func line_pool(cfg: Dictionary, slot: String, ilvl: int, kind := "") -> Array:
	var out: Array = []
	var lines: Dictionary = cfg.get("lines", {})
	for rid: String in lines:
		if rid.begins_with("_"):
			continue
		var ld: Dictionary = lines[rid]
		if ld.has("kinds") and not (ld["kinds"] as Array).has(kind):
			continue   # 무기 전용 줄: 그 무기 종류에만 붙음
		if bool(ld.get("v10", false)) and opt10.is_empty():
			continue
		if ld.has("rune") and not owned_runes.has(str(ld["rune"])):
			continue   # 룬 피해 옵션: 얻은 룬만
		if (ld.get("slots", []) as Array).has("shield" if slot == "offhand" and kind == "shield" else slot) and ilvl >= int(ld.get("min_lv", 1)):
			out.append(rid)
	return out


static func roll_line(cfg: Dictionary, rid: String, ilvl: int, rng: Rng, skill_keys: Array) -> Dictionary:
	var ld: Dictionary = cfg["lines"][rid]
	var tier := roll_tier(cfg, ilvl, rng)
	var rng_v: Array = (ld.get("tiers", [[1, 1]]) as Array)[mini(tier - 1, (ld["tiers"] as Array).size() - 1)]
	var lo := float(rng_v[0])
	var hi := float(rng_v[1])
	var v := lo + (hi - lo) * rng.roll()
	var step := float(ld.get("step", 0.01))
	v = roundf(v / step) * step
	var out := {"rune": rid, "stat": str(ld["stat"]), "tier": tier, "val": v}
	if str(ld["stat"]) == "rank" and not skill_keys.is_empty():
		out["skill"] = str(skill_keys[rng.range_i(0, skill_keys.size() - 1)])
		out["val"] = 1.0
	return out


## 바탕 수치(부위·아이템 레벨). 무기 = 무기 피해 %, 방어구 = 생명 % 등(balance gear.bases).
static func roll_base(cfg: Dictionary, slot: String, ilvl: int, rng: Rng, kind := "", fam := "") -> Dictionary:
	var out := {}
	var b: Dictionary = (cfg.get("bases", {}) as Dictionary).get(slot, {})
	var stats: Dictionary = b.get("stats", {})
	var f := family(cfg, kind, fam) if fam != "" else {}
	if not f.is_empty():
		stats = f.get("stats", stats)
	for stat: String in stats:
		var s: Array = stats[stat]   # [바탕, 레벨당]
		var v := (float(s[0]) + float(s[1]) * float(ilvl)) * (0.9 + 0.2 * rng.roll())
		out[stat] = snappedf(v, 0.001)
	return out


## 바탕 계열(g1.3.221, balance gear.families): 부위·무기 종류마다 셋(성채·바람길·룬 공학 …) — 이름과 고정 줄이 다르다.
## fid = ""이면 목록 전체에서 첫째를 돌려줌(있는지만 볼 때). 없으면 {}.
static func family(cfg: Dictionary, kind: String, fid: String) -> Dictionary:
	var fl: Array = (cfg.get("families", {}) as Dictionary).get(kind, [])
	for f: Dictionary in fl:
		if fid == "" or str(f["id"]) == fid:
			return f
	return {}


## 계열 굴림(무게 w). 계열 표가 없으면 "".
static func roll_family(cfg: Dictionary, kind: String, rng: Rng) -> String:
	var fl: Array = (cfg.get("families", {}) as Dictionary).get(kind, [])
	if fl.is_empty():
		return ""
	var tot := 0.0
	for f: Dictionary in fl:
		tot += float(f.get("w", 1.0))
	var r := rng.roll() * tot
	for f: Dictionary in fl:
		r -= float(f.get("w", 1.0))
		if r <= 0.0:
			return str(f["id"])
	return str(fl[fl.size() - 1]["id"])


## 바탕 이름(부위·무기 종류·아이템 레벨 띠 — 중세 무구가 아니라 쓰임·출처로, 기준서 0줄). fam이 있으면 그 계열의 띠 이름.
static func base_name(cfg: Dictionary, kind: String, ilvl: int, fam := "") -> String:
	var names: Array = (cfg.get("names", {}) as Dictionary).get(kind, [kind])
	if fam != "":
		var f := family(cfg, kind, fam)
		if not f.is_empty():
			names = f.get("names", names)
	var bands: Array = cfg.get("name_bands", [12, 30])
	var i := 0
	for lv: Variant in bands:
		if ilvl >= int(lv):
			i += 1
	return str(names[mini(i, names.size() - 1)])


## 이 깊이(아이템 레벨)의 등급 무게(시트 04 파밍_단계): grade_w_by에서 넘은 줄 가운데 마지막, 없으면 grade_w.
## 보통·정예가 바닥 등급 없이 떨구는 것과 네임드에 쓴다(0044: 전엔 네임드가 어디서나 grade_w라 깊은 곳에서 보통 적보다 초라했다). 보스는 바닥 등급이 각인된 이상이고, 상점·봉인된 장비·그릇은 값이 grade_w에 맞춰져 있음.
static func grade_weights(cfg: Dictionary, ilvl: int) -> Array:
	var out: Array = cfg.get("grade_w", [55, 33, 11, 1])
	for b: Dictionary in cfg.get("grade_w_by", []):
		if ilvl >= int(b["lv"]):
			out = b["w"]
	return out


## 등급 굴림(무게표). rank가 named·boss면 빈 것을 빼고, 고대 유물은 아이템 레벨 문턱 위에서만.
static func roll_grade(cfg: Dictionary, ilvl: int, rank: String, rng: Rng, min_grade := 1, max_grade := 4) -> int:
	var w: Array = (grade_weights(cfg, ilvl) if rank == "named" or (min_grade <= 1 and rank in ["normal", "elite"])
		else cfg.get("grade_w", [55, 33, 11, 1]) as Array).duplicate()
	if rank == "named" or rank == "boss":
		w[0] = 0.0
		w[3] = 0.0   # 유물은 노리는 표(Loot.chase_drop)가 따로 준다
	if ilvl < int(cfg.get("unique_lv", 15)):
		w[3] = 0.0
	for g in range(min_grade - 1):
		w[g] = 0.0
	for g in range(max_grade, w.size()):
		w[g] = 0.0
	var tot := 0.0
	for x: Variant in w:
		tot += float(x)
	if tot <= 0.0:
		return clampi(min_grade, 1, 4)
	var r := rng.roll() * tot
	for i in w.size():
		r -= float(w[i])
		if r <= 0.0:
			return i + 1
	return w.size()


## 장비 하나 만들기. cls = 무기가 맞을 직업(내 직업 80%), slot = ""이면 굴림(slot_k = 부위 → 무게에 곱할 배, 빈 칸 먼저).
static func roll_item(cfg: Dictionary, ilvl: int, rank: String, rng: Rng, my_cls: String, classes: Dictionary,
		uid: int, min_grade := 1, slot := "", max_grade := 4, slot_k := {}, held := "") -> Dictionary:
	var grade := roll_grade(cfg, ilvl, rank, rng, min_grade, max_grade)
	if grade == 4:
		var u0 := pick_unique(cfg, my_cls, slot, rng, ilvl)
		if not u0.is_empty():
			return make_unique(cfg, u0, ilvl, rng, my_cls, classes, uid)
		grade = 3
	var cls := my_cls
	if slot == "":
		var sw: Dictionary = cfg.get("slot_w", {})
		var tot := 0.0
		var any_off := not offhand_kinds(classes, my_cls).is_empty()
		for s: String in SLOTS:
			if s == "offhand" and not any_off:
				continue   # 보조를 쥘 무기가 없는 직업: 보조는 안 떨어짐
			tot += float(sw.get(s, 1.0)) * float(slot_k.get(s, 1.0))
		var r := rng.roll() * tot
		slot = "ring"
		for s: String in SLOTS:
			if s == "offhand" and not any_off:
				continue
			r -= float(sw.get(s, 1.0)) * float(slot_k.get(s, 1.0))
			if r <= 0.0:
				slot = s
				break
	if slot == "weapon" and rng.roll() > float(cfg.get("own_weapon", 0.8)):
		var others: Array = classes.keys().filter(func(c: Variant) -> bool: return str(c) != my_cls and classes[c] is Dictionary)
		if not others.is_empty():
			cls = str(others[rng.range_i(0, others.size() - 1)])
	if slot == "offhand" and offhand_kinds(classes, cls, true).is_empty():
		slot = "weapon"   # 보조를 쥘 무기가 없는 직업(정한 부위로 굴릴 때): 무기로
	var kind := slot
	if slot == "weapon":
		kind = roll_weapon_kind(cfg, classes, cls, held if cls == my_cls else "", rng)
	elif slot == "offhand":
		var ok := offhand_kinds(classes, cls)
		if ok.is_empty():
			ok = offhand_kinds(classes, cls, true)
		kind = str(ok[rng.range_i(0, ok.size() - 1)])
	var fam := roll_family(cfg, kind, rng)
	var it := {"uid": uid, "slot": slot, "kind": kind, "cls": cls if slot in ["weapon", "offhand"] else "", "grade": grade, "ilvl": ilvl,
		"base": roll_base(cfg, slot, ilvl, rng, kind, fam), "lines": []}
	if fam != "":
		it["fam"] = fam
	var skill_keys: Array = []
	var cs: Dictionary = (classes.get(cls, {}) as Dictionary).get("skills", {})
	for k: String in ["skill_q", "skill_w", "skill_e", "skill_r", "ult"]:
		if cs.has(k) or cls == "berserker":
			skill_keys.append(k)
	# 룬 줄 수: 빈 것 0 · 룬 스민 1~2 · 각인된 3~4 · 고대 유물 3(+고유)
	var n := 0
	match grade:
		2:
			n = 1 + rng.range_i(0, 2 - 1)
		3:
			n = 3 + rng.range_i(0, 2 - 1)
		4:
			n = 3
	var pool := line_pool(cfg, slot, ilvl, kind)
	for i in n:
		if pool.is_empty():
			break
		var rid := pick_line(cfg, pool, rng, kind)
		pool = pool_left(cfg, pool, [rid])
		(it["lines"] as Array).append(roll_line(cfg, rid, ilvl, rng, skill_keys))
	it["base_name"] = base_name(cfg, str(it["kind"]), ilvl, str(it.get("fam", "")))
	if int(it["grade"]) == 3:
		it["title"] = roll_title(cfg, str(it["slot"]), rng)
	it["name"] = make_name(cfg, it)
	return it


## 각인된 장비의 이름(POE2·디아블로4 희귀 장비처럼 두 말 이름 + 아래 줄에 바탕 이름): 「첫말의 끝말」.
## 첫말 = 새긴 이가 품은 것(잿불·봉인·꺼진 별 …), 끝말 = 부위가 하는 일(무기 송곳니 · 투구 눈 …). 표 = balance gear.titles.
static func roll_title(cfg: Dictionary, slot: String, rng: Rng) -> String:
	var t: Dictionary = cfg.get("titles", {})
	var first: Array = t.get("first", [])
	var second: Array = (t.get("second", {}) as Dictionary).get(slot, [])
	if first.is_empty() or second.is_empty():
		return ""
	return "%s의 %s" % [first[rng.range_i(0, first.size() - 1)], second[rng.range_i(0, second.size() - 1)]]


## 고대 유물 고유 룬(g1.3.222): 이 직업 것 + 모든 직업 것(any) 가운데 아이템 레벨 바닥(lv)을 넘은 하나. slot을 주면 그 부위만(없으면 아무 부위).
static func pick_unique(cfg: Dictionary, cls: String, slot := "", rng: Rng = null, ilvl := 999) -> Dictionary:
	var pool := unique_pool(cfg, cls, ilvl)
	if slot != "":
		var same := pool.filter(func(u: Dictionary) -> bool: return str(u["slot"]) == slot)
		if not same.is_empty():
			pool = same
	if pool.is_empty() or rng == null:
		return {}
	return (pool[rng.range_i(0, pool.size() - 1)] as Dictionary).duplicate(true)


## 이 직업이 얻을 수 있는 고유 룬 목록(직업 것 + any, 아이템 레벨 바닥 안).
static func unique_pool(cfg: Dictionary, cls: String, ilvl := 999) -> Array:
	var us: Dictionary = cfg.get("uniques", {})
	var out: Array = []
	for group: String in [cls, "any"]:
		for u: Variant in (us.get(group, []) as Array):
			if u is Dictionary and int((u as Dictionary).get("lv", 1)) <= ilvl and slot_ready(str((u as Dictionary).get("slot", ""))):
				out.append(u)
	return out


## 이 부위 칸이 게임에 있나(어깨·바지·허리띠 유물은 장비 12칸이 들어오기 전엔 안 떨어짐).
static func slot_ready(slot: String) -> bool:
	return SLOTS.has(slot)


## 고유 룬 id로 찾기({} = 없음). 돌려주는 것은 표의 원본(고치지 말 것).
static func unique_def(cfg: Dictionary, uid_s: String) -> Dictionary:
	var us: Dictionary = cfg.get("uniques", {})
	for group: String in us:
		if group.begins_with("_"):
			continue
		for u: Variant in (us[group] as Array):
			if u is Dictionary and str((u as Dictionary)["id"]) == uid_s:
				return u
	return {}


## 고유 룬이 속한 직업("" = 모든 직업).
static func unique_cls(cfg: Dictionary, uid_s: String) -> String:
	var us: Dictionary = cfg.get("uniques", {})
	for group: String in us:
		if group.begins_with("_") or group == "any":
			continue
		for u: Variant in (us[group] as Array):
			if u is Dictionary and str((u as Dictionary)["id"]) == uid_s:
				return group
	return ""


## 고대 유물 하나 짓기: 고유 룬의 부위 · 그 부위 바탕 계열 굴림 · 고정 룬 줄(fixed) + 무작위 한 줄 = 셋.
static func make_unique(cfg: Dictionary, u: Dictionary, ilvl: int, rng: Rng, my_cls: String, classes: Dictionary, uid: int) -> Dictionary:
	var slot := str(u["slot"])
	var ucls := unique_cls(cfg, str(u["id"]))
	var cls := ucls if ucls != "" else my_cls
	if slot == "offhand" and offhand_kinds(classes, cls, true).is_empty():
		slot = "weapon"   # 보조를 쥘 무기가 없는 직업(정한 부위로 굴릴 때): 무기로
	var kind := slot
	if slot == "weapon":
		kind = str((classes.get(cls, {}) as Dictionary).get("weapon", "greatsword"))
	elif slot == "offhand":
		var ok := offhand_kinds(classes, cls)
		if ok.is_empty():
			ok = offhand_kinds(classes, cls, true)
		kind = str(ok[rng.range_i(0, ok.size() - 1)])
	var fam := roll_family(cfg, kind, rng)
	var it := {"uid": uid, "slot": slot, "kind": kind, "cls": cls if slot in ["weapon", "offhand"] else "", "grade": 4, "ilvl": ilvl,
		"base": roll_base(cfg, slot, ilvl, rng, kind, fam), "lines": [], "unique": u.duplicate(true)}
	if fam != "":
		it["fam"] = fam
	var lines: Dictionary = cfg.get("lines", {})
	var taken := {}
	for rid: Variant in (u.get("fixed", []) as Array):
		if lines.has(str(rid)):
			var fl := roll_line(cfg, str(rid), ilvl, rng, [])
			if bool(u.get("fixed_top", false)):   # 두 이름의 반지(판 8): 고정 줄은 늘 가장 높은 단계의 가장 큰 값
				var tiers: Array = (lines[str(rid)] as Dictionary).get("tiers", [[1, 1]])
				var tt := mini(top_tier(cfg, ilvl), tiers.size())   # 이 레벨에서 열린 끝 단계
				fl["tier"] = tt
				fl["val"] = float((tiers[tt - 1] as Array)[1])
			(it["lines"] as Array).append(fl)
			taken[str(rid)] = true
	var pool := pool_left(cfg, line_pool(cfg, slot, ilvl, kind), taken.keys())
	while (it["lines"] as Array).size() < 3 and not pool.is_empty():
		var rid := pick_line(cfg, pool, rng, kind)
		pool = pool_left(cfg, pool, [rid])
		(it["lines"] as Array).append(roll_line(cfg, rid, ilvl, rng, []))
	it["base_name"] = base_name(cfg, kind, ilvl, fam)
	it["name"] = str(u["name"])
	return it


static func make_name(cfg: Dictionary, it: Dictionary) -> String:
	if it.has("unique"):
		return str(it["unique"]["name"])
	if str(it.get("title", "")) != "":
		return str(it["title"])
	return str(it.get("base_name", base_name(cfg, str(it["kind"]), int(it["ilvl"]), str(it.get("fam", "")))))


## 장비 하나가 주는 능력치 합(바탕 + 룬 줄). rank 줄은 따로(rank:skill_q).
static func stats_of(it: Dictionary) -> Dictionary:
	var out := base_of(it)
	for l: Dictionary in it.get("lines", []):
		var key := str(l["stat"])
		if key == "rank":
			key = "rank:" + str(l.get("skill", ""))
			out[key] = float(out.get(key, 0.0)) + float(l["val"])
			continue
		out[key] = float(out.get(key, 0.0)) + float(l["val"]) * line_k(it, key)
	return out


## 이 장비 룬 줄의 세기 배(LINE_K). 방패는 보조 중에서도 따로.
static func line_k(it: Dictionary, stat := "") -> float:
	var sl := str(it.get("slot", ""))
	var by: Dictionary = (opt10.get("slot_k", {}) as Dictionary).get(stat, {})   # 옵션마다 정한 부위 배수(판 10)
	var sk := "shield" if sl == "offhand" and str(it.get("kind", "")) == "shield" else sl
	if by.has(sk):
		return float(by[sk])
	if sl == "offhand" and str(it.get("kind", "")) == "shield":
		return LINE_K_SHIELD
	return float(LINE_K.get(sl, 1.0))


## 보이는 줄(세기 배를 곱한 값) — 풍선·작업대 글에 씀.
static func line_shown(it: Dictionary, l: Dictionary) -> Dictionary:
	var k := line_k(it, str(l.get("stat", "")))
	if k == 1.0 or str(l.get("stat", "")) == "rank":
		return l
	var c := l.duplicate()
	c["val"] = float(l["val"]) * k
	return c


## 빛 조각으로 부술 때 받는 수(등급별).
static func salvage_value(cfg: Dictionary, it: Dictionary) -> int:
	var v: Array = cfg.get("salvage", [1, 3, 8, 25, 40])
	return int(v[clampi(int(it.get("grade", 1)) - 1, 0, v.size() - 1)])


## 장비 비교 점수(봇·「약한 반지 칸」 고르기·바닥 이름표 ▲): 능력치마다 무게를 곱해 더함.
static func score(cfg: Dictionary, it: Dictionary) -> float:
	if it.is_empty():
		return 0.0
	var w: Dictionary = cfg.get("score_w", {})
	var s := 0.0
	for k: String in stats_of(it):
		var base_k := k.get_slice(":", 0)
		s += float(stats_of(it)[k]) * float(w.get(base_k, 1.0))
	if it.has("unique"):
		s += float(w.get("unique", 0.5))
	return s


## 기술 id(시트 기술 id): 정의에 id가 있으면 그것, 없으면 룬 이름으로(지금 판의 Q~F 다섯 — 직업 스킬 가지가 들어오면 정의마다 id).
const RUNE_IDS := {"회리": "hoeri", "가름": "gareum", "잣": "jat", "살별": "salbyeol", "사름": "sareum",
	"빗살": "bitsal", "홰": "hwae", "맞바람": "matbaram", "살": "sal", "갓밝이": "gatbalgi",
	"된서리": "doenseori", "잉걸": "ingeol", "초롱": "chorong", "댕김": "daenggim", "해넘이": "haeneomi"}


static func skill_id(def: Dictionary) -> String:
	if def.has("id"):
		return str(def["id"])
	return str(RUNE_IDS.get(str(def.get("rune", "")), ""))


## 이 고치기가 칸 key의 기술(정의 def)에 닿나 — skill이 칸 이름(skill_q 옛 표)이거나 기술 id.
static func mod_hits(m: Dictionary, key: String, def: Dictionary) -> bool:
	var s := str(m.get("skill", ""))
	return s != "" and (s == key or s == skill_id(def))


## 고유 룬 고치기를 기술 정의에 얹는다(깊은 복사본을 돌려줌). path = "time" · "strikes.0.count" 같은 점 경로.
## add = 더함 · mul = 곱함 · set = 있는 값을 바꿈(부채꼴 각도·발 수) · put = 없어도 넣음(then·follow·explode_r 같은 새 판정 성질) ·
## append = 배열 끝에 더함(판정 하나 더). 모양을 바꾸는 고유 룬(g1.3.222)은 set·put·append를 쓴다.
static func apply_mods(def: Dictionary, mods: Array) -> Dictionary:
	if mods.is_empty():
		return def
	var d := def.duplicate(true)
	for m: Dictionary in mods:
		var parts := str(m["path"]).split(".")
		var node: Variant = d
		for i in parts.size() - 1:
			var p := parts[i]
			if node is Array:
				var idx := int(p)
				if idx >= (node as Array).size():
					node = null
					break
				node = (node as Array)[idx]
			elif node is Dictionary and (node as Dictionary).has(p):
				node = (node as Dictionary)[p]
			else:
				node = null
				break
		if node == null:
			continue
		var last := parts[parts.size() - 1]
		if node is Array:
			var idx := int(last)
			if idx < (node as Array).size():
				node = (node as Array)[idx]
				last = ""
			else:
				continue
		if m.has("append"):
			var arr: Variant = node if last == "" else (node as Dictionary).get(last)
			if arr is Array:
				var v: Variant = m["append"]
				(arr as Array).append(_relic_strike(v) if v is Dictionary else (v.duplicate(true) if v is Array else v))
			continue
		if not node is Dictionary:
			continue
		var nd := node as Dictionary
		if m.has("put"):
			var v: Variant = m["put"]
			if last == "then" and v is Dictionary:
				nd[last] = _relic_strike(v)
			else:
				nd[last] = v.duplicate(true) if v is Dictionary or v is Array else v
		elif not nd.has(last):
			continue
		elif m.has("set"):
			nd[last] = m["set"]
		elif m.has("mul"):
			nd[last] = float(nd[last]) * float(m["mul"])
		elif m.has("add"):
			nd[last] = float(nd[last]) + float(m["add"])
	return d


## 고유 룬이 덧붙인 판정(append · then)에 uniq 표시(이어지는 then까지). 「마지막 판정」은 원래 판정이 그대로 갖는다(World._then_own, g1.3.380).
static func _relic_strike(v: Dictionary) -> Dictionary:
	var d := v.duplicate(true)
	var q: Variant = d
	while q is Dictionary:
		(q as Dictionary)["uniq"] = true
		q = (q as Dictionary).get("then")
	return d


## 기술 정의의 넓이 값(반지름·폭·터짐 반지름)을 k배(장비 「넓힘」 — 제자리에서 고침).
const AREA_KEYS := ["radius", "r", "width", "explode_r"]


static func scale_area(node: Variant, k: float) -> void:
	if node is Dictionary:
		for key: Variant in (node as Dictionary).keys():
			var v: Variant = node[key]
			if str(key) in AREA_KEYS and (v is float or v is int):
				node[key] = float(v) * k
			elif v is Dictionary or v is Array:
				scale_area(v, k)
	elif node is Array:
		for v: Variant in node:
			if v is Dictionary or v is Array:
				scale_area(v, k)


## 풍선에 보일 한 줄(룬 이름 · 단계 · 설명).
static func line_text(cfg: Dictionary, l: Dictionary, skill_names: Dictionary = {}) -> String:
	var ld: Dictionary = (cfg.get("lines", {}) as Dictionary).get(str(l["rune"]), {})
	var fmt := str(ld.get("text", "%s"))
	var v := float(l["val"])
	var shown := ""
	if str(l["stat"]) == "rank":
		shown = str(skill_names.get(str(l.get("skill", "")), str(l.get("skill", ""))))
	elif bool(ld.get("pct", false)):
		shown = ("%.1f" % (v * 100.0)).trim_suffix(".0")
	else:
		shown = ("%.1f" % v).trim_suffix(".0")
	return fmt % shown


## 오르기 전·후를 견줘 보이는 두 글. 정수로는 같아 보이는 작은 오름(방어력 +10 → +10)이면 둘 다 소수 한 자리까지.
static func base_pair(stat: String, a: float, b: float) -> Array[String]:
	var out: Array[String] = [base_text(stat, a), base_text(stat, b)]
	if out[0] != out[1] or is_equal_approx(a, b) or not (out[0].ends_with("%") or out[0].right(1).is_valid_int()):
		return out
	for i in 2:
		var cut := out[i].rfind("+")
		var v: float = a if i == 0 else b
		out[i] = out[i].left(cut) + ("+%.1f%%" % (v * 100.0) if out[i].ends_with("%") else "+%.1f" % v)
	return out


static func base_text(stat: String, v: float) -> String:
	match stat:
		"armor":
			return "방어력 +%d" % roundi(v)
		"flask":
			return "숨등 회복량 +%d%%" % roundi(v * 100.0)
		"wdmg":
			return "무기 공격력 +%d%%" % roundi(v * 100.0)
		"hp_pct":
			return "생명력 +%d%%" % roundi(v * 100.0)
		"guard":
			return "받는 피해 감소 +%.1f%%" % (v * 100.0)
		"speed":
			return "이동 속도 +%d%%" % roundi(v * 100.0)
		"crit":
			return "치명타 확률 +%.1f%%" % (v * 100.0)
		"crit_mul":
			return "치명타 피해 +%d%%" % roundi(v * 100.0)
		"skill":
			return "스킬 피해 +%d%%" % roundi(v * 100.0)
		"atk":
			return "기본 공격 피해 +%d%%" % roundi(v * 100.0)
		"rune":
			return "최대 룬빛 +%d" % roundi(v)
		"rune_regen":
			return "룬빛 회복 속도 +%d%%" % roundi(v * 100.0)
		"regen":
			return "생명력 회복 +%.1f/초" % v
		"hp":
			return "생명력 +%d" % roundi(v)
		"kill_hp":
			return "처치 시 생명력 +%.1f" % v
		"cd":
			return "재사용 대기시간 감소 +%.1f%%" % (v * 100.0)
		"dash_cd":
			return "회피 재사용 대기시간 감소 +%d%%" % roundi(v * 100.0)
		"area":
			return "스킬 범위 +%d%%" % roundi(v * 100.0)
		"elite_dmg":
			return "정예·보스 피해 +%d%%" % roundi(v * 100.0)
		"burn_up":
			return "불씨 소모 피해 +%.1f%%" % (v * 100.0)
		"payback":
			return "방어 직후 스킬 피해 +%d%%" % roundi(v * 100.0)
		"ember_wide":
			return "불씨당 스킬 범위 +%.1f%%" % (v * 100.0)
		"wound_dmg":
			return "상처 폭발 피해 +%d%%" % roundi(v * 100.0)
		"mark_dmg":
			return "표식 대상 피해 +%d%%" % roundi(v * 100.0)
		"spread_dmg":
			return "확산 표식 대상 피해 +%d%%" % roundi(v * 100.0)
		"scatter":
			return "표식 전이 거리 +%d%%" % roundi(v * 100.0)
		"letter_dmg":
			return "문자 폭발 피해 +%d%%" % roundi(v * 100.0)
		"recall_dmg":
			return "창 회수 피해 +%d%%" % roundi(v * 100.0)
		"orbit_dmg":
			return "궤도 구슬 피해 +%d%%" % roundi(v * 100.0)
		"reread_dmg":
			return "재낭독 문자 피해 +%d%%" % roundi(v * 100.0)
		"trace_dmg":
			return "자취 피해 +%d%%" % roundi(v * 100.0)
	return "%s +%.2f" % [stat, v]


# ------------------------------------------------------------------ 대장간(두르간 — 성장 v2 6-4, 실패 없음)

static func _grade_i(it: Dictionary) -> int:
	return clampi(int(it.get("grade", 2)) - 2, 0, 2)


## 룬 줄 하나 다시 새기기 값. 줄을 고를 수 없으면 -1(빈 것·처음 고른 줄이 아닌 줄).
static func reroll_cost(cfg: Dictionary, it: Dictionary, line_i: int) -> int:
	var lines: Array = it.get("lines", [])
	if line_i < 0 or line_i >= lines.size():
		return -1
	if it.has("forged_line") and int(it["forged_line"]) != line_i:
		return -1
	var t: Array = (cfg.get("forge", {}) as Dictionary).get("reroll", [20, 45, 90])
	return int(t[mini(_grade_i(it), t.size() - 1)])


## 룬 줄 하나 단계 올리기 값. 더 못 올리면 -1(단계 Ⅴ · 장비당 횟수 다 씀).
static func upgrade_cost(cfg: Dictionary, it: Dictionary, line_i: int) -> int:
	var lines: Array = it.get("lines", [])
	if line_i < 0 or line_i >= lines.size():
		return -1
	var fc: Dictionary = cfg.get("forge", {})
	if int(it.get("upgrades", 0)) >= int(fc.get("upgrade_max", 3)) or int(lines[line_i]["tier"]) >= max_tier(cfg, str(lines[line_i]["rune"])):
		return -1
	if str(lines[line_i]["stat"]) == "rank":
		return -1
	var t: Array = fc.get("upgrade", [30, 70, 140])
	return int(t[mini(_grade_i(it), t.size() - 1)])


## 다시 새기기: 그 줄을 이 칸에 붙을 수 있는 다른 룬(지금 장비에 없는 것) 하나로 바꿔 굴린다. 처음 고른 줄이 그 장비의 '새길 줄'로 굳는다.
static func reroll_line(cfg: Dictionary, it: Dictionary, line_i: int, rng: Rng, skill_keys: Array) -> bool:
	if reroll_cost(cfg, it, line_i) < 0:
		return false
	var lines: Array = it["lines"]
	var pool := pool_left(cfg, line_pool(cfg, str(it["slot"]), int(it["ilvl"]), str(it.get("kind", ""))), _others(lines, line_i))
	pool.erase(str(lines[line_i]["rune"]))
	if pool.is_empty():
		pool = [str(lines[line_i]["rune"])]
	lines[line_i] = roll_line(cfg, pick_line(cfg, pool, rng, str(it.get("kind", ""))), int(it["ilvl"]), rng, skill_keys)
	it["forged_line"] = line_i
	it["name"] = make_name(cfg, it)
	return true


## line_i 줄을 뺀 나머지 줄의 id.
static func _others(lines: Array, line_i: int) -> Array:
	var out: Array = []
	for i in lines.size():
		if i != line_i:
			out.append(str(lines[i]["rune"]))
	return out


## 단계 올리기: 단계 +1, 값은 새 단계 범위에서 굴리되 지금보다 낮아지지 않음.
static func upgrade_line(cfg: Dictionary, it: Dictionary, line_i: int, rng: Rng) -> bool:
	if upgrade_cost(cfg, it, line_i) < 0:
		return false
	var l: Dictionary = it["lines"][line_i]
	var ld: Dictionary = cfg["lines"][str(l["rune"])]
	var tiers: Array = ld.get("tiers", [[1, 1]])
	var t := int(l["tier"]) + 1
	var rv: Array = tiers[mini(t - 1, tiers.size() - 1)]
	var v := float(rv[0]) + (float(rv[1]) - float(rv[0])) * rng.roll()
	var step := float(ld.get("step", 0.01))
	l["val"] = maxf(roundf(v / step) * step, float(l["val"]))
	l["tier"] = t
	it["upgrades"] = int(it.get("upgrades", 0)) + 1
	return true


# ------------------------------------------------------------------ 장비 손보기 2판(g1.3.195, 설계안 「장비 손보기·상점·창고 v1」 — 룬과 빛 두 축)
# 강화 = 「빛 붓기」: 두르간의 잿불 화로에서 녹인 빛 조각을 장비 룬 홈에 부어 빛 단계(lit 0~15)를 올린다. 단마다 바탕 수치가 오르고,
# +5·+10·+15에서 고른 룬 줄 하나가 「깨어나」 단계가 오른다. 처음 부을 때 빛 색(공명 계열 5)을 고르고, 같은 빛 색 장비를 여럿 끼면 공명.
# 재료(12-23 장비 판 8): 빛 조각 light · 룬 먼지 dust 둘뿐(각인 파편·불씨는 뺌, 옛 저장은 Growth가 룬 먼지로 돌려줌). 장비는 어떤 일로도 깨지거나 단이 떨어지지 않음.

const MATS := ["light", "dust"]
const MAT_NAMES := {"light": "빛 조각", "dust": "룬 먼지"}
## 옛 빛 색 이름(12-23 장비 판 8에서 빛 색·공명을 뺌 — 옛 저장의 룬석 id를 읽을 때만 씀).
const HUES := ["ember", "blade", "frost", "storm", "shadow"]


static func craft_cfg(cfg: Dictionary) -> Dictionary:
	return cfg.get("craft", {})


## 부술 때 받는 재료(등급표 + 빛 붓기에 쓴 재료의 refund 몫).
static func salvage_yield(cfg: Dictionary, it: Dictionary) -> Dictionary:
	var cc := craft_cfg(cfg)
	var tab: Array = cc.get("salvage", [{"light": salvage_value(cfg, it)}])
	var out: Dictionary = (tab[clampi(int(it.get("grade", 1)) - 1, 0, tab.size() - 1)] as Dictionary).duplicate()
	var back := poured_back(cfg, it)
	for m: String in back:
		out[m] = int(out.get(m, 0)) + int(back[m])
	return out


## 빛을 부은 장비가 사라질 때 돌려받는 몫(부은 빛 × pour.refund). 부수기와 룬 모으기가 같은 규칙을 쓴다.
static func poured_back(cfg: Dictionary, it: Dictionary) -> Dictionary:
	var out := {}
	var spent: Dictionary = it.get("lit_spent", {})
	var k := float((craft_cfg(cfg).get("pour", {}) as Dictionary).get("refund", 0.5))
	for m: String in spent:
		var mk := m if MATS.has(m) else "dust"   # 옛 저장의 불씨·각인 파편 몫은 룬 먼지로(판 8)
		var n := int(floorf(float(spent[m]) * k)) * (1 if MATS.has(m) else int(V8_DUST.get(m, 1)))
		if n > 0:
			out[mk] = int(out.get(mk, 0)) + n
	return out


static func pour_max(cfg: Dictionary) -> int:
	return int((craft_cfg(cfg).get("pour", {}) as Dictionary).get("max", 15))


## 다음 단이 룬 깨우기 단(+5·+10·+15)이면 몇 번째 깨우기(1·2·3), 아니면 0.
static func pour_awakens(cfg: Dictionary, it: Dictionary) -> int:
	var aw: Array = (craft_cfg(cfg).get("pour", {}) as Dictionary).get("awaken", [5, 10, 15])
	var n := int(it.get("lit", 0)) + 1
	for i in aw.size():
		if int(aw[i]) == n:   # json 수는 float — find는 5 ≠ 5.0
			return i + 1
	return 0


## 다음 단(+n+1) 비용. {} = 더 못 부음. 빛 조각만(12-23 장비 판 8: 깨우기 단도 재료 없이 저절로).
static func pour_cost(cfg: Dictionary, it: Dictionary) -> Dictionary:
	var h: Dictionary = craft_cfg(cfg).get("pour", {})
	var n := int(it.get("lit", 0)) + 1
	if n > int(h.get("max", 15)):
		return {}
	return {"light": int(h.get("light", 12)) * n}


## 깨우기 단에서 저절로 깨어날 줄: 가장 낮은 단계 줄(같으면 앞 줄). -1 = 없음.
static func auto_awaken_line(it: Dictionary) -> int:
	var best := -1
	var lines: Array = it.get("lines", [])
	for i: int in awaken_lines(it):
		if best < 0 or int(lines[i]["tier"]) < int(lines[best]["tier"]):
			best = i
	return best


## 깨울 수 있는 줄(단계 Ⅴ 미만 · 기술 랭크 줄 아님).
static func awaken_lines(it: Dictionary) -> Array:
	var out := []
	var lines: Array = it.get("lines", [])
	for i in lines.size():
		if int(lines[i]["tier"]) < TIER_NAMES.size() - 1 and str(lines[i]["stat"]) != "rank":
			out.append(i)
	return out


## 빛 단계 n일 때 바탕 수치(처음 값 base0 × (1 + base_k × n)).
static func lit_base(cfg: Dictionary, it: Dictionary, n: int) -> Dictionary:
	var k := float((craft_cfg(cfg).get("pour", {}) as Dictionary).get("base_k", 0.04))
	var b0: Dictionary = it.get("base0", it.get("base", {}))
	var out := {}
	for s: String in b0:
		out[s] = float(b0[s]) * (1.0 + k * float(n))
	return out


## 빛 붓기 한 단(비용은 부르는 쪽이 이미 냄). 깨우기 단(+5·+10·+15)이면 가장 낮은 단계 줄이 저절로 단계 +1(line_i < 0)
## — line_i를 주면 그 줄(시험·옛 호출).
static func pour(cfg: Dictionary, it: Dictionary, line_i: int, rng: Rng, paid: Dictionary) -> bool:
	if pour_cost(cfg, it).is_empty():
		return false
	if pour_awakens(cfg, it) > 0 and not awaken_lines(it).is_empty():
		if line_i < 0:
			line_i = auto_awaken_line(it)
		if not awaken_lines(it).has(line_i):
			return false
		var l: Dictionary = it["lines"][line_i]
		var ld: Dictionary = cfg["lines"][str(l["rune"])]
		var tiers: Array = ld.get("tiers", [[1, 1]])
		var t := int(l["tier"]) + 1
		var rv: Array = tiers[mini(t - 1, tiers.size() - 1)]
		var v := float(rv[0]) + (float(rv[1]) - float(rv[0])) * rng.roll()
		var step := float(ld.get("step", 0.01))
		l["val"] = maxf(roundf(v / step) * step, float(l["val"]))
		l["tier"] = t
		l["awake"] = int(l.get("awake", 0)) + 1
	if not it.has("base0"):
		it["base0"] = (it.get("base", {}) as Dictionary).duplicate()
	var n := int(it.get("lit", 0)) + 1
	it["lit"] = n
	it["base"] = lit_base(cfg, it, n)
	var sp: Dictionary = it.get("lit_spent", {})
	for m: String in paid:
		sp[m] = int(sp.get(m, 0)) + int(paid[m])
	it["lit_spent"] = sp
	return true


## 합치기(룬 모으기): 같은 등급 n개(fuse.n)의 룬을 녹여 한 등급 위 하나. 비용 {} = 못 합침(등급이 다르거나 끝 등급).
static func fuse_cost(cfg: Dictionary, items: Array, pick_slot: bool) -> Dictionary:
	var f: Dictionary = craft_cfg(cfg).get("fuse", {})
	if items.size() != int(f.get("n", 3)):
		return {}
	var g := int((items[0] as Dictionary).get("grade", 1))
	for it: Dictionary in items:
		if int(it.get("grade", 1)) != g:
			return {}
	if g >= int(f.get("max_grade", 4)):
		return {}
	var dt: Array = f.get("dust", [5, 20, 60])
	var c := {"dust": int(dt[mini(g - 1, dt.size() - 1)])}
	if pick_slot:
		c["light"] = int(f.get("slot_light", 40)) * g
	if g + 1 >= 4 and fuse_ilvl(items) < int(cfg.get("unique_lv", 15)):
		return {}   # 유물은 이 레벨부터 — 낮은 각인된 셋으로 문턱을 넘지 못함
	return c


## 합친 것의 아이템 레벨 = 넣은 것 중 가장 높은 것.
static func fuse_ilvl(items: Array) -> int:
	var lv := 1
	for it: Dictionary in items:
		lv = maxi(lv, int(it.get("ilvl", 1)))
	return lv


## 합친 결과 등급 = 넣은 등급 + 1, 아이템 레벨 = 넣은 것 중 가장 높은 것. slot = "" 이면 넣은 것 중 하나의 부위.
static func fuse(cfg: Dictionary, items: Array, slot: String, rng: Rng, my_cls: String, classes: Dictionary, uid: int, held := "") -> Dictionary:
	var g := int((items[0] as Dictionary).get("grade", 1)) + 1
	var ilvl := fuse_ilvl(items)
	if slot == "":
		slot = str((items[rng.range_i(0, items.size() - 1)] as Dictionary)["slot"])
	return roll_item(cfg, ilvl, "boss", rng, my_cls, classes, uid, g, slot, g, {}, held)


# ------------------------------------------------------------------ 해독가 룬 해독대(g1.3.196 — 다시 새기기. 룬 옮기기는 12-23 장비 판 8에서 뺌)
# 다시 새기기(디아블로4 마법부여 · LE 단조에서 실패 뺌): 룬 줄 하나를 다시 읽어 후보 셋 중 고르거나 그대로 둠. 장비마다 처음 고른 줄만(그 줄이 굳음),
#   할 때마다 값이 reread.grow배. 깨어난 단계(빛 붓기)는 새 줄에도 그대로 남는다.

static func _gi(it: Dictionary) -> int:
	return clampi(int(it.get("grade", 2)) - 2, 0, 2)


## 줄 하나를 정해진 단계로 굴림(값은 그 단계 범위).
static func line_at_tier(cfg: Dictionary, rid: String, tier: int, rng: Rng, skill_keys: Array) -> Dictionary:
	var l := roll_line(cfg, rid, 1, rng, skill_keys)
	var ld: Dictionary = cfg["lines"][rid]
	var tiers: Array = ld.get("tiers", [[1, 1]])
	var rv: Array = tiers[mini(tier - 1, tiers.size() - 1)]
	if str(l["stat"]) != "rank":
		var step := float(ld.get("step", 0.01))
		l["val"] = roundf((float(rv[0]) + (float(rv[1]) - float(rv[0])) * rng.roll()) / step) * step
	l["tier"] = tier
	return l


## 다시 새기기 값({} = 이 줄은 못 함: 줄 없음 · 굳은 줄이 따로 있음 · 고를 후보가 남아 있음).
static func reread_cost(cfg: Dictionary, it: Dictionary, line_i: int) -> Dictionary:
	var lines: Array = it.get("lines", [])
	if line_i < 0 or line_i >= lines.size() or it.has("reread_offers"):
		return {}
	if it.has("reread_line") and int(it["reread_line"]) != line_i:
		return {}
	var rc: Dictionary = craft_cfg(cfg).get("reread", {})
	var k := pow(float(rc.get("grow", 1.5)), minf(float(it.get("rereads", 0)), float(rc.get("grow_max", 99))))
	var out := {"dust": int(ceilf(float((rc.get("dust", [15, 30, 60]) as Array)[_gi(it)]) * k))}
	return out


## 다시 새기기: 후보 셋을 굴려 it["reread_offers"]에 둔다(고를 때까지 다시 굴릴 수 없음 — 저장됨). 이 장비의 다시 새길 줄이 이 줄로 굳는다.
static func reread_roll(cfg: Dictionary, it: Dictionary, line_i: int, rng: Rng, skill_keys: Array) -> bool:
	if reread_cost(cfg, it, line_i).is_empty():
		return false
	var lines: Array = it["lines"]
	var pool := pool_left(cfg, line_pool(cfg, str(it["slot"]), int(it["ilvl"]), str(it.get("kind", ""))), _others(lines, line_i))
	pool.erase(str(lines[line_i]["rune"]))
	var old: Dictionary = lines[line_i]
	var offers: Array = []
	for n in int((craft_cfg(cfg).get("reread", {}) as Dictionary).get("offers", 3)):
		if pool.is_empty():
			break
		var rid := pick_line(cfg, pool, rng, str(it.get("kind", "")))
		pool.erase(rid)
		var nl := line_at_tier(cfg, rid, int(old["tier"]), rng, skill_keys)
		if old.has("awake"):
			nl["awake"] = int(old["awake"])
		offers.append(nl)
	# 그 부위 룬이 적어 새 룬이 모자라면 같은 룬을 같은 단계에서 다시 읽은 값으로 채움(지금 줄과 같은 값은 빼고)
	var tries := 0
	while offers.size() < int((craft_cfg(cfg).get("reread", {}) as Dictionary).get("offers", 3)) and tries < 12:
		tries += 1
		var same := line_at_tier(cfg, str(old["rune"]), int(old["tier"]), rng, skill_keys)
		if float(same["val"]) == float(old["val"]) and str(same.get("skill", "")) == str(old.get("skill", "")):
			continue
		if old.has("awake"):
			same["awake"] = int(old["awake"])
		offers.append(same)
	it["reread_line"] = line_i
	it["reread_offers"] = offers
	it["rereads"] = int(it.get("rereads", 0)) + 1
	return true


## 후보 고르기: k = 후보 번호, -1 = 지금 줄 그대로 둠.
static func reread_pick(cfg: Dictionary, it: Dictionary, k: int) -> bool:
	if not it.has("reread_offers"):
		return false
	var offers: Array = it["reread_offers"]
	if k >= 0 and k < offers.size():
		(it["lines"] as Array)[int(it["reread_line"])] = offers[k]
	it.erase("reread_offers")
	it["name"] = make_name(cfg, it)
	return true


# ------------------------------------------------------------------ 장비 판 8 옛 저장 옮기기(12-23 성훈 님 「규칙도 줄이고 숫자도 새로」)
## 뺀 것: 룬석·홈, 룬 옮기기, 빛 색과 공명, 봉인된 장비, 각인 파편, 꺼지지 않는 불씨, 룬 줄 열하나.
## 재료는 행상인 값 비율로 룬 먼지가 된다(룬 먼지 5개 = 40 조각 → 각인 파편 180 = 22, 불씨 600 = 75), 룬석은 등급 × 10.
const SLOT_NAMES_KO := {"weapon": "무기", "offhand": "보조", "helm": "투구", "shoulder": "견갑", "armor": "상의", "gloves": "장갑", "pants": "하의",
	"boots": "장화", "amulet": "목걸이", "belt": "허리띠", "ring": "반지"}
const OFFHAND_NAMES := {"shield": "방패", "axe": "손도끼", "crossbow": "손석궁"}


## 떨어질 무기 종류(12-24): 쓸 수 있는 무기(kits, wip 빼고) 가운데 하나. 지금 쥔 종류(held)가 gear.held_weapon 몫.
static func roll_weapon_kind(cfg: Dictionary, classes: Dictionary, cls: String, held: String, rng: Rng) -> String:
	var first := str((classes.get(cls, {}) as Dictionary).get("weapon", "greatsword"))
	var kinds: Array[String] = []
	var kits: Dictionary = (classes.get(cls, {}) as Dictionary).get("kits", {})
	for kid: String in kits:
		if kits[kid] is Dictionary and not bool((kits[kid] as Dictionary).get("wip", false)):
			kinds.append(str((kits[kid] as Dictionary).get("kind", first)))
	if kinds.size() < 2:
		return first
	if kinds.has(held):
		if rng.roll() <= float(cfg.get("held_weapon", 0.7)):
			return held
		kinds.erase(held)
	return kinds[rng.range_i(0, kinds.size() - 1)]


## 직업이 보조 칸에 쥘 수 있는 것(무기 kits.<무기>.offhand, 꺼 둔 무기 wip 빼고) — 없으면 보조는 떨어지지 않음.
static func offhand_kinds(classes: Dictionary, cls: String, with_wip := false) -> Array:
	var out: Array = []
	var kits: Dictionary = (classes.get(cls, {}) as Dictionary).get("kits", {})
	for kid: String in kits:
		var k: Variant = kits[kid]
		if k is Dictionary and str((k as Dictionary).get("offhand", "")) != "" and (with_wip or not bool((k as Dictionary).get("wip", false))):
			if not out.has(str(k["offhand"])):
				out.append(str(k["offhand"]))
	return out

const V8_DUST := {"carve_shard": 22, "cinder": 75, "stone": 10}
## 뺀 줄 → 같은 일을 하는 남은 줄(없으면 그 부위에 붙는 남은 줄 중 장비에 없는 첫 줄).
const V8_LINE := {"weight": "blade", "warmth": "life", "flow": "well", "split": "eye", "brace": "rampart", "riposte": "blade",
	"shed": "rampart", "glow": "draught", "gather": "draught", "hold": "draught", "stride": "wind"}


## 단계표가 바뀐 뒤(12-23, 다섯 → 열 단) 옛 줄의 단계 이름을 값에 맞춘다. 값은 그대로 둔다(가진 장비가 약해지지 않음).
static func fit_tiers(cfg: Dictionary, lines: Array) -> void:
	var lc: Dictionary = cfg.get("lines", {})
	for l: Dictionary in lines:
		var ld: Dictionary = lc.get(str(l.get("rune", "")), {})
		if ld.is_empty() or str(l.get("stat", "")) == "rank":
			continue
		var tiers: Array = ld.get("tiers", [[1, 1]])
		var t := clampi(int(l.get("tier", 1)), 1, tiers.size())
		var v := float(l.get("val", 0.0))
		if v >= float(tiers[t - 1][0]) - 0.0001 and v <= float(tiers[t - 1][1]) + 0.0001:
			continue
		t = 1
		for i in tiers.size():
			if v >= float(tiers[i][0]) - 0.0001:
				t = i + 1
		l["tier"] = t


## 장비 한 점을 판 8로 고친다(제자리). 돌려줌 = 돌려줄 룬 먼지 수(박혀 있던 룬석).
static func migrate_v8(cfg: Dictionary, it: Dictionary) -> int:
	var dust := 0
	for sv: Variant in (it.get("sockets", []) as Array):
		var sid := str(sv)
		if sid != "" and sid.contains(":"):
			dust += int(V8_DUST["stone"]) * maxi(int(sid.get_slice(":", 1)), 1)
	for k: String in ["sockets", "hue", "moved_line"]:
		it.erase(k)
	var lines_cfg: Dictionary = cfg.get("lines", {})
	var lines: Array = it.get("lines", [])
	var changed := false
	fit_tiers(cfg, lines)
	for i in lines.size():
		var l: Dictionary = lines[i]
		var rid := str(l.get("rune", ""))
		if rid == "" or lines_cfg.has(rid):
			continue
		var have := {}
		for o: Dictionary in lines:
			have[str(o.get("rune", ""))] = true
		var to := str(V8_LINE.get(rid, ""))
		var slot := str(it.get("slot", ""))
		if to == "" or not lines_cfg.has(to) or have.has(to) or not ((lines_cfg[to] as Dictionary).get("slots", []) as Array).has(slot):
			to = ""
			for cand: String in lines_cfg:
				if cand.begins_with("_") or have.has(cand) or str((lines_cfg[cand] as Dictionary).get("stat", "")) == "rank":
					continue
				if ((lines_cfg[cand] as Dictionary).get("slots", []) as Array).has(slot):
					to = cand
					break
		if to == "":
			continue
		var ld: Dictionary = lines_cfg[to]
		var tiers: Array = ld.get("tiers", [[1, 1]])
		var t := clampi(int(l.get("tier", 1)), 1, tiers.size())
		var rv: Array = tiers[t - 1]
		var step := float(ld.get("step", 0.01))
		lines[i] = {"rune": to, "stat": str(ld["stat"]), "tier": t, "val": roundf((float(rv[0]) + float(rv[1])) * 0.5 / step) * step}
		if l.has("awake"):
			lines[i]["awake"] = l["awake"]
		changed = true
	if changed:
		it["name"] = make_name(cfg, it)
	return dust
