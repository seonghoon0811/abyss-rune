extends TestCase
## 야영지 사람과 말 걸기(NPC 상호작용 기준서 v1): 대상 목록·다가가 말 걸기·닫힘·화제 조건·데이터 검사.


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


func _world() -> World:
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _person_item(w: World, who: String) -> Dictionary:
	var i := w.inter.index_of("npc:" + who)
	return w.inter.items[i] if i >= 0 else {}


const CAMP := ["sera", "durgan", "masked", "reader", "gatekeeper", "freed_one", "freed_miner", "freed_digger"]


## 모든 지도에서 말 걸 수 있는 사람: {id: [{name, stays(이야기가 끝나도 그 자리에 있나), map}]}. 지도가 많아 세계를 짓지 않고 자료만 읽는다.
func _people() -> Dictionary:
	var out := {}
	for file: String in DirAccess.get_files_at("res://data/maps"):
		if not file.ends_with(".json"):
			continue
		var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + file))
		for pr: Dictionary in js.get("props", []):
			if str(pr.get("m", "")) == "npc" and pr.has("talk"):
				var who := str(pr["talk"])
				if not out.has(who):
					out[who] = []
				(out[who] as Array).append({"name": str(pr.get("name", "")), "map": file, "stays": not pr.has("until") and not "!" in str(pr.get("after", ""))})
	return out


func test_only_named_people_with_talk() -> void:
	var w := _world()
	var talk := _people()
	for who: String in CAMP:
		check(talk.has(who), "야영지 사람 %s" % who)
	for who: String in talk:
		check(not w.data.person(who).is_empty(), "%s: npcs.json에 있음" % who)
		for at: Dictionary in talk[who]:
			check(str(at["name"]) == str(w.data.person(who).get("name", "")), "%s: 지도(%s) 이름 「%s」 = 데이터 이름" % [who, at["map"], at["name"]])
	for it in w.inter.items:
		if it["what"] == "vault":
			talk["vault"] = []   # 룬 금고 상자(사람이 아닌 시설 — 말 걸기 창을 보관함 모드로 씀)
	for who: Variant in w.data.npcs:
		check(talk.has(str(who)), "npcs.json %s가 지도에 있음" % who)
	var unnamed := 0
	for pr in w.map.props:
		if str(pr.get("m", "")) == "npc" and not pr.has("talk"):
			unnamed += 1
	check(unnamed >= 3, "이름 없는 사람은 말 걸기 없음(혼잣말만) %d명" % unnamed)


func test_absent_people_not_targetable() -> void:
	var w := _world()
	var it := _person_item(w, "freed_one")
	check(not it.is_empty() and not w.inter.is_open_to_use(it), "목책을 되찾기 전엔 풀려난 사람이 없다(집히지 않음)")
	w.set_flag("z8")   # 목책은 들판의 다른 장에 있다(hold.flag)
	w.set_flag("m03_sat")   # 문 앞에서 이름을 대고 불가에 앉은 뒤(g1.3.292)
	_run(w, PlayerCmd.new(), 0.05)
	check(w.inter.is_open_to_use(it), "되찾은 뒤엔 말 걸 수 있다")
	check(w.inter.is_open_to_use(_person_item(w, "sera")), "세라는 처음부터")


func test_click_walks_then_talks_and_closes() -> void:
	var w := _world()
	w.quests.said["m01_start"] = true   # 할 말이 남은 사람은 창보다 그 말이 먼저다(test_quests)
	var it := _person_item(w, "sera")
	var at: Vector2 = it["pos"]
	w.player.place(w.nav.nearest_walkable(at + Vector2(5.0, 1.0), 3.0))
	var cmd := PlayerCmd.new()
	cmd.cursor = at
	cmd.use_id = w.inter.index_of("npc:sera")
	cmd.attack_pressed = true   # 좌클릭(커서 아래 적 없음)
	var evs := _run(w, cmd, 0.05)
	check(_first(evs, &"swing").is_empty(), "사람을 누르면 베지 않는다")
	evs.append_array(_run(w, PlayerCmd.new(), 5.0))
	var t := _first(evs, &"npc_talk")
	check(not t.is_empty(), "걸어가 닿으면 말을 건다")
	if t.is_empty():
		return
	check(str(t["who"]) == "sera" and str(t["greet"]) != "", "인사말이 실린다")
	check(w.player.pos.distance_to(at) <= 2.2, "사람 곁(%.2fm)" % w.player.pos.distance_to(at))
	check(w.talking == "sera" and w.talk_met.has("sera"), "말하는 중 · 만난 사람")
	# 우클릭 이동 = 닫힘
	var mv := PlayerCmd.new()
	mv.move_pressed = true
	mv.move_held = true
	mv.cursor = w.player.pos + Vector2(-8.0, 0.0)
	evs = _run(w, mv, 0.05)
	check(not _first(evs, &"npc_talk_end").is_empty() and w.talking == "", "이동하면 창이 닫힌다")


func test_g_key_and_walk_away() -> void:
	var w := _world()
	var at: Vector2 = _person_item(w, "masked")["pos"]
	w.player.place(w.nav.nearest_walkable(at + Vector2(1.6, 1.6), 3.0))
	var cmd := PlayerCmd.new()
	cmd.presses[&"interact"] = true
	var evs := _run(w, cmd, 0.05)
	evs.append_array(_run(w, PlayerCmd.new(), 1.0))
	check(w.talking == "masked", "G = 가까운 사람에게 말 걸기 (%s)" % w.talking)
	# 멀어지면 닫힘(talk_far) — 순간 이동으로 흉내
	w.player.place(w.nav.nearest_walkable(at + Vector2(9.0, 0.0), 4.0))
	evs = _run(w, PlayerCmd.new(), 0.05)
	check(w.talking == "" and str(_first(evs, &"npc_talk_end").get("why", "")) == "far", "멀어지면 닫힘")


func test_topics_open_by_world_state() -> void:
	var w := _world()
	var sera := w.data.person("sera")
	var before := NpcTalk.topics(sera, w, "sera").size()
	check(NpcTalk.greet(sera, w, "sera").begins_with("왔구나"), "처음 인사")
	w.talk_met["sera"] = true
	check(not NpcTalk.greet(sera, w, "sera").begins_with("왔구나"), "두 번째부터는 다른 인사")
	w.freed[w.data.str_of("world.start_map") + "/z8"] = true
	w.visited["dungeon_01"] = true
	var after := NpcTalk.topics(sera, w, "sera").size()
	check(after == before + 2, "거점 해방·묘소 다녀옴 → 세라 화제 둘 더 (%d → %d)" % [before, after])
	check(NpcTalk.greet(sera, w, "sera").find("풀어 준") >= 0, "해방 뒤 인사말")
	var reader := w.data.person("reader")
	var r0 := NpcTalk.topics(reader, w, "reader").size()
	for k in 5:
		w.records_read["dungeon_01/r%d" % k] = true
	check(NpcTalk.topics(reader, w, "reader").size() == r0 + 1, "기록 다섯 장 → 해독가 새 화제")
	# 읽음 표시
	w.talking = "sera"
	var n0 := NpcTalk.unseen(sera, w, "sera")
	check(w.read_topic("torch") != "", "화제 답")
	check(NpcTalk.unseen(sera, w, "sera") == n0 - 1, "읽으면 새 표시가 줄어든다")
	check(w.read_topic("no_such") == "", "없는 화제는 빈 답")


func test_npc_data_valid() -> void:
	var d := default_data()
	check(d.ok(), "npcs.json 검사 통과: %s" % d.describe_problems())
	var bad := NpcTalk.check({"x": {"name": "a", "greet": [{"need": "first", "text": "t"}], "topics": [{"id": "a", "title": "b", "text": "c", "need": "moon:1"}], "services": ["fly"]}})
	check(bad.size() == 3, "잘못된 데이터 셋 다 잡음(마지막 인사 조건·모르는 조건·모르는 시설): %s" % str(bad))
	var total := 0
	var at := _people()
	for who: Variant in d.npcs:
		total += (d.npcs[who]["topics"] as Array).size()
		# 야영지 사람은 셋 이상, 늘 그 자리에 있는 사람은 하나 이상. 이야기 한 토막 동안만 서 있는 사람은 인사만 있어도 된다(할 말은 장면에서 함)
		var stays := (at.get(str(who), []) as Array).any(func(a: Dictionary) -> bool: return bool(a["stays"]))
		if who != "vault":   # 금고 상자는 화제 없음
			check((d.npcs[who]["topics"] as Array).size() >= (3 if who in CAMP else (1 if stays else 0)), "%s 화제 수" % who)
	check(total >= 35, "화제 %d개" % total)
