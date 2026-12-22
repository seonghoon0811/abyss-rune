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

const SLOTS := ["weapon", "helm", "armor", "gloves", "boots", "amulet", "ring"]
## 장착 칸 8(반지 둘). 칸 이름 → 받는 부위
const EQUIP_KEYS := ["weapon", "helm", "armor", "gloves", "boots", "amulet", "ring1", "ring2"]
const GRADE_NAMES := ["", "빈 것", "룬 스민", "각인된", "고대 유물", "왕국 세트"]
const TIER_NAMES := ["", "I", "II", "III", "IV", "V"]   ## 노토 산스에 로마 숫자 글자(Ⅰ U+2160)가 없어 라틴 글자로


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


## 룬 줄의 단계(Ⅰ~Ⅴ): 아이템 레벨이 넘은 문턱 중 하나를 굴림(높은 것일수록 드묾).
static func roll_tier(cfg: Dictionary, ilvl: int, rng: Rng) -> int:
	var gates: Array = cfg.get("tier_lv", [1, 8, 18, 30, 45])
	var top := 1
	for i in gates.size():
		if ilvl >= int(gates[i]):
			top = i + 1
	# 가장 높은 열린 단계 50% · 하나 아래 30% · 그 아래 20%
	var r := rng.roll()
	var t := top if r < 0.5 else (top - 1 if r < 0.8 else top - 2)
	return clampi(t, 1, 5)


## 이 칸에 붙을 수 있는 룬 줄(balance gear.lines 중 slots에 이 칸이 있는 것).
static func line_pool(cfg: Dictionary, slot: String, ilvl: int) -> Array:
	var out: Array = []
	var lines: Dictionary = cfg.get("lines", {})
	for rid: String in lines:
		if rid.begins_with("_"):
			continue
		var ld: Dictionary = lines[rid]
		if (ld.get("slots", []) as Array).has(slot) and ilvl >= int(ld.get("min_lv", 1)):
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
static func roll_base(cfg: Dictionary, slot: String, ilvl: int, rng: Rng) -> Dictionary:
	var out := {}
	var b: Dictionary = (cfg.get("bases", {}) as Dictionary).get(slot, {})
	for stat: String in (b.get("stats", {}) as Dictionary):
		var s: Array = b["stats"][stat]   # [바탕, 레벨당]
		var v := (float(s[0]) + float(s[1]) * float(ilvl)) * (0.9 + 0.2 * rng.roll())
		out[stat] = snappedf(v, 0.001)
	return out


## 바탕 이름(부위·무기 종류·아이템 레벨 띠 — 중세 무구가 아니라 쓰임·출처로, 기준서 0줄).
static func base_name(cfg: Dictionary, kind: String, ilvl: int) -> String:
	var names: Array = (cfg.get("names", {}) as Dictionary).get(kind, [kind])
	var bands: Array = cfg.get("name_bands", [12, 30])
	var i := 0
	for lv: Variant in bands:
		if ilvl >= int(lv):
			i += 1
	return str(names[mini(i, names.size() - 1)])


## 등급 굴림(무게표). rank가 named·boss면 빈 것을 빼고, 고대 유물은 아이템 레벨 문턱 위에서만.
static func roll_grade(cfg: Dictionary, ilvl: int, rank: String, rng: Rng, min_grade := 1) -> int:
	var w: Array = (cfg.get("grade_w", [55, 33, 11, 1]) as Array).duplicate()
	if rank == "named" or rank == "boss":
		w[0] = 0.0
	if ilvl < int(cfg.get("unique_lv", 15)):
		w[3] = 0.0
	for g in range(min_grade - 1):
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


## 장비 하나 만들기. cls = 무기가 맞을 직업(내 직업 80%), slot = ""이면 굴림.
static func roll_item(cfg: Dictionary, ilvl: int, rank: String, rng: Rng, my_cls: String, classes: Dictionary,
		uid: int, min_grade := 1, slot := "") -> Dictionary:
	var grade := roll_grade(cfg, ilvl, rank, rng, min_grade)
	var cls := my_cls
	if slot == "":
		var sw: Dictionary = cfg.get("slot_w", {})
		var tot := 0.0
		for s: String in SLOTS:
			tot += float(sw.get(s, 1.0))
		var r := rng.roll() * tot
		slot = "ring"
		for s: String in SLOTS:
			r -= float(sw.get(s, 1.0))
			if r <= 0.0:
				slot = s
				break
	if slot == "weapon" and rng.roll() > float(cfg.get("own_weapon", 0.8)):
		var others: Array = classes.keys().filter(func(c: Variant) -> bool: return str(c) != my_cls and classes[c] is Dictionary)
		if not others.is_empty():
			cls = str(others[rng.range_i(0, others.size() - 1)])
	var kind := slot
	if slot == "weapon":
		kind = str((classes.get(cls, {}) as Dictionary).get("weapon", "greatsword"))
	var it := {"uid": uid, "slot": slot, "kind": kind, "cls": cls if slot == "weapon" else "", "grade": grade, "ilvl": ilvl,
		"base": roll_base(cfg, slot, ilvl, rng), "lines": []}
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
	var pool := line_pool(cfg, slot, ilvl)
	for i in n:
		if pool.is_empty():
			break
		var rid := str(pool[rng.range_i(0, pool.size() - 1)])
		pool.erase(rid)
		(it["lines"] as Array).append(roll_line(cfg, rid, ilvl, rng, skill_keys))
	if grade == 4:
		var u := pick_unique(cfg, cls, slot, rng)
		if u.is_empty():
			it["grade"] = 3
		else:
			it["unique"] = u
			it["slot"] = str(u["slot"])
			it["kind"] = str(u["slot"]) if str(u["slot"]) != "weapon" else kind
	it["base_name"] = base_name(cfg, str(it["kind"]), ilvl)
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


## 고대 유물 고유 룬: 이 직업 것 중 하나(그 고유 룬이 정한 부위로 바뀜).
static func pick_unique(cfg: Dictionary, cls: String, _slot: String, rng: Rng) -> Dictionary:
	var us: Array = ((cfg.get("uniques", {}) as Dictionary).get(cls, []) as Array)
	if us.is_empty():
		return {}
	var u: Dictionary = (us[rng.range_i(0, us.size() - 1)] as Dictionary).duplicate(true)
	return u


static func make_name(cfg: Dictionary, it: Dictionary) -> String:
	if it.has("unique"):
		return str(it["unique"]["name"])
	if str(it.get("title", "")) != "":
		return str(it["title"])
	return str(it.get("base_name", base_name(cfg, str(it["kind"]), int(it["ilvl"]))))


## 장비 하나가 주는 능력치 합(바탕 + 룬 줄). rank 줄은 따로(rank:skill_q).
static func stats_of(it: Dictionary) -> Dictionary:
	var out: Dictionary = (it.get("base", {}) as Dictionary).duplicate()
	for l: Dictionary in it.get("lines", []):
		var key := str(l["stat"])
		if key == "rank":
			key = "rank:" + str(l.get("skill", ""))
		out[key] = float(out.get(key, 0.0)) + float(l["val"])
	return out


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


## 고유 룬 고치기를 기술 정의에 얹는다(깊은 복사본을 돌려줌). path = "time" · "strikes.0.count" 같은 점 경로.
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
		var last := parts[parts.size() - 1]
		if node is Dictionary and (node as Dictionary).has(last):
			(node as Dictionary)[last] = float((node as Dictionary)[last]) + float(m["add"])
	return d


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


static func base_text(stat: String, v: float) -> String:
	match stat:
		"wdmg":
			return "무기 피해 +%d%%" % roundi(v * 100.0)
		"hp_pct":
			return "생명의 빛 +%d%%" % roundi(v * 100.0)
		"guard":
			return "받는 피해 −%.1f%%" % (v * 100.0)
		"speed":
			return "이동 +%d%%" % roundi(v * 100.0)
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
	if int(it.get("upgrades", 0)) >= int(fc.get("upgrade_max", 3)) or int(lines[line_i]["tier"]) >= 5:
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
	var have := {}
	for l: Dictionary in lines:
		have[str(l["rune"])] = true
	var pool: Array = line_pool(cfg, str(it["slot"]), int(it["ilvl"])).filter(func(r: Variant) -> bool: return not have.has(str(r)))
	if pool.is_empty():
		pool = [str(lines[line_i]["rune"])]
	lines[line_i] = roll_line(cfg, str(pool[rng.range_i(0, pool.size() - 1)]), int(it["ilvl"]), rng, skill_keys)
	it["forged_line"] = line_i
	it["name"] = make_name(cfg, it)
	return true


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
