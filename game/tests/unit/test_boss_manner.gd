extends TestCase
## 보스의 몸가짐(g1.3.241, 성훈 님 12-22 「허수아비 마냥 서있고 뭔 패턴들만 나오는게 문제」): 지키는 문 앞에서 시작하고,
## 기술 사이에 사람을 본 채 걷고, 문에 다가가면 막고, 멀어지면 돌아가고, 쓰러진 몸이 남는다. 모든 공격은 몸동작이 있다.

const MAP := "dungeon_01_f2"
const OWN := {"monastery_01": "lampkeeper", "dungeon_01": "gatekeeper", "dungeon_02": "morc", "dungeon_03": "colossus", "rift_01": "rift_mother", "rift_02": "crystal_predator",
	"seal_01": "gate_warden", "rift_04": "swarm_mother", "rift_03": "ember_eater", "spring_01": "root_mother", "cathedral_04": "cathedral_guardian", "fort_01": "fort_lord", "aqueduct_01": "aque_eater", "shrine_02": "shrine_priest", "glim_02": "lamp_eater", "foundry_01": "colossus_41", "cistern_01": "ice_lord", "tomb_01": "bargon",
	"seal_01:2": "kinan_rope"}   ## 전용 동작을 다 갖춘 보스(한 지도에 둘이면 둘째는 이름표 뒤에 :2, 기술은 kits에서)


func _world() -> World:
	World.spawn_default = true
	var w := World.new(default_data(), 7, MAP)
	World.spawn_default = false
	w.auto_on = false
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	return w


func _boss(w: World) -> Enemy:
	for e in w.enemies:
		if e.rank == "boss":
			return e
	return null


## 이 보스의 동작 묶음: 사람 뼈대는 함께 구운 것, 제 뼈대를 가진 몸은 그 몸 안에 있다.
func _lib(kind: String) -> AnimationLibrary:
	if kind in ["crystal_predator", "root_mother"]:
		return load("res://assets/characters/beast/beast_moves.res")
	var path := "res://assets/characters/creatures/%s.glb" % kind
	if not ResourceLoader.exists(path):
		return load("res://assets/characters/boss_moves.res")
	var body := (load(path) as PackedScene).instantiate()
	var ap: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	var lib := ap.get_animation_library("")
	body.free()
	return lib


func test_predator_eats_pillars_and_loses_shell_by_crashing() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "rift_02_f2")
	World.spawn_default = false
	w.auto_on = false
	var e := _boss(w)
	check(e != null and e.kind == "crystal_predator" and e.manner != null, "결정 포식자에게 몸가짐이 있다")
	check(w.rules.veins.size() >= 5, "방에 결정 기둥이 선다 %d" % w.rules.veins.size())
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	w.player.place(e.pos + Vector2(5, 0))
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var n := w.rules.vein_up.count(true)
	e._start_move(e._move_def("cp_eat"), w)
	for i in int(12.0 / w.dt):
		w.step(PlayerCmd.new())
		w.events.drain()
		if e.shell > 0:
			break
	check(e.shell == 1 and w.rules.vein_up.count(true) == n - 1, "기둥을 먹으면 껍질이 한 겹 는다")
	var hp := e.hp
	e.take_hit(100.0, Vector2.from_angle(e.facing), 0.0)
	check(hp - e.hp < 95.0, "껍질만큼 덜 아프다 %.1f" % (hp - e.hp))
	# 기둥을 등지고 서서 돌진을 받게 한다
	var at := w.rules.veins[w.rules._near_vein(e.home)]
	var d := (at - e.home).normalized()
	e.teleport(at - d * 7.0)
	w.player.place(at - d * 2.0)
	e._enter(Enemy.State.CHASE)
	e._start_move(e._move_def("cp_charge"), w)
	for i in int(3.0 / w.dt):
		w.step(PlayerCmd.new())
		w.events.drain()
		if e.daze_why == "crash":
			break
	check(e.daze_why == "crash" and e.shell == 0, "기둥을 들이받으면 껍질이 벗겨지고 휘청인다")


func test_rift_mother_comes_from_the_quiet_side() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "rift_01_f2")
	World.spawn_default = false
	w.auto_on = false
	var e := _boss(w)
	check(e != null and e.kind == "rift_mother" and e.manner != null, "균열의 어미에게 몸가짐이 있다")
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	w.player.place(e.pos + Vector2(3, 0))
	e.wake()
	e.manner.rouse = 0.0
	for id: String in ["rm_call", "rm_call2"]:
		w.step(PlayerCmd.new())
		w.events.drain()
		e._start_move(e._move_def(id), w)
		var at := w.player.pos
		var voices: Array[Vector2] = []
		var up := Vector2.INF
		for i in int(2.0 / w.dt):
			w.step(PlayerCmd.new())
			for ev: Dictionary in w.events.drain():
				if ev["kind"] == &"rift_voice":
					voices.append(ev["pos"])
				elif ev["kind"] == &"enemy_blink":
					up = ev["to"]
		check(voices.size() == (1 if id == "rm_call" else 2) and up != Vector2.INF, "%s: 목소리가 나고 다른 자리에서 솟는다" % id)
		for v in voices:
			check((v - at).normalized().dot((up - at).normalized()) < -0.3, "%s: 목소리가 난 쪽에서는 나오지 않는다" % id)
		e._enter(Enemy.State.CHASE)


func test_gait_speeds_match_clips() -> void:
	var lib: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	for f: String in ["giant_clips", "morc_clips", "colossus_clips", "plinth_clips", "lord_clips", "priest_clips", "keeper_clips", "gate_clips", "foe_clips", "weapon_clips", "rune_clips", "levy_clips", "forest_clips", "crown_clips", "oslan_clips", "gait_clips", "own_clips_m"]:
		var gaits: Dictionary = (load("res://tools/anim/%s.gd" % f) as GDScript).get_script_constant_map()["GAITS"]
		for k: String in gaits:
			var g: Dictionary = gaits[k]
			check(GiantClips.SPEED.has(k), "%s 걸음 빠르기가 적혀 있다" % k)
			check(absf(GiantClips.gait_speed(k) - float(g["stride"]) / float(g["t"])) < 0.02, "%s: 발이 미끄러지지 않는 빠르기" % k)
			check(lib.has_animation(k), "%s 동작이 구워져 있다" % k)


## 몸가짐이 있는 보스의 모든 기술은 그 몸으로 짠 동작을 쓰고, 동작이 끝나기 전에 기술이 끝나지 않는다.
## 같은 칸을 두 뜻으로 쓰면 보스가 걷지 못한다(g1.3.705: 바르곤이 합친 판에서 제자리에 섰음).
func test_manner_cells_keep_their_kind() -> void:
	var all: Dictionary = GameData.load_default().section("boss")["manners"]
	for kind: String in all:
		if not all[kind] is Dictionary:
			continue
		var m: Dictionary = all[kind]
		check(m.get("still", []) is Array, kind + ": still은 돌지 않는 몸짓의 목록")
		check(m.get("stiff_at", 3.0) is float, kind + ": stiff_at은 끝 동작이 굳는 때(초)")


func test_every_move_has_its_own_motion() -> void:
	var b := default_data().section("boss")
	for map: String in OWN:
		var lib := _lib(OWN[map])
		for id: Variant in b["kits"].get(OWN[map], b["kits_by_map"].get(map, [])):
			var m: Dictionary = b["moves"][str(id)]
			var n := 0
			for a: Array in m.get("anim", []):
				n += int(lib.has_animation(str(a[1])))
			check(n > 0, "%s: 이 보스 몸으로 짠 동작을 쓴다" % id)
			for st: Dictionary in m["strikes"]:
				check(float(st["t"]) < float(m["time"]), "%s: 판정이 기술 안에 있다" % id)
		var man: Dictionary = b["manners"][OWN[map]]
		for k: String in ["run", "fall", "kneel", "end"]:
			check(lib.has_animation(BossManner.make(man).clip(k)), "%s: %s 동작이 있다" % [OWN[map], k])


func test_morc_wall_follows_and_falls_silent() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "dungeon_02_f2")
	World.spawn_default = false
	w.auto_on = false
	var e := _boss(w)
	check(e != null and e.kind == "morc" and e.manner != null, "모르크에게 몸가짐이 있다")
	var crew := w.rules.crew_of()
	check(crew.size() == 8, "벽 넷에 일꾼 여덟(%d)" % crew.size())
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	w.player.place(e.pos + Vector2(4, 0))
	e.wake()
	e.manner.rouse = 0.0
	var at: Array[Vector2] = []
	for m in crew:
		at.append(m.pos)
	for i in 5:
		w.step(PlayerCmd.new())
	w.events.drain()
	e._start_move(e._move_def("mr_pick"), w)
	var told := 0
	for i in int(3.0 / w.dt):
		w.step(PlayerCmd.new())
		w.events.drain()
	for m in crew:
		told += m.crew_n
	check(told == 2, "내리치면 가까운 벽의 둘이 따라 한다(%d)" % told)
	for i in crew.size():
		check(crew[i].pos.distance_to(at[i]) < 0.6, "일꾼은 벽을 떠나지 않는다")
	for m in crew:
		m.take_hit(1e9, Vector2.RIGHT, 0.0)
	var before := told
	w.rules.echo(e, false)
	for i in 10:
		w.step(PlayerCmd.new())
	told = 0
	for m in crew:
		told += m.crew_n
	check(told == before, "일꾼을 쓰러뜨리면 벽이 조용하다")


## 아홉을 세는 사람(얼굴 없는 영주): 한창 셀 때 짐을 밀어 버리면 처음부터 다시 세고, 여덟까지 세면 다음은 반드시 「아홉」이다.
##  밀려난 짐 쪽으로는 「아홉」의 줄이 그어지지 않는다.
func test_lord_counts_to_nine_and_loses_count() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	w.player.place(Vector2(88, -72))
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("fort_lord", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["fort_01"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	check(r.boss == e and r.loads.size() == BossRules.LOADS, "짐 아홉이 놓인다")
	r.fight_t = 1.0
	e._start_move(e._move_def("lord_nine"), w)
	check(str(e.move["id"]) == "lord_thrust", "아직 다 세지 않았으면 「아홉」은 나오지 않는다")
	r.tally = 4
	r.struck(r.loads[2], 0.5)
	check(r.load_off[2] and r.tally == 0 and e.state == Enemy.State.GROGGY, "짐이 밀리면 셈을 잊고 멈춘다")
	r.tally = 4
	r.struck(r.loads[3], 0.5)
	check(r.load_off[3] and r.tally == 4, "잇달아 밀어도 다시 멈추지는 않는다")
	e.state = Enemy.State.CHASE
	r.tally = BossRules.LOADS - 1
	e._start_move(e._move_def("lord_sweep"), w)
	check(str(e.move["id"]) == "lord_nine", "여덟을 셌으면 다음은 「아홉」")
	check((e.move["strikes"] as Array).size() == 1 + BossRules.LOADS - 2, "밀려난 짐 둘 쪽으로는 줄이 없다")
	World.release_made()


## 빛 도관(수로의 포식자): 다 빨면 하나가 꺼지고 피해가 세진다. 매달린 배를 충분히 치면 게워 내고 꺼진 것이 돌아온다. 쓰러지면 모두 켜진다.
func test_eater_drains_and_coughs_up_the_light() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	w.player.place(Vector2(88, -72))
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("aque_eater", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["aqueduct_01"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	check(r.boss == e and r.pipes.size() == BossRules.PIPES and r.pipe_on.count(true) == BossRules.PIPES, "도관 다섯에 빛이 흐른다")
	var soft := float((e._move_def("ae_bite")["strikes"] as Array)[0]["dmg"])
	for turn in 2:
		var at := r.pipes[r.pipe_on.find(true)]
		e.teleport(at + (r.hub - at).normalized() * 3.4)
		e._enter(Enemy.State.CHASE)
		e.manner.post = at
		e._start_move(e._move_def("ae_latch"), w)
		check(r.pipe_i >= 0 and e.shell_k > 1.2, "도관에 매달리면 배가 빈다")
		if turn == 1:
			e.hp -= e.hp_max * (float(r.cfg["pipes"]["cut"]) + 0.01)
		for i in int(6.0 / w.dt):
			w.step(PlayerCmd.new())
			w.events.drain()
			if r.pipe_i < 0:
				break
		if turn == 0:
			check(r.gulped == 1 and r.pipe_on.count(true) == BossRules.PIPES - 1, "다 빨린 도관은 꺼진다")
			e._start_move(e._move_def("ae_bite"), w)
			check(float((e.move["strikes"] as Array)[0]["dmg"]) > soft, "삼킨 만큼 세진다")
		else:
			check(e.daze_why == "choke" and r.gulped == 0 and r.pipe_on.count(true) == BossRules.PIPES, "게워 내면 멈추고 도관이 돌아온다")
		check(is_equal_approx(e.shell_k, 1.0), "놓으면 다시 여느 때만큼 아프다")
	e._enter(Enemy.State.CHASE)
	e._start_move(e._move_def("ae_flood"), w)
	check((e.move["strikes"] as Array).size() == 1 + BossRules.PIPES, "다섯 갈래는 도관마다 한 줄")
	World.release_made()


## 벽화의 차례(기단의 수호자): 막 터진 칸으로 세 번 잇달아 따라 들어가면 고리가 내려앉고, 가만히 서 있으면 그런 일이 없다.
func test_guardian_kneels_when_the_order_is_followed() -> void:
	for follow: bool in [true, false]:
		var w := World.new(default_data(), 7, "field_01")
		w.spawn_enabled = false
		w.auto_on = false
		w.player.place(Vector2(88, -72))
		w.player.hp_max = 1e6
		w.player.hp = 1e6
		var bb := w.data.section("boss")
		var e := w.add_enemy("cathedral_guardian", Vector2(88, -76))
		e.apply_rank("boss", w.data.section("spawn"), "시험")
		var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
		bc["seq"] = bb["seqs"][e.kind]
		bc["manner"] = bb["manners"][e.kind]
		e.set_moves(bb["moves"], bb["kits_by_map"]["cathedral_04"], bc)
		e.wake()
		e.manner.rouse = 0.0
		w.step(PlayerCmd.new())
		w.step(PlayerCmd.new())
		check(w.rules.boss == e, "규칙이 수호자를 알아본다")
		w.rules.hub = e.home
		e._start_move(e._move_def("plinth_order"), w)
		check((e.move["strikes"] as Array).size() == 6, "여섯 칸이 펴진다")
		w.events.drain()
		var knelt := false
		for i in int(6.5 / w.dt):
			if follow and w.rules.panel >= 0:   # 막 터진 칸의 한가운데로
				w.player.place(w.rules.hub + Vector2.from_angle(deg_to_rad(60.0 * (w.rules.panel + 0.5))) * 4.0)
			w.step(PlayerCmd.new())
			for ev in w.events.drain():
				knelt = knelt or ev["kind"] == &"ring_down"
		check(knelt == follow, "따라 들어가면 무릎 꿇고, 서 있으면 아니다(%s)" % follow)
		World.release_made()


func test_colossus_keeps_its_plan_and_loses_a_job_from_behind() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "dungeon_03_f2")
	World.spawn_default = false
	w.auto_on = false
	var e := _boss(w)
	check(e != null and e.kind == "colossus" and e.manner != null, "거상에게 몸가짐이 있다")
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	w.player.place(e.pos + Vector2(4, 0))
	e.wake()
	e.manner.rouse = 0.0
	for i in 3:
		w.step(PlayerCmd.new())
	var plan := e.plan.duplicate()
	check(plan.size() == 4, "네 칸이 미리 정해진다")
	var did: Array[String] = []
	var last := 0
	var jammed := false
	for i in int(90.0 / w.dt):
		w.player.hp = 1e6
		if did.size() == 1 and e.state == Enemy.State.CHASE and not plan.has(""):
			for k in 6:
				e.take_hit(1.0, Vector2.from_angle(e.facing), 0.0)
			plan[1] = ""
		w.step(PlayerCmd.new())
		w.events.drain()
		if e.move_n != last:
			last = e.move_n
			did.append(str(e.move["id"]))
		jammed = jammed or (e.state == Enemy.State.GROGGY and e.daze_why == "jam")
		if did.size() == 3:
			break
	check(did.size() == 3 and did[0] == plan[0] and did[1] == plan[2] and did[2] == plan[3], "보여 준 차례를 어기지 않는다 %s %s" % [plan, did])
	check(jammed, "등 뒤를 치면 다음 칸이 빠져 헛돈다")


func test_starts_in_front_of_the_gate() -> void:
	var w := _world()
	var e := _boss(w)
	check(e != null and e.manner != null, "문지기에게 몸가짐이 있다")
	check(e.manner.post != Vector2.INF, "지킬 문이 있다")
	check(e.pos.distance_to(e.manner.post) < 4.0, "문 바로 앞에 서 있다(%.1fm)" % e.pos.distance_to(e.manner.post))


func test_moves_between_attacks_and_keeps_facing() -> void:
	var w := _world()
	var e := _boss(w)
	var out := (e.pos - e.manner.post).normalized()
	w.player.place(e.pos + out * 4.0)
	e.wake()
	var walked := 0.0
	var still := 0.0
	var acts := {}
	for i in int(40.0 / w.dt):
		var at := e.pos
		w.player.hp = 1e6
		w.step(PlayerCmd.new())
		w.events.drain()
		if e.state == Enemy.State.CHASE and e.manner.rouse <= 0.0:
			var d := at.distance_to(e.pos)
			walked += d
			still += w.dt if d < 0.001 else 0.0
			acts[e.manner.act] = true
	check(walked > 6.0, "기술 사이에 걸어 다닌다(%.1fm)" % walked)
	check(acts.size() >= 3, "하는 몸짓이 여러 가지다(%s)" % str(acts.keys()))
	check(still < 14.0, "40초 가운데 가만히 선 시간 %.1f초" % still)


func test_turns_back_when_far_and_takes_less() -> void:
	var w := _world()
	var e := _boss(w)
	e.wake()
	e.manner.rouse = 0.0
	var out := (e.pos - e.manner.post).normalized()
	w.player.place(e.manner.post + out * 14.0)
	e.pos = e.manner.post + out * 7.0
	for i in 60:
		w.step(PlayerCmd.new())
	check(e.manner.away, "사람이 문에서 멀어지면 돌아선다")
	var hp := e.hp
	e.take_hit(100.0, out, 0.0)
	check(hp - e.hp < 60.0, "등(석판)으로 받으면 덜 아프다")


## 마지막 단계에는 문 앞을 막을 때도 그 단계의 기술만 쓴다: 앞 단계 기술이 끼어들어 새 공격을 못 보고 끝나던 결함.
func test_last_phase_blocks_the_gate_with_its_own_moves() -> void:
	var w := _world()
	var e := _boss(w)
	e.wake()
	e.manner.rouse = 0.0
	var own: Array = ["gk_break"]
	for slot: Array in (e.seq["phases"] as Array)[2]["bar"]:
		for c: Array in slot:
			own.append(str(c[0]))
	e.phase = 2
	e.hp = e.hp_max * 0.3
	var seen := {}
	var last := -1
	for i in int(40.0 / w.dt):
		w.player.place(e.manner.post)
		w.player.hp = 1e6
		w.step(PlayerCmd.new())
		if e.phase == 3 and e.state == Enemy.State.MOVE and e.move_n != last:
			last = e.move_n
			seen[str(e.move["id"])] = true
	for id: String in seen:
		check(own.has(id), "마지막 단계 기술만 나온다(%s)" % id)
	check(seen.has("gk_roof"), "문에 손을 대면 지붕까지 뛰어 막아선다")


func test_slab_drops_at_last_phase_and_body_stays() -> void:
	var w := _world()
	var e := _boss(w)
	w.player.place(e.pos + (e.pos - e.manner.post).normalized() * 4.0)
	e.wake()
	var dropped := false
	var t := 0.0
	while t < 90.0 and not dropped:
		t += w.dt
		w.player.hp = 1e6
		if e.state != Enemy.State.MOVE and e.hp > e.hp_max * 0.28:
			e.take_hit(e.hp_max * 0.004, Vector2.RIGHT, 0.0)
		w.step(PlayerCmd.new())
		for ev in w.events.drain():
			dropped = dropped or ev["kind"] == &"slab_drop"
	check(dropped, "마지막 단계에서 등의 묘문이 떨어진다(%.0f초)" % t)
	e.take_hit(1e9, Vector2.RIGHT, 0.0)
	for i in int(8.0 / w.dt):
		w.step(PlayerCmd.new())
	check(w.enemies.has(e) and e.state == Enemy.State.DEAD, "쓰러진 몸이 문 앞에 남는다")


func test_gate_is_barred_while_he_lives() -> void:
	var w := _world()
	var e := _boss(w)
	w.player.place(e.manner.post + (e.pos - e.manner.post).normalized() * 1.2)
	var c := PlayerCmd.new()
	c.presses[&"interact"] = true
	w._exit_cool = 0.0
	w.step(c)
	w.step(PlayerCmd.new())
	check(w.map.id == MAP and w._pending_map == "", "문지기가 살아 있으면 그의 문으로 못 나간다")
	check(e.state != Enemy.State.IDLE, "문에 손을 대면 깨어난다")
	e.hp = 1.0
	e.phase = 3
	e.take_hit(1e9, Vector2.RIGHT, 0.0)
	for i in 120:   # 쓰러지는 순간의 멈춤이 지나간 뒤
		w.step(PlayerCmd.new())
	w.player.growth.level = 60   # 다음 곳의 레벨 문턱은 여기서 보는 것이 아니다
	w.player.place(e.manner.post + Vector2(1.2, 0.0))
	c.presses[&"interact"] = true
	w._exit_cool = 0.0
	w.step(c)
	check(w._pending_map != "" or w.map.id != MAP, "쓰러뜨리면 열린다")


func test_keeper_walks_his_rounds_and_goes_back_for_a_relit_lamp() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "monastery_01")
	World.spawn_default = false
	w.auto_on = false
	w.set_flag("abbey_ember")   # 불씨를 얻은 뒤에야 뜰에 선다
	var e := _boss(w)
	check(e != null and e.kind == "lampkeeper" and e.manner != null, "오르엔에게 몸가짐이 있다")
	var r := w.rules
	check(r.lamps.size() == 8 and r.lamp_on.count(true) == 8, "뜰에 켜진 등 여덟(%d)" % r.lamps.size())
	for i in r.lamps.size() - 1:
		check(r.lamps[i].cross(r.lamps[i + 1]) > 0.0, "순번은 시계 방향")
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	w.player.place(w.nav.nearest_walkable(e.pos + Vector2(5, 0), 4.0))
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	for n in 2:
		e._enter(Enemy.State.CHASE)
		e._start_move(e._move_def("lk_snuff"), w)
		for i in int(14.0 / w.dt):
			w.step(PlayerCmd.new())
			w.events.drain()
			if r.light > n:
				break
	check(not r.lamp_on[0] and not r.lamp_on[1] and r.lamp_on.count(true) == 6 and r.light == 2, "순번대로 둘을 끄고 빛을 거둔다 %s" % [r.lamp_on])
	var m := r.shape_move(e, e._move_def("lk_pour"))
	check((m["strikes"] as Array).size() == 2 and r.light == 0, "거둔 빛만큼만 쏟는다")
	e._enter(Enemy.State.CHASE)
	e._gap = 9.0
	w.player.place(w.nav.nearest_walkable(r.lamps[0] * 1.1, 2.0))
	for i in int(1.6 / w.dt):
		w.step(PlayerCmd.new())
		w.events.drain()
		if r.lamp_on[0]:
			break
	check(r.lamp_on[0], "끈 등 곁에 서 있으면 다시 켜진다")
	check(e.manner.post == r.lamps[0], "순번이 어긋난 등으로 되돌아간다")


## 드랄(g1.3.249): 기술마다 문짝·빗장을 든 제 동작이 있고, 문짝을 세운 뒤에는 사람과 문짝 사이로 끼어든다.
func test_drall_own_moves_and_guards_the_leaf() -> void:
	var b := default_data().section("boss")
	var lib := _lib("gatebearer")
	for id: Variant in b["kits"]["gatebearer"]:
		var row: Array = ((b["moves"][str(id)] as Dictionary)["anim"] as Array)[0]
		var clip := str(row[1])
		check(clip.begins_with("gt_") or clip.begins_with("gb_") or clip.begins_with("dr_"), "%s: 빌린 동작이 아니다(%s)" % [id, clip])
		check(lib.has_animation(clip) and absf(lib.get_animation(clip).length / float(row[2]) - float(b["moves"][str(id)]["time"])) < 0.05, "%s: 동작 길이가 기술 길이와 같다" % id)
	World.spawn_default = true
	var w := World.new(default_data(), 7, "bulwark_top")
	World.spawn_default = false
	w.auto_on = false
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	var e := _boss(w)
	check(e != null and e.manner != null, "드랄에게 몸가짐이 있다")
	w.player.place(e.pos + Vector2(4, 0))
	e.wake()
	e.manner.rouse = 0.0
	e.phase = 3
	e.guard = {}
	e._start_move(e._move_def("gate_plant"), w)
	for i in int(4.0 / w.dt):
		w.step(PlayerCmd.new())
	check(w.rules.leaf != Vector2.INF and e.manner.post == w.rules.leaf, "세운 문짝이 지키는 자리가 된다")


## 교단 사제장(g1.3.671): 그림자는 켜진 등의 반대쪽으로 눕고, 등을 끄면 돌아눕고, 곁에 서면 다시 켜지고, 마지막에는 등을 삼켜 그림자가 등 뒤로 간다.
func test_priest_shade_follows_the_lamps() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("shrine_priest", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["shrine_02"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["shade"]
	var tick := func(n: int) -> void:   # 규칙만 돌린다(보스가 걸어 자리가 바뀌지 않게)
		for i in n:
			r._tick_shade(c, 1.0 / 30.0)
	e.pos = r.hub + Vector2(2.0, 1.0)
	eq(r.altar.size(), BossRules.ALTARS, "성소의 등 넷이 선다")
	tick.call(90)
	var by := r.altar_near(e.pos, true)
	var away := (e.pos - r.altar[by]).normalized()
	p.place(e.pos + away * 4.0)
	check(r.in_shade(p.pos), "켜진 등의 반대쪽은 그림자다")
	tick.call(1)
	check(e.shell_k > 1.0, "그림자 위에서 치면 더 아프다")
	near(r.blow_k(e), 1.0, 0.001, "그림자 위에서는 제 세기로 맞는다")
	p.place(e.pos - away * 4.0)
	tick.call(1)
	check(not r.in_shade(p.pos) and r.blow_k(e) < 1.0 and e.shell_k < 1.0, "등 쪽에 서면 덜 맞고 덜 들어간다")
	p.place(r.hub)
	for i in r.altar.size():
		r._set_lamp_of(i, false, "snuff")
	check(r.all_dark() and r.in_shade(e.pos + away * 3.0) and r.in_shade(e.pos - away * 3.0), "다 꺼지면 온 바닥이 그림자다")
	p.place(r.altar[1])
	tick.call(30)
	check(r.altar_on[1] and not r.all_dark(), "꺼진 등 곁에 서 있으면 켜진다")
	r._douse(c, true, false)
	check(r.altar_on[1], "곁에서 지키는 등은 온 밤에도 남는다")
	r._douse(c, true, true)
	check(r.swallowed and not r.altar_on.has(true) and not r.all_dark(), "마지막 등을 삼키면 남김없이 꺼지고 제 가슴이 등이 된다")
	tick.call(90)
	check(r.in_shade(e.pos - Vector2.from_angle(e.facing) * 3.0) and not r.in_shade(e.pos + Vector2.from_angle(e.facing) * 3.0), "그 뒤로 그림자는 그의 등 뒤에 눕는다")


## 등불을 삼키는 자: 켜면 삼키러 오고, 삼키면 목이 비쳐 더 아프게 맞고, 셋째에 사레가 들린다.
func test_colossus_41_holds_parts_and_sets_in_melt() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("colossus_41", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["foundry_01"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["carry"]
	eq(r.parts.size(), int(c["parts"]), "덜 만든 부품이 바닥에 놓인다")
	eq(r.pools.size(), int(c["pools"]), "도랑이 둘린다")
	var hp := p.hp
	p.place(r.pools[0])
	r._tick_carry(c, 1.0 / 30.0)
	near(p.hp, hp, 0.001, "첫 단계의 도랑은 식어 있어 밟아도 된다")
	e.move = e._move_def("ca_hand")
	e.state = Enemy.State.MOVE
	r.on_strike(e, {"tag": "palm", "center": r.parts[0] + Vector2(9.0, 0.0), "r": 3.3})
	check(e.state == Enemy.State.MOVE, "부품이 없는 자리를 짚으면 그대로 싸운다")
	r.on_strike(e, {"tag": "palm", "center": r.parts[0] + Vector2(1.0, 0.0), "r": 3.3})
	check(e.state == Enemy.State.GROGGY and e.daze_why == "gaze", "부품 위를 짚으면 집어 들고 들여다본다")
	check(not r.part_on[0], "집은 부품은 바닥에서 없어진다")
	r._tick_carry(c, 1.0 / 30.0)
	near(e.shell_k, float(c["hurt"]), 0.001, "들여다보는 동안 가슴이 열려 더 아프게 맞는다")
	e.state = Enemy.State.MOVE
	r.on_strike(e, {"tag": "palm", "center": r.parts[1], "r": 3.3})
	check(r.part_on[1], "곧바로 또 집지는 않는다")
	e.phase = 2
	r.on_strike(e, {"tag": "pour", "center": r.pools[0], "r": 2.1})
	check(not r.pool_wait.has(INF), "막음이 깨지면 도랑 넷이 모두 찬다")
	hp = p.hp
	r._tick_carry(c, 1.0 / 30.0)
	check(p.hp < hp, "쇳물을 밟으면 탄다")
	e.pos = r.pools[1]
	e.move = e._move_def("ca_hand")
	e.state = Enemy.State.MOVE
	r._tick_carry(c, 1.0 / 30.0)
	check(e.state == Enemy.State.MOVE, "짐 나르는 걸음이 아니면 쇳물에 굳지 않는다")
	e.move = e._move_def("ca_carry")
	r._tick_carry(c, 1.0 / 30.0)
	check(e.state == Enemy.State.GROGGY and e.daze_why == "set", "짐 나르는 걸음으로 쇳물을 밟으면 다리가 굳는다")
	check(r.pool_wait[1] > 0.0, "밟은 도랑은 식는다")
	for k in int(float(c["cool"]) * 30.0) + 5:
		r._tick_carry(c, 1.0 / 30.0)
	near(r.pool_wait[1], 0.0, 0.001, "식은 도랑은 다시 찬다")


func test_bargon_mourns_each_coffin_you_shut() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("bargon", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["tomb_01"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["coffins"]
	var ticks := int(float(c["time"]) * 30.0) + 2
	eq(r.coffins.size(), BossRules.COFFINS, "관이 여섯이다")
	var names := func() -> int:
		return (r.shape_move(e, e._move_def("bg_names"))["strikes"] as Array).size()
	eq(names.call(), 6, "처음에는 이름 여섯을 부른다")
	eq((r.shape_move(e, e._move_def("bg_lids"))["strikes"] as Array).size(), 6, "열린 관마다 뚜껑이 넘어온다")
	e.state = Enemy.State.MOVE
	e.move = e._move_def("bg_cut")
	p.place(r.hub)
	for k in ticks:
		r._tick_coffins(c, 1.0 / 30.0)
	eq(r.shut_n, 0, "멀리 있으면 아무 관도 닫히지 않는다")
	p.place(r.coffins[0] + (r.hub - r.coffins[0]).normalized() * 2.0)
	for k in ticks:
		r._tick_coffins(c, 1.0 / 30.0)
	eq(r.shut_n, 1, "곁에 머물면 뚜껑이 닫힌다")
	check(not r.coffin_open[0] and e.state == Enemy.State.MOVE, "하던 공격은 마저 한다")
	e.state = Enemy.State.CHASE
	p.place(r.hub)
	r._tick_coffins(c, 1.0 / 30.0)
	check(e.state == Enemy.State.GROGGY and e.daze_why == "mourn", "공격을 마치면 닫힌 관을 돌아본다")
	r._tick_coffins(c, 1.0 / 30.0)
	near(e.shell_k, float(c["hurt"]), 0.001, "돌아보는 동안 더 아프게 맞는다")
	e.state = Enemy.State.CHASE
	r._tick_coffins(c, 1.0 / 30.0)
	eq(e.state, Enemy.State.CHASE, "한 관은 한 번만 돌아본다")
	eq(names.call(), 5, "닫힌 신하의 이름은 불리지 않는다")
	for st: Dictionary in r.shape_move(e, e._move_def("bg_lids"))["strikes"]:
		check(str(st["tag"]) != "lid0", "닫힌 관의 뚜껑은 넘어오지 않는다")
	for i in range(1, 6):
		e.state = Enemy.State.CHASE
		p.place(r.coffins[i])
		for k in ticks:
			r._tick_coffins(c, 1.0 / 30.0)
	eq(r.coffin_open.count(true), int(c["least"]), "관 둘은 늘 열려 있다")
	e.pos = r.hub
	var up: Dictionary = r.shape_move(e, e._move_def("bg_rest"))
	check(r.coffin_open[r.bed], "왕은 열린 관에 눕는다")
	check(((up["away"] as Array)[0]["at"] as Vector2).distance_to(r.coffins[r.bed]) < 3.0, "그 관 곁에서 일어난다")
	r.shape_move(e, e._move_def("bg_last"))
	eq(r.coffin_open.count(true), int(c["least"]) + 2, "마지막 이름을 부르면 관 둘이 다시 열린다")
	r.shape_move(e, e._move_def("bg_last"))
	eq(r.coffin_open.count(true), int(c["least"]) + 2, "다시 열리는 것은 한 번뿐이다")
	e.state = Enemy.State.DEAD
	e.dead_t = 2.9
	p.place(e.pos + Vector2(1.5, 0.0))
	for k in int(float(c["bury"]) * 30.0) + 5:
		r._tick_burial(c, 1.0 / 30.0)
	check(r.king_shut, "끝난 뒤 곁에 서면 왕의 관을 닫아 준다")


func test_ice_lord_leaves_the_fight_to_mend_the_crack() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("ice_lord", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["cistern_01"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["crack"]
	near(r.rim, float(c["floor"]), 0.001, "처음에는 얼음이 온전하다")
	e.state = Enemy.State.CHASE
	r.struck(r.hub, 2.0, &"combo")
	eq(r.crack_n, 0, "평타로는 금이 벌어지지 않는다")
	r.struck(r.hub + Vector2(8.0, 0.0), 2.0, &"q")
	eq(r.crack_n, 0, "금에서 먼 곳을 때리면 아무 일도 없다")
	r.struck(r.hub, 2.0, &"q")
	eq(r.crack_n, 1, "기술이 금을 때리면 한 칸 벌어진다")
	check(e.state == Enemy.State.GROGGY and e.daze_why == "startle", "하던 짓을 멈춘다")
	check(r.rim < float(c["floor"]), "가장자리 얼음이 떨어져 나간다")
	eq(str(r.lure(e).get("id", "")), str(c["move"]), "차례를 제치고 메우러 간다")
	var hp := p.hp
	p.place(r.hub + Vector2((r.rim + float(c["floor"])) * 0.5 + 0.2, 0.0))
	r._tick_crack(c, 1.0 / 30.0)
	check(p.hp < hp, "떨어져 나간 자리는 찬물이다")
	hp = p.hp
	p.place(r.hub + Vector2(r.rim - 1.0, 0.0))
	r._cold_t = 0.0
	r._tick_crack(c, 1.0 / 30.0)
	near(p.hp, hp, 0.001, "남은 얼음 위는 안전하다")
	e.move = e._move_def(str(c["move"]))
	e.state = Enemy.State.MOVE
	r._tick_crack(c, 1.0 / 30.0)
	near(e.shell_k, float(c["hurt"]), 0.001, "메우는 동안 등이 비어 더 아프게 맞는다")
	check(not r.mending and r.lure(e).is_empty(), "메우기를 시작하면 싸움으로 돌아올 수 있다")
	for n in 9:
		e.state = Enemy.State.CHASE
		r.mending = false
		r._crack_cd = 0.0
		r.struck(r.hub, 2.0, &"q")
	eq(r.crack_n, int(c["max"]), "금은 정해진 칸까지만 벌어진다")
	check(pow(r.rim / float(c["floor"]), 2.0) > 0.7, "디딜 바닥이 열에 일곱은 남는다")


func test_ember_eater_gives_the_lights_back() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("ember_eater", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["rift_03"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["homes"]
	eq(r.homes.size(), BossRules.HOMES, "빈 집 셋이 선다")
	r._tick_homes(c, 0.1)
	check(r.spark == Vector2.INF, "멀쩡할 때는 불빛이 떨어지지 않는다")
	for n in BossRules.HOMES:
		r._spark_cd = 0.0
		e.hp -= e.hp_max * (float(c["step"]) + 0.01)
		p.place(e.pos + Vector2(6.0, 0.0))
		r._tick_homes(c, 0.1)
		check(r.spark != Vector2.INF and not r.spark_held, "생명이 줄면 불빛 하나가 떨어진다")
		p.place(r.spark)
		r._tick_homes(c, 0.1)
		check(r.spark_held, "밟으면 들게 된다")
		p.place(r.home_door(n))
		r._tick_homes(c, 0.1)
		check(r.home_lit[n] and r.spark == Vector2.INF, "빈 집 문 앞에 서면 그 집 창에 켜진다")
		eq(r.warm.size(), n + 1, "켜진 집 앞은 불이 닿지 않는다")
		e.state = Enemy.State.CHASE
		r._tick_homes(c, 0.1)
		eq(e.daze_why, "home", "하던 공격을 마치고 켜진 창을 바라본다")
		r._tick_homes(c, 0.1)
		check(e.shell_k > 1.0, "넋 놓은 동안 더 아프게 맞는다")
	r._spark_cd = 0.0
	e.hp -= e.hp_max * 0.2
	r._tick_homes(c, 0.1)
	check(r.spark == Vector2.INF, "빈 집이 없으면 더 떨어지지 않는다")


func test_ember_eater_swallows_a_left_light() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	w.player.place(Vector2(88, -66))
	var bb := w.data.section("boss")
	var e := w.add_enemy("ember_eater", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["rift_03"], bc)
	e.wake()
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["homes"]
	e.hp = e.hp_max * 0.9
	r._tick_homes(c, 0.1)
	w.player.place(e.pos + Vector2(-9.0, 0.0))
	r._tick_homes(c, float(c["stay"]))
	check(r.spark == Vector2.INF and r._spark_cd > 0.0, "두고 가면 도로 삼킨다")
	near(e.hp / e.hp_max, 0.9 + float(c["back"]), 0.001, "삼킨 만큼 생명이 찬다")
	var m := e._move_def("ee_supper")
	check((m["strikes"] as Array).all(func(st: Dictionary) -> bool: return st.has("safe")), "켜진 집 앞은 저녁상의 불이 비켜 간다")


func test_lamp_eater_is_lured_by_lit_lamps() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("lamp_eater", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["glim_02"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["bait"]
	eq(r.altar.size(), int(c["lamps"]), "광장의 큰 등이 선다")
	check(not r.altar_on.has(true) and r.lure(e).is_empty(), "처음에는 모두 꺼져 있어 꾈 수 없다")
	for n in int(c["full"]):
		var i := n % r.altar.size()
		r.altar_wait[i] = 0.0
		p.place(r.altar[i])
		for k in 60:
			r._tick_bait(c, 1.0 / 30.0)
		check(r.altar_on[i], "곁에 머물면 켜진다")
		var m := r.lure(e)
		eq(str(m.get("id", "")), str(c["move"]), "켜진 등이 있으면 삼키러 간다")
		e.pos = r.altar[i] + Vector2(1.0, 0.0)
		e.move = m
		e.state = Enemy.State.MOVE
		e.move_n += 1
		e.manner.post = r.altar[i]
		e.state_t = (float(m["douse"]) + 0.1) * e.tempo
		r._tick_bait(c, 1.0 / 30.0)
		check(not r.altar_on[i] and r.altar_wait[i] > 0.0, "삼켜진 등은 꺼지고 한동안 못 켠다")
	r._tick_bait(c, 1.0 / 30.0)
	check(e.shell_k > 1.0, "목이 비치는 동안 더 아프게 맞는다")
	eq(r.fed, 0, "셋을 삼키면 사레가 들려 처음부터 다시 센다")
	check(e.state != Enemy.State.MOVE, "사레가 들리면 하던 기술이 끊긴다")
	var dash := e._move_def("lg_dash")
	check(float(r.shape_move(e, dash)["strikes"][1]["lead"]) > float(dash["strikes"][1]["lead"]), "비치는 동안 내닫는 예고가 먼저 뜬다")
	for k in int(float(c["show"]) * 30.0) + 5:
		r._tick_bait(c, 1.0 / 30.0)
	near(e.shell_k, 1.0, 0.001, "빛이 다 내려가면 제 몸으로 돌아온다")


## 줄을 쥔 키난(g1.3.749): 말뚝 사이에 줄을 하나씩 걸고, 많이 걸린 말뚝을 벗기면 제 줄에 딸려 간다. 당기는 기술은 걸린 줄 자리만 친다.
func test_kinan_cords() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("kinan_rope", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits"][e.kind], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["pegs"]
	eq(r.pegs.size(), int(c["n"]), "말뚝 여덟이 선다")
	eq(r.cords.size(), 0, "처음에는 걸린 줄이 없다")
	p.place(r.hub)
	for i in 60:
		r._tick_pegs(c, 0.5)
	eq(r.cords.size(), int((c["most"] as Array)[0]), "단계마다 정한 수까지만 건다")
	var seen := {}
	for k in r.cords:
		check(k.x != k.y and not seen.has(k), "같은 줄을 두 번 걸지 않는다")
		seen[k] = true
	var had := r.cords.duplicate()
	var hurt := p.hp
	var m := r._pull(e._move_def("kr_pull"))
	eq((m["strikes"] as Array).size(), had.size(), "걸린 줄마다 한 번씩 튕긴다")
	for i in had.size():
		var st: Dictionary = m["strikes"][i]
		near((st["hub"] as Vector2).distance_to(r.pegs[had[i].x]), 0.0, 0.01, "튕기는 자리는 걸려 있던 줄 위다")
		check(float(st["lead"]) >= 0.75, "튕기기 전에 보인다")
	eq(r.cords.size(), 0, "당기고 나면 다시 건다")
	near(p.hp, hurt, 0.01, "걸린 줄은 밟아도 아프지 않다")
	r.cords.assign([Vector2i(0, 3), Vector2i(0, 4)])
	p.place(r.pegs[0])
	r._weave_cd = 9.0
	r._tick_pegs(c, float(c["time"]) + 0.1)
	check(r.cords.is_empty() and e.state != Enemy.State.GROGGY, "말뚝에 머물면 걸린 줄이 벗겨지고, 두 줄로는 끄떡없다")
	r.cords.assign([Vector2i(0, 3), Vector2i(0, 4), Vector2i(0, 5), Vector2i(1, 6)])
	r._tick_pegs(c, float(c["time"]) + 0.1)
	eq(r.cords.size(), 1, "그 말뚝에 걸린 줄만 벗겨진다")
	check(e.state == Enemy.State.GROGGY, "세 줄을 한꺼번에 벗기면 휘청인다")


## 탐식 군체의 어미(g1.3.706): 봉인을 빨 때 몰아치면 뜯겨 늘어지고 빛을 떨군다. 놔두면 금이 자라 떼가 지나는 줄이 는다.
func test_swarm_mother_is_torn_off_the_seal() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("swarm_mother", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["rift_04"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["seal"]
	check(r.lure(e).is_empty(), "처음부터 매달리지는 않는다")
	var rows := e._move_def("hv_rows")
	eq((r.shape_move(e, rows)["strikes"] as Array).size(), 6, "떼는 세 줄씩 두 번 지난다")
	# 놔두면: 끝까지 빨고 금이 하나 자란다
	r._seal_cd = 0.0
	r._tick_seal(c, 0.1)
	eq(str(r.lure(e).get("id", "")), str(c["move"]), "때가 되면 차례를 제치고 봉인으로 간다")
	e.state = Enemy.State.MOVE
	e.move = e._move_def(str(c["move"]))
	e.state_t = (float(c["grip"]) + 0.1) * e.tempo
	r._tick_seal(c, 0.1)
	check(r.lure(e).is_empty(), "한 번 매달리면 다시 부르지 않는다")
	e.state_t = (float(c["grip"]) + float(c["stay"]) + 0.1) * e.tempo
	r._tick_seal(c, 0.1)
	eq(r.seal_lv, 1, "다 빨면 금이 하나 자란다")
	eq((r.shape_move(e, rows)["strikes"] as Array).size(), 8, "금이 자란 만큼 줄이 는다")
	# 몰아치면: 뜯겨 늘어지고 빛을 떨군다
	e.state = Enemy.State.CHASE
	r._seal_cd = 0.0
	r._tick_seal(c, 0.1)
	e.state = Enemy.State.MOVE
	e.move = e._move_def(str(c["move"]))
	e.state_t = (float(c["grip"]) + 0.1) * e.tempo
	r._tick_seal(c, 0.1)
	e.hp -= e.hp_max * (float(c["tear"]) + 0.01)
	r._tick_seal(c, 0.1)
	eq(e.daze_why, "torn", "뜯겨 늘어진다")
	eq(r.seal_lv, 1, "금은 자라지 않는다")
	check(r.drop != Vector2.INF, "빨던 빛을 떨군다")
	eq(str(r.lure(e).get("id", "")), str(c["spit"]), "정신이 들면 삼킨 빛을 뿜는다")
	p.light = 0.0
	p.place(r.drop)
	r._tick_seal(c, 0.1)
	check(r.drop == Vector2.INF and p.light > 0.0, "밟으면 숨등에 빛이 담긴다")

## 마지막 수문장(g1.3.748): 빌린 창은 꼭 제자리에 돌려놓는다. 그동안 등이 비고, 곁에 있으면 돌아서며 방패부터 닫는다. 셋째 단계에는 돌려놓지 않는다.
func test_gate_warden_returns_the_spear() -> void:
	var w := World.new(default_data(), 7, "field_01")
	w.spawn_enabled = false
	w.auto_on = false
	var p := w.player
	p.place(Vector2(88, -72))
	p.hp_max = 1e6
	p.hp = 1e6
	var bb := w.data.section("boss")
	var e := w.add_enemy("gate_warden", Vector2(88, -76))
	e.apply_rank("boss", w.data.section("spawn"), "시험")
	var bc: Dictionary = (bb["boss_cfg"] as Dictionary).duplicate()
	bc["seq"] = bb["seqs"][e.kind]
	bc["manner"] = bb["manners"][e.kind]
	e.set_moves(bb["moves"], bb["kits_by_map"]["seal_01"], bc)
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	var r := w.rules
	r.post_crew(e)
	var c: Dictionary = r.cfg["racks"]
	eq(r.racks.size(), 5, "창걸이 다섯이 선다")
	check(not r.rack_full.has(false), "빛나는 창이 모두 제자리에 있다")
	check(r.lure(e).is_empty(), "처음부터 빌리지는 않는다")
	r._tick_racks(c, float(c["first"]) + 0.1)
	var m := r.lure(e)
	check(m.has("borrow"), "때가 되면 동료의 창을 빌려 쓴다")
	r.shape_move(e, m)
	eq(r.rack_full.count(false), 1, "걸이 하나가 빈다")
	var i := r.held
	check(r.lure(e).is_empty() and e.manner.post == r.racks[i], "쓴 뒤에는 그 걸이로 걸어간다")
	e.pos = r.racks[i] + (r.hub - r.racks[i]).normalized() * float(c["reach"])
	var back := r.lure(e)
	eq(str(back.get("id", "")), str(c["back"]), "걸이 앞에 서면 돌려놓는다")
	r.shape_move(e, back)
	check(e.shell_k > 1.0, "등을 보인 동안 더 아프다")
	e.state = Enemy.State.MOVE
	e.move = back
	e.state_t = (float(c["put"]) + 0.1) * e.tempo
	r._tick_racks(c, 0.1)
	check(r.rack_full[i] and r.held < 0, "창이 제자리에 선다")
	p.place(e.pos + Vector2(1.5, 0))
	e.state = Enemy.State.CHASE
	r._tick_racks(c, 0.1)
	near(e.shell_k, 1.0, 0.001, "돌아서면 제 몸으로 돌아온다")
	eq(str(r.lure(e).get("id", "")), str(c["shut"]), "곁에 사람이 있으면 방패부터 닫는다")
	check(r.lure(e).is_empty(), "한 번 빌린 뒤에는 한동안 안 빌린다")
	e.phase = int(c["quiet"])
	r.shape_move(e, e._move_def("gw_throw"))
	check(r.held < 0 and r.rack_full.count(false) == 1, "셋째 단계에는 빌린 창을 돌려놓지 않는다")


## 손이 한 장(1/30초)에 반 바퀴 가까이 뒤집히는 동작이 없다(g1.3.800): 연장이 위아래로 넘어갈 때 향한 쪽이 0이 되어 튀던 것.
func test_no_hand_flips_in_one_frame() -> void:
	var lib: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	var inst := (load("res://assets/characters/foe_gatekeeper.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	for side: String in ["r", "l"]:
		var chain: Array[String] = []
		var b := sk.find_bone("hand_" + side)
		while b >= 0:
			chain.push_front(sk.get_bone_name(b))
			b = sk.get_bone_parent(b)
		for nm in lib.get_animation_list():
			var a := lib.get_animation(nm)
			var tracks := {}
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					tracks[str(a.track_get_path(t)).get_slice(":", 1)] = t
			var was := Quaternion.IDENTITY
			var worst := 0.0
			for i in range(0, int(a.length * 30.0) + 1):
				var q := Quaternion.IDENTITY
				for c in chain:
					q = q * (a.rotation_track_interpolate(tracks[c], i / 30.0) if tracks.has(c) else sk.get_bone_rest(sk.find_bone(c)).basis.get_rotation_quaternion())
				if i > 0:
					worst = maxf(worst, rad_to_deg(q.angle_to(was)))
				was = q
			check(worst < 130.0, "%s: hand_%s가 한 장에 %.0f도" % [nm, side, worst])
	inst.free()


## 떼로 나오는 사람 적은 맞기·휘청임·쓰러짐도 제 것(g1.3.854). 전에는 열두 종류가 주인공의 맞기와 죽음 하나를 나눠 썼다.
func test_common_people_fall_their_own_way() -> void:
	var lib: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	var foes := default_data().section("enemies")
	for id: String in foes:
		if not foes[id] is Dictionary or str((foes[id] as Dictionary).get("anim", "")) != "human" or bool((foes[id] as Dictionary).get("boss_body", false)):
			continue
		check((foes[id] as Dictionary).has("gaits") or id == "dummy" or (foes[id] as Dictionary).has("manner"), id + ": 주인공의 걸음을 빌리지 않는다")
		for g: String in (foes[id] as Dictionary).get("gaits", []):
			for what: String in ["hit", "reel", "fall"]:
				check(lib.has_animation(g + "_" + what), "%s: 제 %s 동작(%s)" % [id, what, g])
