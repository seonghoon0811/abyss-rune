extends TestCase
## 3막 부탁 「제7호에게」(q_s05): 진짜 지도에서 제7호가 막아 서고, 기록판을 집으면 무기를 내리고 돌아가고, 말을 마치면 멈춘다. 쓰러뜨렸을 때도 끝난다.


func _run(w: World, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := PlayerCmd.new()
	for i in int(sec / w.dt):
		w.step(c)
		out.append_array(w.events.drain())
	return out


func _start(flags: Array) -> World:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = true
	w.player.set_level(30, 0.0)
	for f: String in ["pro_woke", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05b", "s05_ask"] + flags:
		w.set_flag(f)
	for sid: String in w.quests.cfg["scenes"]:
		w.quests.said[sid] = not sid.begins_with("s05")
		if not w.quests.said[sid]:
			w.quests.said.erase(sid)
	w.quests.said["s05_ask"] = true
	w.load_map("dungeon_03_f2")
	for e: Enemy in w.enemies.duplicate():   # 다른 무리는 치운다
		if e.named_id != "vt_seven":
			e.hp = 0.0
			e.drop_dead()
	return w


func _seven(w: World) -> Enemy:
	for e in w.enemies:
		if e.named_id == "vt_seven" and e.alive:
			return e
	return null


func test_record_ends_the_watch() -> void:
	var w := _start([])
	var e := _seven(w)
	check(e != null, "부탁을 들으면 제7호가 서 있다")
	if e == null:
		return
	var post := w.quests.spot("s05_post")
	w.player.place(w.nav.nearest_walkable(post + Vector2(2.5, 2.5), 4.0))
	w.player.hp = 1.0e6
	_run(w, 3.0)
	check(e.state != Enemy.State.IDLE and e.targetable(), "허가증이 없으면 싸운다")
	w.hit_enemy(e, 30.0, 0.0, Vector2.RIGHT, "skill", &"q")
	w.inter.finish_for_test(w, "s05_seal")
	check(w.flags.has("item_seal7") and e.eased, "기록판을 집으면 싸움을 멈춘다")
	check(not e.targetable() and e.hp == e.hp_max, "멈춘 뒤에는 서로 때리지 않는다")
	var hp0 := w.player.hp
	var evs := _run(w, 8.0)
	check(e.alive and e.pos.distance_to(e.home) < 1.2, "제자리로 돌아간다")
	check(w.player.hp >= hp0, "더 때리지 않는다")
	evs.append_array(_run(w, 60.0))
	check(evs.any(func(v: Dictionary) -> bool: return v["kind"] == &"quest_line" and str(v.get("who", "")) == "vt_seven"), "제7호가 말한다")
	check(w.flags.has("s05_seven") and e.ended and e.alive, "말을 마치면 선 채로 멈춘다")
	w.load_map("dungeon_03")
	w.load_map("dungeon_03_f2")
	e = _seven(w)
	check(e != null and e.eased and e.ended, "다시 와도 멈춘 채로 서 있다")


func test_stands_up_again() -> void:
	var w := _start([])
	var e := _seven(w)
	if e == null:
		check(false, "제7호가 없다")
		return
	w.player.place(w.nav.nearest_walkable(w.quests.spot("s05_post") + Vector2(2.5, 2.5), 4.0))
	w.player.hp = 1.0e6
	_run(w, 2.0)
	w.hit_enemy(e, 1.0e9, 0.0, Vector2.RIGHT, "skill", &"q")   # 한 방에 넘겨도 절반에서 한 번 걸린다(이름 있는 적의 둘째 단계, g1.3.771)
	_run(w, 6.0)
	check(e.phase == 2 and e.alive, "절반에서 둘째 단계로 넘어간다")
	w.hit_enemy(e, 1.0e9, 0.0, Vector2.RIGHT, "skill", &"q")
	check(e.alive and e.state == Enemy.State.GROGGY and not e.targetable(), "생명이 다하면 멈춰 선다(쓰러지지 않는다)")
	_run(w, 20.0)
	check(e.state == Enemy.State.GROGGY, "문을 지날 동안은 서 있기만 한다")
	_run(w, 25.0)
	check(e.alive and e.targetable() and e.state != Enemy.State.GROGGY, "기록판을 안 가져오면 다시 막아 선다")
	w.hit_enemy(e, 1.0e9, 0.0, Vector2.RIGHT, "skill", &"q")
	w.inter.finish_for_test(w, "s05_seal")
	_run(w, 6.0)
	check(e.eased and e.state == Enemy.State.IDLE, "멈춰 있던 중에 집어도 제자리로 돌아간다")


func test_not_there_before_the_favor() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "dungeon_03_f2")
	check(_seven(w) == null, "부탁을 듣기 전에는 없다")
	var names: Array = World.NAMED_BY_FACTION["vault"]
	check(not names.has("공방의 파수병 제7호"), "제7호는 하나다")


## 점등사 부탁 「반만 남은 설계」(q_c03): 도관 셋은 찬 것부터 데운다. 차례가 틀리면 식고 지키던 것이 깬다. 다 데워야 글판을 뜰 수 있다.
func test_ducts_in_order() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = true
	w.set_class("mage")
	w.player.set_level(30, 0.0)
	for sid: String in w.quests.cfg["scenes"]:
		w.quests.said[sid] = true
	for f: String in ["pro_woke", "q_m04", "q_m04b", "q_m05b"]:
		w.set_flag(f)
	w.load_map("dungeon_03_f2")
	check(w.inter.items[w.inter.index_of("c03_a")]["away"], "부탁을 듣기 전에는 도관에 손댈 수 없다")
	w.set_flag("c03_ask")
	w.inter.refresh_people(w)
	check(not w.inter.items[w.inter.index_of("c03_a")]["away"], "부탁을 들으면 손댈 수 있다")
	for e: Enemy in w.enemies.duplicate():
		e.hp = 0.0
		e.drop_dead()
	w.player.place(w.nav.nearest_walkable(w.quests.spot("c03_c") + Vector2(1.5, 1.5), 4.0))
	w.events.drain()
	w.inter.finish_for_test(w, "c03_c")
	check(w.places.vigil.is_empty(), "덜 찬 것부터 붙이면 식는다")
	check(w.enemies.any(func(e: Enemy) -> bool: return e.alive), "지키던 것이 깬다")
	for st: Array in [["c03_a", "c03_hot1"], ["c03_b", "c03_hot2"], ["c03_c", "c03_hot3"]]:
		check(w.inter.items[w.inter.index_of("c03_read")]["away"], "다 데우기 전에는 글판이 꺼져 있다")
		w.player.place(w.nav.nearest_walkable(w.quests.spot(str(st[0])) + Vector2(1.5, 1.5), 4.0))
		w.inter.finish_for_test(w, str(st[0]))
		for i in int(24.0 / w.dt):
			w.player.hp = 1.0e6
			w.step(PlayerCmd.new())
			w.events.drain()
		check(w.flags.has(str(st[1])), "%s 데워짐" % st[0])
		check(w.inter.is_done(w.inter.items[w.inter.index_of(str(st[0]))]), "데운 도관은 다시 붙일 것이 없다")
	w.inter.refresh_people(w)
	w.inter.finish_for_test(w, "c03_read")
	check(w.flags.has("c03_got"), "글자를 뜬다")


## 안에서 닫힌 대성당 문(q_m06): 잠긴 출구 바로 앞에서 G를 눌러도 자물쇠를 연다. 열린 뒤에는 G가 문으로 들어간다.
func test_key_before_a_shut_door() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	for f: String in ["pro_woke", "q_m05f", "m06_out", "m06_help", "m06_shut"]:
		w.set_flag(f)
	w.load_map("hama_06")
	w.player.place(w.quests.spot("m06_key"))
	var c := PlayerCmd.new()
	c.presses[&"interact"] = true
	w.step(c)
	_run(w, 4.0)
	check(w.map.id == "hama_06" and w.flags.has("m06_key"), "잠긴 문 앞의 G는 자물쇠부터 연다")


## 화살표는 지키는 무리를 먼저 가리킨다(g1.3.783): 무리가 살아 있는 동안 우리의 빗장은 누를 수 없다.
func test_arrow_points_to_the_guards_first() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "shrine_01")
	var st := {"map": "shrine_01", "target": "m10b_c1", "done": "flag:m10b_c1&flag:m10b_c2"}
	eq(w.quests.aim_of(st), "m10b_g1", "지키는 무리가 남아 있으면 무리")
	w.set_flag("m10b_g1")
	eq(w.quests.aim_of(st), "m10b_c1", "물리친 뒤에는 빗장")
	w.set_flag("m10b_c1")
	eq(w.quests.aim_of(st), "m10b_g2", "다음 우리의 무리")
	eq(w.quests.aim_of({"map": "shrine_01", "target": "m10b_c2", "done": "flag:m10b_c2"}), "m10b_g2", "하나뿐인 할 일도 같다")


## 대성당 본당: 둘째 무리가 마흔 걸음 밖에서 나와도 나에게 닿아야 한다(돌아서면 막을 적이 안 와 이야기가 멈춘다)
func test_rushing_pack_reaches_me() -> void:
	World.release_made()
	World.spawn_default = true
	var w := World.new(default_data(), 1, "cathedral_01")
	w.spawn_enabled = true
	w.load_map("cathedral_01")
	World.spawn_default = false
	for f: String in ["m06_w1", "m06_w2", "m06_w3", "m06_bell", "m06_run"]:
		w.set_flag(f)
	eq(w.quests.aim_of({"map": "cathedral_01", "target": "m06_hold", "done": "flag:m06_hold"}), "m06_hold1", "앞 무리부터 가리킨다")
	w.set_flag("m06_hold1")
	eq(w.quests.aim_of({"map": "cathedral_01", "target": "m06_hold", "done": "flag:m06_hold"}), "m06_hold2", "다음은 둘째 무리")
	w.player.place(w.nav.nearest_walkable(MapDef.marker_pos(w.map.named("m06_hold")), 4.0))
	w.player.hp_max = 1.0e9
	w.player.hp = 1.0e9
	var near := 0
	for i in int(20.0 / w.dt):
		w.step(PlayerCmd.new())
		w.player.hp = w.player.hp_max
	for e in w.enemies:
		if e.alive and str((w._pack_specs.get(e.pack, {}) as Dictionary).get("flag", "")) == "m06_hold2" and e.pos.distance_to(w.player.pos) < 12.0:
			near += 1
	check(near >= 8, "둘째 무리가 곁까지 왔다: %d" % near)


## 이야기를 들어야 손댈 수 있는 것은 말할 사람을 가리킨다: 조사대장을 멀리서 잡으면 말이 안 시작돼 끊을 줄 앞에서 멈췄다(6막)
func test_arrow_points_to_the_talker() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "rift_02_f2")
	var st := {"map": "rift_02_f2", "target": "m16c_cut", "done": "flag:m16c_cut"}
	for f: String in ["m16c_ask", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_met", "m16c_captain"]:
		w.set_flag(f)
	eq(w.quests.aim_of(st), "captain_down", "대장의 말을 먼저")
	w.set_flag("m16c_end")
	eq(w.quests.aim_of(st), "m16c_cut", "말을 들은 뒤에는 줄")


## 만날 사람보다 싸움을 먼저 끝내도 메인이 넘어간다: 메인의 말 듣기마다, 그 말을 막는 조건을 먼저 켜 본다(g1.3.818)
func test_missed_talk_does_not_halt() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	var n := 0
	for id: String in w.quests.cfg["quests"]:
		var steps: Array = w.quests.cfg["quests"][id]["steps"]
		for i in steps.size():
			if str(steps[i]["kind"]) != "scene":
				continue
			var sid := str(steps[i]["scene"])
			for part: String in str(w.quests.cfg["scenes"][sid]["need"]).split("&", false):
				if not part.begins_with("!flag:"):
					continue
				n += 1
				check(not w.quests._is_done(steps[i]), "%s %d: 아직 들을 말" % [id, i])
				w.flags[part.substr(6)] = true
				check(w.quests._is_done(steps[i]), "%s %d: 못 듣게 된 말은 지나간다" % [id, i])
				w.flags.clear()
				w.quests.said.clear()
	check(n >= 4, "본 자리 %d" % n)


## 7막: 대답을 기다리는 동안은 말 없는 보리가 아니라 바깥을 가리키고, 나섰다 돌아오면 보리가 말한다
func test_waiting_points_outside() -> void:
	World.release_made()
	var w := World.new(default_data(), 1, "ash_01")
	w.set_flag("q_m18")
	w.quests.cur = "q_m19"
	w.quests.step = 0
	w.places.was_out = false
	check(w.in_camp(), "야영지에서 시작")
	eq(str(w.quests.offer()["who"]), "walk_ash_03_35", "바깥을 가리킴")
	check(w.quests.target_pos() != Vector2.INF, "가리킬 자리가 있음")
	w.places.was_out = true
	eq(str(w.quests.offer()["who"]), "bori_gate", "나선 뒤에는 보리")
	w.places.was_out = false
	for id: String in w.quests.cfg["quests"]:   # 메인의 앞말은 다 들은 셈
		if id != "q_m19":
			w.quests.done[id] = true
			for sid: String in w.quests.cfg["scenes"]:
				if str(w.quests.cfg["scenes"][sid]["quest"]) == id:
					w.quests.said[sid] = true
	for k: String in ["m14_haron", "q_m14"]:
		w.flags[k] = true
	# 문밖으로 나갔다가 보리 곁으로 돌아온다
	w.player.place(w.nav.nearest_walkable(Vector2(38.0, -90.0), 12.0))
	for i in 30:
		w.step(PlayerCmd.new())
	check(w.places.was_out, "문밖으로 나섰다")
	w.player.place(w.nav.nearest_walkable(w.quests.spot("bori_gate") + Vector2(1.5, 1.5), 4.0))
	for i in int(20.0 / w.dt):
		w.step(PlayerCmd.new())
		if w.quests.scene == "m19_ask":
			break
	eq(w.quests.scene, "m19_ask", "돌아오면 보리가 말한다")
