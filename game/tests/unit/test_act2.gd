extends TestCase
## 2막 이야기. 남쪽 광산 「깊이 판 자리」(q_m05b)와 부탁 「다 아는 얼굴」(q_s04): 진짜 지도에서 물건을 열고 적을 쓰러뜨려 단계가 넘어가는지 본다.


func _run(w: World, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := PlayerCmd.new()
	for i in int(sec / w.dt):
		w.step(c)
		out.append_array(w.events.drain())
	return out


func _lines_in(evs: Array[Dictionary], sid: String) -> int:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == &"quest_line" and str(e.get("scene", "")) == sid).size()


func _go(w: World, id: String, off := Vector2(1.4, 1.0)) -> void:
	w.player.place(w.nav.nearest_walkable(w.quests.spot(id) + off, 5.0))


## 이 지도의 무리를 치우고, 이 이름표 무리만 남긴다.
func _kill(w: World, pick: Callable) -> int:
	var n := 0
	for e: Enemy in w.enemies.duplicate():
		if e.alive and pick.call(e):
			e.hp = 0.0
			e.drop_dead()
			w.call("_on_kill", e, Vector2.ZERO)
			n += 1
	return n


func _start(mine_free: bool) -> World:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.player.set_level(23, 0.0)
	var q := w.quests
	for id: String in q.cfg["order"]:
		if id != "q_m05b":
			q.done[id] = true
			w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m05b"):
			q.said[sid] = true
	w.set_flag("pro_woke")
	w.set_flag("z8")
	w.freed["ash_07/z8"] = true
	if mine_free:
		w.set_flag("z9")
		w.freed["ash_07/z9"] = true
	q.call("_next")
	return w


func test_mine_quest() -> void:
	for free: bool in [false, true]:
		var w := _start(free)
		var q := w.quests
		check(q.cur == "q_m05b" and str(q.offer().get("who", "")) == "freed_one", "풀려난 사람의 부탁")
		_go(w, "freed_one")
		var evs := _run(w, 40.0)
		check(_lines_in(evs, "m05b_ask") == 4 and w.flags.has("m05b_ask"), "부탁 네 줄 %d" % _lines_in(evs, "m05b_ask"))
		check(q.step == (1 if free else 0), "광산 길을 먼저 뚫었으면 그 할 일은 건너뜀 %d" % q.step)
		if not free:
			w.set_flag("z9")
			w.freed["ash_07/z9"] = true
			_run(w, 0.3)
			check(q.step == 1, "광산 길이 뚫림")
		else:
			_go(w, "freed_miner")
			evs = _run(w, 40.0)
			check(_lines_in(evs, "m05b_miner") == 4, "광부의 길 안내 %d" % _lines_in(evs, "m05b_miner"))
		w.load_map("under_01")
		check(q.target_pos() == q.spot("lamp_u5"), "야영지 등불")
		_go(w, "lamp_u5")
		_run(w, 8.0)
		check(q.step == 2, "등불을 켜면 다음 %d" % q.step)
		w.load_map("dungeon_02")
		check(q.target_pos() == q.spot("m05b_third"), "셋째 갱도 어귀")
		var hidden := w.inter.items.filter(func(it: Dictionary) -> bool: return str(it.get("talk", "")) == "third_miner")
		check(hidden.size() == 1, "갇힌 사람이 지도에 있다")
		_go(w, "m05b_third", Vector2(-1.6, 0.0))
		w.inter.finish_for_test(w, "m05b_third")
		evs = _run(w, 45.0)
		check(q.step == 3 and _lines_in(evs, "m05b_out") == 6, "넷을 만난다 %d" % _lines_in(evs, "m05b_out"))
		World.spawn_default = true
		w.spawn_enabled = true
		w.load_map("dungeon_02_f2")
		World.spawn_default = false
		_go(w, "boss", Vector2(3.0, 0.0))
		check(_kill(w, func(e: Enemy) -> bool: return e.rank == "boss") == 1, "모르크가 하나 있다")
		_kill(w, func(_e: Enemy) -> bool: return true)
		evs = _run(w, 14.0)
		check(q.step == 4 and w.flags.has("item_bottle") and _lines_in(evs, "m05b_mork") == 1, "모르크를 쓰러뜨리면 술병이 나온다 (단계 %d)" % q.step)
		_go(w, "m05b_vein")
		w.inter.finish_for_test(w, "m05b_vein")
		evs = _run(w, 12.0)
		check(w.flags.has("q_m05b") and _lines_in(evs, "m05b_down") == 1, "휘어진 광맥을 뜨면 끝")
		w.spawn_enabled = false
		w.load_map("ash_01")
		_go(w, "freed_one")
		evs = _run(w, 30.0)
		_go(w, "freed_miner")
		evs.append_array(_run(w, 60.0))
		_go(w, "reader")
		evs.append_array(_run(w, 45.0))
		check(_lines_in(evs, "m05b_four") == 2 and _lines_in(evs, "m05b_dan") == 5 and _lines_in(evs, "m05b_frag") == 3, "돌아와서 셋: %d %d %d" % [_lines_in(evs, "m05b_four"), _lines_in(evs, "m05b_dan"), _lines_in(evs, "m05b_frag")])
		check(w.flags.has("m05b_told"), "술병을 돌려줌")


## 톨은 부탁을 들은 뒤에만 서고, 쓰러뜨리면 할 일이 넘어간다. 막힌 옆 갱도는 돌을 깬 뒤 살핀다.
func test_tol_favor() -> void:
	var w := _start(true)
	w.set_flag("q_m05b")
	w.quests.done["q_m05b"] = true
	w.quests.cur = ""
	World.spawn_default = true
	w.spawn_enabled = true
	w.load_map("dungeon_02")
	var tol := func(e: Enemy) -> bool: return e.named_id == "mn_tol"
	check(w.enemies.filter(tol).is_empty(), "부탁 전에는 톨이 없다")
	w.set_flag("m05b_told")
	w.set_flag("s04_ask")
	_go(w, "m05b_tol", Vector2(6.0, 4.0))
	_run(w, 0.5)
	check(w.enemies.filter(tol).size() == 1, "부탁을 들으면 톨이 선다")
	_kill(w, tol)
	_run(w, 0.5)
	check(w.flags.has("s04_tol"), "톨을 쉬게 함")
	w.inter.finish_for_test(w, "x3")
	w.inter.finish_for_test(w, "x3h")
	_run(w, 0.2)
	check(w.flags.has("s04_three"), "갇힌 셋을 살핌")
	World.spawn_default = false
