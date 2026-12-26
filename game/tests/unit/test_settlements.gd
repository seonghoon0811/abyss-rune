extends TestCase
## 야영지 밖 거점·상단·떠돌이(g1.3.201~206): 가는 길이 이어짐 · 부탁이 풀리면 바뀌는 것 · 불 지키기 · 자리 옮기기 · 만남 셈 · 귀환지 · 저장.

const SOLVED := {"q_s03": "ash_05", "q_s22": "ash_03", "q_s02": "under_01", "q_s21": "under_01"}


func _world(id := "ash_01", mobs := false) -> World:
	World.spawn_default = mobs
	var w := World.new(default_data(), 3, id)
	World.spawn_default = false
	return w


func _run(w: World, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec * 60.0):
		w.step(PlayerCmd.new())
		out.append_array(w.events.drain())
	return out


func _has(evs: Array[Dictionary], type: StringName) -> bool:
	return not _first(evs, type).is_empty()


func _first(evs: Array[Dictionary], type: StringName) -> Dictionary:
	for e in evs:
		if e["kind"] == type:
			return e
	return {}


func _item(w: World, id: String) -> Dictionary:
	var i := w.inter.index_of(id)
	return w.inter.items[i] if i >= 0 else {}


func _reach(w: World, to: Vector2, near := 2.4) -> bool:
	var a := w.nav.nearest_walkable(w.map.spawn, 3.0)
	var b := w.nav.nearest_walkable(to, near)
	if a == Vector2.INF or b == Vector2.INF:
		return false
	var path := w.nav.find_path(a, b)
	return not path.is_empty() and path[path.size() - 1].distance_to(b) < 0.8


## 있는 사람·물건·표식에 모두 걸어갈 수 있나(부탁을 풀기 전과 푼 뒤 · 옮겨 다니는 자리마다).
func test_everyone_reachable() -> void:
	for id: String in ["ash_01", "ash_02", "ash_03", "ash_05", "ash_06", "ash_07", "under_01"]:
		World.release_made()   # 앞 지도를 놓는다(메모리)
		var w := _world(id)
		for step in 2:
			for it in w.inter.items:
				if it["what"] == "npc" or it.has("site") or it["id"] in ["f_brazier", "w_letter", "f_hid3"]:
					if bool(it["away"]) and it.has("group") and str(it["group"]) == "":
						continue
					check(_reach(w, it["pos"], 2.0 + float(it.get("wide", 0.0))), "%s %s에 걸어갈 수 있음 %s(단계 %d)" % [id, it["id"], it["pos"], step])
			for mk in w.map.markers_of("settle"):
				if mk.has("home"):
					check(_reach(w, MapShape._vec(mk["home"], "", PackedStringArray()), 1.0), "%s 귀환 자리" % mk["id"])
			for gid: String in w.map.groups:
				for at: Vector2 in w.map.groups[gid]:
					check(_reach(w, at), "%s 자리 %s" % [gid, at])
			for f: String in SOLVED:
				w.set_flag(f)
			_run(w, 0.05)


func test_gates_open_when_solved() -> void:
	for row: Array in [["ash_03", "q_s22"], ["under_01", "q_s02"]]:
		var w := _world(row[0])
		var at := Vector2.INF
		for gt in w.map.gates:
			if str(gt["open"]) == row[1]:
				at = Vector2(float(gt["at"][0]), float(gt["at"][1]))
		check(not w.nav.walkable(at), "%s: 부탁 전엔 잔해가 막음" % row[1])
		w.set_flag(row[1])
		check(w.nav.walkable(at), "%s: 푼 뒤 길이 열림" % row[1])


func test_light_grows_and_keeps_out() -> void:
	var w := _world("ash_02")
	var mk: Dictionary = w.map.markers_of("settle")[0]
	var edge := MapDef.marker_pos(mk) + Vector2(0.0, 16.0)
	var before := w.places.light_r(mk)
	check(not w.places.in_light(edge), "부탁 전 등탑 빛은 담까지 닿지 않음")
	w.set_flag("q_s03")
	check(w.places.light_r(mk) > before and w.places.in_light(edge), "화로가 살아나면 담 밖까지")


func test_vigil_done_and_failed() -> void:
	var w := _world("ash_05", true)
	w.player.growth.level = 14   # 이 구역에 맞는 레벨(g1.3.240 문턱)
	w.player.hp_max = 5000.0     # 레벨만 올려 생명은 1레벨 그대로 — 여기서는 불 지키기 규칙만 본다
	var it := _item(w, "f_brazier")
	var at: Vector2 = it["pos"]
	w.enemies.clear()
	w.player.place(w.nav.nearest_walkable(at + Vector2(0, 5.0), 4.0))
	w.places.start_vigil("brazier", at)
	var evs := _run(w, 3.0)
	check(_has(evs, &"vigil_started") and not w.places.vigil.is_empty(), "불 지키기 시작")
	check((w._packs.get(Settlements.PACK_VIGIL, []) as Array).size() >= 3, "첫 물결이 몰려옴")
	# 멀리 달아나면 꺼진다
	w.player.place(w.map.spawn)
	evs = _run(w, 5.0)
	check(_has(evs, &"vigil_failed") and not w.flags.has("q_s03"), "멀어지면 꺼지고 조건은 안 켜짐")
	# 다시 붙여 끝까지
	w.player.place(w.nav.nearest_walkable(at + Vector2(0, 5.0), 4.0))
	w.places.start_vigil("brazier", at)
	evs = []
	for i in 42:
		w.player.hp = w.player.hp_max
		evs.append_array(_run(w, 1.0))
	check(_has(evs, &"vigil_done") and w.flags.has("q_s03"), "40초를 버티면 화로가 살아난다")
	check(bool(w.inter.done.get(w.inter.key_of(it), false)), "살아난 화로는 다시 집히지 않는다")
	check(_has(evs, &"place_solved"), "풀림 소식")


func test_quest_items_and_talk() -> void:
	var w := _world()
	w.set_flag("item_dispatch")
	check(not w.flags.has("q_s22"), "편지 통을 주운 것만으로는 안 풀림(건네는 장면 = test_quests)")
	w.set_flag("q_s22")
	check(NpcTalk.greet(w.data.person("kael"), w, "kael") != "", "푼 뒤 인사말")
	for f: String in ["rub_1", "rub_2"]:
		w.set_flag(f)
	check(not w.flags.has("q_s21_ready"), "탁본 둘로는 모자람")
	w.set_flag("rub_3")
	check(w.flags.has("q_s21_ready"), "탁본 셋이면 건넬 수 있음")


## 모든 조건 이름이 실제로 켜질 수 있나(오타로 영영 안 풀리는 일 막기).
func test_every_condition_has_a_source() -> void:
	var d := default_data()
	var made := {"fading_gone": true, Prologue.DONE: true}   # 프롤로그는 이야기 규칙(Prologue.finish)이 켠다
	for q: String in d.quests["quests"]:   # 이야기 퀘스트와 그 단계(Quests가 켠다)
		made[q] = true
		made["later:" + q] = true   # 끝낸 메인도 야영지에 다녀오면 켜진다
		for i in (d.quests["quests"][q]["steps"] as Array).size():
			made["%s.%d" % [q, i + 1]] = true
	for sid: String in d.quests["scenes"]:   # 들은 이야기가 켜는 조건
		made[str((d.quests["scenes"][sid] as Dictionary).get("set", ""))] = true
	for f: Dictionary in d.quests["favors"]:   # 끝난 부탁은 야영지에 다녀오면 뒷이야기 조건을 켠다
		if f.has("title"):
			made["later:" + str(f["flag"])] = true
	for g: String in d.settlements["all"]:
		made[g] = true
	for v: String in d.settlements["vigils"]:
		made[str(d.settlements["vigils"][v]["flag"])] = true
	for g: String in d.settlements["wanderers"]:
		made["settled:" + g] = true
		if str(d.settlements["wanderers"][g]["task"]) in ["pack", "named", "lamp"]:
			made["w_" + g] = true
	var maps := {}   # 거점이 있는 장과 이야기가 지나는 장(빛 숲처럼 거점 없는 장의 싸움도 조건을 켠다)
	for id: String in d.settlements["maps"]:
		maps[id] = true
	for sid: String in d.quests["scenes"]:
		maps[str(d.quests["scenes"][sid]["map"])] = true
	for q: String in d.quests["quests"]:
		for st: Dictionary in d.quests["quests"][q]["steps"]:
			maps[str(st["map"])] = true
	for id: String in maps:
		for mk in d.map(id).markers:
			if str(mk.get("flag", "")) != "" and str(mk["type"]) != "settle":
				made[str(mk["flag"])] = true
			if str(mk.get("what", "")) == "cage":   # 부순 우리도 조건으로 읽힌다(World.happened)
				made[str(mk["id"])] = true
	for who: Variant in d.npcs:
		for t: Dictionary in d.npcs[who]["topics"]:
			if str(t.get("set", "")) != "":
				made[str(t["set"])] = true
	var used := {}
	for who: Variant in d.npcs:
		for t: Dictionary in (d.npcs[who]["topics"] as Array) + (d.npcs[who]["greet"] as Array):
			for part in str(t.get("need", "")).split("&", false):
				if part.lstrip("!").begins_with("flag:"):
					used[part.lstrip("!").substr(5)] = str(who)
	for key: String in d.settlements["solved"]:
		used[key] = "solved"
	for id: String in d.settlements["maps"]:
		for gt in d.map(id).gates:
			used[str(gt["open"])] = id
	for f: String in used:
		check(made.has(f), "조건 %s(%s)를 켜는 곳이 있음" % [f, used[f]])
	for g: String in d.settlements["wanderers"]:
		check(made.has("w_" + g), "떠돌이 %s의 일을 풀 수 있음" % g)


func test_wanderers_rotate_and_settle() -> void:
	var seen := {}
	var spots := {}
	for id: String in ["ash_01", "ash_02", "ash_06", "ash_03"]:   # 떠돌이는 저마다 제 땅이 있는 장에
		World.release_made()
		_wander(_world(id), seen, spots)
	check(seen.size() == 5, "들판 떠돌이 다섯이 다 나옴: %s" % str(seen.keys()))
	check(spots.size() == 3, "상단이 세 자리를 돎")
	var w := _world("ash_03")
	_wander(w, {}, {})
	check(w.places.meets_of("trapper") >= 3 and not w.flags.has("settled:trapper"), "일을 안 풀면 정착하지 않음")
	w = _world("ash_06")
	_wander(w, {}, {})
	w.set_flag("w_runaway")
	for i in 10:
		w.places.advance()
	check(w.flags.has("settled:runaway"), "세 번 만나고 풀리면 정착")
	check(w.places.site_of("runaway") < 0, "정착한 뒤엔 길에 없음")
	w.load_map("ash_01")
	_run(w, 0.05)
	check(not bool(_item(w, "npc:runaway_home")["away"]), "야영지 대장간에 와 있음")


func _wander(w: World, seen: Dictionary, spots: Dictionary) -> void:
	for i in 30:
		var here := 0
		for gid: String in w.map.groups:
			if w.places.site_of(gid) < 0:
				continue
			if w.places.is_wanderer(gid):
				here += 1
				seen[gid] = true
				w.places.on_meet(gid)
				w.places.on_meet(gid)
			else:
				spots[w.places.site_of(gid)] = true
		check(here <= 1, "떠돌이는 한 번에 하나")
		w.places.advance()


func test_fading_one_leaves_letter() -> void:
	var w := _world("under_01")
	for i in 40:
		if w.places.site_of("fading_one") >= 0 and not w.flags.has("fading_gone"):
			w.places.on_meet("fading_one")
		if w.flags.has("fading_gone") and w.places.site_of("fading_one") >= 0:
			break
		w.places.advance()
	_run(w, 0.05)
	check(w.flags.has("fading_gone"), "두 번 만나면 떠난다")
	check(bool(_item(w, "npc:fading_one")["away"]) and not bool(_item(w, "w_letter")["away"]), "세 번째엔 사람 대신 편지")


func test_porter_pack_and_camp_clear() -> void:
	var w := _world("ash_02", true)
	var hit := false
	for i in 12:
		if w.places.site_of("pinned_porter") >= 0:
			hit = true
			break
		w.places.advance()
	check(hit, "짐꾼이 나옴")
	var pack: Array = w._packs.get(Settlements.PACK_WANDER, [])
	check(pack.size() >= 3, "짐꾼을 에워싼 무리 %d" % pack.size())
	for m: Enemy in pack.duplicate():
		m.hp = 0.0
		w._on_kill(m, Vector2.RIGHT)
		m.alive = false
	check(w.flags.has("w_pinned_porter"), "다 쓰러뜨리면 풀림")
	# 상단이 옮겨 가면 비켜섰던 무리가 다시 선다
	var total := w._pack_specs.size() + w.places._benched.size()
	for i in 6:
		w.places.advance()
		check(w._pack_specs.size() + w.places._benched.size() == total or w._packs.has(Settlements.PACK_WANDER), "무리 수가 보존됨")


func test_home_and_recall_and_save() -> void:
	var w := _world("ash_02")
	w.start_talk("arin", _item(w, "npc:arin")["pos"])
	check(w.choose_home() and w.places.home == "late_village", "늦불 마을을 귀환지로")
	w.end_talk("test")
	w.load_map("ash_01")   # 다른 장에서 귀환해도 고른 마을로
	_run(w, 0.1)
	w._do_recall()
	_run(w, 0.1)
	var hm: Array = GameData.field()["ash_02"]["settle"][0]["home"]
	check(w.map.id == "ash_02" and w.player.pos.distance_to(Vector2(float(hm[0]), float(hm[1]))) < 2.5, "귀환하면 늦불 마을 %s" % w.player.pos)
	w.places.meets["trapper"] = 2
	w.set_flag("q_s22")
	var lamp: Dictionary = w.map.markers_of("lamp")[0]   # 밝힌 등불이 있는 장이면 그 장에서 이어 한다
	w.lit_lamps["ash_02/" + str(lamp["id"])] = true
	w.player.place(w.nav.nearest_walkable(MapDef.marker_pos(lamp), 3.0))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	var w2 := _world()
	w2.load_state(saved)
	_run(w2, 0.05)
	check(w2.places.home == "late_village" and w2.places.meets_of("trapper") == 2 and w2.places.outing == w.places.outing, "저장·이어 하기")
	check(w2.map.id == "ash_02", "등불을 밝힌 장에서 이어 함(%s)" % w2.map.id)
	w2.load_map("ash_03")
	check(w2.nav.walkable(Vector2(615.3, -504.0)), "이어 해도 열린 길")
	w2.load_map("ash_02")
	for gid: String in w.map.groups:
		check(w2.places.site_of(gid) == w.places.site_of(gid), "%s 자리가 그대로" % gid)


func test_rumor_marks_map() -> void:
	var w := _world()
	w.start_talk("lior", w.player.pos)
	var t := w.read_topic("rumor")
	check(t.length() > 10 and not t.contains("{"), "소문 글: %s" % t)
	check(w.places.marks.size() == 1 and w.read_topic("rumor") == t and w.places.marks.size() == 1, "나들이마다 하나")
