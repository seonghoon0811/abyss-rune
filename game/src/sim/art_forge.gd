class_name ArtForge
extends RefCounted
## 기술 진화·룬 변형(g1.3.194, 성훈 님 12-22 14:00 「스킬 진화 형태, 룬에 따라서 바뀐다던지 전부 진행」).
## 몸 기술·룬 글자·낱말 정의 하나에 ① 고른 진화 갈래(balance classes.<직업>.arts.<기술>.evo.<키>)와
## ② 끼운 룬 변형 돌(balance mods.<종류> — 구글 시트 03 「룬변형」 16종)을 입혀 새 정의를 만든다. 원래 정의는 건드리지 않는다.
##
## 진화 줄과 변형 돌은 같은 칸 이름을 쓴다(시트 02 「기술_진화」 2행):
##   mul 피해 배 · cd_mul 대기 배 · cost_add 기력 더함 · r_mul 넓이 배 · count_add 개수 더함 · time 남는 시간 더함(초) ·
##   lumen 룬빛 더함 · speed 빠르기 더함(0.1 = 10% 빨리) · mech "낱말:값 …" · patch 덮어쓸 칸(기술 전용 모양).
## 셈은 곱이 아니라 더함(시트 「기술_진화」 3번): 피해·대기·넓이 배는 (배 − 1)을 모두 더해 1에 얹는다.
##
## mech 낱말(시트 03 룬변형 형상 8 + 진화 전용):
##   fly 날림(근접 판정 → 날아가는 탄, 값 = 피해 배) · leave 남김(친 자리에 장판, 값 = 초) · wrap 두름(몸 둘레로, 값 = 반지름 m) ·
##   link 이음(맞은 적에서 다음 적으로, 값 = 튀는 수) · return 되돌아옴(값 = 돌아올 때 피해 비율) · pop 터짐(끝에서, 값 = 비율) ·
##   split 갈라짐(값 = 갈래 수) · pierce 꿰뚫음(값 = 더 뚫는 수) · echo 메아리(값 = 비율, 같은 판정이 한 번 더) ·
##   bounce 튕김(값 = 수) · seek 쫓음(탄이 가까운 적을 쫓음).
## 속성(ember 잿불 · frost 서리 · bolt 번개 · shadow 그림자)은 맞힐 때 붙는 것: World.skill_rider가 읽는다.
## 기술마다 계열 모양(시트 02 「기술_룬변화」)은 arts.<기술>.fam.<계열>에 진화 줄과 같은 칸으로 적는다(rune 칸은 새기는 글자 이름이라 비움).

const SHAPES := ["fly", "leave", "wrap", "link", "return", "pop", "split", "pierce"]
const ELEMS := ["ember", "frost", "bolt", "shadow"]
const FORMS := ["grow", "more", "last", "quick"]
const SIZE_KEYS := ["radius", "width", "r", "explode_r", "bounce_r"]   ## 커짐(r_mul)이 늘리는 칸 — 앞 거리(at·length·range)는 그대로


## 입힌 정의. evo_keys = 켜진 진화 키(차례대로), stones = 끼운 돌({mod, val}), mods_cfg = balance mods.
static func build(base: Dictionary, evo_keys: Array, stones: Array, mods_cfg: Dictionary) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	var acc := {"mul": 0.0, "cd": 0.0, "r": 0.0, "count": 0, "time": 0.0, "time_k": 0.0, "lumen": 0.0, "cost": 0.0, "speed": 0.0}
	var mech := {}
	var names: Array = []
	var evo: Dictionary = base.get("evo", {})
	for k: Variant in evo_keys:
		var e: Dictionary = evo.get(str(k), {})
		if e.is_empty():
			continue
		add_row(acc, mech, e)
		if e.has("patch"):
			patch(d, e["patch"])
		if str(e.get("name", "")) != "":
			names.append(str(e["name"]))
	var elem := ""
	var elem_v := 0.0
	var fams := {}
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
					elem = kind   # 첫 속성 돌이 빛 색·계열 모양을 정한다(같은 계열 둘이면 값이 더해짐)
				if kind == elem:
					elem_v += v
				fams[kind] = true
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
	if elem != "" and fam is Dictionary and (fam as Dictionary).has(elem):   # 기술마다 계열 모양(시트 기술_룬변화)
		var rr: Dictionary = fam[elem]
		add_row(acc, mech, rr)
		if rr.has("patch"):
			patch(d, rr["patch"])
	_apply(d, acc, mech)
	d["evo_keys"] = evo_keys.duplicate()
	d["evo_name"] = str(names[-1]) if not names.is_empty() else ""
	d["mech"] = mech
	d["elem"] = elem
	d["elem_v"] = elem_v
	return d


## 진화 줄·계열 줄 하나를 더한다.
static func add_row(acc: Dictionary, mech: Dictionary, e: Dictionary) -> void:
	if e.has("mul"):
		acc["mul"] = float(acc["mul"]) + float(e["mul"]) - 1.0
	if e.has("cd_mul"):
		acc["cd"] = float(acc["cd"]) + float(e["cd_mul"]) - 1.0
	if e.has("r_mul"):
		acc["r"] = float(acc["r"]) + float(e["r_mul"]) - 1.0
	acc["count"] = int(acc["count"]) + int(e.get("count_add", 0))
	acc["time"] = float(acc["time"]) + float(e.get("time", 0.0))
	acc["lumen"] = float(acc["lumen"]) + float(e.get("lumen", 0.0))
	acc["cost"] = float(acc["cost"]) + float(e.get("cost_add", 0.0))
	acc["speed"] = float(acc["speed"]) + float(e.get("speed", 0.0))
	var pm := parse_mech(str(e.get("mech", "")))
	for m: String in pm:
		mech[m] = float(mech.get(m, 0.0)) + float(pm[m])


## "leave:3 link:2 pierce" → {leave: 3, link: 2, pierce: 1}
static func parse_mech(s: String) -> Dictionary:
	var out := {}
	for w in s.strip_edges().split(" ", false):
		var pr := w.split(":")
		out[pr[0]] = float(pr[1]) if pr.size() > 1 else 1.0
	return out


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
	d["speed"] = clampf(1.0 + float(acc["speed"]), 0.5, 2.0)
	if float(acc["lumen"]) != 0.0:
		d["gain"] = float(d.get("gain", 0.0)) + float(acc["lumen"])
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
				"zone", "path":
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
			if sh in ["proj", "zone", "path"] or spin:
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
				"zone", "path":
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
		if mech.has("seek"):
			s["seek"] = true
		if mech.has("leave"):
			s["leave"] = float(mech["leave"])
	# 커짐
	var rk := 1.0 + float(acc["r"])
	if rk != 1.0:
		for s: Dictionary in strikes:
			_scale(s, rk)
			if s.has("snap"):
				_scale(s["snap"], rk)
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
				_:
					more_melee = cnt
		if more_melee > 0 and not spin:
			d["more"] = more_melee
	d["strikes"] = strikes


static func _scale(s: Dictionary, k: float) -> void:
	for key: String in SIZE_KEYS:
		if s.has(key):
			s[key] = float(s[key]) * k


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
