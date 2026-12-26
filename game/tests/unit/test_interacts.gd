extends TestCase
## 탐험 상호작용(g1.3.126): 같은 보물상자 대신 곳마다 다른 그릇·주검·비석·제단·잔해·우리, 그리고 연계.


func _run(w: World, cmd: PlayerCmd, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		out.append_array(w.events.drain())
	return out


func _first(evs: Array[Dictionary], kind: StringName) -> Dictionary:
	for e in evs:
		if e["kind"] == kind:
			return e
	return {}


func _world(id := "ash_01") -> World:
	var w := World.new(default_data(), 1, id)
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _use(w: World, id: String, sec := 4.0) -> Array[Dictionary]:
	var i := w.inter.index_of(id)
	var cmd := PlayerCmd.new()
	cmd.use_id = i
	cmd.presses[&"interact"] = true
	var evs := _run(w, cmd, 0.05)
	evs.append_array(_run(w, PlayerCmd.new(), sec))
	return evs


func test_items_vary_by_place() -> void:
	var looks := {}
	var counts := {}
	var all: Array[Dictionary] = []
	for sheet: String in GameData.field():   # 큰 들판 아홉 장
		all.append_array(Interacts.items_of(default_data().map(sheet)))
	for it in all:
		counts[it["what"]] = int(counts.get(it["what"], 0)) + 1
		if it["what"] == "cache":
			looks[it["look"]] = true
	check(int(counts.get("cache", 0)) >= 4 and looks.size() >= 4, "들판 그릇 모양이 넷 이상 다름 %s" % str(looks.keys()))
	check(int(counts.get("remains", 0)) >= 4, "주검·짐 뒤지기 %d" % int(counts.get("remains", 0)))
	check(int(counts.get("stele", 0)) >= 3, "꺼진 비석 %d" % int(counts.get("stele", 0)))
	check(int(counts.get("rubble", 0)) >= 2 and int(counts.get("cage", 0)) >= 2, "잔해·우리")
	check(int(counts.get("altar", 0)) >= 5, "룬 제단 다섯 넘게(같은 상자 모양이 아니라 제단)")
	var cache_n := int(counts.get("cache", 0))
	var other := all.size() - cache_n
	check(other >= 12, "그릇 말고 다른 상호작용 12곳 이상(설계안 v2 7-2): %d" % other)
	# 던전마다 그 땅의 그릇 모양 + 찾을 것
	for mid: String in ["dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		var m := default_data().map(mid)
		var its := Interacts.items_of(m)
		var c := 0
		var look := ""
		for it in its:
			if it["what"] != "cache":
				c += 1
			else:
				look = str(it["look"])
		check(c >= 4, "%s 상호작용 %d곳" % [mid, c])
		check(look == str(Interacts.CACHE_BY_THEME[m.theme]), "%s 그릇 = %s" % [mid, look])


func test_remains_and_stele_altar_chain() -> void:
	var w := _world()
	var rem := w.inter.items[w.inter.index_of("w_rem_well")]
	w.player.place(w.nav.nearest_walkable(rem["pos"] + Vector2(2.0, 0), 3.0))
	var xp0 := w.player.xp
	var evs := _use(w, "w_rem_well")
	var d := _first(evs, &"interact_done")
	check(not d.is_empty() and str(d["text"]) != "", "주검을 뒤지면 사연 한 장")
	check(w.player.xp > xp0, "작은 보상(경험치)")
	check(w.inter.is_done(rem), "한 번만")
	# 비석 둘 탁본 → 룬 제단 축복이 세짐(연계)
	for sid: String in ["w_stele_mill", "w_stele_king"]:
		var st := w.inter.items[w.inter.index_of(sid)]
		w.player.place(w.nav.nearest_walkable(st["pos"] + Vector2(1.5, 1.5), 3.0))
		evs = _use(w, sid)
		check(not _first(evs, &"interact_done").is_empty(), "%s 탁본" % sid)
	check(w.inter.rubbings("ash_01") == 2, "탁본 2장")
	var al := w.inter.items[w.inter.index_of("w_altar_mill")]
	w.player.place(w.nav.nearest_walkable(al["pos"] + Vector2(2.0, 1.0), 3.0))
	evs = _use(w, "w_altar_mill")
	d = _first(evs, &"interact_done")
	check(not d.is_empty(), "룬 제단 축복")
	if not d.is_empty():
		check(absf(float(d["buff"]) - 0.2) < 0.001, "탁본 2장만큼 축복이 셈(0.1 + 0.05×2 = %.2f)" % float(d["buff"]))
	check(w.player.buff_t > 30.0 and w.player.buff_dmg > 0.19, "공격력 강화가 걸림")


func test_move_cancels_and_guard_blocks() -> void:
	var w := _world()
	var rem := w.inter.items[w.inter.index_of("f_rem2")]
	w.player.place(w.nav.nearest_walkable(rem["pos"] + Vector2(1.5, 0), 3.0))
	var cmd := PlayerCmd.new()
	cmd.use_id = w.inter.index_of("f_rem2")
	cmd.presses[&"interact"] = true
	_run(w, cmd, 0.4)
	check(w.inter.use_i >= 0, "손 쓰는 중")
	var mv := PlayerCmd.new()
	mv.move_pressed = true
	mv.move_held = true
	mv.cursor = w.player.pos + Vector2(4, 0)
	var evs := _run(w, mv, 0.1)
	check(not _first(evs, &"interact_cancel").is_empty() and not w.inter.is_done(rem), "움직이면 끊기고 다시 할 수 있음")
	# 정예가 지키는 그릇: 곁에 적이 있으면 안 열림
	var cache := w.inter.items[w.inter.index_of("w_elite_orch")]
	w.player.place(w.nav.nearest_walkable(cache["pos"] + Vector2(1.5, 1.5), 3.0))
	w.add_enemy("husk", w.nav.nearest_walkable(cache["pos"] + Vector2(-4, 0), 4.0))
	evs = _use(w, "w_elite_orch", 1.0)
	check(not _first(evs, &"interact_guarded").is_empty() and not w.inter.is_done(cache), "지키는 무리가 있으면 안 열림")


func test_rubble_reveals_and_cage_frees() -> void:
	var w := _world()
	var hid := w.inter.items[w.inter.index_of("w_hid_house")]
	check(not w.inter.is_open_to_use(hid), "잔해 밑 그릇은 처음엔 숨음")
	var rub := w.inter.items[w.inter.index_of("w_rub_house")]
	w.player.place(w.nav.nearest_walkable(rub["pos"] + Vector2(2.2, 0.5), 3.0))
	var evs: Array[Dictionary] = []
	for k in 6:
		var cmd := PlayerCmd.new()
		cmd.attack_pressed = true
		cmd.attack_held = true
		cmd.cursor = rub["pos"]
		cmd.stand_held = true
		evs.append_array(_run(w, cmd, 0.05))
		evs.append_array(_run(w, PlayerCmd.new(), 0.7))
		if w.inter.is_done(rub):
			break
	check(not _first(evs, &"interact_hit").is_empty(), "평타가 잔해에 닿음")
	var b := _first(evs, &"interact_broken")
	check(not b.is_empty() and "w_hid_house" in (b["reveals"] as Array), "잔해를 부수면 밑의 그릇이 드러남")
	check(w.inter.is_open_to_use(hid), "드러난 그릇을 열 수 있음")
	# 우리: 부수면 야영지 사람(after)이 나타날 자리(freed)에 적힘
	w = _world("ash_07")
	w.inter.finish_for_test(w, "cage_stockade")
	check(w.is_freed("cage_stockade"), "우리를 부수면 갇힌 사람이 풀려남")


## g1.3.180 룬 글자는 정해진 곳에서 확정으로(runes.json letters.*.get): 비석 탁본 · 룬 제단 · 네임드 · 보스 · 세라.
func test_letters_found_at_fixed_places() -> void:
	var w := _world("ash_07")
	var g := w.player.growth
	g.set_open_all(false)
	w.letter_found("stele", {"id": "c_stele_none"})
	check(g.glyphs.is_empty(), "다른 비석은 글자 없음")
	# 정해진 비석(stele_stockade = 살별)만 글자를 준다
	for sid: String in ["stele_stockade"]:
		var st := w.inter.items[w.inter.index_of(sid)]
		w.player.place(w.nav.nearest_walkable(st["pos"] + Vector2(1.5, 1.5), 3.0))
		var evs := _use(w, sid)
		var gl := _first(evs, &"glyph_gained")
		check(str(gl.get("id", "")) == "salbyeol" and g.glyphs == ["salbyeol"], "목책에 쌓인 비석 조각 = 살별")
		check(str(gl.get("form", "")) == "낙성", "파수꾼 손의 살별 = 낙성")
	# 같은 글자를 두 번 주지 않는다
	w.letter_found("stele", {"id": "stele_stockade"})
	eq(g.glyphs.size(), 1, "같은 글자는 한 번")
	# 지도가 다르면 안 준다: 묘소 보스의 살은 들판 보스에게서 나오지 않는다
	w.letter_found("boss", {})
	check(not g.glyphs.has("sal"), "다른 지도의 보스 글자는 없음")
	# 세라: 야영지에서 E 칸이 열린 레벨이 되면
	w.letter_found("sera", {})
	check(g.glyphs.has("jat"), "세라의 첫 글자 = 잣")
	# 배우기 → E에 끼우기 → 쓸 수 있음
	w.player.set_level(12, 0.0)
	var pool := w.data.skill_pool("berserker")
	check(g.learn(&"jat", pool["jat"]) and g.learn(&"salbyeol", pool["salbyeol"]), "찾은 글자 배우기")
	check(w.player.skill_usable(&"skill_e") and w.player.skill_usable(&"skill_r"), "E·R 칸을 쓸 수 있음")


## 세라는 야영지 안에서, E 칸이 열린 레벨부터 첫 글자를 건넨다(그 전엔 주지 않음).
func test_sera_letter_needs_camp_and_level() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	var g := w.player.growth
	g.set_open_all(false)
	w.player.teleport(w.map.spawn)
	_run(w, PlayerCmd.new(), 0.1)
	check(w.in_camp(), "시작 자리 = 야영지")
	check(g.glyphs.is_empty(), "1레벨엔 글자 없음")
	w.player.set_level(g.unlock_level(&"skill_e"), 0.0)
	var evs := _run(w, PlayerCmd.new(), 0.1)
	check(str(_first(evs, &"glyph_gained").get("id", "")) == "jat", "E 칸 레벨 + 야영지 = 세라의 잣")


## 글자마다 얻는 곳이 그 지도에 실제로 있다(비석 id · 룬 제단 · 네임드 · 보스 표식).
func test_every_letter_place_exists() -> void:
	var data := default_data()
	var letters: Dictionary = data.runes.get("letters", {})
	for lid: String in letters:
		if lid.begins_with("_"):
			continue
		var gt: Dictionary = (letters[lid] as Dictionary).get("get", {})
		var how := str(gt.get("how", ""))
		check(how in ["sera", "stele", "altar", "named", "boss"], "%s 얻는 길 %s" % [lid, how])
		if how == "sera":
			continue
		var m := data.map(str(gt.get("map", "")))
		check(m != null, "%s 지도 %s" % [lid, gt.get("map", "")])
		if m == null:
			continue
		var ok := false
		match how:
			"stele", "altar":
				for it in Interacts.items_of(m):
					if str(it["what"]) == how and (not gt.has("id") or str(it["id"]) == str(gt["id"])):
						ok = true
			"named", "boss":
				for fm: MapDef in [m, data.map(m.id + "_f2")]:   # 던전은 두 층(보스는 아래층)
					if fm == null:
						continue
					for mk in fm.markers:
						if str(mk.get("type", "")) == "reward" and str(mk.get("reward", "")) == how:
							ok = true
		check(ok, "%s: %s에 %s가 있음" % [lid, m.id, how])


## 지적 3·7번: 잔해 앞에서 G = 칼질이 아니라 손으로 치움, 큰 잔해 가장자리에 붙어 서도 G가 닿음.
func test_key_on_rubble_clears_by_hand_without_swing() -> void:
	var w := _world()
	var rub := w.inter.items[w.inter.index_of("w_rub_house")]
	# 잔해 가운데에서 3.5m 넘게, 가장자리에서는 3.5m 안
	var spot := w.nav.nearest_walkable(rub["pos"] + Vector2(3.9, 0.0), 1.0)
	w.player.place(spot)
	var cmd := PlayerCmd.new()
	cmd.presses[&"interact"] = true
	var evs := _run(w, cmd, 0.05)
	evs.append_array(_run(w, PlayerCmd.new(), 4.0))
	check(_first(evs, &"interact_none").is_empty(), "곁에 살필 것이 없다고 하지 않음(가운데 %.1fm)" % spot.distance_to(rub["pos"]))
	eq(_count_kind(evs, &"swing"), 0, "G로는 칼을 휘두르지 않음")
	check(not _first(evs, &"interact_start").is_empty(), "손으로 치우기 시작")
	check(w.inter.is_done(rub), "다 치우면 부서진 것과 같음(밑의 것이 드러남)")


func _count_kind(evs: Array[Dictionary], k: StringName) -> int:
	var n := 0
	for e in evs:
		if e["kind"] == k:
			n += 1
	return n


## 탐험 물건 모양 크기(g1.3.179, 성훈 님 지적 30번 「원석 창고에서 주인공·적이 바닥에 파묻혀 머리만 보임」):
## 납작한 모델(묘석 판)을 높이 1.5m로 맞추면 너비 41m 판이 방을 덮었다. 조각마다 다 지은 크기가 4m·3m 안이어야 한다.
func test_interact_look_parts_fit() -> void:
	var kit := EnvKit.new()
	for look: String in InteractLooks.LOOKS:
		for p: Array in InteractLooks.LOOKS[look]:
			if str(p[0]).begins_with("@"):
				continue   # 코드로 빚은 종(CryptView.bell)
			var bb: AABB = kit.aabb(str(p[0]))
			var size := float(p[3])
			var base_w := maxf(bb.size.x, bb.size.z)
			var w := size * base_w / bb.size.y if size > 0.0 else -size
			var h := size if size > 0.0 else bb.size.y * (-size / base_w)
			check(w <= 4.0 and h <= 3.0, "%s의 %s: 너비 %.1fm · 높이 %.1fm" % [look, p[0], w, h])


## 손을 쓰는 동안 같은 키를 여러 번 눌러도 끝까지 간다(g1.3.336, 수도원 봇이 찾음: 0.6초마다 누르면 끝내 안 열렸다).
func test_mashing_the_key_still_finishes() -> void:
	var w := World.new(default_data(), 1, "monastery_01")
	var it: Dictionary = w.inter.items[w.inter.index_of("m_tent_rem")]
	w.player.place(w.nav.nearest_walkable((it["pos"] as Vector2) + Vector2(1.2, 0.0), 2.0))
	var c := PlayerCmd.new()
	for i in 240:
		if i % 12 == 0:
			c.presses[&"interact"] = true
		w.step(c)
		c.clear_presses()
	check(w.inter.is_done(it), "0.2초마다 눌러도 다 뒤진다")


## 부수기 전의 우리·잔해 둘레를 걸어 지나갈 수 있다(12-24, 수도원 부엌에서 우리와 웅크린 재 사람 틈에 끼어 못 나왔다).
func test_walk_past_unbroken_things() -> void:
	for id: String in ["monastery_01", "dungeon_01", "bulwark_01", "ash_07"]:
		var w := _world(id)
		w.player.set_level(60, 0.0)   # 레벨 문턱이 밀어내지 않게
		for it in w.inter.items:
			if not (str(it["what"]) in Interacts.BREAK):
				continue
			var at: Vector2 = it["pos"]
			for k in 8:
				var a := w.nav.nearest_walkable(at + Vector2.from_angle(TAU * k / 8.0) * 1.7, 1.0)
				var b := w.nav.nearest_walkable(at - Vector2.from_angle(TAU * k / 8.0) * 4.0, 1.5)
				if a == Vector2.INF or b == Vector2.INF or w.nav.path_length(a, b) <= 0.0 or w.nav.path_length(a, b) > 14.0:
					continue
				w.player.place(a)
				var cmd := PlayerCmd.new()
				cmd.cursor = b
				for i in 240:
					cmd.move_held = true
					cmd.move_pressed = i % 20 == 0
					w.step(cmd)
				check(w.player.pos.distance_to(b) < 1.0, "%s %s 옆을 지나감(%d쪽): %s → %s, 선 자리 %s" % [id, it["id"], k, a, b, w.player.pos])
				w.events.drain()


## 사람 사이로 걷기(g1.3.70x): 아직 오지 않은 사람은 막지 않고, 서 있는 사람은 비켜 돌아간다(정면으로 닿아 제자리에 서지 않게).
func test_walk_past_people() -> void:
	var w := World.new(default_data(), 7, "ash_01")
	var tried := 0
	for it: Dictionary in w.inter.items:
		if str(it["what"]) != "npc" or not str(it["id"]) in ["npc:reader_gate", "npc:rope_camp", "npc:sera", "npc:gatekeeper"]:
			continue
		var c: Vector2 = it["pos"]
		for k in 4:
			var v := Vector2.from_angle(0.3 + k * PI / 2.0) * 2.5
			if not w.nav.line_clear(c + v, c - v):
				continue
			tried += 1
			w.player.place(c + v)
			var cmd := PlayerCmd.new()
			for i in 90:
				cmd.clear_presses()
				cmd.move_held = true
				cmd.move_pressed = i == 0
				cmd.cursor = c - v
				w.step(cmd)
			check(w.player.pos.distance_to(c - v) < 0.6, "%s 곁을 지나감 (방향 %d, 남은 %.1fm)" % [it["id"], k, w.player.pos.distance_to(c - v)])
	check(tried >= 6, "지나가 본 길 %d" % tried)
