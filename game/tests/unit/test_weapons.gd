extends TestCase
## 무기 바꾸기 틀(12-23, 기획서 03 2-2 「직업마다 무기 넷」): balance classes.<직업>.kits에 무기를 적고, 몸·전직 기술은 정의의
## weapon으로 그 무기에 묶는다(없으면 직업 첫 무기). 싸움 밖에서 growth.swap_time초 동안 바꿔 쥐고, 움직이거나 치거나 맞으면 끊김.
## Q·W·전직 갈래·몸 기술 단련 점은 무기마다 따로, E·R·F 글자·기술 대기는 함께. 새 무기 아홉은 연출 전이라 wip로 꺼 둔다.
## 여기서는 시험용 무기 하나(「시험 검」 tk)를 끼워 틀만 본다 — 실제 무기 아홉의 기술 규칙은 무기마다 따로 시험.


## 대검 직업에 시험 무기 tk(Q t_q · W t_w, 평타 첫 타 4.5m, 걸음 ×1.1)를 끼운 데이터.
func _kit_data(wip := false) -> GameData:
	var base := default_data()
	var bal: Dictionary = base.balance.duplicate(true)
	var cl: Dictionary = bal["classes"]["berserker"]
	var combo: Dictionary = (bal["combo"] as Dictionary).duplicate(true)
	combo["hits"][0]["range"] = 4.5
	cl["kits"] = {
		"gs": {"name": "대검", "kind": "greatsword"},
		"tk": {"name": "시험 검", "kind": "greatsword", "wip": wip, "speed_k": 1.1, "combo": combo,
			"loadout": {"skill_q": "t_q", "skill_w": "t_w"}},
	}
	var arts: Dictionary = cl["arts"]
	for id: String in ["t_q", "t_w"]:
		var a: Dictionary = (arts["hoeri"] as Dictionary).duplicate(true)
		a["weapon"] = "tk"
		a["lv"] = 1
		a["name"] = "시험 " + id
		a.erase("wip")
		arts[id] = a
	var d := GameData.from_dicts(bal, base.input)
	d.class_id = "berserker"
	return d


func _world(d: GameData) -> World:
	var w := World.new(d, 1, "test_open")
	w.player.since_fight = 99.0
	return w


## 바꿔 쥐는 시간만큼 가만히 둔다.
func _wait(w: World, secs: float) -> void:
	for i in int(ceil(secs / w.dt)) + 2:
		w.step(PlayerCmd.new())


## 처음 쥔 무기(직업 무기)의 기술 묶음·처음 칸은 이전과 같다 — 새 무기 기술(weapon이 다른 것)만 빠짐.
func test_no_kits_same_as_before() -> void:
	var d := default_data()
	for cid: String in ["berserker", "hunter", "mage"]:
		var k0 := d.kits(cid).get(d.weapon(cid), {}) as Dictionary
		check(d.weapon(cid) == str(d.class_info(cid)["weapon"]) or str(k0.get("kind", "")) == str(d.class_info(cid)["weapon"]),
			"%s: 처음 쥔 무기 = 직업 무기(%s)" % [cid, d.weapon(cid)])
		var arts: Dictionary = d.class_info(cid)["arts"]
		var pool := d.skill_pool(cid)
		for id: String in arts:
			if arts[id] is Dictionary:
				var mine := str((arts[id] as Dictionary).get("weapon", d.default_weapon(cid))) == d.default_weapon(cid)
				check(pool.has(id) == mine, "%s: 몸 기술 %s %s" % [cid, id, "그대로" if mine else "다른 무기 것이라 빠짐"])
		eq(str(d.loadout(cid)["skill_q"]), str(d.class_info(cid)["loadout"]["skill_q"]), "%s: 처음 Q 그대로" % cid)
	d.class_id = "berserker"
	var w := World.new(d, 1, "test_open")
	eq(w.request_weapon("tk"), "없는 무기", "없는 무기는 못 바꿈")


## 무기마다 몸 기술이 나뉜다: 첫 무기엔 회리, 시험 검엔 t_q · t_w. 글자(E·R·F)는 함께.
func test_pool_split_by_weapon() -> void:
	var d := _kit_data()
	eq(d.default_weapon(), "gs", "첫 무기 = kind가 직업 무기와 같은 gs")
	eq(d.weapon(), "gs", "처음엔 첫 무기")
	var p0 := d.skill_pool()
	check(p0.has("hoeri") and not p0.has("t_q"), "첫 무기: 회리 있고 시험 기술 없음")
	d.weapon_id = "tk"
	var p1 := d.skill_pool()
	check(p1.has("t_q") and p1.has("t_w") and not p1.has("hoeri"), "시험 검: 시험 기술만")
	check(p1.has("jat") and p1.has("salbyeol"), "글자(E·R)는 무기가 바뀌어도 있음")
	var lo := d.loadout()
	eq(str(lo["skill_q"]), "t_q", "시험 검 처음 Q")
	eq(str(lo["skill_w"]), "t_w", "시험 검 처음 W")
	eq(str(lo["skill_e"]), "jat", "E는 직업 것 그대로")
	near(float((d.section("combo")["hits"] as Array)[0]["range"]), 4.5, 0.001, "평타는 무기 것(첫 타 4.5m)")
	eq(d.art_weapons()["t_q"], "tk", "t_q는 시험 검 기술")
	eq(d.art_weapons()["hoeri"], "gs", "회리는 첫 무기 기술")


## 싸움 중엔 못 바꾸고, 싸움 밖이면 3초 뒤 바뀐다 — Q·W·평타·걸음이 무기 것, E·R·F와 생명은 그대로.
func test_swap_after_time() -> void:
	var d := _kit_data()
	var w := _world(d)
	var speed0 := w.player.speed
	w.player.since_fight = 0.0
	check(w.request_weapon("tk") != "", "싸움 중엔 못 바꿈")
	w.player.since_fight = 99.0
	eq(w.request_weapon("gs"), "이미 쥔 무기", "쥔 무기로는 안 바꿈")
	w.player.hp = w.player.hp_max * 0.6
	var hp0 := w.player.hp
	eq(w.request_weapon("tk"), "", "싸움 밖: 바꾸기 시작")
	_wait(w, 1.0)
	eq(d.weapon(), "gs", "1초엔 아직 첫 무기")
	_wait(w, 2.2)
	eq(d.weapon(), "tk", "3초 지나 시험 검")
	eq(str(w.player.growth.skill_slots["skill_q"]), "t_q", "Q = 시험 검 처음 칸")
	eq(str(w.player.growth.skill_slots["skill_w"]), "t_w", "W = 시험 검 처음 칸")
	eq(str(w.player.growth.skill_slots["skill_e"]), "jat", "E 그대로")
	near(float(w.player.combo_hits[0]["range"]), 4.5, 0.001, "평타 첫 타 4.5m")
	near(w.player.speed, speed0 * 1.1, 0.001, "걸음 ×1.1")
	check(w.player.hp >= hp0 - 0.01, "생명은 줄지 않음")
	eq(w.player.growth.weapon, "tk", "성장에 쥔 무기 적힘")
	w.player.hp = w.player.hp_max * 0.4
	w.player.rune = 7.0
	w.set_weapon("gs")
	near(w.player.hp, w.player.hp_max * 0.4, 0.01, "바꾼 순간 생명 그대로(다시 만들어도 다 차지 않음)")
	near(w.player.rune, 7.0, 0.01, "룬빛 그대로")


## 바꾸는 동안 움직이거나 맞으면 끊기고 원래 무기로 남는다.
func test_swap_cut() -> void:
	var d := _kit_data()
	var w := _world(d)
	w.request_weapon("tk")
	_wait(w, 0.5)
	var mv := PlayerCmd.new()
	mv.move_held = true
	mv.cursor = w.player.pos + Vector2(5, 0)
	w.step(mv)
	eq(w.swap_to, "", "움직이면 끊김")
	_wait(w, 3.2)
	eq(d.weapon(), "gs", "끊긴 뒤에도 첫 무기")
	w.player.since_fight = 99.0
	w.request_weapon("tk")
	_wait(w, 0.5)
	w.player.take_hit(5.0)
	w.step(PlayerCmd.new())
	eq(w.swap_to, "", "맞으면 끊김")
	_wait(w, 3.2)
	eq(d.weapon(), "gs", "맞아 끊긴 뒤에도 첫 무기")


## 무기마다 Q·W·전직 갈래를 기억한다: 첫 무기 W를 바꾸고 전직한 뒤 시험 검에 갔다 오면 그대로.
func test_slots_and_path_remembered() -> void:
	var d := _kit_data()
	var w := _world(d)
	var g := w.player.growth
	g.skill_slots["skill_w"] = "dorikkae"
	g.path = "gs.hwatotjigi"
	w.set_weapon("tk")
	eq(g.path, "", "시험 검은 아직 전직 안 함")
	eq(str(w.player.growth.skill_slots["skill_q"]), "t_q", "시험 검 Q")
	w.player.growth.skill_slots["skill_w"] = "t_q"
	w.set_weapon("gs")
	g = w.player.growth
	eq(str(g.skill_slots["skill_w"]), "dorikkae", "첫 무기 W 기억")
	eq(str(g.skill_slots["skill_q"]), "hoeri", "첫 무기 Q 기억")
	eq(g.path, "gs.hwatotjigi", "첫 무기 전직 갈래 기억")
	w.set_weapon("tk")
	eq(str(w.player.growth.skill_slots["skill_w"]), "t_q", "시험 검 W 기억")


## 기술 대기는 바꿔도 그대로 흐른다(바꿔서 대기 지우기 막음).
func test_cooldown_kept() -> void:
	var d := _kit_data()
	var w := _world(d)
	w.player.skill_cd["skill_e"] = 20.0
	w.player.skill_cd["skill_q"] = 8.0
	w.request_weapon("tk")
	_wait(w, 3.2)
	eq(d.weapon(), "tk", "바뀜")
	between(float(w.player.skill_cd.get("skill_e", 0.0)), 15.0, 17.5, "E 대기 20초 → 3초 남짓 흐른 만큼만 줆")
	between(float(w.player.skill_cd.get("skill_q", 0.0)), 3.0, 5.5, "Q 대기도 칸에 남음")


## 단련 점은 무기마다: 첫 무기 몸 기술에 쓴 점은 시험 검에서 세지 않고, 글자에 쓴 점은 함께 센다. 첫 Q는 무기마다 공짜.
func test_points_per_weapon() -> void:
	var d := _kit_data()
	var w := _world(d)
	var g := w.player.growth
	g.level = 10
	g.learned["hoeri"] = 3
	g.learned["dorikkae"] = 2
	g.learned["jat"] = 2
	var gs_spent := g.spent()
	eq(gs_spent, 2 + 2 + 2, "첫 무기: 회리 3(1 공짜)+도리깨 2+글자 2")
	w.set_weapon("tk")
	g = w.player.growth
	eq(int(g.learned.get("t_q", 0)), 1, "시험 검 Q는 배운 채 시작")
	eq(g.spent(), 2, "시험 검: 글자 2만(첫 무기 몸 기술은 안 셈)")
	eq(int(g.learned["hoeri"]), 3, "첫 무기 랭크는 남아 있음")
	w.set_weapon("gs")
	eq(w.player.growth.spent(), gs_spent, "첫 무기로 돌아오면 그대로")


## 저장하고 불러오면 쥔 무기·칸·다른 무기의 기억이 그대로.
func test_save_roundtrip() -> void:
	var d := _kit_data()
	var w := _world(d)
	w.player.growth.skill_slots["skill_w"] = "dorikkae"
	w.set_weapon("tk")
	var pack := SaveStore.pack(w, "test", 0, "")
	var d2 := _kit_data()
	var w2 := World.new(d2, 1, "test_open")
	SaveStore.apply(w2, pack)
	eq(d2.weapon(), "tk", "불러온 뒤 시험 검")
	eq(str(w2.player.growth.skill_slots["skill_q"]), "t_q", "Q 그대로")
	near(float(w2.player.combo_hits[0]["range"]), 4.5, 0.001, "평타도 시험 검 것")
	w2.set_weapon("gs")
	eq(str(w2.player.growth.skill_slots["skill_w"]), "dorikkae", "첫 무기 W 기억도 저장됨")
	var d3 := _kit_data()
	var w3 := World.new(d3, 1, "test_open")
	w3.load_weapon("tk")
	SaveStore.apply(w3, SaveStore.pack(w2, "test", 0, ""))
	eq(d3.weapon(), "gs", "첫 무기로 저장한 것을 불러오면 첫 무기로 돌아옴")


## 직업을 바꾸면 첫 무기로.
func test_class_change_resets_weapon() -> void:
	var d := _kit_data()
	var w := _world(d)
	w.set_weapon("tk")
	w.set_class("hunter")
	eq(d.weapon_id, "", "새 직업은 첫 무기")
	eq(w.player.growth.weapon, "", "성장에도 첫 무기")


## 연출 전 무기(kits에 wip true)는 받는 판에서 빠지고, 그 무기 기술(wip)도 같이 빠진다.
func test_wip_kit_dropped() -> void:
	var d := _kit_data(true)
	for id: String in ["t_q", "t_w"]:
		d.balance["classes"]["berserker"]["arts"][id]["wip"] = true
	var was := GameData.wip_force
	GameData.wip_force = false
	d._drop_wip()
	GameData.wip_force = was
	check(not d.kits().has("tk"), "꺼진 판: 시험 검 없음")
	check(not d.skill_pool().has("t_q"), "꺼진 판: 시험 검 기술 없음")
	d.class_id = "berserker"
	var w := World.new(d, 1, "test_open")
	w.player.since_fight = 99.0
	eq(w.request_weapon("tk"), "없는 무기", "꺼진 무기로는 못 바꿈")
