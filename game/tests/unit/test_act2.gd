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


## 뛰거나 자세를 바꾸느라 안 맞는 틈을 지나, 맞을 수 있을 때까지 기다린다.
func _until_hittable(w: World, e: Enemy) -> void:
	for i in 600:
		w.player.hp = w.player.hp_max
		if e.targetable():
			return
		w.step(PlayerCmd.new())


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
		if id == "q_m05b":
			break   # 뒤 막까지 끝낸 것으로 하면 이 사람들이 야영지를 떠나 있다
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m05b") and scene_before(w, sid, "q_m05b"):
			told(w, sid)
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
		evs.append_array(_run(w, 75.0))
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


## 북쪽 숲 「빛이 따라오는 숲」(q_m05a): 도브 → 약초꾼 → 이벤(말이 끝나야 싸움이 선다) → 끌려온 사람들 → 샘굴의 어미 짐승 → 탁본.
func test_wood_quest() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.player.set_level(24, 0.0)
	var q := w.quests
	for id: String in q.cfg["order"]:
		if id == "q_m05a":
			break   # 뒤 막까지 끝낸 것으로 하면 이 사람들이 야영지를 떠나 있다
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m05a") and scene_before(w, sid, "q_m05a"):
			told(w, sid)
	w.set_flag("pro_woke")
	q.call("_next")
	check(q.cur == "q_m05a" and str(q.offer().get("who", "")) == "reader", "해독가의 부탁")
	_go(w, "reader")
	var evs := _run(w, 45.0)
	check(_lines_in(evs, "m05a_ask") == 5 and w.flags.has("m05a_ask"), "부탁 다섯 줄 %d" % _lines_in(evs, "m05a_ask"))
	w.load_map("wood_01")
	_go(w, "dove")
	evs = _run(w, 50.0)
	check(q.step == 1 and _lines_in(evs, "m05a_dove") == q.lines_of("m05a_dove").size(), "도브 %d" % _lines_in(evs, "m05a_dove"))
	_go(w, "miren")
	evs = _run(w, 45.0)
	check(q.step == 2 and _lines_in(evs, "m05a_herb") == 6, "약초꾼 %d" % _lines_in(evs, "m05a_herb"))
	World.spawn_default = true
	w.spawn_enabled = true
	w.load_map("wood_05")
	World.spawn_default = false
	var iben := func(e: Enemy) -> bool: return e.named_id == "even"
	check(w.enemies.filter(iben).is_empty(), "말을 마치기 전에는 사람이다")
	_kill(w, func(_e: Enemy) -> bool: return true)
	_go(w, "iben", Vector2(4.0, 4.0))
	evs = _run(w, 45.0)
	check(_lines_in(evs, "m05a_meet") == 6 and w.flags.has("m05a_meet"), "이벤과 여섯 줄 %d" % _lines_in(evs, "m05a_meet"))
	_run(w, 1.0)
	check(w.enemies.filter(iben).size() == 1, "말이 끝나면 싸움이 선다")
	_kill(w, func(_e: Enemy) -> bool: return true)
	_run(w, 1.0)
	check(q.step == 3 and w.flags.has("m05a_iben"), "이벤을 쓰러뜨림 (단계 %d)" % q.step)
	_go(w, "yorin")
	evs = _run(w, 50.0)
	check(q.step == 4 and _lines_in(evs, "m05a_after") == 4 and _lines_in(evs, "m05a_dove2") == 3, "끌려온 사람들 %d, 도브 %d" % [_lines_in(evs, "m05a_after"), _lines_in(evs, "m05a_dove2")])
	World.spawn_default = true
	w.load_map("spring_01")
	World.spawn_default = false
	_go(w, "v_lamp_mouth")
	_run(w, 1.0)
	check(q.step == 5, "샘굴에 듦 (단계 %d)" % q.step)
	check(_kill(w, func(e: Enemy) -> bool: return e.rank == "boss") == 1, "어미 짐승이 하나 있다")
	_kill(w, func(_e: Enemy) -> bool: return true)
	_run(w, 1.0)
	check(q.step == 6 and w.flags.has("m05a_mother"), "어미 짐승을 쓰러뜨림 (단계 %d)" % q.step)
	_go(w, "spring_carving")
	w.inter.finish_for_test(w, "spring_carving")
	_run(w, 14.0)
	check(w.flags.has("q_m05a"), "탁본을 뜨면 끝")
	w.spawn_enabled = false
	w.load_map("ash_01")
	_go(w, "reader")
	evs = _run(w, 45.0)
	check(_lines_in(evs, "m05a_frag") == q.lines_of("m05a_frag").size(), "해독가에게 보인다 %d" % _lines_in(evs, "m05a_frag"))


func test_wood_people_come_home() -> void:
	# 메인을 끝내고 야영지에 다녀오면 도브는 움막에, 요린은 언니 곁에 있다(메인·풀어 준 일에는 later:가 안 켜져 아무도 안 돌아오던 결함)
	var w := World.new(default_data(), 1, "wood_01")
	for k: String in ["m05a_dove", "m05a_iben", "m05a_woke", "q_m05a"]:
		w.set_flag(k)
	var home := func(who: String) -> bool:
		return w.map.props.any(func(p: Dictionary) -> bool: return str(p.get("talk", "")) == who and w.shown(p))
	check(not home.call("dove_home") and not home.call("yorin_after"), "끝내자마자 와 있지는 않다")
	w.places.advance()
	check(home.call("dove_home") and home.call("yorin_after") and home.call("miren_after"), "야영지에 다녀오면 돌아와 있다")


## 사슬 황무지 「사슬 왕의 장부」(q_m05c): 줄지기 → 문간의 서기 → 숨을 재는 방 → 가르드(말뚝마다 덜 아프다) → 장부를 읽고 태움 → 줄마루 → 야영지.
func test_chain_quest() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.player.set_level(26, 0.0)
	var q := w.quests
	for id: String in q.cfg["order"]:
		if id == "q_m05c":
			break   # 뒤 막까지 끝낸 것으로 하면 이 사람들이 야영지를 떠나 있다
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m05c") and scene_before(w, sid, "q_m05c"):
			told(w, sid)
	for f: String in ["pro_woke", "z8", "z9", "bren_down", "m03_in", "m03_sat"]:
		w.set_flag(f)
	w.freed["ash_07/z8"] = true
	q.call("_next")
	check(q.cur == "q_m05c" and str(q.offer().get("who", "")) == "freed_one", "풀려난 사람의 부탁")
	_go(w, "freed_one")
	var evs := _run(w, 60.0)
	check(_lines_in(evs, "m05c_ask") == 6, "부탁 여섯 줄 %d" % _lines_in(evs, "m05c_ask"))
	w.load_map("chain_01")
	_go(w, "rope_keeper")
	evs = _run(w, 60.0)
	check(q.step == 1 and _lines_in(evs, "m05c_rope") == 6, "줄지기 %d" % _lines_in(evs, "m05c_rope"))
	World.spawn_default = true
	w.spawn_enabled = true
	w.load_map("chain_05")
	World.spawn_default = false
	_kill(w, func(_e: Enemy) -> bool: return true)
	_go(w, "clerk", Vector2(-3.0, 4.0))
	evs = _run(w, 40.0)
	check(w.flags.has("m05c_clerk") and _lines_in(evs, "m05c_clerk") == 6, "서기 여섯 줄 %d" % _lines_in(evs, "m05c_clerk"))
	check(_kill(w, func(e: Enemy) -> bool: return e.faction == "raiders") >= 7, "문간의 무리가 선다")
	_kill(w, func(_e: Enemy) -> bool: return true)
	_go(w, "gate_man", Vector2(-2.0, 2.0))
	evs = _run(w, 25.0)
	check(q.step == 3 and w.flags.has("m05c_let"), "문간이 뚫리고 줄 선 사람이 풀림 (단계 %d)" % q.step)
	_kill(w, func(_e: Enemy) -> bool: return true)
	_go(w, "breath_room", Vector2(0.5, 0.3))
	evs = _run(w, 30.0)
	check(q.step == 4 and w.flags.has("m05c_breath"), "숨을 재는 방 (단계 %d)" % q.step)
	_kill(w, func(_e: Enemy) -> bool: return true)
	var gard := func(e: Enemy) -> bool: return e.named_id == "gard" and e.alive
	check(w.enemies.filter(gard).is_empty(), "말을 마치기 전에는 가르드가 적으로 서지 않는다")
	_go(w, "gard", Vector2(-3.0, 5.0))
	evs = _run(w, 60.0)
	var got: Array = w.enemies.filter(gard)
	check(got.size() == 1 and _lines_in(evs, "m05c_meet") == 7, "가르드가 선다 %d" % _lines_in(evs, "m05c_meet"))
	var g: Enemy = got[0]
	check(g.ward_n == 4, "앞세운 사람 넷 %d" % g.ward_n)
	w.inter.finish_for_test(w, "gard_post_1")
	w.inter.finish_for_test(w, "gard_post_3")
	_run(w, 0.2)
	check(g.ward_n == 2 and w.flags.has("m05c_p1") and w.flags.has("m05c_p3"), "말뚝 둘을 부수면 둘 남는다 %d" % g.ward_n)
	_until_hittable(w, g)
	var hp := g.hp
	g.take_hit(100.0, Vector2.RIGHT, 0.0)
	var held := hp - g.hp
	w.inter.finish_for_test(w, "gard_post_2")
	w.inter.finish_for_test(w, "gard_post_4")
	_until_hittable(w, g)
	hp = g.hp
	g.take_hit(100.0, Vector2.RIGHT, 0.0)
	check(held > 0.0 and held < (hp - g.hp) * 0.8, "말뚝이 남으면 덜 아프다 %.1f < %.1f" % [held, hp - g.hp])
	_kill(w, func(_e: Enemy) -> bool: return true)
	_run(w, 1.0)
	check(q.step == 5, "가르드를 쓰러뜨리면 장부 (단계 %d)" % q.step)
	w.inter.finish_for_test(w, "m05c_ledger")
	_run(w, 1.0)
	w.inter.finish_for_test(w, "m05c_fire")
	_run(w, 1.0)
	check(q.step == 7 and w.flags.has("m05c_burn"), "읽고 태운다 (단계 %d)" % q.step)
	w.spawn_enabled = false
	w.load_map("chain_01")
	_go(w, "rope_after")
	evs = _run(w, 50.0)
	check(_lines_in(evs, "m05c_back") == 5, "줄마루로 돌아가 다섯 줄 %d" % _lines_in(evs, "m05c_back"))
	w.load_map("ash_01")
	_go(w, "freed_one")
	_run(w, 45.0)
	check(w.flags.has("q_m05c"), "알리면 끝")
	check(q.name_of("freed_one") == "풀려난 사람", "아직 이름이 없다")
	w.places.advance()
	check(w.flags.has("later:q_m05c"), "야영지에 다녀온 뒤")
	_run(w, 45.0)
	check(q.name_of("freed_one") == "보리", "이름을 정했다: %s" % q.name_of("freed_one"))


func test_gate_quest() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.player.set_level(27, 0.0)
	var q := w.quests
	for id: String in q.cfg["order"]:
		if id == "q_m05d":
			break   # 뒤 막까지 끝낸 것으로 하면 이 사람들이 야영지를 떠나 있다
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m05d") and scene_before(w, sid, "q_m05d"):
			told(w, sid)
	for f: String in ["pro_woke", "z8", "z9", "z10", "m05c_bori", "later:q_m05c"]:
		w.set_flag(f)
	q.call("_next")
	check(q.cur == "q_m05d" and str(q.offer().get("who", "")) == "gatekeeper", "문지기의 부탁")
	_go(w, "gatekeeper")
	var evs := _run(w, 70.0)
	check(_lines_in(evs, "m05d_ask") == 7, "부탁 일곱 줄 %d" % _lines_in(evs, "m05d_ask"))
	World.spawn_default = true
	w.spawn_enabled = true
	w.load_map("ash_11")
	World.spawn_default = false
	_kill(w, func(_e: Enemy) -> bool: return true)
	var boss := func(e: Enemy) -> bool: return e.named_id == "madin" and e.alive
	check(w.enemies.filter(boss).is_empty(), "말을 마치기 전에는 마딘이 적으로 서지 않는다")
	_go(w, "madin", Vector2(-3.0, 5.0))
	evs = _run(w, 50.0)
	check(w.enemies.filter(boss).size() == 1 and _lines_in(evs, "m05d_meet") == 5, "마딘이 선다 %d" % _lines_in(evs, "m05d_meet"))
	_kill(w, func(_e: Enemy) -> bool: return true)
	_run(w, 1.0)
	check(q.step == 2, "마딘을 쓰러뜨린다 (단계 %d)" % q.step)
	_go(w, "east_beacon_spot", Vector2(1.0, 1.0))
	evs = _run(w, 25.0)
	check(q.step == 3 and _lines_in(evs, "m05d_wood") == 3, "장작을 살핀다 %d" % _lines_in(evs, "m05d_wood"))
	w.inter.finish_for_test(w, "m05d_fire")
	check(not w.flags.has("m05d_lit") and str(w.places.vigil.get("id", "")) == "east_fire", "불을 붙이면 지키기가 시작된다")
	var waves := {}
	for i in 124:   # 60초: 오는 족족 쓰러뜨린다
		_run(w, 0.5)
		for e: Enemy in w.enemies:
			if e.pack >= Settlements.PACK_VIGIL:
				waves[e.pack] = true
		_kill(w, func(_e: Enemy) -> bool: return true)
		w.player.hp = w.player.hp_max
	check(waves.size() == 4, "네 번 몰려온다 %d" % waves.size())
	check(w.flags.has("m05d_lit") and q.step == 4, "끝까지 지키면 불이 오른다 (단계 %d)" % q.step)
	evs = _run(w, 30.0)
	check(w.flags.has("m05d_saw"), "짐꾼이 나와 신호를 알린다")
	w.spawn_enabled = false
	w.load_map("ash_01")
	_go(w, "gatekeeper")
	evs = _run(w, 75.0)
	check(w.flags.has("q_m05d") and _lines_in(evs, "m05d_back") == 9, "돌아와 아홉 줄 %d" % _lines_in(evs, "m05d_back"))
	check(q.name_of("kinan_gate") == "등 고치는 키난", "장부에 이름이 적혔다: %s" % q.name_of("kinan_gate"))
	w.places.advance()
	_go(w, "lior_grain")
	evs = _run(w, 45.0)
	check(_lines_in(evs, "m05d_toll") == 5, "리오르의 통행세 이야기 %d" % _lines_in(evs, "m05d_toll"))
