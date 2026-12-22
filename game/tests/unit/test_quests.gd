extends TestCase
## 메인 이야기 진행(g1.3.275): 1막 q_m01·q_m02가 처음부터 끝까지 이어지나 · 안 듣고 가도 막히지 않나 · 머리 위 표시 · 저장.


func _world() -> World:
	var w := World.new(default_data(), 1, "field_01")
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
	check(w.flags.has("q_m02") and q.cur == "" and q.todo() == "", "q_m02 끝")
	check(w.player.growth.flags.has("sera_gift"), "세라가 이야기 속에서 첫 룬을 건넨다")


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
	var w := _world()
	var n := 0
	for f: Dictionary in w.data.quests["favors"]:
		var m := _mark(w, str(f["giver"]))
		if m.is_empty():
			continue
		n += 1
		check(not bool(m["main"]), "%s 부탁은 작은 표시" % f["giver"])
	check(n >= 2, "들판에 부탁 표시가 있다(%d)" % n)
	check(str(_mark(w, "arin").get("kind", "")) == "new", "아린 = 느낌표")
	w.talk_met["arin"] = true
	check(str(_mark(w, "arin").get("kind", "")) == "doing", "들은 뒤 = 흐린 물음표")
	w.set_flag("q_s03")
	check(_mark(w, "arin").is_empty(), "끝나면 사라짐")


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
	var w := _world()
	for mk in w.map.markers_of("lamp"):
		var at := MapDef.marker_pos(mk)
		var q := w.nav.nearest_walkable(at, 8.0)
		var d := q.distance_to(at)
		check(d <= float(mk["r"]) - 0.5, "%s 등불까지 %.1fm(켜지는 거리 %.1fm)" % [mk["id"], d, mk["r"]])
		check(not w.nav.find_path(w.nav.nearest_walkable(Vector2(-3.7, -20.0), 3.0), q).is_empty(), "%s 등불까지 길" % mk["id"])


func test_trail_length() -> void:
	var p := Quests.cut_path(Vector2.ZERO, PackedVector2Array([Vector2(10, 0), Vector2(10, 30)]), 24.0)
	check(p.size() == 3 and p[2].is_equal_approx(Vector2(10, 14)), "빛길 24m에서 자름 %s" % p)


## 지역 이름 띠는 머리 위 표시와 겹치면 비켜 준다(g1.3.282). 빈 자리가 없으면 제자리.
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
