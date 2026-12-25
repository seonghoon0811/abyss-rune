class_name ArtForge
extends RefCounted
## 기술 진화·룬 변형(g1.3.194~195, 성훈 님 12-22 14:00 「스킬 진화 형태, 룬에 따라서 바뀐다던지 전부 진행」).
## 몸 기술·룬 글자·낱말 정의 하나에 ① 고른 진화 줄(balance classes.<직업>.arts.<기술>.evo.<키>)과
## ② 끼운 룬 변형 돌(balance mods.<종류> — 구글 시트 03 「룬변형」 17종)을 입혀 새 정의를 만든다. 원래 정의는 건드리지 않는다.
##
## ① 진화 줄(시트 02 「기술_진화」, tools/skills/evo_import.py가 옮김) — 고른 갈래의 가장 높은 줄 하나만 읽는다(Growth.evo_keys).
##   hit_k 한 대 피해 배(= 시트 피해 × 원래 판정 합 ÷ 새 판정 합 — 판정 수가 늘면 나눔) · cd_mul 대기 배 · cost_add 룬빛 값 더함 ·
##   speed 빠르기 더함(시트 동작 speed:x) · size 판정 크기 배 · patch 덮어쓸 칸(점 경로) · add 덧붙일 판정 · def 기술 칸(null = 지움).
##   시트의 넓이·개수·초·룬빛얻음·방식 칸은 그 줄에서 실제로 바뀌는 판정(patch·add·def)으로 옮겨 적었고, 화면 글로도 쓴다.
## ② 룬 변형 돌(mods): shape 형상(mech 낱말) · elem 속성(맞힐 때 붙음) · form 형태(크기·개수·시간·빠르기).
##   mech 낱말: fly 날림 · leave 남김 · wrap 두름 · link 이음 · return 되돌아옴 · pop 터짐 · split 갈라짐 · pierce 꿰뚫음 · seek 쫓음.
##   속성 돌(ember 잿불 · frost 서리 · bolt 번개 · shadow 그림자 · blade 칼날)은 저마다 기본 효과가 붙고(elems, World.skill_rider),
##   첫 속성 돌의 계열이 그 기술의 룬 변화 줄(arts.<기술>.fam.<계열>, 시트 「기술_룬변화」)을 켠다(fam_row, World._fam_*).
##   같은 계열 돌이 둘이면 룬 변화 값 ×1.5, 다른 계열 둘째 돌은 기본 효과만.
## 피해 = 기술 × 진화 한 대 배 × (1 + 돌 대가) — 룬 변화 덤(다시 베기·불길 등)은 따로 더해지는 판정.

const SHAPES := ["fly", "leave", "wrap", "link", "return", "pop", "split", "pierce"]
const ELEMS := ["ember", "frost", "bolt", "shadow", "blade"]
const FORMS := ["grow", "more", "last", "quick"]
const SIZE_KEYS := ["radius", "width", "r", "explode_r", "bounce_r", "length"]   ## 크기(진화 size·돌 커짐)가 늘리는 칸 — 앞 거리(at·range)는 그대로
const POP_DELAY := 0.25   ## 룬 터짐 화살이 박히고 터지기까지(초) — 룬 엮기 1판 「반 박자 뒤」(g1.3.387)
const SAME_FAM_K := 1.5   ## 같은 계열 돌 둘 → 룬 변화 값 배


## 입힌 정의. evo_keys = 켜진 진화 키(보통 하나 — 마지막 줄만), stones = 끼운 돌({mod, val}), mods_cfg = balance mods.
static func build(base: Dictionary, evo_keys: Array, stones: Array, mods_cfg: Dictionary) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	var acc := {"mul": 0.0, "cd": 0.0, "r": 0.0, "count": 0, "time": 0.0, "time_k": 0.0, "cost": 0.0, "speed": 0.0}
	var mech := {}
	var names: Array = []
	var evo: Dictionary = base.get("evo", {})
	var evo_k := 1.0
	var evo_mech := ""
	for k: Variant in evo_keys:
		var e: Dictionary = evo.get(str(k), {})
		if e.is_empty():
			continue
		evolve(d, e)
		evo_k *= float(e.get("hit_k", e.get("mul", 1.0)))
		evo_mech = str(e.get("mech", ""))
		if str(e.get("name", "")) != "":
			names.append(str(e["name"]))
	var elem := ""
	var elems := {}
	var fam_n := 0
	for s: Variant in stones:
		if not (s is Dictionary) or (s as Dictionary).is_empty():
			continue
		var kind := str(s.get("mod", ""))
		var v := float(s.get("val", 0.0))
		var row: Dictionary = mods_cfg.get(kind, {})
		match str(row.get("group", "")):
			"shape":
				mech[kind] = float(mech.get(kind, 0.0)) + v
				acc["mul"] = float(acc["mul"]) + float(row.get("cost_mul", 0.0))
			"elem":
				if elem == "":
					elem = kind   # 첫 속성 돌이 빛 색·룬 변화 줄을 정한다
				if kind == elem:
					fam_n += 1
				elems[kind] = float(elems.get(kind, 0.0)) + v   # 기본 효과는 돌마다(같은 종류는 값이 더해짐)
			"form":
				match kind:
					"grow":
						acc["r"] = float(acc["r"]) + v
					"more":
						acc["count"] = int(acc["count"]) + int(roundf(v))
						acc["mul"] = float(acc["mul"]) + float(row.get("cost_mul", -0.15)) * roundf(v)
					"last":
						acc["time_k"] = float(acc["time_k"]) + v
					"quick":
						acc["speed"] = float(acc["speed"]) + v
						acc["cd"] = float(acc["cd"]) - v
	var fam: Variant = base.get("fam", {})
	var fam_row := {}
	if elem != "" and fam is Dictionary and (fam as Dictionary).has(elem):   # 기술마다 계열 모양(시트 기술_룬변화)
		fam_row = ((fam as Dictionary)[elem] as Dictionary).duplicate(true)
		fam_row["fam"] = elem
		if fam_n >= 2:
			fam_row["v"] = float(fam_row.get("v", 0.0)) * SAME_FAM_K
	_apply(d, acc, mech)
	d["dmg_k"] = evo_k * maxf(0.1, 1.0 + float(acc["mul"]))
	d["evo_keys"] = evo_keys.duplicate()
	d["evo_name"] = str(names[-1]) if not names.is_empty() else ""
	d["evo_mech"] = evo_mech
	d["mech"] = mech
	d["elem"] = elem
	d["elem_v"] = float(elems.get(elem, 0.0))
	d["elems"] = elems
	d["fam_row"] = fam_row
	return d


## 진화 줄 하나를 입힌다(크기 → 고쳐 쓰기 → 판정 덧붙이기 → 기술 칸 → 대기·값·빠르기). 원본 셈은 tools/skills/evo_import.py form()과 같다.
static func evolve(d: Dictionary, e: Dictionary) -> void:
	var k := float(e.get("size", 1.0))
	d["size_k"] = float(d.get("size_k", 1.0)) * k   # 넓힌 배(양손도끼 불씨 넓이 상한이 함께 셈)
	if k != 1.0:
		for s: Dictionary in d.get("strikes", []):
			_scale(s, k)
		if d.get("trail") is Dictionary:
			_scale(d["trail"], k)
	if e.get("patch") is Dictionary:
		patch(d, e["patch"])
	if e.get("add") is Array:
		var strikes: Array = d.get("strikes", [])
		for a: Variant in e["add"]:
			strikes.append((a as Dictionary).duplicate(true))
		d["strikes"] = strikes
	if e.get("def") is Dictionary:
		merge_def(d, e["def"])
	d["cd"] = float(d.get("cd", 1.0)) * float(e.get("cd_mul", 1.0))
	d["cost"] = maxf(0.0, float(d.get("cost", 0.0)) + float(e.get("cost_add", 0.0)))
	d["evo_speed"] = float(d.get("evo_speed", 0.0)) + float(e.get("speed", 0.0))


## 기술 칸 덮기: 값이 null이면 그 칸을 지운다(다시 내닫기 마지막 = 돌진 대신 도약).
static func merge_def(d: Dictionary, p: Dictionary) -> void:
	for key: String in p:
		var v: Variant = p[key]
		if v == null:
			d.erase(key)
		elif v is Dictionary or v is Array:
			d[key] = v.duplicate(true)
		else:
			d[key] = v


## 점 경로로 덮어쓰기: {"strikes.0.radius": 3.0, "trail": {...}} — 키에 점이 있으면 그 안으로 들어간다.
static func patch(d: Dictionary, p: Dictionary) -> void:
	for path: String in p:
		var parts := path.split(".")
		var cur: Variant = d
		for i in parts.size() - 1:
			var key := parts[i]
			if cur is Array:
				cur = (cur as Array)[int(key)]
			elif cur is Dictionary:
				if not (cur as Dictionary).has(key):
					(cur as Dictionary)[key] = {}
				cur = (cur as Dictionary)[key]
		var last := parts[-1]
		var val: Variant = p[path]
		if val is Dictionary or val is Array:
			val = val.duplicate(true)
		if cur is Array:
			(cur as Array)[int(last)] = val
		elif cur is Dictionary:
			(cur as Dictionary)[last] = val


static func _apply(d: Dictionary, acc: Dictionary, mech: Dictionary) -> void:
	d["dmg_k"] = maxf(0.1, 1.0 + float(acc["mul"]))
	d["cd"] = float(d.get("cd", 1.0)) * maxf(0.25, 1.0 + float(acc["cd"]))
	d["cost"] = maxf(0.0, float(d.get("cost", 0.0)) + float(acc["cost"]))
	d["speed"] = clampf(1.0 + float(acc["speed"]) + float(d.get("evo_speed", 0.0)), 0.5, 2.0)
	var spin := str(d.get("shape", "")) == "spin"
	var strikes: Array = d.get("strikes", [])
	d["last_i"] = strikes.size() - 1   # 마지막 판정(갈라진 판정을 붙이기 전) — 터짐·되돌아옴·메아리·늘어남이 여기서 이어짐
	if spin and mech.has("leave") and not d.has("trail"):   # 회오리 + 남김 = 지나간 자리에 장판
		d["trail"] = {"kind": "rune", "r": 1.5, "time": float(mech["leave"]), "tick": 0.5, "burn": float(mech["leave"]),
			"mul": 0.15, "light": true, "every": 0.45}
	# 남는 시간: 장판·회오리는 초를 더하고 비율(오래감)을 곱한다
	var tk := 1.0 + float(acc["time_k"])
	if spin:
		d["time"] = (float(d.get("time", 2.0)) + float(acc["time"])) * tk
	for s: Dictionary in strikes:
		if str(s.get("shape", "")) == "zone":
			s["time"] = (float(s.get("time", 3.0)) + float(acc["time"])) * tk
	if d.has("trail"):
		var tr: Dictionary = d["trail"]
		tr["time"] = (float(tr.get("time", 2.0)) + float(acc["time"])) * tk
	# 두름: 몸 둘레로(근접 판정은 발밑 원, 탄은 둘레 전체로)
	if mech.has("wrap"):
		var wr := maxf(float(mech["wrap"]), 2.0)
		for s: Dictionary in strikes:
			match str(s.get("shape", "circle")):
				"proj":
					s["count"] = maxi(int(s.get("count", 1)) * 2, 8)
					s["spread"] = 360.0
				"zone", "path", "storm":
					pass
				_:
					s["shape"] = "circle"
					s["at"] = 0.0
					s["aim"] = false
					s["radius"] = maxf(float(s.get("radius", 0.0)), wr)
	# 날림: 근접 판정 → 앞으로 날아가는 탄(값 = 피해 배)
	if mech.has("fly"):
		var fk := float(mech["fly"])
		for i in strikes.size():
			var s: Dictionary = strikes[i]
			var sh := str(s.get("shape", "circle"))
			if sh in ["proj", "zone", "path", "storm"] or spin:
				continue
			var reach := float(s.get("at", 0.0)) + float(s.get("length", 0.0)) + float(s.get("radius", 0.0))
			strikes[i] = {"t": s.get("t", 0.0), "shape": "proj", "count": 1, "spread": 0.0, "speed": 17.0,
				"range": maxf(8.0, reach * 1.8), "width": clampf(float(s.get("radius", s.get("width", 1.6))), 1.2, 3.0),
				"pierce": -1, "mul": float(s.get("mul", 1.0)) * fk, "knock": float(s.get("knock", 0.3)),
				"style": str(d.get("fly_style", "rune_wave")), "flown": sh}
	# 갈라짐: 탄은 수를 곱하고 부채꼴을 넓힘, 근접은 판정을 좌우로 나눔(한 갈래 피해 −35%는 mods.split.cost_mul)
	if mech.has("split"):
		var n := clampi(int(roundf(float(mech["split"]))), 2, 5)
		var extra: Array = []
		for s: Dictionary in strikes:
			match str(s.get("shape", "circle")):
				"proj":
					s["count"] = mini(int(s.get("count", 1)) * n, 15)
					s["spread"] = minf(float(s.get("spread", 0.0)) + 14.0 * (n - 1), 360.0)
				"zone", "path", "storm":
					pass
				_:
					if spin:
						continue
					for j in range(1, n):
						var c: Dictionary = s.duplicate(true)
						var side := 1.0 if j % 2 == 1 else -1.0
						c["turn"] = side * (18.0 + 10.0 * n) * ceilf(j / 2.0)
						c["split_of"] = true
						extra.append(c)
		strikes.append_array(extra)
	# 꿰뚫음·튕김·되돌아옴·터짐: 탄은 탄 칸으로
	for s: Dictionary in strikes:
		if str(s.get("shape", "")) != "proj":
			continue
		if mech.has("pierce") and int(s.get("pierce", 0)) >= 0:
			s["pierce"] = int(s.get("pierce", 0)) + int(roundf(float(mech["pierce"])))
		if mech.has("bounce"):
			s["bounce"] = int(s.get("bounce", 0)) + int(roundf(float(mech["bounce"])))
		if mech.has("return") and not bool(s.get("back", false)):
			s["back"] = true
			s["back_mul"] = float(s.get("mul", 1.0)) * float(mech["return"])
		if mech.has("pop") and float(s.get("explode_r", 0.0)) <= 0.0:
			s["explode_r"] = 2.2
			s["explode_mul"] = float(s.get("mul", 1.0)) * float(mech["pop"]) * 2.0
			s["explode_delay"] = POP_DELAY   # 박힌 화살이 반 박자 뒤 터짐(룬 엮기 1판 「갈래바람」)
			# 꿰뚫거나 튀거나 돌아오는 탄은 처음 맞힌 자리에서 한 번만 터지고 제 길을 끝까지 감(전에는 거기서 사라져 스킬이 약해졌음)
			if int(s.get("pierce", 0)) != 0 or int(s.get("bounce", 0)) > 0 or bool(s.get("back", false)):
				s["explode_once"] = true
		if mech.has("seek"):
			s["seek"] = true
		if mech.has("leave"):
			s["leave"] = float(mech["leave"])
	# 터짐 + 장판(문자) = 장판이 사라질 때 그 자리에서 터짐(룬 엮기 1판 「뇌전 각인」, g1.3.387). 몫은 근접 터짐과 같은 셈(판정 배 합 × 돌 값).
	if mech.has("pop"):
		var pop_sum := 0.0
		for s: Dictionary in strikes:
			if not bool(s.get("split_of", false)) and not bool(s.get("uniq", false)):
				pop_sum += float(s.get("mul", 1.0))
		for s: Dictionary in strikes:
			if str(s.get("shape", "")) == "zone" and (s.get("end_hit", {}) as Dictionary).is_empty():
				s["end_hit"] = {"radius": maxf(float(s.get("r", 2.4)), 2.4), "mul": pop_sum * float(mech["pop"]), "knock": 0.8, "launch": 0.4,
					"look": "rune_pop"}
				break
	# 커짐
	var rk := 1.0 + float(acc["r"])
	d["size_k"] = float(d.get("size_k", 1.0)) * rk
	if rk != 1.0:
		for s: Dictionary in strikes:
			_scale(s, rk)
		if d.has("trail"):
			_scale(d["trail"], rk)
	# 늘어남: 탄 수 · 장판 최대 수 · 튕김 수, 근접은 마지막 판정 뒤로 한 번 더(앞으로 이어서)
	var cnt := int(acc["count"])
	if cnt > 0:
		var more_melee := 0
		for s: Dictionary in strikes:
			match str(s.get("shape", "circle")):
				"proj":
					if int(s.get("bounce", 0)) > 0:
						s["bounce"] = int(s["bounce"]) + cnt
					else:
						s["count"] = mini(int(s.get("count", 1)) + cnt, 15)
						if float(s.get("spread", 0.0)) <= 0.0:
							s["spread"] = 6.0 * int(s["count"])
				"zone":
					s["max"] = int(s.get("max", 1)) + cnt
				"storm":   # 멸망의 화살비: 기둥 화살이 늘어남
					if s.get("pillars") is Dictionary:
						s["pillars"]["n"] = int(s["pillars"].get("n", 5)) + cnt
				_:
					more_melee = cnt
		if more_melee > 0 and not spin:
			d["more"] = more_melee
	d["strikes"] = strikes


static func _scale(s: Dictionary, k: float) -> void:
	for key: String in SIZE_KEYS:
		if s.has(key):
			s[key] = float(s[key]) * k
	for sub: String in ["snap", "then", "star", "end_hit", "pillars", "strings", "end", "letter"]:   # 덫 터짐·이어 판정·별 터짐·마지막 한 줄기·기둥 화살·빛 줄·큰 진(징검다리)·글자(온글)
		if s.get(sub) is Dictionary:
			_scale(s[sub], k)


## 사람이 읽는 한 줄(스킬 창 자세히): "진화 이름 · 남김 3초 · 잿불"
static func summary(d: Dictionary, mods_cfg: Dictionary) -> String:
	var parts: Array = []
	if str(d.get("evo_name", "")) != "":
		parts.append(str(d["evo_name"]))
	var mech: Dictionary = d.get("mech", {})
	for m: String in mech:
		var row: Dictionary = mods_cfg.get(m, {})
		parts.append(str(row.get("name", m)))
	if str(d.get("elem", "")) != "":
		parts.append(str((mods_cfg.get(str(d["elem"]), {}) as Dictionary).get("name", d["elem"])))
	return " · ".join(parts)
