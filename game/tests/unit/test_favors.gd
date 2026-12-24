extends TestCase
## 부탁마다 처음부터 끝까지(보상·저장·뒷이야기)와 1막 직업 장면. 부탁이 늘어 test_quests가 10분 제한에 닿아 따로 나눔(g1.3.572).


func _run(w: World, sec: float, cmd: PlayerCmd = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := cmd if cmd != null else PlayerCmd.new()
	for i in int(sec / w.dt):
		w.step(c)
		c.clear_presses()
		out.append_array(w.events.drain())
	return out


func _run_until(w: World, sec: float, flag: String) -> void:
	var left := sec
	while left > 0.0 and not w.flags.has(flag):
		_run(w, 1.0)
		left -= 1.0
	_run(w, minf(5.0, maxf(left, 0.0)))


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == kind)


func _stand(w: World, who: String) -> void:
	w.player.pos = w.nav.nearest_walkable(w.quests.spot(who) + Vector2(0.9, 0.9), 3.0)
	w.player.prev_pos = w.player.pos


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
			_run_until(w, 90.0, str(f["open"]))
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
		_run_until(w, 130.0, flag)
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
