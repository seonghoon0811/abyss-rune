extends TestCase
## 메인 이야기 진행(g1.3.275): 1막 q_m01·q_m02가 처음부터 끝까지 이어지나 · 안 듣고 가도 막히지 않나 · 머리 위 표시 · 저장.


func _world() -> World:
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	w.active.clear()
	return w


func _run(w: World, sec: float, cmd: PlayerCmd = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := cmd if cmd != null else PlayerCmd.new()
	for i in int(sec / w.dt):
		w.step(c)
		c.clear_presses()
		out.append_array(w.events.drain())
	return out


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == kind)


func _go(w: World, id: String, off := Vector2(1.6, 1.2)) -> void:
	w.player.place(w.nav.nearest_walkable(w.quests.spot(id) + off, 4.0))


func _mark(w: World, who: String) -> Dictionary:
	for m in w.quests.marks():
		if str(m["who"]) == who:
			return m
	return {}


func test_act1_flow_from_start_to_first_lamp_and_letter() -> void:
	var w := _world()
	var q := w.quests
	w.player.growth.set_open_all(false)   # 시험 바탕은 룬이 모두 열린 판이라 선물이 없다
	check(q.cur == "q_m01" and q.todo() == "세라의 말 들어 보기", "첫 할 일: %s" % q.todo())
	check(str(_mark(w, "sera").get("kind", "")) == "new" and bool(_mark(w, "sera")["main"]), "세라 머리 위 큰 느낌표")
	check(_mark(w, "durgan").is_empty(), "이야기만 하는 사람은 표시 없음")
	_go(w, "sera")
	var evs := _run(w, 20.0)
	check(_of(evs, &"quest_line").size() == 2, "싸움 앞에는 두 줄만(%d)" % _of(evs, &"quest_line").size())
	check(_of(evs, &"light_trail").size() == 1, "말이 끝나면 빛길 한 번")
	check(q.todo() == "초소 길 등불에 불 붙이기", "등불로: %s" % q.todo())
	check(str(_mark(w, "sera").get("kind", "")) == "doing", "하는 동안 세라는 흐린 물음표")
	var xp0 := w.player.growth.xp
	var lv0 := w.player.growth.level
	_go(w, "lamp_post")
	evs = _run(w, 40.0)
	check(w.is_lamp_lit("lamp_post") and w.flags.has("q_m01.1"), "등불 켜짐 → 첫 단계")
	check(_of(evs, &"quest_paid").size() == 1 and (w.player.growth.level > lv0 or w.player.growth.xp > xp0), "켠 자리에서 보상")
	check(w.flags.has("m01_go"), "세 사람과 등 고치는 남자가 야영지로 간다")
	check(str(_mark(w, "sera").get("kind", "")) == "ready", "이제 세라는 밝은 물음표")
	_go(w, "gatekeeper")
	_run(w, 45.0)
	check(q.said.has("m01_gate"), "문에서 문지기의 말")
	_go(w, "sera")
	_run(w, 55.0)
	check(w.flags.has("q_m01") and w.flags.has("m01_gone"), "q_m01 끝, 남자는 떠난다")
	check(q.cur == "q_m02" and str(_mark(w, "gatekeeper").get("kind", "")) == "new", "다음 이야기: 문지기 느낌표")
	_go(w, "gatekeeper")
	_run(w, 30.0)
	check(q.todo() == "북쪽 밭둑 등불에 불 붙이기", q.todo())
	_go(w, "lamp_glade", Vector2(-0.4, 1.0))
	_run(w, 15.0)
	check(q.todo() == "쓰러진 전령 살피기", "%s 자리 %s 그릇빛 %s" % [q.todo(), w.player.pos, w.player.hp])
	w.set_flag("item_dispatch")
	_go(w, "f_rem2")
	_run(w, 15.0)
	check(str(_mark(w, "sera").get("kind", "")) == "ready", "편지 통을 들고 세라에게")
	check(not w.player.growth.flags.has("sera_gift"), "첫 룬은 아직")
	_go(w, "sera")
	_run(w, 70.0)
	check(w.flags.has("q_m02") and q.cur == "q_m02b", "q_m02 끝")
	check(w.player.growth.flags.has("sera_gift"), "세라가 이야기 속에서 첫 룬을 건넨다")


func _alive(w: World, kind := "") -> Array:
	return w.enemies.filter(func(e: Enemy) -> bool: return e.state != Enemy.State.DEAD and w._pack_zone.get(e.pack, "") == "s_stock" and (kind == "" or e.kind == kind))


## q_m03 「사슬 끊는 소리」(g1.3.292): 담 위의 부탁 → 목책 → 풀려난 사람이 불가에 앉기까지.
func test_act1_chain_quest() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 1, "ash_01")
	World.spawn_default = false
	var q := w.quests
	w.player.growth.set_open_all(false)
	for id: String in ["q_m01", "q_m02", "q_m02b"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m03"):
			q.said[sid] = true
	q.call("_next")
	check(q.cur == "q_m03" and str(_mark(w, "gatekeeper").get("kind", "")) == "new", "문지기 느낌표")
	_go(w, "gatekeeper")
	var evs := _run(w, 45.0)
	check(_of(evs, &"quest_line").size() == 4 and w.flags.has("m03_ask"), "문지기의 부탁 네 줄(%d)" % _of(evs, &"quest_line").size())
	check(q.target_pos().distance_to(w.player.pos) > 50.0 and q.target_pos() != Vector2.INF, "마을은 다른 장: 넘어가는 길 끝 %s" % q.target_pos())
	w.load_map("ash_08")
	_go(w, "lamp_village")
	_run(w, 1.0)
	check(q.step == 1 and q.target_pos().x > 1050.0, "가라앉은 마을 등불 → 동쪽 목책 쪽 %s" % q.target_pos())
	World.spawn_default = true
	w.spawn_enabled = true
	w.load_map("ash_07")
	World.spawn_default = false
	check(q.target_pos() == q.spot("s_lamp_stock"), "목책")
	# 담 위에서 눈을 끌어 주어 무리 둘이 빠진다
	var before := w.hold_left("s_stock")
	w.set_flag("m03_lure")
	check(w.hold_left("s_stock") < before and before - w.hold_left("s_stock") <= 2, "눈을 끌어 주면 무리가 준다 %d → %d" % [before, w.hold_left("s_stock")])
	check(not _alive(w).filter(func(e: Enemy) -> bool: return e.named_id == "bren").is_empty(), "브렌은 남는다")
	# 브렌이 쓰러지면 묶인 사람이 모두 풀린다(죽지 않는다)
	var bren: Enemy = _alive(w).filter(func(e: Enemy) -> bool: return e.named_id == "bren")[0]
	var thralls := _alive(w, "thrall")
	check(thralls.size() >= 3 and bren.level >= 6, "묶인 사람 %d · 브렌 레벨 %d" % [thralls.size(), bren.level])
	w.player.place(w.nav.nearest_walkable(bren.pos + Vector2(-3, 0), 3.0))
	bren.take_hit(99999.0, Vector2.RIGHT, 0.0)
	bren.hp = 0.0
	if bren.state != Enemy.State.DEAD:
		bren.drop_dead()
	w.call("_on_kill", bren, Vector2.RIGHT)
	evs = _run(w, 0.1)
	check(w.flags.has("bren_down") and _alive(w, "thrall").is_empty(), "브렌이 쓰러지면 모두 풀려남")
	check(_of(evs, &"thrall_loose").size() == thralls.size(), "사슬이 끊긴 소식")
	var one: Enemy = thralls[0]
	var from := one.pos
	w.player.hp = w.player.hp_max
	for i in 60:
		one.tick(w.dt, w)
	for i in 240:
		one.tick(w.dt, w)
	check(one.pos.distance_to(from) > 6.0, "풀려난 사람은 달아난다(%.1fm)" % one.pos.distance_to(from))
	w.free_hold_for_test("s_stock")
	_run(w, 0.2)
	check(q.step == 2 and q.todo() == "사슬 우리 부수기", q.todo())
	w.enemies.clear()
	w.active.clear()
	w.inter.finish_for_test(w, "cage_stockade")
	_go(w, "cage_stockade", Vector2(0.4, 2.4))
	_run(w, 40.0)
	check(q.step == 3 and w.flags.has("m03_free"), "우리가 열리고 갇힌 사람이 나온다")
	w.inter.finish_for_test(w, "stele_stockade")
	_run(w, 0.2)
	check(q.step == 4 and w.player.growth.glyphs.has("salbyeol"), "비석 조각 → 살별")
	check(q.target_pos().y < 420.0 or q.target_pos().x < 1200.0, "야영지로 돌아가는 길 %s" % q.target_pos())
	w.spawn_enabled = false
	w.load_map("ash_01")
	check(str(_mark(w, "sera").get("kind", "")) != "", "세라 물음표")
	_go(w, "gatekeeper")
	_run(w, 70.0)
	check(q.step == 5 and w.flags.has("m03_in"), "문 앞에서 이름을 묻는다")
	var it: Dictionary = w.inter.items[w.inter.index_of("npc:freed_one")]
	check(bool(it["away"]), "앉기 전엔 말 걸 수 없다")
	_go(w, "sera")
	var n := w.loot.drops.size()
	evs = _run(w, 40.0)
	check(w.flags.has("q_m03") and q.cur == "q_m03b" and _of(evs, &"quest_paid").size() == 1, "q_m03 끝")
	check(w.loot.drops.size() == n + 1, "두르간의 무기 하나")
	if w.loot.drops.size() > n:
		var arm: Dictionary = w.loot.drops[n]["item"]
		check(str(arm["slot"]) == "weapon" and int(arm["grade"]) == 3 and str(arm["cls"]) == w.player.class_id, "내 직업의 각인된 무기 %s" % arm["name"])
	check(not bool(it["away"]) and it["pos"] == q.spot("freed_one"), "불가에 앉은 뒤 말 걸 수 있다")


## 묶인 사람은 맞아 쓰러져도 재가 되지 않고 사슬만 끊긴다.
func test_thrall_is_freed_not_killed() -> void:
	var w := _world()
	var e := w.add_enemy("thrall", w.player.pos + Vector2(3, 0))
	e.take_hit(9999.0, Vector2.RIGHT, 0.0)
	w.call("_on_kill", e, Vector2.RIGHT)
	var evs := _run(w, 5.0)
	check(_of(evs, &"thrall_loose").size() == 1 and w.enemies.has(e), "사슬이 끊기고 아직 보인다")
	check(not e.targetable(), "더 맞지 않는다")
	_run(w, 6.0)
	check(not w.enemies.has(e), "달아나 사라진다")


func test_skip_talk_still_finishes() -> void:
	var w := _world()
	_go(w, "lamp_post")
	_run(w, 0.5)
	check(w.flags.has("q_m01.1"), "말을 안 듣고 등불부터 켜도 단계가 끝난다")
	check(_mark(w, "sera").get("kind", "") == "ready", "세라는 느낌표가 아니라 물음표")
	w.player.place(w.nav.nearest_walkable(Vector2(-9.6, -9.8), 4.0))   # 사람들 말도 안 듣고 멀리
	_run(w, 4.0)
	check(w.flags.has("m01_go"), "못 들은 장면이 뒤를 막지 않는다")


func test_walk_away_folds_and_fight_waits() -> void:
	var w := _world()
	_go(w, "sera")
	_run(w, 2.0)
	check(w.quests.scene == "m01_start", "세라가 말하는 중")
	w.player.place(w.nav.nearest_walkable(Vector2(27.0, 6.0), 6.0))
	var evs := _run(w, 10.0)
	check(w.quests.scene == "" and _of(evs, &"quest_line").is_empty(), "멀어지면 하던 줄까지만 하고 접는다")
	check(not w.quests.said.has("nope") and w.quests.said.has("m01_start"), "접은 말은 되풀이하지 않는다")


func test_click_marked_person_speaks_and_skips() -> void:
	var w := _world()
	w.quests.said["m01_start"] = false
	w.quests.said.erase("m01_start")
	_go(w, "sera")
	var cmd := PlayerCmd.new()
	cmd.cursor = w.quests.spot("sera")
	cmd.use_id = w.inter.index_of("npc:sera")
	cmd.attack_pressed = true
	var evs := _run(w, 0.6, cmd)
	check(w.talking == "" and _of(evs, &"quest_line").size() == 1, "표시가 뜬 사람을 누르면 창 대신 그 말")
	cmd = PlayerCmd.new()
	cmd.cursor = w.quests.spot("sera")
	cmd.use_id = w.inter.index_of("npc:sera")
	cmd.attack_pressed = true
	evs = _run(w, 1.0, cmd)
	check(_of(evs, &"quest_line").size() == 1, "한 번 더 누르면 다음 줄")


func test_favor_marks() -> void:
	var w := World.new(default_data(), 1, "ash_02")   # 부탁하는 사람은 늦불 마을에 있다
	var n := 0
	for f: Dictionary in w.data.quests["favors"]:
		var m := _mark(w, str(f["giver"]))
		if m.is_empty():
			continue
		n += 1
		check(not bool(m["main"]), "%s 부탁은 작은 표시" % f["giver"])
	check(n >= 2, "들판에 부탁 표시가 있다(%d)" % n)
	check(str(_mark(w, "arin").get("kind", "")) == "new", "아린 = 느낌표")
	w.set_flag("s03_ask")
	check(_mark(w, "arin").is_empty() and str(_mark(w, "tamu").get("kind", "")) == "doing", "맡은 뒤 = 끝나는 사람(타무)에게 흐린 물음표")
	w.set_flag("item_plate")
	w.set_flag("q_s03")
	check(str(_mark(w, "tamu").get("kind", "")) == "ready", "다 하면 밝은 물음표")
	w.set_flag("s03_told")
	check(_mark(w, "tamu").is_empty(), "끝나면 사라짐")


## 부탁 아홉을 실제로 장면을 들어 가며 끝까지: 조건이 켜지면 그 사람 앞에서 장면이 나오고, 끝나고, 보상이 들어오고, 뒷이야기는 야영지에 다녀온 뒤.
func test_favors_run_to_the_end() -> void:
	var before := {"q_s01": ["m03_sat", "item_seed"], "q_s08": ["q_m02b"], "q_s07": ["q_m03"], "q_s06a": ["q_m04"], "q_s10a": ["q_m04"], "q_l01": ["pro_woke", "q_m04"], "q_l02": ["q_l01"], "q_l03": ["q_m03b", "q_l01", "monastery_01/m_pilgrim_cage"], "q_l04": ["q_l02", "pro_woke"], "q_s05": ["q_m05b"], "q_c03": ["q_s21", "c1_mag", "q_m05b"], "q_s04": ["q_m05b", "m05b_told"], "q_s11a": ["item_frost"]}
	var people_on := ["z8", "z9", "z10", "m03_free", "m03_in", "m03_sat"]   # 야영지에 와 있는 사람들
	for f: Dictionary in default_data().quests["favors"]:
		if not f.has("title"):
			continue
		var flag := str(f["flag"])
		World.release_made()   # 앞 바퀴의 세계를 놓는다(메모리)
		var asked_at := str((default_data().quests["scenes"].get(str(f.get("open", "")), {}) as Dictionary).get("map", f["map"]))   # 부탁한 곳과 할 일이 있는 곳이 다를 수 있다
		var w := World.new(default_data(), 1, asked_at)
		w.spawn_enabled = false
		if "class:" in str(f.get("need", "")):   # 직업마다 하나씩인 부탁
			w.set_class(str(f["need"]).get_slice("class:", 1).get_slice("&", 0))
		w.player.set_level(20, 0.0)   # 낮은 레벨은 높은 땅에서 밀려난다(깎인 벼랑길 12~14)
		for sid: String in w.data.quests["scenes"]:   # 메인 이야기의 장면은 다 들은 셈
			if (w.data.quests["quests"] as Dictionary).has(str(w.data.quests["scenes"][sid]["quest"])):
				w.quests.said[sid] = true
		w.quests.cur = ""
		for k: String in people_on + (before.get(flag, []) as Array):
			w.flags[k] = true
		var g := w.player.growth
		var had := g.shards
		var bag := g.bag_size()
		var cap := w.player.light_cap
		if flag != "q_s01" and flag != "q_s22" and flag != "q_s02" and flag != "q_s11a":
			_stand(w, str(f["giver"]))
			_run(w, 90.0)
			check(w.flags.has(str(f["open"])), "%s: 앞에 서면 부탁을 듣는다" % flag)
			check(not w.quests.favor_list().is_empty(), "%s: 맡은 부탁에 적힌다" % flag)
		if asked_at != str(f["map"]):
			w.load_map(str(f["map"]))
		for st: Dictionary in f["steps"]:
			var need := str(st["done"])
			if need.begins_with("read:"):
				w.records_read[need.substr(5)] = true
			else:
				w.set_flag(need.substr(5))
		check(w.flags.has(flag) or w.quests.favor_state(f) == "ready", "%s: 할 일을 다 하면 돌아갈 차례" % flag)
		_stand(w, str(f["end"]))
		_run(w, 130.0)
		check(w.flags.has(flag), "%s: 돌아가 말하면 끝난다" % flag)
		check(w.quests.favor_state(f) == "", "%s: 목록에서 사라짐" % flag)
		check(g.shards > had, "%s: 빛 조각을 받음" % flag)
		check(g.bag_size() == bag + (5 if flag == "q_s01" else 0), "%s: 짐 칸 %d" % [flag, g.bag_size()])
		check((w.player.light_cap > cap + 1.0) == (flag == "q_s02"), "%s: 숨등 %d" % [flag, roundi(w.player.light_cap)])
		check(not w.flags.has("later:" + flag), "%s: 뒷이야기는 바로 안 나옴" % flag)
		w.places.advance()
		check(w.flags.has("later:" + flag), "%s: 야영지에 다녀오면 뒷이야기" % flag)
		var w2 := World.new(default_data(), 1, str(f["map"]))
		w2.load_state(w.save_state())
		check(w2.player.growth.bag_size() == g.bag_size() and is_equal_approx(w2.player.light_cap, w.player.light_cap), "%s: 저장했다 열어도 남은 것이 그대로" % flag)


## 1막의 직업 장면(시트 08 「직업_장면」 c1_*): 제 직업에게만, 조건이 찬 뒤 한 번.
func test_class_scenes_in_act1() -> void:
	var ready := {"c1_ber": ["berserker", ["pro_woke", "w_lost_guard"]], "c1_hun": ["hunter", ["pro_woke"]], "c1_mag": ["mage", ["q_s21"]]}
	for sid: String in ready:
		var sc: Dictionary = default_data().quests["scenes"][sid]
		for cid: String in NpcTalk.CLASSES:
			World.release_made()
			var w := World.new(default_data(), 1, str(sc["map"]))
			w.set_class(cid)
			w.spawn_enabled = false
			w.enemies.clear()
			w.active.clear()
			for other: String in w.data.quests["scenes"]:
				w.quests.said[other] = not other in ready
				if other in ready:
					w.quests.said.erase(other)
			w.quests.cur = ""
			w.quests.set("_rest", 0.0)
			check(NpcTalk.need_ok("class:" + cid, w, ""), "직업 조건 %s" % cid)
			_stand(w, str(sc["at"]))
			if cid == str(ready[sid][0]):
				check(_of(_run(w, 3.0), &"quest_line").is_empty(), "%s: 조건이 차기 전에는 말이 없다" % sid)
			for k: String in ready[sid][1]:
				w.set_flag(k)
			for i in 3:
				w.lit_lamps["시험%d" % i] = true
			var away := bool(w.quests.call("_absent", str(sc["at"])))
			check(not away, "%s: 그 사람이 자리에 있다" % sid)
			var n := _of(_run(w, 75.0), &"quest_line").size()
			eq(n, (sc["lines"] as Array).size() if cid == str(ready[sid][0]) else 0, "%s × %s 줄 수" % [sid, cid])
			check(w.flags.has(sid) == (n > 0), "%s × %s: 들으면 남는다" % [sid, cid])


func _stand(w: World, who: String) -> void:
	w.player.pos = w.nav.nearest_walkable(w.quests.spot(who) + Vector2(0.9, 0.9), 3.0)
	w.player.prev_pos = w.player.pos


func test_save_and_catch_up() -> void:
	var w := _world()
	_go(w, "lamp_post")
	_run(w, 0.5)
	var d := w.save_state()
	var w2 := _world()
	w2.load_state(d)
	check(w2.quests.cur == "q_m01" and w2.quests.step == 1, "이어서: %s %d" % [w2.quests.cur, w2.quests.step])
	var lv := w2.player.growth.level
	var xp := w2.player.growth.xp
	var evs := _run(w2, 1.0)
	check(_of(evs, &"quest_paid").is_empty() and w2.player.growth.level == lv and is_equal_approx(w2.player.growth.xp, xp), "불러와도 보상은 다시 안 준다")
	# 이야기가 없던 판의 저장
	var old := w.save_state()
	old.erase("quests")
	var w3 := _world()
	w3.load_state(old)
	check(w3.quests.done.has("q_m01") and w3.quests.cur == "q_m02", "옛 저장: 이미 켠 등불은 끝난 것으로")


## 등불은 모두 걸어서 닿는 자리에 있어야 한다(g1.3.275 전에는 북쪽 밭둑·숲 어귀 등불이 벼랑 안에 서 있어 켤 수 없었다).
func test_every_lamp_can_be_lit() -> void:
	# 등불마다 켜지는 거리 안에 설 자리가 있나. 걷는 칸은 모두 시작점과 이어져 있다(NavGrid._keep_reachable) — 길은 먼 것 몇만 재어 본다.
	for sheet: String in ["ash_01", "ash_02"]:
		World.release_made()   # 앞 바퀴의 세계를 놓는다(메모리)
		var w := World.new(default_data(), 1, sheet)
		var lamps := w.map.markers_of("lamp")
		for k in lamps.size():
			var mk: Dictionary = lamps[k]
			var at := MapDef.marker_pos(mk)
			var q := w.nav.nearest_walkable(at, 8.0)
			var d := q.distance_to(at)
			check(d <= float(mk["r"]) - 0.5, "%s 등불까지 %.1fm(켜지는 거리 %.1fm)" % [mk["id"], d, mk["r"]])
			if k % 6 == 0:
				check(w.nav.path_length(w.player.pos, q) >= 0.0, "%s 등불까지 길" % mk["id"])


func test_trail_length() -> void:
	var p := Quests.cut_path(Vector2.ZERO, PackedVector2Array([Vector2(10, 0), Vector2(10, 30)]), 24.0)
	check(p.size() == 3 and p[2].is_equal_approx(Vector2(10, 14)), "빛길 24m에서 자름 %s" % p)


## 지역 이름 띠는 머리 위 표시와 겹치면 비켜 준다(g1.3.284). 빈 자리가 없으면 제자리.
func test_notice_dodges_marks() -> void:
	var band := Rect2(650, 112, 300, 92)
	var none: Array[Rect2] = []
	eq(Hud.notice_shift(band, none, 24.0, 342.0), 0.0, "표시가 없으면 제자리")
	var side: Array[Rect2] = [Rect2(300, 100, 88, 90)]
	eq(Hud.notice_shift(band, side, 24.0, 342.0), 0.0, "옆에 있는 표시는 그대로 둠")
	var over: Array[Rect2] = [Rect2(706, 40, 88, 100)]
	var dy := Hud.notice_shift(band, over, 24.0, 342.0)
	near(dy, 36.0, 0.01, "표시 아래로 비킴")
	var two: Array[Rect2] = [Rect2(706, 40, 88, 100), Rect2(706, 150, 88, 60)]
	near(Hud.notice_shift(band, two, 24.0, 342.0), 106.0, 0.01, "둘 다 비킴")
	var full: Array[Rect2] = [Rect2(706, 0, 88, 400)]
	eq(Hud.notice_shift(band, full, 24.0, 342.0), 0.0, "빈 자리가 없으면 제자리")


## q_m03b 「마지막 등불지기」(g1.3.303): 문지기 → 수도원의 우리 · 명부 · 불씨 · 오르엔 · 큰 등불 → 불가의 종이.
func test_act1_abbey_quest() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	var q := w.quests
	w.player.growth.set_open_all(false)
	for id: String in ["q_m01", "q_m02", "q_m02b", "q_m03"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m03b"):
			q.said[sid] = true
			w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
	q.call("_next")
	check(q.cur == "q_m03b" and str(_mark(w, "gatekeeper").get("kind", "")) == "new", "문지기 느낌표")
	_go(w, "gatekeeper")
	var evs := _run(w, 40.0)
	check(_of(evs, &"quest_line").size() == 3 and w.flags.has("m03b_ask"), "문지기의 말 %d" % _of(evs, &"quest_line").size())
	_go(w, "sera")
	evs = _run(w, 30.0)
	check(_of(evs, &"quest_line").size() == 2, "세라의 말 %d" % _of(evs, &"quest_line").size())
	# 할 일이 다른 지도에 있으면 그리로 나가는 출입구를 가리킨다
	check(q.todo() == "갇힌 순례자 구하기" and q.target_pos().x > 700.0 and q.target_pos() != Vector2.INF, "수도원 쪽 장으로 넘어가는 길 %s" % q.target_pos())
	w.load_map("ash_06")
	check(q.target_pos() == q.spot("abbey"), "수도원 문 %s" % q.target_pos())
	w.load_map("monastery_01")
	check(q.target_pos() == q.spot("m_pilgrim_cage"), "우리")
	_go(w, "m_pilgrim_cage", Vector2(1.6, 1.6))
	evs = _run(w, 30.0)
	check(_of(evs, &"quest_line").size() == 2, "갇힌 마렐의 말 %d" % _of(evs, &"quest_line").size())
	w.inter.finish_for_test(w, "m_pilgrim_cage")
	evs = _run(w, 20.0)
	check(q.step == 1 and w.flags.has("m03b_free"), "우리가 열리고 마렐이 나간다")
	check(q.target_pos() == q.spot("down_store"), "저장고로 내려가는 길")
	w.load_map("monastery_03")
	check(q.target_pos() == q.spot("s_ledger_stele"), "명부")
	w.inter.finish_for_test(w, "s_ledger_stele")
	_go(w, "s_ledger_stele", Vector2(1.4, 1.4))
	evs = _run(w, 45.0)
	check(q.step == 2 and _of(evs, &"quest_line").size() == 5, "명부 다섯 줄 %d" % _of(evs, &"quest_line").size())
	check(q.target_pos() != Vector2.INF, "수도원으로 올라가는 길")
	w.set_flag("abbey_ember")
	w.set_flag("abbey_boss")
	_run(w, 0.2)
	check(q.step == 4, "오르엔까지 %d" % q.step)
	w.load_map("monastery_02")
	_go(w, "t_beacon", Vector2(1.6, 1.6))
	w.set_flag("abbey_beacon")
	evs = _run(w, 30.0)
	check(_of(evs, &"quest_paid").size() == 1 and w.flags.has("q_m03b"), "큰 등이 켜지는 자리에서 끝")
	check(_of(evs, &"quest_line").size() == 3, "등탑의 세 줄 %d" % _of(evs, &"quest_line").size())
	w.load_map("ash_01")
	_run(w, 0.2)
	var gk: Dictionary = w.inter.items[w.inter.index_of("npc:gatekeeper")]
	check(bool(gk["away"]), "문지기는 불가에 가 있다")
	_go(w, "sera")
	evs = _run(w, 70.0)
	check(_of(evs, &"quest_line").size() == 9 and w.flags.has("m03b_told"), "불가의 종이 %d" % _of(evs, &"quest_line").size())
	check(not bool(gk["away"]), "문지기가 문으로 돌아간다")


## 오르엔은 싸움의 마디마다 제 말을 한다.
func test_last_lampkeeper_speaks() -> void:
	var say: Dictionary = default_data().section("boss")["rules"]["lampkeeper"]["say"]
	for k: String in ["spot", "phase2", "phase3", "death"]:
		check(str(say.get(k, "")).length() > 10 and str(say[k]).length() <= 60, "오르엔 " + k)
	World.spawn_default = true
	var w := World.new(default_data(), 1, "monastery_01")
	World.spawn_default = false
	w.set_flag("abbey_ember")
	var orn: Enemy = null
	for e in w.enemies:
		if e.rank == "boss" and e.kind == "lampkeeper":
			orn = e
	check(orn != null, "등불 뜰에 오르엔이 있다")
	if orn == null:
		return
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	w.player.pos = orn.pos + Vector2(-5, 0)
	var evs := _run(w, 3.0)
	check(_of(evs, &"enemy_say").size() == 1, "싸움을 열 때 한 마디(%d, 상태 %d)" % [_of(evs, &"enemy_say").size(), orn.state])


## q_m04 「안에서 잠근 문」(g1.3.312): 해독가 → 지하 묘소 · 일지 · 묘역의 문지기 → 해독가 · 「그날의 조각」 여덟 칸.
func test_act1_crypt_quest() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	var q := w.quests
	w.player.growth.set_open_all(false)
	for id: String in ["q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b"]:
		q.done[id] = true
		w.set_flag(id)
	for sid: String in q.cfg["scenes"]:
		if not sid.begins_with("m04"):
			q.said[sid] = true
			w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
	q.call("_next")
	check(q.cur == "q_m04" and str(_mark(w, "reader").get("kind", "")) == "new", "해독가 느낌표")
	check(q.frags().is_empty(), "조각 칸은 아직 안 보인다")
	_go(w, "reader")
	var evs := _run(w, 60.0)
	check(_of(evs, &"quest_line").size() == 6 and w.flags.has("m04_ask"), "책상 앞의 말 %d" % _of(evs, &"quest_line").size())
	check(q.todo() == "지하 묘소로 내려가기" and q.target_pos() != Vector2.INF, "묘소로 가는 길")
	w.load_map("dungeon_01")
	_go(w, "back", Vector2(1.6, 0.4))
	evs = _run(w, 15.0)
	check(q.step == 1 and q.todo() == "묘지기의 일지 찾기", "묘소에 들어섰다 %d" % q.step)
	check(_of(evs, &"quest_line").size() == 2, "첫 방 %d" % _of(evs, &"quest_line").size())
	check(q.target_pos() == q.spot("rec_0"), "일지 자리")
	_go(w, "rec_0", Vector2(0.6, 0.4))
	evs = _run(w, 25.0)
	check(_of(evs, &"record_read").size() == 1 and q.step == 2, "일지를 읽었다 %d" % q.step)
	check(str(_of(evs, &"record_read")[0]["text"]).contains("열쇠를 삼켰다"), "일지 전문이 기록에 남는다")
	check(q.target_pos() == q.spot("next_floor"), "아래층으로")
	w.load_map("dungeon_01_f2")
	check(q.target_pos() == q.spot("boss"), "문지기 자리")
	w.set_flag("crypt_boss")
	_go(w, "boss")
	evs = _run(w, 20.0)
	check(q.step == 3 and _of(evs, &"quest_line").size() == 2, "쓰러진 문지기 %d" % _of(evs, &"quest_line").size())
	check(q.target_pos() != Vector2.INF, "돌아가는 길")
	w.load_map("ash_01")
	_go(w, "reader")
	evs = _run(w, 80.0)
	check(_lines_in(evs, "m04_same_day") == 8 and _of(evs, &"quest_paid").size() == 1, "같은 날 %d" % _of(evs, &"quest_line").size())
	var fr := q.frags()
	check(fr.size() == 8 and bool(fr[0]["got"]) and not bool(fr[1]["got"]), "그날의 조각 여덟 칸, 첫 칸만 채워짐")


## 씨앗이 달라도 묘소에는 돌아가는 문·일지·보스가 꼭 있고, 보스를 쓰러뜨리면 이야기 조건이 켜진다.
func test_crypt_always_has_quest_spots() -> void:
	var miss := 0
	var bare := 0
	var data := default_data()   # 씨앗마다 들판 아홉 장까지 다시 읽지 않게 하나로(묘소는 씨앗이 바뀌면 새로 짓는다)
	for s in range(1, 41):
		World.release_made()   # 앞 바퀴의 세계를 놓는다(메모리)
		var w := World.new(data, s, "dungeon_01")
		if w.quests.spot("rec_0") == Vector2.INF or w.quests.spot("back") == Vector2.INF or w.quests.spot("next_floor") == Vector2.INF:
			miss += 1
		var near := 0   # 첫 줄이 가리키는 뚜껑 밀린 석관이 도착한 자리 둘레에 있다
		for pr in w.map.props:
			if str(pr.get("m", "")) == "sarcophagus" and MapDef.marker_pos(pr).distance_to(w.map.spawn) < 13.0:
				near += 1
		if near == 0:
			bare += 1
		w.load_map("dungeon_01_f2")
		if w.quests.spot("boss") == Vector2.INF:
			miss += 1
	check(miss == 0, "자리가 빠진 씨앗 %d" % miss)
	check(bare == 0, "첫 방에 석관이 없는 씨앗 %d" % bare)
	World.spawn_default = true
	var b := World.new(default_data(), 3, "dungeon_01_f2")
	World.spawn_default = false
	var boss: Enemy = null
	for e in b.enemies:
		if e.rank == "boss":
			boss = e
	check(boss != null, "문지기가 있다")
	if boss == null:
		return
	b.player.hp_max = 99999.0
	b.player.hp = 99999.0
	b.player.pos = boss.pos + Vector2(-5, 0)
	check(_of(_run(b, 3.0), &"enemy_say").size() == 1, "문지기의 첫마디")
	var evs: Array[Dictionary] = []
	for i in 40:   # 단계마다 한 번에 깎이는 끝이 있어 여러 번 친다
		if boss.state == Enemy.State.DEAD:
			break
		evs.clear()
		b.hit_enemy(boss, 1.0e7, 0.0, Vector2.RIGHT, "skill", &"q")
		evs.append_array(_run(b, 0.5))
	evs.append_array(_run(b, 0.5))
	check(b.flags.has("crypt_boss"), "문지기를 쓰러뜨리면 조건이 켜진다")
	check(_of(evs, &"enemy_say").size() >= 1 and _of(evs, &"enemy_bark").is_empty(), "끝말은 하나만")


func _lines_in(evs: Array[Dictionary], sid: String) -> int:
	return _of(evs, &"quest_line").filter(func(e: Dictionary) -> bool: return str(e["scene"]) == sid).size()


## q_m04b 「허가할 자가 남지 않았다」(g1.3.316): 해독가 → 고원 비석 → 땅 밑 석축의 등불 · 파수병 · 고대 문.
func test_act1_vault_door_quest() -> void:
	for dug: bool in [false, true]:   # 발굴꾼을 풀어 주기 전에도 이야기가 이어진다
		World.release_made()   # 앞 바퀴의 세계를 놓는다(메모리)
		var w := World.new(default_data(), 1, "ash_01")
		var q := w.quests
		w.player.growth.set_open_all(false)
		for id: String in ["q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04"]:
			q.done[id] = true
			w.set_flag(id)
		for sid: String in q.cfg["scenes"]:
			if not sid.begins_with("m04b"):
				q.said[sid] = true
				w.set_flag(str((q.cfg["scenes"][sid] as Dictionary).get("set", "")))
		if dug:
			w.freed["ash_06/e_dig"] = true
			w.flags["z10"] = true
		q.call("_next")
		check(q.cur == "q_m04b" and str(_mark(w, "reader").get("kind", "")) == "new", "해독가 느낌표")
		_go(w, "reader")
		var evs := _run(w, 60.0)
		check(_lines_in(evs, "m04b_desk") == (6 if dug else 3) and w.flags.has("m04b_ask"), "공방 이야기 %d" % _lines_in(evs, "m04b_desk"))
		check(q.target_pos() != Vector2.INF, "고원 비석으로 가는 길(다른 장)")
		w.load_map("ash_05")
		check(q.target_pos() == q.spot("f_stele3"), "고원 비석")
		w.set_flag("rub_3")
		_run(w, 0.2)
		check(q.step == 1 and q.target_pos() != Vector2.INF, "땅 밑으로 가는 길")
		w.load_map("under_01")
		check(q.target_pos() == q.spot("lamp_u6"), "석축 등불")
		_go(w, "lamp_u6")
		evs = _run(w, 14.0)
		check(q.step == 2 and _lines_in(evs, "m04b_wall") == 2, "등이 켜지고 벽을 본다 %d" % _lines_in(evs, "m04b_wall"))
		w.set_flag("under_warden")
		_go(w, "ub3")
		evs = _run(w, 9.0)
		check(q.step == 3 and _lines_in(evs, "m04b_hand") == 1, "파수병의 손")
		_go(w, "vault_door", Vector2(-2.6, 1.6))
		evs = _run(w, 40.0)
		check(_lines_in(evs, "m04b_door") == 4 and _of(evs, &"quest_paid").size() == 1 and w.flags.has("q_m04b"), "고대 문 %d" % _lines_in(evs, "m04b_door"))
		w.load_map("ash_01")
		_go(w, "reader")
		evs = _run(w, 40.0)
		check(_lines_in(evs, "m04b_warm") == (3 if dug else 2), "해독가에게 돌아와서 %d" % _lines_in(evs, "m04b_warm"))


## 석축의 파수병은 등을 켜기 전에는 없고(광산 뒷문 앞이라), 켜면 일어서고, 쓰러뜨리면 이야기 조건이 켜진다.
func test_under_warden_flag() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 2, "under_01")
	World.spawn_default = false
	var at := w.quests.spot("ub3")
	check(w.enemies.all(func(e: Enemy) -> bool: return e.name != "석축의 파수병"), "등을 켜기 전에는 없다")
	w.set_flag("q_m04b.2")
	_run(w, 0.2)
	var foe: Enemy = null
	for e in w.enemies:
		if e.rank == "named" and e.pos.distance_to(at) < 12.0:
			foe = e
	check(foe != null, "파수병이 있다")
	if foe == null:
		return
	check(foe.name == "석축의 파수병" and foe.kind == "warden", "제7호는 공방 안에 있다 — 여기 선 이는 " + foe.name)
	for i in 40:
		if foe.state == Enemy.State.DEAD:
			break
		w.hit_enemy(foe, 1.0e7, 0.0, Vector2.RIGHT, "skill", &"q")
		_run(w, 0.3)
	check(w.flags.has("under_warden"), "쓰러뜨리면 조건이 켜진다")


## 고대 문은 q_m04b를 마쳐야 열린다. 이미 너머에 가 본 저장은 막히지 않는다(g1.3.316).
func test_vault_door_locked_until_quest() -> void:
	var w := World.new(default_data(), 1, "under_01")
	w.player.set_level(30, 0.0)   # 룬 공방은 레벨 29~32 — 레벨 문턱이 아니라 퀘스트 잠금을 본다
	var try_door := func() -> Array[Dictionary]:
		w.set("_locked_hint_t", -99.0)
		_go(w, "vault_door", Vector2.ZERO)
		w.exit_want = "vault_door"
		return _run(w, 0.3)
	_run(w, 2.0)
	var evs: Array[Dictionary] = try_door.call()
	check(_of(evs, &"exit_used").is_empty() and _of(evs, &"locked").size() == 1, "마치기 전에는 닫혀 있다")
	check(str(_of(evs, &"locked")[0]["text"]).contains("해독가"), "누구를 찾아갈지 알려 준다")
	w.quests.cur = "q_m04b"
	w.quests.step = 1
	evs = try_door.call()
	check(str(_of(evs, &"locked")[0]["text"]).contains("등불 켜기"), "하는 중이면 지금 할 일을 알려 준다")
	w.visited["dungeon_03"] = true
	evs = try_door.call()
	check(_of(evs, &"exit_used").size() == 1, "가 본 저장은 열린다")
	var w2 := World.new(default_data(), 1, "under_01")
	w2.player.set_level(30, 0.0)
	w2.set_flag("q_m04b")
	_run(w2, 2.0)
	_go(w2, "vault_door", Vector2.ZERO)
	w2.exit_want = "vault_door"
	check(_of(_run(w2, 0.3), &"exit_used").size() == 1, "퀘스트를 마치면 열린다")


## 1막 q_m02b 「대답하는 불」(g1.3.345): 문 → 왕의 다리 비석 → 봉화지기의 일지 → 오르반 → 불 둘 → 문지기가 온다.
func test_act1_beacon_quest() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 1, "ash_01")
	World.spawn_default = false
	var q := w.quests
	w.player.growth.set_open_all(false)
	for id: String in ["q_m01", "q_m02"]:
		q.call("_mark_done", id, true)
	q.call("_next")
	check(q.cur == "q_m02b", "다음은 대답하는 불: %s" % q.cur)
	w.spawn_enabled = true
	w.call("_spawn_enemies")
	var foes := func() -> Array: return _standing(w).filter(func(e: Enemy) -> bool: return str((w._pack_specs.get(e.pack, {}) as Dictionary).get("label", "")) == "등진 병사들")
	check(foes.call().is_empty(), "등진 병사들은 아직 없다")
	_go(w, "gatekeeper")
	var evs := _run(w, 60.0)
	check(_lines_in(evs, "m02b_gate") == 6 and w.flags.has("m02b_ask"), "문지기의 부탁 여섯 줄(%d)" % _lines_in(evs, "m02b_gate"))
	check(q.target_pos() == q.spot("w_stele_king"), "왕의 다리 비석으로")
	for s: Array in [["w_rem_mill", "m02b_mill", 1], ["w_rem_bridge", "m02b_bridge", 2], ["w_rem_grave", "m02b_graves", 2]]:
		check(not q.said.has(s[1]), "멀리서 지나가 버리지 않는다 %s" % s[1])
		for e: Enemy in w.enemies.duplicate():
			if e.pos.distance_to(q.spot(str(s[0]))) < 40.0 and not w.map.zone_at(e.pos).has("hold") and str((w._pack_specs.get(e.pack, {}) as Dictionary).get("label", "")) != "등진 병사들":
				w.enemies.erase(e)
				w.active.erase(e)
		_go(w, str(s[0]))
		evs = _run(w, 20.0)
		check(_lines_in(evs, str(s[1])) == int(s[2]), "%s %d줄" % [s[1], _lines_in(evs, str(s[1]))])
	# 등진 병사 열: 다가가도 돌아보지 않고, 하나를 치면 모두 깬다
	var row: Array = foes.call()
	check(row.size() == 10, "등진 병사 열(%d)" % row.size())
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	if row.size() == 10:
		var one: Enemy = row[0]
		w.player.place(w.nav.nearest_walkable(one.pos + Vector2(-3.0, 0), 3.0))
		_run(w, 4.0)
		check(row.all(func(e: Enemy) -> bool: return e.state == Enemy.State.IDLE), "다가가도 그대로 서 있다")
		one.take_hit(1.0, Vector2.RIGHT, 0.0)
		w.wake_pack(one)
		_run(w, 1.0)
		check(row.all(func(e: Enemy) -> bool: return e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN), "하나를 치면 무리째 깬다 %s" % str(row.map(func(e: Enemy) -> int: return e.state)))
	w.player.place(w.nav.nearest_walkable(q.spot("w_stele_king") + Vector2(1.5, 1.5), 3.0))
	w.inter.finish_for_test(w, "w_stele_king")
	_run(w, 0.2)
	check(q.step == 1 and w.player.growth.glyphs.has("salbyeol"), "비석 → 살별")
	w.inter.finish_for_test(w, "w_rem_beacon")
	_run(w, 0.2)
	check(q.step == 2 and q.target_pos() == q.spot("w_post_named"), "일지 → 첫 초소")
	# 오르반: 불 둘에 군사들이 멈춘다
	var orban: Enemy = null
	for e: Enemy in _standing(w):
		if e.named_id == "orban":
			orban = e
	check(orban != null, "봉화지기 오르반이 초소에 있다")
	if orban == null:
		return
	check(orban.level >= 6, "레벨 %d" % orban.level)
	w.player.place(w.nav.nearest_walkable(orban.pos + Vector2(-4, 0), 3.0))
	var mates := _standing(w).filter(func(e: Enemy) -> bool: return e != orban and w.call("_same_watch", orban, e) and e.pos.distance_to(orban.pos) < 20.0)
	check(mates.size() >= 3, "곁의 군사 %d" % mates.size())
	w.wake_pack(orban)
	w.call("_boss_act", orban, {"do": "halt", "r": 30.0, "time": 4.0})
	_run(w, 0.4)
	var at := {}
	for e: Enemy in mates:
		at[e.id] = e.pos
	_run(w, 1.0)
	check(mates.all(func(e: Enemy) -> bool: return e.state == Enemy.State.HURT or e.pos.distance_to(at[e.id] as Vector2) < 0.3), "불 둘: 제자리에 멈춘다")
	orban.hp = 0.0
	orban.drop_dead()
	w.call("_on_kill", orban, Vector2.RIGHT)
	evs = _run(w, 0.2)
	check(w.flags.has("orban") and w.is_freed("w_post") and w.is_lamp_lit("lamp_fort", "ash_01"), "그가 쓰러지면 초소가 풀리고 봉화가 켜진다")
	check(foes.call().is_empty(), "등진 병사들도 쓰러진다")
	w.enemies.clear()
	w.active.clear()
	_run(w, 40.0)
	check(q.step == 3, "봉화 곁으로 %d" % q.step)
	_go(w, "lamp_fort")
	_run(w, 40.0)
	check(w.flags.has("m02b_two"), "불 둘")
	evs = _run(w, 120.0)
	check(w.flags.has("q_m02b") and _of(evs, &"quest_paid").size() == 1 and q.cur == "q_m03", "q_m02b 끝 → %s" % q.cur)
	_go(w, "w_fourth")
	evs = _run(w, 45.0)
	check(_lines_in(evs, "m02b_fourth") == 3, "무덤 밭의 문지기")


func _standing(w: World) -> Array:
	return w.enemies.filter(func(e: Enemy) -> bool: return e.state != Enemy.State.DEAD)


## 새로 끼워 넣은 퀘스트: 뒤 이야기를 이미 시작한 저장은 되돌려 보내지 않고, 아직 안 시작한 저장은 새 퀘스트부터.
func test_inserted_quest_in_old_save() -> void:
	var w := _world()
	var q := w.quests
	for id: String in ["q_m01", "q_m02"]:
		q.call("_mark_done", id, true)
	var d := q.save_state()
	d["cur"] = "q_m03"
	d["step"] = 2
	var w2 := _world()
	w2.quests.load_state(d)
	check(w2.quests.cur == "q_m03" and w2.quests.step == 2 and w2.quests.done.has("q_m02b"), "하던 q_m03을 이어서: %s %d" % [w2.quests.cur, w2.quests.step])
	check(not w2.flags.has("m02b_two") and w2.flags.has("q_m02b"), "못 본 장면의 조건은 켜지 않는다")
	d["step"] = 0
	var w3 := _world()
	w3.quests.load_state(d)
	check(w3.quests.cur == "q_m02b" and w3.quests.step == 0, "아직이면 새 퀘스트부터: %s" % w3.quests.cur)
