extends FavorCase
## 직업마다 다른 짧은 장면(1막부터 7막).


func test_class_scenes_in_act1() -> void:
	_class_scenes({"c1_ber": ["berserker", ["pro_woke", "w_lost_guard"]], "c1_hun": ["hunter", ["pro_woke"]], "c1_mag": ["mage", ["q_s21"]]})


func test_class_scenes_in_acts_2_and_3() -> void:
	_class_scenes({"c2_ber": ["berserker", ["m05c_allow"]], "c2_hun": ["hunter", ["m05d_lit", "m05d_back"]], "c2_mag": ["mage", ["m05c_allow"]],
		"c3_ber": ["berserker", ["q_m05f", "m06_ask"]], "c3_ber2": ["berserker", ["q_m06", "c3_ber", "m07_ask"]], "c3_mag": ["mage", ["m05f_ask", "m05f_three"]]})


func test_class_scenes_in_acts_4_and_5() -> void:
	_class_scenes({"c4_ber": ["berserker", ["q_m08", "m08_gate", "m10c_ask"]], "c4_hun": ["hunter", ["m10b_chart", "m10c_ask"]], "c4_mag": ["mage", ["m08_gate", "q_m09"]],
		"c5_ber": ["berserker", ["q_m14", "later:q_m14"]], "c5_hun": ["hunter", ["q_m14"]], "c5_mag": ["mage", ["m11_tell", "c2_mag"]]})


func test_class_scenes_in_acts_6_and_7() -> void:
	_class_scenes({"c6_ber": ["berserker", ["m16c_captain", "m16c_cut", "m16c_jail"]], "c6_hun": ["hunter", ["m14b_ask"]],
		"c7_hun": ["hunter", ["m19_kinan", "m19_rope", "m19_wake"]], "c7_mag": ["mage", ["q_m14", "later:q_m14", "m19_out"]]})


## 직업마다 하나씩인 장면: 조건이 차야 말이 나오고, 다른 직업에게는 나오지 않는다. ready = 장면 → [직업, 켤 표시들]
## 세계는 장면마다 한 번만 짓는다: 제 직업으로 조건 전을 보고, 표시를 켠 뒤 남의 직업 둘, 마지막에 다시 제 직업
func _class_scenes(ready: Dictionary) -> void:
	for sid: String in ready:
		var sc: Dictionary = default_data().quests["scenes"][sid]
		var own := str(ready[sid][0])
		World.release_made()
		var w := World.new(default_data(), 1, str(sc["map"]))
		w.set_class(own)
		w.spawn_enabled = false
		w.enemies.clear()
		w.active.clear()
		for other: String in w.data.quests["scenes"]:
			if other != sid:
				w.quests.said[other] = true
		w.quests.cur = ""
		w.quests.set("_rest", 0.0)
		_stand(w, str(sc["at"]))
		check(_of(_run(w, 3.0), &"quest_line").is_empty(), "%s: 조건이 차기 전에는 말이 없다" % sid)
		for k: String in ready[sid][1]:
			w.set_flag(k)
		for i in 3:
			w.lit_lamps["시험%d" % i] = true
		var order: Array = NpcTalk.CLASSES.filter(func(c: String) -> bool: return c != own)
		for cid: String in order + [own]:
			w.set_class(cid)
			check(NpcTalk.need_ok("class:" + cid, w, ""), "직업 조건 %s" % cid)
			_stand(w, str(sc["at"]))
			var n := _of(_run(w, 75.0 if cid == own else 6.0), &"quest_line").size()   # 제 직업이 아니면 여섯 초만 봐도 안다
			check(not bool(w.quests.call("_absent", str(sc["at"]))), "%s: 그 사람이 자리에 있다" % sid)   # 사람은 표시가 켜진 다음 걸음에 나타나므로 돌리고 나서 본다
			eq(n, (sc["lines"] as Array).size() if cid == own else 0, "%s × %s 줄 수" % [sid, cid])
			check(w.flags.has(sid) == (n > 0), "%s × %s: 들으면 남는다" % [sid, cid])
