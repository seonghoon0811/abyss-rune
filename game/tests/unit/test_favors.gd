extends FavorCase
## 앞쪽 부탁과 1막 직업 장면(나머지 부탁은 test_favors_mid·test_favors_late).


func test_favors_run_to_the_end() -> void:
	run_favors(0, 14)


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
